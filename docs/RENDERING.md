# Rendering on phones: rules and tools

Start with `docs/GAME-DEV-GUIDE.md`: the rules, budgets and how-tos in one page. This file is the evidence behind
them (the optimization register and the measurements).

EMPANADA games run as Godot web exports in a phone's WebView (WebGL 2, Compatibility renderer). That is much
tighter than a desktop or a native export. These rules come from measurements on a test phone (OPPO CPH2457,
Android 14, about 7 GB RAM) in the Godot Host POC (`ashrock/godot-host-poc`, `PROGRESS.md`). A 2–3 GB phone hasn't
been measured yet, so treat the numbers as the best case.

## Optimization register

Every optimization the POC has tested, kept up to date as tests finish. Rows 6–9, 15 and 16 were approved on 2026-11-13. **Approved** = do it in every game.
**Proposed** = measured and recommended, waiting for sign-off. **Testing** = being measured now; don't rely on it
yet. **Measured** = a fact to know, not a rule. Details and the full numbers are in the sections below and in the
POC's `PROGRESS.md`.

| # | Optimization | Why: measured on the test phone | Status | Tool or pattern |
|---|---|---|---|---|
| 1 | Batch anything that repeats in 3D: one `MultiMeshInstance3D` per mesh | Nodes cost ~5 draw calls per unit (smooth to 16 a side); batched: 18 draw calls at any count (smooth to 64) | Approved | `MultiMeshInstance3D` |
| 2 | 3D text as batched glyph sprites, never one `Label3D` per number | `Label3D`: 28 fps at 3 numbers per hit; batched: 49 fps at 128 per hit | Approved | `BatchedText3D`, `tools/make-glyph-atlas.py` |
| 3 | Low-poly meshes: a few hundred triangles per unit | After batching, triangles were the limit (975,000 at 185 a side); a default `SphereMesh` is ~4,000 | Approved | Blender, or fewer `radial_segments`/`rings` |
| 4 | Only the sun casts shadows, as a setting; no shadowed omni/spot lights | Sun shadows 60 → 40 fps; one shadowed omni light cost as much as all units | Approved | `DirectionalLight3D.shadow_enabled` |
| 5 | 3D render scale 0.75 by default on phones | 42 → 56 fps with shadows (pixel-bound scenes); no gain when the cost is per object | Approved | `scaling_3d_scale` |
| 6 | Warm every shader and effect behind the loading screen | A shader's first draw stalls 130–150 ms; warmed: 23 ms. Costs ~0.4 s of load per item | Approved | `ShaderWarmup` |
| 7 | Repeating effects (sparks, hits, projectiles, trails) as one shader-animated MultiMesh pool each | 512 sparks per hit: 55 fps; 256 trailed shots per attack: 46 fps; ~20 draw calls | Approved | `ShaderBursts` |
| 8 | One material per model (merge materials into vertex colours or one atlas texture) | Each material is a draw call: a 6-material model = 6 draw calls per unit, 12 with shadows. Merged + baked: 18 draw calls for any crowd | Approved | `tools/BakeVat.gd` merges them |
| 9 | Animated crowds as baked animation (animation stored in a texture, played by a shader on a MultiMesh) | One model node per unit: smooth to 16 a side, under 30 fps at 45. Baked: smooth to 32, under 30 at 147, 18 draw calls; costs download (two models: 1.7 MB after the compact bake, was 8.3 MB) | Approved | `tools/BakeVat.gd` + `BakedCrowd` |
| 10 | Atlases for 2D sprites | Draw calls 1,422 → 8, but the sprite limit didn't move (cost is per animated sprite) | Measured | `SheetAtlas`, `tools/make-test-art.py` |
| 11 | Avoid big see-through layers (overdraw) in 2D | Only 100 large 30%-alpha sprites stayed smooth | Measured | — |
| 12 | Load big textures before play | Loading a big sheet stalls 130–150 ms | Measured | loading screen |
| 13 | VRAM texture compression: less memory, bigger download | 31.8 → 23.2 MB memory, but a `.pck` went from 96 KB to 3.4 MB | Measured | import settings |
| 14 | Glow and fog | Work on the phone and are nearly free (−1 to −7 fps) | Measured | `Environment` |
| 15 | No shadows on crowds of units; a disc or blob under each instead | The sun's shadow redraws every model several times: 24 a side of animated models fell to ~33 fps | Approved | `cast_shadow` off, a batched disc |
| 16 | Light models for crowds: under ~1,000 triangles each | With baked crowds, triangles are the limit: 1.35 million at 147 a side (models of 3,700–4,900) | Approved | Blender (decimate) |
| 17 | All of it together: baked crowds + pooled effects + batched text | The whole battle in 21 draw calls at any size; smooth to 32 a side, under 30 fps at 122; 24 a side with every effect held 46–60 fps | Measured | Arena 3D 0.5 in the POC |
| 18 | Heavy battles hold over time (no thermal slowdown) | 64 animated units + every effect for 8 minutes: 55–57 fps throughout, +2.7 °C | Measured | `tools/phone-watch.mjs` |
| 19 | Too heavy = slow, not crash | Under 10 fps at 1,556 animated units (7.5 million triangles, 21 draw calls); textures stall from ~2 GB real, under 10 fps at ~3 GB; no crash, no lost context | Measured | Arena 3D limits run |
| 20 | Fixed memory cost of the engine + game | WebView renderer ~350 MB steady; no growth over 5 launches of a 3D game | Measured | `tools/phone-watch.mjs` |
| 21 | Health bars over units: one batch (`BatchedBars3D`), shown only once a unit is hurt | Numbers: under 30 fps at 111 a side; bars of nodes: 101 and ~40 more draw calls; batched bars: 147, 1 draw call | Approved | `BatchedBars3D` |
| 22 | UI skins from 9-slice images (`StyleBoxTexture`), not drawn outlines and shadows (`StyleBoxFlat`) | Same look over a battle: images smooth to 32 cards, under 30 at 257; drawn styles: 16 and 205 | Approved | `StyleBoxTexture` |
| 23 | Change UI text only when its value changes, at most ~10 times a second | Labels changing every frame: under 30 fps at 75 cards; unchanged: 205 | Approved | — |
| 24 | Few looping UI animations, not one per control | A looping Tween on every card: under 30 fps at 69 cards | Approved | — |
| 25 | Game UI doesn't batch across controls | Each card (panel, label, button) costs ~4–9 draw calls; drawing all text after all boxes saved ~10% | Measured | `StatsOverlay` |
| 26 | Animated 3D sprites batched (`BatchedSprites3D`), not one `AnimatedSprite3D` each | Nodes: under 30 fps at 748 sprites, 743 draw calls; batched: 9,392, 1 draw call | Approved | `BatchedSprites3D` |
| 27 | 2D sprite nodes are fine to ~500; `BatchedSprites2D` past that | Nodes already batch (23 draw calls), smooth to 512, under 30 at 4,263; batched: 5,157 (+21%) | Approved | `BatchedSprites2D` |
| 28 | Text and bars over many units drawn in 3D, not one 2D Label per unit | 2D labels: smooth to 16 a side, under 30 at 99, 275 draw calls; `BatchedText3D`: 32, 111, 21 | Approved | `BatchedText3D`, `BatchedBars3D` |
| 29 | Screen shake moves the picture (`CameraShake`: h/v offset), with a player setting to turn it off | Shake 57 fps vs still 58; orbit 60; FOV zoom 56. The first version barely moved (FastNoiseLite's default frequency 0.01); fixed and seen shaking on the phone (0.8.3) | Approved | `CameraShake` |
| 30 | World -> screen with `unproject_position` into a plain `CanvasLayer`; taps pick the unit drawn nearest within 10% of the screen width; the ground point by ray and plane, no physics | Tags stayed on units while shaking, orbiting, zooming. 470 taps with 48 px (~4.6 mm): 80% picked, most misses 49–72 px away; 119 taps with 10% (72 px, ~7 mm): 95% picked. Every highlighted unit was the one tapped, also while shaking | Approved | `Camera3D` |
| 31 | Outlines and shadows on titles only; body text plain. Custom fonts cost the same as Godot's | Plain cards: under 30 fps at 356; outlined + shadow: 122; Godot's font outlined: 134 | Approved | — |
| 32 | Every font must draw every character shown (₱!): set a fallback font; set a variable font's weight by tag number | Godot's font and Lilita One have no ₱; `{"wght": 900}` silently ignored, the tag number works | Approved | `Font.fallbacks` |
| 33 | Warm every font size + outline a screen shows; MSDF for text shown in many sizes, not for lots of text | New size: 133 ms frame, warmed 40 ms (424 ms of loading); MSDF: new sizes after the first cost nothing, but bulk text under 30 at 108 vs 122 | Approved | `ShaderWarmup` |
| 34 | Mask with rectangles (`clip_contents`); no shaped masks (`clip_children`, `CanvasGroup`, a `SubViewport` each) on game screens: put the shape in the art | Rect: under 30 fps at 213 items, same as no mask; `clip_children` 11, `CanvasGroup` 12, `SubViewport` 42 | Approved | `clip_contents` |
| 35 | Effect noise read from a small tiling texture, not computed per pixel | Fire with texture noise: under 30 fps at 1,222; computed (fbm): 271 | Approved | `EffectShaders` |
| 36 | Budget effects by the screen area they cover: tight quads, few big blended layers; one batch per effect kind | Fire, smoke, lightning, haze all hit their limit at ~1,700–2,600 m² of quads; 23 draw calls at any count | Approved | `BatchedSprites3D.useShader` |
| 37 | Screen-reading effects (heat haze) are fine in moderation | 412 haze quads before 30 fps (one screen copy per frame) | Approved | `heat_haze.gdshader` |
| 38 | Set `life` on every `ShaderBursts` pool, so it stops drawing once its effects have ended | Without it a pool once filled drew its whole capacity forever: ~233,000 → ~500,000 triangles, −6 fps for every later stage | Approved | `ShaderBursts.life` |
| 39 | Rain as one batch of falling streaks, or one full-screen overlay | Streaks: smooth to 4,096, under 30 fps at 45,534; overlay: 53 fps | Approved | `rain`, `rain_screen` |
| 40 | Water: a flat quad with texture ripples, or vertex waves on a grid of at most 64 × 64; rivers as a ribbon with scrolling noise | Flat sea 54 fps; waves smooth to 64 per side, under 30 at 1,344; river 60 fps | Approved | `sea`, `river` |
| 41 | Big one-shot effects (explosions, shockwaves) are the costliest: keep them few, short and modest in size | Under 30 fps at 26–46 explosions per hit (24 a side), 19 with embers and smoke; shockwaves 60 per hit | Approved | `explosion`, `shockwave` |
| 42 | Wind as batches: grass blades (opaque), gale lines, ground whirlwinds; tornado funnels only one or two at a time | Grass under 30 at 40,302 blades; gale lines 10,045; whirlwinds 341; tornadoes 113 | Approved | `wind_grass`, `wind_streak`, `whirlwind`, `tornado` |
| 43 | Footstep dust from a puff pool is cheap | Puffs at every walking unit's feet, 256 per step: never under 30 fps | Approved | `dust_puff` |
| 44 | Every game shows `LoadingScreen` while it loads and warms; the warm-up runs one item a frame under it | Before: 36 items warmed in one frame froze the phone 12.2–15.8 s on every launch (no shader cache between launches), with the warm-up copies on screen. After: the bar fills, longest frame 0.93 s (37 items, 13.3 s in all) | Approved | `LoadingScreen`, `ShaderWarmup` |
| 45 | Warm what appears only later or on input (selection rings, popups, effects): make those materials at load, never on first use | The selection ring's material made on the first tap stuttered (seen on the phone); warmed: first tap frame 51 ms, later taps 20–32 ms | Approved | `ShaderWarmup` |
| 46 | 2D lights: keep big background layers out of the light (`light_mask = 0` on parallax sprites); light only tiles and sprites | Yungib, lit backgrounds: 1 PointLight2D 45 fps, under 30 at 3 (2 with shadows). Backgrounds unlit: 8 lights at 60 fps, 16 at 55, ~40 fps even at 256 | Approved | `CanvasItem.light_mask` |
| 47 | 2D particles: one `ShaderParticles2D` per kind of effect, not a GPUParticles2D or CPUParticles2D node per emitter | 24 embers per emitter: GPU nodes smooth to 128 emitters, under 30 at 400 (434 draws); CPU nodes 256 / 800; batched 1,024 / 5,000 in 39 draws. CPU nodes beat GPU nodes on this phone | Approved | `ShaderParticles2D` |
| 48 | 2D layers: a level's size is free; full-screen see-through layers are not. Keep extra layers over the level's own to about 4 (tiles, water, parallax together) | A 16,384-tile-wide level ran at 60 fps (built in 1.35 s). Extra full-screen layers: tile copies smooth to 8 (under 30 at 31), animated water 4 (18), parallax 4 (22) | Approved | `TerrainTiles`, Parallax2D |
| 49 | Tile occluders only on the layer that casts shadows, and only while a shadowed light is on | A TileMapLayer makes one light occluder per tile: 100+ copies of a 256 x 24 level ran Godot out of room ("Parameter mem is null", desktop). They didn't cost frame time on the phone | Approved | `TerrainTiles.shadows`, `TileMapLayer.occlusion_enabled` |
| 50 | Cut-out puppets as nodes: up to ~128 on screen | Bats, beetles, slimes (1-8 sprites each): 128 at 60 fps (340 draws), under 30 at 625 (1,499 draws). Parts on separate textures cost ~2.3 draws a puppet; one sheet for all parts is the next test | Approved | kit `CutoutPuppet`; Yungib `HeroPuppet`, `EnemyPuppet` |
| 51 | Place a physics body before adding it (`position`, then `add_child`), never add many at one spot and move them after | Added at (0, 0) and moved, n bodies overlap for a moment and the server makes a pair for every two (n squared): 1,024 rocks froze the first tick for 15 s and took GBs of memory (desktop). Placed first: 15 ms | Approved | pattern |
| 52 | Cap physics catch-up: `max_physics_steps_per_frame = 3` (Godot's default is 8) | With 8, a tick slower than a frame snowballs into a lock-up (the desktop froze at 2,048 rocks); with 3 the game slows down instead. No step froze in the phone runs | Approved | project setting |
| 53 | Physics budget at 60 fps: ~512 active rigid bodies (2D or 3D), ~1,024 Area2D, ~64 walking CharacterBody2D with puppets | Phone, all kept moving: rocks (RigidBody2D) smooth to 512, under 30 at 1,024; 3D balls and boxes the same; gems (Area2D) 1,024 / 4,000; beetles (`move_and_slide` + a 7-part puppet) 64 / 160 | Approved | Yungib `CavePhysics`, Arena 3D `PhysicsScreen` |
| 54 | 30 physics ticks with physics interpolation for heavy physics scenes | Raises the under-30 point 25–55% (rocks 1,024 to 1,280, gems 4,000 to 6,250, beetles 160 to 200, 3D 1,024 to 1,280) but not the smooth limit: drawing shares the cost | Approved | `Engine.physics_ticks_per_second`, `SceneTree.physics_interpolation` |
| 55 | Sound on the web mixes in Godot (`PLAYBACK_TYPE_STREAM`), not as the browser's Web Audio samples (the web default) | Kenney effects over 4 music layers and 256 rocks: samples smooth to 32 a second (under 30 fps at 125) and sounded worst (the developer listened); streams 64 (200). `AudioManager` sets it | Approved | `AudioManager` |
| 56 | At most 32 effects a second; drop the rest | The smooth limit for samples, half the streams' one: room for a busy game. Crackles came only at the busiest steps | Approved | `AudioManager.MAX_SFX_PER_SECOND` |
| 57 | Layered music in step is free; music crackles only when the game falls under ~30 fps | 4 layers in one AudioStreamSynchronized: lowest 58 fps. Under 512 to 1,024 rocks the music was clean until the game fell to 20 fps (heard). Web audio latency 79–87 ms | Approved | `AudioManager.playMusicLayers`, `setMusicLayers` |
| 58 | Short sounds made in code (no files) are the cheapest effects | A chime, knock, swish and tick (`SfxSynth`, 0.03–0.25 s): smooth to 64 a second, under 30 fps at 312, even as samples | Approved | `SfxSynth` |
| 59 | Touch controls from Godot's own nodes: `VirtualJoystick` + `TouchScreenButton`s feeding input actions | Phone: jump 4–6 ms from touch to action (median), 2 fingers at once, 0 double presses from mouse emulation, 60 fps with the controls on. Touch reads like keys, so the game plays on a desktop too | Approved | `TouchControls` |
| 60 | Buttons press on a fresh tap only (`passby_press = false`), a thumb apart, radius 5.5% (main) and 4% of the width | Sliding thumbs made 9 accidental presses in one run. At 28 px apart DASH got tapped with THROW (48 now); 7% of the width was too big | Approved | `TouchControls` |
| 61 | The stick in a shaded square box at the lower left (45% of the height); gestures skip touches on the controls | An unseen stick area caught pinch and drag; the developer picked 45% on the phone | Approved | `TouchControls.stick_box`, `isOnControl()` |
| 62 | Attacks start on the press and have a cooldown: tapping faster never does more damage | Attacks on release felt late; on the press: throw ~74 ms, hit ~104 ms to the blow. Cooldowns (0.4 / 0.45 s, a 0.12 s queue, 0.3 s enemy flinch) blocked 13 spam taps in one run | Approved | pattern (Yungib `PlayScreen._fire`) |
| 63 | Melee hits: a hit box over the blade, swept from last frame's pose to this one (6 steps) during the strike | At 3x speed a bolo went from overhead to the ground in one frame: a box checked once a frame missed the bats in between. Swept: every weapon 3 of 3 on beetles; on moving bats at head height 3 to 8 of 9 a weapon; the developer on the phone: "Good" | Approved | kit `MeleeSweep`; Yungib `PlayScreen._strike`, `HeroPuppet.hitbox` |
| 64 | Change music layers only when the count changes (`AudioManager.setMusicLayers` now ignores repeats) | Called every frame, each call started new fades that fought over the volume: the developer heard crackles (Yungib 0.6.1); none after the fix (0.6.2) | Approved | `AudioManager.setMusicLayers` |

## 3D rules (approved 2026-11-12)

1. **Batch anything that repeats.** Units, props, icons, health bars: one `MultiMeshInstance3D` per mesh, not one
   node each. Every `MeshInstance3D`, `Sprite3D` and `Label3D` is its own draw call; 3D doesn't merge them.
   Measured: about 5 draw calls per unit with nodes (smooth up to 16 a side); batched, 18 draw calls for any count
   (smooth up to 64 a side, under 30 fps only at 185).
2. **3D text is batched glyph sprites, never one `Label3D` per number.** Use `BatchedText3D` (below) for HP,
   names, counters and damage numbers. Measured, 24 v 24: `Label3D` damage numbers fell to 28 fps at 3 per hit;
   `BatchedText3D` held 49 fps at 128 per hit. A `Label3D` is fine for a few fixed signs.
3. **Low-poly meshes**: a few hundred triangles per unit. The default `SphereMesh` (about 4,000 triangles) and
   `CapsuleMesh` (about 2,000) were the next limit after batching. Lower their `radial_segments` and `rings`, or
   model low-poly in Blender.
4. **Only the sun casts shadows, and shadows are a setting.** Sun shadows cost about a third of the frame
   (60 → 40 fps). Shadowed omni or spot lights are out: one cost as much as all the units; seven dropped to 11 fps.
5. **Render scale 0.75 by default on phones** (`get_viewport().scaling_3d_scale`): 42 → 56 fps with shadows on;
   0.5 reached 60. The 2D UI stays sharp; only the 3D is scaled.
6. Glow and fog work on the phone and are nearly free.

## Effects and first use (measured; proposed, not rules yet)

- **The first time a shader draws, the phone stalls 130–150 ms** (a visible hitch at the first hit, the first
  burst, the first new effect). After that it's smooth. Warm every material and effect a screen will show with
  `ShaderWarmup` behind its loading screen: on the test phone the first-hit hitch went from 149 ms to 23 ms, and the
  first GPU particle burst from 145 ms to 17 ms.
- **Warming costs load time: about 0.35–0.4 s per item** on a mid phone (11 items took 3.9 s). Keep the number of
  different shaders low, and let a loading screen cover the warm-up.
- Batched drawing (`MultiMeshInstance3D`) compiles its own shader version; `ShaderWarmup` warms both. Pass particle
  nodes (or a whole effect scene) as templates and it plays a copy once.
- Effects that repeat (sparks, hits, projectiles, trails) are cheapest as one shader-animated MultiMesh pool per
  effect: 512 sparks per hit held 55 fps, and 256 trailed projectiles per attack held 46 fps, in about 20 draw calls.
  One particle node per hit also ran fine at 24 v 24, but each live node is a draw call.

## Animated 3D models (measured; being tested)

Arena 3D 0.4 used two of Tenkai Clash's rigged models (a crab: 3,736 triangles, 35 joints; a cartoon character:
4,864 triangles, 26 joints), one model node with its own `AnimationPlayer` per unit, the usual Godot way:

- Smooth only up to **16 a side**, under 30 fps at **45** (batched shapes: 64 and 185).
- Each model has 6 materials, so each unit was 6 draw calls (825 at 45 a side; 1,365 at 24 a side with shadows).
- A lower render scale didn't help (32 → 33 fps): the cost is per object (draw calls, skinning), not pixels.

Arena 3D 0.4.1 then baked the same models: one material each (colours moved onto the vertices), every animation
saved into a texture, each model's whole crowd drawn as one MultiMesh posed by a shader:

- Smooth up to **32 a side**, under 30 fps at **147** (3× the model nodes), in **18 draw calls** at any count;
  221 animated models on screen held 39 fps.
- Then triangles were the limit (1.35 million), and the sun's shadow cost the most (24 a side: ~33 fps).
- The first bake made the download 9.1 MB; the compact bake (10 fps blended, 6-byte positions, 8-bit normals, exact width, compressed files) cut the two models to 1.7 MB and the game to 2.35 MB, for about 5–9% fewer frames per second at the very top only.

Proposed: one material per model; a few animated characters can stay as nodes (up to about 16 on screen), but
crowds are baked; no shadows on crowd units; models under about 1,000 triangles for crowds. The bake tool and shader
move into this template once approved.

## Measured in 2D (not rules yet)

- One atlas cut draw calls from 1,422 to 8 for the same sprites, but the limit didn't move: animated sprites cost
  per sprite, not per draw call. Big see-through layers (overdraw) are the real 2D limit.
- VRAM-compressed textures save memory but make the `.pck` much bigger (both desktop and phone copies ship).
- Every texture size up to 8192 loaded; loading a big sheet stutters (130–150 ms), so load before play.

## Tools in this template

| Tool | What it does |
|---|---|
| `addons/empanada_kit/BatchedText3D/` | Floating 3D labels and pop-up numbers in two draw calls. Usage in its header. |
| `tools/make-glyph-atlas.py` | Makes the glyph sheet `BatchedText3D` reads, from any font you may ship. It records each character's width, so "100" is set tight; remake old sheets to get it. |
| `addons/empanada_kit/SheetAtlas/` | Turns a packed sheet + JSON layout into `AtlasTexture`s. |
| `addons/empanada_kit/ShaderWarmup/` | Draws each material once behind the loading screen (plain and batched), and plays a copy of each effect node you pass, so shaders don't stutter in play. `BatchedText3D.materials()` gives its two. |
| `addons/empanada_kit/StatsOverlay/` | On-screen fps, worst frame, draw calls, triangles and memory. Use it while you build. |

Make a glyph sheet (Python 3 with Pillow):

```bash
python tools/make-glyph-atlas.py --out assets/atlas --name glyphs --chars "0123456789+-"
```

Add `*.json` to the Web preset's include filter (SheetAtlas layouts aren't resources), and import the sheet with
VRAM compression off unless you've measured it.

## Check before you ship

- `StatsOverlay` on the busiest screen: draw calls, triangles, worst frame.
- No `Label3D` used for repeated or floating text.
- Shadows off by default on phones; render scale 0.75 for 3D.
- Every material and effect warmed behind the loading screen; the first hit, burst and effect show no hitch
  (`StatsOverlay`'s "worst ever" stays under about 50 ms).
- Animated models: one material each, about 16 on screen at most, unless the game uses a batched crowd.
- Every "Approved" row of the optimization register is followed; any "Proposed" one skipped has a reason.
