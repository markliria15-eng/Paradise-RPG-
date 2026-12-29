extends Node2D
# Desenho de um efeito de golpe (usado por GolpeFx). Tudo em codigo: sem imagens.
# tipo: "arco" (rastro da arma), "anel" (golpe em area), "estrela" (impacto), "marca" (chao)

var tipo := "arco"
var cor := Color.WHITE
var raio := 70.0
var abertura := deg_to_rad(150.0)
var espessura := 20.0
var angulo := 0.0
var sentido := 1.0     # -1 varre ao contrario (soco com o outro braco)
var t := 0.0            # progresso do varrido (arco) / da expansao (anel/estrela) 0..1
var alfa := 1.0
var semente := 0

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	match tipo:
		"arco":
			_arco()
		"anel":
			_anel()
		"estrela":
			_estrela()
		"marca":
			_marca()

# Meia-lua grossa: cresce do comeco ao fim do golpe e fica inteira enquanto some.
# Grossa no meio e na frente, fina na cauda; nucleo claro + brilho largo por baixo.
func _arco() -> void:
	var fim := -abertura * 0.5 + abertura * t
	var ini := -abertura * 0.5
	if fim - ini < 0.02:
		return
	for camada in [[1.8, 0.30], [1.0, 0.85], [0.4, 1.0]]:
		var largura: float = espessura * float(camada[0])
		var forca: float = float(camada[1])
		var passos := 28
		var pts := PackedVector2Array()
		var cs := PackedColorArray()
		var dentro := PackedVector2Array()
		var cs_d := PackedColorArray()
		for i in passos + 1:
			var s := float(i) / passos
			var a := angulo + lerpf(ini, fim, s) * sentido
			var grosso := largura * (0.12 + 0.88 * pow(sin(s * PI * 0.5), 1.4))
			var c := cor.lerp(Color.WHITE, 0.55 if forca >= 1.0 else 0.0)
			c.a = forca * alfa * lerpf(0.25, 1.0, s)
			pts.append(Vector2(cos(a), sin(a)) * (raio + grosso * 0.4))
			cs.append(c)
			dentro.append(Vector2(cos(a), sin(a)) * (raio - grosso * 0.6))
			cs_d.append(Color(c.r, c.g, c.b, c.a * 0.35))
		for i in range(passos, -1, -1):
			pts.append(dentro[i])
			cs.append(cs_d[i])
		draw_polygon(pts, cs)

func _anel() -> void:
	var r := raio * lerpf(0.25, 1.0, ease(t, 0.4))
	var w := espessura * lerpf(1.0, 0.25, t)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(cor.r, cor.g, cor.b, 0.35 * alfa), w * 2.2, true)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(1, 1, 1, 0.9 * alfa), w * 0.6, true)
	# riscos girando dentro do anel (sensacao de giro)
	for k in 3:
		var a0 := angulo + t * 4.0 + k * TAU / 3.0
		draw_arc(Vector2.ZERO, r * 0.78, a0, a0 + 1.4, 16, Color(cor.r, cor.g, cor.b, 0.6 * alfa), w * 0.9, true)

func _estrela() -> void:
	var s := raio * lerpf(0.3, 1.15, ease(t, 0.3))
	for giro in [0.0, PI / 4.0]:
		var tam: float = s * (1.0 if giro == 0.0 else 0.55)
		var pts := PackedVector2Array()
		for i in 8:
			var a: float = float(giro) + angulo + i * PI / 4.0
			var rr := tam if i % 2 == 0 else tam * 0.16
			pts.append(Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, Color(cor.r, cor.g, cor.b, 0.95 * alfa))
	draw_circle(Vector2.ZERO, s * 0.22, Color(1, 1, 1, alfa))

# mancha no chao + brasas (ficam um tempo e somem)
func _marca() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	for i in 7:
		var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6)) * raio * 0.55
		draw_circle(p, raio * rng.randf_range(0.22, 0.45), Color(cor.r * 0.35, cor.g * 0.2, cor.b * 0.15, 0.32 * alfa))
	var brasa := clampf(alfa * 2.0 - 1.0, 0.0, 1.0)
	for i in 9:
		var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6)) * raio * 0.8
		draw_circle(p, rng.randf_range(1.5, 3.2), Color(1.0, rng.randf_range(0.35, 0.6), 0.1, 0.9 * brasa))
