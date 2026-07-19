extends Node3D
# Корень игрового мира.
# Запекаем навигационную сетку (карту проходимых мест) при старте уровня.
# Куб-препятствие вырезает в этой сетке «дырку», поэтому маршруты, которые
# строит игрок по клику мыши, автоматически идут в обход препятствий.

const TOON := preload("res://shaders/toon.gdshader")

@onready var nav_region: NavigationRegion3D = $NavRegion

func _ready() -> void:
	_configure_world_look()
	var terrain := nav_region.get_node_or_null("Terrain")
	# Сажаем препятствия на поверхность холмистого террейна (раньше земля была
	# плоской y=0, теперь под кубом рельеф — иначе он парит/тонет).
	_snap_obstacles_to_terrain()
	# Пруд и трава строятся по готовому террейну (берут у него height_at/пруд).
	if terrain:
		var forest := nav_region.get_node_or_null("Forest")
		if forest and forest.has_method("generate"):
			forest.generate(terrain)
		var pond := get_node_or_null("Pond")
		if pond and pond.has_method("setup"):
			pond.setup(terrain)
		var grass := get_node_or_null("Grass")
		if grass and grass.has_method("generate"):
			var house := get_node_or_null("House") as Node3D
			var exclusions := []
			if house:
				exclusions.append({"center": Vector2(house.position.x, house.position.z), "radius": 4.2})
			grass.generate(terrain, exclusions)
		# Каменоломня и лес используют один контракт точки добычи.
		var player := get_node_or_null("Player")
		for node_name in ["Quarry", "Grove"]:
			var resource_node := get_node_or_null(node_name)
			if resource_node and resource_node.has_method("setup"):
				resource_node.setup(player)
		var rabbit_house := get_node_or_null("House")
		if rabbit_house and rabbit_house.has_method("setup"):
			rabbit_house.setup(player)
		# Невидимая ограда вокруг воды (ДО запекания навигации).
		_add_water_barrier(terrain)
	# Синхронное запекание один раз при старте (false = не в отдельном потоке,
	# чтобы сетка была готова сразу к первому клику). Делаем ПОСЛЕ посадки куба,
	# чтобы «дырка» в навигации совпала с его реальным положением.
	nav_region.bake_navigation_mesh(false)
	# Включаем cel/toon-стиль для всей сцены (ступенчатый свет).
	_apply_toon_to_all(self)

func _configure_world_look() -> void:
	var environment_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if environment_node and environment_node.environment:
		var environment := environment_node.environment
		environment.ambient_light_color = Palette.SKY_PALE
		environment.ambient_light_energy = 0.26
		environment.adjustment_enabled = true
		environment.adjustment_brightness = 1.0
		environment.adjustment_contrast = 1.04
		environment.adjustment_saturation = 1.08
		if environment.sky and environment.sky.sky_material is ProceduralSkyMaterial:
			var sky_material := environment.sky.sky_material as ProceduralSkyMaterial
			sky_material.sky_top_color = Palette.SKY
			sky_material.sky_horizon_color = Palette.SKY_PALE
			sky_material.ground_horizon_color = Palette.SKY_PALE.darkened(0.08)
			sky_material.ground_bottom_color = Palette.GROUND_DEEP.darkened(0.20)
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_color = Palette.SUNLIGHT

# Ставит интерактивные объекты и постоянную преграду дома на рельеф.
func _snap_obstacles_to_terrain() -> void:
	var terrain := nav_region.get_node_or_null("Terrain")
	if terrain == null or not terrain.has_method("height_at"):
		return
	_snap_node(terrain, get_node_or_null("Quarry") as Node3D, 1.0)
	_snap_node(terrain, get_node_or_null("Grove") as Node3D, 1.2)
	_snap_node(terrain, get_node_or_null("House") as Node3D, 0.0)
	_snap_node(terrain, nav_region.get_node_or_null("HouseBarrier") as Node3D, 1.8)

func _snap_node(terrain: Node, node: Node3D, height_offset: float) -> void:
	if node == null:
		return
	node.position.y = terrain.height_at(node.position.x, node.position.z) + height_offset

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
		sm.set_shader_parameter("shadow_color", Palette.TOON_SHADOW)
		mi.set_surface_override_material(s, sm)

func _base_color_of(mi: MeshInstance3D, surf: int) -> Color:
	var m: Material = mi.get_active_material(surf)
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).albedo_color
	return Color(0.8, 0.8, 0.8)
