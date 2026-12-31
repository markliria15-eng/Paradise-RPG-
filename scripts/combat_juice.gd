extends RefCounted
class_name CombatJuice

# "Golpes com peso": feedback de impacto do combate. O impacto em si mora no HitFeedback;
# aqui ficam os nomes antigos (on_enemy_hit, hitstop, shake) e a explosao de morte.
# Tudo e visual/local (nao muda dano, XP, drops, save nem rede):
# - empurrao + flash + achatamento no inimigo (Enemy.apply_hit_reaction)
# - faiscas de impacto
# - micro pausa (hit-stop) e tremida de camera mais forte em golpe pesado/morte

const HITSTOP_LIGHT := 0.045
const HITSTOP_HEAVY := 0.10
const HITSTOP_TIME_SCALE := 0.06
const KNOCKBACK_LIGHT := 520.0
const KNOCKBACK_HEAVY := 820.0



static func on_enemy_hit(world: Node, camera: Camera2D, enemy: Node2D, from_pos: Vector2, killed: bool, heavy: bool = false, area: bool = false) -> void:
	# tudo passa pelo sistema unico HitFeedback (forca 0..1)
	var forca := 1.0 if killed else (0.7 if heavy else 0.45)
	if area:
		forca = 0.5 if killed else 0.25
	HitFeedback.golpe(world, camera, enemy, from_pos, forca, area)
	if area and killed:
		# golpe em area que mata: UMA pausa de abate por quadro (HitFeedback.abate ignora os outros mortos do mesmo giro)
		HitFeedback.abate(world, camera)
	# som do acerto (2026-12-29): antes o golpe que acertava soava igual ao golpe no vazio
	if heavy or area:
		AudioManager.play_sfx("impacto_forte", 1.0, 0.04, 0.85, 1.0)
	else:
		AudioManager.play_sfx("impacto", 1.0, 0.04, 0.9, 1.1)
	AudioManager.abaixar_ambiente()
	if killed:
		AudioManager.play_sfx("morte_javali", 0.9, 0.08, 0.85, 1.15)
	if killed and enemy != null and is_instance_valid(enemy):
		GolpeFx.marca(world, enemy.global_position, Color(0.9, 0.3, 0.2), 34.0)
		# abate sem clarao de tela (jurados, critica 2): anel fino no ponto do golpe, 1 por alvo
		# (o brilho no sprite sai no corpo que o jogador ve: Enemy._spawn_death_animation / spawn_death_burst)
		var dir := from_pos.direction_to(enemy.global_position) if from_pos.distance_to(enemy.global_position) > 1.0 else Vector2.ZERO
		HitFeedback.anel_impacto(world, enemy.global_position + Vector2(0, -14) - dir * 6.0, 26.0 if area else 30.0)


static func hitstop(world: Node, duration: float) -> void:
	HitFeedback.hitstop(world, duration)


static func shake(camera: Camera2D, intensity: float, duration: float) -> void:
	HitFeedback.tremer(camera, intensity, duration)


static func spawn_impact_sparks(world: Node, at: Vector2, from_pos: Vector2, strong: bool) -> void:
	var sparks := CPUParticles2D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 22 if strong else 14
	sparks.lifetime = 0.32
	sparks.direction = from_pos.direction_to(at) if from_pos.distance_to(at) > 1.0 else Vector2.UP
	sparks.spread = 70.0
	sparks.initial_velocity_min = 110.0
	sparks.initial_velocity_max = 260.0 if strong else 190.0
	sparks.damping_min = 300.0
	sparks.damping_max = 420.0
	sparks.gravity = Vector2.ZERO
	sparks.scale_amount_min = 3.0
	sparks.scale_amount_max = 7.0 if strong else 5.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 0.9, 1.0))
	ramp.set_color(1, Color(1.0, 0.45, 0.1, 0.0))
	sparks.color_ramp = ramp
	sparks.z_index = 2000
	sparks.z_as_relative = false
	world.add_child(sparks)
	sparks.global_position = at
	sparks.emitting = true
	sparks.get_tree().create_timer(0.8, false).timeout.connect(sparks.queue_free)


