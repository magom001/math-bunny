extends Node
## Реестр мини-игр (autoload-синглтон `MinigameRegistry`).
## Пока МОК: список заглушек. Каждая запись — словарь с полями контракта,
## совместимого с будущим PuzzleRegistry из дизайн-документа:
##   id         — строковый идентификатор;
##   title_key  — КЛЮЧ перевода (см. locale/ui.csv) для заголовка экрана;
##   color      — цвет фона экрана-заглушки (чтобы случайный выбор был виден);
##   scene_path — путь к сцене мини-игры (сейчас у всех одна generic-заглушка).
## Когда появятся реальные задачи — у каждой будет свой scene_path, остальной
## код (SceneRouter, каменоломня) менять не придётся.

const MINIGAMES: Array[Dictionary] = [
	{
		"id": "stone",
		"title_key": "MINIGAME_STONE_TITLE",
		"color": Color(0.16, 0.20, 0.28),
		"scene_path": "res://scenes/minigames/minigame_mock.tscn",
	},
	{
		"id": "numbers",
		"title_key": "MINIGAME_NUMBERS_TITLE",
		"color": Color(0.20, 0.16, 0.24),
		"scene_path": "res://scenes/minigames/minigame_mock.tscn",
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
