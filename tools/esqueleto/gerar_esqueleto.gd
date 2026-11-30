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
## esc: {osso: [[t, escala_y da peca], ...]} encurta a peca (perna vindo para a frente, vista 3/4).
## Trilhas que a animacao nao cita entram paradas na pose de descanso: assim nada fica
## "preso" ao trocar de animacao.
const COM_POSICAO := ["quadril", "tronco", "canela_tras", "canela_frente"]
const COM_ESCALA := ["coxa_tras", "canela_tras", "coxa_frente", "canela_frente"]

func _anim(nome: String, dur: float, loop: bool, rot: Dictionary, pos: Dictionary = {}, metodos: Array = [], esc: Dictionary = {}) -> Animation:
	rot = rot.duplicate()
	pos = pos.duplicate()
	esc = esc.duplicate()
	for n in OSSOS:
		if not rot.has(n):
			rot[n] = [[0.0, 0.0]]
	for n in COM_POSICAO:
		if not pos.has(n):
			pos[n] = [[0.0, Vector2.ZERO]]
	for n in COM_ESCALA:
		if not esc.has(n):
			esc[n] = [[0.0, 1.0]]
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
	for n in esc:
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, _cam(n) + "/Peca_" + n + ":scale")
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC if loop else Animation.INTERPOLATION_LINEAR)
		for k in esc[n]:
			a.track_insert_key(t, k[0], Vector2(1.0, k[1]))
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

	# A arte e 3/4 (corpo de frente, rosto virado): o joelho NAO pode dobrar de lado como
	# numa vista de perfil. A perna gira pouco (ate ~10 graus); o passo aparece pela perna
	# encurtando (escala da peca) e pelo pe subindo, como nos RPGs vistos de cima.
	lib.add_animation("andar", _anim("andar", 0.8, true, {
		"coxa_frente": [[0.0, -8.0], [0.2, -1.0], [0.4, 6.0], [0.55, 1.0], [0.7, -5.0], [0.8, -8.0]],
		"canela_frente": [[0.0, 0.0], [0.2, 1.0], [0.4, 3.0], [0.55, 7.0], [0.7, 2.0], [0.8, 0.0]],
		"coxa_tras": [[0.0, 6.0], [0.15, 1.0], [0.3, -5.0], [0.4, -8.0], [0.6, -1.0], [0.8, 6.0]],
		"canela_tras": [[0.0, 3.0], [0.15, 7.0], [0.3, 2.0], [0.4, 0.0], [0.6, 1.0], [0.8, 3.0]],
		"tronco": [[0.0, -1.0], [0.2, -1.8], [0.4, -1.0], [0.6, -1.8], [0.8, -1.0]],
		"cabeca": [[0.0, 0.8], [0.2, -0.4], [0.4, 0.8], [0.6, -0.4], [0.8, 0.8]],
		"braco_tras": [[0.0, -9.0], [0.4, 9.0], [0.8, -9.0]],
		"antebraco_tras": [[0.0, -7.0], [0.4, -2.0], [0.8, -7.0]],
		"arma": [[0.0, -3.0], [0.4, 3.0], [0.8, -3.0]],
		"braco_frente": [[0.0, 5.0], [0.4, -5.0], [0.8, 5.0]],
	}, {"quadril": [[0.0, Vector2(0, 3)], [0.2, Vector2(0, -4)], [0.4, Vector2(0, 3)], [0.6, Vector2(0, -4)], [0.8, Vector2(0, 3)]],
		"canela_frente": [[0.0, Vector2.ZERO], [0.4, Vector2.ZERO], [0.55, Vector2(0, -14)], [0.7, Vector2(0, -4)], [0.8, Vector2.ZERO]],
		"canela_tras": [[0.0, Vector2.ZERO], [0.15, Vector2(0, -14)], [0.3, Vector2(0, -4)], [0.4, Vector2.ZERO], [0.8, Vector2.ZERO]]},
		[], {"coxa_frente": [[0.0, 1.0], [0.4, 1.0], [0.55, 0.88], [0.7, 0.96], [0.8, 1.0]],
		"coxa_tras": [[0.0, 1.0], [0.15, 0.88], [0.3, 0.96], [0.4, 1.0], [0.8, 1.0]]}))

	lib.add_animation("correr", _anim("correr", 0.5, true, {
		"coxa_frente": [[0.0, -13.0], [0.125, -2.0], [0.25, 10.0], [0.35, 2.0], [0.45, -8.0], [0.5, -13.0]],
		"canela_frente": [[0.0, 2.0], [0.125, 3.0], [0.25, 6.0], [0.35, 12.0], [0.45, 5.0], [0.5, 2.0]],
		"coxa_tras": [[0.0, 10.0], [0.1, 2.0], [0.2, -8.0], [0.25, -13.0], [0.375, -2.0], [0.5, 10.0]],
		"canela_tras": [[0.0, 6.0], [0.1, 12.0], [0.2, 5.0], [0.25, 2.0], [0.375, 3.0], [0.5, 6.0]],
		"tronco": [[0.0, 5.0], [0.125, 3.5], [0.25, 5.0], [0.375, 3.5], [0.5, 5.0]],
		"cabeca": [[0.0, -3.0], [0.25, -3.0], [0.5, -3.0]],
		"braco_tras": [[0.0, -24.0], [0.25, 22.0], [0.5, -24.0]],
		"antebraco_tras": [[0.0, -28.0], [0.25, -16.0], [0.5, -28.0]],
		"arma": [[0.0, -8.0], [0.25, 8.0], [0.5, -8.0]],
		"braco_frente": [[0.0, 12.0], [0.25, -10.0], [0.5, 12.0]],
		"escudo": [[0.0, -4.0], [0.5, -4.0]],
	}, {"quadril": [[0.0, Vector2(0, 6)], [0.125, Vector2(0, -9)], [0.25, Vector2(0, 6)], [0.375, Vector2(0, -9)], [0.5, Vector2(0, 6)]],
		"canela_frente": [[0.0, Vector2.ZERO], [0.25, Vector2.ZERO], [0.35, Vector2(0, -26)], [0.45, Vector2(0, -8)], [0.5, Vector2.ZERO]],
		"canela_tras": [[0.0, Vector2.ZERO], [0.1, Vector2(0, -26)], [0.2, Vector2(0, -8)], [0.25, Vector2.ZERO], [0.5, Vector2.ZERO]]},
		[], {"coxa_frente": [[0.0, 1.0], [0.25, 1.0], [0.35, 0.78], [0.45, 0.92], [0.5, 1.0]],
		"coxa_tras": [[0.0, 1.0], [0.1, 0.78], [0.2, 0.92], [0.25, 1.0], [0.5, 1.0]]}))

	# atacar: mesmos tempos da Fase 3 (antecipacao 0-0.11, golpe 0.11-0.16, recuperacao ate 0.34)
	lib.add_animation("atacar", _anim("atacar", 0.34, false, {
		"braco_tras": [[0.0, 0.0], [0.11, 135.0], [0.16, -62.0], [0.22, -55.0], [0.34, 0.0]],
		"antebraco_tras": [[0.0, 0.0], [0.11, 25.0], [0.16, -15.0], [0.22, -12.0], [0.34, 0.0]],
		"arma": [[0.0, 0.0], [0.11, 15.0], [0.16, -12.0], [0.34, 0.0]],
		"tronco": [[0.0, 0.0], [0.11, -9.0], [0.16, 11.0], [0.22, 9.0], [0.34, 0.0]],
		"cabeca": [[0.0, 0.0], [0.11, -4.0], [0.16, 5.0], [0.34, 0.0]],
		"braco_frente": [[0.0, 0.0], [0.11, -12.0], [0.16, 16.0], [0.34, 0.0]],
		"coxa_frente": [[0.0, 0.0], [0.11, 2.0], [0.16, -7.0], [0.22, -6.0], [0.34, 0.0]],
		"canela_frente": [[0.0, 0.0], [0.16, 3.0], [0.34, 0.0]],
		"coxa_tras": [[0.0, 0.0], [0.11, -2.0], [0.16, 7.0], [0.22, 6.0], [0.34, 0.0]],
		"canela_tras": [[0.0, 0.0], [0.16, 3.0], [0.34, 0.0]],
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
		"coxa_frente": [[0.0, 0.0], [0.5, -6.0], [0.85, -4.0], [1.1, -3.0]],
		"canela_frente": [[0.0, 0.0], [0.5, 6.0], [0.85, 4.0], [1.1, 3.0]],
		"coxa_tras": [[0.0, 0.0], [0.5, 5.0], [0.85, 3.0], [1.1, 4.0]],
		"canela_tras": [[0.0, 0.0], [0.5, 5.0], [0.85, 3.0], [1.1, 4.0]],
		"braco_tras": [[0.0, 0.0], [0.12, -16.0], [0.5, 10.0], [0.85, 55.0], [1.1, 48.0]],
		"antebraco_tras": [[0.0, 0.0], [0.5, -10.0], [0.85, 25.0], [1.1, 20.0]],
		"arma": [[0.0, 0.0], [0.5, 10.0], [0.85, 70.0], [1.1, 64.0]],
		"braco_frente": [[0.0, 0.0], [0.5, -20.0], [0.85, 70.0], [1.1, 64.0]],
		"quadril": [[0.0, 0.0], [0.5, 0.0], [0.85, -86.0], [0.95, -82.0], [1.1, -84.0]],
		"escudo": [[0.0, 0.0], [0.85, 25.0], [1.1, 22.0]],
	}, {"quadril": [[0.0, Vector2.ZERO], [0.12, Vector2(-10, 2)], [0.5, Vector2(-4, 36)], [0.85, Vector2(-20, 130)], [0.95, Vector2(-20, 120)], [1.1, Vector2(-20, 126)]],
		"canela_frente": [[0.0, Vector2.ZERO], [0.5, Vector2(0, -36)], [0.85, Vector2(0, -6)], [1.1, Vector2.ZERO]],
		"canela_tras": [[0.0, Vector2.ZERO], [0.5, Vector2(0, -33)], [0.85, Vector2(0, -5)], [1.1, Vector2.ZERO]],
		"tronco": [[0.0, Vector2.ZERO], [1.1, Vector2.ZERO]]},
		[[1.1, "morreu"]], {"coxa_frente": [[0.0, 1.0], [0.5, 0.7], [0.85, 0.95], [1.1, 1.0]],
		"coxa_tras": [[0.0, 1.0], [0.5, 0.7], [0.85, 0.95], [1.1, 1.0]]}))
	return lib
