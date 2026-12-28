extends "res://src/bake/waterfront.gd"
## All of Port Halloway and Greenvale as map data: the waterfront where it always was, and round it the neighborhoods of
## data/districts/halloway.json, with the interstate, the lake, the bridges and the port between them. Every neighborhood
## is a part: the same kind of table as waterfront.json, worked on by the same code (_use() swaps `d`).
##
## The ground: inside a part it is that part's street profile, elsewhere it runs smoothly from one to the next, with a
## few hills. Water is dug out last.

const Shoreline := preload("res://src/bake/shoreline.gd")
const Forecourt := preload("res://src/bake/forecourt.gd")
const Grounds := preload("res://src/bake/grounds.gd")
const Landings := preload("res://src/bake/landings.gd")
const Buildings := preload("res://src/bake/buildings.gd")
const Homes := preload("res://src/bake/homes.gd")
const Yards := ["parking", "gas", "charge", "wash", "impound"]
const Roads := preload("res://src/bake/road_bake.gd")
const Highway := preload("res://src/bake/highway.gd")
const CITY := "res://data/districts/halloway.json"
const LATTICE := 16.0              # m between the points the land between the parts is worked out at
const RASTER := 4.0                # m, squares of _road
const HASH := 4.0
const LANE_OUT := 14.0             # m a ramp's end lies from the middle of its half of the freeway, for the first bit
const RAMP := 270.0                # m
const RAMP_WIDTH := 5.0
const SPAN := 16.0                 # m on both sides of the middle that swing up: src/world/drawbridge.gd
const BOXES := ["a5432f", "2f5d8a", "3d6b4f", "b8862f", "8d9396", "6b3a5a", "c46a2c", "40474d"]      # shipping lines
const CROPS := {"tulips": ["c22f3a", "e0b32e", "b0489a", "e8e2d4"], "berries": ["2f4a26", "3a5a2c"], "hay": []}

var c: Dictionary                  # halloway.json
var _quays: Array = []              # the landings of its ferries
var _courts: Array = []              # [district, Rect2, block]: paving between a street and what stands far back from it
var _yards: Array[Landings] = []    # and what lies behind each
var parts: Array[Dictionary] = []  # {d, knots, nodes: Vector2i -> node, rect, id, made: built here}
var _spots: Dictionary = {}        # what stands about, by HASH square
var _road: Dictionary = {}         # RASTER squares with a road on them, or right beside one
var _field := PackedFloat32Array() # LATTICE heights
var _fw := 0
var _ends: Dictionary = {}         # freeway -> {in: node, out: node} at its first point
var _none := Rect2()


const FORECOURTS := ["campus", "northgate"]      # the viaduct takes that room in the others
const PIER_HALF := 7.6                # m, half as wide as the pier of a car ferry
const BANK := 14.0                   # m the ground takes from beside a launch ramp to what it was


static func make(name: String) -> MapSource:
	return new()._make(name)


func _make(name: String) -> MapSource:
	c = JSON.parse_string(FileAccess.get_file_as_string(CITY))
	super(name)
	_viaduct_ends()
	_use(parts[0])
	for p in parts.slice(1):
		_use(p)
		_blocks(p)
		_street_life(p)
		_wires(p)
		_curb_parking(p)
	_use(parts[0])
	_signals()
	_port()
	_bridges()
	_landmarks()
	_woods()
	_farms()
	_highways()
	_quay_wall(-240.0, -3300.0, -712.0)
	_quay_wall(-240.0, 712.0, 1470.0)
	_quay_wall(float(c.port.x), 1612.0, 2420.0)
	for l in _yards:
		l.dress(self)
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Forecourt.PATH))
	for f: Array in _courts:
		_use(f[0])
		Forecourt.dress(self, rows[f[0].id], f[1], f[2])
	var behind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Grounds.PATH))
	for p in parts:
		if not (behind.grounds as Dictionary).has(p.id):
			continue
		_use(p)
		for i in (d.columns as Array).size():
			for j in (d.streets as Array).size() - 1:
				if _is_open(p, i, j).is_empty():
					Grounds.dress(self, behind, "%s_%d_%d" % [p.id, i, j], i, Yards)
	for p in parts:
		if p.d.has("belt") or p.id == "waterfront":
			continue
		_use(p)
		for lot: Dictionary in s.parcels:
			if lot.use == "parking" and absf((lot.face as Vector2).x) > 0.5 and String(lot.id).begins_with(p.id + "_"):
				Grounds.lot(self, lot)
	var crossings: Array = []          # under the viaduct, from street to street
	for p in parts:
		if float((p.d.avenues as Array)[0].x) == -210.0:
			for st: Dictionary in p.d.streets:
				if absf(float(st.z)) < float(c.viaduct_end) and not crossings.has(float(st.z)):
					crossings.append(float(st.z))
	crossings.sort()
	_use(parts[0])
	Grounds.strip(self, behind, range(crossings.size() - 1).map(func(k: int) -> Array: return [crossings[k], crossings[k + 1]]),
		func(x: float, z: float) -> bool: return (_road_at(x, z) != 1 or x < -195.9) and not _ramp_over(x, z) and _free(x, z, 1.0))
	_use(parts[0])
	_sheet()
	return s


## The table everything inherited works from.
func _use(p: Dictionary) -> void:
	d = p.d
	_knots = p.knots


func _start_parts() -> void:
	d.viaduct.end = float(c.viaduct_end)
	parts.append({"id": "waterfront", "d": d, "knots": _knots, "nodes": {}, "rect": Rect2(-240.0, -712.0, 662.0, 1424.0), "made": false})
	s.towns = [{"x": 0.0, "z": 0.0, "id": "waterfront", "agency": "city"}]
	var rows: Array = c.districts
	# North and south of the slice the waterfront's own table has only shells: the same streets, built out here.
	for z: Array in [["belt_n", [0, 1, 2]], ["belt_s", [8, 9, 10]]]:
		var b := d.duplicate(true)
		b.merge({"id": z[0], "agency": "city", "dress": "busy", "seed": int(d.seed) + (z[1] as Array)[0] + 1, "alley_width": 0.0, "belt": true}, true)
		b.streets = (z[1] as Array).map(func(k: int) -> Dictionary: return {"name": d.streets[k].name, "z": d.streets[k].z, "join": ["waterfront", k]})
		rows.append(b)
	for row: Dictionary in rows:
		row.merge({"walk": d.walk, "street_width": d.street_width, "alley_width": d.alley_width, "special": [], "beats": d.beats, "slice": 1.0e6, "edge": 1.0e6, "shore": -1.0e6, "open": []})
		if row.has("belt"):
			row.special = []
		d = row
		_knots = []
		_profile()
		var av: Array = d.avenues
		var st: Array = d.streets
		var x := float(av[0].x)
		var z := float(st[0].z)
		var rect := Rect2(x - 16.0, z - 14.0, float(av[-1].x) - x + 32.0, float(st[-1].z) - z + 28.0)
		parts.append({"id": row.id, "d": row, "knots": _knots, "nodes": {}, "rect": rect, "made": not row.has("belt")})
		if not row.has("belt"):
			var mid := rect.get_center()
			s.towns.append({"x": mid.x, "z": mid.y, "id": row.id, "agency": row.agency})
	_use(parts[0])


func _part(id: String) -> Dictionary:
	for p in parts:
		if p.id == id:
			return p
	push_error("city: no district " + id)
	return {}


# ----------------------------------------------------------------------------------------------------------- ground
static func _on(knots: Array, x: float) -> float:
	if x <= float(knots[0][0]):
		return knots[0][1]
	for i in knots.size() - 1:
		if x <= float(knots[i + 1][0]):
			return lerpf(knots[i][1], knots[i + 1][1], (x - float(knots[i][0])) / (float(knots[i + 1][0]) - float(knots[i][0])))
	return knots[knots.size() - 1][1]


func _land() -> void:
	_start_parts()
	var b: Array = c.bounds
	s.cell = CELL
	s.x0 = float(b[0])
	s.z0 = float(b[1])
	s.nx = int((float(b[2]) - s.x0) / CELL) + 1
	s.nz = int((float(b[3]) - s.z0) / CELL) + 1
	s.outside = -30.0
	var bumps := FastNoiseLite.new()
	bumps.seed = int(d.seed)
	bumps.frequency = 0.009
	var hills := FastNoiseLite.new()
	hills.seed = int(d.seed) + 1
	hills.frequency = 0.0017
	_fw = int((float(b[2]) - s.x0) / LATTICE) + 2
	var fh := int((float(b[3]) - s.z0) / LATTICE) + 2
	var lattice := _rows(fh, func(j: int) -> PackedFloat32Array: return _field_row(s.z0 + j * LATTICE, hills))
	_field = PackedFloat32Array()
	for row: PackedFloat32Array in lattice:
		_field.append_array(row)
	var ids := {}
	for id: String in ["concrete", "grass", "forest_floor", "sand", "mud", "dirt", "gravel_hard"]:
		ids[id] = Surfaces.index(id)
	_ferry_ends()                      # known before several threads ask
	var rows := _rows(s.nz, func(j: int) -> Array: return _land_row(s.z0 + j * CELL, bumps, ids))
	s.heights = PackedFloat32Array()
	s.splat = PackedByteArray()
	for row: Array in rows:
		s.heights.append_array(row[0])
		s.splat.append_array(row[1])


static func _rows(n: int, fn: Callable) -> Array:
	var out: Array = []
	out.resize(n)
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: out[i] = fn.call(i), n, -1, true, "bake")
	WorkerThreadPool.wait_for_group_task_completion(task)
	return out


## Heights between the parts: each one pulls the harder the closer it is, and so do the freeways.
func _field_row(z: float, hills: FastNoiseLite) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_fw)
	for i in _fw:
		var x := s.x0 + i * LATTICE
		var sum := 0.0
		var by := 0.0
		var near := INF
		for p in parts:
			var r: Rect2 = p.rect
			var qx := clampf(x, r.position.x, r.end.x)
			var away := Vector2(x - qx, z - clampf(z, r.position.y, r.end.y)).length()
			near = minf(near, away)
			var w := 1.0 / pow(away + 6.0, 3.0)
			sum += _on(p.knots, qx) * w
			by += w
		for f: Dictionary in c.freeways:
			var line: Array = f.line
			for k in line.size() - 1:
				if int(line[k][3]) == 1 or int(line[k + 1][3]) == 1:
					continue
				var a := Vector2(float(line[k][0]), float(line[k][2]))
				var e := Vector2(float(line[k + 1][0]), float(line[k + 1][2]))
				var t := clampf((Vector2(x, z) - a).dot(e - a) / (e - a).length_squared(), 0.0, 1.0)
				var away := maxf(a.lerp(e, t).distance_to(Vector2(x, z)) - 40.0, 0.0)
				near = minf(near, away)
				var w := 1.0 / pow(away + 6.0, 3.0)
				sum += lerpf(float(line[k][1]), float(line[k + 1][1]), t) * w
				by += w
		var wild := smoothstep(60.0, 340.0, near)
		var edge := maxf(maxf(-3584.0 + 420.0 - z, z - 2560.0 + 420.0), x - 5120.0 + 420.0) / 420.0
		var y := sum / by + (hills.get_noise_2d(x, z) + 0.35) * 26.0 * wild
		if x > 0.0:
			y += 70.0 * smoothstep(0.0, 1.0, edge) * smoothstep(40.0, 260.0, near)      # so nobody looks over the edge of the world
		out[i] = maxf(y, 2.4)
	return out


func _between(x: float, z: float) -> float:
	var u := (x - s.x0) / LATTICE
	var v := (z - s.z0) / LATTICE
	var i := int(u)
	var j := int(v)
	u -= i
	v -= j
	var at := j * _fw + i
	return lerpf(lerpf(_field[at], _field[at + 1], u), lerpf(_field[at + _fw], _field[at + _fw + 1], u), v)


## m the ground lies lower beside a freeway: a swale down the middle, a ditch on either side.
func _ditch(x: float, z: float) -> float:
	for f: Dictionary in c.freeways:
		var a := _v(f.line[0])
		var north := absf(_v(f.line[1]).z - a.z) > 1.0
		var off := absf(x - a.x if north else z - a.z)
		if off > 45.0:
			continue
		var at := z - a.z if north else x - a.x
		if at < 30.0 or at > _long(f) - 30.0 or _is_deck(f, at) or _is_deck(f, at - 30.0):
			continue
		var gap := float(f.gap) * 0.5
		if off < gap:
			return 0.85 * (1.0 - smoothstep(0.0, gap, off))
		var out := off - gap - 10.0 - 9.5
		return 0.95 * (1.0 - smoothstep(0.0, 6.0, absf(out)))
	return 0.0


