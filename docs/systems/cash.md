# Money you can lose

`src/economy/cash.gd` (part `cash`), numbers in `data/economy/cash.json`, looks in `src/view/atm_view.gd`. Pockets are
`wallet.gd`, the bank `bank.gd`, a crew's account `crew.gd`. Test: `cash`. Pictures: `tools/shots/cash.tscn`.

- **Pockets** hold $6,000. What is more goes into the bag on your back, or into a sack at your feet (`_spill`). Out of a bag
  comes only what fits.
- **Busted**: the fine, then all the cash on you and everything you stole is evidence. What is in the bank or a stash stays.
- **Dead** (LIGHTS OUT on screen, src/ui/busted.gd): money and stolen things lie where you fell for five minutes (`left`, kind `money`), for whoever comes first:
  another player, or a resident who is less honest than `lost.steals`, and then it is in *their* pocket. In deep water it is gone.
- **Cash machines** stand beside every bank branch and some shops, hotels and bars. Where follows from the map: nothing is
  saved or sent. $800 out and $4,000 in a day per account, $3 fee anywhere but at a branch, and a machine can run empty. One
  person at a time. The menu is a board like the ones at a gas station (`board`, keys 1 to 5).
- **The bank remembers** the last 24 visits: when, where, how much, and what the camera saw (`Bank.account(peer).uses`). Once a
  case is at level 3 and knows a face, somebody asks for that after 75 s (`_pull`): they learn what you wore last, and a
  report about a lot of cash makes every agency hear of the case. From then on using the card brings them (`_card`).
- **Hot goods** have a word from `hot` in their name. Pawn shops don't touch them and say who might. `is_fence(room)`: some pawn
  shops and laundries have somebody in the back who pays half, less for each step of heat. Marked bills (45 % of what is in a
  time-lock safe) can't be spent, a fence takes them at 65 %.
- **Washing it** (`src/economy/washers.gd`, part `washers`, `data/economy/washers.json`, `src/view/washers_view.gd`; test
  `washers`, pictures `tools/shots/washers.tscn`). Every machine in a laundry is one (`row.drums` in the room's plan, from
  pieces with `drum`). Some do other people's wash, the same ones for everybody. A free one takes, for $3:
  - up to $2,000 of stained bills (jewelers.md): after 45 s 55 % is clean, a quarter still red, the rest pulp. Honest people who
    see it go in know what it is;
  - the jacket: dirt and blood come out, dye leaves a shade.
  Whoever opens it takes it, and after three minutes the clerk clears it out.
- **Books**: a laundry with somebody in the back doesn't pay for marked bills, it puts them through its books: 85 % (3 % less
  per step of heat) comes into the account in eight parts, one per game hour while the shop is open. A pawn shop pays 65 % on the
  spot. When the police read the account (`_pull`), what is still to come is frozen. Saved in `Game.state.stores.books`.
- **Crew account**: in the Cedar app. Anybody puts in, $500 a day out without asking, more needs somebody else's yes. By
  character, in `Game.state.people.crews`, so it doesn't matter who hosts.
- **A stake**: a job from $700 up wants 12 % down, said before you take it. It comes back with the pay, and is gone with the job.

`bank_pulled` is posted when the police read an account.

Shops of one's own to launder with: firms.md. Not in yet: skimming or ripping out a machine. The truck that fills them: rounds.md.
