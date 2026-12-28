# Traffic

150 cars at the busiest hour, on every street of the waterfront; the whole city has as many a kilometer, but only round the players (city.md). The host runs them; everyone else just sees cars.

- `data/traffic.json`: how many, by the hour, which models, and which roads they use.
- `src/traffic/ways.gd`: the road graph (baked into places.json as `roads`) as pieces: a lane from one stop line to the next, and every turn
  through a junction, with which turns cross and who goes first.
- `src/traffic/traffic.gd`: the rules, numbers only. The intelligent driver model for distance. **A junction is entered only with a turn that was
  given out, and nobody gets one that crosses another's**, so traffic can't crash into itself. Never into a junction there is no way out of.
- `src/traffic/town.gd`: gives each trip a row in `src/vehicles/cars.gd`. `set_busy(0)` empties the streets (most tests do).
- `src/traffic/driver.gd`: the driver after a crash.
- `src/view/signals.gd`: the lamps, five a post: two heads, the green arrow, walk or a hand, the seconds left to cross (lamps.md). Lights are a function of `Clock.tick_count`, so nothing is sent. Which crossings have them: `_has_lights()` in
  `src/bake/waterfront.gd`; the others have stop signs for whoever comes off the street.

**On rails and off**: a trip follows its line exactly and costs next to nothing. Near a player it has a car like any other, frozen. When one is about to
be hit it comes loose (bumps.gd); once it is, `derail()` makes it a real car with a `Driver`: brakes, hazards, a few seconds, then back to the
nearest lane and into the traffic. After three tries, or on its roof, it is left there, and cleared away when nobody is within 160 m.

**What they notice**: people on foot and every car that isn't traffic. They brake, honk, and after 5 s go round over the center line if nothing comes.
A shot within 45 m makes them hurry off.

**Lights and siren**: `traffic.send(trip, duty, path, goal)` gives a trip a way of its own; duty 2 drives along the middle, through reds once the
junction is empty, while the others pull over. It is what the police drive on (docs/systems/police.md).

**Online**: a new course only when the last one is 10 cm (near) or 25 cm (far) off. About 25 kbit/s for the 50 cars one player has round them.
Traffic isn't saved, until a player drives it (`cars.adopt`).

Tests: `traffic` (an hour of it: no collisions, no gridlock), `town` (real streets, a crash, two games). Pictures: `tools/shots/traffic.tscn`.

# The rules of the road

- `data/traffic/drivers.json`: kinds of drivers (cautious, aggressive, distracted, drunk at night, elderly, learner, tourist): gap, speed, how long
  they take to react, how patient they are, whether they brake for amber. `src/traffic/habits.gd` rolls one for each trip.
- `data/traffic/controls.json`: how long lights take, how soon help comes, how many park, deliver or are from elsewhere.
- `src/traffic/control.gd`: which signs stand and which lights work, from what became of the props. On every machine, so nothing extra is sent for signs.
- `traffic.rushes(t, on)`: an ambulance or a fire engine on its way. It drives like the rest, a little faster, but lights and signs don't count and whoever is ahead
  moves over. `works.gd` turns it on when it sends one out and off when it stands.
- `src/traffic/works.gd` (host): everybody who leaves a car, tow trucks, sign crews, the officer in the crossing, curb places, bus stops.
- `data/traffic/lines.json`: what they say.

**Signs are things.** A stop sign somebody ran over is not there, for a driver from elsewhere: they slow down a bit and roll through, yielding to the
right. Whoever lives here stops anyway. `visitors` is how many are from elsewhere; `habits.slot` is the resident at the wheel, -1 for somebody from elsewhere.

**Lights** (`Graph.Light`, `Graph.Out`): a post that is down, or shot `shots` times, is dark, and then everybody stops and goes in turn. At night the
small crossings blink. A left turn gets an arrow at the start of its side's green. After `cop` seconds an officer comes to a dark one if it is a big
crossing or a busy hour, stands in the middle and lets one side go at a time, until the crew has it working again (`crew`).

