# Events

`Events` (src/autoload/events.gd) is the signal bus. Sim code uses `Events.post(name, args)`: it queues, and the Clock
delivers the queue at the start of the next 30 Hz tick. A listener that posts is heard one tick later. View code and
the streamer emit directly.

| Signal | Payload | Sent by |
|---|---|---|
| `cell_loaded` | cell id, detail (1 low, 2 full) | Streamer, on this machine only |
| `cell_unloaded` | cell id | Streamer, on this machine only |
| `origin_shifted` | how far local positions moved | world/origin.gd, on this machine only |
| `entity_spawned`, `entity_removed` | entity id | the entity registry, through Game |
| `crime_seen` | crime record (shape comes with 1.10) | nothing yet |
| `shot_fired` | {by: person id, gun, x, y, z, loud: m it is heard, tick}; host only, melee isn't one | nothing yet (1.8, 1.10) |
| `load_seized` | load id, agency | nothing yet |
| `heat_changed` | player, agency, heat 0 to 5 | nothing yet |
| `money_changed` | player, kind, amount, reason | nothing yet |
