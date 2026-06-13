extends SceneTree
# Проверка покоя: кролик стоит спокойно, чешет нос только по случайному
# таймеру (одноразово), затем возвращается в нейтральную позу.

func _initialize() -> void:
	var scn := load("res://scenes/world.tscn")
	var world: Node = scn.instantiate()
	root.add_child(world)
	var player := world.get_node("Player")
	await process_frame
	# ускоряем случайность для теста: ровно 0.5с до почёсывания
	player.idle_scratch_min = 0.5
	player.idle_scratch_max = 0.5
	player._reset_scratch_timer()

	await _waitf(5)   # сразу после остановки
	var start_playing: bool = player.anim.is_playing()
	var start_scratch: bool = player._is_scratching
	var loop_mode: int = player.anim.get_animation(player.scratch_anim).loop_mode

	await _waitf(55)  # ~0.9с — таймер должен сработать
	var trig_scratch: bool = player._is_scratching
	var trig_anim: String = player.anim.current_animation
	var trig_playing: bool = player.anim.is_playing()

	# форсируем конец почёсывания
	var slen: float = player.anim.get_animation(player.scratch_anim).length
	player.anim.seek(slen - 0.02, true)
	await _waitf(12)
	var after_scratch: bool = player._is_scratching
	var after_playing: bool = player.anim.is_playing()

	print("DBG neutral_at_stop: playing=", start_playing, " scratching=", start_scratch, " scratch_loop=", loop_mode)
	print("DBG triggered: scratching=", trig_scratch, " anim=", trig_anim, " playing=", trig_playing)
	print("DBG after_finish: scratching=", after_scratch, " playing=", after_playing)
	quit()

func _waitf(n: int) -> void:
	for i in range(n):
		await process_frame
