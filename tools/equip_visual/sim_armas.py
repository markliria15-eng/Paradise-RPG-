"""Previa das armas como o jogo compoe: corpo (+conjunto) -> escudo -> arma -> mao por cima.
Uso: python3 sim_armas.py <classe> <saida.png> <conjunto|-> [filtro]"""
import sys, os, glob, numpy as np
from PIL import Image
cl, saida, conj = sys.argv[1:4]
filtro = sys.argv[4].split(',') if len(sys.argv) > 4 else ['idle', 'walk', 'attack', 'hurt']
V = f'/home/claude/markliria15-eng/paradise-rpg-/assets/sprites/equip_visual/{cl}'
fs = sorted(os.path.basename(f) for f in glob.glob(V + '/pele/*.png') if any(k in os.path.basename(f) for k in filtro))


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
    antes = np.asarray(a).copy()
    for l in ('escudo', 'arma'):
        p = f'{V}/armas/padrao/{l}/{f}'
        if os.path.exists(p): a.alpha_composite(Image.open(p).convert('RGBA'))
    pm = f'{V}/armas/mao/{f}'
    if os.path.exists(pm):
        m = np.asarray(Image.open(pm))[..., 3] > 0
        x = np.asarray(a).copy(); x[m] = antes[m]; a = Image.fromarray(x)
    return a


C = 13; R = (len(fs) + C - 1) // C
m = Image.new('RGBA', (140 * C, 150 * R), (200, 190, 160, 255))
for k, f in enumerate(fs):
    m.alpha_composite(comp(f).crop((26, 26, 166, 176)), ((k % C) * 140, (k // C) * 150))
esc = float(os.environ.get('ESC', '1'))
m.resize((int(m.width * esc), int(m.height * esc)), Image.NEAREST).save(saida)
