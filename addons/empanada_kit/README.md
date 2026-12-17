# EMPANADA kit

Ready-made parts for EMPANADA games. Each one was measured on a real phone (the numbers are in `docs/RENDERING.md`,
by register row). Usage is in the header of each file.

**Version 1.0.0** (`kit.json`). The kit is one folder. To update a game, replace its `addons/empanada_kit/` with the
new one. Don't edit files in here: a change would be lost at the next update. Copy the part into your own
`scenes/components/` and change the copy instead, or send the fix to the EMPANADA team.

| Part | What it does | Register rows |
|---|---|---|
| `AudioManager` (autoload) | Sound mixed in Godot, effects capped at 32 a second, layered music | 55–57, 64 |
| `LoadingScreen` | Loads and warms everything behind a bar, then the Start button that unlocks sound | 44 |
| `ShaderWarmup` | Draws each material once behind the loading screen | 6, 33, 44, 45 |
| `StatsOverlay` | fps, worst frame, draw calls, triangles, memory on screen | |
| `BakedCrowd` | Many animated 3D characters as one batch (baked animation) | 9 |
| `BatchedText3D` | 3D labels and pop-up numbers in two draw calls | 2, 28 |
| `BatchedBars3D` | Health bars in one draw call, shown once hurt | 21, 28 |
| `BatchedSprites` | Animated sprites in one batch, 2D or 3D | 26, 27, 36 |
| `ShaderBursts` | One pool per effect (sparks, hits, trails, explosions) | 7, 38 |
| `ShaderParticles2D` | 2D particles, one batch for every emitter of a kind | 47 |
| `EffectShaders` | Fire, smoke, lightning, rain, wind, sea, river... from one noise texture | 35–43 |
| `SheetAtlas` | Packed sprite sheets as `AtlasTexture`s | |
| `TerrainTiles` | Tile maps that pick each tile's edge piece | 48, 49 |
| `CameraShake` | Screen shake that moves the picture, with an off setting | 29 |
| `TouchControls` | A stick and up to five buttons that feed input actions | 59–61 |
| `SfxSynth` | Sound effects made in code (no files) | 58 |
| `MeleeSweep` | Weapon hits that don't skip what a fast swing passes | 63 |
| `CutoutPuppet` | A character drawn in parts and posed in code: joints, actions, reach, stride | 50 |

## Changes

- **1.0.0** (2026-11-13): the template's components and `AudioManager` moved here from `scenes/components/` and
  `scripts/systems/managers/`. New: `MeleeSweep` and `CutoutPuppet`, both from Yungib.
