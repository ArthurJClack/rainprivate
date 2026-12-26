extends "res://tools/tests/test_base.gd"
## Sidewalks as road_bake.gd builds them (docs/systems/streetlife.md): curbs all the way, rounded corners, ramps one could roll
## a wheelchair up, slabs lifted by roots but never enough to trip a car. A crossing of two streets on flat ground, no game.

const Graph := preload("res://src/roads/graph.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Roads := preload("res://src/bake/road_bake.gd")

const AT := Vector3(64, 0, 64)         # the middle of a cell
const WIDE := 3.6
const HALF := 5.0
var _tris: Array = []                  # [a, b, c] of everything one walks on, in the world


func _ready() -> void:
	var trees: Array = []
	for k in 5:
		trees.append([AT.x + HALF + 0.85, 0.14, AT.z + 18.0 + k * 7.2, 0.8])
	var m := _build(true, trees)
	_tris = _up(m)
	_curbs()
	_ramps()
	_corners()
	_roots(trees)
	_colors(m)
	var plain := _up(_build(false, trees))
	check(plain.size() < _tris.size() / 2, "far away it is simpler: %d triangles, not %d" % [plain.size(), _tris.size()])
	done("SIDEWALKS")


func _build(fine: bool, trees: Array) -> Merge:
	var g := Graph.new()
	var mid := g.add_node(AT)
	var ends := {Vector3(0, 0, 60): "Oak Street", Vector3(0, 0, -60): "Oak Street", Vector3(60, 0, 0): "Slab Street", Vector3(-60, 0, 0): "Slab Street"}
	for d: Vector3 in ends:
		var n := g.add_node(AT + d, true)
		var pts := PackedVector3Array()
		for k in 4:
			pts.append(AT + d * k / 3.0)
		g.add_edge(mid, n, "street", pts, {"name": ends[d], "width": HALF * 2.0, "walk": WIDE, "surface": "tarmac_slabs" if d.x != 0.0 else "tarmac_bumpy"})
	g.finish()
	var cells := {}
	var r := Roads.new(g, cells, func(_x: float, _z: float) -> bool: return true)
	r.fine = fine
	r.plant(trees)
	r.bake()
	check(cells.size() == 1, "all of it in one cell")
	return cells.values()[0]


## Everything of the sidewalk that faces up.
func _up(m: Merge) -> Array:
	var out: Array = []
	for cls: int in m._slots:
		var s: Dictionary = (m._slots[cls] as Dictionary).get(&"walk", {})
		if s.is_empty():
			continue
		for k in range(0, (s.i as PackedInt32Array).size(), 3):
			var t: Array = [s.v[s.i[k]], s.v[s.i[k + 1]], s.v[s.i[k + 2]]]
			var n := ((t[2] - t[0]) as Vector3).cross(t[1] - t[0])
			if n.length() > 0.00001 and n.normalized().y > 0.5:
				out.append(t)
	return out


## m over the road, seen from above. -1 = no sidewalk here.
func _height(x: float, z: float) -> float:
	var best := -1.0
	var p := Vector2(x, z)
	for t: Array in _tris:
		var a := Vector2(t[0].x, t[0].z)
		var b := Vector2(t[1].x, t[1].z)
		var c := Vector2(t[2].x, t[2].z)
		var d := (b - a).cross(c - a)
		var v := (p - a).cross(c - a) / d
		var w := (b - a).cross(p - a) / d
		if v >= -0.0001 and w >= -0.0001 and v + w <= 1.0001:
			best = maxf(best, (t[0] as Vector3).y + v * (t[1].y - t[0].y) + w * (t[2].y - t[0].y))
	return best


func _curbs() -> void:
	var gaps := 0
	var tall := 0
	for i in 40:
		var along := 13.0 + i * 1.13
		for off: float in [0.02, 0.3, 1.0, 1.9, 3.0, 3.58]:
			for at: Vector2 in [Vector2(HALF + off, along), Vector2(-HALF - off, along), Vector2(along, HALF + off), Vector2(-along, -HALF - off)]:
				var h := _height(AT.x + at.x, AT.z + at.y)
				gaps += int(h < 0.139)
				tall += int(h > 0.14 + 0.046)
	check(gaps == 0, "the sidewalk has no holes (%d)" % gaps)
	check(tall == 0, "and nothing sticks up over 4.5 cm (%d)" % tall)
	check(_height(AT.x + HALF - 0.03, AT.z + 20.0) < 0.0, "it ends where the road begins")


func _ramps() -> void:
	var from := HALF + WIDE + 0.3 + 1.5            # the middle of the ramp, m from the crossing
	for turn in 4:
		for side: float in [-1.0, 1.0]:
			var look := func(off: float, along: float) -> float:
				var p := Vector2(side * (HALF + off), along).rotated(turn * PI * 0.5)
				return _height(AT.x + p.x, AT.z + p.y)
			var low: float = look.call(0.01, from)
			var top: float = look.call(1.56, from)
			var steep := 0.0
			for i in 15:
				steep = maxf(steep, (look.call(0.1 + (i + 1) * 0.1, from) - look.call(0.1 + i * 0.1, from)) / 0.1)
			if low > 0.02 or low < 0.0 or absf(top - 0.14) > 0.002 or steep > 0.0845:
				check(false, "arm %d side %d: a ramp from %.3f to %.3f m, %.1f %% steep" % [turn, side, low, top, steep * 100.0])
				return
			if look.call(0.01, from - 1.6) < 0.139 or look.call(0.01, from + 1.6) < 0.139:
				check(false, "arm %d side %d: the curb is back at both ends of the ramp" % [turn, side])
				return
	check(true, "eight ramps, flush with the gutter and no steeper than 1 in 12")


func _corners() -> void:
	var d := WIDE * (1.0 - sqrt(0.5))              # the curb of a quarter circle, off the point where the two streets meet
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var c := Vector2(AT.x, AT.z) + s * HALF
		var on := c + s * (d + 0.12)
		var off := c + s * (d - 0.12)
		check(absf(_height(on.x, on.y) - 0.14) < 0.001 and _height(off.x, off.y) < 0.0, "corner %s: a round curb (%.2f, %.2f)" % [s, _height(on.x, on.y), _height(off.x, off.y)])
		var back := c + s * (WIDE - 0.05)
		check(_height(back.x, back.y) > 0.139, "and paved to the houses")


func _roots(trees: Array) -> void:
	var by := 0
	for t: Array in trees:
		var up := 0.0
		for i in 60:
			up = maxf(up, _height(AT.x + HALF + 2.4, float(t[2]) - 3.0 + i * 0.1) - 0.14)
		by += int(up > 0.012)
	var free := 0
	for i in 200:                              # the other side has none
		free += int(_height(AT.x - HALF - 2.4, AT.z + 13.0 + i * 0.22) > 0.15)
	check(by >= 2, "roots lift the slabs beside %d of %d trees" % [by, trees.size()])
	check(free < 60, "and hardly ever where there is none (%d of 200 spots)" % free)


func _colors(m: Merge) -> void:
	var s: Dictionary = m._slots[Merge.Class.ALWAYS][&"road"]
	var kinds := {}
	for c: Color in s.c:
		kinds[Vector2i(roundi(c.r), roundi(c.g))] = true
	check(kinds.has(Vector2i(0, 0)) and kinds.has(Vector2i(0, 1)) and kinds.has(Vector2i(1, 1)), "slabs, asphalt between curbs and the crossing are told apart: %s" % [kinds.keys()])
