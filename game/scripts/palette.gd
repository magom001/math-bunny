extends Node
## ДИЗАЙН-СИСТЕМА (autoload-синглтон `Palette`) — единый источник правды по цвету.
##
## Стиль: «toon / мультяшный» — насыщенные дружелюбные цвета, тёплый солнечный
## акцент, мягкие (не кричащие) состояния, тёмная «чернильная» обводка/текст
## (перекликается с inverted-hull контуром мира).
##
## Использование:
##   3D/материалы:  Palette.STONE, Palette.GRASS, ...
##   UI (Control):  цвета берёт автоматически из общей темы (ui_theme), а
##                  специфичные — Palette.BG, Palette.SUCCESS, ...
##   Состояния:     SUCCESS / WARNING / ERROR / INFO.
##
## Тема UI строится в коде ИЗ ЭТИХ ЖЕ констант (build_theme) и ставится глобально
## на корневое окно — поэтому кнопки/лейблы во всех экранах единообразны, без
## дублирования цветовых литералов по сценам. Меняешь палитру здесь → меняется
## весь интерфейс.
##
## Значения мира (sky/ground/water/foliage) задокументированы здесь как канон;
## процедурные материалы берут цвета отсюда.

# ── Чернила / текст / обводка ────────────────────────────────────────
const INK := Color(0.13, 0.15, 0.20)        # обводка, основной текст, линии
const INK_SOFT := Color(0.45, 0.49, 0.57)   # вторичный/приглушённый текст
const PAPER := Color(0.96, 0.95, 0.90)      # светлый текст на тёмном, «бумага»

# ── Поверхности UI (тёмные тонированные toon-фоны) ───────────────────
const BG := Color(0.12, 0.20, 0.22)         # основной фон экрана (тёмный сине-зелёный)
const BG_ALT := Color(0.18, 0.14, 0.22)     # альтернативный фон (тёмный сливовый)
const SURFACE := Color(0.19, 0.27, 0.31)    # карточки/панели/кнопки
const SURFACE_HI := Color(0.27, 0.36, 0.41) # наведение

# ── Природа / мир (toon-примитивы) ───────────────────────────────────
const SKY := Color(0.32, 0.57, 0.84)        # чистый голубой верх неба
const SKY_PALE := Color(0.91, 0.87, 0.78)   # тёплая дымка у горизонта
const GROUND := Color(0.52, 0.48, 0.29)     # сухая луговая подложка
const GROUND_DEEP := Color(0.34, 0.40, 0.27)# прохладные низины
const SOIL := Color(0.54, 0.35, 0.22)       # тёплые прогалины
const GRASS := Color(0.53, 0.68, 0.36)      # солнечные верхушки травы
const GRASS_DEEP := Color(0.31, 0.50, 0.27) # основание травинок
const LEAF := Color(0.29, 0.51, 0.27)       # основная листва
const LEAF_LIGHT := Color(0.46, 0.66, 0.32) # освещённая листва
const LEAF_DARK := Color(0.19, 0.37, 0.23)  # глубокая листва
const BARK := Color(0.40, 0.24, 0.14)       # кора
const BARK_LIGHT := Color(0.55, 0.35, 0.19) # светлая кора
const WATER := Color(0.32, 0.72, 0.78)      # вода у берега
const WATER_DEEP := Color(0.10, 0.34, 0.55) # вода в центре
const STONE := Color(0.55, 0.57, 0.62)      # камень (каменоломня)
const WOOD := Color(0.62, 0.43, 0.26)       # дерево
const FUR := Color(0.80, 0.50, 0.30)        # мех кролика (тёплый)
const TOON_SHADOW := Color(0.48, 0.54, 0.62)# мягкая сине-сиреневая тень
const SUNLIGHT := Color(1.00, 0.91, 0.76)   # тёплый дневной свет

# ── Акценты ──────────────────────────────────────────────────────────
const SUN := Color(0.98, 0.82, 0.28)        # солнечное золото (цель, хайлайт, маркер)
const CORAL := Color(0.96, 0.52, 0.42)      # тёплый акцент
const BERRY := Color(0.60, 0.42, 0.74)      # сливовый акцент

# ── Семантика (обратная связь в задачах) ─────────────────────────────
const SUCCESS := Color(0.46, 0.82, 0.45)    # верно
const WARNING := Color(0.97, 0.72, 0.42)    # подсказка
const ERROR := Color(0.95, 0.48, 0.42)      # неверно (мягкий, не кричащий)
const INFO := Color(0.56, 0.78, 0.96)       # информация / известная часть

# Общая тема UI (строится из палитры, ставится на корневое окно в _ready).
var ui_theme: Theme

func _ready() -> void:
	ui_theme = build_theme()
	# Глобальная тема: корневое окно — база для ВСЕХ Control в дереве (и для
	# экранов, которые SceneRouter подменяет). Один источник стиля на всю игру.
	var root := get_tree().root
	if root:
		root.theme = ui_theme

## Собирает toon-тему UI из констант палитры: скруглённые кнопки с тёмной
## «чернильной» обводкой, светлый текст, солнечное «нажатие».
func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 24

	t.set_color("font_color", "Label", PAPER)

	t.set_stylebox("normal", "Button", _sb(SURFACE))
	t.set_stylebox("hover", "Button", _sb(SURFACE_HI))
	t.set_stylebox("pressed", "Button", _sb(SUN))
	t.set_stylebox("disabled", "Button", _sb(SURFACE.darkened(0.25)))
	t.set_stylebox("focus", "Button", _sb_focus())
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", PAPER)
	t.set_color("font_pressed_color", "Button", INK)   # тёмный текст на жёлтом
	t.set_color("font_disabled_color", "Button", INK_SOFT)
	t.set_font_size("font_size", "Button", 28)

	var panel := _sb(SURFACE)
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "PanelContainer", panel)
	return t

# Скруглённый бокс с тёмной обводкой — базовый «toon»-элемент UI.
func _sb(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(14)
	sb.border_color = INK
	sb.set_border_width_all(3)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	return sb

# Рамка фокуса (клавиатура/геймпад) — солнечный контур.
func _sb_focus() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(14)
	sb.border_color = SUN
	sb.set_border_width_all(3)
	return sb
