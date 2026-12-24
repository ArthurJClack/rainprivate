# Traffic

150 cars at the busiest hour, on every street of the waterfront; the whole city has as many a kilometer, but only round the players (city.md). The host runs them; everyone else just sees cars.

- `data/traffic.json`: how many, by the hour, which models, and which roads they use.
- `src/traffic/ways.gd`: the road graph (baked into places.json as `roads`) as pieces: a lane from one stop line to the next, and every turn
  through a junction, with which turns cross and who goes first.
- `src/traffic/traffic.gd`: the rules, numbers only. The intelligent driver model for distance. **A junction is entered only with a turn that was
  given out, and nobody gets one that crosses another's**, so traffic can't crash into itself. Never into a junction there is no way out of.
- `src/traffic/town.gd`: gives each trip a row in `src/vehicles/cars.gd`. `set_busy(0)` empties the streets (most tests do).
- `src/traffic/driver.gd`: the driver after a crash.
- `src/view/signals.gd`: the lamps. Lights are a function of `Clock.tick_count`, so nothing is sent. Which crossings have them: `_has_lights()` in
  `src/bake/waterfront.gd`; the others have stop signs for whoever comes off the street.

**On rails and off**: a trip follows its line exactly and costs next to nothing. Near a player it has a car like any other, frozen. When one is about to
be hit it comes loose (bumps.gd); once it is, `derail()` makes it a real car with a `Driver`: brakes, hazards, a few seconds, then back to the
nearest lane and into the traffic. After three tries, or on its roof, it is left there, and cleared away when nobody is within 160 m.

**What they notice**: people on foot and every car that isn't traffic. They brake, honk, and after 5 s go round over the center line if nothing comes.
A shot within 45 m makes them hurry off.

**Lights and siren**: `traffic.send(trip, duty, path, goal)` gives a trip a way of its own; duty 2 drives along the middle, through reds once the
junction is empty, while the others pull over. It is what the police drive on (docs/systems/police.md).

**Online**: a new course only when the last one is 10 cm (near) or 25 cm (far) off. About 25 kbit/s for the 50 cars one player has round them.
Traffic isn't saved.

Tests: `traffic` (an hour of it: no collisions, no gridlock), `town` (real streets, a crash, two games). Pictures: `tools/shots/traffic.tscn`.

Not here yet: taking a car from its driver, drivers who get out or come after you, calling the police, changing lanes, alleys and the ferry
lanes, lights that people walking obey.
