extends RefCounted
## The Port Halloway waterfront as map data: one square kilometer of quay, piers, streets that climb away from the water,
## a two-deck viaduct with a ramp up and a ramp down, and the foot of Hollow Hill. Everything comes from
## data/districts/waterfront.json and its seed, so every machine builds the same town.
##
## The ground is one surface, street_y(x): flat across each avenue and alley, sloping between them, the same all the way
## north to south. Roads lie on it, sidewalks and lots 14 cm above it, and the terrain mesh hides just below.

const MapSource := preload("res://src/bake/map_source.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Rng := preload("res://src/core/rng.gd")
const TABLE := "res://data/districts/waterfront.json"
const HALF := 1024.0
const CELL := 4.0
const FLAT := 12.0                 # m either side of an avenue that stay level
const ALLEY_FLAT := 6.0
const LIFT := 0.14                 # sidewalks and lots above the street
const PIER_Y := 3.74
const LOW := -3.6                 # how far down ladders go: the lowest water, and a swimmer under it
const PALE := Color(0.75, 0.74, 0.70)
const STEEL := Color(0.16, 0.19, 0.20)

var d: Dictionary
var s: MapSource
var _knots: Array = []             # [x, y] of the street profile


static func table() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(TABLE))


static func make(name: String) -> MapSource:
	return new()._make(name)


func _make(name: String) -> MapSource:
	d = table()
	s = MapSource.new()
	s.name = name
	s.towns = [{"x": 0.0, "z": 0.0, "id": "waterfront", "agency": "city"}]
	_profile()
	_land()
	_roads()
	_lots()
	_quay()
	_viaduct()
	_piers()
	_cove()
	_launch_ramps()
	_stairs()
	_furniture()
	_parking()
	_trees()
	s.places.land = [[float(d.shore), -4000.0, 4000.0, 4000.0]]      # for the maps: the ground first, then what stands in the water
	for p: Dictionary in d.piers:
		s.places.land.append([float(d.shore) - 0.6 - float(p.length), float(p.z) - float(p.half), float(d.shore), float(p.z) + float(p.half)])
	s.places.land.append([-493.0, 128.7, -421.0, 151.3])             # the ferry
	for p: Dictionary in s.places.get("ramps", []):
		s.places.land.append([float(p.end), float(p.z) - float(p.half), float(d.shore), float(p.z) + float(p.half)])
	s.places.spawns = [{"name": "ferry", "x": -226.0, "y": PIER_Y, "z": 118.0, "yaw": -2.2}, {"name": "market", "x": -226.0, "y": PIER_Y, "z": -118.0, "yaw": -1.0}]
	return s


# ----------------------------------------------------------------------------------------------------------- ground
func _profile() -> void:
	var av: Array = d.avenues
	for i in av.size():
		var x := float(av[i].x)
		var y := float(av[i].y)
		_knots.append([x - FLAT, y])
		_knots.append([x + FLAT, y])
		if i < av.size() - 1:
			var a := float(d.columns[i].alley)
			var mid := lerpf(y, float(av[i + 1].y), (a - x) / (float(av[i + 1].x) - x))
			_knots.append([a - ALLEY_FLAT, mid])
			_knots.append([a + ALLEY_FLAT, mid])


func street_y(x: float) -> float:
	if x <= float(_knots[0][0]):
		return _knots[0][1]
	for i in _knots.size() - 1:
		if x <= float(_knots[i + 1][0]):
			return lerpf(_knots[i][1], _knots[i + 1][1], (x - float(_knots[i][0])) / (float(_knots[i + 1][0]) - float(_knots[i][0])))
	return _knots[_knots.size() - 1][1]


func _land() -> void:
	s.cell = CELL
	s.nx = int(HALF * 2.0 / CELL) + 1
	s.nz = s.nx
	s.x0 = -HALF
	s.z0 = -HALF
	s.outside = -30.0
	s.heights.resize(s.nx * s.nz)
	s.splat.resize(s.nx * s.nz)
	var bumps := FastNoiseLite.new()
	bumps.seed = int(d.seed)
	bumps.frequency = 0.009
	var last := float(_knots[_knots.size() - 1][0])
	var shore := float(d.shore)
	var ids := {}
	for id: String in ["concrete", "grass", "forest_floor", "sand", "mud"]:
		ids[id] = Surfaces.index(id)
	for i in s.nx:
		var x := s.x0 + i * CELL
		var flat := street_y(x) - 0.4
		for j in s.nz:
			var z := s.z0 + j * CELL
			var n := bumps.get_noise_2d(x, z)
			var y := flat
			var id: int = ids.concrete
			if x <= shore:
				# A shelf by the quay, then down to where nothing needs a floor.
				y = lerpf(float(d.sea), -26.0, smoothstep(shore - 190.0, shore - 420.0, x)) + n
				id = ids.mud
				var b := _beach(x, z)
				if b > y:
					y = b
					id = ids.sand if b > -0.55 + n * 0.6 else ids.mud
			elif x > last:
				y = _hill(x, z, flat, n)
				id = ids.forest_floor if n > 0.02 and _hill_at(x, z) < 0.93 else ids.grass
			elif absf(z) > float(d.edge) + 12.0:
				y = flat + n * 1.5 * smoothstep(0.0, 40.0, absf(z) - float(d.edge) - 12.0)
				id = ids.forest_floor if n > -0.1 else ids.grass
			s.heights[j * s.nx + i] = y
			s.splat[j * s.nx + i] = id


## m the ground stands at in the cove between two piers: a slope the tide goes up and down, -INF away from it.
func _beach(x: float, z: float) -> float:
	var c: Dictionary = d.cove
	var to_side := float(c.half) - absf(z - float(c.z))
	if to_side < -30.0:
		return -INF
	var out := float(d.shore) - x
	var y := float(c.top) - out / float(c.slope)
	return y - 9.0 * smoothstep(8.0, -30.0, to_side) - 5.0 * smoothstep(float(c.long), float(c.long) + 40.0, out)


## 0 at the foot of Hollow Hill, 1 on the flat top.
func _hill_at(x: float, z: float) -> float:
	var h: Dictionary = d.hill
	var r := Vector2((x - float(h.x)) / float(h.rx), (z - float(h.z)) / float(h.rz)).length()
	return smoothstep(1.0, 0.36, r)


func _hill(x: float, z: float, foot: float, n: float) -> float:
	var up := _hill_at(x, z)
	var y := lerpf(foot, float(d.hill.top), up) + n * 3.0 * up * (1.0 - up) * 4.0
	return y - 26.0 * smoothstep(720.0, 1000.0, x)


