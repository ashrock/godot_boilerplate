# EMPANADA game: instructions for AI assistants

<!-- setup:start -->
## First: set up the game (once, before any game code)

This folder is still the EMPANADA game template. Ask the developer three things:

1. The game's name
2. 2D or 3D
3. Portrait or landscape

Then run, with their answers (the first line imports the fresh download; skip it if the project was opened in
Godot already):

```bash
godot --headless --import --path .
godot --headless --path . -s tools/new_game.gd -- --name "Bamboo Run" --mode 2d --orientation portrait
```

It names the project, installs a small working starter game for that choice, removes the parts the game won't use,
trims this file to the rules for that kind of game, and runs the tests. Build the developer's game by changing the
starter step by step, not from scratch.
<!-- setup:end -->

## What this is

An EMPANADA mini game: a Godot 4.7.2 web export that runs inside the EMPANADA app's WebView, on phones. Everything
outside the game (player, saves, scores, purchases, sharing, analytics) goes through the Platform SDK. Every rule
here was measured on a real phone. The full guide is `docs/GAME-DEV-GUIDE.md`: read it before you build; the
evidence for each rule is in `docs/RENDERING.md`.

## How to work

1. Change the starter game (`scenes/screens/GameScreen/`, `scripts/game/`) a step at a time.
2. After each step run the checks below. A change is done only when the tests pass, the budget check shows no FAIL,
   and the export works.
3. Check the running game, not only the tests: keep the game's autoplay working (`scripts/game/AutoPlayer.gd`, a bot
   that taps like a finger; change its `pick()` as the game changes), record a run with it and look at the frames.
   A grey model or a missing effect shows only there.
4. Before the game ships, go through the submission checklist (section 10 of `docs/GAME-DEV-GUIDE.md`) and test on a
   phone.

```bash
godot --headless --import --path .                      # a fresh checkout: import everything first
godot --headless --editor --path . --quit                # after adding scripts with class_name: refresh the class list
godot --headless --path . -s tests/RunTests.gd          # every test, the budget check included
godot --headless --path . -s tools/check_budgets.gd     # the budget check's full report
bash ci/export.sh                                       # tests + budget check, then build/<id>.pck and build/manifest.json
# The game playing itself for 40 s, saved as frames build/run/f00000000.png... (opens a window; look at a few frames)
mkdir -p build/run && godot --path . --write-movie build/run/f.png --fixed-fps 10 --quit-after 400 --resolution 360x640 -- --autoplay
```

## Locked settings (don't change)

- Godot **4.7.2**, GDScript only, **Compatibility** renderer.
- Export with the **Web** preset only: single-threaded, no GDExtensions, no native plugins.
- Stretch mode `canvas_items`, aspect `expand`; orientation goes in `manifest.json`.
- `"fullscreen": true` in `manifest.json` hides the phone's status bar while the game runs. It's off by default; turn
  it on only if the developer asks. Keep menus and scores inside `SafeAreaManager`'s margins either way: the camera
  notch is still there.
- No threads (`Thread`, `WorkerThreadPool`, or anything that makes its own, like `NoiseTexture2D`): long work runs a
  little each frame.
- No direct HTTP, no `user://` saves, no camera or location: everything outside the game goes through `Platform`.
- `application/config/custom_user_dir_name` stays equal to the `id` in `manifest.json` (`tools/new_game.gd` sets
  both). All games share one browser storage in the app; the unique id keeps each game's `user://` folder apart.
- Every game opens on a Start button (`LoadingScreen` shows it; see "Loading screen"). Its tap lets the browser play
  sound, so never tell players to tap for sound, and play no sound before it.
- Sound through `AudioManager`: it mixes in Godot (not the browser's Web Audio samples, which cost twice as much and
  crackled first), drops effects past 32 a second, and plays layered music (`playMusicLayers` + `setMusicLayers`).
  Sounds made in code: `SfxSynth`. Music crackles once the game falls under ~30 fps.
- Touch through `TouchControls`: Godot's own `VirtualJoystick` and `TouchScreenButton`s feed input actions, so the
  game reads them like keys. Buttons press on a fresh tap only and sit a thumb apart; the stick sits in a shaded
  square box (`stick_box`, 45% of the height by default). Gesture code skips touches where
  `TouchControls.isOnControl()` is true. Attacks get a cooldown, so tapping faster never does more damage.
- `.pck` at most 15 MB (aim for 5 MB).

## EMPANADA kit (`addons/empanada_kit/`)

- Ready-made parts, each measured on a phone (the list is in its `README.md`): `LoadingScreen`, `ShaderWarmup`,
  `StatsOverlay`, `BatchedSprites`, `EffectShaders`, `SheetAtlas`, `CameraShake`, `TouchControls`, `AudioManager`,
  `SfxSynth`. Use them before writing your own.
<!-- only:3d -->
- 3D: `BakedCrowd`, `BatchedText3D`, `BatchedBars3D`, `ShaderBursts`.
<!-- /only -->
<!-- only:2d -->
- 2D: `TerrainTiles`, `ShaderParticles2D`, `MeleeSweep` (melee hits that don't skip), `CutoutPuppet` (characters
  drawn in parts and posed in code).
<!-- /only -->
- Never edit a file in it: a kit update replaces the whole folder. To change a part, copy it into `scenes/components/`
  with a new class name and change the copy.

## Platform SDK (`addons/platform_sdk/`)

- `Platform` autoload: `init`, `getPlayer`, `save`/`load`, `submitScore`, `purchase`, `share`, `track`, `exit`;
  signals `paused`, `resumed`, `back_requested`. Every call is awaited and never throws: check the return value and
  `Platform.last_error`. A `false` or `null` is normal (the player said no, the phone is offline), not a crash.
