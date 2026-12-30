extends Node3D
## Primeiro prototipo 3D do Paradise (alvo: Vale Selvagem).
## Monta em codigo: chao, grama com vento (MultiMesh em blocos de 10 m), arvores,
## praca de pedra com poco, poste com luz quente, bancos, pedras e um medidor de FPS.
## Nao mexe em nada do jogo 2D.

const SHADER_GRAMA := preload("res://jogo3d/shaders/grama_vento.gdshader")
const SHADER_FOLHAS := preload("res://jogo3d/shaders/folhas_vento.gdshader")
const SHADER_PEDRA := preload("res://jogo3d/shaders/pedra_praca.gdshader")
const SHADER_CHAO := preload("res://jogo3d/shaders/chao_grama.gdshader")

const TAMANHO_MUNDO := 70.0   ## metros (quadrado centrado na praca)
const BLOCO := 10.0           ## grama dividida em blocos para a camera descartar o que nao ve
const TUFOS_POR_M2 := 5.0
const RAIO_PRACA := 5.6

var mat_grama: ShaderMaterial
var mats_folhas: Array = []
var heroi: Node3D
var _rng := RandomNumberGenerator.new()
var _livres: Array = []   ## [Vector2 centro, raio] onde nao nasce grama
var _rotulo_fps: Label
var _rotulo_coord: Label
var _t_fps := 0.0
var _amostras_fps: Array = []
var _tempo := 0.0


func _ready() -> void:
	_rng.seed = 20261230
	heroi = get_node_or_null("Heroi")
	var sol := get_node_or_null("Sol") as DirectionalLight3D
	if sol:
		sol.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	_criar_chao()
	_criar_praca()
	_criar_poste(Vector3(4.6, 0, 3.4))
	_criar_poste(Vector3(-4.8, 0, -2.6))
	_criar_banco(Vector3(0, 0, -4.4), 0.0)
	_criar_banco(Vector3(-4.3, 0, 1.8), 75.0)
	_criar_arvores()
	_criar_pedras()
	_criar_grama()
	_criar_hud()
	if heroi and "rota_demo" in heroi:
		heroi.rota_demo = PackedVector3Array([
			Vector3(0, 0, 3.5), Vector3(3.5, 0, 0), Vector3(7, 0, -5), Vector3(11, 0, -9),
			Vector3(6, 0, -13), Vector3(-1, 0, -12), Vector3(-6.5, 0, -7), Vector3(-7, 0, 2),
			Vector3(-4, 0, 8), Vector3(0, 0, 9),
		])


func _process(delta: float) -> void:
	_tempo += delta
	if heroi and mat_grama:
		mat_grama.set_shader_parameter("pos_heroi", heroi.global_position)
		for m in mats_folhas:
			m.set_shader_parameter("pos_heroi", heroi.global_position)
	if heroi and _rotulo_coord:
		_rotulo_coord.text = "X %d · Y %d" % [roundi(heroi.global_position.x), roundi(-heroi.global_position.z)]
	_t_fps += delta
	if _t_fps >= 1.0:
		_t_fps = 0.0
		var fps := Engine.get_frames_per_second()
		var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tri := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		_rotulo_fps.text = "FPS %d · %d chamadas · %dk triangulos" % [fps, dc, tri / 1000]
		if _tempo > 2.0:
			_amostras_fps.append(fps)
		print("[medidor] t=%.0fs fps=%d draw_calls=%d triangulos=%d" % [_tempo, fps, dc, tri])


func _exit_tree() -> void:
	if not _amostras_fps.is_empty():
		var soma := 0.0
		for f in _amostras_fps:
			soma += f
		print("[medidor] FPS medio %.1f (min %d)" % [soma / _amostras_fps.size(), _amostras_fps.min()])


# ---------------------------------------------------------------- chao

func _criar_chao() -> void:
	var corpo := StaticBody3D.new()
	corpo.name = "Chao"
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(TAMANHO_MUNDO + 40, 1, TAMANHO_MUNDO + 40)
	forma.shape = caixa
	forma.position.y = -0.5
	corpo.add_child(forma)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(TAMANHO_MUNDO + 40, TAMANHO_MUNDO + 40)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = SHADER_CHAO
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corpo.add_child(mi)
	add_child(corpo)


# ---------------------------------------------------------------- praca

