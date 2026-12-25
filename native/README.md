# sbr_native: the car physics core in C++

The hot inner loops of the car model, compiled: per car and tick, every wheel's `prep_substeps` +
`compute_tire_force`, then the substep loop (`Drivetrain.step` + every wheel's `integrate`), and each
wheel's `suspension_force` loop. Line for line what `src/car/wheel.gd` and `src/car/drivetrain.gd` do,
with the same numbers (checked to the last bit, see below). Everything else stays in GDScript.

- `src/core.cpp` - the maths, plain C++ (no Godot types).
- `src/register.cpp` - the Godot class `SbrNative` (GDExtension, godot-cpp).
- `src/synth.h`, `src/synth.cpp`, `src/synth_register.cpp`, `src/ir.gen.h` - the sound sim (generated
  engine, tires, wind... and the echo effect; `docs/SOUND_SIM.md`). Nothing to do with the physics
  parity below: its own version number (`SYNTH_ABI`, `sound_sim.gd` `ABI`). Third-party: `THIRD_PARTY.md`.
- `gen_layout.py` - the buffer layouts both sides share: writes `src/layout.gen.h` and
  `res://src/car/native/layout.gd`. `ABI` is a hash of the lists.
- `build.sh linux|windows <godot-cpp>` - builds into `res://addons/sbr_native/bin/`. The built
  libraries are committed, so nobody needs a compiler to run or publish the game.
- GDScript side: `res://src/car/native/native.gd` (finds the class by name, self-tests it, falls
  back), `car.gd _native_substeps`, `wheel.gd _susp_native / npack / nunpack`, `drivetrain.gd npack /
  nunpack`.

## Fallback

The scripts are still all there and are what runs when: the library for the platform is missing or
doesn't load, its `abi()` isn't the scripts' (an old dll next to new scripts), the start-up self-test
finds a difference bigger than rounding, `SBR_NATIVE=0` is set, or `Game.NATIVE_PHYSICS` is false.
The boot log line `physics: ...` says which path a run is on and why.

The macOS library is one layout behind (from before the automatic gearbox's fields), so a Mac runs on the scripts until
`build_macos.sh` is run again.

## Changing the physics

Change the GDScript and `core.cpp` together. If a field is added: the list in `gen_layout.py`, the
`npack` / `nunpack` in the script, then `build.sh` for both platforms and commit the libraries with
the scripts (the ABI hash changes, so a stale library is never used, it just falls back).
Then:

    godot --headless --path . res://tools/tests/car_drive_test.tscn

(20,000 random cars both ways, every number compared; exit code 1 if any differs), and for a drive,
`SBR_NATIVE_CHECK=1` on any scene: the scripts stay in charge and the core is checked beside them
every tick (the run ends with `NATIVE CHECK n numbers, m differ`).

## Building

godot-cpp at commit 7fd5c4bc3efda6487fd6e6486c50016faa622f92 (v10, `api_version=4.7`), built once per
platform as `template_release` (see `build.sh`). Linux: g++ 13. Windows: mingw-w64 g++ (cross-built
from Linux; the dll only needs KERNEL32 and msvcrt, nothing to ship beside it). Flags that matter for
matching numbers: `-ffp-contract=off -fno-fast-math -fno-builtin-pow -march=x86-64`.

## What is in it, and what was left in the scripts on purpose

In: the tire / drivetrain substeps and the suspension loop: pure maths, run 8 times a tick, 123 us a
car in the scripts and 8 us here (+ ~11 us copying the state in and out).

Left out after measuring (2026-11-20, two cars, ms a tick of 1.31 for the cars): the ruts
(`GroundMap.interact`, 0.30: cell storage shared with the decal painter, deposits that roll dice and
cast rays), the wheel rays (0.21: already engine ray casts and engine noise), surface prep (0.09:
dictionary lookups + two ground samples), water (0.05). All of it is engine calls and glue; moving it
would save about 5 % of a tick for a second copy of a lot more code. If one of those ever shows up
big in a profile, the place to start is its own data (ground cells living in C++), not this core.

## How it sits with the rest (checked 2026-11-20)

- Every test scene that drives a car, with `SBR_NATIVE_CHECK=1`: 38 scenes, 245 million numbers, none differ.
- AI labs: the lab's headless games load it by themselves (worker logs say `physics: c++ core`), ~12 % more car-seconds a second.
- Wheel ffb: reads wheel fields the core writes back (all of them are: every member the ported functions assign is in `nunpack` / `_susp_native`); `ffb_bench` gives the same forces either way.
- Potato / far cars (4 and 2 substeps), split-screen, ghosts, replays, remote cars (which don't run the tick at all): same path, nothing special.
- Publishing: the export puts the dll next to the exe, the zip and the updater copy the whole folder. `make_installer.bat` warns if it is missing.
- Windows keeps a loaded dll open: see the note in `CLAUDE.md` about pulls while a game runs from source.
