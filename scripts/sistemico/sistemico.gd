extends Node
## Sistema sistemico (Bloco 1): estados nas criaturas, superficies no chao e as
## regras que ligam uma coisa a outra (agua + raio, fogo na grama, chuva, gelo...).
## Ideias: docs/sistemico/design_chatgpt.md. O que foi feito e por que: docs/sistemico/PLANO.md.
## Numeros: data/sistemico/regras.json. Simulacao so no cliente (offline e visual online).

signal reacao(nome: String, pos: Vector2)

const ARQ_REGRAS := "res://data/sistemico/regras.json"
const ARQ_MUNDO := "res://data/sistemico/mundo.json"
const TEX_BARRIL_VIRADO := "res://assets/sprites/sistemico/barril_virado.png"
const ARQ_MATERIAIS := {
	"city_eldoria": "res://assets/sistemico/materiais_eldoria.png",
	"forest_boars": "res://assets/sistemico/materiais_floresta.png",
	"world_reset": "res://assets/sistemico/materiais_floresta.png",
}
const ARQ_KIT := {
	"city_eldoria": "res://data/eldoria_kit.json",
	"forest_boars": "res://data/forest_kit.json",
	"world_reset": "res://data/forest_kit.json",
}
enum Mat { NADA, AGUA, GRAMA, TERRA, PEDRA, MADEIRA }
## Bloco 2: o que gruda nos pes e vira rastro (R32, R33).
const LIQUIDOS := ["agua", "lama", "veneno", "oleo", "vinho", "sangue"]
const VIZINHOS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var cfg: Dictionary = {}
var celula := 32
var mapa := ""
var ativo := false
## superficies temporarias: Vector2i -> {"t": tipo, "s": segundos, "dono": "jogador"/""}
var sup: Dictionary = {}
## agua eletrificada: Vector2i -> segundos
var eletrico: Dictionary = {}
## estados por criatura: instance_id -> {"no": WeakRef, "e": {nome: seg}, "imune_imob": seg, "chuva": seg, "calor": seg, "dano": float}
var fichas: Dictionary = {}
var grama_molhada := 0.0

var _mat := PackedByteArray()
var _mw := 0
var _mh := 0
var _main: Node
var _chao: SistemicoDesenho
var _efeitos: SistemicoDesenho
var _acc := 0.0
var _prop_acc := 0.0
var _pocas_acc := 0.0
var _chuva_no_fogo: Dictionary = {}
var _fuga_cache: Dictionary = {}  # instance_id -> [tempo_restante, destino]
var raios_visuais: Array = []  # [{"pos": Vector2, "t": seg}]
## Bloco 2
var fumaca: Dictionary = {}  # Vector2i -> segundos (R47, R48, R49)
var baforadas: Array = []  # vapor so visual: [{"pos": Vector2, "t": seg}] (R50)
var calor: Array[Vector2] = []  # tochas e fogueiras do mapa (R28)
var _fumaca_acc := 0.0
var mundo: Dictionary = {}
var animais: Array = []  # AnimalSistemico vivos neste mapa
## barris: [{"pos": Vector2, "conteudo": String, "no": Sprite2D, "virado": float (seg ate voltar)}]
var barris: Array = []
var _alcool: Dictionary = {}  # instance_id -> dose de alcool no corpo
var _oleo_acc := 0.0

func _ready() -> void:
	var f := FileAccess.open(ARQ_REGRAS, FileAccess.READ)
	if f != null:
		var dado: Variant = JSON.parse_string(f.get_as_text())
		if dado is Dictionary:
			cfg = dado
	celula = int(cfg.get("celula_px", 32))
	if FileAccess.file_exists(ARQ_MUNDO):
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARQ_MUNDO))
		if m is Dictionary:
			mundo = m

func _c(caminho: String, padrao: float) -> float:
	var atual: Variant = cfg
	for parte in caminho.split("."):
		if not (atual is Dictionary) or not (atual as Dictionary).has(parte):
			return padrao
		atual = (atual as Dictionary)[parte]
	return float(atual)

# ------------------------------------------------------------------ ligacao com o jogo
func anexar(main: Node) -> void:
	_main = main
	for no in [_chao, _efeitos]:
		if no != null and is_instance_valid(no):
			no.queue_free()
	_chao = SistemicoDesenho.new()
	_chao.name = "SistemicoChao"
	_chao.camada = 0
	_chao.z_as_relative = false
	_chao.z_index = -99  # acima dos pedacos do mapa (-100) e da agua animada (-101/-102)
	main.add_child(_chao)
	_efeitos = SistemicoDesenho.new()
	_efeitos.name = "SistemicoEfeitos"
	_efeitos.camada = 1
	_efeitos.z_as_relative = false
	_efeitos.z_index = 1100
	main.add_child(_efeitos)
	if Clima.has_signal("relampago_caiu") and not Clima.relampago_caiu.is_connected(_relampago):
		Clima.relampago_caiu.connect(_relampago)

