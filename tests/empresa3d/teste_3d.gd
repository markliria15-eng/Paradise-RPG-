extends Node
## Teste automatico e robo jogador do Paradise 3D (Empresa Paradise, ciclo 7, equipe QA).
##
## Abre uma cena 3D (padrao: a vila), procura o "Heroi" (CharacterBody3D) e a camera alta e
## confere: cena carrega, chao, andar nas 4 direcoes, parar ao soltar, colisao, camera seguindo,
## erros do motor, portais (robo anda ate cada um) e contagem de nos/malhas/triangulos.
## Nao edita a cena nem o jogo 2D; so escreve o proprio relatorio em user://robo3d/relatorio.json.
##
## Uso (rapido, ~1 quadro de fisica por quadro, sem esperar o relogio):
##   godot --headless --fixed-fps 60 --path . res://tests/empresa3d/teste_3d.tscn -- --offline-test
##   ... -- --offline-test --cena=res://jogo3d/eldoria_3d.tscn
## Ou: tests/empresa3d/RODAR_TESTE_3D.sh [--cena=res://...]
## Saida: linhas "OK: ..." / "FALHOU: ..." e no fim "TESTE3D: OK n / FALHOU m"; codigo 0 so se m = 0.
## "--offline-test" so serve para o PatchClient (autoload) nao baixar patch nem escrever em user://.

const CENA_PADRAO := "res://jogo3d/teste_vila.tscn"
const RELATORIO := "user://robo3d/relatorio.json"
const TEMPO_MAXIMO_S := 600.0      ## relogio real: se passar disso, o teste falha e fecha
const TEMPO_PORTAL_S := 40.0       ## tempo de jogo para o robo chegar em cada portal
const INCLINACAO_ESPERADA := 55.0
const Y_QUEDA := -2.0

var oks := 0
var falhas: Array = []
var infos: Array = []
var logger: Object = null
var cena: Node = null
var heroi: CharacterBody3D = null
var camera: Camera3D = null
var caminho_cena := CENA_PADRAO
var spawn := Vector3.ZERO
var y_min := INF
var y_min_pos := Vector3.ZERO
var terminou := false
var t_inicio := 0
var relatorio := {"checagens": [], "portais": [], "defeitos": []}
## alvo da checagem de colisao: se o heroi (capsula um pouco menor) encostar DENTRO dele, atravessou
var _alvo_colisao: Object = null
var _entrou_no_alvo := false
var _forma_teste: CapsuleShape3D
var _vigiar_queda := true


class CapturaDeErros extends Logger:
	var trava := Mutex.new()
	var erros: Array = []
	var avisos := 0

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		trava.lock()
		if error_type == ERROR_TYPE_WARNING:
			avisos += 1
		else:
			erros.append("%s (%s:%d %s)" % [rationale if not rationale.is_empty() else code, file.get_file(), line, function])
		trava.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func pegar() -> Array:
		trava.lock()
		var copia := erros.duplicate()
		trava.unlock()
		return copia


# ================================================================ roteiro

func _ready() -> void:
	t_inicio = Time.get_ticks_msec()
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n================ TESTE 3D DO PARADISE (robo jogador) ================")
	if ClassDB.class_exists("Logger"):
		logger = CapturaDeErros.new()
		OS.add_logger(logger)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cena="):
			caminho_cena = a.substr(7)
	_forma_teste = CapsuleShape3D.new()
	_forma_teste.radius = 0.27
	_forma_teste.height = 1.4
	var relogio := Timer.new()
	relogio.wait_time = TEMPO_MAXIMO_S
	relogio.one_shot = true
	relogio.ignore_time_scale = true
	add_child(relogio)
	relogio.timeout.connect(func() -> void:
		_falha("o teste passou de %d s de relogio (travou?)" % int(TEMPO_MAXIMO_S))
		_terminar())
	relogio.start()
	# Engine.time_scale > 1 foi testado e NAO serve: o passo de fisica vira 4/60 s, o heroi anda 4x
	# mais por "segundo" e passa da borda do mundo. O rapido vem do --fixed-fps 60 do RODAR_TESTE_3D.sh.
	print("cena: %s" % caminho_cena)
	if not await _carregar():
		_terminar()
		return
	get_tree().physics_frame.connect(_vigiar)
	await _checar_chao()
	await _checar_andar()
	await _checar_camera()
	await _checar_colisao()
	await _checar_portais()
	await _checar_borda()
	_medir_cena()
	_checar_erros()
	_terminar()


