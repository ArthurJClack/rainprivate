# Cameras, plate readers and what they see (2.4, 2.22)

Three kinds of eyes, `data/police/cameras.json`. Where they are follows from the baked map, so every machine has the same list and nothing
is baked for them.

- **Shop** (orange): over the doors of some shops, bars, hotels and warehouses, 21 m, looking down the sidewalk. It tells nobody. It keeps
  what somebody did in front of it and who came by in the 50 s after. An officer who has been on the scene for 40 s asks the shops within 65 m
  and gets it. A bullet breaks it for 20 game hours. The gray box by the door (hold still for 2.5 s, twice that if it has something) loops it for
  two game hours and clears the recording; people who see that call it in (`tampering`). The corner store has a second one inside, both on
  one recorder in the back room.
- **City** (blue): a dome on its own post at every third crossing with lights, 46 m all round, and small ones on walls (`wall`, 24 m, three in ten of what would be
  a shop's camera). What it sees gets to the police 8 to 18 s later. A bullet breaks it for 14 h; whoever fired is in its last picture (`tampering`).
- **Reader** (purple): over freeways and main streets, and thin posts with a solar panel at the curb of small ones (`solar`). Only plates, 2 to 4 s. A bullet breaks it, a
  car at 4 m/s or more takes a thin post down (`St.DOWN`, 10 h). The post gives way, so the car goes on (`_physics_process`).

**What a reader makes of a car** (`reads(c, r)`): `YES` the plate, `FAST` a smear, `BLANK` a car without a plate. Its limit is `quick` m/s by the road's class (freeway 42,
main 27, thin post 20), less in rain (`rain`). A smear tells nobody anything. A blank one flags the car for 90 s (`stops.flag`: patrols stop it four times out of five) and
counts as seen for an open case with the same model and color. One clear look is enough: slowing down later doesn't help, speeding up later doesn't either.

**Plates** (carlife.md): on, off, dirty, somebody else's, or turned away: the flipper from Birdie (`Gear.FLIPPER`, J at the wheel, `life.ask("flip")`, saved as `h` in
`Row.life`). An officer within 38 m who sees it turn has the car flagged for two minutes.

`src/police/cameras.gd`, host: every 6 ticks per player, the cameras of that 48 m square. What one makes out is `Senses.made_out(Minds.worn(id))`, less
with distance and through a car window, at night never less than about half. It never knows which player it was:

- A deed in its view, or whoever did it coming by soon after, is a report to the agency whose ground it is (`Book.report`, same case number as the witnesses').
- Somebody who fits an open case moves the search there and gives it half its time back. Nobody has eyes on them because of it: no chase, no cuffs.
- Somebody who fits a file, days later, with a warrant of 2 or more: the case is open again. New clothes and cars go into the file.

**A covered face** is `src/clothing/masks.gd`: K pulls a mask up (identity.md). `Minds.worn` leaves out the face and the beard, for witnesses, officers and cameras alike;
the jacket, the build and the car stay. Kinds of masks, helmets and what people think of them are 2.12.

**The small pictures** (`src/view/feeds.gd`, drawn by `src/ui/cam_hud.gd`): real cameras in the same world, 176 x 132, 12 pictures a second, at most one in a frame. Two
slots for whatever sees us (domes, walls, shops, the helicopter, somebody filming, and a held still from a reader), one for a body cam. The host sends the numbers of the
three with the clearest view (`watched`: [kinds, numbers, Read, reader]); the pictures are made on our own machine. The look (`feed.gdshader`, auto exposure in
`feed_adapt.gdshader`) and the way a body cam shakes are from FOR/AGAINST's helmet cams. A camera that is broken while it has us ends in snow. In first person our body has
no head, so the cameras get a double of it on a visual layer of their own (bit 18; bit 17 is the headless one). Faces are a mosaic in here as everywhere. Off with
`hud/cams`. Signs: the kind top right, waves = it goes to the police, a head = they have the face, crossed out = they don't.

**Body cams** (`src/phone/apps/ridealong/app.gd`): nobody sees anybody's until that player says so on the phone, to all (`cams/share`) or to one, and it ends the moment they take
it back. The host decides and passes pictures on. Whoever is within 90 m is drawn by the machine that watches; from further off the watched one sends webp stills of about
1.2 kB, 2.5 a second, only while somebody looks. An eye on their screen says so. Period goes through the crew, comma makes it big.

**On screen**: over the dash our plate when there is something about it: a reader ahead with the mph that beats it, what it got, no plate, mud. Holding N draws the ground every camera within 75 m looks at, up to the first wall
(`src/view/cameras_view.gd`; the rays are cast once per camera, 90 a frame).

**Online**: the host looks and decides. `watched` tells each player only about themselves, `camera` tells everyone which ones are looped or broken, `masked` who
has a bandana up. Broken and looped ones are saved in the police section.

**Test**: `python tools/run_tests.py cameras` (parts: `-- only places cloud file shop loop reader fast blank post inside`; the body cams are in `phone`, parts `ride` and `guest`). Pictures: `res://tools/shots/cameras.tscn`.

**Not yet**: no pad button for the two keys; cars don't hide the cameras' view; recordings aren't saved; drones (4.14).
