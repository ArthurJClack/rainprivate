extends RefCounted
## Turns a map's source into res://baked/<map>/: one file per cell and detail level, one per far tile, and a manifest
## with the hash that peers compare when they join. Runs anywhere: the menu, the command line, a test. Call run() on a
## thread and read `progress`.

const Cells := preload("res://src/world/cells.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const Grid := preload("res://src/bake/ground_grid.gd")
const Terrain := preload("res://src/bake/terrain_bake.gd")
const Roads := preload("res://src/bake/road_bake.gd")
const Structures := preload("res://src/bake/structure_bake.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Buildings := preload("res://src/bake/buildings.gd")
const SewerBake := preload("res://src/bake/sewers.gd")
const Waterfront := preload("res://src/bake/waterfront.gd")
const City := preload("res://src/bake/city.gd")
const TestRoad := preload("res://src/bake/test_road.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const CellData := preload("res://src/world/cell_data.gd")
const Source := preload("res://src/world/cell_source.gd")

const VERSION := 127
const FAR_SPLIT := 3000.0          # far tiles show 16 m ground inside this, 32 m ground past it
const TOWN_IDS := ["fathom", "cannery", "waterfront", "old_mill", "campus", "northgate", "stadiums", "port", "hollow_hill", "lakeshore", "greenvale"]
## map -> its layout file, or the script that makes it up
const MAPS := {"skerrow": "res://assets/maps/skerrow/layout.json", "proving": "res://src/bake/test_road.gd", "waterfront": "res://src/bake/waterfront.gd",
	"halloway": "res://src/bake/city.gd"}
## Data a map reads besides the shared tables
const READS := {"waterfront": ["res://data/interiors.json", "res://data/districts/waterfront.json", "res://data/building_styles.json", "res://data/homes.json", "res://src/bake/homes.gd", "res://data/brands.json", "res://data/trade_names.json", "res://src/core/trades.gd", "res://data/signs.json", "res://data/sign_letters.json", "res://src/bake/sign_kit.gd", "res://data/scenes.json", "res://src/bake/scenes.gd", "res://src/bake/grime.gd", "res://src/bake/buildings.gd", "res://src/interiors/plan.gd", "res://src/interiors/suite.gd", "res://src/interiors/inn.gd", "res://data/interiors/kits.json", "res://data/interiors/pieces.json"],
	"halloway": ["res://data/interiors.json", "res://data/districts/waterfront.json", "res://data/districts/halloway.json", "res://data/building_styles.json", "res://data/homes.json", "res://src/bake/homes.gd", "res://data/brands.json", "res://data/trade_names.json", "res://src/core/trades.gd", "res://data/signs.json", "res://data/sign_letters.json", "res://src/bake/sign_kit.gd", "res://data/scenes.json", "res://src/bake/scenes.gd", "res://src/bake/grime.gd", "res://src/bake/buildings.gd", "res://src/interiors/plan.gd", "res://src/interiors/suite.gd", "res://src/interiors/inn.gd", "res://data/interiors/kits.json", "res://data/interiors/pieces.json", "res://src/bake/waterfront.gd", "res://data/shoreline.json", "res://src/bake/shoreline.gd", "res://data/landings.json", "res://src/bake/landings.gd", "res://data/forecourts.json", "res://src/bake/forecourt.gd"]}

var progress := 0.0
var stage := ""
var out_dir := ""
var kept := 0                      # files the last bake could leave as they were
var _old: Dictionary = {}          # file -> what went into it last time (made_of), "" = nothing came of it
var _new: Dictionary = {}


static func dir_of(map: String) -> String:
	return ("user://baked/" if OS.has_feature("template") else "res://baked/") + map       # an exported game can't write to res://


static func manifest(map: String) -> Dictionary:
	var p := dir_of(map) + "/manifest.json"
	if not FileAccess.file_exists(p):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}


## What a fresh bake of this map would be called. Two peers with the same key have the same world.
static func key_of(map: String) -> String:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	c.update(("%s v%d" % [map, VERSION]).to_utf8_buffer())
	for f: String in [String(MAPS[map]), "res://data/surfaces.json", "res://data/road_classes.json"] + (READS.get(map, []) as Array):
		c.update(FileAccess.get_file_as_bytes(f))
	return c.finish().hex_encode().left(16)


static func up_to_date(map: String) -> bool:
	return _baked(map) and Textures.packed()


static func _baked(map: String) -> bool:
	return map == "" or String(manifest(map).get("key", "")) == key_of(map)       # the test city needs no bake


## A map's raw data, road graph included.
static func source_of(map: String) -> MapSource:
	match map:
		"proving": return TestRoad.make(map)
		"waterfront": return Waterfront.make(map)
		"halloway": return City.make(map)
	return MapSource.from_layout(map, String(MAPS[map]))


## Bakes whatever is missing. Blocks until done. Returns an Error.
func run(map: String) -> int:
	if not Textures.packed():
		stage = "PACKING TEXTURES"
		var err := Textures.pack()
		if err != OK:
			return err
	if _baked(map):
		return OK
	stage = "READING THE MAP"
	var src := source_of(map)
	if src == null:
		return ERR_PARSE_ERROR
	return bake(src, dir_of(map), key_of(map))


func bake(src: MapSource, dir: String, key: String) -> int:
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	# The manifest goes first and comes back last, so a bake that dies halfway is never taken for a finished one.
	# Cells whose ground, roads and buildings come out the same as last time keep their files, so a change in one
	# neighborhood only writes that one again. The list of what went in lives and dies with the manifest.
	DirAccess.remove_absolute(dir + "/manifest.json")
	_old = {}
	_new = {}
	kept = 0
	var known: Variant = FileAccess.open(dir + "/made_of.bin", FileAccess.READ).get_var() if FileAccess.file_exists(dir + "/made_of.bin") else null
	if known is Dictionary and int((known as Dictionary).get("version", 0)) == VERSION:
		_old = known
	DirAccess.remove_absolute(dir + "/made_of.bin")
	if _old.is_empty():
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)
	stage = "SHAPING THE GROUND"
	progress = 0.02
	Terrain.prepare()
	if not src.parcels.is_empty():
		src.holes = Buildings.holes(src)
		SewerBake.lay(src)
		Buildings.drains(src)
	var grid := Grid.new(src)
	stage = "LAYING ROADS"
	progress = 0.3
	var full: Dictionary = {}      # cell -> Merge
	var low: Dictionary = {}
	for table: Dictionary in [full, low]:
		var roads := Roads.new(src.graph, table, func(x: float, z: float) -> bool: return String(src.district(x, z).id) in TOWN_IDS)
		if not src.pads.is_empty():
			roads.ground = grid.height
		roads.fine = table == full
		roads.holes = src.holes
		roads.plant(src.street_trees)
		roads.bake()
	stage = "PUTTING UP BUILDINGS"
	progress = 0.45
	var trees := 0
	for table: Dictionary in [full, low]:
		var s := Structures.new(grid, table)
		for i in src.buildings.size():
			s.building(src.buildings[i], i)
		for i in src.trees.size():
			trees += int(s.tree(src.trees[i], i, table == full))
		for c: PackedVector3Array in src.creeks:
			s.creek(c)
		for p: Dictionary in src.ponds:
			s.pond(p)
		for p: Dictionary in src.piers:
			s.pier(p)
		if not src.pads.is_empty():
			Buildings.new(src, table, table == full).bake()
		if src.highway != null:
			src.highway.call(&"draw", table, table == full)
	stage = "WRITING CELLS"
	progress = 0.6
	# Far tiles read the low cells' mergers, and writing a low cell closes its merger, so the tiles go first.
	var tiles: Array = []
	var jobs: Array = []
	for tx in grid.tiles.x:
		for tz in grid.tiles.y:
			var t := grid.tile0 + Vector2i(tx, tz)
			tiles.append([t, Source.FAR])
			for cx in Cells.PER_TILE:
				for cz in Cells.PER_TILE:
					var c := t * Cells.PER_TILE + Vector2i(cx, cz)
					jobs.append([c, Source.FULL])
					jobs.append([c, Source.LOW])
	var written: Array = []
	for batch: Array in [tiles, jobs]:
		var err := _write_all(batch, grid, full, low, written, tiles.size() + jobs.size())
		if err != OK:
			return err
	written.sort()
	var used: Dictionary = {"places.json": true, "sea.bin": true}
	for f: String in written:
		used[f] = true
	for f: String in DirAccess.get_files_at(dir):
		if not used.has(f):
			DirAccess.remove_absolute(dir + "/" + f)
	_new.version = VERSION
	var list := FileAccess.open(dir + "/made_of.bin", FileAccess.WRITE)
	if list != null:
		_new.sort()                    # the threads finish in any order
		list.store_var(_new)
		list.close()
	var places := FileAccess.open(dir + "/places.json", FileAccess.WRITE)
	if places == null:
		return FileAccess.get_open_error()
	src.places.roads = src.graph.to_data()
	places.store_string(JSON.stringify(src.places))
	places.close()
	var bed := FileAccess.open(dir + "/sea.bin", FileAccess.WRITE)
	if bed == null:
		return FileAccess.get_open_error()
	bed.store_var(_bed(src))
	bed.close()
	var f := FileAccess.open(dir + "/manifest.json", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({"map": src.name, "key": key, "files": written, "roads": src.graph.edges.size(),
		"buildings": src.buildings.size() + src.parcels.size(), "trees": trees / 2}))
	f.close()
	stage = "DONE"
	progress = 1.0
	return OK


## The shape of the bottom for src/world/sea.gd: a quarter of a million points at most.
static func _bed(src: MapSource) -> Dictionary:
	var wide := maxf(src.nx - 1, src.nz - 1) * src.cell
	var cell := maxf(src.cell, wide / 500.0)
	var w := int((src.nx - 1) * src.cell / cell) + 1
	var h := int((src.nz - 1) * src.cell / cell) + 1
	var y := PackedFloat32Array()
	y.resize(w * h)
	for j in h:
		for i in w:
			y[j * w + i] = src.height(src.x0 + minf(i * cell, wide - 0.01), src.z0 + minf(j * cell, wide - 0.01))
	return {"x0": src.x0, "z0": src.z0, "w": w, "h": h, "cell": cell, "y": y}


func _write_all(jobs: Array, grid: Grid, full: Dictionary, low: Dictionary, written: Array, total: int) -> int:
	var errors: Array = []
	var lock := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var job: Array = jobs[i]
		var file := file_name(job[0], int(job[1]))
		var sum := made_of(grid, job[0], int(job[1]), full, low)
		var same: bool = _old.get(file, "") == sum
		var data: CellData = null
		var err := OK
		if not same:
			data = _square(grid, job[0], int(job[1]), full, low)
			err = OK if data == null else data.save(out_dir + "/" + file)
		lock.lock()
		if same:
			kept += 1
		_new[file] = sum
		if data == null and not same:
			_new[file + "?"] = true    # looked at, and nothing there
		elif same and _old.has(file + "?"):
			_new[file + "?"] = true
		if err != OK:
			errors.append(err)
		elif not _new.has(file + "?"):
			written.append(file)
		progress += 0.38 / total
		lock.unlock(), jobs.size(), -1, true, "bake cells")
	WorkerThreadPool.wait_for_group_task_completion(task)
	return OK if errors.is_empty() else int(errors[0])


