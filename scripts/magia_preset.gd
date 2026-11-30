extends Resource
class_name MagiaPreset

## Uma variacao do efeito de magia (assets/shaders/magia.gdshader): so cor, velocidade e forma.
## Salve como .tres em assets/magias/ e use com MagiaEfeito.explosao/aura/tornado.

enum Ruido { SUAVE, CELULAS, FUMACA }

@export var nome := "Magia"
@export var cor := Color(1.0, 0.4, 0.1, 1.0)
@export var cor_borda := Color(1.0, 0.9, 0.4, 1.0)
@export var velocidade := 1.0
@export var rotacao := 0.3
@export var torcao := 0.6
@export_range(0.0, 1.5, 0.01) var distorcao := 0.2
@export var escala_ruido := Vector2(2.0, 1.0)
@export_range(0.0, 1.0, 0.01) var limiar := 0.45
@export_range(0.0, 0.5, 0.01) var largura_borda := 0.12
@export_range(0.5, 3.0, 0.05) var brilho := 1.4
@export_range(0.0, 0.9, 0.01) var raio_interno := 0.0
@export_range(0.0, 256.0, 1.0) var pixels := 64.0
@export var tipo_ruido: Ruido = Ruido.SUAVE
@export_range(0.5, 12.0, 0.1) var frequencia_ruido := 3.0
@export_range(0.1, 5.0, 0.05) var duracao := 0.6
## Textura de ruido propria (opcional). Sem ela, o jogo gera uma NoiseTexture2D pelo tipo_ruido.
@export var ruido: Texture2D

static var _ruidos := {}


func textura_ruido() -> Texture2D:
	if ruido != null:
		return ruido
	var chave := "%d|%.2f" % [tipo_ruido, frequencia_ruido]
	if not _ruidos.has(chave):
		var fn := FastNoiseLite.new()
		fn.seed = 7
		match tipo_ruido:
			Ruido.CELULAS:
				fn.noise_type = FastNoiseLite.TYPE_CELLULAR
				fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			Ruido.FUMACA:
				fn.noise_type = FastNoiseLite.TYPE_SIMPLEX
				fn.fractal_type = FastNoiseLite.FRACTAL_FBM
				fn.fractal_octaves = 4
			_:
				fn.noise_type = FastNoiseLite.TYPE_PERLIN
				fn.fractal_type = FastNoiseLite.FRACTAL_FBM
				fn.fractal_octaves = 3
		fn.frequency = frequencia_ruido / 128.0
		var tex := NoiseTexture2D.new()
		tex.width = 128
		tex.height = 128
		tex.seamless = true
		tex.normalize = true
		tex.noise = fn
		_ruidos[chave] = tex
	return _ruidos[chave]


func aplicar(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("ruido", textura_ruido())
	mat.set_shader_parameter("cor", cor)
	mat.set_shader_parameter("cor_borda", cor_borda)
	mat.set_shader_parameter("velocidade", velocidade)
	mat.set_shader_parameter("rotacao", rotacao)
	mat.set_shader_parameter("torcao", torcao)
	mat.set_shader_parameter("distorcao", distorcao)
	mat.set_shader_parameter("escala_ruido", escala_ruido)
	mat.set_shader_parameter("limiar", limiar)
	mat.set_shader_parameter("largura_borda", largura_borda)
	mat.set_shader_parameter("brilho", brilho)
	mat.set_shader_parameter("raio_interno", raio_interno)
	mat.set_shader_parameter("pixels", pixels)
