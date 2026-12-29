extends Node
# Fotografa o heroi 3D (com esqueleto) como sprites 2D no formato do Paradise:
# quadros 192x192, fundo transparente, pes em y~184, corpo ~170 px, 8 direcoes.
# Saida: SAIDA/<anim>_<direcao>_<n>.png  (SAIDA padrao /tmp/sprites_esqueleto)

const TAM := 192
const PES_Y := 184.0
const ALTURA_PX := 168.0
const QUADROS := 8
const DIRECOES := {
	"front": 0.0, "front_right": PI * 0.25, "right": PI * 0.5, "back_right": PI * 0.75,
	"back": PI, "back_left": -PI * 0.75, "left": -PI * 0.5, "front_left": -PI * 0.25,
}
# nome, animacao do modelo, arma na mao?, troca de suporte (fracao) ou -1
const ANIMS := [
	["idle_arma", "Idle", true, -1.0],
	["idle", "Idle", false, -1.0],
	["walk_arma", "Walking_A", true, -1.0],
	["walk", "Walking_A", false, -1.0],
	["run_arma", "Running_A", true, -1.0],
	["run", "Running_A", false, -1.0],
	["golpe1", "1H_Melee_Attack_Slice_Diagonal", true, -1.0],
	["golpe2", "1H_Melee_Attack_Chop", true, -1.0],
	["sacar", "Interact", false, 0.35],
	["guardar", "Interact", true, 0.35],
]

var vp: SubViewport
var cam: Camera3D
var h: Heroi3D
var saida := "/tmp/sprites_esqueleto"

func _ready() -> void:
	if OS.get_environment("SAIDA") != "":
		saida = OS.get_environment("SAIDA")
	DirAccess.make_dir_recursive_absolute(saida)
	vp = SubViewport.new()
	vp.size = Vector2i(TAM, TAM)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var raiz := Node3D.new()
	vp.add_child(raiz)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-48, -38, 0)   # luz de cima/esquerda, como a arte do jogo
	luz.light_energy = 1.25
	luz.light_color = Color(1.0, 0.96, 0.9)
	raiz.add_child(luz)
	var amb := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.75)
	env.ambient_light_energy = 0.75
	amb.environment = env
	raiz.add_child(amb)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-28, 0, 0)     # angulo de cima do Paradise (3/4)
	cam.position = Vector3(0, 4.0, 7.5)
	cam.size = 7.0
	raiz.add_child(cam)
	h = Heroi3D.new()
	raiz.add_child(h)
	h.montar("res://prototipo_3d/modelos/Knight.glb", "1H_Sword",
		["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield", "2H_Sword", "Round_Shield"])
	h.costas_xf = Transform3D(Basis.from_euler(Vector3(0, 0, deg_to_rad(155))), Vector3(0.05, 0.3, -0.4))
	h.set_process(false)
	_contorno()
	await _calibrar()
	var total := 0
	for a in ANIMS:
		total += await _gravar(a)
	print("SPRITES prontos: ", total, " quadros em ", saida)
	get_tree().quit()

# contorno escuro fino (cara de arte pintada, igual aos sprites do jogo)
func _contorno() -> void:
	var linha := StandardMaterial3D.new()
	linha.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	linha.albedo_color = Color(0.12, 0.08, 0.06)
	linha.cull_mode = BaseMaterial3D.CULL_FRONT
	linha.grow = true
	linha.grow_amount = 0.018
	for m in h.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat == null:
				continue
			var copia := mat.duplicate() as Material
			copia.next_pass = linha
			mi.set_surface_override_material(s, copia)

func _quadro() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()

# ajusta zoom e altura da camera ate o heroi parado ter ~168 px com os pes em y=184
func _calibrar() -> void:
	for i in 4:
		h.rotation.y = 0.0
		h.anim.play("Idle")
		h.anim.seek(0.0, true)
		var img := await _quadro()
		var r := img.get_used_rect()
		print("calib ", i, " rect=", r, " size=", cam.size, " off=", cam.v_offset, " fmt=", img.get_format())
		if r.size.y <= 0:
			continue
		cam.size *= float(r.size.y) / ALTURA_PX
		img = await _quadro()
		r = img.get_used_rect()
		var px_m := TAM / cam.size
		cam.v_offset += (float(r.end.y) - PES_Y) / px_m * -1.0
	print("calibrado: size=%.3f v_offset=%.3f" % [cam.size, cam.v_offset])

func _gravar(a: Array) -> int:
	var nome: String = a[0]
	var clip: String = a[1]
	var na_mao: bool = a[2]
	var troca: float = a[3]
	var anim := h.anim.get_animation(clip)
	var laco := anim.loop_mode != Animation.LOOP_NONE
	var n := 0
	for dir in DIRECOES:
		h.rotation.y = DIRECOES[dir]
		_por_arma(na_mao)
		h.anim.play(clip)
		for i in QUADROS:
			var f := float(i) / QUADROS if laco else float(i) / (QUADROS - 1) * 0.97
			if troca >= 0.0 and f >= troca:
				_por_arma(not na_mao)
			h.anim.seek(anim.length * f, true)
			var img := await _quadro()
			img.save_png("%s/%s_%s_%d.png" % [saida, nome, dir, i + 1])
			n += 1
	return n

func _por_arma(na_mao: bool) -> void:
	if h.arma == null:
		return
	if na_mao and h.arma_guardada:
		h._troca_para_costas = false
		h._trocar_suporte()
	elif not na_mao and not h.arma_guardada:
		h._troca_para_costas = true
		h._trocar_suporte()
