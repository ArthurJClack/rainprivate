extends RefCounted
## A car's body built from its row in data/cars.json: panels with real wheel arches, doors that come off as pieces of
## their own, glass, lamps, seats and a dash. Real models take over through docs/systems/assets.md; what they are cut
## into stays the same: body, doors (origin at the hinge), wheels, steering wheel.
##
## Worked out in m above the road, minus z forward; _put() moves it down to the car's own zero.

const Kit := preload("res://src/render/kit_models.gd")
const Models := preload("res://src/vehicles/models.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const PAINT := 0.0
const PLAIN := 1.0
const METAL := 2.0
const HEAD := 3.0
const TAIL := 4.0
const LEFT := 5.0
const RIGHT := 6.0
const BACKUP := 7.0
const DIALS := 8.0
const THIRD := 9.0
const STRIPE := 10.0
const MIRROR := 11.0
const RIM := 0.93                  # how much of its width the hood and the trunk lid take
const LIP := 0.05                  # m of the body in front of the hood and behind the trunk
const BLACK := Color(0.012, 0.012, 0.013)
const TRIM := Color(0.022, 0.022, 0.024)
const SEAT := Color(0.05, 0.048, 0.045)
const CHROME := Color(0.55, 0.56, 0.57)
const LAMP := Color(0.62, 0.64, 0.62)
const RED := Color(0.35, 0.012, 0.01)
const AMBER := Color(0.55, 0.17, 0.01)
const ACROSS_FULL := [-1.0, -0.86, -0.5, 0.0, 0.5, 0.86, 1.0]
const UP_FULL := [0.0, 0.1, 0.28, 0.48, 0.66, 0.82, 0.94, 1.0]
## How wide the side is by height, sills to shoulder.
const SIDE := [[0.0, 0.95], [0.1, 0.982], [0.45, 1.0], [0.7, 0.995], [0.88, 0.975], [1.0, 0.935]]

static var _done: Dictionary = {}
static var _far: Dictionary = {}
static var _specks: Dictionary = {}
static var _jobs: Dictionary = {}      # car -> [task, {parts}, who builds it], on another thread

var id := ""
var facts: Dictionary              # all that is asked about the car while it is built: _facts()
var s: Dictionary
var kind := ""
var boxy := false
var half := 0.9
var clear := 0.21
var ride := 0.4
var arches: Array = []             # [z, y, radius]
var _t: SurfaceTool
var _off := Vector3.ZERO
var low := false                   # the one for cars further off
var tiny := false                  # low, and simpler still: from about 150 m
var across: Array = ACROSS_FULL
var up_: Array = UP_FULL
var _group := 0
var apart := false                 # built on another thread
var _later: Array = []             # [mesh, its arrays]


## {body, glass, doors: [{mesh, glass, at, side}], hood, trunk (or none), front, rear: {mesh, at}, rim: {mesh, at, tilt},
## wheels: [mesh front, rear]}. at: where the piece turns, in the car's own space.
static func of(car: String) -> Dictionary:
	if _jobs.has(car):
		_take(car)
	if not _done.has(car):
		var b := new()
		_done[car] = b._build(car)
	return _done[car]


## Is it built? If not, some other thread starts on it: it is a whole frame's work.
static func ready(car: String) -> bool:
	if _done.has(car):
		return true
	if _jobs.has(car):
		if not WorkerThreadPool.is_task_completed(int(_jobs[car][0])):
			return false
		_take(car)
		return true
	if _jobs.is_empty():
		var root := (Engine.get_main_loop() as SceneTree).root
		if not root.tree_exiting.is_connected(_close):
			root.tree_exiting.connect(_close)
	var out := {}
	var b := new()
	b.apart = true
	b.facts = _facts(car)
	_jobs[car] = [WorkerThreadPool.add_task(func() -> void: out.parts = b._build(car), false, "car body"), out, b]
	return false


static func _take(car: String) -> void:
	WorkerThreadPool.wait_for_task_completion(int(_jobs[car][0]))
	for x: Array in (_jobs[car][2] as RefCounted)._later:
		(x[0] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, x[1])
	_done[car] = _jobs[car][1].parts
	_jobs.erase(car)


static func _close() -> void:
	for car: String in _jobs.keys():
		_take(car)


## Main thread. Asked before another thread builds: those lists grow while they are asked.
static func _facts(car: String) -> Dictionary:
	return {"row": Models.row(car), "spec": Models.spec(car), "doors": Models.doors(car), "seats": Models.seats(car), "rim": Models.rim(car),
		"floor": Models.floor_of(car), "clear": Models.clear(car), "trunk": Dents.trunk(car), "cabins": Kit.count("cabins", car)}


## Where the number plates sit, front and back, in the car's own space.
static func plates(car: String) -> Array:
	var b := new()
	b.id = car
	b.facts = _facts(car)
	b.s = Models.row(car).shape
	b.kind = String(Models.row(car)["class"])
	b.boxy = bool(b.s.get("boxy", false))
	b.half = float(b.s.width) * 0.5
	b.clear = Models.clear(car)
	b.ride = float(b.s.ride)
	var out: Array = []
	for dir: float in [-1.0, 1.0]:
		var z: float = b._nose() if dir < 0.0 else b._back()
		var lo: float = b._sill(z)
		var tall: float = b._shoulder(z) - lo
		var y := lo + tall * (0.40 if dir < 0.0 else (0.785 if b.kind in ["wagon", "suv", "van", "pickup", "hatch"] else 0.74))
		var p: Vector3 = b._face(dir, 0.0, y - 0.06, 0.012)
		var q: Vector3 = b._face(dir, 0.0, y + 0.06, 0.012)
		out.append(Vector3(0, y - b.ride, minf(p.z, q.z) if dir < 0.0 else maxf(p.z, q.z)))
	return out


func _build(car: String) -> Dictionary:
	id = car
	if facts.is_empty():
		facts = _facts(car)
	var row: Dictionary = facts.row
	var spec: Dictionary = facts.spec
	s = row.shape
	kind = String(row["class"])
	boxy = bool(s.get("boxy", false))
	half = float(s.width) * 0.5
	clear = float(facts.clear)
	ride = float(s.ride)
	for i in 2:
		var ax: Dictionary = spec.front if i == 0 else spec.rear
		arches.append([float(ax.position[2]), float(ax.radius) * 0.985, float(ax.radius) + (0.085 if clear > 0.33 else 0.06)])
	if low:
		var small := {"wheels": []}
		for ax: Dictionary in [spec.front, spec.rear]:
			small.wheels.append(_wheel(float(ax.radius), float(ax.width)))
		_all(small, spec)
		return small
	var solid := _new_tool()
	var glass := _new_tool()
	_sides(solid, [], true)
	_tops(solid)
	_ends(solid)
	_house(solid, glass, -1)
	_inside(solid)
	_under(solid)
	_extras(solid)
	var out := {"body": _done_with(solid), "glass": _done_with(glass), "doors": [], "wheels": []}
	for d: Dictionary in (facts.doors as Array):
		_off = Vector3(float(d.side) * half * 0.965, ride, float(d.z0))
		var t := _new_tool()
		var g := _new_tool()
		_sides(t, [d.z0, d.z1, d.side], false)
		_house(t, g, int(out.doors.size()))
		_door_bits(t, d)
		out.doors.append({"mesh": _done_with(t), "glass": _done_with(g), "at": _off - Vector3(0, ride, 0), "side": d.side})
		_off = Vector3.ZERO
	out.hood = _piece_of(Vector3(0, _shoulder(float(s.cowl[0])), float(s.cowl[0])), _hood)
	if bool(facts.trunk):
		out.trunk = _piece_of(Vector3(0, _shoulder(float(s.deck[0])), float(s.deck[0])), _trunk)
	out.front = _piece_of(Vector3(0, lerpf(_sill(_nose()), _shoulder(_nose()), 0.3), _nose()), _bumper.bind(-1.0))
	out.rear = _piece_of(Vector3(0, lerpf(_sill(_back()), _shoulder(_back()), 0.3), _back()), _bumper.bind(1.0))
	for i in 2:
		var ax: Dictionary = spec.front if i == 0 else spec.rear
		out.wheels.append(_wheel(float(ax.radius), float(ax.width)))
	var rim: Array = facts.rim
	out.rim = {"mesh": _rim(float(rim[2])), "at": rim[0], "tilt": rim[1]}
	return out


## Something that can come off: built around the point `at` it hangs from.
func _piece_of(at: Vector3, build: Callable) -> Dictionary:
	_off = at
	var t := _new_tool()
	build.call(t)
	_off = Vector3.ZERO
	return {"mesh": _done_with(t), "at": at - Vector3(0, ride, 0)}


func _new_tool() -> SurfaceTool:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	return t


static func _made(t: SurfaceTool) -> ArrayMesh:
	t.generate_normals()
	t.index()
	return t.commit()


## The same for whoever may be at work on another thread.
func _done_with(t: SurfaceTool) -> ArrayMesh:
	if not apart:
		return _made(t)
	t.generate_normals()
	t.index()
	var m := ArrayMesh.new()           # empty until _take(): only the main thread may fill it
	_later.append([m, t.commit_to_arrays()])
	return m


# ------------------------------------------------------------------------------------------------------------- shapes
static func _between(list: Array, x: float) -> float:
	if x <= float(list[0][0]):
		return list[0][1]
	for i in range(1, list.size()):
		if x <= float(list[i][0]):
			return lerpf(list[i - 1][1], list[i][1], (x - float(list[i - 1][0])) / maxf(float(list[i][0]) - float(list[i - 1][0]), 0.001))
	return list[-1][1]


func _nose() -> float:
	return float(s.nose) + 0.1


func _back() -> float:
	return float(s.back) - 0.08


## The line along the top of the side panels.
func _shoulder(z: float) -> float:
	var n := _nose()
	var cowl: Array = s.cowl
	var deck: Array = s.deck
	if z < float(cowl[0]):
		var t := (z - n) / (float(cowl[0]) - n)
		var a := float(s.hood[0]) - 0.02
		var b := float(s.hood[1])
		var c := float(s.belt)
		return lerpf(lerpf(a, 2.0 * b - (a + c) * 0.5, t), lerpf(2.0 * b - (a + c) * 0.5, c, t), t)
	if z <= float(deck[0]):
		return s.belt
	if s.has("flat"):                  # straight down behind the cab
		return lerpf(s.belt, s.tail, clampf((z - float(deck[0])) / 0.05, 0.0, 1.0))
	return lerpf(s.belt, float(s.tail) - 0.02, smoothstep(0.0, 1.0, (z - float(deck[0])) / maxf(_back() - float(deck[0]), 0.01)))


## Half the width along the car: rounded off toward the ends.
func _wide(z: float) -> float:
	var f := clampf((z - _nose()) / 0.62, 0.0, 1.0)
	var b := clampf((_back() - z) / 0.5, 0.0, 1.0)
	return half * (1.0 - (0.07 if boxy else 0.15) * pow(1.0 - f, 2.2) - (0.05 if boxy or kind in ["van", "pickup"] else 0.10) * pow(1.0 - b, 2.2))


func _sill(z: float) -> float:
	var f := clampf(1.0 - (z - _nose()) / 0.5, 0.0, 1.0)
	var b := clampf(1.0 - (_back() - z) / 0.6, 0.0, 1.0)
	return clear + 0.05 * f * f + 0.09 * b * b


func _low(z: float) -> float:
	var y := _sill(z)
	for a: Array in arches:
		var d := absf(z - float(a[0]))
		if d < float(a[2]):
			y = maxf(y, float(a[1]) + sqrt(float(a[2]) * float(a[2]) - d * d))
	return y


func _side_at(side: float, z: float, y: float) -> Vector3:
	var h := (y - _sill(z)) / maxf(_shoulder(z) - _sill(z), 0.05)
	return Vector3(side * _wide(z) * _between(SIDE, h), y, z)


# ------------------------------------------------------------------------------------------------------------ helpers
func _put(v: Vector3) -> Vector3:
	return v - (_off if _off != Vector3.ZERO else Vector3(0, ride, 0))


func _soft() -> void:
	_group += 1


func _quad(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, color: Color, what: float, rough: float = 0.5, uv: Array = []) -> void:
	var v := [a, b, c, d]
	var u: Array = uv if not uv.is_empty() else [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var order := [0, 1, 2, 0, 2, 3]
	if (c - a).cross(b - a).dot(out) + (d - a).cross(c - a).dot(out) < 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		t.set_smooth_group(_group)
		t.set_color(color)
		t.set_uv(u[i])
		t.set_uv2(Vector2(what, rough))
		t.add_vertex(_put(v[i]))


## A box with its edges cut. at: center; turn: how it stands.
func _box(t: SurfaceTool, size: Vector3, at: Vector3, color: Color, what: float = PLAIN, rough: float = 0.7, turn: Basis = Basis(), cut: float = 0.18) -> void:
	var h := size * 0.5
	if low:
		if maxf(maxf(size.x, size.y), size.z) < 0.4 and what != HEAD:
			return
		for i in 3:
			for k: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[i] = k
				var u := Vector3.ZERO
				u[(i + 1) % 3] = h[(i + 1) % 3]
				var v := Vector3.ZERO
				v[(i + 2) % 3] = h[(i + 2) % 3]
				var o := n * h[i]
				_soft()
				_quad(t, at + turn * (o - u - v), at + turn * (o + u - v), at + turn * (o + u + v), at + turn * (o - u + v), turn * n, color, what, rough)
		return
	var c := minf(minf(size.x, size.y), size.z) * cut
	var ring := [Vector2(-h.x + c, -h.y), Vector2(h.x - c, -h.y), Vector2(h.x, -h.y + c), Vector2(h.x, h.y - c), Vector2(h.x - c, h.y), Vector2(-h.x + c, h.y), Vector2(-h.x, h.y - c), Vector2(-h.x, -h.y + c)]
	for i in 8:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % 8]
		_soft()
		var o := turn * Vector3(b.y - a.y, a.x - b.x, 0)
		_quad(t, at + turn * Vector3(a.x, a.y, -h.z), at + turn * Vector3(b.x, b.y, -h.z), at + turn * Vector3(b.x, b.y, h.z), at + turn * Vector3(a.x, a.y, h.z), o, color, what, rough)
	for k: float in [-1.0, 1.0]:
		_soft()
		for q: Array in [[0, 1, 2, 7], [7, 2, 3, 6], [6, 3, 4, 5]]:
			var p: Array = []
			var uv: Array = []
			for i: int in q:
				p.append(at + turn * Vector3(ring[i].x, ring[i].y, h.z * k))
				uv.append(Vector2(ring[i].x / size.x, ring[i].y / size.y) if what == MIRROR else Vector2.ZERO)
			_quad(t, p[0], p[1], p[2], p[3], turn * Vector3(0, 0, k), color, what, rough, uv)


# ------------------------------------------------------------------------------------------------------------- panels
## Both sides without the doors, or one door's piece of one side.
func _sides(t: SurfaceTool, only: Array, body: bool) -> void:
	var cuts: Array = []
	var z := _nose()
	while z < _back():
		cuts.append(z)
		z += 1.8 if tiny else 0.7 if low else 0.2
	cuts.append(_back())
	for a: Array in arches:
		var n := 3 if tiny else 6 if low else 14
		for i in n + 1:
			cuts.append(float(a[0]) - float(a[2]) * cos(PI * i / n) * 0.9995)
	var d: Array = s.doors
	for e: float in d:
		cuts.append(e)
	cuts.append(float(s.cowl[0]))
	cuts.append(float(s.deck[0]))
	cuts.sort()
	for side: float in ([-1.0, 1.0] if body else [float(only[2])]):
		_soft()
		var base := _group
		for i in cuts.size() - 1:
			var a := float(cuts[i])
			var b := float(cuts[i + 1])
			if b - a < 0.004:
				continue
			var mid := (a + b) * 0.5
			var in_door := mid > float(d[0]) and mid < float(d[-1])
			if body and in_door:
				continue
			if not body and (mid < float(only[0]) or mid > float(only[1])):
				continue
			if not body:                 # the shut lines
				a = maxf(a, float(only[0]) + 0.006)
				b = minf(b, float(only[1]) - 0.006)
			var la := _low(a)
			var lb := _low(b)
			for k in up_.size() - 1:
				_group = base + (1 if float(up_[k]) > 0.7 else 0)       # a crease under the windows
				_quad(t, _side_at(side, a, lerpf(la, _shoulder(a), up_[k])), _side_at(side, b, lerpf(lb, _shoulder(b), up_[k])), _side_at(side, b, lerpf(lb, _shoulder(b), up_[k + 1])), _side_at(side, a, lerpf(la, _shoulder(a), up_[k + 1])),
					Vector3(side, 0, 0), Color.WHITE, STRIPE if in_door and s.has("police") else PAINT)
			_group = base + 2
			# The sill underneath, dark.
			if la < clear + 0.1 and lb < clear + 0.1:
				_quad(t, _side_at(side, a, la) + Vector3(side * 0.004, -0.02, 0), _side_at(side, b, lb) + Vector3(side * 0.004, -0.02, 0), _side_at(side, b, lb + 0.05) + Vector3(side * 0.006, 0, 0), _side_at(side, a, la + 0.05) + Vector3(side * 0.006, 0, 0), Vector3(side, 0, 0), TRIM, PLAIN, 0.8)
		if boxy or kind in ["pickup", "van", "suv"]:
			# A rub strip along the side.
			var y := lerpf(clear, float(s.belt), 0.5)
			var from := float(arches[0][0]) + float(arches[0][2]) + 0.03
			var to := float(arches[1][0]) - float(arches[1][2]) - 0.03
			if not body:
				from = maxf(from, float(only[0]) + 0.006)
				to = minf(to, float(only[1]) - 0.006)
			for part: Array in ([[from, to]] if not body else [[from, float(d[0])], [float(d[-1]), to]]):
				if float(part[1]) - float(part[0]) > 0.02:
					var o := Vector3(side * 0.012, 0, 0)
					_soft()
					_quad(t, _side_at(side, part[0], y - 0.03) + o, _side_at(side, part[1], y - 0.03) + o, _side_at(side, part[1], y + 0.03) + o, _side_at(side, part[0], y + 0.03) + o, Vector3(side, 0, 0), TRIM, PLAIN, 0.7)


## Hood, trunk lid or bed, roof.
func _tops(t: SurfaceTool) -> void:
	_lid(t, _nose(), float(s.cowl[0]) + 0.02, _crown(-1.0), -1.0)
	if not low and float(s.cowl[0]) - _nose() > 0.7:
		_bay(t)
	if s.has("flat"):
		_flatbed(t)
	elif s.has("bed"):
		_bed(t)
	elif float(s.deck[0]) < _back() - 0.05:
		_lid(t, float(s.deck[0]) - 0.02, _back(), 0.02, 1.0 if bool(facts.trunk) else 0.0)
		if not low and bool(facts.trunk):
			_boot(t)
	var r0 := float(s.roof[0])
	var r1 := float(s.roof[1])
	_soft()
	var n := 1 if tiny else 2 if low else 6
	for i in n:
		var a := lerpf(r0, r1, float(i) / n)
		var b := lerpf(r0, r1, float(i + 1) / n)
		for k in across.size() - 1:
			_quad(t, _roof(across[k], a), _roof(across[k + 1], a), _roof(across[k + 1], b), _roof(across[k], b), Vector3.UP, Color.WHITE, STRIPE if s.has("police") or bool(s.get("stripes", false)) and absf(across[k] + across[k + 1]) < 0.6 else PAINT)


func _crown(dir: float) -> float:
	return (0.022 if boxy else 0.05) if dir < 0.0 else (0.0 if s.has("bed") else 0.02)


## The body around the lid at the front (dir -1) or the back (1), or all of it where nothing opens (0).
func _lid(t: SurfaceTool, from: float, to: float, crown: float, dir: float) -> void:
	if low or dir == 0.0:
		_sheet(t, from, to, crown, across)
		return
	_sheet(t, from, to, crown, [-1.0, -RIM - 0.004])
	_sheet(t, from, to, crown, [RIM + 0.004, 1.0])
	var inner := across.map(func(u: float) -> float: return u * (RIM + 0.004))
	if dir < 0.0:
		_sheet(t, from, from + LIP - 0.004, crown, inner)
	else:
		_sheet(t, to - LIP + 0.004, to, crown, inner)


func _sheet(t: SurfaceTool, from: float, to: float, crown: float, us: Array) -> void:
	_soft()
	var n := maxi(int((to - from) / (1.5 if tiny else 0.5 if low else 0.16)), 1 if to - from < 0.1 or tiny else 2)
	for i in n:
		var a := lerpf(from, to, float(i) / n)
		var b := lerpf(from, to, float(i + 1) / n)
		for k in us.size() - 1:
			var u0 := float(us[k])
			var u1 := float(us[k + 1])
			_quad(t, _top(u0, a, crown), _top(u1, a, crown), _top(u1, b, crown), _top(u0, b, crown), Vector3.UP, Color.WHITE, STRIPE if bool(s.get("stripes", false)) and absf(u0 + u1) < 0.6 else PAINT)


func _hood(t: SurfaceTool) -> void:
	_sheet(t, _nose() + LIP, float(s.cowl[0]) + 0.02, _crown(-1.0), across.map(func(u: float) -> float: return u * RIM))
	_scoop(t)


func _trunk(t: SurfaceTool) -> void:
	_sheet(t, float(s.deck[0]) - 0.02, _back() - LIP, 0.02, across.map(func(u: float) -> float: return u * RIM))
	_wing(t)


## A tub under a lid: walls from the lid's edge down to y.
func _tub(t: SurfaceTool, z0: float, z1: float, w: float, y: float, crown: float, color: Color) -> void:
	for k: float in [-1.0, 1.0]:
		_soft()
		_quad(t, Vector3(w * k, y, z0), Vector3(w * k, y, z1), _top(RIM * k, z1, crown), _top(RIM * k, z0, crown), Vector3(-k, 0, 0), color, PLAIN, 0.8)
	for e: Array in [[z0, 1.0], [z1, -1.0]]:
		_soft()
		_quad(t, Vector3(-w, y, e[0]), Vector3(w, y, e[0]), _top(RIM, e[0], crown), _top(-RIM, e[0], crown), Vector3(0, 0, e[1]), color, PLAIN, 0.8)
	_soft()
	_quad(t, Vector3(-w, y, z0), Vector3(w, y, z0), Vector3(w, y, z1), Vector3(-w, y, z1), Vector3.UP, color * 0.7, PLAIN, 0.9)


## What is under the hood: an engine, its radiator, battery and boxes.
func _bay(t: SurfaceTool) -> void:
	var z0 := _nose() + LIP + 0.03
	var z1 := float(s.cowl[0]) - 0.03
	var w := half * 0.60
	var top := float(s.hood[0])
	var y := top - 0.40
	_tub(t, z0, z1, w, y, _crown(-1.0), Color(0.03, 0.03, 0.032))
	var long := z1 - z0
	var mid := (z0 + z1) * 0.5 + 0.06
	var room := top - y - 0.05
	_box(t, Vector3(w * 1.7, room * 0.9, 0.05), Vector3(0, y + room * 0.47, z0 + 0.07), Color(0.05, 0.05, 0.05), METAL, 0.6)
	_box(t, Vector3(0.50, room * 0.62, long * 0.52), Vector3(0, y + room * 0.33, mid), Color(0.11, 0.105, 0.10), METAL, 0.6)
	var red := kind == "coupe"
	_box(t, Vector3(0.22, 0.07, long * 0.46), Vector3(0.02, y + room * 0.70, mid), Color(0.30, 0.02, 0.015) if red else Color(0.20, 0.20, 0.20), METAL if not red else PLAIN, 0.45)
	_box(t, Vector3(0.20, 0.09, 0.30), Vector3(-0.24, y + room * 0.62, mid - 0.02), Color(0.32, 0.32, 0.32), METAL, 0.5)
	_box(t, Vector3(0.24, 0.17, 0.18), Vector3(w * 0.72, y + room * 0.55, z1 - 0.20), Color(0.02, 0.02, 0.022), PLAIN, 0.5)
	_box(t, Vector3(0.20, 0.03, 0.05), Vector3(w * 0.72, y + room * 0.55 + 0.095, z1 - 0.20), Color(0.4, 0.02, 0.01), PLAIN, 0.5)
	_box(t, Vector3(0.26, 0.17, 0.24), Vector3(-w * 0.70, y + room * 0.55, z0 + 0.32), Color(0.02, 0.02, 0.022), PLAIN, 0.7)
	_box(t, Vector3(0.14, 0.16, 0.14), Vector3(w * 0.74, y + room * 0.5, z0 + 0.28), Color(0.45, 0.45, 0.42), PLAIN, 0.6)
	_box(t, Vector3(0.05, 0.05, long * 0.5), Vector3(0.20, y + room * 0.74, z0 + long * 0.30), Color(0.012, 0.012, 0.012), PLAIN, 0.8, Basis(Vector3.UP, 0.35))


func _boot(t: SurfaceTool) -> void:
	var z0 := float(s.deck[0]) + 0.02
	var z1 := _back() - LIP - 0.03
	var w := half * 0.62
	var y := float(s.tail) - 0.42
	_tub(t, z0, z1, w, y, 0.02, Color(0.035, 0.034, 0.033))
	_disc(t, Vector3(0, y + 0.05, (z0 + z1) * 0.5), minf((z1 - z0) * 0.42, 0.29), Vector3.UP, Color(0.02, 0.02, 0.02), PLAIN, 0.95)
	_disc(t, Vector3(0, y + 0.06, (z0 + z1) * 0.5), minf((z1 - z0) * 0.26, 0.17), Vector3.UP, CHROME * 0.4, METAL, 0.5)


func _top(u: float, z: float, crown: float) -> Vector3:
	return Vector3(u * _wide(z) * 0.935, _shoulder(z) + crown * (1.0 - u * u), z)


func _roof(u: float, z: float) -> Vector3:
	var r0 := float(s.roof[0])
	var r1 := float(s.roof[1])
	var k := (z - r0) / (r1 - r0) * 2.0 - 1.0
	return Vector3(u * _narrow(), _edge() + (0.03 if boxy else 0.05) * (1.0 - u * u) + 0.012 * (1.0 - k * k), z)


## Half the roof's width, and how high its edge is.
func _narrow() -> float:
	return half * (0.86 if kind == "van" else (0.82 if boxy or kind == "pickup" else 0.74))


func _edge() -> float:
	return float(s.height) - (0.045 if boxy else 0.06)


func _bed(t: SurfaceTool) -> void:
	var a := float(s.deck[0]) + 0.1
	var b := _back() - 0.05
	var w := half * 0.84
	var y := float(s.belt)
	var low := clear + 0.36
	_soft()
	_quad(t, Vector3(-w, low, a), Vector3(w, low, a), Vector3(w, low, b), Vector3(-w, low, b), Vector3.UP, TRIM, PLAIN, 0.8)
	for k: float in [-1.0, 1.0]:
		_soft()
		_quad(t, Vector3(w * k, low, a), Vector3(w * k, low, b), Vector3(w * k, y, b), Vector3(w * k, y, a), Vector3(-k, 0, 0), Color.WHITE, PAINT)
		_soft()
		_quad(t, Vector3(w * k, y, a), Vector3(w * k, y, b), _side_at(k, b, _shoulder(b)), _side_at(k, a, y), Vector3.UP, BLACK, PLAIN, 0.6)
		# Wheel wells in the bed.
		_box(t, Vector3(0.24, 0.2, 0.9), Vector3(k * (w - 0.12), low + 0.1, float(arches[1][0])), Color(0.05, 0.05, 0.05), PLAIN, 0.8)
	for e: Array in [[a, 1.0], [b, -1.0]]:
		_soft()
		_quad(t, Vector3(-w, low, e[0]), Vector3(w, low, e[0]), Vector3(w, y, e[0]), Vector3(-w, y, e[0]), Vector3(0, 0, e[1]), Color.WHITE, PAINT)
	_soft()
	_quad(t, Vector3(-w, y, b), Vector3(w, y, b), Vector3(w, _shoulder(_back()), _back()), Vector3(-w, _shoulder(_back()), _back()), Vector3.UP, BLACK, PLAIN, 0.6)
	_soft()
	_quad(t, Vector3(-half * 0.93, y, float(s.deck[0]) - 0.02), Vector3(half * 0.93, y, float(s.deck[0]) - 0.02), Vector3(half * 0.93, y, a), Vector3(-half * 0.93, y, a), Vector3.UP, Color.WHITE, PAINT)


## A deck to pull a car up on.
func _flatbed(t: SurfaceTool) -> void:
	var a := float(s.bed[0])
	var b := _back() + 0.02
	var y := float(s.flat)
	var mid := (a + b) * 0.5
	var long := b - a
	_box(t, Vector3(half * 1.96, 0.1, long), Vector3(0, y - 0.05, mid), Color(0.17, 0.175, 0.18), METAL, 0.55)
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.07, 0.09, long), Vector3(k * half * 0.95, y + 0.04, mid), Color.WHITE, PAINT)
	if low:
		return
	for i in 9:                        # ribs across it
		_box(t, Vector3(half * 1.7, 0.012, 0.05), Vector3(0, y + 0.004, a + long * (i + 0.5) / 9.0), Color(0.08, 0.08, 0.085), METAL, 0.7)
	# The guard behind the cab, a winch, a box of tools on either side.
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.08, 1.05, 0.08), Vector3(k * half * 0.8, y + 0.5, a + 0.06), BLACK, PLAIN, 0.5)
		_box(t, Vector3(0.10, 0.34, 0.9), Vector3(k * (half - 0.09), y - 0.34, a + 0.75), Color(0.3, 0.31, 0.32), METAL, 0.4)
	for k: float in [0.55, 1.0]:
		_box(t, Vector3(half * 1.66, 0.07, 0.07), Vector3(0, y + k, a + 0.06), BLACK, PLAIN, 0.5)
	_box(t, Vector3(0.62, 0.24, 0.28), Vector3(0, y + 0.13, a + 0.26), Color(0.04, 0.04, 0.042), PLAIN, 0.6)
	_box(t, Vector3(0.36, 0.17, 0.17), Vector3(0, y + 0.17, a + 0.28), CHROME * 0.6, METAL, 0.5)


