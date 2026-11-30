extends SceneTree
## Gera (ou regenera) o esqueleto base, as animacoes e o recurso de pecas do Guerreiro.
## godot --headless --path . --script res://tools/esqueleto/gerar_esqueleto.gd
## Sobrescreve SOMENTE:
##   res://scenes/personagens/esqueleto_base.tscn
##   res://assets/personagens/esqueleto_animacoes.tres
##   res://assets/personagens/guerreiro/pecas_guerreiro.tres
## Depois de ajustar animacoes no editor, NAO rode de novo (perderia os ajustes).

const PASTA := "res://assets/personagens/guerreiro/pecas/"
# osso -> [pai, z_index da peca] (todos positivos: negativo ficaria atras do chao do mapa)
const OSSOS := {
	"quadril": ["", 0],
	"tronco": ["quadril", 10],
	"cabeca": ["tronco", 14],
	"braco_tras": ["tronco", 12],
	"antebraco_tras": ["braco_tras", 13],
	"arma": ["antebraco_tras", 11],
	"braco_frente": ["tronco", 12],
	"escudo": ["braco_frente", 15],
	"coxa_tras": ["quadril", 7],
	"canela_tras": ["coxa_tras", 8],
	"coxa_frente": ["quadril", 7],
	"canela_frente": ["coxa_frente", 8],
}
var info: Dictionary
var origem := Vector2(240, 536)  # chao, entre os pes (pixels da arte em escala 0.5)
var global_osso := {}
var caminho := {}

func _initialize() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string(PASTA + "pecas.json"))
	var p: Dictionary = info["pecas"]
	for n in OSSOS:
		if n == "quadril":
			global_osso[n] = Vector2(240, 310)
		elif n == "tronco":
			global_osso[n] = Vector2(p["tronco"]["osso"][0], p["tronco"]["osso"][1])
		else:
			global_osso[n] = Vector2(p[n]["osso"][0], p[n]["osso"][1])
	_pecas_guerreiro(p)
	var lib := _animacoes()
	ResourceSaver.save(lib, "res://assets/personagens/esqueleto_animacoes.tres")
	_cena(load("res://assets/personagens/esqueleto_animacoes.tres"))
	print("ESQUELETO ok")
	quit()

func _pecas_guerreiro(p: Dictionary) -> void:
	var r := PecasPersonagem.new()
	r.nome = "Guerreiro"
	for parte in PecasPersonagem.PARTES:
		r.set(parte, load(PASTA + parte + ".png"))
		r.set(parte + "_pivo", Vector2(p[parte]["pivo"][0], p[parte]["pivo"][1]))
	ResourceSaver.save(r, "res://assets/personagens/guerreiro/pecas_guerreiro.tres")

func _cena(lib: AnimationLibrary) -> void:
	var raiz := EsqueletoPersonagem.new()
	raiz.name = "EsqueletoBase"
	raiz.pecas = load("res://assets/personagens/guerreiro/pecas_guerreiro.tres")
	var corpo := Node2D.new()
	corpo.name = "Corpo"
	corpo.scale = Vector2(0.25, 0.25)  # arte 0.5 -> ~134 px de altura no jogo
	raiz.add_child(corpo)
	corpo.owner = raiz
	var esq := Skeleton2D.new()
	esq.name = "Esqueleto"
	corpo.add_child(esq)
	esq.owner = raiz
	var nos := {}
	for n in OSSOS:
		var pai_nome: String = OSSOS[n][0]
		var pai: Node = esq if pai_nome == "" else nos[pai_nome]
		var b := Bone2D.new()
		b.name = n
		var pos_pai: Vector2 = origem if pai_nome == "" else global_osso[pai_nome]
		b.position = global_osso[n] - pos_pai
		b.rest = Transform2D(0.0, b.position)
		b.set_autocalculate_length_and_angle(false)
		b.set_length(24.0)
		pai.add_child(b)
		b.owner = raiz
		nos[n] = b
		var s := Sprite2D.new()
		s.name = "Peca_" + n
		s.z_index = OSSOS[n][1]
		if n != "quadril":
			b.add_child(s)
			s.owner = raiz
		else:
			s.free()
	var ap := AnimationPlayer.new()
	ap.name = "Animacoes"
	raiz.add_child(ap)
	ap.owner = raiz
	ap.root_node = NodePath("..")
	ap.add_animation_library("", lib)
	raiz.aplicar_pecas()  # texturas ja salvas na cena: aparecem no editor
	var cena := PackedScene.new()
	cena.pack(raiz)
	ResourceSaver.save(cena, "res://scenes/personagens/esqueleto_base.tscn")
	# caminhos para conferir
	for n in nos:
		caminho[n] = str(raiz.get_path_to(nos[n]))

