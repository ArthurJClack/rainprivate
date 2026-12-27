# Residents

3,000 people live and work in the whole city (`halloway`), 300 in the small one, always the same ones for a world seed: as many as the doors make room for,
`people`, `doors` and `most` in `templates.json`. The host works out all of them, with or without a player of its own.

**Who** (`src/pop/folk.gd`, rows in `data/pop/templates.json` and `names.json`)
- Each has a slot (0 to 2999, `Folk.TURN` has room for 4096) and a turn: who has lived there before them. The id is made of both, and so are name, age, home, job, shift, pay,
  car, gun, traits, friends and clothes. Nothing of that is saved, only the turns.
- Homes are real front doors within `far` of the job: a day is 48 minutes, so a long walk to work eats the evening.
- Someone who dies is gone for good. Two days later somebody new has the home and the job (`Game.state.people`: `turns`, `gone`).

**When** (`src/pop/days.gd`): `plan(one, day)` is a list of steps (sleep, work, lunch, a smoke outside, errands, bar, bench, the rail by the water, a friend,
a stroll), each with a real place and times. The same person and day always give the same plan, so loading a world puts everyone where they belong.

**Where** (`src/pop/walks.gd`): a line down every sidewalk, bent round what stands on it, over the painted crosswalks and in at every door. Made at the start
from the road graph and `places.json` (0.1 s). `places.blocks` from the bake is what the props list doesn't have: cafe tables and street trees.

**Up close** (`src/pop/residents.gd`)
- Real (under 80 m of any player): every tick; steps round people, looks at who passes, chats. Light (400 m): six times a second. Abstract: every
  other second, wherever their way has brought them. `close` is the real and the light ones; loop over that, not over `out`.
- Ways across town and tomorrow's plans come from another thread (`src/pop/thinker.gd`), exactly two ticks after they were asked for, so replays stay the
  same. Until then the person stands in the doorway (`due`). That thread only reads; `finish()` before changing who somebody is.
- They have no body, so nobody bumps into them. Shot, hit or about to be run down, `flesh()` gives them one from `src/pop/strays.gd`; once calm (`calm`)
  they are handed back and go on with their day, wounds and all.
- A shot within 55 m or a carjacking makes them run round a corner. They wait for the light, or for a gap where there is none, and traffic
  stops for whoever is on a crossing (`crossing()`).
- `open` is the doors with someone at work behind them. It is the same on every machine (`shops` call), and the signs in the doors
  (`src/view/shop_signs.gd`) show it. No clerk, no shop.

**Online**: near ones go out through `Game.people` like players, only when a guess from the last word would be 7 cm (real) or 30 cm (light) off. Clothes come
from the id.

**Cost**, on the slow test machine: 2,000 people (it was 2,000 then) 0.3 ms a tick with nobody near, 1.0 ms p95 with eight players all over town, 0.8 KB/s to the busiest of them.
Loading works out everybody's day on all cores.

Tests: `pop2k` (the whole city: a week at 150 times the speed with nobody stuck, eight players, bytes), `pop` (a whole week: sleep, shops on time, tiers, crosswalks, crowds, flight; `-- near` and `-- ways` for parts), `city` (the real game: shot, run over,
signs, benches, then a second process with 150 ms and 2% loss). Pictures: `tools/shots/city.tscn`.

What they notice, remember and say: docs/systems/minds.md. What makes them angry: docs/systems/tempers.md.

Not here yet: they own cars but walk;
the traffic is still its own. More people on the street who don't live here come with 2.17.

## The bus, the dog, the night
- **Bus** (`src/pop/riders.gd`): when one means to stop near a player, up to three people on that sidewalk who still have a long way
  to go wait at its door, get on, and go on from the stop nearest to where they are headed. Up to three who are out of sight and
  headed for near here get off. Nobody is made up for it. The driver waits a few seconds for somebody who is nearly there.
- **Dogs** (`src/view/dogs.gd`): each is its own sort of barker (`wild`). They bark at runners, at guns and at other dogs, and can be
  petted (F beside whoever has the leash; `pet` in `minds.gd`). The owner says its name and likes you a little better, unless they
  already have a reason not to. Pictures: `tools/shots/dogs.tscn`.
- **All night** (`all_night` in data/pop/templates.json): half of the diners and donut shops never close and have three shifts.

## Food carts and street musicians
`src/world/stands.gd`, looks and sound in `src/view/stands_view.gd`, numbers in `data/world/stands.json`, test `stands`, pictures `stands.tscn`.
- **Where**: `Stands.plan(places)` picks the spots from the baked map before anybody reads it: along the curb between two lamps, away from
  corners, hydrants and bus stops, where there are doors enough of the kinds in `likes`. The empty carts the bake puts out (`foodcart`,
  data/scenes.json) are taken over first. Carts are put among `props` (so they can be run over),
  everything among `blocks`, which `Walks` leads people round. Every machine comes to the same list; nothing has to be baked again.
- **Who**: somebody who lives within 900 m and has no job. `residents.hire()` puts it into their day as a step; they walk over, and go home at
  the end of `hours`, when it rains or when the cart is gone. Out of sight they are there at once.
- **What**: E buys. `heals` gives health back past what resting would (`Wounds.eat`), `wakes` is time in which running doesn't tire
  (`Body.awake`). E tips a musician, held it takes what is in the case (deed `tip_theft`). Passers-by buy, stop and listen, and throw something in.
- **Another kind** is a row in `kinds`: with a `prop` it is a cart, with `plays` and `gesture` (MORE + n in `src/view/person.gd`) a musician.
- A kind with `below` belongs to a bed in a storm drain ([sewers.md](sewers.md)), not to a sidewalk.
- The music comes from `tools/radio/street.py`. Everybody hears the same bar: where it is follows from `Clock.play_s`.
