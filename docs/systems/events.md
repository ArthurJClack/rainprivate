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
| `crime_seen` | {what, by: person id, witness: person id, desc, car, by_ear, sure, x, y, z, at: game s}; host only | src/pop/minds.gd, once per witness |
| `crime_reported` | the same, when that witness has got through on the phone | src/pop/minds.gd |
| `story_step` | group, step id | a mission log, later |
| `car_taken` | car id, who took it, the driver | src/pop/strays.gd |
| `car_stolen` | car id, who drove off in it, whose it was (person id or 0); host only | src/vehicles/security/security.gd |
| `passed_away` | {kind: gone, gone_officer, vigil or filled, name, title, x, z}; host only | src/pop/lifecycle.gd |
| `shot_fired` | {by: person id, gun, x, y, z, loud: m it is heard, tick}; host only, melee isn't one | src/combat/combat.gd |
| `load_seized` | load id, agency | nothing yet |
| `load_seized` | the case's id, agency (0 the bureau); host only | src/police/stops.gd, police.gd |
| `heat_changed` | the player's peer number, agency (0 the bureau), heat 0 to 3; host only | src/police/police.gd |
| `money_changed` | player, kind, amount, reason | src/economy/wallet.gd (kind `cash`) |
| `bank_pulled` | whose account (person id), agency, how many visits to a machine it shows, reports the bank wrote; host only | src/economy/cash.gd |
| `safe_open` | the shop's id, who opened it (person id), whether it was blown; host only | src/crime/store_security.gd |
| `van_robbed` | the armored truck, who opened its back (person id), whether it was blown; host only | src/economy/rounds.gd |
| `store_found` | the shop's id, what was found ([till, safe, shelf, wires, search]), whether it is on tape; host only | src/crime/store_security.gd |
| `police_checked` | the player's peer number, agency, what for (long_gun, disorder, brawl, fight, self_defense, gun_out), fine in $; host only | src/pop/social.gd |
| `race_started` | the race's id (data/races/courses.json), how (pot, pinks, alone), how many cars; host only | nothing yet |
| `race_ended` | the player (person id), the race's id, place, s it took, $ won; host only, once for each player who gets there | nothing yet |
