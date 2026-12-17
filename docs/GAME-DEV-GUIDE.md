# EMPANADA game developer guide

Read this before you build a game for the platform. It says what every game must do to run well inside the app,
the budgets to stay under, how to do the common things the fast way, and how the checks stop a game that breaks
the rules. The evidence for every rule (phone measurements) is in `docs/RENDERING.md`'s optimization register.

Approved 2026-11-13. Numbers come from a mid-range test phone (OPPO CPH2457, Android 14, ~7 GB RAM) running games
in the app's WebView (WebGL 2, Godot's Compatibility renderer). A 2–3 GB phone hasn't been measured yet: until it
is, treat the **target** column as the budget and the **hard limit** as never-cross.

This file is the source of truth. A readable copy for people outside the repo is the Claude Doc "EMPANADA Game
Developer Guide" (https://claude.ai/artifact/1mShVWYh71AmunzdDUgTZA): change this file first, then the Doc.

## 1. Where games run, and first steps

- One Godot 4.7.2 web export per game, a `.pck` loaded into a shared engine, inside a WebView in the app.
- Everything outside the game (saves, player, purchases, scores, sharing, analytics) goes through `Platform`
  (`addons/platform_sdk/`).
- A phone's WebView is much weaker than a desktop browser: test on a phone, not only in the editor or a desktop
  browser. (Desktop headless browsers also draw some batched scenes wrong.)

First steps:
1. Download the template, then set it up: `godot --headless --import --path .` and
   `godot --headless --path . -s tools/new_game.gd`. It asks the game's name, 2D or 3D, and portrait or landscape,
   installs a working starter game, removes what the game won't use, and runs the tests. (AI assistants pass the
   answers as `-- --name "..." --mode 2d|3d --orientation portrait|landscape`.)
2. Change the starter into your game step by step, running the tests after each step:
   `godot --headless --path . -s tests/RunTests.gd`.
3. Build with `ci/export.sh` (tests + budget check, then `build/<id>.pck`).
4. Try it in the real app with the Godot Host test app (section 9).
5. Go through the submission checklist (section 10).

## 2. The Platform SDK

`Platform` (SDK 1.0.0) is an autoload. Every call is awaited and never throws: on failure it returns an empty value
and leaves `{code, message}` in `Platform.last_error`. Always check the return value: `false` or `null` is normal (the
player said no, the phone is offline), not a crash.

| Call | Returns | Notes |
|---|---|---|
| `await Platform.init()` | `PlatformSession` (player id, locale, safe-area insets), or `null` | Optional: the first other call starts the session |
| `await Platform.getPlayer()` | `PlatformPlayer` (id, display name, age band), or `null` | The app asks the player first; a refusal is `NOT_ALLOWED` |
| `await Platform.save(slot, data)` | `true` once the app has it | JSON types only, at most 64 KB per slot; offline, the app queues it and still says `true` |
| `await Platform.load(slot)` | `Dictionary`; `{}` when there is no save yet | Check `last_error` when it's empty |
| `await Platform.submitScore(board, value)` | Rank from 1; `-1` on failure | Leaderboards |
| `await Platform.purchase(sku)` | `true` when granted | The app runs In-App Purchase. Game currency only; show only prices the app gives you. Cancelled is `CANCELLED` |
| `await Platform.share(text)` | `true` when shared | The phone's share sheet (share codes) |
| `Platform.track(event, props)` | Nothing | Analytics; fire and forget. JSON types, no personal data |
| `Platform.exit(result)` | Nothing | Back to the app's game list, with a result such as `{"score": 120}` |

- A call gives up after 10 s (`TIMEOUT`); `getPlayer`, `purchase` and `share` wait up to 5 minutes (the player is
  answering a sheet). Codes: `TIMEOUT`, `NOT_ALLOWED`, `CANCELLED`, `INVALID`, `OFFLINE`, `UNSUPPORTED`, `INTERNAL`.
- Saves: use `SaveManager` (slot `main`, read once at startup, saved on every change), not `Platform.save` directly:
  `await SaveManager.waitLoaded()`, `SaveManager.getValue("coins", 0)`, `SaveManager.setValue("coins", 10)`. Never
  `user://` files or `.tres` saves: WebView storage can be wiped, and a changed resource file can run code.
