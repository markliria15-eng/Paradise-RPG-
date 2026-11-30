"""Corta um sprite de lado em pecas para o esqueleto 2D (Fase 6).

Uso: python3 cortar_pecas.py <sprite.png> <pasta_saida> [escala=0.5]
Gera <peca>.png, pecas.json (pivo de cada peca em pixels da peca e posicao do osso
no sprite original, ja na escala) e guia.png (pecas pintadas, para conferir).

Pecas cortadas de um desenho inteiro sao PROVISORIAS: onde uma peca cobria outra
(ex.: o ombro sobre o tronco) o buraco e preenchido por inpainting. Arte nova,
desenhada ja separada, substitui estes PNGs sem mexer no esqueleto."""
import sys, os, json, numpy as np, cv2
from PIL import Image, ImageDraw

src, out = sys.argv[1], sys.argv[2]
ESC = float(sys.argv[3]) if len(sys.argv) > 3 else 0.5
os.makedirs(out, exist_ok=True)
im = np.asarray(Image.open(src).convert('RGBA')).copy()
H, W = im.shape[:2]
alpha = im[..., 3] > 40

# coordenadas do player_guerreiro_art_side.png (833x1077); pivo = onde o osso gira
PECAS = {
    'cabeca': ([(370, 0), (645, 0), (645, 210), (585, 248), (470, 238), (440, 215), (395, 190), (365, 120)], (522, 238)),
    'braco_tras': ([(262, 188), (432, 188), (445, 330), (385, 400), (305, 430), (300, 500), (210, 500), (222, 400), (255, 330)], (345, 282)),
    'antebraco_tras': ([(200, 480), (305, 480), (315, 560), (305, 650), (250, 660), (196, 645), (196, 560)], (255, 500)),
    'arma': ([(148, 562), (198, 572), (288, 688), (272, 718), (215, 692), (38, 1012), (2, 1008), (2, 958), (178, 660), (148, 600)], (238, 628)),
    'braco_frente': ([(558, 198), (662, 228), (668, 405), (602, 428), (556, 385)], (608, 292)),
    'escudo': ([(588, 425), (688, 338), (785, 325), (818, 400), (818, 705), (762, 805), (698, 805), (640, 722), (588, 505)], (640, 470)),
    'coxa_tras': ([(288, 600), (425, 600), (425, 828), (395, 862), (288, 862), (278, 760)], (362, 625)),
    'canela_tras': ([(262, 826), (412, 826), (402, 962), (368, 1072), (240, 1072), (255, 962)], (350, 842)),
    'coxa_frente': ([(538, 600), (682, 600), (692, 858), (558, 862), (538, 760)], (608, 625)),
    'canela_frente': ([(548, 846), (692, 846), (676, 958), (748, 1030), (725, 1072), (556, 1072), (556, 962)], (620, 862)),
}
TRONCO = ([(298, 196), (642, 196), (668, 330), (644, 420), (604, 432), (604, 560), (642, 640), (692, 790), (640, 800),
           (600, 742), (580, 742), (560, 792), (505, 802), (450, 792), (420, 737), (336, 742), (330, 802), (244, 802),
           (258, 700), (298, 600), (298, 480), (258, 330)], (480, 610))
# pecas desenhadas POR CIMA do tronco (o buraco que deixam no tronco e preenchido)
POR_CIMA = ['cabeca', 'braco_tras', 'antebraco_tras', 'arma', 'braco_frente', 'escudo']

def mascara(poli):
    m = Image.new('L', (W, H), 0)
    ImageDraw.Draw(m).polygon(poli, fill=255)
    return np.asarray(m) > 0

def salvar(nome, rgba, mask, pivo):
    a = rgba.copy()
    a[..., 3] = np.where(mask, a[..., 3], 0)
    ys, xs = np.nonzero(a[..., 3] > 0)
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    crop = Image.fromarray(a[y0:y1, x0:x1])
    w, h = max(1, round(crop.width * ESC)), max(1, round(crop.height * ESC))
    crop.resize((w, h), Image.LANCZOS).save(f'{out}/{nome}.png')
    return {'pivo': [round((pivo[0] - x0) * ESC, 2), round((pivo[1] - y0) * ESC, 2)],
            'osso': [round(pivo[0] * ESC, 2), round(pivo[1] * ESC, 2)]}

info = {'fonte': os.path.basename(src), 'escala': ESC, 'pecas': {}}
cima = np.zeros((H, W), bool)
for n, (poli, pivo) in PECAS.items():
    m = mascara(poli) & alpha
    info['pecas'][n] = salvar(n, im, m, pivo)
    if n in POR_CIMA:
        cima |= m
# tronco: tira o que fica por cima e preenche o buraco com as cores ao redor
mt = mascara(TRONCO[0])
furo = (mt & cima).astype(np.uint8) * 255
furo = cv2.dilate(furo, np.ones((5, 5), np.uint8))
furo &= (mt * 255).astype(np.uint8)
# pixels transparentes ganham a cor do pixel opaco mais proximo (senao o inpaint puxa branco)
from scipy import ndimage
idx = ndimage.distance_transform_edt(~alpha, return_distances=False, return_indices=True)
base = np.ascontiguousarray(im[idx[0], idx[1], :3])
furo &= (alpha * 255).astype(np.uint8)
rgb = cv2.inpaint(base, furo, 9, cv2.INPAINT_TELEA)
tr = np.dstack([rgb, im[..., 3]]).astype(np.uint8)
info['pecas']['tronco'] = salvar('tronco', tr, mt & ((tr[..., 3] > 40)), TRONCO[1])
json.dump(info, open(f'{out}/pecas.json', 'w'), indent=1, ensure_ascii=False)

# guia colorido
cores = [(230, 60, 60), (240, 200, 40), (60, 200, 230), (60, 90, 230), (240, 140, 30), (200, 80, 220),
         (80, 220, 120), (40, 140, 80), (160, 220, 60), (120, 60, 160), (250, 250, 250)]
g = Image.new('RGBA', (W, H), (40, 50, 40, 255))
g.alpha_composite(Image.fromarray(im))
ov = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
for (n, (poli, pivo)), c in zip(list(PECAS.items()) + [('tronco', TRONCO)], cores):
    d.polygon(poli, outline=c + (255,), width=4)
    d.ellipse([pivo[0] - 9, pivo[1] - 9, pivo[0] + 9, pivo[1] + 9], fill=c + (255,), outline=(0, 0, 0, 255))
    d.text((pivo[0] + 12, pivo[1] - 6), n, fill=c + (255,))
g.alpha_composite(ov)
g.save(f'{out}/guia.png')
print('ok', len(info['pecas']), 'pecas')
