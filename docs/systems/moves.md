# Moves, gates and pulling drivers out

What a body does with its hands, on top of the walking, vaulting and ladders of docs/systems/player.md.

**Moves** (`src/actors/moves.gd`, static functions on a body, called by `src/actors/body.gd`)
- Lower than the chest: walk or run at it and you go over it, no button. Higher: jump, and the hands catch the edge.
- Hanging (`Mode.HANG`): sideways along the edge and round corners, SPACE pulls up, back and SPACE leaps off, C lets go. Walk off a roof
  crouched and you hang from it instead of falling.
- A gap 0.40 to 0.60 m wide: walk at it and you go through sideways (`thin`).
- All of it happens in the deterministic step, so a client does it at once and the host does the same. Whatever changes the world (a kick, a gate)
  is skipped when old commands are replayed (`body.again`).

**Gates** (`src/doors/doors.gd`, kinds in `data/doors.json`, drawn by `src/view/gates.gd`)
- 26 parking lots have a fence and a gate to the alley (`src/bake/buildings.gd _fence()`). The button opens or kicks, running shoulders it, a bullet in
  the lock opens it, a car takes it off its hinges. The panels of the fence are props (`boards`, `sheets`) that cars knock down.
- A gate is an angle, a speed and flags. The host decides, says so once, and everyone swings it from there. Only what isn't as it was baked is saved.
- An open leaf in the way gives way: whoever walks against its face pushes it shut, or further round until something stands behind it
  (`_pushed` in `doors.gd`). Two doors on a narrow landing used to block each other.

**Pulling a driver out** (`src/pop/strays.gd`, seats in `src/vehicles/cars.gd`)
- F at the driver's door of a car in traffic slower than 2.5 m/s. The door opens, it takes 0.95 s, and it stops if the car gets away (`way_t` below 0
  is that part; `Cars.PRIED` tells everyone else).
- The driver becomes a stray: a body like a player's, run by the host, seen through `Game.people`. They fall, get up and run away from whoever is
  nearest, and are forgotten 75 m from everyone. They can be shot and run over, and don't come back. Their id is made from the car's, so they
  keep their clothes.
- Posts `car_taken` (car, who, the driver). Witnesses and police will listen to it.
- A car that lost its door is quicker to get into.

**Cost**: a step with all the probes under 0.3 ms p95, gates 0.01 ms, strays nothing while there are none.

Tests: `moves` (every move, no clipping), `doors`, `moves_net` (two processes, 150 ms, 2% loss: gate, fence, ledge, gap, driver, drive off).
Pictures: `tools/shots/moves.tscn`.

Locks: docs/systems/security.md. Not here yet: drivers who fight back or lock the door; drivers who can be shot at the wheel; taken cars are never
cleared away; shop and house doors open with their interiors (2.6).
