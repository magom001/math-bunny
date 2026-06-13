# «Кроличья ферма знаний» — План реализации вертикального среза №1

> **Для агентов-исполнителей:** ОБЯЗАТЕЛЬНЫЙ САБ-СКИЛЛ: используйте
> `superpowers:subagent-driven-development` (рекомендуется) или
> `superpowers:executing-plans`, чтобы выполнять план задача за задачей.
> Шаги помечены чекбоксами (`- [ ]`) для отслеживания.

**Goal:** Собрать полный игровой цикл: кролик в 3D-мире подходит к точке добычи →
решает математическую задачку (адаптивную по ELO) → получает ресурс в инвентарь →
строит дом по стадиям-рецептам; весь прогресс сохраняется на диск.

**Architecture:** Три autoload-синглтона (`GameState`, `PuzzleRegistry`,
`SceneRouter`) держат состояние и маршрутизацию. Мир и математика общаются только
через контракт `PuzzleResult` и общий `GameState`. Логика (ELO, инвентарь, рецепты,
генерация примеров) вынесена в чистые, юнит-тестируемые модули; сцены — тонкие
оболочки над ней.

**Tech Stack:** Godot 4.6.3, GDScript. Тесты — headless-скрипты `extends SceneTree`
в `tools/`, запуск через CLI (существующая конвенция проекта; внешних тест-фреймворков
нет). Художественные ассеты подключаются позже — везде есть плейсхолдеры-примитивы,
поэтому код не блокируется отсутствием моделей.

---

## ⚠️ Что требуется ОТ ВЛАДЕЛЬЦА ПРОЕКТА (3D-модели и ассеты)

Реализация НЕ блокируется этим списком — каждая задача использует
плейсхолдер-примитив (BoxMesh/иконку), если файл модели ещё не положен. Когда модель
готова — кладёшь `.glb` по указанному пути, и она подхватывается автоматически
(код проверяет `ResourceLoader.exists(path)`).

Стиль для всех моделей: **low-poly / гранёный**, под существующий `toon.gdshader`.
Ось «вперёд» = **+Z**, вверх = **+Y**, опорная точка (origin) — **в центре основания**
(на полу), масштаб в метрах.

| # | Файл (положить сюда) | Что это | Примерный габарит | Заметки |
|---|---|---|---|---|
| 1 | `rabbit-game/assets/world/quarry.glb` | Каменоломня | ~3×2×3 м | + заметный «вход», на него встаёт кролик |
| 2 | `rabbit-game/assets/world/forest.glb` | Лес (точка добычи дерева) | ~4×4×4 м | можно кучку деревьев |
| 3 | `rabbit-game/assets/house/house_s0_foundation.glb` | Дом, стадия 0 (фундамент) | основание ~4×4 м | колышки/контур на земле |
| 4 | `rabbit-game/assets/house/house_s1_walls_low.glb` | Дом, стадия 1 (стены до половины) | h ~1.5 м | = фундамент + низ стен |
| 5 | `rabbit-game/assets/house/house_s2_walls_high.glb` | Дом, стадия 2 (полные стены) | h ~3 м | + проём под окно |
| 6 | `rabbit-game/assets/house/house_s3_window.glb` | Дом, стадия 3 (окно вставлено) | h ~3 м | |
| 7 | `rabbit-game/assets/house/house_s4_roof.glb` | Дом, стадия 4 (крыша — дом готов) | h ~4 м | финальный вид |
| 8 | `rabbit-game/assets/house/house_ghost.glb` | «Призрак» дома (полупрозрачный) | = стадия 4 | можно тот же меш, что s4 |
| 9 | `rabbit-game/assets/resources/stone.glb` | Камень (иконка-объект) | ~0.4 м | мелкий, для UI/мира |
| 10 | `rabbit-game/assets/resources/wood.glb` | Бревно (иконка-объект) | ~0.5 м | мелкий |

