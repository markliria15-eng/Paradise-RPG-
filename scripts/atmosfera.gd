extends Node
## Autoload Atmosfera (Fase Atmosfera, etapa 2): qualidade grafica, luzes que acendem
## sozinhas quando escurece (DayNightCycle.escuridao) e textos do mundo que nao escurecem.
##
## As luzes sao achadas pela TEXTURA dos objetos do mapa (casas, tochas): qualquer mapa
## que usar essas texturas ganha as luzes sem mexer no mapa. Pontos em pixels da textura.

signal qualidade_mudou(nivel: int)

enum Qualidade { BAIXA, MEDIA, ALTA }
const NOMES_QUALIDADE := ["Baixa", "Media", "Alta"]
const CFG := "user://graficos.cfg"

## [x, y, tipo] em pixels da textura. tipos: janela (brilho no vidro), lampiao, tocha, forja.
const LUZES_TEXTURA := {
	"01_Master_House.png": [[279, 522, "janela"], [974, 521, "janela"], [300, 754, "janela"], [951, 754, "janela"],
		[299, 936, "janela"], [953, 936, "janela"], [497, 903, "lampiao"], [756, 901, "lampiao"]],
	"02_Healer_House.png": [[274, 764, "janela"], [466, 835, "janela"], [796, 836, "janela"]],
	"03_Merchant_House.png": [[589, 604, "janela"], [779, 492, "janela"]],
	"04_Blacksmith_House.png": [[567, 586, "janela"], [322, 818, "janela"], [900, 815, "forja"]],
	"05_Villager_House_A.png": [[418, 816, "janela"], [828, 816, "janela"]],
	"06_Villager_House_B.png": [[445, 846, "janela"], [810, 846, "janela"]],
	"torch_0.png": [[26, 32, "tocha"]],
	"decor_torch.png": [[25, 16, "tocha"]],
}
# tipo -> [raio da luz em px do mundo, cor, energia, tremula, tamanho do brilho em px da textura]
const TIPOS := {
	"janela": [0.0, Color(1.0, 0.78, 0.42), 0.0, false, 74.0],
	"lampiao": [170.0, Color(1.0, 0.8, 0.45), 0.85, true, 90.0],
	"tocha": [290.0, Color(1.0, 0.66, 0.32), 1.3, true, 70.0],
	"forja": [300.0, Color(1.0, 0.5, 0.2), 1.1, true, 200.0],
}

## Raio (px do mundo) e forca da lanterna do jogador.
@export var lanterna_raio := 300.0
@export var lanterna_energia := 0.95
@export var lanterna_cor := Color(1.0, 0.86, 0.62)

var qualidade := Qualidade.ALTA
var _luzes: Array = []    # {no, energia, tremula, fase, tipo}
var _brilhos: Array = []  # Sprite2D aditivos nas janelas/chamas
var _lanterna: PointLight2D
var _tex_luz: GradientTexture2D
var _tex_brilho: GradientTexture2D
var _mat_sem_sombra := CanvasItemMaterial.new()
var _mat_brilho := CanvasItemMaterial.new()
var _t := 0.0
var _tex_sombra: Texture2D
var _mat_agua: ShaderMaterial
var _aguas: Array = []
var _mat_sombra_cenario: ShaderMaterial
var _cache_sombra := {}          # "caminho|flip|baixa" -> {tex, pos, escala} (vale para todos os mapas)
var _sombras_cenario: Array = [] # {s: Sprite2D, no: Node2D, tex: Texture2D}
## Casas nao ganham sombra oval (sao grandes demais); arvores e objetos altos ganham.
const SEM_SOMBRA := ["01_Master_House.png", "02_Healer_House.png", "03_Merchant_House.png",
	"04_Blacksmith_House.png", "05_Villager_House_A.png", "06_Villager_House_B.png"]
const NOMES_AGUA := ["EldoriaWater", "ForestLakeWater"]
## Camada de luz 2 = so o chao recebe sombra das luzes (de cima, a sombra cai no chao).
const MASCARA_CHAO := 2

