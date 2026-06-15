extends Node
## Реестр мини-игр (autoload-синглтон `MinigameRegistry`).
## Каждая запись — словарь с полями контракта (см. дизайн-документ §3.1):
##   id         — строковый идентификатор;
##   title_key  — КЛЮЧ перевода (locale/ui.csv) для названия;
##   color      — цвет фона экрана;
##   scene_path — путь к сцене мини-игры;
##   config     — параметры сложности, которые сцена получит в setup().
## Сейчас доступна задача «Состав числа» (number bonds) в двух вариантах
## сложности — это и демонстрирует случайный выбор из реестра, и всегда даёт
## играбельную задачу. Новые типы задач добавляются записью сюда; SceneRouter
## и каменоломня менять не нужно.

# Список строим в _ready: фоновые цвета берём из дизайн-системы Palette,
# поэтому в реестре нет «магических» цветовых литералов (один источник стиля).
var _games: Array[Dictionary] = []

func _ready() -> void:
	_games = [
		{
			"id": "number_bonds_10",
			"title_key": "NB_TITLE",
			"color": Palette.BG,
			"scene_path": "res://scenes/minigames/number_bonds.tscn",
			"config": {
				"skill_id": "bonds-to-10",
				"task_rating": 1000,
				"target": 10,
				"series_length": 10,
				"options_count": 3,
				"addend_min": 1,
				"addend_max": 9,
			},
		},
		{
			"id": "number_bonds_20",
			"title_key": "NB_TITLE",
			"color": Palette.BG_ALT,
			"scene_path": "res://scenes/minigames/number_bonds.tscn",
			"config": {
				"skill_id": "add-within-20",
				"task_rating": 1300,
				"target": 20,
				"series_length": 10,
				"options_count": 4,
				"addend_min": 11,
				"addend_max": 19,
			},
		},
	]

## Случайный выбор мини-игры. Возвращает копию словаря записи.
func pick_random() -> Dictionary:
	if _games.is_empty():
		return {}
	return _games[randi() % _games.size()].duplicate(true)

## Выбор по id (на будущее: детерминированный запуск конкретной игры).
func by_id(id: String) -> Dictionary:
	for m in _games:
		if m.get("id", "") == id:
			return m.duplicate(true)
	return {}
