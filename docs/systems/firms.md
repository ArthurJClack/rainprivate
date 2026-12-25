# Shops of one's own

`src/economy/firms.gd` (part `firms`), numbers and words in `data/economy/firms.json`, pages in
`src/phone/apps/swapline/shops.gd`. Test: `firms`. Pictures: `tools/shots/firms.tscn`.

- **For sale** is about a quarter of the ordinary shops, bars, diners and hotels. Which and for how much follows from the address
  (`firms.for_sale(p)`, `Firms.price(p)`), so nothing is saved or sent for those. A paper in the window says so
  (`firms.paper(door)`, drawn by `shop_signs.gd`), and Swapline, tab Shops, has the closest ones.
- **Buying**: in the shop, while somebody is behind the counter, with money in the bank. Three per character at most. One gets the
  keys to both doors (`firms.leaves(peer)` in `pockets.gd`), no alarm goes off (friends may come along), nobody shows one out of the
  back room, and what is on the shelves is one's own (it comes off the day's takings).
- **A day**: it earns while it is open, by the hour, and at closing time that goes into the account. Nobody has to come by for it.
  A clerk who is dead or in the hospital opens nothing: no takings until somebody has the job.
- **Books**: at one's own counter marked bills go in, as many a day as that kind of shop could have earned (`books`), and come out
  with the day's takings, less 8 %. A laundry or a bar hides more than it makes. When the police read the account (`bank_pulled`)
  and there is such money in the books, all of it is gone and the shop earns nothing for a day.
- **Robbed** (`shop_robbed` from `holdup.gd` and `store_security.gd`, sum 0 = it has only begun): the owner's phone says so at once
  and leads there. The day's money is gone. Insurance pays 85 % back, once, and never for one's own gun in one's own shop.
- **What the staff asks**: every day or two whoever works there has a question with two answers (`asks`). It comes as a notification
  and waits on the shop's page. Without an answer they decide after a day. A new one is a row.
- **What one can do**: posters, doing it up, insurance (`ups`).
- **A sign** (`firms.write`, `paint`): the owner's own words over the door, in one of nine letterings and seven colors (`sign`), on every machine (`firms.signs`) and
  in Waypoint. src/view/own_signs.gd hangs it in front of the old one, which is part of the baked house. The little signs over the sidewalk stay.
- **Partners** (`share`, `part`): up to three other players get the keys and an equal share of whatever it brings, can answer the staff and use the books. Selling, the sign
  and who is in are the owner's.
- **Selling** gives 80 % back, and half of what doing it up cost. After 60 real days without its owner a shop is sold for them.

`Game.state.stores.firms[map][place id]` has them. Everybody knows what is taken and by whom (`taken`), the owner alone knows how it
is doing (`mine`): message `firms`. `vault.owned(b, p)` is the question anybody else asks. Our own are on the maps (mark `shop`,
yellow while somebody there wants an answer).

Not in yet: hiring by hand, other players' raids on the books.