func _criar_praca() -> void:
	var praca := MeshInstance3D.new()
	praca.name = "Praca"
	var cm := CylinderMesh.new()
	cm.top_radius = RAIO_PRACA
	cm.bottom_radius = RAIO_PRACA + 0.1
	cm.height = 0.12
	cm.radial_segments = 48
	cm.rings = 1
	praca.mesh = cm
	praca.position.y = 0.04
	var m := ShaderMaterial.new()
	m.shader = SHADER_PEDRA
	praca.material_override = m
	add_child(praca)
	_livres.append([Vector2.ZERO, RAIO_PRACA + 0.3])
	# borda de pedras maiores em volta (um MultiMesh = uma chamada de desenho)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.16, 0.36)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	var n := 40
	mm.instance_count = n
	for i in n:
		var a := TAU * i / n
		var t := Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * (RAIO_PRACA + 0.12), 0.07, sin(a) * (RAIO_PRACA + 0.12)))
		mm.set_instance_transform(i, t)
		mm.set_instance_color(i, Color("#585848") if i % 3 else Color("#685858"))
	var borda := MultiMeshInstance3D.new()
	borda.name = "BordaPraca"
	borda.multimesh = mm
	var mb := StandardMaterial3D.new()
	mb.vertex_color_use_as_albedo = true
	mb.roughness = 0.9
	borda.material_override = mb
	add_child(borda)
	# poco no centro
	var poco := StaticBody3D.new()
	poco.name = "Poco"
	var anel := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.95
	am.bottom_radius = 1.05
	am.height = 0.7
	am.radial_segments = 16
	anel.mesh = am
	anel.position.y = 0.35
	anel.material_override = _mat(Color("#786868"))
	poco.add_child(anel)
	var agua := MeshInstance3D.new()
	var ag := CylinderMesh.new()
	ag.top_radius = 0.8
	ag.bottom_radius = 0.8
	ag.height = 0.05
	ag.radial_segments = 16
	agua.mesh = ag
	agua.position.y = 0.62
	var ma := _mat(Color("#082848"), 0.15)
	ma.metallic_specular = 0.8
	agua.material_override = ma
	poco.add_child(agua)
	for lado in [-1, 1]:
		var pilar := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.14, 1.5, 0.14)
		pilar.mesh = pb
		pilar.position = Vector3(0.85 * lado, 1.1, 0)
		pilar.material_override = _mat(Color("#886838"))
		poco.add_child(pilar)
	var telhado := MeshInstance3D.new()
	var tp := PrismMesh.new()
	tp.size = Vector3(2.2, 0.6, 1.3)
	telhado.mesh = tp
	telhado.position.y = 2.1
	telhado.material_override = _mat(Color("#3a5878"))
	poco.add_child(telhado)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 1.05
	cs.height = 2.0
	col.shape = cs
	col.position.y = 1.0
	poco.add_child(col)
	add_child(poco)


func _criar_poste(pos: Vector3) -> void:
	var poste := StaticBody3D.new()
	poste.name = "Poste"
	poste.position = pos
	var haste := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.06
	hm.bottom_radius = 0.09
	hm.height = 2.8
	hm.radial_segments = 8
	haste.mesh = hm
	haste.position.y = 1.4
	haste.material_override = _mat(Color("#2a2622"), 0.5)
	poste.add_child(haste)
	var lanterna := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.3, 0.38, 0.3)
	lanterna.mesh = lm
	lanterna.position.y = 2.95
	var ml := StandardMaterial3D.new()
	ml.albedo_color = Color("#ffd890")
	ml.emission_enabled = true
	ml.emission = Color("#ffb048")
	ml.emission_energy_multiplier = 3.0
	lanterna.material_override = ml
	lanterna.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	poste.add_child(lanterna)
	var luz := OmniLight3D.new()
	luz.light_color = Color("#ffb060")
	luz.light_energy = 2.2
	luz.omni_range = 4.5
	luz.omni_attenuation = 1.4
	luz.position.y = 2.7
	luz.shadow_enabled = false
	poste.add_child(luz)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.15
	cs.height = 3.0
	col.shape = cs
	col.position.y = 1.5
	poste.add_child(col)
	add_child(poste)
	_livres.append([Vector2(pos.x, pos.z), 0.4])


func _criar_banco(pos: Vector3, giro: float) -> void:
	var banco := StaticBody3D.new()
	banco.name = "Banco"
	banco.position = pos
	banco.rotation_degrees.y = giro
	var madeira := _mat(Color("#987848"))
	var assento := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(1.6, 0.08, 0.45)
	assento.mesh = am
	assento.position.y = 0.45
	assento.material_override = madeira
	banco.add_child(assento)
	var encosto := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(1.6, 0.4, 0.07)
	encosto.mesh = em
	encosto.position = Vector3(0, 0.75, -0.2)
	encosto.material_override = madeira
	banco.add_child(encosto)
	for x in [-0.65, 0.65]:
		var pe := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.08, 0.45, 0.4)
		pe.mesh = pm
		pe.position = Vector3(x, 0.22, 0)
		pe.material_override = _mat(Color("#3a3430"), 0.6)
		banco.add_child(pe)
	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.6, 0.9, 0.5)
	col.shape = cs
	col.position.y = 0.45
	banco.add_child(col)
	add_child(banco)


