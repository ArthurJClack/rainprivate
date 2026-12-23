# What people notice, remember and say

On top of docs/systems/residents.md. The host works all of it out; others see where people look, what they do with their hands and what they say.

**Senses** (`src/pop/senses.gd`): numbers only. How much detail someone shows goes by distance, light (day, or a street lamp near them), rain, how low they
are and whether the witness looks that way. Each thing about a person takes its own amount: a jacket shows at 70 m, a face at 13. `minds.rain` is 0 until
there is weather (1.15), `minds.night` follows the sky.

**Deeds** (`data/pop/deeds.json`): shots, carjacking, assault, hit and run, a kicked gate, a killing, a threat, a gun in the hand. `minds.deed(what, by, at)`
is the only way in. Whoever hears it turns round and then looks; a quiet thing is only seen by who was looking. Shooting on Pier 42 is fine.

**Memory** (`src/pop/memory.gd`, saved in `Game.state.people.minds`): at most 14 records a person: what, who, what could be seen of them, the car, how sure.
They fade over the days of their row, the details first. Someone counts as known by their face, or by jacket, build and enough else that all fits. Players are
kept by character (their name until there are accounts, 1.22), so a friend who wasn't there is a stranger. What people wear, in words: `src/clothing/outfit.gd`.

**What they do** (`src/pop/minds.gd`)
- A gun pointed at them within 12 m: hands up for as long as it points at them, then they run. The bravest don't care.
- Up to two honest witnesses call the police once they are safe, standing still for 8 s with the phone. A gun, a threat or money stops them.
- Someone who knows you did something bad runs when they see you, for days. Someone who likes you waves.
- Talking: E in front of someone, then 1 to 5 or the d-pad: chat, ask the way, insult, threaten, bribe. Answers go by traits, by what they think of you
  and by what they know. Gossip is real: it is a record of theirs, told by `src/pop/talk.gd` with lines from `data/pop/lines.json`.
- Bribes come out of the cash on you (`src/economy/wallet.gd`, $240 to start with). There is no way to earn any yet (1.12).

**Events** for the police (1.11): `crime_seen` once per witness, `crime_reported` when a call got through. `desc`, `car` and `sure` are what that witness knows;
`by` is for bookkeeping and must not be used to find anyone.

**Cost**: 0.03 ms a frame, 0.5 at most when a shot turns a street of heads. At most 6 looks past walls a tick.

Tests: `memory` (no world), `minds` (the real game, then a guest with 150 ms and 2% loss). Pictures: `tools/shots/minds.tscn`.

Not here yet: voices (they talk in text), people fighting back, gossip that travels from one to the next, drivers as witnesses, a partial plate (cars
have no plates yet, 2.14).
