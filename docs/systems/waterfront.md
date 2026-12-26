# The waterfront, and how buildings are made

The first square kilometer of Port Halloway: six avenues climbing away from the water, eleven streets, seven piers, a promenade, a two-deck
viaduct, the foot of Hollow Hill. Map name `waterfront`, baked like the others (about 5 s). Everything is made up from data and a seed,
so there is no layout file to edit by hand:

- `data/districts/waterfront.json`: avenues, streets, building rows, special lots, piers, viaduct, hill, police beats.
- `src/bake/waterfront.gd` turns that into a `MapSource`. The ground is one profile, `street_y(x)`: level across an avenue, sloping between them.
  The detailed slice is 840 m north to south; past it stand plain shells (`coarse` lots), so the skyline goes on.
- `src/bake/buildings.gd` turns lots into buildings. A lot is `{id, x0, x1, z0, z1, y, face, use, style, floors, seed, corner, brand, coarse}`.
- `data/building_styles.json`: walls, windows, colors, street floor, cornices, fire escapes. A new style is a new row. The window layouts at
  the top are baked by number and have to match `LAYOUTS` in `src/render/facade.gdshader`: only append.
- `data/brands.json`: who rents a lot. When those run out, it is a branch of a chain or a name from `data/trade_names.json` (streetlife.md, Names).

Roads got new edge keys for this (all optional, listed in `src/roads/graph.gd`): `oneway`, `walk` (sidewalk width), `trim_a` / `trim_b`, and
the decks `portal` and `pier`. The viaduct's lower deck runs north, the upper one south, on at Alder and off at Yew. Its `portal` edges join the
two ends out of sight, so traffic (1.6) can circulate.

`places.json` lies next to the cells: `doors, ladders, seats, parcels, spawns, lookout, parking, props`, in world coordinates. That is what the game reads to find a
front door or a ladder; read it through `src/actors/spots.gd`. The corner store has a real inside
(docs/systems/holdup.md, `places.rooms`); the other interiors are package 2.6: until then their door is only a place.

Wooden houses (style 0) are dressed by `src/render/siding.gdshaderinc`: the seed picks laps, cedar shingles, boards with battens or old peeling boards, and how well it is kept. Pictures `around_siding`, `around_shingles`.

Materials: `facade` (walls), `paint` (solid metal, signs, frames), `glow` (the same shader, but nothing bumps into it), `pool` (lamplight on the
ground, night only, no real lights). `UV2.y >= 1` on paint or glow makes a shop window with a room worked out behind the glass.

Tests: `buildings` (same bake twice, nothing on a road, at most 40 draw calls a cell) and `waterfront` (walks every sidewalk, drives every lane,
stands at every door, climbs every ladder). Pictures: `shots.tscn -- port_front port_night ...`.

Not here yet: interiors, parked cars, traffic, people, weather. The frame rate on real hardware hasn't been measured on this map.
