extends Node

## Camera dinamica (tecnica "dynamic camera system").
## - Olha um pouco para onde o heroi esta andando (ve o que vem pela frente).
## - Na briga, puxa o enquadramento para o meio dos monstros perto.
## - Com varios monstros ou chefe, abre um pouco o zoom para caber a luta.
## Mexe so em position/zoom da camera do heroi. O tremor dos golpes usa camera.offset (HitFeedback),
## entao os dois somam sem brigar. O zoom escolhido pelo jogador (+/-) continua sendo a base.

const OLHAR_A_FRENTE := 64.0   # px na direcao do movimento, andando na velocidade cheia
const VELOCIDADE_CHEIA := 220.0
const RAIO_BRIGA := 380.0      # monstros ate esta distancia contam para a briga
const PUXAO_BRIGA := 0.32      # quanto do centro da briga a camera acompanha
const MAX_DESVIO := 104.0
const SUAVE_POS := 3.2         # quanto maior, mais rapido a camera chega no alvo
const SUAVE_ZOOM := 1.4
const ZOOM_CHEFE := 0.86       # < 1 = afasta
const ZOOM_MUITOS := 0.9       # 4+ monstros perto
const ZOOM_ALGUNS := 0.95      # 2-3 monstros perto

const MainEstado := preload("res://scripts/main_partes/main_estado.gd")

static var ativa := true

var main: Node
var _fator_zoom := 1.0
var _cam: Camera2D


func _process(delta: float) -> void:
	if main == null or not is_instance_valid(main):
		return
	var cam: Camera2D = main.get("player_camera")
	var p: Node2D = main.get("player")
	if cam == null or p == null or not is_instance_valid(cam) or not is_instance_valid(p):
		return
	if cam != _cam:
		_cam = cam
		_fator_zoom = 1.0
	if not ativa:
		cam.position = Vector2.ZERO
		return
	var alvo := Vector2.ZERO
	var vel: Vector2 = p.get("velocity") if p.get("velocity") != null else Vector2.ZERO
	if vel.length() > 20.0:
		alvo = vel.normalized() * OLHAR_A_FRENTE * clampf(vel.length() / VELOCIDADE_CHEIA, 0.0, 1.0)
	var soma := Vector2.ZERO
	var n := 0
	var chefe := false
	for e in p.get_tree().get_nodes_in_group("enemies"):
		if not (e is Node2D) or not is_instance_valid(e):
			continue
		var d: Vector2 = (e as Node2D).global_position - p.global_position
		if d.length_squared() > RAIO_BRIGA * RAIO_BRIGA:
			continue
		soma += d
		n += 1
		if bool(e.get("boss")):
			chefe = true
	if n > 0:
		alvo += (soma / float(n)) * PUXAO_BRIGA
	alvo = alvo.limit_length(MAX_DESVIO)
	cam.position = cam.position.lerp(alvo, 1.0 - exp(-SUAVE_POS * delta))
	var fz := 1.0
	if chefe:
		fz = ZOOM_CHEFE
	elif n >= 4:
		fz = ZOOM_MUITOS
	elif n >= 2:
		fz = ZOOM_ALGUNS
	_fator_zoom = lerpf(_fator_zoom, fz, 1.0 - exp(-SUAVE_ZOOM * delta))
	var tw = main.get("zoom_tween")
	if tw is Tween and (tw as Tween).is_valid() and (tw as Tween).is_running():
		return  # o jogador esta mudando o zoom (+/-): deixa a animacao dele terminar
	var zooms: Array = MainEstado.CAMERA_ZOOMS
	var base := float(zooms[clampi(int(main.get("hud_zoom_index")), 0, zooms.size() - 1)])
	cam.zoom = Vector2.ONE * base * _fator_zoom
