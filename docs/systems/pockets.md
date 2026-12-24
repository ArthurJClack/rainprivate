# Other people's pockets (2.15)

Everybody carries a wallet, a phone and their own keys. Get right behind somebody, hold use, let go while the needle is on the green.
What comes out is real: that cash was theirs to spend, that ID has their name, those keys fit their car and their front door and nothing else.

- `data/pockets.json`: every number. How far, how fast, how wide the green is, what makes somebody pay attention, how soon each thing is missed.
- `src/crime/pockets.gd`, the part `pockets`. The host rules and the dial (`mine`) runs on the machine of whoever picks, so it feels the same with any
  lag; the host checks that its needle could have stood there. Wallet in the middle, keys on their left, phone on their right (`in_reach()`).
- `mind()`, 0 to 1, sets how wide the green is: calm people, people who talk, smoke or phone, a crowd, the dark and rain help. Being seen
  coming, a hand they felt today, a grudge don't. Every one that works makes the next a little easier.
- On the green: taken, and they don't know. Just past it: they feel something, turn round and stay wary for three hours. Further off: they have us by the
  wrist, shout, remember, call the police, and the brave hit. Bystanders who look at the right moment may see the hand.
- Somebody on the ground or with their hands up is only a matter of time, and everything comes out at once. With their hands up it is a robbery.
- **Wallet**: cash (`one.cash`), cards for the pawn shop (`burglary` swag), an ID. A photo on the ID makes an alias tier `photo` (identity.md) with a real name.
- **Phone**: worth money, and shows where they work, when, where they live and who they last talked to. Its messages come with 4.6.
- **Keys**: `security.give_key` for the car they own, `Body.latch` for their front door: a press unlocks it without a noise. A porter also has the
  keys of the cars parked outside; the note says which and where.
- **They notice** after some hours (a phone first), say so, and report it with what they can remember of whoever stood behind them. From then on cards and phone are worth
  a fifth, the ID is on a list (`told`) and six hours later their locks are changed, which makes the keys scrap. After 30 hours they carry new things.
- The stash key goes through what we have: look, put a photo on an ID, drop it, or give it back to its owner, who will like us for that.
- An arrest takes all of it away. Saved under `people.pockets`; pockets nobody touched take no space.

**Online**: `dip` (start, let go), `dip_me` (the dial), `dip_loot` (what one has), `dip_bare` (whose pockets are empty, for everybody), all reliable.

**Test**: `python tools/run_tests.py pickpocket` (parts: `-- only rules dial keys home missed caught valet papers back easy guest`). Pictures: `res://tools/shots/pockets.tscn`.

**Not yet**: messages and photos on a phone (4.6), players' own pockets, somebody picking ours, cards used at an ATM (2.20).
