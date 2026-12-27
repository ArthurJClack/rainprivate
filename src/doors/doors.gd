extends Node
## Doors and gates: the rules. What there is comes from places.json (`gates`), what kinds there are from data/doors.json.
## Pushed open by walking into one, opened and shut with the use button; a locked one is kicked in, shouldered at a sprint,
## shot, or driven through.
##
## The host decides. A client opens what its own player opens at once and hears the host's word a moment later; whether a
## lock gives is only the host's to say. Only doors that aren't shut the way the map left them are shared and saved.

const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/doors.json"
const REACH := 1.25                # m from the leaf
const FAST := 8.0                  # rad/s of one that is kicked or run open
const PUT_BACK := 1200.0           # s until one is shut and mended, once nobody is close
const FAR := 110.0
const CELL := 16.0
const TOUCH := 0.42                # m from the middle of somebody to the leaf they lean on
const ROUND := 2.7                 # radians an open one goes round to when somebody pushes it on
const SOLID := 60.0                # m from a player within which a door is something one can bump into

enum F { LOCKED = 1, BURST = 2 }   # burst: the lock is gone

signal went(i: int, how: String, at: Vector3)      # open, shut, kick, burst, slam

class Door:
	var kind := ""
	var row: Dictionary
	var at := Vector3.ZERO         # the hinge, world
	var yaw := 0.0                 # the leaf runs along its x when shut
	var angle := 0.0
	var goal := 0.0
	var speed := 0.0
	var flags := 0
	var was := 0                   # flags as they should be: by the map, or by whoever has the key
	var map := 0                   # and by the map
	var lock := 0.0
	var since := 0.0               # s since anyone touched it
	var soft := 0.0                # s of a car going through it
	var body: AnimatableBody3D     # null: nobody near

static var rows: Dictionary = {}

var world: Origin
var players: Players
var cars: Cars
var list: Array[Door] = []
var fronts: Dictionary = {}        # number -> its room (src/crime/rooms.gd): the street is where its z points
var knobs: Dictionary = {}         # numbers of doors that open from one side without a key -> which: 1 = where their z points
var tough: Dictionary = {}         # numbers of shop doors: their pins are src/crime/store_security.gd's
var inner: Dictionary = {}         # numbers of those between rooms, which nobody sees from the street
var _busy: Dictionary = {}         # numbers of those that aren't as the map has them
var open_till: Dictionary = {}     # number -> tick until which a picked one stays open
var _grid: Dictionary = {}         # Vector2i -> numbers
var _solid: Dictionary = {}        # numbers of those with a body
var _age := 0.0
var _look := 99.0


static func prepare() -> void:
	if rows.is_empty():
		rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		rows.erase("_schema")


func setup(p_world: Origin, p_players: Players, p_cars: Cars, places: Array) -> void:
	prepare()
	world = p_world
	players = p_players
	cars = p_cars
	for p: Dictionary in places:
		if rows.has(p.kind):
			_put_in(p)


func _put_in(p: Dictionary) -> void:
	var d := Door.new()
	d.kind = p.kind
	d.row = rows[p.kind]
	d.at = Vector3(float(p.x), float(p.y), float(p.z))
	d.yaw = float(p.yaw)
	d.was = F.LOCKED if bool(p.get("locked", false)) else 0
	d.map = d.was
	d.flags = d.was
	d.lock = float(d.row.lock)
	var c := Vector2i((Vector2(d.at.x, d.at.z) / CELL).floor())
	(_grid.get_or_add(c, []) as Array).append(list.size())
	list.append(d)


## The numbers of those around a spot, `far` m at most and some beyond.
func around(at: Vector3, far: float) -> Array:
	var a := Vector2i((Vector2(at.x - far, at.z - far) / CELL).floor())
	var b := Vector2i((Vector2(at.x + far, at.z + far) / CELL).floor())
	var out: Array = []
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var here: Variant = _grid.get(Vector2i(x, y))
			if here != null:
				out.append_array(here)
	return out


