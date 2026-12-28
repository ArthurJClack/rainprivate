# Weather, wet ground, day and night

`src/world/weather.gd` is the rules, on every machine and without a screen. The host decides; `src/view/sky.gd` and
`src/view/rain.gd` draw it, `src/view/rain_sound.gd` makes the noise.

## What comes next
A row of `data/weather.json` per kind: clear, overcast, drizzle, rain, downpour, fog, windstorm, snow. A row says how many game
hours it lasts and what may follow, by weight. One kind turns into the next over about half a game hour. Over many days it
rains around half of the time. The random numbers are the world's own (`rng.stream("weather")`), so one seed has one weather.

"snow" is cold rain by the sea and snow above 90 m. `snow_line` is the height from which everything is white: it comes down
while it snows and climbs back slowly. What it looks like is in `src/render/snow.gdshaderinc` (`snowed`, `snow_at`, `snow_slope`): drifts,
a trodden line down every sidewalk, two lanes on the road, and it stays on roofs, ledges, trees, hoods and trunks. `SNOW` is darker than real snow
on purpose, or the picture's curve makes a white hole of it. Picture: `around.tscn -- around_snow`.

## Wet ground
| | rises | falls |
|---|---|---|
| `wet` | soaked in about 7 game minutes of downpour; drizzle stops at half | about 3 game hours, faster with sun and wind |
| `pools` | about an hour to fill | most of a day, after the road is dry |

- Grip: `wetness` in `src/world/underfoot.gd` feeds the car model, which goes by `wet_factor` in `data/surfaces.json`.
- Puddles: the noise in `road.gdshader` and in `Underfoot.pool()` is the same, and `pools` moves its edge, so they grow and
  shrink where one sees them, and a wheel splashes where there is one.
- Above the snow line `Underfoot.surface()` says snow, or snow_packed on a road.

## Who cares
- Eyes: `sight` of the row, through `Senses.air`. A person shows at 78 m on a clear day, 49 in a downpour, 27 in fog. At night
  daylight goes and street lamps count (`minds._light`). The police look through the same eyes.
- Ears: `din` covers that share of a noise.
- Drivers: lights on when it is `gloomy`, up to a fifth slower in a downpour, a third in fog.
- Residents: nobody sits about in a downpour, a few stay in a drizzle; they go home until their next thing. All walk faster.

## The sun
It goes by the game clock (48 real minutes a day), at 47.5 degrees north, early autumn every day: light from about 6:40 to 19:15.
After dusk the light is the moon's. `hold(hour)` stops it for pictures and tests.

## Multiplayer
`weather`, 24 bytes once a second to everyone and to whoever joins: the kind, the numbers, how wet, how full, the snow line, the
wind. Clients glide between two of them and draw on their own; drops are not the same drops. Saved in the section `weather`.

## Drawing
- Shaders read global uniforms: `wetness`, `pools`, `snow_line`, `air` (wind to x, wind to z, haze, rain).
- Clouds and stars: a dome (`clouds.gdshader`): heaps lit from the sun's side with dark bellies, thin ice above them, the sun shining through where it is thin. Colors by the height of the sun: `HOURS` in `sky.gd`.
- Street lamps: what they do to the ground is painted on (`light_pool.gdshader`, only where something flat is really there, so legs, wheels and posts stay out of it). The nearest five also get a real light that falls on people and
  cars only (`src/view/lamplight.gd`, visual layer bit 16; a new kind of moving thing calls `Lamplight.touch(node)`).
- Drops: 11,000 in a box that wraps round the camera, every fourth in one three times as wide, one draw. They show the light of the
  nearest lamps, headlights and signals (`Materials.lights`, the lists of `lamp_mirror.gdshaderinc`).
- A few rays a frame keep a 32 x 32 m map of how high the first thing under the sky is and what it is (hard, soft, water), so nothing
  falls indoors, under a pier or in the car.

