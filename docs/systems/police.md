# The police: three agencies that don't share notes

Port Halloway Police Bureau (city and port), Halloway County Sheriff (Greenvale) and Cascara State Patrol (freeways, and anyone
it is after, anywhere). Numbers are in `data/police/agencies.json`, what officers say in `data/police/lines.json`. All of it runs on
the host.

| | |
|---|---|
| `src/police/agencies.gd` | whose ground is whose, what one tells another, the crime center |
| `src/police/book.gd` | what one agency knows: its open cases, no world needed |
| `src/police/dossier.gd` | its file on one suspect: a plain dictionary, saved |
| `src/police/police.gd` | the cars and officers on the street, of every agency |
| `src/police/stops.gd`, `radio.gd`, `officer.gd`, `chaser.gd` | traffic stops, what goes over the radio, one officer, driving after someone |

**Turf** goes by the `juris` of the nearest road; beside or under a freeway it is that of the streets around. A call goes to whoever polices
the place. A State Patrol car that sees something works it itself.

**Over the line.** When a chase has gone 45 m past the line, the neighbors hear of it after `handoff` seconds, even if it is over by then: what
for, the car, the plate if somebody read it, jacket, hat and build. No face. The first agency's cars turn back after `past` m, further the
worse it is, and keep the file. An agency with nobody left for something of heat 2 or more calls in one that has a car within `far` m.

**The crime center** puts files together 40 s after two agencies have heat 4 or more on people who fit each other's description, or after an officer
was hurt. Then all of them have face, plates, cars and the warrant.

**Files**: `{n, face, looks, outfits, cars, plates, with, crimes, warrant, priors, at}`, one per suspect and agency, found by a face, a plate or five things that
fit. A case that ends without an arrest goes in there. Whoever is recognized days later is wanted for the worst of it, one level lower. An
arrest clears that agency's warrant and adds a prior (half again on the next fine, up to four times); the others keep theirs. Files go after `files` days.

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
| LOST | its officers are down, its car was taken, or its shift is over |
| POST | parked at a curb and watching the road: the State Patrol's by the ramp up to Route 9 |
| PULL | behind somebody with the lights on |

In a car that is wanted, everyone in it has the heat. Losing them: out of sight and out of
the search area for 14, 24 or 38 s, or 70 to 170 s of hiding inside it. **Arrest**: close to an officer for 2.2 s, then the station door, a fine from the cash
on you and no guns. They only shoot at someone who points a gun or just fired one, or at heat 3.

**Online**: `wanted` goes to each player at 2 Hz (12 bytes: heat, in sight, cuffs, search ring), `heat_changed` is an event on the host. Patrol cars,
officers and lights travel like every other car and person (person numbers 0x1000000 to 0x2000000).

T in a patrol car works the lights and siren.

Tests: `book` (no world), `police_v0` (a carjacking with and without a witness, response time, arrest, escape, chase, guns, a guest with lag;
`-- only seen caught` runs parts). Cost: 0.05 to 0.1 ms a frame, officers 0.3 at most.

`agencies` (turf, handoffs, the crime center, a deputy in Greenvale). Pictures: `tools/shots/police.tscn`, `agencies.tscn`.

Not here yet: swapping plates (2.14), roadblocks (2.3), the inside of the stations.
