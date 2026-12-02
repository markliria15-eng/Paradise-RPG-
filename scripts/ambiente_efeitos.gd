extends Node2D
class_name AmbienteEfeitos
## Efeitos de ambiente que seguem a camera (criado pelo Clima):
## raios de sol, vagalumes a noite, folhas caindo na Floresta e poeira na luz do sol.

const MAPAS_FLORESTA := ["forest_boars", "world_reset"]

var raios: Sprite2D
var vagalumes: GPUParticles2D
var folhas: GPUParticles2D
var poeira: GPUParticles2D
var _mat_raios: ShaderMaterial
var _forca_raios := 0.0

func criar(ruido: Texture2D) -> void:
	_mat_raios = ShaderMaterial.new()
	_mat_raios.shader = load("res://assets/shaders/raios_sol.gdshader")
	_mat_raios.set_shader_parameter("ruido", ruido)
	raios = Sprite2D.new()
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	raios.texture = ImageTexture.create_from_image(img)
	raios.material = _mat_raios
	raios.visible = false
	add_child(raios)
	var aditivo := CanvasItemMaterial.new()
	aditivo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	aditivo.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	# vagalumes: pontinhos verde-amarelos que piscam e vagueiam
	vagalumes = _novo(_brilho(16, Color(0.85, 1.0, 0.45)), 5.0, aditivo)
	var m := vagalumes.process_material as ParticleProcessMaterial
	m.direction = Vector3(0, -1, 0)
	m.spread = 180.0
	m.initial_velocity_min = 8.0
	m.initial_velocity_max = 22.0
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_scale = 3.0
	m.turbulence_influence_min = 0.06
	m.turbulence_influence_max = 0.14
	m.scale_min = 0.6
	m.scale_max = 1.2
	m.color_ramp = _rampa([0.0, 0.15, 0.3, 0.45, 0.6, 0.8, 1.0], [0.0, 1.0, 0.25, 1.0, 0.35, 1.0, 0.0], Color(1, 1, 1))
	# folhas caindo (so na Floresta)
	folhas = _novo(_folha(), 7.0, null)
	m = folhas.process_material as ParticleProcessMaterial
	m.direction = Vector3(0.45, 1, 0)
	m.spread = 15.0
	m.initial_velocity_min = 22.0
	m.initial_velocity_max = 48.0
	m.gravity = Vector3(0, 6, 0)
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -90.0
	m.angular_velocity_max = 90.0
	m.turbulence_enabled = true
	m.turbulence_noise_scale = 5.0
	m.turbulence_influence_min = 0.03
	m.turbulence_influence_max = 0.08
	m.scale_min = 1.6
	m.scale_max = 2.6
	var cores := Gradient.new()
	cores.offsets = PackedFloat32Array([0.0, 0.45, 0.75, 1.0])
	cores.colors = PackedColorArray([Color(0.45, 0.7, 0.25), Color(0.75, 0.75, 0.25), Color(0.95, 0.6, 0.2), Color(0.8, 0.35, 0.15)])
	var ct := GradientTexture1D.new()
	ct.gradient = cores
	m.color_initial_ramp = ct
	m.color_ramp = _rampa([0.0, 0.1, 0.85, 1.0], [0.0, 1.0, 1.0, 0.0], Color(1, 1, 1))
	# poeira dourada flutuando na luz do sol
	poeira = _novo(_brilho(8, Color(1.0, 0.92, 0.7)), 6.0, aditivo)
	m = poeira.process_material as ParticleProcessMaterial
	m.direction = Vector3(0.2, -1, 0)
	m.spread = 60.0
	m.initial_velocity_min = 3.0
	m.initial_velocity_max = 10.0
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_scale = 2.0
	m.turbulence_influence_min = 0.02
	m.turbulence_influence_max = 0.06
	m.scale_min = 0.4
	m.scale_max = 1.0
	m.color_ramp = _rampa([0.0, 0.3, 0.7, 1.0], [0.0, 0.55, 0.55, 0.0], Color(1, 1, 1))

