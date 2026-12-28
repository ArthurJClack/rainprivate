# Boats one drives (4.11)

A 12 foot rowing skiff, a 16 foot aluminum work skiff (40 hp), a 19 foot runabout (150 hp) and a 31 foot boat with three engines and 900 hp that nobody
buys for fishing. They lie at the floating docks. To everything that doesn't care they are cars: rows, seats, locks, theft, the network, the save.

- `data/boats.json`: one row each, its `_schema` says what the numbers are. A new boat is a row at the end, plus a row in `data/car_sounds.json`,
  `data/security.json` and `data/dashes.json`. Model numbers start at `Models.WET` (210). `Models.boats()` lists them, `Models.boat(id)` asks; `Models.ids()` stays cars only.
- **Physics**: `src/vehicles/boat/boat.gd` extends `car.gd`, without wheels on a road.
  - Six points along the bottom push up as far as they are under the sea of `src/world/sea.gd`, waves and tide included, so it rolls and pitches with them.
  - Enough speed and the ones amidships and aft push harder: the bow rises, the boat climbs its own wave and planes (`planes`).
  - The screw pushes where it is turned to, so the stern swings out. Gas off means hardly any steering. Oars push stroke by stroke and turn on the spot.
  - Reverse has `back` of the thrust. Water coming in makes it heavier and lower.
- **Docks**: `berths.gd` works out the berths from the rows in places.json. Nobody at the helm: beside a dock it is tied up, anywhere else it lies at anchor. Either way it
  has no physics then, only the sea lifting it, which every machine works out for itself (`lie()`).
- **Getting in**: from the dock, from the shore, or out of the water. From either side one gets the helm if it is free. Out again goes to the dock when there is one beside, else overboard.
- **Holes**: bullets under the rail and hard hits let water in (`cars.holed`), a pump bails what it can, the bilge lamp comes on. Full, it goes down and stays down.
- **Cargo**: cases go in the open stern (`Loads`, `THE BOAT`), so a load can come and go by sea.
- **Locks**: a key and wires like a car, no doors or windows. The rowing skiff has neither.
- **Looks**: `src/view/boat_mesh.gd` lofts the hull from its row. `boat_view.gd` turns engines, screws and oars, hangs the fenders out and shows water in the bilge.
  `skiffs_view.gd` cuts the sea out of the hulls (`sea.hulls`, the 8 nearest), and does foam, wakes and spray. `_sheets` is the water a planing hull throws aside,
  `src/render/foam.gdshader` the foam of every boat: it is eaten from its holes instead of fading (UV in m, UV2.x = 1 in the air).

**Online**: as cars. Whoever steers runs it, the host keeps what is aboard and how much water is in it.

**Test**: `python tools/run_tests.py skiffs` (parts: `-- only rows float run turn reverse row swell sink tip moored ride wet cases shot dock guest`). Pictures: `skiffs.tscn`.
`Sea.hold` holds the tide for pictures and stops its current as well.

Who else is out there, the Coastal Patrol among them: [afloat.md](afloat.md).

On trailers and down the ramp: [towing.md](towing.md).

## Cars on boats: the landing craft

`guillemot`, 35 ft, two engines, a flat deck with a ramp for a bow (`boat.deck` in its row; `decks.gd`; test `landing`; pictures `landing.tscn`, with `MAP=halloway` for `west east`).
There is nothing to press:

- Run it up a launch ramp or a beach and get up from the helm: the ramp comes down onto the ground its rays find there. Take the helm again and it goes up.
- A car that stands still on the deck is lashed down: a `DECK` link of the towing code, so the save and friends get it without anything extra. Its weight and its place trim the boat.
- With the ramp down, whoever gets into the car takes the lashings off by that. A car driven on nose first has to back off again.
- `Car.STOP` (layer bit 21) is a wall only cars run into, short of the stairs, so no tail or nose rides up on them.
- The Coastal Patrol looks into cars on the deck too. When the boat sinks, the car goes with it.
- Where one lies: `data/water/landings.json`, per map. A map gets launches from `launches` in its row (`_launches()` in `src/bake/city.gd`), Port Halloway has one on
  each side of the lake, so one can cross it without the bridge. The harbor has the ramp of [towing.md](towing.md).

The ferry that takes cars: [ferry.md](ferry.md). Gas: a pump at every dock ([carlife.md](carlife.md)). Rods: [fishing.md](fishing.md).

Close by, a boat is fitted out with models of `assets/helm` (`tools/blender/models/helm.py`): engines, propellers, seats, levers, screens, lines, fenders, oars. `_fit()` in `src/view/boat_mesh.gd` says which and where; without the model, or from far away, the old boxes are drawn. The hull, glass, dials and wheel stay drawn by the game.
