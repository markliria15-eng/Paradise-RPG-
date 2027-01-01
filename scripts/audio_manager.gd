extends Node
# Efeitos sonoros curtos: assets/audio/sfx/<nome>.wav (gerados por tools/audio/gerar_efeitos.py).
# Uso: AudioManager.play_sfx("moeda"). Nomes antigos (ui_click, level_up...) viram os novos.
# Volume em Menu > Configuracoes (game_extras.gd grava em sfx_volume).

const SFX_DIR := "res://assets/audio/sfx/"
const ALIASES := {"ui_click": "clique", "ui_open": "abrir", "ui_close": "clique", "equip": "item",
	"buy": "moeda", "level_up": "nivel", "rare_drop": "item", "error": "erro"}
const POOL_SIZE := 8
const UI_SONS := ["clique", "abrir", "moeda", "item", "erro", "missao_aceita", "missao_concluida", "nivel", "vitoria"]
const MAX_VARIANTES := 6
# Sons posicionais (2026-12-29): vozes dos monstros saem do lado certo da tela, baixinhas
# e abaixam sozinhas quando o heroi acerta (o golpe tem de aparecer por cima delas).
const POOL_2D := 6
const MAX_VOZES_MONSTRO := 3
const VOZ_BASE_DB := -9.0      # vozes bem abaixo dos golpes (antes -4 dB como os outros SFX)
const VOZ_DUCK_DB := -5.0      # quanto as vozes abaixam no acerto do heroi
# Mixagem final (2026-12-30, critica do jurado de som): no maximo MAX_POR_SOM copias do mesmo
# som tocando juntas (a seguinte rouba a mais antiga). Master: compressor suave (cola, so
# pega os picos da luta) + limitador duro com teto -1,5 dB (true peak abaixo de -1 dBTP) e
# ganho para o integrado ficar perto de -16 LUFS. A luta fica onde estava (o limitador segura) e
# o ambiente sobe ~5 dB e abaixa menos no acerto: salto luta x ambiente (S, mediana) de 10,8
# para ~6 LU; pico de luta x ambiente de 18 para 13 LU (medir: tools/audio/medir_mix.py).
const MAX_POR_SOM := 3
const MAX_POR_VOZ := 2          # vozes de monstro: no maximo 2 do mesmo grunhido
const AMBIENTE_GANHO_DB := -4.0  # ganho extra so do ambiente (ciclo 5: -1 -> -4, S ~-25 LUFS)
# Ciclo 5 (jurado de som: golpe leve so 6-8 dB acima do fundo, alvo 12): ducking de combate.
# Cada acerto do heroi segura o ambiente LUTA_DUCK_DB abaixo; sem acerto por LUTA_SEGURA s ele
# volta devagar (LUTA_VOLTA s, curva que devolve a maior parte no comeco: sem "vacuo" no fim da luta).
const LUTA_DUCK_DB := -3.0
const LUTA_DESCE := 0.15
const LUTA_SEGURA := 0.25
const LUTA_VOLTA := 1.6
# abates empilhados: no maximo MAX_MORTE copias do mesmo som de morte juntas, -3 dB por copia
# extra; a terceira nao toca (antes roubava a mais antiga e dava novo estalo por cima)
const SONS_MORTE := ["morte_javali", "baque_morte"]
const MAX_MORTE := 2
const MORTE_EXTRA_DB := -3.0
# coleta em rajada (varios drops do giro pegos no mesmo instante somavam 5 "item" + 3 "moeda"
# em 0,5 s por cima do abate: era o pico da gravacao). Intervalo minimo e -6 dB durante a luta.
const SONS_COLETA := ["item", "moeda"]
const COLETA_GAP := 0.12
const COLETA_LUTA_DB := -6.0
const MASTER_LIMITE_DB := -1.5
const MASTER_GANHO_DB := 7.5    # entra no limitador (pre_gain)

