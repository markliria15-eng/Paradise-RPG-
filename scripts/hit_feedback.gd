extends RefCounted
class_name HitFeedback

## Sistema unico de "sensacao de impacto" dos golpes (heroi, classes e monstros usam o mesmo).
## Tudo visual e local: nao muda dano, XP, drops, save nem rede.
##   golpe(...)        -> chamado quando um golpe ACERTA: hitstop, tremida, flash, particulas e empurrao
##   levar_golpe(...)  -> quando o heroi (ou um aliado) e atingido: flash e tremida curta
##   numero(...)       -> numero de dano saltando
##   rastro(...)       -> rastro da arma no ataque (arco de "slash")
## forca: 0..1 (0.25 golpe em area, 0.45 golpe normal, 0.7 golpe forte/habilidade, 1.0 golpe que mata).

const FLASH_SHADER := preload("res://assets/shaders/hit_flash.gdshader")

# Ajustes (um lugar so para afinar o "peso" dos golpes)
static var hitstop_min := 0.06
static var hitstop_max := 0.10
static var hitstop_time_scale := 0.05
static var tremida_min := 4.0   # rodada 1 dos jurados: antes 1,5..8 lia como tremedeira, nao impacto
static var tremida_max := 14.0
static var flash_duracao := 0.12
static var particulas_ativas := true
static var ativo := true

static var _hitstop_token := 0
static var _numeros_seguidos := 0
static var _ultimo_numero_ms := 0
static var _shake_tween: Tween
static var _mat_particulas: ParticleProcessMaterial
static var _tex_particula: Texture2D


static func golpe(world: Node, camera: Camera2D, alvo: Node2D, de_onde: Vector2, forca: float, area: bool = false, cor: Color = Color(1.0, 0.95, 0.75)) -> void:
	if world == null or alvo == null or not is_instance_valid(alvo):
		return
	forca = clampf(forca, 0.0, 1.0)
	if alvo.has_method("apply_hit_reaction"):
		# tranco curto: ~16 px no golpe comum, ~28 no forte (o alcance da espada e 60 px;
		# antes empurrava ~80 px e o monstro saia do alcance a cada golpe)
		alvo.call("apply_hit_reaction", de_onde, lerpf(220.0, 380.0, forca) * (0.6 if area else 1.0))
	if not ativo:
		return
	var sprite := _sprite_de(alvo)
	if sprite != null:
		piscar(sprite, 1.0)
	particulas(world, alvo.global_position + Vector2(0, -16), de_onde, forca, cor)
	GolpeFx.estrela(world, alvo.global_position + Vector2(randf_range(-6, 6), -24), cor, lerpf(22.0, 46.0, forca) * (0.7 if area else 1.0))
	var dir := de_onde.direction_to(alvo.global_position) if de_onde.distance_to(alvo.global_position) > 1.0 else Vector2.ZERO
	if area:
		return  # no golpe em area a pausa e a tremida saem uma vez so (main_companheiros._player_area_attack)
	hitstop(world, lerpf(hitstop_min, hitstop_max, forca))
	tremer(camera, lerpf(tremida_min, tremida_max, forca), lerpf(0.10, 0.26, forca), dir)


static func levar_golpe(camera: Camera2D, alvo: Node2D, forca: float = 0.4) -> void:
	if not ativo or alvo == null or not is_instance_valid(alvo):
		return
	var sprite := _sprite_de(alvo)
	if sprite != null:
		piscar(sprite, 0.7)
	tremer(camera, lerpf(0.8, 1.5, clampf(forca, 0.0, 1.0)), 0.12)  # apanhar: so um toque, para nao virar ruido


static func _sprite_de(no: Node) -> CanvasItem:
	var s = no.get("sprite")
	if s is CanvasItem:
		return s
	return no.get_node_or_null("Sprite2D") as CanvasItem


## Flash: pinta o desenho inteiro de branco (shader) e volta. Se o desenho ja usa outro material, usa o brilho do modulate.
static func piscar(sprite: CanvasItem, intensidade: float = 1.0, cor: Color = Color.WHITE) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	var mat := sprite.material as ShaderMaterial
	if sprite.material == null:
		mat = ShaderMaterial.new()
		mat.shader = FLASH_SHADER
		sprite.material = mat
	if mat == null or mat.shader != FLASH_SHADER:
		var antes := sprite.modulate
		sprite.modulate = Color(2.4, 2.4, 2.4, antes.a)
		var tw0 := sprite.create_tween()
		tw0.tween_property(sprite, "modulate", antes, flash_duracao)
		return
	mat.set_shader_parameter("flash_color", cor)
	mat.set_shader_parameter("flash", intensidade)
	var anterior = sprite.get_meta("_hf_tween") if sprite.has_meta("_hf_tween") else null
	if anterior is Tween and (anterior as Tween).is_valid():
		(anterior as Tween).kill()
	var tw := sprite.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(flash_duracao * 0.35)
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("flash", v)
	, intensidade, 0.0, flash_duracao * 0.65)
	sprite.set_meta("_hf_tween", tw)