# ================================================================ resultado

func _ok(texto: String) -> void:
	oks += 1
	relatorio.checagens.append({"ok": true, "texto": texto})
	print("OK: ", texto)


func _falha(texto: String) -> void:
	falhas.append(texto)
	relatorio.checagens.append({"ok": false, "texto": texto})
	print("FALHOU: ", texto)


func _info(texto: String) -> void:
	infos.append(texto)
	print("INFO: ", texto)


func _checar(condicao: bool, texto: String) -> bool:
	if condicao:
		_ok(texto)
	else:
		_falha(texto)
	return condicao


func _terminar() -> void:
	if terminou:
		return
	terminou = true
	_soltar_tudo()
	relatorio["cena"] = caminho_cena
	relatorio["ok"] = oks
	relatorio["falhou"] = falhas.size()
	relatorio["infos"] = infos
	relatorio["segundos_relogio"] = snappedf((Time.get_ticks_msec() - t_inicio) / 1000.0, 0.1)
	relatorio["quadros_fisica"] = Engine.get_physics_frames()
	relatorio["data"] = Time.get_datetime_string_from_system()
	DirAccess.make_dir_recursive_absolute(RELATORIO.get_base_dir())
	var f := FileAccess.open(RELATORIO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(relatorio, "  "))
		f.close()
	print("relatorio: %s" % ProjectSettings.globalize_path(RELATORIO))
	print("tempo: %.1f s de relogio, %d quadros de fisica" % [relatorio.segundos_relogio, relatorio.quadros_fisica])
	print("TESTE3D: OK %d / FALHOU %d" % [oks, falhas.size()])
	get_tree().quit(0 if falhas.is_empty() else 1)


# ================================================================ utilidades

func _quadros(n: int) -> void:
	for i in maxi(n, 1):
		await get_tree().physics_frame


func _esperar(segundos: float) -> void:
	await _quadros(ceili(segundos * Engine.physics_ticks_per_second))


func _soltar_tudo() -> void:
	for acao in ["move_left", "move_right", "move_up", "move_down"]:
		if InputMap.has_action(acao):
			Input.action_release(acao)


## Aperta as setas na proporcao da direcao (x = leste, z = sul), como um analogico.
func _apertar_direcao(d: Vector2) -> void:
	d = d.normalized()
	var fortes := {"move_right": maxf(d.x, 0.0), "move_left": maxf(-d.x, 0.0), "move_down": maxf(d.y, 0.0), "move_up": maxf(-d.y, 0.0)}
	for acao in fortes:
		if fortes[acao] > 0.01:
			Input.action_press(acao, fortes[acao])
		else:
			Input.action_release(acao)


func _teleportar(p: Vector3) -> void:
	_soltar_tudo()
	heroi.velocity = Vector3.ZERO
	heroi.global_position = p
	await _quadros(8)


