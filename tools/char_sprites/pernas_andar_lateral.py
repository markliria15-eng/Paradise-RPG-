"""Redesenha as pernas dos quadros 3 e 4 do andar de lado (walk_left) do Guerreiro.

Problema: no desenho original o quadro 3 era copia do 1 e no 4 a mesma perna fazia o
mesmo papel do 2, entao a mesma perna ficava sempre na frente e ele "deslizava".

Como funciona: a perna da frente do quadro 1 (completa, desenhada por cima) vira um
molde com 3 pecas (coxa, canela, pe). Cada perna nova e esse molde girado nas juntas
(quadril, joelho, tornozelo), com rotacao estilo RotSprite para nao serrilhar.
Regra de cor (pedido do Mark): a perna que esta ATRAS fica escura, a da frente clara.
Ordem de desenho pela profundidade: a perna de perto vai por cima.
  quadro 1, 2: originais (perna de perto na frente/apoiada, a de longe passa por tras)
  quadro 3: perna de longe na frente (clara, por baixo), perna de perto atras (escura, POR CIMA)
  quadro 4: perna de longe apoiada (clara, por baixo), perna de perto levantada passando
            na frente (escura, POR CIMA, joelho para a frente, pe para tras)
As mesmas pecas e giros valem para a pele, as pernas de armadura (_base, ouro) e as
mascaras apaga_pernas, entao tudo continua encaixando.
Uso: python3 tools/char_sprites/pernas_andar_lateral.py [--aplicar]
(sem --aplicar grava previas em ~/pernas/previa)."""
import os, sys, math
import numpy as np
from PIL import Image

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'sprites', 'equip_visual')
CLASSE = 'guerreiro'
T = 192
# divisao entre as pernas no quadro 1 (a direita = perna de tras / de longe)
DIVISA = [(124, 112), (119, 128), (116, 140), (113, 155), (112, 192)]
BAINHA = 121          # acima disto e corpo (calcao, cinto, tronco)
QUADRIL = (108.0, 118.0)
JOELHO = (103.0, 146.0)
TORNOZELO = (100.0, 164.0)
CHAO = 181            # sola do pe apoiado
ESCURO_PELE = np.array([0.74, 0.668, 0.627])


def mascara_direita(linha):
    from PIL import ImageDraw
    pts = [(T, 0), (linha[0][0], 0)] + linha + [(linha[-1][0], T), (T, T)]
    m = Image.new('L', (T, T), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return np.asarray(m) > 0


# barra do calcao (x, y) de cada quadro; o punho de tras fica acima de y_punho para x >= x_punho
BAINHA_Q = {1: ([0, 100, 118, 128, T], [121, 121, 132, 125, 125], 131, 127),
            4: ([0, 104, 116, 128, T], [124, 124, 128, 127, 127], 131, 129)}
QUADRIL_Q4 = (114.0, 121.0)


def abaixo_da_bainha(q=1, com_punho=True):
    """pixels abaixo da barra do calcao (e fora do punho que fica atras) no quadro q."""
    bx, by, xp, yp = BAINHA_Q[q]
    xs = np.arange(T)[None, :] * np.ones((T, 1))
    ys = np.arange(T)[:, None] * np.ones((1, T))
    bainha = np.interp(xs, bx, by)
    punho = (xs >= xp) & (ys < yp) & com_punho
    return (ys >= bainha) & ~punho


def pele_mask(a):
    r, g, b, al = [a[..., i].astype(int) for i in range(4)]
    return (al > 0) & (r > 110) & (r - b > 35) & (r - g > 15) & (r - g < 110)


# ---- rotacao estilo RotSprite: aumenta 8x com Scale2x, gira sem suavizar, reduz ----
def scale2x(a):
    h, w = a.shape[:2]
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode='edge')
    E = p[1:-1, 1:-1]; B = p[:-2, 1:-1]; H = p[2:, 1:-1]; D = p[1:-1, :-2]; F = p[1:-1, 2:]
    eq = lambda x, y: np.all(x == y, axis=2)
    c = (~eq(B, H)) & (~eq(D, F))
    e0 = np.where((c & eq(D, B))[..., None], D, E)
    e1 = np.where((c & eq(B, F))[..., None], F, E)
    e2 = np.where((c & eq(D, H))[..., None], D, E)
    e3 = np.where((c & eq(H, F))[..., None], F, E)
    out = np.zeros((h * 2, w * 2, a.shape[2]), a.dtype)
    out[0::2, 0::2] = e0; out[0::2, 1::2] = e1; out[1::2, 0::2] = e2; out[1::2, 1::2] = e3
    return out


