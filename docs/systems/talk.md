# Talk, threats and guns in public

On top of docs/systems/minds.md (E in front of somebody), tempers.md (who gets angry) and police.md. `src/pop/social.gd` (part `social`),
`src/combat/intent.gd` (part `intent`), `src/items/gunrack.gd` (part `rack`). Numbers and words: `data/pop/talk.json`, `data/combat/intent.json`.

**Four things to say to anyone.** Hold T, look at somebody within 14 m, press 1 to 4: GREET, TAUNT, CALM, PROVOKE. It works in the middle of a fight and with
a gun up. The choice goes to the host (`social`, a reliable call from clients), the host picks the answer from `calm`, `brave`, `social` and what they think of you.
- Taunt: laughs, shrugs, is hurt and walks round you, or bites (`tempers.provoke`).
- Provoke: a hothead swings first; a calm one doesn't; a timid one runs. Somebody in a fight with somebody else may turn to you.
- Calm: each try adds up (`Soothed.got`) until it is enough for what is going on: angry 0.3, fists 0.62, guns 0.8. A gun in your hand, a mask, or having hit
  them first makes it count less, trying again at once hardly counts, and with the gun pointed at them it does nothing. The very short-tempered get worse the
  first time. When one of two who fight settles, so does the other. Also takes the fear off somebody who runs, and makes somebody held up hang up the phone.
- Officers: greet is fine, three taunts or two provocations in a minute are `disorder`. A calm word drops a small case once per game day and agency; with a bigger
  one, standing still with empty hands, it stops them shooting.

**Who started it.** `social.judge` renames what witnesses and officers see (`minds.judge`): `fight` (they swung first), `brawl` (they did, because you asked for it),
`self_defense` (they had a gun on you), `wounding` (a bullet in an arm or a leg). Rows in `data/pop/deeds.json`, so memory, calls, levels and Puddle follow.

**What a shot is for** (`intent.gd`), for residents who fight and officers:
- Leg: down for 4 to 11 s, and most have had enough. Arm: the gun is on the ground.
- Every bullet within 1.8 m adds pressure, it fades by itself. `pinned` ducks and doesn't shoot; `routed` drops the gun and runs. Whoever is pinned with a gun on
  them and not very brave, or badly hurt, puts their hands up until it points elsewhere for 5 s. Officers go down too, and fall back when it gets worse.
- A shot that isn't aimed at anyone, within 16 m of people with their fists up, ends it for most.
- `strays.nerve` is the hook: every led body's command goes through it. Those with a job (guards, clerks) only duck.

**A gun that shows.** Pistols have a length now (`cm`): a t-shirt hides none, a hoodie the small one. Both long guns show on the back, a pistol as a grip at the
hip (`Players.guns_of`, 16 bits in `looks()`). Everyone who notices a long gun (`minds.carried`) makes the street more nervous; those who aren't brave go round
(`residents.detour`). Past the limit of that part of town (`carry.calls`: 2.5 on the campus, 9 in Greenvale) somebody calls it in.
Officers mind it at heat 0: `long_gun`, level 1. They walk up, stand still for them: the first time a warning, the second time that day they keep it.
Out of sight before they get there (a duster, the trunk) and it is over. `checks` lists the other small things that end in a word or a ticket, not an arrest.

**The trunk rack.** Six long guns or pistols in the trunk of a car of your own: E at the trunk with one in the hands, or with empty hands. `Row.life.rack`.

Cost: under 0.01 ms a tick. Test: `talk` (parts words calm fight first warn limbs pin carry stop trunk guest). Pictures: `tools/shots/talk.tscn`.

Not here yet: no pad button for T, throwables, a gun shop with lockers (the safehouse locker does that), players have no pressure of their own, a wounded
resident isn't treated by others.
