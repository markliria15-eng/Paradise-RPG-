extends CharacterBody3D
## Heroi do prototipo 3D: anda com WASD/setas (acoes move_*) ou joystick.
## Carrega o modelo pago do Tripo se ele estiver na pasta (ignorada no Git);
## senao usa uma capsula provisoria com capuz azul-petroleo e cachecol vermelho.

const MODELO_PAGO := "res://jogo3d/modelos_pagos/heroi_tripo_knight.glb"
const SHADER_HEROI := preload("res://jogo3d/shaders/heroi_pele.gdshader")
## Textura do Tripo com as manchas cor de pele do cabelo pintadas por cima (tools/jogo3d/pintar_cabelo_heroi.py).
const TEXTURA_CORRIGIDA := "res://jogo3d/modelos_pagos/heroi_cor_corrigida.jpg"
const ALTURA_HEROI := 1.8
## Animacoes do Mixamo (FBX sem pele, X Bot). Ficam fora do Git, junto do modelo pago.
const PASTA_ANIMACOES := "res://jogo3d/modelos_pagos/animacoes/"
const ANIMACOES := {"parado": true, "andar": true, "correr": true, "golpe_espada": false}
const VEL_ANDAR_ANIM := 1.45  ## m/s em que a animacao de andar foi feita (para o pe nao deslizar)
const VEL_CORRER_ANIM := 4.6

@export var velocidade: float = 4.5          ## correndo
@export var velocidade_andar: float = 1.9    ## andando (Shift ou analogico pela metade)
@export var aceleracao: float = 14.0
## Rota automatica para gravar video (liga com --demo ou ao gravar com --write-movie)
@export var rota_demo: PackedVector3Array = PackedVector3Array()

var modelo: Node3D
var usando_modelo_pago := false
var _demo := false
var _rota_i := 0
var _passo := 0.0
var _mira := 0.0
var _anim: AnimationPlayer
var _anim_atual := ""
var _golpe_ate := 0.0
var _relogio := 0.0
var _ultimo_ponto := -1
var _inclinacao := 0.0      ## corpo entra na curva (comando 5 do reel: "additive lean")
var _mira_antes := 0.0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = ALTURA_HEROI
	col.shape = cap
	col.position.y = ALTURA_HEROI * 0.5
	add_child(col)
	modelo = _carregar_modelo_pago()
	if modelo == null:
		modelo = _capsula_provisoria()
	add_child(modelo)
	add_child(_anel_dourado())
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	_demo = args.has("--demo") or args.has("--write-movie") or Engine.get_write_movie_path() != ""


func _carregar_modelo_pago() -> Node3D:
	var cena: Node3D = null
	if ResourceLoader.exists(MODELO_PAGO):
		var ps := load(MODELO_PAGO) as PackedScene
		if ps:
			cena = ps.instantiate() as Node3D
	elif FileAccess.file_exists(ProjectSettings.globalize_path(MODELO_PAGO)):
		var doc := GLTFDocument.new()
		var estado := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(MODELO_PAGO), estado) == OK:
			cena = doc.generate_scene(estado) as Node3D
	if cena == null:
		print("[heroi_3d] modelo pago nao encontrado: usando capsula provisoria")
		return null
	# escala para ~1,8 m e pe no chao
	var caixa := _caixa(cena)
	var raiz := Node3D.new()
	raiz.name = "Modelo"
	raiz.add_child(cena)
	if caixa.size.y > 0.001:
		var s := ALTURA_HEROI / caixa.size.y
		cena.scale = Vector3.ONE * s
		cena.position = Vector3(-caixa.get_center().x * s, -caixa.position.y * s, -caixa.get_center().z * s)
	usando_modelo_pago = true
	_consertar_materiais(cena)
	_dar_espada(cena)
	_ligar_animacoes(cena)
	print("[heroi_3d] modelo do Tripo carregado (altura original %.2f)" % caixa.size.y)
	return raiz


