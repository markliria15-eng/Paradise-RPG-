extends Node3D
# Prototipo 3D (Bloco 1): chao da Floresta, sol com sombra, camera de cima e os tres herois com
# esqueleto. Nao mexe no jogo. Controles: WASD anda (Shift corre), J ataca, K guarda/saca,
# L esquiva, 1/2/3 troca de heroi. Com DEMO=1 roda um roteiro sozinho (para gravar).

const PX_POR_M := 50.0               # 50 px do mundo 2D = 1 metro
const CHUNKS := "res://assets/maps/floresta_v2/chunks/floresta_v2_chunk_%02d_%02d.png"
const CHUNK_PX := Vector2i(400, 320) # imagem do pedaco (o mundo 2D usa 2x isso)
const AREA := Rect2i(3, 3, 6, 6)     # pedacos usados no chao

var sol: DirectionalLight3D
var camera: Camera3D
var herois: Array[Heroi3D] = []
var atual := 0
var legenda: Label

func _ready() -> void:
	_mundo()
	herois.append(_heroi("res://prototipo_3d/modelos/Knight.glb", "1H_Sword",
		["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield", "2H_Sword", "Round_Shield"], Vector3(0, 0, 0)))
	herois.append(_heroi("res://prototipo_3d/modelos/Rogue.glb", "2H_Crossbow",
		["Knife_Offhand", "1H_Crossbow", "Knife", "Throwable"], Vector3(3, 0, 0)))
	herois.append(_heroi("res://prototipo_3d/modelos/Mage.glb", "2H_Staff",
		["Spellbook", "Spellbook_open", "1H_Wand"], Vector3(-3, 0, 0)))
	for h in herois:
		h.costas_xf = _xf_costas("")
	var camada := CanvasLayer.new()
	add_child(camada)
	legenda = Label.new()
	legenda.position = Vector2(30, 640)
	legenda.add_theme_font_size_override("font_size", 30)
	legenda.add_theme_color_override("font_outline_color", Color.BLACK)
	legenda.add_theme_constant_override("outline_size", 10)
	camada.add_child(legenda)
	if OS.get_environment("DEMO") == "1":
		_demo()
	elif OS.get_environment("FOTO") != "":
		_foto(OS.get_environment("FOTO"))

func _heroi(arquivo: String, arma: String, esconder: Array, pos: Vector3) -> Heroi3D:
	var h := Heroi3D.new()
	add_child(h)
	h.position = pos
	h.montar(arquivo, arma, esconder)
	print("heroi ", arquivo.get_file(), " passo andar=%.2f correr=%.2f m/s" % [h.vel_andar, h.vel_correr])
	return h

func _mundo() -> void:
	# chao: os pedacos do mapa da Floresta juntos numa imagem so
	var img := Image.create(CHUNK_PX.x * AREA.size.x, CHUNK_PX.y * AREA.size.y, false, Image.FORMAT_RGBA8)
	for gx in AREA.size.x:
		for gy in AREA.size.y:
			var tex := load(CHUNKS % [AREA.position.x + gx, AREA.position.y + gy]) as Texture2D
			if tex == null:
				continue
			var parte := tex.get_image()
			parte.convert(Image.FORMAT_RGBA8)
			img.blit_rect(parte, Rect2i(Vector2i.ZERO, parte.get_size()), Vector2i(gx * CHUNK_PX.x, gy * CHUNK_PX.y))
	img.generate_mipmaps()
	var tam := Vector2(img.get_width(), img.get_height()) * 2.0 / PX_POR_M
	var chao := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = tam
	chao.mesh = plano
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 1.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	chao.material_override = mat
	add_child(chao)
	# arvores/pedras da floresta como placas em pe (depois viram modelos 3D)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var props := ["tree_big_a22", "tree_big_b25", "tree_small_a29", "bush_a32", "tree_big_c37", "rock_big_a37", "bush_c43", "tree_small_b32"]
	for i in 26:
		var nome: String = props[i % props.size()]
		var tex := load("res://assets/maps/floresta_v2/props/%s.png" % nome) as Texture2D
		if tex == null:
			continue
		var s := Sprite3D.new()
		s.texture = tex
		s.pixel_size = 2.0 / PX_POR_M
		s.offset = Vector2(0, tex.get_height() * 0.5 - 6)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.shaded = true
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(7.0, 22.0)
		s.position = Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		add_child(s)
	# sol de fim de tarde: sombras compridas
	sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-38, -35, 0)
	sol.light_color = Color(1.0, 0.92, 0.8)
	sol.light_energy = 1.15
	sol.shadow_enabled = true
	sol.shadow_opacity = 0.75
	sol.directional_shadow_max_distance = 60.0
	add_child(sol)
	var amb := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.14, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.08
	amb.environment = env
	add_child(amb)
	camera = Camera3D.new()
	camera.fov = 38.0
	add_child(camera)

