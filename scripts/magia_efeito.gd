extends Sprite2D
class_name MagiaEfeito

## Efeito de magia com o shader unico + um MagiaPreset (fogo, gelo, veneno, vento, raio...).
##   MagiaEfeito.explosao(world, pos, preset, raio)          abre do centro e some
##   MagiaEfeito.tornado(world, pos, preset, raio, duracao)  coluna girando que anda junto do ponto
##   MagiaEfeito.aura(no, preset, raio)                      fica em volta de um personagem ate parar()
## Presets prontos: MagiaEfeito.preset("fogo") le assets/magias/fogo.tres.

const SHADER := preload("res://assets/shaders/magia.gdshader")
const PASTA := "res://assets/magias/"
static var _base: Texture2D
static var _cache := {}

var _mat: ShaderMaterial


static func preset(nome: String) -> MagiaPreset:
	if not _cache.has(nome):
		var caminho := PASTA + nome + ".tres"
		_cache[nome] = load(caminho) as MagiaPreset if ResourceLoader.exists(caminho) else null
	return _cache[nome]


static func _textura_base() -> Texture2D:
	if _base == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_base = ImageTexture.create_from_image(img)
	return _base


static func _novo(p: MagiaPreset, raio: float) -> MagiaEfeito:
	var e := MagiaEfeito.new()
	e.texture = _textura_base()
	e.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	e._mat = ShaderMaterial.new()
	e._mat.shader = SHADER
	p.aplicar(e._mat)
	e.material = e._mat
	e.scale = Vector2.ONE * (raio * 2.0 / 64.0)
	e.z_as_relative = false
	e.z_index = 1500
	return e


static func explosao(world: Node, pos: Vector2, p: MagiaPreset, raio: float) -> MagiaEfeito:
	if world == null or p == null or not world.is_inside_tree():
		return null
	var e := _novo(p, raio)
	world.add_child(e)
	e.global_position = pos
	e._mat.set_shader_parameter("progresso", 0.15)
	var tw := e.create_tween()
	tw.tween_method(func(v: float) -> void: e._mat.set_shader_parameter("progresso", v), 0.15, 1.0, p.duracao * 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: e._mat.set_shader_parameter("sumir", v), 0.0, 1.0, p.duracao * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(e.queue_free)
	return e


static func tornado(world: Node, pos: Vector2, p: MagiaPreset, raio: float, duracao: float = 1.2) -> MagiaEfeito:
	if world == null or p == null or not world.is_inside_tree():
		return null
	var e := _novo(p, raio)
	e.scale = Vector2(raio * 1.6 / 64.0, raio * 2.8 / 64.0)  # coluna mais alta que larga
	e._mat.set_shader_parameter("forma", 1)
	e._mat.set_shader_parameter("rotacao", p.rotacao + 0.9)
	world.add_child(e)
	e.global_position = pos + Vector2(0, -raio * 1.1)
	e._mat.set_shader_parameter("sumir", 1.0)
	var tw := e.create_tween()
	tw.tween_method(func(v: float) -> void: e._mat.set_shader_parameter("sumir", v), 1.0, 0.0, 0.18)
	tw.tween_interval(maxf(0.1, duracao - 0.5))
	tw.tween_method(func(v: float) -> void: e._mat.set_shader_parameter("sumir", v), 0.0, 1.0, 0.32)
	tw.tween_callback(e.queue_free)
	return e


static func aura(no: Node2D, p: MagiaPreset, raio: float) -> MagiaEfeito:
	if no == null or p == null:
		return null
	var e := _novo(p, raio)
	e._mat.set_shader_parameter("raio_interno", maxf(p.raio_interno, 0.45))
	e.z_as_relative = true
	e.z_index = -1
	e.position = Vector2(0, -16)
	no.add_child(e)
	return e


func parar() -> void:
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("sumir", v), 0.0, 1.0, 0.3)
	tw.tween_callback(queue_free)