func _build(d: Door) -> void:
	var size: Array = d.row.size
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(size[0]), float(size[1]), maxf(float(size[2]), 0.08))
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = Vector3(float(size[0]) * 0.5, float(size[1]) * 0.5 + 0.02, 0.0)
	d.body = AnimatableBody3D.new()
	d.body.sync_to_physics = false
	d.body.collision_layer = 1
	d.body.collision_mask = 0
	d.body.set_meta(&"material", String(d.row.of))
	d.body.add_child(c)
	d.body.transform = Transform3D(Basis(Vector3.UP, d.yaw + d.angle), world.from_world(d.at.x, d.at.y, d.at.z))
	world.add_child(d.body)


## Bodies for the ones near somebody.
func _stream() -> void:
	var want: Dictionary = {}
	for b: Body in players.bodies.values():
		for i: int in around(b.at(), SOLID):
			want[i] = true
	for r: Cars.Row in cars.near_ if cars != null else []:      # one that drives by itself, or is still rolling
		if r.vel.length_squared() > 4.0:
			for i: int in around(r.at, 12.0):
				want[i] = true
	for i: int in want:
		if not _solid.has(i):
			_solid[i] = true
			_build(list[i])
	for i: int in _solid.keys():
		if not want.has(i):
			_solid.erase(i)
			list[i].body.queue_free()
			list[i].body = null
			list[i].soft = 0.0


func _ready() -> void:
	process_physics_priority = -11     # before the bodies: they walk through a door that is already open
	Net.calls.on(&"door", _told)
	players.entered.connect(func(peer: int) -> void:
		(players.bodies[peer] as Body).gates = self)
	for b: Body in players.bodies.values():
		b.gates = self
	if Net.is_host():
		Net.player_ready.connect(_welcome)
		if Game.state != null:
			if int(Game.state.doors.get("of", 0)) == list.size():
				for i: int in Game.state.doors.moved:
					var s: Array = Game.state.doors.moved[i]
					_turn_to(i, float(s[0]), FAST, int(s[1]), "")
					list[i].angle = list[i].goal
					list[i].lock = float(s[2])
			Game.state.doors.assign({"of": list.size(), "moved": {}})
			_keep()


func _exit_tree() -> void:
	Net.calls.off(&"door")
	if Net.is_host() and Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	_keep()
	for i: int in _solid:
		list[i].body.queue_free()


func _keep() -> void:
	if not Net.is_host() or Game.state == null or not Game.state.doors.has("moved"):
		return
	var m: Dictionary = Game.state.doors.moved
	m.clear()
	for i: int in _busy:
		var d := list[i]
		if d.goal != 0.0 or d.flags != d.was:
			m[i] = [d.goal, d.flags, d.lock]


func _welcome(peer: int) -> void:
	if Net.is_host() and peer != Net.my_peer() and Net.is_ready(peer):
		for i in list.size():
			var d := list[i]
			if d.goal != 0.0 or d.flags != d.map or _busy.has(i):
				Net.calls.send(&"door", [i, d.goal, FAST, d.flags, "key" if d.flags == d.was else ""], peer)


# ------------------------------------------------------------------------------------------------------ what bodies ask
## The one within reach of someone there, or -1. ahead: only if they face it.
func near(at: Vector3, facing: Vector3 = Vector3.ZERO, reach: float = REACH) -> int:
	var best := -1
	var least := reach
	for i: int in around(at, 3.0):
		var d := list[i]
		if absf(d.at.x - at.x) > 3.0 or absf(d.at.z - at.z) > 3.0 or absf(d.at.y - at.y) > 1.2:
			continue
		var on := Geometry3D.get_closest_point_to_segment(at, d.at, handle(i) * Vector3(1, 0, 1) + Vector3(0, d.at.y, 0))
		var to := (on - at) * Vector3(1, 0, 1)
		if to.length() < least and (facing == Vector3.ZERO or to.length() < 0.3 or to.normalized().dot(facing) > (0.2 if absf(d.goal) < 0.3 else -0.5)):
			least = to.length()
			best = i
	return best


