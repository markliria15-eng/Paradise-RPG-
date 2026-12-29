"""Gera os efeitos sonoros curtos do jogo (sintetizados, sem arquivos de terceiros).

uso: python tools/audio/gerar_efeitos.py            (todos)
     python tools/audio/gerar_efeitos.py golpe_1 ... (so os nomes dados)
Grava: assets/audio/sfx/<nome>.wav (mono, 44100 Hz, 16 bits; os de interface antigos ficaram em 22050)
Variantes <nome>_1.._N: o AudioManager sorteia uma delas quando existem.
Nomes usados pelo AudioManager.play_sfx(): golpe, dano, moeda, item, nivel, missao_aceita,
missao_concluida, clique, abrir, casco, chefe_aviso, vitoria, erro.
"""
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets" / "audio" / "sfx"
SR = 44100
rng = np.random.default_rng(11)


def t(d):
    return np.arange(int(d * SR)) / SR


def env(n, a=0.005, d=0.2):
    x = np.arange(n) / SR
    return np.minimum(x / a, 1) * np.exp(-x / d)


def band(sig, lo, hi):
    f = np.fft.rfftfreq(len(sig), 1 / SR)
    g = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    return np.fft.irfft(np.fft.rfft(sig) * g, len(sig))


def tone(f, d, decay=0.2, harm=(1, 0.3, 0.1), a=0.004):
    x = t(d)
    s = sum(h * np.sin(2 * np.pi * f * (k + 1) * x) for k, h in enumerate(harm))
    return s * env(len(x), a, decay)


def glide(f0, f1, d, harm=(1, 0.3)):
    x = t(d)
    f = f0 + (f1 - f0) * x / d
    ph = 2 * np.pi * np.cumsum(f) / SR
    return sum(h * np.sin(ph * (k + 1)) for k, h in enumerate(harm)) * np.sin(np.pi * x / d)


def cat(*parts, gap=0.0):
    out = []
    for p in parts:
        out += [p, np.zeros(int(gap * SR))]
    return np.concatenate(out)


def mix(a, b, at=0.0):
    i = int(at * SR)
    n = max(len(a), i + len(b))
    o = np.zeros(n)
    o[: len(a)] += a
    o[i: i + len(b)] += b
    return o


def norm(x, peak=0.85):
    return x / (np.abs(x).max() + 1e-9) * peak


def norm_rms(x, rms_db=-14.0, peak=0.89):
    """nivela pela energia (som de combate alto no celular), sem passar do pico"""
    r = np.sqrt(np.mean(x ** 2)) + 1e-9
    x = x * (10 ** (rms_db / 20) / r)
    m = np.abs(x).max()
    if m > peak:  # limitador simples: comprime so os picos
        x = np.tanh(x / peak * 1.2) * peak / np.tanh(1.2)
    return x


def noise(d):
    return rng.standard_normal(int(d * SR))


def sweep_band(d, f0, f1, steps=12):
    """ruido com passa-faixa que varre de f0 a f1 (whoosh)"""
    n = int(d * SR)
    out = np.zeros(n)
    edges = np.linspace(0, n, steps + 1).astype(int)
    for i in range(steps):
        a, b = edges[i], edges[i + 1]
        fc = f0 + (f1 - f0) * (i + 0.5) / steps
        seg = band(rng.standard_normal(b - a + 400), fc * 0.6, fc * 1.6)[200:200 + b - a]
        out[a:b] = seg * np.hanning(b - a) ** 0.3
    return out


def drop(f0, f1, d, harm=(1, 0.6, 0.4), decay=None):
    x = t(d)
    f = f1 + (f0 - f1) * np.exp(-x / (d / 3))
    ph = 2 * np.pi * np.cumsum(f) / SR
    e = env(len(x), 0.001, decay or d / 2.5)
    return sum(h * np.sin(ph * (k + 1)) for k, h in enumerate(harm)) * e


def golpe(v):
    d = 0.15 + 0.02 * v
    w = sweep_band(d, 800 + 150 * v, 7000 - 500 * v) * np.sin(np.pi * t(d) / d) ** 1.5
    return mix(w * 0.9, tone(180 + 15 * v, 0.12, 0.04, (1, 0.6, 0.35)) * 0.35, 0.05)


def impacto(forte=False):
    d = 0.24 if forte else 0.16
    corpo = drop(220, 90, d, (1, 0.6, 0.4))
    estalo = band(noise(d), 250, 5000) * env(int(d * SR), 0.001, 0.05)
    s = mix(estalo * 0.9, corpo * 0.8)
    if forte:
        s = mix(s, band(noise(0.06), 2000, 6000) * env(int(0.06 * SR), 0.0005, 0.015) * 0.8)
    return s


def morte_javali():
    x = t(0.25)
    f = 600 - 350 * x / 0.25 + 25 * np.sin(2 * np.pi * 8 * x)
    ph = 2 * np.pi * np.cumsum(f) / SR
    guincho = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sign(np.sin(ph)) * 0.3) * np.sin(np.pi * x / 0.25)
    guincho = guincho + band(noise(0.25), 800, 3000) * 0.25 * np.sin(np.pi * x / 0.25)
    baque = mix(drop(140, 60, 0.22, (1, 0.7, 0.5)), band(noise(0.12), 200, 1500) * env(int(0.12 * SR), 0.002, 0.03) * 0.6)
    return cat(guincho * 0.8, baque)


