# Other people's boats and the Coastal Patrol

Everybody on the water who isn't a player. Boats themselves: [skiffs.md](skiffs.md), the sea: [water.md](water.md), the police
as a whole: [police.md](police.md).

## Skippers: src/vehicles/boat/skipper.gd
A `pilot` of a row in cars.gd, like the drivers in the streets. Give it `to`, `speed` and `reach`, or a `prey` to get alongside of.
It steers, slows down in time, keeps to one side of whatever land is in the way and gives way to everybody in `others`: head on
both go to starboard, otherwise it passes behind. `Skipper.wet(x, z)` = a place for a boat: west of the docks, inside the map, deep enough.
`line` = a rope over to the prey: two boats lie side by side whatever the sea does.

## Other people: src/traffic/afloat.gd, data/water/boaters.json
Up to 6 boats around whoever is at the water, fewer at night and when it is rough. They cross the bay, fish, row or go round for
fun. They come into being 290 to 470 m away, are gone at 640 m, and never in the save. Whoever lies still has rods out
(src/view/rods.gd), which every machine works out for itself.
Shots and explosions make them run, and those with an engine have a radio too: that is a call to the police. They complain about
being rammed or passed too close, jump when the boat sinks, and can be pulled out of it. Then the boat is ours, and saved.
A new kind = a row in `kinds`.

## The Cascara Coastal Patrol: src/police/flotilla.gd
The last row of data/police/agencies.json, `afloat: true`: its turf is all open water (`Agencies.whose`), its cars are boats, two officers
each who stay aboard. One on the waterfront, two in the city (one at night). Further than 520 m from everybody a patrol boat is only a
place that moves.
- **Rounds**: from place to place, now and then over to whoever is out there. Radar shows them a boat at 240 m, day and night,
  but not who is in it.
- **Stops**: too fast near the docks, no lights in the dark, crates in an open boat, a number on file, dye, a mask, a description, or a
  routine check. A loudhailer first, 17 s to slow down, then alongside, and the questions of a traffic stop with words for the
  sea (`_sea` in data/police/window.json and lines.json).
- **Chases**: alongside, from heat 3 on they lean on the boat and shoot. The Shearwater does 29 m/s: a Kittiwake doesn't get away from it, a Nocturne does.
  A boat that has stopped, or a swimmer, is caught without anybody leaving their boat.
- **Cases in the water** (src/smuggling/overboard.gd): what goes over the side while they can see it is a crime of its own: no more
  questions, a chase, and they stop to hook the case out if nothing better is ahead. Unseen, nobody knows whose it was.
- **Fish**: more than the day's six and they want a look (`catch`), keep them all and write a ticket.
- **Ashore**: they wait off the docks and tell the city, whose cars never follow anybody into the water.
- Their boat can be taken. They mind.

## Tests
`afloat` (its parts are listed on top; three lanes of a few parts each are quicker than all in a row). Pictures: `afloat.tscn`.

## Not yet
Moorings of their own, boats that tow others.
