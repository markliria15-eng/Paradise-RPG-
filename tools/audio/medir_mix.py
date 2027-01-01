"""Mede a mixagem de uma gravacao (AVI/WAV/OGG) com ffmpeg + numpy.

uso:
  python3 tools/audio/medir_mix.py ARQUIVO [--janela INI-FIM ...] [--eventos LOG] [--emenda LOOP.wav]

Imprime:
- LUFS integrado, pico verdadeiro (ffmpeg ebur128) e volumedetect;
- para cada --janela INI-FIM (segundos): media e maximo do LUFS curto (3 s) e o maximo do momentaneo (0,4 s);
- --eventos LOG: le as linhas "SOM3D passo t=..." do --som-log do Som3D e conta passos por segundo
  separando andando (v < 3 m/s) e correndo; tambem detecta os picos no audio (ataques) para conferir;
- --emenda LOOP.wav: salto entre a ultima e a primeira amostra do loop comparado ao maior salto interno.
"""
import re
import subprocess
import sys
import wave

import numpy as np


def ebur128(caminho):
    r = subprocess.run(["ffmpeg", "-nostats", "-i", caminho, "-vn", "-af", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True)
    txt = r.stderr
    quadros = []
    for m in re.finditer(r"t:\s*([\d.]+)\s+TARGET.*?M:\s*(-?[\d.]+)\s+S:\s*(-?[\d.]+)", txt):
        quadros.append((float(m.group(1)), float(m.group(2)), float(m.group(3))))
    resumo = txt[txt.rfind("Summary:"):]
    i = float(re.search(r"I:\s*(-?[\d.]+) LUFS", resumo).group(1))
    lra = float(re.search(r"LRA:\s*(-?[\d.]+) LU", resumo).group(1))
    pk = re.search(r"True peak:\s*Peak:\s*(-?[\d.]+|-inf) dBFS", resumo, re.S)
    return i, lra, (float(pk.group(1)) if pk else float("nan")), np.array(quadros)


def amostras(caminho, sr=44100):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", caminho, "-vn", "-ac", "1", "-ar", str(sr), "-f", "s16le", "-"],
                       capture_output=True)
    return np.frombuffer(r.stdout, dtype="<i2").astype(np.float64) / 32768.0, sr


def volumedetect(caminho):
    r = subprocess.run(["ffmpeg", "-nostats", "-i", caminho, "-vn", "-af", "volumedetect", "-f", "null", "-"],
                       capture_output=True, text=True)
    media = re.search(r"mean_volume:\s*(-?[\d.]+)", r.stderr)
    maximo = re.search(r"max_volume:\s*(-?[\d.]+)", r.stderr)
    return float(media.group(1)), float(maximo.group(1))


def ataques(x, sr, limiar_db=12.0, intervalo=0.18):
    """instantes em que a energia de 10 ms sobe limiar_db acima da media dos 150 ms anteriores"""
    h = int(sr * 0.01)
    n = len(x) // h
    e = 10 * np.log10(np.maximum((x[: n * h].reshape(n, h) ** 2).mean(axis=1), 1e-12))
    fundo = np.convolve(e, np.ones(15) / 15, mode="full")[:n]
    fundo = np.concatenate([[e[0]] * 15, fundo[:-15]])
    t = []
    for i in range(n):
        if e[i] - fundo[i] > limiar_db and (not t or i * 0.01 - t[-1] > intervalo):
            t.append(i * 0.01)
    return np.array(t)


def main(args):
    caminho = args[0]
    janelas, log, emenda = [], None, None
    i = 1
    while i < len(args):
        if args[i] == "--janela":
            a, b = args[i + 1].split("-")
            janelas.append((float(a), float(b)))
            i += 2
        elif args[i] == "--eventos":
            log = args[i + 1]
            i += 2
        elif args[i] == "--emenda":
            emenda = args[i + 1]
            i += 2
        else:
            i += 1
    if emenda:
        if emenda.endswith(".wav"):
            with wave.open(emenda) as w:
                c = w.getnchannels()
                y = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64).reshape(-1, c).T / 32768
        else:  # ogg/mp3: decodifica com ffmpeg (mono, taxa original)
            y = amostras(emenda, 22050)[0][None, :]
        db = lambda v: 20 * np.log10(max(v, 1e-9))
        print(f"emenda {emenda}: salto {db(np.abs(y[:, 0] - y[:, -1]).max()):.1f} dBFS, "
              f"maior salto interno {db(np.abs(np.diff(y, axis=1)).max()):.1f} dBFS, "
              f"p99 {db(np.percentile(np.abs(np.diff(y, axis=1)), 99)):.1f} dBFS")
        if caminho == emenda:
            return
    integrado, lra, pico, q = ebur128(caminho)
    media, maximo = volumedetect(caminho)
    print(f"{caminho}: integrado {integrado:.1f} LUFS, LRA {lra:.1f} LU, pico verdadeiro {pico:.1f} dBTP, "
          f"volumedetect media {media:.1f} dB / max {maximo:.1f} dB")
    for a, b in janelas:
        sel = q[(q[:, 0] >= a) & (q[:, 0] <= b)]
        s = sel[:, 2][sel[:, 2] > -70]
        m = sel[:, 1][sel[:, 1] > -70]
        if len(s) == 0:
            print(f"  janela {a:.0f}-{b:.0f}s: silencio")
            continue
        print(f"  janela {a:.1f}-{b:.1f}s: curto medio {s.mean():.1f} LUFS (max {s.max():.1f}), "
              f"momentaneo max {m.max():.1f} LUFS")
    if log:
        passos = []
        for linha in open(log, encoding="utf-8", errors="replace"):
            m = re.search(r"SOM3D passo t=([\d.]+) chao=(\w+) arquivo=(\S+) v=([\d.]+)", linha)
            if m:
                passos.append((float(m.group(1)), m.group(2), m.group(3), float(m.group(4))))
        if passos:
            repetidos = sum(1 for a, b in zip(passos, passos[1:]) if a[2] == b[2])
            for nome, filtro in (("andando", lambda v: v < 3.0), ("correndo", lambda v: v >= 3.0)):
                ts = [p[0] for p in passos if filtro(p[3])]
                difs = [b[0] - a[0] for a, b in zip(passos, passos[1:]) if filtro(a[3]) and filtro(b[3])]
                difs = [d for d in difs if d < 1.5]
                if difs:
                    print(f"  passos {nome}: {len(ts)} passos, intervalo medio {np.mean(difs):.3f} s "
                          f"= {1 / np.mean(difs):.2f} passos/s")
            chaos = {}
            for p in passos:
                chaos[p[1]] = chaos.get(p[1], 0) + 1
            print(f"  chao: {chaos}; mesmo arquivo seguido: {repetidos} vez(es)")
        x, sr = amostras(caminho)
        t = ataques(x, sr)
        print(f"  ataques detectados no audio: {len(t)} ({len(t) / (len(x) / sr):.2f}/s)")


if __name__ == "__main__":
    main(sys.argv[1:])
