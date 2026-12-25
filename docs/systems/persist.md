# What was left behind (2.10)

Things stay where they are left: in the save, and for whoever comes by later. The city clears them away in time, never while somebody looks.

- `src/core/persist.gd`: the list. A thing is `{k: kind, at, yaw, till, ...}` in its 128 m cell (`Game.state.left`). `put`, `drop`, `move`, `change`, `near`;
  `came` and `went` on every machine. Keys that begin with `_` never leave the host.
- `data/persist.json`: a row per kind. How long it stays where people walk (`street`) and out of their way (`hidden`), how many fit into a cell, how far off
  a player must be before it goes. A full cell lets go of its oldest one, except of hiding places: then there is no room for another.

| what | who puts it there | where it goes |
|---|---|---|
| guns | `src/combat/combat.gd` | 20 minutes on a sidewalk, 8 hours elsewhere |
| the dead | `src/pop/strays.gd` | found within a minute by whoever walks there, and the police come (`come_across`); in an alley or the woods nobody finds them for two hours |
| car parts | `src/vehicles/scrap.gd` | swept up |
| holes, loose bricks | `src/items/stashes.gd` | a hole by the sidewalk is found some day, all others stay |
| bags and cases | `src/smuggling/loads.gd` | once somebody has carried and dropped them; never a job's. All of a kind in use: the oldest left one makes room |
| wrecks | `src/vehicles/tow.gd` | towed after 4 minutes instead of a day: on the roof, a wheel gone, or a dead engine |

What was moved or broken in the street is still `src/props/props.gd`. The dead and the car parts are only rows while nobody is near, and get their bodies
back when somebody comes.

**Hiding places** (`data/items/stashes.json`): crouch and press USE. On soft ground what is in the hands is buried: a gun, a bag, a case. One building in
five has a loose brick, a board or a vent in a side wall, and one home in three a floorboard in front of a bed; the safehouse has one, too. Down there a
few guns, all your cash and, depending on the size, a bag. The last thing in comes out first. Nobody owns a spot: another player who sees the fresh
earth can dig it up.

**Online**: the host tells everybody the cells within 170 m when they get there, and changes at once. Others see that there is a hole, never what is in it.

**Cost**: 0.01 ms a tick, 0.08 at most.

Test: `persist` (parts list gun dead trunk grave parts dig wall floor bags tow again guest). Pictures: `res://tools/shots/left.tscn` (`-- street hole wall floor`).

Dragging the dead, trunks and graves: docs/systems/tumble.md. Not here yet: police dogs at a hole.
