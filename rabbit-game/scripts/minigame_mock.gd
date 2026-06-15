extends Control
## МОК мини-игры: полноэкранный экран-заглушка.
## Показывает заголовок (по ключу перевода из выбранной записи реестра),
## подпись-заглушку и кнопку «Закончить», которая возвращает в мир.
## Реальная игровая логика появится позже — здесь только каркас и контракт
## setup(config) + возврат через SceneRouter.

@onready var _bg: ColorRect = $Background
@onready var _title: Label = $Center/VBox/Title
@onready var _subtitle: Label = $Center/VBox/Subtitle
@onready var _finish: Button = $Center/VBox/FinishButton

func _ready() -> void:
	# Цвета — из дизайн-системы Palette (toon); тексты — из ресурсов перевода.
	_bg.color = Palette.BG
	_subtitle.modulate = Palette.INK_SOFT
	_subtitle.text = tr("MINIGAME_PLACEHOLDER")
	_finish.text = tr("MINIGAME_FINISH")
	_finish.pressed.connect(_on_finish_pressed)
	_finish.grab_focus()

## Вызывается роутером после инстансирования: применяем конфиг выбранной игры.
func setup(config: Dictionary) -> void:
	if config.has("color"):
		_bg.color = config["color"]
	if config.has("title_key"):
		_title.text = tr(config["title_key"])

func _on_finish_pressed() -> void:
	SceneRouter.return_to_world()
