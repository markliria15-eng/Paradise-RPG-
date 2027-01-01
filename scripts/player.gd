extends CharacterBody2D
class_name Player

# Estado e regras do personagem jogavel. Os atributos "raw" guardam a
# progressao real; os atributos exibidos recebem bonus de equipamentos/joias.
signal stats_changed
signal message_requested(text: String)
signal damage_taken(amount: int)
signal healed(amount: int)
signal died
var ultima_perda_niveis := 0
var fantasma := false  # morto em evento de chefe/PvP: anda e observa, nao luta nem apanha
signal attack_requested(power: float, radius: float, skill_id: String)
signal skill_area_requested(power: float, radius: float, skill_id: String)
signal dash_requested(distance: float, skill_id: String)
signal self_effect_requested(skill_id: String)

var class_name_selected := ""
var character_name := "Aventureiro"
var level := 1
var xp := 0
var ouro := 0
var diamantes := 0
var vida := 100
var vida_max := 100
var mana := 50
var mana_max := 50
var ataque := 10
var ataque_distancia := 0
var defesa := 5
var raw_ataque := 10
var raw_defesa := 5
var velocidade_ataque := 1.0
var velocidade_movimento := 180.0
var alcance := 60.0
var ataque_magico := 0
var xp_ataque := 0
var xp_defesa := 0
var xp_speed_attack := 0
var speed_attack_level := 1
var incoming_hits := 0
var physical_damage_pct := 0.0
var mana_regen_pct := 0.0
var attack_speed_pct := 0.0
var move_speed_pct := 0.0
var companion_physical_damage_pct := 0.0
var companion_mana_regen_pct := 0.0
var companion_attack_speed_pct := 0.0
var companion_move_speed_pct := 0.0
var companion_vida_max_pct := 0.0
var companion_defense_pct := 0.0  # afinidade alta com pets defensivos (main.gd _pet_affinity_bonus)
var shield_points := 0
var poison_timer := 0.0
# Atordoamento (ex.: investida do Rei Javali): sem mover, atacar ou usar skills.
var stun_timer := 0.0
# Lentidao (golpes de chefe: poca de gelo/cristal, pedras): reduz a velocidade por alguns segundos
var slow_timer := 0.0
var slow_pct := 0.0
var terrain_speed := 1.0  # lama/agua rasa (main.gd -> _update_terrain_speed)
# Esquiva (rolamento): game_rules.json -> "esquiva"; main.gd passa a config em dodge_cfg
var dodge_cfg: Dictionary = {}
var dodge_timer := 0.0
var dodge_cooldown := 0.0
var invuln_timer := 0.0
var dodge_dir := Vector2.DOWN
var last_move_dir := Vector2.DOWN
# Talentos (game_rules.json -> talentos -> classe): talents = {id: nivel} (salvo no mmo_cache pelo main)
var talents: Dictionary = {}
var talent_tree: Array = []
var talent_dodge_cdr := 0.0
# Quem deu o ultimo golpe (para a tela de morte): {"golpe": "...", "de": "..."}
var last_hit: Dictionary = {}
var stun_fx: Node2D
var skills: Dictionary = {}
var in_safe_zone := false

var inventory := InventorySystem.new()
var class_data: Dictionary = {}
var item_db: ItemDatabase
var can_attack := true
var war_cry_timer := 0.0
var war_cry_bonus := 0.0
var hero_hour_timer := 0.0
var hero_attack_bonus := 0.0
var hero_defense_bonus := 0.0
var agility_timer := 0.0
var agility_move_bonus := 0.0
var agility_attack_bonus := 0.0
var current_sprite_path := ""
var mount_lift := 0.0  # px que o heroi sobe quando esta montado (main.gd _update_mount_rider)
var degrau_alvo := 0.0  # px do degrau sob os pes (main._altura_degrau: ancora deitada em Valdoria)
var degrau := 0.0       # sobe/desce suave ate degrau_alvo
var sprite_base_y := 0.0
var mount_hide_body := false
var current_sprite_flip := false
var current_sprite_direction := "front"
var walk_anim_time := 0.0
var walk_anim_frame := 0
var walk_frame_cache: Dictionary = {}
var walk_anim_sequence_cache: Dictionary = {}
var idle_anim_time := 0.0
# Animacao de acao por cima de parado/andar: "attack", "hurt" ou "death".
var action_anim := ""
var action_time := 0.0
var action_frame_cache: Dictionary = {}
# Visual do equipamento por camadas (equip_visual/<classe>/): o corpo de roupa de baixo (pele/<quadro>) e
# por cima, cada uma num arquivo so com a peca: capa, pernas, tronco, cabeca (do conjunto equipado em cada
# espaco; peca sem desenho proprio usa as camadas da armadura de sempre "_base") e por fim escudo e arma
# (armas/<material>/). Espaco vazio = pele a mostra. Ver _compor_equip e tools/equip_visual/.
const EQUIP_VISUAL_ROOT := "res://assets/sprites/equip_visual"
const MAO_DE_TRAS_DESLOCA := Vector2i(6, -2)  # espada na mao de tras (virado para a esquerda): para tras e um pouco acima
const EQUIP_VISUAL_SETS := {"Set de Ouro": "ouro"}
const EQUIP_VISUAL_PELE := "pele"  # roupa de baixo, maos vazias
const EQUIP_VISUAL_BASE := "_base"  # armadura de sempre da classe (item sem desenho proprio)
const EQUIP_SLOTS_CABECA := ["head", "helmet"]
const EQUIP_SLOTS_TRONCO := ["chest", "armor"]
const EQUIP_SLOTS_PERNAS := ["legs", "pants", "foot_left", "foot_right", "boots"]
# material da arma pelo nome do item (pasta armas/<material>; sem pasta usa armas/padrao)
const EQUIP_MATERIAIS := [["Enferruj", "enferrujada"], ["Ouro", "ouro"], ["Titanio", "titanio"], ["Mithril", "mithril"],
	["Obsidiana", "obsidiana"], ["Crista", "cristal"], ["Celest", "celeste"], ["Infernal", "infernal"], ["Ferro", "ferro"]]
var esconder_elmo := false  # elmo continua equipado (atributos), so nao aparece
var visual_cabeca := ""  # "" = nada (pele); "ouro", "_base"...
var visual_tronco := ""
var visual_pernas := ""
var visual_arma := ""  # material da arma ("" = maos vazias)
var visual_escudo := ""
var _equip_tex_cache: Dictionary = {}
var _equip_img_cache: Dictionary = {}
var _equip_assinatura := ""
var is_dying := false
var death_emitted := false
# Animacao de profissao em loop (profissoes.gd): "martelo", "picareta", "machado", "colher", "moer",
# "cozinhar". Quadros {pack}_{anim}_{left|right}_{1..4}.png (tools/char_sprites/recortar_profissoes.py).
# Sem os quadros (classe sem arte), cai no golpe "attack" ou no agachar desenhado por codigo.
signal golpe_trabalho
var trabalho := ""
var trabalho_t := 0.0
var trabalho_quadro := -1
const TRABALHO_SEQ := {
	"martelo": {"seq": [0, 1, 2, 3], "t": 0.13, "golpe": 2, "loop": true},
	"picareta": {"seq": [0, 1, 2, 3], "t": 0.13, "golpe": 2, "loop": true},
	"machado": {"seq": [0, 1, 2, 3], "t": 0.12, "golpe": 2, "loop": true},
	"colher": {"seq": [0, 1, 2, 2, 1, 2, 2, 3], "t": 0.2, "golpe": 2, "loop": false},
	"moer": {"seq": [0, 1, 2, 3], "t": 0.17, "golpe": 1, "loop": true},
	"cozinhar": {"seq": [2], "t": 0.4, "golpe": -1, "loop": true, "anim": "colher"},
}
const CUSTOM_PLAYER_TARGET_HEIGHT := 128.0
# Pack frames_192 (quadro 192, corpo ~168 px) reduzido na proporcao 157/192:
# a textura vira 119 px na tela e o corpo fica com ~104 px.
const HD_PLAYER_TARGET_HEIGHT := 119.0
const WALK_FRAME_TIME := 0.11
# Andar sem deslizar: o passo dos sprites foi desenhado para a velocidade base da classe; o ritmo
# dos quadros acompanha a velocidade REAL (montaria, Agilidade, lama, parede), medida apos mover.
var velocidade_real := 0.0
var _ultima_pos := Vector2.INF
const IDLE_FRAME_TIME := 0.2
const ACTION_FRAME_TIME := {"attack": 0.075, "hurt": 0.07, "death": 0.2}
const DEATH_HOLD_TIME := 0.7
const FALLBACK_PLAYER_SCALE := 3.05
const WALK_CLASS_ASSET_ROOT := "res://assets/sprites/player_frames_caminhada_classes"