# --------------------------------------------------------------------------------------------------------- front and back
## u -1 left .. 1 right, y above the road. dir: -1 the front, 1 the back.
func _face(dir: float, u: float, y: float, out: float = 0.0) -> Vector3:
	var z := _nose() if dir < 0.0 else _back()
	var p := _side_at(1.0, z, y)
	var h := (y - _sill(z)) / (_shoulder(z) - _sill(z))
	var bumper := smoothstep(0.02, 0.10, h) * (1.0 - smoothstep(0.44, 0.52, h))
	var bulge := (0.03 if boxy else 0.075) * (1.0 - u * u) + (0.045 * bumper + 0.02 * sin(clampf(h, 0.0, 1.0) * PI)) * (1.0 - pow(u, 6.0))
	return Vector3(p.x * u, y, z + dir * (bulge + out))


func _patch(t: SurfaceTool, dir: float, u0: float, u1: float, y0: float, y1: float, color: Color, what: float, rough: float = 0.3, out: float = 0.012) -> void:
	_soft()
	var N := 1 if low else 4
	for i in N:
		var a := lerpf(u0, u1, float(i) / N)
		var b := lerpf(u0, u1, float(i + 1) / N)
		var ym := (y0 + y1) * 0.5
		for r: Array in [[y0, ym], [ym, y1]]:
			_quad(t, _face(dir, a, r[0], out), _face(dir, b, r[0], out), _face(dir, b, r[1], out), _face(dir, a, r[1], out), Vector3(0, 0, dir), color, what, rough)
	if low:
		return
	# A rim around it, so it isn't a sticker.
	for e: Array in [[u0, y0, u1, y0], [u0, y1, u1, y1], [u0, y0, u0, y1], [u1, y0, u1, y1]]:
		_soft()
		_quad(t, _face(dir, e[0], e[1], out), _face(dir, e[2], e[3], out), _face(dir, e[2], e[3], -0.02), _face(dir, e[0], e[1], -0.02), Vector3(signf(float(e[0]) + float(e[2]) - u0 - u1), signf(float(e[1]) + float(e[3]) - y0 - y1), 0), TRIM, PLAIN, 0.6)


