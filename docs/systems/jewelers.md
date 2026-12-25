# Glass cases and dye packs

`src/crime/cases.gd` (part `cases`) with `src/view/cases_view.gd` and `data/crime/cases.json`; `src/economy/dye.gd` (part
`dye`) with `src/view/dye_view.gd` and `data/economy/dye.json`. Test: `jeweler` (parts: `-- only room glass night raid pull
hands pocket car bag red guest`). Pictures: `tools/shots/jeweler.tscn`.

## Cases
- **Where**: every piece of furniture with `smash` in `data/interiors/pieces.json` becomes a row of `cases` in the plan of a
  room: `[x, y, z, turn, wide, tall, deep]`, the glass, in the room's own meters. Jewelers, pawn shops, photo, electronics and
  gun stores have some. A jeweler (`kind` in `data/interiors/kits.json`) is always of the high tier: guard, time lock, cameras.
- **What is in one**: five trays out of `goods` for that kind of shop, always the same for a case until it is filled again.
- **Breaking one**: two blows with bare hands, which get cut, one with anything in them, or a bullet. E does it too. The button
  isn't offered to empty hands while the shop is open and nobody has started anything.
- **Emptying it**: a tray every 0.75 s while one stands there. They go to the same place as loot from homes
  (`burglary._swag`), so pockets and bags decide how much, and hot goods want a fence.
- **By day** the first glass is a robbery (`holdup.raid`): the clerk does what clerks do, the guard draws, and a wire in the
  glass tells the police seven seconds later (`sensor`), pressed button or not. `store_security` cutting the line stops that.
- **At night** what is worth $260 and more lies in the safe and comes out of there, the best first. The rest stays under the
  glass, and breaking it skips whatever the alarm still had to count (`burglary.jolt`).
- New glass and other trays after two days. Saved in `Game.state.stores.cases`, sent as `cases` per shop.

## Dye packs
A `Pack` sits in a bag (`Load.rec.dye`), in a pocket (`peer`), or lies about (`at`). It comes with a till (more often in better
shops, and from a clerk who refused at first), a safe that isn't a lockbox, or a sack of the armored truck.

1. It sleeps until it is 9 m from the door or the truck.
2. Then it ticks for 9 to 16 s. `dye` tells every machine, so everybody hears it.
3. Whoever has the bag in the hands for 2.2 s feels it: the bag's button says PULL OUT THE DYE PACK. Before the door it
   is harmless; while it ticks it is thrown a few meters away. Pocketing the money without looking takes it along.
4. It goes off: 80 % of the bills become `stained` (only a fence takes those, for 40 %), red smoke, red ground, and red
   clothes on whoever held it, stood by, or sat in the car.

Red is the fifth thing clothes can have on them (`Clothes.DYE`, `clothes.paint(id, how)`). Rain and the sea hardly move it;
taking the jacket off takes most of it along, a night at home ends it. Witnesses name it from afar, honest people call, and an
officer who sees it stops you (`dyed` in `data/pop/deeds.json`).

Tests that count money to the dollar set `play.dye.luck = 0.0`.

Stained bills go into a machine at a laundry: cash.md. Not in yet: trackers in the money.
