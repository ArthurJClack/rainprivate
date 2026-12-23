# Residents

300 people live and work in the district, always the same ones for a world seed. The host works out all of them, with or without a player of its own.

**Who** (`src/pop/folk.gd`, rows in `data/pop/templates.json` and `names.json`)
- Each has a slot (0 to 299) and a turn: who has lived there before them. The id is made of both, and so are name, age, home, job, shift, pay,
  car, gun, traits, friends and clothes. Nothing of that is saved, only the turns.
- Homes are real front doors within `far` of the job: a day is 48 minutes, so a long walk to work eats the evening.
- Someone who dies is gone for good. Two days later somebody new has the home and the job (`Game.state.people`: `turns`, `gone`).

**When** (`src/pop/days.gd`): `plan(one, day)` is a list of steps (sleep, work, lunch, a smoke outside, errands, bar, bench, the rail by the water, a friend,
a stroll), each with a real place and times. The same person and day always give the same plan, so loading a world puts everyone where they belong.

**Where** (`src/pop/walks.gd`): a line down every sidewalk, bent round what stands on it, over the painted crosswalks and in at every door. Made at the start
from the road graph and `places.json` (0.1 s). `places.blocks` from the bake is what the props list doesn't have: cafe tables and street trees.

**Up close** (`src/pop/residents.gd`)
- Real (under 80 m of any player): every tick; steps round people, looks at who passes, chats. Light (400 m): six times a second. Abstract: once
  a second, wherever their way has brought them. There is no worker thread: the abstract ones cost nearly nothing.
- They have no body, so nobody bumps into them. Shot, hit or about to be run down, `flesh()` gives them one from `src/pop/strays.gd`; once calm (`calm`)
  they are handed back and go on with their day, wounds and all.
- A shot within 55 m or a carjacking makes them run round a corner. They wait for the light, or for a gap where there is none, and traffic
  stops for whoever is on a crossing (`crossing()`).
- `open` is the doors with someone at work behind them. It is the same on every machine (`shops` call), and the signs in the doors
  (`src/view/shop_signs.gd`) show it. No clerk, no shop.

**Online**: near ones go out through `Game.people` like players, only when a guess from the last word would be 7 cm (real) or 30 cm (light) off. Clothes come
from the id.

**Cost**: 0.05 ms a tick with nobody near, about 0.2 ms p95 on a busy street (budget 0.8).

Tests: `pop` (a whole week: sleep, shops on time, tiers, crosswalks, crowds, flight; `-- near` and `-- ways` for parts), `city` (the real game: shot, run over,
signs, benches, then a second process with 150 ms and 2% loss). Pictures: `tools/shots/city.tscn`.

What they notice, remember and say: docs/systems/minds.md.

Not here yet: police (1.11), interiors, so whoever is indoors isn't anywhere you can go (2.6). They own cars but walk;
the traffic is still its own. More people on the street who don't live here come with 2.17.
