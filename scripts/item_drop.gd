extends Area2D
class_name ItemDrop

var item_name := ""
var amount := 1
var is_coin := false
var life_time := 0.0
var collect_delay := 0.18

@onready var label: Label = $Label
@onready var sprite: Sprite2D = $Sprite2D
@onready var accent_sprite: Sprite2D = get_node_or_null("AccentSprite2D") as Sprite2D

func _ready() -> void:
	add_to_group("drops")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 0
	if accent_sprite != null:
		accent_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		accent_sprite.z_index = 1
	label.z_index = 2
	# rotulo legivel sobre a areia (ciclo 4): contorno escuro grosso e fonte um pouco maior
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04, 0.95))
	_criar_sombra()

func _process(delta: float) -> void:
	life_time += delta
	_atualizar_sombra()

# Sombra de contato fria (a mesma do heroi e dos monstros, Enemy.textura_sombra), no z absoluto
# das sombras: no pulinho do drop ela encolhe e clareia com a altura do desenho.
const SOMBRA_ESCALA := Vector2(0.42, 0.42)
var _sombra: Sprite2D

func _criar_sombra() -> void:
	var tex := Enemy.textura_sombra()
	if tex == null:
		return
	_sombra = Sprite2D.new()
	_sombra.name = "SombraDrop"
	_sombra.texture = tex
	_sombra.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sombra.position = Vector2(0, 14)
	_sombra.scale = SOMBRA_ESCALA
	_sombra.z_as_relative = false
	_sombra.z_index = Enemy.SOMBRA_Z
	add_child(_sombra)

func _atualizar_sombra() -> void:
	if _sombra == null or sprite == null:
		return
	var altura := 0.0
	if _pulo_tween != null and _pulo_tween.is_valid():
		altura = maxf(0.0, float(get_meta("pulo_base_y", sprite.position.y)) - sprite.position.y)
	var k := clampf(altura / 26.0, 0.0, 1.0)
	_sombra.scale = SOMBRA_ESCALA * (1.0 - 0.35 * k)
	_sombra.modulate.a = 1.0 - 0.55 * k

func setup(name_value: String, amount_value: int = 1) -> void:
	item_name = name_value
	amount = amount_value
	is_coin = false
	label.text = "%s x%d" % [item_name, amount]
	_apply_visual_profile(item_name)
	_pular.call_deferred()

func setup_coin(amount_value: int) -> void:
	item_name = "Moedas"
	amount = amount_value
	is_coin = true
	label.text = "%d ouro" % amount
	if accent_sprite != null:
		accent_sprite.visible = false
	sprite.texture = load("res://assets/sprites/drop_coin.png")
	sprite.scale = Vector2(2.0, 2.0)
	sprite.position = Vector2.ZERO
	sprite.z_index = 0
	label.position = Vector2(-55.0, -34.0)
	_pular.call_deferred()

# Pulinho do drop ao cair (so o desenho: a posicao do no e o collect_delay nao mudam).
# Sobe 26 px, desce, quica 6 px e achata no pouso; o nome so aparece depois de pousar.
# Desligado no celular fraco (qualidade Baixa) ou com o HitFeedback desligado.
var _pulo_tween: Tween

