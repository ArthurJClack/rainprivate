# The sea

`src/world/sea.gd` says where the water stands, `data/water/sea.json` how it behaves. Nothing about it is sent or saved:
everybody works it out from the same clock and the same wind, so a crate floats at the same height on every machine.
`src/view/sea_view.gd` draws it from the same numbers. Ponds and creeks still use `water.gdshader`.

## How high
`Sea.height(x, z)`, world meters, under 2 us. `Sea.normal`, `Sea.ground` (the bed, every 8 m, baked as `sea.bin`),
`Sea.current`. For whoever does not need the waves there is `Sea.level`.

- **Tide:** four cosines (`tide`: m, hours, phase). The strongest comes round in 12.4 h, and the others make one high tide higher than the
  next. `wet_line` is how high it was lately: below it stone and planks are dark (`tide.gdshaderinc`), further down green.
- **Waves:** six bands (`bands`: m long, m high, the wind they need, how far they turn from it). Weather sets the wind, and so the waves.
  They are smaller behind the breakwater (`maps.calm`) and in shallow water. A wave only goes up and down, not to and fro as a real
  Gerstner wave does. That way the height at a point is one sum, with no search, and picture and physics agree. The two shortest bands (15 cm at most) are only seen (`felt`).
- **Currents:** the stream runs with the tide, `streams` are boxes where it is stronger.

## What it does
- **People** swim with it (docs/systems/player.md), drift, run out of breath under water and drown: 11 health a second.
- **Things:** `src/world/afloat.gd` pushes a body up at its corners. `floats` in `data/props.json` is how much of a prop sticks out;
  without it, wood and plastic float and metal sinks.
- **Cars:** `src/vehicles/flood.gd`. One floats for about half a minute while it fills, nose first, then it sinks. The engine
  dies when the water reaches it. Tow trucks take sunk ones away.
- **Docks:** `src/world/docks.gd`, rows in `places.json`. The deck goes up and down, the gangway gets steeper.
- **Moored boats:** `src/world/moored.gd`, rows in `data/water/moored.json`: at the piers and on the beach, drawn by `src/view/moored_view.gd`. Each rides on the
  height of the water under its ends, a big one slower. One can climb aboard; these go nowhere. The same file says what stands on a floating dock and
  what the sea left on the beach.
- **Water taxis:** `src/world/boats.gd`, numbers in `data/water/taxis.json`. Two boats call at three docks (z = -570, 70, 576), all day and night,
  free. `Boats.pose(k, tick)` is where boat k is at any tick, so nothing is sent and nothing saved. They have two bows and never turn round.
  All slots of the timetable are equally long: that is what keeps two boats from meeting at one dock.
  - The deck is a static body put somewhere else every step, and `_carry` takes along whoever is on it: `Body.aboard`, `velocity` against
    the deck, `Body.speed()` over the ground (that is what goes to `Game.people`). A snapshot of somebody on board holds their place on the
    boat, else host and client would correct each other all the way. `constant_linear_velocity` takes loose things along.
  - Others are seen a moment late, the boat isn't. `Boats.deck_at(p, tick)` finds where on the deck they stood; used to draw them
    (`people.gd`) and to judge shots (`targets.gd`).
  - View: `boats_view.gd`. At night two lamps light the cabin and two the decks (`_lamps`). Who steers and who sits in the locked cabin is only a picture; bullets stop at its walls. The foam behind comes
    from the timetable too. The boards on the quay say when the next one comes, the map shows docks and boats.
- **The cove** beside the ferry pier has a beach that is only there at low water, with stairs down.
- Bullets stop at the water.

## The picture
- `sea.gdshaderinc` (as `sea.gdshader`, or `sea_dry.gdshader` near boats) on rings round the camera, 22,000 points, finer close by. Color by depth, bending, foam at the edge, round
  piles and on crests, rings of rain, wakes (`sea_view.stir`, at most 8).
- Reflections: a walk of 18 steps over the screen (so only what is on the picture can be reflected; at its edge the last pixel
  goes on), else the sky. `mirror` = 0 turns it off. The plan had a second camera instead: that draws the whole town twice.
- `under_water.gdshader` covers the picture below the waterline: green and short of sight, light dancing on what is near the top, and the
  sky only in a window overhead. The line cuts the lens when the camera is half in.
- Sound: `sea_sound.gd`, made at start-up: lapping, surf, the deep. Under water everything goes through a low-pass filter.

## Rain on land
Water runs along curbs, downhill (`gutter` in `road.gdshader`), and drips from the edges of roofs and awnings, for a while after the rain too
(`rain.gd` `_run_off`, at most 48 places). Awnings stop the rain. The rest is in docs/systems/weather.md.

## Tests
`water_test` (parts: sums tide dock swim floats car guest), `boats_test` (table board ride walk off guest). All other tests run with `RAINSHADOW_STILL=1`: a flat sea at 0 m.
Pictures: `res://tools/shots/water.tscn`, `boats.tscn`; `Sea.hold` stops the tide for them.

## Not yet
Cars on boats, waves that break on a beach, boats out at sea with somebody else in them (the ones one drives: docs/systems/skiffs.md). Not measured on a real graphics card: the plan allows 1.5 ms. Nobody has
listened to the sounds by ear.