func _cam(n: String) -> String:
	var partes := [n]
	var atual: String = OSSOS[n][0]
	while atual != "":
		partes.push_front(atual)
		atual = OSSOS[atual][0]
	return "Corpo/Esqueleto/" + "/".join(partes)

func _rest(n: String) -> Vector2:
	var pai: String = OSSOS[n][0]
	return global_osso[n] - (origem if pai == "" else global_osso[pai])

## chaves: {osso: [[t, graus], ...]} e posicoes {osso: [[t, Vector2 deslocamento], ...]}
func _anim(nome: String, dur: float, loop: bool, rot: Dictionary, pos: Dictionary = {}, metodos: Array = []) -> Animation:
	var a := Animation.new()
	a.length = dur
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for n in rot:
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, _cam(n) + ":rotation")
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC if loop else Animation.INTERPOLATION_LINEAR)
		a.value_track_set_update_mode(t, Animation.UPDATE_CONTINUOUS)
		for k in rot[n]:
			a.track_insert_key(t, k[0], deg_to_rad(k[1]))
	for n in pos:
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, _cam(n) + ":position")
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC if loop else Animation.INTERPOLATION_LINEAR)
		for k in pos[n]:
			a.track_insert_key(t, k[0], _rest(n) + k[1])
	if not metodos.is_empty():
		var t := a.add_track(Animation.TYPE_METHOD)
		a.track_set_path(t, ".")
		for m in metodos:
			a.track_insert_key(t, m[0], {"method": "_marcar", "args": [m[1]]})
	return a

