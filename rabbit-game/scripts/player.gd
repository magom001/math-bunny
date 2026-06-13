extends CharacterBody3D
# Контроллер кролика-героя.
# CharacterBody3D — это «тело персонажа»: само не падает сквозь пол,
# умеет двигаться и сталкиваться. Мы управляем им клавишами WASD / стрелками.

@export var speed: float = 6.0          # скорость бега (метров в секунду)
@export var turn_speed: float = 12.0    # как быстро кролик разворачивается
@export var gravity: float = 20.0       # сила притяжения вниз
@export var model_yaw_offset: float = 0.0  # доворот модели, если смотрит не туда
# Наклон тела по рельефу: на подъёме задирает нос, на спуске опускает.
@export var tilt_speed: float = 8.0     # как быстро подстраивает наклон под склон
@export var max_tilt_deg: float = 35.0  # ограничение наклона (чтобы не «ложился»)
# Случайное почёсывание носа в покое: ждём от min до max секунд перед каждым.
@export var idle_scratch_min: float = 4.0
@export var idle_scratch_max: float = 10.0
# Камера в стиле Diablo: вид сверху под углом, следует за игроком.
# cam_offset — смещение камеры от игрока: высоко (Y) и позади (Z).
@export var cam_offset: Vector3 = Vector3(0.0, 11.0, 8.0)
# Зум колёсиком мыши: множитель расстояния камеры (1 = базовый).
@export var cam_zoom: float = 1.0
@export var cam_zoom_min: float = 0.5   # ближе всего
@export var cam_zoom_max: float = 2.5   # дальше всего
@export var cam_zoom_step: float = 0.12  # шаг на один щелчок колёсика
@export var cam_pinch_speed: float = 0.004  # чувствительность пинча пальцами (iPad)
@export var arrive_distance: float = 0.6  # на каком расстоянии считаем, что добежали
@export var waypoint_flash_time: float = 0.6  # сколько секунд мигает маркер после клика
# Подгонка анимации под дистанцию: меняем скорость прыжка в этих
# пределах, чтобы в путь уложилось ЦЕЛОЕ число циклов (приземление на границе).
@export var anim_speed_min: float = 0.7
@export var anim_speed_max: float = 1.4

# Узлы внутри игрока (см. world.tscn):
@onready var model: Node3D = $Rabbit
@onready var anim: AnimationPlayer = $Rabbit/AnimationPlayer
@onready var cam: Camera3D = $Camera3D
@onready var agent: NavigationAgent3D = $NavAgent   # строит путь в обход препятствий
@onready var waypoint: Node3D = get_node("../Waypoint")  # маркер точки назначения
@onready var body_col: CollisionShape3D = $CollisionShape3D  # капсула-коллайдер тела
@onready var terrain: Node = get_node_or_null("../NavRegion/Terrain")  # для наклона по рельефу

var walk_anim: String = ""   # имя анимации бега
var scratch_anim: String = ""  # имя анимации «чешет нос»
var _is_moving: bool = false
var _is_scratching: bool = false   # сейчас проигрывается почёсывание
var _scratch_timer: float = 0.0    # сколько секунд до следующего почёсывания
var _nav_active: bool = false      # бежим ли сейчас к точке по клику
var _final_target: Vector3 = Vector3.ZERO  # конечная точка назначения
var _wp_time: float = 0.0          # таймер вспышки маркера (отсчёт вниз)
# Пинч на тачскрине (iPad): храним позиции касаний по их индексу.
var _touch_points: Dictionary = {}
var _last_pinch_dist: float = 0.0
# «Доигрывание» прыжка: когда кролик остановился, даём текущему
# циклу анимации доиграть до конца, чтобы не замирать в позе на середине прыжка.
var _finishing_walk: bool = false
var _prev_walk_pos: float = 0.0
# План бега по клику: надо ли пересчитать скорость анимации под дистанцию.
var _plan_pending: bool = false


func _ready() -> void:
	# Прилипание к полу на склонах/спусках: без этого на неровной
	# поверхности кролик «отрывается» и улетает. up_direction — вверх.
	floor_snap_length = 1.0
	floor_max_angle = deg_to_rad(60.0)   # можно взбираться на довольно крутые холмы
	# Камера работает независимо от игрока (top_level), чтобы её можно
	# было свободно ставить в мире и плавно вести за героем (вид Diablo).
	cam.top_level = true
	cam.global_position = global_position + cam_offset * cam_zoom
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
	anim.speed_scale = 1.0   # возвращаем обычную скорость для покоя/почёсывания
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


