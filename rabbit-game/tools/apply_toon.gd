extends SceneTree
# Применяет cel-стиль (ступенчатый свет) ко всей сцене и рендерит результат.
# Каждому MeshInstance3D назначает toon-материал с базовым цветом исходника.
# Запуск: SHOT_PATH=/tmp/x.png godot --path PROJ -s res://tools/apply_toon.gd

const TOON := preload("res://shaders/toon.gdshader")

func _all_meshes(node: Node, acc: Array) -> void:
	if node is MeshInstance3D:
		acc.append(node)
	for c in node.get_children():
		_all_meshes(c, acc)

func _base_color_of(mi: MeshInstance3D, surf: int) -> Color:
	var m: Material = mi.get_active_material(surf)
	if m is StandardMaterial3D:
		return (m as StandardMaterial3D).albedo_color
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).albedo_color
	return Color(0.8, 0.8, 0.8)

func _apply_toon(mi: MeshInstance3D, outline_width: float) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	var n := mesh.get_surface_count()
	for s in range(n):
		var col := _base_color_of(mi, s)
		var sm := ShaderMaterial.new()
		sm.shader = TOON
		sm.set_shader_parameter("albedo", col)
		mi.set_surface_override_material(s, sm)

func _initialize() -> void:
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	var player := world.get_node("Player")
	for i in range(20):
		await physics_frame

	var meshes: Array = []
	_all_meshes(world, meshes)
	var applied := 0
	var outlined := 0
	for mi_v in meshes:
		var mi: MeshInstance3D = mi_v
		# не трогаем маркер-кольцо (оно светящееся) и сам контур
		if mi.name.ends_with("_Outline") or mi.get_parent().name == "Waypoint":
			continue
		var is_ground := false
		var pp: Node = mi.get_parent()
		if pp and pp.name == "Ground":
			is_ground = true
		# Контур убран (ломал силуэт на скелетной модели). Только cel-свет.
		_apply_toon(mi, 0.0)
		applied += 1

	print("DBG toon_applied=", applied, " outlined=", outlined)

	# рендер с игровой камеры (вид Diablo)
	for i in range(8):
		await process_frame
	var path := OS.get_environment("SHOT_PATH")
	if path == "":
		path = "/tmp/toon.png"
	root.get_viewport().get_texture().get_image().save_png(path)
	print("SHOT_OK ", path)
	quit()
