# Smuggling (1.12)

The first whole run: a skipper on Pier 38 has cases, somebody uphill has a van to put them in, and between the two there is traffic,
the police and whatever you do to the boxes.

**Goods** are rows of `data/goods.json`: smokes, geoduck, pistols. Each has a size in liters, a smell (0 .. 1), how much it is worth, how easily
it breaks, how long it stays fresh, and the deed it counts as when the police find it. A new one is a new row plus a case in `data/props.json`.

- `src/smuggling/loads.gd`: a case is an entity (`Ids.Kind.LOAD`, section `load`). On the ground and in the hands it is a prop
  (`props.gd` keeps 16 spare numbers a kind for us, `F.AWAY` = not in the world), so carrying, stacking, throwing and the network come for free.
  In a car it is only a line in `manifest`, which every machine has (`cargo` message). Cars have `room` in liters (`data/cars.json`).
  What is in there weighs the car down where it lies (`car.cargo_kg`, `cargo_at`), and crashes shake it.
- `src/smuggling/runs.gd`: the skipper, the buyers, offers, jobs, money. `data/smuggling.json` has the places, the prices and the lines.
  Any case of the right kind from the stack counts for the job. Whoever carries one, or rides in the car, is in on it and gets paid:
  evenly, or 40% first to whoever took the job (a choice at the skipper, in company). Damaged or stale cases pay less. The buyer
  won't pay while the police are after you. Shoot the skipper and there is no work for 20 game hours.
- `src/police/stops.gd`: a patrol with nothing to do pulls over who drives faster than about 47 mph past them, drives at night without lights, or has cases
  in an open bed (sometimes). Stop and an officer walks to the window: what smells gets noticed (each case adds to it), and now
  and then they look for no reason. Nothing found: a ticket at most. Something found: they take it and arrest you. Drive or
  run off: a case of its own, and the chase from 1.11.
- `src/view/cargo_view.gd` draws the cases in beds and open trunks, `src/ui/job_hud.gd` the job and where it goes.

**Online**: the host decides who got a case first, who may take what, and all the money. Each player is sent their own job (`job`), only when
it changes. Nothing needs a player on the host.

**Test**: `python tools/run_tests.py smuggle_v0` (parts: `-- only run ticket found flee guest`). Pictures: `res://tools/shots/smuggle.tscn`.

**Not yet**: plates and wanted cars (2.14), hidden compartments, more suppliers and prices that move (Phase 2), dogs (4.14).

A case can also be sold from under the counter of a shop of one's own: [firms.md](firms.md).

**Overboard** (src/smuggling/overboard.gd): X in a boat throws the last case over the side one looks at, as long as there is somebody to
hide it from (or one holds the wheel of choices open). It floats, drifts and can be hauled in from a boat that lies beside it. Salt water
is bad for some goods: `soak` in data/goods.json is what it takes of their worth. Test: `afloat` parts `dump unseen haul`.
