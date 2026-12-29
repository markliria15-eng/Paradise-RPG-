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
		ghost.modulate = Color(2.2, 2.2, 2.2, 1.0)
		ghost.z_index = 1999
		ghost.z_as_relative = false
		world.add_child(ghost)
		ghost.global_position = at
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
