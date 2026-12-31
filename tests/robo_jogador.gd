extends Node
# Robo que joga sozinho (offline, Godot 4.6.3). Nao mexe no save: copia antes e devolve no fim.
#
# 1. Entra no modo offline (Guerreiro), como tests/teste_automatico.gd.
# 2. forest_boars e city_eldoria: anda ate cada portal (data/maps.json) e ate 8 pontos livres
#    sorteados com semente fixa, medindo o tempo. Segue a rota da busca em grade (32 px,
#    _is_point_blocked; so passa de uma celula a vizinha se a reta entre os centros for livre,
#    amostrada a cada 8 px) simplificada em retas livres; se andar < 8 px em 3 s num trecho marca
#    "travado" (com os obstaculos perto) e desiste. Alvo sem rota a partir do spawn vira
#    "isolado" (tamanho da ilha).
# 3. Floresta: 5 "Javali Selvagem", heroi com vida alta, ataque basico virado para o alvo,
#    confere que a vida do javali cai e mede o tempo de cada abate (sinal killed). A arena fica
#    so com o javali medido (monstros do mapa a menos de ARENA_LIMPA_PX saem sem pagar abate) e
#    o robo so bate a 80% do alcance (o golpe sai depois da antecipacao).
# 4. Espada de Ferro (data/recipes.json): so cria se o nivel de Ferreiro deixar; nao da materiais.
# 5. Erros de script capturados por um Logger (como CapturaDeErros do teste automatico).
#
# uso: godot --headless --path . res://tests/robo_jogador.tscn
#      (mais rapido que o tempo real: acrescente --fixed-fps 60)
# Saida: user://robo/relatorio.json, uma linha por item e "ROBO: OK n / PROBLEMAS m".
# Codigo de saida 0 se nao houve erro de script, 1 se houve.

const ARQUIVOS_DO_JOGADOR := ["user://arcadia_realms_save.json", "user://hud_layout.json"]
const PASTA_BACKUP := "user://_backup_robo"
const RELATORIO := "user://robo/relatorio.json"
const TEMPO_MAXIMO_S := 600.0  # relogio de parede, o robo inteiro (seguindo rotas leva mais que em reta)
const MAPAS := ["forest_boars", "city_eldoria"]
const PONTOS_POR_MAPA := 8
const SEMENTE := 20261229
const CHEGOU_PX := 24.0
const TRAVADO_PX := 8.0
const TRAVADO_S := 3.0
const ALVO_MAX_S := 45.0  # tempo de jogo por alvo; passou disso desiste ("demorou")
const JAVALIS := 5
const ABATE_MAX_S := 25.0
const ARENA_LIMPA_PX := 700.0  # monstros do mapa (com SLEEP_DISTANCE 1200 eles perseguem de longe)
# Sem GPU o jogo aguenta rodar mais rapido que o tempo real: o robo acelera o relogio do jogo
# (Engine.time_scale) e devolve no fim. Os tempos do relatorio sao em segundos DE JOGO.
# "-- --tempo-real" desliga a aceleracao.
const VELOCIDADE := 4.0

var logger: Object = null
var main: Node = null
var p: Node2D = null
var terminou := false
var inicio_msec := 0
var estourou := false
var erros_script: Array = []
var linhas: Array = []
var oks := 0
var problemas := 0
var rel := {
	"semente": SEMENTE,
	"mapas": {},
	"abates": [],
	"golpe_tira_vida": false,
	"espada": {},
	"erros": [],
}


class CapturaDeErros extends Logger:
	var trava := Mutex.new()
	var erros: Array = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var texto := "%s (%s:%d %s)" % [rationale if not rationale.is_empty() else code, file.get_file(), line, function]
		for bt in _script_backtraces:
			if bt != null and bt.get_frame_count() > 0:
				texto += " <- %s:%d %s" % [bt.get_frame_file(0).get_file(), bt.get_frame_line(0), bt.get_frame_function(0)]
				break
		trava.lock()
		erros.append(texto)
		trava.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func pegar() -> Array:
		trava.lock()
		var copia := erros.duplicate()
		erros.clear()
		trava.unlock()
		return copia


func _ready() -> void:
	inicio_msec = Time.get_ticks_msec()
	print("\n================ ROBO JOGADOR DO PARADISE RPG ================")
	if ClassDB.class_exists("Logger"):
		logger = CapturaDeErros.new()
		OS.add_logger(logger)
	else:
		print("(aviso: esta versao do Godot nao deixa capturar erros; use a 4.6.3)")
	_devolver_backup_esquecido()
	_fazer_backup()
	if not OS.get_cmdline_user_args().has("--tempo-real"):
		Engine.max_physics_steps_per_frame = 16
		Engine.time_scale = VELOCIDADE
	rel["velocidade_do_relogio"] = Engine.time_scale
	rel["tempos_em"] = "segundos de jogo"
	# rede de seguranca: se algo travar de vez, termina mesmo assim (tempo de parede)
	var t := Timer.new()
	t.wait_time = 1.0
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(t)
	t.timeout.connect(func() -> void:
		if not terminou and _segundos_parede() > TEMPO_MAXIMO_S + 15.0:
			_item(false, "o robo passou de %d s e foi encerrado" % int(TEMPO_MAXIMO_S))
			_terminar()
	)
	t.start()
	await _jogar()
	_terminar()