## Sombra de cenario (arvores, pedras, arbustos): uma textura por desenho (gerada uma vez e
## guardada), no filho da arvore com z ABSOLUTO -99 = acima do chao (-102..-99) e abaixo da
## sombra das unidades (-98). Canal R = sombra de contato no pe; canal G = sombra projetada
## (silhueta da copa deitada no chao para baixo-direita, sol do alto a esquerda).
## Na qualidade Baixa so a de contato (textura pequena, sem copa).
const Z_SOMBRA_CENARIO := -99
const SOMBRA_CELULA := 4.0                        # px da textura por pixel da sombra (barato e macio)
const SOMBRA_PROJECAO := Vector2(0.40, 0.24)      # deslocamento do chao por px de altura (x, y)
const SOMBRA_COR := Color(0.07, 0.09, 0.19)        # fria: azul-arroxeado escuro, nunca marrom/preto
const SOMBRA_FORCA_CONTATO := 0.58
const SOMBRA_FORCA_COPA := 0.35
## [prefixos/trechos do arquivo, tipo]. Tipo muda so a largura da sombra de contato.
const TIPOS_CENARIO := [
	[["tree", "arvore", "decor_tree", "pine", "pinheiro", "palm", "palmeira"], "arvore"],
	[["rock", "pedra", "stalagmite", "boulder"], "pedra"],
	[["bush", "arbusto", "stump", "toco"], "arbusto"],
]
const NAO_E_CENARIO := ["waterfall", "cachoeira", "_shadow", "sombra"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat_sem_sombra.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_mat_brilho.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_mat_brilho.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_tex_luz = _radial(256, [Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)], [0.0, 0.35, 1.0])
	_tex_brilho = _radial(64, [Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)], [0.0, 0.4, 1.0])
	var cfg := ConfigFile.new()
	var padrao := Qualidade.MEDIA if OS.has_feature("mobile") else Qualidade.ALTA
	qualidade = padrao
	if cfg.load(CFG) == OK:
		qualidade = clampi(int(cfg.get_value("graficos", "qualidade", padrao)), 0, 2)
	get_tree().node_added.connect(_ao_adicionar_no)
	_tex_sombra = load("res://assets/sprites/decor_shadow_soft.png")
	_mat_agua = ShaderMaterial.new()
	_mat_agua.shader = load("res://assets/shaders/agua.gdshader")
	_mat_sombra_cenario = ShaderMaterial.new()
	_mat_sombra_cenario.shader = load("res://assets/shaders/sombra_cenario.gdshader")

func definir_qualidade(nivel: int) -> void:
	var baixa_antes := qualidade == Qualidade.BAIXA
	qualidade = clampi(nivel, 0, 2)
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	cfg.set_value("graficos", "qualidade", qualidade)
	cfg.save(CFG)
	qualidade_mudou.emit(qualidade)
	if baixa_antes != (qualidade == Qualidade.BAIXA):
		for e in _sombras_cenario:
			if is_instance_valid(e["s"]):
				_aplicar_sombra_cenario(e)
	_atualizar(true)

