# Performance gate

`godot --path . res://tools/perf/gate.tscn` flies the same loop over Skerrow and has a car drive the same 2 km of the test road, then
compares with this machine's baseline. `-- full` drives all 10 km: the Phase 0 gate. `-- baseline` makes the run the new baseline.
Results go to build/perf/, baselines to user://perf. `python tools/run_tests.py` ends with the short one (`RS_FULL=1` for the full).

It wants 60 fps (p95), no frame over 33 ms, video memory in budget, and nothing more than 5% worse than the baseline. Without a
graphics card it can't judge frame rate or draws and says so; it still checks the main thread's work, hitches and memory.

- `bake/test_road.gd` makes the road: 10 km, villages, woods, side roads, always the same. It is a normal map called `proving`.
- `vehicles/proving_car.gd` is a plain four-ray car and `vehicles/road_driver.gd` drives it down a route. It only
  loads the road the way a car does; the real car simulation takes its place in 1.4.
