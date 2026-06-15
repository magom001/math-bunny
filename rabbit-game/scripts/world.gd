extends Node3D
# Корень игрового мира.
# Запекаем навигационную сетку (карту проходимых мест) при старте уровня.
# Куб-препятствие вырезает в этой сетке «дырку», поэтому маршруты, которые
# строит игрок по клику мыши, автоматически идут в обход препятствий.

const TOON := preload("res://shaders/toon.gdshader")

@onready var nav_region: NavigationRegion3D = $NavRegion

func _ready() -> void:
	var terrain := nav_region.get_node_or_null("Terrain")
	# Сажаем препятствия на поверхность холмистого террейна (раньше земля была
	# плоской y=0, теперь под кубом рельеф — иначе он парит/тонет).
	_snap_obstacles_to_terrain()
	# Пруд и трава строятся по готовому террейну (берут у него height_at/пруд).
	if terrain:
		var pond := get_node_or_null("Pond")
		if pond and pond.has_method("setup"):
			pond.setup(terrain)
		var grass := get_node_or_null("Grass")
		if grass and grass.has_method("generate"):
			grass.generate(terrain)
		# Каменоломня (бывший куб): подсветка-пульс при подходе кролика и вход
		# в мини-игру. Передаём ей ссылку на кролика. ДО toon-прохода — она
		# сама встаёт в группу no_toon и ставит свой прозрачный материал.
		var quarry := get_node_or_null("Quarry")
		if quarry and quarry.has_method("setup"):
			quarry.setup(get_node_or_null("Player"))
		# Невидимая ограда вокруг воды (ДО запекания навигации).
		_add_water_barrier(terrain)
	# Синхронное запекание один раз при старте (false = не в отдельном потоке,
	# чтобы сетка была готова сразу к первому клику). Делаем ПОСЛЕ посадки куба,
	# чтобы «дырка» в навигации совпала с его реальным положением.
	nav_region.bake_navigation_mesh(false)
	# Включаем cel/toon-стиль для всей сцены (ступенчатый свет).
	_apply_toon_to_all(self)

# Ставит куб-препятствие основанием на поверхность террейна.
func _snap_obstacles_to_terrain() -> void:
	var terrain := nav_region.get_node_or_null("Terrain")
	if terrain == null or not terrain.has_method("height_at"):
		return
	var obstacle := get_node_or_null("Quarry")
	if obstacle == null or not (obstacle is Node3D):
		return
	var o := obstacle as Node3D
	# Куб 2×2×2 → центр на высоте поверхности + половина высоты (1 м).
	var surf: float = terrain.height_at(o.position.x, o.position.z)
	o.position.y = surf + 1.0

# Невидимая «ограда» вокруг пруда. Один сплошной цилиндр-коллайдер ПОД NavRegion
# делает обе вещи сразу: (1) физически останавливает кролика при WASD-движении и
# (2) при запекании вырезает в навсетке дыру по контуру пруда, поэтому
# click-to-move строит маршрут В ОБХОД воды. У цилиндра есть плоский верх (выше
# берега) — он образует отдельный недостижимый островок навмеша; на построение
# маршрута по земле он не влияет (кролик до него не доберётся). Меша нет — невидим.
func _add_water_barrier(terrain: Node) -> void:
	var barrier := StaticBody3D.new()
	barrier.name = "WaterBarrier"
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = terrain.pond_radius
	cyl.height = 10.0               # ±5 м: перекрывает дно впадины и берег с запасом
	col.shape = cyl
	barrier.add_child(col)
	nav_region.add_child(barrier)
	barrier.position = Vector3(terrain.pond_center.x, terrain.water_level, terrain.pond_center.y)

# ── Toon (cel) стиль ─────────────────────────────────────────────────
# Назначаем каждому мешу toon-материал, перенося его базовый цвет.
func _apply_toon_to_all(node: Node) -> void:
	# Пруд/трава имеют свои шейдеры — пропускаем (и их, и потомков).
	if node.is_in_group("no_toon"):
		return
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
