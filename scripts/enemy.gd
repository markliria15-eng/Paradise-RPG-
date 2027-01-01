extends CharacterBody2D
class_name Enemy

# Inimigo simples de MVP: persegue o jogador, ataca em alcance curto e emite
# sinal de morte para o mapa aplicar XP, ouro, drops e progresso de quest.
signal killed(enemy: Enemy)

const CombatVisuals = preload("res://scripts/combat_visuals.gd")
var special_attack_frames: Array = []
var special_attack_index := 0

var enemy_name := ""
var level := 1
var vida := 1
var vida_max := 1
var ataque := 1
var defesa := 0
var xp := 0
var speed := 90.0
var poison_chance := 0.0
var boss := false
var target: Player
var attack_timer := 0.0
var visual_attack_timer := 0.0
# Ataque em 3 tempos: o golpe comeca (antecipacao nos primeiros quadros) e o dano so sai no quadro do golpe,
# se o heroi ainda estiver no alcance. Da tempo de ver o golpe vindo e desviar.
const GOLPE_ANTECIPACAO := 0.30  # rodada 1 dos jurados: 0,16 nao dava para ler o golpe vindo
var _golpe_timer := 0.0
var _bote := Vector2.ZERO          # recuo no aviso / bote no golpe (so visual)
var _info_ate_ms := 0              # nome e barra aparecem por 3 s depois de levar dano
var _golpe_dano := 0

# Comportamento (reel das 5 tecnicas, 2026-12-29): arvore de decisao simples por monstro comum.
#   recuar   -> com pouca vida, alguns fogem um pouco (uma vez so) e depois voltam
#   atacar   -> so quem tem "ficha" chega no heroi e bate (2 a 4 fichas, pela dificuldade adaptativa)
#   cercar   -> sem ficha, fica no anel de fora andando de lado e esperando a vez
#   perseguir-> longe, mira onde o heroi VAI estar (antecipa o movimento)
# e em todos: desvia de obstaculo tentando angulos para o lado em vez de travar na parede.
const Dificuldade := preload("res://scripts/dificuldade_adaptativa.gd")
static var _fichas := {}           # id do alvo -> monstros que podem atacar agora
var _ficha_chave := 0
var _ficha_espera := 0.0
var _covarde := false
var _fuga_restante := 0.0
var _desvio_lado := 1.0
var _rumo_cache := Vector2.ZERO
var _papel := "perseguir"
var _lod_tick := 0
var _sep_cache := Vector2.ZERO
var _rumo_atual := Vector2.ZERO
static var _proxima_vaga := 0
var _vaga := 0                     # lugar no anel (antes era id % 8, e os ids repetem o resto: varios no mesmo lugar)
var pose_frame_time := 0.0  # pose de golpe de chefe (play_pose): tempo de cada quadro
var is_targeted := false
var base_defesa := 0
var base_ataque := 1
var slow_multiplier := 1.0
var debuff_timer := 0.0
var stun_timer := 0.0
var burn_timer := 0.0
var burn_tick_timer := 0.0
var burn_damage := 0
var safe_zone_checker: Callable
var obstacle_checker: Callable

@onready var sprite: Sprite2D = $Sprite2D
@onready var label: Label = $Label
@onready var health_bar: ProgressBar = $HealthBar
var shadow_sprite: Sprite2D
var idle_frames: Array = []
var walk_frames: Array = []
var directional_frames: Dictionary = {}
var visual_direction := "front"
var visual_frame_index := 0
var visual_frame_timer := 0.0
var visual_base_scale := Vector2.ONE
var visual_base_position := Vector2.ZERO
var visual_animation_key := ""
var procedural_walk_time := 0.0
var visual_flip_from_left := false
# Arte so lateral (front/back sao copias de left): espelha pelo eixo X com
# zona morta, para o mob nao alternar de lado a cada frame na diagonal.
const FACING_DEADZONE := 14.0
const AXIS_HYSTERESIS := 1.3
const ATTACK_FRAME_TIME := 0.07
const DEATH_FRAME_TIME := 0.09
const DEATH_HOLD_TIME := 0.6
# Mobs cujos frames de morte atuais estao quebrados; remover ao regenerar a arte.
# (javalis refeitos em 2026-11-22 por tools/mob_sprites/importar_refeitos.py: lista vazia)
const DEATH_ANIM_BLOCKLIST: Array[String] = []
static var _side_only_cache := {}
static var _morte_quadro := -1      # quadro da ultima morte (defasagem de mortes multiplas)
static var _morte_atraso_acum := 0.0
# Pasta em assets/sprites/mobs/ de cada mob a refazer (ver docs/PROMPT_SPRITES_MOBS.md).
const PACKED_MOB_ASSETS := {
	"Aranha Venenosa": "aranha_venenosa",
	"Aranha Rainha": "aranha_rainha",
	"Matriarca Venenosa": "aranha_matriarca",
	"Espirito Fraco": "espirito_fraco",
	"Aprendiz Corrompido": "aprendiz_corrompido",
	"Espectro Arcano": "espectro_arcano",
	"Sentinela Arcano": "sentinela_arcano",
	"Arquimago Corrompido": "arquimago_corrompido",
	"Bandido das Colinas": "bandido_colinas",
	"Golem de Pedra": "golem_pedra",
	"Senhor das Colinas": "senhor_colinas",
	"Guardiao Cristalino": "guardiao_cristalino",
	"Draco Jovem": "draco_jovem",
	"Tita de Cristal": "tita_cristal",
	"Cavaleiro Sombrio": "cavaleiro_sombrio",
	"General Infernal": "general_infernal",
	"Jacare do Pantano": "jacare_pantano",
	"Sapo Venenoso Gigante": "sapo_venenoso",
	"Mosquito Mutante": "mosquito_mutante",
	"Afogado do Pantano": "afogado_pantano",
	"Rei Afogado": "rei_afogado",
	"Cinzeiro Errante": "cinzeiro_errante",
}
# Tamanho em relacao ao jogador (altura VISIVEL do sprite, sem a borda transparente).
# A altura do jogador e medida no proprio sprite dele; 75 px e so o valor reserva.
# 1.0 = mesma altura do jogador.
const PLAYER_VISIBLE_HEIGHT := 75.0
const ENEMY_SIZE_DEFAULT := 0.9
const BOSS_SIZE_DEFAULT := 2.0
const ENEMY_SIZE := {
	"Espirito Fraco": 0.6,
	"Morcego Pequeno": 0.5,
	"Morcego Sombrio": 0.6,
	"Aranha Venenosa": 1.04,  # mutante: do tamanho do heroi (game_rules -> tamanhos)
	"Javali Selvagem": 0.7,
	"Lobo Cinzento": 0.72,
	"Javali Bruto": 1.0,
	"Lobo Alfa": 0.98,
	"Aprendiz Corrompido": 1.33,
	"Bandido das Colinas": 1.3,
	"Espectro Arcano": 1.3,
	"Sentinela Arcano": 1.38,
	"Cavaleiro Sombrio": 1.35,
	"Aranha Rainha": 1.1,
	"Draco Jovem": 1.45,
	"Guardiao Cristalino": 1.5,
	"Golem de Pedra": 1.6,
	"Rei Javali": 1.9,
	"Arquimago Corrompido": 2.4,  # chefe humanoide: bem maior que o heroi
	"Matriarca Venenosa": 2.25,  # aranha larga: lado >= 1,8 heroi (regra chefe)
	"Senhor das Colinas": 2.1,
	"General Infernal": 2.3,
	"Tita de Cristal": 2.4,
	"Jacare do Pantano": 0.72,  # comprido e baixo (animal_comprido): ~1.6 heroi de comprimento
	"Sapo Venenoso Gigante": 1.3,
	"Mosquito Mutante": 1.25,  # asas abertas: lado ~1.0-1.4 heroi (mutante)
	"Afogado do Pantano": 1.55,
	"Rei Afogado": 3.0,
	"Cinzeiro Errante": 1.65,  # mutante de cinzas, um pouco maior que o heroi
}
static var _visible_rect_cache: Dictionary = {}
# Varias folhas de voo/andar foram recortadas com a criatura menor que no quadro parado
# (morcego, espirito, golem: 17-30% menores). Cada tira de movimento e ampliada para a
# altura mediana da tira "parado" da mesma direcao, com os pes no mesmo lugar.
static var _ajuste_tira_cache: Dictionary = {}
# Alcance corpo a corpo cresce com o tamanho (golem/chefe nao "entram" no jogador).
var body_reach := 1.0
var visual_asset := ""
var visual_side_only := false
var visual_facing_right := false
# Golpes com peso (CombatJuice): empurrao, flash e achatamento ao apanhar.
const HIT_REACT_DURATION := 0.14
var knockback_velocity := Vector2.ZERO
var hit_react_timer := 0.0
var hit_flash_tween: Tween
# Investida de chefe (boss): aviso (para, treme, faixa vermelha) -> disparada -> cansado.
const CHARGE_RANGE_MIN := 90.0
const CHARGE_RANGE_MAX := 340.0
const CHARGE_WINDUP := 0.85
const CHARGE_DURATION := 0.5
const CHARGE_SPEED := 640.0
const CHARGE_TIRED := 1.2
const CHARGE_COOLDOWN := 4.0
const CHARGE_DAMAGE_MULT := 2.2
const CHARGE_HIT_RADIUS := 78.0
const CHARGE_STUN_SECONDS := 3.0
# Chefe bate mais pesado e mais devagar; abaixo de 35% de vida fica furioso
# (ataca e investe mais rapido).
const BOSS_ATTACK_INTERVAL := 1.6
const BOSS_ENRAGED_ATTACK_INTERVAL := 1.15
const BOSS_ENRAGE_HP_PCT := 0.35
const BOSS_ENRAGED_CHARGE_COOLDOWN_MULT := 0.65
const BOSS_TARGET_HEIGHT := 168.0
var charge_state := ""
var charge_timer := 0.0
var charge_cooldown := 2.0
var charge_dir := Vector2.ZERO
var charge_hit_done := false
var charge_marker: Polygon2D
# Parametros da investida (o padrao e o do Rei Javali antigo; boss_skills.gd troca por golpe)
var charge_speed := CHARGE_SPEED
var charge_windup := CHARGE_WINDUP
var charge_duration := CHARGE_DURATION
var charge_damage_mult := CHARGE_DAMAGE_MULT
var charge_stun := CHARGE_STUN_SECONDS
var charge_range_min := CHARGE_RANGE_MIN
var charge_name := "Investida"
var charge_range_max := CHARGE_RANGE_MAX
var charge_tired := CHARGE_TIRED
var charge_cd_base := CHARGE_COOLDOWN
var charge_hit_radius := CHARGE_HIT_RADIUS
# Javali comum (2026-12-29, pedido do dono): investida curta com a tira de corrida (run_*),
# em vez de so encostar. Usa a mesma maquina da investida do chefe, com numeros menores e sem atordoar.
var investida_curta := false
var _ataque_e_corrida := false
# Golpes proprios de cada chefe (data/game_rules.json -> "chefes") e invocacao de lacaios pelo main
var boss_skills: BossSkills
var summon_callback: Callable