static func file_name(coord: Vector2i, detail: int) -> String:
	return "%s_%d_%d.cell" % [["", "low", "full", "far"][detail], coord.x, coord.y]


## A sum of everything _square() reads for this file.
static func made_of(grid: Grid, coord: Vector2i, detail: int, full: Dictionary, low: Dictionary) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var size := Cells.TILE if detail == Source.FAR else Cells.SIZE
	var steps := int(size / Grid.STEP)
	var i0 := int((coord.x * size - grid.x0) / Grid.STEP)
	var j0 := int((coord.y * size - grid.z0) / Grid.STEP)
	for j in range(maxi(j0 - 1, 0), mini(j0 + steps + 1, grid.nz - 1) + 1):       # one more all round, for the slopes
		ctx.update(grid.h.slice(j * grid.nx + maxi(i0 - 1, 0), j * grid.nx + mini(i0 + steps + 1, grid.nx - 1) + 1).to_byte_array())
	var twice := int(Grid.STEP / Grid.SURF)
	for j in range(maxi(j0 * twice - 1, 0), mini((j0 + steps) * twice + 1, grid.sz)):
		ctx.update(grid.surf.slice(j * grid.sx + maxi(i0 * twice - 1, 0), j * grid.sx + mini((i0 + steps) * twice + 1, grid.sx)))
	if detail == Source.FAR:
		for cx in Cells.PER_TILE:
			for cz in Cells.PER_TILE:
				var c := coord * Cells.PER_TILE + Vector2i(cx, cz)
				if low.has(Cells.pack(c.x, c.y)):
					ctx.update(PackedByteArray([cx, cz]))
					(low[Cells.pack(c.x, c.y)] as Merge).sum_up(ctx)
	else:
		var m: Merge = (full if detail == Source.FULL else low).get(Cells.pack(coord.x, coord.y))
		if m != null:
			m.sum_up(ctx)
	return ctx.finish().hex_encode()


