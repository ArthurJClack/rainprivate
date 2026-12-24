# Cameras and plate readers (2.4)

Three kinds of eyes, `data/police/cameras.json`. Where they are follows from the baked map, so every machine has the same list and nothing
is baked for them.

- **Shop** (orange): over the doors of some shops, bars, hotels and warehouses, 21 m, looking down the sidewalk. It tells nobody. It keeps
  what somebody did in front of it and who came by in the 50 s after. An officer who has been on the scene for 40 s asks the shops within 65 m
  and gets it. A bullet breaks it for 20 game hours. The gray box by the door (hold still for 2.5 s, twice that if it has something) loops it for
  two game hours and clears the recording; people who see that call it in (`tampering`). The corner store has a second one inside, both on
  one recorder in the back room.
- **City** (blue): a dome on its own post at every third crossing with lights, 46 m all round. Can't be broken. What it sees gets to the police 8 to 18 s later.
- **Reader** (purple): over freeways and main streets, only plates, 2 to 4 s.

`src/police/cameras.gd`, host: every 6 ticks per player, the cameras of that 48 m square. What one makes out is `Senses.made_out(Minds.worn(id))`, less
with distance and through a car window, at night never less than about half. It never knows which player it was:

- A deed in its view, or whoever did it coming by soon after, is a report to the agency whose ground it is (`Book.report`, same case number as the witnesses').
- Somebody who fits an open case moves the search there and gives it half its time back. Nobody has eyes on them because of it: no chase, no cuffs.
- Somebody who fits a file, days later, with a warrant of 2 or more: the case is open again. New clothes and cars go into the file.

**A covered face** is `src/clothing/masks.gd`: K pulls a mask up (identity.md). `Minds.worn` leaves out the face and the beard, for witnesses, officers and cameras alike;
the jacket, the build and the car stay. Kinds of masks, helmets and what people think of them are 2.12.

**On screen**: the HUD says which kind has us. Holding N draws the ground every camera within 75 m looks at, up to the first wall
(`src/view/cameras_view.gd`; the rays are cast once per camera, 90 a frame).

**Online**: the host looks and decides. `watched` tells each player only about themselves, `camera` tells everyone which ones are looped or broken, `masked` who
has a bandana up. Broken and looped ones are saved in the police section.

**Test**: `python tools/run_tests.py cameras` (parts: `-- only places cloud file shop loop reader inside`). Pictures: `res://tools/shots/cameras.tscn`.

**Not yet**: no pad button for the two keys; cars don't hide the cameras' view; recordings aren't saved; drones and body cameras (4.14).
