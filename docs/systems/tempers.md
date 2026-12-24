# Tempers

What makes residents angry and what they do then. On top of docs/systems/minds.md. Host only; everyone else sees it through `Game.people`.
Rules in `src/pop/tempers.gd`, every number in `data/pop/tempers.json`, words in `data/pop/lines.json`.

**The ladder**: glare, shout, shove, swing, weapon. Bumping into somebody, running into them, calling them names, threatening or hitting them adds anger,
more for a short temper (1 - `calm`). They climb one rung at a time, and never further than they dare (`brave`); the last one takes a gun (`armed` in
`templates.json`, 7 of 100). It cools by itself, fast once you walk away, and a greeting takes a good part off.

**Fights** are a body from `src/pop/strays.gd`, led by `_lead()`: fists at arm's length, until one is down, hurt enough, too far off, or 24 s are over. Friends
who stand there join in. What they do to players is halved (`soft`). At most six at once.

**A crime in front of them** (`Events.crime_seen`), instead of running:
- Brave and armed: draws, a word first, shoots only at whoever keeps a gun up, and lets go of whoever puts it away.
- Brave and unarmed, against somebody without a gun: runs after them and brings them down.
- Social and calm, from 8 m off: films. After 3 s of a steady view the video shows everything they wear, face included if it is bare
  (`Events.crime_filmed`). It goes on Puddle and to the police. Going near with a gun ends it.
- Everyone else runs or calls, as before. `residents.steady` is who doesn't run for now.

**Panic**: whoever runs makes those they pass run, three times over at most. The most timid cower first, then run.

**Fallings-out**: two hotheads passing each other near a player get into it, every couple of minutes.

**Gossip**: every 80 s each resident who knows something bad may tell a friend, in person or on the phone. The friend gets a record without the face, a good
half as sure (`hops`, `from`), and passes it on once more. Someone who only heard about you stares, or runs if they are timid, but doesn't call the police.

**Cost**: 0.01 ms a tick, 0.07 at most.

Test: `tempers` (parts ladder fists armed crime panic gossip spat). Picture: `minds_tempers` in `tools/shots/minds.tscn`.

Not here yet: knives and bottles, going into somebody's shop to hide, players shoving back.
