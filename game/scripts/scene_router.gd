extends Node
## Переключение экранов «мир ⇄ мини-игра» (autoload-синглтон `SceneRouter`).
## Делает ПЛАВНЫЙ переход через затемнение (fade) и сохраняет инстанс мира в
## памяти, поэтому при возврате состояние мира (позиция кролика, навигация)
## не теряется и не пересчитывается заново.
##
## Поток:
##   каменоломня → go_to_minigame() → fade out → мир убираем из дерева (но держим
##   ссылку) → грузим случайную мини-игру → setup(config) → fade in.
##   кнопка «Закончить» → return_to_world() → fade out → мини-игру удаляем →
##   мир возвращаем в дерево → fade in.

@export var fade_time: float = 0.35

var _overlay: CanvasLayer
var _fade: ColorRect
var _world: Node = null        # сохранённый инстанс мира, пока идёт мини-игра
var _minigame: Node = null     # текущая мини-игра
var _location: Node = null     # отдельная локация (например, интерьер дома)
var _busy: bool = false        # идёт переход — игнорируем повторные вызовы
var _pending_reward: Dictionary = {}   # награда локации за пройденную серию

func _ready() -> void:
	# Полноэкранная чёрная «шторка» поверх всего (высокий слой). Прозрачна, пока
	# не идёт переход; клики сквозь неё не блокируем без надобности.
	_overlay = CanvasLayer.new()
	_overlay.layer = 128
	add_child(_overlay)
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_fade)

## Запуск СЛУЧАЙНОЙ мини-игры из реестра.
## reward — награда локации { resource, amount }, начисляется при пройденной серии.
func go_to_minigame(reward: Dictionary = {}) -> void:
	if _busy or _minigame != null or _location != null:
		return
	var def: Dictionary = MinigameRegistry.pick_random()
	if def.is_empty():
		push_warning("SceneRouter: реестр мини-игр пуст")
		return
	_pending_reward = reward.duplicate()
	await _go_to_minigame_def(def)

func _go_to_minigame_def(def: Dictionary) -> void:
	var packed: PackedScene = load(def.get("scene_path", ""))
	if packed == null:
		push_error("SceneRouter: не загрузить сцену мини-игры")
		return
	_busy = true
	await _fade_to(1.0)
	# Убираем мир из дерева, НЕ удаляя (сохраняем состояние).
	_world = get_tree().current_scene
	if _world:
		get_tree().root.remove_child(_world)
	_minigame = packed.instantiate()
	get_tree().root.add_child(_minigame)   # add_child вызовет _ready() мини-игры
	get_tree().current_scene = _minigame
	# Сложность из прогресса: лимит времени на пример выводим из рейтинга игрока
	# по навыку задачи (низкий рейтинг → без таймера; выше → время сжимается).
	var cfg: Dictionary = def.get("config", {})
	if cfg.has("skill_id"):
		cfg["time_limit"] = GameState.time_limit_for(cfg["skill_id"])
		def["config"] = cfg
	# Контракт задачи: если у сцены есть сигнал finished(result) — ловим его и сами
	# возвращаемся в мир, передав результат в GameState (ELO).
	if _minigame.has_signal("finished"):
		_minigame.finished.connect(_on_minigame_finished, CONNECT_ONE_SHOT)
	if _minigame.has_method("setup"):
		_minigame.setup(def)
	await _fade_to(0.0)
	_busy = false

## Переход из мира в отдельную локацию с сохранением инстанса мира в памяти.
func go_to_location(scene_path: String) -> void:
	if _busy or _minigame != null or _location != null:
		return
	var packed: PackedScene = load(scene_path)
	if packed == null:
		push_error("SceneRouter: не загрузить локацию %s" % scene_path)
		return
	_busy = true
	await _fade_to(1.0)
	_world = get_tree().current_scene
	if _world:
		get_tree().root.remove_child(_world)
	_location = packed.instantiate()
	get_tree().root.add_child(_location)
	get_tree().current_scene = _location
	await _fade_to(0.0)
	_busy = false

## Смена одной внутренней локации на другую без восстановления мира между ними.
func switch_location(scene_path: String) -> void:
	if _busy or _world == null or _location == null:
		return
	var packed: PackedScene = load(scene_path)
	if packed == null:
		push_error("SceneRouter: не загрузить локацию %s" % scene_path)
		return
	_busy = true
	await _fade_to(1.0)
	var previous := _location
	_location = packed.instantiate()
	if previous:
		get_tree().root.remove_child(previous)
		previous.queue_free()
	get_tree().root.add_child(_location)
	get_tree().current_scene = _location
	await _fade_to(0.0)
	_busy = false

# Задача завершилась (серия пройдена или нажат «Стоп») → обновляем ELO/инвентарь и в мир.
func _on_minigame_finished(result: Dictionary) -> void:
	# Обновляем рейтинг игрока по навыку (меняется только при solved). Это же
	# двигает лимит времени для следующего захода.
	GameState.apply_puzzle_result(result)
	# Награда локации (дизайн §5.2): ТОЛЬКО за пройденную серию начисляем
	# ресурс в инвентарь. Бросивший через «Стоп» награды не получает.
	if bool(result.get("solved", false)) and not _pending_reward.is_empty():
		var res: String = _pending_reward.get("resource", "")
		var amount: int = int(_pending_reward.get("amount", 0))
		GameState.add(res, amount)
	_pending_reward = {}
	return_to_world()

## Возврат из мини-игры в сохранённый мир.
func return_to_world() -> void:
	if _busy or _world == null:
		return
	_busy = true
	await _fade_to(1.0)
	if _minigame:
		_minigame.queue_free()
		_minigame = null
	if _location:
		_location.queue_free()
		_location = null
	get_tree().root.add_child(_world)
	get_tree().current_scene = _world
	_world = null
	await _fade_to(0.0)
	_busy = false

# Плавно тянем альфу шторки к целевому значению.
func _fade_to(target_a: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", target_a, fade_time)
	await tw.finished
