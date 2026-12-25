# Towing: trailers, straps, winches

`src/vehicles/towing/`, `data/trailers.json` (what a trailer is), `data/vehicles/towing.json` (all other numbers). Drawing: `src/view/trailer_mesh.gd`, `trailer_view.gd`, `tow_view.gd`.
Tests: `towing` (physics on a pad, then by hand in the waterfront; `HANDS=1` runs only the second half, `TRACE=1` prints), `towing_net`. Pictures: `towing.tscn` in the street, `trailers.tscn` one by one.

- **A trailer is a car** without an engine: a row of `Cars` like any other, with wheels, suspension, tires and dents, made by `spec.gd` and run by `trailer.gd` (extends car.gd, `rolls` = no
  handbrake holds it, `stand(down)` the jack). Numbers from 180 (`Models.BEHIND`). `Models.trailer(id)`; `Models.bare(id)` is a bike or a trailer, for anything that asks for doors, glass or a cabin.
- **A link** (`towing.links`, by the id of what is pulled) has a kind: `BALL` a hitch, `STRAP`, `DECK` standing on a flat bed. `Row.tows`, `Row.pulled`, `Row.decked` point at them. Up to 4 in a row.
- **Ball**: a pin joint between two real bodies, so weight on the tongue, sway with the load too far back, pushing on the brakes and folding up in reverse come out by themselves. Surge brakes follow
  the truck's pedal. A hard knock (`knock`) or a roll (`roll`) throws it off.
- **Strap**: a spring that only pulls. It snaps at `holds`. The car behind steers after it and brakes by itself, with a dead engine and no booster.
- **Deck**: the car on it isn't simulated any more, its weight and inertia go to the trailer (`_burden`: springs, tires and the box feel it). Winch up from `reach` behind, lower it the same way.
  The hookline is a flatbed itself.
- **Hitch ratings** by class and model: 0 is no ball. Over it nothing stops anyone, but the truck squats, the brakes fade and the box hunts and gets hot.
- **By hand**: on foot at the coupler, at a bumper with another car's bumper near, or beside the deck. `offer / at_work / done` are called from `life.gd` for everything from `Do.HITCH` on. Tying up a car
  that isn't yours sets its alarm off and is tampering, unless the truck is a tow truck (`works`).
- **Room**: closed trailers and the utility one have a trunk (`room`, liters, as in cars.json).
- **Online**: the host owns the links (`tow`, `tow_cut`, `tow_off`). Whoever drives simulates the whole train and sends every piece of it; for everyone else a hitched trailer is set onto the ball.
- **Save**: section `cars`, key `tow` of a row.

**Not yet**: bikes and barrels tied down on the utility trailer, trailer lights that need a plug, scales, boats.
