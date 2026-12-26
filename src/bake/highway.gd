extends RefCounted
## What stands along the freeways: guardrails, the cables between the two halves, walls that keep the noise from the houses, green
## signs, mile posts, reflectors, lamps. plan() works out once where everything goes, from the road graph and data/highways.json;
## draw() writes it into the cells' mergers. Few triangles and no new materials: rails are one bent strip as long as a piece of road,
## posts are copies. Lamps are props, so they bend and can be shot out. docs/systems/highways.md

const Merge := preload("res://src/bake/cell_merge.gd")
const Cells := preload("res://src/world/cells.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const Roads := preload("res://src/bake/road_bake.gd")
const Signs := preload("res://src/bake/sign_kit.gd")
const Rng := preload("res://src/core/rng.gd")
const C := Merge.Class
const TABLE := "res://data/highways.json"
const FACE := {"face": "archivo", "track": 0.02}
const SHINES := -9.0                # UV2.y of what throws a headlight's beam back: src/render/painted.gdshader
const ZINC := Color(0.30, 0.315, 0.32)
const DARK := Color(0.10, 0.105, 0.11)
const NEAR := 32.0                 # m, squares of _near
const RAIL := [[0.46, 0.0], [0.53, 0.075], [0.625, 0.01], [0.72, 0.075], [0.79, 0.0]]      # m up, m toward the road: a W on its side
const RAIL_AT := 0.35              # m from the asphalt
const STEP := 10.0                 # m between two looks at what a rail would run into
const SHORTEST := 40.0
const WALL := 4.6                  # m high
const WALL_AT := 63.0              # m from the middle of the freeway, past the ramps
const ROOM := 1.2                  # m everything keeps from other roads

static var _d: Dictionary = {}

var src: MapSource
var rows: Dictionary = {}          # what draw() needs: rails, cables, walls: [points ...], boards, spans, posts: key -> [Transform3D]
var _near: Dictionary = {}         # NEAR squares -> [[edge, from, to, half], ...]
var _cells: Dictionary = {}
var _m: Merge
var _o := Vector3.ZERO


static func table() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _d


func _init(source: MapSource) -> void:
	src = source
	rows = {"rails": [], "cables": [], "walls": [], "boards": [], "spans": [], "posts": {}}
	for i in src.graph.edges.size():
		var e := src.graph.edges[i]
		if String(e.deck) in ["portal", "tunnel", "pier"]:
			continue
		var p: PackedVector3Array = e.points
		for k in p.size() - 1:
			var a := p[k].min(p[k + 1])
			var b := p[k].max(p[k + 1])
			for x in range(floori(a.x / NEAR) - 1, floori(b.x / NEAR) + 2):
				for z in range(floori(a.z / NEAR) - 1, floori(b.z / NEAR) + 2):
					(_near.get_or_add(Vector2i(x, z), []) as Array).append([i, p[k], p[k + 1], float(e.width) * 0.5])


# --------------------------------------------------------------------------------------------------------------- where
## m from p to the closest other road that is between `low` and `high` m over it; at most NEAR.
func room(p: Vector3, own: int, low: float = -5.0, high: float = 5.0) -> float:
	var best := NEAR
	for s: Array in _near.get(Vector2i(floori(p.x / NEAR), floori(p.z / NEAR)), []):
		if int(s[0]) == own:
			continue
		var a: Vector3 = s[1]
		var b: Vector3 = s[2]
		var on := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		var long := Vector2(b.x - a.x, b.z - a.z).length()
		var y := lerpf(a.y, b.y, on.distance_to(Vector2(a.x, a.z)) / maxf(long, 0.01)) - p.y
		if y > low and y < high:
			best = minf(best, on.distance_to(Vector2(p.x, p.z)) - float(s[3]))
	return best


## A point `s` m along an edge, `side` m to the right of its middle, and the way it runs there.
static func beside(p: PackedVector3Array, s: float, side: float) -> Array:
	for k in p.size() - 1:
		var d := p[k].distance_to(p[k + 1])
		if s <= d or k == p.size() - 2:
			var way := (p[k + 1] - p[k]) * Vector3(1, 0, 1)
			way = way.normalized()
			return [p[k].lerp(p[k + 1], clampf(s / maxf(d, 0.001), 0.0, 1.0)) + Vector3(-way.z, 0.0, way.x) * side, way]
		s -= d
	return [p[0], Vector3.BACK]


## prop: (kind, at, yaw) puts a row of data/props.json there. half: (freeway, m along its line, +1 or -1) -> the middle of that half.
func plan(freeways: Array, exits: Array, prop: Callable, half: Callable, deck: Callable) -> void:
	var names := {}
	for f: Dictionary in freeways:
		names[f.name] = f
	for i in src.graph.edges.size():
		var e := src.graph.edges[i]
		if e.cls != "freeway" or e.deck == "portal" or not e.get("oneway", false):
			continue
		if names.has(e.name):
			_beside_main(i, e, names[e.name])
		elif e.deck == "" and float(e.width) < 8.0 and (String(e.name).ends_with(" exit") or String(e.name).ends_with("on-ramp")):
			_beside_ramp(i, e)
	for i in src.graph.edges.size():
		var e := src.graph.edges[i]
		if e.cls == "main" and e.deck == "" and float(e.get("walk", 0.0)) <= 0.0 and float(e.length) > 90.0:
			_beside_country(i, e, prop)
	for f: Dictionary in freeways:
		_between(f, half)
		_miles(f, half, deck)
		_walls(f, half)
		_litter(f, prop, half, deck)
	_exits(freeways, exits, half, deck)
	for s: Dictionary in table().signs:
		for f: Dictionary in freeways:
			if f.id == s.freeway:
				_on_posts(f, float(s.at), float(s.half), s.style, s.lines, half, deck)
	_lamps(freeways, prop, half, deck)
	for w: Dictionary in table().shut:
		for f: Dictionary in freeways:
			if f.id == w.freeway:
				_shut(f, w, prop, half)


## Points along an edge with nothing in the way, in pieces: [[Vector3 ...] ...]. ask: (m along, point) -> does it want one here.
func _runs(i: int, e: Dictionary, side: float, up: float, ask: Callable) -> Array:
	var out: Array = []
	var run := PackedVector3Array()
	var total := float(e.length)
	var n := maxi(floori(total / STEP), 1)
	for k in n + 1:
		var s := total * k / n
		var at: Vector3 = beside(e.points, s, side)[0] + Vector3.UP * up
		if room(at, i) > ROOM and bool(ask.call(s, at)):
			run.append(at)
			continue
		if run.size() * STEP > SHORTEST:
			out.append(run)
		run = PackedVector3Array()
	if run.size() * STEP > SHORTEST:
		out.append(run)
	return out


func _rail(pts: PackedVector3Array, to_road: float) -> void:
	rows.rails.append([pts, to_road])


func _beside_main(i: int, e: Dictionary, _f: Dictionary) -> void:
	if e.deck != "":
		return
	var half := float(e.width) * 0.5
	var a_deck := _meets_deck(int(e.a))
	var b_deck := _meets_deck(int(e.b))
	var salt := Rng.mix(i, "rail")
	for side: float in [1.0, -1.0]:
		var off := half + Roads.shoulder(e, side) + RAIL_AT
		var wants := func(s: float, at: Vector3) -> bool:
			if a_deck and s < 70.0 or b_deck and s > float(e.length) - 70.0:
				return true
			if room(at, i, 4.0, 22.0) < 26.0:
				return true            # the pillars of a road overhead
			if side < 0.0:
				return false
			var way: Vector3 = beside(e.points, s, 0.0)[1]
			var out := at + Vector3(-way.z, 0.0, way.x) * 9.0
			if src.height(out.x, out.z) < at.y - 1.6:
				return true
			return (Rng.mix(salt, str(int(s / 170.0))) & 0xff) < 96
		for run: PackedVector3Array in _runs(i, e, off * side, -Roads.FALL, wants):
			_rail(run, -side)
	# Thin posts with a reflector wherever there is no rail to carry one.
	var s := 30.0
	while s < float(e.length) - 30.0:
		var here := beside(e.points, s, half + Roads.shoulder(e, 1.0) + 0.55)
		var at: Vector3 = here[0]
		if room(at, i) > ROOM and not _on_rail(at):
			_post("post_white", at - Vector3.UP * 0.12, here[1])
		s += 61.0


func _meets_deck(n: int) -> bool:
	for k: int in src.graph.nodes[n].edges:
		if src.graph.edges[k].deck == "bridge":
			return true
	return false


func _on_rail(at: Vector3) -> bool:
	for r: Array in rows.rails:
		var p: PackedVector3Array = r[0]
		for k in p.size() - 1:
			if at.distance_to(Geometry3D.get_closest_point_to_segment(at, p[k], p[k + 1])) < 1.5:
				return true
	return false


## Where a ramp runs along a slope, a rail on the low side; posts with reflectors on the outside of the rest.
func _beside_ramp(i: int, e: Dictionary) -> void:
	for side: float in [1.0, -1.0]:
		var off := (float(e.width) * 0.5 + RAIL_AT + 0.1) * side
		var wants := func(s: float, at: Vector3) -> bool:
			if s < 45.0 or s > float(e.length) - 25.0:
				return false
			var way: Vector3 = beside(e.points, s, 0.0)[1]
			var out := at + Vector3(-way.z, 0.0, way.x) * 13.0 * side
			return src.height(out.x, out.z) < at.y - 1.7
		for run: PackedVector3Array in _runs(i, e, off, -0.05, wants):
			_rail(run, -side)
	var s := 60.0
	while s < float(e.length) - 30.0:
		var here := beside(e.points, s, float(e.width) * 0.5 + 0.7)
		var at: Vector3 = here[0]
		if room(at, i) > ROOM and not _on_rail(at):
			_post("post_white", at - Vector3.UP * 0.25, here[1])
		s += 24.0


## The roads that lead out to the freeways: a line of power poles on one side, reflectors on the other, a rail where it goes down.
func _beside_country(i: int, e: Dictionary, prop: Callable) -> void:
	_beside_ramp(i, e)
	var half := float(e.width) * 0.5
	var s := 24.0
	var last := -INF
	while s < float(e.length) - 24.0:
		var here := beside(e.points, s, -half - 3.4)
		var at: Vector3 = here[0]
		var way: Vector3 = here[1]
		if room(at, i) > 1.6 and room(at, i, 3.0, 22.0) > 6.0:
			prop.call("powerpole_can" if Rng.mix(i, str(int(s))) & 7 == 0 else "powerpole", at - Vector3.UP * 0.5, atan2(way.x, way.z), 1.0 if s - last < 60.0 else 0.0)
			last = s
		s += 38.0


## Barbed wire on cedar posts round the fields.
func fields(farms: Array) -> void:
	rows.fences = []
	for f: Dictionary in farms:
		var r: Array = f.rect
		var c: Array[Vector2] = [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]
		for k in 4:
			var a := c[k]
			var b := c[(k + 1) % 4]
			var n := roundi(a.distance_to(b) / STEP)
			var run := PackedVector3Array()
			for i in n + 1:
				var q := a.lerp(b, float(i) / n)
				var at := Vector3(q.x, src.height(q.x, q.y), q.y)
				var open := k == 0 and i in [n / 2, n / 2 + 1]           # the way in
				if room(at, -1) > 9.0 and not open:
					run.append(at)
				if room(at, -1) <= 9.0 or open or i == n:
					if run.size() > 2:
						rows.fences.append(run)
					run = PackedVector3Array()


## What falls off cars and what is left of truck tires ends up on the shoulder, and now and then somebody pays for a big picture.
func _litter(f: Dictionary, prop: Callable, half: Callable, deck: Callable) -> void:
	const LOST := ["car_part__hubcap", "cardboard", "car_part__bumper", "car_part__muffler", "tires", "cardboard", "car_part__wheel", "suitcase__open"]
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(77, String(f.id))
	var total := long(f)
	var s := 100.0
	while s < total - 100.0:
		s += r.randf_range(18.0, 70.0)
		var side := 1.0 if r.randf() < 0.5 else -1.0
		var here := _by(f, s, side, r.randf_range(0.9, 2.0), half)
		var at: Vector3 = here[0]
		if s > total - 100.0 or deck.call(f, s) or room(at, _own_edge(at - _right(here[1]) * 6.0)) < 1.5:
			continue
		if r.randf() < 0.16:
			prop.call(LOST[r.randi() % LOST.size()], at - Vector3.UP * 0.02, r.randf() * TAU, 0.0)
		else:
			(rows.posts.get_or_add("shred%d" % (r.randi() % 3), []) as Array).append(Transform3D(Basis(Vector3.UP, r.randf() * TAU), at - Vector3.UP * 0.015))
	for b: Array in table().billboards:
		if b[0] != f.id:
			continue
		var here := _by(f, float(b[2]), float(b[1]), 17.0, half)
		var at: Vector3 = here[0]
		var way: Vector3 = here[1].rotated(Vector3.UP, 0.12)
		at.y = src.height(at.x, at.z) - 0.1
		if room(at, -1) > 6.0:
			prop.call(String(b[3]), at, atan2(way.x, way.z), 0.0)


func _post(key: String, at: Vector3, way: Vector3) -> void:
	(rows.posts.get_or_add(key, []) as Array).append(Transform3D(Basis(Vector3.UP.cross(-way), Vector3.UP, -way), at))


static func long(f: Dictionary) -> float:
	var sum := 0.0
	for k in (f.line as Array).size() - 1:
		sum += Vector2(float(f.line[k + 1][0]) - float(f.line[k][0]), float(f.line[k + 1][2]) - float(f.line[k][2])).length()
	return sum


## Cables down the middle where the two halves run side by side on the ground: they catch who falls asleep, and give.
func _between(f: Dictionary, half: Callable) -> void:
	var run := PackedVector3Array()
	var total := long(f)
	var s := 60.0
	while s < total - 60.0:
		var a: Vector3 = half.call(f, s, 1.0)
		var b: Vector3 = half.call(f, s, -1.0)
		var at := a.lerp(b, 0.36)
		var ground := src.height(at.x, at.z)
		var fine := absf(ground - a.y) < 1.8 and room(at, -1, 4.0, 22.0) > 9.0 and room(at, -1) > 2.0
		if fine:
			at.y = ground
			run.append(at)
		if not fine or s + STEP >= total - 60.0:
			if run.size() * STEP > SHORTEST:
				rows.cables.append(run)
			run = PackedVector3Array()
		s += STEP


## The number a freeway's miles have reached, `s` m along its line.
static func mile(f: Dictionary, s: float) -> float:
	var m: Dictionary = table().miles[f.id]
	var a: Array = f.line[0]
	var b: Array = f.line[1]
	var from := float(a[2]) if absf(float(b[2]) - float(a[2])) > 1.0 else float(a[0])
	return float(m.first) + (from + s - float(m.zero)) * float(m.way) / 1609.344


func _miles(f: Dictionary, half: Callable, deck: Callable) -> void:
	var total := long(f)
	var last := {}
	var s := 80.0
	while s < total - 80.0:
		var fifth := roundi(mile(f, s) * 5.0)
		if absf(mile(f, s) * 5.0 - fifth) < 0.02 and not last.has(fifth):
			last[fifth] = true
			for side: float in [1.0, -1.0]:
				var up: bool = deck.call(f, s)
				var here := _by(f, s, side, (0.18 if up else float(Roads.PAVED[1.0]) + 0.8), half)
				var at: Vector3 = here[0] + Vector3.UP * (0.9 if up else -0.2)
				if room(at, -1) < (-9.0 if up else 0.5):
					continue
				var digits := str(floori(fifth / 5.0 + 0.001))
				var lines: Array = [["MILE", 0.085]]
				for ch in digits:
					lines.append([ch, 0.17])
				if fifth % 5 != 0:
					lines.append(["." + str(fifth % 5 * 2), 0.12])
				rows.boards.append({"at": at + Vector3.UP * (0.75 if up else 1.15), "way": here[1], "style": "guide", "lines": lines, "small": true, "posts": 1})
		s += 1.0


## m along, beside a half: `out` m past the edge of its lanes on the right. [point, the way traffic runs]
func _by(f: Dictionary, s: float, side: float, out: float, half: Callable) -> Array:
	var a: Vector3 = half.call(f, s, side)
	var b: Vector3 = half.call(f, s + side * 5.0, side)
	var way := ((b - a) * Vector3(1, 0, 1)).normalized()
	return [a + Vector3(-way.z, 0.0, way.x) * (5.0 + out), way]


## Between the freeway and the houses, where there are any.
func _walls(f: Dictionary, half: Callable) -> void:
	for side: float in [1.0, -1.0]:
		var run := PackedVector3Array()
		var total := long(f)
		var s := 40.0
		while s < total - 40.0:
			var mid := (half.call(f, s, 1.0) as Vector3).lerp(half.call(f, s, -1.0), 0.5)
			var here := _by(f, s, side, 0.0, half)
			var way: Vector3 = here[1]
			var at := mid + Vector3(-way.z, 0.0, way.x) * WALL_AT
			at.y = src.height(at.x, at.z)
			var fine := absf(at.y - mid.y) < 14.0 and room(at, -1, -9.0, 9.0) > 5.0 and _houses(at, Vector3(-way.z, 0.0, way.x))
			if fine:
				run.append(at)
			if not fine or s + STEP >= total - 40.0:
				if run.size() >= 4:
					rows.walls.append([run, Vector3(way.z, 0.0, -way.x)])
				run = PackedVector3Array()
			s += STEP


## Is there a lot within 90 m behind the wall, and none in it?
func _houses(at: Vector3, out: Vector3) -> bool:
	var found := false
	for p: Dictionary in src.parcels:
		var r := Rect2(float(p.x0), float(p.z0), float(p.x1) - float(p.x0), float(p.z1) - float(p.z0))
		if r.grow(2.5).has_point(Vector2(at.x, at.z)):
			return false
		found = found or r.grow(14.0).has_point(Vector2(at.x + out.x * 60.0, at.z + out.z * 60.0))
	return found


# --------------------------------------------------------------------------------------------------------------- signs
## For each way off: a board a quarter mile ahead, one over the lanes where one has to choose, one in the fork, and after the way on a
## board that says what road this is.
func _exits(freeways: Array, exits: Array, half: Callable, deck: Callable) -> void:
	for x: Dictionary in exits:
		var row: Dictionary = (table().exits as Dictionary).get(x.name, {})
		var f: Dictionary = {}
		for g: Dictionary in freeways:
			if g.id == x.freeway:
				f = g
		if row.is_empty() or f.is_empty():
			continue
		var total := long(f)
		for side: float in [1.0, -1.0]:
			var off := float(x.s) - float(x.reach) * side            # where the ramp leaves
			var on := float(x.s) + float(x.reach) * side
			var names: Array = (row.lines as Array).map(func(l: String) -> Array: return [l, 0.50])
			var through: Array = table().through[f.id][0 if side > 0.0 else 1]
			var tab := "EXIT " + String(row.number)
			var ahead := off - 430.0 * side
			if ahead > 60.0 and ahead < total - 60.0:
				_overhead(f, ahead, side, [{"x": 2.4, "lines": names + [["1/4 MILE", 0.30]], "tab": tab}], half, deck)
			var choose := off - 46.0 * side
			if choose > 40.0 and choose < total - 40.0:
				_overhead(f, choose, side, [{"x": 2.9, "lines": names, "tab": tab, "arrow": true},
					{"x": -2.7, "lines": [[through[1], 0.26], [through[2], 0.40]], "shield": through[0], "down": true}], half, deck)
			var fork := _by(f, off + side * 47.0, side, 1.35, half)
			rows.boards.append({"at": (fork[0] as Vector3) + Vector3.UP * 1.5, "way": fork[1], "style": "guide", "lines": [["EXIT", 0.22], [row.number, 0.30]], "posts": 2, "arrow": true})
			var after := on + side * 95.0
			if after > 60.0 and after < total - 60.0 and not deck.call(f, after):
				var here := _by(f, after, side, 4.6, half)
				if room(here[0], -1) > 2.6:
					rows.boards.append({"at": (here[0] as Vector3) + Vector3.UP * 1.5, "way": here[1], "style": "guide", "lines": [[through[1], 0.26]], "shield": through[0], "posts": 1})


## A steel truss over one half with boards on it. x of a board: m right of the middle.
func _overhead(f: Dictionary, s: float, side: float, boards: Array, half: Callable, deck: Callable) -> void:
	var up: bool = deck.call(f, s)
	var here := _by(f, s, side, -5.0, half)
	if room((here[0] as Vector3) + Vector3.UP * 8.0, -1, -4.5, 6.0) < 12.0:
		return                         # a road up there already
	var right := 5.62 if up else 8.6
	var left := -5.62 if up else -7.3
	if not up:
		while right < 14.0 and room((here[0] as Vector3) + _right(here[1]) * right, _own_edge(here[0])) < 0.9:
			right += 1.0               # a ramp is in the way
	rows.spans.append({"at": here[0], "way": here[1], "left": left, "right": right, "foot": 0.8 if up else -0.6})
	for b: Dictionary in boards:
		var o := b.duplicate()
		o.at = (here[0] as Vector3) + _right(here[1]) * float(b.x) + Vector3.UP * 6.0 - (here[1] as Vector3) * 0.42
		o.way = here[1]
		o.style = "guide"
		o.posts = 0
		rows.boards.append(o)


func _own_edge(p: Vector3) -> int:
	var best := -1
	var least := 3.0
	for s: Array in _near.get(Vector2i(floori(p.x / NEAR), floori(p.z / NEAR)), []):
		var d := Geometry3D.get_closest_point_to_segment(p, s[1], s[2]).distance_to(p)
		if d < least:
			least = d
			best = int(s[0])
	return best


static func _right(way: Vector3) -> Vector3:
	return Vector3(-way.z, 0.0, way.x)


func _on_posts(f: Dictionary, s: float, side: float, style: String, lines: Array, half: Callable, deck: Callable) -> void:
	if deck.call(f, s):
		return
	for k in 12:                       # past what is in the way
		var here := _by(f, s + side * k * 15.0, side, 5.2, half)
		if room(here[0], -1) > 3.0 and room(here[0], -1, 3.0, 22.0) > 8.0:
			rows.boards.append({"at": (here[0] as Vector3) + Vector3.UP * 1.7, "way": here[1], "style": style, "lines": lines, "posts": 2})
			return


# --------------------------------------------------------------------------------------------------------------- props
func _lamps(freeways: Array, prop: Callable, half: Callable, deck: Callable) -> void:
	for l: Array in table().lamps:
		for f: Dictionary in freeways:
			if f.id != l[0]:
				continue
			var a: Array = f.line[0]
			var from := float(a[2]) if absf(float(f.line[1][2]) - float(a[2])) > 1.0 else float(a[0])
			var n := 0
			var s := float(l[1]) - from
			while s < float(l[2]) - from:
				for side: float in [1.0, -1.0]:
					var at_s := s + (32.0 if side < 0.0 else 0.0)
					var up: bool = deck.call(f, at_s)
					var here := _by(f, at_s, side, 0.15 if up else 3.0, half)
					var at: Vector3 = here[0]
					if up and _own_edge(at - _right(here[1]) * 5.15) == -1 or room(at, _own_edge(at - _right(here[1]) * (5.15 if up else 8.0)), -5.0, 12.0) < 1.6:
						continue
					var way: Vector3 = here[1]
					# Its arm reaches out along its own -z: over the lanes.
					prop.call("lamp", at + Vector3.UP * (0.9 if up else -0.16), atan2(_right(way).x, _right(way).z), -0.9 if up else 0.16)
				s += 64.0
				n += 1


## A shoulder closed for work: signs that say so, barrels that taper in, somebody's lights and a heap of barriers.
func _shut(f: Dictionary, w: Dictionary, prop: Callable, half: Callable) -> void:
	var side := float(w.half)
	var from := float(w.at)
	for k in 9:
		var here := _by(f, from + side * k * float(w.long) / 9.0, side, 2.2 - minf(k * 0.45, 1.7), half)
		prop.call("road_barrier__drum", (here[0] as Vector3) - Vector3.UP * 0.02, k * 1.3, 0.0)
	for q: Array in [["light_tower", 0.72, 1.9], ["jersey_barrier", 0.80, 1.5], ["jersey_barrier", 0.845, 1.5], ["pipe_stack", 0.93, 1.6], ["portable_toilet", 1.02, 4.4]]:
		var here := _by(f, from + side * float(q[1]) * float(w.long), side, float(q[2]), half)
		var way: Vector3 = here[1]
		prop.call(String(q[0]), (here[0] as Vector3) - Vector3.UP * (0.03 if float(q[2]) < 2.4 else 0.45), atan2(_right(way).x, _right(way).z) if q[0] != "jersey_barrier" else atan2(way.x, way.z) + PI * 0.5, 0.0)
	for q: Array in [[-230.0, [["ROAD", 0.26], ["WORK", 0.26], ["AHEAD", 0.26]]], [-110.0, [["SHOULDER", 0.24], ["CLOSED", 0.24]]]]:
		var here := _by(f, from + side * float(q[0]), side, 3.1, half)
		rows.boards.append({"at": (here[0] as Vector3) + Vector3.UP * 1.3, "way": here[1], "style": "work", "lines": q[1], "posts": 1})


# --------------------------------------------------------------------------------------------------------------- drawing
func _at(p: Vector3) -> void:
	var c := Cells.at(p.x, p.z)
	if not _cells.has(c):
		_cells[c] = Merge.new()
	_m = _cells[c]
	_o = Vector3(floorf(p.x / Cells.SIZE) * Cells.SIZE, 0.0, floorf(p.z / Cells.SIZE) * Cells.SIZE)


func draw(cells: Dictionary, full: bool) -> void:
	_cells = cells
	for w: Array in rows.walls:
		_draw_wall(w[0], w[1], full)
	if not full:
		return
	Signs.load_all()
	for r: Array in rows.rails:
		_draw_rail(r[0], r[1])
	for p: PackedVector3Array in rows.cables:
		_draw_cables(p, [0.53, 0.68, 0.83, 0.96], "post_cable", 5.0)
	for p: PackedVector3Array in rows.get("fences", []):
		_draw_cables(p, [0.42, 0.72, 1.02], "post_wood", 3.34)
	for s: Dictionary in rows.spans:
		_draw_span(s)
	for b: Dictionary in rows.boards:
		_draw_board(b)
	for key: String in rows.posts:
		for xf: Transform3D in rows.posts[key]:
			_at(xf.origin)
			if key.begins_with("shred"):
				_m.add(&"glow", C.PROPS, _kit(key)[0][1], xf.translated(-_o))
			else:
				_m.copy(StringName(key), C.PROPS, _kit(key), xf.translated(-_o))


static var _made: Dictionary = {}

static func _kit(key: String) -> Array:
	if _made.has(key):
		return _made[key]
	var m := Merge.new()
	var put := func(mat: StringName, size: Vector3, at: Vector3, c: Color, info: Vector2 = Vector2.ZERO) -> void:
		m.box(mat, C.PROPS, size, Transform3D(Basis(), at), c, info)
	match key:
		"post_white":                  # a flexible post: its back and front carry a strip of glass beads
			put.call(&"glow", Vector3(0.10, 1.35, 0.03), Vector3(0, 0.55, 0), Color(0.62, 0.62, 0.58))
			put.call(&"glow", Vector3(0.075, 0.16, 0.045), Vector3(0, 1.08, 0), Color(0.80, 0.80, 0.76), Vector2(2.2, SHINES))
		"post_rail":                   # -z looks down the road, the rail is at x = 0
			put.call(&"glow", Vector3(0.10, 1.9, 0.15), Vector3(-0.27, -0.16, 0), ZINC * 0.8)
			put.call(&"glow", Vector3(0.19, 0.36, 0.15), Vector3(-0.11, 0.625, 0), Color(0.115, 0.085, 0.06))
		"post_cable":
			put.call(&"glow", Vector3(0.05, 1.5, 0.07), Vector3(0, 0.30, 0), ZINC)
			put.call(&"glow", Vector3(0.055, 0.07, 0.08), Vector3(0, 0.99, 0), Color(0.80, 0.55, 0.05), Vector2(1.6, SHINES))
		"post_wood":
			put.call(&"glow", Vector3(0.12, 1.9, 0.12), Vector3(0, 0.32, 0), Color(0.12, 0.092, 0.065))
		"shred0", "shred1", "shred2":  # the tread of a truck tire that came off in one piece
			var n := key.right(1).to_int()
			for i in 4 + n:
				m.box(&"glow", C.PROPS, Vector3(0.21, 0.018, 0.16), Transform3D(Basis(Vector3.UP, i * 0.16 * (n - 1)) * Basis(Vector3.RIGHT, 0.5 * sin(i * 1.7 + n)), Vector3(0.05 * i * i * 0.3 * (n - 1), 0.03 + 0.045 * absf(sin(i * 1.3 + n)), i * 0.145 - 0.3)), Color(0.018, 0.018, 0.019))
		"post_wall":
			put.call(&"concrete", Vector3(0.42, WALL + 1.6, 0.42), Vector3(0, WALL * 0.5 - 0.62, 0), Color(0.62, 0.60, 0.55))
	_made[key] = m.commit()[0].surfaces
	return _made[key]


## to_road: +1 = the road is on the right of the way the points go.
func _draw_rail(p: PackedVector3Array, to_road: float) -> void:
	var total := (p.size() - 1) * STEP
	for k in p.size() - 1:
		var a := p[k]
		var b := p[k + 1]
		_at((a + b) * 0.5)
		var way := ((b - a) * Vector3(1, 0, 1)).normalized()
		var to := _right(way) * to_road
		# Its ends lean away from the road and go down, so that nobody is run through.
		var bend := func(end: bool) -> Vector3: return (-to * 0.55) if end else Vector3.ZERO
		var a2: Vector3 = a - _o + (bend.call(k == 0) as Vector3)
		var b2: Vector3 = b - _o + (bend.call(k == p.size() - 2) as Vector3)
		for i in RAIL.size() - 1:
			var lo: Array = RAIL[i]
			var hi: Array = RAIL[i + 1]
			var c: Array[Vector3] = [a2 + to * float(lo[1]) + Vector3.UP * float(lo[0]), a2 + to * float(hi[1]) + Vector3.UP * float(hi[0]), b2 + to * float(hi[1]) + Vector3.UP * float(hi[0]), b2 + to * float(lo[1]) + Vector3.UP * float(lo[0])]
			_both(c, ZINC * (0.92 if i % 2 == 0 else 1.06))
		var mid := (a2 + b2) * 0.5 + Vector3.UP * 0.4
		_m.block(Vector3(0.14, 0.82, a.distance_to(b)), Transform3D(Basis.looking_at((b2 - a2).normalized()), mid))
		var n := roundi(STEP / 2.5)
		for i in n:
			var s := k * STEP + i * 2.5
			var at := a2.lerp(b2, float(i) / n)
			var on := Transform3D(Basis(to, Vector3.UP, to.cross(Vector3.UP)), at)
			_m.copy(&"post_rail", C.PROPS, _kit("post_rail"), on)
			if roundi(s / 2.5) % 6 == 3:   # part of the big mesh: another kind of post would be another draw
				_m.box(&"glow", C.PROPS, Vector3(0.09, 0.10, 0.02), on.translated_local(Vector3(-0.1, 0.87, 0)), Color(0.80, 0.80, 0.76), Vector2(2.2, SHINES))
	for end: int in [0, p.size() - 1]:    # a plate with stripes on what faces the traffic
		_at(p[end])
		var way := ((p[1] - p[0]) * Vector3(1, 0, 1)).normalized()
		var at := p[end] - _o - _right(way) * to_road * 0.55 + Vector3.UP * 0.62
		_m.box(&"glow", C.PROPS, Vector3(0.40, 0.44, 0.12), Transform3D(Basis.looking_at(way), at), Color(0.62, 0.42, 0.02), Vector2(1.4, SHINES))


## A strip seen from both sides; the way it faces is the way to the road.
func _both(c: Array[Vector3], color: Color) -> void:
	var uv: Array[Vector2] = [Vector2.ZERO, Vector2(0, 0.1), Vector2(10, 0.1), Vector2(10, 0)]
	_m.quad(&"glow", C.BUILDINGS, c, uv, color)
	c.reverse()
	_m.quad(&"glow", C.PROPS, c, uv, color * 0.8)


func _draw_cables(p: PackedVector3Array, ys: Array, post: String, every: float) -> void:
	for k in p.size() - 1:
		_at((p[k] + p[k + 1]) * 0.5)
		var a := p[k] - _o
		var b := p[k + 1] - _o
		for y: float in ys:
			var c: Array[Vector3] = [a + Vector3.UP * (y - 0.013), a + Vector3.UP * (y + 0.013), b + Vector3.UP * (y + 0.013), b + Vector3.UP * (y - 0.013)]
			var uv: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
			_m.quad(&"glow", C.PROPS, c, uv, ZINC * 0.75)
			c.reverse()
			_m.quad(&"glow", C.PROPS, c, uv, ZINC * 0.75)
		var way := (b - a).normalized()
		_m.block(Vector3(0.08, 0.98, a.distance_to(b)), Transform3D(Basis.looking_at(way), (a + b) * 0.5 + Vector3.UP * 0.49))
		var n := roundi(STEP / every)
		for i in n:
			_m.copy(StringName(post), C.PROPS, _kit(post), Transform3D(Basis.looking_at((way * Vector3(1, 0, 1)).normalized()), a.lerp(b, float(i) / n)))


## Concrete planks between posts, a ledge on top. in_: the way to the freeway.
func _draw_wall(p: PackedVector3Array, in_: Vector3, full: bool) -> void:
	var gray := Color(0.70, 0.68, 0.62)
	for k in p.size() - 1:
		_at((p[k] + p[k + 1]) * 0.5)
		var way := ((p[k + 1] - p[k]) * Vector3(1, 0, 1)).normalized()
		var turn := Basis.looking_at(way)
		var foot := minf(p[k].y, p[k + 1].y)
		var high := WALL + absf(p[k].y - p[k + 1].y)
		var mid := (p[k] + p[k + 1]) * 0.5
		mid.y = foot
		mid -= _o
		var end := smoothstep(0.0, 3.0, minf(k, p.size() - 2 - k) + 1.0)          # it steps down at both ends
		high *= lerpf(0.45, 1.0, end)
		_m.box(&"concrete", C.ALWAYS, Vector3(0.22, high + 0.9, STEP), Transform3D(turn, mid + Vector3.UP * (high * 0.5 - 0.45)), gray)
		if not full:
			continue
		_m.box(&"concrete", C.BUILDINGS, Vector3(0.40, 0.16, STEP), Transform3D(turn, mid + Vector3.UP * (high + 0.06)), gray * 0.86)
		for i in 2:
			_m.copy(&"post_wall", C.BUILDINGS, _kit("post_wall"), Transform3D(turn, mid + way * (i * 0.5 - 0.5) * STEP + Vector3.UP * (high - WALL)))


func _draw_span(s: Dictionary) -> void:
	_at(s.at)
	var way: Vector3 = s.way
	var turn := Basis(_right(way), Vector3.UP, -way)
	var at: Vector3 = (s.at as Vector3) - _o
	var left := float(s.left)
	var right := float(s.right)
	var beam := func(size: Vector3, p: Vector3, tilt: Basis = Basis(), c: Color = ZINC) -> void:
		_m.box(&"paint", C.BUILDINGS, size, Transform3D(turn * tilt, at + turn * p), c)
	var high := 7.7
	for x: float in [left, right]:
		beam.call(Vector3(0.34, high - float(s.foot) + 0.8, 0.34), Vector3(x, (high + 0.8 + float(s.foot)) * 0.5, 0))
		_m.box(&"concrete", C.BUILDINGS, Vector3(0.8, 1.5, 0.8), Transform3D(turn, at + turn * Vector3(x, float(s.foot) - 0.35, 0)), Color(0.7, 0.7, 0.66))
	for y: float in [6.7, 7.9]:
		beam.call(Vector3(right - left, 0.13, 0.13), Vector3((left + right) * 0.5, y, 0))
	var n := roundi((right - left) / 1.4)
	for k in n:
		var x0 := lerpf(left, right, float(k) / n)
		var x1 := lerpf(left, right, float(k + 1) / n)
		var tall := 1.2 * (1.0 if k % 2 == 0 else -1.0)
		beam.call(Vector3(Vector2(x1 - x0, tall).length(), 0.07, 0.07), Vector3((x0 + x1) * 0.5, 7.3, 0), Basis(Vector3.BACK, atan2(tall, x1 - x0)))


## at = the middle of its lower edge. The layout: a tab with the exit's number, a shield, lines of text, an arrow.
func _draw_board(b: Dictionary) -> void:
	_at(b.at)
	var way: Vector3 = b.way
	var k := Signs.new(_m, -way)
	var small: bool = b.get("small", false)
	var style: Array = table().styles[b.style]
	var plate := Color(String(style[0])).srgb_to_linear()
	var ink := Color(String(style[1])).srgb_to_linear()
	var edge := 0.035 if small else 0.14
	var gap := 0.028 if small else 0.13
	var wide := 0.0
	var tall := edge * 2.0
	var texts: Array = []
	for l: Array in b.lines:
		var t := Signs.letters(String(l[0]), float(l[1]), FACE)
		var w := Signs._long(String(l[0]), FACE) * float(l[1])
		texts.append([t, float(l[1])])
		wide = maxf(wide, w)
		tall += float(l[1]) + gap
	tall -= gap
	var shield := 0.0
	if b.has("shield"):
		shield = 0.78
		wide = maxf(wide, 0.86)
		tall += shield + gap
	if b.get("arrow", false):
		tall += 0.50 if (b.lines as Array).size() < 2 or float(b.posts) > 0.0 else 0.0
	if b.get("down", false):
		tall += 0.42
	var aside: bool = b.get("arrow", false) and float(b.posts) == 0.0 and (b.lines as Array).size() > 1
	wide += edge * 2.0 + (0.02 if small else 0.18) + (0.75 if aside else 0.0)
	var foot: Vector3 = (b.at as Vector3) - _o
	var mid := foot + Vector3.UP * tall * 0.5
	var cls: int = C.PROPS if small else C.BUILDINGS
	_m.box(&"glow", cls, Vector3(wide, tall, 0.03), Transform3D(k.turn, mid), ZINC * 0.7)
	var face := mid + k.n * 0.025
	_plate(face, wide, tall, k, plate, cls, 0.30)
	if bool(style[2]):
		_border(face + k.n * 0.012, wide - edge * 0.55, tall - edge * 0.55, 0.008 if small else 0.028, k, ink, cls)
	var on := face + k.n * 0.02
	var y := tall * 0.5 - edge
	var shift := -0.32 if aside else 0.0
	if shield > 0.0:
		_shield(on + Vector3.UP * (y - shield * 0.5), shield, String(b.shield), k, cls)
		y -= shield + gap
	for t: Array in texts:
		_print(t[0], on + Vector3.UP * (y - float(t[1]) * 0.5) + k.right * shift, k, ink, cls)
		y -= float(t[1]) + gap
	if b.get("arrow", false):
		var tip := on + (k.right * (wide * 0.5 - 0.52) if aside else Vector3.UP * (y - 0.18))
		_arrow(tip, 0.52 if aside else 0.40, k, ink, cls, PI * 0.25)
	if b.get("down", false):
		_arrow(on + Vector3.UP * (y - 0.14), 0.36, k, ink, cls, PI)
	if b.has("tab"):
		var t := Signs.letters(String(b.tab), 0.26, FACE)
		var w := Signs._long(String(b.tab), FACE) * 0.26 + 0.34
		var at := mid + k.right * (wide - w) * 0.5 + Vector3.UP * (tall * 0.5 + 0.23)
		_m.box(&"glow", cls, Vector3(w, 0.44, 0.03), Transform3D(k.turn, at), ZINC * 0.7)
		_plate(at + k.n * 0.025, w, 0.44, k, plate, cls, 0.30)
		_border(at + k.n * 0.037, w - 0.07, 0.37, 0.022, k, ink, cls)
		_print(t, at + k.n * 0.045, k, ink, cls)
	var posts := int(b.posts)
	for i in posts:
		var x := 0.0 if posts == 1 else (i - 0.5) * wide * 0.62
		var size := 0.05 if small else 0.11
		var low := 0.95 if small and tall < 0.8 else 3.0
		_m.box(&"paint", cls, Vector3(size, low + tall * 0.8, size), Transform3D(k.turn, foot + k.right * x - k.n * (size * 0.5 + 0.02) + Vector3.UP * (tall * 0.4 - low * 0.5)), ZINC * 0.8)


func _face(p: Array, at: Vector3, k: Signs, c: Color, cls: int, power: float) -> void:
	var q: Array[Vector3] = []
	for v: Vector2 in p:
		q.append(at + k._at2(v))
	_m.quad(&"glow", cls, q, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], c, Vector2(power, SHINES))


