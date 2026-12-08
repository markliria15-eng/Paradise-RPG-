extends Node2D
class_name SistemicoDesenho
## Desenha o sistema sistemico com formas simples, so o que esta na tela.
## camada 0: superficies no chao (pocas, lama, veneno, gelo, grama queimada, choque).
## camada 1: fogo, relampago e os sinais dos estados em cima das criaturas.

var camada := 0

func _tela() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2()
	var r := vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	return r.grow(64.0)

func _draw() -> void:
	if not Sistemico.ativo:
		return
	var tela := _tela()
	var t := Time.get_ticks_msec() / 1000.0
	if camada == 0:
		_desenhar_chao(tela, t)
	else:
		_desenhar_fogo(tela, t)
		_desenhar_fumaca(tela, t)
		_desenhar_raios(t)
		_desenhar_estados(tela, t)

func _desenhar_chao(tela: Rect2, t: float) -> void:
	var cel := float(Sistemico.celula)
	for c in Sistemico.sup:
		var p: Vector2 = Sistemico.centro(c)
		if not tela.has_point(p):
			continue
		var s: Dictionary = Sistemico.sup[c]
		var tipo := str(s["t"])
		var some := clampf(float(s["s"]) / 3.0, 0.0, 1.0)  # some devagar nos ultimos 3 s
		var var_r := 0.5 + 0.5 * sin(float(c.x * 7 + c.y * 13))  # cada celula com forma um pouco diferente
		var raio := cel * (0.62 + 0.12 * var_r)
		match tipo:
			"agua":
				_bloco(c, p, tipo, Color(0.30, 0.52, 0.86, 0.45 * some))
				draw_circle(p + Vector2(-6, -5) + Vector2(var_r * 8.0, 0), 4.0, Color(0.85, 0.93, 1.0, 0.25 * some))
			"lama":
				_bloco(c, p, tipo, Color(0.33, 0.22, 0.11, 0.6 * some))
				draw_circle(p + Vector2(4 - var_r * 8.0, 3), 5.0, Color(0.45, 0.32, 0.17, 0.5 * some))
			"veneno":
				_bloco(c, p, tipo, Color(0.36, 0.78, 0.20, 0.45 * some))
				var b := fmod(t * 0.8 + var_r * 3.0, 1.0)
				draw_circle(p + Vector2(6 * var_r - 3, -b * 10.0), 2.5 + 2.0 * (1.0 - b), Color(0.7, 1.0, 0.45, 0.6 * (1.0 - b) * some))
			"gelo":
				_bloco(c, p, tipo, Color(0.80, 0.94, 1.0, 0.66 * some))
				if var_r > 0.5:
					draw_line(p + Vector2(-9, -6), p + Vector2(6, -11), Color(1, 1, 1, 0.8 * some), 2.0)
			"queimado":
				_bloco(c, p, tipo, Color(0.08, 0.06, 0.03, 0.5 * some))
			"cinzas":
				_bloco(c, p, tipo, Color(0.42, 0.42, 0.42, 0.55 * some))
				draw_circle(p + Vector2(var_r * 10.0 - 5.0, 4), 3.0, Color(0.2, 0.2, 0.2, 0.6 * some))
			"oleo":
				_bloco(c, p, tipo, Color(0.10, 0.09, 0.06, 0.72 * some))
				var brilho := Color.from_hsv(fmod(t * 0.05 + var_r, 1.0), 0.5, 0.9, 0.28 * some)
				draw_line(p + Vector2(-10, -3), p + Vector2(8, -7), brilho, 3.0)
			"vinho":
				_bloco(c, p, tipo, Color(0.34, 0.04, 0.30, 0.78 * some))
				draw_circle(p + Vector2(-5, -4) + Vector2(var_r * 6.0, 0), 3.5, Color(0.95, 0.6, 0.9, 0.45 * some))
			"sangue":
				var cor_s := Color(0.45, 0.02, 0.02, 0.75 * some)
				draw_circle(p + Vector2(var_r * 8.0 - 4.0, 2), 4.5, cor_s)
				draw_circle(p + Vector2(6 - var_r * 6.0, -5), 2.5, cor_s)
				draw_circle(p + Vector2(-7, 6 * var_r), 2.0, cor_s)
			"rastro":
				_pegadas(p, float(s.get("ang", 0.0)), _cor_rastro(str(s.get("sub", "")), some))
			"fogo":
				draw_circle(p, raio * 1.1, Color(1.0, 0.45, 0.1, 0.25))  # brasa no chao (a chama fica na camada de cima)
	for c in Sistemico.eletrico:
		var p: Vector2 = Sistemico.centro(c)
		if not tela.has_point(p):
			continue
		draw_rect(Rect2(p - Vector2(cel, cel) * 0.5, Vector2(cel, cel)), Color(1.0, 0.95, 0.4, 0.30))
		_faisca(p, cel * 0.5, t, Color(1.0, 0.97, 0.55, 0.95), 2.4)
		_faisca(p + Vector2(0, 9), cel * 0.4, t + 0.37, Color(0.8, 0.95, 1.0, 0.9), 1.6)

