extends Node
## Autoload DayNightCycle (Fase Atmosfera, etapa 1): horario do jogo e cor do mundo.
## A cor vem de um Gradient (assets/atmosfera/ciclo_cores.tres, editavel no Inspector):
## posicao 0..1 = hora 0..24. Pinta so o mundo (camada 0); a interface fica em CanvasLayer.
##
## Modos:
##  - REAL: segue o relogio do aparelho do jogador (padrao).
##  - JOGO: relogio proprio, com velocidade ajustavel (minutos reais por dia de jogo).
## Mapas com horario travado (ex.: caverna sempre escura) ignoram o relogio.

signal hora_mudou(hora: float)
signal periodo_mudou(periodo: String)  # "madrugada", "manha", "tarde", "noite"

enum Modo { REAL, JOGO }

const GRADIENTE := "res://assets/atmosfera/ciclo_cores.tres"

@export var modo: Modo = Modo.REAL
## Modo JOGO: quantos minutos reais dura um dia inteiro do jogo.
@export_range(1.0, 1440.0, 1.0) var minutos_por_dia := 24.0
@export_range(0.0, 24.0, 0.25) var hora_inicial := 8.0
@export var pausado := false
## mapa -> hora fixa (0..24). Caverna e minas: sempre noite escura.
@export var horario_travado := {"bat_cave": 0.0, "crystal_mines": 0.0}
## Quanto a cor do ciclo pesa (0 = desliga o efeito, 1 = total).
@export_range(0.0, 1.0, 0.05) var intensidade := 1.0
## Filtro de cor do mundo (assets/shaders/filtro_cor.gdshader): menos saturado, interface intacta.
@export var filtro_ativo := false  # 2026-12-29: o dono rejeitou o filtro (so esmaecia); volta a cor original
@export_range(0.0, 1.5, 0.02) var filtro_saturacao := 0.62   # "natural com contraste" (2026-12-29)
@export_range(0.5, 1.6, 0.02) var filtro_contraste := 1.22
@export_range(0.0, 1.0, 0.02) var filtro_vinheta := 0.36

var hora := 8.0
var cores: Gradient
var mapa_atual := ""
var _modulador: CanvasModulate
var _filtro: CanvasLayer
## Revelacao de filme (assets/shaders/revelacao_filme.gdshader): curva de filme, contraste leve,
## sombra fria, cantos escuros e grao, SEM tirar cor. Aprovada pelo dono em 2026-12-31.
## Desliga nas configuracoes ("Revelacao de filme") e na qualidade Baixa; brilho so na Alta.
var revelacao_ativa := true
var _revelacao: CanvasLayer
var _mat_revelacao: ShaderMaterial
var _periodo := ""
var _desvio_real := 0.0  # atalhos de teste no modo REAL somam horas aqui

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cores = load(GRADIENTE) as Gradient
	if cores == null:
		cores = Gradient.new()
	hora = hora_inicial
	if modo == Modo.REAL:
		hora = _hora_do_aparelho()

## Cria o CanvasModulate dentro do no do jogo (some junto quando o jogo fecha).
func anexar(no_jogo: Node) -> void:
	if _modulador != null and is_instance_valid(_modulador):
		_modulador.queue_free()
	_modulador = CanvasModulate.new()
	_modulador.name = "CicloDiaNoite"
	no_jogo.add_child(_modulador)
	_criar_filtro(no_jogo)
	_criar_revelacao(no_jogo)
	_aplicar()

# Camada 1 na primeira posicao do no do jogo: desenha depois do mundo (camada 0) e antes da
# interface (camada 1 em posicao mais alta e camadas maiores).
func _criar_filtro(no_jogo: Node) -> void:
	if _filtro != null and is_instance_valid(_filtro):
		_filtro.queue_free()
	_filtro = null
	if not filtro_ativo:
		return
	var sh := load("res://assets/shaders/filtro_cor.gdshader") as Shader
	if sh == null:
		return
	_filtro = CanvasLayer.new()
	_filtro.name = "FiltroCor"
	_filtro.layer = 1
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("saturacao", filtro_saturacao)
	m.set_shader_parameter("contraste", filtro_contraste)
	m.set_shader_parameter("vinheta", filtro_vinheta)
	r.material = m
	_filtro.add_child(r)
	no_jogo.add_child(_filtro)
	no_jogo.move_child(_filtro, 0)

