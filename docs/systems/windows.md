# Rooms behind windows

Every window shows a furnished room: 62 kinds with 392 different ones, and all 37 kinds of shops in all six colors. They are photographs with
depth, not geometry, so a tower costs the same as a wall.

## What is behind which window
- **Homes** (`homes`, `over_shops`): flats side by side, the same plan on every floor, so kitchens lie over kitchens; every other flat is mirrored.
  All rooms of a flat have one look. One flat in seven belongs to somebody else: a grow room, a party, a hoarder, a band, a stash.
- **Offices, police, clinics, gyms, lofts, warehouses** (`floors`): one tenant to one, two or three floors, everything they have in one look, a boss's
  office or a meeting room between. What the sign says decides: a law firm has law offices on all floors (`words`, `own`).
- **Hotels and hospitals** (`rooms`): one like the other in the style of the house.
- **Places one can walk into**: the windows show that kind of shop in the color it really has (`pal` of `Plan.make`), with the counter on its side, and
  the row over it the rooms that really are upstairs, in their places (`over`). A new room upstairs without a picture of its own names one that comes close: `seen` in kits.json. Closer than 26 m the real room takes over.
- Light, curtains and blinds go by flat, room or tenant, never by window. A lit window next to another of the same room is lit too.

## How
- `data/interiors/window_rooms.json`: the rooms (what stands where, how many versions), the looks, and the programs. `programs` are baked by number:
  only append. The first eight rooms and the program `hotel` are known to the shader by number.
- `tools/windows/studio.tscn` furnishes them and takes the pictures, from 1.5 room depths before the window, with the depth beside it;
  `tools/windows/pack.py` puts them on `assets/windows/sheet_NN.webp` (alpha = depth, 0 at the glass, 1 at the back wall) and writes
  `window_index.json`. It needs the furniture models (`src/render/kit_models.gd`).
- `src/render/window_rooms.gd`: the table, the numbers for the bake (`program`, `code`, `code_one`, `pane`), and the texture array
  (`baked/materials/windows.set`, 99 layers, 69 MB of video memory at full size, a quarter of that on low).
- `src/render/window_rooms.gdshaderinc`: `behind_window()` finds the room a window belongs to, `look_in()` walks the eye through its depth:
  14 steps up to 22 m, 7 up to 60 m, none beyond. Used by facade, painted and backdrop.
- A wall says in UV2.x what is behind it: style + 0.5 + 8 x program + 256 x windows, or program 31 and one room that the bake knows.

## A new kind of room
A row in `rooms`, its name in a program, then:
`godot --path . res://tools/windows/studio.tscn -- <name>` (needs a window or xvfb), `python tools/windows/pack.py`, and raise `VERSION` in `src/bake/baker.gd`.

## Limits
From above and up close (a roof, a helicopter) furniture smears where the picture has nothing to show. Far tiles don't know made-up shop names.

Test `windows`; pictures `tools/shots/windows.tscn`.
