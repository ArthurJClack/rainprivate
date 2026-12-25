# Liquids and fire

What runs out of things, where it goes, and what happens once somebody lights it. `data/liquids.json` has a row per liquid (gas,
diesel, oil, coolant, water, beer, blood, paint, and `embers` for what is left of burning wood).

- `src/world/spill.gd`: one puddle. Squares of half a meter, whole numbers (heights in mm, amounts in ml), 5 steps a second. A square
  keeps a film (`film`, mm) and lets the rest run to lower neighbors, so it goes downhill, pools and finds its level. Every 5 s it dries
  (`dry`) and soaks into soft ground (`soak`). No nodes, no randomness: the same words at the same steps give the same puddle.
- `src/world/liquids.gd`: all puddles, the ground under them (rays), where things leak, the network, and what fire does.
- `src/view/liquid_view.gd`: puddles, soot, flames, smoke, the bang. Smoke, dust and fireballs are the growing bits of `src/view/gun_view.gd`, blended and sorted (`src/render/cloud.gdshader`); sparks and chips stay hard.

## Where it comes from
- **Barrels** (`barrel` props): what is in one follows from its number (`Liquids.drum_of(i)`, shares in `barrels`). A bullet lets out
  what stands above the hole, then it stops. How much is left is in the save (`Game.state.left.drums`).
- **Cars**: a bullet low in the back holes the tank, in the front the radiator, behind that the sump. Crashes do it too, from 9 m/s
  (radiator) and 14 m/s. The tank really gets emptier.
- **Hydrants** that were torn off, as long as their jet stands.
- **Who dies** bleeds.
- **Jerrycans** (a bag kind, `data/items/bags.json`): 20 liters. Carry one, press the reload button and it pours while you walk; again to stop.
- From code: `liquids.spill(kind, at, ml)` on the host.

## Fire
- Lit by a bullet (`catch`: gas easily, diesel hardly), by hand (crouch at the edge with empty hands: LIGHT IT), or by other fire.
- It runs along a trail (`flash`: steps per square), eats what lies there (`burn`) and leaves soot. Enough water on it puts it out, and out in the open so does rain (`rain`): wood quickly, burning gas hardly.
- People in it catch fire for about three seconds: 25 health a second, half of that outside the flames. Lying down is four times as
  fast to be rid of it, water at once. Residents run, drivers get out.
- A car that stands in flames for 7 seconds blows up (`explode`), a barrel of gas or diesel as well. `blast(at, power, who)` hurts, throws
  and dents what is near; walls help. The car stays as a black wreck until the tow truck comes.
- Wooden things burn down in 3 seconds and are fire themselves for a moment.
- Deeds: `arson` and `explosion`. Whoever lit the last fire is to blame for what it does.

## The fire engine
`src/world/hoses.gd`, numbers in `data/world/fire.json`, drawn by `src/view/hose_view.gd`; test `hoses`; pictures `rules.tscn -- fire cannon`.
What has burned for `sees` s near a player gets somebody to call. An engine (`hosewright`) comes with lights on, stops 11 to 24 m short of it, one
of the crew takes the hose there and puts out the nearest flames until nothing burns, and off it goes. Works like any other job of
`src/traffic/works.gd`: stolen or wrecked on the way, they send another.
Whoever sits at its wheel has the cannon on the roof with FIRE, looking where it should go: it puts out fires, pushes people over, and
runs dry after `tank` s. It fills by itself, `plug` times as fast beside a hydrant. Jets go to everybody as `Net.quick "jet"`.

## On oil
Tires ask `Underfoot.grease()` and get `grip` of what they had. People who run over oil (`slip`, m/s) fall.

## Several players
The host sends what happens to a puddle (a drop, a light, water on it) with the step it happened at, only to players within 190 m. Everybody
runs the same steps a moment later. Once a second the host sends a mark; whoever has another one asks for the whole puddle. Late guests
get the whole puddle too. What fire does to health, cars and things is the host's alone.

## Costs
At most 28 puddles of 420 squares. 20 spills together stay under 0.5 ms a tick (test). Puddles nobody is within 260 m of are dropped.

Test: `liquids`. Pictures: `tools/shots/liquids.tscn`. Not yet: rooms burn no furniture, the smell of gas tells nobody anything.
