# The police: four agencies that don't share notes

Port Halloway Police Bureau (city and port), Halloway County Sheriff (Greenvale) and Cascara State Patrol (freeways, and anyone
it is after, anywhere). Numbers are in `data/police/agencies.json`, what officers say in `data/police/lines.json`. All of it runs on
the host.

| | |
|---|---|
| `src/police/agencies.gd` | whose ground is whose, what one tells another, the crime center |
| `src/police/flotilla.gd` | the one with boats, the Coastal Patrol: [afloat.md](afloat.md) |
| `src/police/book.gd` | what one agency knows: its open cases, no world needed |
| `src/police/dossier.gd` | its file on one suspect: a plain dictionary, saved |
| `src/police/police.gd` | the cars and officers on the street, of every agency |
| `src/police/stops.gd`, `window.gd` | traffic stops: why, the walk up, the search; what is said through the window (rules only) |
| `src/police/pursuit.gd` | a chase as a whole: who boxes, who goes ahead with spikes, the helicopter, the dog, when to let go |
| `src/police/radio.gd`, `officer.gd`, `chaser.gd` | what goes over the radio, one officer, one car driving after someone |

**Turf** goes by the `juris` of the nearest road; beside or under a freeway it is that of the streets around. A call goes to whoever polices
the place. A State Patrol car that sees something works it itself.

**Over the line.** When a chase has gone 45 m past the line, the neighbors hear of it after `handoff` seconds, even if it is over by then: what
for, the car, the plate if somebody read it, jacket, hat and build. No face. The first agency's cars turn back after `past` m, further the
worse it is, and keep the file. An agency with nobody left for something of heat 2 or more calls in one that has a car within `far` m.

**The crime center** puts files together 40 s after two agencies have heat 4 or more on people who fit each other's description, or after an officer
was hurt. Then all of them have face, plates, cars and the warrant.

**Files**: `{n, face, looks, outfits, cars, plates, with, crimes, warrant, priors, at}`, one per suspect and agency, found by a face, a plate or five things that
fit. A case that ends without an arrest goes in there. Whoever is recognized days later is wanted for the worst of it, one level lower. An
arrest clears every agency's warrant and adds a prior with the one that made it (half again on the next fine, up to four times). Files go after `files` days.

**Shifts and budget**: fewer cars at night (`shifts`). More than `budget` cars lost in a day and new ones take three times as long.

**Heat** is 0 to 6 per agency, at most its `ceiling`: 1 threats, break-ins, not stopping; 2 robbery, shots, a carjacking; 3 a killing; 4 an officer hurt; and one more
for every further crime as bad as the worst one in the case. The HUD has a box for each agency: its heat, what for, what it knows (crossed out when it no
longer fits) and one thing that would help.

**Online**: `knows` (that box, own only) and `heat` when they change, `wanted` at 2 Hz, `mates_heat` = the crew's heat; wanted friends blink on the map.

## On the street

**They only know what someone told them.** A crime counts once a witness got through on the phone (`crime_reported`), an alarm went off
(`police.alarm(what, at)`, for 1.13) or an officer saw it. No witness, no call.

**Cases** (`src/police/book.gd`, no world needed): where, how bad (1 to 3), the description so far and the car so far. Reports that fit go into the same case.
Someone counts as the one they want when three things about them fit (two near the scene, soon after), when their face does, or when they sit in the right
car or one with a plate an officer has read. A thing that is wrong rules them out, so another jacket works until an officer has seen your face. The person's number in an event is never used to
find anyone.

**Units** (`src/police/police.gd`): on a beat with the traffic; then a call, 3 to 8 s at the dispatcher, and the nearest car drives there on the roads
with lights on. It is always a real car somewhere: nothing is put in view. When the street is blocked for 5 s they get
out and run the rest. A lost car is replaced from the station 90 s later, away from everyone.

| State | What |
|---|---|
| BEAT | drives round its part of the district |
| RESPOND | lights on, along the middle; traffic pulls over (docs/systems/traffic.md) |
| CHASE | off the rails after someone it sees (`chaser.gd`), more cars at higher heat |
| STOP, OUT | the officers get out (`officer.gd`): run after them, look around, ask people who saw it |
| BACK | get in and drive on |
| HOLD | sent up the road with spikes, across it as a block, or to a corner of the search area |
| LOST | its officers are down, its car was taken, or its shift is over |
| POST | parked at a curb and watching the road: the State Patrol's by the ramp up to Route 9 |
| PULL | behind somebody with the lights on |

