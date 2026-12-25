# Rough streets, signs and clutter

Three layers over the bare city. All of it is made from data and each lot's seed, so two bakes are the same.

**Bumps** (`src/world/underfoot.gd` `relief(x, z, surface)`): the one shape of a worn street, in meters, for the wheels (`wheel.gd` `cast()`)
and, with the same formulas, for the picture (`src/render/road.gdshader`). Swells, patches with a tar seam, sunken manhole covers, potholes.
Some blocks are badly kept, most aren't. How much depends on the surface in `data/road_classes.json`: `tarmac` exactly 0 (freeways; recorded drives
need that), `tarmac_bumpy` on city streets, more on washed out and broken ones. Always continuous: edges are ramps, never steps.
Change a formula in both places. Traffic on rails doesn't bob yet.

**Signs** (`src/bake/sign_kit.gd`, `data/signs.json`): 24 styles (script neon, bulbs, blades, painted boards, arches, roof letters...), a picture from
`icon_for`, one of 18 typefaces. A brand always gets the same style. The outlines in `data/sign_letters.json` come from open fonts through
`tools/sign_letters.py` (licenses in docs/licenses/sign_fonts.txt). Pictures: `signs.tscn`.

**Little scenes** (`data/scenes.json`, `src/bake/scenes.gd`): what people leave in front of buildings, along the curb and in the alley: soda machines, a camp,
a couch nobody wants, a dug up corner. A scene is a row of props with places. Everything in it is a real prop (docs/systems/props.md): it can be
pushed, thrown or broken. They stay 1.7 m clear of doors, and off each other. The yards of houses are left to `city.gd`.
A new prop that stands on a sidewalk needs its radius in `ROUND` (`src/pop/walks.gd`), or people walk through it.

**Grime** (`src/bake/grime.gd`): only drawn: downpipes, meters, window coolers, flower boxes, kitchen ducts, posters and tags (words in `data/scenes.json`), cables,
lamps and washing across alleys, litter, weeds.

**Inside** see docs/systems/interiors.md: `data/interiors/decor.json`.

Tests: `bumps`, `clutter`. Pictures: `around.tscn -- around_alley around_fire around_curb`, `rooms.tscn` for one room of every kind.

## Speed humps

`src/roads/humps.gd`, rows in `data/humps.json` by road class: which share of the side streets and alleys in town has them, how high and
long they are, and how fast a driver takes one. `Humps.mark()` picks the places when a map is baked and leaves them in the road graph
(`edge.humps`, m along). `road_bake.gd` makes them out of real ground, so wheels and feet need no code of their own;
`Humps.lift(x, z)` gives the same shape as a number.

Traffic slows down for them (`Ways.Piece.humps`), with its lights on it hardly does. It drives along a flat line, so the view
(`fleet.gd`, `_feel`) lifts and tilts every car within 70 m by what is under its four corners: humps, swells and potholes. Test: `humps`.
