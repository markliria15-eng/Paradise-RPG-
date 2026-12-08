extends Node2D
class_name AnimalSistemico
## Animal da cidade (sistema sistemico, Bloco 2): gato e galinha com IA de utilidade simples.
## Nada aqui e especifico de "gato bebado": ele tem sede, bebe o liquido mais perto, suja as
## patas, lambe as patas e a dose depende do tamanho do corpo (massa). O resto acontece sozinho.

const PASTA := "res://assets/sprites/animais/%s/%s_%d.png"
const QUADROS := {
	"gato": {"andar": 4, "correr": 4, "parado": 1, "sentado": 1, "lamber": 2, "dormir": 2, "bebado": 2},
	"galinha": {"andar": 4, "correr": 4, "parado": 1, "ciscar": 2, "beber": 1, "dormir": 2, "bebado": 2},
}
const FPS := {"andar": 8.0, "correr": 12.0, "parado": 1.0, "sentado": 1.0, "lamber": 3.0, "dormir": 1.2,
	"bebado": 2.5, "ciscar": 3.0, "beber": 1.0}
const LIQUIDOS_DE_BEBER := ["agua", "vinho", "veneno"]

var tipo := "gato"
var casa := Vector2.ZERO
var raio_casa := 260.0
var vida_max := 30
var vida := 30
var massa := 0.4  # fator de massa do corpo (ChatGPT, 2.2): gato 0,4 / galinha 0,3
var velocidade := 55.0
var in_safe_zone := false
## necessidades 0..1
var sede := 0.3
var sono := 0.2
var acao := "vagar"

var _alvo := Vector2.INF
var _t_acao := 0.0
var _anim := "parado"
var _quadro := 0.0
var _sprite: Sprite2D
var _tex := {}
var _main: Node
var _desvio := 0.0
var _t_desvio := 0.0
var _estava_bebado := false
var _fuga_de := Vector2.INF
var _ultimo := Vector2.ZERO
var _travado := 0.0
var _t_procura := 0.0

func configurar(novo_tipo: String, pos: Vector2, main: Node) -> void:
	tipo = novo_tipo
	casa = pos
	global_position = pos
	_main = main
	if tipo == "galinha":
		massa = 0.3
		velocidade = 45.0
		vida_max = 15
		raio_casa = 200.0
	vida = vida_max
	sede = randf_range(0.1, 0.5)
	sono = randf_range(0.0, 0.4)

func _ready() -> void:
	add_to_group("animais")
	var sombra := Sprite2D.new()  # sombra simples no chao
	sombra.texture = _textura_sombra()
	sombra.modulate = Color(0, 0, 0, 0.28)
	sombra.scale = Vector2(0.9, 0.45) if tipo == "gato" else Vector2(0.6, 0.35)
	sombra.z_index = -1
	add_child(sombra)
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.scale = Vector2(0.5, 0.5)
	add_child(_sprite)
	for anim in QUADROS[tipo]:
		var lista: Array[Texture2D] = []
		for i in int(QUADROS[tipo][anim]):
			var tex: Texture2D = load(PASTA % [tipo, anim, i + 1])
			if tex != null:
				lista.append(tex)
		_tex[anim] = lista
	_mostrar("parado", 0.0)
	if Clima.has_signal("relampago_caiu"):
		Clima.relampago_caiu.connect(_trovao)

func _textura_sombra() -> Texture2D:
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 64
	g.height = 64
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr
	return g

# ------------------------------------------------------------------ interface com o Sistemico
func receive_damage(n: int) -> void:
	vida = maxi(1, vida - n)  # animal da cidade nao morre: foge e se recupera
	Sistemico.remover(self, "adormecido")
	_assustar(global_position + Vector2(randf_range(-1, 1), randf_range(-1, 1)))

func apply_stun(_dur: float) -> void:
	_alvo = Vector2.INF

func _trovao() -> void:
	if randf() < 0.6:
		Sistemico.remover(self, "adormecido")  # R64
		_assustar(global_position + Vector2(randf_range(-40, 40), -60))  # R65

func _assustar(de: Vector2) -> void:
	Sistemico.aplicar(self, "assustado")
	_fuga_de = de
	acao = "fugir"
	_alvo = Vector2.INF