## A traffic stop

Reasons (`stops.gd` `look`): too fast for the road, no lights in the dark, a dead headlight, over the line at red, a load in plain view, a plate on file,
or two things of a description that is out. The driver pulls over within 13 s or it is a chase. An officer walks up, says why, and the driver answers with 1 to 4
(`window` to their machine, `window_say` back):

| Asked | Answers |
|---|---|
| papers | hand them over, talk, slip a bill in between, say nothing |
| "mind if I look in the back?" | let them, or refuse |

The officer has a mood and a suspicion, 0 to 1. The reason, priors, silence and bad jokes raise the suspicion, and that is what makes them ask to look. They may
look without asking when they smell something or see it. A refusal ends it, unless there is a dog (agencies with `dog` in their ladder): 92% right about a load, 5%
wrong about nothing. A bribe works `corrupt` times 1.6 less the suspicion, otherwise it is a crime. Papers have a name and the plate is run: a warrant or a stolen car ends it.
Nobody is asked twice within 4 minutes. With nothing in the car it takes about 30 s.

## A chase

What an agency may use at which heat is its `ladder`, what it won't do is its `policy`.

| | |
|---|---|
| follow | behind, and a nudge |
| box | one passes and gets in front, then two come alongside, and the front one slows to nothing. On a freeway that is the rolling roadblock |
| pit | out from behind, up to the rear wheel, and over. Between `pit[0]` and `pit[1]` m/s, `pit[2]` on a freeway |
| spikes, block | whoever is free and can be up the road first really drives there. A strip lies across for 40 s and is pulled in behind them. The crew of a block gets out and stands behind the car, guns up. They fire only at a gun or at a car that means to go through them, jump out of its way, and are the ones who get to whoever stops |
| perimeter | out of sight: cars at the corners around the place |
| heli | from 1.3 km away, 260 s of fuel, not in fog, storm or heavy rain. Sees 190 m, less in the dark, and nothing under a roof. Its light finds the hidden |
| dog | after somebody on foot, along the way they ran, 8.6 m/s. A wall stops it |

The city calls a chase off at heat 1 or 2 in heavy rain, or above 30 m/s off the freeway. The State Patrol only for heat 1. The sheriff never.
Cars behind the first one keep off its bumper. A car left so far behind that it isn't simulated goes back on the rails. Sitting still in the car for 2 s counts as giving up.

**Online**: `strips` when they change (every machine flattens the tires of the cars it simulates), `air` 24 bytes and `hound` 17 bytes at 10 Hz while there is one.

## Inside buildings
`src/police/indoors.gd` (host). A building is no safe place: officers go in after whoever they saw go in, and where a call came from.

- What they know is `Case.den`, a room, and `den_sure`: seen going in, or a break-in, a burglary or a robbery. Seen on the street again, it is forgotten.
- The first goes in, the other stands at the back door if there is one, and comes in there once the first has somebody. A locked door gets a word (`open_up` in
  lines.json), and 1.6 s later the boot, but only with `den_sure`. Otherwise they wait 6 s and look elsewhere.
- They look through it from place to place, the closest first, up to 16 of them, on every floor, with the lamp on where it is dark. It takes one to two minutes, and
  `stay` counts double in there. Whoever runs is heard (24 m, at a jog 14 m); whoever walks slowly or keeps still isn't, so one can slip out behind them.
- After that: the basement next door if there is a tunnel, then the storm drain if there is a door to it. From a drain they come into a basement
  whose steel door they find open or broken (docs/systems/sewers.md).
- Which way to walk: `src/interiors/footing.gd` makes squares of 0.2 m out of whatever is solid in a room, stairs too, on a worker thread (40 ms, 150 at most) the
  first time somebody is after you in there. `way(from, to)` in the room's own meters. It knows nothing about the police, so residents could use it too.
- Officers push doors open only where `lead` moves them (`Body.gates`); in the street they leave doors alone. One's own safehouse, the jail and hospitals they
  don't search. When nobody is near any more, whoever is still in there stands outside again.

**People in there** (`src/police/bystanders.gd`, `police.rooms.people`): whoever lives or works in a building officers come into.