func _segundos_parede() -> float:
	return (Time.get_ticks_msec() - inicio_msec) / 1000.0


func _sem_tempo() -> bool:
	if _segundos_parede() > TEMPO_MAXIMO_S:
		if not estourou:
			estourou = true
			_item(false, "tempo maximo global de %d s acabou; o resto foi pulado" % int(TEMPO_MAXIMO_S))
		return true
	return false


func _item(ok: bool, texto: String) -> void:
	if ok:
		oks += 1
	else:
		problemas += 1
	var linha := ("OK        " if ok else "PROBLEMA  ") + texto
	linhas.append(linha)
	print("  ", linha)


func _coletar_erros(etapa: String) -> void:
	if logger == null:
		return
	var erros: Array = logger.pegar()
	if erros.is_empty():
		return
	var vistos := {}
	for e in erros:
		vistos[e] = int(vistos.get(e, 0)) + 1
	for e in vistos:
		var txt := "%s: %s%s" % [etapa, e, "" if vistos[e] == 1 else " (x%d)" % vistos[e]]
		erros_script.append(txt)
		_item(false, "erro de script em " + txt)


# relogio de FISICA (segundos de jogo que a fisica andou); sob carga o Godot corta passos de
# fisica por frame e o tempo de processo/timers correria sem o jogo andar
var relogio_fisica := 0.0


func _physics_process(delta: float) -> void:
	relogio_fisica += delta


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


# ---------------------------------------------------------------- jogo
func _jogar() -> void:
	var tree := get_tree()
	tree.set_meta("launcher_auto_start_offline", true)
	tree.set_meta("launcher_auto_class", "Guerreiro")
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child.call_deferred(main)
	var espera := 0.0
	while espera < 30.0 and (not is_instance_valid(main) or main.get("player") == null):
		await _esperar(0.25)
		espera += 0.25
	if not is_instance_valid(main) or main.get("player") == null:
		_item(false, "o jogo nao abriu (heroi nao apareceu em 30 s)")
		return
	await _esperar(1.0)
	_coletar_erros("abrir o jogo")
	p = main.get("player")
	_vida_alta()

	for map_id in MAPAS:
		if _sem_tempo():
			break
		await _explorar_mapa(map_id)
		_coletar_erros(map_id)

	if not _sem_tempo():
		await _combate()
		_coletar_erros("combate")
	p.set("touch_input", Vector2.ZERO)
	_espada()
	_coletar_erros("espada")


func _vida_alta() -> void:
	p.set("vida_max", 99999)
	p.set("vida", 99999)


func _carregar(map_id: String, spawn: Vector2 = Vector2.ZERO) -> void:
	p.set("touch_input", Vector2.ZERO)
	main.call("_load_map", map_id, spawn)
	await _esperar(1.5)
	_vida_alta()