- Screens and managers call `Platform`; the rules (the pure simulation) never do.
- In the editor and in tests `Platform` uses a mock that answers every call; in the app, a web bridge.

## 3. Game lifecycle

| When | Platform sends | Your game does |
|---|---|---|
| The app goes to the background | `paused` | Stop timers, gameplay and sound (`AudioManager` pauses music) |
| The app comes back | `resumed` | Carry on where it stopped |
| The phone's Back button | `back_requested` | Run the current screen's Back command; on the first screen, `ExitCommand` |
| The player leaves (Home, the last Back) | — | `CommandDispatcher` runs `ExitCommand.new({"score": score})` → `Platform.exit(result)` |

- Every screen connects `Platform.back_requested` to its own Back command when it opens and disconnects on close.
- Every game opens on a **Start** button: on a web launch the first `LoadingScreen` ends on it, and its tap lets the
  browser play sound. So never tell players to tap for sound. Play everything through `AudioManager` and nothing
  before Start (music asked for earlier starts on that tap; sound effects before it are dropped). Never start your
  own `AudioStreamPlayer` at load.
- `SafeAreaManager` keeps each screen's root `Control` clear of the notch and home bar (`safe_area_root`,
  `safe_area_spacer`).
- Start every game on `LoadingScreen`: it loads big textures and warms every shader, effect and font size one a frame
  while its bar fills (rules 9, 10, 16, 26).

## 4. Platform limits (locked)

| Setting | Standard | Why |
|---|---|---|
| Godot | 4.7.2, the pinned version | One shared engine build |
| Export | The template's Web preset, single-threaded | Works in every phone's WebView, iPhones included |
| Renderer | Compatibility (WebGL 2) | The only one the web export supports |
| Language | GDScript only | C# can't export to the web |
| GDExtensions, native plugins | Not allowed | They break the shared engine |
| Threads | None: no `Thread`, `WorkerThreadPool`, or anything that makes its own (`NoiseTexture2D`) | Single-threaded export: do long work a little each frame |
| Network | No direct HTTP; everything through `Platform` | Sign-in and policy checks in one place |
| Camera, location | Not available to games | Handled by the app |
| Saves | `Platform` only: 64 KB per slot, JSON types | WebView storage can be wiped |
| Save folder | `application/config/custom_user_dir_name` = the `id` in `manifest.json` (`tools/new_game.gd` sets it) | All games share one browser storage; the unique id keeps each game's `user://` apart |
| Sound | Only after the player taps Start | Phones block sound before a touch |
| Purchases | Game currency only, through `Platform.purchase` | The app runs In-App Purchase |
| Display | Stretch `canvas_items`, aspect `expand`; orientation in `manifest.json` | Every phone size and safe area |
| Status bar | Shown; `"fullscreen": true` in `manifest.json` hides it while the game runs | Off by default; the notch stays, so keep UI in the safe area |
| Close button | The app draws a ✕ below the status bar; `"exitButton": true` in `manifest.json` hides it | Only when an Exit button is on screen at all times (it calls `ExitCommand`); otherwise a stuck player has no way out |
| `.pck` size | ≤ 5 MB target, 15 MB hard limit | `ci/export.sh` refuses bigger |

`manifest.json` (next to the `.pck`; `ci/export.sh` fills `sizeBytes` and `sha256`): `id`, `version`, `engine`
(`4.7.2-web-st-1`), `sdk` (`1.0.0`), `minShellRuntime`, `orientation`, `fullscreen` (`false` unless the game
hides the status bar), `exitButton` (`false` unless the game always shows its own Exit), `ageRating`, `sizeBytes`,
`sha256`, `universalLink`.

## 5. The rules (MUST)

Each rule has its register row (`docs/RENDERING.md`) with the measurement behind it.

1. **Batch anything that repeats.** Units, props, pickups, icons: one `MultiMeshInstance3D` per mesh, never one
   node per copy. (Rows 1, 17)
2. **3D text is batched.** Floating numbers, HP, names: `BatchedText3D`. Never one `Label3D` per number. (Row 2)
3. **Animated crowds are baked.** More than ~16 animated characters on screen: bake them with `tools/BakeVat.gd`
   and draw them with `BakedCrowd`. One `AnimationPlayer` per character only below that. (Rows 8, 9)
