# RAINSHADOW: architecture

Copied from the master plan's Engineering section on Dec 23 2026. If the frame order, a core data shape, a message or a
save rule changes, change it here and in the plan.

## Repo layout
```
rainshadow/
  project.godot
  src/
    autoload/      Settings, Clock, Events, Game, Net, Streamer, PS2, Retro (thin; no game rules)
    core/          ids, entity registry, rng streams, save/load, time slicing, math helpers
    world/         cells, tiles, floating origin, terrain, water, weather, day-night
    roads/         road graph, lanes, junctions, signals, navigation queries
    vehicles/      ported Shitbox car sim, vehicle tiers, damage, compartments, trunks
    traffic/       lane followers, parked cars, traffic rules, reactions
    actors/        player controller, puppets, ragdolls, animation, interaction
    pop/           resident database, schedules, sim tiers, memory, gossip
    combat/        weapons, ballistics, damage, gun audio, explosions
    police/        agencies, files, heat, dispatch, pursuit, stops, investigations
    smuggling/     goods, stash, concealment, route board, market, network staff
    crime/         robberies, theft, holdups, safes, loot
    economy/       money kinds, prices, fronts, laundering, property
    clothing/      layers, outfits, descriptions, wear
    phone/         phone shell and every app as its own folder
    net/           sessions, replication, interest, host migration
    ui/            HUD, menus, map, vfont
    view/          everything that draws the sim (one view script per sim system)
    bake/          offline tools: heightfield, cell meshes, road meshes, interiors
  data/            JSON and .tres: goods, agencies, cars, guns, clothes, districts, apps, radio
  assets/          models, textures, audio (source files only, no .import committed)
  tools/
    tests/         one headless test scene per system: <system>_test.tscn
    perf/          perf probes and the perf gate runner
    shots/         screenshot tools
  docs/            design notes per system, the patch notes, release steps

```

## Code rules
Sim and view split. Anything under src/<system>/ runs headless with no nodes that draw. Drawing lives in src/view/. Same as FOR/AGAINST’s src/sim and src/view.
Fixed sim tick: 30 Hz for game rules, physics at 60 Hz (cars 8 substeps), view interpolates. Far population at 1 Hz on a worker thread.
Entities by id. Every person, car, item, stash and load has a stable 64-bit id in core/ids.gd. Systems refer to ids, never node paths. That makes saves and networking simple.
Content is data. Goods, agencies, cars, guns, clothes, shops, apps and radio stations are rows in data/. Adding a gun or a police agency is a data change, not a code change.
Events, not calls across systems. Systems talk through Events signals (crime_seen, shot_fired, load_seized, cell_loaded...). Police listens to crime events; it never reaches into the smuggling code.
Same GDScript rules as the three games: typed Variants (var x: float = d.x), preload over new class_names, American English, SI units in the sim.
Determinism where it matters: seeded rng streams per system so a test run is repeatable and a host and client agree.
Hot paths in C++ later, behind the same API: start in GDScript; move only what the perf gate flags.

## Tests and gates
Every system ships with tools/tests/<system>_test.tscn: headless, prints <SYSTEM> TEST: PASS or a list of FAIL lines, exit code = failures.
tools/run_tests.py runs the parse check, every system test, and the perf gate. Nothing merges red.
Perf gate: a scripted fly-through and drive-through of the built map on a fixed seed, recording frame time, draw calls, sim ms per system and memory. A change that makes any budget worse by more than 5% fails.
Net test: two headless clients plus a host on localhost run a scripted session and compare world hashes every second.
Shot tools render fixed camera positions to PNG for visual review.

## Data formats
Rows: one JSON file per table under data/, with a schema comment at the top and a test that loads every row.
Cells: baked to res://baked/<map>/<detail>_<x>_<z>.cell with merged meshes, colliders, prop instances, nav and spawn points.
Saves: one file per world, a header plus one section per system, each system writes and reads only its own section; versioned with upgrade functions.
Network: the same per-system sections as the save, sent as snapshots plus deltas.