func _cor_rastro(sub: String, a: float) -> Color:
	match sub:
		"lama":
			return Color(0.30, 0.20, 0.10, 0.7 * a)
		"oleo":
			return Color(0.08, 0.07, 0.05, 0.75 * a)
		"vinho":
			return Color(0.36, 0.04, 0.32, 0.9 * a)
		"sangue":
			return Color(0.50, 0.03, 0.03, 0.7 * a)
		"veneno":
			return Color(0.35, 0.75, 0.2, 0.6 * a)
	return Color(0.15, 0.2, 0.3, 0.35 * a)  # agua: pegada molhada

## Duas pegadas pequenas na direcao do passo.
func _pegadas(p: Vector2, ang: float, cor: Color) -> void:
	var frente := Vector2.RIGHT.rotated(ang)
	var lado := frente.orthogonal() * 5.0
	for i in 2:
		var q := p + frente * (-7.0 + 14.0 * i) + (lado if i == 0 else -lado)
		var pts := PackedVector2Array()
		for k in 8:
			var a := TAU * k / 8.0
			pts.append(q + frente * cos(a) * 4.5 + frente.orthogonal() * sin(a) * 2.8)
		draw_colored_polygon(pts, cor)

## Celula como bloco sem sobreposicao: encolhe nos lados sem vizinho igual e arredonda
## os cantos abertos, assim pocas de varias celulas viram uma mancha so.
func _bloco(c: Vector2i, p: Vector2, tipo: String, cor: Color) -> void:
	var h := float(Sistemico.celula) * 0.5
	var ab := {}
	for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var viz: Vector2i = c + v
		ab[v] = not (Sistemico.sup.has(viz) and str(Sistemico.sup[viz]["t"]) == tipo) and not (tipo == "gelo" and Sistemico.tipo_em(viz) == "gelo")
	var ins := 5.0
	var x0 := p.x - h + (ins if ab[Vector2i(-1, 0)] else 0.0)
	var x1 := p.x + h - (ins if ab[Vector2i(1, 0)] else 0.0)
	var y0 := p.y - h + (ins if ab[Vector2i(0, -1)] else 0.0)
	var y1 := p.y + h - (ins if ab[Vector2i(0, 1)] else 0.0)
	var r := 9.0
	var pts := PackedVector2Array()
	_canto(pts, Vector2(x0, y0), Vector2(1, 1), r, ab[Vector2i(-1, 0)] and ab[Vector2i(0, -1)])
	_canto(pts, Vector2(x1, y0), Vector2(-1, 1), r, ab[Vector2i(1, 0)] and ab[Vector2i(0, -1)])
	_canto(pts, Vector2(x1, y1), Vector2(-1, -1), r, ab[Vector2i(1, 0)] and ab[Vector2i(0, 1)])
	_canto(pts, Vector2(x0, y1), Vector2(1, -1), r, ab[Vector2i(-1, 0)] and ab[Vector2i(0, 1)])
	draw_colored_polygon(pts, cor)

func _canto(pts: PackedVector2Array, q: Vector2, para_dentro: Vector2, r: float, redondo: bool) -> void:
	if not redondo:
		pts.append(q)
		return
	# arco de 3 pontos no canto (ordem horaria)
	var cx := q + para_dentro * r
	var base := atan2(-para_dentro.y, -para_dentro.x)
	for i in 3:
		var a := base - PI / 4.0 + PI / 4.0 * i
		pts.append(cx + Vector2(cos(a), sin(a)) * r)