# ------------------------------------------------------------------------------------------------------------ roads
func _roads() -> void:
	var g := s.graph
	var av: Array = d.avenues
	var st: Array = d.streets
	var walk := float(d.walk)
	var at: Dictionary = {}            # Vector2i(avenue, street) -> node
	for i in av.size():
		for j in st.size():
			at[Vector2i(i, j)] = g.add_node(Vector3(float(av[i].x), float(av[i].y), float(st[j].z)))
			g.nodes[at[Vector2i(i, j)]].signs = not _has_lights(i, j)
			g.nodes[at[Vector2i(i, j)]].lights = _has_lights(i, j)
	for i in av.size():
		for j in st.size() - 1:
			g.add_edge(at[Vector2i(i, j)], at[Vector2i(i, j + 1)], String(av[i]["class"]), _spaced(g.nodes[at[Vector2i(i, j)]].pos, g.nodes[at[Vector2i(i, j + 1)]].pos, 20.0),
				{"name": av[i].name, "width": float(av[i].width), "walk": walk, "juris": "city"})
	var alley: Dictionary = {}         # Vector2i(column, street) -> node, only in the slice
	var ramp_x := {}                   # street z -> x where a ramp lands on it
	for r: Dictionary in _ramps():
		ramp_x[float(r.street)] = r
	for j in st.size():
		var z := float(st[j].z)
		var inside := absf(z) <= float(d.slice)
		for i in av.size() - 1:
			var stops: Array = [[float(av[i].x), at[Vector2i(i, j)]]]
			if i == 0 and ramp_x.has(z):
				var r: Dictionary = ramp_x[z]
				r.node = g.add_node(Vector3(float(r.x), street_y(float(r.x)), z))
				stops.append([float(r.x), r.node])
			if inside:
				var ax := float(d.columns[i].alley)
				alley[Vector2i(i, j)] = g.add_node(Vector3(ax, street_y(ax), z))
				stops.append([ax, alley[Vector2i(i, j)]])
			stops.append([float(av[i + 1].x), at[Vector2i(i + 1, j)]])
			for k in stops.size() - 1:
				g.add_edge(stops[k][1], stops[k + 1][1], "street", _along(stops[k][0], stops[k + 1][0], z),
					{"name": st[j].name, "width": float(d.street_width), "walk": walk, "juris": "city"})
	for c: Vector2i in alley:
		var to := c + Vector2i(0, 1)
		if alley.has(to):
			g.add_edge(alley[c], alley[to], "alley", _spaced(g.nodes[alley[c]].pos, g.nodes[alley[to]].pos, 20.0), {"width": float(d.alley_width), "juris": "city"})
	_highway(ramp_x)
	_ferry_lanes(at)
	g.finish()


## Every other crossing has traffic lights, the rest stop signs for whoever comes off the street.
static func _has_lights(i: int, j: int) -> bool:
	return (i + j) % 2 == 0


static func _spaced(a: Vector3, b: Vector3, step: float) -> PackedVector3Array:
	var n := maxi(roundi(a.distance_to(b) / step), 1)
	var out := PackedVector3Array()
	for k in n + 1:
		out.append(a.lerp(b, float(k) / n))
	return out


## Up or down the hill along a cross street, with a point at every change of slope.
func _along(x0: float, x1: float, z: float) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3(x0, street_y(x0), z)])
	for k: Array in _knots:
		if float(k[0]) > x0 + 0.5 and float(k[0]) < x1 - 0.5:
			out.append(Vector3(k[0], k[1], z))
	out.append(Vector3(x1, street_y(x1), z))
	return out


## The two places the viaduct touches the ground: on at Alder to the lower deck going north, off at Yew from the upper
## deck coming south.
func _ramps() -> Array:
	return [{"street": 420.0, "x": -160.5}, {"street": -280.0, "x": -183.5}]


func _highway(ramps: Dictionary) -> void:
	var g := s.graph
	var v: Dictionary = d.viaduct
	var x := float(v.x)
	var low := float(v.low)
	var high := float(v.high)
	var end := float(v.end)
	var road := func(a: int, b: int, pts: PackedVector3Array, more: Dictionary) -> void:
		var e := {"name": "State Route 9", "width": float(v.width), "juris": "state", "deck": "bridge", "frames": true, "oneway": true}
		e.merge(more, true)
		g.add_edge(a, b, "freeway", pts, e)
	var s0 := g.add_node(Vector3(x, low, end), true)
	var on := g.add_node(Vector3(x, low, 260.0))
	var n0 := g.add_node(Vector3(x, low, -end), true)
	var n1 := g.add_node(Vector3(x, high, -end), true)
	var off := g.add_node(Vector3(x, high, -500.0))
	var s1 := g.add_node(Vector3(x, high, end), true)
	var pts := func(a: int, b: int) -> PackedVector3Array: return _spaced(g.nodes[a].pos, g.nodes[b].pos, 16.0)
	road.call(s0, on, pts.call(s0, on), {"trim_b": 30.0})
	road.call(on, n0, pts.call(on, n0), {"trim_a": 0.5})
	road.call(n1, off, pts.call(n1, off), {"trim_b": 0.5})
	road.call(off, s1, pts.call(off, s1), {"trim_a": 30.0})
	for loop: Array in [[n0, n1], [s1, s0]]:      # the rest of the state, until there is one
		road.call(loop[0], loop[1], PackedVector3Array([g.nodes[loop[0]].pos, g.nodes[loop[1]].pos]), {"deck": "portal", "length": 4000.0})
	var up: Dictionary = ramps[420.0]
	var rx := float(up.x)
	var gy := street_y(rx)
	var line := PackedVector3Array([Vector3(rx, gy, 420.0), Vector3(rx, gy + 0.2, 410.5)])
	for k in range(1, 12):
		line.append(Vector3(rx, lerpf(gy + 0.2, low, k / 11.0), lerpf(410.5, 302.0, k / 11.0)))
	line.append_array([Vector3(-162.0, low, 297.0), Vector3(-164.2, low, 290.0), Vector3(-167.0, low, 278.0), Vector3(-170.2, low, 267.0), Vector3(x, low, 260.0)])
	road.call(up.node, on, line, {"width": 5.0, "speed": 14.0, "trim_b": 30.0, "name": "Alder on-ramp"})
	var down: Dictionary = ramps[-280.0]
	rx = float(down.x)
	line = PackedVector3Array([Vector3(x, high, -500.0), Vector3(-173.8, high, -493.0), Vector3(-177.0, high, -482.0), Vector3(-179.8, high, -470.0), Vector3(-182.0, high, -463.0)])
	for k in 17:
		line.append(Vector3(rx, lerpf(high, gy + 0.2, k / 16.0), lerpf(-456.0, -289.5, k / 16.0)))
	line.append(Vector3(rx, gy, -280.0))
	road.call(off, down.node, line, {"width": 5.0, "speed": 14.0, "trim_a": 30.0, "name": "Yew off-ramp"})


