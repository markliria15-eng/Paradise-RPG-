"""Gera os loops de som ambiente de cada mapa (sintetizados, sem arquivos de terceiros).

As camadas de cada mapa seguem a lista que o ChatGPT desenhou (data/game_rules.json,
"sons_ambiente"). Todo filtro e feito no dominio da frequencia sobre o loop inteiro e os
eventos (gaivotas, sinos, gotas) dao a volta no fim, entao o loop emenda sem corte.

uso: python tools/audio/gerar_som_ambiente.py [mapa ...]
Grava: assets/audio/ambiente/<mapa>.ogg (estereo, 22050 Hz, 40 s; precisa de ffmpeg)
"""
import re
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "ambiente"
SR = 22050
DUR = 40.0
N = int(SR * DUR)
T = np.arange(N) / SR
rng = np.random.default_rng(7)


# ---------- blocos ----------
def band(sig, lo, hi, tilt=0.0):
    """filtro passa-faixa suave (circular: o loop continua emendado)"""
    f = np.fft.rfftfreq(len(sig), 1 / SR)
    spec = np.fft.rfft(sig)
    g = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    if tilt:
        g = g * (np.maximum(f, 20) / 1000.0) ** tilt
    return np.fft.irfft(spec * g, len(sig))


def noise(lo, hi, tilt=0.0):
    return np.stack([norm(band(rng.standard_normal(N), lo, hi, tilt)) for _ in range(2)])


def norm(x):
    return x / (np.abs(x).max() + 1e-9)


def lfo(period_div, phase=0.0, depth=0.5):
    """oscilador lento com periodo DUR/period_div (fecha certinho no loop)"""
    return 1 - depth + depth * 0.5 * (1 + np.sin(2 * np.pi * period_div * T / DUR + phase))


def place(track, sound, t0, pan=0.0, gain=1.0):
    """soma um som estereo/mono no instante t0, dando a volta no fim do loop"""
    if sound.ndim == 1:
        left, right = np.sqrt(0.5 * (1 - pan)), np.sqrt(0.5 * (1 + pan))
        sound = np.stack([sound * left, sound * right])
    i0 = int(t0 * SR) % N
    idx = (np.arange(sound.shape[1]) + i0) % N
    np.add.at(track[0], idx, sound[0] * gain)
    np.add.at(track[1], idx, sound[1] * gain)


def reverb(track, secs=1.6, wet=0.35, lo=200, hi=5000):
    """reverberacao por convolucao circular com ruido decaindo"""
    out = np.empty_like(track)
    n = int(secs * SR)
    for c in range(2):
        ir = np.zeros(N)
        ir[:n] = rng.standard_normal(n) * np.exp(-6.9 * np.arange(n) / n)
        ir = band(ir, lo, hi)
        ir /= np.sqrt((ir ** 2).sum())
        rev = np.fft.irfft(np.fft.rfft(track[c]) * np.fft.rfft(ir), N)
        out[c] = track[c] * (1 - wet) + rev * wet
    return out


def tone(freqs, amps, dur, decay, attack=0.004):
    t = np.arange(int(dur * SR)) / SR
    s = sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) for f, a in zip(freqs, amps))
    env = np.minimum(t / attack, 1) * np.exp(-t / decay)
    return s * env


def glide(f0, f1, dur, harm=(1, 0.5, 0.25), curve=1.0, vib=0.0):
    t = np.arange(int(dur * SR)) / SR
    x = (t / dur) ** curve
    f = f0 + (f1 - f0) * x + vib * np.sin(2 * np.pi * 28 * t) * f0 * 0.02
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = sum(a * np.sin(ph * (k + 1)) for k, a in enumerate(harm))
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
    return s * env


# ---------- sons ----------
def ondas(vol):
    bed = noise(60, 900, -0.3)
    hiss = noise(900, 5000)
    env = np.zeros(N)
    for t0 in np.arange(0, DUR, DUR / 6) + rng.uniform(0, 1.5, 6):
        i = (np.arange(int(6 * SR)) + int(t0 * SR)) % N
        t = np.arange(len(i)) / SR
        env[i] += np.minimum(t / 1.4, 1) ** 2 * np.exp(-np.maximum(t - 1.4, 0) / 1.6)
    env = 0.35 + env / env.max()
    foam = np.roll(env, int(0.5 * SR)) - 0.3
    return vol * (bed * env * 0.8 + hiss * np.clip(foam, 0, None) * 0.35)


