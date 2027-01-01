class_name Som3D
extends Node3D
## Som do prototipo 3D (Empresa Paradise, ciclo 7, equipe Som).
## Pendure como filho de qualquer cena 3D: acha o no "Heroi" e a Camera3D atual sozinho e nao
## edita a cena nem o heroi (so le propriedades deles). Faz:
## - passos no ritmo do heroi (2 por ciclo da animacao de andar/correr; na capsula provisoria, no
##   balanco dela), chao por consulta a cena (praca/ponte = pedra, margem = terra, rio = agua,
##   resto = grama) ou por raio para baixo em outras cenas; tom +-6 %, volume +-2 dB, nunca o
##   mesmo arquivo duas vezes seguidas;
## - ambiente em loop (city_eldoria por padrao) com entrada suave e nivel baixo;
## - rio posicional: 3 AudioStreamPlayer3D que deslizam ao longo de rio_centro(x), perto do heroi;
## - golpe: toca golpe_1..3 no momento do corte quando o heroi golpeia (_golpe_ate sobe).
##   A capsula provisoria (nuvem, sem modelo pago) nao tem animacao e nunca golpeia:
##   nesse caso use tocar_golpe() direto (a gravacao faz isso com --teste-golpe);
## - vento leve seguindo a rajada do shader da grama (mesma formula de grama_vento.gdshader).
## Tudo tem `*_ligado` e volume exportados para desligar no celular.
## Argumentos de linha de comando (para medir): --som-solo=passos,ambiente,rio,vento,golpe
## deixa so essas camadas; --som-log imprime cada passo, golpe e a distancia ao rio.

const PASTA_SFX := "res://assets/audio/sfx/"
const PASTA_AMBIENTE := "res://assets/audio/ambiente/"
const RIO_LOOP := "res://assets/audio/ambiente3d/rio_loop.wav"
const VENTO_LOOP := "res://assets/audio/ambiente3d/vento_loop.wav"
const CHAOS := ["grama", "pedra", "terra", "agua"]
const MAX_COPIAS := 3           ## nunca mais de 3 copias do mesmo som ao mesmo tempo

@export var ligado := true:
	set(v):
		ligado = v
		if is_inside_tree():
			_aplicar_ligado()
@export_range(-40.0, 6.0, 0.5) var volume_geral_db := 0.0

@export_group("Passos")
@export var passos_ligados := true
@export_range(-40.0, 6.0, 0.5) var volume_passos_db := -7.0
@export var variacao_tom := 0.06          ## +-6 %
@export var variacao_volume_db := 2.0     ## +-2 dB
## fase (0..1) do ciclo da animacao em que o pe toca o chao; o outro pe fica em +0,5
@export_range(0.0, 1.0, 0.01) var fase_passo_anim := 0.0

@export_group("Ambiente")
@export var ambiente_ligado := true
## nome do loop em assets/audio/ambiente/ (city_eldoria, forest_boars...) ou caminho res:// completo
@export var ambiente := "city_eldoria":
	set(v):
		var mudou: bool = v != ambiente
		ambiente = v
		if mudou and is_inside_tree() and _amb:
			_tocar_ambiente()
@export_range(-60.0, 6.0, 0.5) var volume_ambiente_db := -14.0
@export var entrada_ambiente_s := 3.0

@export_group("Rio")
@export var rio_ligado := true
@export_range(-40.0, 6.0, 0.5) var volume_rio_db := -11.0
@export var rio_referencia_m := 3.0       ## distancia da beira da agua em que o rio soa no volume cheio
@export var rio_some_de_m := 11.0         ## a partir daqui o rio some de vez...
@export var rio_some_ate_m := 18.0        ## ...ate aqui (silencio)
@export var rio_espaco_m := 5.0           ## distancia entre os 3 pontos que seguem a agua

@export_group("Golpe")
@export var golpe_ligado := true
@export_range(-40.0, 6.0, 0.5) var volume_golpe_db := 0.5
## atraso entre o inicio da animacao golpe_espada e o corte (o som sai no corte)
@export var atraso_corte_s := 0.28
@export var abaixar_ambiente_no_golpe := true

@export_group("Vento")
@export var vento_ligado := true
@export_range(-60.0, 6.0, 0.5) var volume_vento_db := -25.0

