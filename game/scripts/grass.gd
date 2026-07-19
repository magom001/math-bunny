extends MultiMeshInstance3D
# Трава одним вызовом отрисовки: MultiMesh из низкополигональных пучков,
# разбросанных по поверхности террейна через height_at().
# Разброс детерминирован (seed) → одинаковая трава при каждом запуске.
# Травинки под водой / в пруду пропускаются.

const GRASS := preload("res://shaders/grass.gdshader")
@export var count: int = 16000         # число пучков; в каждом по три травинки
@export var area: float = 60.0         # сторона участка (совпадает с террейном)
@export var grass_seed: int = 7
@export var blade_height: float = 0.42
@export var blade_width: float = 0.115

# Вызывается миром после готовности террейна. exclusion_zones убирают траву
# с площадок, которые должны оставаться чистыми (сейчас — стройка дома).
func generate(terrain: Node, exclusion_zones: Array = []) -> void:
	add_to_group("no_toon")   # свой шейдер, toon-проход мира не трогает
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _blade_mesh()

	var rng := RandomNumberGenerator.new()
	rng.seed = grass_seed
	var clustering := FastNoiseLite.new()
	clustering.seed = grass_seed + 41
	clustering.noise_type = FastNoiseLite.TYPE_SIMPLEX
	clustering.frequency = 0.085
	var half: float = area * 0.5
	var xforms: Array[Transform3D] = []
	var variations: Array[Color] = []
	var guard: int = 0
	var limit: int = count * 6
	while xforms.size() < count and guard < limit:
		guard += 1
		var x: float = rng.randf_range(-half, half)
		var z: float = rng.randf_range(-half, half)
		if terrain.has_method("is_underwater") and terrain.is_underwater(x, z):
			continue
		if _is_excluded(Vector2(x, z), exclusion_zones):
			continue
		var density := remap(clustering.get_noise_2d(x, z), -1.0, 1.0, 0.38, 1.0)
		if rng.randf() > density:
			continue
		var y: float = terrain.height_at(x, z)
		var yaw: float = rng.randf_range(0.0, TAU)
		var width_scale := rng.randf_range(0.82, 1.28)
		var height_scale := rng.randf_range(0.72, 1.24)
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(width_scale, height_scale, width_scale))
		xforms.append(Transform3D(b, Vector3(x, y, z)))
		variations.append(Color(rng.randf(), rng.randf(), rng.randf(), 1.0))

	mm.instance_count = xforms.size()
	for j in range(xforms.size()):
		mm.set_instance_transform(j, xforms[j])
		mm.set_instance_custom_data(j, variations[j])
	multimesh = mm

	var m := ShaderMaterial.new()
	m.shader = GRASS
	m.set_shader_parameter("blade_height", blade_height)
	m.set_shader_parameter("base_color", Palette.GRASS_DEEP)
	m.set_shader_parameter("tip_color", Palette.GRASS)
	material_override = m

func _is_excluded(point: Vector2, zones: Array) -> bool:
	for zone in zones:
		var center: Vector2 = zone.get("center", Vector2.ZERO)
		if point.distance_to(center) < float(zone.get("radius", 0.0)):
			return true
	return false

# Три изогнутые травинки пересекаются под разными углами, поэтому пучок
# сохраняет объём при любом положении камеры.
func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for angle in [0.0, PI / 3.0, PI * 2.0 / 3.0]:
		_add_blade(st, angle)
	return st.commit()

func _add_blade(st: SurfaceTool, angle: float) -> void:
	var right := Vector3(cos(angle), 0.0, sin(angle))
	var forward := Vector3(-sin(angle), 0.0, cos(angle))
	var bottom_left := -right * blade_width
	var bottom_right := right * blade_width
	var middle_left := -right * blade_width * 0.62 + Vector3.UP * blade_height * 0.56
	var middle_right := right * blade_width * 0.62 + Vector3.UP * blade_height * 0.56
	var tip := Vector3.UP * blade_height + forward * blade_height * 0.10
	var normal := (forward + Vector3.UP * 0.35).normalized()
	_add_triangle(st, bottom_left, bottom_right, middle_right, normal)
	_add_triangle(st, bottom_left, middle_right, middle_left, normal)
	_add_triangle(st, middle_left, middle_right, tip, normal)

func _add_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(c)
