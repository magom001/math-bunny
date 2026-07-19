extends Node3D
## Общая точка добычи: подходит к кролику, пульсирует и запускает случайную задачу.
## Конкретная локация задаёт только ресурс, количество и визуальный меш.

const TOON_TRANSPARENT := preload("res://shaders/toon_transparent.gdshader")

@export var near_radius: float = 4.5
@export var enter_radius: float = 1.7
@export var pulse_speed: float = 3.2
@export var min_alpha: float = 0.30
@export var max_alpha: float = 0.85
@export var reward_resource: String = "stone"
@export var reward_amount: int = 1

var _player: Node3D = null
var _mat: ShaderMaterial = null
var _mesh: MeshInstance3D = null
var _consumed: bool = false
var _t: float = 0.0

func setup(player: Node3D) -> void:
	_player = player
	add_to_group("no_toon")
	_mesh = _find_mesh(self)
	if _mesh == null:
		push_warning("%s: visual mesh not found" % name)
		return
	_mat = ShaderMaterial.new()
	_mat.shader = TOON_TRANSPARENT
	_mat.set_shader_parameter("albedo", _resource_color())
	_mat.set_shader_parameter("alpha", 1.0)
	for surface in range(_mesh.mesh.get_surface_count()):
		_mesh.set_surface_override_material(surface, _mat)

func _process(delta: float) -> void:
	if _player == null or _mat == null:
		return
	var distance := _horizontal_distance(_player.global_position, global_position)
	if distance > near_radius:
		_consumed = false
		_mat.set_shader_parameter("alpha", 1.0)
		return
	_t += delta * pulse_speed
	var pulse := 0.5 + 0.5 * sin(_t)
	_mat.set_shader_parameter("alpha", lerp(min_alpha, max_alpha, pulse))
	if not _consumed and distance < enter_radius:
		_consumed = true
		SceneRouter.go_to_minigame({"resource": reward_resource, "amount": reward_amount})

func _resource_color() -> Color:
	match reward_resource:
		"wood":
			return Palette.WOOD
		"stone":
			return Palette.STONE
		_:
			return Palette.INFO

func _horizontal_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var mesh := _find_mesh(child)
		if mesh != null:
			return mesh
	return null