def agua_cais(vol):
    s = noise(180, 1100)
    env = np.zeros(N)
    for t0 in np.cumsum(rng.uniform(0.6, 1.8, 60)):
        if t0 >= DUR:
            break
        i = (np.arange(int(0.7 * SR)) + int(t0 * SR)) % N
        t = np.arange(len(i)) / SR
        env[i] += np.sin(np.pi * t / 0.7) ** 2 * rng.uniform(0.4, 1)
    return vol * s * env * 0.8


def vento(vol, lo=150, hi=700):
    return vol * noise(lo, hi) * lfo(2, 0.3, 0.6) * lfo(3, 2.0, 0.4)


def gaivotas(vol):
    tr = np.zeros((2, N))
    for t0 in np.sort(rng.uniform(0, DUR, 7)):
        pan = rng.uniform(-0.8, 0.8)
        g = rng.uniform(0.5, 1)
        base = rng.uniform(1300, 1700)
        for k in range(rng.integers(1, 4)):
            call = glide(base * 1.25, base * 0.8, rng.uniform(0.28, 0.4), (1, 0.6, 0.35, 0.15), curve=0.7, vib=1)
            call += 0.08 * band(rng.standard_normal(len(call)), 1500, 4000) * np.abs(call)
            place(tr, call, t0 + k * 0.45, pan, g)
    return vol * reverb(tr, 1.0, 0.3)


def sino(vol, f=520, vezes=2, decay=3.5, lp=3000):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, vezes):
        s = tone([f, f * 2.0, f * 2.76, f * 5.4], [1, 0.5, 0.35, 0.12], decay * 1.6, decay)
        place(tr, band(s, 100, lp), t0, rng.uniform(-0.5, 0.5))
    return vol * reverb(tr, 2.2, 0.5)


def sinos_raros(vol, vezes=3, notas=(523.3, 587.3, 659.3, 784.0, 880.0, 1046.5), decay=0.55, dur=2.4):
    """sininhos distantes: poucos toques, cada um numa altura, som some em <= 2,5 s (sem tom fixo)"""
    tr = np.zeros((2, N))
    alturas = rng.permutation(len(notas))[:vezes]
    for t0, k in zip(np.sort(rng.uniform(0, DUR, vezes)), alturas):
        f = notas[k] * rng.uniform(0.995, 1.005)
        s = tone([f, f * 2.0, f * 2.76, f * 5.4], [1, 0.4, 0.25, 0.06], dur, decay, 0.003)
        s *= np.minimum(1, (dur - np.arange(len(s)) / SR) / 0.3)  # cauda zera antes de dur
        place(tr, band(s, 300, 4000), t0, rng.uniform(-0.6, 0.6), rng.uniform(0.6, 1))
    return vol * reverb(tr, 0.9, 0.3)


def rajadas_copas(vol):
    """rajadas de vento nas copas: envelope lento (LFOs inteiros no loop) abrindo o ronco e as folhas"""
    e = np.zeros(N)
    for k in (1, 2, 3, 5, 7):
        e += rng.uniform(0.5, 1) / k ** 0.5 * np.sin(2 * np.pi * k * T / DUR + rng.uniform(0, 6.3))
    e = (e - e.min()) / (e.max() - e.min())
    gust = e ** 2.2
    ronco = noise(220, 1100, -0.4) * (0.15 + 0.85 * gust)
    folhas_alto = noise(1800, 7500, -0.3) * (0.05 + 0.95 * np.roll(gust, int(0.4 * SR)) ** 1.4)
    return vol * (ronco * 0.7 + folhas_alto * 0.45)


