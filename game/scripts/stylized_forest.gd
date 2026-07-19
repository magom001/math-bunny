extends Node3D
## Небольшой стилизованный лес из трёх силуэтов деревьев. Геометрия,
## размещение и цвета детерминированы, а стволы участвуют в навигации.

const TREE_POSITIONS := [
	Vector2(-24, -20), Vector2(-18, -19), Vector2(-5, -23),
	Vector2(9, -22), Vector2(20, -18), Vector2(25, -9),
	Vector2(25, 2), Vector2(24, 14), Vector2(17, 21),
	Vector2(6, 25), Vector2(-6, 24), Vector2(-17, 21),
	Vector2(-24, 14), Vector2(-26, 3), Vector2(-24, -9),
	Vector2(-16, -11), Vector2(-15, -3), Vector2(11, -9),
	Vector2(-9, 9), Vector2(-6, 13), Vector2(-2, 12),
	Vector2(-1, 8), Vector2(-9, 4), Vector2(20, 8),
	Vector2(-7, -14), Vector2(10, -6), Vector2(-2, -13),
	Vector2(15, -13),
]

@export var forest_seed: int = 3107
@export var sway_strength: float = 0.018
@export var sway_speed: float = 0.55

var _crown_roots: Array[Node3D] = []
var _crown_phases: Array[float] = []
var _tree_positions := PackedVector3Array()
var _leaf_materials: Array[StandardMaterial3D] = []
var _bark_materials: Array[StandardMaterial3D] = []
var _generated := false

func generate(terrain: Node) -> void:
	if _generated:
		return
	_generated = true
	_build_materials()
	var rng := RandomNumberGenerator.new()
	rng.seed = forest_seed
	for index in range(TREE_POSITIONS.size()):
		var point: Vector2 = TREE_POSITIONS[index]
		if terrain.has_method("is_underwater") and terrain.is_underwater(point.x, point.y):
			continue
		var scale_factor := rng.randf_range(0.82, 1.22)
		var y: float = terrain.height_at(point.x, point.y)
		_add_tree(index, Vector3(point.x, y, point.y), scale_factor, rng)

func tree_count() -> int:
	return _tree_positions.size()

func tree_positions() -> PackedVector3Array:
	return _tree_positions

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	for index in range(_crown_roots.size()):
		var crown := _crown_roots[index]
		var phase := _crown_phases[index]
		crown.rotation.z = sin(now * sway_speed + phase) * sway_strength
		crown.rotation.x = cos(now * sway_speed * 0.73 + phase) * sway_strength * 0.55

func _build_materials() -> void:
	_bark_materials = [_material(Palette.BARK), _material(Palette.BARK_LIGHT)]
	_leaf_materials = [
		_material(Palette.LEAF_DARK),
		_material(Palette.LEAF),
		_material(Palette.LEAF_LIGHT),
	]

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	return mat

func _add_tree(
	index: int,
	world_position: Vector3,
	scale_factor: float,
	rng: RandomNumberGenerator
) -> void:
	var tree := StaticBody3D.new()
	tree.name = "Tree_%02d" % (index + 1)
	tree.position = world_position
	tree.rotation.y = rng.randf_range(0.0, TAU)
	add_child(tree)
	_tree_positions.append(world_position)

	var trunk_height := 3.2 * scale_factor
	_add_trunk(tree, trunk_height, scale_factor, index)
	_add_collision(tree, trunk_height, scale_factor)

	var crown := Node3D.new()
	crown.name = "Crown"
	crown.position.y = trunk_height * 0.86
	tree.add_child(crown)
	_crown_roots.append(crown)
	_crown_phases.append(rng.randf_range(0.0, TAU))

	match index % 3:
		0:
			_add_round_crown(crown, scale_factor, index)
		1:
			_add_tall_crown(crown, scale_factor, index)
		_:
			_add_conifer_crown(crown, scale_factor, index)

func _add_trunk(parent: Node3D, height: float, scale_factor: float, index: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.28 * scale_factor
	mesh.bottom_radius = 0.43 * scale_factor
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 2
	var trunk := MeshInstance3D.new()
	trunk.name = "Trunk"
	trunk.position.y = height * 0.5
	trunk.mesh = mesh
	trunk.material_override = _bark_materials[index % _bark_materials.size()]
	parent.add_child(trunk)

func _add_collision(parent: StaticBody3D, height: float, scale_factor: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.46 * scale_factor
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.position.y = height * 0.5
	collision.shape = shape
	parent.add_child(collision)

func _add_round_crown(parent: Node3D, size: float, index: int) -> void:
	_add_blob(parent, "CanopyCenter", Vector3(0, 0.35, 0), Vector3(1.45, 1.18, 1.35) * size, _leaf(index + 1))
	_add_blob(parent, "CanopyLeft", Vector3(-0.92, 0.05, 0.08) * size, Vector3(1.02, 0.93, 1.0) * size, _leaf(index))
	_add_blob(parent, "CanopyRight", Vector3(0.88, 0.12, -0.10) * size, Vector3(1.05, 0.98, 1.0) * size, _leaf(index + 2))

func _add_tall_crown(parent: Node3D, size: float, index: int) -> void:
	_add_blob(parent, "CanopyLower", Vector3(0, 0.18, 0), Vector3(1.32, 1.28, 1.18) * size, _leaf(index))
	_add_blob(parent, "CanopyUpper", Vector3(0.16, 1.18, -0.05) * size, Vector3(1.0, 1.15, 0.96) * size, _leaf(index + 2))
	_add_blob(parent, "CanopySide", Vector3(-0.82, 0.62, 0.12) * size, Vector3(0.78, 0.82, 0.76) * size, _leaf(index + 1))

func _add_conifer_crown(parent: Node3D, size: float, index: int) -> void:
	parent.position.y *= 0.72
	_add_cone(parent, "NeedlesLower", 0.72 * size, 1.62 * size, 2.35 * size, _leaf(index))
	_add_cone(parent, "NeedlesMiddle", 1.72 * size, 1.28 * size, 2.05 * size, _leaf(index + 1))
	_add_cone(parent, "NeedlesTop", 2.60 * size, 0.88 * size, 1.62 * size, _leaf(index + 2))

func _add_blob(
	parent: Node3D,
	name_value: String,
	offset: Vector3,
	mesh_scale: Vector3,
	mat: Material
) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 5
	var blob := MeshInstance3D.new()
	blob.name = name_value
	blob.position = offset
	blob.scale = mesh_scale
	blob.mesh = mesh
	blob.material_override = mat
	parent.add_child(blob)

func _add_cone(
	parent: Node3D,
	name_value: String,
	y: float,
	radius: float,
	height: float,
	mat: Material
) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.05
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 9
	mesh.rings = 1
	var cone := MeshInstance3D.new()
	cone.name = name_value
	cone.position.y = y
	cone.mesh = mesh
	cone.material_override = mat
	parent.add_child(cone)

func _leaf(index: int) -> Material:
	return _leaf_materials[posmod(index, _leaf_materials.size())]