**Jobs** (`Works.Job`): `tow` for a wreck in the street, `fix` for a sign or a light, `cop` for a dark crossing. The truck starts out of sight, drives
there like everybody else with its amber lights on, stops, and somebody gets out and does it. The flatbed winches the wreck up and drives off with it;
hit it and the wreck comes off. All of them are cars you can steal and people you can talk to or rob.

**Crashes and tempers**: two who ran into each other get out, have a word and swap papers. A car whose driver is out has its key in it. Stand in front of
a car, or sit in its way, and they honk, come closer, and the hotheads get out (`Works._raged`).

**The curb**: some look for a place, back in, get out and go through a door; others come out of one and drive off. A parked one is in the save, a driving
one isn't. Vans stop in the second row for a delivery, buses at every shelter, over at the curb: `Spots` keeps parked cars away from them (`data.bays`, `traffic.bus_bays`). Who gets on and off: `src/pop/riders.gd`. Everybody slows down past a wreck.

A person who left their car is a stray (`strays.step_out`) with a list of steps, see `Works.Person`. They need `Stray.pose` for what their arms do.

Tests: `traffic_rules` (`-- only kinds hour sign dark lamps crew cop tow crash steal rage curb bus guest`). Pictures: `tools/shots/rules.tscn`.

Trailers and loads: towing.md, "Traffic".

Not here yet: railway crossings (the map has no rails), alleys. The ferry: [ferry.md](ferry.md).

## Bicycles
A row of `models` in `data/traffic.json` that is pedaled gets legs (`Trip.legs`, m/s at most) and rides by the parked cars (`Trip.hug`).
They keep to streets, off the big roads, and nobody sets out in a downpour. A car behind one goes past it (`_pass`, `Trip.past`): out by
`PAST`, which still is its own side of the street, unless the corner is near. Test: `traffic_rules`, part `pedal`.

## Riding along: the bus and cabs
`src/traffic/fares.gd` (host), numbers and lines in `data/traffic/fares.json`, the meter in `src/ui/fare_hud.gd`. Test `fares`,
pictures `rides.tscn`.
- A car whose row says `works` bus or cab takes passengers in every seat but the driver's while its driver is in it: `Cars.fare(r, seat)`.
  `_seats()` leaves the driver alone then, `vacant()` says yes only while it stands. In a cab the back fills up first.
- A bus has `benches` in its shape: places by row, everybody in by the front door on the right and down the aisle (`walk` of
  `Models.seats`). $2, or what somebody has. It waits a few seconds for whoever is on their way to the door.
- F while it rolls rings the bell (`Body.wire` = -1, `touch(.., "bell")`): it stops at the next curb and one is out as soon as it
  stands. At the end of the map it stops and everybody has to leave.
- Cabs (`fareway`) are traffic. E with one in the picture within 48 m waves it down (`cab_wave`): the host finds it a way with
  `Ways.closest` and `Ways.way` (only by turns the rails have; the police use the same) and has it stop there with an errand of kind `cab`. `busy` tells everybody whose it is.
- In the back it goes where our map points: `lookout.goal()`, sent as `cab_to` whenever it changes. The meter is a start price and
  so much a kilometer, paid on arrival or on getting out. Holding E jumps to the last 45 m (`Traffic.leap`) in the dark, for the
  price of the whole way.
- Ordered by phone (`order(peer)`, app Curbline): the nearest free cab within 420 m, or one that turns up some streets away. It waits
  80 s instead of 30 and drives after whoever walks on. Not with police after them. Numbers: `phone` in data/traffic/fares.json.
- Talking to the driver (hold T, `says()`, `speak(what)`): chat, tip, hurry, take it easy. They know what is true: the street of a police
  car within 420 m and posts on Puddle, else small talk, nothing twice in a ride. One who was tipped puts up with one star. Words: `talk`.
- A gun held up in the back empties the driver's seat and counts as a carjacking. With the police after somebody in it, a cab
  pulls over and won't go on, and none stops for them.
- Hit by something, it is a car like any other until its driver is back on the road. Then it looks for the way again.