func _faisca(p: Vector2, tam: float, t: float, cor: Color, largura: float = 1.6) -> void:
	var semente := int(t * 18.0) + int(p.x) * 3 + int(p.y)
	var a := p + Vector2(-tam, 0)
	for i in 4:
		var b := a + Vector2(tam * 0.5, float(((semente + i * 7) % 9) - 4) * tam * 0.12)
		draw_line(a, b, cor, largura)
		a = b

func _desenhar_fogo(tela: Rect2, t: float) -> void:
	for c in Sistemico.sup:
		if str(Sistemico.sup[c]["t"]) != "fogo":
			continue
		var p: Vector2 = Sistemico.centro(c) + Vector2(0, 8)
		if not tela.has_point(p):
			continue
		for i in 3:
			var fase := t * (6.0 + i) + float(c.x * 5 + c.y * 3 + i * 2)
			var altura := 22.0 + 8.0 * sin(fase)
			var base := p + Vector2((i - 1) * 9.0, 0)
			_chama(base, 7.0 - i * 0.5, altura * (1.0 - absf(i - 1) * 0.25), fase)

func _chama(base: Vector2, largura: float, altura: float, fase: float) -> void:
	var ponta := base + Vector2(sin(fase * 1.7) * 3.0, -altura)
	var pts := PackedVector2Array([base + Vector2(-largura, 0), base + Vector2(-largura * 0.6, -altura * 0.45), ponta,
		base + Vector2(largura * 0.6, -altura * 0.45), base + Vector2(largura, 0)])
	draw_colored_polygon(pts, Color(1.0, 0.42, 0.08, 0.85))
	var dentro := PackedVector2Array([base + Vector2(-largura * 0.5, 0), base + Vector2(0, -altura * 0.6), base + Vector2(largura * 0.5, 0)])
	draw_colored_polygon(dentro, Color(1.0, 0.85, 0.3, 0.9))

func _desenhar_fumaca(tela: Rect2, t: float) -> void:
	var cel := float(Sistemico.celula)
	for c in Sistemico.fumaca:
		var p: Vector2 = Sistemico.centro(c)
		if not tela.has_point(p):
			continue
		var vida := clampf(float(Sistemico.fumaca[c]) / 8.0, 0.0, 1.0)
		var var_r := 0.5 + 0.5 * sin(float(c.x * 11 + c.y * 5))
		for i in 2:
			var sobe := fmod(t * 0.35 + var_r + i * 0.5, 1.0)
			var q := p + Vector2(sin(t * 0.8 + i + var_r * 6.0) * 6.0, -18.0 - sobe * 30.0)
			draw_circle(q, cel * (0.55 + sobe * 0.45), Color(0.30, 0.30, 0.32, 0.42 * vida * (1.0 - sobe * 0.6)))
	for b in Sistemico.baforadas:
		var forca := clampf(float(b["t"]) / 4.0, 0.0, 1.0)
		var p: Vector2 = b["pos"]
		for i in 3:
			draw_circle(p + Vector2(-10 + i * 10, -10 - (1.0 - forca) * 40.0 - i * 6), 10.0 + (1.0 - forca) * 10.0, Color(0.95, 0.97, 1.0, 0.35 * forca))

func _desenhar_raios(_t: float) -> void:
	for r in Sistemico.raios_visuais:
		var p: Vector2 = r["pos"]
		var forca := clampf(float(r["t"]) / 0.35, 0.0, 1.0)
		var a := p + Vector2(0, -620)
		var semente := int(p.x + p.y)
		for i in 8:
			var b := a + Vector2(float(((semente * (i + 3)) % 41) - 20), 620.0 / 8.0)
			draw_line(a, b, Color(1, 1, 0.85, forca), 5.0)
			draw_line(a, b, Color(1, 1, 1, forca), 2.0)
			a = b
		draw_circle(p, 26.0 * forca + 6.0, Color(1, 1, 0.8, 0.5 * forca))

