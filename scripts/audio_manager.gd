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

# Buses (2026-12-29): SFX (compressor), UI e Ambiente separados; limitador no Master.
func _criar_buses() -> void:
	for nome in ["SFX", "UI", "Ambiente"]:
		if AudioServer.get_bus_index(nome) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nome)
			AudioServer.set_bus_send(i, "Master")
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var c := AudioEffectCompressor.new()
		c.threshold = -12.0
		c.ratio = 3.0
		c.attack_us = 5000.0
		c.release_ms = 120.0
		AudioServer.add_bus_effect(sfx, c)
	if AudioServer.get_bus_effect_count(0) == 0:
		var l := AudioEffectLimiter.new()
		l.ceiling_db = -1.0
		l.threshold_db = -3.0
		AudioServer.add_bus_effect(0, l)

# baixa o ambiente um instante no impacto (o golpe aparece mais)
func abaixar_ambiente(db := -5.0, volta := 0.25) -> void:
	var i := AudioServer.get_bus_index("Ambiente")
	if i < 0:
		return
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	AudioServer.set_bus_volume_db(i, db)
	_duck_tween = create_tween()
	_duck_tween.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(i, v), db, 0.0, volta)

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
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(last_played.get(key, -10.0)) < min_gap:
		return
	var stream: AudioStream = null
	var vs := _variantes(key)
	if vs.size() > 0:  # sorteia uma variante, nunca a mesma duas vezes seguidas
		var k := randi() % vs.size()
		if vs.size() > 1 and k == int(ultima_variante.get(key, -1)):
			k = (k + 1) % vs.size()
		ultima_variante[key] = k
		stream = vs[k]
	else:
		stream = _stream(key)
	if stream == null:
		return
	last_played[key] = now
	var p: AudioStreamPlayer
	if key in UI_SONS:
		p = ui_pool[next_ui]
		next_ui = (next_ui + 1) % ui_pool.size()
	else:
		p = pool[next_player]
		next_player = (next_player + 1) % pool.size()
	p.stream = stream
	# ate +6 dB (volume 2.0); antes o limite 1.0 anulava pedidos acima de 1
	p.volume_db = linear_to_db(clampf(sfx_volume * volume, 0.001, 2.0)) - 4.0 + randf_range(-1.5, 1.5)
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()
