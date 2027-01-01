"""Gera os loops do som 3D (Empresa Paradise, ciclo 7), sintetizados aqui, sem arquivos de terceiros.

- assets/audio/ambiente3d/rio_loop.wav  : correnteza do rio (mono, para AudioStreamPlayer3D)
- assets/audio/ambiente3d/vento_loop.wav: vento leve (estereo, volume segue as rajadas da grama)

Todo filtro e feito no dominio da frequencia sobre o loop inteiro (circular) e os eventos
(bolhas) dao a volta no fim: a emenda do loop nao estala. O script mede e imprime o salto
entre a ultima e a primeira amostra (emenda) e o compara com o maior salto dentro do loop.

uso: python3 tools/audio/gerar_som_3d.py
Depende so de numpy e da biblioteca padrao (wave).
"""
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "ambiente3d"
SR = 22050
rng = np.random.default_rng(20270101)


def band(sig, lo, hi, tilt=0.0):
    """passa-faixa suave e circular (o loop continua emendado)"""
    f = np.fft.rfftfreq(len(sig), 1 / SR)
    g = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    if tilt:
        g = g * (np.maximum(f, 20) / 1000.0) ** tilt
    return np.fft.irfft(np.fft.rfft(sig) * g, len(sig))


def norm(x):
    return x / (np.abs(x).max() + 1e-9)


def lfo(t, dur, ciclos, fase=0.0, prof=0.5):
    """oscilador lento com numero inteiro de ciclos no loop (fecha certinho)"""
    return 1 - prof + prof * 0.5 * (1 + np.sin(2 * np.pi * ciclos * t / dur + fase))


def colocar(trilha, som, i0):
    idx = (np.arange(len(som)) + i0) % len(trilha)
    np.add.at(trilha, idx, som)


def rio(dur=9.0):
    n = int(SR * dur)
    t = np.arange(n) / SR
    # corpo da correnteza: ruido grave-medio com ondulacao lenta
    corpo = norm(band(rng.standard_normal(n), 120, 900, tilt=-0.6))
    corpo *= lfo(t, dur, 3, 0.4, 0.35) * lfo(t, dur, 7, 1.9, 0.2)
    # chiado da agua batendo nas pedras (mais agudo, bem mais baixo)
    chiado = norm(band(rng.standard_normal(n), 1500, 5000, tilt=-0.3))
    chiado *= lfo(t, dur, 5, 2.7, 0.5)
    # bolhas/gorgolejos: senos curtos subindo de tom, espalhados pelo loop
    bolhas = np.zeros(n)
    for _ in range(int(dur * 11)):
        d = rng.uniform(0.02, 0.06)
        m = int(SR * d)
        tt = np.arange(m) / SR
        f0 = rng.uniform(380, 1100)
        f = f0 * (1 + 1.6 * tt / d)  # bolha sobe de tom
        fase = 2 * np.pi * np.cumsum(f) / SR
        env = np.sin(np.pi * tt / d) ** 2 * np.exp(-tt / (d * 0.6))
        colocar(bolhas, np.sin(fase) * env * rng.uniform(0.25, 1.0), rng.integers(0, n))
    bolhas = band(bolhas, 250, 2500)
    x = 0.78 * corpo + 0.16 * chiado + 0.30 * norm(bolhas)
    return norm(x) * 10 ** (-3.0 / 20)


def vento(dur=12.0):
    n = int(SR * dur)
    t = np.arange(n) / SR
    canais = []
    for c in range(2):
        base = norm(band(rng.standard_normal(n), 180, 1100, tilt=-0.8))
        assobio = norm(band(rng.standard_normal(n), 600, 1500))
        sopro = lfo(t, dur, 2, c * 0.9, 0.55) * lfo(t, dur, 5, 1.3 + c, 0.25)
        canais.append((0.85 * base + 0.2 * assobio * lfo(t, dur, 3, 2.0 + c, 0.8)) * sopro)
    x = np.stack(canais)
    return x / (np.abs(x).max() + 1e-9) * 10 ** (-4.0 / 20)


def emenda(x):
    """salto na emenda (ultima -> primeira amostra) e maior salto dentro do loop, em dB FS"""
    x = np.atleast_2d(x)
    salto = np.abs(x[:, 0] - x[:, -1]).max()
    dentro = np.abs(np.diff(x, axis=1)).max()
    tipico = np.percentile(np.abs(np.diff(x, axis=1)), 99)
    db = lambda v: 20 * np.log10(max(v, 1e-9))
    return db(salto), db(dentro), db(tipico)


def gravar(caminho, x):
    x = np.atleast_2d(x)
    pcm = np.clip(np.round(x.T * 32767), -32768, 32767).astype("<i2")
    caminho.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(caminho), "wb") as w:
        w.setnchannels(x.shape[0])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


if __name__ == "__main__":
    for nome, sinal in (("rio_loop.wav", rio()), ("vento_loop.wav", vento())):
        caminho = OUT / nome
        gravar(caminho, sinal)
        s, d, p99 = emenda(sinal)
        print(f"{caminho.relative_to(ROOT)}: {sinal.shape[-1] / SR:.1f} s, "
              f"emenda {s:.1f} dBFS (maior salto no loop {d:.1f}, p99 {p99:.1f})")