func setup(name_value: String, data: Dictionary, player: Player) -> void:
	collision_layer = 2
	collision_mask = 0
	enemy_name = name_value
	target = player
	level = int(data.get("level", 1))
	var level_range: Array = data.get("level_range", [])
	if level_range.size() >= 2:
		level = randi_range(int(level_range[0]), int(level_range[1]))
	vida_max = int(data.get("vida", 1))
	ataque = int(data.get("ataque", 1))
	defesa = int(data.get("defesa", 0))
	var base_level := int(data.get("level", level))
	var level_bonus: int = max(0, level - base_level)
	vida_max += level_bonus * 9
	ataque += level_bonus * 2
	defesa += int(floor(float(level_bonus) * 0.75))
	vida = vida_max
	base_ataque = ataque
	base_defesa = defesa
	xp = int(data.get("xp", 0))
	speed = float(data.get("speed", 90))
	poison_chance = float(data.get("poison_chance", 0.0))
	boss = bool(data.get("boss", false))
	_covarde = not boss and randf() < 0.35
	_fuga_restante = 2.4
	_desvio_lado = 1.0 if randf() < 0.5 else -1.0
	_lod_tick = int(get_instance_id() % 3)
	_vaga = _proxima_vaga
	_proxima_vaga = (_proxima_vaga + 3) % 8  # pula 3: vizinhos de spawn ficam em lados diferentes
	investida_curta = not boss and name_value.begins_with("Javali")
	if investida_curta:
		charge_name = "Investida do Javali"
		charge_speed = 520.0
		charge_windup = 0.5
		charge_duration = 0.32
		charge_damage_mult = 1.4
		charge_stun = 0.0
		charge_range_min = 70.0
		charge_range_max = 190.0
		charge_tired = 0.6
		charge_cd_base = 3.2
		charge_hit_radius = 54.0
		charge_cooldown = randf_range(1.0, 2.5)
	if boss:
		var boss_config := BossSkills.config_for(name_value)
		if not boss_config.is_empty():
			boss_skills = BossSkills.new()
			boss_skills.name = "BossSkills"
			add_child(boss_skills)
			boss_skills.setup(self, boss_config)
	_ensure_shadow()
	var sprite_path := _sprite_path(name_value)
	sprite.texture = load(sprite_path)
	_load_visual_frames(sprite_path)
	label.text = "BOSS Lv %d %s" % [level, name_value] if boss else "Lv %d %s" % [level, name_value]
	_fit_sprite_to_enemy()
	if boss:
		label.add_theme_color_override("font_color", Color("#ffd36b"))
	visual_base_scale = sprite.scale
	visual_base_position = sprite.position
	label.visible = true
	_update_health_bar()

# Inimigo longe do heroi (fora da tela, sem nada acontecendo) fica parado sem gastar processamento.
const SLEEP_DISTANCE := 1200.0

