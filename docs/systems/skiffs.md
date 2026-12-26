# Boats one drives (4.11, the first four)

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
  `skiffs_view.gd` cuts the sea out of the hulls (`sea.hulls`, the 8 nearest), and does foam, wakes and spray.

**Online**: as cars. Whoever steers runs it, the host keeps what is aboard and how much water is in it.

**Test**: `python tools/run_tests.py skiffs` (parts: `-- only rows float run turn reverse row swell sink tip moored ride wet cases shot dock guest`). Pictures: `skiffs.tscn`.
`Sea.hold` holds the tide for pictures and stops its current as well.

Who else is out there, the Coastal Patrol among them: [afloat.md](afloat.md).

On trailers and down the ramp: [towing.md](towing.md).

**Not yet**: cars on boats. Gas: a pump at every dock ([carlife.md](carlife.md)). Rods: [fishing.md](fishing.md).

Close by, a boat is fitted out with models of `assets/helm` (`tools/blender/models/helm.py`): engines, propellers, seats, levers, screens, lines, fenders, oars. `_fit()` in `src/view/boat_mesh.gd` says which and where; without the model, or from far away, the old boxes are drawn. The hull, glass, dials and wheel stay drawn by the game.
