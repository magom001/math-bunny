extends Control
## Мини-игра «Состав числа» (number bonds), задача среза №1 «Сделай круглое».
## Тренирует состав числа: показываем цель T и одну часть A, ребёнок выбирает
## вторую часть (T − A) из вариантов. Верно → похвала и следующий пример; неверно
## → мягкая подсказка (видно, сколько не хватает), без наказания, можно пробовать
## снова. Серия из N примеров → emit finished(result).
##
## Контракт (см. дизайн-документ §3.1):
##   setup(config: Dictionary)            — параметры сложности;
##   signal finished(result: Dictionary)  — PuzzleResult по завершении серии.
## PuzzleResult = { solved, accuracy, speed_factor, skill_id }.
##
## Игра НЕ знает про награду/мир: SceneRouter ловит finished и возвращает в мир
## (а в будущем запишет result в GameState для ELO и начисления ресурса).

signal finished(result: Dictionary)

@onready var _bg: ColorRect = $Background
@onready var _progress: Label = $Margin/Root/TopBar/Progress
@onready var _stop: Button = $Margin/Root/TopBar/StopButton
@onready var _goal: Label = $Margin/Root/Center/Goal
@onready var _bond: Control = $Margin/Root/Center/BondView
@onready var _options: HBoxContainer = $Margin/Root/Center/Options
@onready var _feedback: Label = $Margin/Root/Center/Feedback

const SPEED_REF_SEC := 6.0   # ориентир времени на пример для speed_factor (1.0 = быстро)

# ── Конфиг сложности (build_config(rating) из реестра; здесь — значения) ──
var _skill_id: String = "bonds-to-10"
var _target: int = 10           # до какого числа дополняем
var _series_length: int = 5     # сколько примеров в серии
var _options_count: int = 3     # сколько вариантов ответа
var _addend_min: int = 1        # диапазон известной части A
var _addend_max: int = 9
var _feedback_delay: float = 0.9   # пауза после верного ответа
var _wrong_delay: float = 0.6      # сколько показываем неверный выбор до сброса
var _done_delay: float = 1.0       # пауза на «Молодец!» перед выходом

# ── Состояние серии ──
var _rng := RandomNumberGenerator.new()
var _index: int = 0               # номер текущего примера (0..series-1)
var _first_try_correct: int = 0   # решено с первой попытки
var _attempts_this: int = 0       # ошибок в текущем примере
var _examples_started: int = 0
var _solved_count: int = 0
var _total_solve_time: float = 0.0
var _example_t0: float = 0.0
var _addend: int = 0              # известная часть A
var _answer: int = 0             # искомая часть (T − A)
var _option_values: Array[int] = []
var _locked: bool = false         # ввод заблокирован (переход)
var _finished_emitted: bool = false

func _ready() -> void:
	_stop.pressed.connect(_on_stop)

## Применяем конфиг выбранной задачи и запускаем серию.
## Принимаем как «обёртку» из реестра (с ключом config), так и плоский конфиг.
func setup(config: Dictionary) -> void:
	if config.has("color"):
		_bg.color = config["color"]
	var c: Dictionary = config.get("config", config)
	_skill_id = c.get("skill_id", _skill_id)
	_target = int(c.get("target", _target))
	_series_length = maxi(1, int(c.get("series_length", _series_length)))
	_options_count = clampi(int(c.get("options_count", _options_count)), 2, 6)
	_addend_min = int(c.get("addend_min", 1))
	_addend_max = int(c.get("addend_max", maxi(1, _target - 1)))
	_feedback_delay = float(c.get("feedback_delay", _feedback_delay))
	_wrong_delay = float(c.get("wrong_delay", _wrong_delay))
	_done_delay = float(c.get("done_delay", _done_delay))
	if c.has("seed"):
		_rng.seed = int(c["seed"])
	else:
		_rng.randomize()
	_stop.text = tr("NB_STOP")
	_build_options()
	_start_series()

# Кнопки-варианты создаём по options_count (число задаётся сложностью).
func _build_options() -> void:
	for ch in _options.get_children():
		ch.queue_free()
	for i in range(_options_count):
		var b := Button.new()
		b.custom_minimum_size = Vector2(112, 100)
		b.add_theme_font_size_override("font_size", 40)
		b.pressed.connect(_on_option_pressed.bind(i))
		_options.add_child(b)

