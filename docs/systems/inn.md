# Hotels

Every hotel tall enough has a second floor one can walk to: past the desk, through the arch, up the stairs, along a corridor.
Two to five rooms lie on it (and as many again on the third floor, where there is one: 301 and up), each with a number, a bath, a bed or two, and a door that locks by itself.

**Files**: `src/interiors/inn.gd` (cuts the floor up), `src/economy/inn.gd` (whose room is whose, the host decides),
`src/economy/maids.gd` (who cleans, and where the cart stands),
`src/economy/breakfast.gd` (who comes down to eat),
`src/economy/supper.gd` (who gets dinner brought up),
`src/view/inn_view.gd` (numbers, suitcases, do not disturb cards), numbers in `data/economy/inn.json`.
**Test**: `python tools/run_tests.py inn` (parts: `-- only where rent morning thief card asleep maid seen breakfast supper guest`).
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

## Housekeeping
- From half past nine (`maids.from`) somebody cleans, one room after the other, `each` hours for each. It is a resident without a
  job, in uniform (kit `maid`). Nothing is saved: which room they are at when somebody comes near follows from the clock.
- A knock and a word, then the door stays open behind them while they do the bath and the bed. Then it falls shut and locks. They
  pass a room by while whoever rented it is in there, or somebody lies in bed.
- Their cart stands beside the door (`Inn.full[door][3]` = at which room), one can bump into it, and it rolls along to the next.
- **The card**: `leaf_of(l)` is every room for them, so their keys, lifted out of a pocket, open the whole house. They notice at
  the next door, and go home. With a gun in their face they give the card away (`maids.asked`).
- Somebody among a guest's things while they are in the room is a burglar to them. In the corridor they notice only what goes on
  behind a door that stands open, so shut it. In a room nobody has they just say it isn't ready.
- `Residents.MAID` is the place they are booked for, `residents.clean_on(l, way)` sends them on, `maids.place(l)` is where to.

## Breakfast
- From half past six to ten (`breakfast.from`, `to`) there is a buffet in the lobby, with small tables for two before the desk. The buffet, the laid tables (`breakfast_table`) and the maids' cart are models from `tools/blender/models/hotel.py`.
- Whoever is upstairs and doesn't have to be at work comes down once a day, `every` so many seconds the next: out of their door, down the
  stairs, to the buffet, to a free chair, and back up. One or two already sit there when somebody walks in.
- Their own key is in their pocket, so at the table it can be lifted while the room is empty. Nobody in the lobby hears what goes on upstairs.
- E at the buffet: a plate and a coffee, for nothing with a room, else for `price`. The coffee keeps one awake (`Body.awake`).
- `row.buffet` = `{at, face, way, top}`, `row.meals` = the chairs, both from `Plan`. `Residents.GUEST` is the place they are booked
  for, `residents.come_down`, `gone_up`.

## Room service
- From half past five to ten (`supper.from`, `to`) somebody waits by the buffet. An order comes `every` so often from a guest who is in and
  hasn't eaten. The tray stands on the buffet for `waits` seconds, then they carry it up, knock, and whoever has the room opens.
- Dinner is put on the bed. The guest eats, and `eats` seconds later, once nobody looks, what is left stands outside the door.
- **A way in**: whoever takes the tray off the buffet before it goes up can knock with it (`KNOCK`, hands full) at any guest's door. They
  open, and nobody minds one in there for `lets` seconds (`supper.lets`, asked by `inn.intrudes`). Put it down and there is a tip, once
  a day from each. After that one is a stranger in their room again. They don't open for a mask, nor for a second dinner.
- **One's own**: E at the desk with a key in one's pocket (`price`). They knock and wait `opens` seconds, and leave it outside if
  nobody opens. E at the tray in one's own room eats it.
- Trays are props (`dinner_tray`, `dinner_tray__used`), the last of the spares of props.gd: `Supper.spares()`. Models in `hotel.py`.
- `Residents.PORTER` is the place whoever carries is booked for, `residents.wait_on`; the guest at the door is a `GUEST` like at breakfast.

## The plan
`row.inn` = `[{no, at: [x0, x1, z0, z1], door: number in row.doors, bed: number in row.beds, bath: [x, z], y: m up}]`. It comes from
`Plan`, so any map with a hotel in it has all this. A hotel may have a basement besides. The painted windows above show the
rooms that are there (`hotel_room`, `hotel_twin`, `hotel_suite`).

