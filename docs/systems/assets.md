# Getting assets in

    blender -b crate.blend -P tools/blender/export_asset.py -- props crate

writes assets/props/crate.glb and checks it. Meshes called `<part>_LOD0..2` and `<part>-col` go out as they are. A part with only its
full model gets lower levels by decimation and a hull to collide with. Then add its row to data/assets/credits.json.

`python tools/import_check.py` turns away: too many triangles for the kind (data/assets/budgets.json), missing levels or collider,
texel density out of range, sides that aren't powers of two, materials without a name, no credits. Sounds need a row in
data/audio/credits.json. It runs with the tests; tools/tests/import_check_test.py feeds it a bad one of each kind.

One exporter serves every kind for now. Rigs and animation come with the first person (1.3).

Most models are built by code instead and packed as .glb.gz: docs/systems/models.md. They need no import and no collider, only a credits row.
