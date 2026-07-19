extends Node3D
## Строительный участок: показывает сохранённую стадию, списывает рецепт и
## проигрывает короткую мультяшную сборку. Готовый дом открывает интерьер.

signal construction_finished(stage: int)

const STAGE_NAMES := ["Placeholder", "Stage1", "Stage2", "Stage3", "Stage4"]
const ROOM_NAMES := ["LivingRoom", "Bedroom", "Basement"]
const INTERIOR_SCENE := "res://scenes/interiors/living_room.tscn"

@export var near_radius: float = 7.0
@export var animation_step_time: float = 0.09

var _player: Node3D = null
var _stage_roots: Dictionary = {}
var _building: bool = false
var _ui_root: MarginContainer
var _progress_label: Label
var _cost_label: Label
var _action_button: Button
var _smoke: GPUParticles3D

@onready var _model: Node3D = $Model

func _ready() -> void:
	add_to_group("no_toon")
	_cache_stage_roots()
	_build_chimney_smoke()
	_build_ui()
	_apply_stage(GameState.house_stage())
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.house_stage_changed.connect(_on_house_stage_changed)
	_refresh_ui()

func setup(player: Node3D) -> void:
	_player = player

func _process(_delta: float) -> void:
	if _player == null:
		_ui_root.visible = false
		return
	var offset := _player.global_position - global_position
	var near := Vector2(offset.x, offset.z).length() <= near_radius
	if _ui_root.visible != near:
		_ui_root.visible = near
		if near:
			_refresh_ui()

func try_build() -> bool:
	if _building or GameState.is_house_complete():
		return false
	_building = true
	var previous_stage := GameState.house_stage()
	if not GameState.try_build_house_stage():
		_building = false
		_refresh_ui()
		return false
	_refresh_ui()
	_animate_stage(previous_stage, GameState.house_stage())
	return true

func enter_house() -> bool:
	if not GameState.is_house_complete() or _building:
		return false
	SceneRouter.go_to_location(INTERIOR_SCENE)
	return true

func visible_stage_name() -> String:
	for stage_name in STAGE_NAMES:
		var root: Node3D = _stage_roots.get(stage_name)
		if root != null and root.visible:
			return stage_name
	return ""

func _cache_stage_roots() -> void:
	for stage_name in STAGE_NAMES:
		var root := _model.find_child(stage_name, true, false) as Node3D
		if root == null:
			push_error("RabbitHouse: GLB root '%s' not found" % stage_name)
			continue
		_stage_roots[stage_name] = root
	for room_name in ROOM_NAMES:
		var room := _model.find_child(room_name, true, false) as Node3D
		if room:
			room.visible = false

func _apply_stage(stage: int) -> void:
	var safe_stage := clampi(stage, 0, STAGE_NAMES.size() - 1)
	for stage_name in STAGE_NAMES:
		var root: Node3D = _stage_roots.get(stage_name)
		if root:
			root.visible = stage_name == STAGE_NAMES[safe_stage]
	_update_smoke(safe_stage)

func _animate_stage(previous_stage: int, new_stage: int) -> void:
	if animation_step_time <= 0.0:
		_apply_stage(new_stage)
		_building = false
		_refresh_ui()
		construction_finished.emit(new_stage)
		return

	_spawn_dust()
	_play_knock()
	var previous_root: Node3D = _stage_roots.get(STAGE_NAMES[previous_stage])
	var next_root: Node3D = _stage_roots.get(STAGE_NAMES[new_stage])
	if previous_root:
		previous_root.visible = false
	if next_root == null:
		_apply_stage(new_stage)
		_building = false
		_refresh_ui()
		construction_finished.emit(new_stage)
		return

	next_root.visible = true
	var visuals: Array[Node3D] = []
	_collect_visuals(next_root, visuals)
	var original_scales: Array[Vector3] = []
	for visual in visuals:
		original_scales.append(visual.scale)
		visual.scale = visual.scale * 0.01

	const BATCH_SIZE := 6
	for batch_start in range(0, visuals.size(), BATCH_SIZE):
		_play_knock()
		var batch_end := mini(batch_start + BATCH_SIZE, visuals.size())
		for index in range(batch_start, batch_end):
			var tween := create_tween()
			tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(visuals[index], "scale", original_scales[index], animation_step_time * 2.2)
		await get_tree().create_timer(animation_step_time).timeout

	for index in range(visuals.size()):
		visuals[index].scale = original_scales[index]
	_update_smoke(new_stage)
	_building = false
	_refresh_ui()
	construction_finished.emit(new_stage)

func _collect_visuals(node: Node, output: Array[Node3D]) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			output.append(child as Node3D)
		_collect_visuals(child, output)

