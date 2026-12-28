extends Node
## The rooms behind the front doors: there while a player is near, worked out again by src/interiors/plan.gd every time. On a
## worker thread; the result is the same on every machine, so nothing about it goes over the network. The host has them
## around every player, a client around its own. What moves in there is somebody else's: doors (src/doors/doors.gd), windows
## (props), people (src/pop/residents.gd), what gets stolen (src/interiors/burglary.gd).
##
## The host also has the keys: shops are open while somebody works there, homes are always locked. Residents get in anyway.

const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Doors := preload("res://src/doors/doors.gd")
const Residents := preload("res://src/pop/residents.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Cost := preload("res://src/core/cost.gd")
const Replay := preload("res://src/core/replay.gd")
const Life := Residents.Life
const M := Residents.M
const SHOWN := 46.0                # m from a player to the middle of the front: further than backdrop.gdshader reaches
const KEPT := 54.0
const CELL := 32.0
const EVERY := 6                   # ticks
static var LATE := int(OS.get_environment("RAINSHADOW_LATE"))      # ms: a test plays a busy machine
const AFTER := 5                   # ticks from asking for a room to having it

signal came(r: Rooms.Room)
signal went(r: Rooms.Room)

var world: Origin
var players: Players
var doors: Doors
var residents: Residents
var holdup: Holdup = null
var all: Array[Rooms.Room] = []
var handmade: Array[Rooms.Room] = []  # those of data/interiors.json: always there, only what stands in them comes and goes
var live: Dictionary = {}          # Room -> StaticBody3D
var by_door: Dictionary = {}       # number in places.json `doors` -> Room
var _grid: Dictionary = {}         # Vector2i -> [Room]
var _jobs: Dictionary = {}         # Room -> [task, {"row": ...}, tick it is due]


func setup(p_world: Origin, p_players: Players, p_doors: Doors, p_residents: Residents, rooms: Array[Rooms.Room]) -> void:
	Plan.prepare()
	world = p_world
	players = p_players
	doors = p_doors
	residents = p_residents
	for r in rooms:
		if r.kind != "plan":
			handmade.append(r)
			continue
		all.append(r)
		by_door[r.door] = r
		doors.fronts[r.leaf] = r
		for i in r.doors.slice(1):
			doors.inner[i] = true
		_put(r, r.at)
		if not r.back.is_empty():
			_put(r, r.spot([float(r.back[0]), float(r.back[2])]))


func _put(r: Rooms.Room, p: Vector3) -> void:
	var here: Array = _grid.get_or_add(Vector2i((Vector2(p.x, p.z) / CELL).floor()), [])
	if not here.has(r):
		here.append(r)


func _ready() -> void:
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Clock.tick.disconnect(_tick)
	for r: Rooms.Room in _jobs:
		WorkerThreadPool.wait_for_task_completion(int(_jobs[r][0]))
	_jobs.clear()
	for r: Rooms.Room in live:
		(live[r] as Node).queue_free()


## The room somebody stands in, or null.
func at(p: Vector3) -> Rooms.Room:
	for r: Rooms.Room in live:
		if r.holds(p):
			return r
	return null


func near(p: Vector3, far: float) -> Array[Rooms.Room]:
	var out: Array[Rooms.Room] = []
	var a := Vector2i((Vector2(p.x - far, p.z - far) / CELL).floor())
	var b := Vector2i((Vector2(p.x + far, p.z + far) / CELL).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for r: Rooms.Room in _grid.get(Vector2i(x, y), []):
				if r.off(p) < far and not out.has(r):
					out.append(r)
	return out


func _tick(_dt: float) -> void:
	var t0 := Cost.begin()
	_finish()
	if Clock.tick_count % EVERY == 0:
		_stream()
		if Net.is_host():
			_let_through()
	if Net.is_host() and Clock.tick_count % 30 == 7:
		for r: Rooms.Room in live:
			_lock(r)
	Cost.end(&"interiors", t0)


func _stream() -> void:
	var eyes: Array[Vector3] = []
	for peer: int in players.bodies:
		if Net.is_host() or peer == Net.my_peer():
			eyes.append((players.bodies[peer] as Body).at())
	for e in eyes:
		for r in near(e, SHOWN):
			if not live.has(r) and not _jobs.has(r):
				if residents != null and Net.is_host():
					residents.expect(r.door)
				var box := {}
				var of := r.of
				_jobs[r] = [WorkerThreadPool.add_task(func() -> void: box.row = _made(of), false, "rooms"), box, Clock.tick_count + AFTER]
	var far: Array = live.keys().filter(func(r: Rooms.Room) -> bool: return eyes.all(func(e: Vector3) -> bool: return r.off(e) > KEPT))
	for n in ceili(far.size() / 4.0):  # there is no hurry
		_drop(far[n])


static func _made(of: Dictionary) -> Dictionary:
	if LATE > 0:
		OS.delay_msec(LATE)
	return Plan.make(of)


## One a tick at most: the colliders have to be made here. When one arrives is counted in ticks, not in how busy the
## machine is, or a replay has its shopkeepers at work at another moment than the recording. In a game that isn't strict
## one that isn't finished by then still comes later: that beats a hitch.
func _finish() -> void:
	var n := 0
	for r: Rooms.Room in _jobs.keys():
		if n == 1 or Clock.tick_count < int(_jobs[r][2]):
			return                     # those behind it were asked for later
		if Replay.strict or WorkerThreadPool.is_task_completed(int(_jobs[r][0])):
			WorkerThreadPool.wait_for_task_completion(int(_jobs[r][0]))
			_add(r, _jobs[r][1].row)
			_jobs.erase(r)
			n += 1


func _add(r: Rooms.Room, row: Dictionary) -> void:
	r.row = row
	r.ready = true
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, r.yaw), world.from_world(r.at.x, r.at.y, r.at.z))
	var walls := _body(root, "drywall")
	var stuff := _body(root, "wood")
	for i in (row.solids as Array).size():
		var s: Array = row.solids[i]
		var box := BoxShape3D.new()
		box.size = Vector3(s[0][0], s[0][1], s[0][2])
		var b := walls if minf(box.size.x, minf(box.size.y, box.size.z)) < 0.13 else stuff
		var o := b.create_shape_owner(b)       # no nodes: there are hundreds of them, and that takes half as long
		b.shape_owner_set_transform(o, Transform3D(Basis(), Vector3(s[1][0], s[1][1], s[1][2])))
		b.shape_owner_add_shape(o, box)
	world.add_child(root)
	live[r] = root
	if residents != null:
		if Net.is_host():
			residents.let_in(r.door, r)
		else:
			residents.rooms[r.door] = r
	if holdup != null:
		holdup.streamed(r, true)
	for i in r.doors:                  # to the basement next door: from one side it just opens
		if doors.list[i].kind == "cellar_door":
			doors.knobs[i] = _knob(r, doors.list[i].at)
	came.emit(r)
	if Net.is_host():
		_lock(r)


