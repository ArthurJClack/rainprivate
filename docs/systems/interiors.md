# Behind the front doors, and burglary (2.6)

Every front door in the city can be opened: about 2,200 rooms, each with its own address, and nearly none on disk. Homes in apartment buildings
that are wide and deep enough have the floor above too, and most shops and offices have a floor above, a basement or more rooms in the back (see below).

- `src/interiors/plan.gd` works a room out from its address (use, name, width, depth, height, seed): static, no nodes, no Game, the same on every
  machine, 8 to 60 ms, so always on a worker thread. `data/interiors/kits.json` has what belongs into a grocer, a bar, a home... and
  `pieces.json` every piece of furniture as boxes, with where one stands to use it and what there may be to take. A new kind of shop is a row there.
- `src/interiors/decor.gd` adds what hangs on walls and ceilings, lies in corners and stands on the counter, from `data/interiors/decor.json`: looks only, nobody
  bumps into it, with its own dice, so a new row never moves furniture. `tall` = it needs that
  much wall, `off` = how far from the wall it stands, `again` = so many of that row in one room (always other pictures, as long as there are any). Every kind of room at a glance: `res://tools/shots/rooms.tscn`.
- The bake (`buildings.gd`) cuts the front open: a real door, real panes, `places.rooms` with kind "plan", inner doors in `places.gates`, and a hole
  in the ground below (`map_source.gd` `holes`). Behind the panes a picture of that kind of room in its colors (`backdrop.gdshader`, windows.md) that disappears closer than 26 m.
- `interiors.gd` makes the rooms within 46 m of a player (host: of every player) and drops them at 54 m. It also has the keys: shops are open while
  somebody works there, homes are locked. `src/view/interior_view.gd` draws them and lights the nearest three.
- `src/doors/doors.gd` has all doors of the city, with bodies only near players. One can always leave through a front door from inside.
- `residents.gd` puts whoever is behind that door at a real place once the room is there (`Life.nook`): at work, on a chair in the evening, in bed at night.
- The corner store (1.13) stays the one made by hand, and every shop with a till can be held up like it.

**Burglary** (`burglary.gd`, all on the host):
- In: hold USE at a front door to pick it (4.5 s, no noise), tap to kick, or break a window.
- Alarms, more often where there is money: 24 s to get to the panel and switch it off (5 s), or the siren goes and the police get the address.
- Noise wakes people: steps, doors, glass, slow for heavy sleepers. Awake and seeing you, they shout and call, run, or shoot. Awake and not seeing you,
  they phone from the bedroom after a while. Neighbors may hear the loud things. Some homes have a dog.
- Whoever is awake for 4 seconds with a stranger about and has some nerve (`NERVE`) gets up and comes to the front door (`Residents.prowl`), opening doors on the way. Stay
  low and out of their way and they decide it was the wind. With the lock picked or broken they phone at once. The others stay in the bedroom and phone from there.
- What there is to take: `data/interiors/loot.json`, better in richer homes. Things go to a pawn shop during opening hours, for 45%. Eight fit in pockets, 24 with a
  bag. A place that was robbed stays so for three days of game time (`burgled` in the save).

**Online**: rooms aren't sent, everyone works out the same. The host sends what changes: doors, alarms, what is taken, dogs.

**Test**: `python tools/run_tests.py interiors` (parts: `-- only plans floors shop home pick alarm wakes looks upstairs over guest`). Pictures: `res://tools/shots/inside.tscn` (`over_...` = upstairs from a shop, `third_...` = the floor over that, `below_...` in a basement, `rear_...` behind the back room).

**Shops** have more to break into: docs/systems/store_security.md.