## Branching and releases
main = last release, dev = daily work, claude/<topic> per session. One work package per branch.
Releases through the updater and release scripts the three games already use.

## Frame and tick order
One frame on the host, in this order. Clients run the same steps but skip anything marked host.
Input is sampled, and local predicted actions are stamped with the tick number.
Net in: apply snapshots and deltas that arrived, and reconcile predicted bodies against them.
Sim tick (30 Hz), run as many times as the clock owes, at most 3 per frame:
Clock, then Events flush.
Streaming requests (cells to load and unload).
Population brains (Real tier).
Traffic drivers.
Police, then smuggling and crime (host).
Interest rings per player (host).
Persistence deltas.
Physics (60 Hz) with cars at 8 substeps. Then props, then ragdolls.
Worker jobs: the Light and Abstract population tiers, cell builds, audio bakes and path requests run on the thread pool with results merged at the next tick start, never mid-tick.
View: interpolate between the last two sim states, then animation (motion matching, IK), view systems, HUD.
Net out (host): per player, build the delta for everything in their rings, prioritized by distance times importance and cut at the bandwidth budget.
A system that needs another’s result reads it one tick later through Events or the entity registry. That keeps every system testable alone.

## Key algorithms
The starting formulas. Every constant lives in data/ so tuning never needs a code change.
System
How it decides

Streaming priority
Each cell scores (1 / distance) x (1 + speed toward it / 20 m/s). The 9 cells around each player always load first, then the highest scores up to the memory cap. Cells unload 30 s after they leave every ring.

Interest rings
Full ring 150 m (everything, high rate), mid ring 400 m (cars, people and props at low rate), far ring to the horizon (only landmarks and big events). Leaving a ring takes 20 m more than entering, so nothing flickers.

Net priority
Each entity scores importance / max(distance, 5 m), where importance is player 10, driven car 8, cop 6, resident 2, prop 1. The highest scores fill the per-tick byte budget first. An entity skipped this tick gets +50% next tick, so nothing starves.

Witness confidence
c = base by sense x light x (1 - rain/2) x clamp(1 - distance / 60 m) x min(1, seconds seen / 2). Masks cap the face part, as Masks and identity describes. Memory fades by half every game day.

911 calls
A crime becomes a call if a witness with a phone and nerve under a threshold sees it (chance = 0.6 x c), or an alarm or camera with a live link fires. The dispatcher’s delay is 20 to 90 s, scaled by how busy the agency is.

Heat
Per agency, 0 to 5 stars. Each crime adds points by severity x (1 + 0.5 per witness who called). It falls by 1 point a game minute when no unit can see you, and stars step down at the thresholds. Each agency only adds heat for what it knows about.

Search area
A circle around the last sighting, radius 40 m + 8 m/s x seconds since, capped by agency. Units search the circle’s roads and hiding spots, and you have lost them when you’re outside it and nobody can see you for 30 s.

Market price
price = base x region factor x (demand / supply)^0.5 x (1 - 0.3 x recent seizures), clamped to 0.4 to 2.5 times base. Flooding a market with your own sales raises supply there.

Traffic density
Cars per km of lane by district and hour from data. The spawner keeps the full and mid rings at target and spawns only out of view or behind cover.

Resident tiers
Real below 80 m, Light below 400 m, Abstract beyond, with 10 m of hysteresis. At most 60 Real residents per player; past that the farthest drop to Light early.

