extends SceneTree
# Сервисный скрипт: открывает мир, ждёт несколько кадров и сохраняет
# скриншот в файл из переменной окружения SHOT_PATH. Нужен только для проверки.
# Запуск: SHOT_PATH=/tmp/x.png godot --path <проект> -s res://tools/shoot.gd

func _initialize() -> void:
	var scn := load("res://scenes/world.tscn")
	if scn == null:
		print("SHOOT_RESULT=ERROR: world.tscn not loaded")
		quit()
		return
	var world: Node = scn.instantiate()
	root.add_child(world)
	_run()

func _run() -> void:
	for i in range(50):
		await process_frame
	# диагностика: где что находится
	var world := root.get_child(root.get_child_count() - 1)
	var player := world.get_node_or_null("Player")
	if player:
		print("DBG player_pos=", player.global_position, " on_floor=", player.is_on_floor())
		var cam := player.get_node_or_null("Camera3D")
		if cam:
			print("DBG cam_pos=", cam.global_position, " current=", cam.current)
		var rab := player.get_node_or_null("Rabbit")
		if rab:
			print("DBG rabbit_pos=", rab.global_position)
	var path := OS.get_environment("SHOT_PATH")
	if path == "":
		path = "/tmp/rabbit_godot.png"
	var img := root.get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("SHOOT_RESULT=", "ok" if err == OK else err, " ", path)
	quit()
