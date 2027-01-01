extends Node
## Gravacao dos jurados no 3D (Empresa Paradise, ciclo 7).
## Abre a cena 3D (padrao: a vila do chat 3D), deixa o heroi andar pela rota de demonstracao
## e fecha sozinha depois de DURACAO segundos de jogo. Nao altera a cena aberta.
## Uso: godot --path . --write-movie x.avi --fixed-fps 30 res://tests/empresa3d/demo_jurados_3d.tscn -- --cena=res://jogo3d/eldoria_3d.tscn --duracao=20

@export var cena_padrao := "res://jogo3d/teste_vila.tscn"
@export var duracao := 20.0

var _t := 0.0
var _quadros := 0
var _cena: Node


func _ready() -> void:
	var caminho := cena_padrao
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cena="):
			caminho = a.substr(7)
		elif a.begins_with("--duracao="):
			duracao = float(a.substr(10))
	var pacote := load(caminho) as PackedScene
	if pacote == null:
		push_error("DEMO3D: nao abriu a cena %s" % caminho)
		get_tree().quit(1)
		return
	_cena = pacote.instantiate()
	add_child(_cena)
	print("DEMO3D: cena %s, %.0f s" % [caminho, duracao])


func _process(delta: float) -> void:
	_t += delta
	_quadros += 1
	if _t >= duracao:
		var heroi := _cena.get_node_or_null("Heroi") as Node3D if _cena else null
		var pos := heroi.global_position if heroi else Vector3.ZERO
		print("DEMO3D: fim, %d quadros, heroi em (%.1f, %.1f, %.1f)" % [_quadros, pos.x, pos.y, pos.z])
		get_tree().quit(0)