## Chamado pelo main depois de carregar um mapa.
func preparar_mapa(main: Node) -> void:
	_luzes = _luzes.filter(func(l): return is_instance_valid(l["no"]) and not l["no"].is_queued_for_deletion())
	_brilhos = _brilhos.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	var mundo: Node = main.get("world")
	if mundo != null:
		for no in mundo.find_children("*", "Node2D", true, false):
			if no is Sprite2D or no is AnimatedSprite2D:
				_luzes_do_objeto(no)
	if mundo != null:
		# parametros a cada mapa: definidos so no _ready, o renderizador de compatibilidade
		# nao chegava a recebe-los (a sombra ficava invisivel)
		_mat_sombra_cenario.set_shader_parameter("cor", SOMBRA_COR)
		_mat_sombra_cenario.set_shader_parameter("forca_contato", SOMBRA_FORCA_CONTATO)
		_mat_sombra_cenario.set_shader_parameter("forca_copa", SOMBRA_FORCA_COPA)
		_sombras_e_agua(main, mundo)
	var jogador: Node2D = main.get("player")
	if jogador != null and (_lanterna == null or not is_instance_valid(_lanterna) or _lanterna.get_parent() != jogador):
		_lanterna = _nova_luz(lanterna_raio, lanterna_cor)
		_lanterna.name = "Lanterna"
		_lanterna.position = Vector2(0, -30)
		_lanterna.set_meta("faz_sombra", true)
		jogador.add_child(_lanterna)
	if jogador != null:
		_sombra_oval(jogador)
	_atualizar(true)

func _luzes_do_objeto(no: Node2D) -> void:
	if no.has_meta("atmosfera_luzes"):
		return
	var tex: Texture2D = no.texture if no is Sprite2D else (no as AnimatedSprite2D).sprite_frames.get_frame_texture((no as AnimatedSprite2D).animation, 0)
	if tex == null:
		return
	var arquivo := tex.resource_path.get_file()
	if not LUZES_TEXTURA.has(arquivo):
		return
	no.set_meta("atmosfera_luzes", true)
	var centered: bool = no.centered
	var offset: Vector2 = no.offset
	var flip: bool = no.flip_h
	var tam := tex.get_size()
	var escala := absf(no.scale.x)
	var janelas: Array = []
	for p in LUZES_TEXTURA[arquivo]:
		var tipo := str(p[2])
		var dados: Array = TIPOS[tipo]
		var px := Vector2(float(p[0]), float(p[1]))
		if flip:
			px.x = tam.x - px.x
		var local := px + offset - (tam * 0.5 if centered else Vector2.ZERO)
		# brilho aditivo em cima do vidro/chama (some de dia)
		var b := Sprite2D.new()
		b.texture = _tex_brilho
		b.material = _mat_brilho
		b.modulate = Color(dados[1], 0.0)
		b.position = local
		b.scale = Vector2.ONE * float(dados[4]) / 64.0
		no.add_child(b)
		_brilhos.append(b)
		if tipo == "janela":
			janelas.append(local)
		else:
			var l := _nova_luz(float(dados[0]) / escala, dados[1])
			l.position = local
			no.add_child(l)
			_luzes.append({"no": l, "energia": float(dados[2]), "tremula": bool(dados[3]), "fase": randf() * 10.0, "tipo": tipo})
	if not janelas.is_empty():
		# uma luz por casa (barata): no meio das janelas, um pouco abaixo, cobrindo a frente
		var meio := Vector2.ZERO
		var minx := INF
		var maxx := -INF
		for j in janelas:
			meio += j
			minx = minf(minx, j.x)
			maxx = maxf(maxx, j.x)
		meio /= janelas.size()
		var l := _nova_luz(maxf(260.0, (maxx - minx) * 0.75 + 220.0), TIPOS["janela"][1])
		l.position = meio + Vector2(0, 90)
		no.add_child(l)
		_luzes.append({"no": l, "energia": 0.6, "tremula": false, "fase": 0.0, "tipo": "casa"})

