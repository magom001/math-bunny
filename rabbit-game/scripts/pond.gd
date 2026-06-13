extends MeshInstance3D
# Пруд: горизонтальный диск с toon-водным шейдером, посаженный на уровень воды
# во впадину, которую террейн вырезает в точке pond_center (см. terrain.gd).
# Радиус и положение берём из террейна — единый источник правды.

const WATER := preload("res://shaders/water.gdshader")
@export var segments: int = 48

# Вызывается миром после готовности террейна.
func setup(terrain: Node) -> void:
	add_to_group("no_toon")   # не трогать toon-проходом мира
	var r: float = terrain.pond_radius
	mesh = _disc_mesh(r, segments)
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("radius", r)
	material_override = m
	# Ставим независимо от родителя — точно на уровень воды над впадиной.
	top_level = true
	global_position = Vector3(terrain.pond_center.x, terrain.water_level, terrain.pond_center.y)

# Диск из треугольного веера в плоскости XZ, нормали вверх.
func _disc_mesh(r: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(seg):
		var a0: float = TAU * float(i) / float(seg)
		var a1: float = TAU * float(i + 1) / float(seg)
		var p0 := Vector3(cos(a0) * r, 0.0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.0, sin(a1) * r)
		st.set_normal(Vector3.UP); st.add_vertex(Vector3.ZERO)
		st.set_normal(Vector3.UP); st.add_vertex(p1)
		st.set_normal(Vector3.UP); st.add_vertex(p0)
	return st.commit()