## Where the hand goes, world.
func handle(i: int) -> Vector3:
	var d := list[i]
	return d.at + Basis(Vector3.UP, d.yaw + d.angle) * Vector3(float(d.row.size[0]) - 0.1, 1.05, 0.0)


## One that somebody with a key has open isn't, until it falls shut again.
func locked(i: int) -> bool:
	return list[i].flags & F.LOCKED != 0 and absf(list[i].goal) < 0.3


## The host: whoever has the key turns it. It stays that way as if the map had it so. false: its lock is gone.
func turn_key(i: int, on: bool) -> bool:
	var d := list[i]
	if d.flags & F.BURST != 0 or on and Clock.tick_count < int(open_till.get(i, 0)):
		return false
	var flags := F.LOCKED if on else 0
	d.was = flags
	if d.flags != flags:
		_say(i, d.goal, float(d.row.speed), flags, "key")
	return true


## By somebody with a key, or from inside: whatever the lock.
func let(i: int, at: Vector3) -> void:
	var d := list[i]
	if absf(d.goal) < 0.3:
		_say(i, _away(d, at) * float(d.row.swing), float(d.row.speed), d.flags, "open")


## Is that a lock one can work on? Only front doors have one worth it.
func pickable(i: int) -> bool:
	return fronts.has(i) or knobs.has(i)


## Out of its lock without a noise. The host's word counts.
func picked(i: int) -> void:
	if not Net.is_host() or not locked(i):
		return
	list[i].since = 0.0
	open_till[i] = Clock.tick_count + 120 * Clock.TICK_HZ
	list[i].lock = float(list[i].row.lock)
	_say(i, list[i].goal, float(list[i].row.speed), list[i].flags & ~F.LOCKED, "pick")


## A front door has a knob on that side.
func from_inside(i: int, at: Vector3) -> bool:
	if knobs.has(i):
		return (at - list[i].at).dot(Basis(Vector3.UP, list[i].yaw).z) * float(knobs[i]) > 0.0
	return fronts.has(i) and (at - list[i].at).dot(Basis(Vector3.UP, list[i].yaw).z) < 0.0


## What the use button does with it.
func word(i: int, at: Vector3 = Vector3.INF) -> String:
	if locked(i) and not (at != Vector3.INF and from_inside(i, at)):
		return "KICK IN"
	return "OPEN" if absf(list[i].goal) < 0.3 else "CLOSE"


## By hand, from there.
func use(i: int, at: Vector3) -> void:
	var d := list[i]
	if locked(i):
		if from_inside(i, at):
			_say(i, _away(d, at) * float(d.row.swing), float(d.row.speed), d.flags, "open")
		return
	if absf(d.goal) < 0.3:
		_say(i, _away(d, at) * float(d.row.swing), float(d.row.speed), d.flags, "open")
	else:
		_say(i, 0.0, float(d.row.speed), d.flags, "shut")


## Hit hard, with a foot, a shoulder or a bullet: `strong` counts against its lock. True: it is open.
func strike(i: int, at: Vector3, strong: float) -> bool:
	var d := list[i]
	if not locked(i):
		_say(i, _away(d, at) * float(d.row.swing), FAST, d.flags, "slam")
		return true
	if not Net.is_host():
		return false
	d.lock -= strong
	if d.lock <= 0.0:
		_say(i, _away(d, at) * float(d.row.swing), FAST, F.BURST, "burst")
		return true
	_say(i, d.goal, d.speed, d.flags, "kick")
	return false


