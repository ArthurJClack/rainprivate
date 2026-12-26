extends "res://tools/tests/test_base.gd"
## The freeways as src/bake/highway.gd and road_bake.gd build them (docs/systems/highways.md): shoulders and rumble strips, lanes that go
## straight on where a ramp leaves, nothing in anybody's way, signs that read the right way round. The big map's plan, no game.

const City := preload("res://src/bake/city.gd")
const Highway := preload("res://src/bake/highway.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Roads := preload("res://src/bake/road_bake.gd")
const Cells := preload("res://src/world/cells.gd")
const Under := preload("res://src/world/underfoot.gd")


func _ready() -> void:
	_feel()
	var s := City.make("halloway")
	var h: RefCounted = s.highway
	var look := Highway.new(s)
	var r: Dictionary = h.rows
	check(r.rails.size() > 20 and r.cables.size() > 4 and r.boards.size() > 60 and r.fences.size() > 6, "rails %d, cables %d, boards %d, fences %d" % [r.rails.size(), r.cables.size(), r.boards.size(), r.fences.size()])
	_clear(look, r)
	_boards(s, r)
	_props(s, look)
	_lanes(s)
	_cheap(s, h)
	done("HIGHWAY")


func _feel() -> void:
	var low := 0.0
	var steps := 0.0
	for k in 400:
		var y := Under.relief(k * 0.01, 0.0, "tarmac_rumble")
		low = minf(low, y)
		steps = maxf(steps, absf(y - Under.relief(k * 0.01 + 0.01, 0.0, "tarmac_rumble")))
	check(low < -0.01 and low > -0.02, "a rumble strip is felt: %.0f mm deep" % (-low * 1000.0))
	check(steps < 0.004, "and has no steps")
	check(Under.relief(3.3, 4.4, "tarmac") == 0.0, "the lanes stay flat")


## Nothing with a post stands on a road.
func _clear(look: Highway, r: Dictionary) -> void:
	var bad := 0
	for x: Array in r.rails:
		for p: Vector3 in x[0]:
			bad += int(look.room(p, -1) < 0.05)
	for x: PackedVector3Array in r.cables + r.fences:
		for p in x:
			bad += int(look.room(p, -1) < 0.5)
	check(bad == 0, "no rail, cable or fence runs across a road: %d points do" % bad)
	bad = 0
	for x: Dictionary in r.spans:
		for side: float in [float(x.left), float(x.right)]:
			var p: Vector3 = (x.at as Vector3) + Highway._right(x.way) * side
			bad += int(look.room(p, -1) < 0.1)
	check(bad == 0, "every overhead sign has its feet beside the road: %d don't" % bad)


func _boards(s: RefCounted, r: Dictionary) -> void:
	var numbers := {}
	for b: Dictionary in r.boards:
		if b.has("tab"):
			numbers[b.tab] = int(numbers.get(b.tab, 0)) + 1
	check(numbers.size() == 8, "each of the 8 exits is announced: %d are" % numbers.size())
	check(numbers.values().all(func(n: int) -> bool: return n >= 2), "from both sides")
	# Whoever drives toward a board sees its front.
	var cells := {}
	var h := Highway.new(s)
	h.rows.boards = [{"at": Vector3(64, 5, 64), "way": Vector3.BACK, "style": "guide", "lines": [["Lakeshore", 0.4]], "posts": 0}]
	h.draw(cells, true)
	var m: Merge = cells.values()[0]
	var a: Dictionary = m._slots[Merge.Class.BUILDINGS][&"glow"]
	var front := 0
	for k in range(0, (a.i as PackedInt32Array).size(), 3):
		if (a.w as PackedVector2Array)[a.i[k]].y == Highway.SHINES:
			var p: Vector3 = a.v[a.i[k]]
			front += int(((a.v[a.i[k + 2]] as Vector3) - p).cross((a.v[a.i[k + 1]] as Vector3) - p).z < 0.0)
	check(front > 50, "a board faces who comes along")
	h.src = null


func _props(s: RefCounted, look: Highway) -> void:
	var bad := 0
	var lamps := 0
	for p: Array in s.places.props:
		if p[0] in ["lamp", "powerpole", "powerpole_can", "billboard", "light_tower"] and look._own_edge(Vector3(p[1], p[2], p[3])) != -1:
			bad += 1
		lamps += int(p[0] == "lamp" and absf(float(p[1]) - 1400.0) < 32.0)
	check(bad == 0, "no lamp, pole or billboard on a road: %d are" % bad)
	check(lamps > 60, "%d lamps along I-7" % lamps)


## Where a ramp leaves, the lanes go on in one piece and the ground has no hole beside them.
func _lanes(s: RefCounted) -> void:
	var cells := {}
	var roads := Roads.new(s.graph, cells, func(_x: float, _z: float) -> bool: return false)
	roads.fine = true
	roads.bake()
	var hole := 0
	var looked := 0
	for f: float in [1386.0, 1414.0]:
		for z in range(-3400, 2400, 40):
			for x: float in [f - 4.8, f, f + 4.8]:
				looked += 1
				hole += int(not _over(cells, Vector3(x, 0, z + 0.7)))
	check(hole == 0, "I-7 has no holes: %d of %d looks fell through" % [hole, looked])


func _over(cells: Dictionary, p: Vector3) -> bool:
	var c := Cells.unpack(Cells.at(p.x, p.z))
	for i in range(-1, 2):
		for j in range(-1, 2):
			var m: Merge = cells.get(Cells.pack(c.x + i, c.y + j))
			if m == null:
				continue
			var a: Dictionary = (m._slots.get(Merge.Class.ALWAYS, {}) as Dictionary).get(&"road", {})
			if a.is_empty():
				continue
			var q := Vector2(p.x - (c.x + i) * 128.0, p.z - (c.y + j) * 128.0)
			for k in range(0, (a.i as PackedInt32Array).size(), 3):
				var t: Array = [a.v[a.i[k]], a.v[a.i[k + 1]], a.v[a.i[k + 2]]]
				if Geometry2D.point_is_inside_triangle(q, Vector2(t[0].x, t[0].z), Vector2(t[1].x, t[1].z), Vector2(t[2].x, t[2].z)):
					return true
	return false


## A few triangles a meter, and nothing at all of it in the far cells but the walls.
func _cheap(s: RefCounted, h: RefCounted) -> void:
	var cells := {}
	h.draw(cells, true)
	var most := 0
	for m: Merge in cells.values():
		var n := 0
		for cls: int in m._slots:
			for mat: StringName in m._slots[cls]:
				n += (m._slots[cls][mat].i as PackedInt32Array).size() / 3
		most = maxi(most, n)
	check(most < 9000, "the fullest cell gets %d triangles" % most)
	var far := {}
	h.draw(far, false)
	check(far.size() <= h.rows.walls.size() * 12, "far away only the walls are left")