var sfx_volume := 0.8
var streams: Dictionary = {}
var pool: Array = []
var next_player := 0
var last_played: Dictionary = {}
var ui_pool: Array = []
var next_ui := 0
var variantes: Dictionary = {}     # nome -> [streams _1.._N]
var ultima_variante: Dictionary = {}
var _duck_tween: Tween
var pool_2d: Array = []
var next_2d := 0
var som_posicional := true   # Configuracoes; desligado: play_sfx_em vira play_sfx (celular fraco)
var vozes_monstros := true   # Configuracoes; desligado: monstros ficam mudos
var _duck_vozes := 0.0        # dB somado as vozes tocando (vai a VOZ_DUCK_DB no acerto e volta)
var _duck_vozes_tween: Tween
var _duck_golpe := 0.0   # dB do abaixar rapido de cada acerto (volta em 0,25 s)
var _duck_luta := 0.0    # dB do ducking de combate (0 = fora da luta, LUTA_DUCK_DB = lutando)
var _luta_t := 0.0       # tempo desde o ultimo acerto (so conta com a luta ativa)
var _luta_volta := LUTA_VOLTA
var _luta_ativa := false
var _relogio := 0.0      # s de jogo sem a camera lenta (min_gap); igual ao relogio real no celular

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_criar_buses()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.bus = "SFX"
		add_child(p)
		pool.append(p)
	for i in 2:
		var u := AudioStreamPlayer.new()
		u.name = "Ui%d" % i
		u.bus = "UI"
		add_child(u)
		ui_pool.append(u)
	for i in POOL_2D:
		var q := AudioStreamPlayer2D.new()
		q.name = "Sfx2D%d" % i
		q.bus = "SFX"
		q.max_distance = 1100.0
		q.attenuation = 1.4
		q.panning_strength = 2.5  # x0.5 do projeto; monstro do lado da tela puxa uns 6 dB, sem sumir do outro
		add_child(q)
		pool_2d.append(q)

# Buses (2026-12-29): SFX (compressor), UI e Ambiente separados; limitador no Master.
func _criar_buses() -> void:
	for nome in ["SFX", "UI", "Ambiente"]:
		if AudioServer.get_bus_index(nome) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nome)
			AudioServer.set_bus_send(i, "Master")
	var amb := AudioServer.get_bus_index("Ambiente")
	if AMBIENTE_GANHO_DB != 0.0 and AudioServer.get_bus_effect_count(amb) == 0:
		var a := AudioEffectAmplify.new()
		a.volume_db = AMBIENTE_GANHO_DB
		AudioServer.add_bus_effect(amb, a)
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var c := AudioEffectCompressor.new()
		c.threshold = -12.0
		c.ratio = 3.0
		c.attack_us = 5000.0
		c.release_ms = 120.0
		AudioServer.add_bus_effect(sfx, c)
	_montar_master()

# Master: compressor suave -> limitador duro. Dois efeitos baratos (sem lookahead longo),
# leves no celular. Troca o AudioEffectLimiter antigo (sem teto real) se ele estiver la.
func _montar_master() -> void:
	for k in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		var e := AudioServer.get_bus_effect(0, k)
		if e is AudioEffectHardLimiter:
			return  # ja montado
		if e is AudioEffectLimiter:
			AudioServer.remove_bus_effect(0, k)
	var c := AudioEffectCompressor.new()
	# o detector olha o pico da amostra: golpe chega a ~-1 dBFS, ambiente fica abaixo de -12.
	# Limiar -9 / 2:1 tira ~4 dB so do pico dos golpes (com -16 tirava ~9 dB e matava a luta)
	c.threshold = -9.0
	c.ratio = 2.0
	c.attack_us = 8000.0  # 8 ms: deixa passar o estalo do golpe (transiente) antes de agir
	c.release_ms = 160.0
	c.gain = 0.0
	AudioServer.add_bus_effect(0, c)
	var l := AudioEffectHardLimiter.new()
	l.ceiling_db = MASTER_LIMITE_DB
	l.pre_gain_db = MASTER_GANHO_DB
	l.release = 0.12
	AudioServer.add_bus_effect(0, l)

# baixa o ambiente um instante no impacto (o golpe aparece mais) e liga o ducking de combate
func abaixar_ambiente(db := -3.0, volta := 0.25) -> void:
	_abaixar_vozes()
	_luta_ativa = true
	_luta_t = 0.0
	_luta_volta = LUTA_VOLTA
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_golpe = db
	_aplicar_bus_ambiente()
	_duck_tween = create_tween()
	_duck_tween.tween_method(func(v: float) -> void:
		_duck_golpe = v
		_aplicar_bus_ambiente(), db, 0.0, volta)

