extends Node3D
## База для 2.5D-комнат: фиксированная камера, один корень модели, живой кролик
## и hotspots, которые меняют PackedScene вместо свободного перемещения.

const MODEL_ROOTS := [
	"Placeholder", "Stage1", "Stage2", "Stage3", "Stage4",
	"LivingRoom", "Bedroom", "Basement",
]

@export var room_root_name: String
@export var room_title_key: String
@export var turn_duration: float = 0.3
@export var transition_delay: float = 0.22

@onready var _model: Node3D = $Model
@onready var _camera: Camera3D = $Camera3D
@onready var _rabbit: Node3D = $RabbitAnchor

var _room_root: Node3D
var _transitioning: bool = false

func _ready() -> void:
	_camera.current = true
	_camera.look_at(Vector3(0, 1.75, -0.35), Vector3.UP)
	for root_name in MODEL_ROOTS:
		var model_root := _model.find_child(root_name, true, false) as Node3D
		if model_root:
			model_root.visible = root_name == room_root_name
			if model_root.visible:
				_room_root = model_root
	if _room_root == null:
		push_error("InteriorRoom: GLB root '%s' not found" % room_root_name)
	for child in $Hotspots.get_children():
		if child.has_signal("activated"):
			child.activated.connect(_on_hotspot_activated)
	_build_title()

func hotspot_count() -> int:
	return $Hotspots.get_child_count()

func furniture_placeholder_count() -> int:
	if _room_root == null:
		return 0
	var slots := _room_root.find_child("FurniturePlaceholders*", true, false)
	return slots.get_child_count() if slots else 0

func visible_room_name() -> String:
	return _room_root.name if _room_root else ""

func activate_hotspot(hotspot_name: String) -> bool:
	var hotspot := $Hotspots.get_node_or_null(hotspot_name)
	if hotspot == null or not hotspot.has_method("activate"):
		return false
	hotspot.activate()
	return true

func _on_hotspot_activated(hotspot: Area3D) -> void:
	if _transitioning:
		return
	_transitioning = true
	await _rabbit.turn_toward(hotspot.focus_point(), turn_duration)
	if transition_delay > 0.0:
		await get_tree().create_timer(transition_delay).timeout
	if hotspot.returns_to_world:
		SceneRouter.return_to_world()
	else:
		SceneRouter.switch_location(hotspot.target_scene)

func _build_title() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var title := Label.new()
	title.text = tr(room_title_key)
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 20.0
	title.offset_bottom = 72.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(title)