static func hitstop(world: Node, duracao: float) -> void:
	if world == null or not world.is_inside_tree():
		return
	var tree := world.get_tree()
	if tree == null or tree.paused:
		return
	HitFeedback._hitstop_token += 1
	var token := HitFeedback._hitstop_token
	Engine.time_scale = hitstop_time_scale
	# ignore_time_scale = true: o timer conta o tempo real, sem a desaceleracao.
	tree.create_timer(duracao, true, false, true).timeout.connect(func() -> void:
		if token == HitFeedback._hitstop_token:
			Engine.time_scale = 1.0
	)


# dir: o "soco" vai na direcao do golpe (mais peso que a tremida so aleatoria)
static func tremer(camera: Camera2D, intensidade: float, duracao: float, dir := Vector2.ZERO) -> void:
	if camera == null or not is_instance_valid(camera) or not camera.is_inside_tree():
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = camera.create_tween()
	_shake_tween.set_ignore_time_scale(true)
	_shake_tween.tween_method(func(t: float) -> void:
		if is_instance_valid(camera):
			var resta := (1.0 - t) * (1.0 - t)
			var aleatorio := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
			camera.offset = (dir * (1.0 if dir != Vector2.ZERO else 0.0) + aleatorio * (0.35 if dir != Vector2.ZERO else 1.0)) * intensidade * resta
	, 0.0, 1.0, duracao)
	_shake_tween.tween_callback(func() -> void:
		if is_instance_valid(camera):
			camera.offset = Vector2.ZERO
	)


## Faiscas de impacto (GPUParticles2D, material e textura compartilhados: barato no celular).
static func particulas(world: Node, em: Vector2, de_onde: Vector2, forca: float, cor: Color = Color(1.0, 0.95, 0.75)) -> void:
	if not particulas_ativas or world == null or not world.is_inside_tree():
		return
	# object pooling: reaproveita emissores que ja terminaram (criar um GPUParticles2D por golpe
	# aloca buffer na placa de video toda vez; no celular isso pesa em briga com muitos monstros)
	var p: GPUParticles2D = _do_pool(world, "_hf_pool_faiscas") as GPUParticles2D
	if p == null:
		p = GPUParticles2D.new()
		p.process_material = _material_particulas()
		p.texture = _textura_particula()
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = 26
		p.lifetime = 0.34
		p.local_coords = false
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.z_as_relative = false
		p.z_index = 2000
		world.add_child(p)
		p.finished.connect(func() -> void: _devolver_ao_pool(world, "_hf_pool_faiscas", p))
	p.visible = true
	p.amount_ratio = lerpf(10.0, 26.0, forca) / 26.0
	p.modulate = cor
	var dir := de_onde.direction_to(em) if de_onde.distance_to(em) > 1.0 else Vector2.UP
	p.rotation = dir.angle()
	p.scale = Vector2.ONE * lerpf(0.8, 1.3, forca)
	p.global_position = em
	p.restart()


## Pool de objetos guardado no proprio mundo (morre junto quando o mapa troca).
static func _do_pool(world: Node, chave: String) -> Node:
	if not world.has_meta(chave):
		return null
	var livres: Array = world.get_meta(chave)
	while not livres.is_empty():
		var n = livres.pop_back()
		if is_instance_valid(n) and n.get_parent() == world:
			return n
	return null


static func _devolver_ao_pool(world: Node, chave: String, n: CanvasItem) -> void:
	if not is_instance_valid(world) or not is_instance_valid(n):
		return
	n.visible = false
	var livres: Array = world.get_meta(chave) if world.has_meta(chave) else []
	if livres.size() >= 24:
		n.queue_free()
		return
	livres.append(n)
	world.set_meta(chave, livres)


static func _material_particulas() -> ParticleProcessMaterial:
	if _mat_particulas == null:
		var m := ParticleProcessMaterial.new()
		m.direction = Vector3(1, 0, 0)
		m.spread = 65.0
		m.initial_velocity_min = 110.0
		m.initial_velocity_max = 250.0
		m.gravity = Vector3(0, 220, 0)
		m.damping_min = 260.0
		m.damping_max = 420.0
		m.scale_min = 0.6
		m.scale_max = 1.4
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 1))
		ramp.add_point(0.45, Color(1.0, 0.75, 0.35, 1.0))
		ramp.set_color(ramp.get_point_count() - 1, Color(1.0, 0.35, 0.1, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = ramp
		m.color_ramp = gt
		var curva := Curve.new()
		curva.add_point(Vector2(0, 1))
		curva.add_point(Vector2(1, 0.2))
		var ct := CurveTexture.new()
		ct.curve = curva
		m.scale_curve = ct
		_mat_particulas = m
	return _mat_particulas


static func _textura_particula() -> Texture2D:
	if _tex_particula == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 1))
		for c in [Vector2i(0, 0), Vector2i(3, 0), Vector2i(0, 3), Vector2i(3, 3)]:
			img.set_pixelv(c, Color(1, 1, 1, 0))
		_tex_particula = ImageTexture.create_from_image(img)
	return _tex_particula