## Pier 40: out along the north side, round the end where the boat's ramp is, and back.
func _ferry_lanes(at: Dictionary) -> void:
	var g := s.graph
	var z := 140.0
	var y := PIER_Y + 0.06
	var from: int = at[Vector2i(0, _street(z))]
	var more := {"name": "Ferry lanes", "width": 7.0, "juris": "city", "deck": "pier"}
	var gate := g.add_node(Vector3(-262.0, y, z))
	g.add_edge(from, gate, "lane", PackedVector3Array([g.nodes[from].pos, Vector3(-221.0, y, z), Vector3(-262.0, y, z)]), more)
	var boat := g.add_node(Vector3(-404.0, y, z))
	more = more.duplicate()
	more.oneway = true
	g.add_edge(gate, boat, "lane", PackedVector3Array([Vector3(-262, y, z), Vector3(-276, y, z - 9), Vector3(-290, y, z - 12), Vector3(-340, y, z - 12), Vector3(-385, y, z - 12), Vector3(-397, y, z - 8), Vector3(-404, y, z)]), more)
	g.add_edge(boat, gate, "lane", PackedVector3Array([Vector3(-404, y, z), Vector3(-397, y, z + 8), Vector3(-385, y, z + 12), Vector3(-340, y, z + 12), Vector3(-290, y, z + 12), Vector3(-276, y, z + 9), Vector3(-262, y, z)]), more)


func _street(z: float) -> int:
	for j in (d.streets as Array).size():
		if is_equal_approx(float(d.streets[j].z), z):
			return j
	return -1


# ------------------------------------------------------------------------------------------------------------- lots
## Every block's paving, and its lots along both avenues.
func _lots() -> void:
	var av: Array = d.avenues
	var st: Array = d.streets
	var walk := float(d.walk)
	var road := float(d.street_width) * 0.5 + walk
	var row := 0
	for j in st.size() - 1:
		var z0 := float(st[j].z) + road
		var z1 := float(st[j + 1].z) - road
		var inside := float(st[j].z) >= -float(d.slice) and float(st[j + 1].z) <= float(d.slice)
		for i in av.size() - 1:
			var c: Dictionary = d.columns[i]
			var x0 := float(av[i].x) + float(av[i].width) * 0.5 + walk
			var x1 := float(av[i + 1].x) - float(av[i + 1].width) * 0.5 - walk
			var alley := float(c.alley)
			var half := float(d.alley_width) * 0.5 if inside else 0.0
			_pave(x0, alley - half, z0, z1)
			_pave(alley + half, x1, z0, z1)
			var id := "%d_%d" % [i, row if inside else j + 100]
			_side(c, "w", id, Vector2i(i, row), float(c.get("x0", x0)), alley - half - 0.8, z0, z1, inside)
			_side(c, "e", id, Vector2i(i, row), alley + half + 0.8, x1, z0, z1, inside)
		row += int(inside)
	# The promenade, all the way along the water.
	_pave(float(d.shore) + 0.6, float(av[0].x) - float(av[0].width) * 0.5 - walk, -float(d.edge) - 12.0, float(d.edge) + 12.0)


func _pave(x0: float, x1: float, z0: float, z1: float) -> void:
	var xs: Array = [x0]
	for k: Array in _knots:
		if float(k[0]) > x0 + 0.05 and float(k[0]) < x1 - 0.05:
			xs.append(float(k[0]))
	xs.append(x1)
	var ys: Array = []
	for x: float in xs:
		ys.append(street_y(x) + LIFT)
	s.pads.append({"xs": xs, "ys": ys, "z0": z0, "z1": z1})


func _side(c: Dictionary, side: String, block: String, at: Vector2i, x0: float, x1: float, z0: float, z1: float, inside: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(d.seed), "lots %s %s" % [block, side])
	var fixed: Array = []
	if inside:
		for sp: Dictionary in d.special:
			if sp.side == side and int(sp.block[0]) == at.x and int(sp.block[1]) == at.y:
				fixed.append(sp)
	var z := z0
	var k := 0
	while z < z1 - 5.0:
		var sp: Dictionary = {}
		for f: Dictionary in fixed:
			if int(f.at) == k:
				sp = f
		var w := float(sp.lot) if not sp.is_empty() else r.randf_range(float(c.lot[0]), float(c.lot[1])) * (1.0 if inside else 1.7)
		if z1 - z - w < float(c.lot[0]) * 0.8:
			w = z1 - z                 # the last lot takes the rest instead of leaving a sliver
		var id := "%s_%s_%d" % [block, side, k]
		var floors: Array = c.get("side_floors", c.floors) if side == "e" else c.floors
		var use := String(sp.get("use", _draw(r, c.uses)))
		if use == "parking" and w > float(c.lot[1]) * 1.4:
			use = "offices"
		# Big buildings are rarer than small ones.
		var lot := {"id": id, "x0": x0, "x1": x1, "z0": z, "z1": minf(z + w, z1), "face": Vector2(-1, 0) if side == "w" else Vector2(1, 0),
			"style": String(sp.get("style", _draw(r, c.styles))), "use": use, "floors": int(sp.get("floors", lerpf(float(floors[0]), float(floors[1]), pow(r.randf(), 1.6)) + 0.5)),
			"brand": String(sp.get("brand", "")), "name": String(sp.get("name", "")), "inside": String(sp.get("inside", "")), "coarse": not inside, "corner": int(k == 0) - int(z + w >= z1 - 0.1),
			"y": street_y(x0 if side == "w" else x1) + LIFT, "seed": Rng.mix(int(d.seed), "lot " + id) & 0x7fffffff, "juris": "city"}
		lot.beat = _beat((x0 + x1) * 0.5, z + w * 0.5)
		lot.merge(d.get("lots", {}).get(id, {}), true)
		s.parcels.append(lot)
		z += w
		k += 1


static func _draw(r: RandomNumberGenerator, weights: Dictionary) -> String:
	var sum := 0.0
	for k: String in weights:
		sum += float(weights[k])
	var at := r.randf() * sum
	for k: String in weights:
		at -= float(weights[k])
		if at <= 0.0:
			return k
	return weights.keys()[0]


func _beat(x: float, z: float) -> String:
	for b: Dictionary in d.beats:
		if x >= float(b.area[0]) and z >= float(b.area[1]) and x < float(b.area[2]) and z < float(b.area[3]):
			return b.id
	return ""


# ------------------------------------------------------------------------------------------------- things that stand
func _box(mat: String, size: Vector3, at: Vector3, color: Color, turn: Basis = Basis(), cls: int = Merge.Class.ALWAYS, info: Vector2 = Vector2.ZERO) -> void:
	s.boxes.append({"mat": mat, "size": size, "xf": Transform3D(turn, at), "color": color, "cls": cls, "info": info})


func _quay() -> void:
	var x := float(d.shore)
	var end := float(d.edge) + 12.0
	var z := -end
	while z < end:
		var w := minf(16.0, end - z)
		_box("concrete", Vector3(1.4, 14.0, w), Vector3(x, PIER_Y - 7.0, z + w * 0.5), Color(0.8, 0.8, 0.76))
		var from := z
		for p: Dictionary in d.ramps:      # the curb along the edge stops where one drives down
			if float(p.z) > z and float(p.z) < z + w:
				_edge(x, from, float(p.z) - float(p.half))
				from = float(p.z) + float(p.half)
		_edge(x, from, z + w)
		z += w
	# A railing wherever there is no pier, and a ladder out of the water every so often.
	z = -end
	var k := 0
	while z < end - 2.0:
		var mid := z + 1.5
		if not _on_pier(mid) and not _way_down(mid):
			if k % 14 != 7:            # a gap where a ladder comes up
				_copy("rail", Vector3(x + 0.35, PIER_Y, mid), 0.0)
			if k % 14 in [1, 4, 10, 13]:
				s.places.seats.append({"x": x + 0.82, "y": PIER_Y, "z": mid, "yaw": PI * 0.5, "kind": "lean"})
			if k % 14 == 7 and _beach(x - 0.72, mid) < 0.0:      # not into the sand
				_ladder(Vector3(x - 0.72, LOW, mid), PIER_Y, Vector3.RIGHT)
		z += 3.0
		k += 1


