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

const MINIGAMES: Array[Dictionary] = [
	{
		"id": "number_bonds_10",
		"title_key": "NB_TITLE",
		"color": Color(0.12, 0.20, 0.22),
		"scene_path": "res://scenes/minigames/number_bonds.tscn",
		"config": {
			"skill_id": "bonds-to-10",
			"target": 10,
			"series_length": 5,
			"options_count": 3,
			"addend_min": 1,
			"addend_max": 9,
		},
	},
	{
		"id": "number_bonds_20",
		"title_key": "NB_TITLE",
		"color": Color(0.18, 0.14, 0.22),
		"scene_path": "res://scenes/minigames/number_bonds.tscn",
		"config": {
			"skill_id": "add-within-20",
			"target": 20,
			"series_length": 5,
			"options_count": 4,
			"addend_min": 11,
			"addend_max": 19,
		},
	},
]

## Случайный выбор мини-игры. Возвращает копию словаря записи.
func pick_random() -> Dictionary:
	if MINIGAMES.is_empty():
		return {}
	return MINIGAMES[randi() % MINIGAMES.size()].duplicate()

## Выбор по id (на будущее: детерминированный запуск конкретной игры).
func by_id(id: String) -> Dictionary:
	for m in MINIGAMES:
		if m.get("id", "") == id:
			return m.duplicate()
	return {}