## Which way it swings for someone on that side: away from them.
static func _away(d: Door, at: Vector3) -> float:
	var side := (Basis(Vector3.UP, d.yaw).inverse() * (at - d.at)).z
	return 1.0 if side > 0.0 else -1.0


# ----------------------------------------------------------------------------------------------------- what happens to it
## The host: everyone. A client: only here, until the host says the same.
func _say(i: int, goal: float, speed: float, flags: int, how: String) -> void:
	if Net.is_host():
		Net.calls.send(&"door", [i, goal, speed, flags, how])
	else:
		_turn_to(i, goal, speed, flags, how)


func _told(_from: int, x: Array) -> void:
	if int(x[0]) < 0 or int(x[0]) >= list.size():
		return
	var d := list[int(x[0])]
	var known := not Net.is_host() and absf(d.goal - float(x[1])) < 0.1 and d.flags == int(x[3]) and String(x[4]) != "kick"
	_turn_to(int(x[0]), float(x[1]), float(x[2]), int(x[3]), "" if known else String(x[4]))


func _turn_to(i: int, goal: float, speed: float, flags: int, how: String) -> void:
	var d := list[i]
	d.goal = goal
	d.speed = speed
	d.flags = flags
	d.since = 0.0
	_busy[i] = true
	if how == "key":
		d.was = flags                  # as it should be, on every machine
	elif how != "":
		went.emit(i, how, handle(i))


func _physics_process(dt: float) -> void:
	var t0 := Cost.begin()
	for peer: int in players.bodies:
		if Net.is_host() or peer == Net.my_peer():
			_walked_into(players.bodies[peer])
	for b: Body in players.strays.values():      # officers on their way through one: src/police/indoors.gd
		if b.gates != null:
			_walked_into(b)
	if cars != null:
		for r: Cars.Row in cars.near_:
			if Net.is_host() or cars.ours(r):
				_driven_into(r, dt)
	_age += dt
	_look += dt
	if _look > 0.4:
		_look = 0.0
		_stream()
	for i: int in _busy.keys():
		var d := list[i]
		d.since += dt
		if d.soft > 0.0:
			d.soft -= dt
			if d.body != null:
				d.body.collision_layer = 1 if d.soft <= 0.0 else 0
		if d.angle != d.goal:
			var to := move_toward(d.angle, d.goal, d.speed * dt)
			if d.body == null:
				d.angle = d.goal
			elif d.soft > 0.0 or absf(d.goal) > 0.3 and d.speed >= FAST or not _in_the_way(d, to):
				d.angle = to
				d.body.basis = Basis(Vector3.UP, d.yaw + to)
		elif Net.is_host():
			if d.goal != 0.0 and float(d.row.auto) > 0.0 and d.since > float(d.row.auto) and d.flags & F.BURST == 0:
				_say(i, 0.0, 1.6, d.flags, "shut")
			elif d.goal == 0.0 and d.flags == d.was and d.since > 1.0 and d.lock == float(d.row.lock):
				_busy.erase(i)
			elif d.since > PUT_BACK and _alone(d.at):
				d.lock = float(d.row.lock)
				_say(i, 0.0, FAST, d.was, "")
	if _age > 1.0:
		_age = 0.0
		_keep()
	Cost.end(&"doors", t0)


func _alone(at: Vector3) -> bool:
	for b: Body in players.bodies.values():
		if b.at().distance_to(at) < FAR:
			return false
	return true


