# Hotels

Every hotel tall enough has a second floor one can walk to: past the desk, through the arch, up the stairs, along a corridor.
Two to five rooms lie on it (and as many again on the third floor, where there is one: 301 and up), each with a number, a bath, a bed or two, and a door that locks by itself.

**Files**: `src/interiors/inn.gd` (cuts the floor up), `src/economy/inn.gd` (whose room is whose, the host decides),
`src/view/inn_view.gd` (numbers, suitcases, do not disturb cards), numbers in `data/economy/inn.json`.
**Test**: `python tools/run_tests.py inn` (parts: `-- only where rent morning thief card asleep guest`).
Pictures: `res://tools/shots/inn.tscn`.

## A room for the night
- E at the desk while a clerk is there: the best free room one can pay for. What it costs follows from how good the house is
  (`night`), and big rooms cost `suite` times that. Nobody gets one while the police look for them.
- The key opens the front door and the room until eleven the next morning (`out`). Whoever comes in
  the small hours, before `late`, has it until eleven the same day. It works by way of `latch`, like keys out of a pocket (pockets.md).
- **The bed** makes one well and saves. **The bath** takes off blood, dirt and dye. What is torn stays torn.
- A friend may come along: only rooms where somebody of the town stays are forbidden ground.

## Doors
Guest rooms are doors with a knob on the inside (`Doors.knobs`): out goes always, in needs the key. A door that fell shut
locks `shut` seconds later, whoever opened it. From the hall its lock can be picked or kicked in like that of a house.

## Whoever stays there
- People who live in a hotel, and visitors from out of town, have the first rooms in the order of their slots (`room_of`). At
  night they lie in their own bed. Those for whom there is no room are not seen.
- There is a suitcase on the rack while they stay (`taken`), and once somebody has been through it, it lies open. Empty rooms
  have nothing in them to take.
- Doors are thick: noise wakes only whoever is in the same room (`hears`).
- Ways in: pick the lock, kick it in, their own key out of their pocket (`leaf_of`), or **the card behind the desk** when
  nobody is there. It opens every room for `card` hours.
- The hotel's own safe and desk are behind a wall of their own (`row.staffed`), so the way to the stairs is open to anybody.

## The plan
`row.inn` = `[{no, at: [x0, x1, z0, z1], door: number in row.doors, bed: number in row.beds, bath: [x, z], y: m up}]`. It comes from
`Plan`, so any map with a hotel in it has all this. A hotel may have a basement besides. The painted windows above show the
rooms that are there (`hotel_room`, `hotel_twin`, `hotel_suite`).

**Not yet**: a third floor, breakfast, room service, maids.