func _physics_process(delta: float) -> void:
	if target == null:
		return
	if not boss and burn_timer <= 0.0 and knockback_velocity == Vector2.ZERO \
			and global_position.distance_squared_to(target.global_position) > SLEEP_DISTANCE * SLEEP_DISTANCE:
		velocity = Vector2.ZERO
		return
	if debuff_timer > 0:
		debuff_timer -= delta
		if debuff_timer <= 0:
			defesa = base_defesa
			ataque = base_ataque
			slow_multiplier = 1.0
	if hit_react_timer > 0.0:
		hit_react_timer = max(0.0, hit_react_timer - delta)
	if knockback_velocity.length() > 8.0:
		velocity = knockback_velocity
		var knock_previous := global_position
		move_and_slide()
		if obstacle_checker.is_valid() and bool(obstacle_checker.call(global_position)):
			global_position = knock_previous
			knockback_velocity = Vector2.ZERO
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 2600.0 * delta)
		velocity = Vector2.ZERO
		_update_visual_animation(delta)
		z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
		return
	knockback_velocity = Vector2.ZERO
	if stun_timer > 0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		_update_visual_animation(delta)
		z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
		return
	if burn_timer > 0:
		burn_timer -= delta
		burn_tick_timer -= delta
		if burn_tick_timer <= 0:
			burn_tick_timer = 1.0
			receive_damage(max(1, burn_damage))
	if target.in_safe_zone or target.fantasma or (safe_zone_checker.is_valid() and bool(safe_zone_checker.call(global_position))):
		_golpe_timer = 0.0
		_cancel_charge()
		velocity = Vector2.ZERO
		_update_visual_animation(delta)
		z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
		return
	# sistemico: em chamas e com agua perto, corre para a agua (chefe nao foge)
	var fuga := Vector2.INF if boss else Sistemico.destino_de_fuga(self)
	if fuga != Vector2.INF:
		_golpe_timer = 0.0
		var antes_fuga := global_position
		velocity = Sistemico.mover(self, velocity, global_position.direction_to(fuga) * speed * 1.3 * slow_multiplier, delta)
		move_and_slide()
		if obstacle_checker.is_valid() and bool(obstacle_checker.call(global_position)):
			global_position = antes_fuga
			velocity = Vector2.ZERO
		_update_visual_animation(delta)
		z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
		return
	if investida_curta and (not charge_state.is_empty() or (_papel == "atacar" and _tem_ficha() and _golpe_timer <= 0.0)):
		if _update_charge(delta):
			z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
			return
	if boss and _update_boss(delta):
		if visual_attack_timer > 0.0:
			_update_visual_animation(delta)
		z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
		return
	var distance := global_position.distance_to(target.global_position)
	# nome so no alvo/chefe; barra no alvo, no chefe ou logo depois de apanhar (antes: todos, todo quadro,
	# e com varios monstros perto o texto virava uma mancha em cima do heroi)
	var recente := Time.get_ticks_msec() < _info_ate_ms
	label.visible = is_targeted or boss
	health_bar.visible = is_targeted or boss or recente
	_bote = _bote.move_toward(Vector2.ZERO, 90.0 * delta)
	_lod_tick += 1
	if _ficha_espera > 0.0:
		_ficha_espera -= delta
	if distance > 220.0 and _ficha_chave != 0:
		_soltar_ficha()
	if distance < 320 and _decidir_e_mover(distance, delta):
		var rumo := _rumo_atual
		# LOD: a checagem de obstaculo e a separacao (as partes caras) rodam 1 quadro em 3
		if _lod_tick % 3 == 0 or _rumo_cache == Vector2.ZERO:
			_rumo_cache = _desviar(rumo)
			_sep_cache = _separacao()
		elif rumo.dot(_rumo_cache) < 0.5:
			_rumo_cache = _desviar(rumo)
		rumo = _rumo_cache
		var ritmo := 1.0
		match _papel:
			"cercar":
				ritmo = 0.6
			"recuar":
				ritmo = 1.15
		velocity = Sistemico.mover(self, velocity, (rumo + _sep_cache).normalized() * speed * slow_multiplier * ritmo, delta) if rumo != Vector2.ZERO else velocity.move_toward(Vector2.ZERO, speed * 8.0 * delta)
		if Sistemico.fogo_na_frente(self, rumo):
			velocity = Vector2.ZERO  # nao entra no fogo; espera ele apagar
		var previous_position := global_position
		move_and_slide()
		if obstacle_checker.is_valid() and bool(obstacle_checker.call(global_position)):
			global_position = previous_position
			velocity = Vector2.ZERO
			_desvio_lado = -_desvio_lado  # bateu mesmo assim: tenta o outro lado
			_rumo_cache = Vector2.ZERO
	else:
		velocity = Vector2.ZERO
	if attack_timer > 0:
		attack_timer -= delta
	if _golpe_timer > 0.0:
		_golpe_timer -= delta
		if _golpe_timer <= 0.0:
			_soltar_golpe(distance)
	if distance <= 42.0 * body_reach and attack_timer <= 0 and _golpe_timer <= 0.0 and _papel != "recuar" and _tem_ficha():
		attack_timer = 1.25 * Dificuldade.mult_intervalo()
		if boss:
			attack_timer = BOSS_ENRAGED_ATTACK_INTERVAL if _is_enraged() else BOSS_ATTACK_INTERVAL
		_golpe_dano = CombatSystem.physical_damage(ataque, target.defesa)
		_golpe_timer = GOLPE_ANTECIPACAO * (1.0 if boss else Dificuldade.mult_aviso())
		_avisar_golpe()
		_prepare_special_visual()
		visual_attack_timer = max(_golpe_timer + 0.12, float(_attack_frames().size()) * ATTACK_FRAME_TIME)
	_update_visual_animation(delta)
	z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
	# o heroi nunca some atras de um monstro na frente dele
	if sprite != null:
		var d := global_position - target.global_position
		sprite.self_modulate.a = 0.55 if (d.y > 0.0 and d.y < 40.0 and absf(d.x) < 46.0) else 1.0

# empurra para longe dos outros monstros perto (antes todos paravam no mesmo ponto)
func _separacao() -> Vector2:
	var sep := Vector2.ZERO
	for o in get_tree().get_nodes_in_group("enemies"):
		if o == self or not (o is Node2D):
			continue
		var d: Vector2 = global_position - (o as Node2D).global_position
		var l := d.length()
		if l > 0.01 and l < 64.0:
			sep += d / l * (1.0 - l / 64.0)
		elif l <= 0.01:
			sep += Vector2.from_angle(float(_vaga) * TAU / 8.0 + 0.2)  # em cima do outro: sai para um lado fixo
	return sep * 1.2

# aviso do golpe: fica vermelho, recua e um arco vermelho aparece no chao na direcao do heroi
func _avisar_golpe() -> void:
	if sprite == null or target == null or not is_instance_valid(target):
		return
	var dir := global_position.direction_to(target.global_position)
	_bote = -dir * 6.0
	var base := Color(1.25, 0.92, 0.92, 1) if is_targeted else Color(1, 1, 1, 1)
	sprite.modulate = Color(1.6, 0.65, 0.6, 1)
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", base, maxf(0.1, _golpe_timer))
	if not boss and get_parent() != null:
		GolpeFx.arco(get_parent(), global_position + Vector2(0, 8), dir, Color(1.0, 0.25, 0.2, 0.5), 46.0 * body_reach, 90.0, 14.0, 1.0, int(global_position.y) - 1)
	_voz("grunhido", 0.8)

# voz do monstro comum, posicional e baixinha (chefe tem os sons proprios em game_extras/boss_skills)
func _voz(evento: String, volume := 1.0, min_gap := 0.12) -> void:
	if boss:
		return
	if enemy_name.contains("Javali"):
		AudioManager.play_sfx_em("javali_" + evento, global_position, volume, min_gap)
	else:
		AudioManager.play_sfx_em("mob_grunhido", global_position, volume * 0.85, min_gap, 0.85, 1.15)

func receive_damage(amount: int) -> void:
	if boss and not has_meta("luta_inicio_ms") and amount > 0:
		set_meta("luta_inicio_ms", Time.get_ticks_msec())  # cronometro do recorde contra chefe
	vida = max(0, vida - amount)
	_info_ate_ms = Time.get_ticks_msec() + 3000
	if amount > 0 and vida > 0:
		_ficha_espera = 0.0  # apanhou: quer revidar (pega a proxima ficha livre)
		_voz("dor", 0.7, 0.25)
	_update_health_bar()
	if vida <= 0:
		var world := get_parent()
		if world != null and sprite != null:
			var death_frames := _death_frames()
			if death_frames.is_empty():
				CombatJuice.spawn_death_burst(world, sprite.global_position, sprite.texture, sprite.global_scale, sprite.flip_h)
			else:
				CombatJuice.spawn_death_burst(world, sprite.global_position, null, sprite.global_scale, sprite.flip_h)
				# apply_hit_reaction sai cedo com vida <= 0: a direcao do golpe final sai daqui
				var dir := Vector2.ZERO
				if target != null and is_instance_valid(target):
					dir = target.global_position.direction_to(global_position)
				_spawn_death_animation(world, death_frames, dir)
		if not boss:
			Dificuldade.registrar_abate()
		_soltar_ficha()
		killed.emit(self)
		queue_free()