# ── Click-to-move (как в Diablo) ─────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	# Левый клик мышью = указать точку, куда бежать.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_set_destination_from_mouse(event.position)
	# Колёсико мыши = зум. Вверх — приблизить, вниз — отдалить.
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		cam_zoom = clampf(cam_zoom - cam_zoom_step, cam_zoom_min, cam_zoom_max)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		cam_zoom = clampf(cam_zoom + cam_zoom_step, cam_zoom_min, cam_zoom_max)
	# Трекпад Mac: жест «щипок» двумя пальцами. factor>1 — пальцы
	# расходятся (приблизить), <1 — сходятся (отдалить).
	elif event is InputEventMagnifyGesture:
		cam_zoom = clampf(cam_zoom / event.factor, cam_zoom_min, cam_zoom_max)
	# Сенсорный экран (iPad): касания — отслеживаем позиции пальцев.
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch_points[event.index] = event.position
		else:
			_touch_points.erase(event.index)
			_last_pinch_dist = 0.0   # палец убрали — сбрасываем пинч
	elif event is InputEventScreenDrag:
		_touch_points[event.index] = event.position
		# Два пальца на экране — считаем расстояние между ними.
		if _touch_points.size() == 2:
			var pts: Array = _touch_points.values()
			var d: float = pts[0].distance_to(pts[1])
			if _last_pinch_dist > 0.0:
				# Пальцы разводятся (d растёт) — приблизить.
				var diff: float = d - _last_pinch_dist
				cam_zoom = clampf(cam_zoom - diff * cam_pinch_speed, cam_zoom_min, cam_zoom_max)
			_last_pinch_dist = d

func _set_destination_from_mouse(screen_pos: Vector2) -> void:
	# Пускаем луч из камеры через курсор в мир и находим точку на земле.
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 1000.0
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]   # не попадаем в самого кролика
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	set_destination(hit.position)

func set_destination(world_pos: Vector3) -> void:
	# Задаём цель агенту — он сам построит путь в обход препятствий.
	agent.target_position = world_pos
	_final_target = world_pos
	_nav_active = true
	# Путь у агента появится через кадр — тогда подгоним скорость прыжка
	# под дистанцию (см. _try_make_plan), чтобы приземлиться ровно на цикле.
	_plan_pending = true
	_show_waypoint(world_pos)

# Подгонка скорости анимации под дистанцию: считаем длину пути, делим на
# длину одного цикла прыжка → округляем до ЦЕЛОГО числа циклов N, и слегка
# меняем скорость анимации так, чтобы ровно N циклов уложились в путь.
# Тогда у цели кролик окажется почти на границе цикла — без обрыва и без
# «допрыгивания на месте».
func _try_make_plan() -> void:
	if walk_anim == "" or speed <= 0.0:
		_plan_pending = false
		return
	var path: PackedVector3Array = agent.get_current_navigation_path()
	if path.size() < 2:
		return  # путь ещё не готов — попробуем в следующем кадре
	# Длина пути от текущей позиции по всем углам маршрута.
	var path_len: float = 0.0
	var prev: Vector3 = global_position
	for p in path:
		path_len += prev.distance_to(p)
		prev = p
	var base_cycle: float = anim.get_animation(walk_anim).length
	if base_cycle <= 0.0 or path_len < 0.001:
		_plan_pending = false
		return
	var travel_time: float = path_len / speed
	var raw_cycles: float = travel_time / base_cycle      # сколько циклов «влезает» на базовой скорости
	var n: int = maxi(1, int(round(raw_cycles)))          # округляем до целого
	# speed_scale, при котором N циклов занимают ровно travel_time:
	var s: float = float(n) * base_cycle / travel_time
	anim.speed_scale = clampf(s, anim_speed_min, anim_speed_max)
	_plan_pending = false


func _show_waypoint(p: Vector3) -> void:
	# Маркер только отмечает место клика и быстро гаснет (кролик идёт дальше).
	waypoint.global_position = Vector3(p.x, 0.05, p.z)
	waypoint.visible = true
	_wp_time = waypoint_flash_time   # отсчёт вниз до исчезновения

func _clear_waypoint() -> void:
	# Прибыли к цели — останавливаем автобег. Маркер к этому моменту уже погас.
	_nav_active = false
	waypoint.visible = false

func _animate_waypoint(delta: float) -> void:
	# Короткая вспышка-«пинг» по клику: кольцо расширяется и исчезает.
	if not waypoint.visible:
		return
	_wp_time -= delta
	if _wp_time <= 0.0:
		waypoint.visible = false
		return
	# progress 0..1 от начала к концу вспышки
	var k: float = 1.0 - (_wp_time / waypoint_flash_time)
	var s: float = 0.6 + 1.1 * k     # растёт наружу
	waypoint.scale = Vector3(s, 1.0, s)
	waypoint.rotate_y(delta * 3.0)


