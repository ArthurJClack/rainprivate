# Performance gate

`godot --path . res://tools/perf/gate.tscn` flies the same loop over Skerrow and has a car drive the same 2 km of the test road, then
compares with this machine's baseline. `-- full` drives all 10 km: the Phase 0 gate. `-- baseline` makes the run the new baseline.
Results go to build/perf/, baselines to user://perf. `python tools/run_tests.py` ends with the short one (`RS_FULL=1` for the full).

It wants 60 fps (p95), no frame over 33 ms, video memory in budget, and nothing more than 5% worse than the baseline. Without a
graphics card it can't judge frame rate or draws and says so; it still checks the main thread's work, hitches and memory.

- `bake/test_road.gd` makes the road: 10 km, villages, woods, side roads, always the same. It is a normal map called `proving`.
- `vehicles/proving_car.gd` is a plain four-ray car and `vehicles/road_driver.gd` drives it down a route. It only
  loads the road the way a car does; the real car simulation takes its place in 1.4.

`godot --path . res://tools/perf/weigh.tscn -- [place ...]` says what a frame is made of: triangles on screen and in the sun's shadows, and
which things they belong to, heaviest first. Counts, not milliseconds, so it works without a graphics card. The whole city is about 2.2 million.

`godot --headless --path . res://tools/perf/around.tscn -- [northgate downtown hill] [secs=20]` stands in a place in the city and says what each
system costs the main thread there. Run two builds one after the other: frames differ by a tenth from run to run, single systems by less.

- Nothing that runs every frame may walk through `cars.about`: downtown that is 1,400 cars. Boats have a list of their own
  (`cars.boats`); looking for them among all the others cost 1 ms a frame wherever one was. `Models.bike/trailer/boat/bare/open` are one look-up.
- A shader for something as big as the sea has no `discard`: with one a graphics card may work out what lies hidden under the city too.
  `sea_dry.gdshader` has it, and is on only while a boat is within 220 m.
- A `MultiMesh` draws every instance it has room for, a size of zero included: set `visible_instance_count` and keep the ones in use at
  the front, the way `src/view/fleet.gd` and `crowd.gd` do (whoever is last takes the place of whoever leaves). Leaving that out once
  cost 29 of 31 million triangles.
- Cars are whole within 45 m, simple up to 150 m, and simpler still and without a shadow beyond (`CarMesh.far_of`, `tiny_of`).
- In `src/view/play.gd` ask `_prompt()` and `_choices()`, never the body's own: finding out what can be done here means a look at everything
  around, and they do it once a physics step for all (`prompts` in F3). A dozen places asking for themselves once cost 2 to 3 ms a frame.
