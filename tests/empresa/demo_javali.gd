extends Node
# Gravacao do javali com investida (2026-12-29): 4 javalis, heroi parado batendo e depois esquivando,
# sem etiquetas de depuracao (o jogo como o jogador ve).
var main
var p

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
	for i in 4:
		var e = main.ENEMY_SCENE.instantiate()
		main.world.add_child(e)
		var a := TAU * i / 4.0 + 0.5
		e.global_position = p.global_position + Vector2(cos(a), sin(a) * 0.8) * 230.0
		e.setup("Javali Selvagem", main.enemies_db.get("Javali Selvagem", {}), p)
		e.obstacle_checker = Callable(main, "_is_point_blocked")
		e.vida_max *= 5
		e.vida = e.vida_max
	print("ROTEIRO_INICIO")
	await _w(3.0)
	for k in 10:
		p.basic_attack()
		await _w(0.6)
	await _andar(Vector2(1, 0.3), 1.2)
	p.start_dodge()
	await _w(1.2)
	for k in 8:
		p.basic_attack()
		await _w(0.6)
	await _w(2.0)
	print("ROTEIRO_FIM")
	get_tree().quit()
