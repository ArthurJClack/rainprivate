# Behind the front doors, and burglary (2.6)

Every front door in the city can be opened: about 2,200 rooms, each with its own address, and nearly none on disk. Homes in apartment buildings
that are wide and deep enough have the floor above too, and so do most shops and offices (see below); every other room is a ground floor.

- `src/interiors/plan.gd` works a room out from its address (use, name, width, depth, height, seed): static, no nodes, no Game, the same on every
  machine, about 8 ms, so always on a worker thread. `data/interiors/kits.json` has what belongs into a grocer, a bar, a home... and
  `pieces.json` every piece of furniture as boxes, with where one stands to use it and what there may be to take. A new kind of shop is a row there.
- `src/interiors/decor.gd` adds what hangs on walls and ceilings, lies in corners and stands on the counter, from `data/interiors/decor.json`: looks only, nobody
  bumps into it, with its own dice, so a new row never moves furniture. Every kind of room at a glance: `res://tools/shots/rooms.tscn`.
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

**Test**: `python tools/run_tests.py interiors` (parts: `-- only plans floors shop home pick alarm wakes looks upstairs over guest`). Pictures: `res://tools/shots/inside.tscn` (`over_...` = upstairs from a shop).

**Shops** have more to break into: docs/systems/store_security.md.

## Upstairs
- `Plan.climb(of)` says how many m up the second floor is, or 0: apartments with a floor above, room for the hall and the stairs. About three
  quarters of the homes have it. The baker puts `top` (the ceiling's height above the street floor) into `rooms`, and hangs the inner doors.
- Two flights with a landing sit beside the hall. The second floor is a second flat with the same walls (`_halls`), its own living room, kitchen, bath,
  beds and things to find. It is built at height 0 and lifted, and it is drawn as a mesh of its own (`row.upper`).
- Very wide homes get one more bedroom past the stairs, so that no room is a hall of 12 m.
- `row.way` runs from the living room up the stairs; its points can carry a height as a third number. `beds` and `browse` upstairs have `floor: 1`.
- Things to find count from the floor one stands on: nothing is reached through a ceiling.
- Unit 1 lives upstairs, unit 0 below, and everybody looks for a bed on their own floor. Somebody upstairs who hears a burglar comes down the stairs.

### Over a shop
- 500 of the 603 shops, bars, cafes and offices of the city have a floor upstairs: straight stairs along the back wall of the back room (`_steps`), a
  passage over that room (`_over`), and off it two to four rooms along the front (`_room_over`). Jail and hospital don't (`flat` in kits.json).
- Which rooms: `over` in data/interiors/kits.json by the use of the lot, what stands in them: `rooms`. A new kind of room needs no code.
- `row.rise` is the way up from the front door. `row.staff` are the desks up there: whoever comes to work after the counter is taken sits at
  one (`Residents.DESKS`), and leaves by the stairs. They tell strangers that this is no place for customers (`Room.behind`).
- Rooms upstairs are drawn only for somebody inside the building, their lamps shine only for somebody on the stairs or past them.

**Not yet**: upper floors in hotels, warehouses and houses that aren't apartments; a third floor.

**Two things about walls**: a room is drawn 3 cm shorter at the front (`SHY` in interior_view.gd), or the ends of its walls flicker through the house front. A piece of a front wall goes
through `_trim(..., on)` with its place on the wall, so that planks, bricks and dirt go on from the piece beside it.

**Light and leaves**: in a `dim` room lamps hang over every piece with a `pendant` (pieces.json), and as many of them really shine as a mesh takes (8 with the ones at the ceiling). The three rooms
closest to the camera get real lights, measured from their walls. Boxes made of `leaves` or `flowers` become plants and bunches (`Garden.potted`, `bunch`).

Floors: `floor` in `data/interiors/kits.json` is `["planks", color]`, or `["concrete", color, what lies on it]` with vinyl, checks, tiles, screed, rubber or
carpet, drawn by `src/render/inner.gdshader` (`FLOORS` in plan.gd has the order). What is made for a room says so with UV2.y = -1, and
`plain.gdshader` lets neither rain nor snow in. Planks: `Merge.box` runs the grain along anything long.