## Troca o material do Tripo por `heroi_pele.gdshader`: o mapa de relevo (normal map) do Tripo
## nao casa com as tangentes do modelo (o rosto ficava dividido em duas metades e a boca manchada)
## e a rugosidade deixava a pele com brilho de plastico. Da camera alta o relevo da armadura quase
## nao aparece, e sao duas texturas em vez de tres para o celular.
func _consertar_materiais(cena: Node) -> void:
	var pilha: Array = [cena]
	while not pilha.is_empty():
		var n: Node = pilha.pop_back()
		pilha.append_array(n.get_children())
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m and m.albedo_texture:
				var novo := ShaderMaterial.new()
				novo.shader = SHADER_HEROI
				var cor: Texture2D = m.albedo_texture
				if ResourceLoader.exists(TEXTURA_CORRIGIDA):
					cor = load(TEXTURA_CORRIGIDA)
				novo.set_shader_parameter("textura_cor", cor)
				novo.set_shader_parameter("textura_metal_rugosidade", m.roughness_texture if m.roughness_texture else m.metallic_texture)
				mi.set_surface_override_material(i, novo)


## Espada low-poly feita no codigo, presa no osso da mao direita (BoneAttachment3D).
## A posicao na mao e calculada pelos ossos dos dedos do proprio modelo, entao serve para
## qualquer heroi com esqueleto Mixamo.
func _dar_espada(cena: Node) -> void:
	var sk := RetargetMixamo.achar(cena, "Skeleton3D") as Skeleton3D
	if sk == null:
		return
	var mao := sk.find_bone("mixamorig_RightHand")
	var meio := sk.find_bone("mixamorig_RightHandMiddle1")
	var indic := sk.find_bone("mixamorig_RightHandIndex1")
	var mindinho := sk.find_bone("mixamorig_RightHandPinky1")
	if mao < 0 or meio < 0 or indic < 0 or mindinho < 0:
		return
	var g_mao := sk.get_bone_global_rest(mao)
	var inv := g_mao.affine_inverse()
	var p_meio := inv * sk.get_bone_global_rest(meio).origin
	var p_ind := inv * sk.get_bone_global_rest(indic).origin
	var p_min := inv * sk.get_bone_global_rest(mindinho).origin
	var dedos := p_meio.normalized()                       # da mao para os dedos
	var lamina := (p_ind - p_min).normalized()              # do mindinho para o indicador: a lamina sai por ai
	lamina = (lamina - dedos * lamina.dot(dedos)).normalized()
	var palma := dedos.cross(lamina).normalized()
	var esc := p_meio.length() / 0.06                      # tamanho da mao (o modelo nao esta em metros)
	var presa := BoneAttachment3D.new()
	presa.name = "MaoDireita"
	presa.bone_name = "mixamorig_RightHand"
	sk.add_child(presa)
	var espada := Node3D.new()
	espada.name = "Espada"
	# eixo Y da espada = lamina; Z = palma; a empunhadura fica no meio da palma
	espada.transform = Transform3D(Basis(palma.cross(lamina), lamina, palma), p_meio * 0.55 + palma * 0.012 * esc)
	espada.scale = Vector3.ONE * esc
	presa.add_child(espada)
	var aco := StandardMaterial3D.new()
	aco.albedo_color = Color("#c8ccd4")
	aco.metallic = 0.9
	aco.roughness = 0.3
	var ouro := StandardMaterial3D.new()
	ouro.albedo_color = Color("#c89838")
	ouro.metallic = 0.8
	ouro.roughness = 0.4
	var couro := StandardMaterial3D.new()
	couro.albedo_color = Color("#4a3020")
	couro.roughness = 0.9
	var pecas := [
		# [malha, tamanho, posicao, material]
		["caixa", Vector3(0.042, 0.5, 0.008), Vector3(0, 0.34, 0), aco],    # lamina
		["prisma", Vector3(0.042, 0.07, 0.008), Vector3(0, 0.625, 0), aco], # ponta
		["caixa", Vector3(0.17, 0.022, 0.03), Vector3(0, 0.08, 0), ouro],   # guarda
		["caixa", Vector3(0.028, 0.13, 0.028), Vector3(0, 0.005, 0), couro],# cabo
		["esfera", Vector3(0.022, 0.022, 0.022), Vector3(0, -0.07, 0), ouro],# pomo
	]
	for p in pecas:
		var mi := MeshInstance3D.new()
		match p[0]:
			"caixa":
				var bm := BoxMesh.new()
				bm.size = p[1]
				mi.mesh = bm
			"prisma":
				var pm := PrismMesh.new()
				pm.size = p[1]
				mi.mesh = pm
			"esfera":
				var sm := SphereMesh.new()
				sm.radius = p[1].x
				sm.height = p[1].x * 2.0
				sm.radial_segments = 8
				sm.rings = 4
				mi.mesh = sm
		mi.position = p[2]
		mi.material_override = p[3]
		espada.add_child(mi)


