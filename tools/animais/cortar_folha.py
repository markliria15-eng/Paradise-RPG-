"""Corta a folha 4x4 de um animal desenhada pelo ChatGPT (fundo magenta) em quadros.

Uso: python3 tools/animais/cortar_folha.py <folha.png> <nome> <largura_saida>
Grava assets/sprites/animais/<nome>/<anim>_<n>.png. Todos os quadros usam a mesma
caixa (a uniao de todas as celulas), entao o animal nao "pula" entre quadros;
os pes ficam na base da imagem.
"""
import os, sys
import numpy as np
from PIL import Image

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ANIMS = {
    "gato":    [("andar", 4), ("correr", 4), ("parado", 1), ("sentado", 1), ("lamber", 2), ("dormir", 2), ("bebado", 2)],
    "galinha": [("andar", 4), ("correr", 4), ("parado", 1), ("ciscar", 2), ("beber", 1), ("dormir", 2), ("bebado", 2)],
}

def sem_magenta(a):
    a = a.astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # distancia ao magenta (255, 0, 255); borda suave vira semitransparente
    d = np.sqrt((255 - r) ** 2 + g ** 2 + (255 - b) ** 2)
    alfa = np.clip((d - 60.0) / 60.0, 0.0, 1.0)
    # tira o tom rosado da borda
    mag = 1.0 - alfa
    out = np.zeros(a.shape[:2] + (4,), np.float32)
    for k, (c, m) in enumerate(((r, 255.0), (g, 0.0), (b, 255.0))):
        out[..., k] = np.clip((c - m * mag) / np.maximum(alfa, 0.05), 0, 255)
    out[..., 3] = alfa * 255
    return out.astype(np.uint8)

def main():
    folha, nome, larg = sys.argv[1], sys.argv[2], int(sys.argv[3])
    im = np.asarray(Image.open(folha).convert("RGB"))
    rgba = sem_magenta(im)
    H, W = rgba.shape[:2]
    ch, cw = H / 4.0, W / 4.0
    celulas = []
    for lin in range(4):
        for col in range(4):
            celulas.append(rgba[int(lin * ch):int((lin + 1) * ch), int(col * cw):int((col + 1) * cw)])
    # caixa comum
    x0 = y0 = 10 ** 9
    x1 = y1 = 0
    for c in celulas:
        ys, xs = np.where(c[..., 3] > 40)
        if len(xs):
            x0, y0, x1, y1 = min(x0, xs.min()), min(y0, ys.min()), max(x1, xs.max()), max(y1, ys.max())
    nomes = []
    for anim, n in ANIMS[nome]:
        nomes += [f"{anim}_{i + 1}" for i in range(n)]
    destino = os.path.join(RAIZ, "assets", "sprites", "animais", nome)
    os.makedirs(destino, exist_ok=True)
    escala = larg / float(x1 - x0 + 1)
    for c, nm in zip(celulas, nomes):
        q = Image.fromarray(c[y0:y1 + 1, x0:x1 + 1], "RGBA")
        q = q.resize((larg, max(1, round(q.height * escala))), Image.LANCZOS)
        a = np.asarray(q).copy()
        a[..., 3] = np.where(a[..., 3] > 110, 255, 0)  # borda dura, como pixel art
        Image.fromarray(a, "RGBA").save(os.path.join(destino, nm + ".png"))
    print(nome, len(nomes), "quadros", (larg, round((y1 - y0 + 1) * escala)), "caixa", (x0, y0, x1, y1))

if __name__ == "__main__":
    main()
