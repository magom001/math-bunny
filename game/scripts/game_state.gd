extends Node
## Состояние игры (autoload-синглтон `GameState`) — единый источник правды по
## прогрессу: рейтинги ELO по навыкам + сохранение на диск. Сюда стекаются
## результаты задач, отсюда берётся сложность (включая лимит времени на пример).
##
## АДАПТИВНАЯ СЛОЖНОСТЬ (дизайн §4): у ребёнка рейтинг R_child[skill], у задачи —
## «сложность-соперник» R_task. После пройденной серии:
##   E = 1 / (1 + 10^((R_task - R_child) / 400))     # ожидаемый успех
##   S = w_acc*accuracy + w_spd*speed_factor          # фактический успех (со скоростью)
##   R_child' = R_child + K * (S - E)
## K большой на старте (быстрая авто-калибровка), потом меньше (стабильность).
## Старт одинаковый для всех (без placement-теста) — подстройка только по метрикам.
##
## ТАЙМЕР НА ПРИМЕР выводится ИЗ рейтинга (time_limit_for): пока рейтинг низкий —
## таймера нет (самый лёгкий уровень); выше — время на пример сжимается, но не
## ниже пола (ребёнок физически не успеет нажать быстрее ~3–4 c). Таймер мягкий:
## влияет на speed_factor (а значит на ELO и на будущий лимит), НЕ на «провал».

const SAVE_PATH := "user://save.json"
var _save_path: String = SAVE_PATH

# ── ELO ──
const START_RATING := 1000.0
const RATING_MIN := 600.0
const RATING_MAX := 2400.0
const K_EARLY := 40.0          # коэффициент на старте (быстрая калибровка)
const K_LATE := 24.0           # после K_EARLY_SERIES серий (стабильность)
const K_EARLY_SERIES := 10
const W_ACCURACY := 0.7        # вес точности в итоговом успехе S
const W_SPEED := 0.3           # вес скорости в S

# ── Лимит времени из рейтинга (секунды) ──
const UNTIMED_BELOW := 1100.0  # рейтинг ≤ этого → таймера нет (лёгкий уровень)
const TIME_AT_START := 11.0    # время на пример сразу за порогом
const TIME_FLOOR := 4.0        # пол: ниже не опускаемся (меньше ~3 c нереально)
const R_AT_FLOOR := 1700.0     # рейтинг, при котором достигается пол

# ── Строительство дома ──
# Числа временные: достаточно короткие для проверки полного vertical slice.
const HOUSE_STAGES: Array[Dictionary] = [
	{"id": "foundation", "recipe": {"stone": 2}},
	{"id": "frame", "recipe": {"wood": 2}},
	{"id": "shell", "recipe": {"stone": 2, "wood": 3}},
	{"id": "finished", "recipe": {"stone": 2, "wood": 4}},
]

var _ratings: Dictionary = {}        # skill_id -> float
var _series_done: Dictionary = {}    # skill_id -> int (для затухания K)
var _inventory: Dictionary = {}      # res -> int (инвентарь: камень/дерево/…)
var _house_stage: int = 0            # 0 = ghost-площадка; 1..4 = построенные стадии
var debug_free_house_build: bool = (
	OS.is_debug_build() and OS.get_environment("MATH_BUNNY_FREE_BUILD") == "1"
)

## Эмитится при любом изменении рейтинга (для UI/дебаг-оверлея).
signal rating_changed(skill_id: String, new_rating: float)
## Эмитится при любом изменении инвентаря (для HUD).
signal inventory_changed(inventory: Dictionary)
## Эмитится после успешного строительства или загрузки сохранения.
signal house_stage_changed(stage: int)

# Дебаг-оверлей с текущим ELO (только в debug-сборке).
var _dbg_label: Label = null

func _ready() -> void:
	load_state()
	# Оверлей с ELO показываем ТОЛЬКО при дебаге (в релиз-экспорте его нет).
	if OS.is_debug_build():
		_make_debug_overlay()
		_refresh_debug_overlay()

