class_name VilaCasas
extends RefCounted
## Pecas da vila do Paradise 3D feitas em low-poly no codigo (sem custo de credito):
## casa de enxaimel com telhado azul, moinho com pas girando, carroca com sacos e cerca.
## Cada peca vira UMA malha com cor por vertice (mais uma para as janelas acesas),
## para gastar poucas chamadas de desenho no celular.
## Cores do Vale Selvagem: madeira #987848/#886838, telhado azul, pedra #685858/#786868.

const COR_REBOCO := Color("#d8ccb4")
const COR_VIGA := Color("#4a3424")
const COR_TELHADO := Color("#2e4660")
const COR_TELHADO_2 := Color("#38526e")
const COR_PEDRA := Color("#686058")
const COR_PEDRA_2 := Color("#786868")
const COR_MADEIRA := Color("#987848")
const COR_MADEIRA_2 := Color("#886838")
const COR_PORTA := Color("#5a3a20")
const COR_SACO := Color("#c8b088")
const COR_TRIGO := Color("#c88828")


# ------------------------------------------------------------ juntar pecas numa malha

class Juntador:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func por(malha: Mesh, t: Transform3D, cor: Color) -> void:
		var a := malha.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var base := v.size()
		var b := t.basis
		var bn := b.inverse().transposed()
		for k in vs.size():
			v.append(t * vs[k])
			n.append((bn * ns[k]).normalized())
			c.append(cor)
		if ids.is_empty():
			for k in vs.size():
				i.append(base + k)
		else:
			for k in ids:
				i.append(base + k)

	func caixa(tam: Vector3, pos: Vector3, cor: Color, giro := Basis()) -> void:
		var bm := BoxMesh.new()
		bm.size = tam
		por(bm, Transform3D(giro, pos), cor)

	func cilindro(r_cima: float, r_baixo: float, alt: float, pos: Vector3, cor: Color, lados := 10, giro := Basis()) -> void:
		var cm := CylinderMesh.new()
		cm.top_radius = r_cima
		cm.bottom_radius = r_baixo
		cm.height = alt
		cm.radial_segments = lados
		cm.rings = 1
		por(cm, Transform3D(giro, pos), cor)

	func esfera(r: float, esc: Vector3, pos: Vector3, cor: Color) -> void:
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		por(sm, Transform3D(Basis().scaled(esc), pos), cor)

	func prisma(tam: Vector3, pos: Vector3, cor: Color, giro := Basis()) -> void:
		var pm := PrismMesh.new()
		pm.size = tam
		por(pm, Transform3D(giro, pos), cor)

	func malha() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


static var _mat_cor: ShaderMaterial

## Material unico (compartilhado) de todas as pecas da vila; a cena atualiza "pos_heroi" nele.
static func material_cor() -> ShaderMaterial:
	if _mat_cor == null:
		_mat_cor = ShaderMaterial.new()
		_mat_cor.shader = preload("res://jogo3d/shaders/vila_cor.gdshader")
	return _mat_cor


static func material_janela() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#ffd890")
	m.emission_enabled = true
	m.emission = Color("#ffb048")
	m.emission_energy_multiplier = 1.3
	m.roughness = 0.5
	return m


static func _instancia(nome: String, j: Juntador, janelas: Juntador, pos: Vector3, giro_graus: float, col_tam: Vector3, col_pos: Vector3) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.name = nome
	corpo.position = pos
	corpo.rotation_degrees.y = giro_graus
	var mi := MeshInstance3D.new()
	mi.mesh = j.malha()
	mi.material_override = material_cor()
	corpo.add_child(mi)
	if janelas and not janelas.v.is_empty():
		var mj := MeshInstance3D.new()
		mj.mesh = janelas.malha()
		mj.material_override = material_janela()
		mj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		corpo.add_child(mj)
	if col_tam != Vector3.ZERO:
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_tam
		col.shape = bs
		col.position = col_pos
		corpo.add_child(col)
	return corpo


# ------------------------------------------------------------ casa de enxaimel

