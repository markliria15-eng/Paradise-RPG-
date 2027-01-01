extends Node3D
## Eldoria 3D montada a partir dos MESMOS dados do 2D (nada copiado a mao, nada alterado):
##   data/maps.json (size, spawn, portals) + data/eldoria_kit.json (solids, props, npcs, minimapa).
## Conversao unica em Mapa2DDados (36 px = 1 m; x -> x, y do 2D -> z do 3D; origem no canto superior esquerdo).
## O chao (grama / rua de pedra / terra / agua) vem da classificacao por cor do minimapa do 2D.
## Cada tipo de prop tem UMA malha feita no codigo (tabela CONSTRUTORES), reaproveitada em todas as
## posicoes do kit. Colisao: um StaticBody3D com caixas dos solids, das casas, dos muros e dos props.

const MAPA := "city_eldoria"
const SHADER_CHAO := preload("res://jogo3d/shaders/eldoria_chao.gdshader")
const SHADER_AGUA := preload("res://jogo3d/shaders/agua_rio.gdshader")
const SHADER_GRAMA := preload("res://jogo3d/shaders/grama_vento.gdshader")
const SHADER_FOLHAS := preload("res://jogo3d/shaders/folhas_vento.gdshader")

## nome do tipo (Mapa2DDados.tipo_prop) -> funcao que constroi a malha do tipo
const CONSTRUTORES := {
	"wall_h": "_m_muro_h",
	"wall_h_banner": "_m_muro_h_bandeira",
	"wall_v": "_m_muro_v",
	"wall_v_alt": "_m_muro_v_contraforte",
	"corner_ul": "_m_canto",
	"corner_ur": "_m_canto",
	"corner_ll": "_m_canto",
	"corner_lr": "_m_canto",
	"tower": "_m_torre",
	"gate": "_m_portao",
	"bridge_v": "_m_ponte",
	"torch": "_m_tocha",
	"tree_white": "_m_arvore",
	"tree_pink": "_m_arvore",
	"tree_yellow": "_m_arvore",
	"tree_blue": "_m_arvore",
	"bush": "_m_arbusto",
	"bush_flower": "_m_arbusto",
	"bed_mixed": "_m_canteiro",
	"bed_pink": "_m_canteiro",
	"master_house": "_m_casa",
	"blacksmith_house": "_m_casa",
	"healer_house": "_m_casa",
	"merchant_house": "_m_casa",
	"villager_house_a": "_m_casa",
	"villager_house_b": "_m_casa",
	"fountain": "_m_fonte",
	"statue": "_m_estatua",
	"well": "_m_poco",
	"cart": "_m_carroca",
	"bench": "_m_banco",
	"pot": "_m_vaso",
	"barrel": "_m_barril",
	"crate": "_m_caixote",
	"stall": "_m_barraca",
	"sign": "_m_placa",
}

## Casas: [andares, cor do telhado]. O corpo e a casa de enxaimel de VilaCasas (so chamada).
const CASAS := {
	"master_house": [2, Color("#2e4660")],      # telhado azul, como no 2D
	"blacksmith_house": [1, Color("#3e3a36")],  # ardosia escura
	"healer_house": [1, Color("#3c4e34")],      # verde musgo
	"merchant_house": [2, Color("#74402c")],    # telha de barro
	"villager_house_a": [1, Color("#6a3a28")],
	"villager_house_b": [1, Color("#5a3626")],
}
## Copas (tom natural, nada de neon): [folha, sombra, luz]
const COPAS := {
	"tree_white": [Color("#b4b29a"), Color("#5e6450"), Color("#d2ceb6")],  # florada creme
	"tree_pink": [Color("#a06a72"), Color("#573a42"), Color("#bc8a8e")],   # cerejeira
	"tree_yellow": [Color("#a2873a"), Color("#56481e"), Color("#bea24e")], # ipe / outono
	"tree_blue": [Color("#5c6488"), Color("#2e3450"), Color("#7a80a2")],   # jacaranda
}

const PEDRA := Color("#6e675e")
const PEDRA_2 := Color("#7c746a")
const PEDRA_CLARA := Color("#8a8276")
const PEDRA_ESCURA := Color("#4e4943")
const MADEIRA := Color("#6a4a2c")
const MADEIRA_CLARA := Color("#8a6a44")
const FERRO := Color("#2e2c2a")
const FOLHA := Color("#3a4a22")
const FOLHA_2 := Color("#2e3c1c")

const ESPESSURA_MURO_H := 4.4   ## m (o solid do 2D tem 6,1 m: o muro fica no pe do sprite)
const ESPESSURA_MURO_V := 3.6   ## m (solid 4,6 m)
const ALTURA_MURO := 3.8
const COMP_BASE_MURO := 10.0    ## malha do muro tem 10 m e e esticada ate o espacamento do kit
const GRAMA_POR_M2 := 2.6
const BLOCO_GRAMA := 10.0

var heroi: CharacterBody3D
var mascara: Dictionary = {}
var _bloqueado := PackedByteArray()   ## grade de 1 m: 1 onde ha construcao (sem grama)
var _tam := Vector2(200, 160)
var _corpo: StaticBody3D
var _malhas: Dictionary = {}          ## tipo -> Dictionary do construtor (uma vez por tipo)
var _contagem: Dictionary = {}        ## tipo -> quantos viraram 3D
var _luzes: Array = []
var _mat_grama: ShaderMaterial
var _mat_portao: ShaderMaterial
var _mats_folhas: Array = []
var _rotulo_fps: Label
var _rotulo_info: Label
var _veu: ColorRect                   ## brilho suave de tela ao entrar num portal
var _tween_portal: Tween
var _tween_pulso: Tween
var _t_fps := 0.0
var _tempo := 0.0
var _amostras_fps: Array = []
var _rng := RandomNumberGenerator.new()
var _n_solids := 0
var _n_caixas := 0
var _n_tufos := 0
var _portal_destino := ""
var _cls := PackedByteArray()  ## copia local da mascara (leitura rapida)
var _cw := 1
var _ch := 1
var _ct := 1.0


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	_rng.seed = 20270101
	_tam = Mapa2DDados.tamanho_m(MAPA)
	heroi = get_node_or_null("Heroi") as CharacterBody3D
	var sol := get_node_or_null("Sol") as DirectionalLight3D
	if sol:
		sol.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	_bloqueado.resize(int(_tam.x) * int(_tam.y))
	_corpo = StaticBody3D.new()
	_corpo.name = "Colisao"
	add_child(_corpo)
	_criar_limites_e_solids()
	var props: Array = Mapa2DDados.kit(MAPA).get("props", [])
	_criar_props(props)
	var t1 := Time.get_ticks_msec()
	mascara = Mapa2DDados.classificar_minimapa(MAPA, _retangulos_para_tapar(props))
	var t2 := Time.get_ticks_msec()
	if not mascara.is_empty():
		_cls = mascara["classes"]
		_cw = mascara["largura"]
		_ch = mascara["altura"]
		_ct = mascara["m_por_texel"]
	_criar_chao()
	_criar_agua()
	_criar_portais()
	_criar_npcs()
	_criar_grama()
	_criar_hud()
	if heroi:
		heroi.global_position = Mapa2DDados.spawn_m(MAPA)
		_definir_rota()
	print("[eldoria_3d] props 3D por tipo: ", _contagem)
	print("[eldoria_3d] %d props, %d solids, %d caixas de colisao, %d tufos de grama, %d luzes de tocha" % [_soma(_contagem), _n_solids, _n_caixas, _n_tufos, _luzes.size()])
	print("[eldoria_3d] montada em %d ms (mascara do minimapa %d ms)" % [Time.get_ticks_msec() - t0, t2 - t1])


## Rota da gravacao: do spawn pela rua central para o sul, portao, ponte e portal da Floresta (mesmo caminho do 2D).
func _definir_rota() -> void:
	if not ("rota_demo" in heroi):
		return
	var sp := Mapa2DDados.spawn_m(MAPA)
	var floresta := sp
	for p in Mapa2DDados.portais_m(MAPA):
		if p["target"] == "forest_boars":
			floresta = p["pos"]
	var x := sp.x  # a rua central e o portao ficam no x do spawn (3600 px)
	heroi.rota_demo = PackedVector3Array([
		Vector3(x, 0, sp.z + 3.0),
		Vector3(x, 0, sp.z + 6.0),
		Vector3(x, 0, 128.0),          # rua central ate perto do muro sul
		Vector3(x, 0, 141.0),          # portao
		Vector3(x, 0, 151.5),          # fim da ponte
		Vector3(floresta.x, 0, floresta.z),
	])


