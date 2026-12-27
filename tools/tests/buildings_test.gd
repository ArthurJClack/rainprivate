extends "res://tools/tests/test_base.gd"
## The building generator: the same town twice, nothing built on a road or into a neighbor, signs that fit, and cells
## that stay cheap to bake and to draw.

const Baker := preload("res://src/bake/baker.gd")
const Buildings := preload("res://src/bake/buildings.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const CellData := preload("res://src/world/cell_data.gd")
const DIRS := ["user://tests/bake_a", "user://tests/bake_b"]


func _ready() -> void:
	var sums: Array = []
	var took := 0.0
	var parcels: Array = []
	for dir: String in DIRS:
		DirAccess.make_dir_recursive_absolute(dir)
		var t := Time.get_ticks_msec()
		check(Baker.new().bake(Baker.source_of("waterfront"), dir, "test") == OK, "it bakes")
		took = (Time.get_ticks_msec() - t) / 1000.0
		var c: Dictionary = {}
		for f: String in DirAccess.get_files_at(dir):
			c[f] = FileAccess.get_md5(dir + "/" + f)
		sums.append(c)
	var differ := 0
	for f: String in sums[0]:
		differ += int(sums[0][f] != (sums[1] as Dictionary).get(f, ""))
	check((sums[0] as Dictionary).size() > 300 and sums[0].size() == sums[1].size() and differ == 0, "two bakes give the same %d files (%d differ)" % [sums[0].size(), differ])

	var most := 0
	var where := ""
	var tris := 0
	var full := 0
	for f: String in sums[0]:
		if not f.begins_with("full_"):
			continue
		full += 1
		var d: CellData = CellData.open(DIRS[0] + "/" + f)
		var draws := 0
		var n := 0
		for p: Dictionary in d.parts:
			draws += (p.surfaces as Array).size()
			for s: Array in p.surfaces:
				var idx: Variant = (s[1] as Array)[Mesh.ARRAY_INDEX]
				if idx is PackedInt32Array:
					n += (idx as PackedInt32Array).size() / 3 * maxi((p.multi as PackedFloat32Array).size() / 12, 1)
		tris = maxi(tris, n)
		if draws > most:
			most = draws
			where = f
	check(took / full < 2.0, "a cell takes %.2f s to bake" % (took / full))
	check(most <= 40, "a cell is at most 40 draw calls (%d in %s)" % [most, where])
	note("%.1f s for %d cells, up to %d thousand triangles in one" % [took, full, tris / 1000])

	var src: MapSource = Baker.source_of("waterfront")
	parcels = JSON.parse_string(FileAccess.get_file_as_string(DIRS[0] + "/places.json")).parcels
	var on_road: Array = []
	for e: Dictionary in src.graph.edges:
		if String(e.deck) != "":
			continue                   # the viaduct is above; its own lanes are checked in waterfront_test
		var pts: PackedVector3Array = e.points
		var half := float(e.width) * 0.5 + float(e.get("walk", 0.0)) - 0.01
		for k in pts.size() - 1:
			var s := 0.0
			var l := pts[k].distance_to(pts[k + 1])
			while s <= l:
				var p := pts[k].lerp(pts[k + 1], s / l)
				s += 4.0
				for q: Dictionary in parcels:
					var dx := maxf(maxf(float(q.x0) - p.x, p.x - float(q.x1)), 0.0)
					var dz := maxf(maxf(float(q.z0) - p.z, p.z - float(q.z1)), 0.0)
					if dx * dx + dz * dz < half * half and not on_road.has(q.id):
						on_road.append(q.id)
	check(parcels.size() > 400 and on_road.is_empty(), "no building stands on a road or sidewalk (%s)" % ", ".join(on_road.slice(0, 8)))
	var into: Array = []
	for i in parcels.size():
		var a: Dictionary = parcels[i]
		for j in range(i + 1, parcels.size()):
			var b: Dictionary = parcels[j]
			if float(a.x0) < float(b.x1) - 0.01 and float(b.x0) < float(a.x1) - 0.01 and float(a.z0) < float(b.z1) - 0.01 and float(b.z0) < float(a.z1) - 0.01:
				into.append("%s and %s" % [a.id, b.id])
	check(into.is_empty(), "or in another one (%s)" % ", ".join(into.slice(0, 5)))
	var names: Dictionary = {}
	var bare := 0
	for q: Dictionary in parcels:
		if q.use in ["shop", "bar", "cafe"] and not String(q.id).is_empty():
			if String(q.get("name", "")) == "":
				bare += 1
			else:
				names[q.name] = int(names.get(q.name, 0)) + 1
	var brands: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/brands.json"))
	var chains: Dictionary = {}
	for id: String in brands:
		if not id.begins_with("_") and (brands[id] as Dictionary).has("chain"):
			chains[String(brands[id].text)] = true
	var twice: Array = []
	var branches := 0
	for k: String in names:
		if chains.has(k):
			branches = maxi(branches, int(names[k]))
		elif int(names[k]) > 1:
			twice.append("%s %d" % [k, names[k]])
	check(bare == 0 and names.size() > 60 and twice.is_empty(), "every shop has a name, %d of them, and only chains have one twice (%s)" % [names.size(), ", ".join(twice)])
	check(branches > 1 and branches <= 10, "a chain has %d branches at most" % branches)
	for style: String in Buildings._styles:
		check(Buildings.WALL.has(String(Buildings._styles[style].wall)) and Buildings._layouts.has(String(Buildings._styles[style].windows)), "style %s uses a wall and windows that exist" % style)
	for dir: String in DIRS:
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)
	done("BUILDINGS")
