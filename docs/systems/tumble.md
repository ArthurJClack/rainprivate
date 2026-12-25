# Tumble: losing one's feet

What happens between a hit and lying still. Numbers are in `data/anim/reactions.json` (`reel`, `bump`, `off`).

**Reeling** (`src/actors/tumble.gd`, `Body.Mode.REEL`)
- A shove, a hard blow or a slow bumper costs a few steps nobody meant to take. Leaning against it helps.
- Something knee high in the way trips you over it. A wall at speed puts you down, a slower one only knocks the air out. An edge is an edge, water is water.
- Static functions on a body inside its deterministic step, like moves.gd: a client does it at once, the host does the same.
- The host starts it: `Combat.stagger(id, push, seconds)`. There is a rest between two of them, so nobody can be juggled.

**Cars** (`src/vehicles/hull.gd` is where the sheet metal is)
- `Tumble.hit_by_car`: a hood lower than 0.9 m goes under whoever it hits, so they come up over it, the windshield and the roof. A van takes them along.
- Lying on a car they are carried with it (`Tumble.carried`), slide with braking and turning, and roll off one that stands if they are alive.
- Under 4.4 m/s a bumper only makes people stagger.
- A crash that stops the car by more than 17 m/s or so throws people out through the glass (`cars.crashed`, why `"glass"`). They start on the hood with the car's speed.
- `Hull.here` is this step's cars, set by cars.gd. Bodies read it, nobody else should need to.

**People and things** (`src/actors/jostle.gd`, host only)
- Sprinting into someone makes them stumble, from behind they go down, a jump is a tackle and takes both.
- Somebody thrown bowls others over. Things with some speed on them (crates, cans, cones) trip and bruise; cardboard doesn't.
- People don't stand inside each other: whoever nobody plays gives way.
- `barged(id, by)` tells tempers.gd, which decides whether they mind.

**What it looks like** (`src/view/ragdoll.gd`, `src/view/reflex.gd`; every screen for itself)
- Alive, they do something about it: arms and legs going in the air, hands out before the ground, curled up while tumbling, a hand on what hurts.
  The dying do it for 2.6 s and ever weaker, the dead not at all. Nothing is pulled while a limb is caught on something.
- `_regain()` brings back a hand or a foot that hangs behind an edge.
- Bullets, blasts and cars move those who lie there already (`poke`).
- The ragdoll never says where someone is, the body does. It is at most 0.22 m away from it.

**Cost**: `Jostle` under 0.1 ms, 0.12 ms per falling body per step, 24 at a time.

**Not here**: ragdolls don't push loose things, dragging a body, limping.

Tests: `tumble` (reeling, tripping, hoods and roofs, slopes, tackles, things, glass, that a replay agrees), `ragdoll`.
Pictures: `tools/shots/tumble.tscn` on the small map, build/shots/tumble_*.png.
