# The car ferry

Two double-ended boats, Wigeon and Merganser, cross the lake between Lakeshore (end of East Cottonwood Street) and Greenvale (end of
Valley 7th Street). One leaves each side about every 226 s, they pass each other half way. Test `ferry`, pictures `ferry.tscn`.

| Where | What |
|---|---|
| `crossings` in `data/districts/<map>.json` | the line: names of the boats, the two streets it joins, where the shore ends and the span is hinged |
| `data/water/ferries.json` | the boat in numbers: size, decks, speed, waiting time, toll, how many cars at which hour |
| `_ferry_roads`, `_ferry_piers` in `src/bake/city.gd` | the road onto the pier, the pier, booth, shelter, towers, piles. The ground stays under it (`_land_row`). Written to `places.crossings` |
| `src/world/ferry.gd` | the timetable and the shape. Everything follows from the clock: `pose(k, tick)`, `due(end, tick)`, `lies(end, tick)`, `lowered` |
| `src/world/boats.gd` | the ferries are boats of the fleet after the water taxis (`Boats.lines`, `Boats.taxis()`), so whoever stands on one is carried |
| `src/traffic/crossing.gd` | host only: the line at the landing, driving aboard and off, lashing, the toll |
| `src/view/ferry_view.gd` | what one sees and hears of it, passengers and captain too |

- **The span** hangs clear of the water, comes down once the boat lies still, and its end follows the tide. Bars and a light say when to go.
- **Lashed.** A wheel doesn't know that the ground under it moves, so every car aboard is tied down when she leaves (link kind `FERRY` in
  `src/vehicles/towing/towing.gd`; `Towing.sails(r)`) and let go when the span is down again. A trailer stays behind its car. One can get
  out, go upstairs and get back in meanwhile. It costs $6 a car, on foot it's free.
- **Traffic** picks the ferry like any other street, unless its line is full. Cars wait at the bar, drive on in rows, are lashed, and
  drive on over there. A boat nobody looked at gets its cars when somebody comes near.
- **Online** only the clock and the lashings travel, so everybody sees the boat and what stands on it in the same place.
- **On the shore** behind each pier: a gravel lot, a food cart, a green with tables (`src/bake/landings.gd`, rows in `data/landings.json` by the
  name of the landing, measured from where the road leaves the ground).
- A new line: a row in `crossings`, and one in `data/landings.json` if its shore should not stay bare. Both streets have to end at the water, about in line with each other.
