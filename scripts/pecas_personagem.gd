extends Resource
class_name PecasPersonagem
## Arte de um personagem para o esqueleto 2D (Fase 6). Cada peca tem a textura e o
## pivo: o pixel DA PECA que encaixa no osso (ombro no braco, joelho na canela...).
## Para um personagem novo: duplique este recurso e troque so as texturas e os pivos.

const PARTES := ["cabeca", "tronco", "braco_tras", "antebraco_tras", "arma", "braco_frente", "escudo",
		"coxa_tras", "canela_tras", "coxa_frente", "canela_frente"]

@export var nome := ""
@export_group("Cabeca e tronco")
@export var cabeca: Texture2D
@export var cabeca_pivo := Vector2.ZERO
@export var tronco: Texture2D
@export var tronco_pivo := Vector2.ZERO
@export_group("Braco de tras (arma)")
@export var braco_tras: Texture2D
@export var braco_tras_pivo := Vector2.ZERO
@export var antebraco_tras: Texture2D
@export var antebraco_tras_pivo := Vector2.ZERO
@export var arma: Texture2D
@export var arma_pivo := Vector2.ZERO
@export_group("Braco da frente (escudo)")
@export var braco_frente: Texture2D
@export var braco_frente_pivo := Vector2.ZERO
@export var escudo: Texture2D
@export var escudo_pivo := Vector2.ZERO
@export_group("Pernas")
@export var coxa_tras: Texture2D
@export var coxa_tras_pivo := Vector2.ZERO
@export var canela_tras: Texture2D
@export var canela_tras_pivo := Vector2.ZERO
@export var coxa_frente: Texture2D
@export var coxa_frente_pivo := Vector2.ZERO
@export var canela_frente: Texture2D
@export var canela_frente_pivo := Vector2.ZERO

func textura(parte: String) -> Texture2D:
	return get(parte) as Texture2D

func pivo(parte: String) -> Vector2:
	return get(parte + "_pivo")