## Casa com a porta virada para +Z local. largura em X, fundo em Z. andares: 1 ou 2.
static func casa(nome: String, pos: Vector3, giro_graus: float, largura: float, fundo: float, andares: int, semente: int) -> StaticBody3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var j := Juntador.new()
	var jan := Juntador.new()
	var h_base := 0.45
	var h_andar := 2.4
	var h_paredes := h_andar * andares
	var topo := h_base + h_paredes
	# base de pedra
	j.caixa(Vector3(largura + 0.25, h_base, fundo + 0.25), Vector3(0, h_base * 0.5, 0), COR_PEDRA)
	# paredes de reboco (o andar de cima sai um pouco para fora, como nas casas de enxaimel)
	for a in andares:
		var sai := 0.18 * a
		j.caixa(Vector3(largura + sai * 2.0, h_andar, fundo + sai * 2.0), Vector3(0, h_base + h_andar * (a + 0.5), 0), COR_REBOCO.darkened(rng.randf_range(0.0, 0.06)))
	# vigas de madeira nas 4 faces
	var e := 0.07 # espessura
	for a in andares:
		var sai := 0.18 * a
		var w := largura + sai * 2.0
		var d := fundo + sai * 2.0
		var y0 := h_base + h_andar * a
		var yc := y0 + h_andar * 0.5
		for face in 4:
			var ao_longo := w if face < 2 else d
			var sinal := 1.0 if face % 2 == 0 else -1.0
			var giro := Basis() if face < 2 else Basis(Vector3.UP, PI * 0.5)
			var dist := (d if face < 2 else w) * 0.5 + e * 0.3
			var centro := Vector3(0, 0, dist * sinal) if face < 2 else Vector3(dist * sinal, 0, 0)
			# vigas horizontais (pe, meio e topo do andar)
			for yy in [y0 + 0.06, y0 + h_andar * 0.55, y0 + h_andar - 0.06]:
				j.caixa(Vector3(ao_longo + 0.02, 0.12, e), centro + Vector3(0, yy, 0), COR_VIGA, giro)
			# postes verticais
			var n_postes := maxi(2, int(ao_longo / 1.3) + 1)
			for k in n_postes:
				var x := -ao_longo * 0.5 + 0.06 + k * (ao_longo - 0.12) / (n_postes - 1)
				var p := giro * Vector3(x, 0, 0)
				j.caixa(Vector3(0.12, h_andar, e), centro + p + Vector3(0, yc, 0), COR_VIGA, giro)
			# diagonais (em X) nas faces do lado
			if face >= 2:
				var comp := sqrt(pow(ao_longo * 0.45, 2) + pow(h_andar * 0.5, 2))
				var ang := atan2(h_andar * 0.5, ao_longo * 0.45)
				for lado in [-1.0, 1.0]:
					var b := giro * Basis(Vector3.FORWARD, ang * lado)
					j.caixa(Vector3(comp, 0.1, e), centro + giro * Vector3(-ao_longo * 0.25 * lado, 0, 0) + Vector3(0, y0 + h_andar * 0.27, 0), COR_VIGA, b)
	# telhado de duas aguas (cumeeira ao longo da largura) com beiral
	var h_telhado := 1.5 + fundo * 0.12
	var sai_cima := 0.18 * (andares - 1)
	var cor_t := COR_TELHADO if rng.randf() < 0.6 else COR_TELHADO_2
	var fw := fundo + sai_cima * 2.0 + 0.9
	var lw := largura + sai_cima * 2.0 + 0.7
	j.prisma(Vector3(fw, h_telhado, lw), Vector3(0, topo + h_telhado * 0.5 - 0.02, 0), cor_t, Basis(Vector3.UP, PI * 0.5))
	# fileiras de telha (faixas mais escuras nas duas aguas) e cumeeira de madeira
	var ang_t := atan2(h_telhado, fw * 0.5)
	var rampa := sqrt(pow(fw * 0.5, 2) + h_telhado * h_telhado)
	for lado in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, -ang_t * lado)
		for k in 5:
			var f := (k + 0.5) / 5.0
			var pz: float = lado * fw * 0.5 * (1.0 - f)
			var py: float = topo + h_telhado * f
			j.caixa(Vector3(lw + 0.02, 0.05, rampa / 5.0 * 0.35), Vector3(0, py + 0.02, pz) + b * Vector3(0, 0.02, 0), cor_t.darkened(0.22), b)
	j.caixa(Vector3(lw + 0.1, 0.16, 0.2), Vector3(0, topo + h_telhado + 0.02, 0), COR_VIGA)
	# oitao (triangulo de reboco embaixo do telhado, nas pontas)
	for lado in [-1.0, 1.0]:
		j.prisma(Vector3(fundo + sai_cima * 2.0 - 0.1, h_telhado - 0.15, 0.08), Vector3(lado * (largura * 0.5 + sai_cima - 0.02), topo + (h_telhado - 0.15) * 0.5, 0), COR_REBOCO, Basis(Vector3.UP, PI * 0.5))
	# chamine
	var cx := largura * rng.randf_range(0.15, 0.3) * (1.0 if rng.randf() < 0.5 else -1.0)
	j.caixa(Vector3(0.5, h_telhado + 0.9, 0.5), Vector3(cx, topo + (h_telhado + 0.9) * 0.5, -fundo * 0.15), COR_PEDRA_2)
	# porta com batente e degrau
	var zf := fundo * 0.5 + 0.05
	j.caixa(Vector3(1.0, 1.9, 0.08), Vector3(0, h_base + 0.95, zf), COR_PORTA)
	j.caixa(Vector3(1.2, 0.12, 0.12), Vector3(0, h_base + 1.95, zf + 0.02), COR_VIGA)
	j.caixa(Vector3(1.3, 0.18, 0.6), Vector3(0, 0.09, zf + 0.3), COR_PEDRA_2)
	# janelas acesas (frente e fundos; e no andar de cima) com venezianas azuis
	for a in andares:
		var sai := 0.18 * a
		var y := h_base + h_andar * a + 1.35
		var xs := [-largura * 0.3, largura * 0.3] if a == 0 else [-largura * 0.32, 0.0, largura * 0.32]
		for lado_z in [1.0, -1.0]:
			for x in xs:
				if a == 0 and lado_z > 0 and absf(x) < 0.8:
					continue
				var z: float = (fundo * 0.5 + sai + 0.06) * lado_z
				jan.caixa(Vector3(0.6, 0.7, 0.05), Vector3(x, y, z), Color.WHITE)
				j.caixa(Vector3(0.74, 0.1, 0.08), Vector3(x, y - 0.42, z + 0.02 * lado_z), COR_VIGA)
				for s in [-1.0, 1.0]:
					j.caixa(Vector3(0.28, 0.72, 0.05), Vector3(x + s * 0.47, y, z + 0.01 * lado_z), COR_TELHADO_2)
	return _instancia(nome, j, jan, pos, giro_graus, Vector3(largura + 0.3, topo, fundo + 0.3), Vector3(0, topo * 0.5, 0))


