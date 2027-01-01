class_name Mapa2DDados
extends RefCounted
## Le os MESMOS dados do mapa 2D (sem copiar nada a mao e sem alterar os originais) para o 3D.
##
## CONVERSAO UNICA 2D -> 3D (use so estas funcoes em todo o jogo 3D):
##   - 1 metro = PX_POR_METRO px do 2D (heroi 2D ~64 px = 1,8 m -> 36 px/m).
##   - origem no canto superior esquerdo do mapa 2D.
##   - x do 2D -> x do 3D (leste); y do 2D (para baixo, sul) -> z do 3D (+z = sul); altura = y do 3D.
##   - Eldoria 7200 x 5760 px -> 200 x 160 m.
## Camera alta do 3D olha para o norte (-z), entao "cima da tela" no 3D = "cima" do 2D.
##
## Fontes lidas:
##   res://data/maps.json          -> size, spawn, portals (consumido tambem pelo servidor)
##   res://data/eldoria_kit.json   -> solids, props, npcs, minimapa (kit que o 2D usa hoje:
##                                    scripts/main_partes/main_mundo.gd -> _draw_eldoria_v2)
##   minimapa do kit (PNG 1800x1440, 1 px = 4 px do mundo) -> mascara de chao (ver classificar_minimapa)

const PX_POR_METRO := 36.0
const MAPS_JSON := "res://data/maps.json"
const KITS := {"city_eldoria": "res://data/eldoria_kit.json"}

## Classes da mascara de chao
const GRAMA := 0
const PEDRA := 1
const TERRA := 2
const AGUA := 3
const DESCONHECIDO := 255

static var _cache_mapas: Dictionary = {}
static var _cache_kits: Dictionary = {}


# ------------------------------------------------------------ conversao

static func px_para_m(p: Vector2, altura := 0.0) -> Vector3:
	return Vector3(p.x / PX_POR_METRO, altura, p.y / PX_POR_METRO)


static func m_para_px(p: Vector3) -> Vector2:
	return Vector2(p.x * PX_POR_METRO, p.z * PX_POR_METRO)


static func px(v: float) -> float:
	return v / PX_POR_METRO


## Retangulo [x, y, w, h] do 2D (px) -> Rect2 em metros no plano xz (Rect2.position.y = z).
static func rect_px_para_m(r: Array) -> Rect2:
	return Rect2(float(r[0]) / PX_POR_METRO, float(r[1]) / PX_POR_METRO, float(r[2]) / PX_POR_METRO, float(r[3]) / PX_POR_METRO)


static func vec2(a, padrao := Vector2.ZERO) -> Vector2:
	if typeof(a) == TYPE_ARRAY and a.size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return padrao


# ------------------------------------------------------------ leitura

static func _ler_json(caminho: String) -> Variant:
	if not FileAccess.file_exists(caminho):
		push_error("Mapa2DDados: arquivo nao encontrado %s" % caminho)
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(caminho))


## Entrada do mapa em data/maps.json (size, spawn, portals...).
static func mapa(id: String) -> Dictionary:
	if _cache_mapas.is_empty():
		var d = _ler_json(MAPS_JSON)
		if typeof(d) == TYPE_DICTIONARY:
			_cache_mapas = d
	var m = _cache_mapas.get(id, {})
	return m if typeof(m) == TYPE_DICTIONARY else {}


## Kit do mapa (solids, props, npcs, minimap...). Vazio se o mapa ainda nao tem kit.
static func kit(id: String) -> Dictionary:
	if _cache_kits.has(id):
		return _cache_kits[id]
	var d = _ler_json(KITS.get(id, ""))
	var k: Dictionary = d if typeof(d) == TYPE_DICTIONARY else {}
	_cache_kits[id] = k
	return k


static func tamanho_m(id: String) -> Vector2:
	var s := vec2(mapa(id).get("size", []), vec2(kit(id).get("world_size", []), Vector2(7200, 5760)))
	return s / PX_POR_METRO


