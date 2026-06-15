extends Node3D
## Каменоломня (МОК на основе куба-препятствия).
## Поведение:
##  • кролик далеко  → куб полностью непрозрачный, обычный камень;
##  • кролик близко  → куб «пульсирует» прозрачностью (подсказка: сюда можно войти);
##  • кролик вошёл   → один раз запускаем случайную мини-игру через SceneRouter.
## Своей коллизии у каменоломни НЕТ (исключена из навсетки в world.gd), поэтому
## кролик свободно вбегает внутрь — и по клику, и на WASD.

const TOON_TRANSPARENT := preload("res://shaders/toon_transparent.gdshader")

@export var near_radius: float = 4.5     # с какого расстояния начинает пульсировать
@export var enter_radius: float = 1.7    # ближе этого — «вошёл», запуск мини-игры
@export var pulse_speed: float = 3.2     # скорость пульсации прозрачности
@export var min_alpha: float = 0.30      # самый прозрачный момент пульса
@export var max_alpha: float = 0.85      # самый плотный момент пульса
@export var stone_color: Color = Color(0.55, 0.57, 0.62, 1.0)  # канон — Palette.STONE
# Награда ЛОКАЦИИ (дизайн §5.2): что и сколько даём за пройденную серию.
# Сама задача про награду не знает — это решает каменоломня (лес даст дерево).
@export var reward_resource: String = "stone"
@export var reward_amount: int = 1

var _player: Node3D = null
var _mat: ShaderMaterial = null
var _mesh: MeshInstance3D = null
var _consumed: bool = false              # мини-игра уже запущена для этого захода
var _t: float = 0.0

## Вызывается миром после готовности сцены: передаём ссылку на кролика.
func setup(player: Node3D) -> void:
	_player = player
	add_to_group("no_toon")              # свой материал, общий toon-проход не трогаем
	stone_color = Palette.STONE          # цвет камня — из дизайн-системы
	_mesh = _find_mesh(self)
	if _mesh == null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = TOON_TRANSPARENT
	_mat.set_shader_parameter("albedo", stone_color)
	_mat.set_shader_parameter("alpha", 1.0)
	for s in range(_mesh.mesh.get_surface_count()):
		_mesh.set_surface_override_material(s, _mat)

func _process(delta: float) -> void:
	if _player == null or _mat == null:
		return
	var d: float = _horizontal_distance(_player.global_position, global_position)
	if d > near_radius:
		# Далеко — обычный непрозрачный камень; разрешаем будущий повторный вход.
		_consumed = false
		_mat.set_shader_parameter("alpha", 1.0)
		return
	# Близко — пульсируем прозрачностью (подсказка интерактивности).
	_t += delta * pulse_speed
	var k: float = 0.5 + 0.5 * sin(_t)
	_mat.set_shader_parameter("alpha", lerp(min_alpha, max_alpha, k))
	# Вошёл — запускаем мини-игру ровно один раз за заход, передав награду локации.
	if not _consumed and d < enter_radius:
		_consumed = true
		SceneRouter.go_to_minigame({"resource": reward_resource, "amount": reward_amount})

func _horizontal_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for c in node.get_children():
		var m := _find_mesh(c)
		if m != null:
			return m
	return null