# ------------------------------------------------------------ moinho

## Devolve o moinho; as pas ficam no filho "Pas" (gire no _process).
static func moinho(pos: Vector3, giro_graus: float) -> StaticBody3D:
	var j := Juntador.new()
	j.cilindro(1.9, 2.3, 0.6, Vector3(0, 0.3, 0), COR_PEDRA, 12)
	j.cilindro(1.35, 1.9, 6.0, Vector3(0, 3.6, 0), COR_REBOCO, 12)
	for y in [1.2, 3.6, 6.0]:
		j.cilindro(1.9 - (y - 0.6) / 6.0 * 0.55 + 0.03, 1.9 - (y - 0.6) / 6.0 * 0.55 + 0.05, 0.14, Vector3(0, y, 0), COR_VIGA, 12)
	j.cilindro(0.0, 1.65, 2.2, Vector3(0, 7.7, 0), COR_TELHADO, 12)
	j.caixa(Vector3(1.0, 1.9, 0.1), Vector3(0, 1.55, 2.08), COR_PORTA, Basis(Vector3.RIGHT, -0.08))
	var jan := Juntador.new()
	jan.caixa(Vector3(0.5, 0.6, 0.06), Vector3(0, 4.3, 1.62), Color.WHITE, Basis(Vector3.RIGHT, -0.08))
	var m := _instancia("Moinho", j, jan, pos, giro_graus, Vector3(3.2, 7.0, 3.2), Vector3(0, 3.5, 0))
	# pas (cruz de 4 com lona), presas na frente do telhado
	var p := Juntador.new()
	p.cilindro(0.18, 0.18, 0.6, Vector3(0, 0, 0.1), COR_VIGA, 8, Basis(Vector3.RIGHT, PI * 0.5))
	for k in 4:
		var b := Basis(Vector3.BACK, k * PI * 0.5)
		p.caixa(Vector3(0.14, 4.6, 0.1), b * Vector3(0, 2.35, 0), COR_MADEIRA_2, b)
		p.caixa(Vector3(0.9, 3.6, 0.04), b * Vector3(0.5, 2.7, -0.03), COR_REBOCO.darkened(0.08), b)
	var pas := MeshInstance3D.new()
	pas.name = "Pas"
	pas.mesh = p.malha()
	pas.material_override = material_cor()
	pas.position = Vector3(0, 6.9, 1.75)
	m.add_child(pas)
	return m


# ------------------------------------------------------------ carroca com sacos

