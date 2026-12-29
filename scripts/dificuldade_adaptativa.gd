extends Node

## Dificuldade adaptativa (tecnica "adaptive difficulty"): o desafio acompanha o jogador.
## Mede, em janelas de 30 s, quanto dano o heroi levou, quantos monstros derrubou e se morreu.
## So mexe em COMPORTAMENTO dos monstros (quantos atacam juntos, tempo do aviso do golpe,
## intervalo entre golpes). Nunca mexe em vida, dano, XP ou drop: o servidor continua mandando nisso.
## Uso: main adiciona um no com este script e chama ligar(player); os monstros leem os valores estaticos.

const JANELA_S := 30.0
const MIN_NIVEL := -0.6
const MAX_NIVEL := 0.6

static var nivel := 0.0          # -0.6 mais facil .. 0 normal .. +0.6 mais dificil
static var _dano_pct := 0.0      # dano levado na janela, em fracao da vida maxima
static var _abates := 0
static var _relogio := 0.0

var _player: Node


## Quantos monstros comuns podem atacar o heroi ao mesmo tempo (os outros cercam e esperam a vez).
static func fichas_de_ataque() -> int:
	return clampi(3 + roundi(nivel * 2.0), 2, 4)


## Multiplica o tempo do aviso do golpe (mais facil = aviso mais longo, da para reagir).
static func mult_aviso() -> float:
	return 1.0 - nivel * 0.25


## Multiplica o intervalo entre golpes de um mesmo monstro.
static func mult_intervalo() -> float:
	return 1.0 - nivel * 0.2


static func registrar_abate() -> void:
	_abates += 1


static func registrar_dano(fracao: float) -> void:
	_dano_pct += maxf(0.0, fracao)


static func registrar_morte() -> void:
	nivel = clampf(nivel - 0.35, MIN_NIVEL, MAX_NIVEL)
	_zerar_janela()


static func _zerar_janela() -> void:
	_dano_pct = 0.0
	_abates = 0
	_relogio = 0.0


## Avalia uma janela fechada. Separado do _process para o teste automatico poder chamar.
static func avaliar_janela(dano_pct: float, abates: int) -> void:
	if dano_pct > 0.8:
		nivel -= 0.12            # apanhou demais: alivia
	elif dano_pct < 0.15 and abates >= 4:
		nivel += 0.12            # passeando: aperta
	elif abates == 0 and dano_pct < 0.05:
		nivel = move_toward(nivel, 0.0, 0.04)  # parado/explorando: volta devagar ao normal
	nivel = clampf(nivel, MIN_NIVEL, MAX_NIVEL)


func ligar(player: Node) -> void:
	if player == _player or player == null:
		return
	if _player != null and is_instance_valid(_player):
		if _player.is_connected("damage_taken", _ao_levar_dano):
			_player.disconnect("damage_taken", _ao_levar_dano)
		if _player.is_connected("died", _ao_morrer):
			_player.disconnect("died", _ao_morrer)
	_player = player
	_player.connect("damage_taken", _ao_levar_dano)
	_player.connect("died", _ao_morrer)


func _ao_levar_dano(amount: int) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	registrar_dano(float(amount) / maxf(1.0, float(_player.get("vida_max"))))


func _ao_morrer() -> void:
	registrar_morte()


func _process(delta: float) -> void:
	_relogio += delta
	if _relogio >= JANELA_S:
		avaliar_janela(_dano_pct, _abates)
		_zerar_janela()
