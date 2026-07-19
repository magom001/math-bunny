extends Node
## Headless-проверка полного цикла строительства и входа в интерьер.

var _failed := false

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr("FAIL: ", message)

func _ready() -> void:
	_run()

func _run() -> void:
	var tree := get_tree()
	var root := tree.root
	GameState.set_save_path_for_tests("user://test_house_save.json")
	GameState.reset(true)
	await tree.process_frame

	var world_scene: PackedScene = load("res://scenes/world.tscn")
	var world := world_scene.instantiate()
	root.add_child(world)
	tree.current_scene = world
	for _frame in range(8):
		await tree.process_frame

	var house = world.get_node_or_null("House")
	var grove = world.get_node_or_null("Grove")
	_check(house != null, "House node exists")
	_check(grove != null and grove.reward_resource == "wood", "Grove supplies wood")
	if house == null:
		print("FAIL test_house (scene wiring)")
		tree.quit(1)
		return
	_check(house._model.find_child("ChimneyOpening", true, false) != null, "finished chimney has an opening")
	var smoke_mesh := house._smoke.draw_pass_1 as SphereMesh
	_check(
		smoke_mesh != null and smoke_mesh.material.vertex_color_use_as_albedo,
		"chimney smoke uses its transparency ramp"
	)

	house.animation_step_time = 0.0
	_check(GameState.house_stage() == 0, "house starts at stage 0")
	_check(house.visible_stage_name() == "Placeholder", "placeholder is visible initially")

	GameState.add("stone", 1)
	_check(not house.try_build(), "build fails when recipe is incomplete")
	_check(GameState.house_stage() == 0, "failed build keeps stage 0")
	_check(GameState.get_count("stone") == 1, "failed build spends nothing")

	for expected_stage in range(1, GameState.HOUSE_STAGES.size() + 1):
		var stage_def := GameState.next_house_stage()
		var recipe: Dictionary = stage_def.get("recipe", {})
		for resource in recipe:
			var missing := int(recipe[resource]) - GameState.get_count(resource)
			if missing > 0:
				GameState.add(resource, missing)
		_check(house.try_build(), "stage %d builds with exact recipe" % expected_stage)
		await tree.process_frame
		_check(GameState.house_stage() == expected_stage, "stage advanced to %d" % expected_stage)
		_check(house.visible_stage_name() == "Stage%d" % expected_stage, "Stage%d model is visible" % expected_stage)
		for resource in recipe:
			_check(GameState.get_count(resource) == 0, "stage %d spent all supplied %s" % [expected_stage, resource])

	_check(GameState.is_house_complete(), "house is complete after final stage")
	_check(not house.try_build(), "completed house cannot advance again")
	_check(house._smoke != null and house._smoke.emitting, "completed house emits chimney smoke")

	GameState.reset(false)
	GameState.load_state()
	await tree.process_frame
	_check(GameState.house_stage() == GameState.HOUSE_STAGES.size(), "house stage persisted")
	_check(house.visible_stage_name() == "Stage4", "loaded world shows completed model")

	SceneRouter.fade_time = 0.0
	_check(house.enter_house(), "completed house accepts enter action")
	var guard := 0
	while SceneRouter._busy and guard < 240:
		await tree.process_frame
		guard += 1
	var interior := tree.current_scene
	_check(interior != null and interior.name == "LivingRoom", "living room became current scene")
	_check(world.get_parent() == null, "world is retained outside tree while indoors")
	_check(interior.visible_room_name() == "LivingRoom", "living-room GLB root is visible")
	_check(interior._room_root.find_child("VaultPanel_*", true, false) != null, "living room has an arched vault")
	_check(interior.hotspot_count() == 3, "living room has outside, bedroom, and basement hotspots")
	_check(interior.furniture_placeholder_count() == 2, "living room exposes furniture placeholders")
	interior.turn_duration = 0.0
	interior.transition_delay = 0.0
	_check(interior.activate_hotspot("BedroomDoor"), "bedroom hotspot activates")
	guard = 0
	while (tree.current_scene == interior or SceneRouter._busy) and guard < 240:
		await tree.process_frame
		guard += 1
	var bedroom := tree.current_scene
	_check(bedroom != null and bedroom.name == "Bedroom", "bedroom scene opened")
	_check(bedroom.visible_room_name() == "Bedroom", "bedroom GLB root is visible")
	_check(bedroom._room_root.find_child("VaultPanel_*", true, false) != null, "bedroom has an arched vault")
	_check(bedroom.hotspot_count() == 1, "bedroom has one return door")
	_check(bedroom.furniture_placeholder_count() == 2, "bedroom exposes furniture placeholders")

	bedroom.turn_duration = 0.0
	bedroom.transition_delay = 0.0
	_check(bedroom.activate_hotspot("LivingDoor"), "bedroom returns to living room")
	guard = 0
	while (tree.current_scene == bedroom or SceneRouter._busy) and guard < 240:
		await tree.process_frame
		guard += 1
	var living_again := tree.current_scene
	_check(living_again != null and living_again.name == "LivingRoom", "living room restored from bedroom")

	living_again.turn_duration = 0.0
	living_again.transition_delay = 0.0
	_check(living_again.activate_hotspot("BasementStairs"), "basement hotspot activates")
	guard = 0
	while (tree.current_scene == living_again or SceneRouter._busy) and guard < 240:
		await tree.process_frame
		guard += 1
	var basement := tree.current_scene
	_check(basement != null and basement.name == "Basement", "basement scene opened")
	_check(basement.visible_room_name() == "Basement", "basement GLB root is visible")
	_check(basement._room_root.find_child("VaultPanel_*", true, false) != null, "basement has an arched vault")
	_check(basement.hotspot_count() == 1, "basement has one staircase")
	_check(basement.furniture_placeholder_count() == 2, "basement exposes furniture placeholders")

	basement.turn_duration = 0.0
	basement.transition_delay = 0.0
	_check(basement.activate_hotspot("LivingStairs"), "basement returns upstairs")
	guard = 0
	while (tree.current_scene == basement or SceneRouter._busy) and guard < 240:
		await tree.process_frame
		guard += 1
	var final_living := tree.current_scene
	_check(final_living != null and final_living.name == "LivingRoom", "living room restored from basement")

	final_living.turn_duration = 0.0
	final_living.transition_delay = 0.0
	_check(final_living.activate_hotspot("OutsideDoor"), "outside door activates")
	guard = 0
	while (tree.current_scene == final_living or SceneRouter._busy) and guard < 240:
		await tree.process_frame
		guard += 1
	_check(tree.current_scene == world, "return restores the same world instance")
	_check(GameState.is_house_complete(), "house remains complete after return")

	GameState.reset(true)
	GameState.debug_free_house_build = true
	for expected_stage in range(1, GameState.HOUSE_STAGES.size() + 1):
		_check(GameState.next_house_stage().get("recipe", {"unexpected": 1}).is_empty(),
			"debug stage %d has an empty recipe" % expected_stage)
		_check(house.try_build(), "debug stage %d builds without resources" % expected_stage)
		await tree.process_frame
	_check(GameState.is_house_complete(), "debug mode builds all stages for free")
	_check(GameState.inventory().is_empty(), "debug construction does not change inventory")
	GameState.debug_free_house_build = false
	GameState.reset(true)
	if _failed:
		print("FAIL test_house")
		tree.quit(1)
	else:
		print("OK test_house")
		tree.quit(0)
