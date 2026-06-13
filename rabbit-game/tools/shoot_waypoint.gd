extends SceneTree
# Скриншот: ставим точку назначения за кубом и снимаем кадр в движении,
# чтобы был виден светящийся маркер и кролик на пути в обход.

func _initialize() -> void:
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	var player := world.get_node("Player")
	for i in range(30):
		await physics_frame
	player.global_position = Vector3(4, 1, 3)
	for i in range(3):
		await physics_frame
	player.set_destination(Vector3(4, 0, -10))
	for i in range(28):   # в пути, маркер виден
		await physics_frame
	for i in range(6):
		await process_frame
	var path := OS.get_environment("SHOT_PATH")
	if path == "":
		path = "/tmp/wp_shot.png"
	root.get_viewport().get_texture().get_image().save_png(path)
	print("SHOT_OK ", path)
	quit()
