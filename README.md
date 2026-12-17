# EMPANADA + Godot Boilerplate

A reusable Godot 4.7.2 starter for 2D and 3D games. **Copy the entire template to a new project folder before setup.** Keep hidden files, including the starter import exclusions. Setup replaces the example scene, project settings and instructions in the copy. Unused starter files move to the ignored `.template-backup/` folder. To start over, make another fresh copy.

## Start A Game

From the new copy, with Godot on PATH, run these commands. The example uses Cat Alley’s 3D landscape layout at 1280 × 720. For a portrait game use `--orientation portrait` (720 × 1280). Either layout supports `--mode 2d` or `--mode 3d`.

```sh
godot --headless --import --path .
godot --headless --editor --path . --quit
godot --headless --path . -s tools/new_game.gd -- --name "Cat Alley" --mode 3d --orientation landscape
godot --path .
```

On a clean checkout the editor can report missing theme fonts before importing them. The second scan should be clean. The setup runs the tests. Some tests deliberately trigger invalid data and capacity errors. Check the failure count and exit status.

## Build And Verify

- Run tests with `godot --headless --path . -s tests/RunTests.gd`.
- Run rendering checks with `godot --headless --path . -s tools/check_budgets.gd`.
- In PowerShell 7 run `./ci/export.ps1 -Godot "C:/Program Files (x86)/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"`. In Bash run `bash ci/export.sh` with GODOT set to the executable.
- Both paths target a single-threaded Web pack and a companion manifest with size and SHA-256 in `build/`. The pack limit is 15 MiB. The EMPANADA shell supplies the Web runtime. Standalone browser deployment still needs a host page, runtime, save bridge and device tests. The editor mock cannot establish persistent browser saves.

Read [the developer guide](docs/GAME-DEV-GUIDE.md) and [project instructions](AGENTS.md) before building a game. See [the integration notes](docs/CONSOLIDATION.md) for source versions and migration details.
