extends Node
## Gravacao dos jurados no 3D (Empresa Paradise, ciclo 7).
## Abre a cena 3D (padrao: a vila do chat 3D), deixa o heroi andar pela rota de demonstracao
## e fecha sozinha depois de DURACAO segundos de jogo. Nao altera a cena aberta.
## Uso: godot --path . --write-movie x.avi --fixed-fps 30 res://tests/empresa3d/demo_jurados_3d.tscn -- --cena=res://jogo3d/eldoria_3d.tscn --duracao=20
## Som (equipe Som, ciclo 7): pendura um Som3D (jogo3d/scripts/som_3d.gd) na cena aberta.
##   --sem-som          grava muda, como antes
##   --teste-golpe      chama Som3D.tocar_golpe() a cada 4 s (a capsula provisoria nao tem animacao de golpe)
##   --som-solo=a,b     so essas camadas do Som3D (passos, ambiente, rio, vento, golpe), para medir
##   --som-log          o Som3D imprime cada passo/golpe e a distancia ao rio

const SOM_3D := preload("res://jogo3d/scripts/som_3d.gd")

@export var cena_padrao := "res://jogo3d/teste_vila.tscn"
@export var duracao := 20.0

var _t := 0.0
var _quadros := 0
var _cena: Node
var _som: Node
var _teste_golpe := false
var _proximo_golpe := 4.0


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
	var args := OS.get_cmdline_user_args()
	_teste_golpe = args.has("--teste-golpe")
	if not args.has("--sem-som"):
		_som = SOM_3D.new()
		_som.name = "Som3D"
		_cena.add_child(_som)
	print("DEMO3D: cena %s, %.0f s, som %s" % [caminho, duracao, "ligado" if _som else "desligado"])


func _process(delta: float) -> void:
	_t += delta
	_quadros += 1
	if _teste_golpe and _som and _t >= _proximo_golpe:
		_proximo_golpe += 4.0
		_som.tocar_golpe()
	if _t >= duracao:
		var heroi := _cena.get_node_or_null("Heroi") as Node3D if _cena else null
		var pos := heroi.global_position if heroi else Vector3.ZERO
		print("DEMO3D: fim, %d quadros, heroi em (%.1f, %.1f, %.1f)" % [_quadros, pos.x, pos.y, pos.z])
		if _som:
			print("DEMO3D: som, %d passos, %d golpes" % [_som.passos_dados, _som.golpes_tocados])
		get_tree().quit(0)
