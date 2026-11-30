"""Quadros de ataque passam de 192 para 256 px (mesmo centro) para a arma e o golpe nao serem cortados.
1) todas as camadas dos quadros de ataque ganham 32 px de borda transparente;
2) a arma/escudo do ataque e recortada de novo da folha do ChatGPT, agora num quadro de 256;
3) guerreiro: espada recolorida por material (como o instalar.py).
Uso: python3 ataque_256.py <classe> <folha_arma.png>"""
import sys, os, glob, subprocess, shutil, numpy as np
from PIL import Image
sys.path.insert(0, '/home/claude/equip_pilot')
cl, folha = sys.argv[1:3]
V = f'/home/claude/paradise-rpg-/assets/sprites/equip_visual/{cl}'
ORIG = f'/home/claude/equip_out/{cl}/orig_ev'
TMP = f'/home/claude/equip_out/{cl}/ataque256'


def pad(img):
    if img.size == (256, 256):
        return img
    out = Image.new('RGBA', (256, 256), (0, 0, 0, 0))
    out.paste(img, ((256 - img.width) // 2, (256 - img.height) // 2))
    return out


n = 0
for f in glob.glob(f'{ORIG}/**/*_attack_*.png', recursive=True):
    rel = os.path.relpath(f, ORIG)
    pad(Image.open(f).convert('RGBA')).save(f'{V}/{rel}', optimize=True)
    n += 1
print('com borda:', n)
shutil.rmtree(TMP, ignore_errors=True)
os.makedirs(TMP + '/pele')
for f in glob.glob(f'{V}/pele/*_attack_*.png'):
    shutil.copy(f, TMP + '/pele/')
r = subprocess.run(['python3', '/home/claude/equip_pilot/camadas.py', folha, 'ataque', cl, 'arma', TMP + '/cam'],
                   env=dict(os.environ, PELE=TMP + '/pele'), capture_output=True, text=True)
print(r.stdout.strip()[-300:], r.stderr.strip()[-600:])
for sub in ('arma', 'escudo'):
    for f in glob.glob(f'{TMP}/cam/{sub}/*.png'):
        img = Image.open(f).convert('RGBA')
        if cl == 'arqueiro' and sub == 'arma':
            import ponte_arco
            img = Image.fromarray(ponte_arco.ponte(np.asarray(img)))
        img.save(f'{V}/armas/padrao/{sub}/{os.path.basename(f)}', optimize=True)
MATERIAIS = {
    'enferrujada': ((196, 132, 84), (70, 38, 22)), 'ouro': ((255, 226, 120), (120, 72, 10)),
    'titanio': ((214, 226, 240), (62, 74, 96)), 'mithril': ((200, 250, 255), (40, 110, 140)),
    'obsidiana': ((150, 120, 190), (18, 10, 30)), 'cristal': ((200, 255, 255), (30, 140, 190)),
    'celeste': ((255, 250, 210), (110, 140, 220)), 'infernal': ((255, 150, 70), (90, 10, 10)),
}


def recolore(img, claro, escuro):
    a = np.asarray(img).astype(np.float32)
    rgb = a[..., :3] / 255
    mx = rgb.max(-1); mn = rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    metal = (sat < 0.22) & (a[..., 3] > 0) & (mx > 0.18)
    lum = (0.3 * rgb[..., 0] + 0.59 * rgb[..., 1] + 0.11 * rgb[..., 2])
    t = np.clip((lum - 0.15) / 0.8, 0, 1)[..., None]
    c = np.array(escuro, np.float32) * (1 - t) + np.array(claro, np.float32) * t
    out = a.copy()
    out[..., :3] = np.where(metal[..., None], c, a[..., :3])
    return Image.fromarray(out.astype(np.uint8))


if cl == 'guerreiro':
    for mat, (claro, escuro) in MATERIAIS.items():
        for f in glob.glob(f'{V}/armas/padrao/arma/*_attack_*.png'):
            recolore(Image.open(f).convert('RGBA'), claro, escuro).save(f'{V}/armas/{mat}/arma/{os.path.basename(f)}', optimize=True)
print('ok', cl)
