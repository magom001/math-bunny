extends CanvasLayer
## HUD инвентаря (дизайн §5.1): панель с количеством ресурсов (камень/дерево).
## Живёт в сцене мира; читает GameState.inventory() и обновляется по сигналу
## inventory_changed. При начислении ресурса плашка коротко «пульсирует» —
## ребёнок видит, что заработал. Стиль — из дизайн-системы Palette.
##
## Какие ресурсы показывать и в каком порядке — фикс. список ROWS (ресурс +
## ключ перевода). Цвет иконки — из палитры (_icon_color). Нулевые тоже показываем.

const ROWS := [
	{"res": "stone", "key": "INV_STONE"},
	{"res": "wood", "key": "INV_WOOD"},
]

var _count_labels: Dictionary = {}   # res -> Label
var _chips: Dictionary = {}          # res -> Control (для пульса)

# Цвет иконки ресурса из дизайн-системы (const недоступны через get()).
func _icon_color(res: String) -> Color:
	match res:
		"stone": return Palette.STONE
		"wood": return Palette.WOOD
		_: return Palette.INK_SOFT

func _ready() -> void:
	layer = 50   # над миром, но под fade роутера (128) и дебаг-оверлеем (200)
	_build()
	GameState.inventory_changed.connect(_on_inventory_changed)
	_refresh(GameState.inventory())

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	margin.anchor_left = 1.0
	margin.anchor_right = 1.0
	margin.offset_left = -260.0
	margin.offset_right = -16.0
	margin.offset_top = 16.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.SURFACE
	sb.set_corner_radius_all(14)
	sb.border_color = Palette.INK
	sb.set_border_width_all(3)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)

	for row in ROWS:
		rows.add_child(_make_row(row))

# Одна строка ресурса: цветной кружок-«иконка», название, количество.
func _make_row(row: Dictionary) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips[row["res"]] = hb

	var icon := Panel.new()
	icon.custom_minimum_size = Vector2(26, 26)
	var isb := StyleBoxFlat.new()
	isb.bg_color = _icon_color(row["res"])
	isb.set_corner_radius_all(13)
	isb.border_color = Palette.INK
	isb.set_border_width_all(3)
	icon.add_theme_stylebox_override("panel", isb)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.text = tr(row["key"])
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.custom_minimum_size = Vector2(120, 0)
	hb.add_child(name_lbl)

	var count_lbl := Label.new()
	count_lbl.text = "0"
	count_lbl.add_theme_font_size_override("font_size", 24)
	count_lbl.add_theme_color_override("font_color", Palette.SUN)
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(count_lbl)
	_count_labels[row["res"]] = count_lbl

	return hb

func _on_inventory_changed(inv: Dictionary) -> void:
	var grew := _refresh(inv)
	for res in grew:
		_pulse(res)

# Обновляет числа. Возвращает список ресурсов, у которых количество ВЫРОСЛО.
func _refresh(inv: Dictionary) -> Array:
	var grew: Array = []
	for res in _count_labels:
		var lbl: Label = _count_labels[res]
		var was: int = int(str(lbl.text)) if str(lbl.text).is_valid_int() else 0
		var now: int = int(inv.get(res, 0))
		lbl.text = str(now)
		if now > was:
			grew.append(res)
	return grew

# Короткий «поп» плашки при начислении.
func _pulse(res: String) -> void:
	var chip: Control = _chips.get(res)
	if chip == null:
		return
	chip.pivot_offset = chip.size * 0.5
	var tw := create_tween()
	tw.tween_property(chip, "scale", Vector2(1.18, 1.18), 0.12)
	tw.tween_property(chip, "scale", Vector2(1.0, 1.0), 0.14)