4. **One material per model.** Every material is a draw call per copy. Merge them (colour by vertex colours or one
   small texture); `BakeVat` does it for baked models. (Row 8)
5. **Low-poly.** A few hundred triangles per unit; under 1,000 for a crowd model. (Rows 3, 16)
6. **Shadows: the sun only, as a player setting, off by default on phones.** No shadowed omni or spot lights, and no
   shadows on crowds (put a disc or blob under each unit). (Rows 4, 15)
7. **3D render scale 0.75 on phones** (`get_viewport().scaling_3d_scale` or `rendering/scaling_3d/scale`). (Row 5)
8. **Repeated effects are pooled.** Sparks, hits, projectiles, trails: one `ShaderBursts` pool per effect, animated in
   its shader. Not one particle node per hit. (Row 7)
9. **Warm every shader behind a loading screen.** Everything a screen will draw (materials, `BakedCrowd.material`,
   `BatchedText3D.materials()`, `ShaderBursts.material`, particle templates) goes through `ShaderWarmup.warm()` while a
   loading screen covers it. A shader's first draw otherwise stalls the phone 130–150 ms. (Row 6)
10. **Load big textures before play**, never during it (a big sheet stalls 130–150 ms). (Row 12)
11. **Health bars are batched and shown only once hurt.** `BatchedBars3D`, never a bar made of nodes per unit. (Row 21)
12. **Game UI is light.** Skin panels and buttons with 9-slice images (`StyleBoxTexture`), not drawn outlines and
    shadows; change a label's text only when its value changes, at most ~10 times a second; loop animations on a few
    controls, not every one. (Rows 22–24)
13. **Animated sprites are batched in 3D.** `BatchedSprites3D`, never one `AnimatedSprite3D` per sprite. In 2D, sprite
    nodes up to a few hundred, `BatchedSprites2D` past that. (Rows 26, 27)
14. **Text over many units is drawn in 3D**, not one 2D Label per unit. World -> screen: `unproject_position` into a
    plain `CanvasLayer`; taps pick the unit drawn nearest (within 10% of the screen width) or the ground by ray and plane, with no
    physics. (Rows 28, 30)
15. **Screen shake moves the picture** (`CameraShake`), and the game's settings can turn it off. (Row 29)
16. **Fonts:** every character shown is in the font or its fallback (₱!); a variable font's weight is set by tag number;
    outlines and shadows on titles only; every size + outline a screen shows is warmed; MSDF only for text shown in
    many sizes, with `msdf_pixel_range` ≥ 2 × the outline. (Rows 31–33)
17. **Masks are rectangles** (`clip_contents`). No shaped masks (`clip_children`, a masking `CanvasGroup`, a
    `SubViewport` each) on game screens: put the shape in the art. (Row 34)
18. **Effect noise comes from a small tiling texture**, never computed per pixel. (Row 35)
19. **Effects are budgeted by the screen area they cover**: one batch per kind, quads tight around the shape, few big
    see-through layers. Screen-reading effects (heat haze) in moderation. (Rows 36, 37)
