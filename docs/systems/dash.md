# Dashes and the GPS

Every car and bike has instruments of its own along the bottom of the picture, and what is lit and what the needles say is read from the car itself.
In the cockpit the panel on screen goes away: the same dash, needles and all, is then on the panel behind the steering wheel.

| File | Does |
|---|---|
| `data/dashes.json` | one row per model: size, glow, which GPS, and its parts in drawing order (`_schema` lists them) |
| `src/ui/dash/face.gd` | draws a row. The still half (plates, scales, print) and the moving half (`moves`: needles, figures, lamps) |
| `src/ui/dash/dash.gd` | the still half once, into a picture at twice the size; the moving half when something moved; `glass()` = all of it for the cockpit |
| `src/ui/dash/readings.gd` | what the instruments show, out of the car: `v` (numbers), `lamps`, `on` (there is current) |
| `src/ui/dash/paint.gd`, `icons.gd` | wood, metal, leather, rings, seven segments; the lamps' pictures |
| `src/ui/dash/trinkets.gd`, `data/trinkets.json` | what stands on top: which things is up to the car's id, and they nod, lean and slide with how it is driven |
| `src/ui/car_hud.gd` | where the dash is, when it comes and goes; `rect()` for whoever must keep clear |
| `data/gps.json` | the GPS units (case, day and night colors, notes, voice), the words, the places of the button |
| `src/roads/guide.gd` | turn by turn: what comes next, when to say it, the limit. No view in it. |
| `src/ui/minimap.gd` | the unit's screen: map, next turn, how far, the limit. On foot the plain small map. |
| `src/view/dash_sounds.gd` | the relay of the turn signals, a chime for a new lamp |
| `src/view/gps_voice.gd` | two notes and the computer's own voice |

**A new car** needs a row in `data/dashes.json` with its id; the test says so. No code. A new kind of part is a function `_<kind>` in `face.gd`.

**What works on a dash**: lights, signals, high beam, handbrake, doors, flat tires, charge, oil and heat lamps come from the same numbers that break the car. All lamps shine for
1.6 s after a start. A dead battery means a dark dash. Printing glows once the lights are on. A cracked windshield cracks it too. The odometer is the car's own (from its id) plus what
it was driven since.

**The GPS**: M puts a mark, or the phone's map does, or the GPS button (H; on a pad MORE + map) goes through home, gas (chargers for an electric car), the garage and off. It says a
turn about 15 s before and once more at it, tells when it starts behind you, finds another way when you leave it, and says which side of the road the place is on. Settings on the
phone's map: `map/turns`, `map/voice`. Some cars have none: there the map stays away.

**On foot** the small map is there while there is a way to follow or police after us, and goes 5 s after.

Rules: symbols, not words. The dash is at most 440 x 150 units, the GPS 232 x 190.

Test: `python tools/run_tests.py dash`. Pictures: `res://tools/shots/dashes.tscn` (names after `--`; `sheet` = every dash side by side, no world needed).