func _physics_process(delta: float) -> void:
	# 1) гравитация — тянем вниз, пока не на земле
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	# 2) читаем клавиши. get_vector вернёт направление от -1 до 1 по двум осям.
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3.ZERO

	if input.length() > 0.1:
		# Ручное управление WASD перекрывает автобег и снимает точку назначения.
		if _nav_active:
			_clear_waypoint()
			_plan_pending = false
			anim.speed_scale = 1.0   # ручной бег — обычная скорость прыжка
		dir = Vector3(input.x, 0.0, input.y).normalized()
	elif _nav_active:
		# Автобег к точке. Прибытие считаем по ГОРИЗОНТАЛЬНОй дистанции:
		# цель лежит на земле (y=0), а кролик выше — 3D-дистанция никогда не дойдёт до нуля.
		var flat := Vector2(global_position.x - _final_target.x, global_position.z - _final_target.z)
		if flat.length() < arrive_distance or agent.is_navigation_finished():
			_clear_waypoint()   # пришли — гасим маркер
		else:
			var next := agent.get_next_path_position()
			var to_next := next - global_position
			to_next.y = 0.0
			if to_next.length() > 0.05:
				dir = to_next.normalized()

	if dir.length() > 0.1:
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
			# Не обрываем бег резко — даём прыжку доиграть текущий цикл.
			_begin_finish_walk()
		_is_moving = false
		if _finishing_walk:
			_update_finish_walk()
		else:
			_update_idle(delta)

	# 3) двигаем тело с учётом столкновений
	move_and_slide()

	# наклон тела по рельефу (после движения — позиция и is_on_floor актуальны)
	_update_body_tilt(delta)

	# Когда путь агента готов — подгоняем скорость прыжка под дистанцию.
	if _nav_active and _plan_pending:
		_try_make_plan()

	# 4) камера в стиле Diablo: плавно следует за игроком, держит его в центре
	_update_camera(delta)
	# 5) пульсация маркера точки назначения
	_animate_waypoint(delta)

func _update_camera(_delta: float) -> void:
	# Камера ЖЁСТКО привязана к игроку — всегда ровно на смещении от героя, без
	# сглаживания. Прежний плавный lerp давал отставание ~0.5 м во время бега,
	# которое «доезжало» вперёд после остановки — это и был неприятный дрейф камеры.
	cam.global_position = global_position + cam_offset * cam_zoom
	cam.look_at(global_position, Vector3.UP)
# Наклон тела по рельефу: на подъёме кролик задирает нос, на спуске — опускает,
# на косогоре кренится вбок. Высоту берём из террейна в точках спереди/сзади и
# слева/справа — это даёт ПЛАВНЫЙ наклон (без дёрганья по граням меша).
func _update_body_tilt(delta: float) -> void:
	var target_pitch: float = 0.0
	var target_roll: float = 0.0
	if is_on_floor() and terrain != null and terrain.has_method("height_at"):
		var yaw: float = model.rotation.y
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))     # куда смотрит кролик
		var rgt := Vector3(-cos(yaw), 0.0, sin(yaw))    # его право
		var probe: float = 0.9                          # база замера, метры
		var px: float = global_position.x
		var pz: float = global_position.z
		var h_f: float = terrain.height_at(px + fwd.x * probe, pz + fwd.z * probe)
		var h_b: float = terrain.height_at(px - fwd.x * probe, pz - fwd.z * probe)
		var h_r: float = terrain.height_at(px + rgt.x * probe, pz + rgt.z * probe)
		var h_l: float = terrain.height_at(px - rgt.x * probe, pz - rgt.z * probe)
		var lim: float = deg_to_rad(max_tilt_deg)
		# нос вверх на подъёме (h_f>h_b) => отрицательный поворот вокруг X
		target_pitch = clampf(-atan2(h_f - h_b, 2.0 * probe), -lim, lim)
		# крен: правый край выше (h_r>h_l) => отрицательный поворот вокруг Z.
		# Крен делаем деликатнее питча (0.6), иначе на косогоре кролика «перекручивает».
		target_roll = clampf(-atan2(h_r - h_l, 2.0 * probe) * 0.6, -lim, lim)
	model.rotation.x = lerp_angle(model.rotation.x, target_pitch, tilt_speed * delta)
	model.rotation.z = lerp_angle(model.rotation.z, target_roll, tilt_speed * delta)
func _enter_move() -> void:
	# Начали двигаться — прерываем покой/почёсывание/доигрывание и включаем бег.
	_is_moving = true
	_is_scratching = false
	_finishing_walk = false
	# По умолчанию обычная скорость; для авто-бега её перекроет _try_make_plan.
	if not _plan_pending:
		anim.speed_scale = 1.0
	if walk_anim != "" and anim.current_animation != walk_anim:
		anim.play(walk_anim)

# Когда движение прекратилось, не рвём анимацию прыжка на середине:
# она продолжает играть до конца текущего цикла, и лишь потом кролик садится.
func _begin_finish_walk() -> void:
	if walk_anim == "" or anim.current_animation != walk_anim:
		_enter_idle()
		return
	_finishing_walk = true
	_prev_walk_pos = anim.current_animation_position

func _update_finish_walk() -> void:
	# Цикл зациклен, поэтому конец цикла ловим по «перемотке» позиции в начало.
	var pos: float = anim.current_animation_position
	if pos < _prev_walk_pos:
		_finishing_walk = false
		_enter_idle()   # прыжок доигран — теперь спокойная стойка
	else:
		_prev_walk_pos = pos

func _update_idle(delta: float) -> void:
	# Пока стоим и НЕ чешемся — отсчитываем время до случайного почёсывания.
	if _is_scratching:
		return
	_scratch_timer -= delta
	if _scratch_timer <= 0.0:
		_start_scratch()

