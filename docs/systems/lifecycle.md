# What comes after

src/pop/lifecycle.gd, numbers in data/pop/lifecycle.json, tests: `lifecycle`. Pictures: `res://tools/shots/after.tscn`.

People who are hurt, arrested or killed are missing from the street for as long as that takes, and the city closes the gap
again without ever forgetting it happened. The host decides everything; clients hear the marks (who limps, who has an arm in
plaster) and the doors with a sign up (`&"lives"`). Who a newcomer is follows from the world's seed, the slot and the turn
(src/pop/folk.gd), so it is the same on every machine without a word.

## Hurt
- What somebody lost is counted from `combat.hit`. Once they have calmed down (`residents.calmed`) and it was more than a
  graze (`hurt.below`), they need the hospital.
- With a player near they go down on one knee and an ambulance is called: a job of src/traffic/works.gd (kind `medic`, car
  `lifeline`). The medic kneels beside them, and they walk to the back of it together. Nobody near: they are just gone.
- `residents.send_away(l, why, until)` takes somebody out of the street; the same person is back at `until`, with everything
  they remember. They come home with a limp, a cast or a bandage by where they were hit (`Mark`), for `hurt.marks` days.
- The dead are fetched the same way after somebody has come across them (`left.found`).

## The hospital
src/pop/ward.gd, numbers in data/pop/ward.json, test `ward`, pictures `res://tools/shots/ward.tscn`. MERCY POINT HOSPITAL (brand `mercy_point`) stands on
lots a map names; its room is a kit like any shop's (`hospital`, piece `ward_bed`), and it never closes (`all_night.always` in data/pop/templates.json).
- Whoever was sent to the hospital lies in a bed of the closest one while a player is near enough for its room to be there (`residents.lay`): still
  `away`, mode OUT, on their back (`SLEEP`). Nobody near: they are GONE again. At `back` they get up and walk out of the door (`residents._up`). Shot at,
  frightened or dragged out they are here again at once, and whoever dies there is dead for good.
- `ward.ill` more people lie there who are only ill, picked when somebody first looks.
- `lifecycle.taken(l, by)` says whose doing it was, saved in `people.ward`. That player within 5.5 m with their face showing is known again: they say
  so, and press the button 5 s later (a report of an assault, with what they see). Money (bribe) or a threat stops that; a mask means they never know.
- The desk (`ward.DESK`, by way of store_security.gd) heals for $25 and $2 a point (in fives), cash first, then the account. A bullet in the last 15
  minutes, or a wanted face, and they call the police (`bullet`).
- Players who go down get up outside the closest hospital (`combat.wakes`) with a bill of 6% of what is in the bank. A map without one: at its first spawn, as ever.
- src/view/ward_view.gd lays blankets over whoever lies in the beds, and the nearest monitor beeps. It looks for itself, nothing is sent.

## The jail
src/pop/jail.gd, numbers in data/pop/jail.json, test `jail`, pictures `res://tools/shots/jail.tscn`. HALLOWAY CITY JAIL (brand `city_jail`) is the lot
behind the city police's door (`3_3_e_0`), one on each map: a kit like any shop's (`jail`, piece `cell`), open day and night, tier high.
- A piece with `stand` is a cell: one block to bump into, `sleep` is its bunk, `stand` where its prisoner is on their feet (`beds[k].up`).
- `lifecycle.locked(l, what)` says what somebody was arrested for (`swing`, `weapon`, `killing`), saved in `people.jail.in`. Up to `held` more sit there for less (`petty`).
  `residents.lay(l, door, k, up)` puts them there while somebody is near; more prisoners than cells just aren't seen.
- Talking to them (E, or T): first what they did, then what bail is. Whoever one talked to last is the one the desk lets out (`What.JAIL`, by way of
  store_security.gd), cash first, then the account. There is no bail for a killing.
- They come out in front of the bars, walk off and remember it (deed `bailed`). The honest ones (`owes`) pay it back with a bit on top within two days.
- The keys hang behind the desk: with the clerk gone or their hands up (holdup.gd) one can take them, once, and open cells with them until one is `out.far` away,
  down or arrested. Whoever comes out runs (`residents._flee`) and is wanted for what they did (`lifecycle.offences`), the police hear of a `breakout` and look for whoever
  was seen doing it. Those without bail always pay (`out.pays`), the rest if they are honest.
- src/view/jail_view.gd draws the doors in the bars and swings one when the host opens that cell (`jail.opened`, `beds[k].door`: its hinge and its other side).
- Residents who like a player (`writes`) send one text from their cell.
- `police.searched(id, guns, level)`: the guns an arrest takes wait at the desk for `things.keeps` days, for a fee, unless the case was `things.level` or worse.
  What there is no free slot for stays there. Players come out at that door anyway.
- A face the police look for is placed after `known` seconds in view of the desk: radio word `visitor`.

## Arrested
- Whoever starts a fight (`tempers.rung`), draws a gun or kills somebody is wanted. An officer on foot near them has them
  put their hands up and takes them away; nobody near, there may be a knock on the door hours later (`jail.caught`).
- Hitting back is no offense.

## Dead
- For good. Friends remember the loss for days and talk about it; if one of them saw who did it, the others hear it too.
- The next morning there are candles, flowers, a picture and a name by the nearest wall (persist kind `memorial`, drawn by
  src/view/memorial_view.gd), and in the evening the friends who can meet there (`Days.Act.VIGIL`, `residents.summon`). Several dead in one place
  share one.
- Those many people knew, those behind a counter and officers are in the news: `Events.passed_away`, read by Puddle.
- The door they worked at has a HELP WANTED sign until somebody has the job.
- Somebody new comes after two days, never all at once (`dead.rate`), and sooner while a neighborhood (700 m squares) has
  less than 85% of its people. One in four is family of whoever was there: the same last name.
- A police force that lost officers has a car less out for every two of them, for three days, and never less than half
  (`Force.thin`).
- The people of the story can't be killed (src/story/cast.gd), so nobody has to take over from them.

## Visitors
- Slots after the locals (`folk.locals` on) are people from out of town: they live at the hotel, have no job and go about all
  day. On a normal day there are 5% of them, and one more for every local who is missing, so the streets don't empty.
- They change every morning, and nothing about them is kept. As soon as a player talks to one, hurts one or picks a pocket
  they live here (`stay()`, saved in `people.stayed`): the same person tomorrow, with a room and what they remember.
- Nobody appears within 130 m of a player: they start at home, behind a door (`residents._appear`).

## Not in yet
Nobody visits anybody in the hospital or the jail, and a visitor who stayed doesn't look for a job.