## Rows of the ends that belong to the bumper.
func _on_bumper(i: int) -> bool:
	return up_[i] > 0.05 and up_[i + 1] < 0.5


func _ends(t: SurfaceTool) -> void:
	for dir: float in [-1.0, 1.0]:
		var z := _nose() if dir < 0.0 else _back()
		var lo := _sill(z)
		var hi := _shoulder(z)
		_soft()
		for i in up_.size() - 1:
			var y0 := lerpf(lo, hi, up_[i])
			var y1 := lerpf(lo, hi, up_[i + 1])
			if _on_bumper(i) and not low:      # the beam behind it
				for k in across.size() - 1:
					_quad(t, _face(dir, across[k], y0, -0.07), _face(dir, across[k + 1], y0, -0.07), _face(dir, across[k + 1], y1, -0.07), _face(dir, across[k], y1, -0.07), Vector3(0, 0, dir), Color(0.07, 0.065, 0.06), METAL, 0.7)
				continue
			_row(t, dir, y0, y1, _on_bumper(i))
		# From the face up to the lid.
		_soft()
		for k in across.size() - 1:
			var crown := _crown(dir)
			_quad(t, _face(dir, across[k], hi), _face(dir, across[k + 1], hi), _top(across[k + 1], z, crown), _top(across[k], z, crown), Vector3(0, 1, dir * 0.4), Color.WHITE, PAINT)
	_front(t)
	_rear(t)
	if low:
		_front_low(t)
		_scoop(t)
		_wing(t)


func _row(t: SurfaceTool, dir: float, y0: float, y1: float, on_bumper: bool) -> void:
	var look := _coat(on_bumper)
	for k in across.size() - 1:
		_quad(t, _face(dir, across[k], y0), _face(dir, across[k + 1], y0), _face(dir, across[k + 1], y1), _face(dir, across[k], y1), Vector3(0, 0, dir), look[0], look[1], look[2])


## [color, what, roughness] of the ends: bumpers are painted, black plastic or chrome.
func _coat(on_bumper: bool) -> Array:
	if on_bumper and kind == "pickup":
		return [CHROME, METAL, 0.3]
	if on_bumper and (boxy or kind == "van"):
		return [TRIM, PLAIN, 0.7]
	return [Color.WHITE, PAINT, 0.7]


func _bumper(t: SurfaceTool, dir: float) -> void:
	var z := _nose() if dir < 0.0 else _back()
	var lo := _sill(z)
	var hi := _shoulder(z)
	var look := _coat(true)
	var y0 := INF
	var y1 := 0.0
	_soft()
	for i in up_.size() - 1:
		if _on_bumper(i):
			_row(t, dir, lerpf(lo, hi, up_[i]), lerpf(lo, hi, up_[i + 1]), true)
			y0 = minf(y0, lerpf(lo, hi, up_[i]))
			y1 = maxf(y1, lerpf(lo, hi, up_[i + 1]))
	# Its lips above and below, and a little way round the corners.
	for y: float in [y0, y1]:
		_soft()
		for k in across.size() - 1:
			_quad(t, _face(dir, across[k], y), _face(dir, across[k + 1], y), _face(dir, across[k + 1], y, -0.06), _face(dir, across[k], y, -0.06), Vector3(0, 1.0 if y == y1 else -1.0, 0), TRIM, PLAIN, 0.7)
	for side: float in [-1.0, 1.0]:
		_soft()
		var out := Vector3(side * 0.007, 0, 0)
		var b := z - dir * 0.2
		_quad(t, _side_at(side, z, y0) + out, _side_at(side, b, y0) + out, _side_at(side, b, y1) + out, _side_at(side, z, y1) + out, Vector3(side, 0, 0), look[0], look[1], look[2])
	if dir < 0.0:
		_front_low(t)


## What sits in the front bumper: the lower grille and the plate.
func _front_low(t: SurfaceTool) -> void:
	var lo := _sill(_nose())
	var tall := _shoulder(_nose()) - lo
	if not (boxy or kind in ["pickup", "van"]):
		_patch(t, -1.0, -0.55, 0.55, lo + tall * 0.14, lo + tall * 0.30, BLACK, PLAIN, 0.8, 0.004)
	if _has("fogs") and not low:
		for k: float in [-0.72, 0.72]:
			var at := _face(-1.0, k, lo + tall * 0.22, 0.004)
			_disc(t, at, 0.052, Vector3.FORWARD, LAMP, HEAD, 0.1)
			_hoop(t, at + Vector3(0, 0, -0.010), Vector3.FORWARD, 0.050, 0.062, 0.03, BLACK, PLAIN, 0.4)
	# The plate itself can come off: src/view/car_life_view.gd.


