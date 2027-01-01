extends Node
## Foto de cima da Eldoria 3D inteira (camera ortografica) para comparar com o minimapa do 2D.
## Uso: godot --path . res://tests/empresa3d/vista_cima_eldoria.tscn [-- --saida=/caminho.png]
## Desliga a neblina e o limite de distancia da grama so nesta foto; nao altera a cena.

@export var cena := "res://jogo3d/eldoria_3d.tscn"
@export var saida := "/home/claude/empresa/eldoria3d_cima.png"

var _quadros := 0
var _mundo: Node3D
var _vp: SubViewport


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--saida="):
			saida = a.substr(8)
	# 1500x1200 = mesma proporcao 5:4 do mapa (200 x 160 m) e do minimapa 2D (1800 x 1440)
	_vp = SubViewport.new()
	_vp.size = Vector2i(1500, 1200)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_mundo = (load(cena) as PackedScene).instantiate()
	_vp.add_child(_mundo)
	var tam := Mapa2DDados.tamanho_m("city_eldoria")
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = tam.y
	cam.near = 1.0
	cam.far = 200.0
	cam.position = Vector3(tam.x * 0.5, 120.0, tam.y * 0.5)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	_mundo.add_child(cam)
	cam.current = true
	var amb := _mundo.get_node_or_null("Ambiente") as WorldEnvironment
	if amb and amb.environment:
		amb.environment = amb.environment.duplicate()
		amb.environment.fog_enabled = false
	var sol := _mundo.get_node_or_null("Sol") as DirectionalLight3D
	if sol:
		sol.directional_shadow_max_distance = 300.0
	var pilha: Array = [_mundo]
	while not pilha.is_empty():
		var n: Node = pilha.pop_back()
		pilha.append_array(n.get_children())
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false  # sem o HUD na foto
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).visibility_range_end = 0.0


func _process(_delta: float) -> void:
	_quadros += 1
	if _quadros == 8:
		var img := _vp.get_texture().get_image()
		img.save_png(saida)
		print("VISTA_CIMA: salva %s (%dx%d)" % [saida, img.get_width(), img.get_height()])
		get_tree().quit(0)
