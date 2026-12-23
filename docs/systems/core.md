# Core

- **ids.gd**: 7 bits of kind, 56 of counter. The host mints; the counters are saved, so an id never comes back.
- **entities.gd**: id to record, with indexes by kind and by cell. Change a cell only through `move()`. Snapshots are columns, not dictionaries.
- **rng.gd**: `stream(name)` depends on the world seed and the name only.
- **clock.gd** (autoload): 30 Hz ticks, at most 3 a frame, the rest dropped and counted. 48 real minutes a day by default.
- **slicer.gd**: queued jobs under a ms budget. A budget can only hold if single jobs are small.
- **cost.gd**: wrap work in `begin()` / `end()`; F3 shows it.
- **world_state.gd**: one world's ids, entities, streams and save. `Game.state` is the current one.

Multiplayer: the host owns all of it. The seed, the clock and the id counters go into the join snapshot (0.9).
