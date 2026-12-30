extends Node
## Autoload Clima (Fase Atmosfera): chuva, tempestade, neve (caindo e acumulando no chao
## e em cima dos objetos) e neblina com densidade ajustavel.
## Por enquanto o estado e escolhido pelo jogo/teste; na etapa do clima real ele vira o
## clima da cidade do jogador (descoberta pelo servidor).

signal clima_mudou(estado: int, intensidade: float)
signal relampago_caiu  # o sistema sistemico decide se o raio cai perto do heroi

enum Estado { LIMPO, NUBLADO, CHUVA, TEMPESTADE, NEVE, NEBLINA }
const NOMES := ["Limpo", "Nublado", "Chuva", "Tempestade", "Neve", "Neblina"]
## Mapas fechados: sem chuva/neve (a neblina continua).
const MAPAS_FECHADOS := ["bat_cave", "crystal_mines"]
## Neblina extra por mapa (somada a do clima).
const NEBLINA_DO_MAPA := {"forest_boars": 0.12, "world_reset": 0.12}

var estado := Estado.LIMPO
var intensidade := 0.7
## Cobertura de neve no chao (0..1): cresce devagar nevando e derrete quando para.
var neve_no_chao := 0.0
## Segundos para a neve cobrir o chao todo / para derreter.
@export var tempo_para_cobrir := 90.0
@export var tempo_para_derreter := 60.0
## Neblina automatica de manha cedo (5h-9h), alem da do clima.
@export var neblina_da_manha := 0.22

var mapa_atual := ""
var _raiz: Node2D
var _camera: Camera2D
var _chuva: GPUParticles2D
var _respingos: GPUParticles2D
var _neve: GPUParticles2D
var _neblina: Sprite2D
var _mat_chao: ShaderMaterial
var _mat_topo: ShaderMaterial
var _mat_vento: ShaderMaterial   # mesmo shader do topo, com balanco: arvores, arbustos e capim
var _relogio_vento := 0.0
# o que balanca no vento (nome do arquivo da textura); troncos, tocos e caidos ficam parados
const VEGETACAO := ["tree", "arvore", "bush", "arbusto", "grass_tuft", "capim", "fern", "samambaia", "pine", "pinheiro", "palm", "palmeira", "flower", "flor"]
const NAO_BALANCA := ["tronco", "caido", "stump", "toco", "log"]
var _mat_neblina: ShaderMaterial
var _main: Node
var _ambiente: AmbienteEfeitos
var _peso := {"chuva": 0.0, "neve": 0.0, "neblina": 0.0, "escuro": 0.0}  # valores suavizados
var _relampago := 0.0
var _prox_relampago := 4.0
var _tex_ruido: NoiseTexture2D
## Vento (sistema sistemico, Bloco 2): direcao normalizada e forca 0..1. Muda devagar;
## tempestade venta forte, neblina quase parada. Espalha fogo e fumaca, seca quem esta molhado.
const VENTO_FAIXA := [[0.05, 0.35], [0.15, 0.5], [0.25, 0.6], [0.65, 1.0], [0.15, 0.45], [0.0, 0.12]]
var vento_dir := Vector2(1, 0)
var vento_forca := 0.2
var _vento_alvo_dir := Vector2(1, 0)
var _vento_alvo_forca := 0.2
var _vento_troca := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.012
	fn.fractal_octaves = 3
	_tex_ruido = NoiseTexture2D.new()
	_tex_ruido.width = 256
	_tex_ruido.height = 256
	_tex_ruido.seamless = true
	_tex_ruido.noise = fn
	_mat_chao = ShaderMaterial.new()
	_mat_chao.shader = load("res://assets/shaders/neve_chao.gdshader")
	_mat_chao.set_shader_parameter("ruido", _tex_ruido)
	_mat_topo = ShaderMaterial.new()
	_mat_topo.shader = load("res://assets/shaders/neve_topo.gdshader")
	_mat_vento = ShaderMaterial.new()
	_mat_vento.shader = _mat_topo.shader
	_mat_vento.set_shader_parameter("balanco", 1.0)
	_mat_neblina = ShaderMaterial.new()
	_mat_neblina.shader = load("res://assets/shaders/neblina.gdshader")
	_mat_neblina.set_shader_parameter("ruido", _tex_ruido)
	Atmosfera.qualidade_mudou.connect(func(_n): _ajustar_quantidades())

