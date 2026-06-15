extends Node
## Headless-проверка мини-игры «Состав числа» (number bonds).
## Запускается как сцена (tools/test_number_bonds.tscn), чтобы переводы и
## (через реестр) пути сцен были доступны. Детерминизм — через config.seed и
## нулевые задержки (feedback/wrong/done = 0).
## Покрывает: валидность примеров (ответ = T − A, варианты содержат ответ, их
## число и диапазон), серию «всё верно» (accuracy 1.0, finished solved=true),
## серию с ошибкой (accuracy падает), кнопку «Стоп» (solved=false), запись в
## реестре и загрузку сцены.

var _failed := false
func _check(c: bool, m: String) -> void:
	if not c:
		_failed = true
		printerr("FAIL: ", m)

func _ready() -> void:
	_run()

func _run() -> void:
	var tree := get_tree()
	await tree.process_frame   # выйти из фазы _ready перед add_child

	# 0) Реестр: запись number_bonds существует и её сцена грузится.
	var def: Dictionary = MinigameRegistry.by_id("number_bonds_10")
	_check(not def.is_empty(), "registry has number_bonds_10")
	_check(def.get("scene_path", "") != "" and load(def["scene_path"]) != null, "scene loads")

	var packed: PackedScene = load("res://scenes/minigames/number_bonds.tscn")

	# 1) Валидность примеров + серия «всё верно» (target 10, серия 4).
	var acc_all := await _play(tree, packed, {
		"target": 10, "series_length": 4, "options_count": 3,
		"addend_min": 1, "addend_max": 9, "seed": 12345,
		"feedback_delay": 0.0, "wrong_delay": 0.0, "done_delay": 0.0,
	}, "all_correct")
	_check(acc_all.get("emitted", false), "finished emitted (all correct)")
	_check(acc_all.get("solved", false) == true, "solved true after full series")
	_check(abs(float(acc_all.get("accuracy", 0.0)) - 1.0) < 0.001, "accuracy 1.0 all-correct (got %s)" % acc_all.get("accuracy"))
	var sf: float = float(acc_all.get("speed_factor", -1.0))
	_check(sf >= 0.0 and sf <= 1.0, "speed_factor in [0,1] (got %s)" % sf)
	_check(acc_all.get("skill_id", "") == "bonds-to-10", "skill_id passed through")

	# 2) Серия с одной ошибкой на первом примере (target 10, серия 3).
	#    Первый пример решаем НЕВЕРНО, потом верно → не «с первой попытки».
	var acc_err := await _play(tree, packed, {
		"target": 10, "series_length": 3, "options_count": 3,
		"addend_min": 1, "addend_max": 9, "seed": 777,
		"feedback_delay": 0.0, "wrong_delay": 0.0, "done_delay": 0.0,
	}, "one_wrong")
	# 2 из 3 с первой попытки → accuracy ≈ 0.667
	_check(abs(float(acc_err.get("accuracy", 0.0)) - (2.0 / 3.0)) < 0.02, "accuracy ~0.667 with one wrong (got %s)" % acc_err.get("accuracy"))

	# 3) Кнопка «Стоп» на старте → finished solved=false.
	var stop_res := await _play(tree, packed, {
		"target": 10, "series_length": 5, "options_count": 3, "seed": 5,
		"feedback_delay": 0.0, "wrong_delay": 0.0, "done_delay": 0.0,
	}, "stop")
	_check(stop_res.get("emitted", false), "finished emitted on stop")
	_check(stop_res.get("solved", true) == false, "solved false on stop")

	# 4) Старшая сложность (target 20, дополнение до 20): ответы валидны.
	var g20: Node = packed.instantiate()
	tree.root.add_child(g20)
	g20.setup({"target": 20, "series_length": 5, "options_count": 4,
		"addend_min": 11, "addend_max": 19, "seed": 99,
		"feedback_delay": 0.0, "wrong_delay": 0.0, "done_delay": 0.0})
	await tree.process_frame
	_check(g20._answer == 20 - g20._addend, "target-20 complement correct")
	_check(g20._answer >= 0 and g20._answer <= 20, "target-20 answer in range")
	_check(g20._option_values.size() == 4, "target-20 options_count=4")
	g20.queue_free()

	# 5) Таймер (мягкий): без лимита — полоски нет; с лимитом — есть, истечение
	#    помечается, но НЕ блокирует ввод и НЕ перескакивает; speed примера = 0.
	var untimed: Node = packed.instantiate()
	tree.root.add_child(untimed)
	untimed.setup({"target": 10, "series_length": 1, "options_count": 3, "seed": 3,
		"feedback_delay": 0.0, "wrong_delay": 0.0, "done_delay": 0.0})  # без time_limit
	await tree.process_frame
	_check(not untimed._timer_bar.visible, "no timer bar when untimed")
	untimed.queue_free()

	var timed: Node = packed.instantiate()
	tree.root.add_child(timed)
	var timed_res := {"emitted": false}
	timed.finished.connect(func(r: Dictionary):
		timed_res["emitted"] = true
		timed_res.merge(r, true))
	timed.setup({"target": 10, "series_length": 1, "options_count": 3, "seed": 3,
		"time_limit": 5.0, "feedback_delay": 0.0, "wrong_delay": 0.0, "done_delay": 0.0})
	await tree.process_frame
	_check(timed._timer_bar.visible, "timer bar visible when timed")
	# Форсируем истечение времени и проверяем мягкость.
	timed._process(10.0)
	_check(timed._timed_out_this, "timed out after exceeding limit")
	_check(not timed._locked, "input NOT locked on timeout (soft)")
	_check(timed._index == 0, "no auto-advance on timeout (soft)")
	# Отвечаем верно ПОСЛЕ истечения → пример засчитан, но speed=0.
	timed.select_value(timed._answer)
	var tg := 0
	while not timed_res["emitted"] and tg < 120:
		await tree.process_frame
		tg += 1
	_check(timed_res.get("solved", false), "solved true after late-but-correct answer")
	_check(abs(float(timed_res.get("speed_factor", 1.0))) < 0.001, "speed 0 when answered after timeout (got %s)" % timed_res.get("speed_factor"))
	timed.queue_free()

	print("DBG acc_all=", acc_all, " acc_err.accuracy=", snappedf(float(acc_err.get("accuracy", 0)), 0.01),
		" stop_solved=", stop_res.get("solved"), " timed_speed=", timed_res.get("speed_factor"))
	if _failed:
		print("FAIL test_number_bonds"); tree.quit(1)
	else:
		print("OK test_number_bonds"); tree.quit(0)

