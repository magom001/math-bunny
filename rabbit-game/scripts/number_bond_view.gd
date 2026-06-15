extends Control
## Визуализация «состава числа» (number bond / «вишенка»):
## целое сверху и две части снизу, соединённые линиями. Рисуется целиком в
## _draw (числа — дефолтным шрифтом темы), поэтому не зависит от под-узлов и
## легко тинтуется по состоянию ответа (нейтраль / верно / неверно).

@export var whole_color: Color = Color(0.96, 0.84, 0.36)   # целое (цель)
@export var part_color: Color = Color(0.56, 0.78, 0.96)    # известная часть
@export var answer_idle: Color = Color(0.86, 0.89, 0.94)   # пустой слот ответа
@export var answer_ok: Color = Color(0.46, 0.86, 0.46)     # верно
@export var answer_bad: Color = Color(0.96, 0.56, 0.46)    # неверно
@export var line_color: Color = Color(0.18, 0.20, 0.26)

var whole_value: int = 10
var part_known: int = 7
var answer_text: String = "?"
var answer_state: int = 0   # 0 нейтраль, 1 верно, -1 неверно

## Обновить отображаемые значения и перерисовать.
func set_values(whole: int, known: int, ans_text: String, state: int) -> void:
	whole_value = whole
	part_known = known
	answer_text = ans_text
	answer_state = state
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var rw := minf(w, h) * 0.17
	var rp := minf(w, h) * 0.15
	var whole_c := Vector2(w * 0.5, h * 0.27)
	var left_c := Vector2(w * 0.30, h * 0.74)
	var right_c := Vector2(w * 0.70, h * 0.74)
	# связи целого с частями
	draw_line(whole_c, left_c, line_color, 5.0, true)
	draw_line(whole_c, right_c, line_color, 5.0, true)
	# круги
	_circle(whole_c, rw, whole_color)
	_circle(left_c, rp, part_color)
	var ans_col := answer_idle
	if answer_state == 1:
		ans_col = answer_ok
	elif answer_state == -1:
		ans_col = answer_bad
	_circle(right_c, rp, ans_col)
	# числа поверх кругов
	_num(whole_c, str(whole_value), rw)
	_num(left_c, str(part_known), rp)
	_num(right_c, answer_text, rp)

func _circle(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, col)
	draw_arc(c, r, 0.0, TAU, 48, line_color, 3.0, true)

func _num(c: Vector2, text: String, r: float) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var fs := maxi(14, int(r * 1.05))
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := Vector2(c.x - sz.x * 0.5, c.y + sz.y * 0.30)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, line_color)
