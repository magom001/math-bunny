extends StaticBody3D
# Процедурный холмистый ландшафт.
# Генерирует сетку по шуму (FastNoiseLite), задаёт ГРАНЁНЫЕ нормали (low-poly
# вид под cel-шейдер) и создаёт коллизию ПО ФОРМЕ меша (trimesh), чтобы
# кролик-CharacterBody3D физически шагал по неровностям, а не по плоскости.

@export var size: float = 60.0          # сторона участка (метры)
@export var resolution: int = 32        # число ячеек по стороне (крупнее = грубее)
@export var noise_seed: int = 1337      # фикс. сид → одинаковый рельеф каждый запуск
@export var height: float = 1.5         # амплитуда холмов (пониже — спокойнее)
@export var noise_frequency: float = 0.05
# Пруд: впадина-чаша в рельефе + уровень воды (их же читают pond.gd / grass.gd).
@export var pond_center: Vector2 = Vector2(13.0, 9.0)
@export var pond_radius: float = 7.0
@export var pond_rim: float = 3.0       # ширина перехода берега
@export var pond_depth: float = 2.6     # насколько проседает дно
@export var water_level: float = -0.9   # высота поверхности воды
# Земля заметно спокойнее травинок: так густая трава читается отдельным слоем,
# а поверхность не превращается в сплошной салатовый ковёр.
@export var ground_low: Color = Color(0.34, 0.40, 0.27, 1.0)
@export var ground_high: Color = Color(0.52, 0.48, 0.29, 1.0)
@export var soil_color: Color = Color(0.54, 0.35, 0.22, 1.0)

func _ready() -> void:
	ground_low = Palette.GROUND_DEEP
	ground_high = Palette.GROUND
	soil_color = Palette.SOIL

	var noise := _make_noise()
	var color_noise := _make_color_noise()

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
			st.set_color(_color_at(v00, color_noise)); st.add_vertex(v00)
			st.set_color(_color_at(v10, color_noise)); st.add_vertex(v10)
			st.set_color(_color_at(v11, color_noise)); st.add_vertex(v11)
			st.set_color(_color_at(v00, color_noise)); st.add_vertex(v00)
			st.set_color(_color_at(v11, color_noise)); st.add_vertex(v11)
			st.set_color(_color_at(v01, color_noise)); st.add_vertex(v01)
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
	var base: float = noise.get_noise_2d(x, z) * height
	# Врезаем чашу пруда: ближе к центру — глубже (плавный берег).
	var d: float = Vector2(x, z).distance_to(pond_center)
	if d < pond_radius:
		var t: float = 1.0 - smoothstep(pond_radius - pond_rim, pond_radius, d)
		base -= pond_depth * t
	return base

# Высота задаёт основной тон, второй шум добавляет редкие тёплые прогалины.
func _color_at(point: Vector3, color_noise: FastNoiseLite) -> Color:
	var height_mix: float = clampf(point.y / height * 0.5 + 0.5, 0.0, 1.0)
	var meadow := ground_low.lerp(ground_high, height_mix)
	var patch_value := color_noise.get_noise_2d(point.x, point.z) * 0.5 + 0.5
	var soil_mix := smoothstep(0.48, 0.80, patch_value) * 0.46
	return meadow.lerp(soil_color, soil_mix)

# Единый источник шума: и построение меша, и height_at() берут его отсюда
# с одними и теми же параметрами → рельеф воспроизводим и согласован.
func _make_noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = noise_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = noise_frequency
	n.fractal_octaves = 3
	return n

func _make_color_noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = noise_seed + 97
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 0.11
	n.fractal_octaves = 2
	return n

# Высота поверхности в точке (для расстановки объектов и травы).
func height_at(x: float, z: float) -> float:
	return _h(_make_noise(), x, z)

# Точка под водой (для отсева травы в пруду).
func is_underwater(x: float, z: float) -> bool:
	return height_at(x, z) < water_level + 0.05
