# The armored truck

`src/economy/rounds.gd` (part `rounds`), numbers in `data/economy/rounds.json`, drill, fuse and open doors in
`src/view/vault_view.gd`, the truck is `bulwark` in `data/cars.json` (`shape.armor`). Test: `rounds`. Pictures:
`tools/shots/rounds.tscn` (`van_*.png`).

- **The round**: from 8 to 18, every 3 to 5 real minutes, a truck comes to a cash machine 50 to 150 m from a player. It is a
  job of `src/traffic/works.gd` (kind `cash`, `call_cash`): the guard takes a bag out of the back, fills the machine
  (`Atm.spent = 0`) and drives on. Nobody near: the machine is just full again.
- **The guard** has a pistol and says so when somebody comes too close. A gun pointed at them, a shot near by, hands on the
  truck: the police know (`police.alarm("armored", ...)`), and they shout and shoot, or put their hands up. That depends on who
  it is, on how close, and on how many guns there are (`guard.gives`, `two`, `close`). Hurt badly, most give up. What they
  carried ($3,800) lies where they stood. `Person.tough` keeps works.gd from ending their job over a shot, and
  `src/combat/intent.gd` makes them duck.
- **The back** holds three sacks, $2,600 to $5,400 each, 45 % marked, and sometimes a dye pack (jewelers.md). `Row.life.seal` is SHUT, OPEN or BLOWN; while it is shut
  `loads.near()` leaves the car alone. Ways in, at the rear doors:
  - the guard's keys, from one who is down or has their hands up: silent, but a time lock takes 40 s;
  - a drill: 32 s, loud, sticks now and then;
  - a charge: 7 s, a bang, and a third to two thirds of the money burns. With both, 1 is the charge.
- **Driving off with it** works too. A box under the floor tells the police where it is every 9 s, for four minutes or until
  the back is open.
- After one was robbed there is none for a day. `van_robbed` is posted when the back opens.

What is being done to a truck (`state`) and where keys lie (`keys_at`) goes to every machine as `van`, small and whole.

Not in yet: a second guard, taking a job as a guard.