func _shore(z: float) -> float:
	return -240.0 if z < 1541.0 else float(c.port.x)


func _land_row(z: float, bumps: FastNoiseLite, ids: Dictionary) -> Array:
	var ys := PackedFloat32Array()
	var kinds := PackedByteArray()
	ys.resize(s.nx)
	kinds.resize(s.nx)
	var here: Array = []               # the parts on this row
	for p in parts:
		var r: Rect2 = p.rect
		if z > r.position.y - 60.0 and z < r.end.y + 60.0:
			here.append(p)
	var shore := _shore(z)
	var quay := z > -3300.0 and z < 1470.0 or z > 1612.0 and z < 2420.0
	var port := z > 1606.0 and z < 2420.0
	var fields: Array = (c.farms as Array).filter(func(f: Dictionary) -> bool: return z > float(f.rect[1]) and z < float(f.rect[3]))
	var ramps_: Array = (c.launches as Array).filter(func(p: Dictionary) -> bool: return absf(z - float(p.z)) < float(p.half) + BANK + 2.0)
	var piers: Array = _ferry_ends().filter(func(e: Dictionary) -> bool: return absf(z - float(e.z)) < PIER_HALF + BANK + 2.0)
	var yards: Array[Landings] = _yards.filter(func(l: Landings) -> bool: return absf(z - l.shore.y) < 60.0)
	var first: Dictionary = parts[0]
	for i in s.nx:
		var x := s.x0 + i * CELL
		var n := bumps.get_noise_2d(x, z)
		var y := 0.0
		var id: int = ids.grass if n < 0.02 else ids.forest_floor
		if x <= shore:
			# A shelf by the quay, then down to where nothing needs a floor.
			y = lerpf(float(first.d.sea), -26.0, smoothstep(shore - 190.0, shore - 420.0, x)) + n
			if not quay:
				y = lerpf(2.4, y, smoothstep(shore, shore - 70.0, x))
			id = ids.mud
			var beach := _beach(x, z)
			if beach > y:
				y = beach
			if y > -0.55 + n * 0.6:
				id = ids.sand
		else:
			y = _between(x, z) - _ditch(x, z)
			for p in here:
				var r: Rect2 = p.rect
				var away := maxf(maxf(maxf(r.position.x - x, x - r.end.x), maxf(r.position.y - z, z - r.end.y)), 0.0)
				if away >= 60.0:
					continue
				y = lerpf(_on(p.knots, x) - 0.4, y, smoothstep(0.0, 60.0, away))
				if away <= 0.0:
					id = ids.grass if p.d.get("trees", false) else ids.concrete
			if x < -214.0 or port and x < -196.0:      # what lies along the water is flat
				y = 3.2
				id = ids.concrete
			var up := _hill_at(x, z)
			if up > 0.0:
				y = _hill_top(y, up, n)
				id = ids.forest_floor if n > 0.02 and up < 0.93 else ids.grass
			for f: Dictionary in fields:
				if x > float(f.rect[0]) and x < float(f.rect[2]):
					id = ids.grass if f.crop == "hay" else ids.dirt
		for w: Dictionary in c.water:
			var r: Array = w.rect
			var wob := n * 34.0 if float(w.slope) > 30.0 else n * 4.0
			var into := minf(minf(x - float(r[0]), float(r[2]) - x), minf(z - float(r[1]), float(r[3]) - z)) + wob * float(x > -200.0)
			if into > 0.0 and y > float(w.floor):
				y = lerpf(y, float(w.floor) + n, smoothstep(0.0, float(w.slope), into))
				if y < 1.3 + n * 0.8:
					id = ids.sand if y > -1.0 else ids.mud
		for p: Dictionary in ramps_:
			var at := _to_water(p, x, z, y)
			if at != y:
				y = at
				id = ids.dirt if absf(z - float(p.z)) < float(p.half) + 2.5 and y > 0.4 else id
		for l in yards:
			if absf(x - l.shore.x) < 80.0:
				var made := l.ground(x, z, y)
				y = made[0]
				if made[1] != "":
					id = ids[made[1]]
		for e: Dictionary in piers:        # the ground stays under the pier of a ferry
			var way := signf(float(e.hinge) - float(e.shore))
			var out := (x - float(e.shore)) * way
			if out > -4.0 and out < absf(float(e.hinge) - float(e.shore)) + 30.0 and y > float(e.y) - 1.1:
				y = lerpf(float(e.y) - 1.1, y, smoothstep(0.0, BANK, absf(z - float(e.z)) - PIER_HALF - 2.0))
		ys[i] = y
		kinds[i] = id
	return [ys, kinds]


## The ground beside a launch ramp and the way down to it: even with that, and no higher.
func _to_water(p: Dictionary, x: float, z: float, y: float) -> float:
	var out := (x - float(p.x)) * float(p.way)      # m past the top of the ramp
	var road := (float(p.x) - float(p.from)) * float(p.way)
	if out < -road or out > (float(p.y) - float(p.low)) * float(p.slope) + 1.5:
		return y
	var line := lerpf(float(p.y), float(p.road), clampf(-out / road, 0.0, 1.0)) if out < 0.0 else float(p.y) - maxf(out - 1.5, 0.0) / float(p.slope)
	line -= 0.42
	if y < line and out > 0.0:         # out there it stands on piles
		return y
	return lerpf(line, y, smoothstep(0.0, BANK, absf(z - float(p.z)) - float(p.half) - 2.0))


func _launches() -> Array:
	return super() + (c.launches as Array)


## Every landing there is, with the z of the street it lies at the end of.
func _ferry_ends() -> Array:
	if _quays.is_empty():
		var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Landings.PATH))
		for f: Dictionary in c.get("crossings", []):
			for e: Dictionary in f.ends:
				var of: Dictionary = _part(String(e.from[0])).d
				var st: Array = of.streets
				var road: Dictionary = of.avenues[int(e.from[1])]
				var j := int(e.from[2])
				e.z = float(st[j if j >= 0 else st.size() + j].z)
				_quays.append(e)
				_yards.append(Landings.new(rows, e, float(road.x), float(road.y)))
	return _quays


## The two landings of a car ferry (src/world/ferry.gd): a road from the last street to the water, and on along a pier.
func _ferry_roads(f: Dictionary) -> void:
	var g := s.graph
	for e: Dictionary in f.ends:
		var from := _node_of(e.from)
		var a: Vector3 = g.nodes[from].pos
		var y := float(e.y) + 0.06
		var on := g.add_node(Vector3(float(e.shore), y, a.z))
		var off := g.add_node(Vector3(float(e.hinge), y, a.z))
		var more := {"name": f.name, "width": 8.0, "juris": String(_part(String(e.from[0])).d.get("agency", "city"))}
		g.add_edge(from, on, "street", _spaced(a, g.nodes[on].pos, 20.0), more)
		var over := more.duplicate()
		over.deck = "pier"
		g.add_edge(on, off, "street", _spaced(g.nodes[on].pos, g.nodes[off].pos, 9.0), over)
		e.node = off


## The piers of those, and what stands on them. Rails on both sides, a walk beside the road, a booth, a shelter with benches,
## and piles that lead the boat in and hold it.
func _ferry_piers() -> void:
	const OFF := 2.6                   # m from the hinge to the ladders
	for f: Dictionary in c.get("crossings", []):
		var ends: Array = []
		for e: Dictionary in f.ends:
			var x0 := float(e.shore)
			var x1 := float(e.hinge)
			var y := float(e.y)
			var z := float(e.z)
			var way := signf(x1 - x0)
			var long := absf(x1 - x0)
			var mid := (x0 + x1) * 0.5
			var green := Color(0.1, 0.28, 0.24)
			_box("concrete", Vector3(long, 0.7, PIER_HALF * 2.0), Vector3(mid, y - 0.35, z), Color(0.66, 0.66, 0.63))
			_box("concrete", Vector3(0.5, 2.6, PIER_HALF * 2.0), Vector3(x1 - way * 0.25, y - 1.7, z), Color(0.5, 0.5, 0.47))
			_box("concrete", Vector3(12.0, 0.5, PIER_HALF * 2.0), Vector3(x0 - way * 5.9, y - 0.5, z), Color(0.6, 0.6, 0.57))
			var out := 3.0
			while out < long:
				for k: float in [-1.0, -0.33, 0.33, 1.0]:
					_box("pile", Vector3(0.7, 22.0, 0.7), Vector3(x0 + way * out, y - 11.6, z + k * (PIER_HALF - 0.6)), Color(0.17, 0.13, 0.095))
				out += 9.0
			for k: float in [-1.0, 1.0]:       # rails, and a curb between the road and the walk
				var at := z + k * (PIER_HALF - 0.12)
				for run: Vector2 in [Vector2(0.1, long - OFF - 0.55), Vector2(long - OFF + 0.55, long - 0.1)]:      # open where the ladder comes up
					for h: float in [0.45, 0.75, 1.05]:
						_box("paint", Vector3(run.y - run.x, 0.08, 0.08), Vector3(x0 + way * (run.x + run.y) * 0.5, y + h, at), PALE)
					var n := maxi(roundi((run.y - run.x) / 3.0), 1)
					for i in n + 1:
						_box("paint", Vector3(0.1, 1.05, 0.1), Vector3(x0 + way * lerpf(run.x, run.y, float(i) / n), y + 0.52, at), PALE)
				_box("concrete", Vector3(long, 0.15, PIER_HALF - 4.3), Vector3(mid, y + 0.075, z + k * (4.3 + PIER_HALF) * 0.5), Color(0.74, 0.74, 0.7))
			var right := z + way * (PIER_HALF - 1.55)      # beside the lane that goes aboard
			var left := z - way * (PIER_HALF - 1.55)
			var up := y + 0.15
			_box("paint", Vector3(2.2, 2.5, 1.7), Vector3(x1 - way * 22.0, up + 1.25, right), green)      # who takes the fares sits in here
			_box("glow", Vector3(1.5, 0.8, 1.74), Vector3(x1 - way * 22.0, up + 1.6, right), Color(0.9, 0.8, 0.55), Basis(), Merge.Class.ALWAYS, Vector2(0.7, 0))
			_box("paint", Vector3(2.9, 0.2, 2.4), Vector3(x1 - way * 22.0, up + 2.6, right), PALE)
			for k: float in [-1.0, 1.0]:       # a roof to wait under
				_box("paint", Vector3(0.12, 2.5, 0.12), Vector3(x1 - way * 14.0 + k * 2.9, up + 1.25, left - way * 0.9), green)
				_box("paint", Vector3(0.08, 2.0, 1.7), Vector3(x1 - way * 14.0 + k * 2.95, up + 1.15, left - way * 0.05), Color(0.35, 0.42, 0.42))
			_box("paint", Vector3(6.4, 0.14, 2.5), Vector3(x1 - way * 14.0, up + 2.56, left - way * 0.1), green)
			_box("glow", Vector3(4.6, 0.05, 0.22), Vector3(x1 - way * 14.0, up + 2.47, left - way * 0.1), Color(0.9, 0.95, 0.85), Basis(), Merge.Class.ALWAYS, Vector2(1.8, 0))
			for k: float in [-1.4, 1.4]:
				_seat(Vector3(x1 - way * 14.0 + k, up, left - way * 0.6), 0.0 if way < 0.0 else PI)
			var i := 14.0                      # lamps along the walk
			while i < long:
				_copy("lamp_low", Vector3(x0 + way * i, up, z - way * (PIER_HALF - 0.5)), 0.0 if way > 0.0 else PI)
				i += 24.0
			for k: float in [-1.0, 1.0]:       # towers the span hangs on
				_box("paint", Vector3(0.9, 9.6, 0.9), Vector3(x1 + way * 21.4, y + 1.8, z + k * 5.4), green)
				_box("pile", Vector3(1.4, 20.0, 1.4), Vector3(x1 + way * 21.4, y - 13.0, z + k * 5.4), Color(0.17, 0.13, 0.095))
				for n in 4:                    # and the piles the boat slides in between
					var at := Vector3(x1 + way * (27.0 + n * 7.0), -3.0, z + k * (8.55 + n * 0.45))
					for q in 3:
						_box("pile", Vector3(0.55, 19.0, 0.55), at + Vector3(way * (q - 1) * 0.62, -0.3 * (q % 2), k * 0.5 * float(q != 1)), Color(0.2, 0.15, 0.11))
					_box("planks", Vector3(1.9, 2.4, 0.18), at + Vector3(0, 6.6, -k * 0.32), Color(0.6, 0.55, 0.45))
					_box("paint", Vector3(1.95, 0.3, 1.5), at + Vector3(0, 9.4, k * 0.3), PALE)
			_box("paint", Vector3(0.9, 0.9, 11.7), Vector3(x1 + way * 21.4, y + 6.9, z), green)
			_ladder(Vector3(x1 - way * OFF, LOW, z + PIER_HALF + 0.25), up, Vector3.FORWARD)
			_ladder(Vector3(x1 - way * OFF, LOW, z - PIER_HALF - 0.25), up, Vector3.BACK)
			ends.append({"name": e.name, "x": x1, "y": y, "z": z, "way": way, "node": int(e.node)})
		s.places.get_or_add("crossings", []).append({"name": f.name, "vessels": f.vessels, "ends": ends})


