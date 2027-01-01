extends Node
class_name ProceduralAnimator

## Animacao procedural por cima dos quadros desenhados (nao precisa de arte nova).
## Serve para qualquer personagem ou monstro: ponha este no como filho e aponte "alvo" para o Sprite2D.
## Ele so mexe na escala, posicao e rotacao do desenho (nunca no corpo fisico, na colisao, no dano ou no online).
##  - respiracao leve parado
##  - balanco e inclinacao ao andar/correr, para o lado do movimento
##  - esticar/achatar ao pular, cair e atacar
##  - recuo ao levar dano
## Quem usa so informa o estado: atualizar_movimento(velocidade), pular(), cair(), atacar(direcao), levar_dano(de_onde).

@export var alvo: NodePath = ^"../Sprite2D"
@export var sombra: NodePath = ^""
@export var ativo := true
## Onde ficam os pes, em fracao da altura da textura a partir do centro (0.46 = pes perto da borda de baixo).
## O desenho estica/achata e inclina em volta dos pes, entao eles nao "flutuam".
@export_range(0.0, 0.5, 0.01) var pes_fracao := 0.46

@export_group("Respiracao (parado)")
@export_range(0.0, 0.08, 0.001) var respiracao_amplitude := 0.02
@export_range(0.2, 6.0, 0.05) var respiracao_duracao := 1.6
## Quanto a largura acompanha (negativo = afina quando sobe, como peito enchendo).
@export_range(-1.0, 1.0, 0.05) var respiracao_largura := -0.35

@export_group("Andar / correr")
@export_range(0.0, 8.0, 0.1) var passo_altura_px := 2.0
@export_range(0.5, 6.0, 0.05) var passos_por_segundo := 4.5
## Velocidade (px/s) considerada "correndo": passo e inclinacao chegam ao maximo nela.
@export_range(20.0, 600.0, 5.0) var velocidade_corrida := 230.0
@export_range(0.0, 15.0, 0.1) var inclinacao_graus := 5.0
@export_range(0.0, 15.0, 0.1) var balanco_graus := 1.6
@export_range(0.0, 0.1, 0.001) var passo_achatar := 0.022
@export_range(1.0, 30.0, 0.5) var suavizar := 12.0

@export_group("Esticar e achatar")
@export var pulo_esticar := Vector2(0.86, 1.16)
@export var queda_achatar := Vector2(1.18, 0.84)
@export var ataque_antecipar := Vector2(1.1, 0.9)
@export var ataque_golpe := Vector2(0.92, 1.09)
@export_range(0.0, 20.0, 0.5) var ataque_avanco_px := 9.0
@export_range(0.0, 20.0, 0.5) var ataque_inclinar_graus := 7.0  # golpe de lado: inclina para tras no preparo e para frente no golpe
@export_range(0.02, 0.5, 0.01) var ataque_antecipacao_s := 0.06
@export_range(0.02, 0.5, 0.01) var ataque_golpe_s := 0.07
@export_range(0.02, 0.8, 0.01) var ataque_volta_s := 0.16
@export_range(0.02, 0.8, 0.01) var esticar_volta_s := 0.22

@export_group("Recuo ao levar dano")
@export_range(0.0, 30.0, 0.5) var recuo_px := 7.0
@export_range(0.02, 0.5, 0.01) var recuo_ida_s := 0.05
@export_range(0.02, 0.8, 0.01) var recuo_volta_s := 0.22
@export var recuo_achatar := Vector2(1.12, 0.9)
@export_range(0.0, 20.0, 0.5) var recuo_inclinar_graus := 6.0

# estado animado (os Tweens mexem nestes valores; o _process junta tudo no desenho)
var _respira := 0.0
var _esticar := Vector2.ONE
var _empurrao := Vector2.ZERO
var _tranco_graus := 0.0
# movimento informado por quem usa
var _velocidade := Vector2.ZERO
var _fase_passo := 0.0
var _intensidade_passo := 0.0
var _inclinacao := 0.0
var _suspenso := false
# o que este componente aplicou da ultima vez (para nao acumular e respeitar quem mexe no sprite)
var _sprite: Node2D
var _base_escala := Vector2.ONE
var _base_posicao := Vector2.ZERO
var _base_rotacao := 0.0
var _aplicado_escala := Vector2.ONE
var _aplicado_posicao := Vector2.ZERO
var _aplicado_rotacao := 0.0
var _tem_base := false
var _sombra: Node2D
var _sombra_escala_base := Vector2.ONE
var _tween_respira: Tween
var _tween_esticar: Tween
var _tween_recuo: Tween


func _ready() -> void:
	_sprite = get_node_or_null(alvo) as Node2D
	if not sombra.is_empty():
		_sombra = get_node_or_null(sombra) as Node2D
	_iniciar_respiracao()