# ------------------------------------------------------------------ IA
func _process(delta: float) -> void:
	if _main == null or not is_instance_valid(_main) or not Sistemico.ativo:
		return
	in_safe_zone = bool(_main.call("_is_point_in_safe_zone", global_position)) if _main.has_method("_is_point_in_safe_zone") else false
	var noite := DayNightCycle.hora >= 21.0 or DayNightCycle.hora < 5.0 if "hora" in DayNightCycle else false
	sede = minf(1.0, sede + delta / 150.0)
	if acao != "dormir":
		sono = minf(1.0, sono + delta / (160.0 if noite else 320.0))
	_t_acao -= delta
	_t_desvio -= delta
	vida = mini(vida_max, vida + (1 if randf() < delta * 0.2 else 0))
	_perigos()
	_estado_bebado()
	match acao:
		"fugir":
			_fazer_fugir(delta)
		"beber":
			_fazer_beber(delta)
		"lamber":
			_mostrar("lamber" if tipo == "gato" else "ciscar", delta)
			if _t_acao <= 0.0:
				_lamber_patas()
				acao = "vagar"
		"dormir":
			_mostrar("dormir", delta)
			sono = maxf(0.0, sono - delta / 20.0)
			if sono <= 0.05 and not Sistemico.tem(self, "adormecido"):
				acao = "vagar"
		"descansar":
			_mostrar("sentado" if tipo == "gato" else "ciscar", delta)
			if _t_acao <= 0.0:
				acao = "vagar"
		_:
			_decidir(delta)
	z_index = clampi(int(global_position.y), -1024, 1024)

## Utilidade: o que e mais urgente agora.
func _decidir(delta: float) -> void:
	if Sistemico.tem(self, "sonolento") or (sono > 0.85 and not Sistemico.tem(self, "embriagado")):
		acao = "dormir"
		Sistemico.aplicar(self, "adormecido")  # R63
		return
	_t_procura -= delta
	if sede > 0.65 and _t_procura <= 0.0:
		_t_procura = 2.0  # procura de novo a cada 2 s enquanto vaga
		var agua := _liquido_mais_perto()
		if agua != Vector2.INF:
			acao = "beber"
			_alvo = agua
			_t_acao = 12.0  # desiste se nao chegar
			return
	var f: Dictionary = Sistemico.fichas.get(get_instance_id(), {})
	var pes: Dictionary = f.get("pes", {})
	if tipo == "gato" and float(pes.get("q", 0.0)) >= 2.0 and randf() < delta * 0.4:
		acao = "lamber"  # R34: gato limpa as patas sujas
		_t_acao = 3.0
		return
	_vagar(delta)

func _vagar(delta: float) -> void:
	if _alvo == Vector2.INF:
		if _t_acao > 0.0:
			_mostrar("bebado" if Sistemico.tem(self, "embriagado") else "parado", delta)
			return
		if randf() < 0.35 and not Sistemico.tem(self, "embriagado"):
			acao = "descansar"
			_t_acao = randf_range(3.0, 7.0)
			return
		var ang := randf() * TAU
		_alvo = casa + Vector2(cos(ang), sin(ang)) * randf_range(30.0, raio_casa)
	if _andar_ate(_alvo, velocidade, delta):
		_alvo = Vector2.INF
		_t_acao = randf_range(1.5, 4.0)

func _fazer_beber(delta: float) -> void:
	if _alvo == Vector2.INF or _t_acao <= 0.0:
		acao = "vagar"
		_alvo = Vector2.INF
		return
	var c: Vector2i = Sistemico.cel(_alvo)
	if not (Sistemico.tipo_em(c) in LIQUIDOS_DE_BEBER):
		acao = "vagar"  # secou ou sumiu
		_alvo = Vector2.INF
		return
	if global_position.distance_to(_alvo) > 16.0:  # entra na poca para beber (e suja as patas)
		if not _andar_ate(_alvo, velocidade, delta, 12.0):
			return
	# chegou: bebe por 3 s
	if _t_acao > 3.0:
		_t_acao = 3.0
	_mostrar("lamber" if tipo == "gato" else "beber", delta)
	if _t_acao <= 0.05:
		var liquido := Sistemico.tipo_em(c)
		Sistemico.ingerir(self, liquido, 10.0)  # R36 / R37 / R60
		Sistemico.gastar_poca(c, 10.0)  # o que foi bebido sai da poca
		if liquido == "agua" or liquido == "vinho":
			sede = 0.0
		acao = "vagar"
		_alvo = Vector2.INF

func _lamber_patas() -> void:
	var f: Dictionary = Sistemico.fichas.get(get_instance_id(), {})
	var pes: Dictionary = f.get("pes", {})
	var q := minf(5.0, float(pes.get("q", 0.0)))
	if q <= 0.0:
		return
	pes["q"] = float(pes["q"]) - q  # R35: o que sai das patas vai para a boca
	Sistemico.ingerir(self, str(pes.get("sub", "")), q)