@onready var sprite: Sprite2D = $Sprite2D
# Animacao procedural (respiracao, passo, esticar/achatar, recuo): no ProceduralAnimator da cena
@onready var animador: ProceduralAnimator = get_node_or_null("ProceduralAnimator") as ProceduralAnimator
# Ataque em 3 tempos (antecipacao, golpe, recuperacao): o AnimationPlayer "TemposAtaque" da cena troca o
# quadro do ataque (ataque_quadro) e chama _tempo_antecipacao/_tempo_golpe/_tempo_recuperacao/_tempo_fim.
# O dano, o acerto e os efeitos saem em _tempo_golpe, no quadro exato do golpe.
@onready var tempos_ataque: AnimationPlayer = get_node_or_null("TemposAtaque") as AnimationPlayer
var ataque_quadro := -1
var _golpe_pendente: Array = []
var _golpes_pedidos := 0
# animacao do golpe (2026-12-13): vira para o monstro, combo de 3 e soco alternando os bracos
var golpe_combo := 0           # 0, 1, 2 dentro da sequencia (zera depois de ~0,9 s sem golpe)
var soco_espelhado := false    # soco de frente/costas: golpes impares usam o outro braco (quadro espelhado)
var _dir_golpe := Vector2.ZERO
var _ultimo_golpe_ms := -100000
@onready var health_bar: ProgressBar = $HealthBar
@onready var name_label: Label = $NameLabel
var shadow_sprite: Sprite2D

func setup(chosen_class: String, data: Dictionary, database: ItemDatabase) -> void:
	collision_layer = 1
	collision_mask = 0
	class_name_selected = chosen_class
	class_data = data
	item_db = database
	if skills.is_empty():
		skills = SkillProgressionSystem.default_skills()
	var base: Dictionary = data.get("base", {})
	vida_max = int(base.get("vida", 100))
	mana_max = int(base.get("mana", 50))
	vida = vida_max
	mana = mana_max
	ataque = int(base.get("ataque", 10))
	ataque_distancia = 0
	defesa = int(base.get("defesa", 5))
	raw_ataque = ataque
	raw_defesa = defesa
	velocidade_ataque = float(base.get("velocidade_ataque", 1.0))
	velocidade_movimento = float(base.get("velocidade_movimento", 180))
	alcance = float(base.get("alcance", 60))
	_set_player_sprite(_player_sprite_path(chosen_class), false)
	_refresh_walk_frame_cache()
	# "comeca_no_soco" (classes.json): o personagem novo comeca sem arma, lutando no soco; a arma
	# da classe ("weapon") e comprada no ferreiro depois.
	if not bool(data.get("comeca_no_soco", false)) and not str(data.get("weapon", "")).is_empty():
		inventory.add_item(str(data.get("weapon", "")), 1)
		inventory.equip(str(data.get("weapon", "")), item_db.get_item(str(data.get("weapon", ""))))
	inventory.add_item("Pocao pequena de vida", 3)
	inventory.add_item("Pocao pequena de mana", 3)
	recalculate_equipment()
	_update_health_bar()
	stats_changed.emit()

# direcao do joystick de toque (main_interface._update_touch_move); manda mais que o teclado quando ativo.
# Vai direto para o movimento: as acoes move_* tem deadzone 0.5 no Input Map, que travava meio joystick.
var touch_input := Vector2.ZERO