func _explorar_mapa(map_id: String) -> void:
	await _carregar(map_id)
	var info := {"carregou": str(main.get("current_map")) == map_id, "spawn": _xy(p.global_position), "alvos": []}
	rel["mapas"][map_id] = info
	if not info["carregou"]:
		_item(false, "%s nao carregou (current_map = %s)" % [map_id, str(main.get("current_map"))])
		return
	var tamanho: Vector2 = main.get("current_map_size")
	info["tamanho"] = _xy(tamanho)
	var spawn: Vector2 = p.global_position
	var alvos: Array = []
	var dados: Dictionary = (main.get("maps") as Dictionary).get(map_id, {})
	for portal in dados.get("portals", []):
		var pos: Vector2 = main.call("_map_data_point", portal.get("pos", []))
		alvos.append({"nome": "portal %s -> %s" % [str(portal.get("label", "?")), str(portal.get("target", "?"))], "pos": pos, "portal": true})
	var rng := RandomNumberGenerator.new()
	rng.seed = SEMENTE + hash(map_id)
	var achados := 0
	var tentativas := 0
	while achados < PONTOS_POR_MAPA and tentativas < 5000:
		tentativas += 1
		var pos := Vector2(rng.randf_range(40.0, tamanho.x - 40.0), rng.randf_range(40.0, tamanho.y - 40.0))
		if bool(main.call("_is_point_blocked", pos)):
			continue
		achados += 1
		alvos.append({"nome": "ponto %d" % achados, "pos": pos, "portal": false})
	if achados < PONTOS_POR_MAPA:
		_item(false, "%s: so achei %d pontos livres em %d tentativas" % [map_id, achados, tentativas])
	# busca em grade uma vez por mapa, a partir do spawn: cada celula guarda a celula de onde veio
	var t_busca := Time.get_ticks_msec()
	chamadas_bloqueio = 0
	var pais := _mapa_alcancavel(spawn, tamanho)
	info["busca"] = {"celulas_alcancaveis": pais.size(), "celula_px": int(CELULA), "ms": Time.get_ticks_msec() - t_busca,
		"ms_preparo": _ms_preparo, "chamadas_is_point_blocked": chamadas_bloqueio, "amostra_px": int(AMOSTRA_PX),
		"arestas_sujas_pct": snappedf(100.0 * (_sujas_hz.count(1) + _sujas_vt.count(1)) / maxf(1.0, _sujas_hz.size() + _sujas_vt.size()), 0.1)}
	for alvo in alvos:
		if _sem_tempo():
			break
		var nome := "%s (%d, %d)" % [alvo["nome"], alvo["pos"].x, alvo["pos"].y]
		var rota := _rota(pais, spawn, alvo["pos"])
		if rota.is_empty():
			# sem rota pelo mapa: nao e travamento do robo, o alvo fica numa ilha separada do spawn
			var iso := _ilha(alvo["pos"], pais, tamanho)
			info["alvos"].append({"alvo": nome, "chegou": false, "isolado": iso, "tempo_s": 0.0})
			_item(false, "%s: %s ISOLADO (sem rota a partir do spawn; ilha de %d celulas%s, %d px ate a celula alcancavel mais proxima em (%d, %d))" % [map_id, nome, iso["celulas_da_ilha"], "+" if iso["ilha_truncada"] else "", iso["distancia_px"], iso["mais_proxima"][0], iso["mais_proxima"][1]])
			continue
		# cada alvo sai do spawn, para um travamento nao contaminar o proximo
		if str(main.get("current_map")) != map_id or p.global_position.distance_to(spawn) > 4.0:
			await _carregar(map_id, spawn)
		var r: Dictionary = await _andar_ate(map_id, alvo["pos"], bool(alvo["portal"]), rota)
		r["alvo"] = nome
		var comp := 0.0
		for k in range(1, rota.size()):
			comp += (rota[k] as Vector2).distance_to(rota[k - 1])
		var reta := spawn.distance_to(alvo["pos"])
		r["rota"] = {"pontos": rota.size(), "comprimento_px": int(comp), "reta_px": int(reta), "razao": snappedf(comp / maxf(1.0, reta), 0.01)}
		info["alvos"].append(r)
		var txt := "%s: %s em %.1f s" % [map_id, nome, r["tempo_s"]]
		if alvo["portal"]:
			txt += " [rota %d px / reta %d px = %.2f]" % [r["rota"]["comprimento_px"], r["rota"]["reta_px"], r["rota"]["razao"]]
		if r["chegou"]:
			if r.has("levou_para"):
				txt += " (portal levou para %s)" % r["levou_para"]
			_item(true, txt)
		elif r["travado_em"] != null:
			_item(false, txt + " TRAVADO em (%d, %d) [%s] no trecho %d/%d indo para (%d, %d)" % [r["travado_em"][0], r["travado_em"][1], r.get("bloqueio", "?"), r.get("trecho", 0), rota.size() - 1, r.get("indo_para", [0, 0])[0], r.get("indo_para", [0, 0])[1]] + ("" if not r.has("colidiu_com") else " colidiu com " + str(r["colidiu_com"])) + _texto_obstaculo(r.get("obstaculos_perto", [])))
		else:
			_item(false, txt + " NAO CHEGOU (%s, parou a %d px)" % [r.get("motivo", "?"), r.get("faltou_px", 0)])


const CELULA := 32.0


func _celula(pos: Vector2) -> Vector2i:
	return Vector2i(int(pos.x / CELULA), int(pos.y / CELULA))


var _cache_mapa := ""
# aresta "suja" (1): algo que bloqueia (obstaculo, mascara fechada) pode cair na faixa que as
# amostras da reta entre os dois centros testam, contando as sondas de _is_point_blocked
# (+-12 x, +-10 y). Aresta limpa (0): toda a faixa esta livre, dispensa amostrar (corta o custo).
# _sujas_hz[(x, y)] = aresta (x, y)-(x+1, y); _sujas_vt[(x, y)] = aresta (x, y)-(x, y+1)
var _sujas_hz := PackedByteArray()
var _sujas_vt := PackedByteArray()
var _sujas_w := 0
var _sujas_h := 0
var _tam_cache := Vector2.ZERO
var _ms_preparo := 0
const SONDA_X := 12.0
const SONDA_Y := 10.0
# faixa testada por uma aresta, relativa ao canto da celula de menor indice: [x0, x1, y0, y1]
# (= [4, 60, 6, 26] e [4, 28, 6, 58]; _vizinho_ok usa esses numeros direto, por velocidade)
const FAIXA_HZ := [CELULA * 0.5 - SONDA_X, CELULA * 1.5 + SONDA_X, CELULA * 0.5 - SONDA_Y, CELULA * 0.5 + SONDA_Y]
const FAIXA_VT := [CELULA * 0.5 - SONDA_X, CELULA * 0.5 + SONDA_X, CELULA * 0.5 - SONDA_Y, CELULA * 1.5 + SONDA_Y]


# chamar no comeco de cada busca (_mapa_alcancavel, _ilha): refaz os caches se o mapa mudou
func _conferir_cache() -> void:
	var mapa := str(main.get("current_map"))
	if mapa != _cache_mapa:
		_cache_mapa = mapa
		_montar_sujas()


# marca as arestas cuja faixa encosta em r (conservador: +1 px)
func _marcar_faixa(arr: PackedByteArray, faixa: Array, r: Rect2) -> void:
	var x0 := maxi(0, floori((r.position.x - 1.0 - faixa[1]) / CELULA))
	var x1 := mini(_sujas_w - 1, floori((r.end.x + 1.0 - faixa[0]) / CELULA))
	var y0 := maxi(0, floori((r.position.y - 1.0 - faixa[3]) / CELULA))
	var y1 := mini(_sujas_h - 1, floori((r.end.y + 1.0 - faixa[2]) / CELULA))
	for yy in range(y0, y1 + 1):
		var base := yy * _sujas_w
		for xx in range(x0, x1 + 1):
			arr[base + xx] = 1


