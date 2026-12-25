# Things in the street

Trash cans, benches, lamp posts, hydrants, crates, bus shelters: about 2,000 on the waterfront. If it looks loose you can move it, if it looks
weak it breaks.

- `data/props.json`: a row per kind: its boxes (looks), what you bump into, mass, what it takes to tear it off (`hold`) or break it (`break`),
  whether it can be carried. A new kind is a new row, plus somewhere to stand.
- `src/bake/waterfront.gd` `_prop()` puts them down; they go into places.json as `props`, not into the cells. A thing's number is its place in
  that list, so its save goes away when the list changes length.
- `src/props/props.gd`: the rules. Bodies only within 34 m of a player, asleep until something touches them, at most 180 awake.
- `src/view/things.gd`: drawing, one MultiMesh per kind and material; pieces, papers, coins, hydrant water. Pieces are only for show.
- `Body.holds` / `toss`: what someone carries. USE picks up and puts down, FIRE throws.

**Nothing is a wall for a car that is fast enough.** Just before a car reaches something, `_driven_into` works out its energy: a lamp post gives way
at 32 kJ (about 25 km/h with a family car), glass and crates burst without slowing it. Under that it does stop the car.
**Nobody gets stuck**: standing still, a heavy thing is part of the street (layer 1); once it moves, people pass through it. Light things are kicked aside.

**Online**: the host keeps `moved`, what is no longer as it was, and shares it through `Game.props`: moving things 15 times a second, resting ones once, so
who joins later gets it too. A client moves and breaks what it touches at once and goes over to the host's version 0.7 s after letting go.
`moved` is also what is saved. Something left alone for 20 minutes goes back in its place once nobody is within 110 m.

Tests: `props` (rules, save, 500 at once) and `props_net` (two processes, 150 ms, 2% loss). Pictures: `tools/shots/props.tscn`.

Not here yet: shop windows, fences, vending machines, payphones and doors (they come with interiors, 2.6), climbing onto what moves, hiding in dumpsters.

**Tied down in a pickup or on a trailer** (`src/props/ties.gd`, docs/systems/towing.md): no body, `place(i)` is where the car is.

**Spares**: `setup(..., more)` takes rows that stand nowhere until `lay(i, at, yaw)` puts one into the world; `take_away(i)` removes it (`F.AWAY`).
They are never tidied up by age. Smuggled cases are these (docs/systems/smuggling.md).

A part of a prop is a box unless its row ends in `round` (src/view/soft_box.gd): a number takes that many m off every edge (cushions, trash
bags), `["y", 0.28]` only off the edges along y (barrels, bottles, a duffel along x). What comes, goes or breaks is drawn anew the next
frame (`Props.changed`, `Things._news`); everything else gets a look in turn, one kind a frame.

A third number in `["y", r, share]` narrows it toward its far end: cones, buckets, umbrellas. Small parts get fewer sides, so a
planter of 32 balls stays near 1,500 triangles.