func _edge(x: float, from: float, to: float) -> void:
	_box("concrete", Vector3(0.5, 0.18, to - from), Vector3(x - 0.45, PIER_Y + 0.09, (from + to) * 0.5), Color(0.9, 0.9, 0.86))


## Where the railing leaves a gap: the stairs to the beach, the gangway of the floating dock, and the ramps.
func _way_down(z: float) -> bool:
	for p: Dictionary in d.ramps:
		if absf(z - float(p.z)) < float(p.half) + 1.4:
			return true
	if absf(z - float(d.cove.stairs)) < 2.6:
		return true
	for k: Dictionary in d.docks:
		if absf(z - float(k.z)) < 1.6:
			return true
	return false


## Steps from the promenade to the sand, driftwood on it, and the floating docks: src/world/docks.gd moves those.
func _cove() -> void:
	var c: Dictionary = d.cove
	var x := float(d.shore) - 0.7
	var z := float(c.stairs)
	var top := PIER_Y
	var foot := float(c.top) - 0.6
	var steps := ceili((top - foot) / 0.18)
	for i in steps:
		var y := top - 0.18 * (i + 1)
		_box("concrete", Vector3(0.34, 1.6, 4.0), Vector3(x - 0.3 * i - 0.15, y - 0.8, z), Color(0.85, 0.84, 0.8))
	for k: float in [-1.0, 1.0]:
		_box("concrete", Vector3(0.3 * steps + 0.4, 2.6, 0.3), Vector3(x - 0.15 * steps, top - 1.7, z + k * 2.15), Color(0.8, 0.8, 0.76))
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(d.seed), "driftwood")
	for i in 16:                       # where the highest water leaves it, and a few further down
		var out := r.randf_range(1.5, 9.0) if i < 12 else r.randf_range(12.0, 24.0)
		var at := Vector3(float(d.shore) - out, 0.0, float(c.z) + r.randf_range(-1.0, 1.0) * (float(c.half) - 6.0))
		if absf(at.z - z) < 4.0:
			continue
		var fat := r.randf_range(0.22, 0.6)
		at.y = _beach(at.x, at.z) + fat * 0.3
		_box("planks", Vector3(r.randf_range(2.0, 7.0), fat, fat), at, Color(1.5, 1.45, 1.35), Basis(Vector3.UP, PI * 0.5 + r.randf_range(-0.5, 0.5)))
	for k: Dictionary in d.docks:      # what holds the floats in place, and lets them go up and down
		var from := float(k.x)
		var n := int(float(k.long) / 11.0) + 1
		for i in n:
			for side: float in [-1.0, 1.0]:
				var p := Vector3(from - 2.0 - i * 11.0, -2.6, float(k.z) + side * (float(k.wide) * 0.5 + 0.28))
				if side > 0.0 and (k.fingers as Array).any(func(f: Array) -> bool: return absf(float(f[0]) - p.x) < 1.4):
					p.x += 2.0
				_box("planks", Vector3(0.36, 13.6, 0.36), p, Color(1.0, 0.95, 0.85))
				_box("paint", Vector3(0.42, 0.12, 0.42), p + Vector3.UP * 6.84, Color(0.5, 0.5, 0.47))
	s.places.docks = d.docks


## Where one backs a trailer into the water: concrete slabs on piles, green up to where the tide goes, a timber on both
## sides so nobody drives off, and boards that tell how deep it is. Its top lies on one line, but for the first few meters.
func _launch_ramps() -> void:
	for p: Dictionary in d.ramps:
		var x := float(d.shore) - 0.7
		var z := float(p.z)
		var wide := float(p.half) * 2.0
		var slope := float(p.slope)
		var y := PIER_Y
		var line: Array = [Vector2(x, y), Vector2(x - 3.0, y - 1.5 / slope)]      # half as steep where a car tips over the edge
		while (line[-1] as Vector2).y > float(p.low) + 0.05:
			var last: Vector2 = line[-1]
			var next := 1.75 if last.y > 1.8 else -1.95 if last.y > -1.9 else float(p.low)      # the dry part, the tide's, what is always wet
			var run := minf((last.y - next) * slope, 14.0)
			line.append(last + Vector2(-run, -run / slope))
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var long := a.distance_to(b)
			var turn := Basis(Vector3.BACK, atan2(a.y - b.y, a.x - b.x))
			var mid := Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z)
			var wet := mid.y < 1.8
			var tone := Color(0.78, 0.78, 0.74) if not wet else Color(0.40, 0.44, 0.33) if mid.y > -1.9 else Color(0.28, 0.32, 0.25)
			_box("concrete", Vector3(long + 0.02, 0.5, wide), mid - turn.y * 0.25, tone, turn)
			for k: float in [-1.0, 1.0]:
				_box("planks", Vector3(long, 0.24, 0.24), mid + turn.y * 0.11 + Vector3(0, 0, k * (wide * 0.5 - 0.12)), Color(1.0, 0.95, 0.85) if not wet else Color(0.55, 0.6, 0.45), turn)
		var end := (line[-1] as Vector2).x
		var at := x - 7.0
		var n := 0
		while at > end:
			var top := PIER_Y - (x - at - 1.5) / slope
			for k: float in [-1.0, 1.0]:
				var high := maxf(top + 1.0, 3.4)
				_box("planks", Vector3(0.34, high + 9.0, 0.34), Vector3(at, (high - 9.0) * 0.5, z + k * (wide * 0.5 + 0.2)), Color(1.0, 0.95, 0.85))
				_box("paint", Vector3(0.4, 0.12, 0.4), Vector3(at, high + 0.06, z + k * (wide * 0.5 + 0.2)), Color(0.5, 0.5, 0.47))
				if k > 0.0 and top < 1.8:      # a board with a stripe for every half meter
					for s_ in 8:
						_box("paint", Vector3(0.05, 0.25, 0.3), Vector3(at + 0.2, high - 0.3 - s_ * 0.25, z + k * (wide * 0.5 + 0.2)), Color(0.86, 0.86, 0.82) if s_ % 2 == 0 else Color(0.6, 0.08, 0.05))
			at -= 11.0
			n += 1
		s.places.get_or_add("ramps", []).append({"x": x, "z": z, "half": p.half, "slope": slope, "end": end, "low": p.low, "high": PIER_Y})


func _on_pier(z: float) -> bool:
	for p: Dictionary in d.piers:
		if absf(z - float(p.z)) < float(p.half) + 1.0:
			return true
	return false


func _copy(key: String, at: Vector3, yaw: float) -> void:
	s.copies.append({"key": key, "at": at, "yaw": yaw})


