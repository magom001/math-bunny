extends Node
## Headless-проверка GameState: ELO-обновление, вывод лимита времени из рейтинга,
## затухание K, границы рейтинга, сохранение/загрузка. Запуск как сцена
## (tools/test_game_state.tscn), чтобы autoload GameState был доступен.

var _failed := false
func _check(c: bool, m: String) -> void:
	if not c:
		_failed = true
		printerr("FAIL: ", m)

func _ready() -> void:
	_run()

func _run() -> void:
	var tree := get_tree()
	GameState.set_save_path_for_tests("user://test_game_state_save.json")
	GameState.reset(true)   # чистое состояние

	# ── 1) Лимит времени из рейтинга ──
	_check(GameState.time_limit_for_rating(900.0) == 0.0, "no timer well below threshold")
	_check(GameState.time_limit_for_rating(1100.0) == 0.0, "no timer at/below threshold")
	var t1101 := GameState.time_limit_for_rating(1101.0)
	_check(t1101 > 0.0 and t1101 <= GameState.TIME_AT_START + 0.001, "timer appears just above threshold (%.2f)" % t1101)
	var t1400 := GameState.time_limit_for_rating(1400.0)
	_check(t1400 > GameState.TIME_FLOOR and t1400 < GameState.TIME_AT_START, "mid rating between floor and start (%.2f)" % t1400)
	_check(abs(GameState.time_limit_for_rating(1700.0) - GameState.TIME_FLOOR) < 0.001, "floor reached at R_AT_FLOOR")
	_check(abs(GameState.time_limit_for_rating(2200.0) - GameState.TIME_FLOOR) < 0.001, "floor clamped above")
	# монотонно невозрастающая выше порога
	var prev := 999.0
	var mono := true
	for r in [1101.0, 1200.0, 1300.0, 1500.0, 1700.0, 2000.0]:
		var tt: float = GameState.time_limit_for_rating(r)
		if tt > prev + 0.0001:
			mono = false
		prev = tt
	_check(mono, "time limit monotonically non-increasing with rating")
	_check(t1400 >= GameState.TIME_FLOOR, "never below ~3s floor (got %.2f, floor %.1f)" % [t1400, GameState.TIME_FLOOR])

	# ── 2) ELO: победа поднимает, поражение опускает ──
	GameState.reset(true)
	var win := GameState.apply_puzzle_result({
		"solved": true, "accuracy": 1.0, "speed_factor": 1.0,
		"skill_id": "bonds-to-10", "task_rating": 1000.0})
	# E=0.5 при равных рейтингах, S=1.0, K=40 → +20
	_check(win.get("changed", false), "win applied")
	_check(abs(float(win["expected"]) - 0.5) < 0.001, "E=0.5 at equal ratings (%.3f)" % win["expected"])
	_check(abs(float(win["delta"]) - 20.0) < 0.5, "win delta ~+20 (got %.2f)" % win["delta"])
	_check(GameState.get_rating("bonds-to-10") > 1000.0, "rating rose after win")

	GameState.reset(true)
	var loss := GameState.apply_puzzle_result({
		"solved": true, "accuracy": 0.0, "speed_factor": 0.0,
		"skill_id": "bonds-to-10", "task_rating": 1000.0})
	_check(float(loss["delta"]) < 0.0, "loss lowers rating (%.2f)" % loss["delta"])
	_check(GameState.get_rating("bonds-to-10") < 1000.0, "rating fell after loss")

	# ── 3) «Стоп»/незавершённая серия рейтинг НЕ меняет ──
	GameState.reset(true)
	var before := GameState.get_rating("bonds-to-10")
	var stop := GameState.apply_puzzle_result({
		"solved": false, "accuracy": 0.0, "speed_factor": 0.0, "skill_id": "bonds-to-10"})
	_check(not stop.get("changed", true), "stop => no ELO change")
	_check(GameState.get_rating("bonds-to-10") == before, "rating unchanged on stop")

	# ── 4) Затухание K: первые серии K_EARLY, после порога K_LATE ──
	GameState.reset(true)
	var first := GameState.apply_puzzle_result({
		"solved": true, "accuracy": 1.0, "speed_factor": 1.0,
		"skill_id": "k-test", "task_rating": 1000.0})
	_check(abs(float(first["k"]) - GameState.K_EARLY) < 0.001, "early K used first")
	for _i in range(GameState.K_EARLY_SERIES):
		GameState.apply_puzzle_result({"solved": true, "accuracy": 0.5, "speed_factor": 0.5,
			"skill_id": "k-test", "task_rating": 1000.0})
	var late := GameState.apply_puzzle_result({
		"solved": true, "accuracy": 0.5, "speed_factor": 0.5,
		"skill_id": "k-test", "task_rating": 1000.0})
	_check(abs(float(late["k"]) - GameState.K_LATE) < 0.001, "late K after threshold (%.0f)" % late["k"])

	# ── 5) Границы рейтинга ──
	GameState.reset(true)
	for _i in range(80):
		GameState.apply_puzzle_result({"solved": true, "accuracy": 1.0, "speed_factor": 1.0,
			"skill_id": "hi", "task_rating": 2400.0})
	_check(GameState.get_rating("hi") <= GameState.RATING_MAX + 0.001, "rating clamped to max")
	for _i in range(80):
		GameState.apply_puzzle_result({"solved": true, "accuracy": 0.0, "speed_factor": 0.0,
			"skill_id": "lo", "task_rating": 600.0})
	_check(GameState.get_rating("lo") >= GameState.RATING_MIN - 0.001, "rating clamped to min")

	# ── 6) Сохранение/загрузка (round-trip через файл) ──
	GameState.reset(true)
	GameState.apply_puzzle_result({"solved": true, "accuracy": 1.0, "speed_factor": 1.0,
		"skill_id": "persist", "task_rating": 1000.0})
	var saved := GameState.get_rating("persist")
	GameState.reset(false)               # очистить ТОЛЬКО память (файл остался)
	GameState.load_state()               # перечитать с диска
	_check(abs(GameState.get_rating("persist") - saved) < 0.001, "rating persisted across save/load (%.2f vs %.2f)" % [GameState.get_rating("persist"), saved])
	GameState.reset(true)                # убрать тестовый файл

	# ── 6b) Инвентарь: add / get_count / has / spend ──
	GameState.reset(true)
	_check(GameState.get_count("stone") == 0, "inventory starts empty")
	GameState.add("stone", 3)
	GameState.add("stone", 2)
	_check(GameState.get_count("stone") == 5, "add accumulates (5)")
	GameState.add("stone", 0)            # 0/отрицательные игнорируются
	GameState.add("stone", -4)
	_check(GameState.get_count("stone") == 5, "add ignores non-positive")
	_check(GameState.has({"stone": 5}), "has() true when enough")
	_check(not GameState.has({"stone": 6}), "has() false when short")
	_check(not GameState.has({"stone": 2, "wood": 1}), "has() false if any missing")
	_check(not GameState.spend({"stone": 6}), "spend() fails when short")
	_check(GameState.get_count("stone") == 5, "spend() no-op on failure")
	_check(GameState.spend({"stone": 2}), "spend() succeeds when enough")
	_check(GameState.get_count("stone") == 3, "spend() subtracts (3)")
	# Сигнал inventory_changed эмитится на add.
	var inv_events := [0]
	var conn := func(_inv: Dictionary): inv_events[0] += 1
	GameState.inventory_changed.connect(conn)
	GameState.add("wood", 1)
	_check(inv_events[0] >= 1, "inventory_changed emitted on add")
	GameState.inventory_changed.disconnect(conn)
	# Персистентность инвентаря через файл.
	var stone_keep := GameState.get_count("stone")
	GameState.reset(false)
	GameState.load_state()
	_check(GameState.get_count("stone") == stone_keep, "inventory persisted (%d)" % GameState.get_count("stone"))
	GameState.reset(true)

	# ── 7) Дебаг-оверлей ELO (есть в debug-сборке, обновляется по рейтингу) ──
	if OS.is_debug_build():
		_check(GameState._dbg_label != null, "debug ELO overlay exists in debug build")
		GameState.apply_puzzle_result({"solved": true, "accuracy": 1.0, "speed_factor": 1.0,
			"skill_id": "overlay-test", "task_rating": 1000.0})
		var txt: String = GameState._dbg_label.text if GameState._dbg_label else ""
		_check(txt.find("overlay-test") != -1, "overlay shows skill after update")
		GameState.reset(true)

	print("DBG t1101=%.2f t1400=%.2f floor=%.1f win_delta=%.2f loss_delta=%.2f" % [t1101, t1400, GameState.TIME_FLOOR, float(win["delta"]), float(loss["delta"])])
	if _failed:
		print("FAIL test_game_state"); tree.quit(1)
	else:
		print("OK test_game_state"); tree.quit(0)
