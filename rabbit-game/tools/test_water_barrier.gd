extends SceneTree
# Физическая проверка ограды пруда: ставим кролика у берега и «толкаем» его
# в сторону воды ~3 сек. Барьер должен не пустить — кролик остаётся снаружи
# радиуса пруда и НЕ опускается ниже уровня воды. Запуск WINDOWED (физика
# CharacterBody3D не тикает под --headless со SceneTree-скриптом).

var _failed := false
func _check(c: bool, m: String) -> void:
	if not c:
		_failed = true
		printerr("FAIL: ", m)

func _initialize() -> void:
	_run()

func _run() -> void:
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	var t := world.get_node("NavRegion/Terrain")
	var player := world.get_node("Player")
	for i in range(20):
		await physics_frame

	# Ставим кролика на берег по −X от центра пруда, лицом к воде.
	var pc: Vector2 = t.pond_center
	var start := Vector3(pc.x - (t.pond_radius + 3.0), 0.0, pc.y)
	start.y = t.height_at(start.x, start.z) + 1.0
	player.global_position = start
	for i in range(10):
		await physics_frame

	# Толкаем в +X (к центру пруда) ~3 секунды.
	Input.action_press("move_right")
	var min_dist := 9999.0
	var min_y := 9999.0
	for i in range(180):
		await physics_frame
		var d := Vector2(player.global_position.x - pc.x, player.global_position.z - pc.y).length()
		min_dist = min(min_dist, d)
		min_y = min(min_y, player.global_position.y)
	Input.action_release("move_right")

	# Кролик не должен заехать внутрь радиуса пруда и опуститься под воду.
	_check(min_dist >= t.pond_radius - 0.3, "rabbit kept outside pond (min dist %.2f >= %.2f)" % [min_dist, t.pond_radius])
	_check(min_y > t.water_level, "rabbit stayed above water (min_y %.2f > %.2f)" % [min_y, t.water_level])
	print("DBG min_dist=", snappedf(min_dist, 0.01), " pond_r=", t.pond_radius, " min_y=", snappedf(min_y, 0.01), " water=", t.water_level)

	if _failed:
		print("FAIL test_water_barrier"); quit(1)
	else:
		print("OK test_water_barrier"); quit(0)
