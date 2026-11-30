"""Poe o arco na mao do corpo de roupa de baixo: acha onde a mao do desenho (silhueta lisa) segurava o arco,
acha a mao do corpo (mapa de partes: bracos = 4) mais perto, e move so o arco (a aljava fica)."""
import os, numpy as np
from PIL import Image
from scipy import ndimage


def partes_do_quadro(cl, fname, espelhados):
    p = f'/home/claude/equip_out/{cl}/partes/{fname}'
    if not os.path.exists(p):
        return None
    pt = np.asarray(Image.open(p))
    if fname in espelhados:
        xs = np.nonzero((pt == 2) | (pt == 5))[1]
        dx = int(round(2 * xs.mean() - (pt.shape[1] - 1))) if len(xs) else 0
        f = pt[:, ::-1]
        out = np.zeros_like(f)
        if dx >= 0:
            out[:, dx:] = f[:, :f.shape[1] - dx]
        else:
            out[:, :dx] = f[:, -dx:]
        pt = out
    return pt


def maos(pt):
    """centros das maos: ponta de cada braco (pixels do braco mais longe do tronco)."""
    tronco = (pt == 2)
    if not tronco.any():
        return []
    cy, cx = np.argwhere(tronco).mean(0)
    lab, n = ndimage.label(pt == 4)
    res = []
    for i in range(1, n + 1):
        pts = np.argwhere(lab == i)
        if len(pts) < 20:
            continue
        d = np.hypot(pts[:, 0] - cy, pts[:, 1] - cx)
        ponta = pts[d >= np.percentile(d, 85)]
        res.append(ponta.mean(0))
    return res


def arco_na_mao(a, mg, pt):
    """a: RGBA da arma (corpo ja tirado); mg: mascara do corpo liso do desenho; pt: mapa de partes do corpo."""
    if pt is None:
        return a, None
    al = a[..., 3] > 40
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    claro = al & (np.minimum(np.minimum(r, g), b) > 175)
    labc, nc = ndimage.label(claro)
    penas = np.zeros_like(claro)
    for i, sl in enumerate(ndimage.find_objects(labc) if nc else []):  # penas: mancha clara compacta (a corda e uma linha fina)
        c = labc[sl] == i + 1
        if c.sum() >= 15 and c.sum() / c.size > 0.35 and min(c.shape) >= 4:
            penas[sl] |= c
    lab, n = ndimage.label(al, structure=np.ones((3, 3)))
    perto_penas = ndimage.binary_dilation(penas, iterations=3)
    aljava = np.zeros_like(al)
    for i in range(1, n + 1):
        c = lab == i
        if (c & perto_penas).any():
            aljava |= c
    arco = al & ~aljava
    if arco.sum() < 40:
        return a, None
    mao_des = mg & ndimage.binary_dilation(arco, iterations=4)
    if mao_des.sum() < 5:
        return a, None
    h1 = np.argwhere(mao_des).mean(0)
    cand = maos(pt)
    if not cand:
        return a, None
    h2 = min(cand, key=lambda h: np.hypot(*(h - h1)))
    dy, dx = np.round(h2 - h1).astype(int)
    if np.hypot(dy, dx) > 40 or (dy == 0 and dx == 0):
        return a, (0, 0)
    out = a.copy()
    out[arco] = 0
    ys, xs = np.nonzero(arco)
    ny, nx = ys + dy, xs + dx
    ok = (ny >= 0) & (ny < a.shape[0]) & (nx >= 0) & (nx < a.shape[1])
    out[ny[ok], nx[ok]] = a[ys[ok], xs[ok]]
    return out, (int(dy), int(dx))