func _process(delta: float) -> void:
	_tempo += delta
	if heroi:
		var p := heroi.global_position
		VilaCasas.material_cor().set_shader_parameter("pos_heroi", p)
		if _mat_grama:
			_mat_grama.set_shader_parameter("pos_heroi", p)
		if _mat_portao:
			_mat_portao.set_shader_parameter("pos_heroi", p)
		for m in _mats_folhas:
			m.set_shader_parameter("pos_heroi", p)
		if _rotulo_info:
			var px := Mapa2DDados.m_para_px(p)
			_rotulo_info.text = "Eldoria 3D · 2D (%d, %d) px%s" % [roundi(px.x), roundi(px.y), ("  ·  Portal: " + _portal_destino) if _portal_destino != "" else ""]
	# chama das tochas tremendo (so energia, sem sombra)
	for i in _luzes.size():
		var l: OmniLight3D = _luzes[i]
		l.light_energy = 1.5 + 0.25 * sin(_tempo * 9.0 + i * 1.7) + 0.15 * sin(_tempo * 23.0 + i)
	_t_fps += delta
	if _t_fps >= 1.0:
		_t_fps = 0.0
		var fps := Engine.get_frames_per_second()
		var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tri := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if _rotulo_fps:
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


# ---------------------------------------------------------------- colisao

func _caixa_colisao(tam: Vector3, centro: Vector3, giro := 0.0) -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	col.shape = bs
	col.position = centro
	col.rotation.y = giro
	_corpo.add_child(col)
	_n_caixas += 1


func _bloquear(r: Rect2) -> void:
	var w := int(_tam.x)
	var h := int(_tam.y)
	for z in range(clampi(int(r.position.y), 0, h - 1), clampi(int(ceil(r.end.y)), 0, h)):
		for x in range(clampi(int(r.position.x), 0, w - 1), clampi(int(ceil(r.end.x)), 0, w)):
			_bloqueado[z * w + x] = 1


func _criar_limites_e_solids() -> void:
	# chao plano e as bordas do mapa (o 2D limita o heroi ao tamanho do mapa)
	_caixa_colisao(Vector3(_tam.x + 80, 1, _tam.y + 80), Vector3(_tam.x * 0.5, -0.5, _tam.y * 0.5))
	for b in [[Vector3(_tam.x, 4, 1), Vector3(_tam.x * 0.5, 2, -0.5)], [Vector3(_tam.x, 4, 1), Vector3(_tam.x * 0.5, 2, _tam.y + 0.5)],
			[Vector3(1, 4, _tam.y), Vector3(-0.5, 2, _tam.y * 0.5)], [Vector3(1, 4, _tam.y), Vector3(_tam.x + 0.5, 2, _tam.y * 0.5)]]:
		_caixa_colisao(b[0], b[1])
	# solids do kit (muros e agua do 2D)
	for r in Mapa2DDados.solids_m(MAPA):
		var rr: Rect2 = r
		_caixa_colisao(Vector3(rr.size.x, 4.0, rr.size.y), Vector3(rr.get_center().x, 2.0, rr.get_center().y))
		_n_solids += 1


# ---------------------------------------------------------------- props

