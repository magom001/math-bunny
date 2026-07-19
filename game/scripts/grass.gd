extends MultiMeshInstance3D
# Трава одним вызовом отрисовки: MultiMesh из тысяч низкополигональных
# травинок-треугольников, разбросанных по поверхности террейна через height_at().
# Разброс детерминирован (seed) → одинаковая трава при каждом запуске.
# Травинки под водой / в пруду пропускаются.

const GRASS := preload("res://shaders/grass.gdshader")
@export var count: int = 6000          # сколько травинок пытаемся посадить
@export var area: float = 60.0         # сторона участка (совпадает с террейном)
@export var grass_seed: int = 7
@export var blade_height: float = 0.5
@export var blade_width: float = 0.06

# Вызывается миром после готовности террейна. exclusion_zones убирают траву
# с площадок, которые должны оставаться чистыми (сейчас — стройка дома).
func generate(terrain: Node, exclusion_zones: Array = []) -> void:
	add_to_group("no_toon")   # свой шейдер, toon-проход мира не трогает
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _blade_mesh()

	var rng := RandomNumberGenerator.new()
	rng.seed = grass_seed
	var half: float = area * 0.5
	var xforms: Array[Transform3D] = []
	var guard: int = 0
	var limit: int = count * 3
	while xforms.size() < count and guard < limit:
		guard += 1
		var x: float = rng.randf_range(-half, half)
		var z: float = rng.randf_range(-half, half)
		if terrain.has_method("is_underwater") and terrain.is_underwater(x, z):
			continue
		if _is_excluded(Vector2(x, z), exclusion_zones):
			continue
		var y: float = terrain.height_at(x, z)
		var yaw: float = rng.randf_range(0.0, TAU)
		var s: float = rng.randf_range(0.8, 1.25)
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s))
		xforms.append(Transform3D(b, Vector3(x, y, z)))

	mm.instance_count = xforms.size()
	for j in range(xforms.size()):
		mm.set_instance_transform(j, xforms[j])
	multimesh = mm

	var m := ShaderMaterial.new()
	m.shader = GRASS
	m.set_shader_parameter("blade_height", blade_height)
	material_override = m

func _is_excluded(point: Vector2, zones: Array) -> bool:
	for zone in zones:
		var center: Vector2 = zone.get("center", Vector2.ZERO)
		if point.distance_to(center) < float(zone.get("radius", 0.0)):
			return true
	return false

# Одна травинка — треугольник (низ шире, верх — остриё), нормаль вверх.
func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP); st.add_vertex(Vector3(-blade_width, 0.0, 0.0))
	st.set_normal(Vector3.UP); st.add_vertex(Vector3(blade_width, 0.0, 0.0))
	st.set_normal(Vector3.UP); st.add_vertex(Vector3(0.0, blade_height, 0.0))
	return st.commit()
