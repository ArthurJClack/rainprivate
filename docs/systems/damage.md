# Car damage

A car bends where it was hit, as deep as the hit was hard. Hoods, trunks, doors and bumpers come loose, then off; glass cracks or goes; wheels bend
or leave. What the engine, radiator, tires and alignment feel is in `src/vehicles/car/damage.gd` (docs/systems/cars.md).

- `src/vehicles/dents.gd`: the shape of one car. A grid of 5 x 4 x 11 points, each pushed up to 0.7 m, and what is on, loose or gone. It only changes
  through 11-byte blows: `crash`, `shot`, `lose`, `fix`. The same blows in the same order give the same bytes on every machine, so `apply()` sticks to
  + - * / and sqrt: no sin, no pow, no random.
- `src/vehicles/bodywork.gd` (`cars.bodywork`): makes blows out of crashes (what one bump does over 0.12 s is one blow) and bullets, and hands them out.
- `src/vehicles/scrap.gd`: what came off, as bodies in the street, at most 60. They stay for hours: docs/systems/persist.md.
  A car knocks them away and doesn't feel it (layer 64, which no car has in its mask): 9 kg wedged under a sill took 15 m/s off one.
- `src/view/dent_look.gd`, `src/render/dents.gdshaderinc`: the grid is a small 3D texture and the vertex shader bends the car with it, so a dent costs
  no new mesh. `car.gdshader` scrapes the paint, `car_glass.gdshader` cracks the glass, `src/view/scrap_view.gd` draws what fell off.

**How hard**: 1.6 m/s (4 mph) leaves nothing, 7 m/s (16 mph) about 0.2 m, 16.5 m/s (37 mph) 0.6 m and parts in the road. A loose hood flies off over
31 m/s. No crash kills the engine outright in Arcade, but a car without a driven wheel goes nowhere. Someone driving in traffic leaves a car that is
a wreck (`src/traffic/driver.gd`).

**Online**: whoever drives the car feels the crash and bends it at once; the host checks the blow, numbers it and sends it to everyone near. The number
travels with the car, so a machine that missed one, or only just came, sees it is behind and asks for the whole shape (about 750 bytes). Bullets
are the host's, and so are fists: a side window goes at the second punch, a windshield never. Shapes are saved with the cars.

**Cost**: a blow under 0.4 ms, once per crash; nothing per frame.

Tests: `car_damage` (rules, the same 20 blows twice, real crashes, bullets), `car_ram` (three processes, 150 ms: the same dents on both).
Pictures: `tools/shots/damage.tscn`.

Not here yet: a body shop to call `Dents.fix`, fire. A car far away shows its dents but not its missing parts. On a client the car it drives goes through
scrap, and someone who joins later sees scrap without its dents.