func _spawn_dust() -> void:
	for index in range(7):
		var puff := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.32
		sphere.height = 0.64
		sphere.radial_segments = 8
		sphere.rings = 4
		puff.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.72, 0.57, 0.39, 0.72)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material_override = mat
		var angle := TAU * float(index) / 7.0
		puff.position = Vector3(cos(angle) * 3.0, 0.25, sin(angle) * 2.5)
		puff.scale = Vector3.ONE * 0.15
		add_child(puff)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(puff, "position:y", 1.45 + 0.12 * index, 0.55)
		tween.tween_property(puff, "scale", Vector3.ONE * (0.8 + 0.06 * index), 0.42)
		tween.chain().tween_callback(puff.queue_free)

func _play_knock() -> void:
	var audio := AudioStreamPlayer.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = 0.18
	audio.stream = stream
	add_child(audio)
	audio.play()
	var playback := audio.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback:
		var frames := PackedVector2Array()
		for index in range(2600):
			var time := float(index) / stream.mix_rate
			var envelope := exp(-28.0 * time)
			var sample := (sin(TAU * 135.0 * time) + 0.35 * sin(TAU * 310.0 * time)) * envelope * 0.18
			frames.append(Vector2(sample, sample))
		playback.push_buffer(frames)
	var tween := create_tween()
	tween.tween_interval(0.22)
	tween.tween_callback(audio.queue_free)

func _build_chimney_smoke() -> void:
	_smoke = GPUParticles3D.new()
	_smoke.name = "ChimneySmoke"
	_smoke.position = Vector3(2.15, 3.96, -0.42)
	_smoke.amount = 12
	_smoke.lifetime = 4.2
	_smoke.preprocess = 4.2
	_smoke.randomness = 0.55
	_smoke.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 6, 4))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.14
	process.direction = Vector3(0, 1, 0)
	process.spread = 14.0
	process.initial_velocity_min = 0.28
	process.initial_velocity_max = 0.48
	process.gravity = Vector3(0.06, 0.08, 0.02)
	process.scale_min = 0.18
	process.scale_max = 0.38
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.20, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.72, 0.75, 0.77, 0.0),
		Color(0.72, 0.75, 0.77, 0.24),
		Color(0.78, 0.80, 0.82, 0.0),
	])
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	process.color_ramp = ramp
	_smoke.process_material = process

	var puff := SphereMesh.new()
	puff.radius = 0.28
	puff.height = 0.56
	puff.radial_segments = 8
	puff.rings = 4
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	puff.material = material
	_smoke.draw_pass_1 = puff
	add_child(_smoke)

func _update_smoke(stage: int) -> void:
	if _smoke:
		_smoke.emitting = stage >= STAGE_NAMES.size() - 1

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 55
	add_child(layer)

	_ui_root = MarginContainer.new()
	_ui_root.anchor_left = 0.5
	_ui_root.anchor_top = 1.0
	_ui_root.anchor_right = 0.5
	_ui_root.anchor_bottom = 1.0
	_ui_root.offset_left = -280.0
	_ui_root.offset_top = -205.0
	_ui_root.offset_right = 280.0
	_ui_root.offset_bottom = -24.0
	_ui_root.visible = false
	layer.add_child(_ui_root)

	var panel := PanelContainer.new()
	_ui_root.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	var title := Label.new()
	title.text = tr("HOUSE_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	content.add_child(title)

	_progress_label = Label.new()
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_progress_label)

	_cost_label = Label.new()
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_label.add_theme_color_override("font_color", Palette.SUN)
	content.add_child(_cost_label)

	_action_button = Button.new()
	_action_button.pressed.connect(_on_action_pressed)
	content.add_child(_action_button)

func _refresh_ui() -> void:
	if _progress_label == null:
		return
	var stage := GameState.house_stage()
	_progress_label.text = tr("HOUSE_STAGE_PROGRESS") % [stage, GameState.HOUSE_STAGES.size()]
	if GameState.is_house_complete():
		_cost_label.text = tr("HOUSE_READY")
		_action_button.text = tr("HOUSE_ENTER")
		_action_button.disabled = _building
		return

	var stage_def := GameState.next_house_stage()
	var recipe: Dictionary = stage_def.get("recipe", {})
	if GameState.debug_free_house_build:
		_cost_label.text = tr("HOUSE_DEBUG_FREE")
		_action_button.text = tr("HOUSE_BUILD")
		_action_button.disabled = _building
		return
	var parts := PackedStringArray()
	for resource in recipe:
		var key := "INV_STONE" if resource == "stone" else "INV_WOOD"
		parts.append("%s %d/%d" % [tr(key), GameState.get_count(resource), int(recipe[resource])])
	_cost_label.text = "  ·  ".join(parts)
	_action_button.text = tr("HOUSE_BUILD")
	_action_button.disabled = _building or not GameState.has(recipe)

func _on_action_pressed() -> void:
	if GameState.is_house_complete():
		enter_house()
	else:
		try_build()

func _on_inventory_changed(_inventory: Dictionary) -> void:
	_refresh_ui()

func _on_house_stage_changed(stage: int) -> void:
	if not _building:
		_apply_stage(stage)
	_refresh_ui()
