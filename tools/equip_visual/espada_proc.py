"""Espada do Guerreiro: um desenho de espada bem feito, encaixado na mao em cada quadro.

Mesma ideia do arco (arco_proc.py): em vez de usar a espada antiga (que vinha de outro
desenho, ficava longe da mao e tinha buracos e pedacos de pele no cabo), usamos UM desenho
limpo da espada, em alta resolucao (espada_modelo.png, feito no ChatGPT no estilo do sprite,
fundo magenta), e em cada quadro:
  1. giramos a espada para o mesmo angulo da arte antiga (a pose continua a mesma);
  2. colocamos o meio do cabo no meio do punho do heroi (espada_maos.json);
  3. reduzimos para o tamanho do sprite com filtro bom (sem serrilhar);
  4. tiramos o cabo onde a mao esta, entao a mao fica por cima e os dedos fecham no cabo.
Cada material (padrao, ferro, ouro, cristal...) recolore so a lamina com as cores da
lamina antiga daquele material; guarda, cabo e pomo sao os mesmos.
Ataque: fica a arte antiga (tem o rastro do golpe).
Uso: python3 espada_proc.py [--aplicar]   (sem --aplicar grava previas em ~/espada/previa)"""
import os, sys, json, io, subprocess
import numpy as np
from PIL import Image
from scipy import ndimage

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.normpath(os.path.join(AQUI, '..', '..'))
V = os.path.join(RAIZ, 'assets', 'sprites', 'equip_visual', 'guerreiro')
MODELO = os.path.join(AQUI, 'espada_modelo.png')
MAOS = os.path.join(AQUI, 'espada_maos.json')

COMPRIMENTO = 68.0   # px do pomo a ponta no quadro de 192
ESTICA_CABO = 1.35   # cabo um pouco mais comprido para caber a mao fechada
K = 6                # supersample para girar e reduzir