func definir(novo: int, forca: float = 0.7) -> void:
	estado = clampi(novo, 0, Estado.size() - 1)
	intensidade = clampf(forca, 0.0, 1.0)
	_prox_relampago = randf_range(2.0, 6.0)
	_vento_troca = 0.0  # clima novo, vento novo
	clima_mudou.emit(estado, intensidade)

func vento() -> Vector2:
	return Vector2.ZERO if fechado() else vento_dir * vento_forca

func vento_forte() -> bool:
	return vento_forca >= 0.6 and not fechado()

## Para testes e demonstracoes: fixa o vento na hora.
func definir_vento(direcao: Vector2, forca: float) -> void:
	vento_dir = direcao.normalized() if direcao != Vector2.ZERO else Vector2(1, 0)
	_vento_alvo_dir = vento_dir
	vento_forca = clampf(forca, 0.0, 1.0)
	_vento_alvo_forca = vento_forca
	_vento_troca = randf_range(40.0, 70.0)

func _atualizar_vento(delta: float) -> void:
	_vento_troca -= delta
	if _vento_troca <= 0.0:
		_vento_troca = randf_range(25.0, 60.0)
		var faixa: Array = VENTO_FAIXA[estado]
		_vento_alvo_forca = randf_range(float(faixa[0]), float(faixa[1]))
		_vento_alvo_dir = _vento_alvo_dir.rotated(randf_range(-PI / 3.0, PI / 3.0)).normalized()
	vento_dir = vento_dir.slerp(_vento_alvo_dir, clampf(delta * 0.1, 0.0, 1.0)).normalized()
	vento_forca = move_toward(vento_forca, _vento_alvo_forca, delta * 0.05)

func proximo() -> void:
	definir((estado + 1) % Estado.size(), intensidade)

## Cria as camadas do clima dentro do jogo (somem junto quando o jogo fecha).
func anexar(main: Node) -> void:
	_main = main
	if _raiz != null and is_instance_valid(_raiz):
		_raiz.queue_free()
	_raiz = Node2D.new()
	_raiz.name = "Clima"
	_raiz.z_index = 1500
	_raiz.z_as_relative = false
	main.add_child(_raiz)
	_chuva = _particulas(_textura_linha(), 1.0)
	_chuva.local_coords = true
	_respingos = _particulas(_textura_anel(), 0.32)
	_respingos.local_coords = true
	_neve = _particulas(_textura_floco(), 7.0)
	_neve.local_coords = false
	_neblina = Sprite2D.new()
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_neblina.texture = ImageTexture.create_from_image(img)
	_neblina.material = _mat_neblina
	_neblina.visible = false
	_raiz.add_child(_neblina)
	_ambiente = AmbienteEfeitos.new()
	_ambiente.name = "Ambiente"
	_raiz.add_child(_ambiente)
	_ambiente.criar(_tex_ruido)
	_configurar_chuva()
	_configurar_neve()
	_ajustar_quantidades()

func entrar_mapa(map_id: String) -> void:
	mapa_atual = map_id
	if _main == null:
		return
	var mundo: Node = _main.get("world")
	if mundo == null:
		return
	# chao: pedacos do mapa (grupo map_stream); objetos: sprites grandes sem material
	for no in _main.get_tree().get_nodes_in_group("map_stream"):
		if no is CanvasItem and (no as CanvasItem).material == null:
			(no as CanvasItem).material = _mat_chao
	for no in mundo.find_children("*", "Node2D", true, false):
		if (no is Sprite2D or no is AnimatedSprite2D) and (no as CanvasItem).material == null and not no.is_in_group("map_stream"):
			if (no as Node2D).z_index <= -100 or _e_personagem(no):
				continue
			var tex: Texture2D = (no as Sprite2D).texture if no is Sprite2D else null
			if no is AnimatedSprite2D:
				var a := no as AnimatedSprite2D
				tex = a.sprite_frames.get_frame_texture(a.animation, 0) if a.sprite_frames != null else null
			if tex != null and _e_vegetacao(tex):
				(no as CanvasItem).material = _mat_vento
			elif tex != null and tex.get_height() >= 80:
				(no as CanvasItem).material = _mat_topo

func _e_vegetacao(tex: Texture2D) -> bool:
	var arquivo := tex.resource_path.get_file().to_lower()
	if arquivo.is_empty():
		return false
	for n in NAO_BALANCA:
		if arquivo.contains(n):
			return false
	for v in VEGETACAO:
		if arquivo.contains(v):
			return true
	return false

