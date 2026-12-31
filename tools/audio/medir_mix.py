"""Mede a mixagem de uma gravacao do jogo (so le; nao grava nada).

Usa o filtro ebur128 do ffmpeg: integrado (LUFS), LRA, true peak e a curva de
loudness de curto prazo (S, janela de 3 s, a cada 0,1 s).

Salto combate x ambiente: mediana do S nos trechos de luta menos a mediana do S
nos trechos so de ambiente. Os trechos padrao seguem tests/empresa/demo_jurados.gd
(gravacao padrao dos jurados, 30 fps, ~28 s). Tambem mostra o salto por percentis
(P90 - P10 do S acima de -50 LUFS), que nao depende do roteiro.

uso: python tools/audio/medir_mix.py X.wav [--curva]
     python tools/audio/medir_mix.py X.avi        (o ffmpeg le o audio do video)
     --luta 9.5-21 --ambiente 5.5-8.8,24-28       (trechos em segundos, opcional)
"""
import re
import statistics
import subprocess
import sys

# demo_jurados: ~5 s floresta andando (so ambiente + passos), 9,4-21 s luta,
# 21,5 s troca para Eldoria, 23-28 s andando na cidade (so ambiente + passos).
# As janelas S de 3 s olham para tras, por isso os trechos comecam ~2 s depois.
LUTA_PADRAO = [(11.5, 21.0)]
AMBIENTE_PADRAO = [(7.0, 9.0), (25.0, 28.0)]


def _faixas(txt):
    out = []
    for parte in txt.split(","):
        a, b = parte.split("-")
        out.append((float(a), float(b)))
    return out


def medir(path):
    r = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-loglevel", "verbose", "-i", path, "-vn", "-af",
         "ebur128=peak=true:framelog=verbose", "-f", "null", "-"],
        capture_output=True, text=True, errors="replace")
    log = r.stderr
    curva = []
    for m in re.finditer(r"t:\s*([\d.]+)\s+TARGET:.*?M:\s*(-?[\d.inf]+)\s+S:\s*(-?[\d.inf]+)", log):
        try:
            curva.append((float(m.group(1)), float(m.group(2)), float(m.group(3))))
        except ValueError:
            pass
    resumo = log[log.rfind("Summary:"):]
    def pega(rx):
        m = re.search(rx, resumo)
        return float(m.group(1)) if m else float("nan")
    return {
        "I": pega(r"I:\s*(-?[\d.]+) LUFS"),
        "LRA": pega(r"LRA:\s*(-?[\d.]+) LU"),
        "TP": pega(r"Peak:\s*(-?[\d.]+) dBFS"),
        "curva": curva,
    }


def _mediana_s(curva, faixas):
    v = [s for t, _m, s in curva if any(a <= t <= b for a, b in faixas) and s > -70]
    return statistics.median(v) if v else float("nan")


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return 1
    luta, amb, mostrar = LUTA_PADRAO, AMBIENTE_PADRAO, False
    arquivos = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--luta":
            luta = _faixas(args[i + 1]); i += 1
        elif a == "--ambiente":
            amb = _faixas(args[i + 1]); i += 1
        elif a == "--curva":
            mostrar = True
        else:
            arquivos.append(a)
        i += 1
    for path in arquivos:
        r = medir(path)
        c = r["curva"]
        s_luta = _mediana_s(c, luta)
        s_amb = _mediana_s(c, amb)
        s_ok = sorted(s for _t, _m, s in c if s > -50)
        p10 = s_ok[int(len(s_ok) * 0.10)] if s_ok else float("nan")
        p90 = s_ok[int(len(s_ok) * 0.90)] if s_ok else float("nan")
        m_max = max((m for _t, m, _s in c), default=float("nan"))
        print(f"== {path}")
        print(f"  Integrado   {r['I']:6.1f} LUFS")
        print(f"  LRA         {r['LRA']:6.1f} LU")
        print(f"  True peak   {r['TP']:6.1f} dBTP")
        print(f"  M maximo    {m_max:6.1f} LUFS (momentaneo, 400 ms)")
        print(f"  S luta      {s_luta:6.1f} LUFS  (mediana {luta})")
        print(f"  S ambiente  {s_amb:6.1f} LUFS  (mediana {amb})")
        print(f"  Salto luta x ambiente  {s_luta - s_amb:5.1f} LU")
        print(f"  Pico luta (M max) x ambiente  {m_max - s_amb:5.1f} LU")
        print(f"  Salto P90-P10 do S     {p90 - p10:5.1f} LU  (P90 {p90:.1f}, P10 {p10:.1f})")
        if mostrar:
            for t, m, s in c:
                if round(t * 10) % 5 == 0:  # a cada 0,5 s
                    print(f"    t={t:5.1f}  M={m:7.1f}  S={s:7.1f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