func _scoop(t: SurfaceTool) -> void:
	if bool(s.get("scoop", false)):
		var z := _nose()
		_box(t, Vector3(0.62, 0.075, 0.42), Vector3(0, _shoulder(z + 0.75) + 0.07, z + 0.78), Color.WHITE, PAINT, 0.3)
		_box(t, Vector3(0.54, 0.05, 0.03), Vector3(0, _shoulder(z + 0.75) + 0.072, z + 0.565), BLACK, PLAIN, 0.9)


func _wing(t: SurfaceTool) -> void:
	if bool(s.get("wing", false)):
		var z := _back()
		_box(t, Vector3(half * 1.62, 0.025, 0.24), Vector3(0, float(s.tail) + 0.20, z - 0.12), Color.WHITE, PAINT, 0.3)
		for k: float in [-0.55, 0.55]:
			_box(t, Vector3(0.03, 0.2, 0.14), Vector3(k * half, float(s.tail) + 0.1, z - 0.13), BLACK, PLAIN, 0.5)


func _front(t: SurfaceTool) -> void:
	var z := _nose()
	var lo := _sill(z)
	var tall := _shoulder(z) - lo
	var y0 := lo + tall * 0.60
	var y1 := lo + tall * 0.93
	var round_ := bool(s.get("lamps_round", false))
	var popup := bool(s.get("popups", false))
	if popup:
		_patch(t, -1.0, -0.86, -0.62, y0, lo + tall * 0.74, AMBER, LEFT)
		_patch(t, -1.0, 0.62, 0.86, y0, lo + tall * 0.74, AMBER, RIGHT)
		_patch(t, -1.0, -0.5, 0.5, y0, lo + tall * 0.72, BLACK, PLAIN, 0.7)
		for k: float in [-1.0, 1.0]:       # up, the way they get left
			_box(t, Vector3(0.3, 0.14, 0.2), Vector3(k * half * 0.62, float(s.hood[0]) + 0.10, z + 0.22), Color.WHITE, PAINT, 0.3)
			_box(t, Vector3(0.24, 0.10, 0.02), Vector3(k * half * 0.62, float(s.hood[0]) + 0.10, z + 0.115), LAMP, HEAD, 0.1)
	elif round_:
		_patch(t, -1.0, -0.92, 0.92, y0, y1, BLACK, PLAIN, 0.7)
		for k: float in [-0.78, -0.52, 0.52, 0.78]:
			var at := _face(-1.0, k, (y0 + y1) * 0.5, 0.03)
			_disc(t, at, 0.075, Vector3.FORWARD, LAMP, HEAD, 0.1)
			if not low:
				_hoop(t, at, Vector3.FORWARD, 0.072, 0.085, 0.022, CHROME, METAL, 0.2)
		if not low:
			for i in 5:
				var y := lerpf(y0, y1, (i + 1.0) / 6.0)
				_patch(t, -1.0, -0.4, 0.4, y - 0.004, y + 0.004, CHROME, METAL, 0.3, 0.018)
	else:
		for k: float in [-0.94, 0.56]:
			if low:
				_patch(t, -1.0, k, k + 0.38, y0, y1, LAMP, HEAD, 0.08, 0.014)
			else:
				_headlamp(t, k, k + 0.38, y0, y1)
		_patch(t, -1.0, -0.99, -0.945, y0, y1, AMBER, LEFT, 0.2, 0.012)
		_patch(t, -1.0, 0.945, 0.99, y0, y1, AMBER, RIGHT, 0.2, 0.012)
		if low:
			_patch(t, -1.0, -0.52, 0.52, y0 + 0.01, y1 - 0.01, BLACK, PLAIN, 0.6, 0.006)
		else:
			_grille(t, y0 + 0.01, y1 - 0.01)
	if not low:
		if _has("badge"):
			var up := _face(-1.0, 0.0, (y0 + y1) * 0.5, 0.036)
			if popup or _has("none"):
				up = _face(-1.0, 0.0, lo + tall * 0.88, 0.006)
			_hoop(t, up, Vector3.FORWARD, 0.030, 0.040, 0.012, CHROME, METAL, 0.2)
			_disc(t, up + Vector3(0, 0, -0.004), 0.031, Vector3.FORWARD, _enamel(), PLAIN, 0.2)
			_box(t, Vector3(0.036, 0.007, 0.004), up + Vector3(0, 0, -0.007), CHROME, METAL, 0.2, Basis(Vector3.FORWARD, 0.5))
			_box(t, Vector3(0.007, 0.036, 0.004), up + Vector3(0, 0, -0.007), CHROME, METAL, 0.2, Basis(Vector3.FORWARD, 0.5))
		_flanks(t)


func _rear(t: SurfaceTool) -> void:
	var z := _back()
	var lo := _sill(z)
	var tall := _shoulder(z) - lo
	var y0 := lo + tall * 0.58
	var y1 := lo + tall * 0.90
	var in_ := 0.52
	if kind in ["wagon", "suv", "van", "pickup", "hatch"]:
		in_ = 0.76
		y1 = lo + tall * 0.99
	for k: float in [-1.0, 1.0]:
		var a := k * in_
		var b := k * 0.97
		var third := (y1 - y0) / 3.0
		_patch(t, 1.0, minf(a, b), maxf(a, b), y0 + third, y1, RED, TAIL, 0.15)
		_patch(t, 1.0, minf(lerpf(a, b, 0.45), b), maxf(lerpf(a, b, 0.45), b), y0, y0 + third, AMBER, LEFT if k < 0.0 else RIGHT, 0.15)
		_patch(t, 1.0, minf(a, lerpf(a, b, 0.45)), maxf(a, lerpf(a, b, 0.45)), y0, y0 + third, LAMP, BACKUP, 0.15)
		if not low:                    # ribs across the glass, and a bright line round it
			for i in 3:
				var y := lerpf(y0 + third, y1, (i + 1.0) / 4.0)
				_patch(t, 1.0, minf(a, b), maxf(a, b), y - 0.003, y + 0.003, RED * 0.3, PLAIN, 0.3, 0.019)
			for y: float in [y0 - 0.004, y1 + 0.004]:
				_patch(t, 1.0, minf(a, b), maxf(a, b), y - 0.004, y + 0.004, CHROME if boxy or kind == "sedan" else TRIM, METAL, 0.3, 0.018)
	# Tailpipe.
	var pipe := Vector3(half * 0.55, lo + 0.03, z + 0.09)
	_disc(t, pipe, 0.032, Vector3.BACK, BLACK, PLAIN, 0.9)
	if low:
		return
	for k: float in ([-1.0, 1.0] if _has("fogs") and kind == "coupe" else [1.0]):
		var at := Vector3(pipe.x * k, pipe.y, pipe.z)
		_disc(t, at, 0.032, Vector3.BACK, BLACK, PLAIN, 0.9)
		_hoop(t, at + Vector3(0, 0, 0.012), Vector3.BACK, 0.031, 0.038, 0.16, CHROME, METAL, 0.3)
	if _has("badge"):
		var at := _face(1.0, 0.0, lo + tall * 0.95, 0.004)
		_hoop(t, at, Vector3.BACK, 0.022, 0.030, 0.010, CHROME, METAL, 0.2)
		_disc(t, at + Vector3(0, 0, 0.004), 0.023, Vector3.BACK, _enamel(), PLAIN, 0.2)
	_lock(t, _face(1.0, 0.16, lo + tall * 0.95, 0.004), Vector3.BACK)


## One of the words of `face` in data/cars.json.
func _has(word: String) -> bool:
	return word in String(s.get("face", "")).split(" ")


## What the middle of its maker's badge is colored.
func _enamel() -> Color:
	var maker := String(facts.row.name).get_slice(" ", 0)
	return [Color(0.24, 0.012, 0.014), Color(0.012, 0.03, 0.16), Color(0.02, 0.02, 0.022), Color(0.01, 0.09, 0.05)][absi(hash(maker)) % 4]


## A lamp behind glass: a dark bowl with a bright frame, two reflectors in it.
func _headlamp(t: SurfaceTool, u0: float, u1: float, y0: float, y1: float) -> void:
	var y := (y0 + y1) * 0.5
	if _has("twin"):
		_patch(t, -1.0, u0, u1, y0, y1, BLACK, PLAIN, 0.5, 0.006)
	else:
		_patch(t, -1.0, u0, u1, y0, y1, LAMP, HEAD, 0.08, 0.014)
	var r := minf((y1 - y0) * 0.42, (u1 - u0) * _wide(_nose()) * 0.23)
	for k: float in [0.26, 0.74]:
		var at := _face(-1.0, lerpf(u0, u1, k), y, 0.020)
		if _has("twin"):
			_disc(t, at, r, Vector3.FORWARD, LAMP, HEAD, 0.08)
			_hoop(t, at, Vector3.FORWARD, r * 0.96, r * 1.10, 0.016, CHROME, METAL, 0.2)
		else:
			_hoop(t, at, Vector3.FORWARD, r * 0.86, r * 0.96, 0.004, CHROME, METAL, 0.2)
			_disc(t, at + Vector3(0, 0, -0.003), r * 0.26, Vector3.FORWARD, LAMP * 1.3, HEAD, 0.05)
	for e: float in [y0 - 0.004, y1 + 0.004]:
		_patch(t, -1.0, u0, u1, e - 0.004, e + 0.004, CHROME if not boxy else BLACK, METAL, 0.25, 0.018)


func _grille(t: SurfaceTool, y0: float, y1: float) -> void:
	if _has("none"):                   # electric: nothing to cool there, one thin line
		_patch(t, -1.0, -0.52, 0.52, lerpf(y0, y1, 0.42), lerpf(y0, y1, 0.52), BLACK, PLAIN, 0.2, 0.006)
		return
	if _has("wide"):                   # a thin mouth
		var m := (y0 + y1) * 0.5
		y0 = lerpf(y0, m, 0.35)
		y1 = lerpf(y1, m, 0.35)
	_patch(t, -1.0, -0.52, 0.52, y0, y1, BLACK, PLAIN, 0.8, 0.004)
	var flat := 0
	var up := 0
	var c := CHROME
	if _has("bars"):
		flat = 5
	elif _has("slats"):
		flat = 1
		up = 25
	elif _has("grid"):
		flat = 4
		up = 15
	elif _has("mesh"):
		flat = 7
		up = 23
		c = Color(0.03, 0.03, 0.032)
	elif _has("wide"):
		flat = 2
		c = Color(0.05, 0.05, 0.053)
	elif _has("slots"):
		up = 8
		c = Color.WHITE
	elif _has("split"):
		flat = 3
	for i in flat:
		var y := lerpf(y0, y1, (i + 1.0) / (flat + 1.0))
		_patch(t, -1.0, -0.51, 0.51, y - 0.0045, y + 0.0045, c, METAL, 0.25, 0.016)
	var wide := 0.012 if _has("slots") else 0.0032
	for i in up:
		var u := lerpf(-0.51, 0.51, (i + 1.0) / (up + 1.0))
		_slat(t, u, wide * 1.6 if _has("slots") else wide, y0, y1, c, PAINT if _has("slots") else METAL, 0.014)
	if _has("split"):
		_slat(t, 0.0, 0.02, y0, y1, Color.WHITE, PAINT, 0.022)
	if not _has("slots") and not _has("mesh"):         # its frame
		for y: float in [y0, y1]:
			_patch(t, -1.0, -0.52, 0.52, y - 0.006, y + 0.006, CHROME, METAL, 0.22, 0.020)
		for u: float in [-0.52, 0.52]:
			_slat(t, u, 0.007, y0, y1, CHROME, METAL, 0.020)


