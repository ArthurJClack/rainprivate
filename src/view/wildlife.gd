extends Node3D
## Animals nobody owns: cats, raccoons at night, opossums, rats, deer and coyotes where it is green, seals in the water and up
## on the beach, herons at its edge. They walk, stop, sit, and run when somebody comes close, a car does or a gun goes off.
## Only looks and sounds, every machine has its own, like src/view/birds.gd. Child of the floating origin.
## data/world/wildlife.json, models: tools/blender/models/animals.py

const Origin := preload("res://src/world/origin.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Weather := preload("res://src/world/weather.gd")
const Sea := preload("res://src/world/sea.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Birds := preload("res://src/view/birds.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const PATH := "res://data/world/wildlife.json"
const MOST := 7                    # animals at once
const LOOK := 0.12                 # s between two looks around
const GONE := 25.0                 # m past `far`, and then it is forgotten

enum S { STAY, WALK, FLEE }

class Animal:
	var kind := ""
	var row: Dictionary = {}
	var look := 0
	var node: Node3D
	var pose := ""                 # the model it is drawn as, "" = standing on its legs
	var parts: Dictionary = {}     # pose -> Node3D
	var legs: Array[Node3D] = []   # front left, front right, back left, back right
	var tail: Node3D = null
	var at := Vector3.ZERO         # local
	var yaw := 0.0
	var s := S.STAY
	var left := 4.0                # s until it does something else
	var to := Vector3.ZERO
	var v := 0.0
	var step := 0.0
	var size := 1.0
	var away := 0.0                # s it has been running
	var low := 0.0                 # m under where it would be: a seal that dives
	var says := 5.0

var world: Origin
var cars: Cars = null
var people: Dictionary = {}        # person id -> Node3D, those drawn
var birds: Birds = null
var all: Array[Animal] = []
var fled := 0                      # so far, for tests
var _rows: Dictionary = {}
var _was: Dictionary = {}
var _eye := Vector3.ZERO           # ours at the last look
var _look := 0.0
var _new := 1.0
var _time := 0.0
var _r := RandomNumberGenerator.new()
var _said: Dictionary = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _hit: Dictionary = {}          # what _ground() came down on last
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ray.collision_mask = 1
	world.shifted.connect(_shift)
	_rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_rows.erase("_schema")
	_said.cat = Locks._wav(0.7, func(t: float, _d: RandomNumberGenerator) -> float:
		var f := 520.0 + 260.0 * sin(minf(t / 0.7, 1.0) * PI) - 120.0 * t
		return (sin(t * TAU * f) * 0.20 + sin(t * TAU * f * 2.0) * 0.12 + sin(t * TAU * f * 3.0) * 0.06) * smoothstep(0.0, 0.10, t) * smoothstep(0.7, 0.42, t))
	_said.hiss = Locks._wav(0.6, func(t: float, d: RandomNumberGenerator) -> float: return d.randf_range(-1.0, 1.0) * 0.24 * smoothstep(0.0, 0.05, t) * smoothstep(0.6, 0.2, t))
	_said.seal = Locks._wav(0.55, func(t: float, d: RandomNumberGenerator) -> float:
		return ((fposmod(t * (150.0 + 40.0 * sin(t * 11.0)), 1.0) - 0.5) * 0.55 + d.randf_range(-0.12, 0.12)) * smoothstep(0.0, 0.05, t) * smoothstep(0.55, 0.3, t))
	_said.raccoon = Locks._wav(0.8, func(t: float, _d: RandomNumberGenerator) -> float:
		return sin(t * TAU * (640.0 + 180.0 * sin(t * 60.0))) * 0.20 * pow(maxf(sin(t * TAU * 11.0), 0.0), 2.0) * smoothstep(0.8, 0.5, t))
	for k in 3:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"
		p.unit_size = 4.0
		p.max_distance = 60.0
		add_child(p)
		_voices.append(p)


func _shift(by: Vector3) -> void:
	position = Vector3.ZERO
	for a in all:
		a.at += by
		a.to += by
	_eye += by
	for id: int in _was:
		_was[id] += by


## eye: local. coast: 0 .. 1, how near the water is.
func update(delta: float, eye: Vector3, w: Weather, coast: float) -> void:
	var t0 := Cost.begin()
	_time += delta
	_new -= delta
	if _new <= 0.0:
		_new = _r.randf_range(1.5, 4.0)
		if all.size() < MOST:
			_come(eye, w.hour(), coast, float(w.values.rain))
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		_around(eye)
	for a: Animal in all.duplicate():
		var d := a.at.distance_to(eye)
		if d > float(a.row.far) + GONE or a.s == S.FLEE and a.away > 3.0 and d > 38.0 or a.away > 14.0:
			_forget(a)
			continue
		_live(a, delta)
		_draw(a, delta)
		a.says -= delta
		if a.says <= 0.0:
			a.says = _r.randf_range(14.0, 50.0)
			if a.kind == "cat" and a.s != S.FLEE and a.pose != "cat_sleep" and d < 9.0:
				_say("cat", a.at, -10.0)
			elif a.kind == "seal":
				_say("seal", a.at, -3.0)
	Cost.end(&"wildlife", t0)


func _forget(a: Animal) -> void:
	a.node.queue_free()
	all.erase(a)


static func _out(row: Dictionary, hour: float) -> bool:
	var a := float(row.hours[0])
	var b := float(row.hours[1])
	return hour >= a and hour <= b if a <= b else hour >= a or hour <= b


# ---------------------------------------------------------------------------------------------------------- where they turn up
func _come(eye: Vector3, hour: float, coast: float, rain: float) -> void:
	var fit: Array = []
	var sum := 0.0
	for kind: String in _rows:
		var row: Dictionary = _rows[kind]
		if not _out(row, hour) or row.has("wet") != (coast > 0.05 and _r.randf() < 0.6) or all.any(func(a: Animal) -> bool: return a.kind == kind) or kind == "cat" and rain > 0.5:
			continue
		fit.append(kind)
		sum += float(row.odds)
	var dice := _r.randf() * sum
	for kind: String in fit:
		dice -= float(_rows[kind].odds)
		if dice > 0.0:
			continue
		if not _read(kind):
			return
		var row: Dictionary = _rows[kind]
		for k in 5:
			var way := _r.randf() * TAU
			var at := eye + Vector3(cos(way), 0, sin(way)) * _r.randf_range(row.near, row.far)
			var cam := get_viewport().get_camera_3d()
			if cam != null and k < 4 and at.distance_to(eye) < 45.0 and not row.has("wet") and cam.is_position_in_frustum(at + Vector3.UP * 0.3):
				continue                   # nothing appears before our eyes
			at = place(kind, at)
			if at != Vector3.INF:
				settle(kind, at, _r.randi_range(int(row.group[0]), int(row.group[1])))
				return
		return


## Are its models read? If not, some other thread starts on them.
func _read(kind: String) -> bool:
	var row: Dictionary = _rows[kind]
	var ok := true
	for id: String in ([row.one] if row.has("one") else [kind, row.get("leg", kind + "_fore"), row.get("leg", kind + "_hind"), kind + "_tail"] + (row.poses as Dictionary).keys()):
		for n in Kit.count("animals", id):
			ok = Kit.has("animals", id, n) and ok
	return ok


## Where one of them could stand near `at`, or INF.
func place(kind: String, at: Vector3) -> Vector3:
	var row: Dictionary = _rows[kind]
	var w := world.to_world(at)
	match String(row.get("wet", "")):
		"deep":
			var deep := Sea.level - Sea.ground(w[0], w[2])
			return Vector3(at.x, at.y + Sea.level - w[1], at.z) if deep > 1.6 and deep < 200.0 and not _under(at, w) else Vector3.INF
		"beach", "edge":
			var on := _ground(at + Vector3.UP * (Sea.level + 5.0 - w[1]), 8.0)      # what is higher up has something over it
			if on == Vector3.INF:
				return on
			var over := world.to_world(on)[1] - Sea.level
			var least := -0.25 if row.wet == "edge" else 0.12
			return on if over > least and over < 0.9 and _near_water(w[0], w[2], 9.0) else Vector3.INF
	var here := _ground(at + Vector3.UP * 5.0, 11.0)
	if here == Vector3.INF or not _lies() in row.on or world.to_world(here)[1] < Sea.level + 0.4 or here.y > at.y + (3.0 if row.has("open") else 1.2):      # not up on a roof
		return Vector3.INF
	var wide := float(row.get("open", 0.0))
	if wide > 0.0:
		for k in 4:
			var o := Vector3(cos(k * PI / 2.0), 0, sin(k * PI / 2.0)) * wide
			if _ground(here + o + Vector3.UP * 4.0, 9.0) == Vector3.INF or not _lies() in ["grass", "dirt", "forest_floor", "leaves", "gravel"]:
				return Vector3.INF
	return here


func _near_water(x: float, z: float, r: float) -> bool:
	for k in 8:
		var g := Sea.ground(x + cos(k * TAU / 8.0) * r, z + sin(k * TAU / 8.0) * r)
		if g > Sea.NONE and g < Sea.level - 0.3:
			return true
	return false


## Something over the water there: a pier, a boat.
func _under(at: Vector3, w: PackedFloat64Array) -> bool:
	return _ground(at + Vector3.UP * (Sea.level + 9.0 - w[1]), 8.6) != Vector3.INF


func _ground(from: Vector3, deep: float) -> Vector3:
	_ray.from = from
	_ray.to = from + Vector3.DOWN * deep
	_hit = get_world_3d().direct_space_state.intersect_ray(_ray)
	return _hit.position if not _hit.is_empty() and (_hit.normal as Vector3).y > 0.82 else Vector3.INF


func _lies() -> String:
	return Underfoot.surface(_hit.collider, _hit.shape, _hit.face_index, _hit.position)


func _free(from: Vector3, to: Vector3) -> bool:
	_ray.from = from + Vector3.UP * 0.16
	_ray.to = to + Vector3.UP * 0.16
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


## local. n of them, there now.
func settle(kind: String, at: Vector3, n: int) -> Array[Animal]:
	var out: Array[Animal] = []
	for k in mini(n, MOST - all.size()):
		var a := Animal.new()
		a.kind = kind
		a.row = _rows[kind]
		a.at = at
		if k > 0:
			var wide := 0.7 if kind == "rat" else (3.2 if kind in ["deer", "seal", "seal_swim"] else 1.4)
			a.at = place(kind, at + Vector3(cos(k * 2.4 + at.x), 0, sin(k * 2.4 + at.x)) * wide * (0.7 + 0.3 * k))
			if a.at == Vector3.INF:
				continue
		a.look = _r.randi()
		if kind == "deer":                 # one buck at most
			a.look = 1 if k == 1 else 0
		a.size = _r.randf_range(a.row.size[0], a.row.size[1])
		a.yaw = _r.randf() * TAU
		a.left = _r.randf_range(1.0, 6.0)
		a.says = _r.randf_range(2.0, 20.0)
		_make(a)
		all.append(a)
		out.append(a)
	return out


func _model(a: Animal, id: String, near: Vector2) -> Node3D:
	return Kit.node("animals", id, a.look % Kit.count("animals", id), {}, true, near, float(a.row.far) + GONE + 5.0, float(a.row.far) > 40.0)


func _make(a: Animal) -> void:
	a.node = Node3D.new()
	a.node.scale = Vector3.ONE * a.size
	add_child(a.node)
	var big := 1.0 if a.kind in ["cat", "raccoon", "opossum"] else (0.45 if a.kind == "rat" else 2.2)
	var near := Vector2(3.0, 9.0) * big
	if a.row.has("one"):
		a.pose = a.row.one
		a.parts[a.pose] = _model(a, a.pose, near)
		a.node.add_child(a.parts[a.pose])
		_draw(a, 0.0)
		return
	var stand := Node3D.new()
	stand.add_child(_model(a, a.kind, near))
	for k in 4:
		var front := k < 2
		var at: Array = a.row.fore if front else a.row.hind
		var leg := _model(a, a.row.get("leg", a.kind + ("_fore" if front else "_hind")), near)
		leg.position = Vector3(float(at[0]) * (-1.0 if k % 2 == 0 else 1.0), at[1], at[2])
		stand.add_child(leg)
		a.legs.append(leg)
	if a.row.has("tail"):
		a.tail = _model(a, a.kind + "_tail", near)
		a.tail.position = Vector3(a.row.tail[0], a.row.tail[1], a.row.tail[2])
		stand.add_child(a.tail)
	a.parts[""] = stand
	a.node.add_child(stand)
	for id: String in a.row.poses:
		var n := _model(a, id, near)
		n.visible = false
		a.parts[id] = n
		a.node.add_child(n)
	_draw(a, 0.0)


# ------------------------------------------------------------------------------------------------------------------ what they do
func _live(a: Animal, delta: float) -> void:
	a.left -= delta
	if a.row.has("one"):
		_shore(a, delta)
		return
	var want := 0.0
	match a.s:
		S.STAY:
			if a.left <= 0.0:
				for k in 4:
					var way := a.yaw + _r.randf_range(-1.6, 1.6) * (1.0 if k < 2 else 2.0)
					if _go(a, Vector3(-sin(way), 0, -cos(way)), _r.randf_range(1.5, 6.0) * (0.4 if a.kind == "rat" else 1.0) * (1.8 if a.kind in ["deer", "coyote"] else 1.0)):
						a.s = S.WALK
						_pose(a, "")
						break
				if a.s == S.STAY:
					a.left = 1.0
		S.WALK:
			want = float(a.row.walk)
			if _there(a):
				_rest(a)
		S.FLEE:
			want = float(a.row.run)
			a.away += delta
			if _there(a):
				var out := (a.to - a.at) if a.to.distance_to(a.at) > 0.5 else Vector3(-sin(a.yaw), 0, -cos(a.yaw))
				if not _run(a, out):
					_run(a, -out)
	a.v = move_toward(a.v, want, delta * (4.0 if a.s != S.FLEE else 22.0))
	if a.v > 0.01 and a.s != S.STAY:
		var gap := (a.to - a.at) * Vector3(1, 0, 1)
		a.yaw = lerp_angle(a.yaw, atan2(-gap.x, -gap.z), 1.0 - exp(-(6.0 if a.s == S.WALK else 14.0) * delta))
		var by := gap.normalized() * minf(a.v * delta, gap.length())
		a.at.y += (a.to.y - a.at.y) * by.length() / maxf(gap.length(), 0.01)
		a.at += by
		a.step += by.length() / (float(a.row.step) * a.size) * TAU * (0.62 if a.s == S.FLEE else 1.0)


func _there(a: Animal) -> bool:
	return Vector2(a.to.x - a.at.x, a.to.z - a.at.z).length() < 0.05 + a.v * 0.03


func _rest(a: Animal) -> void:
	a.s = S.STAY
	a.left = _r.randf_range(a.row.stay[0], a.row.stay[1])
	var dice := _r.randf()
	for id: String in a.row.poses:
		dice -= float(a.row.poses[id])
		if dice < 0.0:
			_pose(a, id)
			return


func _pose(a: Animal, id: String) -> void:
	if a.pose == id:
		return
	(a.parts[a.pose] as Node3D).visible = false
	a.pose = id
	(a.parts[id] as Node3D).visible = true


## Off that way, if there is ground and nothing between.
func _go(a: Animal, way: Vector3, far: float) -> bool:
	var to := _ground(a.at + way.normalized() * far + Vector3.UP * (0.4 + far * 0.35), 0.8 + far * 0.7)
	if to == Vector3.INF or a.s != S.FLEE and not _lies() in a.row.on or world.to_world(to)[1] < Sea.level + 0.2 or not _free(a.at, to):
		return false
	a.to = to
	return true


func _run(a: Animal, away: Vector3) -> bool:
	for k in 6:
		var turn := _r.randf_range(-0.25, 0.25) + ceilf(k * 0.5) * 0.55 * (1.0 if k % 2 == 0 else -1.0)
		if _go(a, (away * Vector3(1, 0, 1)).rotated(Vector3.UP, turn), _r.randf_range(2.5, 4.0) * (2.0 if float(a.row.run) > 8.0 else 1.0)):
			return true
	return false


## A seal or a heron.
func _shore(a: Animal, delta: float) -> void:
	var w := world.to_world(a.at)
	var top := a.at.y - w[1] + Sea.height(w[0], w[2])      # local
	match a.kind:
		"seal_swim":
			a.at.y = top + 0.02 * sin(_time * 1.3 + a.look % 7)
			if a.s == S.STAY:
				a.low = move_toward(a.low, 0.0, delta * 0.8)
				if a.left <= 0.0:
					a.s = S.FLEE
					a.left = _r.randf_range(4.0, 12.0)
			else:                              # under, and up again somewhere else
				a.low = move_toward(a.low, 0.75, delta * 0.7)
				if a.left <= 0.0:
					a.s = S.STAY
					a.left = _r.randf_range(a.row.stay[0], a.row.stay[1])
					var way := _r.randf() * TAU
					var to := place(a.kind, a.at + Vector3(cos(way), 0, sin(way)) * _r.randf_range(3.0, 11.0))
					if to != Vector3.INF:
						a.at = to
		"seal":
			if a.s == S.FLEE:                  # down to the water, on its belly
				a.away += delta
				var best := 1e9
				var go := Vector3.ZERO
				for k in 12:
					var o := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0))
					var g := Sea.ground(w[0] + o.x * 5.0, w[2] + o.z * 5.0)
					if g > Sea.NONE and g < best:
						best = g
						go = o
				a.yaw = lerp_angle(a.yaw, atan2(-go.x, -go.z), 1.0 - exp(-2.5 * delta))
				a.step += delta * 5.5
				var push := maxf(sin(a.step), 0.0) * 2.0
				a.at += Vector3(-sin(a.yaw), 0, -cos(a.yaw)) * float(a.row.run) * push * delta
				var on := _ground(a.at + Vector3.UP * 0.8, 2.5)
				a.at.y = maxf(on.y if on != Vector3.INF else a.at.y - delta * 0.6, top - 0.45)
				if a.at.y <= top - 0.42:
					a.away = 99.0