# troca de mapa / portal: a luta acabou, o ambiente volta mais rapido (1 s) no mapa novo
func soltar_luta(volta := 1.0) -> void:
	if _luta_ativa or _duck_luta < 0.0:
		_luta_t = maxf(_luta_t, LUTA_SEGURA)
		_luta_volta = minf(_luta_volta, volta)

func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.001)  # o hit-stop nao congela o ducking
	_relogio += dt
	if not _luta_ativa and _duck_luta >= 0.0:
		return
	_luta_t += dt
	if _luta_t < LUTA_SEGURA:
		_duck_luta = move_toward(_duck_luta, LUTA_DUCK_DB, absf(LUTA_DUCK_DB) * dt / LUTA_DESCE)
	else:
		# sem acerto ha LUTA_SEGURA s: volta em curva seno (devolve a maior parte no comeco)
		_luta_ativa = false
		var k := clampf((_luta_t - LUTA_SEGURA) / maxf(_luta_volta, 0.01), 0.0, 1.0)
		_duck_luta = 0.0 if k >= 1.0 else maxf(_duck_luta, LUTA_DUCK_DB * (1.0 - sin(k * PI * 0.5)))
	_aplicar_bus_ambiente()

func _aplicar_bus_ambiente() -> void:
	var i := AudioServer.get_bus_index("Ambiente")
	if i >= 0:
		AudioServer.set_bus_volume_db(i, _duck_golpe + _duck_luta)

# o acerto do heroi (combat_juice -> abaixar_ambiente) tambem abaixa as vozes dos monstros
func _abaixar_vozes(volta := 0.35) -> void:
	if _duck_vozes_tween != null and _duck_vozes_tween.is_valid():
		_duck_vozes_tween.kill()
	_aplicar_duck_vozes(VOZ_DUCK_DB)
	_duck_vozes_tween = create_tween()
	_duck_vozes_tween.tween_method(_aplicar_duck_vozes, VOZ_DUCK_DB, 0.0, volta).set_delay(0.08)

func _aplicar_duck_vozes(v: float = NAN) -> void:
	if not is_nan(v):
		_duck_vozes = v
	for q in pool_2d:
		var p2 := q as AudioStreamPlayer2D
		if p2.playing:
			p2.volume_db = float(p2.get_meta("base_db", VOZ_BASE_DB)) + _duck_vozes

func _variantes(key: String) -> Array:
	if not variantes.has(key):
		var lista := []
		for n in range(1, MAX_VARIANTES + 1):
			var path := SFX_DIR + "%s_%d.wav" % [key, n]
			if not ResourceLoader.exists(path):
				break
			lista.append(load(path))
		variantes[key] = lista
	return variantes[key]

func _stream(key: String) -> AudioStream:
	if not streams.has(key):
		var path := SFX_DIR + key + ".wav"
		streams[key] = load(path) if ResourceLoader.exists(path) else null
	return streams[key]

# min_gap: nao repete o mesmo som mais rapido que isso (ex.: varios golpes no mesmo quadro)
func play_sfx(key: String, volume: float = 1.0, min_gap: float = 0.05, pitch_min := 0.95, pitch_max := 1.05) -> void:
	key = str(ALIASES.get(key, key))
	if sfx_volume <= 0.001:
		return
	var now := _relogio
	var extra_db := 0.0
	if key in SONS_COLETA:
		min_gap = maxf(min_gap, COLETA_GAP)
		if _luta_ativa or _duck_luta < -0.5:
			extra_db = COLETA_LUTA_DB
	if now - float(last_played.get(key, -10.0)) < min_gap:
		return
	var morte_db := _ganho_morte(key)
	if morte_db <= -60.0:
		return  # ja ha MAX_MORTE abates soando
	var stream := _escolher_stream(key)  # sorteia uma variante, nunca a mesma duas vezes seguidas
	if stream == null:
		return
	last_played[key] = now
	var p: AudioStreamPlayer
	var lista: Array = ui_pool if key in UI_SONS else pool
	var antigo = _mais_antigo_do_som(lista, key, MAX_POR_SOM)
	if antigo != null:
		p = antigo  # ja ha MAX_POR_SOM copias: rouba a mais antiga
	elif lista == ui_pool:
		p = _livre_ou_proximo(ui_pool, next_ui)
		next_ui = (ui_pool.find(p) + 1) % ui_pool.size()
	else:
		p = _livre_ou_proximo(pool, next_player)
		next_player = (pool.find(p) + 1) % pool.size()
	p.set_meta("som", key)
	p.set_meta("t0", now)
	p.stream = stream
	# ate +6 dB (volume 2.0); antes o limite 1.0 anulava pedidos acima de 1
	p.volume_db = linear_to_db(clampf(sfx_volume * volume, 0.001, 2.0)) - 4.0 + randf_range(-1.5, 1.5) + morte_db + extra_db
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()

