"""Remove "lascas" dos quadros de monstros: pedacos pequenos do quadro vizinho que ficaram
grudados na borda quando a folha foi recortada (ex.: espectro_arcano/fly_*, golem_pedra/walk_*).

Regra: num quadro, cada pedaco solto (pixels visiveis ligados entre si) com menos de 6% dos
pixels visiveis e a mais de 6 px do corpo e apagado (o recorte deixou ele ali, longe do corpo). O corpo do monstro (maior pedaco)
nunca e mexido. Sem --aplicar so lista o que mudaria.

uso: python3 tools/mob_sprites/limpar_lascas.py [--aplicar] [pasta_dos_mobs]
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

APLICAR = "--aplicar" in sys.argv
args = [a for a in sys.argv[1:] if not a.startswith("--")]
RAIZ = args[0] if args else "assets/sprites/mobs"
LIMITE = 0.06
IGNORAR = ["cinzeiro_errante", "tita_cristal"]

mudados = 0
for pasta, _, arquivos in os.walk(RAIZ):
    if "visuais" in pasta or "generated_strips" in pasta:
        continue
    # brasas de cinza e estilhacos de cristal sao parte da arte (pedacos soltos de proposito)
    if any(m in pasta for m in IGNORAR):
        continue
    for nome in sorted(arquivos):
        if not nome.endswith(".png") or "reference" in nome:
            continue
        caminho = os.path.join(pasta, nome)
        img = Image.open(caminho)
        if img.mode != "RGBA":
            continue
        a = np.array(img)
        vis = a[:, :, 3] > 20
        total = int(vis.sum())
        if total == 0:
            continue
        rot, n = ndimage.label(vis, structure=np.ones((3, 3)))
        if n < 2:
            continue
        tamanhos = ndimage.sum(vis, rot, range(1, n + 1))
        maior = int(np.argmax(tamanhos)) + 1
        perto = ndimage.binary_dilation(rot == maior, iterations=6)
        apagar = [k for k in range(1, n + 1) if k != maior and tamanhos[k - 1] < total * LIMITE
                  and not (perto & (rot == k)).any()]
        if not apagar:
            continue
        # apaga tambem a franja semi-transparente em volta da lasca
        masc = ndimage.binary_dilation(np.isin(rot, apagar), iterations=1)
        masc &= ~ndimage.binary_dilation(rot == maior, iterations=1)
        px = int(masc.sum())
        mudados += 1
        print(f"{caminho}: {len(apagar)} lasca(s), {px} px")
        if APLICAR:
            a[masc] = 0
            Image.fromarray(a).save(caminho)

print(("apagadas" if APLICAR else "a apagar") + f": {mudados} quadros")