## Numero de dano que salta: sobe num arco para o lado, quica e some.
static func numero(world: Node, pos: Vector2, texto: String, cor: Color, grande: bool = false) -> void:
	if world == null or not world.is_inside_tree():
		return
	var label: Label = _do_pool(world, "_hf_pool_numeros") as Label
	if label == null:
		label = Label.new()
		label.z_as_relative = false
		label.z_index = 3000
		label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.05, 0.95))
		label.pivot_offset = Vector2(20, 12)
		world.add_child(label)
	label.text = texto
	label.visible = true
	label.modulate = Color.WHITE
	label.add_theme_font_size_override("font_size", 34 if grande else 24)
	label.add_theme_color_override("font_color", Color("#fff2a8") if cor == Color.WHITE else cor)
	label.add_theme_constant_override("outline_size", 8 if grande else 6)
	label.scale = Vector2(0.4, 0.4)
	# numeros seguidos abrem em leque (no golpe em area caiam todos no mesmo ponto)
	_numeros_seguidos = (_numeros_seguidos + 1) if Time.get_ticks_msec() - _ultimo_numero_ms < 120 else 0
	_ultimo_numero_ms = Time.get_ticks_msec()
	var lado := -1.0 if _numeros_seguidos % 2 == 0 else 1.0
	var x0 := pos.x + randf_range(-8.0, 8.0)
	var dx := lado * (14.0 + 10.0 * (_numeros_seguidos % 4) + randf_range(0.0, 6.0))
	var alto := 34.0 if grande else 24.0
	label.position = Vector2(x0, pos.y)
	var tw := label.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(label, "scale", Vector2(1.35, 1.35) if grande else Vector2(1.1, 1.1), 0.08)
	tw.tween_property(label, "scale", Vector2(1.15, 1.15) if grande else Vector2.ONE, 0.08)
	# arco: sobe e cai para o lado (parabola), quica pequeno e some
	tw.parallel().tween_method(func(t: float) -> void:
		if is_instance_valid(label):
			var y := -alto * 4.0 * t * (1.0 - t) - 8.0 * t
			label.position = Vector2(x0 + dx * t, pos.y + y)
	, 0.0, 1.0, 0.5)
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(label):
			label.position = Vector2(x0 + dx + dx * 0.2 * t, pos.y - 8.0 - 6.0 * 4.0 * t * (1.0 - t))
	, 0.0, 1.0, 0.18)
	tw.tween_property(label, "modulate", Color(1, 1, 1, 0), 0.3)
	tw.tween_callback(func() -> void: _devolver_ao_pool(world, "_hf_pool_numeros", label))


## Rastro da arma: um arco de "slash" na frente do heroi, na direcao do golpe, que aparece rapido e some.
static func rastro(world: Node, centro: Vector2, direcao: Vector2, cor: Color = Color(1, 1, 1), raio: float = 34.0, abertura_graus: float = 150.0) -> void:
	if not ativo or world == null or not world.is_inside_tree():
		return
	if direcao.length() < 0.01:
		direcao = Vector2.RIGHT
	var linha := Line2D.new()
	linha.width = 9.0
	linha.joint_mode = Line2D.LINE_JOINT_ROUND
	linha.begin_cap_mode = Line2D.LINE_CAP_ROUND
	linha.end_cap_mode = Line2D.LINE_CAP_ROUND
	linha.antialiased = false
	linha.z_as_relative = false
	linha.z_index = 1990
	var largura := Curve.new()
	largura.add_point(Vector2(0, 0.1))
	largura.add_point(Vector2(0.75, 1.0))
	largura.add_point(Vector2(1, 0.35))
	linha.width_curve = largura
	var g := Gradient.new()
	g.set_color(0, Color(cor.r, cor.g, cor.b, 0.0))
	g.set_color(1, Color(1, 1, 1, 0.95))
	linha.gradient = g
	world.add_child(linha)
	linha.global_position = centro
	var base := direcao.angle()
	var meio := deg_to_rad(abertura_graus) * 0.5
	var passos := 14
	var tw := linha.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(linha):
			return
		var pts := PackedVector2Array()
		var fim := -meio + 2.0 * meio * t
		var ini := maxf(-meio, fim - deg_to_rad(110.0))
		for i in range(passos + 1):
			var a := base + lerpf(ini, fim, float(i) / passos)
			pts.append(Vector2(cos(a), sin(a) * 0.75) * raio)
		linha.points = pts
	, 0.0, 1.0, 0.09)
	tw.tween_property(linha, "modulate", Color(1, 1, 1, 0), 0.14)
	tw.tween_callback(linha.queue_free)