def girar(peca, pivo, graus, destino):
    """peca: array RGBA TxT com a peca no lugar original. Gira em torno de pivo (x,y)
    por graus (positivo = anti-horario na tela) e leva o pivo para destino."""
    if not peca[..., 3].any():
        return peca
    g = peca
    for _ in range(3):
        g = scale2x(g)
    k = 8
    im = Image.fromarray(g)
    cx, cy = pivo[0] * k + k / 2, pivo[1] * k + k / 2
    dx, dy = (destino[0] - pivo[0]) * k, (destino[1] - pivo[1]) * k
    im = im.rotate(graus, resample=Image.NEAREST, center=(cx, cy), translate=(dx, dy))
    g = np.asarray(im)
    return g[k // 2::k, k // 2::k].copy()


def compor(base, cima):
    """cima por cima de base (alfa 0/255)."""
    out = base.copy()
    m = cima[..., 3] > 0
    out[m] = cima[m]
    return out


def deslocar(a, dx, dy):
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    ys = slice(max(0, dy), min(h, h + dy)); xs = slice(max(0, dx), min(w, w + dx))
    yo = slice(max(0, -dy), min(h, h - dy)); xo = slice(max(0, -dx), min(w, w - dx))
    out[ys, xs] = a[yo, xo]
    return out


def escurecer(a, fator, so):
    out = a.copy().astype(float)
    out[so, :3] *= fator
    return np.clip(out, 0, 255).astype(np.uint8)


def rot(v, graus):
    r = math.radians(graus)
    # graus positivos = anti-horario na tela (y para baixo): x' = x cos + y sin ; y' = -x sin + y cos
    return (v[0] * math.cos(r) + v[1] * math.sin(r), -v[0] * math.sin(r) + v[1] * math.cos(r))


def angulo_frente(p, q):
    """angulo do segmento p->q em relacao a vertical, positivo = para a frente (x menor)."""
    return math.degrees(math.atan2(p[0] - q[0], q[1] - p[1]))


T0 = angulo_frente(QUADRIL, JOELHO)
S0 = angulo_frente(JOELHO, TORNOZELO)


def pecas_da_perna(img, perna):
    """separa coxa / canela / pe da perna (mascara) num array RGBA."""
    ys = np.arange(T)[:, None] * np.ones((1, T))
    so = perna & (img[..., 3] > 0)
    coxa = np.where((so & (ys < JOELHO[1] + 2))[..., None], img, 0).astype(np.uint8)
    canela = np.where((so & (ys >= JOELHO[1] - 3) & (ys < TORNOZELO[1] + 1))[..., None], img, 0).astype(np.uint8)
    pe = np.where((so & (ys >= TORNOZELO[1] - 2))[..., None], img, 0).astype(np.uint8)
    return coxa, canela, pe


def montar_perna(pecas, quadril, t, s, f):
    """t, s, f: angulos absolutos (da vertical, + para a frente) da coxa, canela e pe."""
    coxa, canela, pe = pecas
    # para a frente = x menor = giro horario na tela = angulo negativo no PIL
    dt, ds, df = -(t - T0), -(s - S0), -(f - S0)
    joelho = (quadril[0] + rot((JOELHO[0] - QUADRIL[0], JOELHO[1] - QUADRIL[1]), dt)[0],
              quadril[1] + rot((JOELHO[0] - QUADRIL[0], JOELHO[1] - QUADRIL[1]), dt)[1])
    v = rot((TORNOZELO[0] - JOELHO[0], TORNOZELO[1] - JOELHO[1]), ds)
    torno = (joelho[0] + v[0], joelho[1] + v[1])
    g_pe = girar(pe, TORNOZELO, df, torno)
    g_can = girar(canela, JOELHO, ds, joelho)
    g_cox = girar(coxa, QUADRIL, dt, quadril)
    return compor(compor(g_pe, g_can), g_cox)


def sola(a):
    ys = np.nonzero(a[..., 3].any(1))[0]
    return ys.max() if len(ys) else 0


def processar(aplicar):
    pasta = os.path.join(RAIZ, CLASSE)
    longe = mascara_direita(DIVISA)
    ys = np.arange(T)[:, None] * np.ones((1, T))
    perto = (~longe) & abaixo_da_bainha()
    longe = longe & abaixo_da_bainha()
    camadas = [('pele', 'pele')]
    for conj in sorted(os.listdir(pasta)):
        for c in ('pernas', 'apaga_pernas'):
            if os.path.exists(os.path.join(pasta, conj, c, f'{CLASSE}_walk_left_1.png')):
                camadas.append((f'{conj}/{c}', c))
    saidas = {}
    for cam, tipo in camadas:
        arq = lambda q: os.path.join(pasta, cam, f'{CLASSE}_walk_left_{q}.png')
        f1 = np.asarray(Image.open(arq(1)).convert('RGBA'))
        f4 = np.asarray(Image.open(arq(4)).convert('RGBA'))
        cp = tipo == 'pele'  # so a pele tem o punho de tras
        pernas_px = (f1[..., 3] > 0) & abaixo_da_bainha(1, cp)
        if tipo == 'pele':
            fator = ESCURO_PELE
        else:
            fator = np.sqrt(ESCURO_PELE) if tipo == 'pernas' else np.ones(3)
        molde = pecas_da_perna(f1, perto & pernas_px)
        corpo1 = np.where((~pernas_px)[..., None], f1, 0).astype(np.uint8)

        def escura(a):
            return escurecer(a, fator, a[..., 3] > 0) if tipo != 'apaga_pernas' else a

        # ---- quadro 3: longe na frente (clara, embaixo); perto atras (escura, em cima)
        frente = montar_perna(molde, QUADRIL, T0, S0, S0)
        tras = escura(montar_perna(molde, QUADRIL, -24, -38, -52))
        so1 = abaixo_da_bainha(1, cp)[..., None]
        q3 = compor(np.where(so1, compor(frente, tras), 0).astype(np.uint8), corpo1)
        # ---- quadro 4: corpo do quadro 4 original (balanco), pernas novas
        dx, dy = -1, 4
        pernas4 = (f4[..., 3] > 0) & abaixo_da_bainha(4, cp)
        corpo4 = np.where((~pernas4)[..., None], f4, 0).astype(np.uint8)
        quad4 = QUADRIL_Q4
        # perna apoiada (longe, clara): joelho levemente dobrado ate o pe tocar o chao
        apoio = None
        for dobra in range(0, 40, 2):
            p = montar_perna(molde, quad4, T0 + dobra / 2, S0 - dobra / 2, 0)
            if sola(p) <= CHAO:
                apoio = p
                break
        apoio = apoio if apoio is not None else p
        if sola(apoio) < CHAO:
            apoio = deslocar(apoio, 0, CHAO - sola(apoio))
        levantada = escura(montar_perna(molde, quad4, 28, -55, -72))
        so4 = abaixo_da_bainha(4, cp)[..., None]
        q4 = compor(np.where(so4, compor(apoio, levantada), 0).astype(np.uint8), corpo4)
        if tipo == 'apaga_pernas':
            # mascara: so o alfa importa
            q3[..., :3] = 255; q4[..., :3] = 255
        saidas[arq(3)] = q3
        saidas[arq(4)] = q4
    destino = None if aplicar else os.path.expanduser('~/pernas/previa')
    for p, a in saidas.items():
        if aplicar:
            Image.fromarray(a).save(p)
        else:
            os.makedirs(destino, exist_ok=True)
            Image.fromarray(a).save(os.path.join(destino, p.split('equip_visual/')[-1].replace('/', '__')))
    print(len(saidas), 'arquivos', 'gravados' if aplicar else 'em ' + destino)
    return saidas


if __name__ == '__main__':
    processar('--aplicar' in sys.argv)