## A ladder from `foot` up to height `top`, climbed facing `into` the wall.
func _ladder(foot: Vector3, top: float, into: Vector3) -> void:
	s.ladders.append({"x": foot.x, "y": foot.y, "z": foot.z, "top": top, "yaw": atan2(-into.x, -into.z)})


func _viaduct() -> void:
	var v: Dictionary = d.viaduct
	var x := float(v.x)
	var side := float(v.width) * 0.5 + 1.1
	var z := -float(v.end) + 10.0
	while z < float(v.end):
		if not (z > 254.0 and z < 302.0) and not (z > -506.0 and z < -466.0):
			for k: float in [-1.0, 1.0]:
				_box("concrete", Vector3(1.2, 26.0, 1.5), Vector3(x + side * k, float(v.high) - 0.9 - 13.0, z), Color(0.82, 0.82, 0.78))
			for y: float in [float(v.low), float(v.high)]:
				_box("concrete", Vector3(side * 2.0 + 1.2, 1.1, 1.3), Vector3(x, y - 1.45, z), Color(0.8, 0.8, 0.76))
		z += 20.0
	# Both ends are shut until the road goes on.
	for k: float in [-1.0, 1.0]:
		for y: float in [float(v.low), float(v.high)]:
			_box("paint", Vector3(float(v.width), 1.3, 0.4), Vector3(x, y + 0.9, k * (float(v.end) + 1.4)), Color(0.75, 0.28, 0.04))


func _piers() -> void:
	var x0 := float(d.shore) - 0.6
	for p: Dictionary in d.piers:
		var z := float(p.z)
		var half := float(p.half)
		var x1 := x0 - float(p.length)
		s.piers.append({"a": [x0, z], "b": [x1, z], "hw": half, "y": PIER_Y})
		var x := x0 - 2.0
		while x > x1 + 1.0:            # a timber curb or a railing down both sides
			for k: float in [-1.0, 1.0]:
				if k > 0.0 and absf(x - 0.5 - (x0 + x1) * 0.5) < 2.0:
					continue           # where the ladder comes up
				if p.get("rail", false):
					_copy("rail", Vector3(x - 0.5, PIER_Y, z + k * (half - 0.3)), PI * 0.5)
				else:
					_copy("curb", Vector3(x - 0.5, PIER_Y, z + k * (half - 0.3)), PI * 0.5)
			x -= 3.0
		_ladder(Vector3((x0 + x1) * 0.5, LOW, z + half + 0.25), PIER_Y, Vector3.FORWARD)
		_ladder(Vector3(x1 - 0.25, LOW, z + (20.0 if String(p.use) == "ferry" else 0.0)), PIER_Y, Vector3.RIGHT)      # not behind the boat
		match String(p.use):
			"warehouse": _shed(p, x0 - 22.0, x1 + 10.0, half - 4.5, 7.5, "metal", String(p.name).to_upper(), false)
			"market": _shed(p, x0 - 8.0, x1 + 26.0, half - 6.0, 8.5, "siding", "HALLOWAY FISH MARKET", true)
			"ferry": _terminal(z)
			"wheel": _wheel(Vector3(x0 - 70.0, PIER_Y, z))


## A long gabled hall on a pier, doors at both ends.
func _shed(p: Dictionary, x0: float, x1: float, half: float, h: float, wall: String, sign_text: String, market: bool) -> void:
	s.halls.append({"id": String(p.name), "x0": x1, "x1": x0, "z0": float(p.z) - half, "z1": float(p.z) + half, "y": PIER_Y, "h": h, "wall": wall, "sign": sign_text,
		"market": market, "seed": int(float(p.z)) + 1000})


func _terminal(z: float) -> void:
	s.halls.append({"id": "Ferry terminal", "x0": -330.0, "x1": -268.0, "z0": z - 33.0, "z1": z - 19.0, "y": PIER_Y, "h": 9.0, "wall": "concrete", "sign": "CASCARA STATE FERRIES", "market": true, "seed": 77})
	for k: float in [-1.0, 1.0]:       # toll booths and the boat ramp's towers
		_box("paint", Vector3(2.4, 2.7, 1.6), Vector3(-259.0, PIER_Y + 1.35, z + k * 5.2), Color(0.1, 0.28, 0.24))
		_box("paint", Vector3(3.2, 0.25, 2.6), Vector3(-259.0, PIER_Y + 2.85, z + k * 5.2), PALE)
		_box("paint", Vector3(1.6, 13.0, 1.6), Vector3(-417.0, PIER_Y + 6.5, z + k * 6.0), Color(0.1, 0.28, 0.24))
	_box("paint", Vector3(1.4, 1.2, 13.6), Vector3(-417.0, PIER_Y + 12.4, z), Color(0.1, 0.28, 0.24))
	for k: float in [-1.0, 1.0]:       # dolphins the boat leans on
		for n in 3:
			_box("planks", Vector3(1.6, 16.0, 1.6), Vector3(-426.0 - n * 16.0, -2.0, z + k * (13.0 + n)), Color.WHITE)
	_ferry(z)


