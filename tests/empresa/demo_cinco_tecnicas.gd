extends Node
# Gravacao das 5 tecnicas (2026-12-29): 6 javalis em volta, etiqueta com o papel de cada um
# (so nesta gravacao), herói batendo, depois andando para mostrar a camera olhando para a frente.
var main
var p
var _etiquetas := {}

func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _andar(d: Vector2, t: float) -> void:
	p.touch_input = d
	await _w(t)
	p.touch_input = Vector2.ZERO

func _ready() -> void:
	get_tree().set_meta("launcher_auto_start_offline", true)
	get_tree().set_meta("launcher_auto_class", "Guerreiro")
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _w(4.0)
	DayNightCycle.pausado = true
	DayNightCycle.definir_hora(15.0)
	main.call("_load_map", "forest_boars", Vector2(1960, 1480))
	await _w(1.0)
	p = main.player
	p.vida_max = 99999
	p.vida = 99999
	p.inventory.equipment["weapon"] = "Espada de Ferro"
	p.recalculate_equipment()
	for i in 6:
		var e = main.ENEMY_SCENE.instantiate()
		main.world.add_child(e)
		var a := TAU * i / 6.0 + 0.3
		e.global_position = p.global_position + Vector2(cos(a), sin(a) * 0.8) * 260.0
		e.setup("Javali Selvagem", main.enemies_db.get("Javali Selvagem", {}), p)
		e.obstacle_checker = Callable(main, "_is_point_blocked")
		e.vida_max *= 6
		e.vida = e.vida_max
	print("ROTEIRO_INICIO")
	await _w(2.5)
	for k in 14:
		p.basic_attack()
		await _w(0.55)
	await _w(1.0)
	await _andar(Vector2(1, 0), 2.2)
	await _andar(Vector2(0, 1), 1.6)
	await _andar(Vector2(-1, -0.3), 2.0)
	await _w(1.5)
	print("ROTEIRO_FIM")
	get_tree().quit()

func _process(_d: float) -> void:
	if main == null:
		return
	var nomes := {"atacar": "ATACA", "cercar": "espera a vez", "perseguir": "persegue", "recuar": "foge"}
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var l: Label = _etiquetas.get(e)
		if l == null or not is_instance_valid(l):
			l = Label.new()
			l.add_theme_font_size_override("font_size", 20)
			l.add_theme_constant_override("outline_size", 6)
			l.add_theme_color_override("font_outline_color", Color.BLACK)
			l.position = Vector2(-50, -96)
			l.z_as_relative = false
			l.z_index = 3500
			e.add_child(l)
			_etiquetas[e] = l
		var papel := str(e.get("_papel"))
		if bool(e.call("_tem_ficha")):
			papel = "atacar"
		l.text = nomes.get(papel, papel)
		l.add_theme_color_override("font_color", Color("#ff6a5a") if papel == "atacar" else Color("#bfe6ff"))
