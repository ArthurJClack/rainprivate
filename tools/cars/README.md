# Cars from Shitbox Rally

`dump.gd.txt` runs inside a copy of the Shitbox Rally project (branch `dev`), not here. It sets a car up there and writes
down every number its physics settled on, and drives it for 32 s on a flat pad so the port can be held against it.

1. Copy that repo's `src data scenes addons project.godot` and `assets/audio/engines/*/engine.json` somewhere, plus the
   few assets its scripts preload, and set `physics_ticks_per_second` to 60.
2. Put `dump.gd.txt` in `src/tools/dump/` with a one-node scene, add ids to `IDS`, import, run it headless with
   `--fixed-fps 60`. In its `game.gd` the check that skips cars whose model is missing has to go; in `car.gd` the slow
   upkeep has to run every tick (`if not player_controlled` above `_upkeep_dt`).
3. `python tools/cars/convert.py cars_dump.json` writes `data/car_specs/<id>.json` and `tools/tests/data/car_drives.json`.

`sound_dump.gd.txt` does the same for what an engine sounds like; `python tools/cars/sounds.py <its json>` writes
`data/car_sounds.json`. `godot --headless --path . res://tools/shots/engines.tscn` renders each to a .wav to listen to.

The name, the look and everything a player reads is ours and lives in `data/cars.json`.
