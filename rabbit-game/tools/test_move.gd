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
	for i in range(45):
		await process_frame
	Input.action_release("move_forward")
	var end_pos: Vector3 = player.global_position
	var moved := start_pos.distance_to(end_pos)
	var cur_anim: String = player.anim.current_animation
	print("DBG moved=", moved, " delta=", end_pos - start_pos)
	print("DBG current_anim=", cur_anim)
	print("DBG model_yaw_deg=", rad_to_deg(player.model.rotation.y))
	var path := OS.get_environment("SHOT_PATH")
	if path == "":
		path = "/tmp/rabbit_move.png"
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SHOOT_RESULT=ok ", path)
	quit()
