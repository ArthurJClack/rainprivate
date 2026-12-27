# Networking

The host owns the world; clients send what they do and get told what changed. Solo is a session of one, so systems ask `Net.is_host()`
and `Net.my_peer()` (1 to 8, the host is 1; on the world server 2 to 250 and nobody is 1, docs/systems/server.md) and never check for single player. ENet by address (port 27490) or Steam lobbies when the
GodotSteam addon is in addons/ (not tried yet: the addon isn't in the repository).

- `net/sections.gd`: how a system replicates. `Net.sections.add(name, {snapshot, delta, apply, hz})` for things that change now and then
  (reliable), `add_movers(Movers.new(name))` for things that move. Register at start-up, the same on every machine.
- `net/movers.gd`: motion as segments (a place, a tick, a velocity) that cost bandwidth only when the course changes. Host calls
  `set_motion()` and `drop()`; clients listen to `appeared` / `vanished` and ask `position(id, tick)`. Interest, priority, budget,
  loss and late joins are handled inside.
- `net/interest.gd`: full ring 150 m, mid ring 400 m (twice a second), 20 m of hysteresis.
- `net/rpc.gd`: `Net.calls.on(name, handler, from_clients)` and `send()` for messages that must arrive. A client's message is a request:
  the handler checks it. Clients can't send what isn't marked, nor more than 40 a second.
  From 400 bytes on the host packs them (zstd): mostly what somebody is told in the second they join.
- `Net.quick`: the same calls, unreliable and bytes only, for things that are worthless when late (a player's commands). 70 a second.
- What isn't sent reliably waits for the end of the frame and goes out as one packet (`_pack`, `Op.BUNDLE`), or half of what a friend gets would be
  headers. Pings don't wait. `headers` on F3 is what is left of that.
- `net/clock_sync.gd`: clients run on the host's tick, usually within one. Each answer to a ping says how early and how late the host can be; the last twelve
  together say it well, and when two can't both be right the host lost time and the old ones go. Up to 40 ticks off are worked off by
  running slower or faster, never by a leap. `best()` is the guess, `host_tick()` glides after it. `Net.clock.view_delay()` is how far back to draw others.
- `net/meter.gd`: bandwidth by section, on F3. The budget is 64 kbit/s a client (twice that in the 12 s after joining, or moving traffic waits behind the parked cars), saved up to a peak of 256.

Joining: HELLO, WELCOME (world, seed, map key, clock), the client loads the map (bakes it first if needed), READY, then every section.
A client's `Game.state.remote` is true: nothing gets saved and no ids get minted there.

Somebody who loads a city answers nothing for ten seconds or more. ENet takes that for the length of the line and would send a lost packet again only
after as long as that, while everything behind it waits (it was 29 s). So a line whose resend time is over `RESEND` gets pings until it is back down
(`_settle`), and a client's READY counts only then, `SETTLE` s later at most. The test `stall` loses a packet on purpose.

Testing: `Net.sim_lag` and `Net.sim_loss` fake a bad line. `Movers.audit` hashes what a client should see every second and compares.
net_test runs that with 1,000 entities (`RS_NET_S=120` for longer), join_test goes through the menu's way in with a second process.

Predicted bodies: docs/systems/player.md. Not here yet: host migration.
