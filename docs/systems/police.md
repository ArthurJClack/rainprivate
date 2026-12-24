# The first agency: Port Halloway Police Bureau

Four patrol cars with two officers each, one station (the Alderbrook Building on 4th Avenue). All of it runs on the host, with or without a player of its
own. Numbers are in `data/police/agencies.json`, what officers say in `data/police/lines.json`.

**They only know what someone told them.** A crime counts once a witness got through on the phone (`crime_reported`), an alarm went off
(`police.alarm(what, at)`, for 1.13) or an officer saw it. No witness, no call.

**Cases** (`src/police/book.gd`, no world needed): where, how bad (1 to 3), the description so far and the car so far. Reports that fit go into the same case.
Someone counts as the one they want when three things about them fit (two near the scene, soon after), when their face does, or when they sit in the right
car. A thing that is wrong rules them out, so another jacket works until an officer has seen your face. The person's number in an event is never used to
find anyone. Filed cases are kept for five game days, in section `police` of the save.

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
| LOST | its officers are down or its car was taken |

**Heat** 0 to 3 is the highest case someone fits, shown as shields. In a car that is wanted, everyone in it has the heat. Losing them: out of sight and out of
the search area for 14, 24 or 38 s, or 70 to 170 s of hiding inside it. **Arrest**: close to an officer for 2.2 s, then the station door, a fine from the cash
on you and no guns. They only shoot at someone who points a gun or just fired one, or at heat 3.

**Online**: `wanted` goes to each player at 2 Hz (12 bytes: heat, in sight, cuffs, search ring), `heat_changed` is an event on the host. Patrol cars,
officers and lights travel like every other car and person (person numbers 0x1000000 to 0x2000000).

T in a patrol car works the lights and siren.

Tests: `book` (no world), `police_v0` (a carjacking with and without a witness, response time, arrest, escape, chase, guns, a guest with lag;
`-- only seen caught` runs parts). Pictures: `tools/shots/police.tscn`. Cost: 0.05 to 0.1 ms a frame, officers 0.3 at most.

**The State Patrol** (row `csp`): any agency row with a `post` has one car parked at that curb instead of a beat, here by the ramp up to Route 9.
It watches whoever comes from either side, pulls people over by its own `stops` (18 m/s is too fast, $90) and goes back to its curb
afterwards. It works the city's cases, and is only sent to one the city has no cars left for, from heat 2 and within `far` m.
Lost, it is replaced after `crew_back` s once nobody is near. A stand-in until agencies get units, radio and cases of their own.

Not here yet: plates (2.14), roadblocks, the inside of the station, uniforms of their own for the State Patrol.