- At a locked front door they knock, and somebody who is home comes and opens it (they get 12 s). It is locked again two minutes later. Somebody on your side who knows you
  are in there calls "just a minute" and stays where they are, so the boot it is.
- Sleepers sit up. With heat 2 and up hands go up. A door that was kicked in gets complained about, and whoever saw you run in holds it against you (deed `raid`).
- Officers who lost sight of a suspect for 3 s ask up to two people on their way, within 9 m on the same floor. What those know (`knows`) is what they saw, or heard within 11 m: running,
  or steps that go on after they saw you. Walk slowly past somebody who sleeps or looks at another floor and they know nothing.
- `side(l, case, room)`: 0 = they point where you went, 1 = they send the officers out of the back door or to another floor, -1 = they are afraid and saw nothing. On your side is whoever
  likes you (the more honest, the more that takes), and whoever works in a shop you own. Afraid is whoever you threatened, unless they are brave.
- "Nobody came in here" is only believed if officers haven't seen you for 15 s.

Who gets stuck behind a door that stands open pulls it shut and opens it again from the right side (`_shut_away`).

Test `indoors` (parts `floors up down kick call drain basement points lies answers stalls`). Pictures `tools/shots/search.tscn`.

In a car that is wanted, everyone in it has the heat. Losing them: out of sight and out of
the search area for 14, 24 or 38 s, or 70 to 170 s of hiding inside it. **Arrest**: close to an officer for 2.2 s, then it is over: BUSTED. They only shoot at someone who points a gun or just fired one, or at heat 3.

**Busted** (`police._arrest`, src/ui/busted.gd): the attempt is over, the save isn't. A fine, all the cash on you, guns, bags and stolen things are gone; bank and
stash stay. `JAIL` (5 s) later one stands outside the station, well again. The screen is only the player's own, the world goes on for everybody else: gray, the word and what
it cost, dark, and light again once the ground at the station is there. `noted` says `arrested` ($) and `out` (degrees, which way to look). In between nothing hurts them
(`Wounds.safe`). It settles things with **every** agency: open cases that fit them end, warrants on file are gone (`Book.absolve`), also what was called in meanwhile
(`_clean`). Priors stay with the agency that caught them. The first hour goes on from its last step (story.md). Pictures: `tools/shots/busted.tscn`.

**Online**: `wanted` goes to each player at 2 Hz (12 bytes: heat, in sight, cuffs, search ring), `heat_changed` is an event on the host. Patrol cars,
officers and lights travel like every other car and person (person numbers 0x1000000 to 0x2000000).

T in a patrol car works the lights and siren.

Tests: `stops` (200 stops through the rules, one for real, a chase that ends each way; `-- only pit`), `book` (no world), `police_v0` (a carjacking with and without a witness, response time, arrest, escape, chase, guns, a guest with lag;
`-- only seen caught` runs parts). Cost: 0.05 to 0.1 ms a frame, officers 0.3 at most.

`agencies` (turf, handoffs, the crime center, a deputy in Greenvale). Pictures: `tools/shots/police.tscn`, `agencies.tscn`, `chases.tscn`.

Not here yet: swapping plates (2.14), the inside of the stations.

## Hiding
`src/crime/hideouts.gd`, numbers in data/crime/hides.json, test `hide` (`-- only count in unseen checked puffs street`), pictures `hide.tscn`
(`-- wardrobe bed dumpster lockers laundry_cart`).
- The cover button gets into a wardrobe or a locker, under a bed or a dust sheet, among the laundry, into a dumpster, and out again. The
  places follow from the furniture of the rooms that are there (`row.models`) and from the props, so nothing is baked, sent or saved: a new
  kind is a row. To the body one is a seat from `Spots.HIDE` on: `Body.hidden()`, `leave_hide()`.
- Nobody sees whoever is in one (`police._sees`, `minds.sees`). The dog does find them.
- Officers who search look into some of the places they pass, each once a case (`Case.hides`): `any`, more where they lost us (`near`), more in
  the street (`open`). Whoever got in with an officer watching is found, and so is whoever is out of breath with one within 5 m: rest first.
- From inside one looks through slats, a gap, from under a lid (src/view/hide_view.gd, src/render/hide.gdshader), and the heart goes faster
  the closer they are.
