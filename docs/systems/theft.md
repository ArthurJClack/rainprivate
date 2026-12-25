# Stealing newer cars, and what to do with them (2.5)

Goes on from security.md: what opens the cars wires can't start, what tells their owners where they are, and who buys them.

- `data/vehicles/theft_tools.json`: the gadgets, their price and how many cars Lowtide Auto must have had from you first. `trackers.json`: kinds, odds per tier,
  hiding places. `buyers.json`: the garage, prices, who buys. `src/vehicles/security/gear.gd` has the rules, no nodes.
- **Cloners** work from the driver's seat (`Body.wire`, like wires): hold, and let go on each beep. Where the beeps are follows from the car's id, so host and guest agree
  without asking. A miss jams the car's system for 10 minutes, for everybody. The basic one does tier 3, the pro one 4. What you get is a real key.
- **Relay box**, outside at the door, tier 3 and up: opens and starts it only while the owner is within 45 m of the car. It isn't a key: engine off
  and it wants the owner's again.
- **The owner's phone**, tier 4: finds and stops the car until an app cutter has been at it.
- **Trackers** are decided by car id, tier and what the owner earns (`Gear.in_car`), so nothing is saved for cars nobody touches. They are silent until the theft
  is reported; then every 30 s the police hear where the car is, on the radio too. A sweeper beeps faster the closer you are. A found one is on the car
  for everybody to pull, 20 to 60 s, by several people one after the other.
- **Scanner**: hold focus (N) on a parked car within 14 m for a second.
- `src/vehicles/security/theft.gd`, host, holds all of it. `Row.theft` is the host's and saved with the car. `Row.facts` is what everybody may know (app, jam, found
  trackers); a guest who hears of a car before it has it keeps the news in `_early`.
- `data/vehicles/chop_shop.json`: what stands round Birdie: the lift, the bench, the container, lamps, the sign. src/bake/chop_shop.gd builds it. Pictures: `theft.tscn -- theft_shop theft_shop_night`.
- `src/economy/garage.gd`: Birdie at Lowtide Auto, under the viaduct (on the big map). Buys, takes apart what is reported, pulls trackers, paints, makes papers.
  Paint changes what witnesses' descriptions match, papers change plates and VIN (`Dossier.other`), so the hot list no longer finds it. Three buyers at a time, for one model each, for a few days.
- **A car of one's own**: papers in your name. J calls it: it turns up at the nearest curb nobody sees, with a wall (not a truck) in between or 70 m off. It locks itself when
  the engine is off. Left running it can be gone after 3 game hours, and Birdie finds it again for a price. It is on the map, where it was last for a guest who is far from it.

**Online**: the host decides, bodies do the handwork as with any lock. Messages: `gear`, `facts`, `theft_note`, `scan`, `sweep`, `scan_it`, `call_car`, `board`, `garage_do`.

**Test**: `python tools/run_tests.py theft` (parts: `-- only cloner relay app bugs scan garage mine guest`). Pictures: `res://tools/shots/theft.tscn`.

**Not yet**: strip a car for single parts by hand (2.14 has parts), plates to screw on (2.14), relay with a second person carrying the other half.
