"""Arma inteira + mao fechada por cima (pedido do Mark, 2026-12-08: "o cajado tbm ta com buraco,
tem que fazer a peca inteira e desenhar a mao em cima dele, os dedos em volta; mesma coisa com o
arco e a espada").

Antes, a arma tinha um buraco onde ficava a mao do desenho original (cajado e arco) ou o cabo era
apagado embaixo da mao do corpo (espada): parecia arma quebrada / mao aberta.
Agora, para cada quadro (menos ataque, que tem desenho proprio):
  1. a arma fica inteira: o buraco e fechado copiando a secao do cabo ao longo do eixo da arma;
  2. uma mao fechada (desenho do ChatGPT: tools/equip_visual/mao_modelo.png) e girada no angulo da
     arma, recolorida com a pele do proprio quadro e desenhada POR CIMA do cabo, na pegada.
A mao vai dentro da camada da arma (armas/<material>/arma), entao o jogo nao muda: a camada da arma
ja e a ultima a ser desenhada.

IMPORTANTE: roda sobre a arma ORIGINAL (sem a mao). Para refazer:
  guerreiro: python3 tools/equip_visual/espada_proc.py --aplicar  (regera as espadas inteiras) e depois este;
  maga/arqueiro: volte as armas/<material>/arma/*.png do git (commit 23531659) e depois este.

Uso: python3 tools/equip_visual/mao_na_arma.py <classe> [--aplicar]
  classe: maga_de_fogo | arqueiro | guerreiro
Sem --aplicar grava previa em ~/maos/previa/.
"""
import os, sys, json, math
import numpy as np
from PIL import Image
from scipy import ndimage

R = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
V = R + '/assets/sprites/equip_visual'
MODELO = R + '/tools/equip_visual/mao_modelo.png'
ALTURA_MAO = {'maga_de_fogo': 12.0, 'arqueiro': 11.0, 'guerreiro': 14.0}  # altura do punho no quadro de 192
# no modelo (633x684): o cabo passa por dentro dos dedos dobrados em x=486, no meio deles em y=394;
# o punho inteiro (polegar ate o dedinho) tem ~630 px de altura; o pulso fica a esquerda
ANCORA = (394.0, 486.0)
# ate onde a mao aberta do corpo sai, a partir da pegada, na direcao do corpo (px): o guerreiro
# segura a espada pelo meio da mao, entao o dorso da mao tambem precisa sair
PULSO = {'guerreiro': 9.0}
ALTURA_MODELO = 630.0


def ler(p):
    return np.asarray(Image.open(p).convert('RGBA')).copy()


# ---------------------------------------------------------------- eixo da arma
def aljava_mask(a):
    al = a[..., 3] > 40
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    claro = al & (np.minimum(np.minimum(r, g), b) > 175)
    labc, nc = ndimage.label(claro)
    penas = np.zeros_like(claro)
    for i, sl in enumerate(ndimage.find_objects(labc) if nc else []):
        c = labc[sl] == i + 1
        if c.sum() >= 15 and c.sum() / c.size > 0.35 and min(c.shape) >= 4:
            penas[sl] |= c
    lab, n = ndimage.label(al, structure=np.ones((3, 3)))
    perto = ndimage.binary_dilation(penas, iterations=3)
    alj = np.zeros_like(al)
    for i in range(1, n + 1):
        c = lab == i
        if (c & perto).any():
            alj |= c
    return alj


def ransac_linha(pts, it=500, tol=2.0):
    rng = np.random.default_rng(1)
    best, bn = None, -1
    for _ in range(it):
        i, j = rng.choice(len(pts), 2, replace=False)
        p, q = pts[i], pts[j]
        d = q - p
        L = np.hypot(*d)
        if L < 15:
            continue
        d = d / L
        nrm = np.array([-d[1], d[0]])
        n = (np.abs((pts - p) @ nrm) < tol).sum()
        if n > bn:
            bn, best = n, (p, d)
    p, d = best
    nrm = np.array([-d[1], d[0]])
    ins = pts[np.abs((pts - p) @ nrm) < tol * 1.5]
    c = ins.mean(0)
    d = np.linalg.svd(ins - c)[2][0]
    return c, d


