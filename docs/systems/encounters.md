# Random encounters

Every few minutes something happens near a player who has nothing else going on: a mugging, a snatched bag, a wallet on the
ground, somebody who wants their money, somebody who collapsed, a beggar with a tip, three cups and a pea, a laptop out of a
coat (or a brick), a drunk, somebody who has to get to the hospital right now.

Code: `src/encounters/encounters.gd` (part `encounters` of the district). What can happen: `data/encounters/scenes.json`.
Test: `encounters` (`-- only rows finds mugging ... lift guest`). Pictures: `tools/shots/encounters.tscn`.

## When and where
- Each player has a countdown (`every`, s; `first` after they join). Then: no police after them, not in the first hour, not
  indoors, near a sidewalk, no other scene within 90 m, three at most.
- A row must fit: hours, on foot or not, cash on them, and not one of the last five (`Game.state.people.encounters.last`).
- The place is any stretch of sidewalk 24 to 56 m away that no player can see, rather ahead of them than behind
  (`_somewhere`). Nothing is tied to a spot on a map, so new streets need no work.
- The people are residents and visitors whose age and traits fit the role, fetched from somewhere nobody sees them. They wait
  until somebody is `wake` m close, and go home if nobody comes within 70 s.
- `RAINSHADOW_STILL=1` (all tests): none by themselves. `encounters.start(id, peer)` begins one, `auto = false` stops the rest.

## A row
`cast`: role -> who can play it. `beats`: `start` first; each has `do` (effects), `say`, `set` (what each does from then on),
`offers` (answers on buttons 1 to 4 for whoever stands beside that role) and `on` (event -> next beat, or a weighted list).
`always` is `on` for every beat that says nothing else about that event. The words are listed in `_schema`; a new row made of
them needs no code. The test follows every arrow of every row and checks that the button texts are short enough.

Adding a word: a verb goes into `_mind`, an effect into `_do`, an event is a call of `_happens`; and into the lists in the test.

## How it hangs together
- Everybody in one is a led body of `src/pop/strays.gd`, `minds.busy` and `residents.steady`, so nothing else moves them.
  Fights are those of `src/pop/tempers.gd`. When it ends they walk on with their day.
- Guns: aiming at somebody or shooting past them is `scared` (`src/combat/intent.gd`). Hold T works on them: `social.scene`.
- `social.heroes`: hitting whoever is robbing somebody is `rescue`, no crime; shooting them is `self_defense`, which people do
  call about. The robber is arrested if the police get there (`lifecycle.offend`).
- Money that falls is a `money` thing of `src/core/persist.gd`; others can be faster. Who gets it back remembers (`favor`),
  and so does who doesn't (`kept`).
- A passenger is `Row.mate`, and the resident is `away` ("riding") meanwhile. `lifecycle.sick(l)` has somebody wait for an
  ambulance without a fight.

## Online
The host plays them. `enc` [n, row, beat, {role: person}, purse, where the money lies, car, who rides] goes to everybody per
beat, [n] when it is over; clients read the texts from the same rows. `enc_do` [n, beat, answer] comes back and is checked for
distance and money. `enc_note` and `enc_goal` (a mark on the map) go to one player.
