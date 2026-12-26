# Car life: gas, tires, plates, parking (2.14)

`src/vehicles/life/`, `data/vehicles/car_life.json` (all numbers), `src/view/car_life_view.gd`. Test: `car_life`. Pictures: `carlife.tscn`.

What a car carries along is `Cars.Row.life`, a small dictionary that is saved with the row and goes to everyone: `t` tint, `p` plate (none: its own; -1 taken off), `h` plate turned away (cameras.md),
`m` mud, `b` blood, `f` flat wheels as bits, `d` dead battery, `nospare`, `glove` / `visor` (cash, gun, plate), `by` who drove it last, `wrong`, `bill`, `held`, `paid`.
Fuel is in the car's own state (`fuel_l`); nothing else asks how it got there.

- **Places** (`src/bake/service.gd`): a lot with `use` gas, charge, wash or impound in a district file (`lots`) becomes one. The bake writes where pumps, posts, booths, bays
  (chargers get a screen, a plug and its cable: `_charger`) and the gate stand into the map's `service` list; `life.sites` reads it. Raise `VERSION` in baker.gd when this changes.
  A pump has a side for each car (screen, grades, card, nozzle, hose), the roof has lamps: a pool on the ground from the bake, and `lamps` for `Lamplight.fixed`, which lights people and cars.
- **Gas**: hold use at a pump with the car next to it. The clock runs in dollars, pay at the booth. Driving off with a few dollars on it is `gas_theft`, with the plate read out.
  The engine burns `burns` times what it should, or nobody would ever stop. Dash lamp at `warn`, a word at a quarter, `warn` and nearly nothing. Jerrycan: siphon and pour, crouched at the filler.
  Stranded: help comes to the roadside for $60 (the wheel menu).
- **Electric**: `electric` in cars.json = [W, N, m/s] and `kwh`; `car/electric.gd` extends car.gd, the tank is the battery (kWh). The Tamuro Lumen is the one there is. Chargers: slower past
  80 %, some broken or taken, less range in the cold (`reach_in(deg)`).
- **Tires**: spikes, glass on the road and bullets cut them. Hold use at the wheel with the spare from the trunk. Spares are sold at stations.
- **Batteries** go flat with the lights left on, and one parked car in 25 has a dead one. A running car within 6.5 m or a booster.
- **Plates** are things: `Dossier.plate(car)` is what is screwed on, "" for none. A swapped one breaks the link between the car and its file until its owner misses it (`missed`),
  then the number itself is reported. New papers from a garage end it all. No plate, a dirty one, blood and limo tint are reasons to be stopped (`stops.gd`).
- **Glass**: `Life.through(r)` 0 .. 1, what a camera or a witness gets of the face behind it. `Life.legible(r)`, `Life.bloody(r)`, `Life.hides(r)` for the rest.
- **Wash**: drive into the tunnel, pick from the list, handbrake on. Mud, blood off; tint is sold there.
- **Parking** (`impound.gd`): `wrong(r)` says lane, corner, hydrant, pump, walk or "". A ticket after `grace`, the truck after `tow`, never while someone stands near. The lot asks
  the owner for `fee` + `day`; without papers there is the gate, or whatever drives through a fence. Cars held for `keeps` days are auctioned.
- **Glovebox and visor**: `stash` (I) inside. Every parked car has one, with what its owner left there, once.
- **Leaning out**: a passenger with a gun aims out of the window (`body.leans()`, `arc` and `wide`), and is as hittable as anyone.
- Lists to pick from (booth, tunnel, glovebox) are `life.board` = {title, list: [[what, text]]}; `life.ask(what)` sends the pick. The host decides and pays.

**Online**: the host owns `Row.life`, hoses, cables and money. Whoever drives a car pours its own fuel in (`life_fill`). What is impounded follows the name on the money, so everyone has their own.

**Not yet**: the tow truck isn't seen at work, nobody stands at the counters, residents don't fill up or drive electric cars, trailers and work trucks (3.14).

**At the docks**: every floating dock has a pump (`Berths.pumps`, kind `dock` in `sites`) that fills boats only, dearer than in town. It goes
up and down with the tide. Test: `afloat` part `gas`.