func entrar_mapa(map_id: String) -> void:
	mapa = map_id
	sup.clear()
	eletrico.clear()
	fichas.clear()
	_chuva_no_fogo.clear()
	_fuga_cache.clear()
	raios_visuais.clear()
	fumaca.clear()
	baforadas.clear()
	calor.clear()
	_alcool.clear()
	for a in animais:
		if is_instance_valid(a):
			a.queue_free()
	animais.clear()
	barris.clear()
	_mat = PackedByteArray()
	_mw = 0
	_mh = 0
	ativo = false
	var caminho: String = str(ARQ_MATERIAIS.get(map_id, ""))
	if caminho.is_empty() or not ResourceLoader.exists(caminho):
		return  # mapa ainda sem mapa de materiais: sistema desligado nele
	var tex: Texture2D = load(caminho)
	if tex == null:
		return
	var img := tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_R8)
	_mw = img.get_width()
	_mh = img.get_height()
	_mat = img.get_data()
	for i in _mat.size():
		_mat[i] = int(round(float(_mat[i]) / 40.0))
	_carregar_calor(map_id)
	ativo = true
	_povoar.call_deferred(map_id)

## Bloco 2: animais e barris do mapa (data/sistemico/mundo.json).
func _povoar(map_id: String) -> void:
	if map_id != mapa or _main == null or not is_instance_valid(_main):
		return
	var conf: Dictionary = mundo.get(map_id, {})
	var raiz: Variant = _main.get("world")
	if not (raiz is Node2D):
		return
	for a in conf.get("animais", []):
		var bicho := AnimalSistemico.new()
		var pos := _ponto_livre(Vector2(float(a["pos"][0]), float(a["pos"][1])))
		bicho.configurar(str(a.get("tipo", "gato")), pos, _main)
		(raiz as Node2D).add_child(bicho)
		animais.append(bicho)
	var sprites: Array = []
	for no in (raiz as Node2D).get_children():
		if no is Sprite2D and (no as Sprite2D).texture != null and (no as Sprite2D).texture.resource_path.ends_with("/barrel.png"):
			sprites.append(no)
	for b in conf.get("barris", []):
		var pos := Vector2(float(b["pos"][0]), float(b["pos"][1]))
		var achado: Sprite2D = null
		for sp in sprites:
			if (sp as Sprite2D).position.distance_to(pos) < 8.0:
				achado = sp
		barris.append({"pos": pos, "conteudo": str(b.get("conteudo", "agua")), "no": achado, "virado": 0.0})

func _ponto_livre(pos: Vector2) -> Vector2:
	if not _main.has_method("_is_point_blocked") or not bool(_main.call("_is_point_blocked", pos)):
		return pos
	for r in range(1, 8):
		for k in 8:
			var q := pos + Vector2.RIGHT.rotated(TAU * k / 8.0) * r * 24.0
			if not bool(_main.call("_is_point_blocked", q)) and material(cel(q)) != Mat.AGUA:
				return q
	return pos

## Tecla de interagir perto de um barril: ele vira e derrama (R44). Devolve true se usou.
func interagir(perto: Vector2) -> bool:
	if not ativo:
		return false
	for b in barris:
		if float(b["virado"]) <= 0.0 and (b["pos"] as Vector2).distance_to(perto) < 95.0:
			virar_barril(b)
			return true
	return false

func virar_barril(b: Dictionary, explodir := false) -> void:
	var pos: Vector2 = b["pos"]
	var conteudo := str(b["conteudo"])
	b["virado"] = _c("barril.volta_em_s", 120.0)
	var sp: Variant = b.get("no")
	if sp is Sprite2D and is_instance_valid(sp):
		var virado: Texture2D = load(TEX_BARRIL_VIRADO) if ResourceLoader.exists(TEX_BARRIL_VIRADO) else null
		if virado != null:
			b["tex_antes"] = (sp as Sprite2D).texture
			b["off_antes"] = (sp as Sprite2D).offset
			(sp as Sprite2D).texture = virado
			(sp as Sprite2D).offset = Vector2(-virado.get_width() * 0.5, -virado.get_height() + 6.0)
		else:
			(sp as Sprite2D).modulate = Color(0.6, 0.55, 0.5)
	var frente := pos + Vector2(0, 40)
	if conteudo == "oleo" and explodir:
		derramar(frente, "oleo", int(_c("barril.oleo_explode_lado", 3)))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var c := cel(frente) + Vector2i(dx, dy)
				if _pode_acender(c):
					_acender(c)
	else:
		derramar(frente, conteudo, int(_c("barril.derrame_lado", 2)))
	var nomes := {"agua": "agua", "oleo": "oleo", "vinho": "vinho"}
	if _main != null and _main.has_method("_flash"):
		_main.call("_flash", "O barril de %s virou e derramou no chao." % str(nomes.get(conteudo, conteudo)))
	reacao.emit("barril_" + conteudo, frente)

func _tick_barris(dt: float) -> void:
	for b in barris:
		if float(b["virado"]) <= 0.0:
			continue
		b["virado"] = float(b["virado"]) - dt
		if float(b["virado"]) <= 0.0:
			var sp: Variant = b.get("no")
			if sp is Sprite2D and is_instance_valid(sp):
				if b.has("tex_antes"):
					(sp as Sprite2D).texture = b["tex_antes"]
					(sp as Sprite2D).offset = b["off_antes"]
				(sp as Sprite2D).modulate = Color.WHITE

## R36 / R37 / R60: algo entrou pela boca. A dose vale mais em corpo pequeno (massa).
func ingerir(no: Node, substancia: String, unidades: float) -> void:
	if no == null or unidades <= 0.0:
		return
	var massa := float(no.get("massa")) if "massa" in no else 1.0
	var dose := unidades / maxf(massa, 0.1)
	match substancia:
		"vinho":
			var id := no.get_instance_id()
			_alcool[id] = float(_alcool.get(id, 0.0)) + dose
			if float(_alcool[id]) >= _c("ingestao.alcool_dose", 10.0):
				aplicar(no, "embriagado")
				if no is Node2D and _main != null and _main.has_method("_spawn_floating_text"):
					_main.call("_spawn_floating_text", (no as Node2D).global_position + Vector2(0, -50), "hic!", Color("#e58bd0"), true)
		"veneno":
			if dose >= _c("ingestao.veneno_dose", 5.0):
				aplicar(no, "envenenado")
		"agua":
			pass

