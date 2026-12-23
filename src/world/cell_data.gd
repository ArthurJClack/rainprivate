extends RefCounted
## One baked square at one detail level. Written by src/bake/baker.gd, turned into nodes by src/world/baked_source.gd.
## Plain values in a compressed file of our own: a Resource loaded on a worker thread leaks a little in Godot 4.7,
## every time, and streaming does that for as long as the game runs.

## What cell_merge.gd's commit() returns, plus the ground, plus `begin` (m) on the far ground's coarse half
var parts: Array = []
## Full cells only: 33 x 33 heights divided by the 4 m step, triangles of everything else solid, and what the ground is
## made of (64 x 64 rows of data/surfaces.json).
var ground := PackedFloat32Array()
var solid := PackedVector3Array()
var surfaces := PackedByteArray()
var kinds := PackedByteArray()     # per triangle of `solid`: what it is made of, a place in `faces` of data/materials.json


func save(path: String) -> int:
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return FileAccess.get_open_error()
	f.store_var([parts, ground, solid, surfaces, kinds])
	var err := f.get_error()
	f.close()
	return err


## Any thread. Null if the file is missing or not one of ours.
static func open(path: String) -> RefCounted:
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return null
	var v: Variant = f.get_var()
	if not v is Array or (v as Array).size() != 5:
		push_error("cell: %s is damaged" % path)
		return null
	var d := new()
	d.parts = v[0]
	d.ground = v[1]
	d.solid = v[2]
	d.surfaces = v[3]
	d.kinds = v[4]
	return d