func _marcar_sujas(r: Rect2) -> void:
	_marcar_faixa(_sujas_hz, FAIXA_HZ, r)
	_marcar_faixa(_sujas_vt, FAIXA_VT, r)


func _montar_sujas() -> void:
	var t0 := Time.get_ticks_msec()
	var tam: Vector2 = main.get("current_map_size")
	_tam_cache = tam
	_sujas_w = int(tam.x / CELULA) + 2
	_sujas_h = int(tam.y / CELULA) + 2
	_sujas_hz = PackedByteArray()
	_sujas_hz.resize(_sujas_w * _sujas_h)
	_sujas_vt = PackedByteArray()
	_sujas_vt.resize(_sujas_w * _sujas_h)
	_ms_preparo = 0
	if _cache_mapa == "bat_cave":  # caverna antiga tem teste proprio de chao: sempre amostra
		_sujas_hz.fill(1)
		_sujas_vt.fill(1)
		return
	_sujas_hz.fill(0)
	_sujas_vt.fill(0)
	for o in main.get("solid_obstacles"):
		_marcar_sujas(main.call("_obstacle_world_rect", o))
	var img: Image = main.get("forest_walk_image")
	if img != null:
		var cel := maxf(1.0, float(main.get("forest_walk_cell")))
		var w := img.get_width()
		var h := img.get_height()
		var r8 := img.duplicate() as Image
		if r8.is_compressed():
			r8.decompress()
		r8.convert(Image.FORMAT_R8)  # canal r, o mesmo que _is_forest_walkable le (r > 0.5 = livre)
		var bytes := r8.get_data()
		for py in h:
			var base := py * w
			var ini := -1
			for px in w + 1:
				var fechado := px < w and bytes[base + px] <= 127
				if fechado and ini < 0:
					ini = px
				elif not fechado and ini >= 0:
					_marcar_sujas(Rect2(ini * cel, py * cel, (px - ini) * cel, cel))
					ini = -1
		# fora da mascara conta como fechado
		_marcar_sujas(Rect2(w * cel, 0, tam.x + CELULA, tam.y + CELULA))
		_marcar_sujas(Rect2(0, h * cel, tam.x + CELULA, tam.y + CELULA))
	_ms_preparo = Time.get_ticks_msec() - t0


# pode ir da celula c para a vizinha n: o centro de n livre E a reta entre os centros livre
# (amostra de AMOSTRA_PX). So o centro nao basta: as sondas de +-10/+-12 px de _is_point_blocked
# deixam faixas sem teste entre dois centros (ex.: arvore tree_small_c45 da floresta em y 5018-5030)
func _vizinho_ok(c: Vector2i, n: Vector2i) -> bool:
	if _bloqueado(_centro(n)):
		return false
	# aresta limpa (ver _sujas_hz/_sujas_vt) dispensa as amostras; b = celula de menor indice
	var bx := mini(c.x, n.x)
	var by := mini(c.y, n.y)
	if bx >= 0 and by >= 0 and bx < _sujas_w and by < _sujas_h:
		var ox := bx * CELULA
		var oy := by * CELULA
		# borda: _is_point_blocked fecha a 18 px da beira do mapa
		if ox + 4.0 >= 19.0 and oy + 6.0 >= 19.0:
			if c.y == n.y:
				if ox + 60.0 <= _tam_cache.x - 19.0 and oy + 26.0 <= _tam_cache.y - 19.0 and _sujas_hz[by * _sujas_w + bx] == 0:
					return true
			elif ox + 28.0 <= _tam_cache.x - 19.0 and oy + 58.0 <= _tam_cache.y - 19.0 and _sujas_vt[by * _sujas_w + bx] == 0:
				return true
	return _reta_livre(_centro(c), _centro(n), false)