# --------------------------------------------------------------------------------------------------------------- what scares them
func _around(eye: Vector3) -> void:
	var walkers: Array = []
	for id: int in people:
		var n: Node3D = people[id]
		if not is_instance_valid(n):
			continue
		walkers.append([n.position, (n.position.distance_to(_was[id]) / LOOK) if _was.has(id) else 0.0])
		_was[id] = n.position
	for id: int in _was.keys():
		if not people.has(id):
			_was.erase(id)
	walkers.append([eye, eye.distance_to(_eye) / LOOK])
	_eye = eye
	for a: Animal in all.duplicate():
		if a.s == S.FLEE:
			continue
		var shy := float(a.row.shy)
		for w: Array in walkers:
			var fast: float = w[1]
			if a.at.distance_to(w[0]) < (shy if fast < 2.4 else shy * 2.2) and fast > 0.2:
				flee(a, w[0])
				break
		if cars == null or a.s == S.FLEE or a.kind == "seal_swim":
			continue
		for r: Cars.Row in cars.near_:
			var at := world.from_world(r.at.x, r.at.y, r.at.z)
			var v := r.vel.length()
			if v > 1.5 and at.distance_to(a.at) < 3.5 + shy * 0.3 + minf(v, 20.0) * 0.35:
				flee(a, at)
				break


