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

var _ratings: Dictionary = {}        # skill_id -> float
var _series_done: Dictionary = {}    # skill_id -> int (для затухания K)

func _ready() -> void:
	load_state()

## Текущий рейтинг навыка (по умолчанию START_RATING).
func get_rating(skill_id: String) -> float:
	return float(_ratings.get(skill_id, START_RATING))

## Сколько серий по навыку уже пройдено (для затухания K и UI).
func series_done(skill_id: String) -> int:
	return int(_series_done.get(skill_id, 0))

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
	return {
		"changed": true, "skill_id": skill,
		"old": r_child, "new": r_new, "delta": r_new - r_child,
		"expected": e, "score": s, "k": k,
		"time_limit": time_limit_for_rating(r_new),
	}

# ── Сохранение/загрузка ──────────────────────────────────────────────
func save_state() -> void:
	var data := {"ratings": _ratings, "series": _series_done}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("GameState: не открыть %s для записи" % SAVE_PATH)
		return
	f.store_string(JSON.stringify(data))
	f.close()

func load_state() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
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

## Сброс в память (для тестов/новой игры). delete_file=true стирает и файл.
func reset(delete_file: bool = false) -> void:
	_ratings.clear()
	_series_done.clear()
	if delete_file and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