## Core data shapes
```
Entity      { id: u64, kind: u8, cell: u32, owner_peer: u8, flags: u16, sections: {system -> data} }
Resident    { id, seed: u32, name, age: u8, body: u8 + morphs[12], face: u8 + morphs[60],
              voice: u8 + pitch/timbre/accent, taste: u8, traits: u8[10], home: id, work: id,
              car: id, schedule: template_id + overrides, links: [(id, kind, strength)] <= 12,
              memory: ring buffer of 32 records, status: enum, tier: Real|Light|Abstract }
MemoryRec   { what: u8, subject_desc: u32 hash, car_desc: u32, where: cell+pos, when: game_min,
              confidence: u8, about_player: peer_char_id or 0 }
Car         { id, model: u16, owner: id, plate: u32, paint: u16, setup_blob: <=300 B, wear: f16[24],
              fuel: f16, damage: u8[32], contents: [item ids], tier: Full|Simple|Kinematic }
Item / Bag  { id, kind: u16, holder: id or 0, pos, contents: [(kind, count, weight)], hot: bool }
CellDelta   { cell: u32, version: u32, moved: [(prop, pos, rot)], broken: bitset, dropped: [ids],
              signs: bitset, liquids: [spill ids], cleanup_at: game_min }
AgencyFile  { agency: u8, subject: player_char_id, sightings: [sighting ids], linked: bool,
              heat: u8 0..5, last_seen: cell+time, cars: [plates], associates: [ids] }
```

In data these are Dictionaries with typed accessors; hot ones (Resident, Car) move to packed arrays per field once the perf gate asks for it.

## Network messages and bandwidth
Message
Reliability
Rate
Size

Player input (client to host)
Unreliable, last 3 redundant
30 Hz
24 B

Player body snapshot
Unreliable
30 Hz own, 15 Hz others
28 B

Driven car
Unreliable
30 Hz
48 B

Simple-tier car
Unreliable
10 Hz in full ring
20 B

Kinematic car
Unreliable
2 Hz
8 B

Real resident
Unreliable
10 Hz
16 B

Light resident
Unreliable
2 Hz
8 B

Awake prop
Unreliable, by priority
10 Hz
18 B

Events (crime, heat, deals, bag handoffs, reveals)
Reliable ordered
On change
8 to 64 B

Cell delta on load
Reliable
Once per cell
up to 4 KB, compressed

Join snapshot
Reliable, chunked
Once
about 200 KB

The budget is 64 kbit/s per client (about 8 KB/s). A typical downtown frame in a player’s rings has around 6 cars, 30 residents and 10 props, which is about 5 KB/s, leaving room for events and spikes. Over budget, the host drops the lowest-priority unreliable updates first and never drops reliable events.

## Saves
One file per world: user://saves/<world>/world.sav with a header (version, seed, game time, players), then one section per system written by core/persist.gd. Each section is versioned on its own, with an upgrade(from, data) function.
Writes go to a temp file and swap in, so a crash never corrupts a save. Autosave every 5 real minutes and at safehouses, keeping the last 3.
Online characters (Phase 8) use the same sections, stored on the server.

## Content pipeline
Blender 5.x sources in art/blender/ are exported by scripts in tools/blender/ to .glb in assets/, as the three games already do. Nothing is exported by hand.
Naming: <kind>_<name>_<variant> (car_harbor_wagon_a, prop_crate_wood_b). Collision meshes end in -col, LODs in _lod1 and _lod2.
An import check script fails the build on any asset that is over its triangle budget for its kind, has texel density outside 256 to 512 px per meter, is missing LODs, has non-power-of-two textures, or has an unnamed material.
Textures come from photo scans and hand painting, cleaned into albedo, normal and an ORM map (occlusion, roughness, metal), compressed in Godot’s VRAM formats for Compatibility.

## Debug tools
F3 overlay: frame time, ms per system, draw calls, entities per tier, net bytes per peer.
F4 inspector: click any person or car to see its id, tier, brain state, schedule, memory, file and net priority.
F5 time and weather: speed up, pause, or set the hour and weather.
Heat map: where police, crimes and players have been in the last game day.
Replays: any session can be recorded as input plus seed and played back headless to reproduce a bug.

