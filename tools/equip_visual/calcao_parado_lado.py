"""Conserta o calcao do Guerreiro parado de lado (pele/guerreiro_idle_left*.png e hurt_left_4).

A arte tinha sobras escondidas pela espada antiga: uma faixa vermelha/rosa na frente do
calcao (dedos da outra mao) e, no quadro _1, o calcao coberto por um pedaco de pele.
Com a espada nova na mao essas sobras ficaram a mostra.
  - tira a faixa rosa que fica fora do contorno do calcao;
  - no quadro _1 copia o calcao do quadro _2 (mesma pose, 1 px de respiracao).
Uso: python3 calcao_parado_lado.py [--aplicar]"""
import os, sys
import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(AQUI, '..', '..', 'assets', 'sprites', 'equip_visual', 'guerreiro', 'pele')
NOMES = ['guerreiro_idle_left'] + [f'guerreiro_idle_left_{i}' for i in range(1, 5)]


def rosa(a):
    r, g, b, al = [a[..., i].astype(int) for i in range(4)]
    return (al > 0) & (r > 115) & (r - g > 55) & (b > g - 15)


def limpar_faixa(a, x0=90, x1=101, y0=96, y1=130):
    out = a.copy()
    m = rosa(a)
    m[:y0] = False
    m[y1:] = False
    m[:, x1:] = False
    m[:, :x0] = False
    for y in np.nonzero(m.any(1))[0]:
        xs = np.nonzero(m[y])[0]
        # tudo da borda ate o fim da faixa rosa vira transparente
        x0 = xs.min()
        while x0 > 0 and out[y, x0 - 1, 3] > 0:
            x0 -= 1
        out[y, x0:xs.max() + 1] = 0
    return out


def processar(aplicar):
    imgs = {n: np.asarray(Image.open(f'{P}/{n}.png').convert('RGBA')).copy() for n in NOMES}
    ref = limpar_faixa(imgs['guerreiro_idle_left_2'])
    novos = {}
    for n in NOMES:
        a = limpar_faixa(imgs[n])
        if n == 'guerreiro_idle_left_1':
            dy = -1  # _1 esta 1 px acima do _2
            caixa = (slice(97, 129), slice(86, 113))
            src = np.roll(ref, dy, axis=0)
            a[caixa] = src[caixa]
        novos[n] = a
    # dano de lado (de pe): a mesma faixa rosa na frente do calcao
    n = 'guerreiro_hurt_left_4'
    novos[n] = limpar_faixa(np.asarray(Image.open(f'{P}/{n}.png').convert('RGBA')).copy(), 83, 88, 102, 114)
    for n, a in novos.items():
        if aplicar:
            Image.fromarray(a).save(f'{P}/{n}.png', optimize=True)
        else:
            Image.fromarray(a).save(f'/root/calcao/{n}.png')
    print(len(novos), 'gravados' if aplicar else '(previa em /root/calcao)')


if __name__ == '__main__':
    processar('--aplicar' in sys.argv)