func apply_hit_reaction(from_pos: Vector2, force: float) -> void:
	if vida <= 0 or sprite == null:
		return
	if charge_state == "dash":
		force = 0.0
	var direction := from_pos.direction_to(global_position)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	knockback_velocity = direction * force * (0.3 if boss else 1.0)
	hit_react_timer = HIT_REACT_DURATION
	if hit_flash_tween != null and hit_flash_tween.is_valid():
		hit_flash_tween.kill()
		sprite.modulate = _rest_modulate()
	HitFeedback.piscar(sprite)  # flash branco por shader (o modulate fica com a cor de elite/descanso)

func _update_charge(delta: float) -> bool:
	var distance := global_position.distance_to(target.global_position)
	match charge_state:
		"":
			charge_cooldown -= delta
			if charge_cooldown > 0.0 or distance > charge_range_max:
				return false
			if distance < charge_range_min:
				# Colado no jogador: recua alguns passos para ganhar distancia.
				charge_state = "backoff"
				charge_timer = 0.9
				return true
			charge_state = "windup"
			charge_timer = charge_windup * (Dificuldade.mult_aviso() if investida_curta else 1.0)
			charge_dir = global_position.direction_to(target.global_position)
			_show_charge_marker()
			_voz("guincho", 0.85, 0.3)
			velocity = Vector2.ZERO
			_update_visual_animation(delta)
			return true
		"backoff":
			charge_timer -= delta
			velocity = target.global_position.direction_to(global_position) * speed * 1.6
			var back_previous := global_position
			move_and_slide()
			if obstacle_checker.is_valid() and bool(obstacle_checker.call(global_position)):
				global_position = back_previous
				charge_timer = 0.0
			_update_visual_animation(delta)
			if charge_timer <= 0.0 or distance >= charge_range_min + 60.0:
				charge_state = "windup"
				charge_timer = charge_windup
				charge_dir = global_position.direction_to(target.global_position)
				_show_charge_marker()
				_voz("guincho", 0.85, 0.3)
				velocity = Vector2.ZERO
			return true
		"windup":
			charge_timer -= delta
			velocity = Vector2.ZERO
			_update_visual_animation(delta)
			sprite.position += Vector2(randf_range(-3.0, 3.0), randf_range(-1.0, 1.0))
			sprite.modulate = Color(1.7, 0.55, 0.45, 1.0) if int(charge_timer * 14.0) % 2 == 0 else _rest_modulate()
			if charge_timer <= 0.0:
				charge_state = "dash"
				charge_timer = charge_duration
				_voz("investida", 0.9, 0.2)
				charge_hit_done = false
				sprite.modulate = _rest_modulate()
			return true
		"dash":
			charge_timer -= delta
			velocity = charge_dir * charge_speed
			var previous_position := global_position
			move_and_slide()
			if obstacle_checker.is_valid() and bool(obstacle_checker.call(global_position)):
				global_position = previous_position
				charge_timer = 0.0
			if not charge_hit_done and global_position.distance_to(target.global_position) <= charge_hit_radius:
				charge_hit_done = true
				var damage := CombatSystem.physical_damage(int(round(ataque * charge_damage_mult)), target.defesa)
				_prepare_special_visual()
				target.last_hit = {"golpe": charge_name, "de": enemy_name}
				target.receive_damage(damage, poison_chance, global_position)
				if charge_stun > 0.0 and target.has_method("apply_stun"):
					target.apply_stun(charge_stun)
				CombatJuice.shake(get_viewport().get_camera_2d(), 9.0 if boss else 4.0, 0.3 if boss else 0.18)
				if investida_curta:
					charge_timer = minf(charge_timer, 0.06)  # acertou: freia logo depois do tranco
			_update_visual_animation(delta)
			if charge_timer <= 0.0:
				charge_state = "tired"
				charge_timer = charge_tired
				_remove_charge_marker()
			return true
		"tired":
			charge_timer -= delta
			velocity = Vector2.ZERO
			_update_visual_animation(delta)
			if hit_flash_tween == null or not hit_flash_tween.is_running():
				sprite.modulate = Color(0.72, 0.8, 1.0, 1.0)
			if charge_timer <= 0.0:
				charge_state = ""
				charge_cooldown = charge_cd_base * (BOSS_ENRAGED_CHARGE_COOLDOWN_MULT if _is_enraged() else 1.0)
				sprite.modulate = _rest_modulate()
				if investida_curta:
					_soltar_ficha(0.6)  # investiu: passa a vez
			return true
	return false

# Chefe com golpes no game_rules.json: o boss_skills escolhe o golpe; a investida usa a maquina abaixo.
# Chefe sem golpes cadastrados continua so com a investida antiga.
func _update_boss(delta: float) -> bool:
	if not charge_state.is_empty() or boss_skills == null or not boss_skills.has_attacks():
		return _update_charge(delta)
	return boss_skills.update(delta)

func begin_charge(a: Dictionary) -> void:
	charge_name = str(a.get("nome", "Investida"))
	charge_speed = float(a.get("velocidade", CHARGE_SPEED))
	charge_windup = maxf(0.6, float(a.get("aviso_s", CHARGE_WINDUP)))
	charge_damage_mult = float(a.get("dano_mult", CHARGE_DAMAGE_MULT))
	charge_stun = float(a.get("atordoa_s", CHARGE_STUN_SECONDS))
	charge_range_min = float(a.get("alcance_min", CHARGE_RANGE_MIN))
	charge_duration = clampf(float(a.get("alcance_max", 340.0)) / maxf(1.0, charge_speed), 0.5, 1.6)
	var distance := global_position.distance_to(target.global_position)
	charge_dir = global_position.direction_to(target.global_position)
	if distance < charge_range_min:
		charge_state = "backoff"
		charge_timer = 0.9
		return
	charge_state = "windup"
	charge_timer = charge_windup
	_show_charge_marker()
	velocity = Vector2.ZERO

func _is_enraged() -> bool:
	return boss and vida_max > 0 and float(vida) / float(vida_max) <= BOSS_ENRAGE_HP_PCT

func _cancel_charge() -> void:
	if charge_state.is_empty():
		return
	charge_state = ""
	charge_cooldown = charge_cd_base * 0.5
	_remove_charge_marker()
	if sprite != null:
		sprite.modulate = _rest_modulate()

func _show_charge_marker() -> void:
	_remove_charge_marker()
	var world := get_parent()
	if world == null:
		return
	var length := charge_speed * charge_duration + 40.0
	var half := charge_hit_radius * 0.55
	charge_marker = Polygon2D.new()
	charge_marker.polygon = PackedVector2Array([Vector2(0, -half), Vector2(length, -half), Vector2(length + 30.0, 0), Vector2(length, half), Vector2(0, half)])
	charge_marker.color = Color(1.0, 0.08, 0.04, 0.0)
	charge_marker.z_as_relative = false
	charge_marker.z_index = -30
	world.add_child(charge_marker)
	charge_marker.global_position = global_position
	charge_marker.rotation = charge_dir.angle()
	var tween := charge_marker.create_tween().set_loops()
	tween.tween_property(charge_marker, "color:a", 0.62, 0.16)
	tween.tween_property(charge_marker, "color:a", 0.32, 0.16)

func _remove_charge_marker() -> void:
	if charge_marker != null and is_instance_valid(charge_marker):
		charge_marker.queue_free()
	charge_marker = null

func _exit_tree() -> void:
	_remove_charge_marker()
	_soltar_ficha()

func _rest_modulate() -> Color:
	if burn_timer > 0:
		return Color(1.25, 0.78, 0.48, 1.0)
	if is_targeted:
		return Color(1.25, 0.92, 0.92, 1)
	if _is_enraged():
		return Color(1.25, 0.82, 0.78, 1.0)  # furioso: avermelhado
	return Color.WHITE