def galho_picapau(vol):
    """estalo de galho e pica-pau batendo, raros e longe (filtrado + muita reverberacao)"""
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 2):  # galhos
        n = int(0.06 * SR)
        s = np.zeros(n)
        for _ in range(rng.integers(3, 6)):
            i = rng.integers(0, n - 80)
            m = rng.integers(20, 70)
            s[i:i + m] += rng.standard_normal(m) * np.exp(-np.arange(m) / 12)
        s += tone([rng.uniform(700, 1300)], [0.5], 0.06, 0.02, 0.0005)
        place(tr, band(s, 300, 2600), t0, rng.uniform(-0.9, 0.9), rng.uniform(0.6, 1))
    for t0 in rng.uniform(0, DUR, 2):  # pica-pau: rajada de 12-20 batidas que desacelera
        f = rng.uniform(900, 1500)
        pan = rng.uniform(-0.9, 0.9)
        t, gap = 0.0, rng.uniform(0.045, 0.055)
        for k in range(rng.integers(12, 21)):
            knock = tone([f, f * 1.62, f * 2.4], [1, 0.4, 0.15], 0.05, 0.009, 0.0005)
            knock += 0.3 * rng.standard_normal(len(knock)) * np.exp(-np.arange(len(knock)) / 40)
            place(tr, band(knock, 300, 2800), t0 + t, pan, 0.9 - 0.025 * k)
            t += gap
            gap *= 1.012
    return vol * norm(reverb(tr, 2.0, 0.65, 200, 3000))


def canto(f0):
    """uma frase de passaro com contorno de altura, trinado e envelope assimetrico (nao e bipe)"""
    kind = rng.integers(0, 4)
    sil = []
    if kind == 0:  # trinado rapido
        d = rng.uniform(0.03, 0.05)
        sil = [(f0 * rng.uniform(0.97, 1.03), f0 * 1.25, d) for _ in range(rng.integers(6, 14))]
        gap = d * rng.uniform(0.3, 0.6)
    elif kind == 1:  # assobio de duas notas (ti-tuu)
        sil = [(f0 * 1.15, f0 * 1.1, rng.uniform(0.12, 0.2)), (f0 * 0.85, f0 * 0.8, rng.uniform(0.18, 0.28))]
        gap = rng.uniform(0.05, 0.1)
    elif kind == 2:  # gorjeio que sobe e desce
        sil = [(f0 * rng.uniform(0.8, 1.2), f0 * rng.uniform(0.7, 1.4), rng.uniform(0.06, 0.15)) for _ in range(rng.integers(3, 7))]
        gap = rng.uniform(0.02, 0.06)
    else:  # chamado curto repetido
        sil = [(f0 * 1.3, f0 * 0.9, 0.05)] * int(rng.integers(2, 5))
        gap = rng.uniform(0.12, 0.2)
    parts = []
    fm_f, fm_d = rng.uniform(25, 60), rng.uniform(0.01, 0.05)
    for fa, fb, d in sil:
        t = np.arange(int(d * SR)) / SR
        x = t / d
        f = fa + (fb - fa) * (0.5 - 0.5 * np.cos(np.pi * x)) + fa * fm_d * np.sin(2 * np.pi * fm_f * t)
        ph = 2 * np.pi * np.cumsum(f) / SR
        env = np.minimum(x / 0.12, 1) * (1 - x) ** 1.5 * (0.85 + 0.15 * np.sin(2 * np.pi * 70 * t))
        s = (np.sin(ph) + 0.12 * np.sin(2 * ph) + 0.04 * np.sin(3 * ph)) * env
        s += 0.04 * band(rng.standard_normal(len(t)), 2000, 9000) * env
        parts += [s, np.zeros(int(gap * SR * rng.uniform(0.8, 1.2)))]
    return np.concatenate(parts)


def passaros_camada(vol, n, longe=False):
    """perto: seco e brilhante; longe: abafado, mais baixo e com reverberacao"""
    tr = np.zeros((2, N))
    for t0 in np.sort(rng.uniform(0, DUR, n)):
        f0 = rng.uniform(2200, 4200) if longe else rng.uniform(2600, 5000)
        s = canto(f0)
        if longe:
            s = band(s, 900, 3200)
        place(tr, s, t0, rng.uniform(-1, 1) if longe else rng.uniform(-0.7, 0.7), rng.uniform(0.5, 1))
    tr = norm(reverb(tr, 2.2, 0.6, 400, 4000)) if longe else norm(reverb(tr, 0.35, 0.08, 800, 9000))
    return vol * tr


