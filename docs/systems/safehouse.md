# The safehouse, tow trucks and the whole slice

**The room** (`src/home/safehouse.gd`): the wood shop front in block [0, 4] on the west side, row `safehouse` in
data/interiors.json. Everybody starts there and wakes up there after a hospital stay. E at
- the bed: well again, and the game is saved. Not while the police are after you.
- the locker: puts away what is in your hands, or hands back what went in last; with no guns about it, your cash. 12 guns at most.

Each character has their own locker (`Game.state.lockers`, by `Wallet.key_of`), nobody else can open it. Only the host changes one; its
owner is sent the new contents (`locker`) and what happened (`home_note`).

**Joining**: a friend who comes in stands next to the host, wherever that is (`Players._beside`): right, left, behind or in front, at the
first place with a floor, room to stand and no wall in between. Next to the car when the host sits in one. On a server without a
player of its own they start in the safehouse.

**Tow trucks** (`src/vehicles/tow.gd`): in a world that never ends, cars people leave lying about have to go. One that a player was
last in (`Cars.Row.used`) a game day ago is taken away once nobody is near, a wreck after two hours; past 40 of them the oldest go sooner. Never one at the
safehouse, with cargo in it or with somebody in it. Empty curbs get a parked car again, out of sight.

**The gate of Phase 1** (`tools/tests/slice_test.gd`): one session, in the full district with traffic, residents, weather and police. Wake up,
job on the pier, load by hand, a friend joins meanwhile on a bad line, gets in, too fast past the State Patrol (docs/systems/police.md),
chase, delivery, corner store. Between the acts both worlds are compared: doors, cargo, registers, weather and clock, and every parked
car within 70 m. It plays the acts back to back, so it is over in a few minutes. Bandwidth is measured once a second: 64 kbit/s on average,
256 at most. It has no graphics card to judge frame rates with: that is `tools/perf/gate.tscn` on a real computer.

Tests: `home` (parts start, locker, bed, tow, post), `slice`.

What stands in the room is `safehouse` in data/interiors.json. `inner` lines its walls and floor (shine = a style of data/interiors/walls.json: 1 wallpaper, 0 plain; 10 boards on the floor), `glow` with
shine 0 is for small things nobody should bump into, `paint` stops people. Pictures: `home.tscn -- home_wake home_kitchen home_door`.
