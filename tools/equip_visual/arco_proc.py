"""Arco desenhado por codigo (pixel art), encaixado na mao em cada quadro.
Tecnica dos jogos de sprite por camadas: um desenho so do arco + ponto da mao por quadro
(mapa de partes do ChatGPT) + mao por cima do cabo. Nada de pedacos recortados de outros desenhos.
Uso: python3 arco_proc.py   (grava armas/padrao/arma do arqueiro no repo)"""
import os, glob, sys, numpy as np
from PIL import Image
from scipy import ndimage
sys.path.insert(0, '/home/claude/equip_pilot')
import arco_mao, ponte_arco

V = '/home/claude/paradise-rpg-/assets/sprites/equip_visual/arqueiro'
PT = '/home/claude/equip_out/arqueiro/partes'
ANTIGA = '/home/claude/equip_out/arqueiro/orig_ev/armas/padrao/arma'  # so para pegar a aljava
CONTORNO = (52, 27, 14)
MADEIRA_ESC = (120, 64, 30)
MADEIRA = (171, 101, 47)
BRILHO = (222, 158, 88)
COURO = (92, 50, 26)
COURO_CL = (128, 74, 40)
CORDA = (232, 224, 206)
HASTE = (150, 98, 52)
PONTA = (196, 200, 210)
PENA = (245, 245, 240)
L = 46.0   # meio comprimento do arco (px num quadro de 192)
B = 9.0    # quanto o arco curva
R = 4.0    # ponta recurvada


def _pt(cy, cx, u, v, ang):
    a = np.radians(ang)
    ay, ax = np.cos(a), np.sin(a)     # eixo do arco (u)
    py, px = -np.sin(a), np.cos(a)    # perpendicular (v)
    return cy + u * ay + v * py, cx + u * ax + v * px


def _linha(mask, y0, x0, y1, x1):
    n = int(max(abs(y1 - y0), abs(x1 - x0)) * 2) + 2
    for t in np.linspace(0, 1, n):
        y, x = int(round(y0 + (y1 - y0) * t)), int(round(x0 + (x1 - x0) * t))
        if 0 <= y < mask.shape[0] and 0 <= x < mask.shape[1]:
            mask[y, x] = True


def desenha(h, w, cy, cx, ang, lado, puxar=None, flecha=False):
    """arco com o cabo em (cy, cx). ang: inclinacao (graus, 0 = em pe). lado: +1/-1 para onde a barriga do arco aponta
    (eixo v). puxar: (y, x) para onde a corda e puxada (None = corda reta)."""
    madeira = np.zeros((h, w), bool); miolo = np.zeros((h, w), bool); couro = np.zeros((h, w), bool)
    pontas = []
    for u in np.linspace(-L, L, 400):
        t = abs(u) / L
        v = lado * (-B * t * t + R * max(0.0, (t - 0.82) / 0.18) ** 2)
        y, x = _pt(cy, cx, u, v, ang)
        r = 1.6 - 0.7 * t
        yy, xx = int(round(y)), int(round(x))
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                if dy * dy + dx * dx <= r * r + 0.3 and 0 <= yy + dy < h and 0 <= xx + dx < w:
                    madeira[yy + dy, xx + dx] = True
        if 0 <= yy < h and 0 <= xx < w and t < 0.85:
            miolo[yy, xx] = True
        if abs(u) <= 5:
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    if dy * dy + dx * dx <= 5 and 0 <= yy + dy < h and 0 <= xx + dx < w:
                        couro[yy + dy, xx + dx] = True
    for u in (-L, L):
        v = lado * (-B + R)
        pontas.append(_pt(cy, cx, u * 0.99, v, ang))
    corda = np.zeros((h, w), bool)
    if puxar is None:
        _linha(corda, *pontas[0], *pontas[1])
    else:
        _linha(corda, *pontas[0], *puxar); _linha(corda, *puxar, *pontas[1])
    madeira |= couro
    contorno = ndimage.binary_dilation(madeira, structure=np.ones((3, 3))) & ~madeira
    out = np.zeros((h, w, 4), np.uint8)
    out[corda] = CORDA + (255,)
    out[contorno] = CONTORNO + (255,)
    out[madeira] = MADEIRA_ESC + (255,)
    # luz do lado de fora da curva
    luz = madeira & ~couro & np.roll(madeira, 1, 1) & np.roll(madeira, -1, 1)
    out[luz] = MADEIRA + (255,)
    out[miolo & ~couro] = BRILHO + (255,)
    out[couro] = COURO + (255,)
    out[couro & miolo] = COURO_CL + (255,)
    if flecha and puxar is not None:
        # flecha: da corda puxada ate passar o arco, na direcao da barriga
        a = np.radians(ang)
        vy, vx = -np.sin(a) * lado, np.cos(a) * lado
        n0y, n0x = puxar
        comp = abs((cx - n0x) * vx + (cy - n0y) * vy) + 22
        fy, fx = n0y + vy * comp, n0x + vx * comp
        haste = np.zeros((h, w), bool); _linha(haste, n0y, n0x, fy, fx)
        out[haste] = HASTE + (255,)
        for k in range(1, 4):  # ponta
            for s in (-1, 0, 1):
                if abs(s) <= 3 - k:
                    y, x = int(round(fy - vy * k + vx * s)), int(round(fx - vx * k - vy * s))
                    if 0 <= y < h and 0 <= x < w:
                        out[y, x] = PONTA + (255,)
        for k in range(0, 5):  # penas
            for s in (-1, 1):
                y, x = int(round(n0y + vy * k + vx * s)), int(round(n0x + vx * k - vy * s))
                if 0 <= y < h and 0 <= x < w:
                    out[y, x] = PENA + (255,)
    return out