func _start_series() -> void:
	_index = 0
	_first_try_correct = 0
	_examples_started = 0
	_solved_count = 0
	_total_solve_time = 0.0
	_finished_emitted = false
	_next_example()

func _next_example() -> void:
	_attempts_this = 0
	_locked = false
	_addend = _rng.randi_range(_addend_min, _addend_max)
	_answer = _target - _addend
	_option_values = _make_options(_answer)
	_examples_started += 1
	_example_t0 = _now()
	_goal.text = tr("NB_MAKE") % _target
	_progress.text = tr("NB_PROGRESS") % [_index + 1, _series_length]
	_feedback.text = ""
	_bond.set_values(_target, _addend, "?", 0)
	_refresh_option_buttons()
	if _options.get_child_count() > 0:
		(_options.get_child(0) as Button).grab_focus()

# Набор вариантов: верный ответ + случайные дистракторы из [0..target] без повторов.
func _make_options(answer: int) -> Array[int]:
	var vals: Array[int] = [answer]
	var pool: Array[int] = []
	for v in range(0, _target + 1):
		if v != answer:
			pool.append(v)
	_shuffle(pool)
	for v in pool:
		if vals.size() >= _options_count:
			break
		vals.append(v)
	_shuffle(vals)
	return vals

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t

func _refresh_option_buttons() -> void:
	for i in range(_options.get_child_count()):
		var b := _options.get_child(i) as Button
		if i < _option_values.size():
			b.text = str(_option_values[i])
			b.disabled = false
			b.visible = true
		else:
			b.visible = false

func _on_option_pressed(i: int) -> void:
	if i < _option_values.size():
		select_value(_option_values[i])

## Обработать выбор значения (используется кнопками и headless-тестами).
func select_value(v: int) -> void:
	if _locked:
		return
	if v == _answer:
		_on_correct()
	else:
		_on_wrong(v)

func _on_correct() -> void:
	_locked = true
	if _attempts_this == 0:
		_first_try_correct += 1
	_solved_count += 1
	_total_solve_time += maxf(0.0, _now() - _example_t0)
	_bond.set_values(_target, _addend, str(_answer), 1)
	_feedback.modulate = Color(0.55, 0.9, 0.55)
	_feedback.text = tr("NB_CORRECT")
	_flash_bond()
	await get_tree().create_timer(_feedback_delay).timeout
	if is_inside_tree():
		_advance()

func _on_wrong(v: int) -> void:
	_attempts_this += 1
	_bond.set_values(_target, _addend, str(v), -1)
	_feedback.modulate = Color(0.96, 0.72, 0.5)
	_feedback.text = tr("NB_HINT") % _target   # «сколько не хватает до T?»
	await get_tree().create_timer(_wrong_delay).timeout
	# Не наказываем: возвращаем пустой слот, ввод остаётся открытым.
	if is_inside_tree() and not _locked:
		_bond.set_values(_target, _addend, "?", 0)

func _advance() -> void:
	_index += 1
	if _index >= _series_length:
		_feedback.modulate = Color(0.55, 0.9, 0.55)
		_feedback.text = tr("NB_DONE")
		await get_tree().create_timer(_done_delay).timeout
		_finish(true)
	else:
		_next_example()

func _on_stop() -> void:
	_finish(false)

# Считаем итог серии и отдаём PuzzleResult.
func _finish(solved: bool) -> void:
	if _finished_emitted:
		return
	_finished_emitted = true
	var denom: int = _series_length if solved else maxi(1, _examples_started)
	var accuracy: float = float(_first_try_correct) / float(maxi(1, denom))
	var speed: float = 1.0
	if _solved_count > 0:
		var avg: float = _total_solve_time / float(_solved_count)
		speed = clampf(SPEED_REF_SEC / maxf(0.5, avg), 0.0, 1.0)
	finished.emit({
		"solved": solved,
		"accuracy": clampf(accuracy, 0.0, 1.0),
		"speed_factor": speed,
		"skill_id": _skill_id,
	})

func _flash_bond() -> void:
	_bond.pivot_offset = _bond.size * 0.5
	var tw := create_tween()
	tw.tween_property(_bond, "scale", Vector2(1.08, 1.08), 0.12)
	tw.tween_property(_bond, "scale", Vector2(1.0, 1.0), 0.12)

func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0
