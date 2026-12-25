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
- Alive and with USE held they hang on (`Tumble.hangs_on`): twice the grip, for 11 s of stamina, less as the arms tire. Hard braking, a swerve or a crash
  still throws them off. Two in three of the city's people do it by themselves. Whoever lands on a car that drives goes flat on it (`aboard`), so one can
  jump onto a passing car and ride along. The button shows only while there is something to hold.
- The harder the car pulls at them the faster that goes. Its driver notices (`Traffic._shake`): most stand on the brakes, hotheads speed up and brake
  until whoever it is comes off, and then they get away from there.
- Whoever comes down on a car leaves a dent there (`Jostle._lands`), and the glass suffers.
- Under 4.4 m/s a bumper only makes people stagger.
- A crash that stops the car by more than 14 m/s throws whoever has no belt on out through the glass (`cars.crashed`, why `"loose"`), from 31 m/s on everybody
  (`"glass"`). They start on the hood with the car's speed.
- **Belts** go on by themselves after 4 s in the seat (`Body.sat`, `cars.belted(r, seat)`); leaning out with a gun takes them off again. 86 of 100 of the
  city's drivers wear one, and every screen knows which (`Cars.careful`). `person.gd _hangs`: people lean out of bends and hang forward when it brakes.
- `Hull.here` is this step's cars, set by cars.gd. Bodies read it, nobody else should need to.

**Fists** (`Combat._punch`, numbers in `fists`)
- Every third blow of a row is a hook: 1.6 times as hard, and the only one that makes anybody reel. Each screen counts them for itself, the same way.
- Aiming with empty hands is a guard (`Body.guards()`): a quarter of a blow from the front gets through. The calmer of the city's people do that too.
- A fist that would leave somebody less than 20 health knocks them out for 6 s instead (`out_cold`). After that they crawl. Those on the ground can be killed.
- The head turns the way the fist came (`person.from_the_side()`), and whoever is out goes down like a sack.

**People and things** (`src/actors/jostle.gd`, host only)
- Sprinting into someone makes them stumble, from behind they go down, a jump is a tackle and takes both.
- Somebody thrown bowls others over. Things with some speed on them (crates, cans, cones) trip and bruise; cardboard doesn't.
- A hard landing makes what stands about there jump, and breaks what is light (`_thump`). So does anybody who drops where they stood, a little (`DROPS`).
- Whoever slides along clears what is loose within an arm's length (`props.walked_into`).
- People don't stand inside each other: whoever nobody plays gives way.
- Fists up (AIM with empty hands) and the use button takes hold of whoever stands within 1.15 m and throws them (`Body.throws`, `haul.gd upright/_throw`,
  `Combat.heave`, numbers in reactions.json `heave`). Those who fight in the city do it now and then too, to anybody whose guard is down.
- Fists don't reach the ground: with somebody lying at one's feet the fire button is a kick (`Combat._kick/_under`, reactions.json `kick`). The foot
  lands 14 steps after it set off, and only then does it hurt. In a fight the hot-headed ones do it once to three times (`tempers._on_them`), never to the death.
- The pry bar comes round from the shoulder and counts 9 steps later (`BAR_LANDS`), where they are by then. It reaches whoever lies there as well.
- Clothes on fire (`liquids.alight`): people run about for a moment, each as long as their nerves last, then lie down and roll (`Strays._on_fire`), which
  puts it out four times as fast. Anybody played does that by lying down (hint `ablaze`). `person.gd _beats/_rolls`; the flames sit on the bones.
- Whoever flies into a wall is hurt by it (`slam`).
- Getting out of a car swings its door into whoever stands beside it, and a bicycle or bike of the traffic on its way past goes down (`_door`).
- Whoever falls at the top of a flight of stairs ends at the bottom (`Tumble._stairs`: two steps down in a row, one is a curb).
- `barged(id, by)` tells tempers.gd, which decides whether they mind.

**What it looks like** (`src/view/ragdoll.gd`, `src/view/reflex.gd`; every screen for itself)
- Alive, they do something about it: arms and legs going in the air, hands out before the ground, curled up while tumbling, a hand on what hurts.
  The dying do it for 2.6 s and ever weaker, the dead not at all. Nothing is pulled while a limb is caught on something.
- Limbs come to rest on what lies about (layer 32), not in it.
- Alive and down for longer they stir now and then (`Reflex._stir`): a knee, the head, a hand, half a roll. The dead and those out cold don't.
- Somebody thrown topples the way they fly, head first (`goes`).
- `_regain()` brings back a hand or a foot that hangs behind an edge.
- Bullets, blasts and cars move those who lie there already (`poke`).
- The ragdoll never says where someone is, the body does. It is at most 0.22 m away from it.

**What one hears** (`src/view/cries.gd`, test `sound`): the air knocked out of somebody, a cry when it was bad, a yell on the way down faster than 6 m/s that
the ground ends, moaning while it hurts, the breath behind a blow. Made up at start-up: folds in the throat and three resonances, a low and a high throat,
run at the pitch of the voice they have (`Gen.voice`). Every screen works it out from what it sees, so nothing is sent.

**Dragging** (`src/actors/haul.gd`)
- The use button in front of anybody who lies there takes them by the arms (`Body.drags`, part of the state). Backwards at 1.45 m/s, SPRINT hurries,
  up a curb and round corners. The button again, a jump, aiming or 2.3 m between the two lets go. No hand is left for a gun.
- The dead stay where they were dragged to: `strays.gd` moves their row. Whoever sees it takes it for what it is (deed `body_moved`).
- Behind a car whose lid isn't locked the same button puts the dead into the trunk and gets them out again. From then on they are only their row in
  `persist.gd` with a `trunk`: nobody finds them, no ambulance comes, and the city doesn't clear them away. They take 250 liters and weigh 76 kg
  (`Loads.bodies`, known on every machine). At a traffic stop they smell a little, and whoever looks in has a killing (`stops.seize`).
- Crouched beside the dead on soft ground, with empty hands, the button digs a grave (6.5 s, `src/items/stashes.gd`). It is a hole like any other, with
  `dead` in it, and their row has `trunk` -1. The hole can be dug up again, and one by a sidewalk is found some day: then they lie in the open.

**Getting up**: 1.15 s, up to 2.1 times that close to dead, and a quarter more with a bad leg. Whoever is sore stops on all fours for a breath.

Somebody of the city's with less than 27 health gets no further than all fours and crawls away from whoever did it for 6 s (`Strays._weak`), then
waits for an ambulance as a patient. Whoever holds the button for lying down stays down there as well.

**The camera** (`src/view/eyes.gd _fall`) goes with the middle of the ragdoll instead of the feet, further back the faster they fly, leans a little and
shakes when a landing or a wall takes the speed away.

**What still hurts** (`person.gd`, `_sore`): a hit that takes 18 health is felt for up to a minute: a limp, an arm held still, a hand on the belly, and with a blow to the head a hand on that and a street that won't hold still. Each screen
does that for itself. The limp and the plaster of docs/systems/lifecycle.md are the same poses, and stay for days.

**Cost**: `Jostle` under 0.1 ms, 0.12 ms per falling body per step, 24 at a time.

Tests: `persist` (part trunk), `tumble` (reeling, tripping, hoods and roofs, slopes, tackles, things, glass, dragging, throwing, doors, stairs, that a replay agrees), `ragdoll`.
Pictures: `tools/shots/tumble.tscn` on the small map, build/shots/tumble_*.png.