## Upstairs
- `Plan.climb(of)` says how many m up the second floor is, or 0: apartments with a floor above, room for the hall and the stairs. About three
  quarters of the homes have it. The baker puts `top` (the ceiling's height above the street floor) into `rooms`, and hangs the inner doors.
- Two flights with a landing sit beside the hall. The second floor is a second flat with the same walls (`_halls`), its own living room, kitchen, bath,
  beds and things to find. It is built at height 0 and lifted, and it is drawn as a mesh of its own (`row.more`).
- Very wide homes get one more bedroom past the stairs, so that no room is a hall of 12 m.
- `row.way` runs from the living room up the stairs; its points can carry a height as a third number. `beds` and `browse` upstairs have `floor: 1`.
- Things to find count from the floor one stands on: nothing is reached through a ceiling.
- Unit 1 lives upstairs, unit 0 below, and everybody looks for a bed on their own floor. Somebody upstairs who hears a burglar comes down the stairs.

## What else a shop has
- No two shops, bars, cafes or offices need to be alike past the counter. `Plan.extras` draws lots from what fits the building: a floor **upstairs**, a
  **basement**, **rooms behind the back room** (`rear`), upstairs and a basement, a basement and rooms in the back, or nothing. About a third each. Jail
  and hospital have none (`flat` in kits.json).
- The baker asks for it when it shapes the ground (`_more_of` in buildings.gd), since a basement needs a pit. The ground is a grid of 4 m, so the pit is
  wider than the basement: `_hidden` makes sure that there is paving over all of it, and else moves the basement 3 or 5 m away from the street
  (`below_from`). What came out is in the room's `of`: `top`, `below`, `below_from`, `rear`.
- `src/interiors/suite.gd` cuts each of those floors up, one of five ways (`cut`): side by side, the same behind a corridor of their own, one behind the
  other, off a corridor, or open with wide ways through. Then it gives every room a purpose (`over`, `below`, `rear` in kits.json, by the use of the lot, those
  that matter first), furnishes it from its row in `rooms`, and walks through it (`_open`). If one can't get across, everything is taken out and put back piece by
  piece (`_try`), without those that are in the way. Then `_more` fills walls that are still bare, wherever there is room to stand in front. A new kind of
  room is a row and needs no code; `area` says how big it wants to be, `rugs` what lies in the middle, `light` which lamps it has instead of those of the floor.
- What hangs and lies in each of those rooms is chosen for the room (`_zone` in decor.gd): rows of decor.json whose `kinds` name the room itself (`boiler`) or
  the kind of place it is `like` (`warehouse`). `till: true` keeps price lists and menus out of there. Pipes, conduits, paint shelves, ladders, radiators,
  stacks of old frames: tools/blender/models/backroom.py. What hospitals have where one waits: waiting.py and `lead` of `hospital`.
- Doctors, dentists, barbers, laundries and vacuum shops: tools/blender/models/practice.py. `between` in kits.json puts a screen between one patient and
  the next, `twice` in pieces.json makes one piece of two, back to back (`barber_pair`), `gate` stands what beeps (or the piece it names, like the `turnstile` of gyms) inside the door,
  `with` in pieces.json adds more models to a piece (`grill_line`: two griddles, and a hood that hangs from the ceiling with `up`), `one` keeps a piece from
  being repeated to fill a wall. A kind can go by exact signs (`names`: two clinics are dentists). One without pictures of its own for the windows says
  whose it shows (`seen`). `passage_low` and `spa` in `rooms`: what lines the passages of basements, and the hot tub under some hotels.
  Pictures: `rooms.tscn -- dentist passage_low@7`.
- Pictures of them: `rooms.tscn -- boiler attic@3` (the fourth attic of the city, seen from its door), a few seconds each.
- Each is made at height 0 and moved to where it belongs (`_close`): things to take, doors, desks and lamps go into the same lists as those of the shop,
  the boxes one sees into `row.more`, one mesh each with its own lamps (8 at most, that is what a mesh takes). They are drawn only for somebody inside the building.
- Stairs lie along the back wall of the back room (`_steps`). Those that go down have a hole in the floor half a meter longer than they are (`HEAD`), or one
  hits one's head. Where there are both, the way down lies under the way up.
- `row.ways` has the way in from the front door for each. `row.staff` are the desks in there, each with its way: whoever comes to work after the counter
  is taken sits at one (`Residents.DESKS`) and walks out again. They tell strangers that this is no place for customers (`Room.behind`).

- **A third floor**: where the building is tall enough (`Plan.floors(of)`, `THIRD` in plan.gd: two in three of those), a second flight of stairs starts
  over the first step of the first one, so one walks back along the passage to go on up. It is a part of its own in `row.more` (`up2`), its rooms
  come from `high` in kits.json: attics with old trunks, painters, flats, sewing rooms, grow rooms, and over a bar the room where the night's
  money is counted. The baker cuts `of.top` where there is only one floor. `row.more[].rooms` = what each room is and where.
  Both rows of windows over the shop show what is behind them (`row.over`, one list a floor).

## Attics and third floors of houses
`src/interiors/loft.gd`, test `loft` (`-- only all` = every one in the city, `foot` = walked), pictures `loft.tscn -- side@0 barn@0 full@0`
(add `halloway` for the city's).
- `room.of.loft` comes from the bake (`Homes.loft`): `form` front, side, hip or barn with `w` and `half` (m from the middle to the eaves),
  `pitch`, `base` (m the eaves are up) and `stack` (where the chimney comes through, its color); or `form` full, a third floor without slopes.
  It is left out where nobody could stand: `Loft.fits(w, deep, climb)`. About 450 of the city's 1,500 homes have one, houses with one floor too.
- `over(u, z)` = how high the ceiling is there. Anything put up there asks it (`_slant` in plan.gd): walls end under the slope, furniture and lamps
  stay where there is room, pictures hang where a wall is high enough (`out.faces`). Slopes are `sheet` boxes, four corners each, and steps of
  solids do for them what walls do.
- Raw ones (boards, rafters, bulbs) hold what nobody throws away, done ones are rooms: `loft` in kits.json. A loose board has something under it.
- It belongs to whoever lives below: nobody is at home up there, and there are no beds in `row.beds`.

Guest rooms in hotels, 201 and up, and 301 and up where there is a third floor: inn.md.

**Not yet**: more floors in warehouses and houses that aren't apartments. Basements that lead to the one next door: tunnels.md.

**Two things about walls**: a room is drawn 3 cm shorter at the front (`SHY` in interior_view.gd), or the ends of its walls flicker through the house front. A piece of a front wall goes
through `_trim(..., on)` with its place on the wall, so that planks, bricks and dirt go on from the piece beside it.

**Lamps**: `data/interiors/lights.json` says which fixtures a kind of room may have (`places`), how far apart they hang and how warm they are;
`src/interiors/lights.gd` lays them out in rows, `InteriorView.fixtures` draws them (model `room_light`, `tools/blender/models/roomlights.py`), four of them really shine. Wall lamps: `sconces`.
**Living rooms**: `_inner_wall` in plan.gd fills the wall towards the hall (fireplace with its chimney, aquarium, bookcase ...) and keeps the ways and the sofa free;
its dice are its own. Rugs are pieces (`rug_big`, `rug_hall`, `rug_bed`).

**Light and leaves**: in a `dim` room lamps hang over every piece with a `pendant` (pieces.json), and as many of them really shine as a mesh takes (8 with the ones at the ceiling). The three rooms
closest to the camera get real lights, measured from their walls. Boxes made of `leaves` or `flowers` become plants and bunches (`Garden.potted`, `bunch`).

Walls and ceilings: `data/interiors/walls.json` has the styles (paint, plaster, five papers, paneling, wainscot, beadboard, tiles, brick, block,
concrete; dropped and pressed tin ceilings), each with its skirting, rail and molding, and which of them a kind of place may have, also upstairs
(`over`), in basements (`below`), behind the shop (`rear`) and in the hall to the back door (`passage`). `src/interiors/walls.gd` picks one by the
seed of the place, without the plan's own dice, so nothing moves when a style is added. `inner.gdshader` draws them all from one texture set
(`inside`, docs/systems/textures.md): one picture a pixel, its bumps only within 8 m. `Walls.info` tells the shader where on the wall it is; a
new place that makes boxes of `inner` has to use it. Pictures: `rooms.tscn -- home bar@3` (@ = other dice), `inside.tscn`.

Bathrooms (`_bath` in plan.gd, homes and hotels): tiles 1.35 m up all the way round in one of the styles under `bath` in walls.json, a tiled floor
of their own (`BATH_FLOORS`), a lamp, a shower over the tub with a curtain. Decor hangs nothing else in there: `_out.wet` says where a bathroom is and which walls
are free, the groups `wet` and `wet_floor` in decor.json what may go up (towels, robes, shelves, cabinets, a scale, a plunger).
Chrome and mirrors indoors look into a made-up room (`kit.gdshaderinc`): there is nothing real for them to mirror.

A shop whose counter reaches nearly to the back wall still gets things along that wall, beside the counter. Hotel halls and rooms of one house share a
carpet (`Inn.carpet`). Which picture a row of decor.json shows hangs on the seed of the place too, so neighbors have different ones.

Floors: `floor` in `data/interiors/kits.json` is `["planks", color]` (boards, or `"parquet"` as a third), or `["concrete", color, what lies on it]` with vinyl, checks, tiles, screed, rubber,
carpet, neon (arcades) or woven (cardrooms, hotel rooms), drawn by `src/render/inner.gdshader` (`FLOORS` in plan.gd has the order). What is made for a room says so with UV2.y = -1, and
`plain.gdshader` lets neither rain nor snow in. Planks: `Merge.box` runs the grain along anything long.

**A way to everything.** `suite.gd` walks through each room it furnishes (`_open`), then through the whole floor (`ways`). The squares of the two lie differently, so a gap one barely
fits through can be open in one and shut in the other; then `refurnish` does that floor again with 0.1 m more in every gap. `tools/walk_rooms.tscn` walks through every room of a map
with the net officers use (footing.gd) and lists what is out of reach. Run it after changing where furniture goes.

## Out onto the roof
`src/crime/skylights.gd`, drawn by src/view/skylight_view.gd, test `roof` (`-- only all out smash looks chase neighbors guest`), pictures `skylight.tscn -- side barn`.
- Nearly every attic under a slope has a roof window, on the side away from the street where the roof runs that way. USE under it climbs out,
  USE beside it climbs back in. In a crouch one shuts it on the way.
- Where it is follows from the shape of the roof, the rafters, and the furniture (`of_room`): nothing is baked, sent or saved but `open`,
  until nobody is near any more.
- From outside a shut one has to be smashed: as loud as a pane, and a break-in where somebody sees it.
- `Room.holds()` knows the slope: whoever stands on the roof is outside, for officers, people and the camera.
- Officers upstairs look out of one that stands open, and now and then of one that is shut. Where they know that somebody is on that roof, the
  first of two goes up through the house and climbs out after them (`Skylights.lead`), keeps `EDGE` m from the edge, and takes the same way back.
  The other one stays in the street.
- At night, or with a gun in one's hands, neighbors who see somebody up there call it in (deed `on_roof`). By day one could be the roofer.
