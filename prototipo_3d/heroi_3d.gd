extends Node3D
class_name Heroi3D
# Personagem 3D com esqueleto (Bloco 1 do plano 3D). O modelo vem de um .glb com ossos e
# animacoes (KayKit Adventurers, CC0). A arma e uma peca presa no osso da mao: por isso
# encaixa em qualquer golpe. Guardar = a arma passa para um suporte preso no peito (costas).
#
# Sem deslize: a velocidade da animacao de andar/correr e ajustada para o passo casar com a
# velocidade real do corpo (o passo de cada animacao e medido nos ossos dos pes ao montar).

signal acao_terminou(nome: String)

var modelo: Node3D
var anim: AnimationPlayer
var esqueleto: Skeleton3D
var arma: Node3D
var _arma_mao: Node3D            # onde a arma fica na mao (vem do modelo)
var _arma_mao_xf := Transform3D.IDENTITY
var _costas: BoneAttachment3D
var arma_guardada := false
var costas_xf := Transform3D.IDENTITY

var velocidade := Vector3.ZERO   # metros por segundo, no chao (x, z)
var vel_andar := 1.6             # medido em _medir_passo
var vel_correr := 4.4
var limiar_corrida := 3.0
var anim_parado := "Idle"
var anim_andar := "Walking_A"
var anim_correr := "Running_A"
var acao := ""
var _anim_atual := ""
var _troca_arma_em := -1.0       # tempo da acao em que a arma troca de suporte
var _troca_para_costas := false
var _tempo_acao := 0.0

func montar(arquivo: String, nome_arma: String, esconder: Array) -> void:
	modelo = (load(arquivo) as PackedScene).instantiate()
	add_child(modelo)
	anim = modelo.find_children("*", "AnimationPlayer", true, false)[0]
	esqueleto = modelo.find_children("*", "Skeleton3D", true, false)[0]
	for m in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.name in esconder:
			mi.visible = false
		if mi.name == nome_arma:
			arma = mi
	if arma != null:
		_arma_mao = arma.get_parent()
		_arma_mao_xf = arma.transform
	_costas = BoneAttachment3D.new()
	_costas.bone_name = "chest"
	esqueleto.add_child(_costas)
	for n in ["Idle", "Unarmed_Idle", "2H_Melee_Idle", "Walking_A", "Walking_B", "Walking_C",
			"Running_A", "Running_B", "Spellcasting", "2H_Ranged_Aiming", "1H_Ranged_Aiming", "Blocking"]:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(_fim_anim)
	vel_andar = _medir_passo(anim_andar, vel_andar)
	vel_correr = _medir_passo(anim_correr, vel_correr)
	limiar_corrida = (vel_andar + vel_correr) * 0.5
	_tocar(anim_parado, 1.0, 0.0)

# Velocidade do chao que a animacao "pisa": enquanto o pe esta no chao (ponto mais baixo),
# ele anda para tras na mesma velocidade que o corpo deveria andar para frente.
func _medir_passo(nome: String, padrao: float) -> float:
	if not anim.has_animation(nome):
		return padrao
	var a := anim.get_animation(nome)
	var vels: Array[float] = []
	for pe in ["foot.l", "foot.r"]:
		var osso := esqueleto.find_bone(pe)
		if osso < 0:
			continue
		var n := 90
		var ys: Array[float] = []
		var zs: Array[float] = []
		anim.play(nome)
		for i in n + 1:
			anim.seek(a.length * i / n, true)
			var p := (esqueleto.global_transform * esqueleto.get_bone_global_pose(osso)).origin - global_position
			ys.append(p.y)
			zs.append(p.z)
		var y_min: float = ys.min()
		for i in n:
			if ys[i] < y_min + 0.03:
				var dz := (zs[i + 1] - zs[i]) / (a.length / n)
				if dz < 0.0:
					vels.append(-dz)
	anim.stop()
	if vels.is_empty():
		return padrao
	vels.sort()
	return vels[vels.size() / 2]

func _tocar(nome: String, escala: float, mistura := 0.18) -> void:
	if _anim_atual != nome:
		anim.play(nome, mistura)
		_anim_atual = nome
	anim.speed_scale = escala

func fazer(nome: String, escala := 1.0) -> void:
	if not anim.has_animation(nome):
		return
	acao = nome
	_tempo_acao = 0.0
	_anim_atual = ""
	anim.play(nome, 0.08)
	anim.speed_scale = escala
	_anim_atual = nome

func guardar_arma() -> void:
	if arma == null or arma_guardada:
		return
	_troca_para_costas = true
	_troca_arma_em = 0.35
	fazer("Interact", 1.4)

func sacar_arma() -> void:
	if arma == null or not arma_guardada:
		return
	_troca_para_costas = false
	_troca_arma_em = 0.3
	fazer("Interact", 1.4)

func _trocar_suporte() -> void:
	if _troca_para_costas:
		arma.reparent(_costas, false)
		arma.transform = costas_xf
		arma_guardada = true
	else:
		arma.reparent(_arma_mao, false)
		arma.transform = _arma_mao_xf
		arma_guardada = false

func _fim_anim(nome: StringName) -> void:
	if String(nome) == acao:
		var feita := acao
		acao = ""
		_anim_atual = ""
		acao_terminou.emit(feita)

func _process(delta: float) -> void:
	if anim == null:
		return
	var plano := Vector3(velocidade.x, 0, velocidade.z)
	var spd := plano.length()
	if spd > 0.05:
		var alvo := atan2(plano.x, plano.z)
		rotation.y = lerp_angle(rotation.y, alvo, clampf(12.0 * delta, 0.0, 1.0))
	global_position += plano * delta
	if acao != "":
		_tempo_acao += delta * anim.speed_scale
		if _troca_arma_em >= 0.0 and _tempo_acao >= _troca_arma_em:
			_troca_arma_em = -1.0
			_trocar_suporte()
		return
	var parado := anim_parado if (arma_guardada or arma == null) else anim_parado
	if spd < 0.05:
		_tocar(parado, 1.0)
	elif spd < limiar_corrida:
		_tocar(anim_andar, spd / vel_andar)
	else:
		_tocar(anim_correr, spd / vel_correr)