func _e_personagem(no: Node) -> bool:
	var p := no
	while p != null and p != _main:
		if p.is_in_group("enemies") or p.is_in_group("player") or p.is_in_group("npcs") or p.is_in_group("players") or p is CharacterBody2D:
			return true
		p = p.get_parent()
	return false

## Cor que multiplica a do ciclo de dia (chuva escurece e esfria; relampago clareia).
func tinta() -> Color:
	var e: float = _peso["escuro"]
	var c := Color(1, 1, 1).lerp(Color(0.68, 0.74, 0.86), e)
	if _relampago > 0.0:
		c = c.lerp(Color(1.6, 1.6, 1.75), _relampago)
	return c

func fechado() -> bool:
	return MAPAS_FECHADOS.has(mapa_atual)

func _process(delta: float) -> void:
	_atualizar_vento(delta)
	if _raiz == null or not is_instance_valid(_raiz):
		return
	var forte := intensidade
	var alvo_chuva := 0.0
	var alvo_neve := 0.0
	var alvo_neblina := 0.0
	var alvo_escuro := 0.0
	match estado:
		Estado.NUBLADO:
			alvo_escuro = 0.35 * forte
		Estado.CHUVA:
			alvo_chuva = forte
			alvo_escuro = 0.45 + 0.3 * forte
			alvo_neblina = 0.12 * forte
		Estado.TEMPESTADE:
			alvo_chuva = 1.0
			alvo_escuro = 0.95
			alvo_neblina = 0.18
		Estado.NEVE:
			alvo_neve = forte
			alvo_escuro = 0.25
			alvo_neblina = 0.15 * forte
		Estado.NEBLINA:
			alvo_neblina = forte
			alvo_escuro = 0.2
	if fechado():
		alvo_chuva = 0.0
		alvo_neve = 0.0
		alvo_escuro = 0.0
	alvo_neblina += float(NEBLINA_DO_MAPA.get(mapa_atual, 0.0))
	var h := DayNightCycle.hora_efetiva()
	if h >= 4.5 and h <= 9.5:
		alvo_neblina += neblina_da_manha * (1.0 - absf(h - 6.5) / 3.0)
	alvo_neblina = clampf(alvo_neblina, 0.0, 1.0)
	var k := clampf(delta * 0.6, 0.0, 1.0)  # transicao suave (~3 s)
	_peso["chuva"] = lerpf(_peso["chuva"], alvo_chuva, k)
	_peso["neve"] = lerpf(_peso["neve"], alvo_neve, k)
	_peso["neblina"] = lerpf(_peso["neblina"], alvo_neblina, k)
	var escuro_antes: float = _peso["escuro"]
	_peso["escuro"] = lerpf(_peso["escuro"], alvo_escuro, k)
	# neve acumulando / derretendo
	if alvo_neve > 0.05:
		neve_no_chao = minf(alvo_neve, neve_no_chao + delta / tempo_para_cobrir)
	else:
		neve_no_chao = maxf(0.0, neve_no_chao - delta / tempo_para_derreter)
	_mat_chao.set_shader_parameter("cobertura", neve_no_chao)
	_mat_topo.set_shader_parameter("cobertura", neve_no_chao)
	_mat_vento.set_shader_parameter("cobertura", neve_no_chao)
	# vento nas folhas: em mapa fechado nao venta; a rajada acelera com o vento forte
	_relogio_vento += delta * (0.6 + vento_forca)
	_mat_vento.set_shader_parameter("vento", vento())
	_mat_vento.set_shader_parameter("tempo_rajada", _relogio_vento)
	# relampagos na tempestade
	var relampago_antes := _relampago
	_relampago = maxf(0.0, _relampago - delta * 3.5)
	if estado == Estado.TEMPESTADE and not fechado():
		_prox_relampago -= delta
		if _prox_relampago <= 0.0:
			_relampago = 1.0
			relampago_caiu.emit()
			_prox_relampago = randf_range(4.0, 11.0)
	if absf(_peso["escuro"] - escuro_antes) > 0.0001 or _relampago > 0.0 or relampago_antes > 0.0:
		DayNightCycle.atualizar_cor()
	_seguir_camera()