def rangido(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 6):
        d = rng.uniform(0.5, 1.1)
        t = np.arange(int(d * SR)) / SR
        f = rng.uniform(70, 120) * (1 + 0.6 * t / d) * (1 + 0.05 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t)))
        pulses = (np.sin(2 * np.pi * np.cumsum(f) / SR) > 0.97).astype(float)
        s = band(pulses, 300, 1800) * np.sin(np.pi * t / d)
        place(tr, s, t0, rng.uniform(-0.6, 0.6))
    return vol * norm(tr)


def conversas(vol, lo=250, hi=1400):
    tr = np.zeros((2, N))
    for _ in range(140):
        d = rng.uniform(0.12, 0.35)
        n = int(d * SR)
        f = rng.uniform(lo * 1.3, hi * 0.7)
        s = band(rng.standard_normal(n), f * 0.7, f * 1.4) * np.sin(np.pi * np.arange(n) / n)
        place(tr, s, rng.uniform(0, DUR), rng.uniform(-0.7, 0.7), rng.uniform(0.3, 1))
    return vol * norm(reverb(tr, 1.2, 0.5)) * lfo(4, 1.0, 0.5)


def passaros(vol, alto=False):
    tr = np.zeros((2, N))
    for t0 in np.sort(rng.uniform(0, DUR, 16 if alto else 11)):
        pan = rng.uniform(-0.9, 0.9)
        f0 = rng.uniform(2800, 5200)
        kind = rng.integers(0, 3)
        for k in range(rng.integers(2, 7)):
            if kind == 0:
                s = glide(f0, f0 * 1.4, 0.07, (1, 0.15))
            elif kind == 1:
                s = glide(f0 * 1.3, f0 * 0.8, 0.11, (1, 0.2))
            else:
                s = glide(f0, f0 * 1.05, 0.05, (1,), vib=8)
            place(tr, s, t0 + k * rng.uniform(0.09, 0.16), pan, rng.uniform(0.5, 1))
    return vol * norm(reverb(tr, 0.8, 0.25, 500, 8000))


def fonte(vol):
    bed = noise(700, 6500) * lfo(8, 0, 0.12)
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 260):
        s = glide(rng.uniform(1200, 2600), rng.uniform(2600, 4200), 0.02, (1,))
        place(tr, s, t0, rng.uniform(-0.4, 0.4), rng.uniform(0.1, 0.4))
    return vol * (bed * 0.7 + tr * 0.6)


def martelo(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 4):
        for k in range(3):
            s = tone([1100, 2650, 4100], [1, 0.6, 0.3], 0.5, 0.12, 0.001)
            place(tr, band(s, 200, 2500), t0 + k * 0.7, -0.3)
    return vol * reverb(tr, 1.4, 0.5)


def insetos(vol):
    """2-3 grilos (4300-5200 Hz, FM leve) cantando em pulsos com ataque/queda de 15-30 ms e intervalos
    sorteados. Antes (ate o ciclo 2): seno fixo de 4600 Hz cortado por gate quadrado a 30 Hz (picotado).
    rng proprio: nao muda o sorteio das outras camadas do mapa"""
    r = np.random.default_rng(4600)
    tr = np.zeros((2, N))
    for g in range(int(r.integers(2, 4))):
        f = r.uniform(4300, 5200)
        pan = r.uniform(-0.8, 0.8)
        ganho = r.uniform(0.6, 1.0)
        t0 = r.uniform(0, 1.0)
        while t0 < DUR:
            for _ in range(int(r.integers(2, 5))):  # um "cri-cri": 2 a 4 pulsos
                at, qd = r.uniform(0.015, 0.03), r.uniform(0.015, 0.03)
                d = at + r.uniform(0.01, 0.03) + qd
                t = np.arange(int(d * SR)) / SR
                e = np.minimum(np.minimum(t / at, 1), np.minimum((d - t) / qd, 1))
                e = np.sin(0.5 * np.pi * np.clip(e, 0, 1)) ** 2  # rampas em seno^2: sem quina
                fm = f * (1 + 0.006 * np.sin(2 * np.pi * r.uniform(18, 30) * t + r.uniform(0, 6)) + r.uniform(-0.004, 0.004))
                ph = 2 * np.pi * np.cumsum(fm) / SR + r.uniform(0, 6)
                place(tr, (np.sin(ph) + 0.12 * np.sin(2 * ph)) * e, t0, pan, ganho * r.uniform(0.7, 1.0))
                t0 += d + r.uniform(0.025, 0.06)
            t0 += r.uniform(0.25, 1.4)  # pausa entre cantos
    return vol * tr * 0.6 * lfo(5, 0.2, 0.7)


