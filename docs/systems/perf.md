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

`godot --path . res://tools/perf/count.tscn -- [halloway] [parts] [things] [at=mill]` counts draws and triangles at the places of `places.gd` (rooms,
shop streets, yards), all round, and with `parts` what each view adds. Run it on two builds to compare them where there is no graphics card. Give each
its own XDG_DATA_HOME; a street varies by up to a tenth from run to run. `places.tscn` is the same with real frame rates, for a real card.

`godot --path . res://tools/perf/session.tscn -- [minutes=4] [at=downtown] [plain|sync]` is the game as it is played: traffic, people, full screen. Every
five seconds frame rate, card, main thread, memory and loudness, then the same with one thing taken away. `plain` leaves that out, `sync` tries every way to
wait for the screen. `listen.gd` beside it lists what every script function costs (its head says how; one number at the top may be nonsense, the engine's own
slip). `leave.tscn` goes in, out to the menu and closes.

**Waiting for the screen**: on Windows `video/vsync` caps the frames at the screen's rate and the driver's vsync stays off (`Settings._apply`). With it on, a
Radeon at 165 Hz made 14 fps where 50 were possible, in every kind of window. Never call `window_set_vsync_mode` anywhere else.

**A finished build doesn't survive a call on null** that the editor only reports as a script error. Whoever may leave the tree in the middle of its own input
event asks for `get_viewport()` first (src/ui/pause.gd).

`godot --headless --path . res://tools/perf/around.tscn -- [northgate downtown hill] [secs=20]` stands in a place in the city and says what each
system costs the main thread there. Run two builds one after the other: frames differ by a tenth from run to run, single systems by less.

- Nothing is put together all at once: `Fleet.BUILDS` us a frame for car shapes nobody has seen yet, and a car is drawn like a far one until its models are read. Never wait
  for a low priority task on the main thread: it stands behind everything else that is being read (that froze a new world for up to two seconds). `Thinker` does the job itself then.
- `godot --headless --path . res://tools/perf/hitches.tscn -- [secs=60] [speed=20]` rides through downtown and says which system makes single frames long:
  middle, 99th percentile and worst of each, then the longest frames with what took more than usual. Look at p99 far over the middle.
- Never go through every car, resident or room in one tick because it's their turn once a second: take a slice a tick (`Tow._tick`, `Impound._tick`,
  `Clothes._dress_some`, `Residents.expect`). Car bodies (`CarMesh.ready`) and people (`Person.ready_for`) are worked out on other threads and drawn like
  far ones until then. Only the main thread fills a mesh: the headless renderer loses count otherwise.
- What costs a frame here is draws and scripts, not triangles: on an RX 6600 XT 30% more triangles were free, 250 more draws were 10%.
- Every material of every part of a square is a draw. `src/world/fewer_draws.gd` joins them while a square loads: `glow` into `paint`,
  crosswalks into the road, whatever ends at 480 m into what never ends, and in far squares sidewalks into concrete and roofs into walls.
  Streets and sidewalks are a part of their own that throws no shadow. A new material for the baker needs a thought there.
- Props and rooftop units (`things.gd`, `rooftops_view.gd`) keep a tight box round what they draw, so a kind that is all behind us is left
  out, of the shadows too. A `MultiMesh` with parts that move gets a huge `custom_aabb` of its own (`EVERYWHERE`) besides the node's: without
  it the engine goes over every instance whenever one changes. Write to one only what differs from what is there.
- Every list of a kind of props is a draw: a model has one per look and level. The last level is one list for all looks (`Kind.last`), tinted to
  match, models end at 90 times their size (`SPECK`), and the second level throws a shadow only if it is over 2.2 m tall.
- A room is its walls, its lamps and `src/render/kit_room.gd`: furniture in squares of 3.6 m, one mesh each with the room's colors baked in, all of
  it in one mesh from across the street, and single models only within 3 m. Its shadow comes from the boxes, up to 14 m away.
- What moves pays for every node it is made of. A model on a person, a car or a door is one node (`Kit.node()`, src/render/kit_piece.gd), not
  one per level and material; that took 740 nodes out of the 1,826 around Northgate. A view that draws what rarely changes keeps
  what it last drew and compares, it doesn't build its list again (`cases_view.gd`: 0.9 ms a frame for shops nobody looked at).
- What stands still is looked at in turns: a kind of props when the eye has gone 8 m, parked cars every eighth frame (`fleet._due`), traffic
  lights within 650 m only.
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
