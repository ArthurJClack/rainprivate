# Locked cars and getting into them (1.21)

Every car at a curb is somebody's and has a lock. One look says how hard it is: an old car has nothing, a newer one a red light blinking on
the dash, and a bar, a clamp, a camera or a dog are there to be seen before one touches it.

- `data/security.json`: years and price per model, and the tiers. `src/vehicles/security/lock.gd` has the rules, no nodes: `tier_of(model, year)`,
  `roll()` for a car's bits, `slim()`, `start()`, and `word()`, what the button in the seat says. All of it is `Row.sec`, 16 bits that go out with
  the car's look and are saved in its section. 0 = open with the key in it: traffic, police and story cars, and whatever a test puts down.
- Tier 0 is left open, or old with the key behind the visor. 1 is an old lock: slim jim, wires. 2 to 4 have an alarm and an immobilizer.
- The hands are `Body.Mode.BREAK` with a `Task`: HANDLE (always first), SLIM (hold, let go on the click), SMASH. They are steps of a body like any
  other, so a guest does them without waiting and the host decides; being hit, or the car leaving, ends them. In the seat `Body.wire` fills while
  the button is held. The body tells the car through `cars.touch(id, what, body)`, the host changes the bits and sends `cars.touched`.
- `src/vehicles/security/security.gd`, host: gives parked cars their owners (someone who lives or works within 450 m and drives that model, if there is one),
  sounds alarms (30 s; people in earshot look, an owner within 160 m comes out), dogs, hidden switches (the engine dies after 14 s), keys and the
  knack (every lock makes the next one quicker). An owner who sees it calls the police. Otherwise a car taken 12 m from its spot is a theft in
  `Game.state.police.thefts`, and it is reported when its owner next goes somewhere, with a description only if there was a camera.
- An owner with their hands up hands over the key when threatened. A key opens and starts that car for good and undoes its extras, the clamp too.
- `src/view/locks_view.gd`: the light, the extras, and the sounds of one's own fingers. The pin clicks, so it can be done by ear.
- Locked trunks stay shut; an open bed is an open bed.
- Costs nothing for cars nobody touches, except for a look around by the few dogs.

**Online**: the bits are the host's. `keys` tells every player which cars are theirs and how good they are. Somebody inside can open the door for the others,
because a car with someone in it isn't locked.

**Test**: `python tools/run_tests.py lock` (parts: `-- only curbs tools starts extras heard owner theft guest`). Pictures: `res://tools/shots/locks.tscn`.

Newer cars, trackers and selling them: theft.md.

**Not yet**: taking a clamp off without the key. Keys from pockets: pockets.md. Plates: carlife.md.