## Текущий рейтинг навыка (по умолчанию START_RATING).
func get_rating(skill_id: String) -> float:
	return float(_ratings.get(skill_id, START_RATING))

## Сколько серий по навыку уже пройдено (для затухания K и UI).
func series_done(skill_id: String) -> int:
	return int(_series_done.get(skill_id, 0))

# ── Инвентарь (дизайн §5.1) ───────────────────────────────────
## Копия всего инвентаря (для HUD).
func inventory() -> Dictionary:
	return _inventory.duplicate()

## Сколько единиц ресурса.
func get_count(res: String) -> int:
	return int(_inventory.get(res, 0))

## Добавить n единиц ресурса (n<=0 игнорируется). Пишет и сохраняет.
func add(res: String, n: int) -> void:
	if res == "" or n <= 0:
		return
	_inventory[res] = get_count(res) + n
	save_state()
	inventory_changed.emit(inventory())

## Хватает ли по рецепту { res: amount, … }.
func has(recipe: Dictionary) -> bool:
	for res in recipe:
		if get_count(res) < int(recipe[res]):
			return false
	return true

## Списать по рецепту, если хватает (иначе ничего не меняем). Вернёт true при списании.
func spend(recipe: Dictionary) -> bool:
	if not has(recipe):
		return false
	_spend_unchecked(recipe)
	save_state()
	inventory_changed.emit(inventory())
	return true

func _spend_unchecked(recipe: Dictionary) -> void:
	for res in recipe:
		_inventory[res] = get_count(res) - int(recipe[res])

# ── Дом ─────────────────────────────────────────────────────────────
## Текущая построенная стадия: 0 = площадка, HOUSE_STAGES.size() = готов.
func house_stage() -> int:
	return _house_stage

func is_house_complete() -> bool:
	return _house_stage >= HOUSE_STAGES.size()

## Данные следующей стадии или пустой словарь, если дом готов.
func next_house_stage() -> Dictionary:
	if is_house_complete():
		return {}
	var stage_def: Dictionary = HOUSE_STAGES[_house_stage].duplicate(true)
	if debug_free_house_build:
		stage_def["recipe"] = {}
	return stage_def

## Атомарно списать рецепт и продвинуть дом на одну стадию.
func try_build_house_stage() -> bool:
	var stage_def := next_house_stage()
	if stage_def.is_empty():
		return false
	var recipe: Dictionary = stage_def["recipe"]
	if not has(recipe):
		return false
	_spend_unchecked(recipe)
	_house_stage += 1
	save_state()
	inventory_changed.emit(inventory())
	house_stage_changed.emit(_house_stage)
	return true

## Лимит времени на пример для навыка (0 = без таймера).
func time_limit_for(skill_id: String) -> float:
	return time_limit_for_rating(get_rating(skill_id))

## Чистая функция: рейтинг → лимит времени (сек). 0 = без таймера.
func time_limit_for_rating(r: float) -> float:
	if r <= UNTIMED_BELOW:
		return 0.0
	var frac: float = clampf((r - UNTIMED_BELOW) / (R_AT_FLOOR - UNTIMED_BELOW), 0.0, 1.0)
	return lerpf(TIME_AT_START, TIME_FLOOR, frac)

