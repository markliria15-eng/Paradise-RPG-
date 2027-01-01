extends RefCounted
class_name GolpeFx
# Efeitos de golpe no estilo MazeBreaker (2026-12-13): o golpe "aparece" mais que a arma.
# Tudo visual e local (nao muda dano, rede nem save). Sem imagens: desenhado em codigo.
#   arco(...)      rastro largo da arma, varrendo na direcao do golpe
#   anel(...)      anel branco que abre no golpe em area
#   estrela(...)   estrela de luz no ponto do acerto
#   marca(...)     mancha + brasas no chao que somem devagar
#   fantasmas(...) imagens-fantasma do heroi na esquiva/investida
#   risco(...)     faixa de luz do ponto de partida ao de chegada (investida)

const DESENHO := preload("res://scripts/golpe_fx_desenho.gd")
const ACHATAR := 0.72          # a camera ve o chao inclinado: circulos viram elipses
const MAX_MARCAS := 40
static var ativo := true

static func _novo(world: Node, tipo: String, pos: Vector2, z: int, somar := true) -> Node2D:
	var n: Node2D = DESENHO.new()
	n.tipo = tipo
	n.z_as_relative = false
	# z vem as vezes da altura no mapa (aviso do monstro); o Godot so aceita -4096..4096
	n.z_index = clampi(z, RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)
	if somar:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = m
	world.add_child(n)
	n.global_position = pos
	n.scale = Vector2(1.0, ACHATAR)
	return n

static func arco(world: Node, centro: Vector2, direcao: Vector2, cor: Color, raio := 74.0, abertura_graus := 150.0, espessura := 22.0, sentido := 1.0, z := 1990) -> void:
	if not ativo or world == null or not world.is_inside_tree():
		return
	if direcao.length() < 0.01:
		direcao = Vector2.RIGHT
	var n := _novo(world, "arco", centro, z)
	n.cor = cor
	n.raio = raio
	n.espessura = espessura
	n.abertura = deg_to_rad(abertura_graus)
	n.sentido = sentido
	# angulo no espaco achatado: a direcao no chao vira a mesma direcao na tela
	n.angulo = Vector2(direcao.x, direcao.y / ACHATAR).angle()
	var tw := n.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(n, "t", 1.0, 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(0.04)
	tw.tween_property(n, "alfa", 0.0, 0.18)
	tw.tween_callback(n.queue_free)

static func anel(world: Node, centro: Vector2, raio: float, cor: Color, z := 1989) -> void:
	if not ativo or world == null or not world.is_inside_tree():
		return
	var n := _novo(world, "anel", centro, z)
	n.cor = cor
	n.raio = raio
	n.espessura = clampf(raio * 0.12, 8.0, 22.0)
	var tw := n.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(n, "t", 1.0, 0.28)
	tw.parallel().tween_property(n, "alfa", 0.0, 0.28).set_delay(0.1)
	tw.tween_callback(n.queue_free)

static func estrela(world: Node, pos: Vector2, cor: Color, tamanho := 34.0) -> void:
	if not ativo or world == null or not world.is_inside_tree():
		return
	var n := _novo(world, "estrela", pos, 1995)
	n.scale = Vector2.ONE
	n.cor = cor
	n.raio = tamanho
	n.angulo = randf_range(-0.3, 0.3)
	var tw := n.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(n, "t", 1.0, 0.07)
	tw.tween_property(n, "alfa", 0.0, 0.14)
	tw.tween_callback(n.queue_free)

static func marca(world: Node, pos: Vector2, cor: Color, raio := 30.0) -> void:
	if not ativo or world == null or not world.is_inside_tree():
		return
	var antigas := world.get_tree().get_nodes_in_group("golpe_fx_marca")
	if antigas.size() >= MAX_MARCAS:
		(antigas[0] as Node).queue_free()
	var n := _novo(world, "marca", pos, -90, false)
	n.add_to_group("golpe_fx_marca")
	n.cor = cor
	n.raio = raio
	n.semente = randi()
	n.set_process(false)
	n.queue_redraw()
	var tw := n.create_tween()
	tw.tween_interval(4.0)
	tw.tween_method(func(a: float) -> void:
		if is_instance_valid(n):
			n.alfa = a
			n.queue_redraw()
	, 1.0, 0.0, 2.5)
	tw.tween_callback(n.queue_free)

# imagens-fantasma do sprite atual do heroi enquanto ele esquiva/avanca
static func fantasmas(quem: Node2D, sprite: Sprite2D, duracao: float, cor := Color(0.55, 0.8, 1.0)) -> void:
	if not ativo or quem == null or sprite == null or not quem.is_inside_tree():
		return
	var mundo := quem.get_parent()
	var n := int(ceil(duracao / 0.035))
	var tw := quem.create_tween()
	for i in n:
		tw.tween_callback(func() -> void:
			if not is_instance_valid(sprite) or sprite.texture == null or not is_instance_valid(mundo):
				return
			var f := Sprite2D.new()
			f.texture = sprite.texture
			f.flip_h = sprite.flip_h
			f.centered = sprite.centered
			f.offset = sprite.offset
			f.modulate = Color(cor.r, cor.g, cor.b, 0.55)
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			f.material = m
			mundo.add_child(f)
			f.global_transform = sprite.global_transform
			f.z_index = maxi(0, quem.z_index)
			var t2 := f.create_tween()
			t2.tween_property(f, "modulate:a", 0.0, 0.24)
			t2.tween_callback(f.queue_free)
		)
		tw.tween_interval(0.035)

static func risco(world: Node, de: Vector2, para: Vector2, cor: Color) -> void:
	if not ativo or world == null or not world.is_inside_tree():
		return
	var l := Line2D.new()
	l.points = PackedVector2Array([de, para])
	l.width = 26.0
	var w := Curve.new()
	w.add_point(Vector2(0, 0.05))
	w.add_point(Vector2(1, 1.0))
	l.width_curve = w
	var g := Gradient.new()
	g.set_color(0, Color(cor.r, cor.g, cor.b, 0.0))
	g.set_color(1, Color(1, 1, 1, 0.9))
	l.gradient = g
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.z_as_relative = false
	l.z_index = 1988
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	l.material = m
	world.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)