## Something upright on the front. u, w: across, as a share of half the width.
func _slat(t: SurfaceTool, u: float, w: float, y0: float, y1: float, color: Color, what: float, out: float) -> void:
	_soft()
	_quad(t, _face(-1.0, u - w, y0, out), _face(-1.0, u + w, y0, out), _face(-1.0, u + w, y1, out), _face(-1.0, u - w, y1, out), Vector3.FORWARD, color, what, 0.3)
	for k: float in [-1.0, 1.0]:
		_soft()
		_quad(t, _face(-1.0, u + k * w, y0, out), _face(-1.0, u + k * w, y1, out), _face(-1.0, u + k * w, y1, 0.0), _face(-1.0, u + k * w, y0, 0.0), Vector3(k, 0, 0), color, what, 0.4)


## Down the sides: a lamp at each corner, the flap over the filler and the line round it.
func _flanks(t: SurfaceTool) -> void:
	var y := lerpf(clear, float(s.belt), 0.60)
	for k: float in [-1.0, 1.0]:
		for e: Array in [[_nose() + 0.26, AMBER, LEFT if k < 0.0 else RIGHT], [_back() - 0.24, RED, TAIL]]:
			var turn := Basis(Vector3.UP, -k * signf(float(e[0])) * 0.10)
			_box(t, Vector3(0.012, 0.036, 0.115), _side_at(k, e[0], y) + Vector3(k * 0.002, 0, 0), BLACK, PLAIN, 0.5, turn)
			_box(t, Vector3(0.012, 0.024, 0.100), _side_at(k, e[0], y) + Vector3(k * 0.006, 0, 0), e[1], e[2], 0.15, turn)
	if s.has("electric") or s.has("bed"):
		return
	var z := float(arches[1][0]) + 0.02
	var h := float(arches[1][1]) + float(arches[1][2]) + 0.09
	if h + 0.17 > _shoulder(z) - 0.02 or h < clear:
		h = _shoulder(z) - 0.2
	if h - 0.01 < float(arches[1][1]) + float(arches[1][2]):
		return
	for e: Array in [[z - 0.075, z + 0.075, h, h + 0.005], [z - 0.075, z + 0.075, h + 0.145, h + 0.15], [z - 0.075, z - 0.070, h, h + 0.15], [z + 0.070, z + 0.075, h, h + 0.15]]:
		_soft()
		var by := Vector3(0.0035, 0, 0)
		_quad(t, _side_at(1.0, e[0], e[2]) + by, _side_at(1.0, e[1], e[2]) + by, _side_at(1.0, e[1], e[3]) + by, _side_at(1.0, e[0], e[3]) + by, Vector3.RIGHT, BLACK, PLAIN, 0.8)


func _lock(t: SurfaceTool, at: Vector3, n: Vector3) -> void:
	_hoop(t, at, n, 0.008, 0.013, 0.006, CHROME, METAL, 0.3)
	_disc(t, at, 0.009, n, BLACK, METAL, 0.5)


## A ring that stands off a surface, or a pipe when it is long. at: the middle of its front edge; long: how far back it goes.
func _hoop(t: SurfaceTool, at: Vector3, n: Vector3, inner: float, outer: float, long: float, color: Color, what: float, rough: float) -> void:
	if low:
		return
	var x := n.cross(Vector3.UP).normalized() if absf(n.y) < 0.9 else Vector3.RIGHT
	var y := n.cross(x).normalized()
	var many := 16 if outer > 0.02 else 8
	_soft()
	var face := _group
	_soft()
	var side := _group
	_soft()
	var bore := _group
	for i in many:
		var a := x * cos(TAU * i / many) + y * sin(TAU * i / many)
		var b := x * cos(TAU * (i + 1) / many) + y * sin(TAU * (i + 1) / many)
		_group = face
		_quad(t, at + a * inner, at + b * inner, at + b * outer, at + a * outer, n, color, what, rough)
		_group = side
		_quad(t, at + a * outer, at + b * outer, at + b * outer - n * long, at + a * outer - n * long, a + b, color, what, rough)
		_group = bore
		_quad(t, at + a * inner, at + b * inner, at + b * inner - n * minf(long, 0.05), at + a * inner - n * minf(long, 0.05), -a - b, color * 0.5, what, rough)
	_group = bore


func _disc(t: SurfaceTool, at: Vector3, r: float, n: Vector3, color: Color, what: float, rough: float) -> void:
	_soft()
	var x := n.cross(Vector3.UP).normalized() if absf(n.y) < 0.9 else Vector3.RIGHT
	var y := n.cross(x).normalized()
	var N := 6 if low else 12
	for i in range(0, N, 2):
		var p: Array = [at]
		for k in 3:
			var a := TAU * (i + k) / N
			p.append(at + (x * cos(a) + y * sin(a)) * r)
		_quad(t, p[0], p[1], p[2], p[3], n, color, what, rough)


# ------------------------------------------------------------------------------------------------------- the glasshouse
## door -1: windshield, rear window and the pillars that aren't on a door; else that door's window and its frame.
func _house(t: SurfaceTool, g: SurfaceTool, door: int) -> void:
	var cowl: Array = s.cowl
	var deck: Array = s.deck
	var d: Array = s.doors
	var per := d.size() - 1
	var xb := half * 0.935
	var belt := float(s.belt)
	var top := _edge()
	var edge := func(side: float, z0: float, z1: float, v: float) -> Vector3:
		return Vector3(side * lerpf(xb, _narrow(), v + 0.12 * sin(v * PI)), lerpf(belt, top, v), lerpf(z0, z1, v))
	# Lines from the belt to the roof: [z at the belt, z at the roof].
	var lines: Array = [[float(cowl[0]), float(s.roof[0])]]
	for i in range(1, d.size()):
		lines.append([float(d[i]), float(d[i])])
	for z: float in s.get("windows", []):
		lines.append([z, z])
	lines.append([float(deck[0]), float(s.roof[1])])
	for l: Array in lines:
		l[1] = clampf(l[1], float(s.roof[0]), float(s.roof[1]))
		l[0] = minf(l[0], float(deck[0]))
	for side: float in [-1.0, 1.0]:
		for i in lines.size() - 1:
			var mine := i if side < 0.0 else i + per
			var on_door := i < per
			if (door < 0 and on_door) or (door >= 0 and (not on_door or mine != door)):
				continue
			var a: Array = lines[i]
			var b: Array = lines[i + 1]
			var wide := (float(b[0]) - float(a[0]) + float(b[1]) - float(a[1])) * 0.5
			var n := Vector3(side, 0.3, 0)
			var solid := wide < 0.26 or (bool(s.get("cargo", false)) and not on_door)
			var pil := 0.055 if i > 0 else 0.075
			var pil2 := 0.05 if on_door else 0.11
			var glass := [0.03, 0.90, pil, pil2]
			_soft()
			if solid:
				for k in 4:
					var v0 := k / 4.0
					var v1 := (k + 1) / 4.0
					_quad(t, edge.call(side, a[0], a[1], v0), edge.call(side, b[0], b[1], v0), edge.call(side, b[0], b[1], v1), edge.call(side, a[0], a[1], v1), n, Color.WHITE, PAINT)
				continue
			var inner := func(k: int, v: float) -> Vector3:
				# Along the line between a and b at this height, `pil` in from either end.
				var p: Vector3 = edge.call(side, a[0], a[1], v)
				var q: Vector3 = edge.call(side, b[0], b[1], v)
				var room := maxf(q.z - p.z, 0.001)
				return p.lerp(q, clampf(float(glass[2]) / room, 0.0, 0.48)) if k == 0 else q.lerp(p, clampf(float(glass[3]) / room, 0.0, 0.48))
			var VS := [0.03, 0.90] if low else [0.03, 0.33, 0.62, 0.90]
			for k in VS.size() - 1:
				_pane(g, inner.call(0, VS[k]), inner.call(1, VS[k]), inner.call(1, VS[k + 1]), inner.call(0, VS[k + 1]), n, 2 + (door if door >= 0 else per * 2 + (0 if side < 0.0 else 1)), Vector2(0, (VS[k] - 0.03) / 0.87), Vector2(1, (VS[k + 1] - 0.03) / 0.87))
				_quad(t, edge.call(side, a[0], a[1], VS[k]), inner.call(0, VS[k]), inner.call(0, VS[k + 1]), edge.call(side, a[0], a[1], VS[k + 1]), n, TRIM if i > 0 else Color.WHITE, PLAIN if i > 0 else PAINT, 0.4)
				_quad(t, inner.call(1, VS[k]), edge.call(side, b[0], b[1], VS[k]), edge.call(side, b[0], b[1], VS[k + 1]), inner.call(1, VS[k + 1]), n, TRIM if on_door else Color.WHITE, PLAIN if on_door else PAINT, 0.4)
			_quad(t, edge.call(side, a[0], a[1], 0.0), edge.call(side, b[0], b[1], 0.0), edge.call(side, b[0], b[1], 0.03), edge.call(side, a[0], a[1], 0.03), n, TRIM, PLAIN, 0.6)
			_quad(t, edge.call(side, a[0], a[1], 0.90), edge.call(side, b[0], b[1], 0.90), edge.call(side, b[0], b[1], 1.0), edge.call(side, a[0], a[1], 1.0), n, Color.WHITE, PAINT)
	if door >= 0:
		return
	for e: Array in [[cowl[0], s.roof[0], cowl[1], -1.0], [deck[0], s.roof[1], deck[1], 1.0]]:
		var dir := float(e[3])
		var steep := dir > 0.0 and bool(s.get("cargo", false))
		_soft()
		for k in across.size() - 1:
			var p: Array = []
			for c: Array in [[across[k], 0.0], [across[k + 1], 0.0], [across[k + 1], 1.0], [across[k], 1.0]]:
				var u := float(c[0])
				var v := float(c[1])
				var bow := (1.0 - u * u) * (0.03 if boxy else 0.07) * dir * (1.0 - 0.6 * v)
				var low := Vector3(u * xb, belt + (float(e[2]) - belt + 0.03) * (1.0 - u * u), float(e[0]) + bow)
				p.append(low.lerp(_roof(u, float(e[1])), v))
			if steep and absf(across[k] + across[k + 1]) < 0.1:
				_quad(t, p[0], p[1], p[2], p[3], Vector3(0, 0.4, dir), Color.WHITE, PAINT)
			else:
				_pane(g, p[0], p[1], p[2], p[3], Vector3(0, 0.4, dir), 0 if dir < 0.0 else 1, Vector2(across[k] * 0.5 + 0.5, 0), Vector2(across[k + 1] * 0.5 + 0.5, 1))
	# The lamp in the rear window. The wipers are in src/render/car_glass.gdshader.
	_box(t, Vector3(0.22, 0.03, 0.03), Vector3(0, _edge() - 0.03 if kind in ["wagon", "suv", "van", "hatch", "pickup"] else belt + 0.05, float(s.roof[1]) - 0.02 if kind in ["wagon", "suv", "van", "hatch", "pickup"] else float(deck[0]) - 0.14), RED, THIRD, 0.3)


## which: src/vehicles/dents.gd's number of the pane; from, to: which part of it this is, 0 .. 1 each way.
func _pane(g: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, which: int, from: Vector2, to: Vector2) -> void:
	_quad(g, a, b, c, d, n, Color(0.016, 0.02, 0.021), PLAIN if low else float(which), 0.08, [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])