func _fit_sprite_to_enemy() -> void:
	if sprite.texture == null:
		return
	var tex_size: Vector2 = sprite.texture.get_size()
	var used := _visible_rect(sprite.texture)
	var size_mult: float = float(ENEMY_SIZE.get(enemy_name, BOSS_SIZE_DEFAULT if boss else ENEMY_SIZE_DEFAULT))
	var visible_height: float = maxf(8.0, used.size.y)
	var sprite_scale: float = _player_visible_height() * size_mult / visible_height
	sprite.scale = Vector2(sprite_scale, sprite_scale)
	# Pes (base visivel) no chao do inimigo (y = +20), qualquer que seja a borda do PNG.
	var feet_from_center: float = (used.end.y - tex_size.y * 0.5) * sprite_scale
	var top_from_center: float = (used.position.y - tex_size.y * 0.5) * sprite_scale
	sprite.position = Vector2(0, 20.0 - feet_from_center)
	var top_y: float = sprite.position.y + top_from_center
	body_reach = clampf(size_mult, 1.0, 2.0)
	if shadow_sprite != null:
		var width_factor: float = clampf(used.size.x * sprite_scale / 70.0, 0.6, 3.2)
		shadow_sprite.position = Vector2(0, 22)
		# mais larga e mais alta que o corpo: a elipse sai para os lados e para baixo dos pes
		shadow_sprite.scale = Vector2(1.0, 0.62) * width_factor
	# Nome e barra de vida logo acima da cabeca.
	label.offset_top = top_y - 34.0
	label.offset_bottom = top_y - 14.0
	health_bar.offset_top = top_y - 12.0
	health_bar.offset_bottom = top_y - 4.0

func _player_visible_height() -> float:
	if target != null and is_instance_valid(target) and "sprite" in target:
		var player_sprite: Sprite2D = target.sprite
		if player_sprite != null and player_sprite.texture != null:
			# 0.8: o recorte do jogador inclui a arma erguida acima da cabeca.
			var height: float = _visible_rect(player_sprite.texture).size.y * absf(player_sprite.scale.y) * 0.8
			if height >= 20.0:
				return height
	return PLAYER_VISIBLE_HEIGHT

static func _visible_rect(texture: Texture2D) -> Rect2:
	var key := texture.resource_path
	if key.is_empty():
		key = "id:%d" % texture.get_instance_id()  # quadro montado do equipamento (ImageTexture)
	if _visible_rect_cache.has(key):
		return _visible_rect_cache[key]
	var rect := Rect2(Vector2.ZERO, texture.get_size())
	var image := texture.get_image()
	if image != null:
		if image.is_compressed():
			image.decompress()
		var used: Rect2i = image.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			rect = Rect2(used)
	if not key.is_empty():
		_visible_rect_cache[key] = rect
	return rect

func _load_visual_frames(sprite_path: String) -> void:
	idle_frames.clear()
	walk_frames.clear()
	directional_frames.clear()
	var packed_frames := _load_packed_mob_frames(sprite_path)
	if not packed_frames.is_empty():
		directional_frames = packed_frames
		idle_frames = directional_frames.get("idle_front", [])
		walk_frames = directional_frames.get("walk_front", directional_frames.get("fly_front", []))
		if not idle_frames.is_empty():
			sprite.texture = idle_frames[0]
		visual_side_only = _detect_side_only()
		return
	var base := sprite_path.replace(".png", "")
	for i in range(1, 3):
		var path := "%s_idle_%d.png" % [base, i]
		if ResourceLoader.exists(path):
			idle_frames.append(load(path))
	for i in range(1, 5):
		var path := "%s_walk_%d.png" % [base, i]
		if ResourceLoader.exists(path):
			walk_frames.append(load(path))
	if sprite.texture != null and idle_frames.is_empty():
		idle_frames.append(sprite.texture)

func _load_packed_mob_frames(sprite_path: String) -> Dictionary:
	if not sprite_path.begins_with("res://assets/sprites/mobs/"):
		return {}
	var result: Dictionary = {}
	var parts := sprite_path.split("/")
	var mobs_index := parts.find("mobs")
	if mobs_index < 0 or mobs_index + 1 >= parts.size():
		return {}
	var asset := str(parts[mobs_index + 1])
	visual_asset = asset
	for animation in ["idle", "walk", "fly", "move", "run", "dash", "attack", "hit", "death"]:
		for direction in ["front", "back", "left", "right"]:
			var frames: Array = []
			for i in range(1, 25):
				var path := "res://assets/sprites/mobs/%s/%s_%s/%s_%s_%s_%02d.png" % [asset, animation, direction, asset, animation, direction, i]
				if not ResourceLoader.exists(path):
					break
				var texture := load(path)
				if texture != null:
					frames.append(texture)
			if not frames.is_empty():
				result["%s_%s" % [animation, direction]] = frames
	return result

func _detect_side_only() -> bool:
	if _side_only_cache.has(visual_asset):
		return bool(_side_only_cache[visual_asset])
	var front: Array = directional_frames.get("idle_front", [])
	var left: Array = directional_frames.get("idle_left", [])
	var result := front.is_empty() and not left.is_empty()
	if not front.is_empty() and not left.is_empty():
		var front_image := (front[0] as Texture2D).get_image()
		var left_image := (left[0] as Texture2D).get_image()
		result = front_image != null and left_image != null and front_image.get_size() == left_image.get_size() and front_image.get_data() == left_image.get_data()
	_side_only_cache[visual_asset] = result
	return result

func _visual_direction_from_velocity() -> String:
	if abs(velocity.x) > FACING_DEADZONE:
		visual_facing_right = velocity.x > 0.0
	if velocity.length() <= 4.0:
		return visual_direction
	# Histerese de eixo: na diagonal mantem a direcao atual em vez de alternar.
	var horizontal: bool = visual_direction in ["left", "right"]
	if abs(velocity.x) > abs(velocity.y) * AXIS_HYSTERESIS:
		horizontal = true
	elif abs(velocity.y) > abs(velocity.x) * AXIS_HYSTERESIS:
		horizontal = false
	if horizontal:
		visual_direction = "right" if visual_facing_right else "left"
	else:
		visual_direction = "back" if velocity.y < 0.0 else "front"
	return visual_direction

func _frames_for_state(moving: bool) -> Array:
	if directional_frames.is_empty():
		return walk_frames if moving and not walk_frames.is_empty() else idle_frames
	var direction := _visual_direction_from_velocity()
	visual_flip_from_left = false
	if visual_side_only:
		# Arte so lateral: sempre os frames da esquerda, espelhados para a direita.
		visual_flip_from_left = visual_facing_right
		direction = "left"
	var frame_direction := direction
	if direction == "right":
		var side_preferred := "walk" if moving else "idle"
		var side_frames: Array = directional_frames.get("%s_left" % side_preferred, [])
		if side_frames.is_empty() and moving:
			for side_alt in ["run", "fly", "move", "dash"]:
				side_frames = directional_frames.get("%s_left" % side_alt, [])
				if not side_frames.is_empty():
					break
		if side_frames.is_empty():
			side_frames = directional_frames.get("idle_left", [])
		if not side_frames.is_empty():
			visual_flip_from_left = true
			return side_frames
	var preferred := "walk" if moving else "idle"
	var frames: Array = directional_frames.get("%s_%s" % [preferred, frame_direction], [])
	if frames.is_empty() and moving:
		frames = directional_frames.get("run_%s" % frame_direction, [])
	if frames.is_empty() and moving:
		frames = directional_frames.get("fly_%s" % frame_direction, [])
	if frames.is_empty() and moving:
		frames = directional_frames.get("move_%s" % frame_direction, [])
	if frames.is_empty() and moving:
		frames = directional_frames.get("dash_%s" % frame_direction, [])
	if frames.is_empty():
		frames = directional_frames.get("idle_%s" % frame_direction, [])
	if frames.is_empty():
		frames = directional_frames.get("idle_front", [])
	return frames