# Проигрывает одну серию в режиме mode и возвращает пойманный PuzzleResult.
func _play(tree: SceneTree, packed: PackedScene, config: Dictionary, mode: String) -> Dictionary:
	var game: Node = packed.instantiate()
	tree.root.add_child(game)
	var caught := {"emitted": false}
	game.finished.connect(func(r: Dictionary):
		caught["emitted"] = true
		caught.merge(r, true))
	game.setup(config)
	await tree.process_frame

	if mode == "stop":
		game._on_stop()
	else:
		# Валидируем и решаем примеры до завершения серии.
		var safety := 0
		while not caught["emitted"] and safety < 200:
			safety += 1
			# Проверка валидности текущего примера.
			_check(game._answer == game._target - game._addend, "answer == target - addend")
			_check(game._option_values.has(game._answer), "options contain answer")
			_check(game._option_values.size() == game._options_count, "options count matches")
			var seen := {}
			var ok_range := true
			for v in game._option_values:
				seen[v] = true
				if v < 0 or v > game._target:
					ok_range = false
			_check(seen.size() == game._option_values.size(), "options distinct")
			_check(ok_range, "options within [0..target]")
			var before: int = game._index
			if mode == "one_wrong" and game._index == 0 and game._attempts_this == 0:
				# выбрать любой неверный вариант, затем верный
				var wrong: int = game._answer
				for v in game._option_values:
					if v != game._answer:
						wrong = v
						break
				game.select_value(wrong)
				await tree.process_frame
			game.select_value(game._answer)
			# дождаться перехода к следующему примеру или финиша
			var g := 0
			while game._index == before and not caught["emitted"] and g < 60:
				await tree.process_frame
				g += 1

	# дождаться эмита (на случай done_delay)
	var g2 := 0
	while not caught["emitted"] and g2 < 120:
		await tree.process_frame
		g2 += 1
	game.queue_free()
	await tree.process_frame
	return caught
