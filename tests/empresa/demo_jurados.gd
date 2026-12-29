extends Node
# Gravacao padrao dos jurados da empresa (docs/empresa/EMPRESA.md, passo 2).
# Trecho de jogo para os jurados: andar, lutar, esquivar, golpe em area, cidade. Interface visivel e com som.
var main
var p

func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _andar(d: Vector2, t: float) -> void:
	p.touch_input = d
	await _w(t)
	p.touch_input = Vector2.ZERO

func _javalis(n: int, raio: float) -> void:
	for i in n:
		var e = main.ENEMY_SCENE.instantiate()
		main.world.add_child(e)
		var a := TAU * i / n + 0.4
		e.global_position = p.global_position + Vector2(cos(a), sin(a) * 0.7) * raio
		e.setup("Javali Selvagem", main.enemies_db.get("Javali Selvagem", {}), p)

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
	print("ROTEIRO_INICIO")
	await _andar(Vector2(1, 0.2), 1.6)
	await _andar(Vector2(0, 1), 1.0)
	await _andar(Vector2(-1, -0.3), 1.2)
	_javalis(3, 90)
	await _w(0.6)
	for i in 10:
		p.set("attack_timer", 0.0)
		p.call("basic_attack")
		await _w(0.45)
	p.touch_input = Vector2(1, 0)
	await _w(0.1)
	p.call("start_dodge")
	await _w(0.6)
	p.touch_input = Vector2.ZERO
	_javalis(4, 100)
	await _w(0.8)
	p.call("pedir_golpe_area", 1.3, 130.0, "blade_spin")
	await _w(1.2)
	for i in 6:
		p.set("attack_timer", 0.0)
		p.call("basic_attack")
		await _w(0.45)
	await _w(0.8)
	main.call("_load_map", "city_eldoria", Vector2(2508, 2720))
	await _w(1.5)
	await _andar(Vector2(0, -1), 2.0)
	await _andar(Vector2(1, 0), 1.6)
	await _andar(Vector2(0, 1), 1.2)
	await _w(0.5)
	get_tree().quit()
