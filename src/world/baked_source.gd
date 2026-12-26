extends "res://src/world/cell_source.gd"
## Streams a baked map. Files load on the Streamer's worker threads; placing one only makes a handful of nodes.
## Also answers what the ground is like under any point of a loaded full cell.

const Cells := preload("res://src/world/cells.gd")
const CellData := preload("res://src/world/cell_data.gd")
const Mats := preload("res://src/view/materials.gd")
const Fewer := preload("res://src/world/fewer_draws.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const STEP := 4.0

var dir := ""
var _files: Dictionary = {}
var _full: Dictionary = {}         # cell -> CellData, only while it is loaded


func _init(p_dir: String) -> void:
	dir = p_dir
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "/manifest.json"))
	if m is Dictionary:
		for f: String in (m as Dictionary).files:
			_files[f] = true
	Mats.prepare()


func build(coord: Vector2i, detail: int) -> Variant:
	var file := "%s_%d_%d.cell" % [["", "low", "full", "far"][detail], coord.x, coord.y]
	if not _files.has(file):
		return null
	var d: CellData = CellData.open(dir + "/" + file)
	if d == null:
		return null
	var made: Array = []
	# Without a screen (the world server, tests) there is nobody to see them, and that renderer's list of meshes falls apart
	# when two threads add to it.
	var seen := DisplayServer.get_name() != "headless"
	for p: Dictionary in (Fewer.full(d.parts) if detail == FULL else Fewer.low(d.parts)) if seen else []:
		var mesh := Merge.mesh_of(p)
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, Mats.named(mesh.surface_get_name(i)))
		var mm: MultiMesh = null
		var multi: PackedFloat32Array = p.multi
		if not multi.is_empty():
			mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = multi.size() / 12
			mm.buffer = multi
		made.append([mesh, mm, float(p.reach), float(p.margin), float(p.get("begin", 0.0)), detail == FULL and not p.has("flat")])
	d.parts = []                       # the pictures have them now
	return {"data": d, "parts": made, "coord": coord, "ground": _ground_shape(d), "solid": _solid_shape(d)}


## Worker thread: only what stops things, for places where the host has a player but no picture. {ground, solid} or null.
func build_solid(coord: Vector2i) -> Variant:
	var file := "full_%d_%d.cell" % [coord.x, coord.y]
	if not _files.has(file):
		return null
	var d: CellData = CellData.open(dir + "/" + file)
	return {"data": d, "parts": [], "coord": coord, "ground": _ground_shape(d), "solid": _solid_shape(d)} if d != null else null


static func _ground_shape(d: CellData) -> HeightMapShape3D:
	if d.ground.is_empty():
		return null
	var ground := HeightMapShape3D.new()
	ground.map_width = int(Cells.SIZE / STEP) + 1
	ground.map_depth = ground.map_width
	ground.map_data = d.ground
	return ground


static func _solid_shape(d: CellData) -> ConcavePolygonShape3D:
	if d.solid.is_empty():
		return null
	var solid := ConcavePolygonShape3D.new()
	solid.set_faces(d.solid)
	return solid


func place(built: Variant, detail: int) -> Node3D:
	if built == null:
		return Node3D.new()            # open sea: the square counts as loaded, there is just nothing in it
	var b: Dictionary = built
	var d: CellData = b.data
	var root := StaticBody3D.new() if detail == FULL else Node3D.new()
	for p: Array in b.parts:
		var g: GeometryInstance3D
		if p[1] != null:
			g = MultiMeshInstance3D.new()
			(g as MultiMeshInstance3D).multimesh = p[1]
		else:
			g = MeshInstance3D.new()
			(g as MeshInstance3D).mesh = p[0]
		g.visibility_range_end = p[2]
		g.visibility_range_end_margin = p[3]
		g.visibility_range_begin = p[4]
		if not p[5]:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(g)
	if detail == FULL:
		if b.ground != null:
			var cs := CollisionShape3D.new()
			cs.shape = b.ground
			cs.scale = Vector3.ONE * STEP
			cs.position = Vector3(Cells.SIZE * 0.5, 0.0, Cells.SIZE * 0.5)
			root.add_child(cs)
		if b.solid != null:
			var cs := CollisionShape3D.new()
			cs.shape = b.solid
			root.add_child(cs)
			root.set_meta(&"kinds", d.kinds)
			root.set_meta(&"solid", int(b.ground != null))      # which of its shapes they belong to
		root.set_meta(&"grid", d.surfaces)
		var c: Vector2i = b.coord
		var cell := Cells.pack(c.x, c.y)
		_full[cell] = d
		root.tree_exited.connect(func() -> void: _full.erase(cell))
	return root


## Surface row (data/surfaces.json) at a world position, or -1 if that cell isn't loaded in full.
func surface_at(x: float, z: float) -> int:
	var d: CellData = _full.get(Cells.at(x, z))
	if d == null or d.surfaces.is_empty():
		return -1
	return d.surfaces[int(fposmod(z, Cells.SIZE) * 0.5) * 64 + int(fposmod(x, Cells.SIZE) * 0.5)]