func _sombras_e_agua(main: Node, mundo: Node) -> void:
	# agua viva
	_aguas.clear()
	for nome in NOMES_AGUA:
		var agua := mundo.get_node_or_null(nome) as CanvasItem
		if agua != null:
			if Clima.get("_tex_ruido") != null:
				_mat_agua.set_shader_parameter("ruido", Clima._tex_ruido)
			agua.material = _mat_agua
			_aguas.append(agua)
	# chao recebe as sombras das luzes
	for no in get_tree().get_nodes_in_group("map_stream"):
		(no as CanvasItem).light_mask = 1 | MASCARA_CHAO
	# sombra embaixo de arvores e objetos altos
	_sombras_cenario = _sombras_cenario.filter(func(e): return is_instance_valid(e["s"]))
	for no in mundo.find_children("*", "Node2D", true, false):
		if not (no is Sprite2D or no is AnimatedSprite2D) or no.is_in_group("map_stream") or no.has_meta("sombra_oval"):
			continue
		var n2 := no as Node2D
		if n2.z_index <= -100 or n2.get_parent() != mundo:
			continue
		var tex: Texture2D = (no as Sprite2D).texture if no is Sprite2D else null
		if no is AnimatedSprite2D:
			var a := no as AnimatedSprite2D
			tex = a.sprite_frames.get_frame_texture(a.animation, 0) if a.sprite_frames != null else null
		if tex == null or SEM_SOMBRA.has(tex.resource_path.get_file()):
			continue
		# arvores, pedras e arbustos: contato no pe + copa projetada (texturas guardadas)
		if no is Sprite2D and not _tipo_cenario(tex).is_empty() and tex.get_height() >= 24:
			if _sombra_cenario(no as Sprite2D, tex):
				continue
		if tex.get_height() < 100:
			continue
		var centrado: bool = no.centered
		var off: Vector2 = no.offset
		var largura := tex.get_width() * 0.62
		var base_x := (0.0 if centrado else off.x + tex.get_width() * 0.5)
		var base_y := (tex.get_height() * 0.5 + off.y if centrado else 0.0) - 4.0
		_pendurar_sombra(n2, Vector2(base_x, base_y), largura, 0.55)
	# NPCs
	for npc in get_tree().get_nodes_in_group("npcs"):
		_sombra_oval(npc)
	# sombras da lanterna (so na qualidade Alta): paredes das casas, troncos e objetos.
	# Tochas e lampioes nao fazem sombra: a propria base deles apagaria o chao da frente.
	var velho := mundo.get_node_or_null("Oclusores")
	if velho != null:
		velho.free()
	if qualidade == Qualidade.ALTA:
		var raiz := Node2D.new()
		raiz.name = "Oclusores"
		mundo.add_child(raiz)
		for o in main.get("solid_obstacles"):
			var pts := PackedVector2Array()
			if o["type"] == "rect":
				var r: Rect2 = o["rect"]
				if r.size.x > 1500.0 or r.size.y > 1500.0:
					continue  # bordas do mapa
				pts = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
			else:
				var c: Vector2 = o["center"]
				var raio: float = o["radius"]
				for i in 8:
					pts.append(c + Vector2.RIGHT.rotated(TAU * i / 8.0) * raio)
			var pol := OccluderPolygon2D.new()
			pol.polygon = pts
			pol.cull_mode = OccluderPolygon2D.CULL_DISABLED
			var occ := LightOccluder2D.new()
			occ.occluder = pol
			occ.occluder_light_mask = MASCARA_CHAO
			raiz.add_child(occ)

## Sombra oval nos pes de um personagem (calcula pelos pixels visiveis do sprite).
func _sombra_oval(no: Node) -> void:
	if no == null or no.has_meta("sombra_oval"):
		return
	for filho in no.get_children():
		if filho is Sprite2D and (filho as Sprite2D).texture == _tex_sombra:
			no.set_meta("sombra_oval", true)  # ja tem sombra (jogador/inimigos)
			return
	var spr := no.get_node_or_null("Sprite2D") as Sprite2D
	if spr == null or spr.texture == null:
		return
	var img := spr.texture.get_image()
	var usado := Rect2(Vector2.ZERO, spr.texture.get_size())
	if img != null:
		usado = Rect2(img.get_used_rect())
	var tam := spr.texture.get_size()
	var topo_esq := (-tam * 0.5 if spr.centered else Vector2.ZERO) + spr.offset
	var pe := Vector2(usado.position.x + usado.size.x * 0.5, usado.end.y) + topo_esq
	var pe_local := spr.position + pe * spr.scale
	_pendurar_sombra(no as Node2D, pe_local + Vector2(0, -2), usado.size.x * absf(spr.scale.x) * 0.55, 0.5)

