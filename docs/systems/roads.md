# Roads

`roads/graph.gd` is the one model: nodes, edges and lanes (fields listed at its top). Classes (speed, lanes, surface) are rows in
data/road_classes.json. Build it with `add_node`, `add_edge`, `split_edge`, then `finish()`; after that only `closed` changes.

- `route(from_lane, to_lane, profile_name, {"avoid": {class: factor}})` is the fastest way, exact, about 0.1 ms on 1,000 junctions.
  A router is built per profile name on first use and again after a closure, so close roads in one go.
- `light(node, edge, time)` is a pure function of time. Host and clients agree without sending anything.
- `set_closed()` is the host's; clients get it from `snapshot()` / `restore()`.
- `lane_point(lane, s)` turns a lane and a distance into a position and heading.
- Loose ends in a map's roads are joined to the road they stop at, ramping at one in eight. What is left is marked `dead_end`.

`bake/road_bake.gd` makes the meshes: ribbons cut back at junctions, junction patches, verges, curbs and sidewalks in town, bridge decks.
