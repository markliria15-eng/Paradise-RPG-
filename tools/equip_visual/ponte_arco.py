"""Fecha o buraco do arco (onde a mao do desenho original segurava) ligando os dois pedacos do arco.
ponte(rgba_array) -> rgba_array. A aljava (pedaco com penas brancas) fica de fora."""
import numpy as np
from scipy import ndimage


def ponte(a, max_gap=30, vezes=3):
    for _ in range(vezes):
        b = _ponte1(a, max_gap)
        if b is a:
            break
        a = b
    return a


def _ponte1(a, max_gap):
    a0 = a
    a = a.copy()
    al = a[..., 3] > 60
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    madeira = al & (r > g) & (g >= b) & (r > 60) & (r < 235)
    claro = al & (np.minimum(np.minimum(r, g), b) > 175)
    labc, nc = ndimage.label(claro)
    penas = np.zeros_like(claro)
    for i, sl in enumerate(ndimage.find_objects(labc) if nc else []):  # penas: mancha clara compacta (a corda e uma linha fina)
        c = labc[sl] == i + 1
        if c.sum() >= 15 and c.sum() / c.size > 0.35 and min(c.shape) >= 4:
            penas[sl] |= c
    lab, n = ndimage.label(madeira, structure=np.ones((3, 3)))
    perto_penas = ndimage.binary_dilation(penas, iterations=3)
    comps = []
    for i in range(1, n + 1):
        c = lab == i
        if c.sum() >= 40 and not (c & perto_penas).any():
            comps.append(c)
    if len(comps) < 2:
        return a0
    melhor = None
    for x in range(len(comps)):
        for y in range(x + 1, len(comps)):
            p1 = np.argwhere(comps[x]); p2 = np.argwhere(comps[y])
            d = ((p1[:, None, :] - p2[None, :, :]) ** 2).sum(-1)
            i, j = np.unravel_index(d.argmin(), d.shape)
            if d[i, j] > 4 and (melhor is None or d[i, j] < melhor[0]):
                melhor = (d[i, j], p1[i], p2[j], comps[x] | comps[y])
    if melhor is None or np.sqrt(melhor[0]) > max_gap:
        return a0
    _, (y0, x0), (y1, x1), ambos = melhor
    cor = np.median(a[ambos][:, :3], axis=0)
    escura = (cor * 0.35).astype(np.uint8)
    n_p = int(max(abs(y1 - y0), abs(x1 - x0))) + 1
    linha = np.zeros(al.shape, bool)
    for t in np.linspace(0, 1, n_p * 2):
        linha[int(round(y0 + (y1 - y0) * t)), int(round(x0 + (x1 - x0) * t))] = True
    # grossura do arco perto das pontas que vao ser ligadas
    dt = ndimage.distance_transform_edt(ambos)
    perto = np.zeros_like(ambos)
    for (yy, xx) in ((y0, x0), (y1, x1)):
        perto[max(0, yy - 8):yy + 9, max(0, xx - 8):xx + 9] = True
    raio = int(np.clip(np.round(np.percentile(dt[ambos & perto], 90)) if (ambos & perto).any() else 2, 1, 3))
    miolo = ndimage.binary_dilation(linha, iterations=raio)
    borda = ndimage.binary_dilation(miolo, iterations=1) & ~miolo & ~al
    a[borda] = list(escura) + [255]
    a[miolo] = list(cor.astype(np.uint8)) + [255]
    return a


def aljava(a):
    """mascara da aljava (pedaco com penas brancas) e da alca/tudo ligado a ela."""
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
    ids = np.unique(lab[ndimage.binary_dilation(penas, iterations=3) & al])
    return np.isin(lab, ids[ids > 0])