func _iniciar_respiracao() -> void:
	if _tween_respira != null and _tween_respira.is_valid():
		_tween_respira.kill()
	_respira = 0.0
	if respiracao_amplitude <= 0.0:
		return
	_tween_respira = create_tween().set_loops()
	_tween_respira.tween_property(self, "_respira", 1.0, respiracao_duracao * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween_respira.tween_property(self, "_respira", 0.0, respiracao_duracao * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Troca o desenho alvo (ex.: quando o sprite e recriado).
func definir_alvo(no: Node2D, no_sombra: Node2D = null) -> void:
	_restaurar()
	_sprite = no
	_sombra = no_sombra
	_tem_base = false


## Chame todo quadro (ou quando mudar) com a velocidade do corpo em px/s.
func atualizar_movimento(velocidade: Vector2) -> void:
	_velocidade = velocidade


## Pausa tudo e devolve o desenho ao normal (ex.: profissao, montaria, cutscene).
func suspender(valor: bool) -> void:
	if valor == _suspenso:
		return
	_suspenso = valor
	if valor:
		_restaurar()


func pular() -> void:
	_tocar_esticar([[pulo_esticar, 0.06, Tween.EASE_OUT], [Vector2.ONE, esticar_volta_s, Tween.EASE_IN_OUT]])


func cair() -> void:
	_tocar_esticar([[queda_achatar, 0.05, Tween.EASE_OUT], [Vector2.ONE, esticar_volta_s, Tween.EASE_OUT]], Tween.TRANS_BACK)


## Ataque em 3 tempos: antecipa (achata e recua), golpe (estica e avanca), volta.
func atacar(direcao: Vector2 = Vector2.ZERO) -> void:
	var d := direcao.normalized() if direcao.length() > 0.01 else Vector2.ZERO
	_tocar_esticar([[ataque_antecipar, ataque_antecipacao_s, Tween.EASE_OUT], [ataque_golpe, ataque_golpe_s, Tween.EASE_OUT], [Vector2.ONE, ataque_volta_s, Tween.EASE_IN_OUT]])
	if d != Vector2.ZERO and ataque_avanco_px > 0.0:
		_tocar_empurrao([[-d * ataque_avanco_px * 0.5, ataque_antecipacao_s], [d * ataque_avanco_px, ataque_golpe_s], [Vector2.ZERO, ataque_volta_s]], 0.0)


## Ataque em 3 tempos, cada um chamado no quadro certo (pelo AnimationPlayer do ataque):
## antecipar = recua e achata (fica segurado); golpear = estica e avanca rapido; recuperar = volta ao normal.
func antecipar(direcao: Vector2 = Vector2.ZERO, duracao: float = -1.0) -> void:
	var t := ataque_antecipacao_s if duracao <= 0.0 else duracao
	var d := direcao.normalized() if direcao.length() > 0.01 else Vector2.ZERO
	_tocar_esticar([[ataque_antecipar, t, Tween.EASE_OUT]])
	if d != Vector2.ZERO and ataque_avanco_px > 0.0:
		_tocar_empurrao([[-d * ataque_avanco_px * 0.45, t]], -_inclinar_para(d) * 0.6)


func golpear(direcao: Vector2 = Vector2.ZERO, duracao: float = -1.0) -> void:
	var t := ataque_golpe_s if duracao <= 0.0 else duracao
	var d := direcao.normalized() if direcao.length() > 0.01 else Vector2.ZERO
	_tocar_esticar([[ataque_golpe, t, Tween.EASE_OUT]], Tween.TRANS_EXPO)
	if d != Vector2.ZERO and ataque_avanco_px > 0.0:
		_tocar_empurrao([[d * ataque_avanco_px, t]], _inclinar_para(d))


func recuperar(duracao: float = -1.0) -> void:
	var t := ataque_volta_s if duracao <= 0.0 else duracao
	_tocar_esticar([[Vector2.ONE, t, Tween.EASE_IN_OUT]])
	_tocar_empurrao([[Vector2.ZERO, t]], 0.0)
	if _tween_recuo != null and _tween_recuo.is_valid():
		_tween_recuo.parallel().tween_property(self, "_tranco_graus", 0.0, t).set_trans(Tween.TRANS_QUAD)


func _inclinar_para(d: Vector2) -> float:
	return ataque_inclinar_graus * signf(d.x) if absf(d.x) > 0.5 else 0.0


## Recuo ao levar dano: o desenho e empurrado para longe de quem bateu e volta.
func levar_dano(de_onde: Vector2 = Vector2.ZERO) -> void:
	var d := de_onde.normalized() if de_onde.length() > 0.01 else Vector2.ZERO
	if d == Vector2.ZERO:
		d = Vector2(randf_range(-1.0, 1.0), -0.3).normalized()
	var graus := recuo_inclinar_graus * signf(d.x) if absf(d.x) > 0.2 else 0.0
	_tocar_empurrao([[d * recuo_px, recuo_ida_s], [Vector2.ZERO, recuo_volta_s]], graus)
	_tocar_esticar([[recuo_achatar, recuo_ida_s, Tween.EASE_OUT], [Vector2.ONE, recuo_volta_s, Tween.EASE_OUT]])


func _tocar_esticar(passos: Array, trans: int = Tween.TRANS_QUAD) -> void:
	if _tween_esticar != null and _tween_esticar.is_valid():
		_tween_esticar.kill()
	_tween_esticar = create_tween()
	for p in passos:
		_tween_esticar.tween_property(self, "_esticar", p[0], float(p[1])).set_trans(trans).set_ease(int(p[2]))


func _tocar_empurrao(passos: Array, graus: float) -> void:
	if _tween_recuo != null and _tween_recuo.is_valid():
		_tween_recuo.kill()
	_tween_recuo = create_tween()
	var primeiro := true
	for p in passos:
		var t := float(p[1])
		_tween_recuo.tween_property(self, "_empurrao", p[0], t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if primeiro else Tween.EASE_IN_OUT)
		if graus != 0.0:
			_tween_recuo.parallel().tween_property(self, "_tranco_graus", graus if primeiro else 0.0, t).set_trans(Tween.TRANS_QUAD)
		primeiro = false


func _process(delta: float) -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	if not ativo or _suspenso:
		return
	_capturar_base()
	# passo: intensidade 0..1 pela velocidade, fase avanca com o tempo
	var rapidez := clampf(_velocidade.length() / maxf(1.0, velocidade_corrida), 0.0, 1.0)
	_intensidade_passo = lerpf(_intensidade_passo, rapidez, clampf(delta * suavizar, 0.0, 1.0))
	if rapidez > 0.02:
		_fase_passo += delta * passos_por_segundo * lerpf(0.75, 1.35, rapidez) * TAU * 0.5
	var passo := absf(sin(_fase_passo)) * _intensidade_passo
	var alvo_inclinacao := clampf(_velocidade.x / maxf(1.0, velocidade_corrida), -1.0, 1.0) * inclinacao_graus
	_inclinacao = lerpf(_inclinacao, alvo_inclinacao, clampf(delta * suavizar, 0.0, 1.0))
	var balanco := sin(_fase_passo) * balanco_graus * _intensidade_passo
	# respiracao some enquanto anda
	var respira := (_respira - 0.5) * 2.0 * respiracao_amplitude * (1.0 - _intensidade_passo)
	var escala_mul := Vector2(1.0 + respira * respiracao_largura, 1.0 + respira)
	escala_mul *= Vector2(1.0 + passo * passo_achatar, 1.0 - passo * passo_achatar)
	escala_mul *= _esticar
	var graus := _inclinacao + balanco + _tranco_graus
	var deslocamento := Vector2(0.0, -passo * passo_altura_px) + _empurrao
	_aplicar(escala_mul, deslocamento, deg_to_rad(graus), passo)


# Se outro codigo mudou o sprite (troca de quadro, montaria, degrau, profissao), o valor dele vira a nova base.
func _capturar_base() -> void:
	if not _tem_base or not _sprite.scale.is_equal_approx(_aplicado_escala):
		_base_escala = _sprite.scale
	if not _tem_base or not _sprite.position.is_equal_approx(_aplicado_posicao):
		_base_posicao = _sprite.position
	if not _tem_base or not is_equal_approx(_sprite.rotation, _aplicado_rotacao):
		_base_rotacao = _sprite.rotation
	if _sombra != null and is_instance_valid(_sombra) and (not _tem_base):
		_sombra_escala_base = _sombra.scale
	_tem_base = true


func _aplicar(escala_mul: Vector2, deslocamento: Vector2, rotacao: float, passo: float) -> void:
	var escala := _base_escala * escala_mul
	# pes: ponto fixo do desenho (em volta dele estica, achata e inclina)
	var altura := 0.0
	var tex: Texture2D = _sprite.get("texture") as Texture2D
	if tex != null:
		altura = float(tex.get_height())
		if int(altura) == 256:  # quadros de 256 (ataque/profissao) tem o mesmo centro e escala dos de 192
			altura = 192.0
	var pes_local := Vector2(0.0, altura * pes_fracao)
	var pes_antes := pes_local * _base_escala
	var pes_depois := (pes_local * escala).rotated(rotacao)
	var posicao := _base_posicao + (pes_antes - pes_depois) + deslocamento
	_sprite.scale = escala
	_sprite.position = posicao
	_sprite.rotation = _base_rotacao + rotacao
	_aplicado_escala = _sprite.scale
	_aplicado_posicao = _sprite.position
	_aplicado_rotacao = _sprite.rotation
	if _sombra != null and is_instance_valid(_sombra):
		# sombra encolhe um pouco quando o corpo sobe no passo e clareia com a altura do corpo
		_sombra.scale = _sombra_escala_base * (1.0 - passo * 0.06)
		_sombra.modulate.a = 1.0 - clampf(-deslocamento.y / 24.0, 0.0, 1.0) * 0.5


func _restaurar() -> void:
	if _sprite != null and is_instance_valid(_sprite) and _tem_base:
		if _sprite.scale.is_equal_approx(_aplicado_escala):
			_sprite.scale = _base_escala
		if _sprite.position.is_equal_approx(_aplicado_posicao):
			_sprite.position = _base_posicao
		if is_equal_approx(_sprite.rotation, _aplicado_rotacao):
			_sprite.rotation = _base_rotacao
	if _sombra != null and is_instance_valid(_sombra) and _tem_base:
		_sombra.scale = _sombra_escala_base
		_sombra.modulate.a = 1.0
	_tem_base = false
