# Models

What stands about in the street and in rooms, what lies on shelves and the signs of named businesses are models built by code in Blender:

    py tools/blender/build.py                    every one of them (some minutes)
    py tools/blender/build.py bench "chair.*"    just these; --jobs 3 leaves the PC something
    py tools/blender/preview.py out.jpg furniture/chair "signs/.*" --cols 6 --size 1800     a picture; --lod 2, --night, --back, --seat 1 for a car from the driver's seat
    py tools/blender/preview.py out.jpg --gun foundry_15+holo+can_rifle    a gun with parts on it
    BLENDER=<wrapper> python3 tools/blender/build.py ...     without Blender: `pip install bpy` (Python 3.13) and a script that runs the file after `--python` with it; `k.text` needs Windows' fonts
    py tools/blender/preview.py --unpack chair   build/chair.glb, to open in any program

- `tools/blender/models/*.py`: one function per thing, `@model("furniture", "chair", 6)`, called with a Kit and which of the six it is.
  It draws the thing three times, for the three levels of detail: `fine=1` parts go after the first, `fine=2` after the second.
- `tools/blender/kit.py`: boxes, lathes, pipes, cut shapes, cushions, cloth, letters. It works out the UVs, soft edges, worn edges and
  how much light gets into each corner, so nobody paints a texture for a model.
- `assets/<folder>/<id>.glb.gz`, `<id>_2.glb.gz`, ...: the versions of it. `data/models.json` lists them with triangles and size.
- `src/render/kit_models.gd` reads them on any thread, without an import. `Kit.count(folder, id)` is 0 for what has no model.

Everything wears one material, so a room full of furniture is a few draws a piece: 28 surfaces (`tools/textures/kit.py`) and nine sheets
of print (`tools/textures/prints.py`: covers, labels, papers, signs, screens; `paintings.py`: twelve pictures `art_0..11`; `rugs.py`: `weave_0..4`, `runner_0..1`). To add a book, a label or a poster, add it there and use
its name in `prints=` or `k.pane(..., "name")`. All of it is made up for Cascara.

Vertices: UV in meters (or on the sheet), UV2.x = surface + how worn the edge is, or 64 + sheet + how glossy, UV2.y = how brightly it
shines, color = tint, its alpha = light that gets there. Material names say what a room may color: `kit:a`, `kit:b`, `kit:cloth`, `kit:wood`.
When a model is read, those four and the plain part become one mesh, with 16 * whose color it takes added to UV2.y, so whatever is opaque
is one draw. Glass and spray paint stay apart. `Kit.node()` is a single node (`src/render/kit_piece.gd`) that changes its mesh with the
distance, a sixth of them looked at each frame; `Kit.meshes()` is for whoever puts them into a MultiMesh.

| folder | front | who draws it |
|---|---|---|
| props | -z, `signal` +z | `src/view/things.gd`, by the id in data/props.json, or the row's `"model": [folder, id, degrees]`. Its boxes there still are what one bumps into |
| headwear and glasses (`assets/clothing`) | -z, as worn: the head bone at 0 | `Head.hang()` in `src/view/head_mesh.gd`, by the shape in data/clothing/pieces.json or the hat of the outfit. `tools/blender/models/wear.py` |
| what is worn below the head, and shoes (`assets/gear`) | -z, as worn: the bone it hangs on at 0; made for a normal build in a shirt | `Gear.of()` in `src/view/gear.gd` says what somebody has models of, `hang()` makes it as wide and deep as they are over their top layer. Shoes: even looks right, odd ones left |
| furniture | +z | `src/view/interior_view.gd`, by the id in data/interiors/pieces.json, or the row's `"model": {of, looks, scale, at, turn}` (`Kit.piece()`), same there. `src/render/kit_room.gd` puts them together |
| what hangs, lies and stands about in rooms | +z, the wall at z = 0; on a counter the row says turn 90 | furniture too, by the id in data/interiors/decor.json, same `model` key. `tools/blender/models/decor.py` |
| items | +z, lying or standing at the origin | nobody yet: books, records, food, cups, products, money, phones |
| boats | -z, y = 0 is the water (the kayak and the wreck: the ground) | `src/view/moored_view.gd`, from data/water/moored.json |
| cabins | -z, the car's own zero | `src/view/car_view.gd`, by the car's id. The dials are drawn by `src/view/car_mesh.gd` in the opening left for them |
| rims | faces the driver, hub at the origin | same, the steering wheel |
| signs | +z, middle of the back at the origin | `src/view/brand_signs.gd`: `<brand>` goes over the shop front, `<brand>_2` hangs out from the wall and is read from both sides |
| guns | -z, the grip at the origin; a part has its zero where data/gunsmith.json puts it | `src/view/gun_mesh.gd`: `<gun>`, `<part>`, and `<gun>__slide` and so on for what moves by itself (slide, bolt, charge, pump, mag, trigger, hammer, cylinder), `<sight>__front` for the second half of one |

A prop whose versions differ in shape is one id each, since each has its own box: `tires`, `tires__stack`. `tools/blender/prop_rows.py`
writes the rows a new prop needs in data/props.json.

Something without a model is drawn from its boxes, so data can come first. What's still to be made: `docs/assets/wishlist.txt`
(`py tools/blender/wishlist.py` counts what is there).

A gun model is one surface, `kit`: `gun_mesh.gd` sews all of a gun's parts into one mesh, the finest level for our own hands and the
bench, the second for everybody else's. It has to fill the boxes of its row, or hands, bores and glass end up beside it.

What the models cost: `godot --path . res://tools/perf/places.tscn` walks through a street, two shops, a bar and a home without a frame limit.

Meshes are stored with `ARRAY_FLAG_COMPRESS_ATTRIBUTES` (half the memory), so UV2 comes back up to 0.0012 off: `kit.gdshaderinc` rounds the layer with room for that.
