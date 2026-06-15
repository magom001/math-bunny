extends SceneTree
# Тест движения: автоматически "зажимает" клавишу вперёд и проверяет,
# что кролик сдвинулся и включил анимацию бега. Скриншот — в SHOT_PATH.

func _initialize() -> void:
	var scn := load("res://scenes/world.tscn")
	var world: Node = scn.instantiate()
	root.add_child(world)
	_run(world)

func _run(world: Node) -> void:
	var player := world.get_node("Player")
	for i in range(5):
		await process_frame
	var start_pos: Vector3 = player.global_position
	Input.action_press("move_forward")
	# держим дольше длины анимации (~0.83с), чтобы проверить непрерывный бег
	for i in range(150):
		await process_frame
	var mid_playing: bool = player.anim.is_playing()
	var mid_anim: String = player.anim.current_animation
	Input.action_release("move_forward")
	var end_pos: Vector3 = player.global_position
	var moved := start_pos.distance_to(end_pos)
	print("DBG moved=", moved, " delta=", end_pos - start_pos)
	print("DBG still_playing=", mid_playing, " anim=", mid_anim)
	print("DBG walk_loop=", player.anim.get_animation(player.walk_anim).loop_mode)
	var path := OS.get_environment("SHOT_PATH")
	if path == "":
		path = "/tmp/rabbit_move.png"
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SHOOT_RESULT=ok ", path)
	quit()
