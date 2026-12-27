# Towing: trailers, straps, winches

`src/vehicles/towing/`, `data/trailers.json` (what a trailer is), `data/vehicles/towing.json` (all other numbers). Drawing: `src/view/trailer_mesh.gd`, `trailer_view.gd`, `tow_view.gd`.
Tests: `towing` (physics on a pad, then by hand in the waterfront; `HANDS=1` runs only the second half, `TRACE=1` prints), `towing_net`, `hauls`. Pictures: `towing.tscn` in the street, `trailers.tscn` one by one.

- **A trailer is a car** without an engine: a row of `Cars` like any other, with wheels, suspension, tires and dents, made by `spec.gd` and run by `trailer.gd` (extends car.gd, `rolls` = no
  handbrake holds it, `stand(down)` the jack). Numbers from 180 (`Models.BEHIND`). `Models.trailer(id)`; `Models.bare(id)` is a bike or a trailer, for anything that asks for doors, glass or a cabin.
- **A link** (`towing.links`, by the id of what is pulled) has a kind: `BALL` a hitch, `STRAP`, `DECK` standing on a flat bed, `RAIL` a trailer in the traffic, `FERRY` lashed on the car ferry ([ferry.md](ferry.md)). `Row.tows`, `Row.pulled`, `Row.decked` point at them. Up to 4 in a row.
- **Ball**: a pin joint between two real bodies, so weight on the tongue, sway with the load too far back, pushing on the brakes and folding up in reverse come out by themselves. Surge brakes follow
  the truck's pedal. A hard knock (`knock`) or a roll (`roll`) throws it off.
- **Strap**: a spring that only pulls. It snaps at `holds`. The car behind steers after it and brakes by itself, with a dead engine and no booster.
- **Deck**: the car on it isn't simulated any more, its weight and inertia go to the trailer (`_burden`: springs, tires and the box feel it). Winch up from `reach` behind, lower it the same way.
  The hookline is a flatbed itself.
- **Bikes** go into any `bed`: pickups, the open trailer, flatbeds (E beside the bike, `load.reach` from the tailgate). They are pushed, not winched, hop over a tailgate, and stand strapped down by four
  straps. Same link as a car on a deck, so saved and online by itself. `floor_of(shape)` is how high the bed is.
- **Freight** (`src/props/ties.gd`, test `ties`): loose things from the street (`data/props.json`: not bolted, up to `freight.kg`) strapped down in a `bed`. E at the tail with one in the hands, hold E beside
  a barrel or trash can near the tail; E with empty hands takes the last one out. `slot()` finds a place from the cab back, then on top of what `stacks` or `bears`. A tied thing has no body: `props.ties.on`
  says which car and where in it, so nothing is sent while it rides. A crash over `freight.holds` or a roll throws all of it out. Save: `tied` in the props section. Smuggled cases keep the tail end.
- **Backing up** (`steering.gd` `_back_up`, option `driving/trailer`): the stick asks for a fold between car and trailer, the car steers the wrong way round for it. `Car.rig` has the measures.
- **From the seat**: N drops what hangs on the ball or strap while standing, and hitches a trailer whose cup is within `seat` of the ball (`towing.from_seat`).
- **Sounds** (`src/view/tow_sound.gd`): rattling comes from how fast its springs move, more when it is empty; a clunk when the slack in the hitch changes sides; the winch; a strap letting go.
  `python tools/film.py tow` and `winch` film them.
- **Traffic** (`src/traffic/hauls.gd`, host; `data/traffic/hauls.json`; test `hauls`): some pickups, vans and SUVs pull a trailer, some flat ones have a car on, beds have a bike or a set of things in them.
  Behind a car on rails the link is a `RAIL`: no physics, `follow()` pulls the axles after the hitch on every machine, so only the link is sent. The host turns it into a `BALL` as soon as the car in front has no
  `trip` (hit, hijacked) and back when its driver finds the lane (`on_terms`). `Trip.trail` is how long it is for everybody else; narrow turns (`TIGHT`) are avoided. The things in the beds are the last numbers
  of props.gd (`props.pool`), and go back there when nobody has been near for a while. `hauls.mine` is what nobody has taken yet; it is cleared away out of sight.
- **Taking it**: whoever drives a car from the traffic has it in the save from then on, with all it pulls and carries (`cars.adopt`, called in `tow.gd`).
- **Selling**: Birdie looks at what hangs on a strap or stands on a deck first (`garage.brought`); it rolls down the ramp by itself if there is room.
- **Hitch ratings** by class and model: 0 is no ball. Over it nothing stops anyone, but the truck squats, the brakes fade and the box hunts and gets hot.
- **By hand**: on foot at the coupler, at a bumper with another car's bumper near, or beside the deck. `offer / at_work / done` are called from `life.gd` for everything from `Do.HITCH` on. Tying up a car
  that isn't yours sets its alarm off and is tampering, unless the truck is a tow truck (`works`).
- **Room**: closed trailers and the utility one have a trunk (`room`, liters, as in cars.json).
- **Online**: the host owns the links (`tow`, `tow_cut`, `tow_off`). Whoever drives simulates the whole train and sends every piece of it; for everyone else a hitched trailer is set onto the ball.
- **Save**: section `cars`, key `tow` of a row.

## Boats on trailers

Two trailers have a `cradle` in `data/trailers.json`: `slipway` for boats to 20 feet, `longslip` for the big one. The numbers are in `boat` of `data/vehicles/towing.json`.
Test: `slips` (parts: `-- only rows stands launch winch out sizes sinks police birdie traffic guest`). Pictures: `slips.tscn`.

- **The ramp** (`ramps` in `data/districts/waterfront.json`, `_launch_ramps()` in `src/bake/waterfront.gd`, `places.ramps`): out from the quay between Pier 36 and the dock south of it, down to under the
  lowest water. How far one has to back down is up to the tide. Two trailers stand beside it in a new city, one with a boat on it (`Cars._leave_slips`). The big map has its name.
- **On and off** are the same link as a car on a flat bed (`DECK`), so mass, save and network come for free. E at the winch post at the front: `LET IT FLOAT` once there is `deep` of the boat's draft over the ground
  at the trailer's tail, `WINCH ... UP` with a boat within `reach` behind. The ground is where the trailer's own wheels say it is (`_water`), so it works on any slope and beach, not only here.
- A trailer that goes under lets its boat go by itself (`_swims`). Without walls it sinks (`flood.gd`). On land the water runs out of the hull and the outboards are tilted up.
- **Nobody rides** in a boat on a trailer. Cases can stay in it: an officer who stops the truck sees them, and looks into everything it pulls (`Stops._behind`).
- **Traffic** brings some along (`boat`, `boats_on` in `data/traffic/hauls.json`), Birdie buys what comes on a trailer (`garage.brought`).

**Not yet**: trailer lights that need a plug, scales.