## The Caldera, tied up at the end of Pier 40: a car deck level with the pier, open at both ends, stairs at the stern and a
## cabin for the passengers on top. She doesn't sail yet (4.11), so she is part of the pier.
func _ferry(z: float) -> void:
	const BOW := -421.4
	const STERN := -493.0
	const HALF_W := 11.3
	const UP := 5.4                    # from the car deck to the one above
	var hull := Color(0.045, 0.16, 0.13)
	var white := Color(0.52, 0.55, 0.53)
	var plate := Vector2(3.0, 4.0)     # painted steel
	var y := PIER_Y
	var mid := (BOW + STERN) * 0.5
	var long := BOW - STERN
	_box("paint", Vector3(long - 9.0, 7.0, HALF_W * 2.0), Vector3(mid, y - 3.56, z), hull)
	for k: float in [-1.0, 1.0]:       # both ends get narrower
		_box("paint", Vector3(4.5, 6.6, HALF_W * 2.0 - 3.0), Vector3(mid + k * (long * 0.5 - 2.3), y - 3.36, z), hull)
	_box("facade", Vector3(long - 9.0, 0.35, HALF_W * 2.0 + 0.3), Vector3(mid, y - 0.62, z), white, Basis(), Merge.Class.ALWAYS, plate)
	_box("concrete", Vector3(long, 0.1, HALF_W * 2.0 - 0.1), Vector3(mid, y - 0.03, z), Color(0.17, 0.18, 0.18))
	_box("paint", Vector3(2.6, 0.12, 9.0), Vector3(BOW + 0.7, y - 0.02, z), Color(0.35, 0.28, 0.05))      # the plate over the gap
	for lane: float in [-7.6, -3.2, 3.2, 7.6]:
		_box("paint", Vector3(long - 14.0, 0.02, 0.12), Vector3(mid, y + 0.02, z + lane), Color(0.62, 0.52, 0.12))
	# The sides of the car deck: a bulwark, posts, and what the deck above rests on.
	var a := STERN + 8.6
	var b := BOW - 4.0
	for k: float in [-1.0, 1.0]:
		var side := z + k * (HALF_W - 0.15)
		_box("facade", Vector3(b - a, 1.25, 0.3), Vector3((a + b) * 0.5, y + 0.62, side), white, Basis(), Merge.Class.ALWAYS, plate)
		_box("facade", Vector3(b - a, 1.3, 0.3), Vector3((a + b) * 0.5, y + UP - 0.9, side), white, Basis(), Merge.Class.ALWAYS, plate)
		for n in 11:
			_box("facade", Vector3(1.0, UP - 0.2, 0.34), Vector3(lerpf(a + 0.5, b - 0.5, n / 10.0), y + UP * 0.5, side), white, Basis(), Merge.Class.ALWAYS, plate)
		for n in 4:                    # the open stern: rails
			_box("paint", Vector3(0.12, 1.1, 0.12), Vector3(STERN + 0.6 + n * 2.6, y + 0.55, side), white)
		_box("paint", Vector3(8.4, 0.1, 0.1), Vector3(STERN + 4.4, y + 1.1, side), white)
		_box("paint", Vector3(8.4, 0.08, 0.08), Vector3(STERN + 4.4, y + 0.55, side), white)
	for h: float in [0.55, 1.05]:
		_box("paint", Vector3(0.08, 0.08, HALF_W * 2.0 - 3.0), Vector3(STERN + 0.4, y + h, z), white)
	_box("facade", Vector3(22.0, UP - 0.2, 2.2), Vector3(mid + 2.0, y + UP * 0.5 - 0.1, z), white, Basis(), Merge.Class.ALWAYS, plate)             # engine casing
	_box("facade", Vector3(b - a + 0.6, 0.3, HALF_W * 2.0 + 0.2), Vector3((a + b) * 0.5, y + UP - 0.15, z), white, Basis(), Merge.Class.ALWAYS, plate)
	for n in 7:
		for k: float in [-5.4, 5.4]:
			_box("glow", Vector3(1.8, 0.06, 0.3), Vector3(lerpf(a + 4.0, b - 4.0, n / 6.0), y + UP - 0.34, z + k), Color(0.85, 0.95, 0.9), Basis(), Merge.Class.ALWAYS, Vector2(2.2, 0))
	# Stairs up from the stern.
	for n in 28:
		_box("paint", Vector3(0.34, 0.06, 1.5), Vector3(STERN + 1.0 + n * 0.275, y + (n + 1) * UP / 28.0 - 0.03, z + 7.6), Color(0.16, 0.18, 0.18))
	for k: float in [-0.8, 0.8]:
		_box("paint", Vector3(9.4, 0.12, 0.06), Vector3(STERN + 4.75, y + UP * 0.5 + 1.0, z + 7.6 + k), white, Basis(Vector3.BACK, atan2(UP, 7.7)))
	# Above: a cabin with windows all round, a walk around it, a wheelhouse at each end, the funnel.
	var top := y + UP
	_box("facade", Vector3(42.0, 2.9, 15.0), Vector3(mid + 2.0, top + 1.45, z), white, Basis(), Merge.Class.ALWAYS, plate)
	_box("glow", Vector3(38.0, 0.95, 15.06), Vector3(mid + 2.0, top + 1.65, z), Color(0.9, 0.8, 0.55), Basis(), Merge.Class.ALWAYS, Vector2(0.7, 0))
	for n in 13:
		_box("facade", Vector3(0.35, 1.0, 15.14), Vector3(mid + 2.0 - 18.6 + n * 3.1, top + 1.65, z), white, Basis(), Merge.Class.ALWAYS, plate)
	_box("paint", Vector3(45.0, 0.22, 18.0), Vector3(mid + 2.0, top + 3.0, z), Color(0.32, 0.35, 0.34))
	for k: float in [-1.0, 1.0]:
		var x := mid + 2.0 + k * 17.0
		_box("facade", Vector3(5.0, 2.7, 9.0), Vector3(x, top + 4.45, z), white, Basis(), Merge.Class.ALWAYS, plate)
		_box("glow", Vector3(5.06, 0.9, 9.06), Vector3(x, top + 4.75, z), Color(0.35, 0.55, 0.55), Basis(), Merge.Class.ALWAYS, Vector2(0.35, 0))
		_box("paint", Vector3(5.8, 0.2, 10.0), Vector3(x, top + 5.9, z), hull)
		for m in 17:
			_box("paint", Vector3(0.08, 1.05, 0.08), Vector3(lerpf(a, b, m / 16.0), top + 0.52, z + k * (HALF_W - 0.2)), white)
		for h: float in [0.55, 1.05]:
			_box("paint", Vector3(b - a, 0.07, 0.07), Vector3((a + b) * 0.5, top + h, z + k * (HALF_W - 0.2)), white)
	for h: float in [0.55, 1.05]:      # across the bow end; the stern end leaves room for the stairs
		_box("paint", Vector3(0.07, 0.07, HALF_W * 2.0), Vector3(b, top + h, z), white)
		_box("paint", Vector3(0.07, 0.07, HALF_W + 6.6), Vector3(a, top + h, z - (HALF_W - 6.6) * 0.5), white)
	_box("paint", Vector3(4.2, 5.2, 3.0), Vector3(mid + 2.0, top + 5.6, z), hull)
	_box("paint", Vector3(4.3, 0.8, 3.1), Vector3(mid + 2.0, top + 7.2, z), Color(0.6, 0.42, 0.06))
	_box("paint", Vector3(0.2, 6.0, 0.2), Vector3(mid + 12.0, top + 6.0, z), STEEL)


func _wheel(foot: Vector3) -> void:
	var r := 23.0
	var hub := foot + Vector3.UP * (r + 4.5)
	for side: float in [-2.2, 2.2]:
		for n in 32:
			var a := TAU * n / 32.0
			var b := TAU * (n + 1) / 32.0
			var p := hub + Vector3(cos(a), sin(a), 0) * r
			var q := hub + Vector3(cos(b), sin(b), 0) * r
			_box("paint", Vector3(p.distance_to(q) + 0.1, 0.3, 0.3), (p + q) * 0.5 + Vector3(0, 0, side), PALE, Basis(Vector3.BACK, (a + b) * 0.5 + PI * 0.5))
			_box("glow", Vector3(0.35, 0.35, 0.12), p + Vector3(0, 0, side * 1.12), Color("7fe0ff").srgb_to_linear(), Basis(), Merge.Class.ALWAYS, Vector2(2.5, 0))
		for n in 16:
			var a := TAU * n / 16.0
			_box("paint", Vector3(r, 0.12, 0.12), hub + Vector3(cos(a), sin(a), 0) * r * 0.5 + Vector3(0, 0, side), PALE, Basis(Vector3.BACK, a))
		for k: float in [-1.0, 1.0]:
			var leg := foot + Vector3(k * 9.5, 0, side * 2.2)
			var top := hub + Vector3(0, 0, side * 1.6)
			var dir := (top - leg).normalized()
			_box("paint", Vector3(0.9, leg.distance_to(top), 0.9), (leg + top) * 0.5, STEEL * 1.6, Basis(Quaternion(Vector3.UP, dir)))
	_box("paint", Vector3(1.4, 1.4, 9.0), hub, STEEL)
	for n in 16:
		var a := TAU * (n + 0.5) / 16.0
		var at := hub + Vector3(cos(a), sin(a), 0) * r + Vector3.DOWN * 1.3
		_box("paint", Vector3(2.1, 2.0, 2.4), at, [Color(0.55, 0.08, 0.05), Color(0.05, 0.22, 0.32), Color(0.6, 0.42, 0.06)][n % 3])
		_box("glow", Vector3(2.14, 0.7, 2.44), at + Vector3.UP * 0.25, Color(0.30, 0.27, 0.2), Basis(), Merge.Class.ALWAYS, Vector2(0.5, 0))
	_box("paint", Vector3(24.0, 0.4, 13.0), foot + Vector3.UP * 0.2, Color(0.32, 0.33, 0.33))


