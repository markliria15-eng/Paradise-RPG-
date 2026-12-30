extends Camera3D
## Camera alta e fixa do Paradise 3D (alvo: Vale Selvagem).
## Nao gira e nao desce para o lado: so segue o heroi, com suavizacao.

@export var alvo_caminho: NodePath
@export var inclinacao_graus: float = 55.0  ## angulo em relacao ao chao
@export var distancia: float = 24.0         ## metros da camera ate o heroi
@export var suavizacao: float = 4.0         ## maior = segue mais rapido
@export var olhar_a_frente: float = 1.2     ## metros a frente do movimento

var _alvo: Node3D
var _foco := Vector3.ZERO
var _frente := Vector3.ZERO


func _ready() -> void:
	fov = 32.0
	_alvo = get_node_or_null(alvo_caminho) as Node3D
	rotation_degrees = Vector3(-inclinacao_graus, 0.0, 0.0)
	if _alvo:
		_foco = _alvo.global_position
	_posicionar()


func _process(delta: float) -> void:
	if _alvo == null:
		return
	var vel := Vector3.ZERO
	if _alvo is CharacterBody3D:
		vel = (_alvo as CharacterBody3D).velocity
		vel.y = 0.0
	var frente_alvo := vel.normalized() * olhar_a_frente if vel.length() > 0.3 else Vector3.ZERO
	_frente = _frente.lerp(frente_alvo, 1.0 - exp(-2.0 * delta))
	var destino := _alvo.global_position + _frente
	_foco = _foco.lerp(destino, 1.0 - exp(-suavizacao * delta))
	_posicionar()


func _posicionar() -> void:
	var ang := deg_to_rad(inclinacao_graus)
	# camera atras (+Z) e acima do foco; rotacao fixa
	global_position = _foco + Vector3(0.0, sin(ang) * distancia, cos(ang) * distancia) + Vector3(0, 0.8, 0)
	rotation_degrees = Vector3(-inclinacao_graus, 0.0, 0.0)
