# Cars

F at a door gets in, F again gets out. Hold it at the passenger side to ride along.

- `data/cars.json`: the models: name, gearbox, seats, colors, and the shape their body is built from. `data/car_specs/`: what the physics
  needs, `data/car_sounds.json`: what the engine is. Both dumped from Shitbox Rally (tools/cars/README.md).
- `src/vehicles/car/`: the simulation, ported: engine, clutch, gearbox, diffs, turbo, tires, brakes, aero, fluids, fuel, damage. `native/` there is
  the same in C++ (`addons/sbr_native`, source in `native/`); the scripts take over where the library is missing or disagrees in its self-test.
- `src/vehicles/cars.gd`: every car in the world, who simulates it, seats and doors, online. `handling.gd`: the pedals and wheel to the car, Arcade and Sim.
  `pilot.gd`: a plain driver for tests, until 1.7.
- `src/vehicles/car/electric.gd`: a car with a motor instead of an engine (`electric` and `kwh` in its row, docs/systems/carlife.md).
- View: `drive.gd` (keys and pad), `fleet.gd` (draws them all), `car_mesh.gd` (bodies, from the shape row), `car_view.gd` (one close car: doors, dials, lamps),
  `chase.gd` (camera, both views), `voices.gd` and `car_sound.gd` (sound), `src/ui/car_hud.gd` (every car's own dash: dash.md).

**The car decides the gearbox.** A manual never changes gear by itself, stalls, and needs the clutch; `driving/auto_clutch` works the pedal and
nothing else. An automatic has P R N D, creeps and kicks down, and has a manual mode only if the real one would. No setting changes that.
`driving/handling`: Arcade steadies a slide and keeps ABS and traction control on, Sim is the car as it is. Arcade tires also take four times the knock before they cut
(`tough` on a wheel): a street that turns uphill cut them at 90 km/h. Bullets, spikes and crashes don't ask it.

**How an automatic behaves** is `src/vehicles/car/auto_box.gd` with the numbers in `data/vehicles/gearboxes.json` (five styles and which car has which).
- *Which gear*: a map of pedal against road speed. Light foot: next gear near 2,000 rpm. Floored: just before the limiter. The way back down lies under the way up,
  so it doesn't hunt, and it won't take a gear that couldn't hold the speed (hills, trailers). It takes a moment to make up its mind.
- *How it shifts*: the pull dips while one clutch hands over (`box_share`), then the ratio slides to the next gear's (`box_ratio`) and the revs with it. A kickdown lets go,
  flares, and then pulls. P or N to D: nothing, then a thump. Older boxes shift slower, softer, and coast in the low gears (`freewheel`).
- *Converter*: slips and multiplies at low speed, creeps, locks up at a cruise (`tc_lock`: one more small drop in revs) and lets go for the pedal, the brake or a hill.
- *L* is one below D (E at D): first and second only, with engine braking. Down a gear at a time, never past the limiter.
- *Oil* (`box.oil_c`): slipping heats it. From 135 C shifts go soft, later it hardly pulls. Hauling uphill in too high a gear does it.
- The twin clutch has no converter: shifts in a tenth of a second, and slips a clutch to creep. Left alone in M at a cruise it goes back to D.
`bare` cars (the recordings from Shitbox Rally) use its own simpler rule, `drivetrain.update_auto`. Test: `auto_box` (`TRACE=1` prints every drive).

`drivetrain.breath`: a throttle is wide open for a slow engine long before the pedal is on the floor, so a quarter of the pedal is over half the pull at low revs.
Close behind another car there is less air to push (`wake_of`). `src/view/feel.gd` puts tires, bumps and shifts into the pad (`driving/rumble`).

**A car is a few numbers** (place, turn, look) everywhere on the map and only gets a body near a player (`_near`). Standing ones sleep (with somebody at the wheel they don't: `_settle` rubs away the rocking on stiff tires, test `still`). Far ones are
one draw per model (MultiMesh, about 1,000 triangles); within 45 m it is the full mesh with doors, seats and dials.

**Online**: whoever drives works out the physics and sends 50 bytes 30 times a second. The host believes it if they are at the wheel and the car
could have got there, moves it on by the time the packet took, and passes it on through `Game.cars`. Everyone else sees it about 100 ms in the past. Nobody at the wheel:
the host's. None of it needs a player on the host's own machine. Two people driving into each other still only feel their own side: 1.6.

**Sound** is made as it plays from the engine's cylinders, firing order, exhaust and revs (no recordings), with echoes off the walls around
the listener and muffled when something is in between or the windows are up.

Tests: `car_drive` (against numbers recorded in Shitbox), `car` (gearboxes, getting in and out, being hit, a wet slide, laps of the waterfront) and `car_net`
(two processes, 150 ms, 2% loss). Pictures: `tools/shots/cars.tscn`, `driving.tscn`. `tools/shots/engines.tscn` writes each engine to a .wav.

Locks: docs/systems/security.md.

## Cars that hit each other online
`src/vehicles/bumps.gd`. Each machine works out a crash with its own car in it at once:

1. Someone else's car about to touch one of ours comes *loose*: it has its weight and wheels back here, so it isn't a wall.
2. What our car did to it is sent to whoever drives it (`car_hit`, through the host, who checks that it can be true). They add only what their own
   machine hasn't given them already.
3. From a quarter of a second after the last touch it is led back to where its own machine says it is; after 0.9 s it only follows again.

Close to a car of ours (32 m) others are shown where they are now, not 0.1 s ago, or two cars side by side would never touch at the same moment.
A driver the host doesn't believe ten times in a row is put back (`car_back`).
A moving car costs each viewer about 3 kbit/s: a new course only when the last one is 5 cm or 1 degree off, needles 4 times a second.
Tests: `car_net`, and `car_ram` (guest into a parked car, guest and host both ways, guest into guest; 150 ms, 2% loss).

## What they leave behind
src/view/tire_fx.gd draws rubber on the road, tracks in loose ground, tire smoke, dust, spray, breath from the exhaust, steam from a boiling radiator
and sparks, for the cars within 45 m. It only reads the wheels. Everything floats in one MultiMesh and lies in another: 420 puffs, 900 strips.
Wipers are in src/render/car_glass.gdshader: they go when it rains and the engine runs, and what they passed over stays clear for a moment.

## Steps, blocks and walls
The wheels are rays. A ray that finds something steeper than `Wheel.STEEP` is no ground, so nothing drives up a wall. In front of the front tires and
behind the rear ones the body has a bar (`Hull.guards`) that reaches down to 0.68 of a tire's radius: curbs go under it, a knee-high block doesn't.
Without it an SUV that rolled into a 45 cm block was thrown 3 m up and onto its roof. Test: `car -- only steps`.
A model may drive by another one's file: `spec` in data/cars.json.

## Parked on a slope
Places to park are a point and a direction. `Cars._lie(r)` tilts a car that was put down flat to the ground under it, when it comes near a
player (host only, asked again until the street is loaded). Test `city_life` measures it.

**Headlights** (src/view/headlight.gd, src/render/headlight.gdshader): the spot light on the nose (`car_view.gd _beam`) comes in so flat that it lights
fences and cars but not the street, so what the lamps do to the road is painted on whatever lies ahead, out of the picture's depth, each lamp on its own.
They come on by themselves in the dark, once per ride (`cars.gd _lights`): whoever switches them off to hide keeps them off.

A car that the physics shoots off (two shapes deep in each other, thousands of m/s within a step) is put back to where it was with the
speed it had, `Cars._tame`; four times in a row and it gets a new body, `_apart`.