## Beber tira liquido da poca (a transferencia sempre diminui a origem).
func gastar_poca(c: Vector2i, unidades: float) -> void:
	if sup.has(c):
		sup[c]["s"] = float(sup[c]["s"]) - unidades
func _carregar_calor(map_id: String) -> void:
	var arq: String = str(ARQ_KIT.get(map_id, ""))
	if arq.is_empty() or not FileAccess.file_exists(arq):
		return
	var dado: Variant = JSON.parse_string(FileAccess.get_file_as_string(arq))
	if not (dado is Dictionary):
		return
	for prop in (dado as Dictionary).get("props", []):
		if not (prop is Dictionary):
			continue
		var nome := (str(prop.get("name", "")) + str(prop.get("texture", ""))).to_lower()
		if ("torch" in nome or "fogueira" in nome or "campfire" in nome) and prop.get("pos") is Array:
			calor.append(Vector2(float(prop["pos"][0]), float(prop["pos"][1])))

# ------------------------------------------------------------------ consultas
func cel(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / celula), floori(pos.y / celula))

func centro(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * celula, (c.y + 0.5) * celula)

func material(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= _mw or c.y >= _mh:
		return Mat.NADA
	return _mat[c.y * _mw + c.x]

## O que esta no chao da celula: superficie temporaria, ou agua natural (lago, fonte).
func tipo_em(c: Vector2i) -> String:
	if sup.has(c):
		return str(sup[c]["t"])
	return "agua" if material(c) == Mat.AGUA else ""

func tem_agua(c: Vector2i) -> bool:
	return tipo_em(c) == "agua"

func elemento_da_habilidade(skill_id: String) -> String:
	return str((cfg.get("elemento_da_habilidade", {}) as Dictionary).get(skill_id, ""))

func tem(no: Node, estado: String) -> bool:
	if no == null:
		return false
	if estado == "em_chamas" and float(no.get("burn_timer") if "burn_timer" in no else 0.0) > 0.0:
		return true  # queimadura antiga da bola de fogo conta como em chamas
	var f: Dictionary = fichas.get(no.get_instance_id(), {})
	return float((f.get("e", {}) as Dictionary).get(estado, 0.0)) > 0.0

func estados_de(no: Node) -> Dictionary:
	var f: Dictionary = fichas.get(no.get_instance_id(), {})
	return f.get("e", {})

func _ficha(no: Node) -> Dictionary:
	var id := no.get_instance_id()
	if not fichas.has(id):
		fichas[id] = {"no": weakref(no), "e": {}, "imune_imob": 0.0, "chuva": 0.0, "calor": 0.0, "dano": 0.0}
	return fichas[id]

# ------------------------------------------------------------------ estados
func aplicar(no: Node, estado: String, duracao: float = -1.0) -> void:
	if no == null or not is_instance_valid(no):
		return
	if _imune(no, estado):
		return
	var f := _ficha(no)
	var e: Dictionary = f["e"]
	if duracao < 0.0:
		duracao = _c("estados.%s.duracao" % estado, 5.0)
	match estado:
		"molhado":
			e.erase("em_chamas")  # R02: agua apaga
			e.erase("fuligem")  # R40: agua limpa
			if "burn_timer" in no:
				no.set("burn_timer", 0.0)
		"em_chamas":
			if float(e.get("oleoso", 0.0)) > 0.0:
				duracao *= _c("oleo.chamas_x", 1.5)  # R09: oleo queima forte, nem a agua segura
				e.erase("oleoso")
				e.erase("molhado")
			elif float(e.get("molhado", 0.0)) > 0.0:
				e.erase("molhado")  # R03: molhado nao pega fogo; so seca
				return
			if float(e.get("congelado", 0.0)) > 0.0:
				e.erase("congelado")  # R08: fogo derrete o gelo e deixa molhado
				e["molhado"] = _c("estados.molhado.duracao", 15.0)
				return
			if no.has_method("apply_burn"):  # inimigo: usa a queimadura que ja existe
				if float(no.get("burn_timer")) > 0.0:
					no.set("burn_timer", maxf(float(no.get("burn_timer")), duracao))  # renova sem zerar o tique
				else:
					var vmax := float(no.get("vida_max"))
					no.call("apply_burn", maxi(1, int(round(vmax * _c("estados.em_chamas.dano_pct_s", 0.01)))), duracao)
		"resfriado":
			if float(e.get("aquecido", 0.0)) > 0.0:
				e.erase("aquecido")  # R29: o calor gasta o frio
				return
		"congelado", "atordoado":
			if float(f["imune_imob"]) > 0.0:
				return
			if no.has_method("apply_stun"):
				no.call("apply_stun", duracao)
	e[estado] = maxf(float(e.get(estado, 0.0)), duracao)

func remover(no: Node, estado: String) -> void:
	var f: Dictionary = fichas.get(no.get_instance_id(), {})
	if not f.is_empty():
		(f["e"] as Dictionary).erase(estado)

func _imune(no: Node, estado: String) -> bool:
	# imunidade e propriedade da criatura (meta "imune_a": ["fogo", ...]); nunca por nome de monstro
	if not no.has_meta("imune_a"):
		return false
	return estado in (no.get_meta("imune_a") as Array)

## Golpe com elemento numa criatura. Devolve {"mult": dano x, "texto": reacao, "apagou": bool}.
func golpe_elemental(no: Node, elemento: String) -> Dictionary:
	var r := {"mult": 1.0, "texto": "", "apagou": false}
	if not ativo or elemento.is_empty() or no == null:
		return r
	match elemento:
		"fogo":
			if tem(no, "congelado"):
				aplicar(no, "em_chamas")  # derrete (R08)
				r["texto"] = "derreteu"
				r["apagou"] = true
			elif tem(no, "molhado"):
				r["mult"] = _c("multiplicadores.molhado_fogo", 0.5)  # R03
				remover(no, "molhado")
				r["texto"] = "vapor"
				r["apagou"] = true
			else:
				aplicar(no, "em_chamas")
		"gelo":
			if tem(no, "aquecido"):
				remover(no, "aquecido")  # R29
				r["texto"] = "aquecido"
			elif tem(no, "molhado") or tem(no, "resfriado"):
				remover(no, "molhado")
				remover(no, "resfriado")
				aplicar(no, "congelado")  # R05 / R07
				r["texto"] = "congelou!"
			else:
				aplicar(no, "resfriado")  # R06
		"raio":
			if tem(no, "molhado"):
				r["mult"] = _c("multiplicadores.molhado_raio", 2.0)  # R04
				aplicar(no, "atordoado")
				r["texto"] = "choque x2!"
		"veneno":
			aplicar(no, "envenenado")
		"agua":
			aplicar(no, "molhado")
	if not str(r["texto"]).is_empty() and no is Node2D:
		reacao.emit(str(r["texto"]), (no as Node2D).global_position)
	return r

## Elemento atingindo o chao (magia de area, ponto de impacto, relampago).
func elemento_no_chao(pos: Vector2, raio: float, elemento: String, dono: String = "jogador") -> void:
	if not ativo or elemento.is_empty():
		return
	var c0 := cel(pos)
	var rc := maxi(0, int(ceil(raio / float(celula))))
	var cels: Array[Vector2i] = []
	for dy in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var c := c0 + Vector2i(dx, dy)
			if centro(c).distance_to(pos) <= maxf(raio, celula * 0.75):
				cels.append(c)
	if elemento == "fogo" or elemento == "raio":
		for b in barris:
			if float(b["virado"]) <= 0.0 and str(b["conteudo"]) == "oleo" and (b["pos"] as Vector2).distance_to(pos) <= raio + 40.0:
				virar_barril(b, true)  # barril de oleo pega fogo e estoura
	match elemento:
		"fogo":
			var acesas := 0
			cels.shuffle()
			for c in cels:
				var t := tipo_em(c)
				if t == "gelo":
					_por(c, "agua", dono)  # R15
				elif t == "agua" and sup.has(c):
					sup.erase(c)  # poca rasa vira vapor (R50)
					baforadas.append({"pos": centro(c), "t": 4.0})
				elif acesas < int(_c("fogo.celulas_por_magia", 6)) and _pode_acender(c):
					if _acender(c):  # R11 / R10 / R42
						acesas += 1
		"gelo":
			for c in cels:
				var t := tipo_em(c)
				if t == "agua":
					_por(c, "gelo", dono)  # R14 (lago tambem congela por um tempo)
				elif t == "fogo":
					_apagar(c)
		"raio":
			for c in cels:
				if tem_agua(c):
					_eletrificar(c)  # R16
					break
		"veneno":
			for c in cels:
				var t := tipo_em(c)
				if t == "" and material(c) != Mat.NADA:
					_por(c, "veneno", dono)
				# veneno na agua dilui (R19); contaminar lago fica para o Bloco 2
		"agua":
			for c in cels:
				var t := tipo_em(c)
				if t == "fogo":
					_apagar(c)  # R13
				elif t == "veneno":
					sup.erase(c)  # R19
				elif t == "" and material(c) != Mat.NADA:
					_por(c, "lama" if material(c) == Mat.TERRA else "agua", dono)  # R20

## Pode pegar fogo agora: oleo (poca ou rastro) sempre; grama/madeira so seca e limpa.
func _pode_acender(c: Vector2i) -> bool:
	var t := tipo_em(c)
	if t == "oleo" or (t == "rastro" and str(sup[c].get("sub", "")) == "oleo"):
		return true
	return (t == "" or t == "rastro") and _inflamavel(c)

func _inflamavel(c: Vector2i) -> bool:
	var m := material(c)
	if m == Mat.MADEIRA:
		return true
	return m == Mat.GRAMA and grama_molhada <= 0.0 and not _chovendo() and Clima.neve_no_chao < 0.3

func _contar(tipo: String) -> int:
	var n := 0
	for c in sup:
		if str(sup[c]["t"]) == tipo:
			n += 1
	return n

func _por(c: Vector2i, tipo: String, dono: String = "") -> bool:
	if not sup.has(c) and sup.size() >= int(_c("limites.celulas_temporarias", 160)):
		return false
	sup[c] = {"t": tipo, "s": _c("superficies.%s.duracao" % tipo, 30.0), "dono": dono}
	if tipo != "agua":
		eletrico.erase(c)
	return true

func _acender(c: Vector2i) -> bool:
	if _contar("fogo") >= int(_c("limites.celulas_fogo", 24)):
		return false
	if not _por(c, "fogo"):
		return false
	_chuva_no_fogo.erase(c)
	return true

func _apagar(c: Vector2i) -> void:
	_chuva_no_fogo.erase(c)
	if material(c) == Mat.MADEIRA:
		_por(c, "cinzas")  # R46
	elif material(c) == Mat.GRAMA:
		_por(c, "queimado")
	else:
		sup.erase(c)

func _eletrificar(origem: Vector2i) -> void:
	# R16: espalha pela agua ligada, ate o limite de celulas
	var limite := int(_c("limites.celulas_eletricas_por_raio", 6))
	var fila: Array[Vector2i] = [origem]
	var vistos := {origem: true}
	var n := 0
	while not fila.is_empty() and n < limite:
		var c: Vector2i = fila.pop_front()
		eletrico[c] = _c("superficies.eletrico.duracao", 3.0)
		n += 1
		for v in VIZINHOS:
			var p: Vector2i = c + v
			if not vistos.has(p) and tem_agua(p):
				vistos[p] = true
				fila.append(p)

## Derrama um liquido no chao (barril quebrado, garrafa...) em volta de pos (R44).
func derramar(pos: Vector2, tipo: String, lado: int = 2) -> void:
	if not ativo:
		return
	var c0 := cel(pos)
	for dy in range(lado):
		for dx in range(lado):
			var c := c0 + Vector2i(dx - lado / 2, dy - lado / 2)
			var t := tipo_em(c)
			if material(c) == Mat.NADA or material(c) == Mat.AGUA:
				continue
			if t == "fogo":
				if tipo == "oleo" or tipo == "vinho":
					continue  # cai no fogo e alimenta (o fogo fica)
				_apagar(c)
			elif t == "" or t == "rastro" or t == "queimado" or t == "cinzas" or (t == "agua" and sup.has(c) and tipo != "agua"):
				# oleo boia e vinho se mistura na poca de agua
				_por(c, "lama" if tipo == "agua" and material(c) == Mat.TERRA else tipo)

func _chovendo() -> bool:
	return (Clima.estado == Clima.Estado.CHUVA or Clima.estado == Clima.Estado.TEMPESTADE) and not Clima.fechado()

# ------------------------------------------------------------------ movimento (chamado por jogador e inimigos)
func fator_velocidade(no: Node) -> float:
	var e: Dictionary = estados_de(no)
	if e.is_empty():
		return 1.0
	var lento := 0.0
	if float(e.get("resfriado", 0.0)) > 0.0:
		lento += _c("estados.resfriado.lentidao", 0.25)
	if float(e.get("enlameado", 0.0)) > 0.0:
		lento += _c("estados.enlameado.lentidao", 0.2)
	if float(e.get("sufocado", 0.0)) > 0.0:
		lento += _c("estados.sufocado.lentidao", 0.2)
	if float(e.get("embriagado", 0.0)) > 0.0:
		lento += _c("estados.embriagado.lentidao", 0.15)
	return 1.0 - minf(lento, _c("lentidao_maxima", 0.5))

## Velocidade final: aplica lentidao e o escorregao no gelo (R23).
func mover(no: Node2D, velocidade_atual: Vector2, alvo: Vector2, delta: float) -> Vector2:
	if not ativo:
		return alvo
	alvo *= fator_velocidade(no)
	if tipo_em(cel(no.global_position)) == "gelo":
		var k := 1.0 - exp(-delta * _c("gelo_no_chao.aderencia", 2.5))
		return velocidade_atual.lerp(alvo, k)
	return alvo

## Fogo no caminho: inimigo que nao esta queimando nao entra numa celula em chamas.
func fogo_na_frente(no: Node2D, direcao: Vector2) -> bool:
	if not ativo or tem(no, "em_chamas"):
		return false
	return tipo_em(cel(no.global_position + direcao.normalized() * celula * 0.9)) == "fogo"

## Inimigo em chamas procura agua perto (ate N celulas). Devolve Vector2.INF se nao ha.
func destino_de_fuga(no: Node2D) -> Vector2:
	if not ativo or not tem(no, "em_chamas"):
		return Vector2.INF
	var id := no.get_instance_id()
	var cache: Array = _fuga_cache.get(id, [])
	if cache.size() == 2 and float(cache[0]) > 0.0:
		return cache[1]
	var alcance := int(_c("fuga_para_agua_celulas", 8))
	var c0 := cel(no.global_position)
	var melhor := Vector2.INF
	var melhor_d := INF
	for dy in range(-alcance, alcance + 1):
		for dx in range(-alcance, alcance + 1):
			var c := c0 + Vector2i(dx, dy)
			if tem_agua(c):
				var d := Vector2(dx, dy).length()
				if d < melhor_d and d <= alcance:
					melhor_d = d
					melhor = centro(c)
	_fuga_cache[id] = [1.0, melhor]
	return melhor

# ------------------------------------------------------------------ simulacao
func _process(delta: float) -> void:
	if not ativo or _main == null or not is_instance_valid(_main):
		return
	for i in range(raios_visuais.size() - 1, -1, -1):
		raios_visuais[i]["t"] = float(raios_visuais[i]["t"]) - delta
		if float(raios_visuais[i]["t"]) <= 0.0:
			raios_visuais.remove_at(i)
	_acc += delta
	var passo := _c("tick_s", 0.25)
	while _acc >= passo:
		_acc -= passo
		_tick(passo)
	if _chao != null:
		_chao.queue_redraw()
	if _efeitos != null:
		_efeitos.queue_redraw()

func _jogador() -> Node2D:
	var p: Variant = _main.get("player")
	return p if p is Node2D and is_instance_valid(p) else null

func _tick(dt: float) -> void:
	var jogador := _jogador()
	var chovendo := _chovendo()
	if chovendo:
		grama_molhada = _c("chuva.grama_molhada_depois_s", 120.0)
	else:
		grama_molhada = maxf(0.0, grama_molhada - dt)
	_tick_superficies(dt, chovendo)
	_tick_barris(dt)
	for id in _alcool.keys():
		_alcool[id] = maxf(0.0, float(_alcool[id]) - dt * _c("ingestao.alcool_some_por_s", 0.15))
	if chovendo and jogador != null:
		_chuva_faz_pocas(dt, jogador.global_position)
	if Clima.estado == Clima.Estado.NEVE and not Clima.fechado():
		for c in sup.keys():
			if str(sup[c]["t"]) == "agua":
				_por(c, "gelo")
	_tick_criaturas(dt, jogador, chovendo)

func _tick_superficies(dt: float, chovendo: bool) -> void:
	for c in eletrico.keys():
		eletrico[c] = float(eletrico[c]) - dt
		if float(eletrico[c]) <= 0.0 or not tem_agua(c):
			eletrico.erase(c)
	var queimando: Array[Vector2i] = []
	for c in sup.keys():
		var s: Dictionary = sup[c]
		var t := str(s["t"])
		if chovendo and (t == "agua" or t == "lama"):
			continue  # nao seca na chuva
		if chovendo and (t == "sangue" or t == "rastro" or t == "cinzas"):
			s["s"] = float(s["s"]) - dt * 3.0  # a chuva lava
		if t == "fogo":
			queimando.append(c)
			if chovendo:  # R26
				_chuva_no_fogo[c] = float(_chuva_no_fogo.get(c, 0.0)) + dt
				if float(_chuva_no_fogo[c]) >= _c("fogo.chuva_apaga_em_s", 3.0):
					_apagar(c)
					continue
		s["s"] = float(s["s"]) - dt
		if float(s["s"]) <= 0.0:
			if t == "fogo":
				_apagar(c)  # acabou o combustivel: fica a grama queimada
			elif t == "gelo" and material(c) != Mat.AGUA:
				_por(c, "agua")  # gelo de poca derrete em agua
				sup[c]["s"] = 10.0
			else:
				sup.erase(c)
	# R12: fogo passa para a vizinhanca inflamavel a cada N s
	_prop_acc += dt
	if _prop_acc >= _c("fogo.propagar_a_cada_s", 2.0):
		_prop_acc = 0.0
		var chance := _c("fogo.chance_propagar", 0.35)
		var vento: Vector2 = Clima.vento()
		for c in queimando:
			if not sup.has(c) or str(sup[c]["t"]) != "fogo":
				continue
			for v in VIZINHOS:
				var p: Vector2i = c + v
				# R24: a favor do vento espalha mais, contra quase nao
				var fator := clampf(1.0 + Vector2(v).dot(vento) * _c("vento.propagacao_a_favor", 1.5), 0.15, 2.5)
				if _pode_acender(p) and randf() < chance * fator:
					_acender(p)
	# R10 / R42: no oleo o fogo corre rapido
	_oleo_acc += dt
	if _oleo_acc >= _c("oleo.espalha_fogo_a_cada_s", 0.5):
		_oleo_acc = 0.0
		for c in queimando:
			for v in VIZINHOS:
				var p: Vector2i = c + v
				var tp := tipo_em(p)
				if tp == "oleo" or (tp == "rastro" and str(sup[p].get("sub", "")) == "oleo"):
					_acender(p)
	_tick_fumaca(dt, queimando, chovendo)

## R47 fumaca nasce do fogo, R49 o vento leva, dissipa sozinha (mais rapido na chuva).
func _tick_fumaca(dt: float, queimando: Array[Vector2i], chovendo: bool) -> void:
	_fumaca_acc += dt
	if _fumaca_acc >= _c("fumaca.solta_a_cada_s", 1.0):
		_fumaca_acc = 0.0
		var maximo := int(_c("fumaca.max_celulas", 80))
		for c in queimando:
			if fumaca.size() < maximo:
				fumaca[c] = _c("fumaca.duracao", 8.0)
		var vento: Vector2 = Clima.vento()
		if vento.length() >= _c("vento.fumaca_deriva_min", 0.2):
			var passo := Vector2i(roundi(vento.normalized().x), roundi(vento.normalized().y))
			var nova := {}
			for c in fumaca:
				var destino: Vector2i = c + passo if randf() < vento.length() else c
				nova[destino] = maxf(float(nova.get(destino, 0.0)), float(fumaca[c]) - 1.0)
			fumaca = nova
	for c in fumaca.keys():
		fumaca[c] = float(fumaca[c]) - dt * (2.0 if chovendo else 1.0)
		if float(fumaca[c]) <= 0.0:
			fumaca.erase(c)
	for i in range(baforadas.size() - 1, -1, -1):
		baforadas[i]["t"] = float(baforadas[i]["t"]) - dt
		if float(baforadas[i]["t"]) <= 0.0:
			baforadas.remove_at(i)

func _chuva_faz_pocas(dt: float, perto: Vector2) -> void:
	_pocas_acc += dt * _c("chuva.pocas_por_segundo", 1.6) * clampf(Clima.intensidade + (0.4 if Clima.estado == Clima.Estado.TEMPESTADE else 0.0), 0.2, 1.4)
	var r := int(_c("chuva.raio_pocas_celulas", 14))
	while _pocas_acc >= 1.0:
		_pocas_acc -= 1.0
		var c0 := cel(perto) + Vector2i(randi_range(-r, r), randi_range(-r, r))
		var m := material(c0)
		if m == Mat.GRAMA or m == Mat.AGUA or m == Mat.NADA:
			continue  # grama bebe a agua; lago ja e agua
		var tipo := "lama" if m == Mat.TERRA else "agua"  # R20
		for v in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var c: Vector2i = c0 + v
			var t := tipo_em(c)
			if t == "fogo":
				_apagar(c)
			elif t == "" and material(c) == m:
				_por(c, tipo)

func _tick_criaturas(dt: float, jogador: Node2D, chovendo: bool) -> void:
	var lista: Array[Node2D] = []
	if jogador != null:
		lista.append(jogador)
		var r2 := _c("raio_simulacao_px", 1100.0)
		r2 *= r2
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is Node2D and is_instance_valid(e) and (e as Node2D).global_position.distance_squared_to(jogador.global_position) <= r2:
				lista.append(e)
		for a in animais:
			if is_instance_valid(a):
				lista.append(a)
	var vivos := {}
	for no in lista:
		vivos[no.get_instance_id()] = true
		_tick_criatura(no, dt, chovendo, no == jogador)
	for id in fichas.keys():
		var f: Dictionary = fichas[id]
		var ref: WeakRef = f["no"]
		if ref.get_ref() == null:
			fichas.erase(id)
			_fuga_cache.erase(id)
		elif not vivos.has(id):
			# longe do heroi: so o tempo passa
			var e: Dictionary = f["e"]
			for k in e.keys():
				e[k] = float(e[k]) - dt
				if float(e[k]) <= 0.0:
					e.erase(k)
	for id in _fuga_cache.keys():
		_fuga_cache[id][0] = float(_fuga_cache[id][0]) - dt

func _tick_criatura(no: Node2D, dt: float, chovendo: bool, e_jogador: bool) -> void:
	var c := cel(no.global_position)
	var t := tipo_em(c)
	var protegido := _em_zona_segura(no)
	# contato com o chao
	match t:
		"agua":
			aplicar(no, "molhado")  # R01 / R02
		"fogo":
			if not protegido:
				aplicar(no, "em_chamas")
		"veneno":
			var dono := str(sup[c].get("dono", "")) if sup.has(c) else ""
			if not protegido and not (e_jogador and dono == "jogador"):
				aplicar(no, "envenenado")  # R18 (veneno do heroi nao pega nele mesmo)
		"lama":
			aplicar(no, "enlameado")  # R21
		"oleo":
			aplicar(no, "oleoso")  # R22
		"queimado", "cinzas":
			aplicar(no, "fuligem")  # R52
	if t == "agua":
		remover(no, "oleoso")  # R43
	if eletrico.has(c) and not protegido:
		var ja := tem(no, "eletrificado")
		aplicar(no, "molhado")
		aplicar(no, "eletrificado")  # R17
		if not ja:
			aplicar(no, "atordoado")
	var f := _ficha(no)
	_pes_e_rastros(no, f, c, t, chovendo)
	# R48: fumaca densa por 3 s sufoca
	if fumaca.has(c) and not protegido:
		f["fumaca"] = float(f.get("fumaca", 0.0)) + dt
		if float(f["fumaca"]) >= _c("fumaca.sufoca_apos_s", 3.0):
			aplicar(no, "sufocado")
	else:
		f["fumaca"] = 0.0
	# R31: vento forte seca mais rapido
	if Clima.vento_forte() and not chovendo and (f["e"] as Dictionary).has("molhado"):
		f["e"]["molhado"] = float(f["e"]["molhado"]) - dt * _c("vento.seca_molhado_extra", 1.0)
	# R27: chuva molha quem fica exposto
	if chovendo:
		f["chuva"] = float(f["chuva"]) + dt
		if float(f["chuva"]) >= _c("chuva.molha_apos_s", 5.0):
			aplicar(no, "molhado", maxf(_c("estados.molhado.duracao", 15.0) * 0.5, float((f["e"] as Dictionary).get("molhado", 0.0))))
	else:
		f["chuva"] = 0.0
	# R28: perto de fogo por 3 s esquenta (e seca)
	var perto_fogo := false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if tipo_em(c + Vector2i(dx, dy)) == "fogo":
				perto_fogo = true
	if not perto_fogo:
		var r_calor := _c("calor.raio_px", 70.0)
		for q in calor:
			if q.distance_squared_to(no.global_position) <= r_calor * r_calor:
				perto_fogo = true  # tocha ou fogueira esquenta
				break
	if perto_fogo:
		f["calor"] = float(f["calor"]) + dt
		if float(f["calor"]) >= _c("fogo.aquece_apos_s", 3.0):
			aplicar(no, "aquecido")
			remover(no, "resfriado")
	else:
		f["calor"] = 0.0
	# tempo dos estados e dano por segundo
	var e: Dictionary = f["e"]
	var dps := 0.0
	for k in e.keys():
		var antes := float(e[k])
		e[k] = antes - dt
		if (k == "congelado" or k == "atordoado") and float(e[k]) <= 0.0:
			f["imune_imob"] = _c("resistencia_imobilizar_s", 4.0)
		if float(e[k]) <= 0.0:
			e.erase(k)
			continue
		if k == "envenenado" or k == "eletrificado" or k == "sufocado" or (k == "em_chamas" and e_jogador):
			dps += _c("estados.%s.dano_pct_s" % k, 0.0)
	f["imune_imob"] = maxf(0.0, float(f["imune_imob"]) - dt)
	if no.has_method("apply_burn") and float(no.get("burn_timer")) > 0.0 and not e.has("em_chamas"):
		e["em_chamas"] = float(no.get("burn_timer"))  # adapta a queimadura antiga ao estado novo
	if dps > 0.0 and not protegido:
		f["dano"] = float(f["dano"]) + dps * float(no.get("vida_max")) * dt
		f["dano_t"] = float(f.get("dano_t", 0.0)) + dt
		var n := int(floor(float(f["dano"])))
		if n >= 1 and float(f["dano_t"]) >= 1.0:  # um numero por segundo, nao quatro
			f["dano"] = float(f["dano"]) - n
			f["dano_t"] = 0.0
			_ferir(no, n, e_jogador)
	# inimigo em chamas que chegou na beira da agua se apaga
	if not e_jogador and tem(no, "em_chamas"):
		for v in VIZINHOS:
			if tem_agua(c + v):
				aplicar(no, "molhado")
				reacao.emit("apagou", no.global_position)
				if _main != null and _main.has_method("_spawn_floating_text"):
					_main.call("_spawn_floating_text", no.global_position + Vector2(0, -72), "apagou", Color("#9fe8ff"), true)
				break

## R32 pisar num liquido suja os pes; R33 pe sujo em chao limpo deixa rastro; R56 ferido sangra.
func _pes_e_rastros(no: Node2D, f: Dictionary, c: Vector2i, t: String, chovendo: bool) -> void:
	var antes: Vector2i = f.get("cel", c)
	f["cel"] = c
	if antes == c:
		return
	var pes: Dictionary = f.get("pes", {"sub": "", "q": 0.0})
	f["pes"] = pes
	if t in LIQUIDOS:
		pes["sub"] = t
		pes["q"] = minf(_c("rastro.capacidade_pes", 20.0), float(pes["q"]) + _c("rastro.ao_pisar", 5.0))
	elif float(pes["q"]) >= 1.0 and (t == "" or t == "rastro"):
		f["passos"] = int(f.get("passos", 0)) + 1
		if int(f["passos"]) >= int(_c("rastro.a_cada_celulas", 2)):
			f["passos"] = 0
			pes["q"] = float(pes["q"]) - (3.0 if chovendo else 1.0)
			var sub := str(pes["sub"])
			var visivel := not (sub == "agua" and material(c) == Mat.GRAMA)  # grama bebe agua
			if visivel and t == "" and _contar("rastro") < int(_c("rastro.max_rastros", 60)):
				if _por(c, "rastro"):
					sup[c]["sub"] = sub
					sup[c]["ang"] = Vector2(c - antes).angle()
	# sangue de quem esta ferido
	if "vida_max" in no and float(no.get("vida_max")) > 0.0:
		var frac := float(no.get("vida")) / float(no.get("vida_max"))
		if frac > 0.0 and frac < _c("sangue.vida_abaixo", 0.4) and randf() < _c("sangue.chance_por_celula", 0.35):
			var ta := tipo_em(antes)
			if (ta == "" or ta == "rastro") and material(antes) != Mat.AGUA and material(antes) != Mat.NADA:
				_por(antes, "sangue")

func _ferir(no: Node2D, n: int, e_jogador: bool) -> void:
	if e_jogador:
		if no.has_method("_take_raw_damage") and not bool(no.get("is_dying")):
			no.call("_take_raw_damage", n)
	elif no.has_method("receive_damage") and int(no.get("vida")) > 0:
		no.call("receive_damage", n)
	if _main != null and _main.has_method("_spawn_floating_text") and is_instance_valid(no):
		_main.call("_spawn_floating_text", no.global_position + Vector2(0, -30), "-%d" % n, Color("#b8f27a") if tem(no, "envenenado") else Color("#ffb347"))

func _em_zona_segura(no: Node2D) -> bool:
	if bool(no.get("in_safe_zone")) if "in_safe_zone" in no else false:
		return true
	if _main != null and _main.has_method("_is_point_in_safe_zone"):
		return bool(_main.call("_is_point_in_safe_zone", no.global_position))
	return false

# ------------------------------------------------------------------ relampago da tempestade (R30 + R16)
func _relampago() -> void:
	if not ativo or randf() > _c("relampago.chance_cair_perto", 0.35):
		return
	var jogador := _jogador()
	if jogador == null:
		return
	var r := int(_c("relampago.raio_celulas", 10))
	var c := cel(jogador.global_position) + Vector2i(randi_range(-r, r), randi_range(-r, r))
	cair_raio(centro(c))

func cair_raio(pos: Vector2) -> void:
	raios_visuais.append({"pos": pos, "t": 0.35})
	var c := cel(pos)
	if tem_agua(c):
		_eletrificar(c)
	elif _inflamavel(c) and tipo_em(c) == "":
		_acender(c)  # R30 (so pega se o chao estiver seco)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node2D and (e as Node2D).global_position.distance_to(pos) <= celula * 1.6:
			var g := golpe_elemental(e, "raio")
			_ferir(e, maxi(1, int(round(float(e.get("vida_max")) * _c("relampago.dano_pct", 0.08) * float(g["mult"])))), false)
	reacao.emit("relampago", pos)
