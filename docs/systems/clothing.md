# Clothing

`src/clothing/`: `outfit.gd` (what a set of clothes is, and what it looks like in words and numbers), `clothes.gd` (who wears
what, and what the day does to it), `masks.gd` (what is over the face: identity.md). Drawing: `src/view/person_mesh.gd`, `src/render/person.gdshader`.
Screen: `src/ui/wardrobe.gd`. Test: `clothing`. Pictures: `res://tools/shots/clothes.tscn`.

## A set
Twelve slots from the skin out: base, mid, outer, armor, legs, feet, head, eyes, hands, extra, face, helmet. Three bytes each (piece, color,
pattern), 36 bytes in all. That is what goes over the network, into the save and into `Outfit.look()`, which makes the parts
for the mesh and `says`, the words of a witness.

What somebody wears comes from their number (`Outfit.dressed(number, kit, cold, wet)`) unless `clothes.gd` was told something
else. Players have a set of their own. Residents have one byte: which kit (by title, place of work and pay) and the weather they
dressed for. They change when it does, but only indoors where nobody sees it. A coat comes off at home, at work, in a cafe or a bar, and goes on again on the way out (`_hangs_up`).

## Data: `data/clothing/`
- `pieces.json`: every piece. `n` is its number for good. `warm`, `rain`, `hides` (cm of gun), `stops`, `grip`, `quiet`, `price`, `tags`.
- `colors.json`, `kits.json` (who wears what, how often; a new kit also goes at the end of `KITS` in clothes.gd, 16 at most), `shops.json` (which shop has which tags and at what price).
A new piece is a row. A new shape is an entry in `person_mesh.gd` CUTS.

## What it does
- **Descriptions.** Far away a witness has the color on top, closer up what it is, then pants, blood, glasses. `Senses.NEEDS` says
  how much detail each takes. `Senses.VAGUE` things never count as a match by themselves, `LOOSE` ones may be missing. Jacket
  off: another color, and the case doesn't fit any more.
- **Guns.** The longest long gun that isn't in the hands is on the back, drawn, and people react as if it were in the hands. A
  coat whose `hides` is at least the gun's `cm` (data/guns.json) covers it.
- **Rain and cold.** Rain soaks what isn't rain proof, wet clothes keep less warm, and being cold (`Body.chill`) makes stamina come
  back up to half as fast. A roof dries. Swimming soaks everything and washes.
- **Red dye** is a fifth one: docs/systems/jewelers.md.
- **Dirt, blood, tears.** From lying in the wet, being hit, or hitting somebody from close up. On the outer layer it comes off
  with the layer. Changing at home, a rest in the bed, or the sea clean it.
- **Armor**: a soft vest takes its share of hits to chest and belly, a carrier is as good as the plates in it (armor.md), a hard hat of those to the head.
- **Shoes** decide how loud steps are for sleepers (src/interiors/burglary.gd) and how fast one starts and stops.

## Where one changes
O takes the outer layer off and on anywhere. At the rail in the room it opens everything one owns and six saved outfits, at the
trunk of one's own car the outfits, in an open shop (outfitters, tailors, shoes, sewing for secondhand, supply for work
clothes, pawn shops for armor) today's stock (the same for everybody, new every day). The host
checks the place, the money and that the piece exists. What is tried on in the screen is only on our own machine.

Clothes one is taken for staff in: identity.md, "Dressed for the job".

Not in yet: gloves and fingerprints, stolen clothes (2.19).

What has a model (`assets/gear`, `tools/blender/models/gear.py`): shoes, plate carrier, everything in the `extra` slot, and what an officer has on (`gear` in `Outfit.uniform()`). `src/view/gear.gd` hangs it on; the mesh of `person_mesh.gd` leaves it out and keeps a slimmer shoe for further away. Buttons, zips, pockets and lapels are sewn on by `_sewn()` there, by the shape of the top layer. Pictures: `tools/shots/gear.tscn`.

Folds are in `person.gdshader` (`drape`): slanted ones on the trunk, rings at elbows, knees, wrists and shoes, worked out from where on the cloth a pixel is, so they stay
put in every pose. Hair (the head's parts with alpha 0.7) gets strands. Tears are small, with threads across them up close.