## Everything in one square, or null if it is only deep sea.
static func _square(grid: Grid, coord: Vector2i, detail: int, full: Dictionary, low: Dictionary) -> CellData:
	var d := CellData.new()
	var size := Cells.TILE if detail == Source.FAR else Cells.SIZE
	var i0 := int((coord.x * size - grid.x0) / Grid.STEP)
	var j0 := int((coord.y * size - grid.z0) / Grid.STEP)
	if detail == Source.FAR:
		var near := _ground_part(grid, i0, j0, 128, 2)
		if near.is_empty():
			return null
		var far := _ground_part(grid, i0, j0, 128, 3)
		near.reach = FAR_SPLIT
		near.margin = 60.0
		far.begin = FAR_SPLIT
		d.parts = [near, far]
		var all := Merge.new()
		for cx in Cells.PER_TILE:
			for cz in Cells.PER_TILE:
				var c := coord * Cells.PER_TILE + Vector2i(cx, cz)
				if low.has(Cells.pack(c.x, c.y)):
					_absorb(all, low[Cells.pack(c.x, c.y)], Vector3(cx, 0, cz) * Cells.SIZE)
		d.parts.append_array(all.commit())
		return d
	var ground := _ground_part(grid, i0, j0, 32, 0 if detail == Source.FULL else 1)
	var m: Merge = (full if detail == Source.FULL else low).get(Cells.pack(coord.x, coord.y))
	if ground.is_empty() and m == null:
		return null
	d.parts = [ground] if not ground.is_empty() else []
	if detail == Source.FULL:
		d.ground = Terrain.collider(grid, i0, j0)
		d.surfaces = Terrain.surfaces(grid, coord.x, coord.y)
		if m != null:
			var solid := PackedVector3Array()
			var kinds := PackedByteArray()
			for mat: StringName in [&"road", &"verge", &"ground", &"concrete", &"walk", &"tarmac", &"facade", &"roof", &"planks", &"inner", &"paint", &"glow"]:
				m.faces(mat, solid, kinds)
			solid.append_array(m.blocks)
			kinds.append_array(m.block_kinds)
			d.solid = solid
			d.kinds = kinds
	if m != null:
		d.parts.append_array(m.commit())
	return d


## A low cell's contents again, shifted into its tile. Only the trees' far shapes and the shells, never small props.
static func _absorb(into: Merge, from: Merge, by: Vector3) -> void:
	var xf := Transform3D(Basis(), by)
	for cls: int in from._slots:
		if cls == Merge.Class.PROPS:
			continue
		for mat: StringName in from._slots[cls]:
			into.add(mat, cls, Merge.arrays_of(from._slots[cls][mat]), xf)
	for cls: int in from._copies:
		if cls == Merge.Class.PROPS:
			continue
		for key: StringName in from._copies[cls]:
			var c: Dictionary = from._copies[cls][key]
			for t: Transform3D in c.xforms:
				into.copy(key, cls, c.parts, xf * t)


static func _ground_part(grid: Grid, i0: int, j0: int, steps: int, lod: int) -> Dictionary:
	var a := Terrain.mesh(grid, i0, j0, steps, lod)
	if a.is_empty():
		return {}
	return {"surfaces": [[&"ground", a]], "reach": 0.0, "margin": 0.0, "multi": PackedFloat32Array()}
