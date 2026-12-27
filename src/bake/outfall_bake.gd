extends RefCounted
## The opening of a storm drain in the bank of the sea (src/world/outfall.gd): the wall around it, a ledge, stairs, a piece of paving at
## their top, a lid over the pit the tunnel was laid in. All of it boxes. src/bake/sewers.gd says where. docs/systems/sewers.md

const MapSource := preload("res://src/bake/map_source.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Outfall := preload("res://src/world/outfall.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const FAR := 120.0                 # m a tunnel goes on past its last crossing, at most
const FLOOR := [2.3, 4.6]          # m its walkways lie over the sea: no tide gets in, and the gangway isn't a ladder
const ROOM := 0.35                 # m of ground over the vault, at least
const LOW := -5.0                  # the foot of the wall
const THICK := 0.6
const SIDE := 8.6                  # m the wall goes on past the opening
const BEHIND := 7.5                # m the paving at the top reaches back
const COVER := 6.6                 # m half the lid is wide: the pit is cut out of squares of 4 m
const DRY := Color(0.62, 0.61, 0.56)
const TIDE := Color(0.27, 0.31, 0.21)
const SUNK := Color(0.16, 0.19, 0.14)
const IRON := Color(0.10, 0.105, 0.11)
const RUST := Color(0.17, 0.085, 0.045)


## Where the tunnel of that street would come out, {} = it doesn't. from: the end of its last chamber. The water in there runs toward +z.
static func find(src: MapSource, run: Dictionary, floor_: float, from: float) -> Dictionary:
	if floor_ < float(FLOOR[0]) or floor_ > float(FLOOR[1]):
		return {}
	var x := float(run.x)
	var z := from
	while src.height(x, z) > -1.0:
		if z - from > FAR:
			return {}
		if src.height(x, z) < floor_ + Sewers.HIGH + 0.25 + ROOM and src.height(x, z + 6.0) > 0.0:
			return {}                  # a hollow on the way
		z += 0.5
	# The bank isn't straight: the wall stands before all of it.
	for k in range(-20, 24, 4):
		var out := z - 6.0
		while src.height(x + k, out) > -1.0:
			out += 0.5
			if out > z + 6.0:
				return {}
		z = maxf(z, out)
	var top := 0.0
	for k in range(-22, 8, 2):
		for q in range(6, 10):
			top = maxf(top, src.height(x + k, z - q))
	var all := Rect2(x - 23.0, from, 46.0, z + 6.0 - from)
	for p: Dictionary in src.parcels:
		if all.intersects(Rect2(float(p.x0), float(p.z0), float(p.x1) - float(p.x0), float(p.z1) - float(p.z0))):
			return {}
	for p: Dictionary in src.piers:
		if all.grow(float(p.hw) + 6.0).intersects(Rect2(float(p.a[0]), float(p.a[1]), 0, 0).expand(Vector2(float(p.b[0]), float(p.b[1])))):
			return {}
	return {"z": snappedf(z, 0.01), "top": snappedf(top + 0.05, 0.01)}


## r: the row of places.json. from: where the last chamber ends.
static func build(src: MapSource, r: Dictionary, from: float) -> void:
	var x := float(r.x)
	var y := float(r.y)
	var face := float(r.mouth.z)
	var top := float(r.mouth.top)
	var box := func(mat: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, c: Color) -> void:
		src.boxes.append({"mat": mat, "size": Vector3(x1 - x0, y1 - y0, z1 - z0), "xf": Transform3D(Basis(), Vector3(x + (x0 + x1) * 0.5, (y0 + y1) * 0.5, face + (z0 + z1) * 0.5)), "color": c, "cls": Merge.Class.ALWAYS, "info": Vector2.ZERO})
	var bar := func(a: Vector3, b: Vector3, thick: float, c: Color) -> void:
		var d := b - a
		var turn := Basis(Vector3.BACK, atan2(d.y, d.x)) if absf(d.z) < 0.01 else Basis(Vector3.UP, PI * 0.5)
		src.boxes.append({"mat": "paint", "size": Vector3(d.length(), thick, thick), "xf": Transform3D(turn, Vector3(x, 0, face) + (a + b) * 0.5), "color": c, "cls": Merge.Class.ALWAYS, "info": Vector2.ZERO})
	# A pillar of a bridge that would stand in the way: two thin ones in the wall do its work, one on each side.
	var free := Rect2(x + float(Outfall.LEDGE[0]), face - 0.2, SIDE - float(Outfall.LEDGE[0]), Outfall.OUT + 2.0)
	for b: Dictionary in src.boxes.duplicate():
		var at: Vector3 = b.xf.origin
		if b.mat == "concrete" and b.size.y > 6.0 and b.size.x < 14.0 and free.grow(0.8).has_point(Vector2(at.x, at.z)):
			src.boxes.erase(b)
			for side: float in [-1.0, 1.0]:
				box.call("concrete", side * 4.6 - 0.65, side * 4.6 + 0.65, top, at.y + b.size.y * 0.5, -THICK - 0.5, -0.04, b.color)
	# Masonry in the sea is dry on top, green as far as the tide goes, and dark under that.
	var wall := func(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
		for t: Array in [[LOW, -1.9, SUNK], [-1.9, 1.9, TIDE], [1.9, 99.0, DRY]]:
			var a := maxf(y0, float(t[0]))
			var b := minf(y1, float(t[1]))
			if b - a > 0.01:
				box.call("concrete", x0, x1, a, b, z0, z1, t[2])
	var west := Outfall.top(r) - Outfall.LANDING
	const H := Sewers.HALF
	wall.call(west, -H, LOW, top, -THICK, 0.0)
	wall.call(H, SIDE, LOW, top, -THICK, 0.0)
	wall.call(-H, H, LOW, y - Sewers.LOW - 0.02, -THICK, 0.0)
	wall.call(-H, H, y + Sewers.HIGH, top, -THICK, 0.0)
	box.call("concrete", west - 0.1, SIDE + 0.1, top, top + 0.16, -THICK - 0.05, 0.12, DRY * 1.1)      # the coping
	for side: float in [-1.0, 1.0]:      # what is left of the square around the round top, and the walkways through the wall
		box.call("concrete", minf(side * Sewers.GUTTER, side * H), maxf(side * Sewers.GUTTER, side * H), y - Sewers.LOW - 0.02, y, -THICK, 0.0, DRY)
		for i in 10:
			var a := H * i / 10.0
			var b := H * (i + 1) / 10.0
			var up := y + _arch((a + b) * 0.5)
			if y + Sewers.HIGH - up > 0.012:
				box.call("concrete", minf(side * a, side * b), maxf(side * a, side * b), up, y + Sewers.HIGH, -THICK, 0.0, DRY)
	for i in 15:                       # the stones around it
		var t := PI * (i + 0.5) / 15.0
		var at := Vector3(cos(t) * (H + 0.17), y + Sewers.SPRING + sin(t) * (Sewers.HIGH - Sewers.SPRING + 0.17), 0.05)
		var n := Vector2(cos(t) / H, sin(t) / (Sewers.HIGH - Sewers.SPRING))
		var tone := DRY * (0.78 + 0.13 * float(posmod(i * 7, 5)) / 4.0) if i != 7 else DRY * 1.12
		src.boxes.append({"mat": "concrete", "size": Vector3(0.36, 0.33, 0.22 if i != 7 else 0.32), "xf": Transform3D(Basis(Vector3.BACK, atan2(n.y, n.x)), Vector3(x, 0, face) + at), "color": tone, "cls": Merge.Class.ALWAYS, "info": Vector2.ZERO})
	for side: float in [-1.0, 1.0]:
		for i in 4:
			box.call("concrete", minf(side * H, side * (H + 0.34)), maxf(side * H, side * (H + 0.34)), y + i * 0.36 + 0.01, y + (i + 1) * 0.36 - 0.01, 0.0, 0.14, DRY * (0.8 + 0.06 * posmod(i * 3 + int(side), 4)))
	# The ledge, with the channel through it, on two feet.
	const G := Sewers.GUTTER
	var l0 := float(Outfall.LEDGE[0])
	var l1 := float(Outfall.LEDGE[1])
	box.call("concrete", l0, -G, y - 0.55, y, 0.0, Outfall.OUT, DRY)
	box.call("concrete", G, l1, y - 0.55, y, 0.0, Outfall.OUT, DRY)
	box.call("concrete", -G, G, y - 0.55, y - Sewers.LOW, 0.0, Outfall.OUT + 0.12, TIDE * 0.8)
	for q: float in [l0 * 0.55, l1 - 0.5]:
		wall.call(q - 0.3, q + 0.3, LOW, y - 0.55, Outfall.OUT - 1.0, Outfall.OUT - 0.25)
	# The stairs, on a block that stands in the sea, and the paving they lead up to.
	var n := Outfall.stairs(r)
	var rise := (top - y) / n
	wall.call(west, l0, LOW, y - 0.4, 0.0, Outfall.OUT)
	for i in n:
		var from_x := l0 - Outfall.STEP * (i + 1)
		box.call("concrete", from_x, from_x + Outfall.STEP, y - 0.4, y + rise * (i + 1), 0.0, Outfall.OUT, DRY * (0.95 if i % 2 == 0 else 1.0))
	box.call("concrete", west, west + Outfall.LANDING, y - 0.4, top, 0.0, Outfall.OUT, DRY)
	box.call("concrete", west, -SIDE + 0.1, top - 1.6, top, -BEHIND, -THICK, DRY * 0.95)
	# The lid over the pit, as high as the ground beside it.
	var a := from - face
	while a < -THICK - 0.01:
		var b := minf(a + 4.0, -THICK)
		var up := 0.0
		for q: float in [-COVER, COVER]:
			for z: float in [a, b]:
				up = maxf(up, src.height(x + q, minf(face + z, face - 5.0)))
		up = maxf(up + 0.05, y + Sewers.HIGH + 0.3)
		box.call("concrete", -COVER, COVER, y + Sewers.HIGH + 0.27, up, a, b, DRY * 0.9)
		a = b
	# Railings: along the ledge but for where the water falls, down the stairs, around the top.
	var rail := func(p: Vector3, q: Vector3) -> void:
		var many := maxi(ceili(p.distance_to(q) / 1.6), 1)
		for i in many + 1:
			var at := p.lerp(q, float(i) / many)
			box.call("paint", at.x - 0.025, at.x + 0.025, at.y, at.y + 1.02, at.z - 0.025, at.z + 0.025, IRON)
		for up: float in [0.5, 1.02]:
			bar.call(p + Vector3.UP * up, q + Vector3.UP * up, 0.05, IRON)
	var edge := Outfall.OUT - 0.07
	rail.call(Vector3(l0, y, edge), Vector3(-G - 0.25, y, edge))
	rail.call(Vector3(G + 0.25, y, edge), Vector3(l1, y, edge))
	rail.call(Vector3(west + Outfall.LANDING, top, edge), Vector3(l0, y, edge))
	rail.call(Vector3(west + 0.07, top, edge), Vector3(west + Outfall.LANDING, top, edge))
	rail.call(Vector3(west + 0.07, top + 0.1, 0.0), Vector3(west + 0.07, top, edge))
	rail.call(Vector3(west + Outfall.LANDING + 0.1, top + 0.16, -0.12), Vector3(-SIDE - 0.1, top + 0.16, -0.12))
	# The grate that used to be shut, against the wall, and what is left of its frame.
	for i in 8:
		box.call("paint", 2.05 + i * 0.2, 2.085 + i * 0.2, y + 0.06, y + 2.02, 0.05, 0.085, RUST)
	for up: float in [0.1, 1.0, 1.95]:
		box.call("paint", 2.0, 3.5, y + up, y + up + 0.06, 0.03, 0.1, RUST)
	for up: float in [0.35, 1.6]:
		box.call("paint", H + 0.3, 2.1, y + up, y + up + 0.09, 0.1, 0.17, RUST)
	for q: float in [-1.42, -1.16]:
		box.call("paint", q, q + 0.035, y, y + (0.42 if q < -1.3 else 0.2), -0.3, -0.265, RUST)
	# Piles hold the float, and let it go up and down.
	var f := Outfall.FLOAT
	for q: Vector2 in [Vector2(f.position.x + 1.4, f.position.y - 0.24), Vector2(f.end.x - 1.4, f.position.y - 0.24), Vector2(f.end.x + 0.26, f.end.y - 0.5)]:
		box.call("pile", q.x - 0.19, q.x + 0.19, -9.4, 4.0, q.y - 0.19, q.y + 0.19, Color(0.17, 0.13, 0.095))
	var clear := Rect2(x + west - 1.0, from, SIDE - west + 2.0, face + 2.0 - from)
	src.trees = src.trees.filter(func(t: Array) -> bool: return not clear.has_point(Vector2(float(t[0]), float(t[2]))))


## m over the walkways, the vault that far from the middle.
static func _arch(x: float) -> float:
	return Sewers.SPRING + sqrt(maxf(1.0 - x * x / (Sewers.HALF * Sewers.HALF), 0.0)) * (Sewers.HIGH - Sewers.SPRING)
