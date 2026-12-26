# HUD and maps (1.14)

**The rule:** symbols, not words, and each only while it matters. Words are for buttons (one to three), for what people say, and for menus (phone, big map,
wardrobe, pause). Nothing stands on screen for good. Holding the wheel button (TAB, LB: `peek`) brings back what has faded.

`src/ui/hud.gd` holds every panel. Each is a Control in `src/ui/` that is told what to show (`tell(...)`) and redraws when that changes. All sizes go
through `look.gd`: `k()` = the picture's height / 720 x the player's text size. Also there: the colors, the letters (`write`, Barlow Semi Condensed), `words` (capitals
to Words), `fade`. In menus: `put` (by cap height), `fit`, `wrap`; `menu_rows.gd` draws
the bar, sliders, switches, arrows and keys for the main and the pause menu (pictures: `menus.tscn`). The stroke font (`vfont.gd`) is left for F3 and the cars' dashes.

| Where | Panel | Shows |
|---|---|---|
| top left | `status.gd` | rings: health, stamina, breath, what is in the car, the police radio. `put(name, icon, fill, color, must)`; stays while `must`, else 5 s after a change. |
| top left, below | `job_hud.gd` | goods, a box for each case, what it pays; 8 s after a change |
| top, middle | `notices.gd` | what just happened: a symbol, maybe a number. Everything that emits `noted(text)` ends up here. |
| top right | `police_hud.gd` | shields (heat; blinking = they look for us), below them what they go by (struck out = changed since), 7 s after a change |
| top right, below | `gun_hud.gd` | ammo: while aiming, 3 s after a change, or when low. Also crosshair, hit marks, the wheels |
| at the crosshair | `theft_hud.gd`, `dip_dial.gd` | the scanner, sweeper, cloner, dials |
| bottom left / middle | `minimap.gd`, `car_hud.gd` | the map: no words, on foot only while it is needed, at the wheel the car's GPS; the dash of the car (both dash.md). `rect()` of each keeps the others off it. |
| bottom, middle | `story_hud.gd`, `radio_hud.gd` | what people say; what to do, for 6 s; the radio in words only with `hud/radio_words` |
| bottom right | `prompts.gd` | buttons, with a dot at the thing out there; hints (`hints.gd`) are buttons here too |
| all of it | `busted.gd` | after an arrest (BUSTED) or dying (LIGHTS OUT): the word, what it cost, dark until we are out. Hides the rest, and shows with the HUD off too. |
| all of it | `big_map.gd` | M: the whole map with names; fire sets our mark, aim takes it away, wheel zooms. Names make room for each other: districts, then streets, then shops, and what finds no place waits until one zooms in. The world and our feet go on. |

**Symbols** are rows in `data/icons.json`, drawn by `icons.gd` (`draw`, `ring`). All on one sheet: `res://tools/shots/icons.tscn`.

**Words to symbols** (`data/ui.json`, `symbols.gd`): systems keep saying things in whole sentences. `prompts` gives a prompt its short label, `notices` turns a line into
a symbol, `events` does it for things reported by a name, `learned` are the buttons that stop showing after a few times. A new prompt without a row shows its text up
to the first stop; a new notice without a row shows in words, so **give it a row**. The sentences themselves are in the pause menu under LATELY.

**Hints**: `text` is for the pause menu, `show` = [[button, word], ...] is what is on screen, taken out of the text when left out.

Settings (menu, OPTIONS): `hud/show` full, less (no map, cargo or radio), none; U goes round. `hud/size` 0.8 to 1.6. `hud/north_up`. `hud/radio_words`.

**The map** (`map_sheet.gd`) is drawn once in world meters from `places.json` (`land`, `parcels`) and the road graph, and then only moved, turned and scaled.
What stands on it is `chart.gd`; `src/view/lookout.gd` gathers it.

**Police on the map**: only what we see ourselves (rays from the camera, two a frame, 170 m) and sirens within 130 m, and 1.8 s after that. Nothing asks the host where they
are. The blue ring is where they search.

**The way** (`src/roads/streets.gd`): to our own mark, else to the job, over the road graph; found again when we are 28 m off it. Also street names and corners
("1st Avenue near Cedar Street") for the map and the radio.

**What they know**: `police.about(peer)`: the case that is about you, a row for each thing: [words, does it still fit, what kind of thing].
On screen a symbol each, over all agencies; the words are on the phone (Nobody). What still fits what you wear and drive is bright, the rest is struck out: that is
what a new jacket or another car does. Another agency is another entry in `police.knows`.

**The radio** (`src/police/radio.gd`, host): looks at the open cases three times a second and puts what changed into words from `data/police/lines.json`. You hear it when it is about
you, when an officer stands within 13 m, or in one of their cars.

**Online**: `knows` and `radio` go only to the player they are for. `src/crew/crew.gd`: everybody's mark (`mark`, `marks`) and where everybody is (`mates`, 13 bytes each at 1.5 Hz,
however far). For now everyone in the world is one crew; crews come with the online packages.

Test: `python tools/run_tests.py hud` (parts: `-- only streets symbols panels map police guest`). Pictures: `res://tools/shots/hud.tscn` in the game,
`hud_states.tscn` of every state in a few seconds.

Not yet: a different map per floor or tunnel, more agencies.