func _fazer_fugir(delta: float) -> void:
	if not Sistemico.tem(self, "assustado"):
		acao = "vagar"
		_alvo = Vector2.INF
		return
	if _alvo == Vector2.INF:
		var dir := (global_position - _fuga_de).normalized() if _fuga_de != Vector2.INF else Vector2.RIGHT.rotated(randf() * TAU)
		_alvo = global_position + dir.rotated(randf_range(-0.5, 0.5)) * 220.0
	if _andar_ate(_alvo, velocidade * 1.9, delta, 12.0, "correr"):
		_alvo = Vector2.INF

func _perigos() -> void:
	if acao == "fugir":
		return
	# R65: fogo perto assusta (e acorda)
	var c0: Vector2i = Sistemico.cel(global_position)
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			if Sistemico.tipo_em(c0 + Vector2i(dx, dy)) == "fogo":
				Sistemico.remover(self, "adormecido")
				_assustar(Sistemico.centro(c0 + Vector2i(dx, dy)))
				return
	# galinha foge de gente chegando perto; gato so quando alguem vem bem em cima dele
	var p: Variant = _main.get("player")
	if p is Node2D and is_instance_valid(p):
		var d := (p as Node2D).global_position.distance_to(global_position)
		var limite := 85.0 if tipo == "galinha" else 45.0
		# so foge de quem vem na direcao dele; gente parada nao assusta
		var vel: Vector2 = (p as CharacterBody2D).velocity if p is CharacterBody2D else Vector2.ZERO
		var vindo := vel.length() > 30.0 and vel.dot(global_position - (p as Node2D).global_position) > 0.0
		if d < limite and vindo and acao != "dormir":
			_assustar((p as Node2D).global_position)
		elif d < 30.0 and acao == "dormir" and randf() < 0.02:
			Sistemico.remover(self, "adormecido")  # R64: barulho perto acorda
			acao = "vagar"

func _estado_bebado() -> void:
	var bebado := Sistemico.tem(self, "embriagado")
	if _estava_bebado and not bebado:
		Sistemico.aplicar(self, "sonolento")  # R62: depois da bebedeira vem o sono
	_estava_bebado = bebado
	if bebado and _t_desvio <= 0.0:
		_t_desvio = 2.0
		_desvio = randf_range(-1.0, 1.0)  # R61: muda o rumo a cada 2 s

func _liquido_mais_perto() -> Vector2:
	var c0: Vector2i = Sistemico.cel(global_position)
	var melhor := Vector2.INF
	var md := INF
	for dy in range(-12, 13):
		for dx in range(-12, 13):
			var c := c0 + Vector2i(dx, dy)
			if Sistemico.tipo_em(c) in LIQUIDOS_DE_BEBER:
				var d := float(dx * dx + dy * dy)
				if d < md:
					md = d
					melhor = Sistemico.centro(c)
	return melhor

## Anda ate o ponto; devolve true quando chega (ou quando trava).
func _andar_ate(alvo: Vector2, vel: float, delta: float, perto: float = 10.0, anim: String = "andar") -> bool:
	var falta := alvo - global_position
	if falta.length() <= perto:
		return true
	var dir := falta.normalized()
	if Sistemico.tem(self, "embriagado"):
		dir = dir.rotated(_desvio)
		anim = "bebado" if anim == "andar" else anim
	var passo := dir * vel * Sistemico.fator_velocidade(self) * delta
	var proximo := global_position + passo
	var bloqueado := bool(_main.call("_is_point_blocked", proximo)) if _main.has_method("_is_point_blocked") else false
	if bloqueado or Sistemico.material(Sistemico.cel(proximo)) == Sistemico.Mat.AGUA:
		_travado += delta
		if _travado > 0.6:
			_travado = 0.0
			return true  # escolhe outro destino
		_mostrar("parado", delta)
		return false
	_travado = 0.0
	global_position = proximo
	if absf(dir.x) > 0.15:
		_sprite.flip_h = dir.x > 0.0  # desenho olha para a esquerda
	_mostrar(anim, delta)
	return false

func _mostrar(anim: String, delta: float) -> void:
	if not _tex.has(anim) or (_tex[anim] as Array).is_empty():
		anim = "parado"
	if anim != _anim:
		_anim = anim
		_quadro = 0.0
	_quadro += delta * float(FPS.get(anim, 4.0))
	var lista: Array = _tex[anim]
	var tex: Texture2D = lista[int(_quadro) % lista.size()]
	_sprite.texture = tex
	var tam := tex.get_size() * _sprite.scale
	_sprite.position = Vector2(-tam.x * 0.5, -tam.y + 4.0)  # pes na origem
