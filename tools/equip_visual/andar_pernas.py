"""Ciclo de caminhada com as pernas trocando, sem desenho novo.
Frente/costas: quadros 3 e 4 = quadros 1 e 2 com as PERNAS espelhadas (o pe que estava na frente vai para tras).
De lado: quadro 3 = quadro 1 com a cor das pernas trocada (a perna de perto, clara, vai para tras e a de longe, escura, para a frente).
Mexe so nas pernas (pele, calca/botas e a mascara que apaga a perna); tronco, bracos, cabeca e armas ficam iguais.
Uso: python3 andar_pernas.py <classe>   (le de equip_out/<classe>/orig_ev, grava no repo)"""
import sys, os, glob, numpy as np
from PIL import Image
from scipy import ndimage
cl = sys.argv[1]
SRC = f'/home/claude/equip_out/{cl}/orig_ev'
DST = f'/home/claude/paradise-rpg-/assets/sprites/equip_visual/{cl}'
PT = f'/home/claude/equip_out/{cl}/partes'
CAMADAS_PERNA = ('pernas', 'apaga_pernas')


def carrega(p):
    return np.asarray(Image.open(p).convert('RGBA')).copy()


def salva(a, p):
    Image.fromarray(a).save(p, optimize=True)


def eixo(pt):
    xs = np.nonzero((pt == 5) | (pt == 2))[1]
    return float(xs.mean())


def espelha_x(a, cx):
    """espelha a imagem em torno da coluna cx (sem sair do quadro)."""
    h, w = a.shape[:2]
    out = np.zeros_like(a)
    xs = np.arange(w)
    src = np.round(2 * cx - xs).astype(int)
    ok = (src >= 0) & (src < w)
    out[:, xs[ok]] = a[:, src[ok]]
    return out


def pernas_espelhadas(pele, pt, cx):
    perna = pt == 3
    perna_m = espelha_x(perna[..., None].astype(np.uint8), cx)[..., 0] > 0
    m = espelha_x(pele, cx)
    out = pele.copy()
    out[perna] = 0
    out[perna_m] = m[perna_m]
    resto = (pele[..., 3] > 0) & ~perna  # bracos, maos, calcao por cima
    out[resto] = pele[resto]
    return out


def _casa_histograma(vals, alvo):
    """leva cada canal de vals para a distribuicao de alvo (mesma ordem de claro/escuro)."""
    out = np.empty_like(vals)
    for c in range(3):
        v = vals[:, c]; t = np.sort(alvo[:, c])
        ordem = np.argsort(np.argsort(v, kind='stable'), kind='stable')
        q = ordem / max(1, len(v) - 1)
        out[:, c] = t[np.clip(np.round(q * (len(t) - 1)).astype(int), 0, len(t) - 1)]
    return out


def troca_tom(a, cx, y0, trocar=True, escuro=0.8):
    """perna da frente (x < cx) e de tras (x >= cx), abaixo de y0: cada uma fica com as cores da outra
    (a de perto, clara, vai para tras; a de longe, escura, vem para a frente)."""
    al = a[..., 3] > 0
    # as duas pernas separadas: do joelho para baixo elas nao se tocam (componentes); a coxa fica como esta
    abaixo = np.zeros_like(al); abaixo[int(y0):, :] = True
    lab, n = ndimage.label(al & abaixo)
    ys0 = int(y0)
    while n < 2 and ys0 < a.shape[0] - 10:
        ys0 += 2
        abaixo[:ys0, :] = False
        lab, n = ndimage.label(al & abaixo)
    if n < 2:
        return a
    tam = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    dois = np.argsort(tam)[-2:] + 1
    c1, c2 = lab == dois[0], lab == dois[1]
    if np.nonzero(c1)[1].mean() > np.nonzero(c2)[1].mean():
        c1, c2 = c2, c1
    fr, tr = c1, c2
    if fr.sum() < 20 or tr.sum() < 20:
        return a
    # a perna de longe fica mais escura (sem troca de cores): no passo seguinte a de longe e a da frente.
    # Na coxa, acima de onde as pernas se separam, o escuro some aos poucos (sem 'meia' marcada)
    longe = fr if trocar else tr
    perto = tr if trocar else fr
    ids = np.zeros(al.shape, np.int8); ids[longe] = 1; ids[perto] = 2
    idx = ndimage.distance_transform_edt(ids == 0, return_distances=False, return_indices=True)
    lado = ids[idx[0], idx[1]]
    yy = np.arange(a.shape[0])[:, None].repeat(a.shape[1], 1)
    w = np.where(yy >= ys0, 1.0, np.clip(1.0 - (ys0 - yy) / 14.0, 0.0, 1.0))
    w = np.where(al & (lado == 1), w, 0.0)
    out = a.astype(np.float32)
    out[..., :3] *= (1.0 - (1.0 - escuro) * w)[..., None]
    return np.clip(out, 0, 255).astype(np.uint8)