# som de morte: 0 dB se nenhum igual soando, MORTE_EXTRA_DB por copia extra; -80 = nao tocar
func _ganho_morte(key: String) -> float:
	if not key in SONS_MORTE:
		return 0.0
	var n := 0
	for lista in [pool, pool_2d]:
		for q in lista:
			if q.playing and str(q.get_meta("som", "")) == key:
				n += 1
	return -80.0 if n >= MAX_MORTE else MORTE_EXTRA_DB * n

# devolve o player mais antigo tocando `key` se ja houver `limite` copias; senao null
func _mais_antigo_do_som(lista: Array, key: String, limite: int):
	var n := 0
	var antigo = null
	var t_min := INF
	for q in lista:
		if q.playing and str(q.get_meta("som", "")) == key:
			n += 1
			var t := float(q.get_meta("t0", 0.0))
			if t < t_min:
				t_min = t
				antigo = q
	return antigo if n >= limite else null

# primeiro player livre a partir de `inicio`; todos ocupados: o proprio `inicio` (fila)
func _livre_ou_proximo(lista: Array, inicio: int):
	for i in lista.size():
		var q = lista[(inicio + i) % lista.size()]
		if not q.playing:
			return q
	return lista[inicio % lista.size()]

# sorteia uma variante <key>_N (nunca a mesma duas vezes seguidas) ou usa <key>.wav
func _escolher_stream(key: String) -> AudioStream:
	var vs := _variantes(key)
	if vs.size() > 0:
		var k := randi() % vs.size()
		if vs.size() > 1 and k == int(ultima_variante.get(key, -1)):
			k = (k + 1) % vs.size()
		ultima_variante[key] = k
		return vs[k]
	return _stream(key)

func _vozes_tocando() -> int:
	var n := 0
	for q in pool_2d:
		if (q as AudioStreamPlayer2D).playing:
			n += 1
	return n

# som no mundo (pos = posicao global 2D): volume cai com a distancia e o lado segue a tela.
# Usado pelas vozes dos monstros (enemy.gd). No maximo MAX_VOZES_MONSTRO ao mesmo tempo.
func play_sfx_em(key: String, pos: Vector2, volume := 1.0, min_gap := 0.12, pmin := 0.9, pmax := 1.1) -> void:
	if not vozes_monstros:
		return
	if not som_posicional:  # celular fraco: toca no centro, mesmo nivel baixo das vozes
		play_sfx(key, volume * db_to_linear(VOZ_BASE_DB + 4.0 + _duck_vozes), min_gap, pmin, pmax)
		return
	key = str(ALIASES.get(key, key))
	if sfx_volume <= 0.001:
		return
	var now := _relogio
	if now - float(last_played.get(key, -10.0)) < min_gap:
		return
	var morte_db := _ganho_morte(key)
	if morte_db <= -60.0:
		return  # ja ha MAX_MORTE abates soando: nao rouba (roubar dava novo estalo por cima)
	var q: AudioStreamPlayer2D = _mais_antigo_do_som(pool_2d, key, MAX_POR_VOZ)
	if q == null and _vozes_tocando() >= MAX_VOZES_MONSTRO:
		return
	var stream := _escolher_stream(key)
	if stream == null:
		return
	for i in (0 if q != null else pool_2d.size()):  # pega um livre a partir do proximo da fila
		var c: AudioStreamPlayer2D = pool_2d[(next_2d + i) % pool_2d.size()]
		if not c.playing:
			q = c
			next_2d = (next_2d + i + 1) % pool_2d.size()
			break
	if q == null:
		return
	last_played[key] = now
	q.set_meta("som", key)
	q.set_meta("t0", now)
	q.stream = stream
	q.global_position = pos
	var base := linear_to_db(clampf(sfx_volume * volume, 0.001, 2.0)) + VOZ_BASE_DB + randf_range(-1.5, 1.5) + morte_db
	q.set_meta("base_db", base)
	q.volume_db = base + _duck_vozes
	q.pitch_scale = randf_range(pmin, pmax)
	q.play()
