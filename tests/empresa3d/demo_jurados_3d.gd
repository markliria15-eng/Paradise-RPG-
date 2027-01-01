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
##   --limpo            esconde os rotulos de depuracao (Labels da cena: FPS, chamadas, coordenadas);
##                      o medidor continua medindo e imprimindo no log
## Fim: --duracao e o teto; se o heroi tem rota_demo, a gravacao fecha ~PARADO_FIM s depois que ele
## para no ultimo ponto da rota (sem segundos mortos no fim).

const SOM_3D := preload("res://jogo3d/scripts/som_3d.gd")

@export var cena_padrao := "res://jogo3d/teste_vila.tscn"
@export var duracao := 20.0

var _t := 0.0
var _quadros := 0
var _cena: Node
var _som: Node
var _teste_golpe := false
var _proximo_golpe := 4.0
var _limpo := false
var _parado := 0.0

const PARADO_FIM := 1.5   ## s parado no ultimo ponto da rota antes de fechar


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
	_limpo = args.has("--limpo")
	if _limpo:
		_esconder_rotulos()
		_esconder_rotulos.call_deferred()  # rotulos criados depois do _ready da cena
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
	var fim := _t >= duracao
	if not fim and _parado_no_fim(delta):
		print("DEMO3D: heroi parado no fim da rota ha %.1f s, fechando em t=%.1f s" % [PARADO_FIM, _t])
		fim = true
	if fim:
		var heroi := _cena.get_node_or_null("Heroi") as Node3D if _cena else null
		var pos := heroi.global_position if heroi else Vector3.ZERO
		print("DEMO3D: fim, %d quadros, heroi em (%.1f, %.1f, %.1f)" % [_quadros, pos.x, pos.y, pos.z])
		if _som:
			print("DEMO3D: som, %d passos, %d golpes" % [_som.passos_dados, _som.golpes_tocados])
		get_tree().quit(0)


func _esconder_rotulos() -> void:
	if _cena == null:
		return
	var n := 0
	for r in _cena.find_children("*", "Label", true, false):
		(r as Label).visible = false
		n += 1
	if n > 0:
		print("DEMO3D: --limpo, %d rotulo(s) de depuracao escondidos" % n)


## true quando o heroi esta ha PARADO_FIM s sem sair de perto (1,3 m) do ultimo ponto da rota_demo.
func _parado_no_fim(delta: float) -> bool:
	var heroi := _cena.get_node_or_null("Heroi") as CharacterBody3D if _cena else null
	if heroi == null or not ("rota_demo" in heroi) or _t < 2.0:
		return false
	var rota: PackedVector3Array = heroi.rota_demo
	if rota.is_empty():
		return false
	var ultimo := rota[rota.size() - 1]
	var d := Vector2(ultimo.x - heroi.global_position.x, ultimo.z - heroi.global_position.z).length()
	# so a distancia: no ponto final o heroi da passinhos de ajuste em volta do alvo
	if d < 1.3:
		_parado += delta
	else:
		_parado = 0.0
	return _parado >= PARADO_FIM
