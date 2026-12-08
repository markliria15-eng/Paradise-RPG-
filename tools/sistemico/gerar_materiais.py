"""Gera o mapa de materiais (1 pixel = 1 celula de 32 px do mundo) usado pelo
autoload Sistemico. So CRIA arquivos novos em assets/sistemico/; nao toca nos
pedacos do mapa.

Codigos (canal vermelho = codigo * 40):
  0 nada  1 agua  2 grama  3 terra  4 pedra  5 madeira

Uso: python3 tools/sistemico/gerar_materiais.py [--previa DIR]
"""
import json, os, sys
import numpy as np
from PIL import Image

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CELULA = 32
NADA, AGUA, GRAMA, TERRA, PEDRA, MADEIRA = range(6)
CORES_PREVIA = {NADA: (0, 0, 0), AGUA: (40, 110, 230), GRAMA: (60, 170, 60),
                TERRA: (160, 100, 40), PEDRA: (170, 170, 170), MADEIRA: (230, 160, 60)}

MAPAS = {
    # id do arquivo: (pasta dos pedacos, prefixo, grade, escala, kit)
    # cidade: piso e todo calcamento (bege, cinza, praca de ladrilho); o deck laranja e madeira
    "eldoria": ("assets/maps/eldoria_v2/chunks", "eldoria_v2_chunk", (9, 9), 2, "data/eldoria_kit.json", True),
    # floresta: trilhas marrons sao terra, arena cinza e pedra
    "floresta": ("assets/maps/floresta_v2/chunks", "floresta_v2_chunk", (13, 13), 2, "data/forest_kit.json", False),
}

def montar(pasta, prefixo, grade):
    blocos = None
    for gx in range(grade[0]):
        for gy in range(grade[1]):
            im = Image.open(os.path.join(RAIZ, pasta, f"{prefixo}_{gx:02d}_{gy:02d}.png")).convert("RGBA")
            if blocos is None:
                cw, ch = im.size
                blocos = Image.new("RGBA", (cw * grade[0], ch * grade[1]))
            blocos.paste(im, (gx * cw, gy * ch))
    return np.asarray(blocos).astype(np.float32)

def classificar(img, escala, cidade):
    lado = CELULA // escala  # pixels da imagem por celula
    h, w = img.shape[0] // lado, img.shape[1] // lado
    blocos = img[: h * lado, : w * lado].reshape(h, lado, w, lado, 4)
    media = blocos.mean(axis=(1, 3))
    r, g, b, a = media[..., 0], media[..., 1], media[..., 2], media[..., 3]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    sat = (mx - mn) / np.maximum(mx, 1)
    out = np.full((h, w), PEDRA, np.uint8)
    verde = (g > r + 8) & (g > b + 8)
    out[verde] = GRAMA
    marrom = ~verde & (r > g) & (g > b) & (sat > 0.32)
    if cidade:
        out[(r > 200) & (g > 130) & (g < 175) & (b < 110)] = MADEIRA  # deck de tabuas
    else:
        out[marrom] = TERRA
    out[mx < 28] = NADA          # buraco escuro (entrada de caverna)
    out[a < 128] = AGUA          # agua e camada animada por baixo (pedaco transparente)
    return out

def marcar_agua_extra(mat, kit):
    # fonte de Eldoria: a bacia (faixas de colisao) tem agua
    for p in kit.get("props", []):
        if p.get("name") != "fountain":
            continue
        px, py = p["pos"]
        for cx, cy, cw, ch in p.get("collisions", [])[1:-1]:  # sem as bordas de cima/baixo
            x0, y0 = int((px + cx + 40) // CELULA), int((py + cy) // CELULA)
            x1, y1 = int((px + cx + cw - 40) // CELULA), int((py + cy + ch) // CELULA)
            mat[y0:y1 + 1, x0:x1 + 1] = AGUA

def main():
    previa = sys.argv[sys.argv.index("--previa") + 1] if "--previa" in sys.argv else None
    saida = os.path.join(RAIZ, "assets", "sistemico")
    os.makedirs(saida, exist_ok=True)
    for nome, (pasta, prefixo, grade, escala, kit_path, cidade) in MAPAS.items():
        img = montar(pasta, prefixo, grade)
        mat = classificar(img, escala, cidade)
        kit = json.load(open(os.path.join(RAIZ, kit_path), encoding="utf-8"))
        marcar_agua_extra(mat, kit)
        Image.fromarray((mat * 40).astype(np.uint8), "L").convert("RGB").save(os.path.join(saida, f"materiais_{nome}.png"))
        conta = {k: int((mat == k).sum()) for k in range(6)}
        print(nome, mat.shape[::-1], conta)
        if previa:
            cor = np.zeros(mat.shape + (3,), np.uint8)
            for k, c in CORES_PREVIA.items():
                cor[mat == k] = c
            Image.fromarray(cor).resize((mat.shape[1] * 3, mat.shape[0] * 3), Image.NEAREST).save(os.path.join(previa, f"previa_{nome}.png"))

if __name__ == "__main__":
    main()
