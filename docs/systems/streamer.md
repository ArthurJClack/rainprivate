# Streaming and floating origin

`Streamer.start(origin, source)`, then `Streamer.set_viewer(peer, x, z, vx, vz)` each frame in world coordinates.

- Rings: full cells to 300 m, low cells to 1.5 km, 512 m tiles to 6 km. 24 m of hysteresis. Squares go 30 s after leaving every ring.
- A `cell_source.gd` makes the squares: `build()` on a worker, `place()` on the main thread. `placeholder_source.gd` makes gray blocks; `baked_source.gd` streams baked maps (terrain.md).
- The main thread gets 1 ms a frame. It always does at least one swap, so one heavy square can go over: keep `place()` light.
- One ring of one viewer is scanned per frame, which keeps the cost flat.
- Multiplayer: every peer draws only its own rings. `sim_cells()` on the host is the union of everyone's full rings.

`world/origin.gd` is the root of everything in the world. Past 2 km it moves all its children back by whole cells, before
physics. Store and send `to_world()` coordinates, never node positions. Code that remembers a local position across
frames, and particles in global space, must listen to `shifted`.