func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if touch_input != Vector2.ZERO:
		input = touch_input
	if is_dying:
		input = Vector2.ZERO
	if stun_timer > 0.0:
		stun_timer -= delta
		input = Vector2.ZERO
		if stun_fx != null:
			stun_fx.rotation += delta * 5.0
		if stun_timer <= 0.0:
			_clear_stun()
	if input != Vector2.ZERO:
		last_move_dir = input.normalized()
	if dodge_cooldown > 0.0:
		dodge_cooldown -= delta
	if invuln_timer > 0.0:
		invuln_timer -= delta
	if dodge_timer > 0.0:
		dodge_timer -= delta
		var dodge_speed := float(dodge_cfg.get("distancia_px", 155.0)) / maxf(0.1, float(dodge_cfg.get("duracao_s", 0.42)))
		velocity = dodge_dir * dodge_speed
		move_and_slide()
		_ultima_pos = global_position
		if sprite != null:
			sprite.modulate.a = 0.55 if dodge_timer > 0.0 else 1.0
		if animador != null:
			animador.atualizar_movimento(velocity)
			if dodge_timer <= 0.0:
				animador.cair()
		z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
		_update_health_bar()
		return
	_update_directional_sprite(input, delta)
	_atualizar_degrau(delta)
	# Sistemico: lentidao de resfriado/enlameado e escorregao no gelo
	velocity = Sistemico.mover(self, velocity, input * velocidade_movimento * (1.0 + move_speed_pct + agility_move_bonus) * terrain_speed, delta)
	if slow_timer > 0.0:
		slow_timer -= delta
		velocity *= 1.0 - slow_pct
		if sprite != null:
			sprite.self_modulate = Color(0.7, 0.85, 1.0) if slow_timer > 0.0 else Color.WHITE
	move_and_slide()
	if _ultima_pos != Vector2.INF and delta > 0.0:
		velocidade_real = minf(1200.0, global_position.distance_to(_ultima_pos) / delta)
	_ultima_pos = global_position
	_animar_corpo()
	# profundidade pela linha dos pes (~20 px abaixo do centro), como os props (base) e os pets;
	# assim heroi e montaria nao ficam desenhados atras da fonte com os pes na frente dela
	z_index = clampi(int(global_position.y + 20.0), -1024, 1024)
	_update_health_bar()
	if war_cry_timer > 0:
		war_cry_timer -= delta
		if war_cry_timer <= 0:
			war_cry_bonus = 0
			stats_changed.emit()
	if hero_hour_timer > 0:
		hero_hour_timer -= delta
		if hero_hour_timer <= 0:
			hero_attack_bonus = 0
			hero_defense_bonus = 0
			stats_changed.emit()
	if agility_timer > 0:
		agility_timer -= delta
		if agility_timer <= 0:
			agility_move_bonus = 0
			agility_attack_bonus = 0
			stats_changed.emit()
	if poison_timer > 0:
		poison_timer -= delta
		if int(poison_timer * 10) % 10 == 0:
			if vida <= 1:
				last_hit = {"golpe": "veneno", "de": str(last_hit.get("de", ""))}
			_take_raw_damage(1)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.keycode == KEY_SHIFT):
		if start_dodge():
			AudioManager.play_sfx("abrir", 0.8, 0.1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("attack"):
		basic_attack()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("skill_1"):
		use_skill(0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("skill_2"):
		use_skill(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("skill_3"):
		use_skill(2)
		get_viewport().set_input_as_handled()

func is_stunned() -> bool:
	return stun_timer > 0.0

func talent_points_total() -> int:
	return maxi(0, level - 1)

func talent_points_spent() -> int:
	var n := 0
	for k in talents:
		n += int(talents[k])
	return n

func _apply_talents() -> void:
	talent_dodge_cdr = 0.0
	for branch in talent_tree:
		for t in branch.get("talentos", []):
			var rank := int(talents.get(str(t.get("id", "")), 0))
			if rank <= 0:
				continue
			var bonus: Dictionary = t.get("bonus_por_nivel", {})
			for stat in bonus:
				var v: float = float(bonus[stat]) * rank
				match str(stat):
					"vida_max":
						vida_max += int(v)
					"mana_max":
						mana_max += int(v)
					"ataque":
						ataque += int(v)
					"ataque_distancia":
						ataque_distancia += int(v)
					"defesa":
						defesa += int(v)
					"ataque_magico":
						ataque_magico += int(v)
					"physical_damage_pct":
						physical_damage_pct += v
					"mana_regen_pct":
						mana_regen_pct += v
					"attack_speed_pct":
						attack_speed_pct += v
					"move_speed_pct":
						move_speed_pct += v
					"esquiva_recarga_pct":
						talent_dodge_cdr += v

func can_dodge() -> bool:
	return not fantasma and dodge_cooldown <= 0.0 and not is_dying and not is_stunned() and mana >= int(dodge_cfg.get("custo_mana", 8))

# Rolamento na direcao do movimento: alguns instantes sem levar dano
func start_dodge() -> bool:
	if not can_dodge():
		return false
	mana -= int(dodge_cfg.get("custo_mana", 8))
	dodge_dir = last_move_dir
	dodge_timer = float(dodge_cfg.get("duracao_s", 0.42))
	invuln_timer = float(dodge_cfg.get("invencivel_s", 0.3))
	dodge_cooldown = float(dodge_cfg.get("recarga_s", 2.5)) * (1.0 - clampf(talent_dodge_cdr, 0.0, 0.5))
	stats_changed.emit()
	if animador != null:
		animador.pular()
	GolpeFx.fantasmas(self, sprite, dodge_timer)
	return true

func apply_slow(pct: float, seconds: float) -> void:
	slow_pct = clampf(pct, 0.0, 0.8)
	slow_timer = maxf(slow_timer, seconds)

func apply_stun(seconds: float) -> void:
	stun_timer = maxf(stun_timer, seconds)
	sprite.modulate = Color(0.72, 0.78, 1.0, 1.0)
	if stun_fx == null:
		stun_fx = Node2D.new()
		stun_fx.position = Vector2(0, -92)
		stun_fx.z_as_relative = false
		stun_fx.z_index = 1100
		add_child(stun_fx)
		for i in 3:
			var star := Polygon2D.new()
			var points := PackedVector2Array()
			for k in 10:
				var radius := 9.0 if k % 2 == 0 else 4.0
				var angle := TAU * float(k) / 10.0 - PI / 2.0
				points.append(Vector2(cos(angle), sin(angle)) * radius)
			star.polygon = points
			star.color = Color("#ffe066")
			var orbit := TAU * float(i) / 3.0
			star.position = Vector2(cos(orbit) * 26.0, sin(orbit) * 9.0)
			stun_fx.add_child(star)
	message_requested.emit("Atordoado!")

func _clear_stun() -> void:
	stun_timer = 0.0
	sprite.modulate = Color.WHITE
	if stun_fx != null:
		stun_fx.queue_free()
		stun_fx = null

# Game feel: apertar o ataque um pouco antes do golpe anterior acabar guarda o aperto
# e o proximo golpe sai sozinho na hora certa (antes o aperto era perdido e o combo "engasgava").
const BUFFER_ATAQUE_MS := 220
var _ataque_guardado_ate := 0

func basic_attack() -> void:
	if not can_attack and not fantasma and not is_dying:
		_ataque_guardado_ate = Time.get_ticks_msec() + BUFFER_ATAQUE_MS
		return
	if fantasma or not can_attack or is_stunned() or is_dying:
		return
	if in_safe_zone:
		message_requested.emit("Zona segura: ataques bloqueados perto dos portais.")
		return
	_gain_speed_attack_xp()
	pedir_golpe(1.0, alcance, "basic_attack")
	_start_attack_cooldown()

func use_skill(index: int) -> void:
	var skills: Array = class_data.get("skills", [])
	if fantasma or index >= skills.size() or is_stunned() or is_dying:
		return
	var skill: Dictionary = skills[index]
	if in_safe_zone:
		message_requested.emit("Zona segura: habilidades de ataque bloqueadas.")
		return
	if not SkillSystem.can_use(self, skill):
		return
	var golpes_antes := _golpes_pedidos
	SkillSystem.cast(self, skill)
	_add_skill_xp("magic", 4)
	_gain_speed_attack_xp()
	self_effect_requested.emit(str(skill.get("id", "")))
	if _golpes_pedidos == golpes_antes:
		# habilidade sem golpe (buff, escudo, pulo): so o gesto de ataque
		_play_action("attack")
		if animador != null:
			animador.atacar(_vetor_olhar())
	_start_attack_cooldown()

func _start_attack_cooldown() -> void:
	can_attack = false
	if not is_inside_tree():
		can_attack = true
		return
	var tree := get_tree()
	if tree == null:
		can_attack = true
		return
	await tree.create_timer(1.0 / get_attack_speed()).timeout
	can_attack = true
	if Time.get_ticks_msec() <= _ataque_guardado_ate:
		_ataque_guardado_ate = 0
		basic_attack()

func get_attack_speed() -> float:
	return min(2.35, velocidade_ataque * (1.0 + attack_speed_pct + agility_attack_bonus))

func get_attack_value() -> float:
	return ataque * (1.0 + war_cry_bonus + hero_attack_bonus)

func receive_damage(amount: int, poison_chance: float = 0.0, de_onde: Vector2 = Vector2.INF) -> void:
	if fantasma or is_dying or invuln_timer > 0.0:
		return
	var final_damage := amount
	if shield_points > 0:
		var absorbed: int = min(shield_points, final_damage)
		shield_points -= absorbed
		final_damage -= absorbed
	if class_name_selected == "Guerreiro":
		incoming_hits += 1
		if incoming_hits >= 5:
			final_damage = int(ceil(final_damage * 0.7))
			incoming_hits = 0
	if hero_defense_bonus > 0:
		final_damage = max(1, int(ceil(float(final_damage) * (1.0 - hero_defense_bonus))))
	if final_damage > 0:
		_take_raw_damage(final_damage)
		_gain_defense_xp()
		if not is_dying and action_anim != "attack":
			_play_action("hurt")
		if not is_dying:
			HitFeedback.levar_golpe(get_viewport().get_camera_2d(), self, clampf(float(amount) / maxf(1.0, float(vida_max)) * 6.0, 0.25, 1.0))
		if not is_dying and animador != null:
			# recuo para longe de quem bateu (sem posicao: para tras de onde esta olhando)
			animador.levar_dano(global_position - de_onde if de_onde != Vector2.INF else -_vetor_olhar())
	if poison_chance > 0 and randf() <= poison_chance:
		poison_timer = 5.0

func _take_raw_damage(amount: int) -> void:
	if amount <= 0 or is_dying or fantasma:
		return
	# PROVISORIO (fase de testes): paradise/invencivel no project.godot deixa a vida infinita,
	# mas so no Godot de teste (debug); APK/EXE de verdade nunca fica invencivel.
	if OS.is_debug_build() and bool(ProjectSettings.get_setting("paradise/invencivel", false)):
		return
	vida = max(0, vida - amount)
	damage_taken.emit(amount)
	_update_health_bar()
	stats_changed.emit()
	if vida <= 0:
		_start_death()

# Toca a animacao de morte e so depois avisa o main (que leva o jogador de
# volta). Sem frames de morte no pack, morre na hora como antes.
func _start_death() -> void:
	if _action_frames("death", current_sprite_direction).is_empty() or not is_inside_tree():
		died.emit()
		return
	is_dying = true
	death_emitted = false
	_clear_stun()
	poison_timer = 0.0
	_play_action("death")

func heal(amount: int) -> void:
	if amount <= 0 or fantasma:
		return
	var before := vida
	vida = min(vida_max, vida + amount)
	var recovered := vida - before
	if recovered > 0:
		healed.emit(recovered)
	_update_health_bar()
	stats_changed.emit()

func recover_mana(amount: int) -> void:
	mana = min(mana_max, mana + amount)
	stats_changed.emit()

func spend_mana(amount: int) -> bool:
	var reduced_amount := int(ceil(float(amount) * (1.0 - SkillProgressionSystem.mana_efficiency_bonus(skills))))
	if mana < reduced_amount:
		return false
	mana -= reduced_amount
	stats_changed.emit()
	return true

func pay_life_percent(percent: float) -> bool:
	var cost: int = int(ceil(float(vida_max) * percent))
	if vida <= int(ceil(float(vida_max) * 0.2)):
		message_requested.emit("Seifador de Almas nao pode ser usado com 20% de vida ou menos.")
		return false
	if vida - cost <= 0:
		return false
	_take_raw_damage(cost)
	return true

func on_hit_enemy(skill_id: String = "basic_attack") -> void:
	xp_ataque += 5
	var needed := 100 + ataque * 25
	if xp_ataque >= needed:
		xp_ataque -= needed
		raw_ataque += 1
		recalculate_equipment()
	var progression_id := _progression_for_attack(skill_id)
	var xp_amount := 6 if progression_id == "magic" else 5
	_add_skill_xp(progression_id, xp_amount)
	stats_changed.emit()

func _gain_defense_xp() -> void:
	xp_defesa += 6
	var needed := 100 + defesa * 25
	if xp_defesa >= needed:
		xp_defesa -= needed
		raw_defesa += 1
		recalculate_equipment()
	_add_skill_xp("protection", 6)
	stats_changed.emit()

func _gain_speed_attack_xp() -> void:
	xp_speed_attack += 2
	var needed := 100 + speed_attack_level * 30
	if xp_speed_attack >= needed and velocidade_ataque < 2.0:
		xp_speed_attack -= needed
		speed_attack_level += 1
		velocidade_ataque = min(2.0, velocidade_ataque + 0.03)
	stats_changed.emit()

func _add_skill_xp(skill_id: String, amount: int) -> void:
	var messages := SkillProgressionSystem.add_xp(skills, skill_id, amount, class_name_selected)
	for message in messages:
		recalculate_equipment()
		message_requested.emit(message)

func _progression_for_attack(skill_id: String) -> String:
	if skill_id in ["fireball", "arcane_blast", "mystic_shield", "blue_meteor", "burning_fireball", "fire_hurricane"]:
		return "magic"
	if skill_id in ["precise_shot", "arrow_rain", "stun_shot", "agility"] or class_name_selected == "Arqueiro":
		return "distance"
	return "fighting"

func damage_multiplier_for(skill_id: String) -> float:
	match _progression_for_attack(skill_id):
		"magic":
			return 1.0 + SkillProgressionSystem.magic_damage_bonus(skills)
		"distance":
			return 1.0 + SkillProgressionSystem.distance_damage_bonus(skills)
	return 1.0 + SkillProgressionSystem.fighting_damage_bonus(skills)

func gain_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next_level():
		xp -= xp_to_next_level()
		level += 1
		vida_max += 10
		mana_max += 5
		raw_ataque += 1
		if level % 2 == 0:
			raw_defesa += 1
		vida = vida_max
		mana = mana_max
		recalculate_equipment()
	stats_changed.emit()

func xp_to_next_level() -> int:
	return 100 + level * 80

func on_enemy_killed() -> void:
	if class_name_selected == "Mago":
		recover_mana(int(mana_max * 0.08))

func recalculate_equipment() -> void:
	var keep_hp_ratio: float = float(vida) / max(1.0, float(vida_max))
	var keep_mp_ratio: float = float(mana) / max(1.0, float(mana_max))
	var base: Dictionary = class_data.get("base", {})
	vida_max = int(base.get("vida", vida_max)) + (level - 1) * 10
	var magic_level := int(skills.get("magic", {}).get("level", 10))
	mana_max = int(base.get("mana", mana_max)) + (level - 1) * 5 + max(0, magic_level - 10) * 3
	ataque = raw_ataque
	inventory.extra_slots = int(item_db.get_item(str(inventory.equipment.get("backpack", ""))).get("bag_slots", 0))
	ataque_distancia = 0
	defesa = raw_defesa
	ataque_magico = 0
	physical_damage_pct = 0
	mana_regen_pct = 0
	attack_speed_pct = 0
	move_speed_pct = 0
	for item_name in inventory.equipment.values():
		if str(item_name).is_empty():
			continue
		var item: Dictionary = item_db.get_item(str(item_name))
		var stats: Dictionary = PlayerStats.normalized_stats(item)
		for stat in stats.keys():
			match str(stat):
				"vida_max":
					vida_max += int(stats[stat])
				"mana_max":
					mana_max += int(stats[stat])
				"ataque":
					ataque += int(stats[stat])
				"ataque_distancia":
					ataque_distancia += int(stats[stat])
				"defesa":
					defesa += int(stats[stat])
				"ataque_magico":
					ataque_magico += int(stats[stat])
				"physical_damage_pct":
					physical_damage_pct += float(stats[stat])
				"mana_regen_pct":
					mana_regen_pct += float(stats[stat])
				"attack_speed_pct":
					attack_speed_pct += float(stats[stat])
				"move_speed_pct":
					move_speed_pct += float(stats[stat])
	defesa += SkillProgressionSystem.protection_defense_bonus(skills)
	_apply_set_bonuses()
	_apply_talents()
	vida = clamp(int(vida_max * keep_hp_ratio), 1, vida_max)
	mana = clamp(int(mana_max * keep_mp_ratio), 0, mana_max)
	atualizar_visual_equip()
	stats_changed.emit()

func _apply_set_bonuses() -> void:
	var counts := {}
	for item_name in inventory.equipment.values():
		var set_name := str(item_db.get_item(str(item_name)).get("set", ""))
		if not set_name.is_empty():
			counts[set_name] = int(counts.get(set_name, 0)) + 1
	if int(counts.get("Couro do Aventureiro", 0)) >= 4:
		vida_max += 10
		defesa += 2
		move_speed_pct += 0.03
	if int(counts.get("Ferro do Guardiao", 0)) >= 4:
		vida_max += 25
		defesa += 6
		move_speed_pct -= 0.03
	if int(counts.get("Tecido Arcano", 0)) >= 4:
		mana_max += 30
		ataque_magico += 3
		mana_regen_pct += 0.05
	if int(counts.get("Set de Couro", 0)) >= 8:
		vida_max += 18
		defesa += 3
		move_speed_pct += 0.03
	if int(counts.get("Set de Ferro", 0)) >= 8:
		vida_max += 45
		defesa += 9
	if int(counts.get("Set de Ouro", 0)) >= 8:
		vida_max += 70
		defesa += 13
		physical_damage_pct += 0.03
	if int(counts.get("Set de Titanio", 0)) >= 8:
		vida_max += 110
		defesa += 20
		attack_speed_pct += 0.03
	if int(counts.get("Set de Mithril", 0)) >= 8:
		mana_max += 120
		defesa += 24
		mana_regen_pct += 0.08
		move_speed_pct += 0.04
	if int(counts.get("Set de Obsidiana", 0)) >= 8:
		vida_max += 180
		defesa += 32
		physical_damage_pct += 0.08
	if int(counts.get("Set de Cristal", 0)) >= 8:
		vida_max += 240
		mana_max += 180
		defesa += 42
		mana_regen_pct += 0.12
		attack_speed_pct += 0.06
		move_speed_pct += 0.06
	if int(counts.get("Draconico", 0)) >= 4:
		vida_max += 80
		defesa += 10
		physical_damage_pct += 0.06
	if int(counts.get("Celestial", 0)) >= 1:
		ataque_magico += 2
		mana_regen_pct += 0.04
	if int(counts.get("Aco Sombrio", 0)) >= 4:
		vida_max += 120
		defesa += 18
		physical_damage_pct += 0.08
	if int(counts.get("Cristal Ancestral", 0)) >= 4:
		mana_max += 120
		ataque_magico += 12
		mana_regen_pct += 0.10
	if int(counts.get("Infernal", 0)) >= 2:
		vida_max += 140
		defesa += 18
		physical_damage_pct += 0.08
		attack_speed_pct += 0.04
	_apply_companion_bonuses()

func _apply_companion_bonuses() -> void:
	if companion_vida_max_pct > 0:
		vida_max += int(round(float(vida_max) * companion_vida_max_pct))
	physical_damage_pct += companion_physical_damage_pct
	mana_regen_pct += companion_mana_regen_pct
	attack_speed_pct += companion_attack_speed_pct
	move_speed_pct += companion_move_speed_pct
	if companion_defense_pct > 0:
		defesa += int(ceil(float(defesa) * companion_defense_pct))

# Vira fantasma: sai da animacao de morte, fica translucido e anda (sem penalidade)
func virar_fantasma() -> void:
	_clear_stun()
	is_dying = false
	death_emitted = false
	action_anim = ""
	action_time = 0.0
	poison_timer = 0.0
	fantasma = true
	vida = 0
	modulate = Color(0.75, 0.88, 1.0, 0.45)
	_update_health_bar()
	stats_changed.emit()

func sair_de_fantasma() -> void:
	fantasma = false
	modulate = Color.WHITE
	vida = maxi(1, int(vida_max * 0.5))
	mana = maxi(mana, int(mana_max * 0.5))
	invuln_timer = 2.0  # uns instantes para se situar
	_update_health_bar()
	stats_changed.emit()

func revive_in_city() -> void:
	_clear_stun()
	is_dying = false
	death_emitted = false
	action_anim = ""
	action_time = 0.0
	ouro = int(ouro * 0.95)
	ultima_perda_niveis = aplicar_penalidade_morte()
	vida = int(vida_max * 0.5)
	mana = int(mana_max * 0.5)
	_update_health_bar()
	stats_changed.emit()

# Morrer custa niveis (a mesma conta do servidor, server/src/managers/antiCheatManager.js):
# abaixo do nivel 5 so perde o xp do nivel atual; dali em diante perde 1 + nivel/25 niveis.
# Isso tambem tira a graca de morrer de proposito para voltar para a cidade.
static func niveis_perdidos_na_morte(nivel: int) -> int:
	if nivel < 5:
		return 0
	return mini(nivel - 1, 1 + nivel / 25)

func aplicar_penalidade_morte() -> int:
	var perde := niveis_perdidos_na_morte(level)
	for i in perde:
		# desfaz o que gain_xp deu ao subir para este nivel
		raw_ataque = maxi(1, raw_ataque - 1)
		if level % 2 == 0:
			raw_defesa = maxi(0, raw_defesa - 1)
		level -= 1
	xp = 0
	recalculate_equipment()
	return perde

func to_save() -> Dictionary:
	return {
		"name": character_name, "class": class_name_selected, "level": level, "xp": xp, "ouro": ouro, "diamantes": diamantes,
		"vida": vida, "mana": mana, "vida_max": vida_max, "mana_max": mana_max,
		"ataque": ataque, "ataque_distancia": ataque_distancia, "defesa": defesa, "raw_ataque": raw_ataque, "raw_defesa": raw_defesa, "velocidade_ataque": velocidade_ataque,
		"velocidade_movimento": velocidade_movimento, "xp_ataque": xp_ataque,
		"xp_defesa": xp_defesa, "xp_speed_attack": xp_speed_attack,
		"speed_attack_level": speed_attack_level, "skills": skills, "inventory": inventory.to_save(),
		"esconder_elmo": esconder_elmo
	}

func from_save(data: Dictionary, database: ItemDatabase, class_db: ClassDatabase) -> void:
	setup(str(data.get("class", "Guerreiro")), class_db.get_class_data(str(data.get("class", "Guerreiro"))), database)
	character_name = str(data.get("name", "Aventureiro"))
	level = int(data.get("level", level))
	xp = int(data.get("xp", xp))
	ouro = int(data.get("ouro", ouro))
	diamantes = int(data.get("diamantes", diamantes))
	raw_ataque = int(data.get("raw_ataque", data.get("ataque", ataque)))
	raw_defesa = int(data.get("raw_defesa", data.get("defesa", defesa)))
	velocidade_ataque = float(data.get("velocidade_ataque", velocidade_ataque))
	velocidade_movimento = float(data.get("velocidade_movimento", velocidade_movimento))
	xp_ataque = int(data.get("xp_ataque", 0))
	xp_defesa = int(data.get("xp_defesa", 0))
	xp_speed_attack = int(data.get("xp_speed_attack", 0))
	speed_attack_level = int(data.get("speed_attack_level", 1))
	skills = data.get("skills", SkillProgressionSystem.default_skills())
	esconder_elmo = bool(data.get("esconder_elmo", false))
	inventory.from_save(data.get("inventory", {}))
	recalculate_equipment()
	vida = int(data.get("vida", vida_max))
	mana = int(data.get("mana", mana_max))
	_update_health_bar()
	stats_changed.emit()

func _update_health_bar() -> void:
	if health_bar == null:
		return
	health_bar.max_value = vida_max
	health_bar.value = vida
	if name_label != null:
		name_label.text = "%s  Lv %d" % [character_name, level]

func _player_sprite_path(chosen_class: String) -> String:
	var art_front := _class_pack_idle_path(chosen_class, "front")
	if ResourceLoader.exists(art_front):
		return art_front
	match chosen_class:
		"Guerreiro":
			return "res://assets/sprites/player_guerreiro.png"
		"Mago":
			return "res://assets/sprites/player_mago.png"
		"Arqueiro":
			return "res://assets/sprites/player_arqueiro.png"
	return "res://assets/sprites/player_guerreiro.png"

func trabalhar(anim: String, olhar_para: Vector2) -> void:
	trabalho = anim
	trabalho_t = 0.0
	trabalho_quadro = -1
	current_sprite_direction = "left" if olhar_para.x < global_position.x else "right"
	action_anim = ""

func parar_trabalho() -> void:
	trabalho = ""
	if sprite != null:
		sprite.scale.y = sprite.scale.x  # desfaz o agachar desenhado por codigo
	_set_direction_sprite_or_default(current_sprite_direction, current_sprite_flip, false)

# devolve true enquanto a animacao de profissao controla o sprite
func _update_trabalho(delta: float) -> bool:
	if trabalho.is_empty():
		return false
	var info: Dictionary = TRABALHO_SEQ.get(trabalho, TRABALHO_SEQ["machado"])
	var anim := str(info.get("anim", trabalho))
	var frames := _action_frames(anim, current_sprite_direction)
	trabalho_t += delta
	var seq: Array = info["seq"]
	var passo := int(trabalho_t / float(info["t"]))
	if bool(info["loop"]):
		passo = passo % seq.size()
	else:
		passo = mini(passo, seq.size() - 1)
	if passo != trabalho_quadro:
		trabalho_quadro = passo
		if int(seq[passo]) == int(info["golpe"]):
			golpe_trabalho.emit()
	if frames.size() >= 4:
		_set_player_sprite(str(frames[int(seq[passo])]), false)
		return true
	# sem arte da profissao: golpe usa o ataque; agachar e um achatamento simples
	if anim in ["colher", "moer"]:
		_set_direction_sprite_or_default(current_sprite_direction, current_sprite_flip, false)
		if sprite != null:
			sprite.scale.y = sprite.scale.x * 0.82
		return true
	if passo == 0 and action_anim.is_empty():
		_play_action("attack")
	return _update_action_sprite(delta)

func _play_action(anim: String) -> void:
	if _action_frames(anim, current_sprite_direction).is_empty():
		return
	action_anim = anim
	action_time = 0.0

func _action_frames(anim: String, direction: String) -> Array:
	var key := "%s|%s|%s" % [class_name_selected, anim, direction]
	if action_frame_cache.has(key):
		return action_frame_cache[key]
	var frames: Array[String] = []
	var base := _class_pack_base_path(class_name_selected)
	if not base.is_empty():
		for i in range(1, 9):
			var path := "%s_%s_%s_%d.png" % [base, anim, direction, i]
			if not ResourceLoader.exists(path):
				break
			frames.append(path)
	action_frame_cache[key] = frames
	return frames

# Avanca a animacao de acao; devolve true enquanto ela controla o sprite.
func _update_action_sprite(delta: float) -> bool:
	if action_anim.is_empty():
		return false
	var frames := _action_frames(action_anim, current_sprite_direction)
	if frames.is_empty():
		action_anim = ""
		return false
	if action_anim == "attack" and ataque_quadro >= 0:
		# quadro controlado pelo AnimationPlayer dos 3 tempos
		_set_player_sprite(str(frames[mini(ataque_quadro, frames.size() - 1)]),
			soco_espelhado and (current_sprite_direction == "front" or current_sprite_direction == "back"))
		return true
	action_time += delta
	var frame_time: float = float(ACTION_FRAME_TIME.get(action_anim, 0.08))
	var index := int(action_time / frame_time)
	if index >= frames.size():
		if action_anim != "death":
			action_anim = ""
			return false
		index = frames.size() - 1
		if not death_emitted and action_time >= frame_time * frames.size() + DEATH_HOLD_TIME:
			death_emitted = true
			died.emit()
	_set_player_sprite(str(frames[index]), false)
	return true

func _update_directional_sprite(input: Vector2, delta: float) -> void:
	# durante o golpe o heroi continua virado para o monstro
	if input.length() >= 0.08 and action_anim != "attack" and not _class_sprite_prefix(class_name_selected).is_empty():
		if abs(input.y) > abs(input.x):
			current_sprite_direction = "back" if input.y < 0 else "front"
		else:
			current_sprite_direction = "right" if input.x > 0 else "left"
	if _update_trabalho(delta):
		return
	if _update_action_sprite(delta):
		return
	if input.length() < 0.08:
		walk_anim_time = 0.0
		walk_anim_frame = 0
		var idle_frames := _action_frames("idle", current_sprite_direction)
		if idle_frames.size() >= 2:
			# respiracao em vai-e-volta: 1 2 3 4 3 2
			idle_anim_time += delta
			var cycle := idle_frames.size() * 2 - 2
			var step := int(idle_anim_time / IDLE_FRAME_TIME) % cycle
			var index := step if step < idle_frames.size() else cycle - step
			_set_player_sprite(str(idle_frames[index]), false)
			return
		_set_direction_sprite_or_default(current_sprite_direction, current_sprite_flip, false)
		return
	idle_anim_time = 0.0
	if _class_sprite_prefix(class_name_selected).is_empty():
		return
	var next_direction := "front"
	var next_flip := false
	if abs(input.y) > abs(input.x):
		next_direction = "back" if input.y < 0 else "front"
	else:
		next_direction = "right" if input.x > 0 else "left"
		next_flip = false
	if next_direction != current_sprite_direction or next_flip != current_sprite_flip:
		walk_anim_time = 0.0
		walk_anim_frame = 0
	if velocidade_real < 12.0:
		# empurrando parede (ou o primeiro quadro do movimento): fica em pe, sem passo no lugar
		walk_anim_time = 0.0
		walk_anim_frame = 0
		_set_direction_sprite_or_default(next_direction, next_flip, false)
		return
	walk_anim_time += delta * clampf(velocidade_real / maxf(1.0, velocidade_movimento), 0.0, 2.2)
	var frame_count := _walk_frame_count_for_direction(next_direction)
	if frame_count <= 0:
		frame_count = 1
	while walk_anim_time >= WALK_FRAME_TIME:
		walk_anim_time -= WALK_FRAME_TIME
		walk_anim_frame = (walk_anim_frame + 1) % frame_count
	_set_direction_sprite_or_default(next_direction, next_flip, true)

func _set_direction_sprite_or_default(direction: String, flip_h: bool, moving: bool) -> void:
	current_sprite_direction = direction
	var path := ""
	if moving:
		var frames: Array = walk_frame_cache.get(direction, [])
		if not frames.is_empty():
			path = str(frames[_walk_sequence_frame_index(direction) % frames.size()])
		else:
			path = _class_pack_walk_path(class_name_selected, direction, _walk_sequence_frame_index(direction) + 1)
	if path.is_empty() or not ResourceLoader.exists(path):
		path = _class_pack_idle_path(class_name_selected, direction)
	if (path.is_empty() or not ResourceLoader.exists(path)) and direction in ["left", "right"]:
		path = _class_pack_idle_path(class_name_selected, "left")
		if moving:
			var fallback_frame := _walk_sequence_frame_index(direction) + 1
			var fallback_walk := _class_pack_walk_path(class_name_selected, "left", fallback_frame)
			if ResourceLoader.exists(fallback_walk):
				path = fallback_walk
				flip_h = direction == "right"
	if ResourceLoader.exists(path):
		_set_player_sprite(path, flip_h)
	else:
		_set_player_sprite(_player_sprite_path(class_name_selected), false)

func _class_pack_folder(chosen_class: String) -> String:
	match chosen_class:
		"Guerreiro":
			return "guerreiro"
		"Mago":
			return "maga_de_fogo"
		"Maga de Fogo":
			return "maga_de_fogo"
		"Maga":
			return "maga_de_fogo"
		"Arqueiro":
			return "arqueiro"
	return ""

func _class_pack_base_path(chosen_class: String) -> String:
	var folder := _class_pack_folder(chosen_class)
	if folder.is_empty():
		return ""
	# Unico pack: frames_192 (tools/char_sprites folhas <classe>). Os de 64 px foram apagados.
	return "%s/%s/frames_192/%s" % [WALK_CLASS_ASSET_ROOT, folder, folder]

func _class_pack_idle_path(chosen_class: String, direction: String) -> String:
	var base := _class_pack_base_path(chosen_class)
	if base.is_empty():
		return ""
	return "%s_idle_%s.png" % [base, direction]

func _class_pack_walk_path(chosen_class: String, direction: String, frame: int) -> String:
	var base := _class_pack_base_path(chosen_class)
	if base.is_empty():
		return ""
	return "%s_walk_%s_%d.png" % [base, direction, frame]

func _class_direction_sprite_path(chosen_class: String, direction: String, suffix: String = "") -> String:
	var normalized_direction := direction
	if normalized_direction == "side":
		normalized_direction = "left"
	if suffix.is_empty():
		var pack_idle := _class_pack_idle_path(chosen_class, normalized_direction)
		if ResourceLoader.exists(pack_idle):
			return pack_idle
	else:
		var frame_text := suffix.trim_prefix("_walk_")
		if frame_text.is_valid_int():
			var pack_walk := _class_pack_walk_path(chosen_class, normalized_direction, int(frame_text))
			if ResourceLoader.exists(pack_walk):
				return pack_walk
	var prefix := _class_sprite_prefix(chosen_class)
	if prefix.is_empty():
		return ""
	return "res://assets/sprites/player_%s_art_%s%s.png" % [prefix, direction, suffix]

func _walk_frame_count_for_direction(direction: String) -> int:
	var sequence: PackedInt32Array = _walk_sequence_for_direction(direction)
	if sequence.size() > 0:
		return sequence.size()
	var frames: Array = walk_frame_cache.get(direction, [])
	if not frames.is_empty():
		return frames.size()
	var count := 0
	for i in range(1, 13):
		if ResourceLoader.exists(_class_pack_walk_path(class_name_selected, direction, i)):
			count = i
	return max(1, count)

func _refresh_walk_frame_cache() -> void:
	walk_frame_cache.clear()
	walk_anim_sequence_cache.clear()
	action_frame_cache.clear()
	for direction in ["front", "left", "right", "back"]:
		var frames: Array[String] = []
		for i in range(1, 13):
			var path := _class_pack_walk_path(class_name_selected, direction, i)
			if ResourceLoader.exists(path):
				frames.append(path)
		if not frames.is_empty():
			walk_frame_cache[direction] = frames

func _walk_sequence_for_direction(direction: String) -> PackedInt32Array:
	if walk_anim_sequence_cache.has(direction):
		return walk_anim_sequence_cache[direction]
	var frames: Array = walk_frame_cache.get(direction, [])
	var sequence := PackedInt32Array([0])
	if frames.size() >= 4:
		# pack 192: passo esquerdo, passagem, passo direito, passagem ja desenhados
		sequence = PackedInt32Array([0, 1, 2, 3])
	elif frames.size() >= 3:
		# passo esquerdo -> passagem -> passo direito -> passagem
		sequence = PackedInt32Array([0, 1, 2, 1])
	elif frames.size() == 2:
		sequence = PackedInt32Array([0, 1])
	elif frames.size() == 1:
		sequence = PackedInt32Array([0])
	walk_anim_sequence_cache[direction] = sequence
	return sequence

func _walk_sequence_frame_index(direction: String) -> int:
	var sequence := _walk_sequence_for_direction(direction)
	if sequence.is_empty():
		return 0
	return int(sequence[walk_anim_frame % sequence.size()])

func _class_sprite_prefix(chosen_class: String) -> String:
	match chosen_class:
		"Guerreiro":
			return "guerreiro"
		"Mago":
			return "mago"
		"Maga de Fogo", "Maga":
			# sem isto a maga nunca virava de lado/costas nem andava (ficava sempre de frente)
			return "maga_de_fogo"
		"Arqueiro":
			return "arqueiro"
	return ""

func _class_has_custom_sprite(chosen_class: String) -> bool:
	for direction in ["front", "left", "right", "back"]:
		if ResourceLoader.exists(_class_pack_idle_path(chosen_class, direction)):
			return true
	return false

func _set_player_sprite(path: String, flip_h: bool) -> void:
	if current_sprite_path == path and current_sprite_flip == flip_h:
		return
	current_sprite_path = path
	current_sprite_flip = flip_h
	var com_equip := _textura_com_equip(path, flip_h)
	sprite.texture = com_equip[0]
	sprite.flip_h = bool(com_equip[1])
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fit_player_sprite()

# --- Visual do equipamento -------------------------------------------------------------

# Conjunto (pasta) das pecas equipadas nesses espacos: "" sem peca, a pasta do conjunto se tiver
# desenho, senao a armadura de sempre da classe.
func _visual_dos_slots(slots: Array) -> String:
	var folder := _class_pack_folder(class_name_selected)
	if folder.is_empty() or inventory == null or item_db == null:
		return ""
	var tem_item := false
	for slot in slots:
		var item_name := str(inventory.equipment.get(slot, ""))
		if item_name.is_empty():
			continue
		tem_item = true
		var vis := str(EQUIP_VISUAL_SETS.get(str(item_db.get_item(item_name).get("set", "")), ""))
		if not vis.is_empty() and _tem_visual(folder, vis):
			return vis
	return EQUIP_VISUAL_BASE if tem_item and _tem_visual(folder, EQUIP_VISUAL_BASE) else ""

# material da arma/escudo equipado ("" = nada)
func _visual_material(slot: String) -> String:
	var folder := _class_pack_folder(class_name_selected)
	if folder.is_empty() or inventory == null:
		return ""
	var item_name := str(inventory.equipment.get(slot, ""))
	if item_name.is_empty():
		return ""
	for par in EQUIP_MATERIAIS:
		if item_name.contains(str(par[0])) and _tem_visual(folder, "armas/" + str(par[1])):
			return str(par[1])
	return "padrao"

# compatibilidade: o que aparece num espaco sem peca (a pele)
func _visual_vazio() -> String:
	return ""

func _tem_visual(folder: String, vis: String) -> bool:
	return FileAccess.file_exists("%s/%s/%s/camadas.json" % [EQUIP_VISUAL_ROOT, folder, vis])

func _tem_pele() -> bool:
	var folder := _class_pack_folder(class_name_selected)
	return not folder.is_empty() and _tem_visual(folder, EQUIP_VISUAL_PELE)

# Chamado ao trocar equipamento ou a opcao de esconder o elmo: refaz o quadro atual.
func atualizar_visual_equip() -> void:
	var cab := _visual_dos_slots(EQUIP_SLOTS_CABECA)
	var tro := _visual_dos_slots(EQUIP_SLOTS_TRONCO)
	var per := _visual_dos_slots(EQUIP_SLOTS_PERNAS)
	var arma := _visual_material("weapon")
	var escudo := _visual_material("shield")
	var assinatura := "%s|%s|%s|%s|%s|%s|%s" % [class_name_selected, cab, tro, per, arma, escudo, esconder_elmo]
	if assinatura == _equip_assinatura:
		return
	_equip_assinatura = assinatura
	visual_cabeca = cab
	visual_tronco = tro
	visual_pernas = per
	visual_arma = arma
	visual_escudo = escudo
	_equip_tex_cache.clear()
	if sprite != null and not current_sprite_path.is_empty():
		var p := current_sprite_path
		var f := current_sprite_flip
		current_sprite_path = ""
		_set_player_sprite(p, f)

func definir_esconder_elmo(valor: bool) -> void:
	esconder_elmo = valor
	atualizar_visual_equip()

func _cabeca_visivel() -> String:
	return "" if esconder_elmo else visual_cabeca

# Devolve [textura, flip_h] do quadro montado com o equipamento.
func _textura_com_equip(path: String, flip_h: bool) -> Array:
	var folder := _class_pack_folder(class_name_selected)
	var arq := path.get_file()
	if folder.is_empty() or not arq.begins_with(folder + "_") or not _tem_pele():
		return [load(path), flip_h]
	# Arte so tem o lado esquerdo, e nela a espada fica na mao da frente (a esquerda). Virado para a
	# direita (esquerdo espelhado) isso vira a mao direita, certo; virado para a esquerda de verdade a
	# espada ia na mao esquerda ("mao invertida", 2026-12-29). Ai a espada vai para a mao de tras.
	var mao_de_tras := folder == "guerreiro" and arq.contains("_left")
	# as camadas so tem o lado esquerdo: virado para a direita, usa o esquerdo espelhado
	if arq.contains("_right"):
		var esq := arq.replace("_right", "_left")
		if ResourceLoader.exists("%s/%s/%s/%s" % [EQUIP_VISUAL_ROOT, folder, EQUIP_VISUAL_PELE, esq]):
			arq = esq
			flip_h = not flip_h
	var pele := "%s/%s/%s/%s" % [EQUIP_VISUAL_ROOT, folder, EQUIP_VISUAL_PELE, arq]
	if not ResourceLoader.exists(pele):
		return [load(path), flip_h]
	var cab := _cabeca_visivel()
	if cab.is_empty() and visual_tronco.is_empty() and visual_pernas.is_empty() and visual_arma.is_empty() and visual_escudo.is_empty():
		return [load(pele), flip_h]
	var chave := "%s|%s|%s|%s|%s|%s|%s" % [arq, cab, visual_tronco, visual_pernas, visual_arma, visual_escudo, mao_de_tras]
	if not _equip_tex_cache.has(chave):
		_equip_tex_cache[chave] = _compor_equip(folder, arq, cab, visual_tronco, visual_pernas, visual_arma, visual_escudo, mao_de_tras)
	return [_equip_tex_cache[chave], flip_h]

func _equip_img(path: String) -> Image:
	if _equip_img_cache.has(path):
		return _equip_img_cache[path]
	if _equip_img_cache.size() > 300:
		_equip_img_cache.clear()  # quadros e camadas de 192/256 px: ~45 MB no maximo
	var img: Image = null
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		if tex != null:
			img = tex.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				img.convert(Image.FORMAT_RGBA8)
	_equip_img_cache[path] = img
	return img

# Monta o quadro: corpo de roupa de baixo (menos as partes trocadas pelas pecas) -> capa -> pernas -> tronco -> cabeca -> escudo -> arma. Cada camada so tem os pixels da peca.
func _compor_equip(folder: String, arq: String, cab: String, tro: String, per: String, arma: String, escudo: String, mao_de_tras: bool = false) -> Texture2D:
	var pele := _equip_img("%s/%s/%s/%s" % [EQUIP_VISUAL_ROOT, folder, EQUIP_VISUAL_PELE, arq])
	if pele == null:
		return load("%s/%s/%s/%s" % [EQUIP_VISUAL_ROOT, folder, EQUIP_VISUAL_PELE, arq])
	var out := Image.create_empty(pele.get_width(), pele.get_height(), false, Image.FORMAT_RGBA8)
	var arma_atras := mao_de_tras and not arma.is_empty()
	if arma_atras:
		# espada na mao de tras: a camada da arma vai ATRAS do corpo, um pouco para tras e mais escura
		# (fica na sombra do corpo); a mao da frente continua aberta
		var img_arma := _equip_img("%s/%s/armas/%s/arma/%s" % [EQUIP_VISUAL_ROOT, folder, arma, arq])
		if img_arma == null:
			img_arma = _equip_img("%s/%s/armas/padrao/arma/%s" % [EQUIP_VISUAL_ROOT, folder, arq])
		if img_arma != null and img_arma.get_size() == out.get_size():
			var atras := img_arma.duplicate() as Image
			for y in atras.get_height():
				for x in atras.get_width():
					var c := atras.get_pixel(x, y)
					if c.a > 0.0:
						atras.set_pixel(x, y, Color(c.r * 0.82, c.g * 0.82, c.b * 0.82, c.a))
			out.blend_rect(atras, Rect2i(Vector2i.ZERO, atras.get_size()), MAO_DE_TRAS_DESLOCA)
	# a capa recortada so tem o que aparece (o corpo ja a cobria no desenho), entao vai por cima do corpo
	out.blend_rect(pele, Rect2i(Vector2i.ZERO, pele.get_size()), Vector2i.ZERO)
	# a peca TROCA a parte do corpo: apaga o pe/perna/braco/cabelo que ela cobre (sem sobrepor)
	_equip_apaga(out, folder, per, "apaga_pernas", arq)
	_equip_apaga(out, folder, tro, "apaga_tronco", arq)
	_equip_apaga(out, folder, cab, "apaga_cabeca", arq)
	_equip_camada(out, folder, tro, "capa", arq)
	_equip_camada(out, folder, per, "pernas", arq)
	_equip_camada(out, folder, tro, "tronco", arq)
	_equip_camada(out, folder, cab, "cabeca", arq)
	if not arma.is_empty() and not arma_atras:
		# com arma, a mao aberta do corpo sai: a camada da arma traz a mao fechada em volta do cabo
		# (tools/equip_visual/mao_na_arma.py)
		var mao := _equip_img("%s/%s/mao_arma_apaga/%s" % [EQUIP_VISUAL_ROOT, folder, arq])
		if mao != null and mao.get_size() == out.get_size():
			var vazio := Image.create_empty(out.get_width(), out.get_height(), false, Image.FORMAT_RGBA8)
			out.blit_rect_mask(vazio, mao, Rect2i(Vector2i.ZERO, out.get_size()), Vector2i.ZERO)
	if not escudo.is_empty():
		_equip_camada(out, folder, "armas/" + escudo, "escudo", arq)
	if not arma.is_empty() and not arma_atras:
		_equip_camada(out, folder, "armas/" + arma, "arma", arq)
	return ImageTexture.create_from_image(out)

func _equip_apaga(out: Image, folder: String, conj: String, mascara: String, arq: String) -> void:
	if conj.is_empty():
		return
	var m := _equip_img("%s/%s/%s/%s/%s" % [EQUIP_VISUAL_ROOT, folder, conj, mascara, arq])
	if m == null or m.get_size() != out.get_size():
		return
	var vazio := Image.create_empty(out.get_width(), out.get_height(), false, Image.FORMAT_RGBA8)
	out.blit_rect_mask(vazio, m, Rect2i(Vector2i.ZERO, out.get_size()), Vector2i.ZERO)

func _equip_camada(out: Image, folder: String, conj: String, camada: String, arq: String) -> void:
	if conj.is_empty():
		return
	var img := _equip_img("%s/%s/%s/%s/%s" % [EQUIP_VISUAL_ROOT, folder, conj, camada, arq])
	if img == null and conj.begins_with("armas/"):
		img = _equip_img("%s/%s/armas/padrao/%s/%s" % [EQUIP_VISUAL_ROOT, folder, camada, arq])
	if img != null and img.get_size() == out.get_size():
		out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)

# Sobe o heroi (sprite, nome e vida) para sentar na sela; 0 = no chao.
func set_mount_lift(value: float, hide_body: bool = false) -> void:
	# hide_body: main.gd desenha o heroi montado (sentado na sela); o sprite em pe some
	if absf(value - mount_lift) < 0.01 and hide_body == mount_hide_body:
		return
	mount_lift = value
	mount_hide_body = hide_body
	_fit_player_sprite()

func _fit_player_sprite() -> void:
	if sprite.texture == null:
		return
	_ensure_shadow()
	if _class_has_custom_sprite(class_name_selected):
		var texture_height: float = maxf(1.0, float(sprite.texture.get_height()))
		# quadros de profissao sao 256x256 (martelo acima da cabeca cabe) com o mesmo centro e
		# escala do pack de 192: o heroi fica do mesmo tamanho
		if int(texture_height) == 256:
			texture_height = 192.0
		var hd := texture_height >= 128.0
		var target_height := HD_PLAYER_TARGET_HEIGHT if hd else CUSTOM_PLAYER_TARGET_HEIGHT
		var sprite_scale: float = target_height / texture_height
		sprite.scale = Vector2(sprite_scale, sprite_scale)
		# pes: y=62 de 64 (pack antigo) ou y=184 de 192 (pack HD) -> mesma linha do chao (y~20)
		sprite.position = Vector2(0, -35 if hd else -40)
		# nome e vida logo acima da cabeca (~y -85 no pack HD)
		name_label.add_theme_font_size_override("font_size", 13)
		name_label.offset_left = -122
		name_label.offset_top = -127
		name_label.offset_right = 122
		name_label.offset_bottom = -109
		health_bar.offset_left = -56
		health_bar.offset_top = -95
		health_bar.offset_right = 56
		health_bar.offset_bottom = -87
	else:
		sprite.scale = Vector2(FALLBACK_PLAYER_SCALE, FALLBACK_PLAYER_SCALE)
		sprite.position = Vector2(0, -10)
		name_label.add_theme_font_size_override("font_size", 13)
		name_label.offset_left = -122
		name_label.offset_top = -128
		name_label.offset_right = 122
		name_label.offset_bottom = -110
		health_bar.offset_left = -52
		health_bar.offset_top = -102
		health_bar.offset_right = 52
		health_bar.offset_bottom = -94
	if mount_lift > 0.0:
		# montado: heroi, nome e vida sobem ate a sela; a sombra do heroi some (a montaria tem o corpo no chao)
		sprite.position.y -= mount_lift
		name_label.offset_top -= mount_lift
		name_label.offset_bottom -= mount_lift
		health_bar.offset_top -= mount_lift
		health_bar.offset_bottom -= mount_lift
	if shadow_sprite != null:
		shadow_sprite.visible = mount_lift <= 0.0
	sprite.visible = not mount_hide_body
	sprite_base_y = sprite.position.y
	_aplicar_degrau()

# pisou num degrau (ancora deitada): o desenho e a sombra sobem alguns px, suave, como subir um degrau
func _atualizar_degrau(delta: float) -> void:
	if is_equal_approx(degrau, degrau_alvo):
		return
	degrau = move_toward(degrau, degrau_alvo, delta * 70.0)
	_aplicar_degrau()

func _aplicar_degrau() -> void:
	if sprite == null:
		return
	sprite.position.y = sprite_base_y - degrau
	if shadow_sprite != null:
		shadow_sprite.position.y = 22.0 - degrau

func _ensure_shadow() -> void:
	if shadow_sprite != null:
		return
	# mesma sombra de contato dos monstros (Enemy.textura_sombra): acima do chao, abaixo de todas as unidades
	var texture := Enemy.textura_sombra()
	if texture == null:
		return
	shadow_sprite = Sprite2D.new()
	shadow_sprite.texture = texture
	shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadow_sprite.position = Vector2(0, 22)
	# ~86x25 px: passa dos pes para os lados e para baixo (antes 71x15 ficava escondida sob as pernas)
	shadow_sprite.scale = Vector2(0.9, 0.6)
	shadow_sprite.z_as_relative = false
	shadow_sprite.z_index = Enemy.SOMBRA_Z
	add_child(shadow_sprite)
	# nome e vida do heroi acima de todas as unidades
	if name_label != null:
		name_label.z_as_relative = false
		name_label.z_index = Enemy.PLACA_Z
	if health_bar != null:
		health_bar.z_as_relative = false
		health_bar.z_index = Enemy.PLACA_Z
	if animador != null:
		animador.definir_alvo(sprite, shadow_sprite)


# Informa o ProceduralAnimator: velocidade do corpo e quando ele deve ficar parado
# (profissao, montado e morrendo usam so os quadros desenhados).
func _animar_corpo() -> void:
	if animador == null:
		return
	animador.suspender(not trabalho.is_empty() or mount_lift > 0.0 or is_dying)
	animador.atualizar_movimento(velocity)

func _dir_ou_olhar() -> Vector2:
	return _dir_golpe if _dir_golpe != Vector2.ZERO else _vetor_olhar()

# vira o desenho para o monstro mais perto (o golpe sai para onde ele esta, nao para onde andava)
func _virar_para_alvo(alcance_busca: float) -> void:
	if not is_inside_tree():
		return
	var melhor: Node2D = null
	var melhor_d := alcance_busca + 40.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node2D
		if n == null or not is_instance_valid(n) or int(n.get("vida") if "vida" in n else 1) <= 0:
			continue
		var dist := global_position.distance_to(n.global_position)
		if dist < melhor_d:
			melhor_d = dist
			melhor = n
	if melhor == null:
		return
	var dir := global_position.direction_to(melhor.global_position)
	if dir == Vector2.ZERO:
		return
	_dir_golpe = dir
	last_move_dir = dir
	if _class_sprite_prefix(class_name_selected).is_empty():
		return
	if absf(dir.y) > absf(dir.x):
		current_sprite_direction = "back" if dir.y < 0 else "front"
	else:
		current_sprite_direction = "right" if dir.x > 0 else "left"

func _vetor_olhar() -> Vector2:
	match current_sprite_direction:
		"back":
			return Vector2.UP
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
	return Vector2.DOWN


# ---------- Ataque em 3 tempos ----------
## Pede um golpe: toca antecipacao -> golpe -> recuperacao e so manda o dano no quadro do golpe.
## area = true para habilidades em area (skill_area_requested). Sem o AnimationPlayer, golpeia na hora.
func pedir_golpe(power: float, radius: float, skill_id: String, area: bool = false) -> void:
	_golpes_pedidos += 1
	_dir_golpe = Vector2.ZERO
	soco_espelhado = false
	if not area:
		_virar_para_alvo(radius)
		var agora := Time.get_ticks_msec()
		golpe_combo = (golpe_combo + 1) % 3 if agora - _ultimo_golpe_ms < 900 else 0
		_ultimo_golpe_ms = agora
		soco_espelhado = visual_arma.is_empty() and golpe_combo == 1
	if tempos_ataque == null or not tempos_ataque.has_animation("ataque") or _action_frames("attack", current_sprite_direction).is_empty():
		_soltar_golpe([area, power, radius, skill_id])
		_play_action("attack")
		if animador != null:
			animador.atacar(_vetor_olhar())
		return
	if not _golpe_pendente.is_empty():
		_tempo_golpe()  # golpe anterior ainda nao saiu: solta antes de comecar outro
	_golpe_pendente = [area, power, radius, skill_id]
	action_anim = "attack"
	action_time = 0.0
	ataque_quadro = 0
	tempos_ataque.stop()
	tempos_ataque.play("ataque")

func pedir_golpe_area(power: float, radius: float, skill_id: String) -> void:
	pedir_golpe(power, radius, skill_id, true)

func _soltar_golpe(g: Array) -> void:
	if g.is_empty() or is_dying:
		return
	if bool(g[0]):
		skill_area_requested.emit(float(g[1]), float(g[2]), str(g[3]))
	else:
		attack_requested.emit(float(g[1]), float(g[2]), str(g[3]))

func _tempo_antecipacao() -> void:
	if animador != null:
		animador.antecipar(_dir_ou_olhar(), _duracao_tempo(0))

func _tempo_golpe() -> void:
	var g := _golpe_pendente
	_golpe_pendente = []
	if animador != null and not g.is_empty():
		animador.golpear(_dir_ou_olhar(), _duracao_tempo(1))
	if not is_stunned():
		_soltar_golpe(g)

func _tempo_recuperacao() -> void:
	if animador != null:
		animador.recuperar(_duracao_tempo(2))

func _tempo_fim() -> void:
	if not _golpe_pendente.is_empty():
		_tempo_golpe()
	ataque_quadro = -1
	if action_anim == "attack":
		action_anim = ""

# duracao de cada tempo, lida das chaves da animacao (mexer no AnimationPlayer ajusta tudo junto)
func _duracao_tempo(i: int) -> float:
	if tempos_ataque == null or not tempos_ataque.has_animation("ataque"):
		return -1.0
	var anim := tempos_ataque.get_animation("ataque")
	var trilha := anim.find_track(NodePath("."), Animation.TYPE_METHOD)
	if trilha < 0 or anim.track_get_key_count(trilha) < i + 2:
		return -1.0
	return anim.track_get_key_time(trilha, i + 1) - anim.track_get_key_time(trilha, i)