# busca em largura numa grade de 32 px usando _is_point_blocked (o mesmo teste do jogo);
# devolve as celulas que se alcancam a partir do spawn; o valor de cada uma e a celula-pai
# (de onde a busca veio), para montar a rota; a origem e pai dela mesma
func _mapa_alcancavel(origem: Vector2, tamanho: Vector2) -> Dictionary:
	_conferir_cache()
	var vistos := {}
	var fila: Array = [_celula(origem)]
	vistos[fila[0]] = fila[0]
	var limite := Vector2i(int(tamanho.x / CELULA), int(tamanho.y / CELULA))
	var i := 0
	while i < fila.size():
		var c: Vector2i = fila[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x > limite.x or n.y > limite.y or vistos.has(n):
				continue
			if not _vizinho_ok(c, n):
				continue
			vistos[n] = c
			fila.append(n)
	return vistos


func _centro(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELULA


var chamadas_bloqueio := 0


func _bloqueado(pos: Vector2) -> bool:
	chamadas_bloqueio += 1
	return bool(main.call("_is_point_blocked", pos))


const AMOSTRA_PX := 8.0  # era 16: deixava passar arvores pequenas entre duas amostras


# reta livre se nenhuma amostra a cada AMOSTRA_PX (e o ponto final, se testar_fim) esta bloqueada
func _reta_livre(a: Vector2, b: Vector2, testar_fim: bool = true) -> bool:
	var n := int(ceil(a.distance_to(b) / AMOSTRA_PX))
	for k in range(1, n + 1 if testar_fim else n):
		if _bloqueado(a.lerp(b, float(k) / n)):
			return false
	return true


# rota (lista de pontos, comeca na origem e termina no alvo) pela grade; vazia se nao existe
func _rota(pais: Dictionary, origem: Vector2, alvo: Vector2) -> Array:
	var ca := _celula(alvo)
	var fim = null
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if pais.has(ca + d):
			fim = ca + d
			break
	if fim == null:
		return []
	var celulas: Array = [fim]
	var c: Vector2i = fim
	while pais[c] != c:
		c = pais[c]
		celulas.append(c)
	celulas.reverse()
	var pontos: Array = [origem]
	for k in range(1, celulas.size()):
		pontos.append(_centro(celulas[k]))
	pontos.append(alvo)
	# simplifica: de cada ponto, pula para o mais distante ainda visivel em reta livre
	var simples: Array = [pontos[0]]
	var i := 0
	while i < pontos.size() - 1:
		var j := i + 1
		while j + 1 < pontos.size() and _reta_livre(pontos[i], pontos[j + 1]):
			j += 1
		simples.append(pontos[j])
		i = j
	return simples


# alvo sem rota: tamanho da ilha (celulas livres ligadas ao alvo) e a celula alcancavel mais proxima
func _ilha(alvo: Vector2, pais: Dictionary, tamanho: Vector2) -> Dictionary:
	var limite := Vector2i(int(tamanho.x / CELULA), int(tamanho.y / CELULA))
	_conferir_cache()
	var inicio := _celula(alvo)
	var vistos := {inicio: true}
	var fila: Array = [inicio]
	var i := 0
	var teto := 40000
	while i < fila.size() and fila.size() < teto:
		var c: Vector2i = fila[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x > limite.x or n.y > limite.y or vistos.has(n):
				continue
			if not _vizinho_ok(c, n):
				continue
			vistos[n] = true
			fila.append(n)
	var melhor := Vector2.ZERO
	var melhor_d := INF
	for c in pais:
		var dd := _centro(c).distance_to(alvo)
		if dd < melhor_d:
			melhor_d = dd
			melhor = _centro(c)
	var cx := []
	for c in fila:
		cx.append(_centro(c))
	var caixa := Rect2(alvo, Vector2.ZERO)
	for v in cx:
		caixa = caixa.expand(v)
	return {"celulas_da_ilha": fila.size(), "ilha_truncada": fila.size() >= teto, "area_px2": int(fila.size() * CELULA * CELULA),
		"caixa_da_ilha": [int(caixa.position.x), int(caixa.position.y), int(caixa.end.x), int(caixa.end.y)],
		"distancia_px": int(melhor_d), "mais_proxima": _xy(melhor)}


const PASSOU_PX := 14.0  # perto assim de um ponto intermediario da rota, segue para o proximo


func _andar_ate(map_id: String, alvo: Vector2, eh_portal: bool, rota: Array = []) -> Dictionary:
	var tree := get_tree()
	var t := 0.0
	var ref_pos: Vector2 = p.global_position
	var ref_t := 0.0
	if rota.is_empty():
		rota = [p.global_position, alvo]
	var k := 1  # ponto da rota que o heroi esta buscando
	var comp := 0.0
	for q in range(1, rota.size()):
		comp += (rota[q] as Vector2).distance_to(rota[q - 1])
	# rota longa precisa de mais tempo: 2x o tempo andando na velocidade do heroi + folga
	var vel := maxf(60.0, float(p.get("velocidade_movimento")))
	var max_s := maxf(ALVO_MAX_S, comp / vel * 2.0 + 10.0)
	var r := {"tempo_s": 0.0, "chegou": false, "travado_em": null, "distancia_inicial_px": int(p.global_position.distance_to(alvo))}
	while true:
		# conta tempo de FISICA: com a maquina lenta o Godot corta passos de fisica por frame e o
		# tempo de processo correria sem o heroi andar (travamento falso)
		await tree.physics_frame
		t += get_physics_process_delta_time()
		if not is_instance_valid(p):
			r["motivo"] = "heroi sumiu"
			break
		if str(main.get("current_map")) != map_id:
			r["chegou"] = true
			r["levou_para"] = str(main.get("current_map"))
			if not eh_portal:
				r["obs"] = "entrou num portal no caminho"
			break
		if (alvo - p.global_position).length() <= (40.0 if eh_portal else CHEGOU_PX):
			r["chegou"] = true
			break
		# chegou perto do ponto intermediario: proximo trecho (o relogio de "parado" recomeca)
		while k < rota.size() - 1 and p.global_position.distance_to(rota[k]) <= PASSOU_PX:
			k += 1
			ref_pos = p.global_position
			ref_t = t
		var falta: Vector2 = (rota[k] as Vector2) - p.global_position
		p.set("touch_input", falta.normalized())
		if t - ref_t >= TRAVADO_S:
			if p.global_position.distance_to(ref_pos) < TRAVADO_PX:
				r["travado_em"] = _xy(p.global_position)
				r["trecho"] = k
				r["indo_para"] = _xy(rota[k])
				# o que segura o heroi: "mapa" = _is_point_blocked ve parede/agua logo a frente;
				# "colisao_fisica" = o mapa diz livre, mas algo (corpo fisico) nao deixa passar
				var frente: Vector2 = p.global_position + falta.normalized() * 20.0
				r["bloqueio"] = "mapa" if bool(main.call("_is_point_blocked", frente)) else "colisao_fisica"
				var cb := p as CharacterBody2D
				if cb != null and cb.get_slide_collision_count() > 0:
					var col: Object = cb.get_slide_collision(cb.get_slide_collision_count() - 1).get_collider()
					if col is Node:
						r["colidiu_com"] = "%s (%s)" % [str((col as Node).get_path()), (col as Node).get_class()]
				r["obstaculos_perto"] = _obstaculos_perto_json(p.global_position, map_id)
				break
			ref_pos = p.global_position
			ref_t = t
		if t > max_s:
			r["motivo"] = "demorou mais de %d s (trecho %d/%d)" % [int(max_s), k, rota.size() - 1]
			break
		if _sem_tempo():
			r["motivo"] = "tempo global acabou"
			break
	if is_instance_valid(p):
		p.set("touch_input", Vector2.ZERO)
		if not r["chegou"]:
			r["faltou_px"] = int(p.global_position.distance_to(alvo))
	r["tempo_s"] = snappedf(t, 0.01)
	return r


const OBSTACULOS_RAIO_PX := 48.0
var _props_kit: Array = []  # [{"nome", "pos", "rect"}] de data/forest_kit.json (so leitura)


# obstaculos solidos (main._obstaculos_perto) numa caixa em volta do ponto, como [x, y, w, h];
# na floresta tenta dizer qual prop do forest_kit.json e (mesma caixa de colisao)
func _obstaculos_perto_json(pos: Vector2, map_id: String) -> Array:
	var lista: Array = []
	if not main.has_method("_obstaculos_perto"):
		return lista
	var caixa := Rect2(pos - Vector2.ONE * OBSTACULOS_RAIO_PX, Vector2.ONE * OBSTACULOS_RAIO_PX * 2.0)
	for o in main.call("_obstaculos_perto", caixa):
		var rr: Rect2 = main.call("_obstacle_world_rect", o)
		if not rr.intersects(caixa):
			continue
		var item := {"tipo": str(o.get("type", "rect")), "rect": [snappedf(rr.position.x, 0.1), snappedf(rr.position.y, 0.1), snappedf(rr.size.x, 0.1), snappedf(rr.size.y, 0.1)],
			"distancia_px": int(_distancia_rect(rr, pos))}
		var prop := _prop_do_kit(rr, map_id)
		if not prop.is_empty():
			item["prop"] = prop["nome"]
			item["prop_pos"] = prop["pos"]
		lista.append(item)
	lista.sort_custom(func(x, y) -> bool: return x["distancia_px"] < y["distancia_px"])
	return lista


func _texto_obstaculo(lista: Array) -> String:
	if lista.is_empty():
		return ""
	var o: Dictionary = lista[0]
	return " | obstaculo mais perto: %s rect %s a %d px (%d no raio de %d px)" % [str(o.get("prop", o["tipo"])) + ("" if not o.has("prop_pos") else " em " + str(o["prop_pos"])), str(o["rect"]), o["distancia_px"], lista.size(), int(OBSTACULOS_RAIO_PX)]


func _distancia_rect(rr: Rect2, pos: Vector2) -> float:
	var q := Vector2(clampf(pos.x, rr.position.x, rr.end.x), clampf(pos.y, rr.position.y, rr.end.y))
	return q.distance_to(pos)


func _prop_do_kit(rr: Rect2, map_id: String) -> Dictionary:
	if map_id != "forest_boars" and map_id != "world_reset":
		return {}
	if _props_kit.is_empty():
		var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/forest_kit.json"))
		if typeof(dados) != TYPE_DICTIONARY:
			return {}
		for pr in (dados as Dictionary).get("props", []):
			var col: Array = pr.get("collision", [])
			var ps: Array = pr.get("pos", [])
			if col.size() < 4 or ps.size() < 2:
				continue
			var pp := Vector2(float(ps[0]), float(ps[1]))
			_props_kit.append({"nome": str(pr.get("texture", "?")).get_file().get_basename(), "pos": [snappedf(pp.x, 0.1), snappedf(pp.y, 0.1)],
				"rect": Rect2(pp + Vector2(float(col[0]), float(col[1])), Vector2(float(col[2]), float(col[3])))})
	for pr in _props_kit:
		var kr: Rect2 = pr["rect"]
		if kr.position.distance_to(rr.position) < 2.0 and kr.size.distance_to(rr.size) < 2.0:
			return pr
	return {}


# ---------------------------------------------------------------- combate
func _combate() -> void:
	await _carregar("forest_boars")
	# lugar livre longe dos portais e fora da zona segura (la o ataque e bloqueado)
	var tamanho: Vector2 = main.get("current_map_size")
	var rng := RandomNumberGenerator.new()
	rng.seed = SEMENTE + 7
	var arena := Vector2.ZERO
	for i in 3000:
		var pos := Vector2(rng.randf_range(300.0, tamanho.x - 300.0), rng.randf_range(300.0, tamanho.y - 300.0))
		if bool(main.call("_is_point_blocked", pos)) or bool(main.call("_is_point_in_safe_zone", pos)):
			continue
		var livre := true
		for d in [Vector2(80, 0), Vector2(-80, 0), Vector2(0, 80), Vector2(0, -80)]:
			if bool(main.call("_is_point_blocked", pos + d)):
				livre = false
				break
		if livre:
			arena = pos
			break
	if arena == Vector2.ZERO:
		_item(false, "combate: nao achei lugar livre fora da zona segura na floresta")
		return
	await _carregar("forest_boars", arena)
	await _esperar(0.5)
	if bool(p.get("in_safe_zone")):
		_item(false, "combate: heroi ficou em zona segura em (%d, %d)" % [p.global_position.x, p.global_position.y])
	var dados: Dictionary = (main.get("enemies_db") as Dictionary).get("Javali Selvagem", {})
	if dados.is_empty():
		_item(false, "combate: 'Javali Selvagem' nao existe em enemies_db")
		return
	var golpe_tirou := false
	var intrusos_total := 0
	for i in JAVALIS:
		if _sem_tempo():
			break
		_vida_alta()
		# arena so com o javali medido: monstros do mapa que chegam perto roubam a ficha de ataque e,
		# mais perto do heroi, recebem o golpe (o ataque acerta o inimigo MAIS PROXIMO). Medido em
		# 2026-12-31: era a causa dos abates "NAO morreu em 25 s" (ate 21 de 23 golpes no intruso).
		intrusos_total += _tirar_intrusos(null, ARENA_LIMPA_PX)
		var e: Node2D = main.ENEMY_SCENE.instantiate()
		main.world.add_child(e)
		var a := TAU * i / JAVALIS + 0.4
		e.global_position = p.global_position + Vector2(cos(a), sin(a) * 0.7) * 90.0
		e.setup("Javali Selvagem", dados, p)
		var morto := [false]
		e.killed.connect(func(_x) -> void: morto[0] = true)
		var vida_inicial := int(e.get("vida"))
		var menor_vida := vida_inicial
		var golpes := 0
		var t := 0.0
		var golpes_sem_dano := 0
		# tempo de FISICA, como em _andar_ate: sob carga o tempo de processo corre sem o jogo andar
		var t0 := relogio_fisica
		while not morto[0] and t < ABATE_MAX_S and not _sem_tempo():
			await get_tree().physics_frame
			t = relogio_fisica - t0
			if not is_instance_valid(e) or morto[0]:
				break
			_vida_alta()
			intrusos_total += _tirar_intrusos(e, ARENA_LIMPA_PX)  # renascidos que chegam no meio da luta
			var falta: Vector2 = e.global_position - p.global_position
			# o golpe sai depois da antecipacao: bater no limite do alcance erra quem se mexe
			if falta.length() > float(p.get("alcance")) * 0.8:
				p.set("touch_input", falta.normalized())
				continue
			# encostado: vira para o javali (toque bem leve) e bate
			p.set("touch_input", falta.normalized() * 0.08)
			if bool(p.get("can_attack")):
				var antes := int(e.get("vida"))
				p.set("attack_timer", 0.0)
				p.call("basic_attack")
				golpes += 1
				await _esperar(0.35)
				t = relogio_fisica - t0
				if is_instance_valid(e) and not morto[0]:
					var depois := int(e.get("vida"))
					if depois < antes:
						golpe_tirou = true
					else:
						golpes_sem_dano += 1
					menor_vida = mini(menor_vida, depois)
				else:
					golpe_tirou = true
		p.set("touch_input", Vector2.ZERO)
		var ab := {"tempo_s": snappedf(t, 0.01), "morreu": morto[0], "golpes": golpes, "golpes_sem_dano": golpes_sem_dano, "vida_inicial": vida_inicial}
		if not morto[0]:
			ab["vida_final"] = int(e.get("vida")) if is_instance_valid(e) else -1
			ab["tempo_s"] = null
		rel["abates"].append(ab)
		if morto[0]:
			_item(true, "abate %d: Javali Selvagem em %.1f s (%d golpes, vida %d)" % [i + 1, t, golpes, vida_inicial])
		else:
			_item(false, "abate %d: Javali Selvagem NAO morreu em %.0f s (%d golpes, vida %d -> %d)" % [i + 1, t, golpes, vida_inicial, ab["vida_final"]])
		if is_instance_valid(e) and not morto[0]:
			e.queue_free()
		await _esperar(0.3)
	rel["intrusos_tirados_da_arena"] = intrusos_total
	rel["golpe_tira_vida"] = golpe_tirou
	if golpe_tirou:
		_item(true, "golpe tira vida do javali")
	else:
		_item(false, "golpe_sem_dano: o ataque basico nao tirou vida de nenhum javali")


# Tira da cena os monstros do mapa perto do heroi (menos o javali medido). Sem sinal killed:
# nao paga XP/drop nem agenda renascimento. Devolve quantos tirou.
func _tirar_intrusos(manter: Node, raio: float) -> int:
	var n := 0
	for o in get_tree().get_nodes_in_group("enemies"):
		if o == manter or not is_instance_valid(o) or o.is_queued_for_deletion():
			continue
		if (o as Node2D).global_position.distance_to(p.global_position) < raio:
			o.remove_from_group("enemies")
			o.queue_free()
			n += 1
	return n


# ---------------------------------------------------------------- espada
func _espada() -> void:
	var receitas := CraftingSystem.load_recipes()
	var receita: Dictionary = receitas.get("Espada de Ferro", {})
	if receita.is_empty():
		rel["espada"] = {"permitido": false, "motivo": "receita 'Espada de Ferro' nao existe em data/recipes.json"}
		_item(false, "espada: receita nao existe")
		return
	var prof: Object = main.get("profissoes")
	var exigido := int(receita.get("profession_level_required", 1))
	var nivel := int(prof.call("nivel", "blacksmithing")) if prof != null else 0
	var falta := {}
	var mats: Dictionary = receita.get("materials", {})
	var inv: Object = p.get("inventory")
	for m in mats:
		var tem := int(inv.items.get(str(m), 0))
		if tem < int(mats[m]):
			falta[str(m)] = {"tem": tem, "precisa": int(mats[m])}
	var ouro := int(p.get("ouro"))
	if ouro < int(receita.get("gold", 0)):
		falta["ouro"] = {"tem": ouro, "precisa": int(receita.get("gold", 0))}
	var e := {"nivel_ferreiro": nivel, "nivel_exigido": exigido, "faltando": falta}
	if prof == null or nivel < exigido:
		e["permitido"] = false
		e["motivo"] = "Ferreiro nivel %d, a receita pede nivel %d" % [nivel, exigido]
		rel["espada"] = e
		_item(true, "espada: nao permitida (%s); falta %s" % [e["motivo"], _texto_falta(falta)])
		return
	var t0 := Time.get_ticks_usec()
	var pode := CraftingSystem.can_craft(p, receita)
	e["permitido"] = pode
	if not pode:
		e["motivo"] = "sem materiais/ouro: " + _texto_falta(falta)
		rel["espada"] = e
		_item(true, "espada: nivel ok, mas %s" % e["motivo"])
		return
	var criou := CraftingSystem.craft(p, receita)
	e["criou"] = criou
	e["tempo_s"] = (Time.get_ticks_usec() - t0) / 1000000.0
	rel["espada"] = e
	_item(criou, "espada: craft %s em %.4f s" % ["ok" if criou else "FALHOU", e["tempo_s"]])


func _texto_falta(falta: Dictionary) -> String:
	if falta.is_empty():
		return "nada"
	var partes := []
	for k in falta:
		partes.append("%s %d/%d" % [k, falta[k]["tem"], falta[k]["precisa"]])
	return ", ".join(partes)


func _xy(v: Vector2) -> Array:
	return [int(round(v.x)), int(round(v.y))]


# ---------------------------------------------------------------- fim
func _terminar() -> void:
	if terminou:
		return
	terminou = true
	_coletar_erros("final")
	if main != null and is_instance_valid(main):
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_devolver_backup()
	Engine.time_scale = 1.0
	rel["erros"] = erros_script
	rel["resumo"] = {"ok": oks, "problemas": problemas, "segundos_parede": snappedf(_segundos_parede(), 0.1)}
	rel["linhas"] = linhas
	DirAccess.make_dir_recursive_absolute(RELATORIO.get_base_dir())
	var f := FileAccess.open(RELATORIO, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rel, "  "))
		f.close()
	print("\n==============================================================")
	print("relatorio: ", ProjectSettings.globalize_path(RELATORIO))
	print("ROBO: OK %d / PROBLEMAS %d" % [oks, problemas])
	print("==============================================================\n")
	get_tree().quit(0 if erros_script.is_empty() else 1)


# ---------------------------------------------------------------- save do jogador
func _fazer_backup() -> void:
	DirAccess.make_dir_recursive_absolute(PASTA_BACKUP)
	var lista := []
	for path in ARQUIVOS_DO_JOGADOR:
		if FileAccess.file_exists(path):
			DirAccess.copy_absolute(path, PASTA_BACKUP.path_join(path.get_file()))
			lista.append(path)
	var f := FileAccess.open(PASTA_BACKUP.path_join("lista.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(lista))
	f.close()


func _devolver_backup() -> void:
	var lista_path := PASTA_BACKUP.path_join("lista.json")
	if not FileAccess.file_exists(lista_path):
		return
	var lista: Variant = JSON.parse_string(FileAccess.get_file_as_string(lista_path))
	if typeof(lista) != TYPE_ARRAY:
		return
	for path in ARQUIVOS_DO_JOGADOR:
		var copia := PASTA_BACKUP.path_join(path.get_file())
		if (lista as Array).has(path) and FileAccess.file_exists(copia):
			DirAccess.copy_absolute(copia, path)
			DirAccess.remove_absolute(copia)
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)  # nao existia antes do robo
	DirAccess.remove_absolute(lista_path)
	DirAccess.remove_absolute(PASTA_BACKUP)
	print("(seu save foi devolvido como estava antes do robo)")


func _devolver_backup_esquecido() -> void:
	if FileAccess.file_exists(PASTA_BACKUP.path_join("lista.json")):
		print("(um robo anterior caiu no meio: devolvendo o save guardado)")
		_devolver_backup()
