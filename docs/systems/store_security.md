# Store security (2.19)

Every shop can be robbed, loud or quiet. How hard that is follows from what it sells, where it stands and who owns it.

- `data/crime/store_security.json` has all the numbers, its `_schema` says what they mean. `src/crime/store_rules.gd` works out from them and a shop's id: its tier
  (low, medium, high), whether it has an alarm or a recorder, its code this week, what is in the safe by now, the day of its bank run. Static and without the Game, so
  the baker, the plans of the rooms and the host all come to the same answer.
- `src/crime/store_security.gd` is the part `vault` of the district, host only for the rules. It has a `Place` for each of `holdup.stores`.

| | low | medium | high |
|---|---|---|---|
| back door | 1 pin | 2 pins | 3 pins |
| camera | half of them, recorder in the back | recorder in the back | dome, pictures go to the cloud |
| alarm | some, a siren | siren, 3 digits | silent, 4 digits, somebody is called after 60 to 90 s |
| safe | lockbox: pry it | drop safe: 3 numbers | time lock: 4 numbers, then 2 minutes, then it stays open for one |
| people | a clerk | a clerk | a guard inside the door |

## Quiet
1. **Case it** while it is open. Looking at a camera, the panel, the safe, the back door or the wires for a moment writes them down in the Jotter, an app on the phone.
2. **The back door**: hold the button, let go on the green, once per pin (`Body.pins`, `_dials`). Or the keys of somebody who works there (docs/systems/pockets.md).
3. **The alarm**: a switch, or a code: read off their fingers as they open or lock up, on the phone of somebody who works there, or given away at gunpoint. Or cut the box
   beside the back door: then nothing is counted and nothing gets to the cloud, but an alarm company notices a dead line after four minutes.
4. **The recorder**: clear it. What a cloud camera has seen is gone for good, so cut its line or unplug it before it sees you.
5. **The safe**: the dial (the same needle), a drill (loud, jams, can be left running), or a charge (a wall of noise, and part of the money burns).

The safe one sees: the baked room holds a hollow shell, and `vault_view.gd` puts the door on it within 16 m (parts in data/interiors/safe.json: `door`, `full`, `none`, `soot`).
It swings open once the safe is, shows money or a bare shelf, and soot after a charge.

What is left behind (`Place.trace`: till, safe, shelf, wires, search) is found shortly after they open up again. Then the police hear of a burglary, with whatever the
tape shows. A clean quiet job leaves them with nothing to go by.

## Loud
docs/systems/holdup.md, and while one player keeps the clerk busy another can work the safe. A guard tells people to put a gun away, and draws their own if it stays out.

## While it is open
Customers can take things off the shelves (`basket`), and pay for them, or not. Whoever saw it says so at the door, shouts, calls or comes running. A gate beeps in shops
with tags. The back is for staff.

## Back doors
In the hills the alley lies up to a storey over or under the street. `Buildings._hall_of` puts the door where the paving is, `Plan.passage` builds stairs in the hall behind it, and
`Room.floor_at(z)` / `Room.spot([x, z])` know how high the floor is there. `Room.back` = [x, from z, to z, how far up the door is].

