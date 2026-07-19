extends Node3D
## Живой кролик на переднем плане: смотрит на игрока, иногда оглядывает комнату,
## а перед переходом явно поворачивается к выбранной двери или лестнице.

@export var glance_min_time: float = 4.0
@export var glance_max_time: float = 8.0

@onready var _model: Node3D = $Rabbit
@onready var _animation: AnimationPlayer = $Rabbit/AnimationPlayer

var _scratch_animation: String = ""
var _glance_timer: float = 0.0
var _busy: bool = false
var _transitioning: bool = false

func _ready() -> void:
	for animation_name in _animation.get_animation_list():
		var lower := animation_name.to_lower()
		if lower.contains("nose") or lower.contains("scratch"):
			_scratch_animation = animation_name
			break
	_face_camera_immediately()
	_play_neutral()
	_reset_glance_timer()

func _process(delta: float) -> void:
	if _busy or _transitioning:
		return
	_glance_timer -= delta
	if _glance_timer <= 0.0:
		_glance_around()

func turn_toward(point: Vector3, duration: float = 0.3) -> void:
	_transitioning = true
	_busy = true
	await _rotate_toward(point, duration)
	_busy = false

func _glance_around() -> void:
	_busy = true
	var side := -1.0 if randf() < 0.5 else 1.0
	var room_point := global_position + Vector3(side * 2.5, 0.0, -5.0)
	await _rotate_toward(room_point, 0.38)
	await get_tree().create_timer(0.75).timeout
	await _face_camera(0.38)
	if _scratch_animation != "":
		_animation.play(_scratch_animation)
	await get_tree().create_timer(0.9).timeout
	_play_neutral()
	_busy = false
	_reset_glance_timer()

func _rotate_toward(point: Vector3, duration: float) -> void:
	var direction := point - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		return
	var target_yaw := atan2(direction.x, direction.z)
	if duration <= 0.0:
		_model.rotation.y = target_yaw
		return
	var tween := create_tween()
	tween.tween_property(_model, "rotation:y", target_yaw, duration).set_trans(Tween.TRANS_SINE)
	await tween.finished

func _face_camera(duration: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		await _rotate_toward(camera.global_position, duration)

func _face_camera_immediately() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var direction := camera.global_position - global_position
		_model.rotation.y = atan2(direction.x, direction.z)

func _play_neutral() -> void:
	if _scratch_animation == "":
		return
	_animation.play(_scratch_animation)
	_animation.seek(0.0, true)
	_animation.pause()

func _reset_glance_timer() -> void:
	_glance_timer = randf_range(glance_min_time, glance_max_time)
