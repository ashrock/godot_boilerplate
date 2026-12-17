# Template Integration Notes

The base is [ashrock/empanada-game-template, empanada-template](https://github.com/ashrock/empanada-game-template/tree/3f493d6ea869163b77457f084067edd98564cde5). It already includes the architecture from [ashrock/godot_boilerplate, main](https://github.com/ashrock/godot_boilerplate/tree/4c45f0c54592f62340eda2bdea9a823eca60ee2f). These are local snapshots. Future upstream changes need review against both revisions.

| Area | Consolidated behavior |
| --- | --- |
| Lifecycle, dragging, events, board state and timer adapters | One shared implementation of each. Existing class names and autoload names stay intact. |
| Gameplay defaults | Constants restores health, movement, grid, timing, autosave interval and difficulty multipliers. The interval alone does not schedule saves. EMPANADA retains its version, debug flag, palette and layer masks. Use game resources for game-specific balancing. |
| Audio and time | The kit AudioManager supplies the original seven public method names, first-interaction audio unlock and music layers. Use the autoload and update direct references to the old manager script. TimerManager follows Platform pause and resume. |
| Persistence | Replace direct SAVE_FILE_PATH use with SaveManager through Platform. Each slot has a 64 KiB limit. There is no automatic conversion of legacy save files. |
| Resources and rendering | Character and item data use the PNG project icon. The Compatibility renderer and mobile-safe Web preset remain in place. The starter generator selects orientation and sets 3D render scale to 0.75. |
| Project setup | Run once on a fresh copy. Setup handles Windows line endings in the instructions and archives discarded files. The developer guide supersedes the historical boilerplate guide. |

The regression suite in [TestBoilerplate](../tests/TestBoilerplate.gd) checks the original balancing API, audio method presence, timer wiring and manifest consistency. Test a fresh 2D portrait and 3D landscape copy after changes to the generator. Confirm each starts, passes its tests and rendering checks, and exports with no archived resources.