## Hollow Hill stairs, from 5th Avenue to the park: one box a step, set on the real slope.
func _stairs() -> void:
	const RISE := 0.17
	var x := 420.2
	var y := street_y(410.0) + LIFT
	var top := s.height(520.0, 0.0) + 0.1
	var from := x
	while y < top and x < 540.0:
		x += 0.02
		if s.height(x, 0.0) + 0.22 > y + RISE or x - from > 3.0:
			var deep := x - from
			_box("concrete", Vector3(deep + 0.35, 1.6, 3.6), Vector3(from + (deep + 0.35) * 0.5, y - 0.8, 0.0), Color(0.88, 0.87, 0.82))
			if int(y / RISE) % 12 == 0:
				_copy("lamp_low", Vector3(from + 0.3, y - 0.2, 2.3), PI * 0.5)
			from = x
			if s.height(x, 0.0) + 0.22 > y + RISE:
				y += RISE
	_box("concrete", Vector3(16.0, 1.4, 26.0), Vector3(from + 8.0, y - 0.7, 0.0), Color(0.88, 0.87, 0.82))
	for k in 8:
		if absf(k - 3.5) > 1.0:
			_copy("rail", Vector3(from + 0.4, y, (k - 3.5) * 3.2), 0.0)
	for k: float in [-7.0, 7.0]:
		_seat(Vector3(from + 5.0, y, k), PI * 0.5)
	s.places.lookout = {"x": from + 3.0, "y": y, "z": 5.0}


func _seat(at: Vector3, yaw: float) -> void:
	s.places.seats.append({"x": at.x, "y": at.y, "z": at.z, "yaw": yaw, "prop": s.places.props.size()})
	_prop("bench", at, yaw)


## Something that can be moved or broken: a row of data/props.json. Its place in this list is its number for good, so
## what is new goes at the end of _furniture, not in between.
func _prop(kind: String, at: Vector3, yaw: float) -> void:
	var p: Array = [kind, snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001), snappedf(yaw, 0.001)]
	if kind == "lamp":                 # how the ground falls away under its light, 11 m either way
		var x := at.x - 2.56 * sin(yaw)
		p.append_array([snappedf(street_y(x - 11.0) + LIFT - at.y, 0.001), snappedf(street_y(x + 11.0) + LIFT - at.y, 0.001)])
	s.places.props.append(p)


## Lamps down every avenue, and what stands about on sidewalks and the promenade.
func _furniture() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(d.seed), "furniture")
	for a: Dictionary in d.avenues:
		var side := float(a.width) * 0.5 + 0.55
		var y := float(a.y) + LIFT
		var z := -float(d.edge) + 20.0
		while z < float(d.edge) - 10.0:
			var off := _to_street(z)
			if off > 13.0:
				var inside := absf(z) < float(d.slice)
				_prop("lamp", Vector3(float(a.x) - side, y, z), -PI * 0.5)
				_prop("lamp", Vector3(float(a.x) + side, y, z + 0.01), PI * 0.5)
				if inside:
					for k: float in [-1.0, 1.0]:
						var at := Vector3(float(a.x) + k * side, y, z + r.randf_range(5.0, 11.0))
						if _to_street(at.z) < 12.0:
							continue
						match r.randi() % 6:
							0: _prop("hydrant", at, 0.0)
							1: _prop("bin", at, 0.0)
							2: _prop("newsbox", at, PI * 0.5 * k)
							3, 4:
								if float(a.x) > 100.0:
									s.street_trees.append([at.x + k * 0.3, y, at.z, r.randf_range(0.5, 0.68)])
			z += 28.0
	for j in range(-20, 21):
		var z := j * 20.0 + 7.0
		if _to_street(z) > 10.0:
			_seat(Vector3(-233.5, PIER_Y, z), PI * 0.5)
			if j % 2 == 0:
				_prop("bin", Vector3(-233.4, PIER_Y, z + 2.2), 0.0)
	for c: Dictionary in d.columns:        # dumpsters down the alleys
		for j in range(-5, 6):
			var z := j * 70.0 + r.randf_range(-18.0, 18.0)
			if _to_street(z) > 14.0 and absf(z) < float(d.slice):
				var k := -1.0 if r.randf() < 0.5 else 1.0
				_prop("dumpster", Vector3(float(c.alley) + k * 3.3, street_y(float(c.alley)) + LIFT, z), PI * 0.5 * k)
				for n in r.randi() % 4:
					_prop("bag", Vector3(float(c.alley) + k * r.randf_range(2.6, 3.7), street_y(float(c.alley)) + LIFT, z + (1.35 + n * 0.55) * (1.0 if n % 2 == 0 else -1.0)), r.randf() * TAU)
	_clutter(r)


## Everything smaller. Along the avenues in the line the lamps stand in, so nothing blocks a door.
func _clutter(r: RandomNumberGenerator) -> void:
	var slice := float(d.slice)
	for a: Dictionary in d.avenues:
		var side := float(a.width) * 0.5 + 0.55
		var y := float(a.y) + LIFT
		for k: float in [-1.0, 1.0]:
			var x := float(a.x) + k * side
			var out := PI * 0.5 * k        # its front to the street
			var z := -slice + 5.0
			var n := 0
			while z < slice - 5.0:
				if _to_street(z) > 16.0:
					n += 1
					if n % 2 == 0 and _free(x, z + 2.9):
						_prop("meter", Vector3(x, y, z + 2.9), out)
				z += 6.6
			z = -slice + 26.0
			while z < slice - 20.0:
				var at := Vector3(x + k * 0.9, y, z + r.randf_range(-3.0, 3.0))
				if _to_street(at.z) > 17.0:
					match r.randi() % 9:
						0, 1:
							if _free(x + k * 1.0, at.z, 2.4):
								_shelter(Vector3(x + k * 0.85, y, at.z), out)
						2, 3, 4:
							if _free(at.x, at.z, 1.6):
								_cafe(at, r)
						5:
							if _free(x, at.z):
								_prop("mailbox", Vector3(x, y, at.z), out)
						6:
							if _free(x, at.z, 0.9):
								_prop("plant", Vector3(x, y, at.z), 0.0)
				z += 24.0
			for st: Dictionary in d.streets:       # where the cross streets come out
				var sz := float(st.z)
				if absf(sz) < slice:
					if not _has_lights(d.avenues.find(a), d.streets.find(st)):
						_prop("stop", Vector3(float(a.x) + k * (side + 0.7), y, sz - k * 7.4), -PI * 0.5 * k)
	_lights()
	for n in 5:                        # someone is always digging
		var a: Dictionary = d.avenues[n % d.avenues.size()]
		var z := (n - 2) * 130.0 + 62.0
		var x := float(a.x) + 3.0
		for i in 6:
			_prop("cone", Vector3(x - 2.0 + i * 0.35, float(a.y), z + 9.0 - i * 2.4), r.randf() * TAU)
		_prop("barrier", Vector3(x, float(a.y), z - 5.5), 0.0)
		_prop("barrier", Vector3(x, float(a.y), z + 9.5), 0.0)
		_prop("barrel", Vector3(x + 0.9, float(a.y), z + 3.0), 0.0)
	for c: Dictionary in d.columns:        # behind the shops
		for j in range(-7, 8):
			var z := j * 52.0 + r.randf_range(-14.0, 14.0)
			var x := float(c.alley) + (3.3 if r.randf() < 0.5 else -3.3)
			if _to_street(z) > 15.0 and absf(z) < slice and _free(x, z, 2.2):
				_heap(Vector3(x, street_y(x) + LIFT, z), r)
	for p: Dictionary in d.piers:          # and what waits on the quay side of the sheds
		if String(p.use) in ["warehouse", "market"]:
			for i in 7:
				_heap(Vector3(float(d.shore) - 6.0 - r.randf() * 11.0, PIER_Y, float(p.z) + (r.randf() - 0.5) * (float(p.half) * 2.0 - 5.0)), r)