func _pendurar_sombra(no: Node2D, pos: Vector2, largura: float, alfa: float) -> void:
	no.set_meta("sombra_oval", true)
	var s := Sprite2D.new()
	s.name = "SombraOval"
	s.texture = _tex_sombra
	s.position = pos
	var esc := largura / float(_tex_sombra.get_width())
	s.scale = Vector2(esc, esc * 0.9)
	s.modulate = Color(1, 1, 1, alfa)
	s.show_behind_parent = true
	s.z_index = -1
	no.add_child(s)

func _tipo_cenario(tex: Texture2D) -> String:
	var arquivo := tex.resource_path.get_file().to_lower()
	if arquivo.is_empty():
		return ""
	for n in NAO_E_CENARIO:
		if arquivo.contains(n):
			return ""
	for par in TIPOS_CENARIO:
		for trecho in par[0]:
			if arquivo.contains(trecho):
				return par[1]
	return ""

## Pendura a sombra de cenario como filho do objeto: some junto quando o Lenhador corta a
## arvore (o desenho fica invisivel), nao herda o material de vento (tem material proprio,
## e o Clima so mexe em quem esta sem material) e nao balanca: o vento so move o desenho.
func _sombra_cenario(no: Sprite2D, tex: Texture2D) -> bool:
	var e := {"s": null, "no": no, "tex": tex}
	if _dados_sombra(e).is_empty():
		return false
	no.set_meta("sombra_oval", true)
	var s := Sprite2D.new()
	s.name = "SombraCenario"
	s.centered = false
	s.z_as_relative = false
	s.z_index = Z_SOMBRA_CENARIO
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = _mat_sombra_cenario
	e["s"] = s
	no.add_child(s)
	_aplicar_sombra_cenario(e)
	_sombras_cenario.append(e)
	return true

func _aplicar_sombra_cenario(e: Dictionary) -> void:
	var d := _dados_sombra(e)
	var s: Sprite2D = e["s"]
	if d.is_empty():
		s.visible = false
		return
	var no: Sprite2D = e["no"]
	var tex: Texture2D = e["tex"]
	var topo := no.offset - (tex.get_size() * 0.5 if no.centered else Vector2.ZERO)
	s.texture = d["tex"]
	s.position = topo + d["pos"]
	s.scale = d["escala"]
	s.visible = true

func _dados_sombra(e: Dictionary) -> Dictionary:
	var tex: Texture2D = e["tex"]
	var no: Sprite2D = e["no"]
	var baixa := qualidade == Qualidade.BAIXA
	var chave := "%s|%d|%d" % [tex.resource_path, int(no.flip_h), int(baixa)]
	if not _cache_sombra.has(chave):
		_cache_sombra[chave] = _gerar_sombra(tex, no.flip_h, baixa, _tipo_cenario(tex))
	return _cache_sombra[chave]

