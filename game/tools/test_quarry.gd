extends Node
## Headless-проверка цикла «каменоломня → мини-игра → возврат».
## Запускается как ОБЫЧНАЯ сцена (tools/test_quarry.tscn), чтобы автозагрузки
## (MinigameRegistry/SceneRouter) и переводы были доступны — при запуске через
## `-s` SceneTree-скрипт автозагрузки не инициализируются.
## Покрывает: реестр (случайный выбор + загрузка сцены), переводы (ru/en),
## пульс-материал каменоломни, срабатывание входа, переход экранов (мгновенный
## fade для детерминизма).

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
	GameState.set_save_path_for_tests("user://test_quarry_save.json")
	GameState.reset(true)

	# 1) Реестр: случайный выбор отдаёт валидную запись с загружаемой сценой.
	var ok_entries := true
	for _i in range(12):
		var def: Dictionary = MinigameRegistry.pick_random()
		if not def.has("scene_path") or not def.has("title_key") or load(def["scene_path"]) == null:
			ok_entries = false
			break
	_check(ok_entries, "registry pick_random returns loadable entries")

	# 2) Переводы: ключи дают разный текст в ru и en (локализация подключена).
	var prev_locale := TranslationServer.get_locale()
	TranslationServer.set_locale("ru")
	var fin_ru := TranslationServer.translate("MINIGAME_FINISH")
	TranslationServer.set_locale("en")
	var fin_en := TranslationServer.translate("MINIGAME_FINISH")
	_check(fin_ru == "Закончить", "ru translation of MINIGAME_FINISH (got '%s')" % fin_ru)
	_check(fin_en == "Finish", "en translation of MINIGAME_FINISH (got '%s')" % fin_en)

	# 3) Мир: грузим сцену, ждём готовности (бейк навигации, setup каменоломни).
	# Ждём кадр перед add_child: во время _ready узел ещё «занят» настройкой детей.
	await tree.process_frame
	var scn := load("res://scenes/world.tscn")
	var world: Node = scn.instantiate()
	root.add_child(world)
	tree.current_scene = world
	for _f in range(8):
		await tree.process_frame
	var quarry := world.get_node_or_null("Quarry")
	var player := world.get_node_or_null("Player")
	_check(quarry != null, "Quarry node exists")
	_check(player != null, "Player node exists")
	if quarry == null or player == null:
		print("FAIL test_quarry (scene wiring)"); tree.quit(1); return

	# Каменоломне назначен ПРОЗРАЧНЫЙ toon-материал, и она в группе no_toon.
	var mesh := quarry.get_node_or_null("MeshInstance3D")
	var mat: Material = mesh.get_surface_override_material(0) if mesh else null
	_check(mat is ShaderMaterial, "quarry has ShaderMaterial override")
	_check(quarry.is_in_group("no_toon"), "quarry excluded from toon pass")

	# 4) Пульс: кролик в зоне near, но вне enter → alpha пульсирует, вход НЕ сработал.
	var qpos: Vector3 = quarry.global_position
	player.global_position = qpos + Vector3(3.0, 0.0, 0.0)
	var amin := 1.0
	var amax := 0.0
	for _p in range(12):
		quarry._process(0.08)
		var a: float = (mat as ShaderMaterial).get_shader_parameter("alpha")
		amin = min(amin, a)
		amax = max(amax, a)
	_check(amax - amin > 0.1, "alpha pulses near quarry (min %.2f max %.2f)" % [amin, amax])
	_check(not quarry._consumed, "no enter trigger while only near")

	# 5) Далеко → alpha возвращается к 1.0 (непрозрачно), флаг входа сброшен.
	player.global_position = qpos + Vector3(12.0, 0.0, 0.0)
	quarry._process(0.08)
	_check(abs((mat as ShaderMaterial).get_shader_parameter("alpha") - 1.0) < 0.001, "opaque when far")

	# 6) Переход: мгновенный fade для детерминизма; кролик входит → мини-игра.
	#    Чистый инвентарь, чтобы проверить начисление награды каменоломни.
	GameState.reset(false)
	var stone_before: int = GameState.get_count("stone")
	SceneRouter.fade_time = 0.0
	player.global_position = qpos + Vector3(0.4, 0.0, 0.0)
	quarry._process(0.08)
	_check(quarry._consumed, "enter trigger fired")
	var guard := 0
	while SceneRouter._busy and guard < 240:
		await tree.process_frame
		guard += 1
	var cur := tree.current_scene
	_check(cur != null and cur.has_method("setup") and cur != world, "minigame is current scene")
	_check(world.get_parent() == null, "world removed from tree during minigame")

	# 7) Завершение: задача эмитит finished → SceneRouter САМ возвращает в мир и
	#    начисляет награду локации (камень) за ПРОЙДЕННУЮ серию.
	if cur.has_signal("finished"):
		cur.emit_signal("finished", {"solved": true, "accuracy": 1.0, "speed_factor": 1.0, "skill_id": "bonds-to-10", "task_rating": 1000.0})
	else:
		SceneRouter.return_to_world()
	guard = 0
	while SceneRouter._busy and guard < 240:
		await tree.process_frame
		guard += 1
	_check(tree.current_scene == world, "world restored after finished")
	var stone_after: int = GameState.get_count("stone")
	_check(stone_after == stone_before + quarry.reward_amount, "quarry granted stone on solved (%d -> %d, +%d)" % [stone_before, stone_after, quarry.reward_amount])

	TranslationServer.set_locale(prev_locale)
	print("DBG entries_ok=", ok_entries, " ru='", fin_ru, "' en='", fin_en,
		" alpha_min=", snappedf(amin, 0.01), " alpha_max=", snappedf(amax, 0.01),
		" stone=", stone_after)
	GameState.reset(true)
	if _failed:
		print("FAIL test_quarry"); tree.quit(1)
	else:
		print("OK test_quarry"); tree.quit(0)