func _plate(at: Vector3, w: float, h: float, k: Signs, c: Color, cls: int, power: float) -> void:
	var x := w * 0.5
	var y := h * 0.5
	_face([Vector2(-x, -y), Vector2(-x, y), Vector2(x, y), Vector2(x, -y)], at, k, c, cls, power)


func _border(at: Vector3, w: float, h: float, thick: float, k: Signs, c: Color, cls: int) -> void:
	for side: float in [-1.0, 1.0]:
		_plate(at + Vector3.UP * h * 0.5 * side, w, thick, k, c, cls, 0.9)
		_plate(at + k.right * w * 0.5 * side, thick, h, k, c, cls, 0.9)


func _print(t: Dictionary, at: Vector3, k: Signs, c: Color, cls: int) -> void:
	var s := _m.slot(&"glow", cls)
	var from := (s.v as PackedVector3Array).size()
	k.fill(t, at, c, 0.9, cls)
	var w: PackedVector2Array = s.w
	for i in range(from, w.size()):
		w[i] = Vector2(0.9, SHINES)
	s.w = w


## Points up, turned clockwise.
func _arrow(at: Vector3, size: float, k: Signs, c: Color, cls: int, turned: float) -> void:
	for q: Array in [[Vector2(-0.07, -0.5), Vector2(-0.07, 0.2), Vector2(0.07, 0.2), Vector2(0.07, -0.5)], [Vector2(-0.30, 0.10), Vector2(0, 0.5), Vector2(0, 0.30), Vector2(-0.20, 0.02)], [Vector2(0, 0.30), Vector2(0, 0.5), Vector2(0.30, 0.10), Vector2(0.20, 0.02)]]:
		_face(q.map(func(v: Vector2) -> Vector2: return (v * size).rotated(-turned)), at, k, c, cls, 0.9)


