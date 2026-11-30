"""Mapa de partes do corpo de roupa de baixo, a partir da folha do ChatGPT pintada por parte.
Uso: python3 partes.py <folha.png> <nome_folha> <classe>
Grava /home/claude/equip_out/<classe>/partes/<quadro>.png (L): 0 nada, 1 cabeca, 2 tronco, 3 pernas, 4 bracos, 5 calcao, 6 ferramenta
e partes_ver/<quadro>.png (cores, para conferir)."""
import sys, os, subprocess, shutil, glob, numpy as np
from PIL import Image
from scipy import ndimage
src, nome, cl = sys.argv[1:4]
O = f'/home/claude/equip_out/{cl}'
PELE = f'{O}/pele/'
tmp = f'{O}/_partes_tmp_{nome}'
shutil.rmtree(tmp, ignore_errors=True); os.makedirs(tmp)
subprocess.run(['python3', '/home/claude/equip_pilot/cortar2.py', src, nome, cl, tmp], check=True, env=dict(os.environ, REF=PELE))
CORES = np.array([(255, 0, 0), (255, 255, 0), (0, 255, 255), (0, 0, 255), (255, 128, 0), (255, 255, 255)], np.float32)
VER = np.array([(0, 0, 0), (255, 0, 0), (255, 255, 0), (0, 255, 255), (0, 0, 255), (255, 128, 0), (255, 255, 255)], np.uint8)
os.makedirs(f'{O}/partes', exist_ok=True); os.makedirs(f'{O}/partes_ver', exist_ok=True)
for f in sorted(glob.glob(tmp + '/*.png')):
    fn = os.path.basename(f)
    a = np.asarray(Image.open(f).convert('RGBA')).astype(np.float32)
    pele = np.asarray(Image.open(PELE + fn).convert('RGBA'))[..., 3] > 40
    d = ((a[..., None, :3] - CORES[None, None]) ** 2).sum(-1)
    lab = d.argmin(-1) + 1
    ok = (a[..., 3] > 128) & (d.min(-1) < 90 ** 2)
    lab = np.where(ok, lab, 0)
    # tira pixels isolados (borda de antialias entre duas cores)
    for v in range(1, 7):
        m = lab == v
        lab[m & ~ndimage.binary_opening(m, iterations=1)] = 0
    if not (lab > 0).any():
        print('vazio', fn); continue
    idx = ndimage.distance_transform_edt(lab == 0, return_distances=False, return_indices=True)
    perto = lab[idx[0], idx[1]]
    res = np.where(pele, perto, 0).astype(np.uint8)
    Image.fromarray(res).save(f'{O}/partes/{fn}')
    Image.fromarray(np.dstack([VER[res], np.where(pele, 255, 0).astype(np.uint8)])).save(f'{O}/partes_ver/{fn}')
shutil.rmtree(tmp)
print('ok', nome, cl)