## The ramps at the lake, and a strip of concrete from the road to each.
func _launch_ramps() -> void:
	super()
	_ferry_piers()
	for p: Dictionary in c.launches:
		var a := Vector3(float(p.from), float(p.road) + 0.12, float(p.z))
		var b := Vector3(float(p.x), float(p.y), float(p.z))
		var n := ceili(a.distance_to(b) / 9.0)
		var turn := Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x) if b.x > a.x else atan2(a.y - b.y, a.x - b.x))
		for i in n:
			var mid := a.lerp(b, (i + 0.5) / n)
			_box("concrete", Vector3(a.distance_to(b) / n - 0.03, 0.4, float(p.half) * 2.0), mid - turn.y * 0.2, Color(0.76, 0.76, 0.72), turn)


func _hill_top(foot: float, up: float, n: float) -> float:
	return lerpf(foot, float(parts[0].d.hill.top), up) + n * 3.0 * up * (1.0 - up) * 4.0


## m the finished ground stands at, near enough for what is only set down on it.
func _ground_at(x: float, z: float) -> float:
	return s.height(x, z)


# ------------------------------------------------------------------------------------------------------------ roads
func _roads() -> void:
	super()
	var g := s.graph
	var first: Dictionary = parts[0]
	var many: int = (first.d.streets as Array).size()
	for i in (first.d.avenues as Array).size():
		for j in many:
			first.nodes[Vector2i(i, j)] = i * many + j
	for p in parts.slice(1):
		if p.made:
			_use(p)
			_grid(p)
	_use(first)
	_freeways()
	for l: Dictionary in c.links:
		_link(l)
	for f: Dictionary in c.get("crossings", []):
		_ferry_roads(f)
	g.finish()
	_mark_roads()


func _is_open(p: Dictionary, col: int, row: int) -> Dictionary:
	for o: Dictionary in p.d.open:
		if int(o.block[0]) == col and int(o.block[1]) == row:
			return o
	return {}


func _grid(p: Dictionary) -> void:
	var g := s.graph
	var av: Array = d.avenues
	var st: Array = d.streets
	var walk := float(d.walk)
	var at: Dictionary = p.nodes
	for i in av.size():
		for j in st.size():
			if st[j].has("join"):
				at[Vector2i(i, j)] = int(_part(st[j].join[0]).nodes[Vector2i(i, int(st[j].join[1]))])
				continue
			var n := g.add_node(Vector3(float(av[i].x), float(av[i].y), float(st[j].z)))
			at[Vector2i(i, j)] = n
			g.nodes[n].signs = not _has_lights(i, j) or String(d.dress) != "busy" and (i + j) % 4 != 0
			g.nodes[n].lights = not bool(g.nodes[n].signs)
	for i in av.size():
		for j in st.size() - 1:
			var a: int = at[Vector2i(i, j)]
			var b: int = at[Vector2i(i, j + 1)]
			var more := {"name": av[i].name, "width": float(av[i].width), "walk": walk, "juris": d.agency}
			var split := _under(String(p.id), i, j)
			if split.is_empty():
				g.add_edge(a, b, String(av[i]["class"]), _spaced(g.nodes[a].pos, g.nodes[b].pos, 20.0), more)
				continue
			# Ramps come down here from the freeway overhead.
			var y := float(av[i].y)
			var n0 := g.add_node(Vector3(float(av[i].x), y, -40.0))
			var n1 := g.add_node(Vector3(float(av[i].x), y, 40.0))
			split.nodes = [n0, n1]
			for pair: Array in [[a, n0], [n0, n1], [n1, b]]:
				g.add_edge(pair[0], pair[1], String(av[i]["class"]), _spaced(g.nodes[pair[0]].pos, g.nodes[pair[1]].pos, 20.0), more.duplicate())
	var alleys: Dictionary = {}
	for j in st.size():
		var z := float(st[j].z)
		if st[j].has("join"):
			continue
		for i in av.size() - 1:
			var stops: Array = [[float(av[i].x), at[Vector2i(i, j)]]]
			if j > 0 and _has_alley(p, i, j - 1) or j < st.size() - 1 and _has_alley(p, i, j):
				var ax := float(d.columns[i].alley)
				alleys[Vector2i(i, j)] = g.add_node(Vector3(ax, street_y(ax), z))
				stops.append([ax, alleys[Vector2i(i, j)]])
			stops.append([float(av[i + 1].x), at[Vector2i(i + 1, j)]])
			for k in stops.size() - 1:
				g.add_edge(stops[k][1], stops[k + 1][1], "street", _along(stops[k][0], stops[k + 1][0], z),
					{"name": st[j].name, "width": float(d.street_width), "walk": walk, "juris": d.agency}.merged({"surface": st[j].surface} if st[j].has("surface") else {}))
	for a: Vector2i in alleys:
		var to := a + Vector2i(0, 1)
		if alleys.has(to) and _has_alley(p, a.x, a.y):
			g.add_edge(alleys[a], alleys[to], "alley", _spaced(g.nodes[alleys[a]].pos, g.nodes[alleys[to]].pos, 20.0), {"width": float(d.alley_width), "juris": d.agency})


## An alley runs through a block of houses whose streets are both its own.
func _has_alley(p: Dictionary, col: int, row: int) -> bool:
	var st: Array = p.d.streets
	return float(p.d.alley_width) > 0.0 and _is_open(p, col, row).is_empty() and not st[row].has("join") and not st[row + 1].has("join")


func _under(id: String, avenue: int, row: int) -> Dictionary:
	for x: Dictionary in c.exits:
		if x.has("under") and String(x.under[0]) == id and int(x.under[1]) == avenue and int(x.under[2]) == row:
			return x
	return {}


func _node_of(a: Array) -> int:
	var p := _part(String(a[0]))
	var i := int(a[1])
	var j := int(a[2])
	return p.nodes[Vector2i(i if i >= 0 else (p.d.avenues as Array).size() + i, j if j >= 0 else (p.d.streets as Array).size() + j)]


## A road from one part to another. Between the points of `via` it is on a bridge.
func _link(l: Dictionary) -> void:
	var g := s.graph
	var a := _node_of(l.from)
	var b := _node_of(l.to)
	var pa: Vector3 = g.nodes[a].pos
	var pb: Vector3 = g.nodes[b].pos
	var main := absf(pa.x - pb.x) < absf(pa.z - pb.z)
	var more := {"name": l.name, "width": 12.0 if main else 10.0, "walk": 1.9, "juris": String(_part(String(l.from[0])).d.get("agency", "city"))}
	var cls := "main" if main else "street"
	if not l.has("via"):
		g.add_edge(a, b, cls, _eased(pa, pb), more)
		return
	var deck := PackedVector3Array()
	for v: Array in l.via:
		deck.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
	var on := g.add_node(deck[0])
	var off := g.add_node(deck[deck.size() - 1])
	g.add_edge(a, on, cls, _spaced(pa, deck[0], 20.0), more)
	var over := more.duplicate()
	over.merge({"deck": l.deck, "frames": true}, true)
	var way := _smooth(deck, 10.0)
	if String(l.name).ends_with("Bridge"):
		way = _opens(l, way, over)
	g.add_edge(on, off, cls, way, over)
	g.add_edge(off, b, cls, _spaced(deck[deck.size() - 1], pb, 20.0), more.duplicate())


## The middle of a bridge that opens is left out of the road: src/world/drawbridge.gd puts it in. Straight on both sides of the
## middle, so that the two halves lie flush with what is around them.
func _opens(l: Dictionary, way: PackedVector3Array, more: Dictionary) -> PackedVector3Array:
	var mid := _v(l.via[2])
	var first := -1
	var last := 0
	for k in way.size():
		if _flat(way[k] - mid).length() < SPAN - 0.1:
			first = k if first < 0 else first
			last = k
	var a := _out(way[first - 1], way[first], mid)
	var b := _out(way[last + 1], way[last], mid)
	var out := way.slice(0, first)
	out.append_array([a, mid, b])
	out.append_array(way.slice(last + 1))
	more.span = [mid.x, mid.z, SPAN]
	if not s.places.has("bridges"):
		s.places.bridges = []
	s.places.bridges.append({"name": l.name, "a": [a.x, a.y, a.z], "mid": [mid.x, mid.y, mid.z], "b": [b.x, b.y, b.z], "half": float(more.width) * 0.5, "walk": more.walk})
	return out


## Where the way from p (outside) to q (inside) is SPAN from the middle.
static func _out(p: Vector3, q: Vector3, mid: Vector3) -> Vector3:
	var lo := 0.0
	var hi := 1.0
	for k in 20:
		var t := (lo + hi) * 0.5
		if _flat(p.lerp(q, t) - mid).length() > SPAN:
			lo = t
		else:
			hi = t
	return p.lerp(q, lo)


