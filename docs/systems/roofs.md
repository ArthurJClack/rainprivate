# Roofs

What covers a building, what stands on it, and how both have aged. Baked, then drawn in one go.

## How real ones are made, and what of that is in here

| Kind (`KINDS` in src/bake/roofs.gd) | Where | What wears |
|---|---|---|
| gravel on tar | old flat roofs downtown | gravel washed away in the corners, bare tar, patches, ponds |
| rolled felt | flat roofs of small blocks | overlapping strips, blisters, cracks like alligator skin, tar on the seams |
| white membrane | shops, new offices | welded seams, gray dirt where water stood |
| black rubber | warehouses, offices | wide sheets, glued patches |
| shingles | houses | dark streaks of algae, clean below metal; moss on the shaded side and at the lower edges; missing ones |
| standing seam metal | piers, halls, some houses | seams that run down the slope, rust from the bottom up |

A flat roof isn't flat: it falls towards its drains. Water stands around a drain that is slow, and the ponds come from the same
`pools` and `wetness` as the puddles in the street, so they fill in the rain and dry up later. Snow lies on them like everywhere else.
Which kinds a building may have is `roofs` in data/building_styles.json. The die is its own, so nothing else about a building moved.

## Files

- `src/bake/roofs.gd`: which kind, how old, how many drains; `dress()` puts things on it.
- `src/render/roof.gdshader`: all six kinds. `UV2` = (kind + 0.9 * age, seed). `COLOR` on a flat roof = (half width / 64, half depth / 64, drains / 16, tint),
  on a slope = tint, with the slope / 16 in alpha.
- `src/bake/buildings.gd`: `_roof`, `_parapet` (outer face, inner face, metal cap), `_gable`, `_clutter`.
- `data/rooftops.json`: 23 kinds of things, made of the same parts as data/props.json; `_on` = which roof gets how many.
- `src/view/rooftops_view.gd`: one MultiMesh per kind and material, filled with what is around the camera in 64 m cells.

They are in `places.roofs` as `[kind, x, y, z, yaw]`, about 25,600 in the city. They are no props: they can't be knocked over, only stood on and
hidden behind, with collision baked into the cell. Fans, turbines and louvers turn in the shader (negative `UV2.y` in painted.gdshader);
skylights light up from below at night; red beacons blink on the tall ones.

## Adding one

A row in data/rooftops.json, and its name in `_on`. The boxes are what one sees from afar.

Within 46 m, and if one isn't more than 5 m below it, a kind with the same name in assets/roofs is drawn as that model instead
(tools/blender/models/roofs.py, two levels of detail; which look depends on where it stands). What turns or glows still comes from the row,
so a model has to fit around it. `tank_wood` and `stair_house` have no boxes: they dress what `_clutter` builds. Pictures: `rooftops.tscn`.
Raise `VERSION` in src/bake/baker.gd when the bake changes.

Test: `lamps` (its last part). Pictures: `roofs.tscn`.