func _door_bits(t: SurfaceTool, d: Dictionary) -> void:
	var side := float(d.side)
	if s.has("police") and is_equal_approx(float(d.z0), float(s.doors[0])):
		var mid := _side_at(side, (float(d.z0) + float(d.z1)) * 0.5, lerpf(clear, float(s.belt), 0.60)) + Vector3(side * 0.006, 0, 0)
		_disc(t, mid, 0.155, Vector3(side, 0, 0), Color(0.30, 0.20, 0.035), METAL, 0.35)
		_disc(t, mid + Vector3(side * 0.003, 0, 0), 0.115, Vector3(side, 0, 0), Color(0.012, 0.018, 0.05), PLAIN, 0.4)
	var z := float(d.z1) - 0.13
	var y := lerpf(clear, float(s.belt), 0.80)
	_box(t, Vector3(0.03, 0.026, 0.13), _side_at(side, z, y) + Vector3(side * 0.012, 0, 0), CHROME if boxy else BLACK, METAL if boxy else PLAIN, 0.35)
	_box(t, Vector3(0.012, 0.050, 0.165), _side_at(side, z, y) + Vector3(-side * 0.001, 0, 0), TRIM, PLAIN, 0.7)
	if is_equal_approx(float(d.z0), float(s.doors[0])):
		_lock(t, _side_at(side, z + 0.045, y - 0.055) + Vector3(side * 0.003, 0, 0), Vector3(side, 0, 0))
	# The card on the inside: an armrest and a pull.
	_box(t, Vector3(0.05, 0.045, minf(0.5, float(d.z1) - float(d.z0) - 0.2)), Vector3(side * (half * 0.90 - 0.045), lerpf(clear, float(s.belt), 0.66), (float(d.z0) + float(d.z1)) * 0.5 + 0.05), SEAT, PLAIN, 0.85)
	if is_equal_approx(float(d.z0), float(s.doors[0])):
		var at := Vector3(side * (half + 0.09), float(s.belt) + 0.085, float(s.cowl[0]) + 0.34)
		_box(t, Vector3(0.2, 0.125, 0.085) if kind != "pickup" else Vector3(0.2, 0.24, 0.09), at, Color.WHITE if not boxy else BLACK, PAINT if not boxy else PLAIN, 0.4, Basis(Vector3.UP, side * 0.16), 0.3)
		_box(t, Vector3(0.165, 0.095, 0.01), at + Vector3(0, 0, 0.044), Color(0.3, 0.33, 0.35), MIRROR, 0.04, Basis(Vector3.UP, side * 0.16), 0.1)
		_box(t, Vector3(0.1, 0.035, 0.05), at + Vector3(-side * 0.1, -0.05, 0.0), BLACK, PLAIN, 0.6)


# ------------------------------------------------------------------------------------------------------ inside and under
func _inside(t: SurfaceTool) -> void:
	var y: float = facts.floor
	var w := half * 0.88
	var from := float(s.cowl[0]) - 0.1
	var to := minf(float(s.deck[0]) + (0.0 if s.has("bed") else 0.05), _back() - 0.1)
	_soft()
	_quad(t, Vector3(-w, y, from), Vector3(w, y, from), Vector3(w, y, to), Vector3(-w, y, to), Vector3.UP, Color(0.02, 0.019, 0.018), PLAIN, 0.95)
	for e: Array in [[from, 1.0], [to, -1.0]]:
		_soft()
		_quad(t, Vector3(-w, y, e[0]), Vector3(w, y, e[0]), Vector3(w, float(s.belt), e[0]), Vector3(-w, float(s.belt), e[0]), Vector3(0, 0, e[1]), TRIM, PLAIN, 0.9)
	var cowl := float(s.cowl[0])
	var belt := float(s.belt)
	var seats: Array = facts.seats
	var me: Vector3 = seats[0].at
	# The dash: a shelf out to behind the steering wheel, the panel under it, a hood over the dials.
	var rim: Array = facts.rim
	var hub: Vector3 = (rim[0] as Vector3) + Vector3(0, ride, 0)
	var modeled := not low and int(facts.cabins) > 0       # then the dash, the seats and the rest hang in src/view/car_view.gd
	var edge := hub.z - 0.15 if modeled else maxf(hub.z - 0.15, cowl + 0.2)
	var top := minf(belt, hub.y + 0.17)
	var deep := edge - cowl + 0.08
	if not modeled:
		_box(t, Vector3(w * 1.98, 0.06, deep), Vector3(0, top - 0.03, edge - deep * 0.5 - 0.03), TRIM, PLAIN, 0.85)
		_box(t, Vector3(w * 1.96, 0.26, 0.2), Vector3(0, top - 0.17, edge - 0.14), SEAT * 0.7, PLAIN, 0.85)
	var face := Vector3(me.x, top - 0.03, edge + 0.03)
	if not modeled:
		_box(t, Vector3(0.40, 0.022, 0.15), face + Vector3(0, 0.075, -0.06), TRIM, PLAIN, 0.85)
		for k: float in [-1.0, 1.0]:
			_box(t, Vector3(0.025, 0.14, 0.12), face + Vector3(k * 0.19, 0.0, -0.06), TRIM, PLAIN, 0.85)
	_soft()
	var lean := Vector3(0, 0, -0.045)
	_quad(t, face + Vector3(-0.178, -0.075, -0.015), face + Vector3(0.178, -0.075, -0.015), face + Vector3(0.178, 0.065, -0.015) + lean, face + Vector3(-0.178, 0.065, -0.015) + lean, Vector3.BACK, Color.WHITE, DIALS, 0.5, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	if modeled:
		return
	# Radio, vents, a tunnel with the lever on it.
	_box(t, Vector3(0.2, 0.06, 0.02), Vector3(0.02, top - 0.11, edge - 0.03), BLACK, PLAIN, 0.35)
	_box(t, Vector3(0.2, 0.05, 0.02), Vector3(0.02, top - 0.19, edge - 0.03), Color(0.03, 0.03, 0.032), PLAIN, 0.6)
	if int(facts.row.seats) != 3:
		_box(t, Vector3(0.22, 0.2, 1.1), Vector3(0, y + 0.1, cowl + 0.95), TRIM, PLAIN, 0.9)
		_box(t, Vector3(0.03, 0.2, 0.03), Vector3(0.0, y + 0.28, me.z - 0.36), CHROME, METAL, 0.3, Basis(Vector3.RIGHT, 0.15))
		_box(t, Vector3(0.05, 0.05, 0.05), Vector3(0.0, y + 0.39, me.z - 0.375), BLACK, PLAIN, 0.4, Basis(), 0.35)
	for i in seats.size():
		var at: Vector3 = seats[i].at
		if i >= 2 or int(facts.row.seats) == 3:
			if i == 2 or (i == 0 and int(facts.row.seats) == 3):
				# No headrests where the back window comes down too low for them.
				var z := at.z + 0.42
				var over := lerpf(float(s.height), float(s.deck[1]), clampf((z - float(s.roof[1])) / maxf(float(s.deck[0]) - float(s.roof[1]), 0.01), 0.0, 1.0))
				_seat(t, Vector3(0, y, at.z), w * 1.75, over > y + 1.0)
			continue
		_seat(t, Vector3(at.x, y, at.z), 0.5)


func _seat(t: SurfaceTool, at: Vector3, wide: float, rests: bool = true) -> void:
	var back := Basis(Vector3.RIGHT, 0.27)
	_box(t, Vector3(wide, 0.15, 0.5), at + Vector3(0, 0.12, -0.1), SEAT, PLAIN, 0.92, Basis(Vector3.RIGHT, 0.12), 0.3)
	_box(t, Vector3(wide, 0.6, 0.12), at + Vector3(0, 0.45, 0.245), SEAT, PLAIN, 0.92, back, 0.35)
	if not rests:
		return
	for x: float in ([0.0] if wide < 0.6 else [-wide * 0.3, wide * 0.3]):
		_box(t, Vector3(0.26, 0.16, 0.09), at + Vector3(x, 0.84, 0.345), SEAT, PLAIN, 0.92, back, 0.35)


func _under(t: SurfaceTool) -> void:
	_soft()
	var y := clear + 0.03
	_quad(t, Vector3(-half * 0.9, y, _nose() + 0.1), Vector3(half * 0.9, y, _nose() + 0.1), Vector3(half * 0.9, y, _back() - 0.1), Vector3(-half * 0.9, y, _back() - 0.1), Vector3.DOWN, BLACK, PLAIN, 0.95)
	# Wells the wheels stand in.
	for a: Array in arches:
		var z := float(a[0])
		var r := float(a[2]) + 0.005
		for side: float in [-1.0, 1.0]:
			var x0 := side * _wide(z) * 0.97
			var x1 := side * (half - 0.36)
			_soft()
			for i in 10:
				var p0 := PI * i / 10.0
				var p1 := PI * (i + 1) / 10.0
				var v0 := Vector3(0, float(a[1]) + sin(p0) * r, z - cos(p0) * r)
				var v1 := Vector3(0, float(a[1]) + sin(p1) * r, z - cos(p1) * r)
				var mid := Vector3(0, float(a[1]), z)
				_quad(t, v0 + Vector3(x0, 0, 0), v1 + Vector3(x0, 0, 0), v1 + Vector3(x1, 0, 0), v0 + Vector3(x1, 0, 0), mid - (v0 + v1) * 0.5, BLACK, PLAIN, 0.95)
				_quad(t, v0 + Vector3(x1, 0, 0), v1 + Vector3(x1, 0, 0), Vector3(x1, clear, v1.z), Vector3(x1, clear, v0.z), Vector3(side, 0, 0), BLACK, PLAIN, 0.95)


func _extras(t: SurfaceTool) -> void:
	if s.has("slick"):
		# Nothing on the roof: two lamps behind the windshield and two in the grille.
		for k: float in [-1.0, 1.0]:
			var tone := Color(0.30, 0.008, 0.006) if k < 0.0 else Color(0.008, 0.02, 0.34)
			_box(t, Vector3(0.26, 0.05, 0.06), Vector3(k * 0.24, _edge() - 0.035, float(s.roof[0]) - 0.04), tone, PLAIN, 0.12)
			_box(t, Vector3(0.13, 0.05, 0.03), Vector3(k * 0.30, clear + 0.40, _nose() - 0.015), tone, PLAIN, 0.12)
		_box(t, Vector3(0.10, 0.12, 0.14), Vector3(-half * 0.93, float(s.belt) + 0.10, float(s.cowl[0]) + 0.16), CHROME, METAL, 0.3)
	elif s.has("police"):
		# The bar on the roof: red left, blue right. What shines is src/view/beacons.gd's.
		var z := (float(s.roof[0]) + float(s.roof[1])) * 0.5 - 0.1
		var y := float(s.height) + 0.075
		_box(t, Vector3(1.16, 0.035, 0.22), Vector3(0, y - 0.055, z), BLACK, PLAIN, 0.5)
		for k: float in [-1.0, 1.0]:
			_box(t, Vector3(0.44, 0.095, 0.26), Vector3(k * 0.36, y, z), Color(0.30, 0.008, 0.006) if k < 0.0 else Color(0.008, 0.02, 0.34), PLAIN, 0.12)
		_box(t, Vector3(0.24, 0.085, 0.24), Vector3(0, y, z), Color(0.35, 0.36, 0.38), METAL, 0.3)
		# A bar in front of the grille and a lamp by the mirror.
		var n := _nose() - 0.13
		for k: float in [-1.0, 1.0]:
			_box(t, Vector3(0.055, 0.44, 0.06), Vector3(k * 0.36, clear + 0.34, n), BLACK, PLAIN, 0.6)
		for k: float in [0.0, 1.0]:
			_box(t, Vector3(0.80, 0.05, 0.05), Vector3(0, clear + 0.22 + k * 0.27, n), BLACK, PLAIN, 0.6)
		_box(t, Vector3(0.10, 0.12, 0.14), Vector3(-half * 0.93, float(s.belt) + 0.10, float(s.cowl[0]) + 0.16), CHROME, METAL, 0.3)
	if bool(s.get("amber", false)):        # what shines is src/view/beacons.gd's
		var z := (float(s.roof[0]) + float(s.roof[1])) * 0.5 - 0.1
		_box(t, Vector3(0.96, 0.03, 0.2), Vector3(0, float(s.height) + 0.02, z), BLACK, PLAIN, 0.5)
		for k: float in [-1.0, 1.0]:
			_box(t, Vector3(0.3, 0.1, 0.22), Vector3(k * 0.32, float(s.height) + 0.08, z), AMBER, PLAIN, 0.12)
	if s.has("checks"):
		_cab(t)
	if bool(s.get("medic", false)):
		_ambulance(t)
	if s.has("band"):
		_livery(t)
	if s.has("armor"):
		_plates(t)
	if bool(s.get("engine", false)):
		_pumper(t)
	if bool(s.get("rack", false)):
		for k: float in [-1.0, 1.0]:
			_box(t, Vector3(0.03, 0.03, float(s.roof[1]) - float(s.roof[0]) - 0.3), Vector3(k * _narrow() * 0.86, _edge() + 0.075, (float(s.roof[0]) + float(s.roof[1])) * 0.5), BLACK, PLAIN, 0.5)
			for i in 4:                    # its feet
				var z := lerpf(float(s.roof[0]) + 0.2, float(s.roof[1]) - 0.2, i / 3.0)
				_box(t, Vector3(0.032, 0.09, 0.07), Vector3(k * _narrow() * 0.86, _edge() + 0.035, z), BLACK, PLAIN, 0.5)
		for i in 2:
			var z := lerpf(float(s.roof[0]), float(s.roof[1]), 0.25 + 0.5 * i)
			_box(t, Vector3(_narrow() * 1.72, 0.022, 0.05), Vector3(0, _edge() + 0.09, z), BLACK, PLAIN, 0.5)
	# Mirror inside, antenna.
	_box(t, Vector3(0.2, 0.05, 0.02), Vector3(0, _edge() - 0.06, float(s.roof[0]) + 0.02), BLACK, PLAIN, 0.4)
	_box(t, Vector3(0.18, 0.04, 0.004), Vector3(0, _edge() - 0.06, float(s.roof[0]) + 0.033), Color(0.3, 0.33, 0.35), MIRROR, 0.05)
	_box(t, Vector3(0.004, 0.55, 0.004), Vector3(half * 0.8, _shoulder(float(s.cowl[0]) - 0.15) + 0.28, float(s.cowl[0]) - 0.12), BLACK, PLAIN, 0.4)


## An armored truck: ribs and a stripe down the box, a port to look and shoot through, a vent on the roof and steel in front.
func _plates(t: SurfaceTool) -> void:
	var c := Color(String(s.armor)).srgb_to_linear()
	var steel := Color(0.12, 0.13, 0.125)
	var from := float((s.doors as Array)[-1]) + 0.1
	var to := _back() - 0.12
	var top := float(s.height) - 0.2
	var y := float(s.belt)
	for k: float in [-1.0, 1.0]:
		_soft()
		var by := Vector3(k * 0.035, 0, 0)
		_quad(t, _side_at(k, from, y - 0.42) + by, _side_at(k, to, y - 0.42) + by, _side_at(k, to, y - 0.18) + by, _side_at(k, from, y - 0.18) + by, Vector3(k, 0, 0), c, PLAIN, 0.4)
		var z := from + 0.1
		while z < to:                  # upright ribs, a bolt at either end of each
			var foot := _side_at(k, z, y)
			_box(t, Vector3(0.03, top - y, 0.05), Vector3(foot.x * 0.965, (top + y) * 0.5, z), Color.WHITE, PAINT, 0.4)
			for h: float in [y + 0.06, top - 0.06]:
				_box(t, Vector3(0.05, 0.03, 0.03), Vector3(foot.x * 0.97, h, z), steel, METAL, 0.4)
			z += 0.62
		var port := _side_at(k, (from + to) * 0.5 - 0.05, y)
		_box(t, Vector3(0.05, 0.16, 0.3), Vector3(port.x * 0.965, y + 0.42, port.z), steel, METAL, 0.45)
		_box(t, Vector3(0.06, 0.05, 0.05), Vector3(port.x * 0.97, y + 0.24, port.z), BLACK, METAL, 0.4)
		_box(t, Vector3(0.09, 0.14, 0.05), Vector3(k * half * 0.93, y + 0.12, float(s.cowl[0]) + 0.16), BLACK, PLAIN, 0.4)
	for k: float in [-1.0, 1.0]:       # two doors at the back, no window: a rim, hinges, and the wheel that turns the bolts
		var end := float(s.back) - 0.045
		_box(t, Vector3(half * 0.8, top - y + 0.06, 0.09), Vector3(k * half * 0.41, (top + y) * 0.5, end), Color.WHITE, PAINT, 0.4)
		for h: float in [y + 0.2, top - 0.2]:
			_box(t, Vector3(0.16, 0.07, 0.05), Vector3(k * half * 0.74, h, end + 0.055), steel, METAL, 0.4)
	_box(t, Vector3(0.26, 0.26, 0.05), Vector3(half * 0.2, y + 0.3, float(s.back) + 0.015), steel, METAL, 0.35)
	_box(t, Vector3(0.34, 0.05, 0.05), Vector3(half * 0.2, y + 0.3, float(s.back) + 0.05), Color(0.45, 0.46, 0.44), METAL, 0.3)
	_box(t, Vector3(0.05, 0.34, 0.05), Vector3(half * 0.2, y + 0.3, float(s.back) + 0.05), Color(0.45, 0.46, 0.44), METAL, 0.3)
	_box(t, Vector3(0.5, 0.12, 0.5), Vector3(0, float(s.height) + 0.05, (from + to) * 0.5), steel, METAL, 0.5)
	_box(t, Vector3(half * 1.9, 0.3, 0.12), Vector3(0, _sill(_nose()) + 0.18, _nose() - 0.05), steel, METAL, 0.45)
	for k: float in [-0.5, 0.5]:
		_box(t, Vector3(0.07, 0.5, 0.07), Vector3(k * half, _sill(_nose()) + 0.42, _nose() - 0.07), steel, METAL, 0.45)
	_box(t, Vector3(half * 1.8, 0.08, 0.32), Vector3(0, _sill(_back()) - 0.02, _back() + 0.16), steel, METAL, 0.6)       # the step at the back


## A fire engine: shutters down the sides with what is behind them, a white band, a ladder and the cannon on the roof.
func _pumper(t: SurfaceTool) -> void:
	var white := Color(0.72, 0.72, 0.68)
	var steel := Color(0.42, 0.44, 0.45)
	var red := Color(0.30, 0.008, 0.006)
	var from := float((s.doors as Array)[-1]) + 0.2
	var to := _back() - 0.15
	var top := float(s.height) - 0.32
	var y := float(s.belt)
	for k: float in [-1.0, 1.0]:
		var by := Vector3(k * 0.02, 0, 0)
		_soft()
		for i in 14:                   # the body rounds off toward its ends: in pieces it keeps to it
			var a := lerpf(_nose() + 0.35, to, i / 14.0)
			var b := lerpf(_nose() + 0.35, to, (i + 1) / 14.0)
			_quad(t, _side_at(k, a, y - 0.34) + by, _side_at(k, b, y - 0.34) + by, _side_at(k, b, y - 0.14) + by, _side_at(k, a, y - 0.14) + by, Vector3(k, 0, 0), white, PLAIN, 0.35)
		var n := 4
		var long := (to - from) / n
		for i in n:
			var z := from + (i + 0.5) * long
			var foot := _side_at(k, z, y)
			if i == 1:                 # the pump: dials, and mouths for the hoses
				_box(t, Vector3(0.05, top - y + 0.1, long - 0.1), Vector3(foot.x * 0.985, (top + y) * 0.5, z), Color(0.16, 0.165, 0.17), METAL, 0.45)
				for m in 6:
					_box(t, Vector3(0.05, 0.13, 0.13), Vector3(foot.x * 0.99, y + 0.3 + 0.3 * (m / 3), z - 0.32 + 0.32 * (m % 3)), white if m < 3 else steel, METAL, 0.3)
				for m: float in [-0.3, 0.3]:
					_box(t, Vector3(0.16, 0.15, 0.15), Vector3(foot.x * 0.99, y + 0.08, z + m), CHROME, METAL, 0.25)
				continue
			for m in 9:                # slats
				var h := y + 0.04 + (top - y) * (m + 0.5) / 9.0
				_box(t, Vector3(0.04, (top - y) / 9.0 - 0.015, long - 0.14), Vector3(foot.x * 0.985, h, z), steel, METAL, 0.4)
			_box(t, Vector3(0.07, 0.04, long * 0.6), Vector3(foot.x * 0.99, y + 0.09, z), CHROME, METAL, 0.25)
	for side: float in [-1.0, 1.0]:    # the ladder, on its right half
		_box(t, Vector3(0.05, 0.09, to - from - 0.2), Vector3(half * 0.52 + side * 0.22, float(s.height) + 0.17, (from + to) * 0.5 + 0.2), steel, METAL, 0.35)
	var r := from + 0.4
	while r < to:
		_box(t, Vector3(0.44, 0.04, 0.04), Vector3(half * 0.52, float(s.height) + 0.17, r), steel, METAL, 0.35)
		r += 0.36
	_box(t, Vector3(0.34, 0.24, 1.7), Vector3(-half * 0.55, float(s.height) + 0.13, to - 1.4), Color(0.50, 0.42, 0.12), PLAIN, 0.9)       # hose, folded
	# The cannon: src/world/hoses.gd muzzle().
	var at := Vector3(0, float(s.height), float(s.roof[0]) + 1.75)
	_box(t, Vector3(0.36, 0.1, 0.36), at + Vector3(0, 0.04, 0), BLACK, PLAIN, 0.6)
	_box(t, Vector3(0.13, 0.4, 0.13), at + Vector3(0, 0.25, 0), red, METAL, 0.35)
	_box(t, Vector3(0.12, 0.12, 0.62), at + Vector3(0, 0.5, -0.2), red, METAL, 0.35)
	_box(t, Vector3(0.17, 0.17, 0.12), at + Vector3(0, 0.5, -0.52), BLACK, METAL, 0.4)
	# Lamps on the roof, at the back and in the grille, and a bumper to stand on.
	var z := (float(s.roof[0]) + float(s.roof[1])) * 0.5 - 0.1
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.5, 0.14, 0.26), Vector3(k * 0.62, float(s.height) + 0.08, float(s.roof[0]) + 0.35), red, PLAIN, 0.12)
		_box(t, Vector3(0.26, 0.12, 0.05), Vector3(k * half * 0.7, float(s.height) - 0.2, _back() - 0.02), red, PLAIN, 0.12)
		_box(t, Vector3(0.16, 0.08, 0.05), Vector3(k * half * 0.5, y - 0.3, _nose() - 0.02), red, PLAIN, 0.12)
		_box(t, Vector3(0.2, 0.07, 0.2), Vector3(k * 0.42, float(s.height) + 0.05, z), red, PLAIN, 0.12)
	_box(t, Vector3(half * 2.0, 0.26, 0.3), Vector3(0, _sill(_nose()) + 0.16, _nose() - 0.14), CHROME, METAL, 0.25)
	_box(t, Vector3(half * 1.9, 0.08, 0.4), Vector3(0, _sill(_back()) + 0.02, _back() + 0.18), steel, METAL, 0.5)