@export_group("Ouvido")
## true: o ouvido fica no heroi com a orientacao da camera (o rio soa perto quando o heroi esta perto).
## false: o ouvido e a propria Camera3D (24 m acima, tudo soa longe).
@export var ouvido_no_heroi := true

var heroi: Node3D
var camera: Camera3D
var cena: Node
var _bus_sfx := "SFX"
var _bus_amb := "Ambiente"
var _bus_golpe := "Golpe3D"
var _passos: Dictionary = {}       ## chao -> [AudioStream]
var _ultimo_passo := {}            ## chao -> indice do ultimo arquivo
var _ultimo_arquivo_passo := ""
var _golpes: Array = []
var _ultimo_golpe := -1
var _pool_passos: Array = []
var _pool_golpe: Array = []
var _i_passo := 0
var _i_golpe := 0
var _amb: AudioStreamPlayer
var _amb_tween: Tween
var _vento: AudioStreamPlayer
var _rio: Array = []
var _ouvido: AudioListener3D
var _consts := {}
var _tempo := 0.0
var _ciclo_anterior := -1.0
var _meio_passo_anterior := -1
var _dist_passo := 0.0
var _golpe_visto := 0.0
var _golpes_agendados: Array = []
var _vento_nivel := 0.6
var _solo: Array = []
var _log := false
var _rng := RandomNumberGenerator.new()
## para medir: contagem de passos e o tempo do ultimo
var passos_dados := 0
var golpes_tocados := 0


func _ready() -> void:
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--som-solo="):
			_solo = Array(a.substr(11).split(",", false))
		elif a == "--som-log":
			_log = true
	cena = get_parent()
	_achar_heroi_e_camera()
	if cena and cena.get_script():
		_consts = (cena.get_script() as Script).get_script_constant_map()
	_preparar_buses()
	_carregar_sons()
	_criar_players()
	_aplicar_ligado()


func _solo_ok(camada: String) -> bool:
	return _solo.is_empty() or _solo.has(camada)


func _achar_heroi_e_camera() -> void:
	if cena:
		heroi = cena.get_node_or_null("Heroi") as Node3D
		if heroi == null:
			heroi = cena.find_child("Heroi", true, false) as Node3D
	camera = get_viewport().get_camera_3d()


# ---------------------------------------------------------------- buses

func _preparar_buses() -> void:
	# AudioManager (autoload) ja cria SFX (com compressor), UI, Ambiente e o limitador do Master.
	# Fora dele (cena aberta sem autoload) criamos os mesmos nomes aqui.
	for nome in [_bus_sfx, _bus_amb]:
		if AudioServer.get_bus_index(nome) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nome)
			AudioServer.set_bus_send(i, "Master")
	# golpe: bus proprio com limitador em -4,5 dB, direto no Master (o compressor do SFX achatava o
	# golpe): assim ele fica 11-12 dB acima do fundo sem o pico da mistura passar de -1,5 dBTP
	if AudioServer.get_bus_index(_bus_golpe) == -1:
		AudioServer.add_bus()
		var ig := AudioServer.bus_count - 1
		AudioServer.set_bus_name(ig, _bus_golpe)
		AudioServer.set_bus_send(ig, "Master")
		var lg := AudioEffectHardLimiter.new()
		lg.ceiling_db = -4.5  # o Limiter do AudioManager no Master soma +2 dB (teto -1, limiar -3): sai ~-2,5
		lg.release = 0.08
		AudioServer.add_bus_effect(ig, lg)
	if AudioServer.get_bus_effect_count(0) == 0:
		var c := AudioEffectCompressor.new()
		c.threshold = -14.0
		c.ratio = 2.5
		c.attack_us = 8000.0
		c.release_ms = 150.0
		AudioServer.add_bus_effect(0, c)
		var l := AudioEffectHardLimiter.new()
		l.ceiling_db = -1.5
		AudioServer.add_bus_effect(0, l)


# ---------------------------------------------------------------- arquivos

