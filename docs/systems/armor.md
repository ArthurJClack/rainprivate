# Gun stores and armor plates

Six gun stores in the city (Tideline Arms and Granite Gunworks on the small map; the phone's map finds them). O at the counter opens it: guns, rounds
for what one carries, a plate carrier, plates for the chest, the back and the ribs. 6 works on a gun, like at any bench.

- `data/gun_store.json`: prices and plates; `_schema` explains the numbers. A new plate or a gun on the wall is a row.
- `src/combat/plates.gd`: the rules, plain functions. A set of plates is eight bytes: four times which one and how many percent are left.
- `src/crime/gun_store.gd`: who has which plates, and the counter. `GunStore.set_of(id)`, `GunStore.carries(id)`, `put(id, set)` on the host.
- `src/ui/gun_counter.gd` the counter, `src/ui/plate_marks.gd` what is left of ours, on screen for five seconds after a hit.

**A bullet and a plate.** What decides is joules per square centimeter: below what the plate still `holds` it stops there, and `blunt` of the harm is felt; above
it the bullet goes on with less, and hurts with what is left. Either way the plate loses what it took off the bullet out of its `takes`, and holds less the
less is left of it, so the same rifle that was stopped five times goes through the sixth. Light plates are for pistols, steel hardly wears but is
heavy and lets more of the blow through, ceramic stops a .308 and cracks.

**Which plate** depends on which way it flies, in the space of whoever it hits: chest and back plates cover the chest, side plates the ribs from chest to belly. Arms
get in the way of the side ones. Belly, neck, legs and head have nothing.

`Combat.plates` is asked on every machine, since each flies its own bullets, but only the host's answer wears the plate down; it tells everybody at most
every four ticks. A set belongs to its owner whether the carrier is on or not, stays through hospital and jail, and is saved with people. Every kilogram
costs 0.9% of speed (`Body.laden`).

A store is any shop whose kit in `data/interiors/kits.json` has `guns`; put one on a lot with a brand called ARMS or GUNWORKS under `lots` in data/districts.

Pictures: `armor.tscn`. Test: `armor` (parts rules, counter, bullets, screen, guest).