## Straight on the map, with the slope eased in and out.
static func _eased(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := _spaced(a, b, 20.0)
	for k in out.size():
		var t := float(k) / (out.size() - 1)
		out[k].y = lerpf(a.y, b.y, lerpf(t, smoothstep(0.0, 1.0, t), 0.6))
	return out


## Through every point, bent instead of kinked.
static func _smooth(p: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in p.size() - 1:
		var n := maxi(roundi(p[k].distance_to(p[k + 1]) / step), 1)
		var before := p[k - 1] if k > 0 else p[k] * 2.0 - p[k + 1]
		var after := p[k + 2] if k + 2 < p.size() else p[k + 1] * 2.0 - p[k]
		for i in n:
			out.append(p[k].cubic_interpolate(p[k + 1], before, after, float(i) / n))
	out.append(p[p.size() - 1])
	return out


## A freeway is two one-way roads, cut wherever a ramp leaves or comes in.
class Half:
	var id := ""
	var side := 1.0                # +1 = its traffic goes the way the line runs
	var stops: Array = []          # [m along the line, node], in the order of the line


func _freeways() -> void:
	var g := s.graph
	var halves: Dictionary = {}        # "i7+" -> Half
	for f: Dictionary in c.freeways:
		for side: float in [1.0, -1.0]:
			var h := Half.new()
			h.id = f.id
			h.side = side
			halves[f.id + ("+" if side > 0.0 else "-")] = h
	for x: Dictionary in c.exits:
		var f := _freeway(x.freeway)
		var at := _s_of(f, float(x.at))
		var targets: Array = []        # the node ramps meet at, for the + half and the - half
		if x.has("under"):
			targets = [x.nodes[1], x.nodes[0]]
		else:
			targets = _crossing(x, f)
		for k in 2:
			var h: Half = halves[f.id + ("+" if k == 0 else "-")]
			var reach := RAMP if not x.has("under") else 320.0
			for out: bool in [true, false]:
				var s_at := at - reach * h.side * (1.0 if out else -1.0)
				var on := g.add_node(_beside(f, s_at, h.side))
				h.stops.append([s_at, on])
				_ramp(on, targets[k], f, s_at, h.side, out, x)
	for f: Dictionary in c.freeways:
		var total := _long(f)
		var ends: Array = []           # [[start of +, end of +], [start of -, end of -]] by travel
		for side: float in [1.0, -1.0]:
			var h: Half = halves[f.id + ("+" if side > 0.0 else "-")]
			var a := -1
			if _ends.has(f.id):
				a = _ends[f.id]
			else:
				a = g.add_node(_beside(f, 0.0, side), true)
			var b := g.add_node(_beside(f, total, side), true)
			h.stops.append([0.0, a])
			h.stops.append([total, b])
			h.stops.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
			for k in h.stops.size() - 1:
				_stretch(f, h, h.stops[k], h.stops[k + 1])
			ends.append([a, b])
		var loops: Array = [[ends[0][1], ends[1][1]]]      # off the map and back on
		if not _ends.has(f.id):
			loops.append([ends[1][0], ends[0][0]])
		for l: Array in loops:
			g.add_edge(l[0], l[1], "freeway", PackedVector3Array([g.nodes[l[0]].pos, g.nodes[l[1]].pos]), {"name": f.name, "width": 10.0, "juris": "state", "deck": "portal", "length": 5000.0, "oneway": true})
			var mid: Vector3 = ((g.nodes[l[0]].pos as Vector3) + (g.nodes[l[1]].pos as Vector3)) * 0.5
			var inward := _point(f, total - 40.0 if l == loops[0] else 40.0) - _point(f, total if l == loops[0] else 0.0)
			inward.y = 0.0
			_portal(mid, inward.normalized(), 21.0, 9.0)


func _freeway(id: String) -> Dictionary:
	for f: Dictionary in c.freeways:
		if f.id == id:
			return f
	return {}


static func _v(p: Array) -> Vector3:
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


static func _long(f: Dictionary) -> float:
	var sum := 0.0
	for k in (f.line as Array).size() - 1:
		sum += _flat(_v(f.line[k + 1]) - _v(f.line[k])).length()
	return sum


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## The middle of a freeway, `at` m along it.
static func _point(f: Dictionary, at: float) -> Vector3:
	var line: Array = f.line
	for k in line.size() - 1:
		var a := _v(line[k])
		var b := _v(line[k + 1])
		var l := _flat(b - a).length()
		if at <= l or k == line.size() - 2:
			return a.lerp(b, clampf(at / l, 0.0, 1.0))
		at -= l
	return _v(line[0])


## Both run straight along an axis: how far along is this x or z?
static func _s_of(f: Dictionary, at: float) -> float:
	var a := _v(f.line[0])
	return at - (a.z if absf(_v(f.line[1]).z - a.z) > 1.0 else a.x)


static func _is_deck(f: Dictionary, at: float) -> bool:
	var line: Array = f.line
	for k in line.size() - 1:
		var l := _flat(_v(line[k + 1]) - _v(line[k])).length()
		if at <= l:
			return int(line[k][3]) == 1
		at -= l
	return int(line[-1][3]) == 1


func _heading(f: Dictionary) -> Vector3:
	return _flat(_v(f.line[1]) - _v(f.line[0])).normalized()


## The middle of the half whose traffic runs `side` along the line: on the right, seen that way.
func _beside(f: Dictionary, at: float, side: float) -> Vector3:
	var dir := _heading(f) * side
	return _point(f, at) + Vector3(-dir.z, 0.0, dir.x) * (float(f.gap) * 0.5 + 5.0)


func _stretch(f: Dictionary, h: Half, from: Array, to: Array) -> void:
	var g := s.graph
	var a := float(from[0])
	var b := float(to[0])
	var cuts: Array = [a]              # where it goes on or off a deck, the road changes kind
	var sum := 0.0
	for k in (f.line as Array).size() - 1:
		sum += _flat(_v(f.line[k + 1]) - _v(f.line[k])).length()
		if sum > a + 1.0 and sum < b - 1.0 and k + 1 < (f.line as Array).size() - 1 and int(f.line[k][3]) != int(f.line[k + 1][3]):
			cuts.append(sum)
	cuts.append(b)
	var node: int = from[1]
	for k in cuts.size() - 1:
		var s0 := float(cuts[k])
		var s1 := float(cuts[k + 1])
		var next: int = to[1] if k == cuts.size() - 2 else g.add_node(_beside(f, s1, h.side))
		var n := maxi(roundi((s1 - s0) / 20.0), 1)
		var pts := PackedVector3Array()
		for i in n + 1:
			pts.append(_beside(f, lerpf(s0, s1, float(i) / n), h.side))
		pts[0] = g.nodes[node].pos
		pts[n] = g.nodes[next].pos
		if _ends.get(f.id, -1) == node:       # both halves come out of one road
			pts.insert(1, pts[0].lerp(pts[1], 0.5) + (pts[1] - pts[0]).cross(Vector3.UP).normalized() * 0.0)
		var more := {"name": f.name, "width": 10.0, "juris": "state", "oneway": true, "poured": f.get("poured", false) or _is_deck(f, (s0 + s1) * 0.5)}
		if _ends.get(f.id, -1) == node:
			more.fork = "a" if h.side > 0.0 else "b"
		more.from = snappedf(s0 if h.side > 0.0 else _long(f) - s1, 0.01)
		if _is_deck(f, (s0 + s1) * 0.5):
			more.merge({"deck": "bridge", "frames": true})
		var start := node
		var end := next
		if h.side < 0.0:
			pts.reverse()
			start = next
			end = node
		# A ramp and the freeway part at a long, thin angle: whoever goes on in one piece starts right at the node.
		more.trim_a = 30.0 if _leaves(start) else 0.5
		more.trim_b = 30.0 if _joins(end) else 0.5
		g.add_edge(start, end, "freeway", pts, more)
		node = next


var _slips: Dictionary = {}        # squares of RASTER m under one, on the ground
var _mouths: Dictionary = {}       # squares of HASH m a ramp goes through close to the ground
var _splits: Dictionary = {}       # node -> true: a ramp leaves here, false: one comes in


func _leaves(n: int) -> bool:
	return _splits.get(n, false) == true


func _joins(n: int) -> bool:
	return _splits.has(n) and _splits[n] == false


## The road over a freeway with the two crossings its ramps come to: [the one for the + half, for the - half].
func _crossing(x: Dictionary, f: Dictionary) -> Array:
	var g := s.graph
	var z := float(x.at)
	var y := float(x.over)
	var mid := _point(f, _s_of(f, z)).x
	var out := float(f.gap) * 0.5 + 5.0 + 34.0
	var west := g.add_node(Vector3(mid - out, y, z))
	var east := g.add_node(Vector3(mid + out, y, z))
	var more := {"name": x.name, "width": 12.0, "walk": 0.0, "juris": "city"}
	var over := more.duplicate()
	over.merge({"deck": "bridge", "frames": true})
	g.add_edge(west, east, "main", _spaced(g.nodes[west].pos, g.nodes[east].pos, 8.0), over)
	var a := _node_of(x.west)
	g.add_edge(a, west, "main", _eased(g.nodes[a].pos, g.nodes[west].pos), more)
	if x.has("east"):
		if x.east is String:
			var next := _freeway(x.east)
			var start := g.add_node(_v(next.line[0]))
			_ends[next.id] = start
			var up := more.duplicate()
			up.merge({"deck": "bridge", "frames": true})
			g.add_edge(east, start, "main", _spaced(g.nodes[east].pos, g.nodes[start].pos, 10.0), up)
		else:
			var b := _node_of(x.east)
			g.add_edge(east, b, "main", _eased(g.nodes[east].pos, g.nodes[b].pos), more.duplicate())
	# The line runs south (+z): its + half is on the west side.
	return [west, east]


## From a freeway's node to a crossing, or back down. Leaves at a long angle, runs beside it and climbs.
func _ramp(on: int, target: int, f: Dictionary, s_at: float, side: float, out: bool, x: Dictionary) -> void:
	const SHAPE := [[0.0, 0.0], [7.0, 1.8], [18.0, 5.0], [30.0, 7.8], [37.0, 10.0]]      # m along, m to the right
	var g := s.graph
	var a: Vector3 = g.nodes[on].pos
	var b: Vector3 = g.nodes[target].pos
	var dir := _heading(f) * side * (1.0 if out else -1.0)      # from the freeway to the crossing
	var travel := _heading(f) * side
	var right := Vector3(-travel.z, 0.0, travel.x)
	var long := (b - a).dot(dir)
	var wide := (b - a).dot(right)
	var pts := PackedVector3Array()
	for p: Array in SHAPE:
		pts.append(a + dir * float(p[0]) + right * float(p[1]) + Vector3.UP * (_point(f, s_at + float(p[0]) * dir.dot(_heading(f))).y - a.y))
	var y0 := pts[pts.size() - 1].y
	var n := roundi((long - 37.0) / 12.0)
	for k in range(1, n + 1):
		var t := float(k) / n
		var at := a + dir * lerpf(37.0, long, t) + right * lerpf(10.0, wide, smoothstep(0.0, 0.5, t))
		at.y = lerpf(y0, b.y, smoothstep(0.0, 1.0, clampf(t * 1.07, 0.0, 1.0)) * 0.4 + clampf(t * 1.07, 0.0, 1.0) * 0.6)
		pts.append(at)
	if x.has("under"):                 # high over the streets it crosses, and down in the last third
		var first := SHAPE.size() - 1      # up to there it is one deck with the freeway, and as high
		var far := 0.0
		for k in range(first + 1, pts.size()):
			far += _flat(pts[k] - pts[k - 1]).length()
		var gone := 0.0
		for k in range(first + 1, pts.size()):
			gone += _flat(pts[k] - pts[k - 1]).length()
			var t := gone / far
			pts[k].y = lerpf(y0, b.y + 6.6, t / 0.64) if t < 0.64 else b.y + 6.6 * (1.0 - lerpf((t - 0.64) / 0.36, smoothstep(0.64, 1.0, t), 0.6))
	pts[pts.size() - 1] = b
	for k in range(1, pts.size()):         # nothing is planted where it meets the street
		for i in 5:
			var q := pts[k - 1].lerp(pts[k], i / 4.0)
			if absf(q.y - b.y) < 2.5:
				_mouths[Vector2i(floori(q.x / HASH), floori(q.z / HASH))] = true
	var more := {"name": "%s %s" % [x.name, "exit" if out else "on-ramp"], "width": RAMP_WIDTH, "speed": 14.0, "juris": "state", "oneway": true}
	if x.has("under"):
		more.merge({"deck": "bridge", "frames": true})
	_splits[on] = out
	if out:
		more.trim_a = 30.0
		g.add_edge(on, target, "freeway", pts, more)
	else:
		pts.reverse()
		more.trim_b = 30.0
		g.add_edge(target, on, "freeway", pts, more)


## The mouth of a tunnel: where a road leaves what there is of the state. `inward`: the way back to the city.
func _portal(at: Vector3, inward: Vector3, half: float, tall: float, two: float = 0.0, deep: float = 20.0) -> void:
	var turn := Basis(Vector3.UP.cross(inward), Vector3.UP, inward)
	var back := at - inward * (deep * 0.5 + 1.0)
	_box("concrete", Vector3(half * 2.0, tall + two + 24.0, deep), Vector3(back.x, at.y + tall + two - (tall + two + 24.0) * 0.5, back.z), Color(0.7, 0.7, 0.66), turn)
	for y: float in ([0.0, two] if two > 0.0 else [0.0]):
		_box("paint", Vector3(half * 2.0 - 5.0, tall - 2.6, 0.2), at - inward * 0.95 + Vector3.UP * (y + (tall - 2.6) * 0.5), Color(0.004, 0.005, 0.006), turn)
		_box("glow", Vector3(half * 1.4, 0.25, 0.2), at - inward * 0.8 + Vector3.UP * (y + tall - 1.6), Color(1.0, 0.72, 0.36), turn, Merge.Class.ALWAYS, Vector2(2.2, 0))


## Every square a road or its sidewalk covers.
func _mark_roads() -> void:
	for e in s.graph.edges:
		if String(e.deck) in ["portal", "tunnel", "pier"]:
			continue
		var half := float(e.width) * 0.5 + maxf(float(e.get("walk", 0.0)), 1.6) + 0.8 + Roads.shoulder(e, 1.0)
		var up: bool = e.deck != ""
		var ramp := not up and (String(e.name).ends_with(" exit") or String(e.name).ends_with("ramp"))
		var p: PackedVector3Array = e.points
		for k in p.size() - 1:
			var n := maxi(ceili(p[k].distance_to(p[k + 1]) / 3.0), 1)
			for i in n + 1:
				var q := p[k].lerp(p[k + 1], float(i) / n)
				for dx in range(floori((q.x - half) / RASTER), floori((q.x + half) / RASTER) + 1):
					for dz in range(floori((q.z - half) / RASTER), floori((q.z + half) / RASTER) + 1):
						var key := Vector2i(dx, dz)
						if ramp:
							_slips[key] = true
						if not up:
							_road[key] = 1
						elif not _road.has(key):
							_road[key] = 2


## 0 = no road near, 1 = one on the ground, 2 = only one overhead.
func _road_at(x: float, z: float) -> int:
	return _road.get(Vector2i(floori(x / RASTER), floori(z / RASTER)), 0)


# ------------------------------------------------------------------------------------------------------------- lots
## One of the viaduct's ramps is over it, too low to stand under.
func _ramp_over(x: float, z: float) -> bool:
	return absf(x + 160.5) < 5.0 and z > 250.0 and z < 425.0 or absf(x + 183.5) < 5.5 and z > -512.0 and z < -270.0


func _side(col: Dictionary, side: String, block: String, at: Vector2i, x0: float, x1: float, z0: float, z1: float, inside: bool) -> void:
	if not inside:
		return                         # the belts are built out by _blocks()
	var from := s.parcels.size()
	super(col, side, block, at, x0, x1, z0, z1, true)
	for k in range(from, s.parcels.size()):
		var lot: Dictionary = s.parcels[k]
		lot.juris = d.get("agency", "city")
		lot.merge(c.get("lots", {}).get(lot.id, {}), true)
		for key: String in ["deep", "wide", "back"]:
			if col.has(key):
				lot[key] = float(col[key])
		if col.has("homes"):
			lot.homes = col.homes
		if Buildings._is_home(lot):    # not the same as the two before it
			Buildings._settle(lot, s.parcels.slice(maxi(from, k - 2), k))
		if d.get("trees", false) or col.has("back"):
			lot.lawn = d.get("trees", false) and not col.has("back") or col.get("lawn", false)
			_yard(lot, not String(lot.use) in Yards)


## What lies round a building that doesn't fill its lot: a driveway beside a house, places in front of a shop, trees behind.
func _yard(lot: Dictionary, built: bool) -> void:
	if not built:
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(lot.seed) ^ 0x51f3
	var out := float((lot.face as Vector2).x)
	var front := float(lot.x1) if out > 0.0 else float(lot.x0)
	var back := float(lot.x0) if out > 0.0 else float(lot.x1)
	var broad := float(lot.z1) - float(lot.z0)
	var mid := (float(lot.z0) + float(lot.z1)) * 0.5
	if lot.has("home") and lot.has("wide"):
		var home: Dictionary = lot.home
		var spare := broad - float(home.wide)
		if spare > 5.0:
			var end := -float(home.side)       # which side it is on: the one the door isn't, in half of them
			if home.hedge < 0.5:
				end = -end
			lot.shift = -end * (spare * 0.5 - 1.4)
			var z := mid + end * (broad * 0.5 - (spare - 1.4) * 0.5)
			lot.drive = z
			if home.garage and spare > 5.2 and absf(front - back) > Homes.GARAGE_AT + Homes.GARAGE_DEEP + 2.0:
				var wall := broad * 0.5 - spare + 1.4      # of the house; it reaches from there to the neighbor's fence
				var half := (minf(broad * 0.5 - 0.35, wall + 6.4) - wall) * 0.5
				lot.garage = {"z": mid + end * (wall + half), "half": half, "d": Homes.GARAGE_AT, "door": z}
			for k in 4:                # it follows the slope
				var x := front - out * (k + 0.5) * 3.6
				var y0 := street_y(x + 1.8)
				var y1 := street_y(x - 1.8)
				_box("concrete", Vector3(3.7, 0.3, 2.9), Vector3(x, (y0 + y1) * 0.5 + LIFT - 0.11, z), Color(0.72, 0.72, 0.69), Basis(Vector3.BACK, atan2(y0 - y1, 3.6)))
			if r.randf() < 0.55:
				var x := front - out * 9.0
				s.places.parking.append({"x": x, "y": street_y(x) + LIFT + 0.04, "z": z, "yaw": -PI * 0.5 * out})
	elif float(lot.get("back", 0.0)) > 12.0:
		var z := float(lot.z0) + 2.4
		while z < float(lot.z1) - 1.5:
			var x := front - out * 5.0
			var y := street_y(x) + LIFT
			_box("glow", Vector3(4.8, 0.02, 0.1), Vector3(x, y + 0.012, z - 1.45), Color(0.4, 0.4, 0.38), Basis(Vector3.BACK, atan2(street_y(x + 2.0) - street_y(x - 2.0), 4.0)), Merge.Class.PROPS)
			if r.randf() < 0.3:
				s.places.parking.append({"x": x, "y": y, "z": z, "yaw": PI * 0.5 * out})
			z += 2.9
	if not lot.lawn:
		return
	var from := float(lot.get("back", 4.0)) + float(lot.get("deep", 13.0)) + 3.0
	if lot.has("home"):
		from = maxf(float(lot.home.back) + float(lot.home.deep), Homes.GARAGE_AT + Homes.GARAGE_DEEP if lot.has("garage") else 0.0) + 3.0
	var room := absf(front - back) - from - 1.5
	for a in ceili(room / 3.0):        # a ramp goes over the back of some: nothing there
		for z: float in [float(lot.z0), (float(lot.z0) + float(lot.z1)) * 0.5, float(lot.z1)]:
			if _slips.has(Vector2i(floori((front - out * (from + a * 3.0)) / RASTER), floori(z / RASTER))):
				lot.through = true
				return
	if room > 2.0:
		for k in int(room * broad / 150.0 + r.randf()):
			var x := front - out * (from + r.randf() * room)
			s.street_trees.append([x, street_y(x) + LIFT, r.randf_range(float(lot.z0) + 1.5, float(lot.z1) - 1.5), r.randf_range(0.5, 1.0), true])


func _beat(x: float, z: float) -> String:
	return String(d.beat) if d.has("beat") else super(x, z)


func _pave(x0: float, x1: float, z0: float, z1: float) -> void:
	if d.has("belt"):
		return                         # paved with the rest of the waterfront
	super(x0, x1, z0, z1)


func _blocks(p: Dictionary) -> void:
	var av: Array = d.avenues
	var st: Array = d.streets
	var walk := float(d.walk)
	var road := float(d.street_width) * 0.5 + walk
	var yards: bool = d.get("trees", false)
	for j in st.size() - 1:
		var z0 := float(st[j].z) + road
		var z1 := float(st[j + 1].z) - road
		for i in av.size() - 1:
			var col: Dictionary = d.columns[i]
			var x0 := float(av[i].x) + float(av[i].width) * 0.5 + walk
			var x1 := float(av[i + 1].x) - float(av[i + 1].width) * 0.5 - walk
			var id := "%s_%d_%d" % [p.id, i, j]
			var o := _is_open(p, i, j)
			if not o.is_empty():
				_open(o, id, Rect2(x0, z0, x1 - x0, z1 - z0))
				continue
			var alley := float(col.alley)
			var half := float(d.alley_width) * 0.5 if _has_alley(p, i, j) else 0.0
			var n := s.pads.size()
			_pave(x0, alley - half, z0, z1)
			_pave(alley + half, x1, z0, z1)
			if yards and not col.has("back") or col.get("lawn", false):      # a strip of shops stands on its own parking lot
				for k in range(n, s.pads.size()):
					s.pads[k].mat = "lawn"
			elif col.has("back"):
				for k in range(n, s.pads.size()):
					s.pads[k].mat = "tarmac"
			if col.has("x0") and x0 + 20.0 < float(col.x0) and p.id in FORECOURTS:
				_courts.append([p, Rect2(x0, z0, float(col.x0) - x0, z1 - z0), id])
			_side(col, "w", id, Vector2i(i, j), float(col.get("x0", x0)), alley - half - 0.8, z0, z1, true)
			_side(col, "e", id, Vector2i(i, j), alley + half + 0.8, x1, z0, z1, true)


## A block without houses.
func _open(o: Dictionary, id: String, r: Rect2) -> void:
	var mid := r.get_center()
	var y := street_y(mid.x) + LIFT
	var a := r.position
	var b := r.end
	match String(o.as):
		"clear":
			_pave(a.x, b.x, a.y, b.y)
			s.pads[-1].mat = "lawn"
		"park":
			_pave(a.x, b.x, a.y, b.y)
			s.pads[-1].mat = "lawn"
			_park(r, id)
		"lot":
			_pave(a.x, b.x, a.y, b.y)
			s.pads[-1].mat = "tarmac"
			_car_park(r, 0.9)
		"mall":
			_pave(a.x, b.x, a.y, b.y)
			s.pads[-1].mat = "tarmac"
			_car_park(Rect2(a.x, a.y, r.size.x * 0.5, r.size.y), 1.0)
			s.parcels.append({"id": id + "_mall", "x0": a.x + r.size.x * 0.54, "x1": b.x - 2.0, "z0": a.y + 6.0, "z1": b.y - 6.0, "face": Vector2(-1, 0), "style": "stucco_strip", "use": "shop", "floors": 2,
				"brand": "", "name": "", "inside": "", "coarse": false, "corner": 0, "y": street_y(a.x + r.size.x * 0.54) + LIFT, "seed": Rng.mix(int(d.seed), id) & 0x7fffffff, "juris": d.agency, "beat": d.beat})
		"stacks":
			_pave(a.x, b.x, a.y, b.y)
			s.pads[-1].mat = "tarmac"
			_stacks(r.grow(-7.0), y, Rng.mix(int(d.seed), id))
		"stadium":
			_pave(a.x, b.x, a.y, b.y)
			s.pads[-1].mat = "tarmac"
			_stadium(mid, minf(r.size.x * 0.5 - 6.0, 78.0), minf(r.size.y * 0.5 - 4.0, 64.0), y, o.name, o.name == "CASCARA DOME")


func _park(r: Rect2, id: String) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = Rng.mix(int(d.seed), id)
	var mid := r.get_center()
	for k in 4:                        # paths from the middle to the corners
		var to := Vector2(r.position.x if k % 2 == 0 else r.end.x, r.position.y if k < 2 else r.end.y)
		var n := ceili(mid.distance_to(to) / 6.0)
		for i in n:
			var q := mid.lerp(to, (i + 0.5) / n)
			var h0 := street_y(mid.lerp(to, float(i) / n).x)
			var h1 := street_y(mid.lerp(to, float(i + 1) / n).x)
			var dir := (to - mid).normalized()
			var step := mid.distance_to(to) / n
			var fwd := Vector3(dir.x * step, h1 - h0, dir.y * step).normalized()
			var right := fwd.cross(Vector3.UP).normalized()
			_box("concrete", Vector3(2.4, 0.3, step + 0.3), Vector3(q.x, (h0 + h1) * 0.5 + LIFT - 0.1, q.y), Color(0.8, 0.79, 0.74), Basis(right, right.cross(fwd), -fwd))
	for k in 8:
		var turn := k * TAU / 8.0 + 0.2
		var at := Vector3(mid.x + cos(turn) * 9.0, 0.0, mid.y + sin(turn) * 9.0)
		at.y = street_y(at.x) + LIFT
		if k % 2 == 0:
			_seat(at, atan2(-cos(turn), -sin(turn)))
		else:
			_prop("bin" if k == 1 else "plant", at, 0.0)
	for k in int(r.get_area() / 190.0):
		var x := dice.randf_range(r.position.x + 3.0, r.end.x - 3.0)
		var z := dice.randf_range(r.position.y + 3.0, r.end.y - 3.0)
		var q := Vector2(x, z) - mid
		var on_path := absf(absf(q.y / r.size.y) - absf(q.x / r.size.x)) * minf(r.size.x, r.size.y) < 3.5
		if q.length() > 13.0 and not on_path:
			s.street_trees.append([x, street_y(x) + LIFT, z, dice.randf_range(0.6, 1.05), true])


## Rows of places with room to drive between them, and lamps.
func _car_park(r: Rect2, full: float) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = Rng.mix(int(d.seed), "car park %s" % r)
	var x := r.position.x + 9.0
	var turn := 1.0
	while x < r.end.x - 7.0:
		var z := r.position.y + 7.0
		var i := 0
		while z < r.end.y - 6.0:
			var y := street_y(x) + LIFT
			i += 1
			if i % 12 == 6:            # a tree, and shade for the ones beside it
				Forecourt.grass(self, x - 2.3, x + 2.3, z - 1.1, z + 1.1)
				s.street_trees.append([x + dice.randf_range(-0.8, 0.8), y + Forecourt.CURB, z, dice.randf_range(0.5, 0.75), true])
				z += 2.9
				continue
			_box("glow", Vector3(4.8, 0.02, 0.1), Vector3(x, y + 0.012, z - 1.45), Color(0.4, 0.4, 0.38), Basis(Vector3.BACK, atan2(street_y(x + 2.0) - street_y(x - 2.0), 4.0)), Merge.Class.PROPS)
			if dice.randf() < full:
				s.places.parking.append({"x": x, "y": y, "z": z, "yaw": PI * 0.5 * turn})
			z += 2.9
		turn = -turn
		x += 5.4 if turn < 0.0 else 12.6
	for k in 4:
		var at := Vector2(lerpf(r.position.x, r.end.x, 0.27 if k % 2 == 0 else 0.77), lerpf(r.position.y, r.end.y, 0.27 if k < 2 else 0.77))
		_prop("lamp", Vector3(at.x, street_y(at.x) + LIFT, at.y), 0.0)


func _stadium(mid: Vector2, rx: float, rz: float, y: float, name: String, roof: bool) -> void:
	const N := 36
	var pale := Color(0.62, 0.61, 0.57)
	var seats := Color(0.05, 0.16, 0.2) if not roof else Color(0.3, 0.07, 0.05)
	var ring := func(f0: float, h: float, base: float, thick: float, mat: String, col: Color, gates: bool) -> void:
		for k in N:
			if gates and k % 9 == 4:
				continue               # four ways in
			var a := TAU * k / N
			var b := TAU * (k + 1) / N
			var p := Vector3(cos(a) * rx * f0, 0.0, sin(a) * rz * f0)
			var q := Vector3(cos(b) * rx * f0, 0.0, sin(b) * rz * f0)
			var dir := (q - p).normalized()
			_box(mat, Vector3(p.distance_to(q) + 0.5, h, thick), Vector3(mid.x, y + base + h * 0.5, mid.y) + (p + q) * 0.5, col, Basis(dir, Vector3.UP, dir.cross(Vector3.UP)))
	ring.call(0.99, 15.0, 6.0, 1.2, "concrete", pale, false)
	ring.call(0.99, 6.2, -0.2, 1.2, "concrete", pale * 0.8, true)
	for k in 7:                        # the stands, one step a ring
		ring.call(0.955 - k * 0.055, 14.0 - k * 1.9, 0.0, rx * 0.058, "paint", seats * (1.0 + k * 0.05), true)
	_box("paint", Vector3(rx * 1.02, 0.06, rz * 0.98), Vector3(mid.x, y + 0.03, mid.y), Color(0.05, 0.13, 0.035))
	for k in 5:
		_box("paint", Vector3(0.14, 0.07, rz * 0.8), Vector3(mid.x + (k - 2) * rx * 0.2, y + 0.035, mid.y), Color(0.75, 0.75, 0.72))
	if roof:
		for k in 9:                    # a dome, in steps
			var f := cos(PI * 0.5 * (k + 0.5) / 9.0)
			var h0 := sin(PI * 0.5 * k / 9.0) * 17.0
			var h1 := sin(PI * 0.5 * (k + 1) / 9.0) * 17.0
			ring.call(f + 0.02, h1 - h0 + 0.5, 20.8 + h0, rx * 0.16 + 1.0, "facade", Color(0.55, 0.58, 0.58, 1.0), false)
	else:
		for k in 4:                    # floodlights
			var a := PI * 0.25 + k * PI * 0.5
			var at := Vector3(mid.x + cos(a) * rx * 1.02, y, mid.y + sin(a) * rz * 1.02)
			var turn := Basis(Vector3.UP, atan2(-cos(a), -sin(a)))
			_box("paint", Vector3(1.1, 40.0, 1.1), at + Vector3.UP * 20.0, STEEL * 2.0)
			_box("paint", Vector3(11.0, 5.0, 0.6), at + Vector3.UP * 41.0, STEEL * 1.4, turn)
			_box("glow", Vector3(10.0, 4.2, 0.2), at + Vector3.UP * 41.0 + turn.z * 0.4, Color(0.9, 0.97, 1.0), turn, Merge.Class.ALWAYS, Vector2(2.6, 0))
	for k: float in [-1.0, 1.0]:
		s.signs.append({"text": name, "at": Vector3(mid.x, y + 17.0, mid.y + k * (rz * 0.99 + 0.9)), "n": Vector3(0, 0, k), "h": 3.0, "color": Color(1.0, 0.86, 0.55)})
		s.signs.append({"text": name, "at": Vector3(mid.x + k * (rx * 0.99 + 0.9), y + 17.0, mid.y), "n": Vector3(k, 0, 0), "h": 2.4, "color": Color(1.0, 0.86, 0.55)})


# ------------------------------------------------------------------------------------------------- the port and bridges
func _container(at: Vector3, along_z: bool, dice: RandomNumberGenerator) -> void:
	var col := Color(String(BOXES[dice.randi() % BOXES.size()])).srgb_to_linear() * dice.randf_range(0.7, 1.1)
	col.a = 1.0
	_box("facade", Vector3(2.44, 2.6, 12.2) if along_z else Vector3(12.2, 2.6, 2.44), at + Vector3.UP * 1.3, col, Basis(), Merge.Class.ALWAYS, Vector2(3.0, 0.0))


## Rows of containers up to four high, with streets between them.
func _stacks(r: Rect2, y: float, seed_v: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_v
	var x := r.position.x + 1.5
	var n := 0
	while x < r.end.x - 1.5:
		var z := r.position.y + 6.2
		while z < r.end.y - 6.0:
			for k in (0 if dice.randf() < 0.18 else dice.randi_range(1, 4)):
				_container(Vector3(x, y + k * 2.61, z), true, dice)
			z += 12.9
		n += 1
		x += 2.7 if n % 4 != 0 else 11.0


func _port() -> void:
	var p: Dictionary = c.port
	var x := float(p.x)
	var z0 := float(p.z[0])
	var z1 := float(p.z[1])
	var y := PIER_Y
	s.pads.append({"xs": [x + 0.6, -221.0], "ys": [y, y], "z0": z0 - 26.0, "z1": z1 + 18.0})
	var dice := RandomNumberGenerator.new()
	dice.seed = 5511
	for k: float in [0.0, 1.0, 2.0]:
		_stacks(Rect2(-356.0, z0 + 10.0 + k * 250.0, 112.0, 215.0), y, 700 + int(k))
	for rail: float in [x + 5.0, x + 35.0]:
		_box("paint", Vector3(0.16, 0.05, z1 - z0), Vector3(rail, y + 0.02, (z0 + z1) * 0.5), STEEL * 1.5)
	for z: float in p.cranes:
		_crane(Vector3(x + 20.0, y, z))
	# A ship alongside.
	var a := float(p.ship[0])
	var b := float(p.ship[1])
	var mid := Vector3(x - 21.0, 0.0, (a + b) * 0.5)
	var hull := Color(0.03, 0.09, 0.14)
	_box("paint", Vector3(34.0, 16.0, b - a - 24.0), mid + Vector3.UP * 3.0, hull)
	_box("paint", Vector3(34.4, 3.0, b - a - 24.0), mid + Vector3.UP * -1.4, Color(0.28, 0.05, 0.03))
	for k in 3:
		_box("paint", Vector3(34.0 - (k + 1) * 8.0, 16.0, 6.0), mid + Vector3(0, 3.4 + k * 0.3, -((b - a) * 0.5 - 10.0 + k * 5.0)), hull)
	_box("facade", Vector3(30.0, 20.0, 14.0), mid + Vector3(0, 21.0, (b - a) * 0.5 - 28.0), Color(0.6, 0.62, 0.6, 1.0), Basis(), Merge.Class.ALWAYS, Vector2(3.0, 4.0))
	_box("glow", Vector3(30.2, 1.3, 14.2), mid + Vector3(0, 28.6, (b - a) * 0.5 - 28.0), Color(0.9, 0.8, 0.55), Basis(), Merge.Class.ALWAYS, Vector2(0.8, 0))
	_box("paint", Vector3(7.0, 9.0, 7.0), mid + Vector3(0, 34.0, (b - a) * 0.5 - 22.0), Color(0.5, 0.13, 0.05))
	for i in 12:
		for j in 12:
			for k in dice.randi_range(2, 5):
				_container(mid + Vector3((i - 5.5) * 2.6, 11.0 + k * 2.61, -(b - a) * 0.5 + 26.0 + j * 13.4), true, dice)
	s.signs.append({"text": "KELPIE LINE", "at": mid + Vector3(17.1, 6.5, 0), "n": Vector3.RIGHT, "h": 6.0, "color": Color(0.6, 0.65, 0.65)})


## A crane that lifts containers off ships. `at`: on the quay, between its rails; the arm reaches west over the water.
func _crane(at: Vector3) -> void:
	var red := Color(0.42, 0.07, 0.03)
	for x: float in [-15.0, 15.0]:
		for z: float in [-9.0, 9.0]:
			_box("paint", Vector3(1.5, 46.0, 1.5), at + Vector3(x, 23.0, z), red)
			_box("paint", Vector3(2.0, 1.5, 6.0), at + Vector3(x, 0.8, z), STEEL)
		for y: float in [14.0, 45.0]:
			_box("paint", Vector3(1.4, 1.8, 19.0), at + Vector3(x, y, 0), red)
	for z: float in [-9.0, 9.0]:
		_box("paint", Vector3(30.0, 1.4, 1.2), at + Vector3(0, 14.0, z), red)
		_box("paint", Vector3(42.0, 1.0, 1.0), at + Vector3(0, 30.0, z), red, Basis(Vector3.BACK, 0.82))
	for z: float in [-3.2, 3.2]:
		_box("paint", Vector3(112.0, 2.4, 1.0), at + Vector3(-20.0, 46.0, z), red)
		_box("paint", Vector3(64.0, 0.5, 0.5), at + Vector3(-43.0, 56.0, z), red, Basis(Vector3.BACK, 0.29))
		_box("paint", Vector3(1.4, 20.0, 1.4), at + Vector3(-12.0, 56.0, z), red)
	_box("facade", Vector3(12.0, 5.0, 7.0), at + Vector3(22.0, 50.0, 0), Color(0.6, 0.6, 0.57, 1.0), Basis(), Merge.Class.ALWAYS, Vector2(3.0, 1.0))
	_box("paint", Vector3(3.0, 2.6, 3.0), at + Vector3(-34.0, 43.0, 0), Color(0.7, 0.7, 0.66))
	for x: float in [-75.0, -12.0, 34.0]:
		_box("glow", Vector3(0.8, 0.8, 0.8), at + Vector3(x, 47.8 if x != -12.0 else 66.6, 0), Color(1.0, 0.06, 0.03), Basis(), Merge.Class.ALWAYS, Vector2(3.5, 0))


func _quay_wall(x: float, z0: float, z1: float) -> void:
	var z := z0
	var k := 0
	while z < z1:
		var w := minf(16.0, z1 - z)
		_box("concrete", Vector3(1.4, 14.0, w), Vector3(x, PIER_Y - 7.0, z + w * 0.5), Color(0.8, 0.8, 0.76))
		_box("concrete", Vector3(0.5, 0.18, w), Vector3(x - 0.45, PIER_Y + 0.09, z + w * 0.5), Color(0.9, 0.9, 0.86))
		if k % 6 == 3:
			_ladder(Vector3(x - 0.72, LOW, z + 2.0), PIER_Y, Vector3.RIGHT)
		z += w
		k += 1
	if x > -300.0:                     # the promenade goes on
		Shoreline.dress(self, x, -219.6, PIER_Y, z0, z1)


## Pillars under everything that is up in the air, pontoons under the floating bridge, and towers on the ones that open.
func _bridges() -> void:
	var ground := func(x: float, z: float) -> float: return s.height(x, z)
	var pale := Color(0.8, 0.8, 0.76)
	var f := _freeway("r22")
	for e in s.graph.edges:
		if e.deck != "bridge" or String(e.name) == "State Route 9" or not String(e.get("juris", "")) in ["state", "city", "county"] or e.name in ["Alder on-ramp", "Yew off-ramp"]:
			continue
		var p: PackedVector3Array = e.points
		var gone := 14.0
		for k in range(1, p.size() - 1):
			gone += p[k].distance_to(p[k - 1])
			var q := p[k]
			var floor_y: float = ground.call(q.x, q.z)
			if gone < 30.0 or q.y - floor_y < 4.2 or _road_at(q.x, q.z) == 1:
				continue
			if e.has("span") and Vector2(q.x - float(e.span[0]), q.z - float(e.span[1])).length() < SPAN + 8.0:
				continue               # that is where the ships go
			gone = 0.0
			if e.name == f.name and q.x > float(f.pontoons[0]) and q.x < float(f.pontoons[1]):
				continue
			var dir := _flat(p[k + 1] - p[k - 1]).normalized()
			_box("concrete", Vector3(float(e.width) * 0.55, q.y - floor_y + 3.0, 1.6), Vector3(q.x, (q.y - 0.8 + floor_y - 3.8) * 0.5, q.z), pale, Basis(Vector3.UP.cross(dir), Vector3.UP, dir))
	var x := float(f.pontoons[0])
	while x < float(f.pontoons[1]) - 1.0:
		_box("concrete", Vector3(39.4, 5.2, 42.0), Vector3(x + 20.0, 1.3, 0.0), Color(0.62, 0.62, 0.58))
		_box("concrete", Vector3(39.6, 0.5, 3.0), Vector3(x + 20.0, 4.0, 0.0), Color(0.7, 0.7, 0.66))
		x += 40.0
	for l: Dictionary in c.links:
		if not l.has("via") or not String(l.name).ends_with("Bridge"):
			continue
		var via: Array = l.via
		var mid := _v(via[2])
		var dir := _flat(_v(via[3]) - _v(via[1])).normalized()
		var turn := Basis(Vector3.UP.cross(dir), Vector3.UP, dir)
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				var at := mid + turn.x * a * 11.0 + dir * b * 17.0
				_box("concrete", Vector3(5.0, 30.0, 6.0), Vector3(at.x, mid.y - 7.0, at.z), pale, turn)
				_box("facade", Vector3(4.4, 4.0, 5.0), Vector3(at.x, mid.y + 10.0, at.z), Color(0.1, 0.2, 0.17, 1.0), turn, Merge.Class.ALWAYS, Vector2(2.5, 3.0))
				_box("paint", Vector3(5.4, 0.5, 6.4), Vector3(at.x, mid.y + 12.2, at.z), Color(0.08, 0.15, 0.13), turn)
		for b: Dictionary in s.places.get("bridges", []):
			if b.name != l.name:
				continue
			for q: Array in [b.a, b.b]:    # the end of the fixed part, to be seen when the halves are up
				var at := _v(q)
				var off := _flat(at - mid).normalized()
				_box("concrete", Vector3((float(b.half) + float(b.walk) + 0.3) * 2.0, 2.4, 0.5), at + off * 0.26 - Vector3.UP * 1.24, Color(0.5, 0.5, 0.48), turn)
				_box("paint", Vector3(float(b.half) * 2.0, 0.05, 0.3), at + off * 0.15 + Vector3.UP * 0.005, Color(0.3, 0.3, 0.28), turn)


## Its frames keep off the streets below, and it ends in tunnels.
func _viaduct() -> void:
	var v: Dictionary = d.viaduct
	var x := float(v.x)
	var side := float(v.width) * 0.5 + 1.1
	var z := -float(v.end) + 10.0
	var crossings: Array = []
	for p in parts:
		if float((p.d.avenues as Array)[0].x) == -210.0:
			for st: Dictionary in p.d.streets:
				crossings.append(float(st.z))
	while z < float(v.end):
		var at := z
		for sz: float in crossings:
			if absf(at - sz) < 9.4:
				at = sz + 9.4 * (1.0 if at >= sz else -1.0)
		z += 20.0
		if at > 254.0 and at < 302.0 or at > -506.0 and at < -466.0:
			continue
		for k: float in [-1.0, 1.0]:
			_box("concrete", Vector3(1.2, 26.0, 1.5), Vector3(x + side * k, float(v.high) - 0.9 - 13.0, at), Color(0.82, 0.82, 0.78))
		for y: float in [float(v.low), float(v.high)]:
			_box("concrete", Vector3(side * 2.0 + 1.2, 1.1, 1.3), Vector3(x, y - 1.45, at), Color(0.8, 0.8, 0.76))


func _viaduct_ends() -> void:
	var v: Dictionary = parts[0].d.viaduct
	for k: float in [-1.0, 1.0]:
		_portal(Vector3(float(v.x), float(v.low), float(v.end) * k), Vector3(0, 0, -k), 8.5, 6.6, float(v.high) - float(v.low), 10.0)


# -------------------------------------------------------------------------------------------------- what stands about
func _prop(kind: String, at: Vector3, yaw: float) -> void:
	super(kind, at, yaw)
	var key := Vector2i(floori(at.x / HASH), floori(at.z / HASH))
	if not _spots.has(key):
		_spots[key] = []
	(_spots[key] as Array).append(Vector2(at.x, at.z))


func _free(x: float, z: float, room: float = 0.8) -> bool:
	var kx := floori(x / HASH)
	var kz := floori(z / HASH)
	if _mouths.has(Vector2i(kx, kz)):
		return false
	for i in range(kx - 1, kx + 2):
		for j in range(kz - 1, kz + 2):
			for q: Vector2 in _spots.get(Vector2i(i, j), PackedVector2Array()):
				if absf(q.x - x) < room and absf(q.y - z) < room:
					return false
	for k in range(maxi(s.street_trees.size() - 400, 0), s.street_trees.size()):
		var t: Array = s.street_trees[k]
		if absf(float(t[0]) - x) < room and absf(float(t[2]) - z) < room:
			return false
	return true


## Sidewalks, by how a part is dressed.
func _street_life(p: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(d.seed), "street life")
	var dress := String(d.dress)
	var belt := d.has("belt")
	var top := float(d.streets[0].z)
	var end := float(d.streets[-1].z)
	for a: Dictionary in d.avenues:
		var side := float(a.width) * 0.5 + 0.55
		var y := float(a.y) + LIFT
		var step: float = {"busy": 28.0, "calm": 40.0, "bare": 52.0}[dress]
		var z := top + 20.0
		var n := 0
		while z < end - 12.0:
			n += 1
			if _to_street(z) > 13.0 and not belt:
				if dress == "busy":
					_prop("lamp", Vector3(float(a.x) - side, y, z), -PI * 0.5)
					_prop("lamp", Vector3(float(a.x) + side, y, z + 0.01), PI * 0.5)
				else:
					var k := -1.0 if n % 2 == 0 else 1.0
					if _by_ramp(float(a.x) + k * side, z):      # not where one comes down
						k = -k
					var clear := z
					while _by_ramp(float(a.x) + k * side, clear) and absf(clear - z) < 24.0:
						clear += 3.0 * signf(z)
					_prop("lamp", Vector3(float(a.x) + k * side, y, clear), PI * 0.5 * k)
			z += step
		for k: float in [-1.0, 1.0]:
			var x := float(a.x) + k * side
			var out := PI * 0.5 * k
			z = top + 24.0
			while z < end - 18.0:
				var at := Vector3(x, y, z + r.randf_range(-4.0, 4.0))
				z += {"busy": 13.0, "calm": 23.0, "bare": 60.0}[dress] as float
				if _to_street(at.z) < 16.0 or not _free(at.x, at.z, 1.9):
					continue
				var pick := r.randf()
				if dress == "bare":
					if pick < 0.5:
						_prop("cone", at, 0.0)
					elif pick < 0.7:
						_prop("hydrant", at, 0.0)
				elif d.get("trees", false) and pick < 0.62:
					s.street_trees.append([at.x + k * 0.3, y, at.z, r.randf_range(0.5, 0.82)])
				elif pick < 0.69:
					_prop("hydrant", at, 0.0)
				elif pick < 0.75:
					_prop("mailbox", at, out)
				elif pick < 0.82:
					_prop("bin", at, 0.0)
				elif dress == "busy" and pick < 0.90:
					_cafe(at + Vector3(k * 0.9, 0, 0), r)
				elif dress == "busy" and pick < 0.94:
					_prop("newsbox", at, out)
				elif pick < 0.97:
					_shelter(Vector3(x + k * 0.85, y, at.z), out)
				else:
					_prop("plant", at, 0.0)
			if dress == "busy":
				z = top + 5.0
				while z < end - 5.0:
					if _to_street(z) > 16.0 and _free(x, z + 2.9):
						_prop("meter", Vector3(x, y, z + 2.9), out)
					z += 13.2
			for st: Dictionary in d.streets:
				if not st.has("join") and not _lit(p, d.avenues.find(a), d.streets.find(st)):
					_prop("stop", Vector3(float(a.x) + k * (side + 0.7), y, float(st.z) - k * 7.4), -PI * 0.5 * k)
	for i in d.columns.size():             # behind the houses
		var ax := float(d.columns[i].alley)
		for j in d.streets.size() - 1:
			if not _has_alley(p, i, j):
				continue
			var z0 := float(d.streets[j].z)
			var z1 := float(d.streets[j + 1].z)
			for n in 2 if dress == "busy" else 1:
				var at := Vector3(ax, 0, r.randf_range(z0 + 16.0, z1 - 16.0))
				var k := -1.0 if r.randf() < 0.5 else 1.0
				at.x += 3.3 * k
				at.y = street_y(at.x) + LIFT
				if not _free(at.x, at.z, 2.2):
					continue
				if r.randf() < 0.55:
					_prop("dumpster", at, PI * 0.5 * k)
				else:
					_heap(at, r)


## Poles along the streets with houses: things that can be run over. The wires between them hang themselves (src/view/power_view.gd),
## from each one to the one before it in the list if it says 1.
func _wires(p: Dictionary) -> void:
	if not d.get("trees", false) or String(d.dress) != "calm":
		return
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(d.seed), "wires")
	for i in (d.avenues as Array).size():
		var a: Dictionary = d.avenues[i]
		var x := float(a.x) + (float(a.width) * 0.5 + 0.5) * (1.0 if i % 2 == 0 else -1.0)
		var y := float(a.y) + LIFT
		var before := Vector3.INF
		var z := float(d.streets[0].z) + 19.0
		while z < float(d.streets[-1].z) - 12.0:
			var at := Vector3(x, y, z)
			while _to_street(at.z) < 9.0 or not _free(at.x, at.z, 1.0) or _by_ramp(at.x, at.z):
				at.z += 1.5
			z = at.z + 36.0
			if at.z > float(d.streets[-1].z) - 9.0:
				break
			_prop("powerpole_can" if r.randf() < 0.35 else "powerpole", at, 0.0)
			(s.places.props[-1] as Array).append(1 if before != Vector3.INF and at.z - before.z < 75.0 else 0)
			before = at


## Where a ramp of the freeway comes down onto the street, or leaves it.
func _by_ramp(x: float, z: float) -> bool:
	var at := Vector2(x, z)
	for e in s.graph.edges:
		if not (String(e.name).ends_with(" exit") or String(e.name).ends_with("ramp")):
			continue
		var p: PackedVector3Array = e.points
		for k in p.size() - 1:
			var on := Geometry2D.get_closest_point_to_segment(at, Vector2(p[k].x, p[k].z), Vector2(p[k + 1].x, p[k + 1].z))
			if on.distance_to(at) < float(e.width) * 0.5 + 1.2:
				return true
	return false


func _lit(p: Dictionary, i: int, j: int) -> bool:
	return not (s.graph.nodes[p.nodes[Vector2i(i, j)]].signal as Dictionary).is_empty()


## A post for every way into a crossing with lights that hasn't got one: at its far right corner.
func _signals() -> void:
	var g := s.graph
	for n in g.nodes.size():
		var node := g.nodes[n]
		if (node.signal as Dictionary).is_empty():
			continue
		var at: Vector3 = node.pos
		for e: int in node.signal.groups:
			if g.edges[e].get("oneway", false) and int(g.edges[e].a) == n:
				continue
			var from := g.heading(e, n)
			var right := Vector3(from.z, 0.0, -from.x)      # of whoever comes in
			var across := 0.0
			for o: int in node.signal.groups:
				if absf(g.heading(o, n).dot(from)) < 0.7:
					across = maxf(across, float(g.edges[o].width) * 0.5 + 0.7)
			var post := at - from * (across + 0.8) + right * (float(g.edges[e].width) * 0.5 + 0.7)
			post.y = at.y + LIFT
			if _free(post.x, post.z, 0.7):
				_prop("signal", post, atan2(from.x, from.z))


func _curb_parking(p: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(d.seed), "curbs")
	var often: float = {"busy": 0.8, "calm": 0.55, "bare": 0.15}[String(d.dress)]
	for i in d.avenues.size():
		var a: Dictionary = d.avenues[i]
		for k: float in [-1.0, 1.0]:
			var z := float(d.streets[0].z) + 5.0
			while z < float(d.streets[-1].z) - 5.0:
				if _to_street(z) > 16.0 and r.randf() < often and not (absf(z) < 66.0 and not _under(p.id, i, 3).is_empty()):
					s.places.parking.append({"x": float(a.x) + k * (float(a.width) * 0.5 - 1.15), "y": float(a.y), "z": z, "yaw": 0.0 if k > 0.0 else PI})
				z += 6.6


# --------------------------------------------------------------------------------------------------- out of town
func _landmarks() -> void:
	for l: Array in c.landmarks:
		var at := Vector3(float(l[1]), 0.0, float(l[2]))
		at.y = s.height(at.x, at.z)
		var tall := float(l[3])
		match String(l[0]):
			"mast":
				for k in 6:
					_box("paint", Vector3(2.4 - k * 0.35, tall / 6.0, 2.4 - k * 0.35), at + Vector3.UP * tall * (k + 0.5) / 6.0, Color(0.5, 0.06, 0.03) if k % 2 == 0 else PALE)
				for k in 4:
					_box("glow", Vector3.ONE * 1.3, at + Vector3.UP * tall * (k + 1) / 4.0, Color(1.0, 0.05, 0.03), Basis(), Merge.Class.ALWAYS, Vector2(4.0, 0))
			"water_tower":
				for k in 4:
					var out := Basis(Vector3.UP, PI * 0.25 + k * PI * 0.5) * Vector3(5.2, 0, 0)
					_box("paint", Vector3(0.7, tall - 6.0, 0.7), at + out + Vector3.UP * (tall - 10.0) * 0.5, STEEL * 2.0)
				for k in 6:
					_box("paint", Vector3(7.4, 9.0, 13.0), at + Vector3.UP * (tall - 4.5), Color(0.34, 0.42, 0.4), Basis(Vector3.UP, k * PI / 6.0))
					_box("paint", Vector3(4.6, 1.6, 8.4), at + Vector3.UP * (tall + 0.7), Color(0.28, 0.35, 0.33), Basis(Vector3.UP, k * PI / 6.0))
				for k: float in [-1.0, 1.0]:
					s.signs.append({"text": l[4], "at": at + Vector3(k * 6.75, tall - 4.0, 0), "n": Vector3(k, 0, 0), "h": 1.1, "color": Color(0.7, 0.72, 0.66)})
			"beacon":                      # the tower of the tech campus, a lantern on a stalk
				for k in 5:
					_box("facade", Vector3(13.0 - k * 1.5, tall * 0.17, 13.0 - k * 1.5), at + Vector3.UP * tall * 0.17 * (k + 0.5), Color(0.32, 0.4, 0.42, 1.0), Basis(Vector3.UP, k * 0.16), Merge.Class.ALWAYS, Vector2(2.0, 9.0))
				for k in 4:
					_box("glow", Vector3(17.0, 12.0, 17.0) * (1.0 - k * 0.12), at + Vector3.UP * (tall * 0.89 + k * 1.6), Color(1.0, 0.66, 0.28), Basis(Vector3.UP, k * PI / 8.0), Merge.Class.ALWAYS, Vector2(0.8, 0))
				_box("paint", Vector3(20.0, 1.0, 20.0), at + Vector3.UP * tall * 0.84, STEEL)
				_box("paint", Vector3(0.7, 26.0, 0.7), at + Vector3.UP * (tall + 13.0), STEEL * 2.0)


func _trees() -> void:
	pass                               # _woods(), once every road is known


func _woods() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(d.seed), "woods")
	var green := [Surfaces.index("grass"), Surfaces.index("forest_floor")]
	for n in 2600:                     # Hollow Hill's west side; its flat top is a park and keeps its view
		var x := r.randf_range(434.0, 744.0)
		var z := r.randf_range(-690.0, 690.0)
		var up := _hill_at(x, z)
		if absf(z) < 7.0 or up > 0.9 and r.randf() < 0.9 or x < 545.0 and absf(z) < 30.0 + (x - 420.0) * 0.5 and r.randf() < 0.92:
			continue
		_tree(x, z, r)
	for w: Dictionary in c.trees:
		if w.has("groves"):
			for n in int(w.groves):
				var x := r.randf_range(float(w.rect[0]), float(w.rect[2]))
				var z := r.randf_range(float(w.rect[1]), float(w.rect[3]))
				for k in r.randi_range(2, 8):
					var a := r.randf() * TAU
					var off := 9.0 * sqrt(r.randf())
					if s.splat_at(x + cos(a) * off, z + sin(a) * off) in green:
						_tree(x + cos(a) * off, z + sin(a) * off, r)
			continue
		for n in int(w.n):
			_tree(r.randf_range(float(w.rect[0]), float(w.rect[2])), r.randf_range(float(w.rect[1]), float(w.rect[3])), r)
	_meadows()


## Needles and brown leaves lie under trees. Wherever none ended up, grass grows.
func _meadows() -> void:
	var shade := PackedByteArray()
	shade.resize(s.splat.size())
	for t: Array in s.trees:
		var reach := 5.0 + 3.5 * float(t[3])
		var i0 := floori((float(t[0]) - s.x0) / CELL)
		var j0 := floori((float(t[2]) - s.z0) / CELL)
		var n := ceili(reach / CELL)
		for j in range(maxi(j0 - n, 0), mini(j0 + n + 2, s.nz)):
			for i in range(maxi(i0 - n, 0), mini(i0 + n + 2, s.nx)):
				if Vector2(s.x0 + i * CELL - float(t[0]), s.z0 + j * CELL - float(t[2])).length() < reach:
					shade[j * s.nx + i] = 1
	var woods := Surfaces.index("forest_floor")
	var grass := Surfaces.index("grass")
	var k := s.splat.find(woods)
	while k >= 0:
		if shade[k] == 0:
			s.splat[k] = grass
		k = s.splat.find(woods, k + 1)


func _tree(x: float, z: float, r: RandomNumberGenerator) -> void:
	var size := r.randf_range(0.7, 1.45)
	var kind := int(r.randf() < 0.22)
	if _road_at(x, z) != 0 or _road_at(x + 4.0, z) != 0 or _road_at(x - 4.0, z) != 0:
		return
	if _yards.any(func(l: Landings) -> bool: return l.covers(x, z)):
		return
	var y := s.height(x, z)
	if y > 1.6:
		s.trees.append([x, y, z, size, kind])


func _farms() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5821
	for f: Dictionary in c.farms:
		var cols: Array = CROPS[f.crop]
		var x0 := float(f.rect[0]) + 6.0
		var x1 := float(f.rect[2]) - 6.0
		var z := float(f.rect[1]) + 6.0
		var row := 0
		while z < float(f.rect[3]) - 6.0:
			if cols.is_empty():
				if row % 5 == 0:               # bales
					for k in 5:
						var x := r.randf_range(x0, x1)
						_box("planks", Vector3(2.4, 1.3, 1.3), Vector3(x, s.height(x, z) + 0.6, z), Color(1.6, 1.3, 0.7), Basis(Vector3.UP, r.randf() * PI))
			else:
				var tint := Color(String(cols[int(row / 9.0) % cols.size()])).srgb_to_linear()
				var x := x0
				while x < x1 - 1.0:
					var h0 := s.height(x, z)
					var h1 := s.height(x + 32.0, z)
					_box("foliage", Vector3(32.0, 0.6 if f.crop == "tulips" else 1.3, 0.8), Vector3(x + 16.0, (h0 + h1) * 0.5 + 0.2, z), tint * r.randf_range(0.85, 1.1), Basis(Vector3.BACK, atan2(h1 - h0, 32.0)), Merge.Class.BUILDINGS)
					x += 32.0
			z += 3.6
			row += 1
	for b: Array in [[4748.0, -590.0], [4748.0, 250.0], [4748.0, 610.0]]:
		s.buildings.append({"type": "barn", "x": b[0], "y": s.height(b[0], b[1]), "z": b[1], "w": 12.0, "d": 20.0, "h": 6.0, "rot": 0.2, "district": "greenvale"})


## What stands along the freeways: src/bake/highway.gd.
func _highways() -> void:
	var h := Highway.new(s)
	var exits: Array = (c.exits as Array).map(func(x: Dictionary) -> Dictionary:
		return {"name": x.name, "freeway": x.freeway, "s": _s_of(_freeway(x.freeway), float(x.at)), "reach": 320.0 if x.has("under") else RAMP})
	var put := func(kind: String, at: Vector3, yaw: float, falls: float) -> void:
		s.places.props.append([kind, snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001), snappedf(yaw, 0.001)] + ([falls, falls] if kind == "lamp" else ([int(falls)] if kind.begins_with("powerpole") else [])))
	h.plan(c.freeways, exits, put, _beside, _is_deck)
	h.fields(c.farms)
	var bare := {}                     # no tree grows through a sign or a wall
	for b: Dictionary in h.rows.boards:
		for k in 5:
			var q: Vector3 = (b.at as Vector3) - (b.way as Vector3) * 9.0 * k
			bare[Vector2i(floori(q.x / 9.0), floori(q.z / 9.0))] = true
	for w: Array in h.rows.walls:
		for q: Vector3 in w[0]:
			bare[Vector2i(floori(q.x / 9.0), floori(q.z / 9.0))] = true
	s.trees = s.trees.filter(func(t: Array) -> bool: return not bare.has(Vector2i(floori(float(t[0]) / 9.0), floori(float(t[2]) / 9.0))))
	h.src = null                       # or each would keep the other alive
	s.highway = h


