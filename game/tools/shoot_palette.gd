extends Control
## Сервисный экран: визуальная раскладка дизайн-системы Palette (swatches) +
## образцы UI (кнопка, панель) под общей toon-темой. Нужен только для ревью.
## Запуск ОКОННЫЙ (autoload Palette грузится только в реальной сцене):
##   godot --path . res://tools/shoot_palette.tscn
## (опц. SHOT_PATH=/tmp/palette.png). Сам делает скриншот и выходит.

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 36; root.offset_top = 28
	root.offset_right = -36; root.offset_bottom = -28
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	var title := Label.new()
	title.text = "Palette — toon design system"
	title.add_theme_font_size_override("font_size", 36)
	root.add_child(title)

	for group in _groups():
		root.add_child(_group_row(group[0], group[1]))

	# Образцы UI под общей темой (кнопки/панель).
	var samples := HBoxContainer.new()
	samples.add_theme_constant_override("separation", 16)
	var b1 := Button.new(); b1.text = "Button"; samples.add_child(b1)
	var b2 := Button.new(); b2.text = "Focused"; samples.add_child(b2)
	var panel := PanelContainer.new()
	var pl := Label.new(); pl.text = "  Panel surface  "
	panel.add_child(pl); samples.add_child(panel)
	root.add_child(samples)
	b2.grab_focus()

	_shoot()

# Группы палитры: [заголовок, [[имя, Color], ...]].
func _groups() -> Array:
	return [
		["Ink / Text", [["INK", Palette.INK], ["INK_SOFT", Palette.INK_SOFT], ["PAPER", Palette.PAPER]]],
		["Surfaces", [["BG", Palette.BG], ["BG_ALT", Palette.BG_ALT], ["SURFACE", Palette.SURFACE], ["SURFACE_HI", Palette.SURFACE_HI]]],
		["Landscape", [["SKY", Palette.SKY], ["SKY_PALE", Palette.SKY_PALE], ["GROUND", Palette.GROUND], ["GROUND_DEEP", Palette.GROUND_DEEP], ["SOIL", Palette.SOIL], ["GRASS", Palette.GRASS], ["GRASS_DEEP", Palette.GRASS_DEEP]]],
		["Nature", [["LEAF", Palette.LEAF], ["LEAF_LIGHT", Palette.LEAF_LIGHT], ["LEAF_DARK", Palette.LEAF_DARK], ["BARK", Palette.BARK], ["WATER", Palette.WATER], ["WATER_DEEP", Palette.WATER_DEEP], ["STONE", Palette.STONE], ["WOOD", Palette.WOOD], ["FUR", Palette.FUR]]],
		["Accents", [["SUN", Palette.SUN], ["CORAL", Palette.CORAL], ["BERRY", Palette.BERRY]]],
		["Semantic", [["SUCCESS", Palette.SUCCESS], ["WARNING", Palette.WARNING], ["ERROR", Palette.ERROR], ["INFO", Palette.INFO]]],
	]

func _group_row(heading: String, items: Array) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 20)
	h.modulate = Palette.INK_SOFT
	box.add_child(h)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for it in items:
		row.add_child(_swatch(it[0], it[1]))
	box.add_child(row)
	return box

func _swatch(sname: String, col: Color) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	# Плашка цвета с тёмной toon-обводкой.
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(8)
	sb.border_color = Palette.INK
	sb.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = Vector2(116, 60)
	v.add_child(frame)
	var n := Label.new()
	n.text = sname
	n.add_theme_font_size_override("font_size", 15)
	v.add_child(n)
	var hex := Label.new()
	hex.text = "#" + col.to_html(false)
	hex.add_theme_font_size_override("font_size", 12)
	hex.modulate = Palette.INK_SOFT
	v.add_child(hex)
	return v

func _shoot() -> void:
	for _i in range(24):
		await get_tree().process_frame
	var path := OS.get_environment("SHOT_PATH")
	if path == "":
		path = "/tmp/palette.png"
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("SHOOT_RESULT=", "ok" if err == OK else err, " ", path)
	get_tree().quit()