def folhas(vol):
    return vol * noise(1500, 7000) * lfo(2, 1.2, 0.8) ** 2 * 0.6


def riacho(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 600):
        s = glide(rng.uniform(600, 1300), rng.uniform(1300, 2200), 0.03, (1,))
        place(tr, s, t0, rng.uniform(-1, -0.2), rng.uniform(0.1, 0.3))
    return vol * (noise(300, 3000) * 0.4 + tr * 0.6)


def grunhidos(vol, f=90):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 3):
        d = rng.uniform(0.4, 0.7)
        t = np.arange(int(d * SR)) / SR
        saw = ((t * f * (1 + 0.2 * np.sin(2 * np.pi * 6 * t))) % 1) * 2 - 1
        s = band(saw * (1 + 0.5 * rng.standard_normal(len(t))), 100, 900) * np.sin(np.pi * t / d)
        place(tr, s, t0, rng.uniform(-0.8, 0.8))
    return vol * norm(reverb(tr, 1.5, 0.6))


def uivo(vol):
    tr = np.zeros((2, N))
    t0 = rng.uniform(0, DUR)
    s = glide(420, 620, 2.6, (1, 0.3, 0.1), curve=0.5, vib=1)
    s = s * np.sin(np.pi * np.arange(len(s)) / len(s))
    place(tr, s, t0, 0.6)
    return vol * norm(reverb(tr, 2.5, 0.7))


def gotas(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 34):
        f = rng.uniform(900, 2400)
        s = glide(f, f * 1.8, 0.05, (1, 0.1))
        place(tr, s, t0, rng.uniform(-0.9, 0.9), rng.uniform(0.3, 1))
    return vol * norm(reverb(tr, 2.8, 0.55, 300, 6000))


def drone(vol, freqs=(55, 82.5, 110)):
    tr = np.zeros((2, N))
    for c in range(2):
        tr[c] = sum(np.sin(2 * np.pi * (f + 0.15 * c) * T) / (k + 1) for k, f in enumerate(freqs))
    return vol * norm(tr) * lfo(3, 0.5, 0.4)


def morcegos(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 10):
        for k in range(rng.integers(2, 5)):
            s = glide(rng.uniform(5500, 7500), rng.uniform(3500, 4500), 0.03, (1,))
            place(tr, s, t0 + k * 0.06, rng.uniform(-1, 1), rng.uniform(0.3, 0.8))
    return vol * norm(reverb(tr, 1.8, 0.5))


def asas(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 5):
        flap = np.zeros(int(0.9 * SR))
        for k in range(8):
            i = int(k * 0.11 * SR)
            flap[i:i + 600] += rng.standard_normal(600) * np.hanning(600)
        place(tr, band(flap, 200, 1500), t0, rng.uniform(-1, 1))
    return vol * norm(reverb(tr, 1.5, 0.5))


def pedras(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 2):
        for k in range(rng.integers(4, 9)):
            n = int(0.04 * SR)
            s = band(rng.standard_normal(n), 300, 3000) * np.exp(-np.arange(n) / (0.01 * SR))
            place(tr, s, t0 + k * rng.uniform(0.05, 0.2), rng.uniform(-1, 1), rng.uniform(0.3, 1))
    return vol * norm(reverb(tr, 2.5, 0.6))


def zumbido_magico(vol):
    tr = np.zeros((2, N))
    for c in range(2):
        tr[c] = sum(np.sin(2 * np.pi * f * (1 + 0.002 * c) * T) * a for f, a in ((110, 1), (164.8, 0.7), (220, 0.5), (277.2, 0.35), (329.6, 0.25)))
    return vol * norm(tr) * lfo(4, 0, 0.5) * lfo(5, 1, 0.3)


def cristais(vol):
    tr = np.zeros((2, N))
    notes = [880, 1046.5, 1318.5, 1568, 1760, 2093]
    for t0 in rng.uniform(0, DUR, 22):
        f = notes[rng.integers(len(notes))]
        place(tr, tone([f, f * 2.01, f * 3.03], [1, 0.3, 0.1], 2.5, 0.9, 0.02), t0, rng.uniform(-0.9, 0.9), rng.uniform(0.3, 1))
    return vol * norm(reverb(tr, 3.0, 0.6, 400, 8000))