## An ambulance: a red band down the sides, a cross on each and lamps on the roof and at the back.
func _ambulance(t: SurfaceTool) -> void:
	var red := Color(0.42, 0.012, 0.01)
	var y := float(s.belt) - 0.12
	var from := float((s.doors as Array)[-1]) + 0.05
	for k: float in [-1.0, 1.0]:
		var by := Vector3(k * 0.012, 0, 0)
		_soft()
		_quad(t, _side_at(k, from, y - 0.2) + by, _side_at(k, _back() - 0.3, y - 0.2) + by, _side_at(k, _back() - 0.3, y) + by, _side_at(k, from, y) + by, Vector3(k, 0, 0), red, PLAIN, 0.35)
		var mid := _side_at(k, (from + _back()) * 0.5, float(s.belt) + 0.27)
		_box(t, Vector3(0.02, 0.36, 0.12), mid, red, PLAIN, 0.4)
		_box(t, Vector3(0.02, 0.12, 0.36), mid, red, PLAIN, 0.4)
		_box(t, Vector3(0.24, 0.09, 0.05), Vector3(k * half * 0.6, float(s.height) - 0.16, _back() - 0.02), Color(0.30, 0.008, 0.006), PLAIN, 0.12)
	var z := (float(s.roof[0]) + float(s.roof[1])) * 0.5 - 0.1
	_box(t, Vector3(1.3, 0.03, 0.26), Vector3(0, float(s.height) + 0.02, z), BLACK, PLAIN, 0.5)
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.46, 0.11, 0.26), Vector3(k * 0.42, float(s.height) + 0.085, z), Color(0.30, 0.008, 0.006), PLAIN, 0.12)