# ---------------------------------------------------------------- arvores

func _copa(tipo: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if tipo == "pinheiro":
		for i in 4:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 1.6 - i * 0.32
			cone.height = 1.7
			cone.radial_segments = 9
			cone.rings = 1
			st.append_from(cone, 0, Transform3D(Basis(), Vector3(0, 2.0 + i * 0.95, 0)))
	else:
		var bolas := [
			[Vector3(0, 3.4, 0), 1.7], [Vector3(0.9, 3.0, 0.3), 1.2], [Vector3(-0.8, 3.1, -0.4), 1.25],
			[Vector3(0.2, 4.3, -0.2), 1.15], [Vector3(-0.3, 2.9, 0.9), 1.0],
		]
		for b in bolas:
			var s := SphereMesh.new()
			s.radius = b[1]
			s.height = b[1] * 1.8
			s.radial_segments = 10
			s.rings = 6
			st.append_from(s, 0, Transform3D(Basis(), b[0]))
	st.generate_normals()
	return st.commit()


func _criar_arvores() -> void:
	var copa_redonda := _copa("redonda")
	var copa_pinheiro := _copa("pinheiro")
	var mat_verde := ShaderMaterial.new()
	mat_verde.shader = SHADER_FOLHAS
	var mat_pinho := ShaderMaterial.new()
	mat_pinho.shader = SHADER_FOLHAS
	mat_pinho.set_shader_parameter("cor_folha", Color("#34482c"))
	mat_pinho.set_shader_parameter("cor_sombra", Color("#1e2e1c"))
	mat_pinho.set_shader_parameter("cor_luz", Color("#485c3c"))
	mat_pinho.set_shader_parameter("altura_base", 1.6)
	mat_pinho.set_shader_parameter("forca", 0.045)
	var mat_outono := ShaderMaterial.new()
	mat_outono.shader = SHADER_FOLHAS
	mat_outono.set_shader_parameter("cor_folha", Color("#a85030"))
	mat_outono.set_shader_parameter("cor_sombra", Color("#703020"))
	mat_outono.set_shader_parameter("cor_luz", Color("#c06838"))
	mats_folhas = [mat_verde, mat_pinho, mat_outono]
	var lugares := [
		[Vector3(-9, 0, -4), "redonda"], [Vector3(-12, 0, 3), "pinheiro"], [Vector3(10, 0, 2), "redonda"],
		[Vector3(13, 0, -6), "pinheiro"], [Vector3(-3, 0, -15), "redonda"], [Vector3(4, 0, -17), "pinheiro"],
		[Vector3(-14, 0, -12), "pinheiro"], [Vector3(15, 0, -14), "outono"], [Vector3(-7, 0, 12), "redonda"],
		[Vector3(8, 0, 11), "pinheiro"], [Vector3(-18, 0, 8), "redonda"], [Vector3(19, 0, 6), "redonda"],
		[Vector3(1, 0, -24), "redonda"], [Vector3(-10, 0, -21), "outono"], [Vector3(12, 0, -22), "redonda"],
		[Vector3(-20, 0, -4), "pinheiro"], [Vector3(21, 0, -2), "pinheiro"], [Vector3(-16, 0, 16), "pinheiro"],
	]
	var tronco_m := _mat(Color("#5a4028"))
	for l in lugares:
		var pos: Vector3 = l[0]
		var tipo: String = l[1]
		var arv := StaticBody3D.new()
		arv.name = "Arvore"
		arv.position = pos
		var esc := _rng.randf_range(0.85, 1.25)
		arv.scale = Vector3.ONE * esc
		arv.rotation.y = _rng.randf() * TAU
		var tronco := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.2
		tm.bottom_radius = 0.32
		tm.height = 2.6
		tm.radial_segments = 7
		tm.rings = 1
		tronco.mesh = tm
		tronco.position.y = 1.3
		tronco.material_override = tronco_m
		arv.add_child(tronco)
		var copa := MeshInstance3D.new()
		copa.mesh = copa_pinheiro if tipo == "pinheiro" else copa_redonda
		copa.material_override = mat_pinho if tipo == "pinheiro" else (mat_outono if tipo == "outono" else mat_verde)
		arv.add_child(copa)
		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.35
		cs.height = 3.0
		col.shape = cs
		col.position.y = 1.5
		arv.add_child(col)
		add_child(arv)
		_livres.append([Vector2(pos.x, pos.z), 0.45 * esc])


func _criar_pedras() -> void:
	var cores := [Color("#685858"), Color("#786868"), Color("#585848")]
	for i in 14:
		var p := Vector3(_rng.randf_range(-25, 25), 0, _rng.randf_range(-25, 18))
		if Vector2(p.x, p.z).length() < RAIO_PRACA + 1.5:
			continue
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var r := _rng.randf_range(0.25, 0.7)
		sm.radius = r
		sm.height = r * 1.2
		sm.radial_segments = 7
		sm.rings = 4
		mi.mesh = sm
		mi.position = p + Vector3(0, r * 0.25, 0)
		mi.rotation = Vector3(_rng.randf(), _rng.randf() * TAU, _rng.randf())
		mi.material_override = _mat(cores[i % cores.size()])
		add_child(mi)


# ---------------------------------------------------------------- grama

func _malha_tufo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var laminas := 5
	var segs := 2
	for b in laminas:
		var ang := TAU * b / laminas + _rng.randf_range(-0.4, 0.4)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var lado := Vector3(-dir.z, 0, dir.x)
		var alt := _rng.randf_range(0.32, 0.55)
		var larg := _rng.randf_range(0.065, 0.095)
		var incl := _rng.randf_range(0.1, 0.22)
		var base := dir * 0.04
		var pontos: Array = []
		for s in segs + 1:
			var t := float(s) / segs
			var centro := base + dir * incl * t * t + Vector3(0, alt * t, 0)
			var w := larg * (1.0 - t * 0.85)
			pontos.append([centro - lado * w, centro + lado * w, t])
		for s in segs:
			var a: Array = pontos[s]
			var c: Array = pontos[s + 1]
			var n := dir.cross(lado).normalized()
			for v in [[a[0], 0.0, a[2]], [a[1], 1.0, a[2]], [c[0], 0.0, c[2]], [a[1], 1.0, a[2]], [c[1], 1.0, c[2]], [c[0], 0.0, c[2]]]:
				st.set_normal(n)
				st.set_uv(Vector2(v[1], v[2]))
				st.add_vertex(v[0])
	return st.commit()


func _livre(p: Vector2) -> bool:
	for z in _livres:
		if p.distance_to(z[0]) < z[1]:
			return false
	return true


func _criar_grama() -> void:
	mat_grama = ShaderMaterial.new()
	mat_grama.shader = SHADER_GRAMA
	var tufo := _malha_tufo()
	var raiz := Node3D.new()
	raiz.name = "Grama"
	add_child(raiz)
	var n_blocos := int(TAMANHO_MUNDO / BLOCO)
	var por_bloco := int(BLOCO * BLOCO * TUFOS_POR_M2)
	var total := 0
	for bx in n_blocos:
		for bz in n_blocos:
			var origem := Vector2(-TAMANHO_MUNDO * 0.5 + bx * BLOCO, -TAMANHO_MUNDO * 0.5 + bz * BLOCO)
			var transformacoes: Array = []
			for i in por_bloco:
				var p := origem + Vector2(_rng.randf() * BLOCO, _rng.randf() * BLOCO)
				if not _livre(p):
					continue
				var esc := _rng.randf_range(0.75, 1.3)
				var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(esc, esc * _rng.randf_range(0.85, 1.2), esc))
				transformacoes.append(Transform3D(b, Vector3(p.x, 0.0, p.y)))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = tufo
			mm.instance_count = transformacoes.size()
			for i in transformacoes.size():
				mm.set_instance_transform(i, transformacoes[i])
				var v := _rng.randf_range(0.86, 1.1)
				mm.set_instance_color(i, Color(v * _rng.randf_range(0.95, 1.05), v, v * _rng.randf_range(0.9, 1.05)))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = mat_grama
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 60.0
			raiz.add_child(mmi)
			total += transformacoes.size()
	print("[vila_teste] grama: %d tufos em %d blocos" % [total, n_blocos * n_blocos])


# ---------------------------------------------------------------- hud

func _criar_hud() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_rotulo_fps = Label.new()
	_rotulo_fps.position = Vector2(12, 8)
	_rotulo_fps.add_theme_font_size_override("font_size", 16)
	_rotulo_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_rotulo_fps.add_theme_constant_override("outline_size", 4)
	camada.add_child(_rotulo_fps)
	_rotulo_coord = Label.new()
	_rotulo_coord.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rotulo_coord.position = Vector2(-60, 8)
	_rotulo_coord.size = Vector2(120, 24)
	_rotulo_coord.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo_coord.add_theme_font_size_override("font_size", 18)
	_rotulo_coord.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_rotulo_coord.add_theme_constant_override("outline_size", 5)
	camada.add_child(_rotulo_coord)


func _mat(cor: Color, rug := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rug
	return m
