# Hits and blood

What a hit leaves behind, on things and on people. Looks only: every machine works its own out of what it sees happen, so two players
don't see the same drop in the same place, and nothing in the rules may ask about any of it. Health and slowing down is `src/combat/wounds.gd`.

- `src/view/impacts.gd`: what flies and lands. A child of `gun_view.gd`, which owns the bits in the air (`_bit`, now with a floor to come to rest on).
- `src/view/marks.gd`: what stays. One MultiMesh, four rings (holes, blood, prints, the rest); the newest takes the oldest one's place in its
  own ring, so a long fight wipes no footprints. `put(ring, cell, at, normal, size, up, color, shine, blood, open)`.
- `src/render/mark.gdshader`: how blood ages, from the moment it landed (`INSTANCE_CUSTOM`): shiny and red, then brown and dull, runs creep down
  a wall, pools spread. Under the open sky rain thins it and takes it away.
- `data/blood.json`: every number about blood. `data/materials.json`: `mark`, `wide`, `chips`, `hang` say what a hit on that stuff leaves.
- `tools/textures/marks.py` paints `assets/effects/marks.png` (8 x 4 pictures: light, thickness, cover). A new picture = a cell there and a name in `Marks.Cell`.

## For whoever wasn't there
`src/view/scars.gd`: when two players come within 60 m of each other for the first time, or again after having been 130 m apart, each gets the newest 400 marks within 90 m
from the other (40 bytes each, `Marks.pack` / `unpack`). So a friend who joins late finds the same holes and the same dried blood. The host arranges it and hands on what one client
has for another, which also works on the world server, where nobody looks. Marks both saw land are left out by place. Test: `impacts` part `given`, `guest` part `late`.

## On things
Concrete and brick spall, wood splits along the grain, metal is punched (and torn where the bullet comes out), glass cracks and drops splinters.
Chips fall and stay on the ground, dust hangs. An explosion (`liquids.boomed`) burns the ground and puts soot up the walls near it.
Only what stands still takes marks: on a car or a door they would stay in the air when it moves.

## On people
- A bullet throws drops that land where they fall, long ones when they come in flat, and sprays the wall or the ground behind. Walls run.
- `Person.wound(zone, by, high)`: blood on the body where it hit (person.gdshader, `wounds`). `impacts.hurt` remembers it by id, because bloody
  clothes get a person drawn anew (`crowd.redress`).
- A hit of `bleeds` health or more drips for `for` seconds: drops while standing, a trail while walking, a smear while crawling.
- Who goes down beside a wall slides along it, now and then with a hand print.
- Shoes that step into blood, oil or paint (`treads` in data/liquids.json) print it for `steps` steps.
- The city's dead bleed for real (liquids.md). Players only get a painted pool, because they get up again.
- Dummies lose straw.

The option BLOOD (`game/blood`) turns all blood off here, also what already lies there. The faces stay covered either way.

**Costs**: about 0.04 ms a frame and 0.1 ms for a hit on somebody, one draw call for all marks. Past 70 m nothing is worked out.

**Test**: `python tools/run_tests.py impacts` (parts: `-- only rows holes blood shoes ages given off cost`). Pictures: `res://tools/shots/blood.tscn` (`-- wall street holes boom`).

**Not yet**: holes that move with cars and doors, blood on whoever stands close, water washing off prints, cleaning up.