func _seguir_camera() -> void:
	if _camera == null or not is_instance_valid(_camera):
		_camera = _main.get("player_camera") if _main != null else null
		if _camera == null:
			return
	var centro := _camera.get_screen_center_position()
	var vista := _raiz.get_viewport_rect().size / _camera.zoom
	_raiz.global_position = centro
	var baixa := Atmosfera.qualidade == Atmosfera.Qualidade.BAIXA
	# chuva: nasce acima da tela e cai inclinada
	var c: float = _peso["chuva"]
	_chuva.emitting = c > 0.05
	_respingos.emitting = c > 0.25 and not baixa
	_chuva.amount_ratio = clampf(c, 0.0, 1.0)
	_respingos.amount_ratio = clampf(c, 0.0, 1.0)
	_chuva.position = Vector2(-vista.x * 0.12, -vista.y * 0.5 - 80.0)
	(_chuva.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(vista.x * 0.65 + 120.0, 8.0, 0.0)
	_chuva.lifetime = (vista.y + 200.0) / 1150.0
	(_respingos.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(vista.x * 0.5, vista.y * 0.5, 0.0)
	# neve: nasce em toda a area visivel (coordenadas do mundo)
	var n: float = _peso["neve"]
	_neve.emitting = n > 0.05
	_neve.amount_ratio = clampf(n, 0.0, 1.0)
	(_neve.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(vista.x * 0.6 + 80.0, vista.y * 0.6 + 80.0, 0.0)
	var nublado := (0.35 * intensidade if estado == Estado.NUBLADO else 0.0) + (1.0 if estado == Estado.TEMPESTADE else 0.0)
	_ambiente.atualizar(vista, mapa_atual, c, n, _peso["neblina"], nublado, fechado())
	# neblina
	var d: float = _peso["neblina"]
	_neblina.visible = d > 0.01 and not baixa
	if _neblina.visible:
		_neblina.scale = (vista + Vector2(200, 200)) / 4.0
		_mat_neblina.set_shader_parameter("densidade", d)
		_mat_neblina.set_shader_parameter("detalhe", Atmosfera.qualidade == Atmosfera.Qualidade.ALTA)

func _ajustar_quantidades() -> void:
	if _chuva == null or not is_instance_valid(_chuva):
		return
	var q: int = Atmosfera.qualidade
	_chuva.amount = [180, 420, 700][q]
	_respingos.amount = [1, 50, 90][q]
	_neve.amount = [150, 320, 520][q]

func _particulas(tex: Texture2D, vida: float) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.texture = tex
	p.lifetime = vida
	p.emitting = false
	p.visibility_rect = Rect2(-4000, -4000, 8000, 8000)
	p.process_material = ParticleProcessMaterial.new()
	(p.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_raiz.add_child(p)
	return p

func _configurar_chuva() -> void:
	var m := _chuva.process_material as ParticleProcessMaterial
	m.direction = Vector3(0.22, 1.0, 0.0)
	m.spread = 2.0
	m.initial_velocity_min = 1050.0
	m.initial_velocity_max = 1300.0
	m.gravity = Vector3.ZERO
	m.particle_flag_align_y = true
	m.scale_min = 0.9
	m.scale_max = 1.6
	m.color = Color(0.86, 0.91, 1.0, 0.72)
	var r := _respingos.process_material as ParticleProcessMaterial
	r.gravity = Vector3.ZERO
	r.initial_velocity_min = 0.0
	r.initial_velocity_max = 0.0
	r.scale_min = 0.6
	r.scale_max = 1.3
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.3))
	curva.add_point(Vector2(1, 1.4))
	var ct := CurveTexture.new()
	ct.curve = curva
	r.scale_curve = ct
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.85, 0.9, 1.0, 0.55), Color(0.85, 0.9, 1.0, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	r.color_ramp = gt

func _configurar_neve() -> void:
	var m := _neve.process_material as ParticleProcessMaterial
	m.direction = Vector3(0.25, 1.0, 0.0)
	m.spread = 18.0
	m.initial_velocity_min = 45.0
	m.initial_velocity_max = 95.0
	m.gravity = Vector3(0, 6, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.0
	m.turbulence_noise_scale = 4.0
	m.turbulence_influence_min = 0.04
	m.turbulence_influence_max = 0.1
	m.scale_min = 0.6
	m.scale_max = 1.6
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt

func _textura_linha() -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 3
	t.height = 44
	t.fill_from = Vector2(0.5, 0.0)
	t.fill_to = Vector2(0.5, 1.0)
	return t

func _textura_floco() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 14
	t.height = 14
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

func _textura_anel() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.15), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 16
	t.height = 8
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t
