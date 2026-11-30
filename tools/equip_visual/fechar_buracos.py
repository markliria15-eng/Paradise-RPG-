"""Tira os 'buracos' finos que sobravam em volta das maos, bracos e da capa.
A mascara apaga_<parte> apaga a pele que a peca substitui; onde a pele apagada nao fica coberta pela peca
e esta colada nela (ate 3 px), aparecia o chao: uma linha clara em volta da mao/luva e furos na capa.
Aqui esses pixels viram parte da peca, com a cor do pixel da peca mais perto.
Uso: python3 fechar_buracos.py <classe>"""
import sys, os, glob, numpy as np
from PIL import Image
from scipy import ndimage
cl = sys.argv[1]
V = f'/home/claude/paradise-rpg-/assets/sprites/equip_visual/{cl}'
SLOTS = {'apaga_tronco': ('tronco', 'capa'), 'apaga_pernas': ('pernas',), 'apaga_cabeca': ('cabeca',)}
LARG = 8
n_px = n_q = 0
for conj in [d for d in glob.glob(f'{V}/*/') if os.path.isdir(d + 'apaga_tronco') or os.path.isdir(d + 'apaga_pernas')]:
    for mascara, camadas in SLOTS.items():
        for mf in glob.glob(f'{conj}{mascara}/*.png'):
            fn = os.path.basename(mf)
            pele_p = f'{V}/pele/{fn}'
            if not os.path.exists(pele_p):
                continue
            pele = np.asarray(Image.open(pele_p).convert('RGBA'))[..., 3] > 40
            apaga = np.asarray(Image.open(mf).convert('RGBA'))[..., 3] > 0
            imgs = {}
            for c in camadas:
                p = f'{conj}{c}/{fn}'
                if os.path.exists(p):
                    imgs[c] = np.asarray(Image.open(p).convert('RGBA')).copy()
            if not imgs:
                continue
            cobre = np.zeros_like(pele)
            for a in imgs.values():
                cobre |= a[..., 3] > 40
            buraco = apaga & pele & ~cobre
            if not buraco.any():
                continue
            d, idx = ndimage.distance_transform_edt(~cobre, return_indices=True)
            fino = buraco & (d <= LARG)
            if not fino.any():
                continue
            ys, xs = np.nonzero(fino)
            sy, sx = idx[0][ys, xs], idx[1][ys, xs]
            for c, a in imgs.items():
                dono = a[sy, sx, 3] > 40
                a[ys[dono], xs[dono]] = a[sy[dono], sx[dono]]
                a[ys[dono], xs[dono], 3] = 255
                Image.fromarray(a).save(f'{conj}{c}/{fn}', optimize=True)
            n_px += int(fino.sum()); n_q += 1
print(cl, 'quadros remendados:', n_q, 'pixels:', n_px)