static func carroca(pos: Vector3, giro_graus: float) -> StaticBody3D:
	var j := Juntador.new()
	j.caixa(Vector3(1.5, 0.12, 2.4), Vector3(0, 0.85, 0), COR_MADEIRA)
	for lado in [-1.0, 1.0]:
		j.caixa(Vector3(0.08, 0.4, 2.4), Vector3(lado * 0.72, 1.1, 0), COR_MADEIRA_2)
		j.cilindro(0.5, 0.5, 0.12, Vector3(lado * 0.85, 0.5, 0.5), COR_VIGA, 12, Basis(Vector3.BACK, PI * 0.5))
		j.cilindro(0.12, 0.12, 0.16, Vector3(lado * 0.86, 0.5, 0.5), COR_MADEIRA_2, 8, Basis(Vector3.BACK, PI * 0.5))
		j.caixa(Vector3(0.08, 0.08, 2.0), Vector3(lado * 0.45, 0.7, -2.0), COR_MADEIRA_2, Basis(Vector3.RIGHT, 0.18))
	j.caixa(Vector3(1.5, 0.4, 0.08), Vector3(0, 1.1, 1.18), COR_MADEIRA_2)
	j.caixa(Vector3(0.1, 0.4, 0.08), Vector3(0, 0.55, -0.6), COR_VIGA)
	var sacos := [Vector3(-0.35, 1.2, 0.6), Vector3(0.35, 1.2, 0.5), Vector3(0.0, 1.2, -0.2), Vector3(-0.35, 1.15, -0.8), Vector3(0.3, 1.55, 0.1), Vector3(0.38, 1.18, -0.75)]
	for s in sacos:
		j.esfera(0.32, Vector3(1.0, 0.85, 1.25), s, COR_SACO.darkened(randf_range(0.0, 0.12)))
	# um saco no chao e um caixote
	j.esfera(0.3, Vector3(1.0, 0.9, 1.2), Vector3(1.3, 0.27, 0.9), COR_SACO)
	j.caixa(Vector3(0.6, 0.6, 0.6), Vector3(1.4, 0.3, -0.3), COR_MADEIRA_2)
	return _instancia("Carroca", j, null, pos, giro_graus, Vector3(1.7, 1.6, 2.6), Vector3(0, 0.8, 0))


# ------------------------------------------------------------ cerca

## Cerca de madeira ao longo de uma lista de pontos (uma malha so). Sem colisao (e baixa).
static func cerca(pontos: PackedVector3Array) -> MeshInstance3D:
	var j := Juntador.new()
	for k in pontos.size() - 1:
		var a := pontos[k]
		var b := pontos[k + 1]
		var d := b - a
		var comp := d.length()
		var giro := Basis(Vector3.UP, atan2(d.x, d.z))
		var n := maxi(1, int(comp / 1.6))
		for p in n + 1:
			var t := float(p) / n
			j.caixa(Vector3(0.12, 0.95, 0.12), a + d * t + Vector3(0, 0.47, 0), COR_MADEIRA_2, giro)
		for y in [0.4, 0.78]:
			j.caixa(Vector3(0.06, 0.1, comp), (a + b) * 0.5 + Vector3(0, y, 0), COR_MADEIRA, giro)
	var mi := MeshInstance3D.new()
	mi.name = "Cerca"
	mi.mesh = j.malha()
	mi.material_override = material_cor()
	return mi


## Trigal baixo em canteiro (caixa dourada com ondulacao) para dar a mancha de cor do Vale.
static func canteiro_trigo(pos: Vector3, tam: Vector2) -> MeshInstance3D:
	var j := Juntador.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 100 + pos.z)
	var nx := int(tam.x / 0.35)
	var nz := int(tam.y / 0.35)
	for x in nx:
		for z in nz:
			var h := rng.randf_range(0.55, 0.85)
			var px := -tam.x * 0.5 + (x + rng.randf()) * 0.35
			var pz := -tam.y * 0.5 + (z + rng.randf()) * 0.35
			j.caixa(Vector3(0.04, h, 0.04), Vector3(px, h * 0.5, pz), COR_TRIGO.darkened(0.35))
			j.esfera(0.07, Vector3(0.8, 2.2, 0.8), Vector3(px, h + 0.05, pz), COR_TRIGO.darkened(rng.randf_range(0.0, 0.15)))
	var mi := MeshInstance3D.new()
	mi.name = "Trigal"
	mi.mesh = j.malha()
	mi.material_override = material_cor()
	mi.position = pos
	return mi
