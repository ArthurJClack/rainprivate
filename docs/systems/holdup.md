# The corner store, and robbing it (1.13)

CORNER STOP, 1st Avenue south of Cedar, is the first room one can walk into. Clerks and customers in it are residents on their day.

- `data/interiors.json`: a room is a row: its front (door, windows), what stands in it, where the clerk and the customers stand and how they
  walk there, register, safe, lamps, how much the till makes. A lot in `data/districts` gets one with `"inside": "<row>"`;
  `buildings.gd` builds it and writes `places.rooms`. The windows are ordinary panes from props.gd, so they break, and the doors ordinary doors.
- `src/crime/rooms.gd` reads those. `residents.gd` puts whoever works or shops there at a real place (`Life.nook`): one behind the counter, up to four at
  the shelves. The rest are "in the back" as behind every other door.
- `src/crime/holdup.gd`, host: aim at the clerk. `odds(traits)` says how likely they give in, freeze or resist; one roll decides.
  They fill the bag only while someone keeps a gun on them (`COVER` s of grace). A frozen one comes round by themselves, or sooner if shouted at
  or when a shot goes off. One who resists presses the silent button at once, and the brave ones reach under the counter. Look away
  for long and the others may press it too. The bag lands on the counter: whoever picks it up has the money. With nobody at the counter
  the register can be emptied by hand. The till fills up again by the game hour. The safe in the back is locked, for now for good.
- Who saw it, remembers it and calls is `minds.gd` like for anything else; the clerk always calls once the robber is gone. The button
  goes straight to `police.alarm`.

**Online**: the host decides everything. `store` (phase, how full the bag is) goes out when it changes, hands and bagging are ordinary gestures, the bag is a
prop like any other, so the first one to grab it has it.

**Test**: `python tools/run_tests.py holdup` (parts: `-- only room hundred gives freezes fights alone guest`). Pictures: `res://tools/shots/store.tscn`.

**Not yet**: buying things there, the safe (2.x), cameras and guards (2.19), other rooms are docs/systems/interiors.md.
