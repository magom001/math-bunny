extends SceneTree
# Проверка click-to-move:
# 1) навигация запеклась (есть вершины),
# 2) путь от точки перед кубом к точке за кубом ОГИБАЕТ его (уходит вбок),
# 3) кролик реально добегает за куб (z уменьшается ниже -4),
# 4) по прибытии маркер гаснет.

func _initialize() -> void:
	var scn := load("res://scenes/world.tscn")
	var world: Node = scn.instantiate()
	root.add_child(world)
	var player := world.get_node("Player")
	var region: NavigationRegion3D = world.get_node("NavRegion")

	# ждём запекание + синхронизацию навигационного сервера
	for i in range(30):
		await physics_frame

	var navmesh_verts := region.navigation_mesh.get_vertices().size()

	# ставим кролика перед кубом (куб в (4,1,-4)), цель — прямо за кубом
	player.global_position = Vector3(4, 1, 2)
	for i in range(5):
		await physics_frame
	player.set_destination(Vector3(4, 0, -10))
	for i in range(12):
		await physics_frame

	var path: PackedVector3Array = player.agent.get_current_navigation_path()
	var max_x_dev := 0.0
	for p in path:
		max_x_dev = max(max_x_dev, abs(p.x - 4.0))

	var start_z: float = player.global_position.z
	# даём время добежать
	for i in range(400):
		await physics_frame
		if i % 80 == 0:
			print("DBG t", i, " pos=", player.global_position.snapped(Vector3(0.01,0.01,0.01)),
				" vel=", player.velocity.snapped(Vector3(0.01,0.01,0.01)),
				" floor=", player.is_on_floor(),
				" fin=", player.agent.is_navigation_finished(),
				" next=", player.agent.get_next_path_position().snapped(Vector3(0.01,0.01,0.01)))
	var end_z: float = player.global_position.z

	print("DBG navmesh_verts=", navmesh_verts)
	print("DBG path_points=", path.size(), " max_x_detour=", snappedf(max_x_dev, 0.01))
	print("DBG start_z=", snappedf(start_z, 0.01), " end_z=", snappedf(end_z, 0.01))
	print("DBG arrived_nav_active=", player._nav_active, " wp_visible=", player.waypoint.visible)
	quit()