func _criar_props(props: Array) -> void:
	var raiz := Node3D.new()
	raiz.name = "Props"
	add_child(raiz)
	for prop in props:
		if typeof(prop) != TYPE_DICTIONARY:
			continue
		var tipo := Mapa2DDados.tipo_prop(str(prop.get("name", "")))
		if not CONSTRUTORES.has(tipo):
			push_warning("[eldoria_3d] prop sem construtor 3D: %s" % tipo)
			continue
		if not _malhas.has(tipo):
			_malhas[tipo] = call(CONSTRUTORES[tipo], tipo, prop)
		var dados: Dictionary = _malhas[tipo]
		var t := _transformacao(tipo, prop, props)
		var no := Node3D.new()
		no.name = str(prop.get("name", tipo))
		no.transform = t
		raiz.add_child(no)
		for peca in dados.get("pecas", []):
			var mi := MeshInstance3D.new()
			mi.mesh = peca[0]
			mi.material_override = peca[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if peca[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			no.add_child(mi)
		if dados.has("luz"):
			var luz := OmniLight3D.new()
			luz.light_color = Color("#ffaa58")
			luz.light_energy = 1.5
			luz.omni_range = 7.0
			luz.omni_attenuation = 1.3
			luz.shadow_enabled = false
			luz.position = dados["luz"]
			no.add_child(luz)
			_luzes.append(luz)
		# colisao: caixas do construtor (no espaco do prop) ou as colisoes do 2D
		var caixas: Array = dados.get("colisao", [])
		if not caixas.is_empty():
			for c in caixas:
				var centro: Vector3 = t * c[1]
				var tam: Vector3 = c[0] * t.basis.get_scale()
				var giro := t.basis.get_euler().y
				if absf(absf(giro) - PI * 0.5) < 0.1:
					tam = Vector3(c[0].z * t.basis.get_scale().z, c[0].y, c[0].x * t.basis.get_scale().x)
					giro = 0.0
				_caixa_colisao(tam, centro, giro)
				_bloquear(Rect2(centro.x - tam.x * 0.5, centro.z - tam.z * 0.5, tam.x, tam.z))
		else:
			for c in prop.get("collisions", []):
				var p := Mapa2DDados.vec2(prop.get("pos", []))
				var r := Mapa2DDados.rect_px_para_m([p.x + float(c[0]), p.y + float(c[1]), float(c[2]), float(c[3])])
				_caixa_colisao(Vector3(r.size.x, 2.5, r.size.y), Vector3(r.get_center().x, 1.25, r.get_center().y))
				_bloquear(r.grow(0.3))
		_contagem[tipo] = int(_contagem.get(tipo, 0)) + 1


## Onde cada tipo fica no 3D, a partir de pos/offset/scale/collisions/corpo/base do kit.
func _transformacao(tipo: String, prop: Dictionary, props: Array) -> Transform3D:
	var pos := Mapa2DDados.vec2(prop.get("pos", []))
	var spr := Mapa2DDados.rect_sprite_px(prop)
	if tipo.begins_with("wall_h"):
		# comprimento = espacamento ate o muro vizinho da mesma fileira (os sprites se sobrepoem no 2D)
		var l := _espacamento(prop, props, true, spr.size.x)
		var b := Basis.from_scale(Vector3(l / Mapa2DDados.PX_POR_METRO / COMP_BASE_MURO, 1, 1))
		return Transform3D(b, Mapa2DDados.px_para_m(pos) - Vector3(0, 0, ESPESSURA_MURO_H * 0.5))
	if tipo.begins_with("wall_v"):
		# o muro vertical ocupa a altura do sprite (vizinhos alternam wall_v / wall_v_alt, com medidas diferentes)
		var b := Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(spr.size.y / Mapa2DDados.PX_POR_METRO / COMP_BASE_MURO, 1, 1))
		return Transform3D(b, Mapa2DDados.px_para_m(Vector2(pos.x, spr.get_center().y)))
	if tipo.begins_with("corner") or tipo == "tower":
		var r := spr.size.x * 0.5
		return Transform3D(Basis(), Mapa2DDados.px_para_m(Vector2(pos.x, pos.y - r)))
	if tipo == "gate":
		return Transform3D(Basis(), Mapa2DDados.px_para_m(pos) - Vector3(0, 0, (ESPESSURA_MURO_H + 1.0) * 0.5))
	if tipo == "bridge_v":
		return Transform3D(Basis(), Mapa2DDados.px_para_m(spr.get_center()))
	if tipo.contains("house"):
		var corpo_arr: Array = prop.get("corpo", [0, 0, 0, 0])
		var cx := pos.x + float(corpo_arr[0]) + float(corpo_arr[2]) * 0.5
		var sul := pos.y + float(prop.get("base", 0.0))
		var fundo := _medidas_casa(prop).y * Mapa2DDados.PX_POR_METRO
		return Transform3D(Basis(), Mapa2DDados.px_para_m(Vector2(cx, sul - fundo * 0.5)))
	if tipo == "fountain":
		return Transform3D(Basis(), Mapa2DDados.px_para_m(Vector2(pos.x, pos.y - _raio_fonte(prop) * Mapa2DDados.PX_POR_METRO)))
	# props pequenos: centro das colisoes do 2D (faixa no pe do sprite); sem colisao, o pe
	var rc := Mapa2DDados.rect_colisoes_px(prop)
	var centro := rc.get_center() if rc.size != Vector2.ZERO else pos
	var giro := 0.0
	if tipo.begins_with("tree") or tipo.begins_with("bush"):
		giro = _rng.randf() * TAU
	return Transform3D(Basis(Vector3.UP, giro), Mapa2DDados.px_para_m(centro))


func _espacamento(prop: Dictionary, props: Array, horizontal: bool, padrao: float) -> float:
	var pos := Mapa2DDados.vec2(prop.get("pos", []))
	var prefixo := "wall_h" if horizontal else "wall_v"
	var melhor := padrao
	for o in props:
		if typeof(o) != TYPE_DICTIONARY or is_same(o, prop) or not str(o.get("name", "")).begins_with(prefixo):
			continue
		var q := Mapa2DDados.vec2(o.get("pos", []))
		if horizontal and absf(q.y - pos.y) < 1.0:
			melhor = minf(melhor, absf(q.x - pos.x))
		elif not horizontal and absf(q.x - pos.x) < 1.0:
			melhor = minf(melhor, absf(q.y - pos.y))
	return melhor


## Largura e fundo (m) da casa: largura do "corpo" do sprite; fundo = metade da altura do corpo
## (a outra metade, no 2D, e o telhado visto de cima).
func _medidas_casa(prop: Dictionary) -> Vector2:
	var c: Array = prop.get("corpo", [0, 0, 400, 400])
	return Vector2(float(c[2]) * 0.92, float(c[3]) * 0.5) / Mapa2DDados.PX_POR_METRO


func _raio_fonte(prop: Dictionary) -> float:
	var rc := Mapa2DDados.rect_colisoes_px(prop)
	var w := rc.size.x if rc.size.x > 0 else Mapa2DDados.rect_sprite_px(prop).size.x
	return w * 0.5 * 0.9 / Mapa2DDados.PX_POR_METRO


## Retangulos (px) dos sprites desenhados no minimapa, para o chao nao herdar a cor deles.
func _retangulos_para_tapar(props: Array) -> Array:
	var saida: Array = []
	for prop in props:
		if typeof(prop) != TYPE_DICTIONARY or str(prop.get("layer", "")) == "ground":
			continue
		var tipo := Mapa2DDados.tipo_prop(str(prop.get("name", "")))
		if tipo.begins_with("bed"):
			continue  # canteiro tambem e chao
		saida.append({"rect": Mapa2DDados.rect_sprite_px(prop), "imagem": Mapa2DDados.imagem_sprite(str(prop.get("texture", ""))), "flip_h": bool(prop.get("flip_h", false))})
	return saida


# ---------------------------------------------------------------- materiais

func _mat_cor() -> ShaderMaterial:
	return VilaCasas.material_cor()


func _mat_emissivo(cor: Color, energia := 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.emission_enabled = true
	m.emission = cor
	m.emission_energy_multiplier = energia
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _peca(j, sombra := true) -> Array:
	return [j.malha(), _mat_cor(), sombra]


# ---------------------------------------------------------------- construtores (uma malha por tipo)

func _muro(j, comp: float, esp: float, alt: float, semente: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	j.caixa(Vector3(comp, 0.7, esp + 0.3), Vector3(0, 0.35, 0), PEDRA_ESCURA)
	j.caixa(Vector3(comp, alt - 0.7, esp), Vector3(0, 0.7 + (alt - 0.7) * 0.5, 0), PEDRA)
	j.caixa(Vector3(comp + 0.02, 0.14, esp + 0.08), Vector3(0, 2.0, 0), PEDRA_2)
	j.caixa(Vector3(comp + 0.02, 0.2, esp + 0.12), Vector3(0, alt - 0.1, 0), PEDRA_2)
	# blocos de pedra aparentes nas duas faces
	for k in 12:
		var lado := 1.0 if k % 2 == 0 else -1.0
		var w := rng.randf_range(0.7, 1.5)
		var cor := PEDRA_2 if rng.randf() < 0.5 else PEDRA.darkened(0.1)
		j.caixa(Vector3(w, rng.randf_range(0.35, 0.55), 0.06), Vector3(rng.randf_range(-comp * 0.45, comp * 0.45), rng.randf_range(0.9, alt - 0.5), lado * (esp * 0.5 + 0.02)), cor)
	# ameias nas duas bordas do passeio
	var n := int(comp / 1.25)
	for lado in [-1.0, 1.0]:
		for k in n:
			var x := -comp * 0.5 + (k + 0.5) * comp / n
			j.caixa(Vector3(0.68, 0.8, 0.55), Vector3(x, alt + 0.4, lado * (esp * 0.5 - 0.28)), PEDRA_2 if k % 3 else PEDRA)


func _m_muro_h(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	_muro(j, COMP_BASE_MURO, ESPESSURA_MURO_H, ALTURA_MURO, 11)
	return {"pecas": [_peca(j)], "colisao": []}


func _m_muro_h_bandeira(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	_muro(j, COMP_BASE_MURO, ESPESSURA_MURO_H, ALTURA_MURO + 0.15, 12)
	for lado in [-1.0, 1.0]:
		var z: float = lado * (ESPESSURA_MURO_H * 0.5 + 0.05)
		j.caixa(Vector3(1.5, 2.5, 0.06), Vector3(0, ALTURA_MURO - 1.35, z), Color("#6a2a24"))
		j.prisma(Vector3(1.5, 0.5, 0.06), Vector3(0, ALTURA_MURO - 2.85, z), Color("#6a2a24"), Basis(Vector3.RIGHT, PI))
		j.caixa(Vector3(1.7, 0.14, 0.1), Vector3(0, ALTURA_MURO - 0.05, z), Color("#8a6e34"))
		j.caixa(Vector3(0.5, 0.5, 0.08), Vector3(0, ALTURA_MURO - 1.2, z + lado * 0.02), Color("#a08444"))
	return {"pecas": [_peca(j)], "colisao": []}


func _m_muro_v(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	_muro(j, COMP_BASE_MURO, ESPESSURA_MURO_V, ALTURA_MURO, 13)
	return {"pecas": [_peca(j)], "colisao": []}


func _m_muro_v_contraforte(_tipo: String, _prop: Dictionary) -> Dictionary:
	# um pouco mais alto e largo que o wall_v: os dois se sobrepoem sem piscar (z-fighting)
	var j := VilaCasas.Juntador.new()
	var esp := ESPESSURA_MURO_V + 0.16
	_muro(j, COMP_BASE_MURO, esp, ALTURA_MURO + 0.2, 14)
	for x in [-COMP_BASE_MURO * 0.25, COMP_BASE_MURO * 0.25]:
		for lado in [-1.0, 1.0]:
			j.caixa(Vector3(1.1, 2.8, 0.8), Vector3(x, 1.4, lado * (esp * 0.5 + 0.4)), PEDRA_2)
			j.prisma(Vector3(1.1, 0.7, 0.8), Vector3(x, 3.15, lado * (esp * 0.5 + 0.4)), PEDRA_2)
	return {"pecas": [_peca(j)], "colisao": []}


func _torre_redonda(j, r: float, alt: float, teto: bool) -> void:
	j.cilindro(r + 0.25, r + 0.35, 0.9, Vector3(0, 0.45, 0), PEDRA_ESCURA, 16)
	j.cilindro(r, r + 0.1, alt - 0.9, Vector3(0, 0.9 + (alt - 0.9) * 0.5, 0), PEDRA, 16)
	j.cilindro(r + 0.2, r + 0.2, 0.3, Vector3(0, alt, 0), PEDRA_2, 16)
	j.cilindro(r * 0.35, r * 0.35, 0.05, Vector3(0, 2.2, r * 0.98), FERRO, 6) # seteira
	var n := 12
	for k in n:
		var a := TAU * k / n
		j.caixa(Vector3(0.8, 0.9, 0.6), Vector3(cos(a) * (r - 0.1), alt + 0.6, sin(a) * (r - 0.1)), PEDRA_2, Basis(Vector3.UP, -a))
	# seteiras escuras na frente
	for y in [2.4, alt - 1.6]:
		j.caixa(Vector3(0.25, 0.9, 0.1), Vector3(0, y, r + 0.02), FERRO)
	if teto:
		j.cilindro(0.0, r + 0.5, r * 1.3, Vector3(0, alt + 0.3 + r * 0.65, 0), Color("#3c4048"), 16)


func _m_canto(_tipo: String, prop: Dictionary) -> Dictionary:
	var r := Mapa2DDados.px(Mapa2DDados.rect_sprite_px(prop).size.x) * 0.5
	var alt := ALTURA_MURO + 2.6
	var j := VilaCasas.Juntador.new()
	_torre_redonda(j, r - 0.35, alt, false)
	return {"pecas": [_peca(j)], "colisao": [[Vector3(r * 1.6, 6, r * 1.6), Vector3(0, 3, 0)]]}


func _m_torre(_tipo: String, prop: Dictionary) -> Dictionary:
	var r := Mapa2DDados.px(Mapa2DDados.rect_sprite_px(prop).size.x) * 0.5
	var alt := ALTURA_MURO + 4.0
	var j := VilaCasas.Juntador.new()
	_torre_redonda(j, r - 0.3, alt, true)
	return {"pecas": [_peca(j)], "colisao": [[Vector3(r * 1.6, 6, r * 1.6), Vector3(0, 3, 0)]]}


## Portao da muralha sul: duas torres quadradas, vao de passagem aberto para o ceu (o heroi aparece
## dentro dele vindo da camera alta), arco chanfrado com lintel na frente e atras, portas de madeira
## abertas para fora e estandartes com haste. Vao visual 3,6 m alinhado com o vao da colisao do 2D
## (solids do sul abertos entre x 3539 e 3658 px = 3,3 m) e com a ponte. Material proprio com o mesmo
## shader da vila (vila_cor), mas com raio de abertura maior: o que fica entre a camera e o heroi vira pontilhado.
func _m_portao(_tipo: String, prop: Dictionary) -> Dictionary:
	var w := Mapa2DDados.px(Mapa2DDados.rect_sprite_px(prop).size.x)
	var fundo := ESPESSURA_MURO_H + 1.0
	var vao := 3.6
	var lado_w := (w - vao) * 0.5
	var alt := ALTURA_MURO + 3.2
	var livre := 3.4                       # altura livre no meio do arco
	var topo_lintel := ALTURA_MURO + 0.5
	var prof_lintel := 0.9
	var j := VilaCasas.Juntador.new()
	var caixas: Array = []
	for s in [-1.0, 1.0]:
		var cx: float = s * (vao * 0.5 + lado_w * 0.5)
		# torre quadrada de cada lado
		j.caixa(Vector3(lado_w + 0.3, 0.9, fundo + 0.3), Vector3(cx, 0.45, 0), PEDRA_ESCURA)
		j.caixa(Vector3(lado_w, alt - 0.9, fundo), Vector3(cx, 0.9 + (alt - 0.9) * 0.5, 0), PEDRA)
		j.caixa(Vector3(lado_w + 0.02, 0.16, fundo + 0.06), Vector3(cx, 2.2, 0), PEDRA_2)
		j.caixa(Vector3(lado_w + 0.3, 0.3, fundo + 0.3), Vector3(cx, alt, 0), PEDRA_2)
		for k in 3:
			for lz in [-1.0, 1.0]:
				j.caixa(Vector3(0.8, 0.9, 0.6), Vector3(cx - lado_w * 0.5 + (k + 0.5) * lado_w / 3.0, alt + 0.6, lz * (fundo * 0.5 - 0.2)), PEDRA_2)
		j.caixa(Vector3(0.6, 0.9, 0.8), Vector3(cx + s * (lado_w * 0.5 - 0.2), alt + 0.6, 0), PEDRA_2)
		# quinas de pedra clara (silhueta das torres contra o vao)
		for qx in [cx - lado_w * 0.5, cx + lado_w * 0.5]:
			for qy in 5:
				j.caixa(Vector3(0.5 if qy % 2 == 0 else 0.35, 0.5, 0.08), Vector3(qx - signf(qx - cx) * 0.2, 1.2 + qy * 1.05, fundo * 0.5 + 0.03), PEDRA_CLARA)
		# seteira
		j.caixa(Vector3(0.25, 1.0, 0.1), Vector3(cx - s * 0.6, alt - 1.8, fundo * 0.5 + 0.03), FERRO)
		# estandarte: haste de madeira, pano com borda dourada e ponta em V (nada de retangulo chapado)
		var bx: float = cx + s * 0.9
		var bz := fundo * 0.5 + 0.12
		j.caixa(Vector3(1.5, 0.12, 0.12), Vector3(bx, alt - 0.55, bz), MADEIRA)
		for e in [-1.0, 1.0]:
			j.esfera(0.1, Vector3.ONE, Vector3(bx + e * 0.78, alt - 0.55, bz), Color("#a08444"))
		var pano := Color("#2e4660")
		j.caixa(Vector3(1.1, 2.0, 0.05), Vector3(bx, alt - 1.6, bz + 0.02), pano)
		j.prisma(Vector3(0.55, 0.5, 0.05), Vector3(bx - 0.275, alt - 2.85, bz + 0.02), pano, Basis(Vector3.RIGHT, PI))
		j.prisma(Vector3(0.55, 0.5, 0.05), Vector3(bx + 0.275, alt - 2.85, bz + 0.02), pano, Basis(Vector3.RIGHT, PI))
		for e in [-1.0, 1.0]:
			j.caixa(Vector3(0.07, 2.0, 0.07), Vector3(bx + e * 0.52, alt - 1.6, bz + 0.04), Color("#a08444"))
		j.caixa(Vector3(1.1, 0.08, 0.07), Vector3(bx, alt - 0.68, bz + 0.04), Color("#a08444"))
		j.caixa(Vector3(0.36, 0.36, 0.06), Vector3(bx, alt - 1.5, bz + 0.05), Color("#c0a050"), Basis(Vector3.FORWARD, PI * 0.25))
		# porta de madeira aberta para fora (dobradica na beira do vao), tabuas e cintas de ferro
		var giro := Basis(Vector3.UP, -s * deg_to_rad(18.0))
		var dir: Vector3 = giro * Vector3(s, 0, 0)
		var dobradica := Vector3(s * (vao * 0.5 - 0.05), 0, fundo * 0.5 + 0.1)
		var larg_porta := vao * 0.5
		var alt_porta := livre - 0.2
		for k in 4:
			var c: Vector3 = dobradica + dir * (larg_porta * (k + 0.5) / 4.0) + Vector3(0, alt_porta * 0.5, 0)
			j.caixa(Vector3(larg_porta / 4.0 - 0.02, alt_porta - (0.1 if k % 2 else 0.0), 0.14), c, MADEIRA_CLARA if k % 2 else MADEIRA, giro)
		for y in [0.6, alt_porta - 0.6]:
			j.caixa(Vector3(larg_porta, 0.14, 0.05), dobradica + dir * (larg_porta * 0.5) + Vector3(0, y, 0) + giro * Vector3(0, 0, 0.09), FERRO, giro)
		j.cilindro(0.1, 0.1, 0.04, dobradica + dir * (larg_porta * 0.8) + Vector3(0, 1.3, 0) + giro * Vector3(0, 0, 0.1), FERRO, 8, giro * Basis(Vector3.RIGHT, PI * 0.5))
		caixas.append([Vector3(lado_w, 6, fundo), Vector3(cx, 3, 0)])
	# lintel na frente e atras do vao (o meio fica aberto para o ceu: da camera alta o heroi aparece la dentro)
	for lz in [-1.0, 1.0]:
		var z: float = lz * (fundo * 0.5 - prof_lintel * 0.5)
		j.caixa(Vector3(vao + 0.1, topo_lintel - livre, prof_lintel), Vector3(0, (topo_lintel + livre) * 0.5, z), PEDRA_2)
		for k in 5:
			j.caixa(Vector3(0.62, 0.7, 0.55), Vector3(-vao * 0.5 + (k + 0.5) * vao / 5.0, topo_lintel + 0.35, z), PEDRA_2 if k % 2 else PEDRA)
		# cantos do arco chanfrados (triangulos retos) e aduelas claras
		for s in [-1.0, 1.0]:
			var pm := PrismMesh.new()
			pm.left_to_right = 0.0 if s < 0 else 1.0
			pm.size = Vector3(0.75, 0.75, prof_lintel)
			j.por(pm, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(s * (vao * 0.5 - 0.375), livre - 0.375, z)), PEDRA_2)
		for k in 5:
			var t := (k + 0.5) / 5.0
			j.caixa(Vector3(0.5, 0.16, 0.04), Vector3(-vao * 0.5 + 0.9 + t * (vao - 1.8), livre + 0.1, z + lz * (prof_lintel * 0.5 + 0.01)), PEDRA_CLARA)
		j.caixa(Vector3(0.5, 0.75, 0.1), Vector3(0, livre + 0.32, z + lz * (prof_lintel * 0.5 + 0.03)), PEDRA_CLARA)  # fecho do arco
	# grade levantada: so os dentes aparecem sob o lintel da frente
	for k in 7:
		j.caixa(Vector3(0.07, 0.4, 0.07), Vector3(-vao * 0.5 + 0.3 + k * (vao - 0.6) / 6.0, livre - 0.15, fundo * 0.5 - prof_lintel - 0.08), FERRO)
	# chao de pedra da passagem
	j.caixa(Vector3(vao, 0.04, fundo + 0.6), Vector3(0, 0.02, 0), PEDRA_CLARA)
	for k in 6:
		j.caixa(Vector3(vao - 0.2, 0.02, 0.06), Vector3(0, 0.05, -fundo * 0.5 + (k + 0.5) * fundo / 6.0), PEDRA)
	return {"pecas": [[j.malha(), _material_portao(), true]], "colisao": caixas}


## Mesmo shader da vila (vila_cor), instancia propria com raio de abertura maior que o das casas.
func _material_portao() -> ShaderMaterial:
	if _mat_portao == null:
		_mat_portao = ShaderMaterial.new()
		_mat_portao.shader = VilaCasas.material_cor().shader
		_mat_portao.set_shader_parameter("raio_abrir", 2.8)
	return _mat_portao


func _m_ponte(_tipo: String, prop: Dictionary) -> Dictionary:
	var comp := Mapa2DDados.px(Mapa2DDados.rect_sprite_px(prop).size.y)
	var larg := 3.4
	var j := VilaCasas.Juntador.new()
	var n := int(comp / 0.32)
	for k in n:
		var z := -comp * 0.5 + 0.16 + k * 0.32
		j.caixa(Vector3(larg, 0.08, 0.28), Vector3(0, 0.03, z), MADEIRA_CLARA if k % 3 else MADEIRA)
	for s in [-1.0, 1.0]:
		j.caixa(Vector3(0.22, 0.3, comp), Vector3(s * (larg * 0.5 + 0.05), -0.1, 0), MADEIRA.darkened(0.2))
		j.caixa(Vector3(0.1, 0.1, comp), Vector3(s * (larg * 0.5 + 0.05), 0.95, 0), MADEIRA)
		var postes := 6
		for k in postes:
			var z := -comp * 0.5 + 0.2 + k * (comp - 0.4) / (postes - 1)
			j.caixa(Vector3(0.16, 1.0, 0.16), Vector3(s * (larg * 0.5 + 0.05), 0.5, z), MADEIRA.darkened(0.1))
			j.caixa(Vector3(0.26, 1.2, 0.26), Vector3(s * (larg * 0.5 + 0.05), -0.6, z), MADEIRA.darkened(0.35)) # estaca na agua
	return {"pecas": [_peca(j)], "colisao": []}


func _m_tocha(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	j.cilindro(0.28, 0.34, 0.35, Vector3(0, 0.17, 0), PEDRA_ESCURA, 8)
	j.cilindro(0.07, 0.1, 2.9, Vector3(0, 1.75, 0), FERRO, 6)
	j.cilindro(0.32, 0.16, 0.28, Vector3(0, 3.25, 0), FERRO, 8)  # braseiro
	j.caixa(Vector3(0.5, 0.05, 0.05), Vector3(0, 2.6, 0), FERRO)
	var chama := VilaCasas.Juntador.new()
	chama.cilindro(0.0, 0.2, 0.5, Vector3(0, 3.6, 0), Color.WHITE, 6)
	chama.cilindro(0.0, 0.12, 0.35, Vector3(0.07, 3.7, 0.04), Color.WHITE, 5)
	return {"pecas": [_peca(j), [chama.malha(), _mat_emissivo(Color("#ffa040"), 3.0), false]], "luz": Vector3(0, 3.5, 0), "colisao": []}


func _malha_copa() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bolas := [
		[Vector3(0, 3.4, 0), 1.7], [Vector3(0.9, 3.0, 0.3), 1.2], [Vector3(-0.8, 3.1, -0.4), 1.25],
		[Vector3(0.2, 4.3, -0.2), 1.15], [Vector3(-0.3, 2.9, 0.9), 1.0], [Vector3(0.6, 3.6, -0.9), 1.0],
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


func _m_arvore(tipo: String, prop: Dictionary) -> Dictionary:
	# a copa e o tronco sao as mesmas malhas para as 4 arvores; muda so o material (cor da copa)
	if not _malhas.has("_copa"):
		var tronco := VilaCasas.Juntador.new()
		tronco.cilindro(0.2, 0.34, 2.8, Vector3(0, 1.4, 0), Color("#5a4028"), 7)
		tronco.cilindro(0.05, 0.12, 1.2, Vector3(0.5, 2.4, 0), Color("#5a4028"), 5, Basis(Vector3.BACK, -0.7))
		_malhas["_copa"] = _malha_copa()
		_malhas["_tronco"] = tronco.malha()
	var cores: Array = COPAS.get(tipo, COPAS["tree_white"])
	var m := ShaderMaterial.new()
	m.shader = SHADER_FOLHAS
	m.set_shader_parameter("cor_folha", cores[0])
	m.set_shader_parameter("cor_sombra", cores[1])
	m.set_shader_parameter("cor_luz", cores[2])
	m.set_shader_parameter("raio_abrir", 2.2)
	_mats_folhas.append(m)
	# tamanho pela largura do sprite do 2D (copa de ~4,2 m na malha base)
	var diam := Mapa2DDados.px(Mapa2DDados.rect_sprite_px(prop).size.x) * 0.72
	var esc := diam / 4.2
	var copa := ArrayMesh.new()
	copa = _escalar(_malhas["_copa"], esc)
	if not _malhas.has("_tronco_" + str(snappedf(esc, 0.01))):
		_malhas["_tronco_" + str(snappedf(esc, 0.01))] = _escalar(_malhas["_tronco"], esc)
	return {"pecas": [[_malhas["_tronco_" + str(snappedf(esc, 0.01))], _mat_cor(), true], [copa, m, true]]}


func _escalar(malha: ArrayMesh, esc: float) -> ArrayMesh:
	var a := malha.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		vs[i] *= esc
	a[Mesh.ARRAY_VERTEX] = vs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _m_arbusto(tipo: String, prop: Dictionary) -> Dictionary:
	var r := Mapa2DDados.px(Mapa2DDados.rect_sprite_px(prop).size.x) * 0.5 * 0.8
	var j := VilaCasas.Juntador.new()
	j.esfera(r * 0.75, Vector3(1.0, 0.8, 1.0), Vector3(0, r * 0.55, 0), FOLHA)
	j.esfera(r * 0.55, Vector3(1.0, 0.8, 1.0), Vector3(r * 0.5, r * 0.4, r * 0.2), FOLHA_2)
	j.esfera(r * 0.55, Vector3(1.0, 0.8, 1.0), Vector3(-r * 0.45, r * 0.4, -r * 0.15), FOLHA.lightened(0.06))
	if tipo == "bush_flower":
		var cores := [Color("#b07a86"), Color("#c4b070"), Color("#cfc6b0")]
		for k in 14:
			var a := TAU * k / 14.0
			j.esfera(0.12, Vector3.ONE, Vector3(cos(a) * r * 0.62, r * (0.75 + 0.25 * sin(k * 2.3)), sin(a) * r * 0.62), cores[k % 3])
	return {"pecas": [_peca(j)]}


func _m_canteiro(tipo: String, prop: Dictionary) -> Dictionary:
	var rc := Mapa2DDados.rect_colisoes_px(prop)
	var w := Mapa2DDados.px(rc.size.x if rc.size.x > 0 else 120.0)
	var d := maxf(Mapa2DDados.px(rc.size.y), 1.6) + 0.6
	var j := VilaCasas.Juntador.new()
	j.caixa(Vector3(w, 0.22, d), Vector3(0, 0.11, 0), MADEIRA.darkened(0.15))
	j.caixa(Vector3(w - 0.2, 0.06, d - 0.2), Vector3(0, 0.23, 0), Color("#3a2e20"))
	var cores := [Color("#b06a78"), Color("#c08898"), Color("#8e5060")] if tipo == "bed_pink" else [Color("#a85a50"), Color("#c0a44a"), Color("#7e72a0"), Color("#cfc7b2")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 if tipo == "bed_pink" else 78
	var nx := int(w / 0.45)
	var nz := int(d / 0.45)
	for x in nx:
		for z in nz:
			var p := Vector3(-w * 0.5 + (x + 0.5) * w / nx, 0.3, -d * 0.5 + (z + 0.5) * d / nz)
			j.esfera(0.2, Vector3(1.0, 0.7, 1.0), p, FOLHA.lightened(rng.randf_range(0.0, 0.08)))
			j.esfera(0.1, Vector3.ONE, p + Vector3(rng.randf_range(-0.1, 0.1), 0.17, rng.randf_range(-0.1, 0.1)), cores[rng.randi() % cores.size()])
	return {"pecas": [_peca(j, false)]}


func _recolorir_telhado(malha: ArrayMesh, cor: Color) -> ArrayMesh:
	var a := malha.surface_get_arrays(0)
	var cs: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var trocas := [
		[VilaCasas.COR_TELHADO, cor], [VilaCasas.COR_TELHADO_2, cor.lightened(0.07)],
		[VilaCasas.COR_TELHADO.darkened(0.22), cor.darkened(0.22)], [VilaCasas.COR_TELHADO_2.darkened(0.22), cor.lightened(0.07).darkened(0.22)],
	]
	for i in cs.size():
		for t in trocas:
			if cs[i].is_equal_approx(t[0]):
				cs[i] = t[1]
				break
	a[Mesh.ARRAY_COLOR] = cs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _m_casa(tipo: String, prop: Dictionary) -> Dictionary:
	var med := _medidas_casa(prop)
	var cfg: Array = CASAS.get(tipo, [1, VilaCasas.COR_TELHADO])
	var modelo := VilaCasas.casa(tipo, Vector3.ZERO, 0.0, med.x, med.y, cfg[0], hash(tipo) % 1000)
	var pecas: Array = []
	var janela := VilaCasas.material_janela()
	for filho in modelo.get_children():
		if filho is MeshInstance3D:
			var mi := filho as MeshInstance3D
			if mi.material_override == VilaCasas.material_cor():
				pecas.append([_recolorir_telhado(mi.mesh as ArrayMesh, cfg[1]), _mat_cor(), true])
			else:
				pecas.append([mi.mesh, janela, false])
	modelo.free()
	var alt := 0.45 + 2.4 * int(cfg[0])
	return {"pecas": pecas, "colisao": [[Vector3(med.x + 0.3, alt, med.y + 0.3), Vector3(0, alt * 0.5, 0)]]}


func _m_fonte(_tipo: String, prop: Dictionary) -> Dictionary:
	var r := _raio_fonte(prop)
	var j := VilaCasas.Juntador.new()
	j.cilindro(r, r + 0.15, 0.3, Vector3(0, 0.15, 0), PEDRA_ESCURA, 28)
	j.cilindro(r - 0.1, r - 0.1, 0.5, Vector3(0, 0.3, 0), PEDRA_ESCURA, 28) # fundo do tanque
	# borda do tanque: anel de blocos (o meio fica aberto para a agua aparecer)
	var n := 32
	for k in n:
		var a := TAU * (k + 0.5) / n
		var b := Basis(Vector3.UP, -a + PI * 0.5)
		var corda := TAU * r / n + 0.05
		j.caixa(Vector3(corda, 0.8, 0.6), Vector3(cos(a) * (r - 0.3), 0.55, sin(a) * (r - 0.3)), PEDRA_CLARA if k % 2 else PEDRA_2, b)
		j.caixa(Vector3(corda + 0.04, 0.12, 0.8), Vector3(cos(a) * (r - 0.3), 1.0, sin(a) * (r - 0.3)), PEDRA_2, b)
	j.cilindro(1.0, 1.3, 2.4, Vector3(0, 1.5, 0), PEDRA_CLARA, 12)
	j.cilindro(2.4, 1.2, 0.5, Vector3(0, 2.9, 0), PEDRA_2, 16)          # bacia de cima
	j.cilindro(0.45, 0.6, 1.3, Vector3(0, 3.7, 0), PEDRA_CLARA, 10)
	j.cilindro(1.0, 0.5, 0.3, Vector3(0, 4.4, 0), PEDRA_2, 12)
	j.esfera(0.35, Vector3.ONE, Vector3(0, 4.8, 0), PEDRA_CLARA)
	# agua (tanque e bacia) e jatos
	var agua := VilaCasas.Juntador.new()
	agua.cilindro(r - 0.5, r - 0.5, 0.04, Vector3(0, 0.72, 0), Color.WHITE, 28)
	agua.cilindro(2.25, 2.25, 0.04, Vector3(0, 3.1, 0), Color.WHITE, 16)
	var ma := StandardMaterial3D.new()
	ma.albedo_color = Color("#142c3a")
	ma.roughness = 0.08
	ma.metallic_specular = 0.9
	var jato := VilaCasas.Juntador.new()
	for k in 6:
		var a := TAU * k / 6.0
		jato.cilindro(0.04, 0.09, 1.6, Vector3(cos(a) * 1.5, 3.3, sin(a) * 1.5), Color.WHITE, 5, Basis(Vector3(sin(a), 0, -cos(a)), 0.5))
	var mj := StandardMaterial3D.new()
	mj.albedo_color = Color("#c8d8e0")
	mj.roughness = 0.2
	return {"pecas": [_peca(j), [agua.malha(), ma, false], [jato.malha(), mj, false]], "colisao": [[Vector3(r * 1.75, 2.0, r * 1.75), Vector3(0, 1.0, 0)]]}


func _m_estatua(_tipo: String, _prop: Dictionary) -> Dictionary:
	var bronze := Color("#58685a")
	var j := VilaCasas.Juntador.new()
	j.caixa(Vector3(2.6, 0.4, 2.6), Vector3(0, 0.2, 0), PEDRA_ESCURA)
	j.caixa(Vector3(2.0, 1.8, 2.0), Vector3(0, 1.3, 0), PEDRA_CLARA)
	j.caixa(Vector3(2.3, 0.25, 2.3), Vector3(0, 2.3, 0), PEDRA_2)
	# cavaleiro de bronze com espada erguida
	j.cilindro(0.35, 0.7, 1.9, Vector3(0, 3.4, 0), bronze, 10)
	j.cilindro(0.55, 0.4, 0.6, Vector3(0, 4.55, 0), bronze, 10)
	j.esfera(0.32, Vector3.ONE, Vector3(0, 5.15, 0), bronze)
	j.caixa(Vector3(0.18, 0.8, 0.18), Vector3(0.6, 4.8, 0), bronze, Basis(Vector3.BACK, 0.5))
	j.caixa(Vector3(0.1, 1.6, 0.04), Vector3(0.95, 5.9, 0), bronze.lightened(0.15), Basis(Vector3.BACK, 0.25))
	j.caixa(Vector3(0.5, 0.08, 0.1), Vector3(0.82, 5.15, 0), bronze)
	j.caixa(Vector3(0.6, 0.9, 0.12), Vector3(-0.55, 4.0, 0.2), bronze.darkened(0.1)) # escudo
	return {"pecas": [_peca(j)], "colisao": [[Vector3(2.6, 3, 2.6), Vector3(0, 1.5, 0)]]}


func _m_poco(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	j.cilindro(1.35, 1.45, 0.9, Vector3(0, 0.45, 0), PEDRA_2, 14)
	j.cilindro(1.1, 1.1, 0.05, Vector3(0, 0.78, 0), Color("#142a38"), 14)
	for s in [-1.0, 1.0]:
		j.caixa(Vector3(0.16, 1.7, 0.16), Vector3(s * 1.15, 1.6, 0), MADEIRA)
	j.cilindro(0.1, 0.1, 2.4, Vector3(0, 2.2, 0), MADEIRA_CLARA, 6, Basis(Vector3.BACK, PI * 0.5))
	j.prisma(Vector3(2.9, 0.8, 1.7), Vector3(0, 2.85, 0), Color("#5a3626"))
	j.caixa(Vector3(0.35, 0.35, 0.35), Vector3(0, 1.6, 0), MADEIRA)
	return {"pecas": [_peca(j)], "colisao": [[Vector3(2.9, 2, 2.9), Vector3(0, 1, 0)]]}


func _m_carroca(_tipo: String, _prop: Dictionary) -> Dictionary:
	var modelo := VilaCasas.carroca(Vector3.ZERO, 90.0)
	var pecas: Array = []
	for filho in modelo.get_children():
		if filho is MeshInstance3D:
			pecas.append([(filho as MeshInstance3D).mesh, _mat_cor(), true])
	modelo.free()
	# a carroca da vila aponta em z; no 2D ela e larga em x: gira 90 graus nas pecas
	var girada: Array = []
	for p in pecas:
		girada.append([_girar(p[0], PI * 0.5), p[1], p[2]])
	return {"pecas": girada}


func _girar(malha: ArrayMesh, ang: float) -> ArrayMesh:
	var a := malha.surface_get_arrays(0)
	var b := Basis(Vector3.UP, ang)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in vs.size():
		vs[i] = b * vs[i]
		ns[i] = b * ns[i]
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _m_banco(_tipo: String, prop: Dictionary) -> Dictionary:
	var w := Mapa2DDados.px(Mapa2DDados.rect_colisoes_px(prop).size.x) * 0.8
	var j := VilaCasas.Juntador.new()
	j.caixa(Vector3(w, 0.1, 0.55), Vector3(0, 0.48, 0), MADEIRA_CLARA)
	j.caixa(Vector3(w, 0.45, 0.08), Vector3(0, 0.85, -0.25), MADEIRA_CLARA, Basis(Vector3.RIGHT, -0.15))
	for x in [-w * 0.42, 0.0, w * 0.42]:
		j.caixa(Vector3(0.12, 0.48, 0.5), Vector3(x, 0.24, 0), PEDRA_ESCURA)
	return {"pecas": [_peca(j)]}


func _m_vaso(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	j.cilindro(0.5, 0.35, 0.8, Vector3(0, 0.4, 0), Color("#8a5436"), 10)
	j.cilindro(0.56, 0.56, 0.12, Vector3(0, 0.8, 0), Color("#7a4a30"), 10)
	j.esfera(0.5, Vector3(1.0, 0.8, 1.0), Vector3(0, 1.1, 0), FOLHA)
	j.esfera(0.09, Vector3.ONE, Vector3(0.2, 1.42, 0.2), Color("#b07a86"))
	j.esfera(0.09, Vector3.ONE, Vector3(-0.25, 1.35, 0.1), Color("#c4b070"))
	return {"pecas": [_peca(j)]}


func _m_barril(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	j.cilindro(0.5, 0.5, 1.1, Vector3(0, 0.55, 0), MADEIRA, 10)
	j.cilindro(0.56, 0.56, 0.5, Vector3(0, 0.55, 0), MADEIRA_CLARA, 10)
	for y in [0.12, 0.98]:
		j.cilindro(0.53, 0.53, 0.07, Vector3(0, y, 0), FERRO, 10)
	return {"pecas": [_peca(j)]}


func _m_caixote(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	j.caixa(Vector3(1.2, 1.1, 1.2), Vector3(0, 0.55, 0), MADEIRA_CLARA)
	for s in [-1.0, 1.0]:
		j.caixa(Vector3(1.24, 0.12, 1.24), Vector3(0, 0.55 + s * 0.45, 0), MADEIRA)
		j.caixa(Vector3(0.12, 1.12, 1.24), Vector3(s * 0.55, 0.55, 0), MADEIRA)
	return {"pecas": [_peca(j)]}


func _m_barraca(_tipo: String, prop: Dictionary) -> Dictionary:
	var w := Mapa2DDados.px(Mapa2DDados.rect_colisoes_px(prop).size.x) * 0.92
	var d := 2.6
	var j := VilaCasas.Juntador.new()
	j.caixa(Vector3(w, 0.9, d * 0.6), Vector3(0, 0.45, 0.3), MADEIRA)
	j.caixa(Vector3(w + 0.1, 0.08, d * 0.6 + 0.1), Vector3(0, 0.92, 0.3), MADEIRA_CLARA)
	for x in [-w * 0.5 + 0.1, w * 0.5 - 0.1]:
		for z in [-d * 0.5 + 0.1, d * 0.5 - 0.1]:
			j.caixa(Vector3(0.12, 2.6, 0.12), Vector3(x, 1.3, z), MADEIRA)
	# toldo listrado (azul-ardosia e creme, como as barracas do 2D, sem saturar)
	var n := int(w / 0.6)
	for k in n:
		var cor := Color("#3e5670") if k % 2 == 0 else Color("#c8bca0")
		j.caixa(Vector3(w / n, 0.06, d + 0.5), Vector3(-w * 0.5 + (k + 0.5) * w / n, 2.75, 0.15), cor, Basis(Vector3.RIGHT, 0.22))
	# mercadorias
	var cores := [Color("#8a4a2a"), Color("#a08848"), Color("#6a7a3a"), Color("#8a6a9a")]
	for k in int(w / 0.5):
		j.esfera(0.2, Vector3(1.0, 0.8, 1.0), Vector3(-w * 0.5 + 0.35 + k * 0.5, 1.1, 0.35 + 0.25 * (k % 2)), cores[k % cores.size()])
	return {"pecas": [_peca(j)]}


func _m_placa(_tipo: String, _prop: Dictionary) -> Dictionary:
	var j := VilaCasas.Juntador.new()
	j.caixa(Vector3(0.16, 2.0, 0.16), Vector3(0, 1.0, 0), MADEIRA)
	j.caixa(Vector3(1.5, 0.75, 0.1), Vector3(0, 1.75, 0.1), MADEIRA_CLARA)
	j.caixa(Vector3(1.1, 0.08, 0.02), Vector3(0, 1.85, 0.16), MADEIRA.darkened(0.3))
	j.caixa(Vector3(0.8, 0.08, 0.02), Vector3(0, 1.65, 0.16), MADEIRA.darkened(0.3))
	return {"pecas": [_peca(j)]}


# ---------------------------------------------------------------- chao

func _criar_chao() -> void:
	if mascara.is_empty():
		return
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_CHAO
	mat.set_shader_parameter("mascara", Mapa2DDados.textura_mascara(mascara))
	mat.set_shader_parameter("tamanho_mundo", _tam)
	var raiz := Node3D.new()
	raiz.name = "Chao"
	add_child(raiz)
	# em pedacos: a camera descarta o que nao ve e cada pedaco so recebe as luzes de perto (celular)
	var nx := 8
	var nz := 8
	var pm := PlaneMesh.new()
	pm.size = Vector2(_tam.x / nx, _tam.y / nz)
	for x in nx:
		for z in nz:
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3((x + 0.5) * pm.size.x, 0, (z + 0.5) * pm.size.y)
			raiz.add_child(mi)


## Plano de agua embaixo do chao (o chao descarta os pixels de agua da mascara).
## UV.x = metros ao longo (correnteza), UV.y = 0 na margem ate 0,5 no fundo (espuma na margem do agua_rio).
func _criar_agua() -> void:
	if mascara.is_empty():
		return
	var w := int(_tam.x)
	var h := int(_tam.y)
	# distancia ate a terra em celulas de 1 m (BFS a partir da terra)
	var dist := PackedInt32Array()
	dist.resize(w * h)
	dist.fill(-1)
	var fila := PackedInt32Array()
	for z in h:
		for x in w:
			if _classe(Vector2(x + 0.5, z + 0.5)) != Mapa2DDados.AGUA:
				dist[z * w + x] = 0
				fila.append(z * w + x)
	var i := 0
	while i < fila.size():
		var c := fila[i]
		i += 1
		var cx := c % w
		var cz := c / w
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = cx + d[0]
			var nz: int = cz + d[1]
			if nx < 0 or nz < 0 or nx >= w or nz >= h or dist[nz * w + nx] >= 0:
				continue
			dist[nz * w + nx] = dist[c] + 1
			fila.append(nz * w + nx)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var passo := 2.0
	var borda := 30.0
	var y := -0.1
	var quads := 0
	var xx := -borda
	while xx < _tam.x + borda:
		var zz := -borda
		while zz < _tam.y + borda:
			var dentro := xx >= 0 and zz >= 0 and xx + passo <= _tam.x and zz + passo <= _tam.y
			var tem_agua := not dentro
			if dentro:
				for o in [Vector2(0.5, 0.5), Vector2(1.5, 0.5), Vector2(0.5, 1.5), Vector2(1.5, 1.5)]:
					if _classe(Vector2(xx, zz) + o) == Mapa2DDados.AGUA:
						tem_agua = true
						break
			if tem_agua:
				var cantos := [Vector2(xx, zz), Vector2(xx + passo, zz), Vector2(xx, zz + passo), Vector2(xx + passo, zz + passo)]
				var uvs: Array = []
				for p in cantos:
					var dd := 20.0
					var qx := clampi(int(p.x), 0, w - 1)
					var qz := clampi(int(p.y), 0, h - 1)
					if p.x >= 0 and p.y >= 0 and p.x <= _tam.x and p.y <= _tam.y:
						dd = float(dist[qz * w + qx])
					uvs.append(Vector2(p.x, 0.5 * clampf(dd / 6.0, 0.0, 1.0)))
				for k in [0, 1, 2, 1, 3, 2]:
					st.set_normal(Vector3.UP)
					st.set_uv(uvs[k])
					st.add_vertex(Vector3(cantos[k].x, y, cantos[k].y))
				quads += 1
			zz += passo
		xx += passo
	var mi := MeshInstance3D.new()
	mi.name = "Agua"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = SHADER_AGUA
	m.set_shader_parameter("correnteza", 0.25)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	print("[eldoria_3d] agua: %d quadrados de %.0f m" % [quads, passo])


# ---------------------------------------------------------------- portais e npcs

func _criar_portais() -> void:
	for p in Mapa2DDados.portais_m(MAPA):
		var raiz := Node3D.new()
		raiz.name = "Portal_" + str(p["target"])
		raiz.position = p["pos"]
		add_child(raiz)
		var trancado: bool = p["requires_flag"] != ""
		var cor := Color("#cfe0a0") if not trancado else Color("#a8b8d0")
		var mat := _mat_emissivo(cor, 1.6 if not trancado else 0.8)
		# anel no chao
		var anel := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.25
		tm.outer_radius = 1.45
		tm.rings = 32
		tm.ring_segments = 4
		anel.mesh = tm
		anel.scale = Vector3(1, 0.1, 1)
		anel.position.y = 0.04
		anel.material_override = mat
		anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(anel)
		# arco de luz em pe (de frente para a camera)
		var arco := MeshInstance3D.new()
		var am := TorusMesh.new()
		am.inner_radius = 1.2
		am.outer_radius = 1.32
		am.rings = 32
		am.ring_segments = 6
		arco.mesh = am
		arco.rotation_degrees = Vector3(90, 0, 0)
		arco.scale = Vector3(1, 1, 1.35)
		arco.position.y = 1.6
		arco.material_override = mat
		arco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(arco)
		var luz := OmniLight3D.new()
		luz.light_color = cor
		luz.light_energy = 1.2 if not trancado else 0.5
		luz.omni_range = 5.0
		luz.position.y = 1.5
		luz.shadow_enabled = false
		raiz.add_child(luz)
		var nome := Label3D.new()
		nome.text = str(p["label"]) + (" (trancado)" if trancado else "")
		nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nome.font_size = 48
		nome.pixel_size = 0.01
		nome.outline_size = 10
		nome.modulate = Color("#f0ead8")
		nome.position.y = 3.7
		raiz.add_child(nome)
		var area := Area3D.new()
		area.name = "Area"
		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 1.3
		cs.height = 2.5
		col.shape = cs
		col.position.y = 1.25
		area.add_child(col)
		area.set_meta("destino", p["target"])
		area.set_meta("rotulo", p["label"])
		area.set_meta("anel", anel)
		area.set_meta("arco", arco)
		area.set_meta("luz", luz)
		area.set_meta("mat", mat)
		area.set_meta("energia", mat.emission_energy_multiplier)
		area.set_meta("energia_luz", luz.light_energy)
		area.add_to_group("portais")  ## o robo do teste 3D acha os portais por este grupo
		area.body_entered.connect(_no_portal.bind(area))
		raiz.add_child(area)


func _no_portal(corpo: Node3D, area: Area3D) -> void:
	if corpo != heroi:
		return
	_portal_destino = "%s (%s)" % [area.get_meta("rotulo"), area.get_meta("destino")]
	print("[eldoria_3d] heroi entrou no portal: ", _portal_destino, " (troca de cena ainda nao ligada)")
	_efeito_portal(area)
	if "rota_demo" in heroi and str(area.get_meta("destino")) == "forest_boars":
		heroi.rota_demo = PackedVector3Array([area.global_position]) # fica no portal


## Retorno ao entrar no portal: brilho suave na tela (sobe e some em 0,45 s, alfa max 0,22, sem clarao)
## e o anel/arco do portal pulsando 2 vezes (2,2 Hz, curva seno: nada de estrobo).
func _efeito_portal(area: Area3D) -> void:
	for t in [_tween_portal, _tween_pulso]:
		if t and t.is_valid():
			t.kill()
	var anel: Node3D = area.get_meta("anel")
	var arco: Node3D = area.get_meta("arco")
	var luz: OmniLight3D = area.get_meta("luz")
	var mat: StandardMaterial3D = area.get_meta("mat")
	var e0: float = area.get_meta("energia")
	var l0: float = area.get_meta("energia_luz")
	var tw := create_tween()
	_tween_portal = tw
	if _veu:
		_veu.color = Color(mat.albedo_color, 0.0)
		tw.tween_property(_veu, "color:a", 0.22, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(_veu, "color:a", 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var pulso := create_tween().set_loops(2)
	_tween_pulso = pulso
	pulso.set_parallel(true)
	pulso.tween_property(anel, "scale", Vector3(1.22, 0.1, 1.22), 0.22).set_trans(Tween.TRANS_SINE)
	pulso.tween_property(arco, "scale", Vector3(1.1, 1.1, 1.48), 0.22).set_trans(Tween.TRANS_SINE)
	pulso.tween_property(mat, "emission_energy_multiplier", e0 * 2.0, 0.22).set_trans(Tween.TRANS_SINE)
	pulso.tween_property(luz, "light_energy", l0 * 2.0, 0.22).set_trans(Tween.TRANS_SINE)
	pulso.chain().tween_property(anel, "scale", Vector3(1, 0.1, 1), 0.23).set_trans(Tween.TRANS_SINE)
	pulso.tween_property(arco, "scale", Vector3(1, 1, 1.35), 0.23).set_trans(Tween.TRANS_SINE)
	pulso.tween_property(mat, "emission_energy_multiplier", e0, 0.23).set_trans(Tween.TRANS_SINE)
	pulso.tween_property(luz, "light_energy", l0, 0.23).set_trans(Tween.TRANS_SINE)


func _criar_npcs() -> void:
	var npcs: Dictionary = Mapa2DDados.kit(MAPA).get("npcs", {})
	var j := VilaCasas.Juntador.new()
	j.cilindro(0.25, 0.42, 1.3, Vector3(0, 0.65, 0), Color("#5a4a3a"), 10)
	j.esfera(0.24, Vector3.ONE, Vector3(0, 1.55, 0), Color("#d0a888"))
	j.cilindro(0.3, 0.3, 0.12, Vector3(0, 1.1, 0), Color("#7a3a2a"), 10)
	var malha: ArrayMesh = j.malha()
	for id in npcs:
		var p := Mapa2DDados.px_para_m(Mapa2DDados.vec2(npcs[id]))
		var mi := MeshInstance3D.new()
		mi.name = "NPC_" + str(id)
		mi.mesh = malha
		mi.material_override = _mat_cor()
		mi.position = p
		add_child(mi)
		_caixa_colisao(Vector3(0.8, 1.8, 0.8), p + Vector3(0, 0.9, 0))
	_contagem["npc"] = npcs.size()


# ---------------------------------------------------------------- grama

func _malha_tufo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 5:
		var ang := TAU * b / 5.0 + _rng.randf_range(-0.4, 0.4)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var lado := Vector3(-dir.z, 0, dir.x)
		var alt := _rng.randf_range(0.3, 0.5)
		var larg := _rng.randf_range(0.065, 0.095)
		var incl := _rng.randf_range(0.1, 0.22)
		var pontos: Array = []
		for s in 3:
			var t := s / 2.0
			var centro := dir * 0.04 + dir * incl * t * t + Vector3(0, alt * t, 0)
			var wl := larg * (1.0 - t * 0.85)
			pontos.append([centro - lado * wl, centro + lado * wl, t])
		var n := dir.cross(lado).normalized()
		for s in 2:
			var a: Array = pontos[s]
			var c: Array = pontos[s + 1]
			for v in [[a[0], 0.0, a[2]], [a[1], 1.0, a[2]], [c[0], 0.0, c[2]], [a[1], 1.0, a[2]], [c[1], 1.0, c[2]], [c[0], 0.0, c[2]]]:
				st.set_normal(n)
				st.set_uv(Vector2(v[1], v[2]))
				st.add_vertex(v[0])
	return st.commit()


func _criar_grama() -> void:
	if mascara.is_empty():
		return
	_mat_grama = ShaderMaterial.new()
	_mat_grama.shader = SHADER_GRAMA
	var tufo := _malha_tufo()
	var raiz := Node3D.new()
	raiz.name = "Grama"
	add_child(raiz)
	var w := int(_tam.x)
	var nbx := int(ceil(_tam.x / BLOCO_GRAMA))
	var nbz := int(ceil(_tam.y / BLOCO_GRAMA))
	var por_bloco := int(BLOCO_GRAMA * BLOCO_GRAMA * GRAMA_POR_M2)
	var blocos := 0
	for bx in nbx:
		for bz in nbz:
			var origem := Vector2(bx * BLOCO_GRAMA, bz * BLOCO_GRAMA)
			var ts: Array = []
			for k in por_bloco:
				var p := origem + Vector2(_rng.randf() * BLOCO_GRAMA, _rng.randf() * BLOCO_GRAMA)
				if p.x >= _tam.x or p.y >= _tam.y:
					continue
				if _classe(p) != Mapa2DDados.GRAMA or _bloqueado[int(p.y) * w + int(p.x)] == 1:
					continue
				# afasta da beira da rua (a borda da mascara tem ruido no shader)
				if _classe(p + Vector2(0.35, 0)) != Mapa2DDados.GRAMA or _classe(p - Vector2(0.35, 0)) != Mapa2DDados.GRAMA \
						or _classe(p + Vector2(0, 0.35)) != Mapa2DDados.GRAMA or _classe(p - Vector2(0, 0.35)) != Mapa2DDados.GRAMA:
					continue
				var esc := _rng.randf_range(0.75, 1.3)
				var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(esc, esc * _rng.randf_range(0.85, 1.2), esc))
				ts.append(Transform3D(b, Vector3(p.x, 0.0, p.y)))
			if ts.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = tufo
			mm.instance_count = ts.size()
			for k in ts.size():
				mm.set_instance_transform(k, ts[k])
				var v := _rng.randf_range(0.86, 1.1)
				mm.set_instance_color(k, Color(v * _rng.randf_range(0.95, 1.05), v, v * _rng.randf_range(0.9, 1.05)))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = _mat_grama
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 55.0
			raiz.add_child(mmi)
			_n_tufos += ts.size()
			blocos += 1
	print("[eldoria_3d] grama: %d tufos em %d blocos de %.0f m" % [_n_tufos, blocos, BLOCO_GRAMA])


# ---------------------------------------------------------------- hud

func _criar_hud() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_veu = ColorRect.new()
	_veu.name = "BrilhoPortal"
	_veu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veu.color = Color(1, 1, 1, 0)
	camada.add_child(_veu)
	_rotulo_fps = Label.new()
	_rotulo_fps.position = Vector2(12, 8)
	_rotulo_fps.add_theme_font_size_override("font_size", 16)
	_rotulo_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_rotulo_fps.add_theme_constant_override("outline_size", 4)
	camada.add_child(_rotulo_fps)
	_rotulo_info = Label.new()
	_rotulo_info.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rotulo_info.position = Vector2(-260, 8)
	_rotulo_info.size = Vector2(520, 24)
	_rotulo_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo_info.add_theme_font_size_override("font_size", 18)
	_rotulo_info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_rotulo_info.add_theme_constant_override("outline_size", 5)
	camada.add_child(_rotulo_info)


func _classe(p: Vector2) -> int:
	return _cls[clampi(int(p.y / _ct), 0, _ch - 1) * _cw + clampi(int(p.x / _ct), 0, _cw - 1)]


func _soma(d: Dictionary) -> int:
	var s := 0
	for k in d:
		if k != "npc":
			s += int(d[k])
	return s