func _carregar_sons() -> void:
	for chao in CHAOS:
		var lista: Array = []
		for n in range(1, 7):
			var p := PASTA_SFX + "passo_%s_%d.wav" % [chao, n]
			if ResourceLoader.exists(p):
				var s := load(p) as AudioStream
				s.set_meta("arquivo", p.get_file())
				lista.append(s)
		_passos[chao] = lista
	for n in range(1, 4):
		var p := PASTA_SFX + "golpe_%d.wav" % n
		if ResourceLoader.exists(p):
			var s := load(p) as AudioStream
			s.set_meta("arquivo", p.get_file())
			_golpes.append(s)


func _loop(caminho: String) -> AudioStream:
	if not ResourceLoader.exists(caminho):
		push_warning("Som3D: sem arquivo %s" % caminho)
		return null
	var s := (load(caminho) as AudioStream).duplicate()
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		if w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	return s


func _caminho_ambiente(nome: String) -> String:
	if nome.begins_with("res://"):
		return nome
	return PASTA_AMBIENTE + nome + ".ogg"


# ---------------------------------------------------------------- players

func _criar_players() -> void:
	for i in MAX_COPIAS:
		var p := AudioStreamPlayer.new()
		p.name = "Passo%d" % i
		p.bus = _bus_sfx
		add_child(p)
		_pool_passos.append(p)
		var g := AudioStreamPlayer.new()
		g.name = "Golpe%d" % i
		g.bus = _bus_golpe
		add_child(g)
		_pool_golpe.append(g)
	_amb = AudioStreamPlayer.new()
	_amb.name = "Ambiente"
	_amb.bus = _bus_amb
	add_child(_amb)
	_vento = AudioStreamPlayer.new()
	_vento.name = "Vento"
	_vento.bus = _bus_amb
	_vento.stream = _loop(VENTO_LOOP)
	add_child(_vento)
	var rio_stream := _loop(RIO_LOOP)
	for i in 3:
		var r := AudioStreamPlayer3D.new()
		r.name = "Rio%d" % i
		r.bus = _bus_amb
		r.stream = rio_stream
		# o volume pela distancia e calculado aqui (curva propria, some de vez longe);
		# o Godot so cuida do lado (esquerda/direita)
		r.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		r.panning_strength = 0.6
		r.max_polyphony = 1
		add_child(r)
		_rio.append(r)
	_ouvido = AudioListener3D.new()
	_ouvido.name = "Ouvido"
	add_child(_ouvido)


func _aplicar_ligado() -> void:
	set_process(ligado)
	if not ligado:
		for p in _pool_passos + _pool_golpe + _rio:
			p.stop()
		if _amb:
			_amb.stop()
		if _vento:
			_vento.stop()
		if _ouvido and _ouvido.is_current():
			_ouvido.clear_current()
		return
	if ouvido_no_heroi and _ouvido:
		_ouvido.make_current()
	if ambiente_ligado and _solo_ok("ambiente"):
		trocar_ambiente(ambiente)
	if vento_ligado and _solo_ok("vento") and _vento.stream:
		_vento.volume_db = -60.0
		_vento.play(_rng.randf() * 10.0)
	if rio_ligado and _solo_ok("rio") and _tem_rio():
		for i in _rio.size():
			var r: AudioStreamPlayer3D = _rio[i]
			r.volume_db = -80.0
			if r.stream:
				r.play(i * 2.9)  # cada ponto em um trecho diferente do loop: sem efeito de pente


## troca o loop de ambiente com entrada suave (ex.: "forest_boars" ao entrar na floresta)
func trocar_ambiente(nome: String) -> void:
	if nome != ambiente:
		ambiente = nome  # o setter toca o novo
	else:
		_tocar_ambiente()


func _tocar_ambiente() -> void:
	if _amb == null or not ligado or not ambiente_ligado or not _solo_ok("ambiente"):
		return
	var s := _loop(_caminho_ambiente(ambiente))
	if s == null:
		return
	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb.stream = s
	_amb.volume_db = -60.0
	_amb.play()
	_amb_tween = create_tween()
	_amb_tween.tween_property(_amb, "volume_db", volume_ambiente_db + volume_geral_db, entrada_ambiente_s) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- quadro a quadro

