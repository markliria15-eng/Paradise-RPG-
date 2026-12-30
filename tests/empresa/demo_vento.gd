extends Node
# Gravacao do vento nas folhas (2026-12-30): floresta parada, 6 s de vento fraco (o normal) e 6 s de vento forte.
var main

func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _ready() -> void:
	get_tree().set_meta("launcher_auto_start_offline", true)
	get_tree().set_meta("launcher_auto_class", "Guerreiro")
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _w(4.0)
	DayNightCycle.pausado = true
	DayNightCycle.definir_hora(15.0)
	Clima.definir(0, 0.0)
	main.call("_load_map", "forest_boars", Vector2(1960, 1480))
	await _w(1.5)
	var p = main.player
	p.vida_max = 99999
	p.vida = 99999
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	Clima.definir_vento(Vector2(1, 0), 0.25)
	print("ROTEIRO_INICIO")
	await _w(6.0)
	Clima.definir_vento(Vector2(1, 0.2), 0.9)
	await _w(6.0)
	print("ROTEIRO_FIM")
	get_tree().quit()
