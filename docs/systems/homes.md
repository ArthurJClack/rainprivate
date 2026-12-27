# Houses

Every lot whose style in `data/building_styles.json` says `homes` (that is `craftsman`) gets one of 21 kinds of house: `data/homes.json`, a row each.
`src/bake/homes.gd` picks it from the lot's seed (`Homes.of`, kept in `lot.home`) and builds what is above and around the four walls. Walls, front
door and the rooms behind it stay with `src/bake/buildings.gd`, so every house can still be walked into, burgled and lived in. Wider, deeper or taller
houses get other rooms by themselves (interiors.md).

- **Where**: `often` weighs a kind for `town` (Hollow Hill, the waterfront: bungalows, foursquares, victorians, towers, tudors), `suburb` (Greenvale: ranches,
  capes, colonials, farmhouses, split levels) and `flats` (lots with `wide` of 15 and up). A column of a district says `"homes": "suburb"`; without it, `town`.
- **Not twice in a row**: `Buildings._settle(lot, beside)` makes a kind or a color that one of the last two neighbors has unlikely.
- **What a row leaves to the dice**: width, depth, setback, pitch, which way round, porch, posts, railing, shutters, chimney, bay window, dormers, small gables,
  garage, colors of walls, gables, trim, ground floor and roof.
- **Roofs** (`form`): front, side, hip, barn, shed, flat. `over(u, z)` is how high one lies above the walls, which chimneys and dormers ask.
- **Garages** stand 12 m from the sidewalk, behind where a car parks: `lot.garage`, worked out in `city.gd _yard()`. They don't open yet.
- **Siding**: `dress` 1 laps, 2 cedar shingles, 3 boards and battens, 0 by the seed. It travels in the thousands of the seed in UV2.y (facade.gdshader).
- Nothing here adds a draw call: it all merges into the materials the cell has anyway. Small things are `C.PROPS` and end at 170 m.

A new kind = a new row. A new shape of roof = a branch in `roof()`, `over()`, `_edges()` and `loft()` (the attic one walks into, interiors.md). Raise `VERSION` in `src/bake/baker.gd`.

Test `homes`. Pictures without a world, so in seconds: `res://tools/shots/houses.tscn -- ranch tudor`, `-- town`, `-- street`; `-- count` counts triangles.