## Chamado a cada quadro pelo Clima.
func atualizar(vista: Vector2, mapa: String, chuva: float, neve: float, neblina: float, nublado: float, fechado: bool) -> void:
	var q: int = Atmosfera.qualidade
	var h := DayNightCycle.hora_efetiva()
	var escuro := DayNightCycle.escuridao()
	var floresta := MAPAS_FLORESTA.has(mapa)
	var area := Vector3(vista.x * 0.6 + 80.0, vista.y * 0.6 + 80.0, 0.0)
	# raios de sol: fortes de manha e no fim da tarde, fracos ao meio-dia, nada a noite
	var f := _curva_raios(h) * (1.0 - chuva) * (1.0 - neve * 0.8) * (1.0 - nublado * 0.75) * (1.0 - neblina * 0.3)
	if fechado or q == Atmosfera.Qualidade.BAIXA:
		f = 0.0
	_forca_raios = lerpf(_forca_raios, f, 0.05)
	raios.visible = _forca_raios > 0.01
	if raios.visible:
		raios.scale = (vista + Vector2(200, 200)) / 4.0
		var tarde := h >= 12.0
		_mat_raios.set_shader_parameter("forca", _forca_raios)
		_mat_raios.set_shader_parameter("direcao", Vector2(-0.5, 0.866) if tarde else Vector2(0.5, 0.866))
		_mat_raios.set_shader_parameter("cor", Color(1.0, 0.76, 0.42) if tarde else Color(1.0, 0.93, 0.72))
	# vagalumes a noite (mais na Floresta), sem chuva/neve
	var vg := smoothstep(0.45, 0.8, escuro) * (1.0 - chuva) * (1.0 - neve) * (1.0 if floresta else 0.45)
	if fechado:
		vg = 0.0
	_ligar(vagalumes, vg, area, [12, 24, 40][q])
	# folhas na Floresta (de dia e de noite), menos com chuva, nenhuma com neve
	var fl := (1.0 if floresta else 0.0) * (1.0 - neve) * (1.0 - chuva * 0.6)
	_ligar(folhas, fl, area, [6, 14, 22][q])
	# poeira so onde ha sol
	_ligar(poeira, clampf(_forca_raios * 1.6, 0.0, 1.0), area, [0, 26, 44][q])

func _curva_raios(h: float) -> float:
	var pontos := [[5.3, 0.0], [6.5, 0.9], [8.0, 1.0], [10.0, 0.55], [12.5, 0.3], [15.0, 0.6], [17.0, 1.0], [18.4, 0.7], [19.2, 0.0]]
	if h <= pontos[0][0] or h >= pontos[-1][0]:
		return 0.0
	for i in range(pontos.size() - 1):
		var a: Array = pontos[i]
		var b: Array = pontos[i + 1]
		if h <= b[0]:
			return lerpf(a[1], b[1], smoothstep(a[0], b[0], h))
	return 0.0

func _ligar(p: GPUParticles2D, quanto: float, area: Vector3, quantidade: int) -> void:
	if p.amount != maxi(1, quantidade):
		p.amount = maxi(1, quantidade)
	p.emitting = quanto > 0.03 and quantidade > 0
	p.amount_ratio = clampf(quanto, 0.0, 1.0)
	(p.process_material as ParticleProcessMaterial).emission_box_extents = area

func _novo(tex: Texture2D, vida: float, mat: Material) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.texture = tex
	p.lifetime = vida
	p.emitting = false
	p.local_coords = false
	p.visibility_rect = Rect2(-4000, -4000, 8000, 8000)
	if mat != null:
		p.material = mat
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.process_material = m
	add_child(p)
	return p

func _rampa(pos: Array, alfas: Array, cor: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(pos)
	var cs := PackedColorArray()
	for a in alfas:
		cs.append(Color(cor, float(a)))
	g.colors = cs
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

func _brilho(tam: int, cor: Color) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(cor, 0.8), Color(cor, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = tam
	t.height = tam
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

func _folha() -> Texture2D:
	# folhinha em pixel art (5x3), branca: a cor vem das particulas
	var img := Image.create(5, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for p in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(2, 2), Vector2i(3, 2)]:
		img.set_pixelv(p, Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)