**Online**: `vault` (one shop's state) goes out when it changes; `vault_know`, `vault_has` and the dial only to who they are about. The host judges the needle. State is in `stores.vaults`.

**Test**: `python tools/run_tests.py store` (parts: `-- only rules quiet tape watched loud looks code shelves guard guest`). Pictures: `res://tools/shots/heist.tscn`.

Glass cases and what lies in them: docs/systems/jewelers.md.

## The manager's own safe
`src/crime/strongbox.gd` (part `strongbox`), `src/view/strongbox_view.gd`, `data/crime/strongbox.json`. Test: `strongbox` (parts: `-- only where feel note told
drill books again guest`). Pictures: `res://tools/shots/strongbox.tscn`.

- **Where**: the piece `picture` in the rooms `office` and `boss` (data/interiors/kits.json) becomes a `stash` among the loot of the plan, one a house, so any shop with
  an office upstairs, in the basement or behind the back room has one. Behind one picture in five there is only a wall.
- **The numbers**: on a note in one of the desks or cabinets of the house (search them at night), out of the mouth of whoever works at a desk up there (E, threaten), or by
  feel: three numbers with the needle of the other safes. They stay in the Jotter. A drill needs 16 s and is heard. No wires, no time lock.
- **What is in it**: money that is in nobody's books, up to two things for a fence or pawn shop, and sometimes their other books. It follows from the address and how often it
  was filled again, so the network only hears what changed. What pockets don't hold stays in there.
- **Their other books**: nobody calls the police about a safe with those in it. Instead the manager writes after 9 to 20 hours and pays four times, every other day.
- After six days it hangs there as before, filled, with new numbers.

**Not yet**: shops that are open all night (nobody covers 24 hours), an alarm in the corner store.

## The counting room over a bar
`src/crime/counting.gd` (part `counting`), `src/view/counting_view.gd`, `data/crime/counting.json`. Test: `counting` (parts: `-- only where hours rounds warned bang pay
gun guest`). Pictures: `res://tools/shots/counting.tscn`.

- **Where**: the room `count` on the top floor of bars with three floors. `watched` in data/interiors/kits.json makes src/interiors/suite.gd look for a spot inside its
  door: `row.watch` = {at, face, way, head}, `way[head]` is the top of the stairs.
- **The money** lies on the table while they are open, more of it every hour (`counting.pile(p)`, host; `counting.money(room)`, any machine). Whoever takes it takes tonight's.
  What nobody took stays there for the night, as before. The heap is a model of its own in five sizes, `count_money`.
- **Who minds it**: somebody without a job who has the nerve, hired for the evening (`Residents.mind`, the place `HEAVY`). Every 38 to 66 s they go and look down the stairs.
- **Past them**: be quick while they are at the stairs. A shot or something that breaks gets them there as well. Money for them ($60 to $300) buys 75 s, unless they are honest.
  With a gun in their face they put their hands up. Whoever they find is told once and has 5 s; hands on the money, and there is no first word.
- **Afterwards**: nobody calls the police about that money. Back at an empty table they know, and look for the thief for a minute and a half. Whoever is still up there did it.

## Shops that remember a thief

`src/crime/board.gd` (part `board`), numbers in `data/crime/board.json`, the pictures in `src/view/board_view.gd`.

A witness forgets, goes home or dies. A shop keeps a picture by the till, so whoever works there tomorrow knows too.

- **What puts one up:** shoplifting that the staff saw, or that only the camera has if it was worth more than `taped`
  ($80, data/crime/store_security.json; the note says so), a burglary they find on their tape, and a robbery. What stands in it is what
  could be made out: `desc` from `Senses.made_out`, the same thing a police report has.
- **When:** after `up` game seconds (15 min), and after `chain` (3 h) in every other shop of the same name and trade. The same thief again
  is one picture with a longer bill. It fades like a memory does (`days` in data/pop/deeds.json).
- **What the staff does:** they compare with `Memory.recognizes`: a face up close, or four details that fit and none that doesn't. A friend
  in the same clothes gets the same welcome. For shoplifting they say so, and one can **settle** at the register for `fine` times the
  worth, everywhere in the chain, or leave within `patience` seconds; after that it is trespassing. For worse nobody says a word: they
  are friendlier than usual, and `button` seconds later the police know who stands there.
- **Ways off it:** settle, wait, other clothes and a covered face, take the picture down (E; they mind if they see it), or get arrested:
  who did their time starts over. One's own shops never do this.
- **On the wire:** `shown` (number of the shop -> what each picture looks like, five numbers) goes to everybody, `owe` only to who owes.

Test: `board` (`list thief settle leave worse other down freed guest`). Pictures: `board.tscn`. There is no face in them, only squares.