- Saves: JSON types only, 64 KB per slot. Use `SaveManager`, not `Platform.save` directly.
- Purchases: game currency only; show only prices the app gives you. `track()`: no personal data.
- In the editor and tests a mock answers every call, so the game runs and tests anywhere.
- Every screen connects `Platform.back_requested` to its own Back command; the last Back sends `ExitCommand`.
  `paused` stops timers, gameplay and sound; `resumed` carries on.
- `contract/envelopes.json` is shared with the app. Don't change it.

## Structure

- Three layers: screens → pure rules → data. Rules are `RefCounted`, seeded with `Mulberry32` (never
  `randi()`/`randf()`), integers only, no nodes, signals, timers, `await`, autoloads or `Platform` calls. Same seed
  and choices, same game. The starter's `CatchGame` shows the shape: state + `step()` + actions, each returning events
  the screen draws.
- Player actions are `PlayerCommand`s run by `CommandDispatcher` (the starter's `TapCommand`).
- Content numbers live in Resources (`.tres`), not in scripts.
- Naming: PascalCase scripts and classes, snake_case variables and signals, camelCase functions, CONSTANT_CASE
  constants. Every file starts with a `# File:` / `# DOCU:` header; every public function has a `# DOCU:` block.
- Reach nodes through typed `@export` variables or nodes you made in code, never `$Path` or `get_node()`.
- Add a test (`tests/Test*.gd`, extending `TestCase`) for every rule, command and SDK change.

## Loading screen (every game, no exceptions)

Every game shows `LoadingScreen` while it loads its assets and warms its shaders, effects and fonts. Never let a
player see a frozen screen or the warm-up's copies: phones keep no compiled shaders between launches, so each new
shader costs ~0.4 s on every launch.

- The first screen adds `LoadingScreen` in `_ready`, before anything else draws, and starts play only after
  `await loading.run(paths, items)` returns. `paths` = big textures and scenes to load; `items` = every material the
  screen can draw (effect pools' and batches' `.material` too) and every font size + outline it shows
  (`{"font": f, "size": 30, "outline": 8}`). The starters show how.
- On a web launch the first `LoadingScreen` ends on a **Start** button, and `run()` returns after the player taps it.
  Browsers (iOS above all) play no sound until the player touches the screen; this tap is that touch. Keep it. Turn
  it off (`start_button = false`) only when your own first screen has a Start or Play button before any sound, or for
  autoplay (the starters do this: a bot's tap can't unlock sound). Later loading screens, desktop and editor runs skip
  it on their own.
- "Every material the screen can draw" includes what appears only later or on input: a selection ring, a popup, a hit
  effect, a banner. Make those materials when the screen loads, never on first use, and warm them.
- A later screen with new shaders does the same with its own `LoadingScreen`. Aim for 8 warmed items or fewer per
  screen (~3 s), 12 at most.
- Then play every interaction once on a phone: a first-time frame of 130 ms or more is a shader that wasn't warmed.

## Rendering rules (all in `docs/GAME-DEV-GUIDE.md` section 5)

- Measure with `StatsOverlay` (fps, worst frame, draw calls, triangles, memory). Budgets per frame: ≤ 50 draw calls,
  ≤ 300,000 triangles, ≤ 64 MB of textures, textures ≤ 2048 px.
- UI: 9-slice image skins, label text changed only when its value changes, few looping animations. Masks: rectangles
  (`clip_contents`) only.
- Fonts: the project theme sets Nunito Black, and `Title` labels in Lilita One; every character you show must be in a
  font or its fallback (₱!); outlines on titles only; warm every size.
- Effects: one batch or pool per kind; every `ShaderBursts` pool sets `life`; effect noise from a texture; budget
  effects by the screen area they cover. Ready-made shaders in `addons/empanada_kit/EffectShaders/`.
- Screen shake through `CameraShake`, with a setting to turn it off. Taps pick the thing drawn nearest within 10% of
  the screen width.
- Physics: set a body's `position` before `add_child` (many bodies added at one spot make a pair for every two: a
  15 s freeze at 1,024). Keep `max_physics_steps_per_frame` at 3 (set in `project.godot`). About 512 moving rigid
  bodies or 64 walking characters stay smooth; heavy scenes can use 30 ticks with physics interpolation.
<!-- only:3d -->
- 3D: batch anything that repeats (`MultiMeshInstance3D`); low-poly (a few hundred triangles per unit); only the sun
  casts shadows, as a setting, off by default; render scale 0.75.
- 3D text: `BatchedText3D` (glyph sheet from `tools/make-glyph-atlas.py`), never a `Label3D` per number. Health bars:
  `BatchedBars3D`, shown only once hurt. Animated sprites in 3D: `BatchedSprites3D`.
- More than ~16 animated characters: bake them (`tools/BakeVat.gd` + `BakedCrowd`); one material per model.
<!-- /only -->
<!-- only:2d -->
- 2D: sprite nodes are fine up to a few hundred (Godot batches same-texture sprites); past that, `BatchedSprites2D`.
  Pack sprites into sheets (`SheetAtlas`).
- See-through pixels are the 2D cost: keep big transparent layers (fog, glows, stacked parallax) few.
- Tile maps: `TerrainTiles` (sheets from `tools/art-prep.py tileset`) picks each ground tile's edge piece from its
  neighbours; set `shadows = true` only while a shadowed light is on (one occluder per tile).
- Particles: one `ShaderParticles2D` for every emitter of a kind, not a GPUParticles2D or CPUParticles2D node each.
<!-- /only -->

## Export and testing

- `bash ci/export.sh` builds `build/<id>.pck` and `build/manifest.json` (size and hash filled in).
- Testing inside the EMPANADA app on a phone needs the EMPANADA test app: ask the EMPANADA team for access.
- Never commit or push unless the developer asks.
