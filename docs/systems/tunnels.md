# Tunnels between basements

Some shops share more than a wall: a way below the pavement leads from one basement into the one next door. In through the
bar, out through the coffee shop.

**Files**: `_tunnels` in `src/bake/buildings.gd` (which houses, and where), `_tunnel` in `src/interiors/plan.gd` (what it looks like),
`Room.mouth` in `src/crime/rooms.gd` (who stands in it), the door in `src/interiors/interiors.gd` (`_knob`, `_lock`).
**Test**: `python tools/run_tests.py tunnels` (parts: `-- only fit walk bolt alarm guest`). Pictures: `res://tools/shots/tunnels.tscn`.

## Which houses
- Neighbors on the same level that face the same street, up to 6 m apart, both wide and deep enough for a basement. Dice
  from both addresses decide. Where only one of them has a basement, the other may get one for it. About one pair in four is
  joined, so there are chains of three houses here and there. It follows from the map: nothing is placed by hand.
- The ground is lowered for it, the paving above stays (a third value in `src.holes`), and the side walls of both houses end
  higher there (`_mouths`). Where the pavement lies too low behind the street there is no tunnel.

## What it is
- Each house builds its half, up to the middle. `of.links` = `[{x: which side, z: how far back, to: the other house, half, door, knob}]`.
  It opens into the passage at the foot of the stairs, which runs from wall to wall in such a basement, so no furniture is in the way.
- One steel door, in the wall of one of the two. From one side it opens by hand, from the other it takes a pick or some
  kicks (`Doors.knobs`). It falls shut and locks again. Which side is which never changes: good to know before one needs it.
- Coming up through the basement counts as coming through the back: at night the alarm next door gives the longer time.
- Whoever has been in one finds it in the Jotter, under both shops.

Storm drains under the avenues: [sewers.md](sewers.md).

**Not yet**: tunnels across a street, a way from a basement into a drain.