def sussurros(vol):
    tr = np.zeros((2, N))
    for _ in range(40):
        d = rng.uniform(0.3, 0.9)
        n = int(d * SR)
        f = rng.uniform(1500, 3500)
        s = band(rng.standard_normal(n), f * 0.8, f * 1.3) * np.sin(np.pi * np.arange(n) / n) ** 2
        place(tr, s, rng.uniform(0, DUR), rng.uniform(-1, 1), rng.uniform(0.3, 1))
    return vol * norm(reverb(tr, 2.0, 0.6)) * lfo(3, 2, 0.6)


def descargas(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 4):
        n = int(0.35 * SR)
        crack = rng.standard_normal(n) * (rng.random(n) > 0.85) * np.exp(-np.arange(n) / (0.12 * SR))
        place(tr, band(crack, 1500, 8000), t0, rng.uniform(-0.8, 0.8))
    return vol * norm(reverb(tr, 1.5, 0.5))


def sapos(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 34):
        f = rng.uniform(170, 330)
        pulsos = rng.integers(2, 6)
        dur = 0.07
        coaxo = np.concatenate([np.concatenate([tone([f, f * 2, f * 3.1], [1, 0.6, 0.25], dur, dur * 0.6),
                                                np.zeros(int(0.035 * SR))]) for _ in range(pulsos)])
        place(tr, coaxo, t0, rng.uniform(-0.9, 0.9), rng.uniform(0.35, 1))
    return vol * norm(reverb(tr, 1.4, 0.35, 120, 2500))


def bolhas(vol):
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 70):
        f0 = rng.uniform(140, 260)
        place(tr, glide(f0, f0 * rng.uniform(1.8, 2.6), rng.uniform(0.05, 0.12), (1, 0.3)), t0, rng.uniform(-0.8, 0.8), rng.uniform(0.3, 1))
    return vol * norm(reverb(tr, 0.8, 0.25, 100, 1800))