func _body(root: Node3D, of: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.set_meta(&"material", of)
	root.add_child(b)
	return b


## From which side the door in its tunnel opens without a key: 1 = where the door's z points. At most one on each side of a house.
static func _knob(r: Rooms.Room, at_: Vector3) -> float:
	if r.spot_of(at_).z > 0.0:         # out under the street: the drain
		return float(r.of.drain.knob)
	for l: Dictionary in r.of.get("links", []):
		if l.door and float(l.x) * r.spot_of(at_).x > 0.0:
			return float(l.knob)
	return 1.0


func _drop(r: Rooms.Room) -> void:
	for i in r.doors:
		if doors.list[i].kind == "cellar_door":
			doors.knobs.erase(i)
	went.emit(r)
	if holdup != null:
		holdup.streamed(r, false)
	if residents != null:
		if Net.is_host():
			residents.shut_out(r.door)
		else:
			residents.rooms.erase(r.door)
	(live[r] as Node).queue_free()
	live.erase(r)
	r.ready = false
	r.row = Rooms.blank(r)


## Is somebody there to sell something? Homes: never open to strangers.
func is_open(r: Rooms.Room) -> bool:
	return String(r.of.use) != "apartments" and residents != null and residents.open.has(r.door)


## Are the lamps on in there? Shops: while they are open, bars and hotels a little longer than that. Homes: in the evening and
## early in the morning, not in every one.
func lit(r: Rooms.Room) -> bool:
	if String(r.of.use) != "apartments":
		return residents == null or residents.open.has(r.door) or String(r.of.use) == "hotel"
	var h := fposmod(Clock.game_s / 3600.0 - float(int(r.of.seed) % 17) * 0.12, 24.0)
	return h > 15.5 and h < 22.8 or h > 6.0 and h < 8.5 and int(r.of.seed) % 3 > 0


func _lock(r: Rooms.Room) -> void:
	doors.turn_key(r.leaf, not is_open(r))
	if r.of.has("links") or r.of.has("drain"):
		for i in r.doors:              # that one falls into its lock again
			var d := doors.list[i]
			if d.kind == "cellar_door" and absf(d.angle) < 0.02 and d.goal == 0.0:
				doors.turn_key(i, true)


## Residents have no bodies to push a door with, but they have keys.
func _let_through() -> void:
	if residents == null:
		return
	for l: Life in residents.close.values():
		if l.mode != M.WALK or l.tier != Residents.Tier.REAL or l.i >= l.pts.size() - 1:
			continue
		for n: int in doors.around(l.at, 2.0):
			var d := doors.list[n]
			if d.goal != 0.0 or absf(d.at.y - l.at.y) > 1.0:
				continue
			var turn := Basis(Vector3.UP, d.yaw)
			var from := (l.at - d.at) * turn
			if absf(from.z) > 1.5 or absf(from.x - 0.57) > 1.6:
				continue
			for k in range(l.i + 1, mini(l.i + 3, l.pts.size())):
				var to := (l.pts[k] - d.at) * turn
				if signf(to.z) != signf(from.z) and absf(to.z) > 0.05:
					var x := lerpf(from.x, to.x, from.z / (from.z - to.z))
					if x > -0.3 and x < 1.44:
						doors.let(n, l.at)
					break