## Применить результат пройденной задачи (PuzzleResult) → обновить ELO и сохранить.
## Ожидает: { solved, accuracy, speed_factor, skill_id, task_rating? }.
## Возвращает сводку изменения (для UI/тестов). Рейтинг меняем ТОЛЬКО если серия
## пройдена (solved): бросившего на полпути не наказываем.
func apply_puzzle_result(result: Dictionary) -> Dictionary:
	var skill: String = result.get("skill_id", "")
	if skill == "" or not bool(result.get("solved", false)):
		return {"changed": false}
	var r_child: float = get_rating(skill)
	var r_task: float = float(result.get("task_rating", r_child))
	var acc: float = clampf(float(result.get("accuracy", 0.0)), 0.0, 1.0)
	var spd: float = clampf(float(result.get("speed_factor", 0.0)), 0.0, 1.0)
	var s: float = clampf(W_ACCURACY * acc + W_SPEED * spd, 0.0, 1.0)
	var e: float = 1.0 / (1.0 + pow(10.0, (r_task - r_child) / 400.0))
	var n: int = series_done(skill)
	var k: float = K_EARLY if n < K_EARLY_SERIES else K_LATE
	var r_new: float = clampf(r_child + k * (s - e), RATING_MIN, RATING_MAX)
	_ratings[skill] = r_new
	_series_done[skill] = n + 1
	save_state()
	rating_changed.emit(skill, r_new)
	_refresh_debug_overlay()
	return {
		"changed": true, "skill_id": skill,
		"old": r_child, "new": r_new, "delta": r_new - r_child,
		"expected": e, "score": s, "k": k,
		"time_limit": time_limit_for_rating(r_new),
	}

# ── Сохранение/загрузка ──────────────────────────────────────────────
func save_state() -> void:
	var data := {
		"ratings": _ratings,
		"series": _series_done,
		"inventory": _inventory,
		"house_stage": _house_stage,
	}
	var f := FileAccess.open(_save_path, FileAccess.WRITE)
	if f == null:
		push_warning("GameState: не открыть %s для записи" % _save_path)
		return
	f.store_string(JSON.stringify(data))
	f.close()

func load_state() -> void:
	if not FileAccess.file_exists(_save_path):
		return
	var f := FileAccess.open(_save_path, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	_ratings = d.get("ratings", {})
	_series_done = d.get("series", {})
	# Инвентарь: JSON возвращает числа float → приводим к int.
	_inventory = {}
	var inv: Dictionary = d.get("inventory", {})
	for res in inv:
		_inventory[res] = int(inv[res])
	_house_stage = clampi(int(d.get("house_stage", 0)), 0, HOUSE_STAGES.size())
	_refresh_debug_overlay()
	inventory_changed.emit(inventory())
	house_stage_changed.emit(_house_stage)

## Сброс в память (для тестов/новой игры). delete_file=true стирает и файл.
func reset(delete_file: bool = false) -> void:
	_ratings.clear()
	_series_done.clear()
	_inventory.clear()
	_house_stage = 0
	if delete_file and FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	_refresh_debug_overlay()
	inventory_changed.emit(inventory())
	house_stage_changed.emit(_house_stage)

## Изолирует headless-тесты от настоящего пользовательского сохранения.
func set_save_path_for_tests(path: String) -> void:
	if not path.begins_with("user://test_"):
		push_error("GameState: test save path must start with user://test_")
		return
	_save_path = path

# ── Дебаг-оверлей ELO ─────────────────────────────────────
# CanvasLayer-ребёнок автозагрузки → живёт поверх любой сцены (мир и мини-игра),
# не исчезает при переключении экранов SceneRouter. Не ловит клики (дебаг).
func _make_debug_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 200                      # поверх всего, вкл. fade роутера
	add_child(layer)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.offset_left = 8.0
	panel.offset_top = 8.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	_dbg_label = Label.new()
	_dbg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dbg_label.add_theme_font_size_override("font_size", 14)
	_dbg_label.add_theme_color_override("font_color", Color(0.6, 0.95, 0.6))
	panel.add_child(_dbg_label)

# Перестраиваем текст оверлея: по навыку — рейтинг, число серий и лимит времени.
func _refresh_debug_overlay() -> void:
	if _dbg_label == null:
		return
	var lines: PackedStringArray = ["ELO (debug)"]
	var skills: Array = _ratings.keys()
	skills.sort()
	if skills.is_empty():
		lines.append("  (no series yet)")
	for s in skills:
		var r: float = get_rating(s)
		var tl: float = time_limit_for_rating(r)
		var timer_txt: String = ("%.1fs" % tl) if tl > 0.0 else "off"
		lines.append("  %s: %d  (n=%d, t=%s)" % [s, roundi(r), series_done(s), timer_txt])
	_dbg_label.text = "\n".join(lines)
