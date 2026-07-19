extends Node
# Проверка визуального прохода: воспроизводимость рельефа, спокойная амплитуда,
# впадина пруда и трава (есть, не под водой) + обход воды навигацией.
# Запускается как СЦЕНА (tools/test_world_visuals.tscn), чтобы автозагрузки
# (Palette/GameState/SceneRouter), на которые ссылается мир, были доступны —
# при запуске через `-s` SceneTree-скрипт autoload не инициализируются и сыпались
# «Identifier not found: SceneRouter/GameState».

var _failed := false
func _check(c: bool, m: String) -> void:
	if not c:
		_failed = true
		printerr("FAIL: ", m)

func _ready() -> void:
	_run()

func _run() -> void:
	var tree := get_tree()
	var root := tree.root
	await tree.process_frame   # выйти из фазы _ready перед add_child

	var scn := load("res://scenes/world.tscn")
	var w1: Node = scn.instantiate()
	root.add_child(w1)
	await tree.process_frame
	await tree.process_frame
	var t1 := w1.get_node("NavRegion/Terrain")
	var grass := w1.get_node("Grass")
	var forest := w1.get_node("NavRegion/Forest")

	# Воспроизводимость: второй экземпляр даёт ИДЕНТИЧНЫЙ рельеф.
	var w2: Node = scn.instantiate()
	root.add_child(w2)
	await tree.process_frame
	await tree.process_frame
	var t2 := w2.get_node("NavRegion/Terrain")
	var pts := [Vector2(0, 0), Vector2(5, -3), Vector2(-8, 6), Vector2(20, -15)]
	for p in pts:
		var h1: float = t1.height_at(p.x, p.y)
		var h2: float = t2.height_at(p.x, p.y)
		_check(abs(h1 - h2) < 1e-6, "height reproducible at %s (%f vs %f)" % [p, h1, h2])

	# Спокойнее: вдали от пруда |высота| не превышает амплитуду.
	var hf: float = t1.height_at(-22, -22)
	_check(abs(hf) <= float(t1.height) + 0.001, "calm hills |h|<=height, got %f" % hf)

	# Пруд: центр впадины ниже уровня воды.
	var hc: float = t1.height_at(t1.pond_center.x, t1.pond_center.y)
	_check(hc < float(t1.water_level), "pond carved below water (%f < %f)" % [hc, t1.water_level])

	# Трава: есть и не растёт под водой.
	var cnt: int = grass.multimesh.instance_count if grass.multimesh else 0
	_check(cnt >= 15000, "dense grass present, count=%d" % cnt)
	var underwater := 0
	var j := 0
	while j < cnt:
		var tr: Transform3D = grass.multimesh.get_instance_transform(j)
		if t1.is_underwater(tr.origin.x, tr.origin.z):
			underwater += 1
		j += 200
	_check(underwater == 0, "no grass underwater (found %d)" % underwater)

	# Лес: несколько силуэтов, стабильная расстановка и ни одного дерева в воде.
	var tree_count: int = forest.tree_count()
	_check(tree_count >= 20, "forest present, count=%d" % tree_count)
	for tree_position in forest.tree_positions():
		_check(
			not t1.is_underwater(tree_position.x, tree_position.z),
			"tree stays out of water at %s" % tree_position
		)
	var environment := w1.get_node("WorldEnvironment").environment as Environment
	_check(environment.adjustment_saturation > 1.0, "world uses tuned color grading")

	# Навигация обходит воду: строим реальный маршрут с запада на восток пруда
	# (прямая прошла бы через центр) и проверяем, что путь ОГИБАЕТ воду —
	# ни одна точка маршрута не подходит к центру пруда ближе ~0.6·радиуса.
	var nav := w1.get_node("NavRegion")
	var map: RID = nav.get_navigation_map()
	for _i in range(5):
		await tree.physics_frame
	var pc2 := Vector2(t1.pond_center.x, t1.pond_center.y)
	var from := Vector3(pc2.x - (t1.pond_radius + 4.0), 0.0, pc2.y)
	var to := Vector3(pc2.x + (t1.pond_radius + 4.0), 0.0, pc2.y)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, to, true)
	_check(path.size() >= 2, "path found across pond (%d pts)" % path.size())
	var min_center := 9999.0
	for pt in path:
		min_center = min(min_center, Vector2(pt.x - pc2.x, pt.z - pc2.y).length())
	_check(min_center > t1.pond_radius * 0.6, "route detours around water (min %.1f m from center)" % min_center)

	print("DBG grass_count=", cnt, " tree_count=", tree_count,
		" pond_center_h=", snappedf(hc, 0.01),
		" water=", t1.water_level, " far_h=", snappedf(hf, 0.01),
		" route_gap=", snappedf(min_center, 0.1), " path_pts=", path.size())
	if _failed:
		print("FAIL test_world_visuals"); tree.quit(1)
	else:
		print("OK test_world_visuals"); tree.quit(0)
