extends Area3D
## Кликабельная дверь или лестница внутри фиксированной 3D-комнаты.

signal activated(hotspot: Area3D)

@export_file("*.tscn") var target_scene: String
@export var returns_to_world: bool = false
@export var label_key: String
@export var label_offset: Vector3 = Vector3(0, 1.5, 0)

var _label: Label3D

func _ready() -> void:
	input_ray_pickable = true
	input_event.connect(_on_input_event)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	_label = Label3D.new()
	_label.text = tr(label_key)
	_label.position = label_offset
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 38
	_label.outline_size = 10
	_label.modulate = Palette.PAPER
	add_child(_label)

func activate() -> void:
	activated.emit(self)

func focus_point() -> Vector3:
	return global_position

func _on_input_event(_camera: Node, event: InputEvent, _position: Vector3, _normal: Vector3, _shape: int) -> void:
	var pressed: bool = (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	) or (
		event is InputEventScreenTouch
		and event.pressed
	)
	if pressed:
		get_viewport().set_input_as_handled()
		activate()

func _on_mouse_entered() -> void:
	_label.modulate = Palette.SUN
	_label.scale = Vector3.ONE * 1.12

func _on_mouse_exited() -> void:
	_label.modulate = Palette.PAPER
	_label.scale = Vector3.ONE
