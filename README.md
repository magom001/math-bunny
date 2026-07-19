# 🐰 Math Bunny

> A **non‑profit**, open educational game with an RPG twist — built to make
> learning something kids *want* to do, not something they're told to do.
> It **starts with mental math**, and is designed to grow into other subjects
> over time.

Math Bunny hides real teaching methods inside a cozy 3D adventure. The child
thinks they're exploring a world, gathering resources and building a home — but
every "job" is really a carefully designed learning exercise. The pedagogy is
invisible.

**The long‑term goal is an education platform, not a single math app.** Math is
where we start — it has clear, well‑studied methods and is easy to gamify — but
the architecture (a world full of activities, each one a self‑contained
"mini‑game" plugged into a shared progress system) is built so new subjects and
new activities can be added indefinitely. Reading, spelling, geography, music,
logic, languages — the world can keep growing. There's no fixed finish line.

It's also **not aimed at one narrow age.** We're starting with early mental math
(roughly primary‑school level) because that's the first audience and the easiest
to validate, but difficulty adapts per‑child, and new subjects will bring their
own age ranges. The aim is a game any kid can grow *with*.

This is a passion project. There is **no money, no ads, no data harvesting, no
in‑app purchases** — and there never will be. See [SUPPORT.md](SUPPORT.md) if you'd
like to help (we need parents, artists, animators, and tutors much more than coders!).

---

## Screenshots

> Early vertical slice. Visuals and UI are placeholders and will change a lot.

| The world | A mini‑game (Number Bonds) | Correct answer + timer |
|---|---|---|
| ![Rabbit in the meadow next to the quarry, with an inventory HUD](docs/screenshots/world.jpg) | ![Number bonds: make 10 from 4 and ?](docs/screenshots/number-bonds.jpg) | ![Correct answer 6, with the soft per‑question timer bar](docs/screenshots/number-bonds-correct.jpg) |

*(The translucent “ELO (debug)” text top‑left is a developer overlay and only
appears in debug builds.)*

---

## The idea

We start with **math** because the methods are well‑studied and easy to gamify.
The teaching method (see [docs/project.md](docs/project.md)) combines two
established approaches:

- **Singapore method (CPA: Concrete → Pictorial → Abstract)** — for deep
  understanding of *what* an operation means.
- **Mental arithmetic (Soroban‑style)** — for speed and visualization.

The game wrapper (see [docs/ux-concept.md](docs/ux-concept.md)) turns each method
into a game mechanic, so the child trains number sense through quests instead of
worksheets:

| Method | Game mechanic |
|---|---|
| Number bonds / "make 10" | Mini‑game at a resource node |
| Scaffolding (fading hints) | Difficulty adapts to the child (ELO) |
| Speed practice (< 1.5 s) | A soft, optional per‑question timer |
| Reward loop | Solve a task → earn resources → build |

The key point: a "mini‑game" is just an activity plugged into a shared progress
system (difficulty rating, rewards, inventory). Nothing about that contract is
math‑specific — a spelling, geography, or music activity drops into the exact
same slots. **Math is the first subject, not the only one.**

### The core loop (current vertical slice)

```
Rabbit explores a 3D world
  → runs into a resource node (the Quarry or Grove)
  → a random math mini‑game starts (Number Bonds)
  → solves a short series of problems (difficulty tuned to the child via ELO)
  → earns stone or wood into the inventory
  → spends resources to build a rabbit home through four visible stages
  → enters the finished home's empty interior
```

---

## Current status

**Pre‑alpha — a thin vertical slice.** What works today:

- 🐰 Click‑to‑move + WASD rabbit in a toon‑shaded 3D world (terrain, pond, grass).
- ⛏️ **Quarry** node: pulses when you approach, walk into it to enter a mini‑game.
- 🔢 **Number Bonds** mini‑game ("make 10 / make 20") — the first real math task.
- 📈 **Adaptive difficulty (ELO)** per skill, with a soft per‑question timer that
  appears only once the child is ready.
- 🎒 **Inventory** + rewards: the quarry grants stone and the grove grants wood.
- 🏡 **Rabbit home construction** — ghost plot, four resource recipes, animated
  stage changes, persistent progress, and an enterable wooden interior.
- 🪑 **Interior placeholders** for future bed, table, storage, and fireplace upgrades.
- 🎨 A single **toon design system / palette** and global UI theme.
- 🌍 **Localization** (English + Russian) via a simple CSV.

It is **not** a finished game. Most of [docs/ux-concept.md](docs/ux-concept.md) — the world
map, multiple regions, more mini‑games, furniture, and home upgrades — is still ahead.

---

## Tech

- **Engine:** [Godot 4.7](https://godotengine.org/) (Forward+), GDScript.
- **Project:** [`game/`](game/)
- No external plugins or downloads are required to run the slice. The rabbit and
  generated rabbit-house GLB are bundled; the editable Blender source is also in-repo.

### Run it

1. Install [Godot 4.7+](https://godotengine.org/download).
2. Open `game/project.godot` in the editor and press **Play**, or from a
   terminal:
   ```bash
   # macOS example
   /Applications/Godot.app/Contents/MacOS/Godot --path game
   ```

### Run the headless tests

The logic (ELO, inventory, mini‑game flow, world generation) is covered by
headless test scenes:

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT" --headless --path game --import        # first time only
for t in test_game_state test_number_bonds test_quarry test_world_visuals test_house; do
  "$GODOT" --headless --path game res://tools/$t.tscn
done
```

Each prints `OK <name>` (exit 0) or `FAIL <name>` (exit 1).

---

## Repository layout

```
docs/               # design docs, specs, plans, screenshots
  project.md        # the teaching methodology (the "why")
  ux-concept.md     # the full game/UX vision ("Mathlandia")
game/               # the Godot project (the playable slice)
  scripts/          # gameplay + autoloads (GameState, Palette, SceneRouter, …)
  scenes/           # world + mini‑game scenes
  assets/house/     # staged house GLB + editable Blender source
  shaders/          # toon / water / grass / outline shaders
  locale/           # ui.csv → translations
  tools/            # headless tests + screenshot helpers
```

---

## Contributing & helping out

We'd love help — and not only from programmers. If you're a **3D artist,
animator, concept artist, teacher/tutor, or simply a parent** with ideas, please
read **[SUPPORT.md](SUPPORT.md)**.

---

## License & ethics

- **Non‑profit, forever.** No ads, no tracking, no monetization.
- **License:** [CC BY‑NC‑SA 4.0](LICENSE.md) — share and adapt freely, but
  **never for commercial gain or profit.** Derivatives must stay free and
  non‑commercial under the same license, with attribution.
- Made for kids, so it follows kid‑safe, accessible design (no punishing
  "wrong!" red‑X shaming, large touch targets, color is never the only signal).
- Third‑party assets (e.g. bundled models/fonts/sounds) remain under their own
  licenses.