static func spawn_death_burst(world: Node, at: Vector2, texture: Texture2D, sprite_scale: Vector2, flip_h: bool) -> void:
	if world == null or not world.is_inside_tree():
		return
	if texture != null:
		var ghost := Sprite2D.new()
		ghost.texture = texture
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.flip_h = flip_h
		ghost.scale = sprite_scale
		ghost.z_index = 1999
		ghost.z_as_relative = false
		world.add_child(ghost)
		ghost.global_position = at
		HitFeedback.brilho_abate(ghost)  # branco 2-3 quadros so no desenho (antes modulate 2,2 estourado)
		var tween := ghost.create_tween()
		tween.set_parallel(true)
		tween.tween_property(ghost, "scale", sprite_scale * Vector2(1.35, 0.55), 0.22)
		tween.tween_property(ghost, "modulate", Color(1.0, 0.85, 0.6, 0.0), 0.22)
		tween.chain().tween_callback(ghost.queue_free)
	var dust := CPUParticles2D.new()
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.amount = 22
	dust.lifetime = 0.55
	dust.spread = 180.0
	dust.initial_velocity_min = 60.0
	dust.initial_velocity_max = 170.0
	dust.damping_min = 160.0
	dust.damping_max = 260.0
	dust.gravity = Vector2(0, 60)
	dust.scale_amount_min = 3.0
	dust.scale_amount_max = 6.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.75, 1.0))
	ramp.set_color(1, Color(0.55, 0.42, 0.3, 0.0))
	dust.color_ramp = ramp
	dust.z_index = 1998
	dust.z_as_relative = false
	world.add_child(dust)
	dust.global_position = at + Vector2(0, -10)
	dust.emitting = true
	dust.get_tree().create_timer(1.2, false).timeout.connect(dust.queue_free)


# Poeira do corpo caindo no chao (morte com peso), refeita no ciclo 4: nuvem bege-clara
# (contraste de valor contra a terra arenosa), poucos tufos grandes e macios (textura radial,
# nada de pontinhos quadrados) que sobem e se abrem por ~0,4 s e somem antes de 0,5 s, sem residuo.
static var _tufo_tex: Texture2D

static func _tufo() -> Texture2D:
	if _tufo_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.55, Color(1, 1, 1, 0.6))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		_tufo_tex = tex
	return _tufo_tex

static func poeira_chao(world: Node, pos: Vector2, dir: Vector2) -> void:
	if world == null or not world.is_inside_tree():
		return
	var poeira := CPUParticles2D.new()
	poeira.one_shot = true
	poeira.explosiveness = 1.0  # todos de uma vez: tudo some junto antes de 0,5 s
	var n := randi_range(7, 9)
	if Atmosfera.qualidade == Atmosfera.Qualidade.MEDIA:
		n = int(n * 0.5)
	poeira.amount = n
	poeira.lifetime = 0.42
	poeira.texture = _tufo()
	var lado := dir.x if dir != Vector2.ZERO else 0.0
	poeira.direction = Vector2(lado * 0.7, -1.0).normalized()  # sobe, puxada pro lado do empurrao
	poeira.spread = 75.0
	poeira.initial_velocity_min = 25.0
	poeira.initial_velocity_max = 70.0
	poeira.damping_min = 60.0
	poeira.damping_max = 110.0
	poeira.gravity = Vector2(0, -35)  # continua subindo enquanto abre
	poeira.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	poeira.emission_rect_extents = Vector2(18, 3)
	poeira.scale_amount_min = 0.7
	poeira.scale_amount_max = 1.1
	var abre := Curve.new()  # o tufo nasce pequeno e se abre (volume)
	abre.add_point(Vector2(0.0, 0.45))
	abre.add_point(Vector2(0.6, 1.1))
	abre.add_point(Vector2(1.0, 1.4))
	poeira.scale_amount_curve = abre
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.93, 0.87, 0.74, 0.9))  # ~#edddbd: bege-clara, mais clara que a terra
	ramp.set_color(1, Color(0.93, 0.87, 0.74, 0.0))
	ramp.add_point(0.45, Color(0.91, 0.85, 0.72, 0.7))
	poeira.color_ramp = ramp
	poeira.z_index = 1997
	poeira.z_as_relative = false
	world.add_child(poeira)
	poeira.global_position = pos
	poeira.emitting = true
	poeira.finished.connect(poeira.queue_free)
	# reserva (sem lambda: a conexao some sozinha se a poeira ja foi liberada)
	poeira.get_tree().create_timer(1.0, false).timeout.connect(poeira.queue_free)