def lava(vol):
    """Ronco grave de lava + estalos de crosta e borbulho espesso."""
    tr = np.zeros((2, N))
    base = band(rng.standard_normal(N), 25, 160) * (0.6 + 0.4 * lfo(5))
    tr += np.vstack([base, np.roll(base, SR // 3)])
    for t0 in rng.uniform(0, DUR, 45):
        f0 = rng.uniform(60, 120)
        place(tr, glide(f0, f0 * rng.uniform(1.3, 1.8), rng.uniform(0.12, 0.25), (1, 0.5, 0.2)), t0, rng.uniform(-0.8, 0.8), rng.uniform(0.3, 0.9))
    return vol * norm(reverb(tr, 1.8, 0.3, 40, 900))


def fogo(vol):
    """Crepitar de brasas e tochas (estalos curtos e brilhantes)."""
    tr = np.zeros((2, N))
    chiado = band(rng.standard_normal(N), 900, 5000) * 0.15 * (0.5 + 0.5 * lfo(9, 0.3))
    tr += np.vstack([chiado, np.roll(chiado, SR // 5)])
    for t0 in rng.uniform(0, DUR, 260):
        n = int(rng.uniform(0.002, 0.012) * SR)
        click = rng.standard_normal(n) * np.exp(-np.linspace(0, 6, n))
        place(tr, click, t0, rng.uniform(-0.9, 0.9), rng.uniform(0.2, 1))
    return vol * norm(reverb(tr, 0.6, 0.2, 800, 7000))


def correntes(vol):
    """Correntes de ferro balancando longe (tilintar metalico grave)."""
    tr = np.zeros((2, N))
    for t0 in rng.uniform(0, DUR, 10):
        for k in range(rng.integers(3, 7)):
            f = rng.uniform(380, 720)
            place(tr, tone([f, f * 2.76, f * 5.4], [1, 0.5, 0.25], 0.5, 0.18), t0 + k * rng.uniform(0.08, 0.16), rng.uniform(-0.9, 0.9), rng.uniform(0.3, 0.8))
    return vol * norm(reverb(tr, 2.2, 0.45, 200, 4000))


MAPAS = {
    "ember_fortress": lambda: [lava(0.45), fogo(0.30), vento(0.22, 80, 400), martelo(0.10), correntes(0.12), drone(0.10, (41.2, 61.7, 82.4)),
                               uivo(0.05)],
    "swamp_almas": lambda: [vento(0.18, 90, 450), insetos(0.22), sapos(0.40), bolhas(0.22), riacho(0.06), drone(0.08, (49, 73.5, 98)),
                            sussurros(0.06)],
    "city_valdoria": lambda: [ondas(0.55), agua_cais(0.35), gaivotas(0.42), vento(0.25, 200, 900),
                              rangido(0.14), sino(0.22, 610, 2), conversas(0.16), martelo(0.10), sino(0.10, 98, 1, 5, 600)],
    "city_eldoria": lambda: [fonte(0.42), passaros(0.38), vento(0.22), conversas(0.18), martelo(0.12), sinos_raros(0.16)],
    "forest_boars": lambda: [vento(0.30, 180, 900), rajadas_copas(0.30), folhas(0.14), passaros_camada(0.36, 12),
                             passaros_camada(0.20, 18, longe=True), galho_picapau(0.16), insetos(0.10), riacho(0.18),
                             grunhidos(0.14), uivo(0.03)],
    "bat_cave": lambda: [gotas(0.55), vento(0.22, 60, 300), drone(0.16), morcegos(0.22), asas(0.14), pedras(0.12), riacho(0.08)],
    "arcane_ruins": lambda: [vento(0.30, 120, 600), zumbido_magico(0.22), cristais(0.30), sussurros(0.14), descargas(0.12)],
}


# loudness integrada (ffmpeg ebur128) que cada mapa deve manter; mapas fora daqui usam pico 0.8
ALVO_LUFS = {"city_eldoria": -13.2, "forest_boars": -17.6}
EMENDA = int(0.03 * SR)  # fade curto nas pontas: o loop fecha perto do zero, sem estalo


def lufs(path):
    r = subprocess.run(["ffmpeg", "-nostats", "-i", str(path), "-filter_complex", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r)[-1])


def emenda(mix):
    """gira o loop (circular) para o trecho mais quieto e fecha as pontas em zero"""
    w = int(0.05 * SR)
    e = np.convolve(np.pad((mix ** 2).sum(0), (0, w), mode="wrap"), np.ones(w), "valid")[:N]
    mix = np.roll(mix, -(int(np.argmin(e)) + w // 2), axis=1)
    ramp = np.sin(0.5 * np.pi * np.arange(EMENDA) / EMENDA) ** 2
    mix[:, :EMENDA] *= ramp
    mix[:, -EMENDA:] *= ramp[::-1]
    return mix


def write(name, layers):
    mix = emenda(sum(layers))
    mix = mix / (np.abs(mix).max() + 1e-9) * 0.8
    out = OUT / f"{name}.ogg"
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / f"{name}.wav"
        for _ in range(4):
            pcm = (np.clip(mix, -1, 32767 / 32768).T * 32767).astype("<i2")
            with wave.open(str(wav_path), "wb") as w:
                w.setnchannels(2)
                w.setsampwidth(2)
                w.setframerate(SR)
                w.writeframes(pcm.tobytes())
            # comprimento exato em amostras: o Vorbis nao ganha nem perde frames na emenda
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis", "-q:a", "3",
                            "-af", f"apad=whole_len={N},atrim=end_sample={N}", str(out)], check=True)
            if name not in ALVO_LUFS:
                break
            diff = ALVO_LUFS[name] - lufs(out)
            if abs(diff) <= 0.15:
                break
            mix = mix * 10 ** (diff / 20)
            pk = np.abs(mix).max()
            if pk > 0.97:  # limitador suave so nos picos raros
                mix = np.where(np.abs(mix) > 0.8, np.sign(mix) * (0.8 + 0.17 * np.tanh((np.abs(mix) - 0.8) / 0.17)), mix)
        print(name, out.stat().st_size // 1024, "KB", f"{lufs(out):.1f} LUFS" if name in ALVO_LUFS else "")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or list(MAPAS):
        rng = np.random.default_rng(sum(map(ord, name)))
        write(name, MAPAS[name]())