func _process(delta: float) -> void:
	if herois.is_empty():
		return
	var h := herois[atual]
	var alvo := h.global_position + Vector3(0, 7.5, 7.0)
	camera.global_position = camera.global_position.lerp(alvo, clampf(5.0 * delta, 0, 1)) if camera.global_position != Vector3.ZERO else alvo
	camera.look_at(h.global_position + Vector3(0, 0.9, 0))
	if OS.get_environment("DEMO") == "1" or OS.get_environment("FOTO") != "":
		return
	var dir := Vector3(Input.get_axis("ui_left", "ui_right"), 0, Input.get_axis("ui_up", "ui_down"))
	var corre := Input.is_key_pressed(KEY_SHIFT)
	h.velocidade = dir.normalized() * (h.vel_correr if corre else h.vel_andar) if dir != Vector3.ZERO else Vector3.ZERO

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed):
		return
	var h := herois[atual]
	match (ev as InputEventKey).keycode:
		KEY_J: h.fazer(_ataque_de(atual))
		KEY_K: h.sacar_arma() if h.arma_guardada else h.guardar_arma()
		KEY_L: h.fazer("Dodge_Forward")
		KEY_1, KEY_2, KEY_3: atual = (ev as InputEventKey).keycode - KEY_1

func _ataque_de(i: int) -> String:
	return ["1H_Melee_Attack_Slice_Diagonal", "2H_Ranged_Shoot", "Spellcast_Shoot"][i]

func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout

# ---- fotos de conferencia: FOTO=<lista de animacoes> grava um quadro de cada
func _foto(lista: String) -> void:
	await _esperar(0.5)
	var h := herois[0]
	h.costas_xf = _xf_costas(OS.get_environment("COSTAS"))
	for nome in lista.split(","):
		if nome == "guardar":
			h.guardar_arma()
			await _esperar(1.2)
			h.rotation.y = float(OS.get_environment("GIRO")) if OS.get_environment("GIRO") != "" else PI
			await _esperar(0.3)
		else:
			h.fazer(nome)
			await _esperar(0.45)
		get_viewport().get_texture().get_image().save_png("/tmp/p3d_%s.png" % nome)
	get_tree().quit()

# "x,y,z,rx,ry,rz" (metros e graus) -> posicao da arma guardada, presa no osso do peito
func _xf_costas(txt: String) -> Transform3D:
	var v := [0.05, 0.3, -0.4, 0.0, 0.0, 155.0]
	if txt != "":
		var p := txt.split(",")
		for i in mini(6, p.size()):
			v[i] = float(p[i])
	var b := Basis.from_euler(Vector3(deg_to_rad(v[3]), deg_to_rad(v[4]), deg_to_rad(v[5])))
	return Transform3D(b, Vector3(v[0], v[1], v[2]))

# ---- roteiro para o video
func _texto(t: String) -> void:
	legenda.text = t

# anda fazendo uma curva (passa por varias direcoes) na velocidade pedida
func _andar(h: Heroi3D, vel: float, segs: float, ang0: float, giro: float) -> void:
	var t := 0.0
	while t < segs:
		var a := ang0 + giro * (t / segs)
		h.velocidade = Vector3(sin(a), 0, cos(a)) * vel
		await get_tree().process_frame
		t += get_process_delta_time()
	h.velocidade = Vector3.ZERO

func _acao(h: Heroi3D, nome: String, espera := -1.0) -> void:
	h.fazer(nome)
	var dur := h.anim.get_animation(nome).length if espera < 0 else espera
	await _esperar(dur * 0.95)