func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _fmt(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


## Chamado a cada quadro de fisica: queda do mapa e "entrou dentro do alvo de colisao".
func _vigiar() -> void:
	if heroi == null or not is_instance_valid(heroi):
		return
	var p := heroi.global_position
	if _vigiar_queda and p.y < y_min:
		y_min = p.y
		y_min_pos = p
	if _alvo_colisao != null and not _entrou_no_alvo:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = _forma_teste
		q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
		q.exclude = [heroi.get_rid()]
		q.collide_with_areas = false
		for r in heroi.get_world_3d().direct_space_state.intersect_shape(q, 32):
			if r.collider == _alvo_colisao:
				_entrou_no_alvo = true


## Raio horizontal na altura do peito; devolve {} ou o resultado do intersect_ray.
func _raio(de: Vector3, dir: Vector2, alcance: float) -> Dictionary:
	var a := de + Vector3(0, 0.9, 0)
	var b := a + Vector3(dir.x, 0, dir.y).normalized() * alcance
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [heroi.get_rid()]
	q.collide_with_areas = false
	return heroi.get_world_3d().direct_space_state.intersect_ray(q)


func _todos(raiz: Node) -> Array:
	return raiz.find_children("*", "", true, false)


# ================================================================ 1. cena

func _carregar() -> bool:
	if not ResourceLoader.exists(caminho_cena):
		_falha("cena nao existe: %s" % caminho_cena)
		return false
	var pacote := load(caminho_cena) as PackedScene
	if not _checar(pacote != null, "cena carrega como PackedScene (%s)" % caminho_cena):
		return false
	cena = pacote.instantiate()
	if not _checar(cena != null, "cena instancia"):
		return false
	add_child(cena)
	await _quadros(3)
	var h := cena.get_node_or_null("Heroi")
	if h == null:
		h = cena.find_child("Heroi", true, false)
	heroi = h as CharacterBody3D
	if not _checar(heroi != null, "existe no 'Heroi' do tipo CharacterBody3D%s" % ("" if h == null else " (achado: %s)" % h.get_class())):
		return false
	spawn = heroi.global_position
	_info("heroi nasce em %s" % _fmt(spawn))
	camera = get_viewport().get_camera_3d()
	_checar(camera != null and camera.is_current() and cena.is_ancestor_of(camera), "existe Camera3D atual da cena%s" % ("" if camera == null else " ('%s', script %s)" % [camera.name, camera.get_script().resource_path.get_file() if camera.get_script() else "nenhum"]))
	var ambientes := _todos(cena).filter(func(n: Node) -> bool: return n is WorldEnvironment)
	var sois := _todos(cena).filter(func(n: Node) -> bool: return n is DirectionalLight3D)
	_checar(ambientes.size() >= 1, "WorldEnvironment presente (%d)" % ambientes.size())
	_checar(sois.size() >= 1, "DirectionalLight3D presente (%d)" % sois.size())
	for acao in ["move_left", "move_right", "move_up", "move_down"]:
		if not InputMap.has_action(acao):
			_falha("acao de entrada '%s' nao existe no projeto" % acao)
	return true


# ================================================================ 2. chao

func _checar_chao() -> void:
	await _esperar(0.5)
	_checar(heroi.is_on_floor(), "heroi esta no chao depois de 0,5 s (y %.2f)" % heroi.global_position.y)


# ================================================================ 3. andar e parar

func _checar_andar() -> void:
	var direcoes := [["move_right", Vector2(1, 0), "leste (+X)"], ["move_left", Vector2(-1, 0), "oeste (-X)"],
		["move_up", Vector2(0, -1), "norte (-Z, para cima na tela)"], ["move_down", Vector2(0, 1), "sul (+Z)"]]
	for d in direcoes:
		await _teleportar(spawn)
		var dir: Vector2 = d[1]
		var obst := _raio(heroi.global_position, dir, 5.0)
		if not obst.is_empty():
			_info("andar para %s pulado: %s a %.1f m do nascimento" % [d[2], obst.collider.name, _xz(obst.position).distance_to(_xz(spawn))])
			continue
		var ini := heroi.global_position
		Input.action_press(d[0])
		await _esperar(1.0)
		Input.action_release(d[0])
		var mov := _xz(heroi.global_position - ini)
		var frente := mov.dot(dir)
		var lado := absf(mov.dot(Vector2(-dir.y, dir.x)))
		_checar(frente > 2.0 and lado < 0.5, "%s por 1 s: andou %.2f m na direcao certa (desvio %.2f m)" % [d[0], frente, lado])
		await _esperar(0.6)
		var p1 := heroi.global_position
		await _esperar(0.5)
		var vel := Vector2(heroi.velocity.x, heroi.velocity.z).length()
		var deriva := _xz(heroi.global_position - p1).length()
		_checar(vel < 0.05 and deriva < 0.05, "ao soltar %s, para (velocidade %.3f m/s, deslizou %.3f m em 0,5 s)" % [d[0], vel, deriva])


# ================================================================ 5. camera

func _checar_camera() -> void:
	if camera == null:
		_falha("camera: sem Camera3D atual, nao da para conferir")
		return
	# anda 1,5 s para um lado livre e espera a suavizacao
	await _teleportar(spawn)
	await _esperar(1.5)
	var dir := Vector2(1, 0)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if _raio(heroi.global_position, d, 8.0).is_empty():
			dir = d
			break
	var cam_antes := camera.global_position
	_apertar_direcao(dir)
	await _esperar(1.5)
	_soltar_tudo()
	await _esperar(2.0)
	var alvo := heroi.global_position + Vector3(0, 0.9, 0)
	var atras := camera.is_position_behind(alvo)
	var tela := get_viewport().get_visible_rect()
	var ponto := camera.unproject_position(alvo)
	var dentro := tela.has_point(ponto)
	var centro := (ponto - tela.get_center()) / (tela.size * 0.5)   # -1..1
	_checar(not atras and dentro, "camera segue: heroi projeta na tela em (%.0f, %.0f) de %.0fx%.0f (%.0f%%/%.0f%% do centro)" % [ponto.x, ponto.y, tela.size.x, tela.size.y, centro.x * 100, centro.y * 100])
	_checar(absf(centro.x) < 0.35 and absf(centro.y) < 0.35, "camera centraliza o heroi depois de parar (desvio %.0f%% x %.0f%%)" % [centro.x * 100, centro.y * 100])
	var moveu := _xz(camera.global_position - cam_antes).dot(dir)
	_checar(moveu > 2.0, "camera andou junto com o heroi (%.2f m na direcao do passo)" % moveu)
	var incl := -camera.global_rotation_degrees.x
	_checar(absf(incl - INCLINACAO_ESPERADA) <= 3.0, "inclinacao da camera %.1f graus (alvo %.0f)" % [incl, INCLINACAO_ESPERADA])
	_checar(absf(camera.global_rotation_degrees.y) < 0.5 and absf(camera.global_rotation_degrees.z) < 0.5, "camera nao gira (y %.2f, z %.2f graus)" % [camera.global_rotation_degrees.y, camera.global_rotation_degrees.z])
	relatorio["camera"] = {"inclinacao": incl, "fov": camera.fov, "distancia": camera.global_position.distance_to(alvo)}


# ================================================================ 4. colisao

## Empurra o heroi de `de` na direcao `dir` por `segundos`. Devolve o deslocamento e se entrou no corpo.
func _empurrar(de: Vector3, dir: Vector2, segundos: float, corpo: Object) -> Dictionary:
	await _teleportar(de)
	_alvo_colisao = corpo
	_entrou_no_alvo = false
	_apertar_direcao(dir)
	await _esperar(segundos)
	_soltar_tudo()
	await _quadros(2)
	_alvo_colisao = null
	return {"pos": heroi.global_position, "andou": _xz(heroi.global_position - de).dot(dir.normalized()), "entrou": _entrou_no_alvo}


func _checar_colisao() -> void:
	if cena.has_method("rio_centro") and cena.get_node_or_null("Vila/CasaOeste") != null:
		await _colisao_vila()
	await _colisao_generica()


func _colisao_vila() -> void:
	var consts: Dictionary = cena.get_script().get_script_constant_map()
	var meia: float = consts.get("RIO_MEIA_LARGURA", 2.2)
	var ponte_x: float = consts.get("PONTE_X", 2.0)
	# casas: oeste (empurrando para -X) e sul-oeste (empurrando para +Z)
	for caso in [["Vila/CasaOeste", Vector3(-6, 0, 2), Vector2(-1, 0)], ["Vila/CasaSulOeste", Vector3(-5, 0, 9), Vector2(0, 1)], ["Poco", Vector3(0, 0, 4.5), Vector2(0, -1)]]:
		var corpo := cena.get_node_or_null(caso[0])
		if corpo == null:
			_info("vila: %s nao existe, pulado" % caso[0])
			continue
		var r: Dictionary = await _empurrar(caso[1], caso[2], 2.5, corpo)
		_checar(not r.entrou and r.andou < 6.0, "vila: empurrando contra %s por 2,5 s nao atravessa (parou em %s)" % [caso[0], _fmt(r.pos)])
	# rio: margem bloqueada longe da ponte, ponte atravessavel, e as beiradas da ponte
	var borda := cena.get_node_or_null("BordaRio")
	for caso in [[-6.0, "margem longe da ponte", false], [ponte_x, "ponte", true], [ponte_x - 2.3, "ao lado da ponte (oeste)", false], [ponte_x + 2.2, "ao lado da ponte (leste)", false]]:
		var x: float = caso[0]
		var de := Vector3(x, 0, -5.6)
		var r: Dictionary = await _empurrar(de, Vector2(0, -1), 3.5, borda)
		var centro: float = cena.rio_centro(x)
		var no_rio: bool = r.pos.z < centro + meia - 0.2   # passou da margem sul para dentro da agua
		var atravessou: bool = r.pos.z < centro - meia - 0.3
		if caso[2]:
			_checar(atravessou, "vila: heroi atravessa o rio pela %s em x=%.1f (chegou em z=%.1f; rio de z=%.1f a %.1f)" % [caso[1], x, r.pos.z, centro + meia, centro - meia])
		else:
			var ok := _checar(not no_rio, "vila: heroi nao entra no rio %s em x=%.1f (parou em z=%.1f; agua comeca em z=%.1f)" % [caso[1], x, r.pos.z, centro + meia])
			if not ok:
				relatorio.defeitos.append({"defeito": "heroi entra/atravessa o rio sem ponte", "x": x, "partida": [de.x, de.z], "chegou": [r.pos.x, r.pos.z], "como": "teleportar para (%.1f, 0, -5.6) e segurar move_up 3,5 s" % x})
	# varredura: de metro em metro ao longo das duas margens, empurra o heroi para a agua
	var vazou: Array = []
	var testados := 0
	var x := -34.0
	while x <= 34.0:
		if absf(x - ponte_x) > 1.2:
			for lado in [1.0, -1.0]:
				var c: float = cena.rio_centro(x)
				var de := Vector3(x, 0, c + lado * (meia + 1.2))
				if not _raio(de + Vector3(0, 0, 0), Vector2(0, -lado), 0.1).is_empty():
					continue
				var r: Dictionary = await _empurrar(de, Vector2(0, -lado), 1.0, null)
				testados += 1
				if lado * (r.pos.z - c) < meia - 0.2:
					vazou.append("x=%.0f margem %s (chegou em z=%.1f)" % [x, "sul" if lado > 0 else "norte", r.pos.z])
		x += 1.0
	_checar(vazou.is_empty(), "vila: varredura de %d pontos das margens do rio, heroi nao entra na agua fora da ponte%s" % [testados, "" if vazou.is_empty() else "; entrou em %d: %s" % [vazou.size(), ", ".join(vazou)]])
	if not vazou.is_empty():
		relatorio.defeitos.append({"defeito": "margem do rio sem parede", "pontos": vazou})


## Cena qualquer: raio em 8 direcoes a partir do nascimento; anda ate o StaticBody3D mais perto.
func _colisao_generica() -> void:
	var melhor := {}
	var melhor_dir := Vector2.ZERO
	for i in 8:
		var d := Vector2.RIGHT.rotated(TAU * i / 8.0)
		var r := _raio(spawn, d, 14.0)
		if r.is_empty() or not (r.collider is StaticBody3D):
			continue
		var dist := _xz(r.position).distance_to(_xz(spawn))
		if dist < 0.8:
			continue
		if melhor.is_empty() or dist < melhor.dist:
			melhor = {"dist": dist, "corpo": r.collider, "ponto": r.position}
			melhor_dir = d
	if melhor.is_empty():
		_info("colisao generica: nenhum StaticBody3D a menos de 14 m do nascimento nas 8 direcoes")
		return
	var seg: float = melhor.dist / 4.0 + 1.5
	var r: Dictionary = await _empurrar(spawn, melhor_dir, seg, melhor.corpo)
	var passou: float = r.andou - melhor.dist
	_checar(not r.entrou and passou < 0.0, "colisao: andando %.1f s contra '%s' (a %.1f m, direcao %.0f graus) nao atravessa (parou %.2f m antes da superficie)" % [seg, melhor.corpo.name, melhor.dist, rad_to_deg(melhor_dir.angle()), -passou])


# ================================================================ 7. portais

func _checar_portais() -> void:
	var portais: Array = []
	for n in _todos(cena):
		if n is Area3D and (String(n.name).to_lower().contains("portal") or n.has_meta("portal") or n.is_in_group("portal") or n.is_in_group("portais")):
			portais.append(n)
	if portais.is_empty():
		_info("sem portais nesta cena")
		return
	_info("%d portal(is) encontrado(s)" % portais.size())
	for p in portais:
		var area := p as Area3D
		await _teleportar(spawn)
		var alvo := area.global_position
		var t := 0.0
		var chegou := false
		var desvio_ate := 0.0
		var lado := 1.0
		var ultimo := heroi.global_position
		var t_ultimo := 0.0
		var desvios := 0
		var passo := 1.0 / Engine.physics_ticks_per_second
		while t < TEMPO_PORTAL_S:
			var falta := _xz(alvo - heroi.global_position)
			if falta.length() < 1.0 or area.overlaps_body(heroi):
				chegou = true
				break
			var dir := falta.normalized()
			if t < desvio_ate:
				dir = dir.rotated(lado * PI * 0.5)
			_apertar_direcao(dir)
			await get_tree().physics_frame
			t += passo
			if t - t_ultimo >= 0.5:
				if _xz(heroi.global_position - ultimo).length() < 0.4 and t >= desvio_ate:
					desvios += 1
					desvio_ate = t + 0.8 + 0.2 * desvios
					if desvios % 3 == 0:
						lado = -lado
				ultimo = heroi.global_position
				t_ultimo = t
		_soltar_tudo()
		var dist := _xz(alvo - heroi.global_position).length()
		var reg := {"portal": str(cena.get_path_to(area)), "posicao": [alvo.x, alvo.y, alvo.z], "chegou": chegou, "segundos": snappedf(t, 0.1), "desvios": desvios, "distancia_final": snappedf(dist, 0.1)}
		relatorio.portais.append(reg)
		if chegou:
			_info("robo chegou ao portal '%s' %s em %.1f s (%d desvios)" % [reg.portal, _fmt(alvo), t, desvios])
		else:
			_info("AVISO robo NAO chegou ao portal '%s' %s em %.0f s (ficou a %.1f m, %d desvios; robo simples, conferir a mao)" % [reg.portal, _fmt(alvo), TEMPO_PORTAL_S, dist, desvios])


# ================================================================ 2b. borda do mundo

## Do nascimento, empurra 25 s em linha reta para cada lado: se o heroi cair (y < -2), o mapa nao tem borda.
func _checar_borda() -> void:
	_vigiar_queda = false
	for d in [["norte", Vector2(0, -1)], ["sul", Vector2(0, 1)], ["leste", Vector2(1, 0)], ["oeste", Vector2(-1, 0)]]:
		await _teleportar(spawn)
		_apertar_direcao(d[1])
		var caiu := false
		var onde := Vector3.ZERO
		for i in ceili(25.0 * Engine.physics_ticks_per_second):
			await get_tree().physics_frame
			if heroi.global_position.y < Y_QUEDA:
				caiu = true
				onde = heroi.global_position
				break
		_soltar_tudo()
		if caiu:
			_falha("borda do mundo: andando para o %s a partir do nascimento o heroi CAI do mapa (y < %.0f em x=%.1f z=%.1f)" % [d[0], Y_QUEDA, onde.x, onde.z])
			relatorio.defeitos.append({"defeito": "sem borda no fim do mapa", "direcao": d[0], "caiu_em": [onde.x, onde.z], "como": "do nascimento %s segurar a direcao %s ate ~25 s" % [_fmt(spawn), d[0]]})
		else:
			_ok("borda do mundo: 25 s andando para o %s sem cair (parou/ficou em %s)" % [d[0], _fmt(heroi.global_position)])
	await _teleportar(spawn)
	_vigiar_queda = true


# ================================================================ 2 (fim) + 6 + 8

func _checar_erros() -> void:
	_checar(y_min > Y_QUEDA, "heroi nunca caiu do mapa fora da checagem de borda (menor y %.2f em %s)" % [y_min, _fmt(y_min_pos)])
	if logger == null:
		_info("este Godot nao deixa capturar erros; o RODAR_TESTE_3D.sh confere o log")
		return
	var erros: Array = logger.pegar()
	var vistos := {}
	for e in erros:
		vistos[e] = int(vistos.get(e, 0)) + 1
	for e in vistos:
		_falha("erro do motor: %s%s" % [e, "" if vistos[e] == 1 else " (x%d)" % vistos[e]])
	if erros.is_empty():
		_ok("nenhum erro do motor/script durante o teste")
	_info("avisos do motor: %d" % logger.avisos)
	relatorio["erros_motor"] = erros.size()
	relatorio["avisos_motor"] = logger.avisos


func _triangulos(m: Mesh) -> int:
	if m == null:
		return 0
	return m.get_faces().size() / 3


func _medir_cena() -> void:
	var nos := _todos(cena)
	var n_mesh := 0
	var n_mm := 0
	var instancias := 0
	var tri := 0
	var cache := {}
	for n in nos:
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			n_mesh += 1
			var m: Mesh = n.mesh
			if not cache.has(m):
				cache[m] = _triangulos(m)
			tri += cache[m]
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			n_mm += 1
			var mm: MultiMesh = n.multimesh
			var q := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
			instancias += q
			if mm.mesh:
				if not cache.has(mm.mesh):
					cache[mm.mesh] = _triangulos(mm.mesh)
				tri += cache[mm.mesh] * q
	_info("cena: %d nos, %d MeshInstance3D, %d MultiMeshInstance3D (%d instancias), ~%d triangulos no total (desempenho em headless nao vale)" % [nos.size() + 1, n_mesh, n_mm, instancias, tri])
	relatorio["medidas"] = {"nos": nos.size() + 1, "mesh_instance": n_mesh, "multimesh": n_mm, "instancias_multimesh": instancias, "triangulos_estimados": tri}