## A noise, world: a shot, a bang.
func scare(at: Vector3, reach: float) -> void:
	var here := world.from_world(at.x, at.y, at.z)
	for a: Animal in all.duplicate():
		if a.s != S.FLEE and a.at.distance_to(here) < reach:
			flee(a, here)


func flee(a: Animal, from: Vector3) -> void:
	fled += 1
	if a.kind == "heron":                  # the birds take it from here
		if birds != null and birds.flocks.size() < Birds.FLOCKS + 1:
			var f := birds.settle("heron", a.at, 1, false)
			birds.flush(f, from, true)
			for b in f.birds:
				b.wait = 0.01
		_forget(a)
		return
	a.s = S.FLEE
	a.left = _r.randf_range(4.0, 12.0)
	if a.row.has("one"):
		return
	_pose(a, "")
	if a.kind in ["cat", "raccoon"] and a.at.distance_to(from) < 5.0 and _r.randf() < 0.5:
		_say("hiss" if a.kind == "cat" else "raccoon", a.at, -8.0)
	if not _run(a, a.at - from):
		_run(a, from - a.at)


# ------------------------------------------------------------------------------------------------------------------- how it looks
func _draw(a: Animal, delta: float) -> void:
	a.node.position = a.at + Vector3.DOWN * a.low
	a.node.visible = a.low < 0.3 or a.kind != "seal_swim"      # the water would foam round it
	a.node.rotation = Vector3(0, a.yaw, 0)
	if a.row.has("one"):
		match a.kind:
			"seal_swim": a.node.rotation = Vector3(-0.25 * a.low, a.yaw + 0.5 * sin(_time * 0.23 + a.look % 9), 0.03 * sin(_time * 1.1))
			"seal": a.node.rotation.x = 0.07 * sin(a.step) * float(a.s == S.FLEE) + 0.012 * sin(_time * 1.6 + a.look % 5)
			"heron": a.node.rotation.y = a.yaw + 0.35 * sin(_time * 0.11 + a.look % 9)
		return
	if a.pose != "":                           # it breathes
		(a.parts[a.pose] as Node3D).scale.y = 1.0 + 0.012 * sin(_time * 2.4 + a.look % 7)
		return
	var full := float(a.row.run)
	var trot := smoothstep(0.05, float(a.row.walk) * 0.8, a.v)
	var run := smoothstep(full * 0.45, full * 0.85, a.v)
	var high := float(a.row.hind[1])
	a.node.position.y += high * (0.04 * trot + 0.28 * run) * absf(sin(a.step * 0.5)) * a.size
	a.node.rotation.x = sin(a.step) * 0.14 * run
	for k in 4:
		var p := lerpf(0.0 if k == 0 or k == 3 else PI, 0.0 if k < 2 else 2.6, run)
		a.legs[k].rotation.x = sin(a.step + p) * lerpf(0.38, 0.95, run) * trot
	if a.tail != null:
		a.tail.rotation = Vector3(lerpf(0.0, -0.9 if a.kind == "deer" and a.s == S.FLEE else 0.35, run), sin(_time * (1.7 if a.v < 0.1 else 3.0) + a.look % 7) * (0.22 if a.kind != "deer" else 0.10), 0)


func _say(what: String, at: Vector3, db: float) -> void:
	for p in _voices:
		if not p.playing:
			p.stream = _said[what]
			p.position = at
			p.volume_db = db
			p.pitch_scale = _r.randf_range(0.88, 1.12)
			p.play()
			return
