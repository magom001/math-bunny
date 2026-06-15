extends SceneTree
# Проверка Diablo-камеры: игрок должен оставаться около центра экрана,
# пока бежит. Делаем 2 скриншота (старт и после бега) и печатаем
# экранную позицию игрока (доля от центра).

func _initialize() -> void:
	var scn := load("res://scenes/world.tscn")
	var world: Node = scn.instantiate()
	root.add_child(world)
	var player := world.get_node("Player")
	await _waitf(10)
	var cam: Camera3D = player.get_node("Camera3D")
	print("DBG has_script=", player.get_script() != null, " cam_null=", cam == null, " cam_current=", cam.current if cam else "n/a")
	var vp := root.get_viewport()
	var size := vp.get_visible_rect().size
	var s0 := cam.unproject_position(player.global_position)
	await _shoot("/tmp/diablo_start.png")

	Input.action_press("move_right")
	Input.action_press("move_forward")
	await _waitf(60)
	Input.action_release("move_right")
	Input.action_release("move_forward")
	await _waitf(10)
	var s1 := cam.unproject_position(player.global_position)
	await _shoot("/tmp/diablo_moved.png")

	# доля смещения от центра экрана (0 = идеально по центру)
	var off0 := (s0 - size * 0.5) / size
	var off1 := (s1 - size * 0.5) / size
	print("DBG screen_center_offset_start=", off0)
	print("DBG screen_center_offset_moved=", off1)
	print("DBG player_pos=", player.global_position, " cam_pos=", cam.global_position)
	quit()

func _shoot(path: String) -> void:
	for i in range(6):
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(path)

func _waitf(n: int) -> void:
	for i in range(n):
		await process_frame
