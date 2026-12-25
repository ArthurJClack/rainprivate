# Bags

A bag is one of the things in the street (docs/systems/props.md), an entity like a smuggled case (docs/systems/smuggling.md), and has something in it.
`src/smuggling/loads.gd` knows where it is, who has it and which car it lies in, `src/items/bags.gd` the rest.

## Data
- `data/items/bags.json`: nine kinds. Liters and kg they hold, how they are carried (`grip`), what 10 kg cost of the speed (`slow`),
  how much smell stays inside (`seal`), what a witness calls it.
- `data/items/items.json`: what lies loose in them. Cash counts in dollars. Whole cases come from `data/goods.json`.
- `data/items/lying.json`: the ones a new world begins with.

## Carrying
| | |
|---|---|
| E | pick up, put down. With a case in the arms and a bag at the feet: pack it |
| B | from the hands to the back and the other way round (duffel, backpack, guitar case) |
| R | the last thing in it comes out: money into the pocket, a case into the arms |
| left mouse | throw |

- `grip` one hangs at the side and leaves a hand for a pistol. Two takes both arms. On the back everything goes, but nobody pulls themselves up a
  wall with more than 26 kg, and more than 9 kg pulls a swimmer down.
- Falling over drops what is in the hands. What is on the back stays until its owner dies.
- A throw aimed within 14 degrees of someone with free hands, an open trunk, a bed or an open car window gets there (`lob`).
  Whoever faces it catches it. Getting into a car with a bag in the hands puts it in the back.
- In a car a bag takes its `liters` and weighs what is in it (`cargo_kg` in car.gd).
- A bullet into money costs 6% of it, at least $20.
- The store's money leaves in a sack like any other: it is yours once it is in your pocket, and until then you can lose it, or somebody else can take it.
- Bags stay where they are left, in the save too.

## Who cares
Witnesses and officers say what bag they saw (`bag` in Senses). It helps them recognize someone, and it never clears anybody: bags can be put down.
The police take a bag only with goods in it, except at an arrest: then they take all of them.

## Online
The host decides who has it and what is in it. Contents go to everyone when they change (`bag`, reliable), so everyone sees the weight and the words.

## Tests
`bags_test` (parts: data walk back pack car torn many guest). Pictures: `res://tools/shots/bags.tscn`.

## Not yet
Leaking bags (2.11), trackers (3.15; dye packs are in jewelers.md), people who pick up what you leave. Nothing sells bags yet. No button on a pad for B.