func _pular() -> void:
	if not is_inside_tree() or bool(get_meta("manual_collect", false)):
		return  # coletavel do mapa (erva, minerio) ja esta no chao
	if not HitFeedback.ativo or Atmosfera.qualidade == Atmosfera.Qualidade.BAIXA:
		return
	if _pulo_tween != null and _pulo_tween.is_valid():
		_pulo_tween.kill()
	var alvos: Array[Sprite2D] = [sprite]
	if accent_sprite != null and accent_sprite.visible:
		alvos.append(accent_sprite)
	var base_y: Array[float] = []
	var base_s: Array[Vector2] = []
	for s in alvos:
		base_y.append(s.position.y)
		base_s.append(s.scale)
	set_meta("pulo_base_y", base_y[0])
	label.visible = false
	_pulo_tween = create_tween()
	var etapas := [[-26.0, 0.16, Tween.EASE_OUT], [0.0, 0.18, Tween.EASE_IN], [-6.0, 0.05, Tween.EASE_OUT], [0.0, 0.05, Tween.EASE_IN]]
	for etapa in etapas:
		for i in alvos.size():
			var t := _pulo_tween.parallel() if i > 0 else _pulo_tween
			t.tween_property(alvos[i], "position:y", base_y[i] + float(etapa[0]), float(etapa[1])).set_trans(Tween.TRANS_QUAD).set_ease(etapa[2])
	# pouso: achata e volta
	for i in alvos.size():
		alvos[i].scale = base_s[i]
	for i in alvos.size():
		var t := _pulo_tween.parallel() if i > 0 else _pulo_tween
		t.tween_property(alvos[i], "scale", base_s[i] * Vector2(1.18, 0.82), 0.04)
	for i in alvos.size():
		var t := _pulo_tween.parallel() if i > 0 else _pulo_tween
		t.tween_property(alvos[i], "scale", base_s[i], 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulo_tween.tween_callback(func() -> void: label.visible = true)

func can_auto_collect() -> bool:
	return life_time >= collect_delay

func _apply_visual_profile(name_value: String) -> void:
	var profile := _visual_profile_for(name_value)
	var base_path := str(profile.get("base", _sprite_path(name_value)))
	var accent_path := str(profile.get("accent", ""))
	var scale := float(profile.get("scale", 2.0))
	var accent_scale := float(profile.get("accent_scale", scale))
	var accent_offset := profile.get("accent_offset", Vector2.ZERO) as Vector2
	var label_offset := profile.get("label_offset", Vector2(-55.0, -34.0)) as Vector2
	var base_offset := profile.get("base_offset", Vector2.ZERO) as Vector2

	sprite.texture = load(base_path)
	# icone proprio (128 px) diminui no chao: filtro suave em vez de pixel duro
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if base_path.begins_with(PASTA_ICONES_PROPRIOS) else CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(scale, scale)
	sprite.position = base_offset
	sprite.visible = true

	if accent_sprite != null:
		if accent_path.is_empty():
			accent_sprite.visible = false
		else:
			accent_sprite.texture = load(accent_path)
			accent_sprite.scale = Vector2(accent_scale, accent_scale)
			accent_sprite.position = accent_offset
			accent_sprite.visible = true

	label.position = label_offset

# Itens com arte propria (data/items.json -> "icon" em assets/items/icones/) caem no chao com o proprio icone.
const PASTA_ICONES_PROPRIOS := "res://assets/items/icones/"
static var _icones_proprios: Dictionary = {}
static var _icones_carregados := false

static func _icone_proprio(name_value: String) -> String:
	if not _icones_carregados:
		_icones_carregados = true
		var itens := ItemDatabase.load_json("res://data/items.json")
		for nome in itens.keys():
			var info = itens[nome]
			if typeof(info) == TYPE_DICTIONARY:
				var icone := str(info.get("icon", ""))
				if icone.begins_with(PASTA_ICONES_PROPRIOS) and ResourceLoader.exists(icone):
					_icones_proprios[str(nome)] = icone
	return str(_icones_proprios.get(ItemDatabase.nome_base(name_value), ""))

func _visual_profile_for(name_value: String) -> Dictionary:
	var proprio := _icone_proprio(name_value)
	if not proprio.is_empty():
		# icones de 128 px: ~55 px no chao, do tamanho dos coletaveis
		return {"base": proprio, "scale": 0.43, "label_offset": Vector2(-66.0, -46.0)}
	var lower := name_value.to_lower()
	var harvest_path := _harvest_sprite_path(lower)
	if not harvest_path.is_empty():
		return {
			"base": harvest_path,
			"scale": 2.15,
			"label_offset": Vector2(-66.0, -42.0)
		}
	if _is_forest_plant(lower):
		if lower.contains("flor") or lower.contains("flower"):
			return {
				"base": "res://assets/sprites/decor_flower_patch.png",
				"accent": "res://assets/sprites/decor_grass_tuft.png",
				"scale": 2.65,
				"accent_scale": 1.15,
				"accent_offset": Vector2(0.0, 4.0),
				"label_offset": Vector2(-66.0, -42.0)
			}
		if lower.contains("cogum") or lower.contains("fung") or lower.contains("mush"):
			return {
				"base": "res://assets/sprites/decor_leaf_patch.png",
				"accent": "res://assets/sprites/decor_flower_patch.png",
				"scale": 2.55,
				"accent_scale": 1.0,
				"accent_offset": Vector2(3.0, -1.0),
				"label_offset": Vector2(-66.0, -42.0)
			}
		if lower.contains("erva") or lower.contains("raiz") or lower.contains("broto") or lower.contains("semente"):
			return {
				"base": "res://assets/sprites/decor_leaf_patch.png",
				"accent": "res://assets/sprites/decor_grass_tuft.png",
				"scale": 2.45,
				"accent_scale": 1.08,
				"accent_offset": Vector2(2.0, 1.0),
				"label_offset": Vector2(-66.0, -42.0)
			}
		return {
			"base": "res://assets/sprites/decor_bush.png",
			"accent": "res://assets/sprites/decor_flower_patch.png",
			"scale": 2.55,
			"accent_scale": 1.0,
			"accent_offset": Vector2(0.0, 2.0),
			"label_offset": Vector2(-66.0, -42.0)
		}
	return {}

func _is_forest_plant(lower: String) -> bool:
	return (
		lower.contains("erva")
		or lower.contains("folha")
		or lower.contains("flor")
		or lower.contains("planta")
		or lower.contains("raiz")
		or lower.contains("broto")
		or lower.contains("semente")
		or lower.contains("cogum")
		or lower.contains("fung")
		or lower.contains("musgo")
	)

func _harvest_sprite_path(lower: String) -> String:
	if lower.contains("erva curativa") or lower.contains("folha da floresta"):
		return "res://assets/sprites/harvest/harvest_erva_curativa.png"
	if lower.contains("erva vermelha"):
		return "res://assets/sprites/harvest/harvest_erva_vermelha.png"
	if lower.contains("erva especial"):
		return "res://assets/sprites/harvest/harvest_erva_especial.png"
	if lower.contains("erva de caverna"):
		return "res://assets/sprites/harvest/harvest_erva_caverna.png"
	if lower.contains("flor medicinal"):
		return "res://assets/sprites/harvest/harvest_flor_medicinal.png"
	if lower.contains("planta rara"):
		return "res://assets/sprites/harvest/harvest_planta_rara.png"
	if lower.contains("cogumelo"):
		return "res://assets/sprites/harvest/harvest_cogumelo.png"
	if lower.contains("fungo luminoso"):
		return "res://assets/sprites/harvest/harvest_fungo_luminoso.png"
	if lower.contains("musgo medicinal"):
		return "res://assets/sprites/harvest/harvest_musgo_medicinal.png"
	if lower.contains("minerio bruto"):
		return "res://assets/sprites/harvest/harvest_minerio_bruto.png"
	if lower.contains("cristal azul"):
		return "res://assets/sprites/harvest/harvest_cristal_azul.png"
	if lower.contains("cristal roxo"):
		return "res://assets/sprites/harvest/harvest_cristal_roxo.png"
	if lower.contains("cristal arcano"):
		return "res://assets/sprites/harvest/harvest_cristal_arcano.png"
	if lower.contains("essencia arcana"):
		return "res://assets/sprites/harvest/harvest_essencia_arcana.png"
	if lower.contains("po mistico"):
		return "res://assets/sprites/harvest/harvest_po_mistico.png"
	if lower.contains("fragmento de cristal"):
		return "res://assets/sprites/harvest/harvest_fragmento_cristal.png"
	return ""

func _sprite_path(name_value: String) -> String:
	var lower := name_value.to_lower()
	var harvest_path := _harvest_sprite_path(lower)
	if not harvest_path.is_empty():
		return harvest_path
	if lower.contains("moeda") or lower.contains("ouro"):
		return "res://assets/sprites/drop_coin.png"
	if lower.contains("pocao"):
		return "res://assets/sprites/drop_potion.png"
	if lower.contains("rubi") or lower.contains("safira") or lower.contains("esmeralda"):
		return "res://assets/sprites/drop_gem.png"
	if lower.contains("erva") or lower.contains("folha") or lower.contains("flor"):
		if lower.contains("vermelha") or lower.contains("curativa"):
			return "res://assets/sprites/decor_flower_patch.png"
		return "res://assets/sprites/decor_leaf_patch.png"
	if lower.contains("capuz") or lower.contains("peitoral") or lower.contains("luvas") or lower.contains("botas"):
		return "res://assets/sprites/drop_bag.png"
	if lower.contains("ferro"):
		return "res://assets/sprites/drop_ore.png"
	if lower.contains("madeira"):
		return "res://assets/sprites/drop_wood.png"
	return "res://assets/sprites/drop_material.png"