func _animacoes() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var todos := OSSOS.keys()
	# RESET: pose de descanso de todos os ossos
	var reset_rot := {}
	var reset_pos := {}
	for n in todos:
		reset_rot[n] = [[0.0, 0.0]]
		reset_pos[n] = [[0.0, Vector2.ZERO]]
	lib.add_animation("RESET", _anim("RESET", 0.001, false, reset_rot, reset_pos))

	lib.add_animation("parado", _anim("parado", 1.6, true, {
		"tronco": [[0.0, 0.0], [0.8, -1.2], [1.6, 0.0]],
		"cabeca": [[0.0, 0.0], [0.8, 1.5], [1.6, 0.0]],
		"braco_tras": [[0.0, 0.0], [0.8, 2.5], [1.6, 0.0]],
		"antebraco_tras": [[0.0, 0.0], [0.8, -2.0], [1.6, 0.0]],
		"braco_frente": [[0.0, 0.0], [0.8, -1.5], [1.6, 0.0]],
		"arma": [[0.0, 0.0], [0.8, -1.5], [1.6, 0.0]],
		"coxa_tras": [[0.0, 0.0], [1.6, 0.0]], "canela_tras": [[0.0, 0.0], [1.6, 0.0]],
		"coxa_frente": [[0.0, 0.0], [1.6, 0.0]], "canela_frente": [[0.0, 0.0], [1.6, 0.0]],
		"quadril": [[0.0, 0.0], [1.6, 0.0]], "escudo": [[0.0, 0.0], [1.6, 0.0]],
	}, {"quadril": [[0.0, Vector2.ZERO], [0.8, Vector2(0, 3)], [1.6, Vector2.ZERO]],
		"tronco": [[0.0, Vector2.ZERO], [1.6, Vector2.ZERO]]}))

	lib.add_animation("andar", _anim("andar", 0.8, true, {
		"coxa_frente": [[0.0, -22.0], [0.2, 0.0], [0.4, 18.0], [0.6, 0.0], [0.8, -22.0]],
		"canela_frente": [[0.0, 4.0], [0.2, 6.0], [0.4, 14.0], [0.55, 42.0], [0.7, 16.0], [0.8, 4.0]],
		"coxa_tras": [[0.0, 18.0], [0.2, 0.0], [0.4, -22.0], [0.6, 0.0], [0.8, 18.0]],
		"canela_tras": [[0.0, 14.0], [0.15, 42.0], [0.3, 16.0], [0.4, 4.0], [0.6, 6.0], [0.8, 14.0]],
		"tronco": [[0.0, -2.0], [0.2, -3.0], [0.4, -2.0], [0.6, -3.0], [0.8, -2.0]],
		"cabeca": [[0.0, 1.0], [0.2, -0.5], [0.4, 1.0], [0.6, -0.5], [0.8, 1.0]],
		"braco_tras": [[0.0, -12.0], [0.4, 12.0], [0.8, -12.0]],
		"antebraco_tras": [[0.0, -10.0], [0.4, -2.0], [0.8, -10.0]],
		"arma": [[0.0, -4.0], [0.4, 4.0], [0.8, -4.0]],
		"braco_frente": [[0.0, 7.0], [0.4, -7.0], [0.8, 7.0]],
		"quadril": [[0.0, 0.0], [0.8, 0.0]], "escudo": [[0.0, 0.0], [0.8, 0.0]],
	}, {"quadril": [[0.0, Vector2(0, 4)], [0.2, Vector2(0, -5)], [0.4, Vector2(0, 4)], [0.6, Vector2(0, -5)], [0.8, Vector2(0, 4)]],
		"tronco": [[0.0, Vector2.ZERO], [0.8, Vector2.ZERO]]}))

	lib.add_animation("correr", _anim("correr", 0.5, true, {
		"coxa_frente": [[0.0, -42.0], [0.125, -5.0], [0.25, 30.0], [0.375, -5.0], [0.5, -42.0]],
		"canela_frente": [[0.0, 20.0], [0.1, 10.0], [0.25, 30.0], [0.35, 85.0], [0.45, 45.0], [0.5, 20.0]],
		"coxa_tras": [[0.0, 30.0], [0.125, -5.0], [0.25, -42.0], [0.375, -5.0], [0.5, 30.0]],
		"canela_tras": [[0.0, 30.0], [0.1, 85.0], [0.2, 45.0], [0.25, 20.0], [0.35, 10.0], [0.5, 30.0]],
		"tronco": [[0.0, 9.0], [0.125, 7.0], [0.25, 9.0], [0.375, 7.0], [0.5, 9.0]],
		"cabeca": [[0.0, -5.0], [0.25, -5.0], [0.5, -5.0]],
		"braco_tras": [[0.0, -30.0], [0.25, 28.0], [0.5, -30.0]],
		"antebraco_tras": [[0.0, -35.0], [0.25, -20.0], [0.5, -35.0]],
		"arma": [[0.0, -10.0], [0.25, 10.0], [0.5, -10.0]],
		"braco_frente": [[0.0, 18.0], [0.25, -14.0], [0.5, 18.0]],
		"quadril": [[0.0, 0.0], [0.5, 0.0]], "escudo": [[0.0, -6.0], [0.5, -6.0]],
	}, {"quadril": [[0.0, Vector2(0, 8)], [0.125, Vector2(0, -10)], [0.25, Vector2(0, 8)], [0.375, Vector2(0, -10)], [0.5, Vector2(0, 8)]],
		"tronco": [[0.0, Vector2.ZERO], [0.5, Vector2.ZERO]]}))

	# atacar: mesmos tempos da Fase 3 (antecipacao 0-0.11, golpe 0.11-0.16, recuperacao ate 0.34)
	lib.add_animation("atacar", _anim("atacar", 0.34, false, {
		"braco_tras": [[0.0, 0.0], [0.11, 135.0], [0.16, -62.0], [0.22, -55.0], [0.34, 0.0]],
		"antebraco_tras": [[0.0, 0.0], [0.11, 25.0], [0.16, -15.0], [0.22, -12.0], [0.34, 0.0]],
		"arma": [[0.0, 0.0], [0.11, 15.0], [0.16, -12.0], [0.34, 0.0]],
		"tronco": [[0.0, 0.0], [0.11, -9.0], [0.16, 11.0], [0.22, 9.0], [0.34, 0.0]],
		"cabeca": [[0.0, 0.0], [0.11, -4.0], [0.16, 5.0], [0.34, 0.0]],
		"braco_frente": [[0.0, 0.0], [0.11, -12.0], [0.16, 16.0], [0.34, 0.0]],
		"coxa_frente": [[0.0, 0.0], [0.11, 4.0], [0.16, -16.0], [0.22, -14.0], [0.34, 0.0]],
		"canela_frente": [[0.0, 0.0], [0.16, 12.0], [0.34, 0.0]],
		"coxa_tras": [[0.0, 0.0], [0.11, -4.0], [0.16, 14.0], [0.22, 12.0], [0.34, 0.0]],
		"canela_tras": [[0.0, 0.0], [0.16, 8.0], [0.34, 0.0]],
		"quadril": [[0.0, 0.0], [0.34, 0.0]], "escudo": [[0.0, 0.0], [0.34, 0.0]],
	}, {"quadril": [[0.0, Vector2.ZERO], [0.11, Vector2(-6, 3)], [0.16, Vector2(14, 6)], [0.22, Vector2(12, 5)], [0.34, Vector2.ZERO]],
		"tronco": [[0.0, Vector2.ZERO], [0.34, Vector2.ZERO]]},
		[[0.0, "antecipacao"], [0.11, "golpe"], [0.18, "recuperacao"], [0.34, "fim"]]))

	lib.add_animation("levar_dano", _anim("levar_dano", 0.32, false, {
		"tronco": [[0.0, 0.0], [0.06, -13.0], [0.32, 0.0]],
		"cabeca": [[0.0, 0.0], [0.06, -10.0], [0.32, 0.0]],
		"braco_tras": [[0.0, 0.0], [0.06, -16.0], [0.32, 0.0]],
		"antebraco_tras": [[0.0, 0.0], [0.06, -12.0], [0.32, 0.0]],
		"braco_frente": [[0.0, 0.0], [0.06, -14.0], [0.32, 0.0]],
		"coxa_frente": [[0.0, 0.0], [0.06, 8.0], [0.32, 0.0]],
		"coxa_tras": [[0.0, 0.0], [0.06, 6.0], [0.32, 0.0]],
		"arma": [[0.0, 0.0], [0.32, 0.0]], "canela_frente": [[0.0, 0.0], [0.32, 0.0]],
		"canela_tras": [[0.0, 0.0], [0.32, 0.0]], "quadril": [[0.0, 0.0], [0.32, 0.0]], "escudo": [[0.0, 0.0], [0.32, 0.0]],
	}, {"quadril": [[0.0, Vector2.ZERO], [0.06, Vector2(-12, 2)], [0.32, Vector2.ZERO]],
		"tronco": [[0.0, Vector2.ZERO], [0.32, Vector2.ZERO]]}))

	lib.add_animation("morrer", _anim("morrer", 1.1, false, {
		"tronco": [[0.0, 0.0], [0.12, -13.0], [0.5, 16.0], [0.85, -6.0], [1.1, -4.0]],
		"cabeca": [[0.0, 0.0], [0.12, -10.0], [0.5, 12.0], [0.85, -18.0], [1.0, -8.0], [1.1, -10.0]],
		"coxa_frente": [[0.0, 0.0], [0.5, -50.0], [0.85, -10.0], [1.1, -6.0]],
		"canela_frente": [[0.0, 0.0], [0.5, 85.0], [0.85, 20.0], [1.1, 12.0]],
		"coxa_tras": [[0.0, 0.0], [0.5, -28.0], [0.85, 4.0], [1.1, 6.0]],
		"canela_tras": [[0.0, 0.0], [0.5, 75.0], [0.85, 25.0], [1.1, 18.0]],
		"braco_tras": [[0.0, 0.0], [0.12, -16.0], [0.5, 10.0], [0.85, 55.0], [1.1, 48.0]],
		"antebraco_tras": [[0.0, 0.0], [0.5, -10.0], [0.85, 25.0], [1.1, 20.0]],
		"arma": [[0.0, 0.0], [0.5, 10.0], [0.85, 70.0], [1.1, 64.0]],
		"braco_frente": [[0.0, 0.0], [0.5, -20.0], [0.85, 70.0], [1.1, 64.0]],
		"quadril": [[0.0, 0.0], [0.5, 0.0], [0.85, -86.0], [0.95, -82.0], [1.1, -84.0]],
		"escudo": [[0.0, 0.0], [0.85, 25.0], [1.1, 22.0]],
	}, {"quadril": [[0.0, Vector2.ZERO], [0.12, Vector2(-10, 2)], [0.5, Vector2(-4, 70)], [0.85, Vector2(-20, 130)], [0.95, Vector2(-20, 120)], [1.1, Vector2(-20, 126)]],
		"tronco": [[0.0, Vector2.ZERO], [1.1, Vector2.ZERO]]},
		[[1.1, "morreu"]]))
	return lib
