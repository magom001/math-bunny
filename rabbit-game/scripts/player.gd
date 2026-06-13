extends CharacterBody3D
# Контроллер кролика-героя.
# CharacterBody3D — это «тело персонажа»: само не падает сквозь пол,
# умеет двигаться и сталкиваться. Мы управляем им клавишами WASD / стрелками.

@export var speed: float = 6.0          # скорость бега (метров в секунду)
@export var turn_speed: float = 12.0    # как быстро кролик разворачивается
@export var gravity: float = 20.0       # сила притяжения вниз
@export var model_yaw_offset: float = 0.0  # доворот модели, если смотрит не туда
# Случайное почёсывание носа в покое: ждём от min до max секунд перед каждым.
@export var idle_scratch_min: float = 4.0
@export var idle_scratch_max: float = 10.0
# Камера в стиле Diablo: вид сверху под углом, следует за игроком.
# cam_offset — смещение камеры от игрока: высоко (Y) и позади (Z).
@export var cam_offset: Vector3 = Vector3(0.0, 9.0, 6.5)
@export var cam_follow_speed: float = 8.0   # плавность слежения (больше = жёстче)

# Узлы внутри игрока (см. world.tscn):
@onready var model: Node3D = $Rabbit
@onready var anim: AnimationPlayer = $Rabbit/AnimationPlayer
@onready var cam: Camera3D = $Camera3D

var walk_anim: String = ""   # имя анимации бега
var scratch_anim: String = ""  # имя анимации «чешет нос»
var _is_moving: bool = false
var _is_scratching: bool = false   # сейчас проигрывается почёсывание
var _scratch_timer: float = 0.0    # сколько секунд до следующего почёсывания

func _ready() -> void:
	# Камера работает независимо от игрока (top_level), чтобы её можно
	# было свободно ставить в мире и плавно вести за героем (вид Diablo).
	cam.top_level = true
	cam.global_position = global_position + cam_offset
	cam.look_at(global_position, Vector3.UP)
	# Имена анимаций в модели: "walk_jump" и "nose scratch".
	# Ищем их по ключевым словам, чтобы код не ломался при переименовании.
	walk_anim = _pick(["walk", "run", "jump"])
	scratch_anim = _pick(["nose", "scratch"])
	# Зацикливаем ТОЛЬКО бег: почёсывание — одноразовое случайное событие.
	_make_loop(walk_anim)
	# Когда почёсывание доиграло — возвращаемся в спокойную стойку.
	anim.animation_finished.connect(_on_anim_finished)
	_enter_idle()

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

# ── Покой ─────────────────────────────────────────────────────────────
# Спокойная стойка = кадр 0 анимации «nose scratch» (кролик просто сидит).
func _play_neutral() -> void:
	if scratch_anim == "":
		return
	anim.play(scratch_anim)
	anim.seek(0.0, true)
	anim.pause()

func _enter_idle() -> void:
	_is_scratching = false
	_play_neutral()
	_reset_scratch_timer()

func _reset_scratch_timer() -> void:
	_scratch_timer = randf_range(idle_scratch_min, idle_scratch_max)

func _start_scratch() -> void:
	_is_scratching = true
	anim.play(scratch_anim)   # с кадра 0 до конца, БЕЗ цикла

func _on_anim_finished(anim_name: String) -> void:
	# Почёсывание закончилось — снова спокойная стойка и новый случайный отсчёт.
	if anim_name == scratch_anim and not _is_moving:
		_enter_idle()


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
		if not _is_moving:
			_enter_move()
	else:
		# стоим на месте — гасим горизонтальную скорость
		velocity.x = 0.0
		velocity.z = 0.0
		if _is_moving:
			_enter_idle()
		_is_moving = false
		_update_idle(delta)

	# 3) двигаем тело с учётом столкновений
	move_and_slide()

	# 4) камера в стиле Diablo: плавно следует за игроком, держит его в центре
	_update_camera(delta)

func _update_camera(delta: float) -> void:
	# Целевая позиция камеры = игрок + смещение (высоко и позади).
	var target_pos := global_position + cam_offset
	# Плавно подтягиваем камеру к цели (не рывком).
	var t: float = clampf(cam_follow_speed * delta, 0.0, 1.0)
	cam.global_position = cam.global_position.lerp(target_pos, t)
	# Камера всегда смотрит на игрока — он остаётся в центре экрана.
	cam.look_at(global_position, Vector3.UP)

func _enter_move() -> void:
	# Начали двигаться — прерываем покой/почёсывание и включаем бег.
	_is_moving = true
	_is_scratching = false
	if walk_anim != "" and anim.current_animation != walk_anim:
		anim.play(walk_anim)

func _update_idle(delta: float) -> void:
	# Пока стоим и НЕ чешемся — отсчитываем время до случайного почёсывания.
	if _is_scratching:
		return
	_scratch_timer -= delta
	if _scratch_timer <= 0.0:
		_start_scratch()