## Would somebody or a car be in the leaf if it stood at `angle`?
func _in_the_way(d: Door, angle: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c: CollisionShape3D = d.body.get_child(0)
	q.shape = c.shape
	q.transform = Transform3D(Basis(Vector3.UP, d.yaw + angle), d.body.position) * Transform3D(Basis(), c.position)
	q.collision_mask = 2 | 16
	return not world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Nobody has to press anything to get through a door that isn't locked.
func _walked_into(b: Body) -> void:
	if b.mode != Body.Mode.GROUND or b.wants.length() < 1.0 or _pushed(b):
		return
	var i := near(b.at(), b.wants.normalized(), 0.62)
	if i < 0 or locked(i) and not from_inside(i, b.at()):
		return
	var d := list[i]
	if absf(d.goal) > 0.3 or absf(d.angle) > 0.5:
		return
	var fast := b.wants.length() > Body.JOG + 0.5
	_say(i, _away(d, b.at()) * float(d.row.swing), FAST if fast else float(d.row.speed), d.flags, "slam" if fast else "open")


## An open leaf stands across the way, say of the next door in a narrow landing: whoever walks against its face takes it along,
## shut or further round. True: this one moves.
func _pushed(b: Body) -> bool:
	var to := b.wants.normalized()
	for i: int in around(b.at(), 1.3):
		var d := list[i]
		var wide := float(d.row.size[0])
		if d.body == null or absf(d.goal) < 0.3 or d.angle != d.goal or wide > 1.5:
			continue
		var turn := Basis(Vector3.UP, d.yaw + d.angle)
		var off := turn.inverse() * (b.at() - d.at)
		if absf(off.y) > 1.0 or off.x < 0.1 or off.x > wide + 0.2 or absf(off.z) > TOUCH or (turn.inverse() * to).z * signf(off.z) > -0.6:
			continue
		var side := signf(off.z)
		if side * d.angle < 0.0:
			_say(i, 0.0, float(d.row.speed), d.flags, "shut")
			return true
		var far := _room_behind(d, side)
		if absf(far - d.angle) > 0.2:
			_say(i, far, float(d.row.speed), d.flags, "open")
			return true
	return false


## How far round an open leaf goes before it meets something that stands still.
func _room_behind(d: Door, side: float) -> float:
	var c: CollisionShape3D = d.body.get_child(0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c.shape
	q.collision_mask = 1
	q.exclude = [d.body.get_rid()]
	var far := d.angle
	while absf(far) + 0.15 < ROUND:
		var turn := Basis(Vector3.UP, d.yaw + far + side * 0.15)      # a little out and up: hinge and floor always touch something
		q.transform = Transform3D(turn, d.body.position + turn.x * 0.12 + Vector3.UP * 0.1) * Transform3D(Basis().scaled(Vector3(0.85, 0.85, 1.0)), c.position)
		if not world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			break
		far += side * 0.15
	return far


## A car goes through a gate, locked or not.
func _driven_into(r: Cars.Row, dt: float) -> void:
	if r.vel.length() < 2.0:
		return
	var s: Dictionary = Models.row(r.model).shape
	for i: int in around(r.at, 8.0):
		var d := list[i]
		if d.at.distance_squared_to(r.at) > 64.0 or d.soft > 0.5 or absf(d.angle) > 1.2:
			continue
		var back := r.xf().affine_inverse()
		var go := back.basis * r.vel * dt * 3.0
		for k: float in [0.1, 0.55, 1.0]:
			var p := back * d.at.lerp(handle(i) * Vector3(1, 0, 1) + Vector3(0, d.at.y, 0), k)
			if absf(p.x) < float(s.width) * 0.5 + 0.1 and p.z > float(s.nose) - 0.1 + minf(go.z, 0.0) and p.z < float(s.back) + 0.1 + maxf(go.z, 0.0):
				d.soft = 1.2
				if d.body != null:
					d.body.collision_layer = 0
				d.lock = 0.0
				_say(i, _away(d, r.at) * float(d.row.swing), FAST * 1.4, F.BURST, "burst")
				break


## A bullet or a blow landed here, joules.
func blow(at: Vector3, energy: float) -> void:
	if not Net.is_host():
		return
	for i: int in around(at, 3.0):
		var d := list[i]
		if d.at.distance_squared_to(at) < 9.0 and locked(i) and handle(i).distance_to(at) < 0.28:
			strike(i, at, clampf(energy / 500.0, 0.0, 2.0))
			return
