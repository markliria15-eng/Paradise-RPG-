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
## Casas nao ganham sombra oval (sao grandes demais); arvores e objetos altos ganham.
const SEM_SOMBRA := ["01_Master_House.png", "02_Healer_House.png", "03_Merchant_House.png",
	"04_Blacksmith_House.png", "05_Villager_House_A.png", "06_Villager_House_B.png"]
const NOMES_AGUA := ["EldoriaWater", "ForestLakeWater"]
## Camada de luz 2 = so o chao recebe sombra das luzes (de cima, a sombra cai no chao).
const MASCARA_CHAO := 2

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

func definir_qualidade(nivel: int) -> void:
	qualidade = clampi(nivel, 0, 2)
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	cfg.set_value("graficos", "qualidade", qualidade)
	cfg.save(CFG)
	qualidade_mudou.emit(qualidade)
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
	# sombra oval embaixo de arvores e objetos altos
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
		if tex == null or SEM_SOMBRA.has(tex.resource_path.get_file()) or tex.get_height() < 100:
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