func _process(delta: float) -> void:
	_tempo += delta
	if heroi == null or not is_instance_valid(heroi):
		_achar_heroi_e_camera()
		if heroi == null:
			return
	var cam := get_viewport().get_camera_3d()
	if cam:
		camera = cam
	if ouvido_no_heroi and _ouvido:
		var base := camera.global_transform.basis if camera else Basis.IDENTITY
		_ouvido.global_transform = Transform3D(base, heroi.global_position + Vector3.UP * 1.2)
	if passos_ligados and _solo_ok("passos"):
		_passos_processar(delta)
	if golpe_ligado and _solo_ok("golpe"):
		_golpe_processar()
	if rio_ligado and _solo_ok("rio") and _tem_rio():
		_rio_processar()
	if vento_ligado and _solo_ok("vento") and _vento.playing:
		_vento_processar(delta)


# ---------------------------------------------------------------- passos

func _rapidez() -> float:
	if heroi is CharacterBody3D:
		var v := (heroi as CharacterBody3D).velocity
		return Vector2(v.x, v.z).length()
	return 0.0


func _passos_processar(delta: float) -> void:
	var rapidez := _rapidez()
	var anim := heroi.get("_anim") as AnimationPlayer if "_anim" in heroi else null
	if anim and anim.is_playing() and anim.current_animation in ["andar", "correr"]:
		# 2 passos por ciclo da animacao (pe esquerdo e pe direito)
		var dur := anim.current_animation_length
		if dur <= 0.0:
			return
		var fase := fposmod(anim.current_animation_position / dur - fase_passo_anim, 1.0)
		var meio := fposmod(fase * 2.0, 1.0)
		if _ciclo_anterior >= 0.0 and meio < _ciclo_anterior and rapidez > 0.25:
			_dar_passo(rapidez)
		_ciclo_anterior = meio
		return
	_ciclo_anterior = -1.0
	if "_passo" in heroi and not heroi.get("usando_modelo_pago"):
		# capsula provisoria: o corpo quica com abs(sin(_passo)); cada volta de PI e um pe no chao
		var meio_passo := int(floor(float(heroi.get("_passo")) / PI))
		if _meio_passo_anterior >= 0 and meio_passo != _meio_passo_anterior and rapidez > 0.25:
			_dar_passo(rapidez)
		_meio_passo_anterior = meio_passo
		return
	# qualquer outro heroi: por distancia (passada maior correndo)
	if rapidez < 0.25:
		_dist_passo = 0.0
		return
	_dist_passo += rapidez * delta
	var passada := lerpf(0.7, 1.55, clampf((rapidez - 1.4) / 3.2, 0.0, 1.0))
	if _dist_passo >= passada:
		_dist_passo -= passada
		_dar_passo(rapidez)


func _dar_passo(rapidez: float) -> void:
	var chao := tipo_de_chao(heroi.global_position)
	var lista: Array = _passos.get(chao, [])
	if lista.is_empty():
		lista = _passos.get("grama", [])
	if lista.is_empty():
		return
	# nunca o mesmo arquivo duas vezes seguidas (nem trocando de chao)
	var k := _rng.randi() % lista.size()
	var tentativas := 0
	while lista.size() > 1 and tentativas < 8 and (k == int(_ultimo_passo.get(chao, -1)) \
			or str(lista[k].get_meta("arquivo", "")) == _ultimo_arquivo_passo):
		k = _rng.randi() % lista.size()
		tentativas += 1
	_ultimo_passo[chao] = k
	_ultimo_arquivo_passo = str(lista[k].get_meta("arquivo", ""))
	var p: AudioStreamPlayer = _pool_passos[_i_passo]
	_i_passo = (_i_passo + 1) % _pool_passos.size()
	p.stream = lista[k]
	var correndo := clampf((rapidez - 1.9) / 2.6, 0.0, 1.0)  # 0 andando, 1 correndo
	var tom_base := 0.92 if chao == "pedra" and _na_ponte(heroi.global_position) else 1.0  # madeira mais grave
	p.pitch_scale = tom_base * _rng.randf_range(1.0 - variacao_tom, 1.0 + variacao_tom)
	p.volume_db = volume_passos_db + volume_geral_db + lerpf(-1.5, 1.5, correndo) \
		+ _rng.randf_range(-variacao_volume_db, variacao_volume_db)
	p.play()
	passos_dados += 1
	if _log:
		print("SOM3D passo t=%.2f chao=%s arquivo=%s v=%.2f tom=%.3f vol=%.1f" % [
			_tempo, chao, _ultimo_arquivo_passo, rapidez, p.pitch_scale, p.volume_db])