MODELO_ALJAVA = {'back': 'arqueiro_idle_back_3.png', 'front': 'arqueiro_idle_front_4.png', 'left': 'arqueiro_idle_left_1.png'}
_cache = {}


def _pad(a, h):
    if a.shape[0] == h:
        return a
    o = (h - a.shape[0]) // 2
    out = np.zeros((h, h, 4), np.uint8); out[o:o + a.shape[0], o:o + a.shape[1]] = a
    return out


def _pescoco(pt):
    ys, xs = np.nonzero(pt == 1)
    if len(ys) == 0:
        return None
    base = ys >= ys.max() - 3
    return float(ys.max()), float(xs[base].mean())


def _aljava_modelo(d):
    if d not in _cache:
        fn = MODELO_ALJAVA[d]
        a0 = np.asarray(Image.open(f'{ANTIGA}/{fn}').convert('RGBA'))
        _cache[d] = (a0, ponte_arco.aljava(a0), _pescoco(mapa(fn)))
    return _cache[d]


def tronco_cx(pt):
    xs = np.nonzero((pt == 2) | (pt == 5))[1]
    return float(xs.mean()) if len(xs) else pt.shape[1] / 2


def mapa(fn):
    base = fn
    if '_walk_' in fn and fn[-5] in '34':  # quadros 3/4 da caminhada: bracos iguais aos quadros 1/2
        base = fn[:-5] + str(int(fn[-5]) - 2) + '.png'
    p = f'{PT}/{base}'
    return np.asarray(Image.open(p)) if os.path.exists(p) else None


def quadro(fn):
    pele = np.asarray(Image.open(f'{V}/pele/{fn}').convert('RGBA'))
    h, w = pele.shape[:2]
    off = (w - 192) // 2
    pt = mapa(fn)
    out = np.zeros((h, w, 4), np.uint8)
    if pt is None:
        return out
    ptg = np.zeros((h, w), np.uint8); ptg[off:off + 192, off:off + 192] = pt
    # aljava: um desenho limpo por direcao, presa nas costas (anda junto com o pescoco)
    direcao0 = 'front' if '_front' in fn else 'back' if '_back' in fn else 'left'
    if '_death_' in fn and not fn.endswith('_1.png'):
        ant = f'{ANTIGA}/{fn}'
        if os.path.exists(ant):
            a0 = _pad(np.asarray(Image.open(ant).convert('RGBA')), h)
            alj = ponte_arco.aljava(a0)
            out[alj] = a0[alj]
    else:
        tpl, alj_t, nk_t = _aljava_modelo(direcao0)
        nk = _pescoco(pt)
        if nk is not None and nk_t is not None:
            dy, dx = int(round(nk[0] - nk_t[0])), int(round(nk[1] - nk_t[1]))
            ys, xs = np.nonzero(alj_t)
            ny, nx = ys + dy + off, xs + dx + off
            ok = (ny >= 0) & (ny < h) & (nx >= 0) & (nx < w)
            out[ny[ok], nx[ok]] = tpl[ys[ok], xs[ok]]
    maos = [(y + off, x + off) for y, x in arco_mao.maos(pt)]
    cx = tronco_cx(pt) + off
    direcao = 'front' if '_front' in fn else 'back' if '_back' in fn else 'left'
    if '_death_' in fn and not fn.endswith('_1.png'):
        ys, xs = np.nonzero(pele[..., 3] > 40)
        arco = desenha(h, w, ys.max() - 6, xs.mean() + 18, 90, -1)
    elif not maos:
        return out
    else:
        nk = _pescoco(pt)
        altura_ombro = (nk[0] + off + 30) if nk is not None else h
        # so atira com o braco esticado na altura do ombro (mao na cintura = arco abaixado)
        esticada = [m for m in maos if abs(m[1] - cx) > 26 and m[0] < altura_ombro]
        if '_attack_' in fn and esticada:
            gy, gx = max(esticada, key=lambda m: abs(m[1] - cx))
            lado = 1 if gx > cx else -1
            outras = [m for m in maos if m != (gy, gx)]
            puxa = 16  # corda puxada ate perto do rosto, sem atravessar o corpo
            if outras:
                puxa = int(np.clip(abs(gx - outras[0][1]), 12, 24))
            px = gx - lado * puxa
            arco = desenha(h, w, gy, gx, 0, lado, puxar=(gy, px), flecha=True)
        else:
            if direcao == 'front':
                gy, gx = max(maos, key=lambda m: m[1]); lado = 1
            elif direcao == 'back':
                gy, gx = min(maos, key=lambda m: m[1]); lado = -1
            else:
                gy, gx = min(maos, key=lambda m: m[1]); lado = -1
            arco = desenha(h, w, gy, gx, -8 * lado, lado)
        # mao por cima do cabo (dedos fechados em volta do arco)
        yy, xx = np.mgrid[:h, :w]
        mao = (ptg == 4) & ((yy - gy) ** 2 + (xx - gx) ** 2 <= 5 ** 2) & (pele[..., 3] > 40)
        arco[mao] = 0
    m = arco[..., 3] > 0
    out[m] = arco[m]
    return out


if __name__ == '__main__':
    n = 0
    for f in sorted(glob.glob(f'{V}/pele/*.png')):
        fn = os.path.basename(f)
        if any(k in fn for k in ('colher', 'moer', 'martelo', 'machado', 'picareta')):
            continue
        Image.fromarray(quadro(fn)).save(f'{V}/armas/padrao/arma/{fn}', optimize=True)
        n += 1
    print('arcos desenhados:', n)
