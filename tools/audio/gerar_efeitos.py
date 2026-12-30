"""Gera os efeitos sonoros curtos do jogo (sintetizados, sem arquivos de terceiros).

uso: python tools/audio/gerar_efeitos.py            (todos)
     python tools/audio/gerar_efeitos.py golpe_1 ... (so os nomes dados)
Grava: assets/audio/sfx/<nome>.wav (mono, 44100 Hz, 16 bits; os de interface antigos ficaram em 22050)
Variantes <nome>_1.._N: o AudioManager sorteia uma delas quando existem.
Nomes usados pelo AudioManager.play_sfx(): golpe, dano, moeda, item, nivel, missao_aceita,
missao_concluida, clique, abrir, casco, chefe_aviso, vitoria, erro.
Vozes de monstro (AudioManager.play_sfx_em, posicional): javali_grunhido_1..3, javali_guincho,
javali_investida, javali_dor_1..2, mob_grunhido, baque_morte_1..3.
Todo efeito sai com fade de 5 ms na entrada e na saida (sem clique).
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
    if m > peak:  # limitador de joelho suave: abaixo de 70% do pico nao mexe, acima tende ao pico sem passar
        # (o antigo tanh(x/pico*1.2)/tanh(1.2) chegava a 1,07 e o clip cortava seco em 0 dBFS)
        k = peak * 0.7
        a = np.abs(x)
        x = np.where(a > k, np.sign(x) * (k + (peak - k) * np.tanh((a - k) / (peak - k))), x)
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


# ---- vozes de monstro (2026-12-29, refeito) ----
# Nada de seno nem parcial parado: a fonte e um trem de pulsos irregular (jitter, shimmer, pulsos
# pulados = sub-harmonico) com ar soprado por cima, passado por formantes que ANDAM durante o som
# (cada variante com o seu caminho). Cascos = baques de ruido + cascalho, sem copias atrasadas (pente).
# Tudo com passa-alta em ~180 Hz (o grave fica para os golpes do heroi).

def caminho(r, d, pontos, ruido=0.0, hz=18):
    """trajetoria suave por pontos (fracao do tempo, valor) + desvio aleatorio lento (sem seno)"""
    n = int(d * SR)
    xs, ys = zip(*pontos)
    base = np.interp(np.linspace(0, 1, n), xs, ys)
    if ruido <= 0:
        return base
    k = max(3, int(d * hz) + 3)
    pts = r.uniform(-1, 1, k)
    return base * (1 + ruido * np.interp(np.linspace(0, k - 1, n), np.arange(k), pts))


def ressoa(x, fc, bw):
    """ressonador de 2 polos com frequencia e largura variando a cada amostra"""
    th = 2 * np.pi * np.asarray(fc) / SR
    rr = np.exp(-np.pi * np.asarray(bw) / SR)
    a1 = 2 * rr * np.cos(th)
    a2 = -rr * rr
    g = (1 - rr) * 2
    y = np.zeros(len(x))
    y1 = y2 = 0.0
    for i in range(len(x)):
        v = g[i] * x[i] + a1[i] * y1 + a2[i] * y2
        y[i] = v
        y2, y1 = y1, v
    return y


def trato(x, forms):
    """forms: lista de (fc[], bw[], ganho); soma em paralelo, como um trato vocal"""
    return sum(ressoa(x, fc, bw) * gn for fc, bw, gn in forms)


def pulsos(r, f0, jitter=0.12, shimmer=0.45, pula=0.12, sub=0.35, ar=0.6, vib=0.0):
    """fonte de garganta: cada pulso tem periodo e forca sorteados; ar soprado preso a cada pulso.
    vib: profundidade do vibrato (fracao; taxa sorteada 5-8 Hz) para a voz ter altura que se ouve"""
    n = len(f0)
    if vib > 0:
        x = np.arange(n) / SR
        f0 = f0 * (1 + vib * np.sin(2 * np.pi * r.uniform(5, 8) * x + r.uniform(0, 6.28)))
    src = np.zeros(n)
    sopro = r.standard_normal(n)
    env_ar = np.zeros(n)
    i, k = 0, 0
    while i < n:
        per = SR / max(f0[i], 20.0) * (1 + jitter * r.standard_normal())
        if r.random() < pula:
            per *= r.uniform(1.5, 2.3)  # pulso falhado (rouquidao)
        per = max(per, 12)
        amp = max(0.1, 1 + shimmer * r.standard_normal()) * ((1 - sub) if k % 2 else 1.0)
        m = int(per)
        w = max(4, int(m * r.uniform(0.25, 0.45)))
        if i + w < n:  # derivada do fluxo: abre devagar, fecha de golpe
            u = np.arange(w) / w
            src[i: i + w] += amp * (np.sin(np.pi * u) * u ** 0.5 - 1.6 * (u > 0.82) * (u - 0.82) / 0.18)
        e = min(m, n - i)  # o ar sai na abertura e some ate o proximo pulso
        env_ar[i: i + e] = np.maximum(env_ar[i: i + e], amp * np.exp(-np.arange(e) / (m * 0.35)))
        i += m
        k += 1
    return src, sopro * env_ar * ar


def silaba(d, at=0.012, cai=0.6, forma=0.7):
    x = np.linspace(0, 1, int(d * SR))
    return np.minimum(x * d / at, 1) * (1 - x) ** cai * (0.6 + 0.4 * np.sin(np.pi * np.minimum(x / forma, 1)) ** 0.5)


def hp(sig, fc=180):
    f = np.fft.rfftfreq(len(sig), 1 / SR)
    return np.fft.irfft(np.fft.rfft(sig) * (1 / (1 + (fc / np.maximum(f, 1)) ** 6)), len(sig))


def ronco_porco(r, d, f0s, f1s, f2s, nasal=0.8, ar=0.4, rouco=0.35, brilho=2000, alto=1.9):
    """'oinc' nasal pulsado: f0s/f1s/f2s = pontos [(fracao, Hz)] proprios de cada variante.
    ciclo 3: f0 x alto (os pontos antigos ficavam em 50-100 Hz e o passa-alta comia a altura),
    menos jitter/pulsos falhados/ar e vibrato leve: tem nota, mas continua rouco (nao e bipe)"""
    f0 = caminho(r, d, f0s, 0.06, 25) * alto
    src, aspi = pulsos(r, f0, jitter=0.05, shimmer=0.3, pula=0.05, sub=rouco * 0.6, ar=ar, vib=0.03)
    f1 = caminho(r, d, f1s, 0.10, 14)
    f2 = caminho(r, d, f2s, 0.08, 12)
    f3 = f2 * r.uniform(1.75, 2.05) * caminho(r, d, [(0, 1), (1, 1)], 0.06, 10)
    n = len(f0)
    ex = src * 0.55 + aspi
    voz = trato(ex, [(np.full(n, 300.0) * caminho(r, d, [(0, 1), (1, 1)], 0.05), np.full(n, 120.0), nasal),  # polo nasal
                     (np.full(n, 1000.0) * caminho(r, d, [(0, 1), (1, 1)], 0.05), np.full(n, 160.0), 0.4 * nasal),  # murmurio nasal do focinho
                     (f1, f1 * 0.35, 1.0), (f2, f2 * 0.22, 0.55), (f3, f3 * 0.18, 0.22)])
    # anti-ressonancia nasal: tira um vale que anda (nao fica parado num ponto)
    vale = ressoa(voz, f1 * 1.9, f1 * 0.5)
    voz = voz - vale * 0.6
    focinho = band(r.standard_normal(n), 1500, 5000) * np.abs(aspi) ** 0.5 * 0.12  # ar raspando no focinho
    voz = band(voz / (np.abs(voz).max() + 1e-9), 1, brilho)  # boca fechada: agudo cai
    return (voz + focinho) * silaba(d, 0.008, 0.5 + r.uniform(0, 0.4))


def bufada(r, d=0.14, lo=900, hi=5500, at=0.004, grave=False):
    """bufada pelo nariz: ruido com uma ressonancia que fecha (o focinho)"""
    n = int(d * SR)
    x = r.standard_normal(n)
    fc = caminho(r, d, [(0, r.uniform(2200, 2900)), (1, r.uniform(1100, 1500))], 0.12, 30) * (0.5 if grave else 1.0)
    s = band(x, lo, hi) * 0.3 + ressoa(x, fc, fc * 0.4) * 1.4
    s = s * np.minimum(np.arange(n) / (at * SR), 1) * np.exp(-np.arange(n) / (d * SR / 3.2))
    s[-int(0.015 * SR):] *= np.linspace(1, 0, int(0.015 * SR)) ** 2  # fecha em zero (sem degrau no fim)
    return s


JAVALI_GRUNHIDO = [  # 3 caminhos diferentes de garganta e boca
    {"seed": 101, "sil": [(0.15, 0.0), (0.16, 0.22)],
     "f0": [[(0, 70), (0.4, 95), (1, 62)], [(0, 88), (1, 58)]],
     "f1": [[(0, 380), (0.5, 620), (1, 430)], [(0, 520), (0.6, 410), (1, 350)]],
     "f2": [[(0, 1250), (0.5, 1050), (1, 1400)], [(0, 980), (1, 1300)]]},
    {"seed": 202, "sil": [(0.30, 0.0)],
     "f0": [[(0, 58), (0.3, 82), (0.7, 74), (1, 50)]],
     "f1": [[(0, 330), (0.35, 560), (0.7, 480), (1, 300)]],
     "f2": [[(0, 900), (0.4, 1500), (1, 1100)]]},
    {"seed": 303, "sil": [(0.09, 0.0), (0.09, 0.13), (0.12, 0.25)],
     "f0": [[(0, 100), (1, 80)], [(0, 92), (1, 70)], [(0, 85), (0.5, 96), (1, 55)]],
     "f1": [[(0, 600), (1, 420)], [(0, 450), (1, 650)], [(0, 560), (0.6, 380), (1, 330)]],
     "f2": [[(0, 1600), (1, 1150)], [(0, 1050), (1, 1450)], [(0, 1350), (1, 950)]]},
]


def javali_grunhido(v):
    """aviso do golpe: bufada + 1 a 3 roncos nasais curtos ('hronc'), cada um com sua boca"""
    p = JAVALI_GRUNHIDO[v]
    r = np.random.default_rng(p["seed"])
    s = bufada(r, 0.1, 500, 3500, grave=True) * 0.3
    for k, (d, at) in enumerate(p["sil"]):
        d = d or 0.11
        s = mix(s, ronco_porco(r, d, p["f0"][k], p["f1"][k], p["f2"][k]) * (1 - 0.15 * k), 0.07 + at)
    return hp(s)


def cascalho(r, d=0.05, graos=9, forca=1.0):
    """pedrinhas e terra espirrando: graos curtos de ruido, cada um com cor e hora sorteadas"""
    s = np.zeros(int(d * SR) + 400)
    for _ in range(graos):
        g = int(r.uniform(0.0008, 0.003) * SR)
        lo = r.uniform(1500, 3500)
        gr = band(r.standard_normal(g + 200), lo, lo * r.uniform(1.8, 2.6))[100: 100 + g] * np.hanning(g)
        s = mix(s, gr * r.uniform(0.3, 1.0) * forca, r.uniform(0, d))
    return s


def casco_terra(r, forca=1.0):
    """um casco batendo na terra: baque de ruido grave-medio + cascalho + poeira"""
    d = 0.09
    n = int(d * SR)
    e = np.minimum(np.arange(n) / (0.0015 * SR), 1) * np.exp(-np.arange(n) / (r.uniform(0.012, 0.02) * SR))
    baque = band(r.standard_normal(n), 200, r.uniform(700, 1100)) * e * 1.4
    po = band(r.standard_normal(n), 700, 3500) * np.exp(-np.arange(n) / (0.03 * SR)) * 0.25
    return mix(mix(baque, po), cascalho(r, 0.045, int(r.integers(6, 12))), r.uniform(0.002, 0.008)) * forca


def javali_guincho():
    """preparacao da investida: bufada, ronco, guincho rasgado subindo e a pata raspando a terra"""
    r = np.random.default_rng(404)
    s = bufada(r, 0.16, 800, 5000, at=0.012) * 0.7  # ciclo 4: abre em 12 ms (subia 0->0,42 em 2 ms)
    s = mix(s, ronco_porco(r, 0.12, [(0, 75), (1, 60)], [(0, 450), (1, 380)], [(0, 1100), (1, 1300)]) * 0.8, 0.1)
    d = 0.5
    f0 = caminho(r, d, [(0, 300), (0.5, 560), (0.8, 640), (1, 520)], 0.05, 30)
    src, aspi = pulsos(r, f0, jitter=0.05, shimmer=0.3, pula=0.04, sub=0.25, ar=0.5, vib=0.025)
    n = len(f0)
    f1 = caminho(r, d, [(0, 700), (0.6, 1100), (1, 900)], 0.08, 16)
    f2 = caminho(r, d, [(0, 1500), (0.5, 2300), (1, 1900)], 0.07, 14)
    g = trato(src * 0.6 + aspi, [(f1, f1 * 0.3, 1.0), (f2, f2 * 0.2, 0.7), (f2 * 1.6, f2 * 0.3, 0.35)])
    g = band(g / (np.abs(g).max() + 1e-9), 1, 4200) + band(r.standard_normal(n), 2500, 6000) * np.abs(aspi) ** 0.5 * 0.1
    x = np.linspace(0, 1, n)
    g *= np.minimum(x / 0.2, 1) * np.minimum((1 - x) / 0.15, 1)
    s = mix(s, g * 0.75, 0.24)
    for k in range(3):  # a pata raspando: arrasto de terra + cascalho
        rd = 0.09 + 0.02 * k
        ras = band(r.standard_normal(int(rd * SR)), 400, 3000) * silaba(rd, 0.01, 1.2) * 0.35
        s = mix(s, mix(ras, cascalho(r, rd, 14, 0.7)), 0.3 + 0.17 * k + r.uniform(-0.02, 0.02))
    return hp(s)


def javali_investida():
    """investida: galope de cascos na terra acelerando, bufos de esforco e o tranco"""
    r = np.random.default_rng(505)
    s = np.zeros(int(0.9 * SR))
    at, passo_s = 0.0, 0.12
    for k in range(7):
        s = mix(s, casco_terra(r, 0.6 + 0.06 * k + r.uniform(-0.1, 0.1)), at)
        if k % 2 == 1:  # bufo de esforco no ritmo da corrida
            s = mix(s, bufada(r, 0.08, 700, 4500) * 0.45, at + 0.02)
        at += passo_s * r.uniform(0.8, 1.15)
        passo_s *= 0.9
    s = mix(s, ronco_porco(r, 0.16, [(0, 90), (1, 70)], [(0, 520), (1, 400)], [(0, 1250), (1, 1000)], ar=0.5) * 0.6, 0.05)
    tranco = mix(casco_terra(r, 1.3), cascalho(r, 0.12, 25, 0.8), 0.005)
    return hp(mix(s, tranco, at))


def javali_dor(v):
    """dor: guincho curto rasgado que quebra e cai; comeca 40 ms depois para nao tapar o impacto.
    ciclo 3: o guincho termina numa cauda exponencial de ~70 ms (antes (1-x)^0.8 cortava seco em
    ~0,23 s) e a bufada final entra em crossfade por cima da cauda"""
    r = np.random.default_rng((606, 707)[v])
    d = (0.24, 0.3)[v]
    cauda = 0.07
    dt = d + cauda * 1.6  # o som continua durante a cauda (a altura so segue caindo)
    q = d / dt

    def pts(lst):  # os caminhos originais ocupam os primeiros d segundos; depois seguem do ultimo valor
        return [(a * q, b) for a, b in lst] + [(1, lst[-1][1] * 0.85)]
    f0 = caminho(r, dt, pts([[(0, 420), (0.15, 720), (0.5, 560), (1, 280)], [(0, 380), (0.25, 600), (0.45, 480), (0.7, 520), (1, 240)]][v]), 0.05, 35)
    src, aspi = pulsos(r, f0, jitter=0.05, shimmer=0.35, pula=0.05, sub=0.3, ar=0.55, vib=0.03)
    n = len(f0)
    f1 = caminho(r, dt, pts([[(0, 1250), (0.3, 850), (0.6, 1100), (1, 600)], [(0, 700), (0.35, 1200), (0.7, 800), (1, 550)]][v]), 0.12, 20)
    f2 = caminho(r, dt, pts([[(0, 2200), (0.4, 1800), (1, 1500)], [(0, 1700), (0.5, 2400), (1, 1600)]][v]), 0.08, 16)
    g = trato(src * 0.5 + aspi, [(f1, f1 * 0.3, 1.0), (f2, f2 * 0.2, 0.65), (f2 * 1.55, f2 * 0.3, 0.3)])
    g = band(g / (np.abs(g).max() + 1e-9), 1, 4500) + band(r.standard_normal(n), 2000, 6000) * np.abs(aspi) ** 0.5 * 0.1
    x = np.arange(n) / SR
    corpo = np.minimum(x / (0.05 * d), 1) * (1 - np.minimum(x / d, 1) * 0.55)  # cai ate 45% em d
    g *= corpo * np.exp(-np.maximum(x - d, 0) / (cauda / 3.0))  # depois de d: cauda exponencial (-26 dB em 70 ms)
    g[-int(0.004 * SR):] *= np.linspace(1, 0, int(0.004 * SR))
    s = mix(np.zeros(int(0.04 * SR)), g, 0.04)
    return hp(mix(s, bufada(r, 0.12, 700, 4000, at=0.04) * 0.26, 0.04 + d * 0.85))  # crossfade: entra em 30 ms sobre a cauda


def mob_grunhido():
    """monstro generico: rosnado grave e rouco, mais fechado e longo que o javali"""
    r = np.random.default_rng(808)
    d = 0.42
    s = ronco_porco(r, d, [(0, 52), (0.4, 66), (1, 44)], [(0, 340), (0.5, 470), (1, 360)],
                    [(0, 820), (0.45, 1050), (1, 760)], nasal=0.4, ar=0.5, rouco=0.5, brilho=1900, alto=1.5)
    return hp(mix(bufada(r, 0.1, 600, 3500) * 0.4, s, 0.03))


def baque_morte(v):
    """corpo caindo na terra (morte com peso, ciclo 4): massa grave de 80-150 Hz que afunda,
    'fump' de terra abafado (ataque mais lento que o impacto, sem estalo agudo) e um pouco de
    cascalho/poeira assentando. Cada variante com seu corpo, peso e hora do cascalho."""
    r = np.random.default_rng((909, 919, 929)[v])
    d = 0.42
    n = int(d * SR)
    x = np.arange(n) / SR
    f0 = r.uniform(135, 155)
    f1 = r.uniform(72, 84)
    f = f1 + (f0 - f1) * np.exp(-x / r.uniform(0.05, 0.08))  # a altura afunda: 150 -> 80 Hz
    ph = 2 * np.pi * np.cumsum(f) / SR
    e = np.minimum(x / 0.006, 1) * np.exp(-x / r.uniform(0.09, 0.12))
    massa = (np.sin(ph) + 0.55 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * e  # 2o/3o harmonico: aparece no celular
    fump = band(r.standard_normal(n), 90, r.uniform(450, 650)) * np.minimum(x / 0.004, 1) * np.exp(-x / 0.035)
    terra = band(r.standard_normal(n), 400, 2200) * np.minimum(x / 0.003, 1) * np.exp(-x / 0.02) * 0.35
    s = massa * 1.0 + fump * 0.9 + terra
    s = mix(s, cascalho(r, 0.09, int(r.integers(8, 14)), 0.35), r.uniform(0.03, 0.05))
    s = mix(s, band(r.standard_normal(int(0.2 * SR)), 600, 3000) * silaba(0.2, 0.03, 1.6) * 0.06, 0.06)  # poeira assentando
    return band(s, 55, 9000)


def fade(x, ms=5.0):
    """entrada/saida de ms (3-5) em todo efeito: 1a/ultima amostra em zero, sem clique de degrau"""
    k = min(int(ms / 1000 * SR), len(x) // 2)
    if k > 0:
        rampa = np.sin(np.linspace(0, np.pi / 2, k)) ** 2
        x = x.copy()
        x[:k] *= rampa
        x[-k:] *= rampa[::-1]
    return x


# nivel de energia por som (dB RMS); os de combate mais altos (celular), passos baixos
RMS = {"golpe": -16, "impacto": -13, "impacto_forte": -12, "morte_javali": -15, "dano": -14,
       "esquiva": -18, "giro": -15, "passo": -24, "chefe_aviso": -15,
       # vozes dos monstros: bem abaixo dos golpes (o combate nao pode engordar)
       # ciclo 3: +1,5 dB (sumiam sob os golpes), o pico continua em PICO_VOZ
       # (medido nos wav do ciclo 2: o limitador antigo inflava o RMS de alguns acima da tabela)
       "javali_grunhido": -17.1, "javali_guincho": -18.1, "javali_investida": -16.8, "javali_dor": -19.4,
       "mob_grunhido": -17.0,
       "baque_morte": -14.0}
PICO = {"baque_morte": 0.87}  # -1,2 dBFS (pedido: pico <= -1 dBFS)
PICO_VOZ = 0.85  # -1,4 dBFS: vozes nunca chegam no limite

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
    # vozes dos monstros (enemy.gd -> AudioManager.play_sfx_em, posicional)
    **{f"javali_grunhido_{v + 1}": (lambda v=v: javali_grunhido(v)) for v in range(3)},
    "javali_guincho": javali_guincho,
    "javali_investida": javali_investida,
    **{f"javali_dor_{v + 1}": (lambda v=v: javali_dor(v)) for v in range(2)},
    "mob_grunhido": mob_grunhido,
    # baque do corpo do javali no chao (enemy.gd::_spawn_death_animation, posicional)
    **{f"baque_morte_{v + 1}": (lambda v=v: baque_morte(v)) for v in range(3)},
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    import sys
    nomes = sys.argv[1:] or list(SFX)
    for name in nomes:
        fn = SFX[name]
        base = name.split("_")[0] if name.startswith("passo") else name.rstrip("_0123456789")
        voz = name.startswith(("javali_", "mob_"))
        x = norm_rms(fn(), RMS[base], PICO_VOZ if voz else PICO.get(base, 0.89)) if base in RMS else norm(fn())
        if voz:
            x = x * min(1.0, PICO_VOZ / (np.abs(x).max() + 1e-9))
        if base in PICO:  # teto proprio (o limitador de norm_rms tende ao pico; aqui garante)
            x = x * min(1.0, PICO[base] / (np.abs(x).max() + 1e-9))
        x = fade(x, 5.0)  # ciclo 4: todos os efeitos abrem e fecham em zero
        x = np.concatenate([x, np.zeros(int(0.02 * SR))])
        with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())  # clip: sem estouro de int16
        print(name, round(len(x) / SR, 2), "s")