func _ligar_animacoes(cena: Node3D) -> void:
	var lib := AnimationLibrary.new()
	for nome in ANIMACOES:
		var caminho: String = PASTA_ANIMACOES + nome + ".fbx"
		if not ResourceLoader.exists(caminho):
			continue
		var ps := load(caminho) as PackedScene
		if ps == null:
			continue
		var fonte := ps.instantiate()
		var a := RetargetMixamo.converter(cena, fonte, ANIMACOES[nome])
		fonte.free()
		if a:
			lib.add_animation(nome, a)
	if lib.get_animation_list().is_empty():
		print("[heroi_3d] sem animacoes do Mixamo em ", PASTA_ANIMACOES)
		return
	_anim = AnimationPlayer.new()
	_anim.name = "Animacoes"
	cena.add_child(_anim)
	_anim.add_animation_library("", lib)
	_tocar("parado", 0.0)
	print("[heroi_3d] animacoes: ", lib.get_animation_list())


func _tocar(nome: String, mistura := 0.2, velocidade_anim := 1.0) -> void:
	if _anim == null or not _anim.has_animation(nome):
		return
	_anim.speed_scale = velocidade_anim
	if _anim_atual != nome:
		_anim.play(nome, mistura)
		_anim_atual = nome


func golpear() -> void:
	if _anim and _anim.has_animation("golpe_espada") and _relogio >= _golpe_ate:
		_anim_atual = ""
		_tocar("golpe_espada", 0.1, 1.15)
		_golpe_ate = _relogio + _anim.get_animation("golpe_espada").length / 1.15 - 0.15


func _caixa(no: Node) -> AABB:
	var total := AABB()
	var primeiro := true
	var pilha: Array = [no]
	while not pilha.is_empty():
		var n: Node = pilha.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var t := _transform_ate(mi, no)
			var a := t * mi.get_aabb()
			total = a if primeiro else total.merge(a)
			primeiro = false
		pilha.append_array(n.get_children())
	return total


func _transform_ate(n: Node3D, raiz: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var atual: Node = n
	while atual != null and atual != raiz:
		if atual is Node3D:
			t = (atual as Node3D).transform * t
		atual = atual.get_parent()
	return t


func _material(cor: Color, rugosidade := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	return m


func _capsula_provisoria() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Modelo"
	var corpo := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.34
	cm.height = 1.25
	cm.radial_segments = 16
	cm.rings = 6
	corpo.mesh = cm
	corpo.position.y = 0.63
	corpo.material_override = _material(Color("#2c5560")) # azul-petroleo
	raiz.add_child(corpo)
	var cabeca := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 16
	sm.rings = 8
	cabeca.mesh = sm
	cabeca.position.y = 1.45
	cabeca.material_override = _material(Color("#e0b090"))
	raiz.add_child(cabeca)
	var capuz := MeshInstance3D.new()
	var cz := SphereMesh.new()
	cz.radius = 0.34
	cz.height = 0.5
	cz.is_hemisphere = true
	cz.radial_segments = 16
	cz.rings = 6
	capuz.mesh = cz
	capuz.position = Vector3(0, 1.5, -0.04)
	capuz.material_override = _material(Color("#244a54"))
	raiz.add_child(capuz)
	var cachecol := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.2
	tm.outer_radius = 0.33
	tm.rings = 16
	tm.ring_segments = 8
	cachecol.mesh = tm
	cachecol.position.y = 1.18
	cachecol.material_override = _material(Color("#a82820"))
	raiz.add_child(cachecol)
	var mochila := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.5, 0.22)
	mochila.mesh = bm
	mochila.position = Vector3(0, 0.85, -0.36)
	mochila.material_override = _material(Color("#7a5a38"))
	raiz.add_child(mochila)
	var espada := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.06, 0.9, 0.12)
	espada.mesh = em
	espada.position = Vector3(0.42, 0.75, 0.12)
	espada.rotation_degrees = Vector3(25, 0, 0)
	espada.material_override = _material(Color("#c8ccd4"), 0.35)
	raiz.add_child(espada)
	return raiz