func _update_visual_animation(delta: float) -> void:
	var moving := velocity.length() > 4.0
	var frames := _frames_for_state(moving)
	var state := "move" if moving else "idle"
	var attack_frames := _attack_frames() if visual_attack_timer > 0.0 else []
	if not attack_frames.is_empty():
		frames = attack_frames
		state = "attack"
	var correndo := charge_state == "dash" and not directional_frames.is_empty()
	if correndo:
		var corrida := _packed_frames_facing("run")
		if not corrida.is_empty():
			frames = corrida
			state = "move"
	if frames.is_empty():
		return
	var direction := "side" if visual_side_only else _visual_direction_from_velocity()
	var anim_key := "%s_%s" % [state, direction]
	if anim_key != visual_animation_key:
		visual_animation_key = anim_key
		visual_frame_index = 0
		visual_frame_timer = 0.0
	if directional_frames.is_empty() and moving and abs(velocity.x) > FACING_DEADZONE:
		sprite.flip_h = velocity.x < 0.0
	elif not directional_frames.is_empty():
		sprite.flip_h = visual_flip_from_left
	var attack_delay := pose_frame_time if pose_frame_time > 0.0 else ATTACK_FRAME_TIME
	var delay := attack_delay if state == "attack" else (0.05 if correndo else (0.12 if moving else 0.42))
	visual_frame_timer += delta
	if visual_frame_timer >= delay:
		visual_frame_timer = 0.0
		if state == "attack":
			visual_frame_index = min(visual_frame_index + 1, frames.size() - 1)
		else:
			visual_frame_index = (visual_frame_index + 1) % frames.size()
	sprite.texture = frames[visual_frame_index % frames.size()]
	var ajuste := _ajuste_da_tira(frames) if (state == "move" or (state == "attack" and _ataque_e_corrida)) else Vector2(1.0, 0.0)
	var movement_offset := Vector2(0.0, ajuste.y)
	var movement_scale := Vector2.ONE
	if moving and frames.size() < 2:
		procedural_walk_time += delta
		var step := sin(procedural_walk_time * TAU * 5.5)
		var sway := cos(procedural_walk_time * TAU * 5.5)
		movement_offset = Vector2(sway * 1.6, -abs(step) * 2.0)
		movement_scale = Vector2(1.0 + abs(step) * 0.025, 1.0 - abs(step) * 0.018)
	elif not moving:
		procedural_walk_time = 0.0
	var punching := visual_attack_timer > 0.0 and state != "attack"
	visual_attack_timer = max(0.0, visual_attack_timer - delta)
	if visual_attack_timer <= 0.0:
		pose_frame_time = 0.0
	if punching:
		var side := -1.0 if sprite.flip_h else 1.0
		sprite.scale = visual_base_scale * 1.08
		sprite.position = visual_base_position + Vector2(3.0 * side, -1.0) + _bote
	else:
		sprite.scale = visual_base_scale * movement_scale * ajuste.x
		sprite.position = visual_base_position + movement_offset + _bote
	if hit_react_timer > 0.0:
		var squash := hit_react_timer / HIT_REACT_DURATION
		sprite.scale *= Vector2(1.0 + 0.22 * squash, 1.0 - 0.18 * squash)

static func _mediana_visivel(frames: Array) -> Vector2:
	# x = altura visivel mediana, y = base (pes) mediana, em pixels da textura
	var alturas: Array[float] = []
	var bases: Array[float] = []
	for t in frames:
		var r := _visible_rect(t as Texture2D)
		alturas.append(r.size.y)
		bases.append(r.end.y)
	alturas.sort()
	bases.sort()
	return Vector2(alturas[alturas.size() / 2], bases[bases.size() / 2])

# Devolve (escala extra, deslocamento y) para a tira de movimento ficar do tamanho da de parado.
func _ajuste_da_tira(frames: Array) -> Vector2:
	if frames.is_empty() or directional_frames.is_empty():
		return Vector2(1.0, 0.0)
	var chave := (frames[0] as Texture2D).resource_path
	if chave.is_empty():
		return Vector2(1.0, 0.0)
	var base_y := 0.0
	var mult := 1.0
	if _ajuste_tira_cache.has(chave):
		var c: Vector2 = _ajuste_tira_cache[chave]
		mult = c.x
		base_y = c.y
	else:
		var parado: Array = directional_frames.get("idle_front", [])
		for dir in ["front", "back", "left", "right"]:
			if chave.contains("_%s/" % dir) and directional_frames.has("idle_%s" % dir):
				parado = directional_frames["idle_%s" % dir]
		if parado.is_empty() or parado == frames:
			_ajuste_tira_cache[chave] = Vector2(1.0, 0.0)
			return Vector2(1.0, 0.0)
		var p := _mediana_visivel(parado)
		var m := _mediana_visivel(frames)
		var r := p.x / maxf(1.0, m.x)
		if r > 1.06:
			mult = clampf(r, 1.0, 1.6)
		base_y = m.y
		_ajuste_tira_cache[chave] = Vector2(mult, base_y)
	if mult <= 1.0:
		return Vector2(1.0, 0.0)
	# mantem a base da criatura no mesmo ponto do chao ao ampliar
	var meio := (frames[0] as Texture2D).get_size().y * 0.5
	var s := absf(visual_base_scale.y)
	return Vector2(mult, -(base_y - meio) * s * (mult - 1.0))

func _packed_frames_facing(animation: String) -> Array:
	if directional_frames.is_empty():
		return []
	var direction := visual_direction
	if visual_side_only or direction == "right":
		direction = "left"
	return directional_frames.get("%s_%s" % [animation, direction], directional_frames.get("%s_left" % animation, []))

func _prepare_special_visual() -> void:
	special_attack_frames = []
	pose_frame_time = 0.0
	var poses := CombatVisuals.options("actors", visual_asset)
	if not poses.is_empty():
		special_attack_frames = CombatVisuals.frames(str(poses[special_attack_index % poses.size()]), true)
	var effects := CombatVisuals.options("effects", visual_asset)
	# efeito "" = golpe sem efeito no alvo (lista alinhada com as poses: so o golpe especial tem efeito)
	if not effects.is_empty() and is_instance_valid(target):
		var fx := str(effects[special_attack_index % effects.size()])
		if not fx.is_empty():
			CombatVisuals.play(get_parent(), fx, target.global_position, target.global_position.x > global_position.x)
	special_attack_index += 1

# Pose de golpe de chefe (boss_skills: campo "pose"): toca a tira inteira em "duration" segundos.
func play_pose(frames: Array, duration: float) -> void:
	if frames.is_empty() or duration <= 0.0:
		return
	special_attack_frames = frames
	visual_attack_timer = duration
	pose_frame_time = duration / float(frames.size())
	visual_animation_key = ""

func _attack_frames() -> Array:
	_ataque_e_corrida = false
	if not special_attack_frames.is_empty():
		return special_attack_frames
	var golpe := _packed_frames_facing("attack")
	if golpe.is_empty():
		# mob sem tira de ataque (javali): o bote usa a tira de corrida
		golpe = _packed_frames_facing("run")
		_ataque_e_corrida = not golpe.is_empty()
	return golpe

func _death_frames() -> Array:
	if visual_asset in DEATH_ANIM_BLOCKLIST:
		return []
	return _packed_frames_facing("death")