static func spawn_m(id: String) -> Vector3:
	return px_para_m(vec2(mapa(id).get("spawn", []), vec2(kit(id).get("spawn", []))))


## [{label, target, pos (Vector3 m), requires_flag}]
static func portais_m(id: String) -> Array:
	var saida: Array = []
	for p in mapa(id).get("portals", []):
		if typeof(p) != TYPE_DICTIONARY:
			continue
		saida.append({
			"label": str(p.get("label", p.get("target", "?"))),
			"target": str(p.get("target", "")),
			"pos": px_para_m(vec2(p.get("pos", []))),
			"requires_flag": str(p.get("requires_flag", "")),
		})
	return saida


## Retangulos de colisao (solids) em metros.
static func solids_m(id: String) -> Array:
	var saida: Array = []
	for r in kit(id).get("solids", []):
		if typeof(r) == TYPE_ARRAY and r.size() >= 4:
			saida.append(rect_px_para_m(r))
	return saida


## Tipo do prop sem o numero da casa: "villager_house_a_04" -> "villager_house_a".
static func tipo_prop(nome: String) -> String:
	var partes := nome.split("_")
	if partes.size() > 1 and partes[-1].is_valid_int() and nome.contains("house"):
		partes.remove_at(partes.size() - 1)
		return "_".join(partes)
	return nome


## Tamanho da textura do prop (px), lido do recurso importado (0 se faltar).
static func tamanho_textura(caminho: String) -> Vector2:
	if caminho == "" or not ResourceLoader.exists(caminho):
		return Vector2.ZERO
	var t := load(caminho) as Texture2D
	return t.get_size() if t else Vector2.ZERO


## Retangulo do sprite do prop no mundo 2D (px): pos + offset * scale, tamanho da textura * scale.
## E o mesmo calculo do _spawn_kit_prop do 2D (Sprite2D nao centrado).
static func rect_sprite_px(prop: Dictionary) -> Rect2:
	var s := float(prop.get("scale", 1.0))
	var pos := vec2(prop.get("pos", []))
	var off := vec2(prop.get("offset", []))
	var tam := tamanho_textura(str(prop.get("texture", "")))
	return Rect2(pos + off * s, tam * s)


## Caixa envolvente das colisoes do prop (px, relativas ao mundo). Rect2() se nao tiver.
static func rect_colisoes_px(prop: Dictionary) -> Rect2:
	var pos := vec2(prop.get("pos", []))
	var total := Rect2()
	var primeiro := true
	for c in prop.get("collisions", []):
		if typeof(c) != TYPE_ARRAY or c.size() < 4:
			continue
		var r := Rect2(pos.x + float(c[0]), pos.y + float(c[1]), float(c[2]), float(c[3]))
		total = r if primeiro else total.merge(r)
		primeiro = false
	return total


# ------------------------------------------------------------ mascara do chao (minimapa)

