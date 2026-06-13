extends CharacterBody3D
# Контроллер кролика-героя.
# CharacterBody3D — это «тело персонажа»: само не падает сквозь пол,
# умеет двигаться и сталкиваться. Мы управляем им клавишами WASD / стрелками.

@export var speed: float = 6.0          # скорость бега (метров в секунду)
@export var turn_speed: float = 12.0    # как быстро кролик разворачивается
@export var gravity: float = 20.0       # сила притяжения вниз
@export var model_yaw_offset: float = 0.0  # доворот модели, если смотрит не туда

# Узлы внутри игрока (см. world.tscn):
@onready var model: Node3D = $Rabbit
@onready var anim: AnimationPlayer = $Rabbit/AnimationPlayer
@onready var cam: Camera3D = $Camera3D

var walk_anim: String = ""   # имя анимации бега
var idle_anim: String = ""   # имя анимации покоя
var _is_moving: bool = false

func _ready() -> void:
	# Наводим камеру на кролика (надёжнее, чем задавать угол вручную).
	cam.look_at(global_position + Vector3(0.0, 0.3, 0.0), Vector3.UP)
	# Имена анимаций в модели: "walk_jump" и "nose scratch".
	# Ищем их по ключевым словам, чтобы код не ломался при переименовании.
	walk_anim = _pick(["walk", "run", "jump"])
	idle_anim = _pick(["nose", "idle", "scratch"])
	# Зацикливаем обе анимации: иначе они проигрываются один раз и замирают.
	# Поэтому при удержании клавиши кролик делал лишь один прыжок.
	_make_loop(walk_anim)
	_make_loop(idle_anim)
	if idle_anim != "":
		anim.play(idle_anim)

func _make_loop(anim_name: String) -> void:
	if anim_name == "" or not anim.has_animation(anim_name):
		return
	anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR


func _pick(keys: Array) -> String:
	for a in anim.get_animation_list():
		var low := a.to_lower()
		for k in keys:
			if low.find(k) != -1:
				return a
	var list := anim.get_animation_list()
	return list[0] if list.size() > 0 else ""

func _physics_process(delta: float) -> void:
	# 1) гравитация — тянем вниз, пока не на земле
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	# 2) читаем клавиши. get_vector вернёт направление от -1 до 1 по двум осям.
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0.0, input.y)

	if dir.length() > 0.1:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		# поворачиваем модель в сторону движения (плавно)
		var target_yaw := atan2(dir.x, dir.z) + model_yaw_offset
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, turn_speed * delta)
		_set_moving(true)
	else:
		# стоим на месте — гасим горизонтальную скорость
		velocity.x = 0.0
		velocity.z = 0.0
		_set_moving(false)

	# 3) двигаем тело с учётом столкновений
	move_and_slide()

func _set_moving(m: bool) -> void:
	if m == _is_moving:
		return
	_is_moving = m
	var a := walk_anim if m else idle_anim
	if a != "" and anim.current_animation != a:
		anim.play(a)