func _projetil(h: Heroi3D, cor: Color, magia: bool) -> void:
	var p := MeshInstance3D.new()
	if magia:
		var esf := SphereMesh.new()
		esf.radius = 0.22
		esf.height = 0.44
		p.mesh = esf
	else:
		var c := CylinderMesh.new()
		c.top_radius = 0.025
		c.bottom_radius = 0.025
		c.height = 0.7
		p.mesh = c
		p.rotation.x = PI / 2
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.emission_enabled = magia
	m.emission = cor
	m.emission_energy_multiplier = 3.0
	p.material_override = m
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.omni_range = 3.0
	luz.light_energy = 2.0 if magia else 0.0
	var raiz := Node3D.new()
	raiz.add_child(p)
	raiz.add_child(luz)
	add_child(raiz)
	var frente := Vector3(sin(h.rotation.y), 0, cos(h.rotation.y))
	raiz.global_position = h.global_position + Vector3(0, 1.0, 0) + frente * 0.6
	raiz.rotation.y = h.rotation.y
	var tw := create_tween()
	tw.tween_property(raiz, "global_position", raiz.global_position + frente * 12.0, 0.6)
	tw.tween_callback(raiz.queue_free)

func _virar(h: Heroi3D, ang: float) -> void:
	var tw := create_tween()
	tw.tween_property(h, "rotation:y", ang, 0.25)
	await tw.finished

func _demo() -> void:
	await _esperar(0.4)
	# --- Guerreiro
	atual = 0
	var g := herois[0]
	_texto("Guerreiro: espada presa no osso da mao")
	await _esperar(1.2)
	_texto("Guardar: a espada vai para as costas")
	g.guardar_arma()
	await _esperar(1.4)
	_texto("Andando: o passo acompanha a velocidade (sem deslizar)")
	await _andar(g, 0.9, 4.0, 0.0, TAU)
	_texto("Correndo: mesma regra")
	await _andar(g, 3.6, 3.0, PI * 0.5, PI)
	await _virar(g, 0.0)
	_texto("Sacar a espada")
	g.sacar_arma()
	await _esperar(1.3)
	_texto("Golpes")
	await _acao(g, "1H_Melee_Attack_Chop")
	await _acao(g, "1H_Melee_Attack_Slice_Diagonal")
	await _acao(g, "1H_Melee_Attack_Stab")
	_texto("Esquiva e levar dano")
	await _acao(g, "Dodge_Forward")
	await _acao(g, "Hit_A")
	# --- Arqueiro (provisorio: besta)
	atual = 1
	var a := herois[1]
	_texto("Arqueiro (provisorio: besta; o arco precisa de animacoes de arco)")
	await _andar(a, 1.0, 2.5, PI, PI * 0.75)
	await _virar(a, 0.6)
	await _acao(a, "2H_Ranged_Aiming", 0.8)
	for i in 2:
		a.fazer("2H_Ranged_Shoot")
		await _esperar(0.15)
		_projetil(a, Color(0.85, 0.75, 0.55), false)
		await _esperar(0.7)
	await _acao(a, "2H_Ranged_Reload")
	_texto("Guardar a besta e correr")
	a.guardar_arma()
	await _esperar(1.3)
	await _andar(a, 3.6, 2.5, 0.6, -PI)
	# --- Mago
	atual = 2
	var m := herois[2]
	_texto("Mago: cajado na mao, conjurar")
	await _andar(m, 1.0, 2.5, 0.0, PI * 0.8)
	await _virar(m, 0.3)
	await _acao(m, "Spellcast_Raise")
	for i in 2:
		m.fazer("Spellcast_Shoot")
		await _esperar(0.3)
		_projetil(m, Color(1.0, 0.45, 0.15), true)
		await _esperar(0.8)
	await _acao(m, "Spellcasting", 1.6)
	# --- sol
	_texto("O sol gira: as sombras mudam com a hora")
	var tw := create_tween()
	tw.tween_property(sol, "rotation_degrees", Vector3(-25, 140, 0), 4.0)
	await _esperar(4.2)
	get_tree().quit()
