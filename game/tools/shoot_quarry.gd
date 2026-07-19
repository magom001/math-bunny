extends SceneTree
# Сервисный рендер для проверки каменоломни и экрана мини-игры.
# MODE=world (по умолчанию): кролик у каменоломни, куб полупрозрачно пульсирует.
# MODE=minigame: экран мини-игры «Состав числа» (number bonds).
# Запуск ОКОННЫЙ (без --headless): SHOT_PATH=/tmp/x.png godot --path . -s res://tools/shoot_quarry.gd

func _initialize() -> void:
	var game_state := root.get_node_or_null("GameState")
	if game_state:
		game_state.set_save_path_for_tests("user://test_shoot_quarry_save.json")
		game_state.reset(true)
	var mode := OS.get_environment("MODE")
	if mode == "minigame":
		var s: Node = load("res://scenes/minigames/number_bonds.tscn").instantiate()
		root.add_child(s)
		_shoot_ui(s)
	else:
		var w: Node = load("res://scenes/world.tscn").instantiate()
		root.add_child(w)
		_shoot_world(w)

func _shoot_ui(s: Node) -> void:
	# _ready() сцены уже отработал к этому кадру → @onready заполнены, можно setup.
	await process_frame
	var cfg := {"target": 10, "series_length": 10, "options_count": 3,
		"addend_min": 1, "addend_max": 9, "seed": 4}
	# TIMED=1 → показать полоску-таймер (как на уровне с рейтингом выше порога).
	if OS.get_environment("TIMED") == "1":
		cfg["time_limit"] = 8.0
	if s.has_method("setup"):
		s.setup({"color": Color(0.12, 0.20, 0.22), "config": cfg})
	for _i in range(24):
		await process_frame
	# Подъесть ~40% времени, чтобы полоска была частично заполнена на скриншоте.
	if OS.get_environment("TIMED") == "1":
		s._process(3.2)
	# По желанию: показать состояние «верно» (зелёный слот + похвала).
	if OS.get_environment("PICK_CORRECT") == "1" and s.has_method("select_value"):
		s.select_value(s._answer)
		for _k in range(10):
			await process_frame
	_save("/tmp/minigame.png")
	quit()

func _shoot_world(w: Node) -> void:
	# Для дебаг-оверлея ELO: зададим пару рейтингов, чтобы было что показать.
	var gs := root.get_node_or_null("GameState")
	if gs:
		gs.apply_puzzle_result({"solved": true, "accuracy": 1.0, "speed_factor": 0.8,
			"skill_id": "bonds-to-10", "task_rating": 1000.0})
		gs.apply_puzzle_result({"solved": true, "accuracy": 0.9, "speed_factor": 0.7,
			"skill_id": "add-within-20", "task_rating": 1300.0})
		# И немного камня в инвентаре — чтобы HUD был наглядным.
		gs.add("stone", 4)
	var cam := Camera3D.new()
	cam.fov = 48.0
	root.add_child(cam)
	for _i in range(24):
		await process_frame
	var player: Node3D = w.get_node_or_null("Player")
	var quarry: Node3D = w.get_node_or_null("Quarry")
	if player and quarry:
		# Ставим кролика в зону «near» (пульс), но вне «enter» — без перехода.
		var q := quarry.global_position
		player.global_position = q + Vector3(2.7, 0.0, 2.7)   # ~3.8 м
	# Несколько кадров, чтобы пульс прозрачности «раскачался».
	for _j in range(18):
		await process_frame
	if quarry:
		var q := quarry.global_position
		cam.global_position = q + Vector3(5.5, 4.0, 5.5)
		cam.look_at(q, Vector3.UP)
		cam.current = true
	for _k in range(8):
		await process_frame
	_save("/tmp/quarry.png")
	quit()

func _save(default_path: String) -> void:
	var path := OS.get_environment("SHOT_PATH")
	if path == "":
		path = default_path
	var img := root.get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("SHOOT_RESULT=", "ok" if err == OK else err, " ", path)
