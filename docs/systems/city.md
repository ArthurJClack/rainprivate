# The whole city

Map `halloway`: the waterfront in the middle, then Old Mill, Tech Campus and Northgate up the shore, the Stadium District and the Container
Port down it, Hollow Hill and Lakeshore behind the interstate, and Greenvale across the lake. 6.1 by 6.1 km, about 1,900 lots and 220 km of
lanes. It is what PORT HALLOWAY in the menu, the world server and the bots run on. `waterfront` is still a map by itself: small, quick to
bake, and what most tests play in.

- `data/districts/halloway.json`: the neighborhoods (avenues, streets, building rows, open lots), links between them, freeways, exits, water,
  farms, trees, landmarks. Edit it by hand. A neighborhood is a grid; what isn't one (stadium, port, mall, campus) is an `open` block.
- `src/bake/city.gd` extends `waterfront.gd` and runs its steps once per neighborhood (`_use(part)`). The ground between them is a smooth
  field pulled toward whatever is near (`_field_row`). Freeways are two one-way roads, cut where a ramp meets them.
- `src/bake/baker.gd` keeps `made_of.bin` next to the cells: what went into each file. Cells that come out the same are left alone, so after a
  change in one neighborhood only the cells around it get written (25 s instead of 50). Raise `VERSION` when the code that writes cells changes.
- Far away, 512 m tiles with the outlines of the buildings are drawn to 6 km, so the skyline is there from everywhere.
- `places.json` has two more keys for the paper map: `ground` (how many of `land` are land; the rest are piers) and `water`, and `names`.
- A bridge deck gets sidewalks if its edge says `walk`; a freeway's first piece out of one road says `fork` so no wall stands in the middle.

## What a big town changes

- Traffic (docs/systems/traffic.md): a town with over 90 km of lanes isn't filled. There are as many cars a kilometer as in the small one, but
  only within 800 m of a player; new ones start at least 300 m away, unless somebody has just arrived. Left behind they go, but not a car on
  duty, and none that somebody took or sits in.
- Parked cars all exist (about 5,000), but only `Cars.about` (620 m round the players) is moved, shared and drawn.
- Residents: more doors, more people, up to `most` in `data/pop/templates.json` (1,000 now). 2,000 is package 2.9.
- Police: `maps` in `data/police/agencies.json` says how many units and which beats a map has.
- Saves: `src/world/moving.gd`. The first time the city opens and there is only a save of the waterfront, it takes that over: cars somebody
  drove, cases, bags, money, stores and the police's files come along; the street and the people who lived there start over. The same code
  keeps cases and bags right when a map gets another lamp post.

The two bridges to the port open for ships (`src/world/drawbridge.gd`, places.json `bridges`, test `bridges`, pictures `bridges.tscn`). An edge
with `span` [x, z, r] has no road there: the two moving halves lie in the gap. The host rings the bell every 4 to 9 minutes, the arms come down,
`traffic.close()` holds the lanes, and it waits up to a minute for whoever is still on it. Everybody works out the tilt from the tick it began.
What lies around a house on a lawn (paths, hedges, fences, beds, sheds, laundry) is `src/bake/garden.gd`, by the house's own seed. Mailboxes and what stands in the back are rows of `props.json` with models of `tools/blender/models/yards.py`; `MORE` in garden.gd lists the extras, trunks are kept clear. The kinds of trees are `KEYS` in `src/bake/structure_bake.gd` (`CONIFERS`, `CROWNS`, a dead snag); a cell has one kind of conifer and one of broad-leaved tree, since each kind more is one more thing to draw. A lot with
`through` has a ramp over its back and gets no backyard. Power poles: `city.gd _wires()`, clear of the ramps; they break and their wires fall (docs/systems/props.md).

Tests: `city_bake` (every lane, sidewalk, door and ladder, everything connected, the same bake twice, a change that writes only its own cells,
sizes) and `city_life` (a save that moves in, traffic, people and patrols all over town). Pictures: `shots.tscn -- city_west city_port ...`.

## Lamplight
Lamps have no real light: a square that only adds light, and only at night, lies under each (`_pool` in buildings.gd for posts, `_wash` for lamps on
walls, which also run down the wall; `light_pool.gdshader`). People and cars get theirs from `src/view/lamplight.gd`.

## Trees and bushes
Four trees in `src/bake/structure_bake.gd`: a fir, and by `CROWNS` a round maple, a tall narrow one and a birch. A street or a patch of wood has one kind
(`kind_at`). Crowns are tufts out of `assets/effects/leaves.png` (painted by tools/textures/leaves.py) on a dark core, lit as one round thing;
`foliage.gdshader` cuts them out, turns some orange, red or yellow, and never shows one edge-on. The seed of a tree is where it stands, or UV2.y where
it was merged. Pictures of all of them: `res://tools/shots/trees.tscn`, needs no world (`-- far` for the ones far
away). Those are a few skirts or one lump with shared corners: every cell and tile keeps its own copy, and the city has a budget on disk.
The ground is forest floor only under trees (`_meadows`), everything else green is grass. `trees` in halloway.json: woods of `n` trees or `groves` of a few each.
Where grass turns into woods, sand or mud the edge wanders (`STRAY` in ground_grid.gd); paved ground and fields stay straight.
A lot with a freeway ramp over its back (`lot.through`, squares in `_slips`) has nothing behind the house. Alleys don't count: the test says how many are bare.