## Rain on things
Everything that gets wet asks the same map, the global uniform `overhead`: `open_sky(p, eye, wind)` in `src/render/drops.gdshaderinc` is 0
under an awning, a bridge or a roof, 1 in the open, ragged in between and slanted by the wind. It knows 14 m round the camera; farther
out all is wet. A point on a wall asks 1.3 m out from it, because the wall's own roof is over it.
- **Glass** (`src/render/rain_glass.gdshaderinc`, on: m across the pane and up): drops of three sizes that come one by one, big ones that
  stop, gather and run, and the beads they leave. Car and shop windows (`car_glass.gdshader`) are see-through, so each drop is a lens that
  shows the picture behind it upside down. The wipers take them off and they come back. `rush` (from `car_view.gd`): from 25 km/h on the
  wind takes over, up the windshield and back along the sides. Windows that are only painted on a wall tilt the look into the room.
- **Road, sidewalk, decks**: hollows fill first and shine, the tops stay dull; rings where drops land in puddles; a puddle in a street
  is darker where the houses would be in it. Concrete soaks in blots. **Earth** turns to mud with puddles, **grass** glistens.
- **Walls**: brick, wood and concrete go dark, most on the side the wind blows at and by the ground; sheet metal lets it run.
- **Paint and metal** (cars, signs, props): beads on top, drops that run down the sides. **Leaves** nod, darken and shine. **Skin and
  leather** get a shine, cloth is `src/clothing/`.
- **Splashes** (`splash.gdshader`): a crown of spray on hard ground, hardly anything on grass, a ring and a jet on the sea; and on cars that
  stand or crawl, found by a few rays a frame (`rain.gd` `_drum`).
- **Sound**: open, soft ground, a roof, and the thin sheet over one's head in a car.
A new shader for something out of doors: include `drops.gdshaderinc` and multiply `wetness` by `open_sky`.
Pictures: `res://tools/shots/rain.tscn`.

## Tests
`weather_test` (parts: rules sun ground play guest). All other tests run with `RAINSHADOW_STILL=1`: a dry-ish overcast noon that
never changes, so they give the same result every time. Pictures: `res://tools/shots/weather.tscn`.

## Not yet
Umbrellas, power cuts (4.13), and real recordings of rain. Nobody has listened to the generated sounds by ear.

## The city to the ear
src/view/ambience.gd: a hum of streets that follows the hour, the hiss of wet roads, and now and then something far off (`FAR`: horns, gulls near the
water, crows, a dog at night, a ship, a train). Less of it indoors and in a car. Own bus "City", `audio/city`. Test: `sound`.

## Birds
`src/view/birds.gd`, rows in `data/world/birds.json`: pigeons, gulls near the water, crows. They walk about, peck, make room for somebody
who strolls by and are off when somebody comes too close, a car does or a gun goes off; then they come down elsewhere, now and then on a
roof. Gone at night and in heavy rain. Only looks: every machine has its own. Test `birds`, pictures `tools/shots/birds.tscn`.

## Animals
`src/view/wildlife.gd`, rows in `data/world/wildlife.json`: cats, and from dusk raccoons, opossums, rats and coyotes; deer where there is
enough grass, seals on docks and off them, herons at the water's edge. A few at a time and never out of thin air in front of us. They
walk, stop, sit or sleep, and run from people, cars and shots; a heron flies off as one of the birds. Models: tools/blender/models/animals.py.
Only looks: every machine has its own. Test `wildlife`, pictures `tools/shots/wildlife.tscn` (`-- yard woods shore`).

Wet ground shows the street lamps at night: a long smear on wet tarmac, a clear spot in a puddle
(`src/render/lamp_mirror.gdshaderinc`, the nearest 12 lamps from `src/view/lamplight.gd`, asked for only when it is wet and dark).
The 12 nearest headlights, tail lights and traffic lights that look at us do the same: `fleet.lit()`, `signals.lit()`, `Lamplight.movers()`.
Pictures: `weather.tscn -- road_wet lamp_rain road_cars`.

**The look** (src/view/sky.gd `_grade`, `_corners`): what the picture goes through last. A curve that is cool in the dark and warm in the light, more color by day than
by night (sodium lamps have enough), glow around whatever is brighter than 0.8, and soft shadows where things meet (option SOFT SHADOWS, `video/corners`).
From the driver's seat: the windows mirror the dark cabin and not the sky (`car_glass.gdshader`, back faces), and a light on layer `Lamplight.CABIN` stands for the sky
in the windows by day and the dials at night (`car_view.gd _day`). Players get 1080p, tests and test pictures 720p (`settings.gd`).
