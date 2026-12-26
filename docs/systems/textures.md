# Textures

World materials tile at 256 px/m, things seen up close get 512. Rows in data/materials/world.json, images in assets/materials/:
`<id>_c.png` is color with height in alpha, `<id>_n.png` is normal x, normal y, roughness, occlusion.

- `tools/textures/make.py` paints all of them in code. To use a photo or a scan, put files with the same names and channels in place
  and take the id out of `RECIPES`.
- `tools/textures/inside.py` paints the set `inside` (walls, ceilings and wooden floors indoors). Their alpha is how far the paint of the room
  colors them, not height, and only the slope of their normals is kept (`FLAT` in texture_sets.gd), which makes 19 layers 13 MB.
- `render/texture_sets.gd` packs them into one texture array per set (walls, ground, roads), compressed, in baked/materials/. Exported
  games come with those files, because they can't compress (docs/systems/release.md). Small mips show at once; the sharp ones come in on a worker when the first near cells arrive, one set a frame. All three sets take 30 MB
  of video memory, so they stay in. Textures of a single building or sign will need to follow their cell; none exist yet.
- `render/materials.gdshaderinc` reads them: `mat_at()`, `with_grain()` (close-up detail), `bumped()` (normals without tangents).
- Ground: the bake writes how much grass, forest floor, sand and rock is at each vertex; the shader draws the two strongest.
- Setting `video/textures`: high, or low (half the size).

A layer number is a place in its array and the shaders count on it: append, don't reorder.