## Gera (uma vez por desenho) a textura da sombra a partir do alfa do proprio desenho.
## pos = canto da sombra em px da textura do objeto; escala = px da textura por pixel da sombra.
func _gerar_sombra(tex: Texture2D, flip: bool, baixa: bool, tipo: String) -> Dictionary:
	var img := tex.get_image()
	if img == null:
		return {}
	if img.is_compressed():
		img.decompress()
	var w := maxi(2, ceili(img.get_width() / SOMBRA_CELULA))
	var h := maxi(2, ceili(img.get_height() / SOMBRA_CELULA))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var esc := Vector2(float(tex.get_width()) / w, float(tex.get_height()) / h)
	var alfa := PackedFloat32Array()
	alfa.resize(w * h)
	var x0 := w
	var x1 := -1
	var y0 := h
	var y1 := -1
	for y in h:
		for x in w:
			var v := img.get_pixel(w - 1 - x if flip else x, y).a
			alfa[y * w + x] = v
			if v > 0.45:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	if x1 < 0:
		return {}
	# pe: media das colunas opacas nas ultimas linhas do desenho (tronco/raiz/base da pedra)
	var faixa := maxi(1, int(round((y1 - y0 + 1) * 0.07)))
	var soma := 0.0
	var n := 0
	var pe0 := w
	var pe1 := -1
	for y in range(y1 - faixa + 1, y1 + 1):
		for x in range(x0, x1 + 1):
			if alfa[y * w + x] > 0.45:
				soma += x
				n += 1
				pe0 = mini(pe0, x)
				pe1 = maxi(pe1, x)
	var pe_x := soma / maxf(1.0, n)
	var pe_y := float(y1) + 0.5
	var largura_pe := float(pe1 - pe0 + 1)
	var largura := float(x1 - x0 + 1)
	var rx := 0.0
	match tipo:
		"arvore":
			rx = clampf(largura_pe * 1.25, largura * 0.30, largura * 0.46)
		"pedra":
			rx = largura_pe * 0.76
		_:
			rx = largura_pe * 0.72
	rx = maxf(rx, 2.0)
	var ry := maxf(rx * 0.34, 1.5)
	var altura := pe_y - float(y0)
	var proj := Vector2.ZERO if baixa else SOMBRA_PROJECAO
	var borda := 3
	var gx0 := floori(minf(float(x0), pe_x - rx)) - borda
	var gx1 := ceili(maxf(float(x1) + altura * proj.x, pe_x + rx)) + borda
	var gy0 := floori(pe_y - ry) - borda
	var gy1 := ceili(pe_y + ry + altura * proj.y) + borda
	if baixa:
		gx0 = floori(pe_x - rx) - borda
		gx1 = ceili(pe_x + rx) + borda
	var ow := gx1 - gx0 + 1
	var oh := gy1 - gy0 + 1
	var contato := PackedFloat32Array()
	contato.resize(ow * oh)
	var copa := PackedFloat32Array()
	copa.resize(ow * oh)
	for y in oh:
		for x in ow:
			var d := Vector2((x + gx0 + 0.5 - pe_x) / rx, (y + gy0 + 0.5 - (pe_y + ry * 0.15)) / ry).length()
			var t := clampf((1.0 - d) / 0.65, 0.0, 1.0)  # miolo cheio, borda em degrade
			contato[y * ow + x] = t * t * (3.0 - 2.0 * t)
	if not baixa:
		# cada ponto opaco do desenho cai no chao: px de altura vira deslocamento baixo-direita
		for y in range(y0, y1 + 1):
			var alt := maxf(0.0, pe_y - (y + 0.5))
			var sx := alt * proj.x
			var gy := int(round(pe_y + alt * proj.y - 0.5)) - gy0
			if gy < 0 or gy >= oh:
				continue
			# a sombra clareia e espalha longe do pe (penumbra)
			var fade := lerpf(1.0, 0.72, alt / maxf(1.0, altura))
			for x in range(x0, x1 + 1):
				var v := alfa[y * w + x]
				if v < 0.3:
					continue
				var gx := int(round(x + sx)) - gx0
				if gx >= 0 and gx < ow:
					copa[gy * ow + gx] = maxf(copa[gy * ow + gx], v * fade)
		copa = _borrar(copa, ow, oh)
	var saida := Image.create(ow, oh, false, Image.FORMAT_RGBA8)
	for y in oh:
		for x in ow:
			var i := y * ow + x
			saida.set_pixel(x, y, Color(contato[i], copa[i], 0.0, 1.0))
	# metade do tamanho com filtro bom (nativo, rapido): amacia a borda; o filtro linear da
	# placa de video espalha de volta na tela
	var mw := maxi(2, ceili(ow * 0.5))
	var mh := maxi(2, ceili(oh * 0.5))
	saida.resize(mw, mh, Image.INTERPOLATE_LANCZOS)
	return {"tex": ImageTexture.create_from_image(saida), "pos": Vector2(gx0, gy0) * esc,
		"escala": esc * Vector2(float(ow) / mw, float(oh) / mh)}