def eixo(a, cl):
    """mascara da peca principal (cabo/arco), centro, direcao (y,x) para a ponta de cima."""
    al = a[..., 3] > 40
    if cl == 'arqueiro':
        al = al & ~aljava_mask(a)
    pts = np.argwhere(al).astype(float)
    if len(pts) < 30:
        return None
    if cl == 'arqueiro':
        r, g, b = [a[..., i].astype(int) for i in range(3)]
        limbo = al & ~(np.minimum(np.minimum(r, g), b) > 175)
        lp = np.argwhere(limbo).astype(float)
        sub = lp[::max(1, len(lp) // 400)]
        D = np.hypot(sub[:, None, 0] - sub[None, :, 0], sub[:, None, 1] - sub[None, :, 1])
        i, j = np.unravel_index(D.argmax(), D.shape)
        p, q = sub[i], sub[j]
        d = (q - p) / np.hypot(*(q - p))
        c = (p + q) / 2
        if d[0] > 0:
            d = -d
    else:
        c, d = ransac_linha(pts)
        tt = (pts - c) @ d
        if (tt < tt.min() + 25).sum() > (tt > tt.max() - 25).sum():
            d = -d  # ponta de cima = lado com mais massa (o orbe)
    return al, c, d


def madeira(a, al):
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    return al & ~(np.minimum(np.minimum(r, g), b) > 175)


def buraco(al, c, d, largura=4.0):
    """maior trecho sem pixel ao longo do eixo (so perto do eixo). Devolve (t0, t1) ou None."""
    pts = np.argwhere(al).astype(float)
    nrm = np.array([-d[1], d[0]])
    perto = pts[np.abs((pts - c) @ nrm) <= largura]
    t = np.round((perto - c) @ d).astype(int)
    if len(t) == 0:
        return None
    occ = np.zeros(t.max() - t.min() + 1, bool)
    occ[t - t.min()] = True
    melhor, run, ini = (0, 0), 0, 0
    for k, v in enumerate(occ):
        if not v:
            if run == 0:
                ini = k
            run += 1
        else:
            if run > melhor[0]:
                melhor = (run, ini)
            run = 0
    if melhor[0] < 3:
        return None
    t0 = t.min() + melhor[1]
    return t0 - 0.5, t0 + melhor[0] - 0.5


# ---------------------------------------------------------------- fechar o buraco
def fechar(a, al, c, d, gap, meia=4):
    """copia a secao do cabo para dentro do buraco, interpolando o deslocamento lateral entre as duas pontas."""
    out = a.copy()
    nrm = np.array([-d[1], d[0]])
    t0, t1 = gap

    def secao(t):
        """pixels (s, cor) da fatia t do cabo e seu centro lateral"""
        res = []
        for s in np.arange(-meia - 2, meia + 2.01, 0.5):
            y, x = c + d * t + nrm * s
            yi, xi = int(round(y)), int(round(x))
            if 0 <= yi < a.shape[0] and 0 <= xi < a.shape[1] and al[yi, xi]:
                res.append((s, a[yi, xi]))
        if not res:
            return None
        ss = np.array([r[0] for r in res])
        return ss.mean(), res

    # fatias boas logo antes e logo depois do buraco
    lo = hi = None
    for k in range(1, 6):
        lo = lo or secao(t0 - k)
        hi = hi or secao(t1 + k)
    if lo is None or hi is None:
        return out, c + d * ((t0 + t1) / 2)
    base = lo if len(lo[1]) >= len(hi[1]) else hi  # a fatia mais cheia vira o molde
    tm = (t0 + t1) / 2
    fm = 0.5
    pegada = c + d * tm + nrm * (lo[0] * (1 - fm) + hi[0] * fm)
    for t in np.arange(t0 - 0.5, t1 + 1.0, 0.5):
        f = (t - t0) / max(1e-6, (t1 - t0))
        centro = lo[0] * (1 - f) + hi[0] * f
        for s, cor in base[1]:
            y, x = c + d * t + nrm * (s - base[0] + centro)
            yi, xi = int(round(y)), int(round(x))
            if 0 <= yi < out.shape[0] and 0 <= xi < out.shape[1] and out[yi, xi, 3] <= 40:
                out[yi, xi] = cor
    return out, pegada


# ---------------------------------------------------------------- a mao
def modelo_mao():
    """mao fechada do ChatGPT: (rgba float, mascara) com o cabo vertical no centro da imagem."""
    m = np.asarray(Image.open(MODELO).convert('RGBA')).astype(np.float32)
    return m


def mascara_pele(a):
    al = a[..., 3] > 40
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    return al & (r > 110) & (r - b > 35) & (r - g > 15) & (r - g < 110)


def tons_pele(pele, cy=None, cx=None):
    """3 tons da pele (sombra, meio, luz), de preferencia da propria mao (perto da pegada)."""
    a = pele
    m = mascara_pele(a)
    if cy is not None:
        yy, xx = np.mgrid[:a.shape[0], :a.shape[1]]
        perto = m & ((yy - cy) ** 2 + (xx - cx) ** 2 <= 14 ** 2)
        if perto.sum() >= 25:
            m = perto
    px = a[m][:, :3].astype(float)
    if len(px) < 20:
        return None
    lum = px @ [0.3, 0.59, 0.11]
    q = np.percentile(lum, [15, 55, 90])
    return [px[np.abs(lum - v) < 12].mean(0) if (np.abs(lum - v) < 12).any() else px.mean(0) for v in q]


def recolorir_mao(m, tons):
    """leva o tom do desenho para a pele do quadro: escala cada canal para o tom medio da pele
    (mantem o contraste e o contorno do desenho)."""
    out = m.copy()
    al = m[..., 3] > 40
    px = m[al][:, :3]
    lum = px @ [0.3, 0.59, 0.11]
    claro_mod = px[lum >= np.percentile(lum, 70)].mean(0)  # parte iluminada do desenho
    alvo = np.array(tons[1]) * 0.97  # tom medio da pele do corpo
    k = alvo / np.maximum(claro_mod, 1.0)
    out[..., :3] = np.clip(m[..., :3] * k, 0, 255)
    return out


def colar_mao(arma, mao_rgba, cy, cx, ang, altura, espelhar):
    """gira a mao (cabo vertical do modelo -> direcao da arma), reduz para `altura` px e cola por cima,
    com o ponto do cabo (ANCORA) exatamente na pegada. espelhar = pulso para a direita."""
    m = np.clip(mao_rgba, 0, 255).astype(np.uint8)
    ay, ax = ANCORA
    if espelhar:
        m = m[:, ::-1]
        ax = m.shape[1] - 1 - ax
    # poe a ancora no centro (girar em volta do centro = girar em volta do cabo)
    h0, w0 = m.shape[:2]
    py, px = int(round(max(ay, h0 - ay))), int(round(max(ax, w0 - ax)))
    tela = np.zeros((2 * py + 1, 2 * px + 1, 4), np.uint8)
    oy, ox = py - int(round(ay)), px - int(round(ax))
    tela[oy:oy + h0, ox:ox + w0] = m
    img = Image.fromarray(tela, 'RGBA')
    escala = altura / ALTURA_MODELO
    K = 6
    grande = img.resize((max(1, round(img.width * escala * K)), max(1, round(img.height * escala * K))), Image.LANCZOS)
    grande = grande.rotate(-ang, resample=Image.BICUBIC, expand=True)
    peq = grande.resize((max(1, round(grande.width / K)), max(1, round(grande.height / K))), Image.LANCZOS)
    p = np.asarray(peq).copy()
    p[..., 3] = np.where(p[..., 3] > 120, 255, 0)
    h, w = p.shape[:2]
    y0, x0 = int(round(cy - h / 2)), int(round(cx - w / 2))
    out = arma.copy()
    for yy in range(h):
        for xx in range(w):
            Y, X = y0 + yy, x0 + xx
            if p[yy, xx, 3] and 0 <= Y < out.shape[0] and 0 <= X < out.shape[1]:
                out[Y, X] = p[yy, xx]
    return out


def lado_do_corpo(pele, cy, cx, ang):
    """True se o corpo fica a direita do cabo (no sentido da mao do modelo) -> espelhar o pulso."""
    al = pele[..., 3] > 40
    ys, xs = np.nonzero(al)
    by, bx = ys.mean() - cy, xs.mean() - cx
    t = math.radians(ang)
    esq = (-math.cos(t), -math.sin(t))  # (x, y) do "lado do pulso" depois de girar
    return (bx * esq[0] + by * esq[1]) < 0


def mao_do_corpo(pele, cy, cx, raio=18, pulso=4.0):
    """a mao aberta do corpo perto da pegada (pele + borda clara + contorno escuro), sem o lado do braco:
    some quando ha arma, e a mao fechada entra no lugar."""
    a = pele
    r0, g0, b0 = [a[..., i].astype(int) for i in range(3)]
    sombra_rosa = (a[..., 3] > 40) & (r0 > 150) & (g0 > 60) & (b0 > 55) & (r0 - g0 > 30)  # pele na sombra
    m = mascara_pele(pele) | sombra_rosa
    yy, xx = np.mgrid[:a.shape[0], :a.shape[1]]
    d2 = (yy - cy) ** 2 + (xx - cx) ** 2
    # so a pele ligada a pegada (nao pega rosto/perna)
    lab, n = ndimage.label(m & (d2 <= raio ** 2))
    if n == 0:
        return np.zeros_like(m)
    perto_pegada = lab[max(0, int(cy) - 4):int(cy) + 5, max(0, int(cx) - 4):int(cx) + 5]
    ids = [k for k in np.unique(perto_pegada) if k]
    if not ids:
        k = lab[(d2 == d2[lab > 0].min()) & (lab > 0)][0]
        ids = [k]
    mao = np.isin(lab, ids)
    ys, xs = np.nonzero(a[..., 3] > 40)
    by, bx = ys.mean() - cy, xs.mean() - cx
    L = max(1e-6, math.hypot(by, bx))
    proj = ((yy - cy) * by + (xx - cx) * bx) / L
    # pele inteira ligada a mao: se for so a mao (braco de armadura, como o guerreiro), sai toda;
    # se o braco e de pele (maga, arqueiro), corta no pulso: o lado do corpo fica
    lab_t, _ = ndimage.label(m)
    ids_t = [k for k in np.unique(lab_t[mao]) if k]
    so_mao = np.isin(lab_t, ids_t)
    if so_mao.sum() <= 160:
        mao = so_mao
        proj = np.full(proj.shape, -1.0)
    else:
        mao &= proj < pulso
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    lum = a[..., :3].astype(float) @ [0.3, 0.59, 0.11]
    borda = ndimage.binary_dilation(mao, iterations=2) & (a[..., 3] > 0) & (proj < pulso + 1)
    # contorno da mao: escuro e quente (a capa verde escura e a roupa nao entram)
    quente = (r > g + 12) & (r >= b - 10)  # aco cinza nao conta
    borda &= ((lum < 95) & quente) | ((r > 140) & (g > 90) & (r > g) & (g > b - 10)) | ((a[..., 3] < 200) & quente)
    # contorno bem escuro colado na mao (qualquer cor) tambem sai
    colado = ndimage.binary_dilation(mao, iterations=1) & (a[..., 3] > 0) & (lum < 60) & (proj < pulso + 1)
    apaga = mao | ((borda | colado) & (d2 <= (raio + 2) ** 2))
    # sobras pequenas soltas (ponta de dedo, contorno) perto da pegada tambem saem
    resto = (a[..., 3] > 0) & ~apaga
    lab2, n2 = ndimage.label(resto, structure=np.ones((3, 3)))
    for k in range(1, n2 + 1):
        c = lab2 == k
        if c.sum() <= 40 and (d2[c].min() <= (raio + 8) ** 2):
            apaga |= c
    return apaga


def remendo(vestido, apaga):
    """onde a mao aberta some mas fica DENTRO do corpo (atras dela a roupa nao foi desenhada),
    pinta com a cor da roupa mais perto, para nao abrir buraco."""
    sobra = (vestido[..., 3] > 40) & ~apaga
    cheio = ndimage.binary_fill_holes(sobra | ~ndimage.binary_dilation(apaga, iterations=1) & (vestido[..., 3] > 40))
    # dentro = apagado e cercado por corpo em pelo menos 3 de 4 direcoes
    dentro = np.zeros_like(apaga)
    ys, xs = np.nonzero(apaga)
    H, W = apaga.shape
    for y, x in zip(ys, xs):
        lados = 0
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            k = 1
            while 0 <= y + dy * k < H and 0 <= x + dx * k < W and k <= 12:
                if sobra[y + dy * k, x + dx * k]:
                    lados += 1
                    break
                if not apaga[y + dy * k, x + dx * k]:
                    break
                k += 1
        dentro[y, x] = lados >= 3
    if not dentro.any():
        return None
    _, idx = ndimage.distance_transform_edt(~sobra, return_indices=True)
    out = np.zeros_like(vestido)
    yy, xx = idx[0][dentro], idx[1][dentro]
    out[dentro] = vestido[yy, xx]
    out[dentro, 3] = 255
    return out


def corpo_vestido(cl, n):
    """pele + armadura de sempre (_base), como o jogo monta antes da arma: a mao aberta pode estar
    desenhada em parte na camada da roupa."""
    out = Image.fromarray(ler(f'{V}/{cl}/pele/{n}.png'))
    base = f'{V}/{cl}/_base'
    a = np.asarray(out).copy()
    for m in ('apaga_pernas', 'apaga_tronco', 'apaga_cabeca'):
        p = f'{base}/{m}/{n}.png'
        if os.path.exists(p):
            a[np.asarray(Image.open(p).convert('RGBA'))[..., 3] > 0] = 0
    out = Image.fromarray(a)
    for c in ('capa', 'pernas', 'tronco', 'cabeca'):
        p = f'{base}/{c}/{n}.png'
        if os.path.exists(p):
            out.alpha_composite(Image.open(p).convert('RGBA'))
    return np.asarray(out).copy()


def angulo(d):
    """graus para girar um cabo vertical (ponta para cima) ate a direcao d=(y,x)."""
    return math.degrees(math.atan2(d[1], -d[0]))


# ---------------------------------------------------------------- por classe
def quadros(cl):
    return sorted(f[:-4] for f in os.listdir(f'{V}/{cl}/armas/padrao/arma')
                  if f.endswith('.png') and '_attack_' not in f)


def processar(cl, aplicar):
    mao_mod = modelo_mao()
    mats = sorted(x for x in os.listdir(f'{V}/{cl}/armas') if os.path.isdir(f'{V}/{cl}/armas/{x}/arma'))
    usado = {}
    saida = {}
    espada = json.load(open(os.path.expanduser('~/espada/usado.json'))) if cl == 'guerreiro' else {}
    for n in quadros(cl):
        pele = ler(f'{V}/{cl}/pele/{n}.png')
        apaga = None
        patch = None
        for mat in mats:
            p = f'{V}/{cl}/armas/{mat}/arma/{n}.png'
            if not os.path.exists(p):
                continue
            a = ler(p)
            if cl == 'guerreiro':
                if n not in espada:
                    continue
                cy, cx, ang = espada[n]
                ang = 180.0 - ang  # espada: 0 = ponta para baixo, + = ponta para a direita; o polegar fica do lado da lamina
                inteira = a  # a espada ja vem inteira (espada_proc.py sem apagar o cabo)
                tem_mao = n in json.load(open(R + '/tools/equip_visual/espada_maos.json'))
                if tem_mao and '_death_' not in n:
                    # o punho vai no meio da mao do corpo (e a espada vai junto), nao na beirada dela
                    vest = corpo_vestido(cl, n)
                    sk = mascara_pele(vest)
                    yy, xx = np.mgrid[:sk.shape[0], :sk.shape[1]]
                    perto = sk & ((yy - cy) ** 2 + (xx - cx) ** 2 <= 9 ** 2)
                    if perto.sum() >= 15:
                        hy, hx = np.argwhere(perto).mean(0)
                        dy, dx = int(round(hy - cy)), int(round(hx - cx))
                        if dy or dx:
                            mov = np.zeros_like(inteira)
                            H, W = inteira.shape[:2]
                            mov[max(0, dy):H + min(0, dy), max(0, dx):W + min(0, dx)] = \
                                inteira[max(0, -dy):H - max(0, dy), max(0, -dx):W - max(0, dx)]
                            inteira = mov
                            cy, cx = cy + dy, cx + dx
            else:
                e = eixo(a, cl)
                if e is None:
                    continue
                al, c, d = e
                comp = np.ptp(np.argwhere(al) @ d)
                arco = cl == 'arqueiro'
                g = buraco(madeira(a, al) if arco else al, c, d, 14.0 if arco else 4.0)
                if g is None or comp < 80:
                    continue  # arma caida no chao (morte) ou meio escondida: fica como esta
                if arco:
                    # so a madeira do arco e copiada (a corda passa por fora da mao)
                    inteira, pg = fechar(a, madeira(a, al), c, d, g, meia=14)
                else:
                    inteira, pg = fechar(a, al, c, d, g)
                cy, cx = pg
                ang = angulo(d)
                tem_mao = True
            usado[n] = [round(float(cy), 1), round(float(cx), 1), round(float(ang), 1)]
            tons = tons_pele(pele)  # mesmo tom em todos os quadros (a mao nao pisca)
            if '_death_' in n:
                tem_mao = False  # caindo: larga a arma (fica inteira, sem mao)
            if tem_mao and tons is not None:
                mao = recolorir_mao(mao_mod, tons)
                espelho = lado_do_corpo(pele, cy, cx, ang)
                if apaga is None:
                    vest = corpo_vestido(cl, n)
                    apaga = mao_do_corpo(vest, cy, cx, pulso=PULSO.get(cl, 4.0))
                    # do lado do braco, so sai o que o punho cobre: o resto vira o pulso ligando o punho ao braco
                    punho = colar_mao(np.zeros_like(a), mao, cy, cx, ang, ALTURA_MAO[cl], espelho)[..., 3] > 0
                    ys, xs = np.nonzero(vest[..., 3] > 40)
                    by, bx = ys.mean() - cy, xs.mean() - cx
                    L = max(1e-6, math.hypot(by, bx))
                    yy, xx = np.mgrid[:a.shape[0], :a.shape[1]]
                    lado_braco = ((yy - cy) * by + (xx - cx) * bx) / L >= 0
                    apaga &= ~lado_braco | ndimage.binary_dilation(punho, iterations=1)
                    # o que fica DENTRO do corpo (atras da mao nao ha desenho de roupa/pele) nao sai:
                    # o jogo monta o heroi com ou sem armadura, entao nao da para remendar com cor fixa
                    dentro = remendo(vest, apaga)
                    if dentro is not None:
                        apaga &= ~((dentro[..., 3] > 0) & ~ndimage.binary_dilation(punho, iterations=1))
                inteira = colar_mao(inteira, mao, cy, cx, ang, ALTURA_MAO[cl], espelho)
            saida[p] = inteira
        if apaga is not None and apaga.any():
            mk = np.zeros(pele.shape, np.uint8)
            mk[apaga] = 255
            saida[f'{V}/{cl}/mao_arma_apaga/{n}.png'] = mk
    for p, a in saida.items():
        if aplicar:
            os.makedirs(os.path.dirname(p), exist_ok=True)
            Image.fromarray(a).save(p, optimize=True)
        else:
            dd = os.path.expanduser(f'~/maos/previa/{cl}')
            os.makedirs(dd, exist_ok=True)
            nome = p.split('/armas/')[-1] if '/armas/' in p else 'apaga__' + os.path.basename(p)
            Image.fromarray(a).save(os.path.join(dd, nome.replace('/', '__')))
    json.dump(usado, open(os.path.expanduser(f'~/maos/usado_{cl}.json'), 'w'), indent=0)
    print(cl, len(saida), 'arquivos', 'gravados' if aplicar else '(previa)')


if __name__ == '__main__':
    processar(sys.argv[1], '--aplicar' in sys.argv)