def copia_resto(f_src, f_dst):
    """as outras camadas (tronco, cabeca, capa, armas...) do quadro novo vem do quadro de origem."""
    for pasta in glob.glob(f'{SRC}/**/', recursive=True):
        rel = os.path.relpath(pasta, SRC)
        if rel == 'pele' or os.path.basename(rel) in CAMADAS_PERNA:
            continue
        s_, d_ = f'{pasta}{f_src}', f'{DST}/{rel}/{f_dst}'
        if os.path.exists(s_):
            salva(carrega(s_), d_)
        elif os.path.exists(d_):
            os.remove(d_)


def copia_pernas_faltando(f_src, f_dst):
    for pasta in glob.glob(f'{SRC}/*/'):
        for cam in CAMADAS_PERNA:
            if not os.path.exists(f'{pasta}{cam}/{f_src}'):
                d_ = f'{DST}/{os.path.basename(pasta.rstrip("/"))}/{cam}/{f_dst}'
                if os.path.exists(d_):
                    os.remove(d_)


n = 0
for d in ('front', 'back', 'left'):
    for i_src, i_dst in ((1, 3), (2, 4)):
        f_src = f'{cl}_walk_{d}_{i_src}.png'
        f_dst = f'{cl}_walk_{d}_{i_dst}.png'
        if d == 'left' and i_src == 2:
            continue
        copia_resto(f_src, f_dst)
        copia_pernas_faltando(f_src, f_dst)
        pt = np.asarray(Image.open(f'{PT}/{f_src}'))
        cx = eixo(pt)
        pele = carrega(f'{SRC}/pele/{f_src}')
        if d in ('front', 'back'):
            salva(pernas_espelhadas(pele, pt, cx), f'{DST}/pele/{f_dst}')
            for conj in glob.glob(f'{SRC}/*/'):
                for cam in CAMADAS_PERNA:
                    p = f'{conj}{cam}/{f_src}'
                    if os.path.exists(p):
                        salva(espelha_x(carrega(p), cx), f'{DST}/{os.path.basename(conj.rstrip("/"))}/{cam}/{f_dst}')
            n += 1
        elif i_src == 1:  # de lado: so o passo (o quadro de passagem fica igual)
            ys = np.nonzero(pt == 5)[0]
            y0 = ys.max() if len(ys) else pele.shape[0] * 0.6  # barra do calcao
            perna = pt == 3
            p2 = pele.copy()
            t = troca_tom(np.where(perna[..., None], pele, 0).astype(np.uint8), cx, y0)
            p2[perna] = t[perna]
            salva(p2, f'{DST}/pele/{f_dst}')
            t1 = troca_tom(np.where(perna[..., None], pele, 0).astype(np.uint8), cx, y0, trocar=False)
            p1 = pele.copy(); p1[perna] = t1[perna]
            salva(p1, f'{DST}/pele/{f_src}')
            for conj in glob.glob(f'{SRC}/*/'):
                p = f'{conj}pernas/{f_src}'
                if os.path.exists(p):
                    salva(troca_tom(carrega(p), cx, y0), f'{DST}/{os.path.basename(conj.rstrip("/"))}/pernas/{f_dst}')
                    salva(troca_tom(carrega(p), cx, y0, trocar=False), f'{DST}/{os.path.basename(conj.rstrip("/"))}/pernas/{f_src}')
                p = f'{conj}apaga_pernas/{f_src}'
                if os.path.exists(p):
                    salva(carrega(p), f'{DST}/{os.path.basename(conj.rstrip("/"))}/apaga_pernas/{f_dst}')
            n += 1
print(cl, 'quadros refeitos:', n)
