"""Extrai camadas de uma folha do ChatGPT com o corpo pintado de magenta (so a peca colorida).
Uso: python3 camadas.py <folha.png> <nome_folha> <classe> <tipo: armadura|arma> <saida_dir>
- alinha cada quadro com o corpo de roupa de baixo (equip_out/<classe>/pele): escala unica por folha +
  posicao por quadro, maximizando (corpo coberto por magenta+peca) x (magenta dentro do corpo)
- armadura: separa em cabeca/tronco/pernas pela parte do corpo mais proxima; a capa (cor) vira 'capa'
- arma: separa espada (ou cajado/arco) e escudo (componente com azul) em 'arma' e 'escudo'
Grava <saida>/<camada>/<quadro>.png (RGBA, mesmo tamanho do quadro)."""
import sys, os, json, importlib.util, numpy as np
from PIL import Image
from scipy import ndimage
R = '/home/claude/paradise-rpg-'
spec = importlib.util.spec_from_file_location("ri", R + "/tools/itens_arte/recortar_icones.py")
ri = importlib.util.module_from_spec(spec); spec.loader.exec_module(ri)
sys.path.insert(0, '/home/claude/equip_pilot')
import refs_folhas

src, nome, cl, tipo, out = sys.argv[1:6]
COR_CAPA = sys.argv[6] if len(sys.argv) > 6 else 'nenhuma'  # vermelho | azul | verde | nenhuma
PELE = os.environ.get('PELE', f'/home/claude/equip_out/{cl}/pele/').rstrip('/') + '/'
LINHAS = json.load(open(f'{R}/assets/sprites/equip_visual/{cl}/linhas.json'))
rows = refs_folhas.folhas(cl)[nome]
C, PAD = 288, 16
fundo = 'magenta' if cl == 'arqueiro' else 'verde'
rgb = np.asarray(Image.open(src).convert('RGB'))
rgba = ri.tirar_fundo(rgb, fundo)
H, W = rgba.shape[:2]
nr = len(rows)
k = W / (C * 5.0)


def magenta(a):  # cor lisa do corpo: magenta (ou ciano no arqueiro, que tem fundo magenta)
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    if cl == 'arqueiro':
        return (a[..., 3] > 40) & (g > 120) & (b > 120) & (r < g * 0.62) & (r < b * 0.62)
    return (a[..., 3] > 40) & (r > 120) & (b > 120) & (g < r * 0.62) & (g < b * 0.62)


celulas = {}
for r, row in enumerate(rows):
    for c, fname in enumerate(row):
        if c == 0 and nome != 'parado':
            continue
        if not os.path.exists(PELE + fname):
            continue
        cell = rgba[int(r * H / nr):int((r + 1) * H / nr), int(c * W / 5):int((c + 1) * W / 5)].copy()
        pele = np.asarray(Image.open(PELE + fname).convert('RGBA'))[..., 3] > 40
        celulas[fname] = (Image.fromarray(cell), pele)


def encaixa(fname, esc, fino=True):
    cell, pele = celulas[fname]
    f = k * esc
    im = cell.resize((round(cell.width / f), round(cell.height / f)), Image.NEAREST)
    a = np.asarray(im)
    mg = magenta(a)
    tudo = a[..., 3] > 40
    bh, bw = pele.shape
    ox = (im.width - C) / 2 + PAD + (256 - bw) // 2
    oy = (im.height - C) / 2 + PAD + (256 - bh) // 2
    npele = max(1, pele.sum())

    def score(x0, y0):
        sub_t = np.zeros((bh, bw), bool); sub_m = np.zeros((bh, bw), bool)
        cy0, cx0 = max(0, y0), max(0, x0)
        cy1, cx1 = min(a.shape[0], y0 + bh), min(a.shape[1], x0 + bw)
        if cy1 <= cy0 or cx1 <= cx0:
            return 0.0
        sub_t[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0] = tudo[cy0:cy1, cx0:cx1]
        sub_m[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0] = mg[cy0:cy1, cx0:cx1]
        cob = (sub_t & pele).sum() / npele
        prec = (sub_m & pele).sum() / max(1, sub_m.sum())
        return cob * prec
    best = (-1.0, 0, 0)
    for dy in range(-21, 22, 3):
        for dx in range(-21, 22, 3):
            v = score(round(ox + dx), round(oy + dy))
            if v > best[0]:
                best = (v, dx, dy)
    if fino and best[0] < 0.75:  # longe do lugar esperado: busca mais larga
        for dy in range(-48, 49, 4):
            for dx in range(-48, 49, 4):
                v = score(round(ox + dx), round(oy + dy))
                if v > best[0]:
                    best = (v, dx, dy)
    if fino:
        _, bdx, bdy = best
        for dy in range(bdy - 2, bdy + 3):
            for dx in range(bdx - 2, bdx + 3):
                v = score(round(ox + dx), round(oy + dy))
                if v > best[0]:
                    best = (v, dx, dy)
    v, dx, dy = best
    return v, im, (round(ox + dx), round(oy + dy))


