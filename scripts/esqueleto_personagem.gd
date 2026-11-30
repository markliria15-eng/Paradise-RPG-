extends Node2D
class_name EsqueletoPersonagem
## Personagem de recorte (Fase 6): Skeleton2D + Bone2D com cabeca, tronco, bracos, pernas e
## arma. As animacoes (parado, andar, correr, atacar, levar_dano, morrer) mexem nos OSSOS,
## entao servem para qualquer personagem: para trocar de personagem, troque so `pecas`.

signal tempo(nome: String)  # "antecipacao", "golpe", "recuperacao", "fim" (ataque) e "morreu"

const LOOPS := ["parado", "andar", "correr"]

@export var pecas: PecasPersonagem:
	set(v):
		pecas = v
		if is_inside_tree():
			aplicar_pecas()
@export var virado_esquerda := false:
	set(v):
		virado_esquerda = v
		if is_inside_tree():
			$Corpo.scale.x = -absf($Corpo.scale.x) if v else absf($Corpo.scale.x)
## Escala da animacao de andar/correr pela velocidade (1 = normal).
@export_range(0.3, 3.0, 0.05) var velocidade_animacao := 1.0

@onready var animacoes: AnimationPlayer = $Animacoes
var _loop_atual := "parado"
var morto := false

func _ready() -> void:
	aplicar_pecas()
	virado_esquerda = virado_esquerda
	animacoes.animation_finished.connect(_ao_terminar)
	animacoes.play("parado")

func aplicar_pecas() -> void:
	if pecas == null:
		return
	for parte in PecasPersonagem.PARTES:
		var s := find_child("Peca_" + parte, true, false) as Sprite2D
		if s == null:
			continue
		s.texture = pecas.textura(parte)
		s.centered = false
		s.offset = -pecas.pivo(parte)

func parado() -> void:
	_loop("parado")

func andar() -> void:
	_loop("andar")

func correr() -> void:
	_loop("correr")

func atacar() -> void:
	if morto:
		return
	animacoes.speed_scale = 1.0
	animacoes.stop()
	animacoes.play("atacar")

func levar_dano() -> void:
	if morto:
		return
	animacoes.speed_scale = 1.0
	animacoes.stop()
	animacoes.play("levar_dano")
	for s in find_children("Peca_*", "Sprite2D", true, false):
		HitFeedback.piscar(s)

func morrer() -> void:
	if morto:
		return
	morto = true
	animacoes.speed_scale = 1.0
	animacoes.play("morrer")

func reviver() -> void:
	morto = false
	animacoes.play("RESET")
	animacoes.advance(0)
	_loop("parado")

func _loop(nome: String) -> void:
	_loop_atual = nome
	if morto or animacoes.current_animation in ["atacar", "levar_dano"]:
		return
	animacoes.speed_scale = velocidade_animacao if nome != "parado" else 1.0
	if animacoes.current_animation != nome:
		animacoes.play(nome, 0.12)

func _ao_terminar(nome: StringName) -> void:
	if nome == &"morrer":
		tempo.emit("morreu")
	elif not morto:
		_loop(_loop_atual)
		animacoes.play(_loop_atual, 0.1)

## Chamado pela trilha de metodo da animacao "atacar" (mesmos tempos da Fase 3).
func _marcar(nome: String) -> void:
	tempo.emit(nome)
