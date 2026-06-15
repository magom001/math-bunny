extends SceneTree
# Сервисный скрипт: загружает модель кролика и печатает дерево узлов
# и список анимаций — чтобы знать точные имена для кода.
# Запуск: godot --headless --path <проект> -s res://tools/inspect.gd

func _walk(node: Node, depth: int, out: Array) -> void:
	out.append("  ".repeat(depth) + node.name + "  [" + node.get_class() + "]")
	if node is AnimationPlayer:
		out.append("  ".repeat(depth) + "  ANIMS: " + str(node.get_animation_list()))
	for c in node.get_children():
		_walk(c, depth + 1, out)

func _initialize() -> void:
	var packed := load("res://assets/rabbit.glb")
	if packed == null:
		print("INSPECT_RESULT=ERROR: glb not imported yet")
		quit()
		return
	var inst: Node = packed.instantiate()
	var out: Array = []
	_walk(inst, 0, out)
	# габариты через AABB видимого меша
	for m in _find_all(inst, "MeshInstance3D"):
		var aabb: AABB = m.get_aabb()
		out.append("AABB " + m.name + " size=" + str(aabb.size) + " pos=" + str(aabb.position))
	print("INSPECT_BEGIN")
	for line in out:
		print(line)
	print("INSPECT_END")
	quit()

func _find_all(node: Node, cls: String, acc: Array = []) -> Array:
	if node.get_class() == cls:
		acc.append(node)
	for c in node.get_children():
		_find_all(c, cls, acc)
	return acc