nomes = list(celulas)
amostra = nomes[::3] or nomes
melhor = max((sum(encaixa(f, e / 100, False)[0] for f in amostra), e / 100) for e in range(84, 121, 4))
e0 = melhor[1]
melhor = max([melhor] + [(sum(encaixa(f, e0 + d / 100, False)[0] for f in amostra), e0 + d / 100) for d in (-2, -1, 1, 2)])
esc = melhor[1]


def cor_capa(a, cor):
    rgbf = a[..., :3].astype(np.float32) / 255
    mx = rgbf.max(-1); mn = rgbf.min(-1); d = mx - mn
    s = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
    r, g, b = rgbf[..., 0], rgbf[..., 1], rgbf[..., 2]
    dd = np.maximum(d, 1e-6)
    h = np.where(mx == r, ((g - b) / dd) % 6, np.where(mx == g, (b - r) / dd + 2, (r - g) / dd + 4)) * 60
    if cor == 'vermelho':  # vermelho da capa (sem puxar pro laranja da sombra do ouro)
        return ((h < 9) | (h > 335)) & (s > 0.5) & (mx > 0.12)
    if cor == 'azul':
        return (h >= 190) & (h <= 262) & (s > 0.32) & (mx > 0.1)
    if cor == 'verde':
        return (h >= 75) & (h <= 175) & (s > 0.22) & (mx > 0.08)
    return np.zeros(a.shape[:2], bool)


def salva(img, camada, fname):
    os.makedirs(f'{out}/{camada}', exist_ok=True)
    Image.fromarray(img).save(f'{out}/{camada}/{fname}', optimize=True)


notas = {}
PEGA = {}


def pegada(mg, wm):
    """centro (y, x) da mao do desenho que segura a arma: pixel do corpo com arma dos dois lados (ate 7 px)."""
    if not wm.any() or not mg.any():
        return None
    h, w_ = wm.shape
    entre = np.zeros_like(mg)
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        lado_a = np.zeros_like(mg); lado_b = np.zeros_like(mg)
        for k in range(1, 8):
            lado_a |= np.roll(np.roll(wm, -k * dy, 0), -k * dx, 1)
            lado_b |= np.roll(np.roll(wm, k * dy, 0), k * dx, 1)
        entre |= mg & lado_a & lado_b
    if entre.sum() < 4:
        return None
    lab, n = ndimage.label(entre)
    tam = ndimage.sum(entre, lab, range(1, n + 1))
    c = lab == (int(np.argmax(tam)) + 1)
    yx = np.argwhere(c).mean(0)
    return [round(float(yx[0]), 1), round(float(yx[1]), 1)]