func _c(nome: String, padrao: float) -> float:
	return float(_consts.get(nome, padrao))


func _tem_rio() -> bool:
	return cena != null and cena.has_method("rio_centro")


func _na_ponte(pos: Vector3) -> bool:
	if not _tem_rio() or not _consts.has("PONTE_X"):
		return false
	var px := _c("PONTE_X", 0.0)
	var meia := _c("PONTE_MEIA_LARGURA", 1.1)
	var dz := absf(pos.z - float(cena.call("rio_centro", px)))
	return absf(pos.x - px) < meia + 0.1 and dz < _c("RIO_MEIA_LARGURA", 2.2) + 0.8


## chao embaixo do ponto: "pedra" (praca, ponte), "agua" (rio), "terra" (margem) ou "grama"
func tipo_de_chao(pos: Vector3) -> String:
	if _consts.has("RAIO_PRACA") and Vector2(pos.x, pos.z).length() < _c("RAIO_PRACA", 5.6) + 0.15:
		return "pedra"
	if _tem_rio():
		if _na_ponte(pos):
			return "pedra"
		var dz := absf(pos.z - float(cena.call("rio_centro", pos.x)))
		var meia := _c("RIO_MEIA_LARGURA", 2.2)
		if dz < meia:
			return "agua"
		if dz < meia + 0.7:
			return "terra"
	if not _consts.is_empty():
		return "grama"
	return _chao_por_raio(pos)


## cenas sem as constantes da vila: raio para baixo e o nome do que ele acertou
func _chao_por_raio(pos: Vector3) -> String:
	var mundo := get_world_3d()
	if mundo == null:
		return "grama"
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 1.5)
	if heroi is CollisionObject3D:
		q.exclude = [(heroi as CollisionObject3D).get_rid()]
	var r := mundo.direct_space_state.intersect_ray(q)
	if r.is_empty() or r.collider == null:
		return "grama"
	var nome := str((r.collider as Node).name).to_lower()
	if nome.contains("ponte") or nome.contains("praca") or nome.contains("pedra") or nome.contains("rua"):
		return "pedra"
	if nome.contains("agua") or nome.contains("rio"):
		return "agua"
	if nome.contains("terra") or nome.contains("estrada"):
		return "terra"
	return "grama"


# ---------------------------------------------------------------- golpe

func _golpe_processar() -> void:
	if "_golpe_ate" in heroi:
		var ate := float(heroi.get("_golpe_ate"))
		if ate > _golpe_visto + 0.01:
			# golpear() acabou de empurrar _golpe_ate: o corte vem atraso_corte_s depois
			_golpes_agendados.append(_tempo + atraso_corte_s)
			_golpe_visto = ate
	while not _golpes_agendados.is_empty() and _tempo >= float(_golpes_agendados[0]):
		_golpes_agendados.pop_front()
		tocar_golpe()


## toca um golpe de espada agora (golpe_1..3, nunca o mesmo seguido).
## Chame direto quando o heroi nao tem animacao (capsula provisoria) ou em testes.
func tocar_golpe(forca := 1.0) -> void:
	if not ligado or not golpe_ligado or _golpes.is_empty() or not _solo_ok("golpe"):
		return
	var k := _rng.randi() % _golpes.size()
	if _golpes.size() > 1 and k == _ultimo_golpe:
		k = (k + 1 + _rng.randi() % (_golpes.size() - 1)) % _golpes.size()
	_ultimo_golpe = k
	var p: AudioStreamPlayer = _pool_golpe[_i_golpe]
	_i_golpe = (_i_golpe + 1) % _pool_golpe.size()
	p.stream = _golpes[k]
	p.pitch_scale = _rng.randf_range(0.96, 1.04)
	p.volume_db = volume_golpe_db + volume_geral_db + linear_to_db(clampf(forca, 0.05, 1.5)) + _rng.randf_range(-1.0, 1.0)
	p.play()
	golpes_tocados += 1
	if abaixar_ambiente_no_golpe:
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("abaixar_ambiente"):
			am.call("abaixar_ambiente", -4.0, 0.3)
	if _log:
		print("SOM3D golpe t=%.2f arquivo=%s vol=%.1f" % [_tempo, str(p.stream.get_meta("arquivo", "")), p.volume_db])


