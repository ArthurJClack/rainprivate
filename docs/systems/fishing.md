# Fishing

`src/world/fishing.gd` (the host decides), `src/view/fishing_view.gd`, `src/ui/rod_hud.gd`, numbers in `data/water/fishing.json`.

- **Where**: any boat one sits in that lies still has rods in it. On foot one needs a rod: $35 at the stand on every dock
  (`Fishing.stands(docks)`), which buys fish by the pound too. Then from any edge with 1.2 m of water within 13 m, empty hands,
  standing still. More than 1.4 m to the side, a gun, a hit or a boat that drives off, and the line is in.
- **WAIT**: 7 to 24 s, less at dawn and dusk and while the tide runs. The float dips now and then before it is serious. Pressing
  too early only brings in an empty hook.
- **BITE**: 1.15 s to strike (and a quarter more for the way through the network).
- **FIGHT**: hold to reel, let go when it runs. The ring by the crosshair is the pull on the line: full = it breaks. No pull for
  3.2 s and it is off the hook; 34 m of line is all there is. It tires. Test part `odds` plays 30 of each kind with a quarter
  of a second to think: everything small comes in, a chinook two times in three.
- **UP**: everybody sees it hang there for 2.6 s. In the cooler: 14 at most, kept in `Game.state.people.fishing` with the best of each kind.
- **What bites** goes by depth, hour and whether one is out in a boat. A new fish = a row, and a model of that name in
  `tools/blender/models/angling.py` (as long as `long`, its skin from `tools/textures/skins.py`).
- **The law**: six a game day. Beyond that the Coastal Patrol (`fishing.over(peer)`) stops the boat, see [afloat.md](afloat.md).

Everybody gets `fish_lines` ten times a second while any line is out: where the float is, the state, the pull, what is on it.

**Test**: `python tools/run_tests.py fishing` (parts: `-- only stand cast early miss fight snap slack walk odds boat bag full limit guest`).
**Pictures**: `res://tools/shots/fishing.tscn`, the gas pump and floating cases too.
