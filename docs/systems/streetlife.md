# Rough streets, signs and clutter

Three layers over the bare city. All of it is made from data and each lot's seed, so two bakes are the same.

**Bumps** (`src/world/underfoot.gd` `relief(x, z, surface)`): the one shape of a worn street, in meters, for the wheels (`wheel.gd` `cast()`)
and, with the same formulas, for the picture (`src/render/road.gdshader`). Swells, patches with a tar seam, sunken manhole covers, potholes.
Some blocks are badly kept, most aren't. How much depends on the surface in `data/road_classes.json`: `tarmac` exactly 0 (freeways; recorded drives
need that), `tarmac_bumpy` on city streets, more on washed out and broken ones. Always continuous: edges are ramps, never steps.
Change a formula in both places.

**Signs** (`src/bake/sign_kit.gd`, `data/signs.json`): 24 styles (script neon, bulbs, blades, painted boards, arches, roof letters...), a picture from
`icon_for`, one of 18 typefaces. A brand always gets the same style. The outlines in `data/sign_letters.json` come from open fonts through
`tools/sign_letters.py` (licenses in docs/licenses/sign_fonts.txt). Pictures: `signs.tscn` (`-- fine`, `-- models`), `around.tscn -- around_signs`.

What is baked is the plain sign for afar. Within 42 m `src/view/brand_signs.gd` puts a finer one there (`Signs.fine`: tubes on pins, screws,
raceways, transformers), made on a thread, one shown a frame, a single draw each. Brands with a model in `assets/signs/` show that within
130 m. `painted.gdshader` hides the baked one: `UV2.y` is `Signs.gives_way`, `UV` is how far it is to the middle of the sign, `signs_near` is
where the camera is. Rows for all this are in `places.signs`.

**Names** (test `names`): 936 names in `data/trade_names.json` by use and trade, each used once a map. Ids and room kinds still come from the trade
that is drawn first, so a new name never moves a shop. Names don't say what is sold, so whoever reads a sign asks `src/core/trades.gd`:
`Trades.words(name)` is the trade, `untold(name)` what a tagline should add, `both(name)` is for searching.

**Chains**: a brand in `data/brands.json` with `chain: {trade, share}` takes that share of the shops of its trade, never two within 150 m.
A new one needs that row and a sign in `tools/blender/models/signs.py`. `one: {use: trade}` = there is one of it, further lots get another name.

**Little scenes** (`data/scenes.json`, `src/bake/scenes.gd`): what people leave in front of buildings, along the curb and in the alley: soda machines, a camp,
a couch nobody wants, a dug up corner. A scene is a row of props with places. Everything in it is a real prop (docs/systems/props.md): it can be
pushed, thrown or broken. They stay 1.7 m clear of doors, and off each other. The yards of houses are left to `city.gd`.
A new prop that stands on a sidewalk needs its radius in `ROUND` (`src/pop/walks.gd`), or people walk through it.

**Grime** (`src/bake/grime.gd`): only drawn: downpipes, meters, window coolers, flower boxes, kitchen ducts, posters and tags (words in `data/scenes.json`), cables,
lamps and washing across alleys, litter, weeds.

**Inside** see docs/systems/interiors.md: `data/interiors/decor.json`.

Tests: `bumps`, `clutter`. Pictures: `around.tscn -- around_alley around_fire around_curb`, `rooms.tscn` for one room of every kind.

## Sidewalks and streets

Read for this: the federal manual on pavement distress (cracks, wheel tracks, patches), Vancouver WA's list of sidewalk defects (heaves over 1/2 inch, cracks,
spalling, ponding, slopes of 1 in 12) and Seattle's page on roadway pavement. Sizes of scoring, slabs, gutters and domes are common practice from memory,
not measured off a city's standard plans. What each part of the picture stands for:

| in the city | in the game |
|---|---|
| 10 cm slabs scored every 2 ft, joints right through every 6 ft, dragged with a broom | the grid of `src/render/walk.gdshader`: `SCORE`, `PANEL` |
| slabs replaced one at a time | about one in eight is pale and new |
| roots under the joints lift two slabs into a roof; the city grinds or patches over 1/2 inch | `_roots()` in `road_bake.gd`: real ground, up to 4.5 cm, beside 4 of 5 street trees |
| ramps of 1 in 12 with a yellow pad of domes at every marked crossing | `RAMP`, `RAMP_DEEP`: real ground, flush with the gutter |
| curb and gutter poured in one piece, storm drains in the gutter | `PAN` in `road.gdshader`, `drain()` in `street_marks.gdshaderinc` (both shaders use it, so grate and mouth meet) |
| brick bands, prism glass over cellars, meter lids, vault plates | style 3 in the oldest streets, lids in every wide sidewalk |
| cracks across the lane, some sealed with tar; a seam between two passes of the paver | by street and by how a block is kept (`bad_at`) |
| fatigue in the wheel tracks: a net of cracks, then a pothole | `net()` |
| trenches along the street and across to the houses, sprayed marks for what runs below | by street; colors as crews use them |
| streets poured in concrete, 4.8 m slabs, joints full of tar | `"surface": "tarmac_slabs"` on a street in `data/districts/` |

A street's name decides what it looks like (`_number`, `_walk_color` in `road_bake.gd`), so it looks the same for blocks. Numbers go to the shaders in the
vertex color: on `road` r = 0 between curbs, g = 0 slabs, b = the street's number; on `walk` see the top of the shader. White means neither.

Slab streets run along x, because `Underfoot.relief` puts the joints at every `SLAB` m of x, as the shader does. Water washes out what lies under a joint,
one end sinks, and tires go ka-thunk over it. Sidewalk lines, stains and cracks are only drawn; ramps, corners and lifted slabs can be felt.
Far cells (`fine` off) have neither ramps nor lifted slabs.

Tests: `sidewalks` (shape), `bumps` (slabs). Pictures: `around.tscn -- around_walk around_corner around_ramp around_slabs around_drain around_roots around_lane`.

## Speed humps

`src/roads/humps.gd`, rows in `data/humps.json` by road class: which share of the side streets and alleys in town has them, how high and
long they are, and how fast a driver takes one. `Humps.mark()` picks the places when a map is baked and leaves them in the road graph
(`edge.humps`, m along). `road_bake.gd` makes them out of real ground, so wheels and feet need no code of their own;
`Humps.lift(x, z)` gives the same shape as a number.

Traffic slows down for them (`Ways.Piece.humps`), with its lights on it hardly does. It drives along a flat line, so the view
(`fleet.gd`, `_feel`) lifts and tilts every car within 70 m by what is under its four corners: humps, swells and potholes. Test: `humps`.

Round a street tree lies an iron grate with earth in the middle: a flat box whose UV2.y is -8, drawn by `src/render/painted.gdshader`. Nothing bumps
into it. Bark is drawn by `src/render/foliage.gdshader` (`bark()`): brown trunks get furrows and moss, pale ones the marks of a birch.
