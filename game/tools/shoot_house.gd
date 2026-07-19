extends SceneTree
## Оконный screenshot-helper для визуальной проверки blockout после импорта Godot.
## MODE=interior снимает комнату; иначе STAGE=0..4 снимает внешнюю стадию.

func _initialize() -> void:
	if OS.get_environment("MODE") == "interior":
		var room := OS.get_environment("ROOM")
		if room == "":
			room = "living_room"
		var interior: Node = load("res://scenes/interiors/%s.tscn" % room).instantiate()
		root.add_child(interior)
		_shoot_interior(interior)
	else:
		var world: Node = load("res://scenes/world.tscn").instantiate()
		root.add_child(world)
		_shoot_exterior(world)

func _shoot_exterior(world: Node) -> void:
	for _frame in range(30):
		await process_frame
	var house: Node3D = world.get_node("House")
	var player: Node3D = world.get_node("Player")
	var stage := clampi(int(OS.get_environment("STAGE")), 0, 4)
	house._apply_stage(stage)
	house.set_process(false)
	house._ui_root.visible = false

	var front := house.global_basis * Vector3(0, 0, 1)
	var side := house.global_basis * Vector3(1, 0, 0)
	player.global_position = house.global_position + front * 4.7 - side * 1.7 + Vector3.UP

	var camera := Camera3D.new()
	camera.fov = 42.0
	root.add_child(camera)
	camera.global_position = house.global_position + front * 12.0 + side * 7.0 + Vector3.UP * 6.7
	camera.look_at(house.global_position + Vector3.UP * 1.7, Vector3.UP)
	camera.current = true
	for _frame in range(12):
		await process_frame
	_save("/tmp/rabbit-house-stage-%d.png" % stage)
	quit()

func _shoot_interior(interior: Node) -> void:
	for _frame in range(20):
		await process_frame
	var camera: Camera3D = interior.get_node("Camera3D")
	camera.current = true
	for _frame in range(10):
		await process_frame
	_save("/tmp/rabbit-house-interior.png")
	quit()

func _save(default_path: String) -> void:
	var path := OS.get_environment("SHOT_PATH")
	if path == "":
		path = default_path
	var image := root.get_viewport().get_texture().get_image()
	var error := image.save_png(path)
	print("SHOOT_RESULT=", "ok" if error == OK else error, " ", path)