## Cascara's own: a mountain with the number in it, white on blue for an interstate, black on white for a state route.
func _shield(at: Vector3, size: float, number: String, k: Signs, cls: int) -> void:
	var big := number.length() < 2
	var out := [Vector2(-0.52, -0.30), Vector2(-0.52, 0.16), Vector2(-0.18, 0.50), Vector2(0.0, 0.34), Vector2(0.18, 0.50), Vector2(0.52, 0.16), Vector2(0.52, -0.30), Vector2(0.0, -0.52)]
	var layers: Array = [[1.0, Color(0.80, 0.80, 0.76), 0.0], [0.88, Color(0.012, 0.045, 0.19) if big else Color(0.80, 0.80, 0.76), 0.012]]
	if not big:
		layers[0][1] = Color(0.012, 0.012, 0.012)
	for l: Array in layers:
		for i in range(0, out.size(), 2):      # a fan of quads round the middle
			var a: Vector2 = out[i] * size * float(l[0])
			var b: Vector2 = out[(i + 1) % out.size()] * size * float(l[0])
			var c: Vector2 = out[(i + 2) % out.size()] * size * float(l[0])
			_face([Vector2.ZERO, a, b, c], at + k.n * float(l[2]), k, l[1], cls, 0.8)
	_print(Signs.letters(number, size * (0.56 if big else 0.46), FACE), at + k.n * 0.024 - Vector3.UP * 0.03, k, Color(0.80, 0.80, 0.76) if big else Color(0.012, 0.012, 0.012), cls)