## Is there room beside what already stands about?
func _free(x: float, z: float, room: float = 0.8) -> bool:
	for p: Array in s.places.props:
		if absf(float(p[1]) - x) < room and absf(float(p[3]) - z) < room:
			return false
	for t: Array in s.street_trees:
		if absf(float(t[0]) - x) < room and absf(float(t[2]) - z) < room:
			return false
	return true


func _shelter(at: Vector3, yaw: float) -> void:
	_prop("shelter", at, yaw)
	var turn := Basis(Vector3.UP, yaw)
	for x: float in [-0.85, 0.85]:
		_prop("pane", at + turn * Vector3(x, 0.45, 0.6), yaw)


func _cafe(at: Vector3, r: RandomNumberGenerator) -> void:
	_prop("table", at, r.randf() * TAU)
	var turn := r.randf() * TAU
	for i in 2:
		var to := Vector3(sin(turn + i * PI), 0, cos(turn + i * PI)) * 0.62
		_prop("chair", at + to, turn + i * PI + r.randf_range(-0.3, 0.3))


func _heap(at: Vector3, r: RandomNumberGenerator) -> void:
	var yaw := r.randf() * TAU
	match r.randi() % 4:
		0:
			_prop("pallet", at, yaw)
			_prop("pallet", at + Vector3.UP * 0.147, yaw + r.randf_range(-0.1, 0.1))
			_prop("box", at + Vector3(0.1, 0.295, 0.05), yaw + 0.3)
		1:
			for i in 3:
				_prop("crate", at + Vector3((i % 2) * 0.72, 0.502 if i == 2 else 0.0, 0.0) + (Vector3(0.3, 0, 0) if i == 2 else Vector3.ZERO), r.randf_range(-0.08, 0.08))
		2:
			_prop("barrel", at, yaw)
			_prop("barrel", at + Vector3(0.2, 0, 0.75), yaw)
		3:
			for i in 4:
				_prop("box", at + Vector3((i % 2) * 0.56, floorf(i * 0.5) * 0.362, 0.0), r.randf_range(-0.12, 0.12))


## A post with an arm over the road at the far side of every crossing with lights, one for each way in. The lamps are
## src/view/signals.gd's.
func _lights() -> void:
	for i in d.avenues.size():
		for j in d.streets.size():
			if not _has_lights(i, j):
				continue
			var x := float(d.avenues[i].x)
			var z := float(d.streets[j].z)
			var y := float(d.avenues[i].y) + LIFT
			if not _is_lit(x, z):
				continue               # a corner of town: nobody to wait for
			var a := float(d.avenues[i].width) * 0.5 + 0.7
			var b := float(d.street_width) * 0.5 + 0.7
			# Traffic that goes north sees the one at the north-east corner, and so on round.
			if j > 0:
				_prop("signal", Vector3(x - a, y, z + b + 0.8), PI)
			if j < d.streets.size() - 1:
				_prop("signal", Vector3(x + a, y, z - b - 0.8), 0.0)
			if i > 0:
				_prop("signal", Vector3(x + a + 0.8, y, z + b), -PI * 0.5)
			if i < d.avenues.size() - 1:
				_prop("signal", Vector3(x - a - 0.8, y, z - b), PI * 0.5)


func _is_lit(x: float, z: float) -> bool:
	return s.graph.nodes.any(func(n: Dictionary) -> bool: return not (n.signal as Dictionary).is_empty() and Vector2((n.pos as Vector3).x - x, (n.pos as Vector3).z - z).length() < 3.0)


## Places along the curbs of the avenues, nose the way the lane goes. Which cars stand there is src/vehicles/cars.gd's.
func _parking() -> void:
	for a: Dictionary in d.avenues:
		for k: float in [-1.0, 1.0]:
			var z := -float(d.slice) + 5.0
			while z < float(d.slice) - 5.0:
				if _to_street(z) > 16.0:
					s.places.parking.append({"x": float(a.x) + k * (float(a.width) * 0.5 - 1.15), "y": float(a.y), "z": z, "yaw": 0.0 if k > 0.0 else PI})
				z += 6.6
	for p: Vector2 in [Vector2(-438.0, 5.4), Vector2(-447.0, 5.4), Vector2(-456.0, 5.4), Vector2(-438.0, -5.4), Vector2(-466.0, 9.2)]:
		s.places.parking.append({"x": p.x, "y": PIER_Y + 0.02, "z": 140.0 + p.y, "yaw": -PI * 0.5})      # aboard the ferry


func _to_street(z: float) -> float:
	var best := INF
	for st: Dictionary in d.streets:
		best = minf(best, absf(z - float(st.z)))
	return best


func _trees() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(d.seed), "trees")
	for n in 5200:
		var east := n < 3900
		var x := r.randf_range(434.0, 1000.0) if east else r.randf_range(-200.0, 430.0)
		var z := r.randf_range(-980.0, 980.0) if east else r.randf_range(728.0, 990.0) * (1.0 if r.randf() < 0.5 else -1.0)
		if east and absf(z) < 7.0:
			continue                   # the stairs
		var up := _hill_at(x, z) if east else 0.0
		# The top is a park, and it keeps its view: nothing tall between the lookout and the water.
		if up > 0.9 and r.randf() < 0.9 or east and x < 545.0 and absf(z) < 30.0 + (x - 420.0) * 0.5 and r.randf() < 0.92:
			continue
		s.trees.append([x, s.height(x, z), z, r.randf_range(0.7, 1.45), int(r.randf() < 0.22)])