func _desenhar_estados(tela: Rect2, t: float) -> void:
	for id in Sistemico.fichas:
		var f: Dictionary = Sistemico.fichas[id]
		var no: Variant = (f["no"] as WeakRef).get_ref()
		if not (no is Node2D) or not (no as Node2D).is_visible_in_tree():
			continue
		var p: Vector2 = (no as Node2D).global_position
		if not tela.has_point(p):
			continue
		var e: Dictionary = f["e"]
		if e.is_empty():
			continue
		if float(e.get("molhado", 0.0)) > 0.0:
			for i in 3:
				var q := fmod(t * 1.3 + i * 0.33, 1.0)
				draw_circle(p + Vector2(-14 + i * 14, -40 + q * 34), 2.6, Color(0.45, 0.7, 1.0, 0.85 * (1.0 - q)))
		if float(e.get("em_chamas", 0.0)) > 0.0:
			for i in 2:
				_chama(p + Vector2(-10 + i * 20, -18), 6.0, 20.0 + 6.0 * sin(t * 9.0 + i), t * 8.0 + i)
		if float(e.get("envenenado", 0.0)) > 0.0:
			for i in 3:
				var q := fmod(t * 0.9 + i * 0.33, 1.0)
				draw_circle(p + Vector2(-12 + i * 12, -30 - q * 40), 3.0, Color(0.55, 0.95, 0.3, 0.8 * (1.0 - q)))
		if float(e.get("resfriado", 0.0)) > 0.0 or float(e.get("aquecido", 0.0)) > 0.0:
			var cor := Color(0.75, 0.92, 1.0, 0.9) if float(e.get("resfriado", 0.0)) > 0.0 else Color(1.0, 0.65, 0.25, 0.9)
			for i in 4:
				var ang := t * 2.0 + i * TAU / 4.0
				draw_circle(p + Vector2(cos(ang) * 22.0, -45.0 + sin(ang) * 8.0), 2.2, cor)
		if float(e.get("congelado", 0.0)) > 0.0:
			draw_rect(Rect2(p + Vector2(-26, -86), Vector2(52, 96)), Color(0.7, 0.9, 1.0, 0.45))
			draw_rect(Rect2(p + Vector2(-26, -86), Vector2(52, 96)), Color(0.9, 0.97, 1.0, 0.9), false, 2.0)
		if float(e.get("atordoado", 0.0)) > 0.0 or float(e.get("eletrificado", 0.0)) > 0.0:
			_faisca(p + Vector2(0, -70), 16.0, t, Color(1.0, 0.95, 0.4, 0.95))
		var alto := 70.0 if no is AnimalSistemico else 92.0
		if float(e.get("embriagado", 0.0)) > 0.0:
			for i in 3:
				var q := fmod(t * 0.6 + i * 0.33, 1.0)
				draw_arc(p + Vector2(-6 + i * 7 + sin(t * 3.0 + i) * 4.0, -alto * 0.55 - q * 26.0), 3.0 + q * 2.0, 0, TAU, 10, Color(0.95, 0.7, 0.9, 0.9 * (1.0 - q)), 1.5)
		if float(e.get("adormecido", 0.0)) > 0.0 or float(e.get("sonolento", 0.0)) > 0.0:
			var fonte := ThemeDB.fallback_font
			var dormindo := float(e.get("adormecido", 0.0)) > 0.0
			for i in (3 if dormindo else 1):
				var q := fmod(t * 0.45 + i * 0.33, 1.0)
				draw_string(fonte, p + Vector2(8 + q * 16.0, -alto * 0.45 - q * 28.0), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 + q * 8), Color(1, 1, 1, 0.9 * (1.0 - q)))
		if float(e.get("assustado", 0.0)) > 0.0:
			draw_string(ThemeDB.fallback_font, p + Vector2(-4, -alto * 0.7), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.85, 0.2))
		if float(e.get("oleoso", 0.0)) > 0.0:
			for i in 2:
				var q := fmod(t * 0.7 + i * 0.5, 1.0)
				draw_circle(p + Vector2(-8 + i * 16, -30 + q * 26), 3.0, Color(0.1, 0.08, 0.05, 0.85 * (1.0 - q)))
		if float(e.get("fuligem", 0.0)) > 0.0:
			for i in 4:
				draw_circle(p + Vector2(-14 + i * 9, -40 + (i % 2) * 14), 2.5, Color(0.12, 0.12, 0.12, 0.7))
		if float(e.get("sufocado", 0.0)) > 0.0:
			var q2 := fmod(t * 1.5, 1.0)
			draw_circle(p + Vector2(16 + q2 * 14, -70 - q2 * 10), 4.0 + q2 * 5.0, Color(0.6, 0.6, 0.6, 0.7 * (1.0 - q2)))
		if float(e.get("enlameado", 0.0)) > 0.0:
			for i in 3:
				draw_circle(p + Vector2(-12 + i * 12, 14), 4.0, Color(0.32, 0.22, 0.12, 0.85))