func _anel_dourado() -> MeshInstance3D:
	var anel := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.48
	tm.outer_radius = 0.56
	tm.rings = 32
	tm.ring_segments = 4
	anel.mesh = tm
	anel.scale = Vector3(1, 0.08, 1)
	anel.position.y = 0.03
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#d8a830")
	m.emission_enabled = true
	m.emission = Color("#c89020")
	m.emission_energy_multiplier = 0.6
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	anel.material_override = m
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anel.name = "AnelDourado"
	return anel


func _entrada() -> Vector2:
	var v := Vector2.ZERO
	if InputMap.has_action("move_left"):
		v = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var j := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if j.length() > 0.2:
		v = j
	if _demo and v == Vector2.ZERO and rota_demo.size() > 0:
		var alvo := rota_demo[_rota_i % rota_demo.size()]
		var d := Vector2(alvo.x - global_position.x, alvo.z - global_position.z)
		if d.length() < 0.6:
			_rota_i += 1
			if _rota_i % 5 == 2:
				golpear()
		if _relogio < _golpe_ate:
			return Vector2.ZERO
		# trechos andando e trechos correndo
		v = d.normalized() * (0.4 if _rota_i % 4 == 1 else 1.0)
	if Input.is_key_pressed(KEY_SHIFT):
		v *= velocidade_andar / velocidade
	return v.limit_length(1.0)


func _physics_process(delta: float) -> void:
	_relogio += delta
	if (InputMap.has_action("attack") and Input.is_action_just_pressed("attack")) or Input.is_key_pressed(KEY_SPACE):
		golpear()
	var e := _entrada()
	if _relogio < _golpe_ate:
		e = Vector2.ZERO
	var desejada := Vector3(e.x, 0.0, e.y) * velocidade
	var h := Vector3(velocity.x, 0, velocity.z).move_toward(desejada, aceleracao * delta)
	velocity.x = h.x
	velocity.z = h.z
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	var rapidez := Vector2(velocity.x, velocity.z).length()
	if rapidez > 0.2:
		_mira = lerp_angle(_mira, atan2(velocity.x, velocity.z), 1.0 - exp(-12.0 * delta))
	# inclina o corpo para dentro da curva (ate ~13 graus), proporcional a velocidade de giro
	var giro := wrapf(_mira - _mira_antes, -PI, PI) / maxf(delta, 0.0001)
	_mira_antes = _mira
	var alvo_incl := clampf(-giro * 0.045 * clampf(rapidez / velocidade, 0.0, 1.0), -0.23, 0.23)
	_inclinacao = lerpf(_inclinacao, alvo_incl, 1.0 - exp(-8.0 * delta))
	modelo.rotation.y = _mira
	if _anim:
		modelo.rotation.z = _inclinacao
	if _anim:
		if _relogio < _golpe_ate:
			pass
		elif rapidez < 0.25:
			_tocar("parado", 0.25)
		elif rapidez < 3.0:
			_tocar("andar", 0.2, clampf(rapidez / VEL_ANDAR_ANIM, 0.6, 1.8))
		else:
			_tocar("correr", 0.2, clampf(rapidez / VEL_CORRER_ANIM, 0.7, 1.4))
		return
	# balanco simples de passo enquanto nao ha animacao
	_passo += delta * rapidez * 2.2
	var forca := clampf(rapidez / velocidade, 0.0, 1.0)
	modelo.position.y = abs(sin(_passo)) * 0.07 * forca
	modelo.rotation.z = sin(_passo) * 0.05 * forca