20. **Every `ShaderBursts` pool sets `life`** (the effect's length), so it stops drawing once its effects end. (Row 38)
21. **Rain is one batch of falling streaks or one full-screen overlay.** (Row 39)
22. **Water: a flat quad with texture ripples, or vertex waves on at most 64 × 64**; rivers as a ribbon with scrolling
    noise. (Row 40)
23. **Explosions and shockwaves are few, short and modest in size**: they are the costliest effects. (Row 41)
24. **Wind is drawn as batches** (grass, gale lines, ground whirlwinds); one or two tornadoes at a time. (Row 42)
25. **Footstep dust comes from a puff pool.** (Row 43)
26. **Every game shows `LoadingScreen` while it loads and warms**, and play starts only after `run()` returns. It warms
    one item a frame under its cover, so no frame freezes for the whole warm-up and no warm-up copy shows. Warm
    everything a screen can draw, including what appears only later or on input (selection rings, popups, effects,
    banners): make those materials at load, never on first use. (Rows 44, 45)

## 6. Budgets (per frame, on the test phone, for 60 fps)

| Budget | Target | Hard limit | Measured basis |
|---|---|---|---|
| Draw calls | ≤ 50 | 100 | Everything in Arena 3D, any size: 18–21. 300 nodes' worth: 59 fps; 518: 41 fps |
| Triangles drawn | ≤ 300,000 | 600,000 | 294,000: 60 fps; 597,000: 48 fps; 1,350,000: under 30 |
| Animated characters as nodes | ≤ 16 on screen | 32 | 16 a side smooth, 45 a side under 30 fps |
| Crowd model | ≤ 1,000 triangles, 1 material | — | Checked by `BudgetCheck` |
| Texture size | ≤ 2048 px | 4096 | Up to 8192 loaded, but a big sheet stalls on load |
| Texture memory | ≤ 64 MB | 128 MB | Games ran at 20–50 MB; a low-end phone has far less room |
| Shadowed lights | 0 (sun shadow optional) | sun only | One shadowed omni light = the cost of all the units |
| Different shaders warmed | ≤ 8 | 12 | ~0.4 s each: 11 took 3.9–4.1 s |
| Worst frame after loading | ≤ 50 ms | 100 ms | A cold shader: 130–150 ms; warmed: 23–58 ms |
| `.pck` size | ≤ 5 MB | 15 MB | `ci/export.sh` fails over 15 MB |
| First frame (engine cached) | ≤ 4 s | 6 s | 3.3–4.9 s measured |

**Where the test phone actually breaks** (Arena 3D's limits run, 2026-11-13; the budgets above leave room under these):

| Pushed past the caps | What happened |
|---|---|
| A heavy battle (64 animated units, every effect) for 8 minutes | Held 55–57 fps; the phone warmed 2.7 °C; no slowdown |
| More units, every effect | Under 30 fps at 256 units, under 10 fps at 1,556 (7.5 million triangles); no crash |
| More texture memory | Stalls from ~2 GB of real textures; under 10 fps at ~3 GB; no crash, no lost graphics context |
| Open and close a 3D game 5 times | Memory peaked at the same level each time and fell back: no leak |
| The engine + a 3D game in the WebView | ~350 MB, steady: a fixed cost on every phone |

On this phone a game that's too heavy slows down rather than crashes. Phones with 2–3 GB have far less room, so the
texture-memory and triangle budgets stay well under these until a low-end phone is measured.

Show `StatsOverlay` (`addons/empanada_kit/StatsOverlay/`) while you build: it shows fps, the worst frame, draw calls,
triangles and memory.

## 7. How to do it

**A crowd of animated characters**
1. One material per model; under 1,000 triangles.
2. List it in `tools/bake_vat.json` (scene, animations, which loop) and run
   `godot --headless --path . -s tools/BakeVat.gd`. Bake again whenever the model or an animation changes.
3. `var crowd := BakedCrowd.new(); add_child(crowd); crowd.setup("res://assets/vat/<name>"); crowd.reserve(n)`, then
   `add()`, `setTransform()` each frame it moves, `play("walk")`, `hold()`, `hideCopy()`. Usage is in its header.
4. The baked textures add to the download: about vertices × frames × 9 bytes before compression, at 10 frames per
   second (the shader blends between frames). The crab (4,778 vertices, 4 animations) and the cartoon character
   (2,718 vertices, 3 animations) together are 1.7 MB. Bake only the animations you use.

**Floating numbers and labels**
1. `python tools/make-glyph-atlas.py --out assets/atlas --name glyphs --chars "0123456789+-"`
2. `BatchedText3D`: `addLabel()` + `setPosition()` for labels that follow something, `pop()` for numbers that rise
   and fade on their own.

**Health bars over units**
`BatchedBars3D`: `reserve(n)`, `addBar()` then `hideBar()` so it shows only once the unit is hurt, `setFill(h, hp / max)`
on damage, `setPosition()` each frame it moves. One draw call for every bar. Never a bar made of nodes per unit
(rule 11).

**Game UI (rule 12)**
Skin buttons and panels with 9-slice images (`StyleBoxTexture`) rather than drawn outlines and shadows; change a label's
text only when its value changes (and at most ~10 times a second); keep looping UI animations to a few things. Every
UI control costs draw calls of its own (a panel + label + button ≈ 4–9), so a screen of a few dozen controls is fine
and hundreds is not.

**Animated sprites (rule 13)**
In 3D, always `BatchedSprites3D`: `setup(sheet, grid, size)`, `reserve(n)`, `add(p)`, `play(h, first, frames, fps)`,
`setPosition()`. One `AnimatedSprite3D` per sprite costs a draw call each. In 2D, `AnimatedSprite2D` nodes are fine up
to a few hundred (Godot batches them); past that, `BatchedSprites2D`.

**World <-> screen and taps (rule 14)**
- 3D point to screen: `camera.unproject_position(p)` gives the coordinates of a `CanvasLayer` with no offset or scale
  (also while `CameraShake` runs). Check `camera.is_position_behind(p)` first.
- Labels over many units: draw them in 3D (`BatchedText3D`, `BatchedBars3D`). A 2D Label per unit costs ~4 draw calls
  each; keep 2D tags for a few things (a selected unit, a quest marker).
- Tap to unit: compare the tap's `event.position` with each unit's `unproject_position` and take the nearest within
  10% of the screen width (`get_viewport().get_visible_rect().size.x * 0.1`, ~7 mm on a phone; 48 px was ~4.6 mm and
  missed 1 tap in 5). Show what was picked with a highlight of its own (a ring), not the unit's hurt animation. Tap to ground: `Plane(Vector3.UP, 0).intersects_ray(camera.project_ray_origin(at),
  camera.project_ray_normal(at))`. No collision shapes or physics needed.

**Screen shake (rule 15)**
`CameraShake`: set `camera`, `add(trauma)` on a hit. It moves the picture (offsets), not the camera, so your camera
code and world <-> screen keep working. Put `CameraShake.strength` (0 = off) in the game's settings for players who
get motion sick. Writing your own? Set `FastNoiseLite.frequency` to about 1: its default (0.01) makes a shake
too slow and small to see.

**Fonts (rule 16)**
1. Check every font draws every character you show, `font.has_char(0x20B1)` for ₱: Godot's own font and Lilita One
   don't. Set `font.fallbacks = [a_font_that_does]`.
2. Variable fonts (Nunito): weight by tag number,
   `{TextServerManager.get_primary_interface().name_to_tag("wght"): 900}`. The name `"wght"` is silently ignored.
3. Outlines and shadows on titles, plain body text: outlined text costs about 3× plain.
4. Warm each font size + outline a screen shows: `ShaderWarmup.warm(self, [{"font": f, "size": 30, "outline": 8}])`.
   A cold size stalls ~130 ms the first time.
5. MSDF (`multichannel_signed_distance_field`) only for text that scales or shows in many sizes. Set
   `msdf_pixel_range` to at least 2 × the outline size, or outlines break.

**Default fonts**
The project theme (`resources/theme/default_theme.tres`) sets Nunito Black for all text and a "Title" label style
(`theme_type_variation = "Title"`: Lilita One, 30 px, ink outline and shadow; ₱ comes from Nunito). Warm both before
play: `{"font": load("res://resources/fonts/Title.tres"), "size": 30, "outline": 8}` and
`{"font": load("res://resources/fonts/NunitoBlack.tres"), "size": 18}`, plus every other size a screen uses.

**Masks (rule 17)**
Rectangles are free: a `Control` with `clip_contents = true` (scroll lists, panels). Shaped masks cost a whole
render pass each on a phone: `clip_children`, a masking `CanvasGroup` or a `SubViewport` fell under 30 fps at 11–42
of them. For a round portrait or badge, make the image round; keep any shaped mask to one or two on a screen, and
measure it.

**Looping effects: fire, smoke, lightning, heat haze (rules 18, 19)**
`addons/empanada_kit/EffectShaders/` has `fire`, `smoke`, `lightning` and `heat_haze`. Draw each kind as one batch:
`var fire := BatchedSprites3D.new(); add_child(fire); fire.setup(noise, Vector2i.ONE, Vector2(1.2, 1.8));
fire.useShader(preload("res://addons/empanada_kit/EffectShaders/fire.gdshader"));
fire.material.set_shader_parameter("noise", noise); fire.reserve(n); fire.add(p)`. Make `noise` once, without
threads: `var gen := FastNoiseLite.new(); gen.frequency = 0.05;
var noise := ImageTexture.create_from_image(gen.get_seamless_image(128, 128))` (not `NoiseTexture2D`: it generates on
a thread). Effects cost by the screen area they cover, so keep quads tight around the shape and big see-through
layers (smoke) few. Read noise from that texture; don't compute noise per pixel (4.5× slower).

**Weather, water, wind, explosions and dust (rules 20–25)**
All in `addons/empanada_kit/EffectShaders/`, all reading the shared noise texture (`noise` parameter):
- Looping (one `BatchedSprites3D` per kind, `useShader(shader, mesh)`): `rain` (thin quad 0.04 × 0.7), `wind_streak`
  (a `QuadMesh` 3 × 0.12 with `subdivide_width = 15`), `whirlwind` (2.4 m quad laid on the ground), `wind_grass`
  (0.08 × 0.5 blades; thousands are fine), `tornado` (a `CylinderMesh`, 0.15 → 1.6 m wide, 5 m tall, no caps; one
  or two at a time).
- Surfaces (a plain `MeshInstance3D`): `sea` on a `PlaneMesh` (vertex waves with at most 64 × 64 vertices, or
  `wave_height = 0` on 2 triangles for ripples only), `river` on a ribbon mesh with UV.x downstream.
- Full screen: `rain_screen` on a `ColorRect` over everything.
- One-shot (`ShaderBursts` pools): `explosion`, `shockwave`, `dust_puff` (tint by colour: tan for footsteps, dark grey
  for smoke). **Always set `pool.life`** to the effect's length, or a pool that once filled keeps drawing all its dead
  effects. Explosions and shockwaves are the costliest effects there are: keep them few and short.

**Repeated effects**
`ShaderBursts` with one of its shaders (`spark.gdshader`, `projectile.gdshader`, `trail.gdshader`) or your own that
reads `now` and `INSTANCE_CUSTOM`: `emit(origin, velocity_or_path, colour)`. It costs one buffer write when it
starts and nothing after.

**Loading screen and warm-up (rule 26)**
`LoadingScreen` covers everything from the frame it's added, loads and warms one item a frame while its bar fills,
then fades out and frees itself. On a web launch it first ends on a **Start** button, and `run()` returns after the
player taps it: that tap lets the browser play sound. Later loading screens, desktop and editor runs skip it. Turn it
off (`loading.start_button = false`) only if your own first screen has a Start or Play button before any sound:
```gdscript
func _ready() -> void:
    var loading := LoadingScreen.new()
    loading.title = "My Game"
    add_child(loading)                    # before anything else draws
    await loading.run(["res://assets/atlas/sheet.png"],
        [body_material, crowd.material, sparks.material, ring_material,
         {"font": load("res://resources/fonts/Title.tres"), "size": 30, "outline": 8}])
    _startPlay()
```
Phones don't keep compiled shaders between launches: every new shader costs ~0.4 s on every launch, and one heavy
shader can take ~1 s alone. Keep each screen to 8 warmed items or fewer (~3 s). Things that appear only later or on
input (a selection ring, a popup, an effect, a banner) are made at load and warmed too. Then play every interaction
once on a phone and watch `StatsOverlay`'s worst frame: a first-time 130 ms or more is a shader that wasn't warmed.

**2D sprites**
Pack sprites into sheets (`SheetAtlas` + a JSON layout). The cost in 2D is per animated sprite and per covered pixel
(see-through layers), not per draw call: keep big transparent layers few.

**2D levels, lights and particles (register rows 46–50)**
1. Tile maps: `TerrainTiles` (`setup()` with an art-prep tileset, then `paint(cells, width, height)`). A level's size
   costs nothing per frame; full-screen see-through layers do: keep extra layers (tiles, water, parallax) over the
   level's own to about 4.
2. Lights: set `light_mask = 0` on parallax and other big background sprites, so lights only re-draw tiles and
   sprites (8 lights at 60 fps instead of 1 at 45). Turn on `TerrainTiles.shadows` only while a shadowed light shows.
3. Particles: one `ShaderParticles2D` per kind of effect (`reserve()`, `addEmitter()`, `setEmitter()`), never a
   GPUParticles2D or CPUParticles2D node per emitter. Warm its `material`.

**Physics (register rows 51–54)**
1. Set a body's `position` before `add_child`. Never add many bodies at one spot and move them after: they overlap for
   a moment and the physics server makes a pair for every two (1,024 rocks froze the first tick for 15 s).
2. Keep `max_physics_steps_per_frame` at 3 (the template sets it), so a slow tick makes the game slow down instead
   of locking up.
3. Budget at 60 fps on the test phone: about 512 moving rigid bodies (2D or 3D), 1,024 Area2D, 64 walking
   CharacterBody2D with puppets. Collide only what has to (layers and masks), and let settled bodies sleep.
4. A heavy physics scene can run at 30 ticks with `get_tree().physics_interpolation = true`: movement stays smooth and
   the limit rises 25–55%.
5. Tile collision: `TerrainTiles.collision = true` (ground solid, platforms and bridges one-way).

**Sound (register rows 55–58, 64)**
1. Play everything through `AudioManager`: it mixes in Godot rather than as the browser's Web Audio samples (which
   cost twice as much on the test phone and crackled first) and drops effects past 32 a second.
2. `playSfx(name)` for files in `assets/sounds/sfx/`; `playStream(stream, volume_db, pitch)` for any stream, such as
   a sound made in code with `SfxSynth` (no file, the cheapest kind). Vary the pitch 0.9–1.1 so repeats sound less alike.
3. Layered music: `playMusicLayers(["calm", "bass", "drums", "lead"])` (same-length loops, gentlest first), then
   `setMusicLayers(n)` as the action builds. Four layers cost nothing measurable. It ignores a call for the layers
   already on (a new fade every frame made the volume jitter and crackle), so calling it each frame is safe.
4. Music mixes in the game's loop: it crackles when the game drops under ~30 fps. Keep the frame budget and the music
   stays clean. Expect ~80 ms between `play()` and the sound on the web.

**Touch (register rows 59–62)**
1. Use `TouchControls`: `setup(["jump", "dash", "throw", "hit"])`, most used first (the first button is big; a fifth,
   for a rare action like SWAP, sits smaller above the fourth). Read
   the input actions like keys: `Input.get_axis("move_left", "move_right")`, `Input.is_action_just_pressed("jump")`.
   It adds keyboard keys too. Warm `TouchControls.fontItem()` on the loading screen.
2. Buttons press on a fresh tap only and sit a thumb apart; keep them that way. The stick lives in a shaded square
   box at the lower left (`stick_box`, 45% of the height): touches in it move the stick.
3. Gestures (pinch, drag to look around) skip touches where `controls.isOnControl(position)` is true.
4. Start actions on the press, not the release. Give attacks a cooldown, and queue a tap that comes just before the
   cooldown ends, so tapping faster never does more damage.
5. A locked ability: `controls.setEnabled(action, false)` dims its button and presses nothing.
6. Test presses with a windowed run that sends `InputEventScreenTouch` through `Input.parse_input_event`: a headless
   run can't press a `TouchScreenButton`.

**Melee hits (register row 63)**
1. Give a weapon a hit box on its striking part: a `CollisionShape2D` over the blade, a child of the weapon's sprite
   (its origin at the grip) so it turns with it. Hurt only during the strike's window, and each target once a swing.
2. Sweep it with the kit's `MeleeSweep`: each physics frame `step(striking)` checks the shape at 6 poses from last
   frame's to this one, turning the hit box's parent so the blade follows its arc, and gives each body once a swing.
   A fast swing otherwise jumps past what's in the middle of its arc.
3. Keep enemies within the swing's reach: Yungib's bats came down from 72 to 46 px over the ground.

**2D art from an image model (tilesets, cut-outs, puppets)**
1. Pick one look and put its style words in every prompt; draw every sprite in strict side view (a 3/4 view breaks
   limbs that turn). Show a contact sheet of everything together before any of it goes in the game.
2. `tools/art-prep.py` turns the pictures into game parts: `tileset` (two seamless textures → a 47-piece edge set,
   platforms, bridge, an animated tile), `preview` (a sample map drawn as the game will), `cutout` (paper keyed out;
   `--outline` for pencil or ink art with gaps in its outline), `layer` (a seamless parallax layer). Usage is in its
   header.
3. Image models can't draw animation frames that match. Animate a cut-out puppet in code instead: one drawing plus an
   edited copy with the moving part removed (no arm, no wings, no legs), so a moved part leaves no hole. Round every
   part around its pivot and tuck it under the part above it, so a turned joint shows no cut edge. Build it on the
   kit's `CutoutPuppet`: parts and pivots from a JSON layout, joints you turn each frame, key-framed actions (a
   release moment, a strike window, a charge hold), `reach()` for a far hand on a two-handed grip and `stride()` for
   walk cycles. Yungib's `HeroPuppet` is a full one (its `tools/make-hero-parts.py` cuts the parts).

## 8. Code structure

Three layers: screens → pure rules → data. Screens draw, take input and call `Platform`; player actions are
`PlayerCommand`s run by `CommandDispatcher`; what the rules report is played back by one `EventEffect` each. Rules are
`RefCounted`, seeded with `Mulberry32`, integers only, with no nodes, signals, timers, `await`, autoloads or `Platform`
calls; one rule per file, loaded by `RuleLoader`. Content numbers live in Resources (`.tres`). Naming, file headers and
`@export` node references: see `CLAUDE.md`. Add a test for every rule, command and SDK change.

## 9. Checks and testing on a phone

### The checks (they stop a broken game)

- `tests/RunTests.gd` runs every test, including `TestBudgets.gd`, which runs `tools/BudgetCheck.gd`.
- `tools/check_budgets.gd` prints the full report. FAIL stops the build; WARN is for a person to read.
- `ci/export.sh` runs the tests and the budget check before it exports, and refuses a `.pck` over 15 MB.
- To accept a finding on purpose, add it to `tools/budget_exceptions.json` **with a reason**; accepted findings still
  print, marked ACCEPTED, for the reviewer. An entry without a reason is itself a FAIL.
- What it checks today: renderer and export settings, shadowed omni/spot lights, `Label3D` made in code or used in
  bulk, particle nodes made in code, model materials and triangles (crowd models strictly), textures over 2048 px, a
  sun with shadows on by default, 3D without `ShaderWarmup` or render scale 0.75, and the JSON export filter.
- What it can't check: frame rate, draw calls and memory at run time. Measure those with `StatsOverlay` on a phone
  before every release.

### Testing on a phone

The Godot Host POC (`ashrock/godot-host-poc`) runs any game's `.pck` in the real WebView with local services:
`tools/publish.mjs game games/<id>`, open it in the POC app, and read `results/events.jsonl` or the live dashboard.
`tools/phone-shots.mjs` takes read-only screenshots while you play (check them for notifications before sharing),
and `tools/phone-watch.mjs` logs the phone's temperature and memory.

Look at every effect and shader on screen after you change it: **a shader that fails to compile shows no error in the
game**, Godot just falls back to a plain grey material (a broken crowd shader drew grey models in their rest pose).
Tests and the budget check can't see this; only your eyes on a device or a screenshot can.

## 10. Submission checklist

A game ships only when every line is true:

Build
- [ ] `ci/export.sh` passes: tests, budget check, `.pck` under 15 MB (aim for 5 MB)
- [ ] `manifest.json` complete: id, version, orientation, age rating, universal link
- [ ] `custom_user_dir_name` in `project.godot` matches the manifest `id`
- [ ] Every entry in `tools/budget_exceptions.json` has a reason

SDK and lifecycle
- [ ] Every outside call goes through `Platform`, and every return value is checked
- [ ] Saves go through `SaveManager`: JSON types only, under 64 KB
- [ ] Every screen handles `paused`, `resumed` and Back; the game ends only through `ExitCommand`
- [ ] The game opens on a Start button (`LoadingScreen`), and no sound plays before it (`AudioManager`)
- [ ] Touch: buttons press on fresh taps, a thumb apart, and gestures leave them alone (`TouchControls`)
- [ ] Nothing sits under the notch or the home bar (`SafeAreaManager`)
- [ ] Purchases are game currency only, with prices from the app
- [ ] No personal data in `track()` events

On the test phone
- [ ] The busiest scene holds 55+ fps at ≤ 50 draw calls, ≤ 300,000 triangles, ≤ 64 MB of textures (`StatsOverlay`)
- [ ] `LoadingScreen` covers the start; it warms every shader, effect and font size, including what appears on input
- [ ] Every interaction played once on the phone: no first-time stutter; worst frame after loading ≤ 50 ms
- [ ] Every effect and shader was looked at on the phone: no grey fallback materials
- [ ] Every character shown draws, ₱ included: no empty boxes
- [ ] Every `ShaderBursts` pool has `life` set

## 11. Keeping this guide true

The register in `docs/RENDERING.md` changes as the POC measures more; a row becomes a rule here only when approved.
When a rule changes, update this guide, `BudgetCheck`, and the template's components together, then the Claude Doc copy.