for fname in nomes:
    v, im, (x0, y0) = encaixa(fname, esc)
    cell, pele = celulas[fname]
    bh, bw = pele.shape
    tela = Image.new('RGBA', (bw, bh), (0, 0, 0, 0))
    tela.paste(im, (-x0, -y0), im)
    a = np.asarray(tela).copy()
    if os.environ.get('DBG') == fname:
        tela.save(os.environ['DBGOUT'])
    mg = magenta(a)
    # tira o magenta e a borda rosada de antialias
    tira = ndimage.binary_dilation(mg, iterations=1)
    a[tira] = 0
    # contorno escuro que o desenho poe em volta da silhueta do corpo
    escuro = a[..., :3].max(-1) < 70
    a[ndimage.binary_dilation(mg, iterations=3) & escuro] = 0
    op = a[..., 3] > 40
    lab, n = ndimage.label(op)
    if n:  # pedacinhos soltos pequenos saem
        tam = ndimage.sum(op, lab, range(1, n + 1))
        a[np.isin(lab, [i + 1 for i, s in enumerate(tam) if s < 25])] = 0
    op = a[..., 3] > 40
    notas[fname] = round(float(v), 3)
    if tipo == 'arma':
        rgbf = a[..., :3].astype(np.float32) / 255
        mx = rgbf.max(-1); mn = rgbf.min(-1)
        sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
        lamina = op & (sat < 0.25) & (mx > 0.55)  # aco claro da lamina e rastro branco do golpe
        azul = (a[..., 2].astype(int) > a[..., 0].astype(int) + 70) & (a[..., 2].astype(int) > a[..., 1].astype(int) + 35) & (a[..., 2] > 90) & op
        escudo = np.zeros_like(op)
        if cl == 'guerreiro':
            lab, n = ndimage.label(op)
            espada = np.zeros_like(op)
            for i in range(1, n + 1):
                comp = lab == i
                nl = (comp & lamina).sum(); na = (comp & azul).sum()
                if nl >= 12 and nl >= na:  # pedaco com lamina e sem (muito) azul = espada
                    if na > 25:  # espada encostada no escudo: separa pelo azul
                        sh = ndimage.binary_fill_holes(ndimage.binary_dilation(azul & comp, iterations=5)) & comp
                        espada |= comp & ~sh
                    else:
                        espada |= comp
            escudo = op & ~espada
        # sobras de outros quadros na borda (pedaco pequeno, longe do corpo, encostado na borda) saem
        dcorpo = ndimage.distance_transform_edt(~pele)
        borda = np.zeros_like(pele); borda[:3, :] = borda[-3:, :] = borda[:, :3] = borda[:, -3:] = True
        lab5, n5 = ndimage.label(op, structure=np.ones((3, 3)))
        for i in range(1, n5 + 1):
            comp = lab5 == i
            if (comp & borda).any() and comp.sum() < 200 and dcorpo[comp].min() > 8:
                a[comp] = 0; op &= ~comp; escudo &= ~comp
        if os.environ.get('ARCO_MAO'):  # arco do arqueiro: leva o arco ate a mao do corpo
            import arco_mao
            esp = [f'{cl}_attack_{d}_{i}.png' for d in ('back', 'front') for i in range(1, 5)]
            a, mov = arco_mao.arco_na_mao(a, mg, arco_mao.partes_do_quadro(cl, fname, esp))
            op = a[..., 3] > 40
            escudo &= op
            if os.environ.get('DBGARCO'): print(fname, mov)
        e = a.copy(); e[~escudo] = 0
        w = a.copy(); w[escudo] = 0
        # pegada: a mao do desenho (cor do corpo) que fica ENTRE pedacos da arma (o cabo passa por dentro dela)
        wm = op & ~escudo
        import arco_mao
        _pt = arco_mao.partes_do_quadro(cl, fname, [f'{cl}_attack_{d}_{i}.png' for d in ('back', 'front') for i in range(1, 5)] if (cl == 'arqueiro' and os.environ.get('PELE')) else [])
        perto_mao = None
        if _pt is not None:
            yy, xx = np.mgrid[:bh, :bw]
            perto_mao = np.zeros((bh, bw), bool)
            for hy, hx in arco_mao.maos(_pt):
                perto_mao |= (yy - hy) ** 2 + (xx - hx) ** 2 <= 16 ** 2
        pg = pegada(mg & perto_mao if perto_mao is not None else mg, wm)
        cont = ndimage.binary_dilation(wm, iterations=2) & mg
        labk, nk = ndimage.label(cont, structure=np.ones((3, 3)))
        contatos = []
        for i in range(1, nk + 1):
            c = labk == i
            if c.sum() >= 3:
                yx = np.argwhere(c).mean(0)
                contatos.append([round(float(yx[0]), 1), round(float(yx[1]), 1), int(c.sum())])
        PEGA[fname] = {'pega': pg, 'contatos': contatos}
        salva(w, 'arma', fname)
        if escudo.any():
            salva(e, 'escudo', fname)
        continue
    # armadura: parte do corpo mais proxima (pele rotulada pelas linhas do quadro base)
    l = LINHAS.get(fname)
    rot = np.zeros((bh, bw), np.int8)  # 1 cabeca, 2 tronco, 3 pernas
    if l:
        pesc, cint, hx0, hx1, p0, p1 = l
        rot[pele] = 2
        cab = np.zeros_like(pele); cab[:pesc, max(0, hx0):hx1 + 1] = True
        per = np.zeros_like(pele); per[max(0, cint - int((cint - pesc) * 0.25)):, max(0, p0):p1 + 1] = True  # coxa inteira
        rot[pele & cab] = 1
        rot[pele & per] = 3
    else:
        rot[pele] = 2  # morte: tudo tronco
    if cl == 'maga_de_fogo':
        rot[pele] = 2  # vestido: peca inteira no tronco
    mp = f'/home/claude/equip_out/{cl}/partes/{fname}'
    if os.path.exists(mp):  # mapa de partes (ChatGPT): 1 cabeca, 2 tronco, 3 pernas, 4 bracos, 5 calcao, 6 ferramenta
        pt = np.asarray(Image.open(mp))
        tab = np.array([0, 1, 2, 3, 2, 3, 0], np.int8)
        if cl == 'maga_de_fogo':
            tab = np.array([0, 1, 2, 2, 2, 2, 0], np.int8)  # vestido: tudo menos a cabeca e tronco
        rot = np.where(pele, tab[np.clip(pt, 0, 6)], 0).astype(np.int8)
    rot_d = rot.copy()  # para dividir a peca: cabelo comprido abaixo do pescoco conta como tronco
    if l and os.path.exists(mp):
        rot_d[l[0] + 4:, :][rot_d[l[0] + 4:, :] == 1] = 2
    idx = ndimage.distance_transform_edt(rot_d == 0, return_distances=False, return_indices=True)
    perto = rot_d[idx[0], idx[1]]
    capa = cor_capa(a, COR_CAPA) & op
    if capa.any():  # so manchas grandes da cor da capa + o contorno escuro colado nelas
        labc, nc = ndimage.label(capa)
        tamc = ndimage.sum(capa, labc, range(1, nc + 1))
        capa = np.isin(labc, [i + 1 for i, t in enumerate(tamc) if t >= 30])
        escuro_c = a[..., :3].max(-1) < 80
        capa = capa | (ndimage.binary_dilation(capa, iterations=2) & op & escuro_c)
    if capa.any():
        # friso fino em volta da capa/tabardo (linha dourada da barra) vai junto com a capa
        fino = op & ~capa & ~ndimage.binary_opening(op & ~capa, iterations=2)
        capa = capa | (fino & ndimage.binary_dilation(capa, iterations=3))
        if os.path.exists(mp):  # sobre o calcao, colado no tabardo (barra dourada): e do tabardo
            ptd = np.asarray(Image.open(mp))
            ip = ndimage.distance_transform_edt(ptd == 0, return_distances=False, return_indices=True)
            sobre_calcao = ptd[ip[0], ip[1]] == 5
            capa = capa | (op & sobre_calcao & ndimage.binary_dilation(capa, iterations=4) & ~ndimage.binary_opening(op, iterations=3))
        # mancha vermelha na cabeca (pluma/joia do elmo) e do elmo, nao da capa
        labc, nc = ndimage.label(capa)
        for i in range(1, nc + 1):
            comp = labc == i
            if (perto[comp] == 1).mean() > 0.6:
                capa &= ~comp
    mk = {'cabeca': op & (perto == 1) & ~capa, 'tronco': op & (perto == 2) & ~capa,
          'pernas': op & (perto == 3) & ~capa, 'capa': capa}
    # pedacinhos soltos nas pernas/cabeca (punho da manopla perto do quadril, tira do saiote) vao pro peitoral
    # pedacos pequenos das pernas encostados na capa (forro da capa ao lado da perna) vao pra capa
    if capa.any():
        lab3, n3 = ndimage.label(mk['pernas'])
        cd = ndimage.binary_dilation(capa, iterations=1)
        for i in range(1, n3 + 1):
            comp = lab3 == i
            fora = (comp & ~pele).sum() / comp.sum()  # pedaco solto fora do corpo (forro/ponta da capa)
            if comp.sum() < 120 and ((comp & cd).any() or fora > 0.7):
                mk['pernas'] &= ~comp
                mk['capa'] |= comp
    # friso da capa/tabardo colado na perneira (linha de outra cor ao longo da capa) vai pra capa
    if capa.any() and mk['pernas'].any():
        dcap = ndimage.distance_transform_edt(~capa)
        nucleo = mk['pernas'] & (dcap > 6)
        if nucleo.sum() > 30:
            rgbi = a[..., :3].astype(np.float32)
            croma = np.dstack([rgbi[..., 0] - rgbi[..., 1], rgbi[..., 1] - rgbi[..., 2]])
            ref = np.median(croma[nucleo], axis=0)
            borda = mk['pernas'] & (dcap <= 3)
            outra = borda & (np.sqrt(((croma - ref) ** 2).sum(-1)) > 45)
            outra = ndimage.binary_dilation(outra, iterations=1) & borda
            mk['pernas'] &= ~outra
            mk['capa'] |= outra
    for parte_p in ('pernas', 'cabeca'):
        lab3, n3 = ndimage.label(mk[parte_p])
        for i in range(1, n3 + 1):
            comp = lab3 == i
            if comp.sum() < 70 and not (ndimage.binary_dilation(comp, iterations=2) & pele & (rot == (3 if parte_p == 'pernas' else 1))).sum() > comp.sum():
                mk[parte_p] &= ~comp
                mk['tronco'] |= comp
    # sobras de outros quadros: pedaco solto longe do corpo (ou na borda do quadro) sai
    dcorpo = ndimage.distance_transform_edt(~pele)
    if mk['capa'].any():  # barra/ponta da capa fora do corpo, junto da capa, que caiu nas pernas: e da capa
        dcap2 = ndimage.distance_transform_edt(~mk['capa'])
        ponta = mk['pernas'] & (dcorpo > 3) & (dcap2 <= 8)
        mk['pernas'] &= ~ponta
        mk['capa'] |= ponta
    borda = np.zeros_like(pele); borda[:3, :] = borda[-3:, :] = borda[:, :3] = borda[:, -3:] = True
    for camada in mk:
        lab4, n4 = ndimage.label(mk[camada], structure=np.ones((3, 3)))
        for i in range(1, n4 + 1):
            comp = lab4 == i
            dist = dcorpo[comp].min()
            lim = 250 if camada != 'capa' else 80
            if (comp & borda).any() and comp.sum() < 400 and dist > 2:
                mk[camada] &= ~comp
            elif dist > 3 and comp.sum() < lim:
                mk[camada] &= ~comp
    for camada, m in mk.items():
        if m.any():
            x = a.copy(); x[~m] = 0
            salva(x, camada, fname)
    # o que a peca TROCA: parte do corpo de roupa de baixo que some quando ela esta equipada
    # (onde o desenho nao mostrou corpo); assim a bota substitui o pe em vez de ficar por cima
    visivel = ndimage.binary_dilation(mg, iterations=1)
    fundo = ~op & ~visivel & ~ndimage.binary_dilation(capa, iterations=1)  # nem peca nem corpo no desenho (ex.: dedos do pe que a bota nao tem)
    for parte, nome_p in ((1, 'cabeca'), (2, 'tronco'), (3, 'pernas')):
        propria = ndimage.binary_dilation(mk[nome_p], iterations=1)  # so o que ESTA peca cobre
        m = pele & (rot == parte) & ~visivel & (propria | fundo)
        if m.sum() > 3:
            x = np.zeros((bh, bw, 4), np.uint8); x[m] = (255, 255, 255, 255)
            salva(x, 'apaga_' + nome_p, fname)
json.dump({'escala': esc, 'nota': notas}, open(f'{out}/_nota_{nome}.json', 'w'), indent=1)
if tipo == 'arma':
    pj = f'{out}/pega.json'
    todos = json.load(open(pj)) if os.path.exists(pj) else {}
    todos.update(PEGA)
    json.dump(todos, open(pj, 'w'), indent=0)
print(nome, tipo, 'escala', esc, 'quadros', len(notas), 'nota min', min(notas.values()), 'media', round(sum(notas.values()) / len(notas), 3))