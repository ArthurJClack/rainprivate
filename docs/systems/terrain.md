# Terrain, baking and surfaces

`Game.to_fly("skerrow")` bakes the map if needed (about 8 s) and streams it. By hand: `godot --headless --path . res://tools/bake.tscn`.

- `bake/map_source.gd` reads a map: `from_layout()` for the Skerrow export (assets/maps/skerrow/layout.json), `from_r16()` for a square
  16-bit heightmap plus an optional splat of one surface byte per sample. Everything after it is the same for every map.
- `bake/ground_grid.gd` is the finished ground: heights every 4 m, surfaces every 2 m, roads pressed in. Meshes, colliders and lookups
  all read it, with the same diagonal, so they agree exactly.
- `bake/terrain_bake.gd` cuts it into 4, 8, 16 and 32 m levels. Skirts hide the cracks between levels.
- `bake/structure_bake.gd` puts up building shells, trees, creeks, ponds and piers. Shells have no insides yet (Phase 1).
- `bake/baker.gd` writes `baked/<map>/<detail>_<x>_<z>.cell` and a manifest. The key in it is a hash of the source, the data files and
  `VERSION`: raise `VERSION` when the bake's code changes the result. Peers compare keys to know they have the same world.
- `world/baked_source.gd` streams it. `surface_at(x, z)` gives the row of data/surfaces.json under any point of a loaded full cell.

Bakes run on worker threads. Two Godot 4.7 traps: reading a Mesh's arrays back on a worker waits for the main thread (so the bake keeps
plain arrays), and `ResourceLoader.load()` on a worker leaks a little every time (so cells are our own files, world/cell_data.gd).

The ground, roads and walls wear the materials of textures.md.

Not done: the water is a stand-in until 1.17, the tunnel is only in the road graph, trees have no trunk colliders, and an exported
build needs `*.json` in its export filter.