def passo(tipo, v):
    if tipo == "terra":
        d = 0.05
        s = band(noise(d), 150 + 20 * v, 1200 + 100 * v) * env(int(d * SR), 0.002, 0.018)
        return mix(s, drop(120, 70, 0.05, (1, 0.5)) * 0.3)
    if tipo == "grama":
        d = 0.08
        s = band(noise(d), 1000, 6000) * env(int(d * SR), 0.004, 0.03) * 0.5
        for k in range(4):  # farfalhar
            at = rng.uniform(0, 0.05)
            m = band(noise(0.012), 2000, 7000) * env(int(0.012 * SR), 0.0005, 0.004)
            s = mix(s, m * 0.6, at)
        return mix(s, band(noise(0.04), 150, 900) * env(int(0.04 * SR), 0.002, 0.014) * 0.7)
    if tipo == "pedra":
        clique = band(noise(0.02), 1500, 5000) * env(int(0.02 * SR), 0.0005, 0.005)
        return mix(clique, tone(300 + 25 * v, 0.06, 0.015, (1, 0.4)) * 0.4)
    # agua
    return band(noise(0.16), 300, 3000) * env(int(0.16 * SR), 0.004, 0.05)


# nivel de energia por som (dB RMS); os de combate mais altos (celular), passos baixos
RMS = {"golpe": -16, "impacto": -13, "impacto_forte": -12, "morte_javali": -15, "dano": -14,
       "esquiva": -18, "giro": -15, "passo": -24, "chefe_aviso": -15}

SFX = {
    # espadada (2026-12-29): whoosh de ruido varrendo 800 -> 7000 Hz + corpo de 180 Hz com harmonicos
    # (o antigo tinha 75% da energia abaixo de 150 Hz, que o alto-falante do celular nao toca)
    "golpe": lambda: golpe(0),
    "golpe_1": lambda: golpe(0),
    "golpe_2": lambda: golpe(1),
    "golpe_3": lambda: golpe(2),
    "impacto": lambda: impacto(False),
    "impacto_forte": lambda: impacto(True),
    "morte_javali": morte_javali,
    "esquiva": lambda: sweep_band(0.17, 1200, 6000) * np.sin(np.pi * t(0.17) / 0.17) ** 2,
    "giro": lambda: mix(sweep_band(0.4, 600, 5000, 20) * np.sin(np.pi * t(0.4) / 0.4) * 0.8,
                        drop(150, 60, 0.35, (1, 0.7, 0.5, 0.3)) * 0.7, 0.12),
    **{f"passo_{k}_{v + 1}": (lambda k=k, v=v: passo(k, v)) for k in ("terra", "grama", "pedra", "agua") for v in range(4)},
    "dano": lambda: mix(band(rng.standard_normal(int(0.2 * SR)), 300, 3000) * env(int(0.2 * SR), 0.002, 0.05),
                        glide(380, 170, 0.16, (1, 0.6, 0.4, 0.2)) * 0.6),
    "moeda": lambda: cat(tone(1568, 0.07, 0.05, (1, 0.4, 0.2)), tone(2093, 0.25, 0.12, (1, 0.4, 0.2))),
    "item": lambda: cat(tone(880, 0.07, 0.06), tone(1175, 0.18, 0.1)),
    "nivel": lambda: cat(*[tone(f, 0.11, 0.12, (1, 0.5, 0.25)) for f in (523, 659, 784)], tone(1047, 0.6, 0.35, (1, 0.5, 0.25))),
    "missao_aceita": lambda: cat(tone(659, 0.1, 0.1), tone(988, 0.3, 0.2)),
    "missao_concluida": lambda: cat(tone(784, 0.1, 0.1, (1, 0.5)), tone(988, 0.1, 0.1, (1, 0.5)),
                                    tone(1175, 0.1, 0.1, (1, 0.5)), tone(1568, 0.55, 0.3, (1, 0.5, 0.2))),
    "clique": lambda: tone(1400, 0.04, 0.012, (1,)) * 0.7,
    "abrir": lambda: glide(500, 900, 0.09, (1, 0.2)) * 0.6,
    # casco: dois toques secos de madeira
    "casco": lambda: cat(band(rng.standard_normal(int(0.05 * SR)), 300, 2200) * env(int(0.05 * SR), 0.001, 0.012),
                         band(rng.standard_normal(int(0.05 * SR)), 250, 1800) * env(int(0.05 * SR), 0.001, 0.012) * 0.7, gap=0.07),
    # aviso de golpe de chefe: rugido grave subindo
    # rugido: grave + harmonicos 2..5 e ruido 400-1500 Hz para aparecer no celular
    "chefe_aviso": lambda: (glide(70, 120, 0.55, (1, 0.8, 0.7, 0.6, 0.5)) + band(rng.standard_normal(int(0.55 * SR)), 400, 1500) * 0.5)
                           * np.sin(np.pi * t(0.55) / 0.55),
    "vitoria": lambda: cat(*[tone(f, 0.14, 0.14, (1, 0.6, 0.3)) for f in (392, 523, 659)], tone(784, 0.9, 0.5, (1, 0.6, 0.3))),
    "erro": lambda: cat(tone(220, 0.09, 0.06, (1, 0.6)), tone(165, 0.16, 0.08, (1, 0.6))),
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    import sys
    nomes = sys.argv[1:] or list(SFX)
    for name in nomes:
        fn = SFX[name]
        base = name.split("_")[0] if name.startswith("passo") else name.rstrip("_0123456789")
        x = norm_rms(fn(), RMS[base]) if base in RMS else norm(fn())
        x = np.concatenate([x, np.zeros(int(0.02 * SR))])
        with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((x * 32767).astype("<i2").tobytes())
        print(name, round(len(x) / SR, 2), "s")
