# On foot

- `src/actors/body.gd`: everything a body can do, one 1/60 s step at a time: walk 1.7, jog 4.3, sprint 6.9 m/s, crouch, crouch-run, prone, jump,
  vault (up to 1.35 m, at the speed you came with), climb (up to 2.45 m), ladders, swimming and diving, cover, sitting and leaning. Same state, same command,
  same result. No input, camera or network in there. NPCs with bodies (1.8, 1.9) should use it too.
- `src/actors/cmd.gd`: one step's command, 13 bytes.
- `src/actors/spots.gd`: ladders and seats from the map's places.json.
- `src/actors/players.gd`: one body per player, and online play. The view gives it `read_input`.
- `src/world/solids.gd`: colliders around players the host can't see.
- `src/view/play.gd` (scene), `controls.gd` (data/controls.json: keys, mouse, pad), `eyes.gd` (camera, both views on the same body), `people.gd` and `person.gd`
  (drawing), `src/ui/foot_hud.gd`.

The use button has one meaning at a time; `Body.prompt()` says which. `Body.choices()` lists everything the buttons would do here, where in the
world, tap or hold; `src/ui/prompts.gd` draws each at its thing, or on the right edge when it has no place. Add new ones there. The icons come from
data/controls.json and follow whatever was touched last: keys, Xbox or PlayStation pad.

**On a controller** LB (L1) held makes other buttons of the rest: `with` in data/controls.json, one row each for on foot, aiming, at the wheel and in another
seat. While it is held the prompts list them; when it isn't, a prompt shows both buttons. A button stays what it was when it went down until it is let go
(`Controls._taken`), and one that shut a menu does nothing else. Ask `Controls.held/hit`, never `Input` directly, or that is lost. The d-pad picks from
whatever list is on screen (`Controls.choosing`). X reloads where there is nothing to use, B held is prone, the empty hand on the wheel holsters. MENU is the
map, twice the pause menu. A new action needs a button there: the test `keys` fails for one without, or for two on the same.

Online: a client moves at once and sends its commands 30 times a second, eight at a time so a lost packet costs nothing. The host runs the same commands and
answers 20 times a second with the last one it used and the state after it. The client compares; if it was wrong it goes back and redoes the rest, and the
view closes the gap softly (more than 1 m: at once). A client can't use more than 66 commands a second, so a faster clock gains nothing. Others see a body through
`Game.people` 100 ms in the past, sent 15 times a second (the plan says 20; the shared state packets go out at 15).

Tests: `player` (a course of boxes, and a replay from a saved state) and `players` (two processes, 150 ms, 2% loss: vault, fall in the sea, swim, agree).

The person on screen is made and moved by code (`person_mesh.gd`, `person.gd`): lofted rings on 17 bones, feet planted by distance covered. See people.md.

## Faces

Nobody has a face, by design: it is always pixelated, like a censored license plate. No face is modelled or drawn anywhere, so none can leak.
`src/render/face_mosaic.gdshader` sits on a card under the head bone, turns to whichever camera draws it, and works out each block's color from where a face
would have eyes, brows and a mouth. Blocks are 8 px at 720p and never finer than a seventh of the head, so walking up shows nothing more.
`Person.cover_face(zones)`: 1 eyes, 2 mouth and jaw, 3 nothing left to blur, so no mosaic. Every new person model needs the card. Pictures: `tools/shots/people.tscn`.

Ledges, gaps, gates and other people's cars: docs/systems/moves.md.

## How it moves and sounds
Everything a body does comes out of rules in src/view/person.gd, no clips. `_weight()` keeps what carries over from one frame to the next: how fast
they turn, what pulls at them, the knees after a landing. `_shuffle()` lets the feet of someone who turns on the spot stand until it gets
uncomfortable, then steps one after the other round. Standing people shift their weight. `trod` and `fell` say when a foot came down.
src/view/steps.gd makes that audible: a kind of sound for each surface (`KINDS`), a splash in a puddle, quieter when crouched, louder at a run.
The camera (src/view/eyes.gd) dips on a landing, moves with the stride and leans a touch into a sidestep; `video/sway` turns that down to nothing.
Look at it with `tools/shots/gait.tscn` (sheets on an empty floor, 15 s) or `python tools/film.py walk` (a film with sound and a sheet of it).

## Options
src/ui/options.gd is every page of options, for the main menu and the pause menu alike: a new one is a row in data/settings_defaults.json and a row
there. Keys the player moved are in the section "keys" of settings.cfg (`Settings.key(action)`), and prompts show the new one.
