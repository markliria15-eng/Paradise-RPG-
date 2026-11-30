"""Folha de referencia (5 colunas x 3 linhas, celulas de 288 px, quadro 192 no meio de uma area 256 com borda 16).
Uso: python3 refs_set.py <classe> <pasta_quadros> <folha> <saida.png> [fundo: verde|magenta|auto]"""
import sys
from PIL import Image
sys.path.insert(0, '/home/claude/equip_pilot')
import refs_folhas
cl, pasta, folha, saida = sys.argv[1:5]
fundo = sys.argv[5] if len(sys.argv) > 5 else 'auto'
if fundo == 'auto':
    fundo = 'magenta' if cl == 'arqueiro' else 'verde'
cor = (255, 0, 255, 255) if fundo == 'magenta' else (0, 255, 0, 255)
rows = refs_folhas.folhas(cl)[folha]
C = 288
img = Image.new('RGBA', (C * 5, C * len(rows)), cor)
for r, row in enumerate(rows):
    for c, f in enumerate(row):
        q = Image.open(f'{pasta}/{f}').convert('RGBA')
        x = c * C + 16 + (256 - q.width) // 2
        y = r * C + 16 + (256 - q.height) // 2
        img.alpha_composite(q, (x, y))
img.convert('RGB').save(saida)
print(saida, img.size)
