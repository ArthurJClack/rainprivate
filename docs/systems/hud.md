# HUD and maps (1.14)

`src/ui/hud.gd` holds every panel. Each is a Control in `src/ui/` that is told what to show (`tell(...)`) and redraws when that changes. All text is
the stroke font (`vfont.gd`), all sizes go through `look.gd`: `k()` = the picture's height / 720 x the player's text size.

| Panel | Shows |
|---|---|
| `minimap.gd` | bottom left: streets, houses, piers, marks, no words. The way we look is up, or north. On foot only while it is needed, at the wheel the car's GPS (dash.md). |
| `big_map.gd` | M: the whole map with names; fire sets our mark, aim takes it away, wheel zooms. The world and our feet go on. |
| `police_hud.gd` | shields (heat), in sight or not, how long they keep looking, cuffs, and what each agency knows about us |
| `radio_hud.gd` | what comes over the police radio |
| `cargo_hud.gd` | goods in the car we sit in, how full it is, whether they lie in the open |
| `car_hud.gd` | the dash of the car we drive (dash.md) |
| `job_hud.gd`, `gun_hud.gd`, `foot_hud.gd`, `prompts.gd` | the job, ammo and health, stamina, buttons |

Settings (menu, OPTIONS): `hud/show` full, less (no map, clock, cargo or radio), none; U goes round. `hud/size` 0.8 to 1.6. `hud/north_up`.

**The map** (`map_sheet.gd`) is drawn once in world meters from `places.json` (`land`, `parcels`) and the road graph, and then only moved, turned and scaled.
What stands on it is `chart.gd`; `src/view/lookout.gd` gathers it.

**Police on the map**: only what we see ourselves (rays from the camera, two a frame, 170 m) and sirens within 130 m, and 1.8 s after that. Nothing asks the host where they
are. The blue ring is where they search.

**The way** (`src/roads/streets.gd`): to our own mark, else to the job, over the road graph; found again when we are 28 m off it. Also street names and corners
("1st Avenue near Cedar Street") for the map and the radio.

**What they know**: `police.about(peer)`: the words of the case that is about you. What still fits what you wear and drive is bright, the rest is crossed out: that is what a
new jacket or another car does. Another agency is another entry in `police.knows`.

**The radio** (`src/police/radio.gd`, host): looks at the open cases three times a second and puts what changed into words from `data/police/lines.json`. You hear it when it is about
you, when an officer stands within 13 m, or in one of their cars.

**Online**: `knows` and `radio` go only to the player they are for. `src/crew/crew.gd`: everybody's mark (`mark`, `marks`) and where everybody is (`mates`, 13 bytes each at 1.5 Hz,
however far). For now everyone in the world is one crew; crews come with the online packages.

Test: `python tools/run_tests.py hud` (parts: `-- only streets panels map police guest`). Pictures: `res://tools/shots/hud.tscn`.

Not yet: a different map per floor or tunnel, more agencies.
