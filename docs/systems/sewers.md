# Storm drains

Under some of the long avenues runs a brick tunnel. Lift a manhole cover, climb down, and come up blocks away: no traffic, no
patrols, no cameras, nobody sees through a street. Officers only follow whoever they saw go down. Port Halloway has 10 of them with 83 manholes, the waterfront map one.

**Files**: `src/police/drains.gd` (officers down there), `src/bake/sewers.gd` (which avenues, where the manholes are), `src/world/sewers.gd` (walls, water, who is in one),
`src/view/sewer_view.gd` with `src/render/sewer.gdshader` and `sewer_water.gdshader` (looks). Loose bricks: `Stashes.below()`.
**Test**: `python tools/run_tests.py sewers` (parts: `-- only fit down walk out hide brick rain cops unseen guest`, or `-- only city` for every drain of the big map). Pictures: `res://tools/shots/sewers.tscn`.

## Where they are
- Worked out from the streets of a map, nothing is placed by hand: a street that runs north to south at one height for 240 m or more, at least 5.6 m
  over the sea (the tide stays out), paved wide enough to hide the pit. Dice from where it lies pick about half of those.
- places.json `sewers`: `{name, x, y (the walkways), street (its height), stops [[z, street that crosses], ...], lids [[z, side], ...]}`. The ground is
  lowered under them through `src.holes`; the third value there keeps the paving.
- One manhole in every block that is long enough, never within 24 m of a crossing. No drain ends under a corner: the pit would open the ground beside the bend. Each is a row in `ladders` with `lid`: USE beside it, or walk into the rungs below.
  Nobody climbs down one by accident. The body goes through the street on its ladder, there is no hole in the road's collider.

## What is down there
- A channel between two walkways. How high the water stands follows from the puddles in the streets: a trickle, or up to the walkways after hours of rain.
- Under every crossing a chamber with a lamp that always works, the names of both streets on its walls, barred arms, sometimes somebody's bed.
  Along the tunnel a lamp every 21 m, four in ten are dead. Yellow arrows beside the ladders.
- About every other block has a loose brick to hide things behind ([persist.md](persist.md)).
- Rats run from whoever comes close. Only looks: everybody has their own.
- The sky, the sun and the city's noise are off while the camera is down there (`sky.shut`). Nothing of it is drawn or built from the street except the covers.

## Officers
- Seen on the ladder of a manhole (from the street that is a cover beside its hole), the case knows which one: `Case.hole`. Nobody saw it, nobody goes down.
- The first officer climbs after us and looks along the tunnel, one way and then the other, as far as the search for that heat reaches. Their gun has a lamp under
  it, lit down there (`Drains.dark`): what it shines on is seen as in daylight, 24 m off.
- The second runs along the street to the next cover, the way we were running (`Drains.stays_up`, `search`), and moves on when we do.
- On their way back to the car they climb out by the ladder closest to it. `Drains.lead()` puts manholes into any way an officer takes.
- Dark is dark: `sewers.light(p)`, by the lamps that work. Between two dead ones, crouched, one is hard to see.

## Water that pushes
From 0.12 m of water on, `sewers.push(p)` takes along whoever stands or lies in the channel, up to 2.4 m/s, toward +z. With it one outruns anybody, against it nobody gets far.

Lights in the street don't shine through it: what is down there is on `Lamplight.DEEP`, which car lights, beacons and the helicopter's lamp leave out.

The walls are always there: a few hundred long boxes per map, no streaming.

**Not yet**: drains under sloping streets, ways from a basement into one, people who live there, an opening at the shore.
