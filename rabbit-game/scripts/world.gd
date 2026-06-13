extends Node3D
# Корень игрового мира.
# Запекаем навигационную сетку (карту проходимых мест) при старте уровня.
# Куб-препятствие вырезает в этой сетке «дырку», поэтому маршруты, которые
# строит игрок по клику мыши, автоматически идут в обход препятствий.

const TOON := preload("res://shaders/toon.gdshader")

@onready var nav_region: NavigationRegion3D = $NavRegion

func _ready() -> void:
	# Синхронное запекание один раз при старте (false = не в отдельном потоке,
	# чтобы сетка была готова сразу к первому клику).
	nav_region.bake_navigation_mesh(false)
	# Включаем cel/toon-стиль для всей сцены (ступенчатый свет).
	_apply_toon_to_all(self)

# ── Toon (cel) стиль ─────────────────────────────────────────────────
# Назначаем каждому мешу toon-материал, перенося его базовый цвет.
func _apply_toon_to_all(node: Node) -> void:
	if node is MeshInstance3D:
		_toon_mesh(node as MeshInstance3D)
	for c in node.get_children():
		_apply_toon_to_all(c)

func _toon_mesh(mi: MeshInstance3D) -> void:
	# Маркер-кольцо оставляем светящимся (не трогаем).
	if mi.get_parent() and mi.get_parent().name == "Waypoint":
		return
	var mesh := mi.mesh
	if mesh == null:
		return
	for s in range(mesh.get_surface_count()):
		var col := _base_color_of(mi, s)
		var sm := ShaderMaterial.new()
		sm.shader = TOON
		sm.set_shader_parameter("albedo", col)
		mi.set_surface_override_material(s, sm)

func _base_color_of(mi: MeshInstance3D, surf: int) -> Color:
	var m: Material = mi.get_active_material(surf)
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).albedo_color
	return Color(0.8, 0.8, 0.8)