func _spawn_death_animation(world: Node, frames: Array, dir: Vector2 = Vector2.ZERO) -> void:
	# O inimigo sai da arvore na hora (drops/XP/respawn); a morte toca num sprite solto.
	# Morte com peso (qualidade Media/Alta e HitFeedback ligado): o corpo desliza na direcao
	# do golpe, da um pulinho, cai achatando e levanta poeira; depois esmaece e afunda.
	var com_peso := HitFeedback.ativo and Atmosfera.qualidade != Atmosfera.Qualidade.BAIXA
	var root := Node2D.new()
	root.z_index = z_index
	var corpse := Sprite2D.new()
	corpse.texture = frames[0]
	corpse.texture_filter = sprite.texture_filter
	corpse.flip_h = sprite.flip_h
	corpse.scale = visual_base_scale
	corpse.position = visual_base_position
	root.add_child(corpse)
	world.add_child(root)
	root.global_position = global_position
	HitFeedback.brilho_abate(corpse)  # golpe que mata: branco 2-3 quadros no corpo que o jogador ve
	# varias mortes no mesmo quadro (golpe em area): cada corpo seguinte comeca 40-70 ms depois,
	# para nao cairem todos juntos num bolo (so com peso; na qualidade Baixa caem juntos)
	var atraso := 0.0
	if com_peso:
		var quadro := Engine.get_process_frames()
		if quadro == _morte_quadro:
			_morte_atraso_acum += randf_range(0.04, 0.07)
		else:
			_morte_quadro = quadro
			_morte_atraso_acum = 0.0
		atraso = _morte_atraso_acum
	var tween := corpse.create_tween()
	if atraso > 0.0:
		tween.tween_interval(atraso)
	for frame in frames.slice(1):
		tween.tween_interval(DEATH_FRAME_TIME)
		tween.tween_callback(corpse.set.bind("texture", frame))
	if not com_peso:
		tween.tween_interval(DEATH_HOLD_TIME)
		tween.tween_property(root, "modulate:a", 0.0, 0.4)
		tween.tween_callback(root.queue_free)
		return
	if dir == Vector2.ZERO:
		dir = Vector2.LEFT if corpse.flip_h else Vector2.RIGHT
	var inicio := root.global_position
	var desliza := dir * randf_range(14.0, 40.0) * Vector2(1.0, 0.72)  # empurrao variado (ate ~40 px)
	root.set_meta("morte_inicio", inicio)
	var base_s := visual_base_scale
	var base_p := visual_base_position
	var pes := 20.0  # chao do inimigo (ver _fit_sprite_to_enemy)
	var queda := root.create_tween()
	if atraso > 0.0:
		queda.tween_interval(atraso)
	queda.tween_property(root, "global_position", inicio + desliza, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var corpo := corpse.create_tween()
	if atraso > 0.0:
		corpo.tween_interval(atraso)
	corpo.tween_property(corpse, "position:y", base_p.y - 8.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	corpo.tween_property(corpse, "position:y", base_p.y, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	corpo.tween_callback(func() -> void:
		if is_instance_valid(world) and world.is_inside_tree():
			CombatJuice.poeira_chao(world, root.global_position + Vector2(0, pes), dir)
		# baque do corpo (ciclo 4): som proprio com corpo grave, variante/pitch/volume sorteados
		AudioManager.play_sfx_em("baque_morte", root.global_position, randf_range(1.15, 1.5), 0.06, 0.86, 1.06))
	# pouso: achata (1,12 x 0,88) com os pes presos no chao e volta em 0,1 s
	corpo.tween_method(func(k: float) -> void:
		var f: Vector2 = Vector2(1.12, 0.88).lerp(Vector2.ONE, k)
		corpse.scale = base_s * f
		corpse.position.y = pes + (base_p.y - pes) * f.y, 0.0, 1.0, 0.1)
	# segura o corpo no chao: esmaece (alpha ate 0,6, sem escurecer: a silhueta nao some na terra)
	# e afunda 3 px antes de sumir
	var quadros := DEATH_FRAME_TIME * float(frames.size() - 1)
	tween.tween_interval(maxf(0.0, 0.3 - quadros))
	tween.tween_property(root, "modulate:a", 0.6, DEATH_HOLD_TIME)
	tween.parallel().tween_property(corpse, "position:y", base_p.y + 3.0, DEATH_HOLD_TIME)
	tween.tween_property(root, "modulate:a", 0.0, 0.4)
	tween.tween_callback(root.queue_free)

func _ensure_shadow() -> void:
	if shadow_sprite != null:
		return
	var texture := textura_sombra()
	if texture == null:
		return
	shadow_sprite = Sprite2D.new()
	shadow_sprite.texture = texture
	shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadow_sprite.z_as_relative = false
	shadow_sprite.z_index = SOMBRA_Z
	add_child(shadow_sprite)
	# nome e barra de vida acima de todas as unidades (z dos corpos vai ate 1024)
	if label != null:
		label.z_as_relative = false
		label.z_index = PLACA_Z
	if health_bar != null:
		health_bar.z_as_relative = false
		health_bar.z_index = PLACA_Z

# Sombra de contato (heroi, monstros, NPCs e drops): elipse fria, nucleo ~0,55 de alfa e borda suave.
# Fica no z absoluto SOMBRA_Z: acima do chao (agua -101/-102, pedacos do mapa -100, chao do
# Sistemico e props de chao -99) e abaixo de qualquer unidade, assim a sombra de quem esta
# mais abaixo nao pinta o corpo de quem esta acima. Qualidade Baixa: degrade simples sem nucleo.
const SOMBRA_Z := -98
const PLACA_Z := 1060
static var _sombra_cache := {}

static func textura_sombra() -> Texture2D:
	var baixa := Atmosfera.qualidade == Atmosfera.Qualidade.BAIXA
	if _sombra_cache.has(baixa):
		return _sombra_cache[baixa]
	# mesma cor fria das sombras do cenario (Atmosfera.SOMBRA_COR, shader sombra_cenario).
	# Nucleo ~0,55-0,6 largo (ate 55% do raio) e borda suave: a parte escura aparece FORA dos pes;
	# antes o nucleo forte ficava todo escondido embaixo das pernas e so sobrava a borda clara.
	var cor: Color = Atmosfera.SOMBRA_COR
	var g := Gradient.new()
	if baixa:
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(cor, 0.6), Color(cor, 0.0)])
	else:
		g.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
		g.colors = PackedColorArray([Color(cor, 0.6), Color(cor, 0.54), Color(cor, 0.24), Color(cor, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 96
	t.height = 42
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_sombra_cache[baixa] = t
	return t

func set_targeted(value: bool) -> void:
	is_targeted = value
	if label == null or sprite == null:
		return
	if is_targeted:
		label.add_theme_color_override("font_color", Color("#ff4b4b"))
		sprite.modulate = Color(1.25, 0.92, 0.92, 1)
	else:
		label.add_theme_color_override("font_color", Color("#ffd36b") if boss else Color.WHITE)
		sprite.modulate = Color.WHITE

func apply_pet_debuff(kind: String, amount: float, duration: float) -> void:
	debuff_timer = max(debuff_timer, duration)
	match kind:
		"defense_down", "magic_mark":
			defesa = max(0, base_defesa - int(round(amount)))
		"weakness":
			ataque = max(1, base_ataque - int(round(amount)))
		"slow":
			slow_multiplier = clamp(1.0 - amount, 0.45, 1.0)

func apply_stun(duration: float) -> void:
	stun_timer = max(stun_timer, duration)
	_golpe_timer = 0.0  # atordoado no meio do golpe: o golpe nao sai
	label.add_theme_color_override("font_color", Color("#8fd7ff"))

func apply_burn(amount: int, duration: float) -> void:
	burn_damage = max(1, amount)
	burn_timer = max(burn_timer, duration)
	burn_tick_timer = 1.0
	sprite.modulate = Color(1.25, 0.78, 0.48, 1.0)

func _update_health_bar() -> void:
	if health_bar == null:
		return
	health_bar.max_value = vida_max
	health_bar.value = vida

func _sprite_path(name_value: String) -> String:
	# Mobs refeitos com tools/mob_sprites/import_mob_strip.py passam a usar os
	# frames empacotados assim que a pasta existir; senao cai no PNG antigo.
	var packed_asset := str(PACKED_MOB_ASSETS.get(name_value, ""))
	if not packed_asset.is_empty():
		var packed_path := "res://assets/sprites/mobs/%s/idle_front/%s_idle_front_01.png" % [packed_asset, packed_asset]
		if ResourceLoader.exists(packed_path):
			return packed_path
	match name_value:
		"Javali Selvagem":
			return "res://assets/sprites/mobs/javali_selvagem/idle_front/javali_selvagem_idle_front_01.png"
		"Lobo Cinzento":
			return "res://assets/sprites/mobs/lobo_selvagem/idle_front/lobo_selvagem_idle_front_01.png"
		"Espirito Fraco":
			return "res://assets/sprites/enemy_espirito.png"
		"Aprendiz Corrompido":
			return "res://assets/sprites/enemy_aprendiz.png"
		"Morcego Pequeno":
			return "res://assets/sprites/mobs/morcego_selvagem/idle_front/morcego_selvagem_idle_front_01.png"
		"Aranha Venenosa":
			return "res://assets/sprites/enemy_aranha.png"
		"Javali Bruto":
			return "res://assets/sprites/mobs/javali_selvagem/idle_front/javali_selvagem_idle_front_01.png"
		"Lobo Alfa":
			return "res://assets/sprites/mobs/lobo_selvagem/idle_front/lobo_selvagem_idle_front_01.png"
		"Rei Javali":
			return "res://assets/sprites/mobs/javali_rei/idle_front/javali_rei_idle_front_01.png"
		"Espectro Arcano":
			return "res://assets/sprites/enemy_espirito_arcano.png"
		"Sentinela Arcano":
			return "res://assets/sprites/enemy_sentinela_arcano.png"
		"Arquimago Corrompido":
			return "res://assets/sprites/enemy_arquimago_corrompido.png"
		"Morcego Sombrio":
			return "res://assets/sprites/mobs/morcego_selvagem/idle_front/morcego_selvagem_idle_front_01.png"
		"Aranha Rainha":
			return "res://assets/sprites/enemy_aranha_rainha.png"
		"Matriarca Venenosa":
			return "res://assets/sprites/enemy_aranha_matriarca.png"
		"Bandido das Colinas":
			return "res://assets/sprites/enemy_bandido_colinas.png"
		"Golem de Pedra":
			return "res://assets/sprites/enemy_golem_pedra.png"
		"Senhor das Colinas":
			return "res://assets/sprites/mobs/javali_rei/idle_front/javali_rei_idle_front_01.png"
		"Guardiao Cristalino":
			return "res://assets/sprites/enemy_guardiao_cristalino.png"
		"Draco Jovem":
			return "res://assets/sprites/enemy_draco_jovem.png"
		"Tita de Cristal":
			return "res://assets/sprites/enemy_tita_cristal.png"
		"Cavaleiro Sombrio":
			return "res://assets/sprites/enemy_cavaleiro_sombrio.png"
		"General Infernal":
			return "res://assets/sprites/enemy_general_infernal.png"
	return "res://assets/sprites/enemy_javali.png"


# Quadro do golpe: o dano so sai se o heroi ainda estiver perto (um pouco mais que o alcance de inicio).
func _soltar_golpe(distance: float) -> void:
	if vida <= 0 or target == null or not is_instance_valid(target):
		return
	if distance > 52.0 * body_reach:
		return
	_bote = global_position.direction_to(target.global_position) * 14.0
	if not boss:
		_soltar_ficha(0.7 + randf() * 0.6)  # bateu: passa a vez para quem esta cercando
	target.last_hit = {"golpe": "chefe_corpo_a_corpo" if boss else "inimigo_comum", "de": enemy_name}
	target.receive_damage(_golpe_dano, poison_chance, global_position)


# ---- Comportamento (arvore de decisao) ----

# Decide o papel TODO quadro (antes, colado no heroi o papel ficava velho: sem ficha e parado para sempre).
# Devolve false so quando ja esta colado no heroi com a ficha (fica parado batendo).
func _decidir_e_mover(distance: float, delta: float) -> bool:
	_rumo_atual = _decidir_rumo(distance, delta)
	return not (_papel == "atacar" and distance <= 34.0 * body_reach)

func _decidir_rumo(distance: float, delta: float) -> Vector2:
	var heroi := target.global_position
	if boss:
		_papel = "atacar"
		var vaga_chefe := heroi + Vector2.from_angle(float(_vaga) * TAU / 8.0) * 38.0
		return global_position.direction_to(vaga_chefe if distance < 110.0 else heroi)
	# 1. recuar: com pouca vida, os covardes fogem por um tempo (uma vez so) e depois voltam
	if _covarde and _fuga_restante > 0.0 and vida * 4 <= vida_max:
		_fuga_restante -= delta
		_papel = "recuar"
		_soltar_ficha()
		_golpe_timer = 0.0
		return heroi.direction_to(global_position)
	# 2. perto: quem tem ficha ataca, o resto cerca
	if distance < 150.0:
		if _pegar_ficha():
			_papel = "atacar"
			var vaga := heroi + Vector2.from_angle(float(_vaga) * TAU / 8.0) * 38.0
			return global_position.direction_to(vaga if distance < 110.0 else heroi)
		_papel = "cercar"
		# cada um tem a sua vaga no anel de fora (8 vagas), e o anel gira devagar: espalha em volta
		# do heroi em vez de juntar todos no mesmo lado
		var giro := float(Time.get_ticks_msec()) * 0.00025 * _desvio_lado
		var angulo := float(_vaga) * TAU / 8.0 + giro
		var ponto := heroi + Vector2.from_angle(angulo) * 100.0
		if global_position.distance_to(ponto) < 10.0:
			return Vector2.ZERO
		return global_position.direction_to(ponto)
	# 3. longe: persegue mirando onde o heroi vai estar
	_papel = "perseguir"
	var adiante := clampf(distance / 300.0, 0.0, 0.45)
	return global_position.direction_to(heroi + target.velocity * adiante)


# Desvio de obstaculo: se o caminho reto bate, tenta 40/80/120 graus para um lado e depois para o outro.
func _desviar(rumo: Vector2) -> Vector2:
	if rumo == Vector2.ZERO or not obstacle_checker.is_valid():
		return rumo
	const PASSO := 26.0
	if not bool(obstacle_checker.call(global_position + rumo * PASSO)):
		return rumo
	for graus in [40.0, 80.0, 120.0]:
		for lado in [_desvio_lado, -_desvio_lado]:
			var r := rumo.rotated(deg_to_rad(graus) * lado)
			if not bool(obstacle_checker.call(global_position + r * PASSO)):
				_desvio_lado = lado
				return r
	return Vector2.ZERO


func _tem_ficha() -> bool:
	if boss or target == null:
		return true
	return _ficha_chave != 0 and (_fichas.get(_ficha_chave, []) as Array).has(self)


func _pegar_ficha() -> bool:
	if boss or target == null:
		return true
	var chave := target.get_instance_id()
	var lista: Array = (_fichas.get(chave, []) as Array).filter(func(e) -> bool:
		return is_instance_valid(e) and e.is_inside_tree() and int(e.vida) > 0)
	_fichas[chave] = lista
	if lista.has(self):
		_ficha_chave = chave
		return true
	if _ficha_espera > 0.0 or lista.size() >= Dificuldade.fichas_de_ataque():
		return false
	lista.append(self)
	_ficha_chave = chave
	return true


func _soltar_ficha(espera: float = 0.0) -> void:
	if espera > 0.0:
		_ficha_espera = espera
	if _ficha_chave == 0:
		return
	var lista: Array = _fichas.get(_ficha_chave, [])
	lista.erase(self)
	_ficha_chave = 0