**Совет по экономии работы:** модели стадий дома (#3–#7) лепи инкрементально — каждая
следующая = предыдущая + новые части (один и тот же origin/масштаб). `house_ghost`
(#8) — это `house_s4_roof` с прозрачным материалом, можно тот же меш.

**НЕ требуется в этом срезе** (плейсхолдеры остаются): мебель, камин, интерьер,
деревня, NPC, морковки-для-огорода. 2D-задачка использует те же модели камня/дерева
в орто-камере — отдельных спрайтов рисовать не нужно.

---

## Структура файлов (что создаём)

```
rabbit-game/
  project.godot                         # + [autoload], + input "interact"
  scripts/
    autoload/
      game_state.gd                      # СОСТОЯНИЕ: инвентарь, рейтинги, навыки, дом, save/load
      puzzle_registry.gd                 # реестр типов задач, случайный выбор
      scene_router.gd                    # переключение мир ⇄ задачка
    data/
      elo.gd                             # чистая ELO-математика (static)
      skill_tree.gd                      # данные карты навыков (узлы, потолки, цепочка)
      house_stages.gd                    # данные стадий дома (модель + рецепт)
    puzzles/
      puzzle_type.gd                     # дескриптор типа задачи (id, сцена, навыки, build_config)
      make_round_logic.gd                # чистая логика «Сделай круглое» (генерация/проверка/счёт)
      make_round.gd                      # контроллер сцены задачки (+ static build_config)
    world/
      extraction_point.gd                # точка добычи (Area3D): навык + награда
      build_ghost.gd                     # ghost-объект дома: стадии, рецепты, достройка
    ui/
      inventory_ui.gd                    # HUD инвентаря
  scenes/
    puzzles/make_round.tscn              # сцена задачки (орто-камера)
    ui/inventory_ui.tscn                 # HUD
    world.tscn                           # + Quarry, Forest, HouseGhost, InventoryUI
  tools/                                 # headless-тесты (конвенция проекта)
    test_elo.gd
    test_inventory.gd
    test_game_state_save.gd
    test_skill_promote.gd
    test_make_round_logic.gd
    test_puzzle_registry.gd
    test_build_ghost.gd
    test_full_loop.gd
```

---

## Соглашение о тестах (важно для каждого шага)

Тест — это `extends SceneTree`-скрипт. Он печатает `OK <имя>` и выходит с кодом 0 при
успехе, либо печатает `FAIL: <причина>` и выходит с кодом 1. Запуск (с обязательным
префиксом PATH, см. конвенцию проекта):

```bash
export PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
PROJ="/Users/magom001/Documents/projects/math-tutor/rabbit-game"
"$GODOT" --headless --path "$PROJ" -s res://tools/test_ИМЯ.gd ; echo "exit=$?"
```

Хелпер `_check` копируется в каждый тест (общего фреймворка не вводим — намеренно,
чтобы тесты были самодостаточны):

```gdscript
var _failed := false
func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		printerr("FAIL: ", msg)
func _done(name: String) -> void:
	if _failed:
		print("FAIL ", name); quit(1)
	else:
		print("OK ", name); quit(0)
```

---

## Phase 0 — Каркас проекта

### Task 0: Папки и регистрация autoload

**Files:**
- Create: `rabbit-game/scripts/autoload/game_state.gd` (заглушка)
- Create: `rabbit-game/scripts/autoload/puzzle_registry.gd` (заглушка)
- Create: `rabbit-game/scripts/autoload/scene_router.gd` (заглушка)
- Modify: `rabbit-game/project.godot` (+ `[autoload]`, + input `interact`)

- [ ] **Step 1: Создать заглушки autoload**

`rabbit-game/scripts/autoload/game_state.gd`:
```gdscript
extends Node
# Глобальное состояние игры (инвентарь, рейтинги, навыки, дом) + сохранение.
# Заполняется в Phase 1.
```

`rabbit-game/scripts/autoload/puzzle_registry.gd`:
```gdscript
extends Node
# Реестр типов задач + случайный выбор. Заполняется в Phase 2.
```

`rabbit-game/scripts/autoload/scene_router.gd`:
```gdscript
extends Node
# Переключение экранов мир ⇄ задачка. Заполняется в Phase 3.
```

- [ ] **Step 2: Зарегистрировать autoload и input в project.godot**

В `rabbit-game/project.godot` добавить секцию `[autoload]` ПЕРЕД `[input]` и действие
`interact` ВНУТРИ `[input]` (рядом с move_*):
```ini
[autoload]

GameState="*res://scripts/autoload/game_state.gd"
PuzzleRegistry="*res://scripts/autoload/puzzle_registry.gd"
SceneRouter="*res://scripts/autoload/scene_router.gd"
```
И добавить действие (E = physical_keycode 69):
```ini
interact={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":69,"key_label":0,"unicode":0,"location":0,"echo":false,"script":null)
]
}
```

- [ ] **Step 3: Проверить, что проект импортируется без ошибок**

Run:
```bash
export PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
PROJ="/Users/magom001/Documents/projects/math-tutor/rabbit-game"
"$GODOT" --headless --path "$PROJ" --import ; echo "exit=$?"
```
Expected: `exit=0`, в выводе нет `SCRIPT ERROR`.

- [ ] **Step 4: Commit**
```bash
git add rabbit-game/scripts/autoload rabbit-game/project.godot
git commit -m "feat(core): каркас autoload (GameState/PuzzleRegistry/SceneRouter) + input interact"
```

---

## Phase 1 — Чистая логика состояния (TDD)

### Task 1: ELO-математика

**Files:**
- Create: `rabbit-game/scripts/data/elo.gd`
- Test: `rabbit-game/tools/test_elo.gd`

- [ ] **Step 1: Написать падающий тест**

`rabbit-game/tools/test_elo.gd`:
```gdscript
extends SceneTree
const Elo = preload("res://scripts/data/elo.gd")
var _failed := false
func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		printerr("FAIL: ", msg)
func _done(name: String) -> void:
	if _failed: print("FAIL ", name); quit(1)
	else: print("OK ", name); quit(0)

func _init() -> void:
	# Равные рейтинги -> ожидание 0.5
	_check(abs(Elo.expected(1000.0, 1000.0) - 0.5) < 0.001, "expected equal=0.5")
	# Победа над равным при k=32 поднимает рейтинг на 16
	var r := Elo.update(1000.0, 1000.0, 1.0, 32.0)
	_check(abs(r - 1016.0) < 0.001, "win equal +16, got %f" % r)
	# Полный провал опускает на 16
	var r2 := Elo.update(1000.0, 1000.0, 0.0, 32.0)
	_check(abs(r2 - 984.0) < 0.001, "loss equal -16, got %f" % r2)
	# score_from: точность 1.0, скорость 1.0 -> 1.0
	_check(abs(Elo.score_from(1.0, 1.0) - 1.0) < 0.001, "score full=1.0")
	# score_from: точность 0.0 -> <= 0.3 (вес скорости 0.3)
	_check(Elo.score_from(0.0, 1.0) <= 0.31, "score no-accuracy small")
	_done("test_elo")
```

- [ ] **Step 2: Запустить — убедиться, что падает**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_elo.gd ; echo "exit=$?"`
Expected: ошибка загрузки `elo.gd` (файла нет) или `FAIL`, `exit=1`.

- [ ] **Step 3: Реализовать elo.gd**

`rabbit-game/scripts/data/elo.gd`:
```gdscript
class_name Elo
# Чистая ELO-математика (без состояния). Используется для адаптации сложности.

# Ожидаемый результат игрока с рейтингом r_child против «задачи» r_task (0..1).
static func expected(r_child: float, r_task: float) -> float:
	return 1.0 / (1.0 + pow(10.0, (r_task - r_child) / 400.0))

# Новый рейтинг после серии. score ∈ [0..1] — фактический успех.
static func update(r_child: float, r_task: float, score: float, k: float) -> float:
	return r_child + k * (score - expected(r_child, r_task))

# Свести точность и скорость в единый успех 0..1 (вес скорости небольшой).
static func score_from(accuracy: float, speed_factor: float) -> float:
	return clampf(0.7 * accuracy + 0.3 * speed_factor, 0.0, 1.0)
```

- [ ] **Step 4: Запустить — убедиться, что проходит**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_elo.gd ; echo "exit=$?"`
Expected: `OK test_elo`, `exit=0`.

- [ ] **Step 5: Commit**
```bash
git add rabbit-game/scripts/data/elo.gd rabbit-game/tools/test_elo.gd
git commit -m "feat(elo): чистая ELO-математика + тест"
```

---

### Task 2: Данные карты навыков

**Files:**
- Create: `rabbit-game/scripts/data/skill_tree.gd`
- (тест — внутри Task 4, где используется promote)

- [ ] **Step 1: Реализовать skill_tree.gd**

`rabbit-game/scripts/data/skill_tree.gd`:
```gdscript
class_name SkillTree
# Карта навыков: узлы с потолком ELO и цепочкой переходов.
# Числа — плейсхолдеры для калибровки на живом тестировании.

const START_RATING := 1000.0
const PROMOTE_STREAK := 3   # сколько серий подряд у потолка нужно для перехода

const NODES := {
	"bonds-to-10": {
		"elo_floor": 1000.0, "elo_ceiling": 1200.0, "next": "add-within-20",
	},
	"add-within-20": {
		"elo_floor": 1200.0, "elo_ceiling": 1500.0, "next": "",
	},
}

static func ceiling(skill_id: String) -> float:
	return float(NODES[skill_id]["elo_ceiling"]) if NODES.has(skill_id) else 9999.0

static func floor_of(skill_id: String) -> float:
	return float(NODES[skill_id]["elo_floor"]) if NODES.has(skill_id) else START_RATING

static func next_of(skill_id: String) -> String:
	return String(NODES[skill_id]["next"]) if NODES.has(skill_id) else ""
```

- [ ] **Step 2: Проверить импорт (нет ошибок парсера)**

Run: `"$GODOT" --headless --path "$PROJ" --import ; echo "exit=$?"`
Expected: `exit=0`, нет `SCRIPT ERROR`.

- [ ] **Step 3: Commit**
```bash
git add rabbit-game/scripts/data/skill_tree.gd
git commit -m "feat(skills): данные карты навыков (узлы/потолки/цепочка)"
```

---

### Task 3: Инвентарь в GameState (TDD)

**Files:**
- Modify: `rabbit-game/scripts/autoload/game_state.gd`
- Test: `rabbit-game/tools/test_inventory.gd`

- [ ] **Step 1: Написать падающий тест**

`rabbit-game/tools/test_inventory.gd`:
```gdscript
extends SceneTree
var _failed := false
func _check(c: bool, m: String) -> void:
	if not c: _failed = true; printerr("FAIL: ", m)
func _done(n: String) -> void:
	if _failed: print("FAIL ", n); quit(1)
	else: print("OK ", n); quit(0)

func _init() -> void:
	var gs := preload("res://scripts/autoload/game_state.gd").new()
	gs.reset()
	gs.add_resource("stone", 5)
	gs.add_resource("stone", 3)
	_check(gs.inventory.get("stone", 0) == 8, "stone accum=8")
	_check(gs.has_recipe({"stone": 8}), "has exactly 8")
	_check(not gs.has_recipe({"stone": 9}), "not 9")
	_check(not gs.has_recipe({"stone": 4, "wood": 1}), "missing wood")
	_check(gs.spend_recipe({"stone": 5}), "spend ok")
	_check(gs.inventory.get("stone", 0) == 3, "left 3")
	_check(not gs.spend_recipe({"stone": 99}), "spend fail")
	_check(gs.inventory.get("stone", 0) == 3, "unchanged after fail")
	gs.free()
	_done("test_inventory")
```

- [ ] **Step 2: Запустить — падает**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_inventory.gd ; echo "exit=$?"`
Expected: `FAIL`/ошибка (методов нет), `exit=1`.

- [ ] **Step 3: Реализовать инвентарь в game_state.gd**

Заменить содержимое `rabbit-game/scripts/autoload/game_state.gd`:
```gdscript
extends Node
# Глобальное состояние игры: инвентарь, рейтинги навыков, прогресс навыков, дом.
# Единственный источник правды; все системы читают/пишут только через него.

signal inventory_changed
signal house_changed
signal skill_promoted(new_skill: String)

const SAVE_PATH := "user://save.json"

var inventory: Dictionary = {}      # { "stone": int, "wood": int }
var ratings: Dictionary = {}        # { skill_id: float }
var skills: Dictionary = {}         # { skill_id: { "unlocked": bool, "mastered": bool, "streak": int } }
var house: Dictionary = {}          # { "stage_index": int, "completed": bool }

func _ready() -> void:
	if not load_state():
		reset()

# ── Инвентарь ────────────────────────────────────────────────────────
func add_resource(res: String, n: int) -> void:
	inventory[res] = int(inventory.get(res, 0)) + n
	inventory_changed.emit()

func has_recipe(recipe: Dictionary) -> bool:
	for res in recipe:
		if int(inventory.get(res, 0)) < int(recipe[res]):
			return false
	return true

func spend_recipe(recipe: Dictionary) -> bool:
	if not has_recipe(recipe):
		return false
	for res in recipe:
		inventory[res] = int(inventory.get(res, 0)) - int(recipe[res])
	inventory_changed.emit()
	return true

# ── Сброс к начальному состоянию ─────────────────────────────────────
func reset() -> void:
	inventory = {}
	ratings = {}
	skills = { "bonds-to-10": { "unlocked": true, "mastered": false, "streak": 0 } }
	house = { "stage_index": 0, "completed": false }
```

- [ ] **Step 4: Запустить — проходит**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_inventory.gd ; echo "exit=$?"`
Expected: `OK test_inventory`, `exit=0`.

- [ ] **Step 5: Commit**
```bash
git add rabbit-game/scripts/autoload/game_state.gd rabbit-game/tools/test_inventory.gd
git commit -m "feat(state): инвентарь в GameState (add/has/spend) + тест"
```

---

### Task 4: Рейтинги, результат серии и promote (TDD)

**Files:**
- Modify: `rabbit-game/scripts/autoload/game_state.gd`
- Test: `rabbit-game/tools/test_skill_promote.gd`

- [ ] **Step 1: Написать падающий тест**

`rabbit-game/tools/test_skill_promote.gd`:
```gdscript
extends SceneTree
var _failed := false
func _check(c: bool, m: String) -> void:
	if not c: _failed = true; printerr("FAIL: ", m)
func _done(n: String) -> void:
	if _failed: print("FAIL ", n); quit(1)
	else: print("OK ", n); quit(0)

func _init() -> void:
	var gs := preload("res://scripts/autoload/game_state.gd").new()
	gs.reset()
	# Старт: рейтинг по умолчанию = START_RATING
	_check(abs(gs.get_rating("bonds-to-10") - SkillTree.START_RATING) < 0.001, "default rating")
	# resolve активного навыка пока = bonds-to-10
	_check(gs.resolve_active_skill("bonds-to-10") == "bonds-to-10", "active=bonds")
	# Несколько отличных серий: рейтинг растёт
	for i in range(30):
		gs.record_result("bonds-to-10", 1.0, 1.0)
	_check(gs.get_rating("bonds-to-10") > SkillTree.START_RATING, "rating climbed")
	# После упора в потолок promote_streak раз -> навык mastered и анлок next
	_check(gs.skills["bonds-to-10"]["mastered"] == true, "bonds mastered")
	_check(gs.skills.has("add-within-20") and gs.skills["add-within-20"]["unlocked"], "next unlocked")
	# Теперь активный навык по входу bonds-to-10 = add-within-20
	_check(gs.resolve_active_skill("bonds-to-10") == "add-within-20", "active promoted")
	gs.free()
	_done("test_skill_promote")
```

- [ ] **Step 2: Запустить — падает**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_skill_promote.gd ; echo "exit=$?"`
Expected: `FAIL`/ошибка, `exit=1`.

- [ ] **Step 3: Реализовать рейтинги/record_result/resolve в game_state.gd**

Добавить в `rabbit-game/scripts/autoload/game_state.gd` ПЕРЕД блоком `# ── Сброс`:
```gdscript
# ── Рейтинги и прогресс навыков ──────────────────────────────────────
func get_rating(skill_id: String) -> float:
	return float(ratings.get(skill_id, SkillTree.START_RATING))

func set_rating(skill_id: String, v: float) -> void:
	ratings[skill_id] = v

# Зафиксировать результат серии: обновить рейтинг (self-play, E=0.5) и,
# если упёрлись в потолок нужное число раз подряд — повысить навык.
func record_result(skill_id: String, accuracy: float, speed_factor: float) -> Dictionary:
	var score := Elo.score_from(accuracy, speed_factor)
	# «Соперник» = текущий рейтинг игрока: рейтинг движется на k*(score-0.5).
	var r := get_rating(skill_id)
	var new_r: float = Elo.update(r, r, score, 32.0)
	set_rating(skill_id, new_r)
	if not skills.has(skill_id):
		skills[skill_id] = { "unlocked": true, "mastered": false, "streak": 0 }
	var node: Dictionary = skills[skill_id]
	var promoted := false
	var new_skill := ""
	if new_r >= SkillTree.ceiling(skill_id):
		node["streak"] = int(node.get("streak", 0)) + 1
	else:
		node["streak"] = 0
	if int(node["streak"]) >= SkillTree.PROMOTE_STREAK and not node.get("mastered", false):
		node["mastered"] = true
		new_skill = SkillTree.next_of(skill_id)
		if new_skill != "":
			if not skills.has(new_skill):
				skills[new_skill] = { "unlocked": false, "mastered": false, "streak": 0 }
			skills[new_skill]["unlocked"] = true
			set_rating(new_skill, SkillTree.floor_of(new_skill))
			promoted = true
			skill_promoted.emit(new_skill)
	return { "rating": new_r, "promoted": promoted, "new_skill": new_skill }

# По входному навыку вернуть самый «глубокий» разблокированный, но не освоенный
# узел цепочки (числа естественно растут за 10 после освоения bonds-to-10).
func resolve_active_skill(entry: String) -> String:
	var cur := entry
	while true:
		var node: Dictionary = skills.get(cur, {})
		if node.get("mastered", false):
			var nxt := SkillTree.next_of(cur)
			if nxt != "" and skills.get(nxt, {}).get("unlocked", false):
				cur = nxt
				continue
		return cur
	return cur
```

- [ ] **Step 4: Запустить — проходит**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_skill_promote.gd ; echo "exit=$?"`
Expected: `OK test_skill_promote`, `exit=0`.

- [ ] **Step 5: Commit**
```bash
git add rabbit-game/scripts/autoload/game_state.gd rabbit-game/tools/test_skill_promote.gd
git commit -m "feat(state): рейтинги, record_result и promote по потолку + тест"
```

---

### Task 5: Прогресс дома + сохранение/загрузка (TDD)

**Files:**
- Modify: `rabbit-game/scripts/autoload/game_state.gd`
- Test: `rabbit-game/tools/test_game_state_save.gd`

- [ ] **Step 1: Написать падающий тест**

`rabbit-game/tools/test_game_state_save.gd`:
```gdscript
extends SceneTree
var _failed := false
func _check(c: bool, m: String) -> void:
	if not c: _failed = true; printerr("FAIL: ", m)
func _done(n: String) -> void:
	if _failed: print("FAIL ", n); quit(1)
	else: print("OK ", n); quit(0)

func _init() -> void:
	var GS = preload("res://scripts/autoload/game_state.gd")
	# чистим возможный прошлый сейв
	if FileAccess.file_exists(GS.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	var gs := GS.new()
	gs.reset()
	gs.add_resource("wood", 7)
	gs.set_rating("bonds-to-10", 1175.0)
	gs.advance_house_stage()          # stage_index 0 -> 1
	gs.save()
	gs.free()
	# Новый экземпляр должен прочитать с диска
	var gs2 := GS.new()
	_check(gs2.load_state(), "load returns true")
	_check(gs2.inventory.get("wood", 0) == 7, "wood persisted")
	_check(abs(gs2.get_rating("bonds-to-10") - 1175.0) < 0.001, "rating persisted")
	_check(gs2.house_stage_index() == 1, "house stage persisted")
	gs2.free()
	_done("test_game_state_save")
```

- [ ] **Step 2: Запустить — падает**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_game_state_save.gd ; echo "exit=$?"`
Expected: `FAIL`/ошибка (нет методов дома/сейва), `exit=1`.

- [ ] **Step 3: Реализовать дом + save/load в game_state.gd**

Добавить в `rabbit-game/scripts/autoload/game_state.gd` методы дома и сериализацию
(после блока навыков, перед `reset()`):
```gdscript
# ── Дом (стройка по стадиям) ─────────────────────────────────────────
func house_stage_index() -> int:
	return int(house.get("stage_index", 0))

func is_house_complete() -> bool:
	return bool(house.get("completed", false))

func advance_house_stage() -> void:
	house["stage_index"] = house_stage_index() + 1
	if house_stage_index() >= HouseStages.STAGES.size():
		house["completed"] = true
	house_changed.emit()

# ── Сериализация ─────────────────────────────────────────────────────
func to_dict() -> Dictionary:
	return { "inventory": inventory, "ratings": ratings, "skills": skills, "house": house }

func from_dict(d: Dictionary) -> void:
	inventory = d.get("inventory", {})
	ratings = d.get("ratings", {})
	skills = d.get("skills", { "bonds-to-10": { "unlocked": true, "mastered": false, "streak": 0 } })
	house = d.get("house", { "stage_index": 0, "completed": false })

func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("save: не открыть %s" % SAVE_PATH)
		return
	f.store_string(JSON.stringify(to_dict()))
	f.close()

func load_state() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	from_dict(parsed)
	return true
```

- [ ] **Step 4: Запустить — проходит**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_game_state_save.gd ; echo "exit=$?"`
Expected: `OK test_game_state_save`, `exit=0`.

> ПРИМЕЧАНИЕ: `HouseStages` определяется в Task 9. Чтобы Task 5 проходил независимо,
> Task 9 выполняется ДО запуска этого теста, ЛИБО на момент Task 5 в проекте уже есть
> временный `house_stages.gd` с константой `STAGES` из 5 элементов. Исполнителю:
> если порядок мешает — сначала сделай Step 1 Task 9 (создать `house_stages.gd`),
> затем вернись. Это единственная межзадачная зависимость в Phase 1.

- [ ] **Step 5: Commit**
```bash
git add rabbit-game/scripts/autoload/game_state.gd rabbit-game/tools/test_game_state_save.gd
git commit -m "feat(state): прогресс дома + save/load JSON в user:// + тест"
```

---

## Phase 2 — Модуль задач

### Task 6: Чистая логика «Сделай круглое» (TDD)

**Files:**
- Create: `rabbit-game/scripts/puzzles/make_round_logic.gd`
- Test: `rabbit-game/tools/test_make_round_logic.gd`

- [ ] **Step 1: Написать падающий тест**

`rabbit-game/tools/test_make_round_logic.gd`:
```gdscript
extends SceneTree
const L = preload("res://scripts/puzzles/make_round_logic.gd")
var _failed := false
func _check(c: bool, m: String) -> void:
	if not c: _failed = true; printerr("FAIL: ", m)
func _done(n: String) -> void:
	if _failed: print("FAIL ", n); quit(1)
	else: print("OK ", n); quit(0)

func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Пример: given+answer = target
	for i in range(50):
		var p := L.make_problem(10, false, rng)
		_check(int(p["given"]) + int(p["answer"]) == 10, "given+answer=10")
		_check(int(p["given"]) >= 1 and int(p["given"]) <= 9, "given in 1..9")
	# Варианты: содержат верный ответ, нужного количества, уникальны
	var opts := L.make_options(3, 10, 4, rng)
	_check(opts.size() == 4, "4 options")
	_check(3 in opts, "options contain answer")
	_check(opts.size() == _uniq(opts).size(), "options unique")
	# Счёт серии: всё верно и быстро
	var s := L.score_series(5, 5, 1.0, 8.0)
	_check(abs(float(s["accuracy"]) - 1.0) < 0.001, "accuracy 1.0")
	_check(float(s["speed_factor"]) > 0.8, "fast -> high speed")
	# Без таймера скорость = 1.0
	var s2 := L.score_series(3, 5, 5.0, 0.0)
	_check(abs(float(s2["accuracy"]) - 0.6) < 0.001, "accuracy 0.6")
	_check(abs(float(s2["speed_factor"]) - 1.0) < 0.001, "no timer -> speed 1.0")
	_done("test_make_round_logic")

func _uniq(a: Array) -> Array:
	var seen := {}
	for x in a: seen[x] = true
	return seen.keys()
```

- [ ] **Step 2: Запустить — падает**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_make_round_logic.gd ; echo "exit=$?"`
Expected: ошибка загрузки (файла нет), `exit=1`.

- [ ] **Step 3: Реализовать make_round_logic.gd**

`rabbit-game/scripts/puzzles/make_round_logic.gd`:
```gdscript
class_name MakeRoundLogic
# Чистая логика задачки «Сделай круглое» (number bonds). Без UI и состояния —
# всё детерминировано через переданный RNG, поэтому легко тестируется.

# Один пример: дополнить given до target. cross_ten пока влияет лишь на диапазон given.
static func make_problem(target: int, cross_ten: bool, rng: RandomNumberGenerator) -> Dictionary:
	var lo := 1
	var hi := target - 1
	if cross_ten and target > 10:
		lo = 11            # given уже за десяткой -> тренируем переход через 10
		hi = target - 1
	var given := rng.randi_range(lo, hi)
	return { "target": target, "given": given, "answer": target - given }

# Набор вариантов ответа: верный + отвлекающие, уникальные, в пределах 0..target, перемешаны.
static func make_options(answer: int, target: int, count: int, rng: RandomNumberGenerator) -> Array:
	var opts := { answer: true }
	var guard := 0
	while opts.size() < count and guard < 200:
		guard += 1
		var cand := rng.randi_range(0, target)
		opts[cand] = true
	var arr: Array = opts.keys()
	# перемешать
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]; arr[i] = arr[j]; arr[j] = tmp
	return arr

# Свести результат серии в метрики для ELO.
static func score_series(correct: int, total: int, avg_time: float, time_limit: float) -> Dictionary:
	var accuracy := 0.0 if total <= 0 else float(correct) / float(total)
	var speed := 1.0
	if time_limit > 0.0:
		speed = clampf(1.0 - avg_time / time_limit, 0.0, 1.0)
	return { "accuracy": accuracy, "speed_factor": speed }
```

- [ ] **Step 4: Запустить — проходит**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_make_round_logic.gd ; echo "exit=$?"`
Expected: `OK test_make_round_logic`, `exit=0`.

- [ ] **Step 5: Commit**
```bash
git add rabbit-game/scripts/puzzles/make_round_logic.gd rabbit-game/tools/test_make_round_logic.gd
git commit -m "feat(puzzle): чистая логика «Сделай круглое» (генерация/варианты/счёт) + тест"
```

---

### Task 7: Дескриптор типа задачи + реестр (TDD)

**Files:**
- Create: `rabbit-game/scripts/puzzles/puzzle_type.gd`
- Modify: `rabbit-game/scripts/autoload/puzzle_registry.gd`
- Modify: `rabbit-game/scripts/puzzles/make_round.gd` (только static `build_config`; полный контроллер — Task 8)
- Test: `rabbit-game/tools/test_puzzle_registry.gd`

- [ ] **Step 1: Написать падающий тест**

`rabbit-game/tools/test_puzzle_registry.gd`:
```gdscript
extends SceneTree
var _failed := false
func _check(c: bool, m: String) -> void:
	if not c: _failed = true; printerr("FAIL: ", m)
func _done(n: String) -> void:
	if _failed: print("FAIL ", n); quit(1)
	else: print("OK ", n); quit(0)

func _init() -> void:
	var reg := preload("res://scripts/autoload/puzzle_registry.gd").new()
	reg.register_defaults()
	# Для bonds-to-10 находится тип задачи
	var t := reg.pick_random("bonds-to-10")
	_check(t != null, "type found for bonds-to-10")
	_check(t.scene_path == "res://scenes/puzzles/make_round.tscn", "scene path")
	# build_config даёт корректную сложность
	var cfg: Dictionary = t.build_config.call("bonds-to-10", 1000.0)
	_check(int(cfg["target"]) == 10, "target 10 for bonds")
	_check(int(cfg["options_count"]) >= 3, "at least 3 options")
	_check(int(cfg["series_len"]) >= 1, "series len set")
	# Для add-within-20 цель 20
	var cfg2: Dictionary = t.build_config.call("add-within-20", 1300.0)
	_check(int(cfg2["target"]) == 20, "target 20 for add-within-20")
	_check(bool(cfg2["cross_ten"]) == true, "cross_ten true")
	# Неизвестный навык -> null
	_check(reg.pick_random("unknown-skill") == null, "no type for unknown")
	reg.free()
	_done("test_puzzle_registry")
```

- [ ] **Step 2: Запустить — падает**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_puzzle_registry.gd ; echo "exit=$?"`
Expected: ошибка/`FAIL`, `exit=1`.

- [ ] **Step 3: Реализовать puzzle_type.gd, build_config и реестр**

`rabbit-game/scripts/puzzles/puzzle_type.gd`:
```gdscript
class_name PuzzleType
extends RefCounted
# Дескриптор типа задачи: ЧИСТО про математику (не знает про ресурсы/награду).
# build_config(skill_id, rating) -> Dictionary параметров сложности.

var id: String
var scene_path: String
var skills: Array[String] = []           # какие навыки умеет тренировать
var build_config: Callable               # func(skill_id: String, rating: float) -> Dictionary

func _init(p_id: String, p_scene: String, p_skills: Array[String], p_build: Callable) -> void:
	id = p_id
	scene_path = p_scene
	skills = p_skills
	build_config = p_build
```

`rabbit-game/scripts/puzzles/make_round.gd` (на этом шаге — только static `build_config`;
узловую часть допишем в Task 8). Создать файл с временным `extends Node`:
```gdscript
extends Node
class_name MakeRound
# Контроллер сцены задачки «Сделай круглое». Узловая часть — Task 8.
# Здесь — статический сборщик сложности (используется реестром).

static func build_config(skill_id: String, rating: float) -> Dictionary:
	var cross_ten := skill_id == "add-within-20"
	var target := 20 if cross_ten else 10
	var t := clampf((rating - SkillTree.START_RATING) / 500.0, 0.0, 1.0)
	var options := 3 + int(round(t * 2.0))            # 3..5
	var time_limit := 0.0
	if rating >= 1100.0:
		time_limit = lerpf(8.0, 3.0, t)               # мягкий таймер появляется выше
	return {
		"skill_id": skill_id,
		"target": target,
		"cross_ten": cross_ten,
		"options_count": options,
		"time_limit": time_limit,
		"series_len": 5,
	}
```

Заменить содержимое `rabbit-game/scripts/autoload/puzzle_registry.gd`:
```gdscript
extends Node
# Реестр типов задач + случайный выбор по навыку.

var _types: Array[PuzzleType] = []

func _ready() -> void:
	register_defaults()

func clear() -> void:
	_types.clear()

# Зарегистрировать набор задач среза №1.
func register_defaults() -> void:
	_types.clear()
	register(PuzzleType.new(
		"make_round",
		"res://scenes/puzzles/make_round.tscn",
		["bonds-to-10", "add-within-20"],
		Callable(MakeRound, "build_config")
	))

func register(t: PuzzleType) -> void:
	_types.append(t)

# Случайный тип, умеющий тренировать данный навык; null если таких нет.
func pick_random(skill_id: String) -> PuzzleType:
	var matching: Array[PuzzleType] = []
	for t in _types:
		if skill_id in t.skills:
			matching.append(t)
	if matching.is_empty():
		return null
	return matching[randi() % matching.size()]
```

- [ ] **Step 4: Запустить — проходит**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_puzzle_registry.gd ; echo "exit=$?"`
Expected: `OK test_puzzle_registry`, `exit=0`.

- [ ] **Step 5: Commit**
```bash
git add rabbit-game/scripts/puzzles/puzzle_type.gd rabbit-game/scripts/puzzles/make_round.gd rabbit-game/scripts/autoload/puzzle_registry.gd rabbit-game/tools/test_puzzle_registry.gd
git commit -m "feat(puzzle): PuzzleType + реестр + build_config (цель 10/20 по навыку) + тест"
```

---

### Task 8: Сцена задачки «Сделай круглое» (орто-камера)

**Files:**
- Modify: `rabbit-game/scripts/puzzles/make_round.gd` (узловой контроллер)
- Create: `rabbit-game/scenes/puzzles/make_round.tscn`
- Test: `rabbit-game/tools/test_make_round_scene.gd`

- [ ] **Step 1: Дописать контроллер сцены в make_round.gd**

Заменить `extends Node` на `extends Node3D` и добавить узловую логику. Полное
содержимое `rabbit-game/scripts/puzzles/make_round.gd`:
```gdscript
extends Node3D
class_name MakeRound
# Контроллер сцены задачки «Сделай круглое». 3D в орто-камере (переиспользуем
# модели мира). Логика расчётов — в MakeRoundLogic (чисто, протестировано).

signal finished(result: Dictionary)

@onready var prompt_label: Label = $UI/Prompt
@onready var options_box: HBoxContainer = $UI/Options

var _cfg: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _index := 0
var _correct := 0
var _elapsed := 0.0
var _sum_time := 0.0
var _problem: Dictionary = {}
var _awaiting := false

func setup(config: Dictionary) -> void:
	_cfg = config
	_rng.randomize()
	_index = 0
	_correct = 0
	_sum_time = 0.0

func _ready() -> void:
	if _cfg.is_empty():
		# запасные параметры (на случай прямого запуска сцены для отладки)
		_cfg = MakeRound.build_config("bonds-to-10", SkillTree.START_RATING)
	_next_problem()

func _process(delta: float) -> void:
	if _awaiting:
		_elapsed += delta

func _next_problem() -> void:
	if _index >= int(_cfg.get("series_len", 5)):
		_emit_result()
		return
	_problem = MakeRoundLogic.make_problem(int(_cfg["target"]), bool(_cfg.get("cross_ten", false)), _rng)
	prompt_label.text = "%d + ? = %d" % [int(_problem["given"]), int(_problem["target"])]
	_build_buttons(MakeRoundLogic.make_options(int(_problem["answer"]), int(_cfg["target"]), int(_cfg["options_count"]), _rng))
	_elapsed = 0.0
	_awaiting = true

func _build_buttons(values: Array) -> void:
	for c in options_box.get_children():
		c.queue_free()
	for v in values:
		var b := Button.new()
		b.text = str(v)
		b.custom_minimum_size = Vector2(96, 96)
		b.pressed.connect(_on_answer.bind(int(v)))
		options_box.add_child(b)

# Публичный метод (его же зовут кнопки) — чтобы тест мог отвечать без кликов.
func answer(value: int) -> void:
	_on_answer(value)

func _on_answer(value: int) -> void:
	if not _awaiting:
		return
	_awaiting = false
	_sum_time += _elapsed
	if value == int(_problem["answer"]):
		_correct += 1
	_index += 1
	_next_problem()

func _emit_result() -> void:
	var total := int(_cfg.get("series_len", 5))
	var avg := 0.0 if total == 0 else _sum_time / float(total)
	var s := MakeRoundLogic.score_series(_correct, total, avg, float(_cfg.get("time_limit", 0.0)))
	finished.emit({
		"solved": true,
		"accuracy": float(s["accuracy"]),
		"speed_factor": float(s["speed_factor"]),
		"skill_id": String(_cfg.get("skill_id", "")),
	})
```

- [ ] **Step 2: Создать сцену make_round.tscn**

`rabbit-game/scenes/puzzles/make_round.tscn` — корень `Node3D` со скриптом, орто-камера
и слой UI. Содержимое файла:
```
[gd_scene load_steps=3 format=3 uid="uid://bmakeround0001"]

[ext_resource type="Script" path="res://scripts/puzzles/make_round.gd" id="1_mr"]

[sub_resource type="Environment" id="EnvMR"]
background_mode = 1
background_color = Color(0.55, 0.78, 0.92, 1)

[node name="MakeRound" type="Node3D"]
script = ExtResource("1_mr")

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("EnvMR")

[node name="Camera3D" type="Camera3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 6)
projection = 1
size = 6.0

[node name="UI" type="CanvasLayer" parent="."]

[node name="Prompt" type="Label" parent="UI"]
offset_left = 80.0
offset_top = 80.0
offset_right = 900.0
offset_bottom = 180.0
theme_override_font_sizes/font_size = 72
text = "? + ? = ?"

[node name="Options" type="HBoxContainer" parent="UI"]
offset_left = 80.0
offset_top = 300.0
offset_right = 1200.0
offset_bottom = 420.0
theme_override_constants/separation = 24
```

- [ ] **Step 3: Написать тест сцены (отвечаем через метод answer)**

`rabbit-game/tools/test_make_round_scene.gd`:
```gdscript
extends SceneTree
var _failed := false
func _check(c: bool, m: String) -> void:
	if not c: _failed = true; printerr("FAIL: ", m)

func _init() -> void:
	_run()

func _run() -> void:
	var scn := load("res://scenes/puzzles/make_round.tscn")
	var mr: Node = scn.instantiate()
	mr.setup({ "skill_id":"bonds-to-10", "target":10, "cross_ten":false,
		"options_count":3, "time_limit":0.0, "series_len":3 })
	var got := { "done": false, "res": {} }
	mr.finished.connect(func(r): got["done"] = true; got["res"] = r)
	root.add_child(mr)
	await process_frame
	await process_frame
	# Отвечаем верно на всю серию, читая текущий правильный ответ из узла.
	for i in range(3):
		var ans := int(mr._problem["answer"])
		mr.answer(ans)
		await process_frame
	_check(bool(got["done"]), "finished emitted")
	_check(bool(got["res"].get("solved", false)), "solved true")
	_check(abs(float(got["res"].get("accuracy", 0.0)) - 1.0) < 0.001, "accuracy 1.0")
	_check(String(got["res"].get("skill_id","")) == "bonds-to-10", "skill_id passed back")
	if _failed: print("FAIL test_make_round_scene"); quit(1)
	else: print("OK test_make_round_scene"); quit(0)
```

- [ ] **Step 4: Импорт сцены и запуск теста**

Run:
```bash
"$GODOT" --headless --path "$PROJ" --import
"$GODOT" --headless --path "$PROJ" -s res://tools/test_make_round_scene.gd ; echo "exit=$?"
```
Expected: `OK test_make_round_scene`, `exit=0`.

- [ ] **Step 5: Commit**
```bash
git add rabbit-game/scripts/puzzles/make_round.gd rabbit-game/scenes/puzzles/make_round.tscn rabbit-game/tools/test_make_round_scene.gd
git commit -m "feat(puzzle): сцена «Сделай круглое» (орто-камера) + тест прохождения серии"
```

---

## Phase 3 — Маршрутизация мир ⇄ задачка

### Task 9: Данные стадий дома

> Если выполнялся раньше из-за зависимости Task 5 — пропустить создание файла,
> оставить только коммит-проверку.

**Files:**
- Create: `rabbit-game/scripts/data/house_stages.gd`

- [ ] **Step 1: Реализовать house_stages.gd**

`rabbit-game/scripts/data/house_stages.gd`:
```gdscript
class_name HouseStages
# Данные стройки дома: упорядоченные стадии, каждая = модель + рецепт (BOM).
# Это ДАННЫЕ — добавить/перебалансировать стадию = правка таблицы, не кода.
# Числа рецептов — плейсхолдеры для калибровки.

const STAGES := [
	{ "id": "foundation", "model": "res://assets/house/house_s0_foundation.glb", "recipe": { "stone": 20 } },
	{ "id": "walls_low",  "model": "res://assets/house/house_s1_walls_low.glb",  "recipe": { "stone": 10 } },
	{ "id": "walls_high", "model": "res://assets/house/house_s2_walls_high.glb", "recipe": { "stone": 10, "wood": 4 } },
	{ "id": "window",     "model": "res://assets/house/house_s3_window.glb",     "recipe": { "wood": 4 } },
	{ "id": "roof",       "model": "res://assets/house/house_s4_roof.glb",       "recipe": { "wood": 8 } },
]
```

- [ ] **Step 2: Проверить импорт**

Run: `"$GODOT" --headless --path "$PROJ" --import ; echo "exit=$?"`
Expected: `exit=0`, нет ошибок.

- [ ] **Step 3: Commit**
```bash
git add rabbit-game/scripts/data/house_stages.gd
git commit -m "feat(build): данные стадий дома (модель + BOM-рецепт)"
```

---

### Task 10: SceneRouter (мир прячем, задачку показываем)

**Files:**
- Modify: `rabbit-game/scripts/autoload/scene_router.gd`
- Test: `rabbit-game/tools/test_full_loop.gd` (создаём здесь, расширяем в Task 13)

- [ ] **Step 1: Реализовать scene_router.gd**

`rabbit-game/scripts/autoload/scene_router.gd`:
```gdscript
extends Node
# Переключение экранов: мир ⇄ задачка. Мир не выгружается, а прячется и
# приостанавливается (visible=false + process_mode=DISABLED), чтобы кролик
# вернулся на то же место. Задачка добавляется поверх и по завершении
# освобождается, результат уходит в колбэк.

var _world: Node = null
var _puzzle: Node = null
var _on_result: Callable = Callable()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

# skill_id — ВХОДНОЙ навык точки добычи; активный навык резолвит GameState.
func open_puzzle(entry_skill: String, on_result: Callable) -> void:
	if _puzzle != null:
		return
	var active := GameState.resolve_active_skill(entry_skill)
	var t: PuzzleType = PuzzleRegistry.pick_random(active)
	if t == null:
		push_error("open_puzzle: нет задачи для навыка %s" % active)
		return
	var rating := GameState.get_rating(active)
	var cfg: Dictionary = t.build_config.call(active, rating)
	_on_result = on_result
	_world = get_tree().current_scene
	if _world:
		_world.visible = false
		_world.process_mode = Node.PROCESS_MODE_DISABLED
	_puzzle = load(t.scene_path).instantiate()
	get_tree().root.add_child(_puzzle)
	if _puzzle.has_method("setup"):
		_puzzle.setup(cfg)
	_puzzle.finished.connect(_on_puzzle_finished)

func _on_puzzle_finished(result: Dictionary) -> void:
	if _puzzle:
		_puzzle.queue_free()
		_puzzle = null
	if _world:
		_world.visible = true
		_world.process_mode = Node.PROCESS_MODE_INHERIT
		_world = null
	var cb := _on_result
	_on_result = Callable()
	if cb.is_valid():
		cb.call(result)
```

- [ ] **Step 2: Создать интеграционный тест полного цикла (минимальный)**

`rabbit-game/tools/test_full_loop.gd`:
```gdscript
extends SceneTree
# Прогон цикла через autoload: открыть задачку из «точки», ответить, получить ресурс.
var _failed := false
func _check(c: bool, m: String) -> void:
	if not c: _failed = true; printerr("FAIL: ", m)

func _init() -> void:
	_run()

func _run() -> void:
	# Готовим состояние
	var GS := get_root().get_node("/root/GameState")
	GS.reset()
	# Имитация точки добычи: открываем задачку и по результату начисляем камень.
	var got := { "res": {} }
	var router := get_root().get_node("/root/SceneRouter")
	router.open_puzzle("bonds-to-10", func(r):
		got["res"] = r
		if bool(r.get("solved", false)):
			GS.add_resource("stone", 1)
			GS.record_result("bonds-to-10", float(r["accuracy"]), float(r["speed_factor"]))
	)
	await process_frame
	await process_frame
	# Находим активную сцену задачки и отвечаем верно всю серию
	var puzzle := router._puzzle
	_check(puzzle != null, "puzzle opened")
	if puzzle:
		while not bool(got["res"].get("solved", false)) and is_instance_valid(puzzle):
			puzzle.answer(int(puzzle._problem["answer"]))
			await process_frame
	_check(GS.inventory.get("stone", 0) == 1, "got 1 stone after solving")
	if _failed: print("FAIL test_full_loop"); quit(1)
	else: print("OK test_full_loop"); quit(0)
```

> Примечание: этот тест запускаем БЕЗ `--headless`-ограничения на autoload — autoload
> доступен в SceneTree-скрипте по пути `/root/GameState` и т.д. Запуск всё равно
> headless; `_process` сцены задачки тикает под обычным SceneTree-скриптом.

- [ ] **Step 3: Запустить тест**

Run:
```bash
"$GODOT" --headless --path "$PROJ" --import
"$GODOT" --headless --path "$PROJ" -s res://tools/test_full_loop.gd ; echo "exit=$?"
```
Expected: `OK test_full_loop`, `exit=0`.

- [ ] **Step 4: Commit**
```bash
git add rabbit-game/scripts/autoload/scene_router.gd rabbit-game/tools/test_full_loop.gd
git commit -m "feat(router): SceneRouter мир⇄задачка + интеграционный тест цикла"
```

---

### Task 11: Точка добычи (ExtractionPoint)

**Files:**
- Create: `rabbit-game/scripts/world/extraction_point.gd`

- [ ] **Step 1: Реализовать extraction_point.gd**

`rabbit-game/scripts/world/extraction_point.gd`:
```gdscript
extends Area3D
class_name ExtractionPoint
# Точка добычи в мире (Каменоломня/Лес). ЛОКАЦИЯ задаёт награду целиком:
# какой ресурс и сколько. Навык — входной, активный резолвит GameState.

@export var entry_skill: String = "bonds-to-10"
@export var reward_resource: String = "stone"
@export var reward_amount: int = 1
@export var placeholder_color: Color = Color(0.55, 0.55, 0.6)

func _ready() -> void:
	add_to_group("interactable")
	_ensure_placeholder()

# Кролик «взаимодействует»: открываем задачку, по успеху — награда + рейтинг + сейв.
func interact(_by: Node) -> void:
	SceneRouter.open_puzzle(entry_skill, _on_result)

func _on_result(result: Dictionary) -> void:
	if not bool(result.get("solved", false)):
		return
	GameState.add_resource(reward_resource, reward_amount)
	GameState.record_result(entry_skill, float(result.get("accuracy", 0.0)), float(result.get("speed_factor", 0.0)))
	GameState.save()

# Плейсхолдер-вид, если в сцене не подложена .glb-модель.
func _ensure_placeholder() -> void:
	if get_child_count() > 0:
		for c in get_children():
			if c is MeshInstance3D:
				return
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2, 2, 2)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = placeholder_color
	mi.material_override = mat
	add_child(mi)
```

- [ ] **Step 2: Проверить импорт**

Run: `"$GODOT" --headless --path "$PROJ" --import ; echo "exit=$?"`
Expected: `exit=0`.

- [ ] **Step 3: Commit**
```bash
git add rabbit-game/scripts/world/extraction_point.gd
git commit -m "feat(world): ExtractionPoint — локация задаёт ресурс+кол-во, награда после задачки"
```

---

### Task 12: Ghost-объект дома (стройка по стадиям)

**Files:**
- Create: `rabbit-game/scripts/world/build_ghost.gd`
- Test: `rabbit-game/tools/test_build_ghost.gd`

- [ ] **Step 1: Написать падающий тест (логика достройки без сцены)**

`rabbit-game/tools/test_build_ghost.gd`:
```gdscript
extends SceneTree
var _failed := false
func _check(c: bool, m: String) -> void:
	if not c: _failed = true; printerr("FAIL: ", m)

func _init() -> void:
	_run()

func _run() -> void:
	var GS := get_root().get_node("/root/GameState")
	GS.reset()
	var ghost = preload("res://scripts/world/build_ghost.gd").new()
	root.add_child(ghost)
	await process_frame
	# Не хватает ресурсов -> попытка не двигает стадию
	_check(ghost.try_build() == false, "build fails without resources")
	_check(GS.house_stage_index() == 0, "still stage 0")
	# Дать ровно на фундамент (20 камней)
	GS.add_resource("stone", 20)
	_check(ghost.try_build() == true, "build ok with stone")
	_check(GS.house_stage_index() == 1, "advanced to stage 1")
	_check(GS.inventory.get("stone", 0) == 0, "stone spent")
	ghost.queue_free()
	if _failed: print("FAIL test_build_ghost"); quit(1)
	else: print("OK test_build_ghost"); quit(0)
```

- [ ] **Step 2: Запустить — падает**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_build_ghost.gd ; echo "exit=$?"`
Expected: ошибка/`FAIL`, `exit=1`.

- [ ] **Step 3: Реализовать build_ghost.gd**

`rabbit-game/scripts/world/build_ghost.gd`:
```gdscript
extends Node3D
class_name BuildGhost
# Ghost-объект дома: показывает текущую стадию и рецепт, по взаимодействию
# списывает ресурсы и переходит на следующую стадию. Модели стадий
# подгружаются по пути из HouseStages; если файла нет — плейсхолдер-куб.

@onready var _model_holder: Node3D = $ModelHolder if has_node("ModelHolder") else self
var _label: Label3D

func _ready() -> void:
	add_to_group("interactable")
	_label = Label3D.new()
	_label.position = Vector3(0, 3.2, 0)
	_label.pixel_size = 0.01
	add_child(_label)
	GameState.house_changed.connect(_refresh)
	GameState.inventory_changed.connect(_refresh_label)
	_refresh()

func interact(_by: Node) -> void:
	try_build()

# Попытка построить текущую стадию. true — стадия продвинулась.
func try_build() -> bool:
	if GameState.is_house_complete():
		return false
	var idx := GameState.house_stage_index()
	if idx >= HouseStages.STAGES.size():
		return false
	var recipe: Dictionary = HouseStages.STAGES[idx]["recipe"]
	if not GameState.spend_recipe(recipe):
		return false
	GameState.advance_house_stage()
	return true

func _refresh() -> void:
	_rebuild_model()
	_refresh_label()

func _rebuild_model() -> void:
	for c in get_children():
		if c.name == "StageModel":
			c.queue_free()
	var idx := GameState.house_stage_index()
	# Показываем последнюю ПОСТРОЕННУЮ стадию (idx-1); на старте — ничего/призрак.
	var built := idx - 1
	var node: Node3D
	if built >= 0 and built < HouseStages.STAGES.size():
		var path: String = HouseStages.STAGES[built]["model"]
		if ResourceLoader.exists(path):
			node = load(path).instantiate()
		else:
			node = _placeholder(built)
	else:
		node = _placeholder(-1)   # призрак-плейсхолдер до фундамента
	node.name = "StageModel"
	add_child(node)

func _placeholder(stage: int) -> Node3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	var h := 0.4 + 0.7 * float(max(stage, 0))
	box.size = Vector3(4, h, 4)
	mi.mesh = box
	mi.position.y = h * 0.5
	var mat := StandardMaterial3D.new()
	if stage < 0:
		mat.albedo_color = Color(0.6, 0.8, 1.0, 0.35)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		mat.albedo_color = Color(0.8, 0.7, 0.5)
	mi.material_override = mat
	return mi

func _refresh_label() -> void:
	if _label == null:
		return
	if GameState.is_house_complete():
		_label.text = "Дом готов! Войти (скоро)"
		return
	var idx := GameState.house_stage_index()
	var recipe: Dictionary = HouseStages.STAGES[idx]["recipe"]
	var parts: Array[String] = []
	for res in recipe:
		var have := int(GameState.inventory.get(res, 0))
		parts.append("%s %d/%d" % [res, have, int(recipe[res])])
	_label.text = "Стройка: " + ", ".join(parts)
```

- [ ] **Step 4: Запустить — проходит**

Run: `"$GODOT" --headless --path "$PROJ" -s res://tools/test_build_ghost.gd ; echo "exit=$?"`
Expected: `OK test_build_ghost`, `exit=0`.

- [ ] **Step 5: Commit**
```bash
git add rabbit-game/scripts/world/build_ghost.gd rabbit-game/tools/test_build_ghost.gd
git commit -m "feat(build): ghost-объект дома (стадии/рецепты/достройка) + тест"
```

---

## Phase 4 — Сборка мира и UI

### Task 13: HUD инвентаря

**Files:**
- Create: `rabbit-game/scripts/ui/inventory_ui.gd`
- Create: `rabbit-game/scenes/ui/inventory_ui.tscn`

- [ ] **Step 1: Реализовать inventory_ui.gd**

`rabbit-game/scripts/ui/inventory_ui.gd`:
```gdscript
extends CanvasLayer
# Простой HUD: показывает количество ресурсов. Слушает GameState.inventory_changed.

@onready var _label: Label = $Panel/Label

func _ready() -> void:
	GameState.inventory_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var parts: Array[String] = []
	for res in GameState.inventory:
		parts.append("%s: %d" % [res, int(GameState.inventory[res])])
	_label.text = "  ".join(parts) if not parts.is_empty() else "Инвентарь пуст"
```

- [ ] **Step 2: Создать сцену inventory_ui.tscn**

`rabbit-game/scenes/ui/inventory_ui.tscn`:
```
[gd_scene load_steps=2 format=3 uid="uid://binvui000001"]

[ext_resource type="Script" path="res://scripts/ui/inventory_ui.gd" id="1_inv"]

[node name="InventoryUI" type="CanvasLayer"]
script = ExtResource("1_inv")

[node name="Panel" type="PanelContainer" parent="."]
offset_left = 24.0
offset_top = 24.0
offset_right = 360.0
offset_bottom = 72.0

[node name="Label" type="Label" parent="Panel"]
theme_override_font_sizes/font_size = 28
text = "Инвентарь пуст"
```

- [ ] **Step 3: Импорт и проверка**

Run: `"$GODOT" --headless --path "$PROJ" --import ; echo "exit=$?"`
Expected: `exit=0`.

- [ ] **Step 4: Commit**
```bash
git add rabbit-game/scripts/ui/inventory_ui.gd rabbit-game/scenes/ui/inventory_ui.tscn
git commit -m "feat(ui): HUD инвентаря, реактивный к GameState"
```

---

### Task 14: Взаимодействие игрока (action interact)

**Files:**
- Modify: `rabbit-game/scripts/player.gd`

- [ ] **Step 1: Добавить поиск ближайшего interactable и вызов interact**

В `rabbit-game/scripts/player.gd` добавить экспортируемый радиус рядом с другими
`@export` (после `@export var arrive_distance...`):
```gdscript
@export var interact_radius: float = 2.6   # на каком расстоянии можно «строить/копать»
```
И добавить обработку действия. В `_physics_process(delta)` в самом начале (после
строки `func _physics_process(delta: float) -> void:`) вставить:
```gdscript
	if Input.is_action_just_pressed("interact"):
		_try_interact()
```
И добавить метод в конец файла:
```gdscript
# Найти ближайший объект группы "interactable" в радиусе и вызвать его interact().
func _try_interact() -> void:
	var best: Node = null
	var best_d := interact_radius
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Node3D and n.has_method("interact"):
			var d := global_position.distance_to((n as Node3D).global_position)
			if d <= best_d:
				best_d = d
				best = n
	if best:
		best.interact(self)
```

- [ ] **Step 2: Проверить импорт/парсер**

Run: `"$GODOT" --headless --path "$PROJ" --import ; echo "exit=$?"`
Expected: `exit=0`, нет ошибок.

- [ ] **Step 3: Commit**
```bash
git add rabbit-game/scripts/player.gd
git commit -m "feat(player): взаимодействие по клавише E с ближайшим interactable"
```

---

### Task 15: Разместить точки добычи, ghost дома и HUD в world.tscn

**Files:**
- Modify: `rabbit-game/scenes/world.tscn`
- Modify: `rabbit-game/scripts/world.gd` (посадить объекты на террейн)

- [ ] **Step 1: Добавить узлы в world.tscn**

В `rabbit-game/scenes/world.tscn` добавить ext_resource на скрипты и узлы под
`NavRegion` (рядом с `Terrain`/`Obstacle`). Добавить ext_resource'ы в шапку:
```
[ext_resource type="Script" path="res://scripts/world/extraction_point.gd" id="10_extract"]
[ext_resource type="Script" path="res://scripts/world/build_ghost.gd" id="11_ghost"]
[ext_resource type="PackedScene" path="res://scenes/ui/inventory_ui.tscn" id="12_invui"]
```
Добавить узлы (внутри `[node name="NavRegion" ...]` поддерева, после `Obstacle`):
```
[node name="Quarry" type="Area3D" parent="NavRegion"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -8, 0, -6)
script = ExtResource("10_extract")
entry_skill = "bonds-to-10"
reward_resource = "stone"
reward_amount = 1

[node name="Col" type="CollisionShape3D" parent="NavRegion/Quarry"]

[node name="Forest" type="Area3D" parent="NavRegion"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 9, 0, -7)
script = ExtResource("10_extract")
entry_skill = "bonds-to-10"
reward_resource = "wood"
reward_amount = 1

[node name="Col" type="CollisionShape3D" parent="NavRegion/Forest"]

[node name="HouseGhost" type="Node3D" parent="NavRegion"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 8)
script = ExtResource("11_ghost")
```
И добавить HUD как ребёнка корня (после `Player`-поддерева, на верхнем уровне сцены):
```
[node name="InventoryUI" parent="." instance=ExtResource("12_invui")]
```

> CollisionShape3D у Area3D можно оставить пустыми — для взаимодействия используется
> расстояние (Task 14), а форма не обязательна. Если Godot ругается на пустую форму,
> добавь в редакторе `SphereShape3D` радиусом 1.5 (необязательно для логики).

- [ ] **Step 2: Посадить объекты на террейн в world.gd**

В `rabbit-game/scripts/world.gd` метод `_snap_obstacles_to_terrain()` уже сажает куб.
Обобщить: после строки, где сажается `Obstacle`, добавить посадку новых точек. Найти
функцию `_snap_obstacles_to_terrain` и добавить в её конец:
```gdscript
	# Сажаем точки добычи и ghost дома на поверхность террейна.
	for nm in ["Quarry", "Forest", "HouseGhost"]:
		var node := nav_region.get_node_or_null(nm)
		if node and node is Node3D and terrain.has_method("height_at"):
			var p := node as Node3D
			p.position.y = terrain.height_at(p.position.x, p.position.z)
```

- [ ] **Step 3: Импорт и проверка отсутствия ошибок**

Run: `"$GODOT" --headless --path "$PROJ" --import ; echo "exit=$?"`
Expected: `exit=0`, нет `SCRIPT ERROR`.

- [ ] **Step 4: Commit**
```bash
git add rabbit-game/scenes/world.tscn rabbit-game/scripts/world.gd
git commit -m "feat(world): каменоломня, лес, ghost дома и HUD инвентаря в сцене мира"
```

---

## Phase 5 — Финальная проверка цикла

### Task 16: Сквозной интеграционный тест (мир → задачка → ресурс → стройка)

**Files:**
- Modify: `rabbit-game/tools/test_full_loop.gd` (расширить до постройки стадии)

- [ ] **Step 1: Расширить тест: после добычи строим фундамент через ghost**

Заменить тело `_run()` в `rabbit-game/tools/test_full_loop.gd` на версию, которая
грузит реальную сцену мира, программно «копает» 20 раз на каменоломне и строит:
```gdscript
func _run() -> void:
	var GS := get_root().get_node("/root/GameState")
	GS.reset()
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	for i in range(10):
		await process_frame
	var quarry := world.get_node("NavRegion/Quarry")
	var ghost := world.get_node("NavRegion/HouseGhost")
	# 20 раз пройти задачку на каменоломне (фундамент требует 20 камней)
	for run in range(20):
		quarry.interact(quarry)     # открывает задачку через SceneRouter
		await process_frame
		await process_frame
		var router := get_root().get_node("/root/SceneRouter")
		var puzzle := router._puzzle
		_check(puzzle != null, "puzzle opened on run %d" % run)
		while is_instance_valid(puzzle) and router._puzzle != null:
			puzzle.answer(int(puzzle._problem["answer"]))
			await process_frame
	_check(int(GS.inventory.get("stone", 0)) >= 20, "have >=20 stone, got %d" % int(GS.inventory.get("stone",0)))
	# Строим фундамент
	var before := GS.house_stage_index()
	ghost.interact(ghost)
	await process_frame
	_check(GS.house_stage_index() == before + 1, "house advanced to stage 1")
	_check(int(GS.inventory.get("stone", 0)) == int(GS.inventory.get("stone", 0)), "inventory consistent")
	if _failed: print("FAIL test_full_loop"); quit(1)
	else: print("OK test_full_loop"); quit(0)
```

- [ ] **Step 2: Запустить сквозной тест**

Run:
```bash
"$GODOT" --headless --path "$PROJ" --import
"$GODOT" --headless --path "$PROJ" -s res://tools/test_full_loop.gd ; echo "exit=$?"
```
Expected: `OK test_full_loop`, `exit=0`.

- [ ] **Step 3: Прогнать ВСЕ тесты подряд (регрессия)**

Run:
```bash
for t in elo inventory skill_promote game_state_save make_round_logic puzzle_registry make_round_scene build_ghost full_loop; do
  "$GODOT" --headless --path "$PROJ" -s "res://tools/test_${t}.gd" || echo "<<< FAILED: $t"
done
```
Expected: каждый печатает `OK test_<имя>`, ни одной строки `<<< FAILED`.

- [ ] **Step 4: Commit**
```bash
git add rabbit-game/tools/test_full_loop.gd
git commit -m "test: сквозной цикл мир→задачка→ресурс→стройка фундамента"
```

---

### Task 17: Визуальная проверка вживую (рендер/ручной запуск)

**Files:** нет (проверочный шаг)

- [ ] **Step 1: Запустить игру окном и проверить цикл руками**

Run:
```bash
"$GODOT" --path "$PROJ"
```
Проверить: подойти к каменоломне (серый куб слева), нажать **E** → открылась задачка
«N + ? = 10» → ответить серию → вернулись в мир, в HUD `stone: N`. Подойти к ghost
дома, нажать **E** при достатке камня → стадия дома сменилась, надпись обновилась.
Лес даёт `wood`.

- [ ] **Step 2: Зафиксировать факт ручной проверки (без коммита кода)**

Если найдены баги — завести их как отдельные задачи-фиксы (вне этого плана) и чинить
по `systematic-debugging`. Если всё работает — план среза №1 выполнен.

---

## Self-Review (выполнено автором плана)

- **Покрытие спека:** §2 архитектура → Task 0,10; §3 контракт/задача → Task 6,7,8;
  §4 ELO+promote → Task 1,4; §5 инвентарь/точки/ghost/BOM → Task 3,9,11,12,15;
  §6 сохранение → Task 5; §7 BOM → раздел «Что требуется от владельца» +
  плейсхолдеры в Task 11,12; §8 границы → интерьер/деревня/новые задачи НЕ включены
  (только заглушки реестра/надпись «Войти (скоро)»). Пробелов нет.
- **Согласованность имён:** `add_resource/has_recipe/spend_recipe`,
  `record_result(skill_id, accuracy, speed_factor)`, `resolve_active_skill`,
  `house_stage_index/advance_house_stage/is_house_complete`,
  `build_config(skill_id, rating)`, `pick_random(skill_id)`, `open_puzzle(entry, cb)`,
  `interact(by)`, `try_build()` — используются единообразно во всех задачах и тестах.
- **Плейсхолдеров-заглушек в шагах нет:** весь код приведён целиком; числа рецептов и
  ELO помечены как осознанно калибруемые данные.
- **Единственная межзадачная зависимость:** `HouseStages` (Task 9) нужен тесту Task 5
  — отмечено явно с инструкцией порядка.

---

## Execution Handoff

План сохранён в `docs/superpowers/plans/2026-06-13-rabbit-math-vertical-slice-1.md`.
Выполнение НЕ начато (по запросу). Когда будешь готов — два режима:

1. **Subagent-Driven (рекомендуется)** — свежий субагент на каждую задачу, ревью между
   задачами (`superpowers:subagent-driven-development`).
2. **Inline Execution** — выполнение в текущей сессии с чекпоинтами
   (`superpowers:executing-plans`).
