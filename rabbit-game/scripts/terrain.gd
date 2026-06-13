extends StaticBody3D
# Процедурный холмистый ландшафт.
# Генерирует сетку по шуму (FastNoiseLite), задаёт ГРАНЁНЫЕ нормали (low-poly
# вид под cel-шейдер) и создаёт коллизию ПО ФОРМЕ меша (trimesh), чтобы
# кролик-CharacterBody3D физически шагал по неровностям, а не по плоскости.

@export var size: float = 60.0          # сторона участка (метры)
@export var resolution: int = 32        # число ячеек по стороне (крупнее = грубее)
@export var height: float = 3.6         # амплитуда холмов
@export var noise_frequency: float = 0.05
# Цвет по высоте: низины тёмнее, вершины светлее — это главная
# подсказка рельефа (читается даже при плоском освещении).
@export var grass_low: Color = Color(0.15, 0.33, 0.18, 1.0)   # низины
@export var grass_high: Color = Color(0.48, 0.66, 0.33, 1.0)  # вершины

func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = noise_frequency
	noise.fractal_octaves = 3

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := size / float(resolution)
	var half := size * 0.5
	for ix in range(resolution):
		for iz in range(resolution):
			var x0 := -half + ix * step
			var z0 := -half + iz * step
			var x1 := x0 + step
			var z1 := z0 + step
			var v00 := Vector3(x0, _h(noise, x0, z0), z0)
			var v10 := Vector3(x1, _h(noise, x1, z0), z0)
			var v11 := Vector3(x1, _h(noise, x1, z1), z1)
			var v01 := Vector3(x0, _h(noise, x0, z1), z1)
			# Два треугольника на ячейку. Вершины НЕ переиспользуем (отдельные),
			# поэтому generate_normals() даёт плоские грани — нужный low-poly вид.
			# Порядок вершин даёт нормали ВВЕРХ (иначе коллизия выталкивает вниз).
			# Цвет каждой вершины — по её высоте (высотный градиент рельефа).
			st.set_color(_color_at(v00.y)); st.add_vertex(v00)
			st.set_color(_color_at(v10.y)); st.add_vertex(v10)
			st.set_color(_color_at(v11.y)); st.add_vertex(v11)
			st.set_color(_color_at(v00.y)); st.add_vertex(v00)
			st.set_color(_color_at(v11.y)); st.add_vertex(v11)
			st.set_color(_color_at(v01.y)); st.add_vertex(v01)
	st.generate_normals()

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE   # реальный цвет идёт из вершинных цветов (toon их умножает)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	st.set_material(mat)
	var mesh := st.commit()

	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = mesh
	add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()   # коллизия точно по рельефу
	add_child(col)

func _h(noise: FastNoiseLite, x: float, z: float) -> float:
	return noise.get_noise_2d(x, z) * height

# Цвет поверхности по высоте: низина → grass_low, вершина → grass_high.
func _color_at(y: float) -> Color:
	var t: float = clampf(y / height * 0.5 + 0.5, 0.0, 1.0)
	return grass_low.lerp(grass_high, t)

# Высота поверхности в точке (для расстановки объектов на земле).
func height_at(x: float, z: float) -> float:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = noise_frequency
	noise.fractal_octaves = 3
	return _h(noise, x, z)
