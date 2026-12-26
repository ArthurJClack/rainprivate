# Card games

`src/economy/cards.gd` (part `cards`: seats, money, who does what), `src/economy/poker.gd` (cards and what beats what),
`data/economy/cards.json` (every number). Drawn by `src/view/cards_view.gd` and `src/ui/cards_hud.gd`, faces of the cards by
`src/view/card_art.gd`. Test: `cards` (parts: `-- only hands where locals sits cheats gun saved guest`). Pictures:
`tools/shots/cards.tscn`.

## Where
- Every `card_table` that src/interiors/plan.gd or suite.gd stands in a room becomes a row of `row.tables`: `{at, sits, floor}`,
  with a way to each of its four chairs. At most four tables a house. So basements, back rooms and floors upstairs have games
  wherever a layout puts a table, in any city.
- `Cards.on(id, over, k, day)`: is there a game at table k that day? The same on every machine. Card rooms play nearly every
  day, bars most days, second tables less often. Waypoint lists the ones that are on (CARD GAMES TODAY).
- Those rooms are for staff otherwise. `lets_in` allows players up while a game runs and they weren't thrown out.

## The game
Hold'em with fixed bets: $10, $20 or $50 by how good the house is, twice that from the fourth card on. Two cards each, then
three, one and one on the table. E at an empty chair sits down, buying in costs 20 bets, standing up takes along what is left.

- **Locals** who are free that day sit down with 16 to 44 bets and leave after a while. They guess their odds by playing hands
  out in their head, a few per tick (`RUNS`, `ENOUGH`), trust them less the more was raised, and compare with what it costs.
- **Bluffs and tells**: brave ones bluff more. Whoever isn't calm shows it: a hand at the neck, drumming fingers, another
  look at their cards. Each has their own, and now and then they do it for no reason.
- **Losing a lot in one hand** makes hotheads angry, and tempers.md does the rest.

## Cheating
FOLD, KEEP THE KING puts a card up the sleeve, SWAP IN THE KING brings it back in a later hand. Everybody looks somewhere:
`looks` says who watches our hands, and the HUD shows an eye when somebody does. Whoever is caught loses what they had on the
table, is not let in for three days, and the table remembers it (`cheating` in data/pop/deeds.json).

## Money on the table
It is real. A gun, a shot or a fight breaks the game up (`_break`): everybody is gone and the bills lie there for 150 s for
whoever takes them. Nobody plays there for 20 hours after. What a player has on the table is in the save as `owed`, and comes
back to them when the world stops or their line goes dead.

## Online
The host deals. `Cards._told` goes to everybody within 40 m and holds only what lies open; `_told_own` holds a hand and goes
to its player alone. Locals' cards are never sent before they are shown.