## What the paper map shows: land, then water dug out of it, then what stands in the water.
func _sheet() -> void:
	var land: Array = []
	var b: Array = c.bounds
	land.append([-240.0, float(b[1]), float(b[2]), 1541.0])
	land.append([float(c.port.x), 1541.0, float(b[2]), float(b[3])])
	s.places.ground = land.size()
	s.places.parked = 0.36
	s.places.names = [["The Waterfront", 60.0, 180.0]]
	for d: Dictionary in c.districts:
		if not d.has("name"):
			continue
		var xs := (d.avenues as Array).map(func(a: Dictionary) -> float: return float(a.x))
		var zs := (d.streets as Array).map(func(a: Dictionary) -> float: return float(a.z))
		s.places.names.append([d.name, (float(xs.min()) + float(xs.max())) * 0.5, (float(zs.min()) + float(zs.max())) * 0.5])
	var water: Array = []
	for w: Dictionary in c.water:
		var m := float(w.slope) * 0.4
		water.append([maxf(float(w.rect[0]), float(b[0])), maxf(float(w.rect[1]) + (m if m < 10.0 else 0.0), float(b[1])), float(w.rect[2]) - m, minf(float(w.rect[3]) - (m if m < 10.0 else 0.0), float(b[3]))])
		if float(w.rect[0]) > 0.0:
			water[-1][0] = float(w.rect[0]) + m
	s.places.water = water
	for l: Array in (s.places.land as Array).slice(1):
		land.append(l)
	for f: Dictionary in c.get("crossings", []):
		for e: Dictionary in f.ends:
			land.append([minf(float(e.shore), float(e.hinge)), float(e.z) - PIER_HALF, maxf(float(e.shore), float(e.hinge)), float(e.z) + PIER_HALF])
	s.places.land = land