## Borrao de caixa 3x3 separavel (horizontal + vertical).
func _borrar(src: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(w * h)
	var out := PackedFloat32Array()
	out.resize(w * h)
	for y in h:
		var linha := y * w
		for x in w:
			tmp[linha + x] = (src[linha + maxi(x - 1, 0)] + src[linha + x] + src[linha + mini(x + 1, w - 1)]) / 3.0
	for y in h:
		var cima := maxi(y - 1, 0) * w
		var baixo := mini(y + 1, h - 1) * w
		var linha := y * w
		for x in w:
			out[linha + x] = (tmp[cima + x] + tmp[linha + x] + tmp[baixo + x]) / 3.0
	return out

func _nova_luz(raio: float, cor: Color) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _tex_luz
	l.texture_scale = raio * 2.0 / 256.0
	l.color = cor
	l.energy = 0.0
	l.enabled = false
	l.shadow_item_cull_mask = MASCARA_CHAO
	l.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	l.shadow_filter_smooth = 3.0
	l.shadow_color = Color(0, 0, 0, 0.7)
	return l

func _process(delta: float) -> void:
	_t += delta
	_atualizar(false)

func _atualizar(forcar: bool) -> void:
	var k := smoothstep(0.12, 0.65, DayNightCycle.escuridao())
	var ligado := k > 0.01
	var casas := qualidade != Qualidade.BAIXA
	for i in range(_luzes.size() - 1, -1, -1):
		var d: Dictionary = _luzes[i]
		if not is_instance_valid(d["no"]):
			_luzes.remove_at(i)
			continue
		var l: PointLight2D = d["no"]
		var ativa: bool = ligado and (casas or d["tipo"] != "casa")
		if l.enabled != ativa or forcar:
			l.enabled = ativa
			l.shadow_enabled = qualidade == Qualidade.ALTA and l.has_meta("faz_sombra")
		if ativa:
			var f := 1.0
			if d["tremula"]:
				var fase: float = d["fase"]
				f = 0.86 + 0.09 * sin(_t * 9.0 + fase) + 0.05 * sin(_t * 23.0 + fase * 1.7)
			l.energy = float(d["energia"]) * k * f
	for i in range(_brilhos.size() - 1, -1, -1):
		if not is_instance_valid(_brilhos[i]):
			_brilhos.remove_at(i)
			continue
		var b: Sprite2D = _brilhos[i]
		b.visible = ligado
		if ligado:
			b.modulate.a = k * (0.92 + 0.08 * sin(_t * 7.0 + float(i)))
	_mat_agua.set_shader_parameter("brilho", 1.0 - k * 0.85)
	# sem sol, sem sombra projetada: a copa some a noite; a de contato (pe) fica
	_mat_sombra_cenario.set_shader_parameter("forca_copa", SOMBRA_FORCA_COPA * (1.0 - 0.85 * k))
	_mat_agua.set_shader_parameter("ondas", 0.5 if qualidade == Qualidade.BAIXA else 1.0)
	if _lanterna != null and is_instance_valid(_lanterna):
		_lanterna.shadow_enabled = qualidade == Qualidade.ALTA
		_lanterna.enabled = ligado
		_lanterna.energy = lanterna_energia * k

# Nomes, barras de vida e numeros de dano no mundo continuam legiveis a noite.
func _ao_adicionar_no(no: Node) -> void:
	if not (no is Label or no is ProgressBar or no is TextureProgressBar):
		return
	var c := no as CanvasItem
	if c.material != null or c.get_canvas_layer_node() != null:
		return
	c.material = _mat_sem_sombra

func _radial(tam: int, cores: Array, pontos: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(pontos)
	g.colors = PackedColorArray(cores)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = tam
	t.height = tam
	return t