## Classifica cada pixel do minimapa por cor (HSV) em GRAMA / PEDRA / TERRA / AGUA.
## O minimapa tem os props desenhados por cima (arvores, casas, fonte, muros): os retangulos
## dos sprites em `tapar_px` (px do mundo) viram DESCONHECIDO e sao preenchidos pela classe
## conhecida mais proxima na linha ou na coluna (agua solta, longe da borda, tambem). Devolve {"classes": PackedByteArray, "largura", "altura",
## "m_por_texel"}. `reducao` = quantos pixels do minimapa viram 1 texel (2 -> 900x720, 0,22 m).
static func classificar_minimapa(id: String, tapar_px: Array, reducao := 2) -> Dictionary:
	var caminho := str(kit(id).get("minimap", ""))
	var img: Image = null
	if ResourceLoader.exists(caminho):
		var tex := load(caminho) as Texture2D
		if tex:
			img = tex.get_image()
	if img == null and FileAccess.file_exists(caminho):
		img = Image.load_from_file(ProjectSettings.globalize_path(caminho))
	if img == null:
		push_error("Mapa2DDados: minimapa nao encontrado %s" % caminho)
		return {}
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	var mundo_px := tamanho_m(id) * PX_POR_METRO
	var w := img.get_width() / reducao
	var h := img.get_height() / reducao
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var px_por_texel := mundo_px.x / w
	var dados := img.get_data()
	var classes := PackedByteArray()
	classes.resize(w * h)
	for i in w * h:
		var r := dados[i * 3] / 255.0
		var g := dados[i * 3 + 1] / 255.0
		var b := dados[i * 3 + 2] / 255.0
		var mx := maxf(r, maxf(g, b))
		var mn := minf(r, minf(g, b))
		var s := 0.0 if mx <= 0.0 else (mx - mn) / mx
		var hue := 0.0
		if mx > mn:
			if mx == r:
				hue = fmod((g - b) / (mx - mn), 6.0) * 60.0
			elif mx == g:
				hue = ((b - r) / (mx - mn) + 2.0) * 60.0
			else:
				hue = ((r - g) / (mx - mn) + 4.0) * 60.0
			if hue < 0.0:
				hue += 360.0
		var c := DESCONHECIDO
		if hue >= 175.0 and hue <= 230.0 and s > 0.45 and mx > 0.45:
			c = AGUA
		elif hue >= 58.0 and hue <= 160.0 and s > 0.4:
			c = GRAMA
		elif hue <= 48.0 and s >= 0.48 and mx > 0.4:
			c = TERRA
		elif s < 0.46 and mx > 0.55:
			c = PEDRA
		classes[i] = c
	# agua so vale se estiver ligada a borda do mapa (flores e telhados azuis do minimapa nao viram lago)
	_agua_ligada_a_borda(classes, w, h)
	# tapa os props desenhados no minimapa: so os pixels opacos do sprite de cada um
	for t in tapar_px:
		_tapar(classes, w, h, px_por_texel, t)
	_preencher_desconhecidos(classes, w, h)
	return {"classes": classes, "largura": w, "altura": h, "m_por_texel": px_por_texel / PX_POR_METRO}