## A cab: a lamp on the roof, a row of checks under the windows, a meter on the dash.
func _cab(t: SurfaceTool) -> void:
	var z := (float(s.roof[0]) + float(s.roof[1])) * 0.5 - 0.15
	var y := float(s.height)
	_box(t, Vector3(0.62, 0.03, 0.2), Vector3(0, y + 0.012, z), BLACK, PLAIN, 0.5)
	_box(t, Vector3(0.54, 0.15, 0.15), Vector3(0, y + 0.1, z), Color(0.95, 0.80, 0.42), PLAIN, 0.3)
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.34, 0.05, 0.006), Vector3(0, y + 0.1, z + k * 0.078), BLACK, PLAIN, 0.6)
		_box(t, Vector3(0.05, 0.11, 0.155), Vector3(k * 0.296, y + 0.095, z), BLACK, PLAIN, 0.5)
	var ink := Color(String(s.checks)).srgb_to_linear()
	var from := float((s.doors as Array)[0]) + 0.04
	var to := float((s.doors as Array)[-1]) - 0.04
	var n := 9 if low else 22
	var high := 0.055
	for k: float in [-1.0, 1.0]:
		for i in n:
			var a := lerpf(from, to, float(i) / n)
			var b := lerpf(from, to, float(i + 1) / n)
			for j in 2:
				if (i + j) % 2 == 0:
					var low_ := float(s.belt) - 0.17 + j * high
					var off := Vector3(k * 0.007, 0, 0)
					_soft()
					_quad(t, _side_at(k, a, low_) + off, _side_at(k, b, low_) + off, _side_at(k, b, low_ + high) + off, _side_at(k, a, low_ + high) + off, Vector3(k, 0, 0), ink, PLAIN, 0.4)
	if not low and int(facts.cabins) == 0:
		_box(t, Vector3(0.15, 0.06, 0.08), Vector3(0.1, float(s.cowl[1]) + 0.03, float(s.cowl[0]) + 0.42), BLACK, PLAIN, 0.4)
		_box(t, Vector3(0.10, 0.028, 0.004), Vector3(0.1, float(s.cowl[1]) + 0.032, float(s.cowl[0]) + 0.462), Color(0.9, 0.12, 0.03), PLAIN, 0.4)


const LINE := "12 CITY LOOP"
const DOTS := {" ": [0, 0, 0, 0, 0, 0, 0], "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 6, 8, 16, 31], "C": [14, 17, 16, 16, 16, 17, 14], "I": [14, 4, 4, 4, 4, 4, 14],
	"L": [16, 16, 16, 16, 16, 16, 31], "O": [14, 17, 17, 17, 17, 17, 14], "P": [30, 17, 17, 30, 16, 16, 16], "T": [31, 4, 4, 4, 4, 4, 4], "Y": [17, 17, 10, 4, 4, 4, 4]}      # rows from the top, 5 bits each


## Lamps in rows, as on the front of a bus: `mid` is the middle of the text, which looks forward. Lamps side by side are one piece.
func _dots(t: SurfaceTool, text: String, mid: Vector3, wide: float) -> void:
	var step := wide / (text.length() * 6 - 1)
	_soft()
	for i in text.length():
		var rows: Array = DOTS[text[i]]
		for y in 7:
			var x := 0
			while x < 5:
				var n := 0
				while x + n < 5 and int(rows[y]) >> (4 - x - n) & 1 == 1:
					n += 1
				if n > 0:
					var left := mid + Vector3(wide * 0.5 - (i * 6 + x) * step, (3.0 - y) * step * 1.15, 0)
					var over := Vector3.UP * step * 0.46
					var by := Vector3.LEFT * step * (n - 0.12)
					_quad(t, left - over, left + by - over, left + by + over, left + over, Vector3.FORWARD, Color(1.0, 0.42, 0.02), PLAIN, 0.4)
				x += maxi(n, 1)


## A city bus: a band along the sides, the box over the windshield with its line, seats and poles.
func _livery(t: SurfaceTool) -> void:
	var c := Color(String(s.band)).srgb_to_linear()
	var y := float(s.belt)
	var from := float((s.doors as Array)[-1]) + 0.06
	for k: float in [-1.0, 1.0]:
		_soft()
		_quad(t, _side_at(k, from, y - 0.34) + Vector3(k * 0.014, 0, 0), _side_at(k, _back() - 0.55, y - 0.34) + Vector3(k * 0.014, 0, 0), _side_at(k, _back() - 0.55, y - 0.08) + Vector3(k * 0.014, 0, 0), _side_at(k, from, y - 0.08) + Vector3(k * 0.014, 0, 0), Vector3(k, 0, 0), c, PLAIN, 0.35)
	var z := float(s.roof[0])
	_box(t, Vector3(half * 1.5, 0.3, 0.14), Vector3(0, float(s.height) - 0.2, z - 0.02), BLACK, PLAIN, 0.3)
	_box(t, Vector3(half * 1.62, 0.16, 2.2), Vector3(0, float(s.height) + 0.06, z + 5.4), Color(0.5, 0.52, 0.5), PLAIN, 0.7)
	if low:
		return
	_dots(t, LINE, Vector3(0, float(s.height) - 0.2, z - 0.094), half * 1.38)
	var floor_: float = facts.floor
	for i in 6:
		for k: float in [-1.0, 1.0]:
			_seat(t, Vector3(k * half * 0.58, floor_, from + 1.0 + i * 0.95), 0.8, false)
			if i % 2 == 0:
				_box(t, Vector3(0.035, float(s.height) - floor_ - 0.12, 0.035), Vector3(k * 0.36, (float(s.height) + floor_) * 0.5 - 0.04, from + 0.7 + i * 0.95), Color(0.75, 0.5, 0.05), METAL, 0.35)


# ----------------------------------------------------------------------------------------------------- wheels, the rim
## The outside is +x.
func _wheel(r: float, w: float) -> ArrayMesh:
	var t := _new_tool()
	_off = Vector3(0.0, 0.0, 0.00001)
	var N := 6 if tiny else 10 if low else 24
	var rubber := Color(0.013, 0.013, 0.013)
	var rim := r * (0.70 if clear < 0.3 else 0.62)
	var h := w * 0.5
	# [x, radius] from the inside of the tire round to where the rim starts.
	if low:
		_disc(t, Vector3(h * 0.7, 0, 0), rim, Vector3.RIGHT, CHROME * 0.35, METAL, 0.4)
	var ring := [[-h * 0.86, rim], [-h, r * 0.86], [-h * 0.88, r * 0.965], [-h * 0.6, r], [h * 0.6, r], [h * 0.88, r * 0.965], [h, r * 0.86], [h * 0.86, rim]]
	if low:
		ring = [[-h, r], [h, r], [h, rim]] if tiny else [[-h, r * 0.8], [-h, r], [h, r], [h, rim]]
	_soft()
	for i in N:
		var a := TAU * i / N
		var b := TAU * (i + 1) / N
		for k in ring.size() - 1:
			var p: Array = ring[k]
			var q: Array = ring[k + 1]
			var out := Vector3(float(p[0]) + float(q[0]), 0, 0) * 2.0 + Vector3(0, cos((a + b) * 0.5), sin((a + b) * 0.5)) * 0.2
			_quad(t, _spin(p[0], p[1], a), _spin(p[0], p[1], b), _spin(q[0], q[1], b), _spin(q[0], q[1], a), out, rubber, PLAIN, 0.9)
	if low:
		_off = Vector3.ZERO
		return _done_with(t)
	_soft()
	for i in N:
		var a := TAU * i / N
		var b := TAU * (i + 1) / N
		_quad(t, _spin(h * 0.86, rim, a), _spin(h * 0.86, rim, b), _spin(h * 0.72, rim * 0.93, b), _spin(h * 0.72, rim * 0.93, a), Vector3.RIGHT, CHROME * 0.75, METAL, 0.35)
		_quad(t, _spin(h * 0.72, rim * 0.93, a), _spin(h * 0.72, rim * 0.93, b), _spin(-h * 0.7, rim * 0.93, b), _spin(-h * 0.7, rim * 0.93, a), Vector3(0, -cos(a), -sin(a)), CHROME * 0.3, METAL, 0.5)
	_disc(t, Vector3(-h * 0.1, 0, 0), rim * 0.62, Vector3.RIGHT, Color(0.16, 0.155, 0.15), METAL, 0.45)      # the brake disc
	_disc(t, Vector3(-h * 0.7, 0, 0), rim * 0.94, Vector3.RIGHT, BLACK, PLAIN, 0.95)
	var spokes: int = {"coupe": 5, "hatch": 6, "sedan": 9, "wagon": 5, "pickup": 6, "van": 8, "suv": 5}.get(kind, 6)
	for i in spokes:
		var turn := Basis(Vector3.RIGHT, TAU * i / spokes)
		_box(t, Vector3(h * 0.22, rim * 0.86, rim * (0.20 if spokes > 6 else 0.27)), turn * Vector3(h * 0.60, rim * 0.50, 0), CHROME * 0.7, METAL, 0.35, turn, 0.3)
	_disc(t, Vector3(h * 0.74, 0, 0), rim * 0.2, Vector3.RIGHT, CHROME * 0.6, METAL, 0.3)
	_off = Vector3.ZERO
	return _done_with(t)


static func _spin(x: float, r: float, a: float) -> Vector3:
	return Vector3(x, cos(a) * r, sin(a) * r)


## The steering wheel, flat in xy, facing +z.
func _rim(r: float) -> ArrayMesh:
	var t := _new_tool()
	_off = Vector3(0.0, 0.0, 0.00001)
	const N := 20
	const M := 6
	_soft()
	for i in N:
		for k in M:
			var p: Array = []
			var mid := TAU * (i + 0.5) / N
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a := TAU * float(c[0]) / N
				var b := TAU * float(c[1]) / M
				p.append(Vector3(cos(a), sin(a), 0) * (r + cos(b) * 0.014) + Vector3(0, 0, sin(b) * 0.014))
			var b2 := TAU * (k + 0.5) / M
			_quad(t, p[0], p[1], p[2], p[3], Vector3(cos(mid), sin(mid), 0) * cos(b2) + Vector3(0, 0, sin(b2)), BLACK, PLAIN, 0.6)
	_box(t, Vector3(0.13, 0.10, 0.05), Vector3(0, -0.01, -0.02), TRIM, PLAIN, 0.7, Basis(), 0.3)
	for a: float in [0.12, PI - 0.12, -PI * 0.5]:
		_box(t, Vector3(r * 0.7, 0.035, 0.014), Vector3(cos(a), sin(a), 0) * r * 0.62 + Vector3(0, 0, -0.012), TRIM, PLAIN, 0.6, Basis(Vector3.BACK, a))
	_box(t, Vector3(0.05, 0.05, 0.3), Vector3(0, 0, -0.18), TRIM, PLAIN, 0.8)
	_off = Vector3.ZERO
	return _done_with(t)


# ------------------------------------------------------------------------------------------------------------- from afar
## The same car with a tenth of the triangles, shut, as one mesh.
static func far_of(car: String) -> ArrayMesh:
	if not _far.has(car):
		var b := new()
		b.low = true
		b.across = [-1.0, -0.86, 0.0, 0.86, 1.0]
		b.up_ = [0.0, 0.1, 0.48, 0.82, 1.0]
		_far[car] = b._build(car).whole
	return _far[car]


## And what is left of that from 150 m, where a car is a couple of dozen pixels long.
static func tiny_of(car: String) -> ArrayMesh:
	if not _specks.has(car):
		var b := new()
		b.low = true
		b.tiny = true
		b.across = [-1.0, 0.0, 1.0]
		b.up_ = [0.0, 0.48, 1.0]
		_specks[car] = b._build(car).whole
	return _specks[car]


func _all(out: Dictionary, spec: Dictionary) -> void:
	var t := _new_tool()
	_sides(t, [], true)
	_tops(t)
	_ends(t)
	_house(t, t, -1)
	var doors: Array = facts.doors
	for i in doors.size():
		_sides(t, [doors[i].z0, doors[i].z1, doors[i].side], false)
		_house(t, t, i)
	_extras(t)
	var all := _new_tool()
	all.append_from(_done_with(t), 0, Transform3D())
	for i in 4:
		all.append_from(out.wheels[i / 2], 0, wheel_at(spec, i, 0.0))
	out.whole = all.commit()


## Wheel i standing still: FL FR RL RR.
static func wheel_at(spec: Dictionary, i: int, spin: float) -> Transform3D:
	var ax: Dictionary = spec.front if i < 2 else spec.rear
	var side := -1.0 if i % 2 == 0 else 1.0
	var y := float(ax.position[1]) - (float(ax.max_length) - float(ax.comp0))
	return Transform3D(Basis(Vector3.UP, PI if side < 0.0 else 0.0) * Basis(Vector3.RIGHT, spin * -side), Vector3(side * absf(float(ax.position[0])), y, float(ax.position[2])))
