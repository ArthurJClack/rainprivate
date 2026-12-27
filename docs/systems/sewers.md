# Storm drains

Under some of the long avenues runs a brick tunnel. Lift a manhole cover, climb down, and come up blocks away: no traffic, no
patrols, no cameras, nobody sees through a street. Officers only follow whoever they saw go down, or through the steel door of a basement (police.md, inside buildings). Port Halloway has 10 of them with 83 manholes, the waterfront map one.

**Files**: `src/police/drains.gd` (officers down there), `src/bake/sewers.gd` (which avenues, where the manholes are), `src/world/sewers.gd` (walls, water, who is in one),
`src/view/sewer_view.gd` with `src/render/sewer.gdshader` and `sewer_water.gdshader` (looks). Loose bricks: `Stashes.below()`.
**Test**: `python tools/run_tests.py sewers` (parts: `-- only fit down walk out hide brick rain cops unseen bed lies guest`, or `-- only city` for every drain of the big map). Pictures: `res://tools/shots/sewers.tscn`.

## Where they are
- Worked out from the streets of a map, nothing is placed by hand: a street that runs north to south at one height for 240 m or more, at least 5.6 m
  over the sea (the tide stays out), paved wide enough to hide the pit. Dice from where it lies pick about half of those.
- places.json `sewers`: `{name, x, y (the walkways), street (its height), stops [[z, street that crosses], ...], lids [[z, side], ...]}`. The ground is
  lowered under them through `src.holes`; the third value there keeps the paving.
- One manhole in every block that is long enough, never within 24 m of a crossing. No drain ends under a corner: the pit would open the ground beside the bend. Each is a row in `ladders` with `lid`: USE beside it, or walk into the rungs below.
  Nobody climbs down one by accident. The body goes through the street on its ladder, there is no hole in the road's collider.

## What is down there
- A channel between two walkways. How high the water stands follows from the puddles in the streets: a trickle, or up to the walkways after hours of rain.
- Under every crossing a chamber with a lamp that always works, the names of both streets on its walls, barred arms, in some of them somebody's bed (`Sewers.camp(r, k)`).
  Along the tunnel a lamp every 21 m, four in ten are dead. Yellow arrows beside the ladders.
- About every other block has a loose brick to hide things behind ([persist.md](persist.md)).
- Rats run from whoever comes close. Only looks: everybody has their own.
- The sky, the sun and the city's noise are off while the camera is down there (`sky.shut`). Nothing of it is drawn or built from the street except the covers.

## Whose bed that is
Kind `camp` in `data/world/stands.json`, rules in `src/world/stands.gd` (`_look_below`): somebody without a job sits by their stove from the evening on.
- They come and go only while nobody is close enough to see it (no walk leads down there), and stay as long as somebody is.
- E buys soup. With it comes a word about the closest loose brick: how far and under which street (`_brick`, places from `Stashes.below()`).
- They say hello to whoever comes by, and warn when the water is up.
- Scared, they cower where they are: `Residents.below(l)` keeps them from running through a wall, and they go back to their bucket.
- An officer who is down there after a case asks them, once per case (`Drains.asks`). Whoever bought something in the last ten minutes (`loyal`) is
  covered for: the officer is sent the wrong way, to a manhole far off. For a stranger they just don't know.

## Doors into basements
Some shops along such an avenue have a passage from their basement under the sidewalk to a steel door in the wall of the drain. Rob the
place, go downstairs, come up blocks away. 30 in Port Halloway.
- **Which**: `drains` in `src/bake/buildings.gd`, once the drains and the basements are known: `DRAINS` of 100 that lie beside one. It writes `of.drain` = `{far,
  low, free, knob, row}`: how far it is to the drain, how far down, and where along the front the wall of the drain has nothing else on it.
- **Where in the basement**: `_to_drain` in `src/interiors/plan.gd` picks the room with the most space along the front, `_culvert` builds the passage. The bake
  tells the drain (`doors` of its row in places.json), which leaves a gap in its wall (`Sewers.solids`) and a niche in its vault (`_niche` in the view).
- Like in the tunnels between basements the door opens by hand from one side only (`knob`), mostly from the basement. From the other it takes a pick or kicks.
- `Room.culvert(p)`: who stands in the passage is in that shop, for the alarm too. `sewers.beside(p)`: the drain is drawn from in there.
- Test `hatches` (parts `fit walk bolt alarm guest`, `-- only city` = every one of the big map). Pictures `sewers.tscn -- sewer_hatch`.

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

## Where one comes out over the water
A drain whose last crossing lies close to the sea goes on to it: in Port Halloway the one under Bleacher Street, into the ship canal below
Spokes Bridge. Its row has `mouth` = `{z: the face of the wall, top: m, the ground behind it}`, and `Sewers.z1` reaches that far.
- **Which**: `find` in `src/bake/outfall_bake.gd`. The street points at the water (+z, where the drain runs to) at most 120 m off, the walkways lie 2.3 to
  4.6 m over the sea, nothing is built in between, no pier stands before it. Any map: a street that fits gets one, whatever `SHARE` says.
- **What is there**: `build` in the same file, all boxes: a wall around the opening, green up to where the tide goes, a ledge with the channel through it,
  stairs up to the street on one side, a lid over the pit the tunnel lies in. A pillar of a bridge that stood before the opening
  makes room for two thin ones in the wall.
- **The float** on the other side: `src/world/outfall.gd`, a gangway and 10 m of deck that go with the tide. Boats are boarded from it like from any dock
  (`Outfall.docks(rows)`). Cases and bags can be carried all the way, there is no ladder.
- **Looks** in `sewer_view.gd`: the tunnel is drawn from out there too (`_before`), daylight fades in over the last 26 m, what runs in the channel falls into the
  sea in a bow that reaches further the more it rains, a lamp over the opening after dark.
- After hours of rain the water carries one out over the edge.
- Officers know it: `Drains._by_mouth` takes the stairs where that is shorter than a manhole, both ways, and the second one waits on top of them.
- `sewers.outside(p)`: who stands on the stairs, the ledge or the float. Test `outfall` (parts `stairs tides boat flood light in_after out_after`), pictures `outfall.tscn`.

**Not yet**: drains under sloping streets.