## `t` e um Rect2 (px do mundo) ou {"rect": Rect2, "imagem": Image, "flip_h": bool}:
## com imagem, so os texels em que o sprite e opaco (alfa > 0,5) viram DESCONHECIDO.
static func _tapar(classes: PackedByteArray, w: int, h: int, px_por_texel: float, t) -> void:
	var rr: Rect2 = t if t is Rect2 else t["rect"]
	var img: Image = null if t is Rect2 else t.get("imagem")
	var flip: bool = false if t is Rect2 else bool(t.get("flip_h", false))
	var x0 := clampi(int(rr.position.x / px_por_texel), 0, w - 1)
	var y0 := clampi(int(rr.position.y / px_por_texel), 0, h - 1)
	var x1 := clampi(int(rr.end.x / px_por_texel), 0, w - 1)
	var y1 := clampi(int(rr.end.y / px_por_texel), 0, h - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if img:
				var u := ((x + 0.5) * px_por_texel - rr.position.x) / rr.size.x
				var v := ((y + 0.5) * px_por_texel - rr.position.y) / rr.size.y
				if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
					continue
				if flip:
					u = 1.0 - u
				if img.get_pixel(int(u * img.get_width()), int(v * img.get_height())).a < 0.5:
					continue
			classes[y * w + x] = DESCONHECIDO


## Imagem do sprite (para saber onde ele e opaco). null se nao der para ler.
static var _cache_imagens: Dictionary = {}

static func imagem_sprite(caminho: String) -> Image:
	if _cache_imagens.has(caminho):
		return _cache_imagens[caminho]
	if caminho == "" or not ResourceLoader.exists(caminho):
		return null
	var tex := load(caminho) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image()
	if img and img.is_compressed():
		img.decompress()
	_cache_imagens[caminho] = img
	return img


## AGUA que nao encosta (por agua) na borda do mapa vira DESCONHECIDO.
static func _agua_ligada_a_borda(classes: PackedByteArray, w: int, h: int) -> void:
	var visto := PackedByteArray()
	visto.resize(w * h)
	var fila := PackedInt32Array()
	for x in w:
		for y in [0, h - 1]:
			var i: int = y * w + x
			if classes[i] == AGUA and visto[i] == 0:
				visto[i] = 1
				fila.append(i)
	for y in h:
		for x in [0, w - 1]:
			var i: int = y * w + x
			if classes[i] == AGUA and visto[i] == 0:
				visto[i] = 1
				fila.append(i)
	var k := 0
	while k < fila.size():
		var i := fila[k]
		k += 1
		var x := i % w
		var y := i / w
		if x > 0 and visto[i - 1] == 0 and classes[i - 1] == AGUA:
			visto[i - 1] = 1
			fila.append(i - 1)
		if x < w - 1 and visto[i + 1] == 0 and classes[i + 1] == AGUA:
			visto[i + 1] = 1
			fila.append(i + 1)
		if y > 0 and visto[i - w] == 0 and classes[i - w] == AGUA:
			visto[i - w] = 1
			fila.append(i - w)
		if y < h - 1 and visto[i + w] == 0 and classes[i + w] == AGUA:
			visto[i + w] = 1
			fila.append(i + w)
	for i in w * h:
		if classes[i] == AGUA and visto[i] == 0:
			classes[i] = DESCONHECIDO


## Preenche DESCONHECIDO com a classe conhecida mais proxima na mesma linha ou coluna (4 varreduras).
static func _preencher_desconhecidos(classes: PackedByteArray, w: int, h: int) -> void:
	var n := w * h
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(1 << 30)
	var melhor := classes.duplicate()
	# linhas
	for y in h:
		var ult := DESCONHECIDO
		var d := 0
		for x in w:
			var i := y * w + x
			if classes[i] != DESCONHECIDO:
				ult = classes[i]
				d = 0
			else:
				d += 1
				if ult != DESCONHECIDO and d < dist[i]:
					dist[i] = d
					melhor[i] = ult
		ult = DESCONHECIDO
		d = 0
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			if classes[i] != DESCONHECIDO:
				ult = classes[i]
				d = 0
			else:
				d += 1
				if ult != DESCONHECIDO and d < dist[i]:
					dist[i] = d
					melhor[i] = ult
	# colunas
	for x in w:
		var ult := DESCONHECIDO
		var d := 0
		for y in h:
			var i := y * w + x
			if classes[i] != DESCONHECIDO:
				ult = classes[i]
				d = 0
			else:
				d += 1
				if ult != DESCONHECIDO and d < dist[i]:
					dist[i] = d
					melhor[i] = ult
		ult = DESCONHECIDO
		d = 0
		for y in range(h - 1, -1, -1):
			var i := y * w + x
			if classes[i] != DESCONHECIDO:
				ult = classes[i]
				d = 0
			else:
				d += 1
				if ult != DESCONHECIDO and d < dist[i]:
					dist[i] = d
					melhor[i] = ult
	for i in n:
		classes[i] = GRAMA if melhor[i] == DESCONHECIDO else melhor[i]


## Textura RGBA8 da mascara: R = pedra, G = terra, B = agua, A = grama (uma classe por canal).
static func textura_mascara(m: Dictionary) -> ImageTexture:
	var w: int = m["largura"]
	var h: int = m["altura"]
	var classes: PackedByteArray = m["classes"]
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	for i in w * h:
		var c := classes[i]
		bytes[i * 4] = 255 if c == PEDRA else 0
		bytes[i * 4 + 1] = 255 if c == TERRA else 0
		bytes[i * 4 + 2] = 255 if c == AGUA else 0
		bytes[i * 4 + 3] = 255 if c == GRAMA else 0
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	return ImageTexture.create_from_image(img)


## Classe no ponto (metros, plano xz).
static func classe_em(m: Dictionary, p_m: Vector2) -> int:
	var w: int = m["largura"]
	var h: int = m["altura"]
	var t: float = m["m_por_texel"]
	var x := clampi(int(p_m.x / t), 0, w - 1)
	var y := clampi(int(p_m.y / t), 0, h - 1)
	return (m["classes"] as PackedByteArray)[y * w + x]