def modelo():
    """le o desenho, tira o magenta e separa as partes (desenho em pe, ponta para baixo)."""
    a = np.asarray(Image.open(MODELO).convert('RGB')).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mag = (r > 150) & (b > 150) & (g < 120) & (np.abs(r - b) < 90)
    fg = ndimage.binary_opening(~mag, iterations=2)
    lab, n = ndimage.label(fg)
    fg = lab == (np.argmax(ndimage.sum(fg, lab, range(1, n + 1))) + 1)
    ys, xs = np.nonzero(fg)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    rgb = a[y0:y1, x0:x1].copy()
    fg = fg[y0:y1, x0:x1]
    borda = fg & ndimage.binary_dilation(~fg, iterations=3)
    rgb[borda, 0] = np.minimum(rgb[borda, 0], rgb[borda, 1] + 40)
    rgb[borda, 2] = np.minimum(rgb[borda, 2], rgb[borda, 1] + 40)
    larg = fg.sum(1)
    h = len(larg)
    topo = larg[: h // 3]
    gl = np.nonzero(topo >= 0.75 * topo.max())[0]
    guarda0, guarda1 = gl.min(), gl.max() + 1
    acima = larg[:guarda0]
    meio = np.median(acima[len(acima) // 3: len(acima) * 9 // 10])
    pomo1 = int(np.nonzero(acima[: len(acima) // 2] > meio * 1.15)[0].max()) + 1
    cabo0, cabo1 = pomo1, guarda0
    alvo = int(round((cabo1 - cabo0) * ESTICA_CABO))
    idx = np.concatenate([np.arange(cabo0),
                          np.round(np.linspace(cabo0, cabo1 - 1, alvo)).astype(int),
                          np.arange(cabo1, h)])
    rgb = rgb[idx]
    fg = fg[idx]
    parte = np.zeros(len(idx), np.uint8)  # 0 pomo, 1 cabo, 2 guarda, 3 lamina
    c1 = cabo0 + alvo
    parte[cabo0:c1] = 1
    parte[c1:c1 + (guarda1 - guarda0)] = 2
    parte[c1 + (guarda1 - guarda0):] = 3
    cy = (cabo0 + c1) / 2.0
    cx = float(np.nonzero(fg[int(cy)])[0].mean())
    return rgb, fg, parte, (cy, cx)


def git_png(rel):
    b = subprocess.run(['git', '-C', RAIZ, 'show', 'HEAD:' + rel], capture_output=True).stdout
    return np.asarray(Image.open(io.BytesIO(b)).convert('RGBA')).astype(int)


def paleta(material):
    """4 tons da lamina antiga do material (escuro -> claro)."""
    a = git_png(f'assets/sprites/equip_visual/guerreiro/armas/{material}/arma/guerreiro_hurt_left_1.png')
    al = a[..., 3] > 200
    lab, n = ndimage.label(al, structure=np.ones((3, 3)))
    al = lab == (np.argmax(ndimage.sum(al, lab, range(1, n + 1))) + 1)
    ys, xs = np.nonzero(al)
    lam = al & (np.arange(a.shape[1])[None, :] < xs.min() + (xs.max() - xs.min()) * 0.6)
    px = a[lam][:, :3]
    px = px[px.mean(1) > 50]
    px = px[np.argsort(px.mean(1))]
    n = len(px)
    return np.array([px[int(n * q):int(n * q) + max(1, n // 8)].mean(0) for q in (0.04, 0.35, 0.65, 0.93)])


def recolorir(rgb, parte, tons):
    """troca as cores da lamina pela rampa do material, mantendo luz e sombra."""
    out = rgb.astype(float).copy()
    lam = np.repeat((parte == 3)[:, None], rgb.shape[1], 1)
    L = rgb.mean(2) / 255.0
    lo, hi = np.percentile(L[lam], 3), np.percentile(L[lam], 99)
    t = np.clip((L - lo) / max(hi - lo, 1e-3), 0, 1) * 3
    i = np.clip(t.astype(int), 0, 2)
    f = (t - i)[..., None]
    cor = tons[i] * (1 - f) + tons[i + 1] * f
    out[lam] = cor[lam]
    return out


def quadro(rgb, fg, parte, grip, escala, cy, cx, ang, h=192, w=192):
    """espada com o meio do cabo em (cy, cx); ang 0 = ponta para baixo, + = ponta para a direita.
    Retorna RGBA e a mascara do cabo, no tamanho do sprite."""
    s = escala * K
    H, W = fg.shape
    hs, ws = max(1, int(round(H * s))), max(1, int(round(W * s)))
    rgba = np.dstack([np.clip(rgb, 0, 255), fg * 255]).astype(np.uint8)
    im = Image.fromarray(rgba).resize((ws, hs), Image.LANCZOS)
    cab = Image.fromarray((np.repeat((parte == 1)[:, None], W, 1) & fg).astype(np.uint8) * 255).resize((ws, hs), Image.BILINEAR)
    gy, gx = grip[0] * s, grip[1] * s
    tela = Image.new('RGBA', (w * K, h * K), (0, 0, 0, 0))
    tcab = Image.new('L', (w * K, h * K), 0)
    px, py = int(round(cx * K - gx)), int(round(cy * K - gy))
    tela.paste(im, (px, py), im)
    tcab.paste(cab, (px, py))
    centro = (cx * K, cy * K)
    tela = tela.rotate(ang, resample=Image.BICUBIC, center=centro)
    tcab = tcab.rotate(ang, resample=Image.BILINEAR, center=centro)
    a = np.asarray(tela).astype(float)
    al = a[..., 3:4] / 255.0
    pm = np.concatenate([a[..., :3] * al, al], 2).reshape(h, K, w, K, 4).mean((1, 3))
    alfa = pm[..., 3]
    cor = pm[..., :3] / np.maximum(alfa[..., None], 1e-6)
    out = np.zeros((h, w, 4), np.uint8)
    cheio = alfa >= 0.42
    out[cheio, :3] = np.clip(cor[cheio], 0, 255)
    out[cheio, 3] = 255
    cabo = np.asarray(tcab).astype(float).reshape(h, K, w, K).mean((1, 3)) > 60
    return out, cabo & cheio


def pele_mask(a):
    r, g, b, al = [a[..., i].astype(int) for i in range(4)]
    return (al > 40) & (r > 110) & (r - b > 35) & (r - g > 15) & (r - g < 110)


def centro_mao(pele, y, x, raio=6, voltas=4):
    ps = np.argwhere(pele_mask(pele))
    for _ in range(voltas):
        d = (ps[:, 0] - y) ** 2 + (ps[:, 1] - x) ** 2
        perto = ps[d <= raio * raio]
        if len(perto) < 5:
            break
        y, x = perto.mean(0)
    return float(y), float(x)


def angulo_antigo(n):
    """angulo e centro do cabo da espada na arte antiga (padrao, versao do Git)."""
    a = git_png(f'assets/sprites/equip_visual/guerreiro/armas/padrao/arma/{n}.png')
    al = a[..., 3] > 40
    r, g, bb = a[..., 0], a[..., 1], a[..., 2]
    ouro = al & (r > 170) & (g > 110) & (bb < 110) & (r - bb > 90)
    if ouro.sum() < 3 or al.sum() < 40:
        return None
    gy, gx = np.argwhere(ouro).mean(0)
    lam = al & ~ndimage.binary_dilation(ouro, iterations=2)
    pts = np.argwhere(lam).astype(float)
    c = pts.mean(0)
    d = np.linalg.svd(pts - c, full_matrices=False)[2][0]
    if np.dot(c - [gy, gx], d) < 0:
        d = -d
    return float(np.degrees(np.arctan2(d[1], d[0]))), (float(gy), float(gx))


def quadros():
    return sorted(f[:-4] for f in os.listdir(f'{V}/armas/padrao/arma')
                  if f.endswith('.png') and '_attack_' not in f)


def processar(aplicar):
    rgb, fg, parte, grip = modelo()
    escala = COMPRIMENTO / fg.shape[0]
    maos = json.load(open(MAOS))
    mats = sorted(d for d in os.listdir(f'{V}/armas') if os.path.isdir(f'{V}/armas/{d}/arma'))
    cores = {m: (rgb if m == 'padrao' else recolorir(rgb, parte, paleta(m))) for m in mats}
    saida, usado = {}, {}
    for n in quadros():
        ant = angulo_antigo(n)
        if ant is None:
            continue
        ang, (gy, gx) = ant
        pele = np.asarray(Image.open(f'{V}/pele/{n}.png').convert('RGBA'))
        h, w = pele.shape[:2]
        m = maos.get(n)
        if m is None:
            cy, cx, mao = gy, gx, False
        else:
            cy, cx = centro_mao(pele, m[0], m[1])
            mao = True
            if len(m) > 2:
                ang = m[2]
        usado[n] = [round(cy, 1), round(cx, 1), round(ang, 1)]
        for mat in mats:
            esp, cabo = quadro(cores[mat], fg, parte, grip, escala, cy, cx, ang, h, w)
            # (2026-12-08) o cabo fica inteiro: a mao fechada e desenhada por cima (mao_na_arma.py)
            saida[f'{V}/armas/{mat}/arma/{n}.png'] = esp
    for p, a in saida.items():
        if aplicar:
            Image.fromarray(a).save(p, optimize=True)
        else:
            d = os.path.expanduser('~/espada/previa')
            os.makedirs(d, exist_ok=True)
            Image.fromarray(a).save(os.path.join(d, p.split('/armas/')[-1].replace('/', '__')))
    os.makedirs(os.path.expanduser('~/espada'), exist_ok=True)
    json.dump(usado, open(os.path.expanduser('~/espada/usado.json'), 'w'), indent=0)
    print(len(saida), 'arquivos', 'gravados' if aplicar else '(previa)')


if __name__ == '__main__':
    processar('--aplicar' in sys.argv)
