# Progress: EMPANADA game template

> **Concept, not final.** Status of the game template and the Platform SDK. Plan: the platform plan's sections
> "Godot Game SDK standard" and "Platform SDK build plan".

## 2026-11-11: template built (branch `empanada-template`)

### Repos (all private)

| Repo | What |
|---|---|
| `ArmadaLogics/empanada-game-template` | Team copy, made from `ashrock/godot_boilerplate` with its template button |
| `ashrock/empanada-game-template` | Personal fork, all branches (the boilerplate only has `main`) |
| `elyu-minute\empanada-game-template` | Local clone; `origin` = the fork, `upstream` = the team copy |

### What changed (71 files)

1. **Locked settings**
   - Godot 4.7, Compatibility renderer.
   - 720×1280 portrait, stretch mode `canvas_items`, aspect `expand`.
   - Single-threaded Web export preset (`export_presets.cfg`), `manifest.json`, `ci/export.sh`.
2. **Platform SDK, build step 1** (`addons/platform_sdk/`)
   - `Platform` autoload (class `PlatformSdk`) with all 9 calls: `init`, `getPlayer`, `save`, `load`,
     `submitScore`, `purchase`, `share`, `track`, `exit`; signals `paused`, `resumed`, `back_requested`.
   - The first call starts the session by itself.
   - 10-second timeout; 64 KB cap per save slot.
   - `MockBridge`: answers like the app, with switches for failures, timeouts, refusals and cancels.
   - `PlatformEnvelope`: builds and checks messages.
   - Typed results: `PlatformSession`, `PlatformPlayer`.
   - `contract/envelopes.json`: sample messages shared with the app's tests.
3. **From Tenkai Clash** (its `ARCHITECTURE.md` handoff)
   - `SaveManager`, rebuilt to store through `Platform.save()` and `Platform.load()`.
   - `SettingsManager`, stored in the save; card-game settings removed.
   - `SafeAreaManager`, reading the margins from the app's session.
   - `ExtraActions`.
   - Commands: `PlayerCommand`, `CommandDispatcher`, `ActionGate`, plus a new `ExitCommand`.
   - `Mulberry32` seeded RNG.
   - `Rule` and `RuleLoader` (from `KeywordRule` and `BattleKeywords`, card parts removed).
   - `EventEffect` and `EventEffects` (view handlers, card parts removed).
   - Test runner, changed to wait for async tests.
4. **Manager hooks**
   - `AudioManager`: no sound on web until the first tap; music asked for earlier starts on that tap.
   - `TimerManager` and music pause when the app goes to the background.
5. **`Constants`** pruned, with EMPANADA's Pop-up Arena colours.
6. **Docs:** `CLAUDE.md` (rules for working here) and a README header listing the changes.

### Checked

- 15 of 15 headless tests pass on Godot 4.7.2 (`godot --headless --path . -s tests/RunTests.gd`):
  - Platform calls, failures, timeout, consent and the 64 KB cap;
  - every contract sample judged correctly;
  - rule order and refused rules, the seeded RNG, and the action gate.
- The Web preset exports an **82 KB** `.pck`. `tests/` and `ci/` are left out; the SDK and `manifest.json` are in.

### Not done or not checked

- **Web bridge (SDK build step 2)** isn't written. A web export still uses the mock, so it can't talk to the app yet.
- **Tenkai's `guides/`** weren't copied. They're card-game specific; `CLAUDE.md` covers the rules for now.
- **Not opened in the Godot editor**, and the example scene wasn't run. Only the headless tests and the export ran.
- **`ci/export.sh` wasn't run** (bash). The same export command was run directly.
- **Nothing committed yet.** The changes are staged on `empanada-template`.

## 2026-11-11: SDK build step 2 (web bridge)

- `addons/platform_sdk/WebBridge.gd`: talks to `window.platformHost` through `JavaScriptBridge`.
- `addons/platform_sdk/web/platform_host.js`: goes on the host page; forwards calls to
  `window.ReactNativeWebView` and passes replies and app events back.
- `Platform` picks the web bridge by itself on a page with `platform_host.js`; the mock everywhere else.
- `project.godot`: mobile texture compression (ETC2/ASTC) turned on. The full Web export refused to run without it,
  and phones need it anyway.
- **Checked:** 15 of 15 template tests still pass. In the POC (`ashrock/godot-host-poc`), a probe game built from
  this template round-tripped all 7 answerable calls through the web bridge in desktop Chrome (see its PROGRESS.md).
- **Not checked:** inside the real app (POC milestone 2).

## 2026-11-12: rendering rules and tools (from the Godot Host POC's phone runs)

- `docs/RENDERING.md`: the approved 3D rules (batch repeats, low-poly, sun shadow only as a setting, render
  scale 0.75, 3D text as batched glyphs) and the 2D measurements; linked from `CLAUDE.md`.
- New components: `BatchedText3D` (labels and pop-up numbers in two draw calls), `SheetAtlas`, `ShaderWarmup`,
  `StatsOverlay`; `tools/make-glyph-atlas.py`. Tests: 20/20 (`TestBatchedText3D`, `TestSharedRender` added).
- Web preset: `*.json` added to the include filter, for SheetAtlas layouts.
- Later the same day: `BatchedText3D` spaces characters by their real widths; `ShaderWarmup` also warms batched
  (MultiMesh) drawing and plays copies of effect nodes; `docs/RENDERING.md` gained "Effects and first use" (first
  draw of a shader stalls a phone 130–150 ms; warming fixes it for about 0.4 s of load time per item). Tests 21/21.

## Next build steps (from the plan)

| Step | Build | Done when |
|---|---|---|
| 2 ✅ | Web bridge, `platform_host.js`, a desktop test page that answers like the app | An exported game round-trips every call in a desktop browser (done 2026-11-11, in the POC) |
| 3 | The app's game screen in the Expo development build | A test game opens, pauses, goes back and exits on the Android emulator |
| 4 | Cloud saves and scores, plus the consent sheet | A save made on one device loads on another |
| 5 | Purchases with test SKUs, plus analytics | A test purchase completes on the emulator |
| 6 | Finish the template from Tenkai | The template's `.pck` meets the budgets on the reference phone |

## Open questions

- **In-app purchase library:** on hold, to decide at step 5.
- **Reference Android phone:** not chosen yet.
