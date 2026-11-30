"""Recorta uma folha do ChatGPT (redesenho de conjunto) em quadros alinhados ao quadro base.
Uso: python3 cortar2.py <folha.png> <nome_folha> <classe> <saida_dir>
nome_folha: andar | parado | ataque | dano | morte | golpes | agachado
Escala unica por folha (busca) + posicao por quadro (busca de IoU com o quadro original)."""
import sys, json, importlib.util, numpy as np
from PIL import Image
from scipy import ndimage
R = '/home/claude/paradise-rpg-'
spec = importlib.util.spec_from_file_location("ri", R + "/tools/itens_arte/recortar_icones.py")
ri = importlib.util.module_from_spec(spec); spec.loader.exec_module(ri)
sys.path.insert(0, '/home/claude/equip_pilot')

src, nome, cl, out = sys.argv[1:5]
import os
PACK = os.environ.get('REF', f'{R}/assets/sprites/player_frames_caminhada_classes/{cl}/frames_192/').rstrip('/') + '/'
D = ['front', 'back', 'left']
if nome == 'andar':
    rows = [[f'{cl}_idle_{d}_1.png'] + [f'{cl}_walk_{d}_{i}.png' for i in range(1, 5)] for d in D]
    C, PAD = 256, 0
else:
    import refs_folhas
    rows = refs_folhas.folhas(cl)[nome]
    C, PAD = 288, 16
fundo = 'magenta' if cl == 'arqueiro' else 'verde'
rgba = ri.tirar_fundo(np.asarray(Image.open(src).convert('RGB')), fundo)
H, W = rgba.shape[:2]
nr = len(rows)
k = W / (C * 5.0)

# celulas limpas (maior bloco + pedacos grandes, ex.: rastro do golpe)
celulas = {}
for r, row in enumerate(rows):
    for c, fname in enumerate(row):
        if c == 0 and nome != 'parado':
            continue  # coluna 1 e so o parado de referencia
        if not os.path.exists(PACK + fname):
            continue
        cell = rgba[int(r * H / nr):int((r + 1) * H / nr), int(c * W / 5):int((c + 1) * W / 5)].copy()
        a = cell[..., 3] > 40
        lab, n = ndimage.label(ndimage.binary_dilation(a, iterations=2))
        if n == 0:
            continue
        sizes = ndimage.sum(a, lab, range(1, n + 1))
        keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s >= sizes.max() * 0.04])
        cell[..., 3] = np.where(keep, cell[..., 3], 0)
        base_im = Image.open(PACK + fname).convert('RGBA')
        celulas[fname] = (Image.fromarray(cell), base_im, np.asarray(base_im)[..., 3] > 40)


def iou_em(cand, ba, x0, y0):
    bh, bw = ba.shape
    sub = np.zeros((bh, bw), bool)
    cy0, cx0 = max(0, y0), max(0, x0)
    cy1, cx1 = min(cand.shape[0], y0 + bh), min(cand.shape[1], x0 + bw)
    if cy1 <= cy0 or cx1 <= cx0:
        return 0.0
    sub[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0] = cand[cy0:cy1, cx0:cx1]
    return (sub & ba).sum() / max(1, (sub | ba).sum())


def encaixa(fname, esc):
    cell, base_im, ba = celulas[fname]
    f = k * esc
    im = cell.resize((round(cell.width / f), round(cell.height / f)), Image.LANCZOS)
    cand = np.asarray(im)[..., 3] > 40
    bh, bw = ba.shape
    # canto do quadro base na celula escalada (escala em torno do centro da celula)
    ox = (im.width - C) / 2 + PAD + (256 - bw) // 2
    oy = (im.height - C) / 2 + PAD + (256 - bh) // 2
    best = (-1.0, 0, 0)
    for dy in range(-21, 22, 3):
        for dx in range(-21, 22, 3):
            v = iou_em(cand, ba, round(ox + dx), round(oy + dy))
            if v > best[0]:
                best = (v, dx, dy)
    _, bdx, bdy = best
    for dy in range(bdy - 2, bdy + 3):
        for dx in range(bdx - 2, bdx + 3):
            v = iou_em(cand, ba, round(ox + dx), round(oy + dy))
            if v > best[0]:
                best = (v, dx, dy)
    v, dx, dy = best
    return v, im, (round(ox + dx), round(oy + dy))


def media(esc, amostra):
    return sum(encaixa(f, esc)[0] for f in amostra) / len(amostra)

nomes = list(celulas)
amostra = nomes[::3] or nomes
melhor = max((media(e / 100, amostra), e / 100) for e in range(80, 121, 4))
e0 = melhor[1]
melhor = max([melhor] + [(media(e0 + d / 100, amostra), e0 + d / 100) for d in (-2, -1, 1, 2)])
esc = melhor[1]
res = {}
for fname in nomes:
    v, im, (x0, y0) = encaixa(fname, esc)
    base_im = celulas[fname][1]
    tela = Image.new('RGBA', base_im.size, (0, 0, 0, 0))
    tela.paste(im, (-x0, -y0), im)
    tela.save(f'{out}/{fname}')
    res[fname] = round(float(v), 3)
json.dump({'escala': esc, 'iou': res}, open(f'{out}/_iou_{nome}.json', 'w'), indent=1)
print(nome, 'escala', esc, 'quadros', len(res), 'iou min', min(res.values()), 'media', round(sum(res.values()) / len(res), 3))
for f, v in res.items():
    if v < 0.8:
        print('  baixo:', f, v)