func _criar_revelacao(no_jogo: Node) -> void:
	if _revelacao != null and is_instance_valid(_revelacao):
		_revelacao.queue_free()
	_revelacao = null
	var cfg := ConfigFile.new()
	if cfg.load(Atmosfera.CFG) == OK:
		revelacao_ativa = bool(cfg.get_value("graficos", "revelacao", true))
	var sh := load("res://assets/shaders/revelacao_filme.gdshader") as Shader
	if sh == null:
		return
	_revelacao = CanvasLayer.new()
	_revelacao.name = "RevelacaoFilme"
	_revelacao.layer = 1
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat_revelacao = ShaderMaterial.new()
	_mat_revelacao.shader = sh
	r.material = _mat_revelacao
	_revelacao.add_child(r)
	no_jogo.add_child(_revelacao)
	no_jogo.move_child(_revelacao, 0)
	if not Atmosfera.qualidade_mudou.is_connected(_ajustar_revelacao):
		Atmosfera.qualidade_mudou.connect(_ajustar_revelacao)
	_ajustar_revelacao(Atmosfera.qualidade)

func _ajustar_revelacao(_nivel: int = 0) -> void:
	if _revelacao == null or not is_instance_valid(_revelacao):
		return
	var q: int = Atmosfera.qualidade
	_revelacao.visible = revelacao_ativa and q != Atmosfera.Qualidade.BAIXA
	_mat_revelacao.set_shader_parameter("bloom", 0.22 if q == Atmosfera.Qualidade.ALTA else 0.0)

func ligar_revelacao(ligado: bool) -> void:
	revelacao_ativa = ligado
	var cfg := ConfigFile.new()
	cfg.load(Atmosfera.CFG)
	cfg.set_value("graficos", "revelacao", ligado)
	cfg.save(Atmosfera.CFG)
	_ajustar_revelacao()

func ligar_filtro(ligado: bool) -> void:
	filtro_ativo = ligado
	if _filtro != null and is_instance_valid(_filtro):
		_filtro.visible = ligado
	elif ligado and _modulador != null and is_instance_valid(_modulador):
		_criar_filtro(_modulador.get_parent())

func entrar_mapa(map_id: String) -> void:
	mapa_atual = map_id
	_aplicar()

func hora_efetiva() -> float:
	if horario_travado.has(mapa_atual):
		return float(horario_travado[mapa_atual])
	return hora

func definir_hora(h: float) -> void:
	if modo == Modo.REAL:
		_desvio_real = fposmod(h - _hora_do_aparelho(), 24.0)
	hora = fposmod(h, 24.0)
	_aplicar()

func adiantar(horas: float) -> void:
	definir_hora(hora + horas)

func cor_atual() -> Color:
	var c := Color.WHITE.lerp(cores.sample(hora_efetiva() / 24.0), intensidade)
	var clima := get_node_or_null("/root/Clima")
	if clima != null:
		c *= clima.tinta()
	return c

## Reaplica a cor (o Clima chama quando escurece com chuva ou num relampago).
func atualizar_cor() -> void:
	if _modulador != null and is_instance_valid(_modulador):
		_modulador.color = cor_atual()

## 0 = dia claro, 1 = noite fechada. Usado pelas luzes (etapa 2) e efeitos.
func escuridao() -> float:
	var c := cor_atual()
	var brilho := (c.r * 0.3 + c.g * 0.55 + c.b * 0.15)
	return clampf(inverse_lerp(0.95, 0.5, brilho), 0.0, 1.0)

func periodo() -> String:
	var h := hora_efetiva()
	if h < 5.0 or h >= 19.5:
		return "noite" if h >= 19.5 or h < 4.0 else "madrugada"
	if h < 12.0:
		return "manha"
	return "tarde"

func hora_texto() -> String:
	var h := hora_efetiva()
	return "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)]

func _process(delta: float) -> void:
	if pausado:
		return
	var antes := hora
	if modo == Modo.REAL:
		hora = fposmod(_hora_do_aparelho() + _desvio_real, 24.0)
	else:
		hora = fposmod(hora + delta * 24.0 / (minutos_por_dia * 60.0), 24.0)
	if absf(hora - antes) > 0.0001:
		_aplicar()

func _aplicar() -> void:
	if _modulador != null and is_instance_valid(_modulador):
		_modulador.color = cor_atual()
	hora_mudou.emit(hora_efetiva())
	var p := periodo()
	if p != _periodo:
		_periodo = p
		periodo_mudou.emit(p)

func _hora_do_aparelho() -> float:
	var t := Time.get_time_dict_from_system()
	return float(t.hour) + float(t.minute) / 60.0 + float(t.second) / 3600.0