# ---------------------------------------------------------------- rio

## distancia (m) do ponto ate a beira da agua (0 dentro do rio)
func distancia_ao_rio(pos: Vector3) -> float:
	if not _tem_rio():
		return INF
	var melhor := INF
	var x := pos.x - 8.0
	while x <= pos.x + 8.0:  # o rio e quase reto: procura o ponto mais perto numa janela
		var z := float(cena.call("rio_centro", x))
		melhor = minf(melhor, Vector2(pos.x - x, pos.z - z).length())
		x += 0.25
	return maxf(0.0, melhor - _c("RIO_MEIA_LARGURA", 2.2))


func _ganho_rio(d_beira: float) -> float:
	var ref := rio_referencia_m
	var g := ref * ref / (ref * ref + d_beira * d_beira)        # cai como o quadrado da distancia
	g *= 1.0 - smoothstep(rio_some_de_m, rio_some_ate_m, d_beira)  # e some de vez longe
	return g


var _t_log_rio := 0.0

func _rio_processar() -> void:
	var p := heroi.global_position
	var meia := _c("RIO_MEIA_LARGURA", 2.2)
	var limite := _c("TAMANHO_MUNDO", 70.0) * 0.5 + 10.0
	for i in _rio.size():
		var r: AudioStreamPlayer3D = _rio[i]
		var x := clampf(p.x + (i - 1) * rio_espaco_m, -limite, limite)
		var z := float(cena.call("rio_centro", x))
		r.global_position = Vector3(x, 0.3, z)
		var d := maxf(0.0, Vector2(p.x - x, p.z - z).length() - meia)
		var g := _ganho_rio(d) * (1.0 if i == 1 else 0.6)  # o ponto do meio (em frente ao heroi) pesa mais
		r.volume_db = volume_rio_db + volume_geral_db + linear_to_db(maxf(g, 0.0001))
		r.stream_paused = g < 0.0005  # longe: nem decodifica (celular)
	if _log:
		_t_log_rio += get_process_delta_time()
		if _t_log_rio >= 0.5:
			_t_log_rio = 0.0
			var d0 := distancia_ao_rio(p)
			print("SOM3D rio t=%.2f heroi=(%.1f,%.1f) beira=%.1fm ganho=%.1fdB" % [
				_tempo, p.x, p.z, d0, linear_to_db(maxf(_ganho_rio(d0), 0.00001))])


# ---------------------------------------------------------------- vento

## rajada (0..1) da grama no ponto: mesma conta de grama_vento.gdshader com os parametros do
## material da cena (fase no tempo aproximada: o TIME do shader conta desde o inicio do jogo)
func rajada_em(pos: Vector3) -> float:
	var dir := Vector2(0.8, 0.35)
	var esc := 0.09
	var vel := 0.55
	var mat := cena.get("mat_grama") as ShaderMaterial if cena and "mat_grama" in cena else null
	if mat:
		var d = mat.get_shader_parameter("direcao_vento")
		if d is Vector2:
			dir = d
		var e = mat.get_shader_parameter("escala_rajada")
		if e != null:
			esc = float(e)
		var v = mat.get_shader_parameter("velocidade_rajada")
		if v != null:
			vel = float(v)
	dir = dir.normalized()
	var onda := sin(Vector2(pos.x, pos.z).dot(dir) * esc * TAU - _tempo * vel * 2.0)
	return 0.5 + 0.5 * onda


func _vento_processar(delta: float) -> void:
	var alvo := lerpf(0.35, 1.0, rajada_em(heroi.global_position))
	_vento_nivel = lerpf(_vento_nivel, alvo, 1.0 - exp(-1.5 * delta))
	var entrada := clampf(_tempo / maxf(entrada_ambiente_s, 0.01), 0.0, 1.0)
	_vento.volume_db = volume_vento_db + volume_geral_db + linear_to_db(maxf(_vento_nivel * entrada, 0.001))
