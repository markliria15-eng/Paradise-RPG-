import sys, os, numpy as np
from PIL import Image
cl, conj, saida = sys.argv[1:4]
V = f'/home/claude/paradise-rpg-/assets/sprites/equip_visual/{cl}'
def comp(f):
    bb = np.asarray(Image.open(V + '/pele/' + f).convert('RGBA')).copy()
    if conj != '-':
        for sub in ('apaga_pernas', 'apaga_tronco', 'apaga_cabeca'):
            p = f'{V}/{conj}/{sub}/{f}'
            if os.path.exists(p): bb[np.asarray(Image.open(p))[..., 3] > 0] = 0
    a = Image.fromarray(bb)
    if conj != '-':
        for sub in ('capa', 'pernas', 'tronco', 'cabeca'):
            p = f'{V}/{conj}/{sub}/{f}'
            if os.path.exists(p): a.alpha_composite(Image.open(p).convert('RGBA'))
    for l in ('escudo', 'arma'):
        p = f'{V}/armas/padrao/{l}/{f}'
        if os.path.exists(p): a.alpha_composite(Image.open(p).convert('RGBA'))
    return a
m = Image.new('RGBA', (130 * 12, 160), (200, 190, 160, 255))
k = 0
for d in ('front', 'back', 'left'):
    for i in (1, 2, 3, 4):
        f = f'{cl}_walk_{d}_{i}.png'
        im = comp(f)
        off = (im.width - 192) // 2
        m.alpha_composite(im.crop((31 + off, 30 + off, 161 + off, 190 + off)), (k * 130, 0)); k += 1
m.save(saida)
