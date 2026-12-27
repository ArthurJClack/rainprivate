extends Node
## Places to hide in: wardrobes, lockers, under beds, dust sheets and laundry, dumpsters out in the street (rows in
## data/crime/hides.json). The cover button gets in, and out again. Whoever is in one isn't seen by anybody.
##
##   where they are follows from the furniture of the rooms that are there and from the props, so nothing is sent
##   to the body it is a seat like any other (src/actors/spots.gd), numbered from Spots.HIDE on
##   officers who search a place look into some of them: into the one they saw somebody get into always, into the ones close
##   to where they lost them more likely, and they hear who is out of breath
##
## docs/systems/police.md

const Interiors := preload("res://src/interiors/interiors.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Players := preload("res://src/actors/players.gd")
const Props := preload("res://src/props/props.gd")
const Body := preload("res://src/actors/body.gd")
const Spots := preload("res://src/actors/spots.gd")
const TABLE := "res://data/crime/hides.json"
const A_ROOM := 6                  # numbers a room has
const STREET := 28000              # and from here on they are props
const SHOULDER := 0.3              # m
const OFF := 0.5                   # m from its edge one stands before it

signal opened(i: int, found: bool)  # any machine: an officer looked into that one

static var _t: Dictionary = {}

var inside: Interiors
var players: Players
var props: Props = null
var police: Node = null            # host: src/police/police.gd
var count := {"checked": 0, "found": 0}
var _rows: Dictionary = {}         # number -> {kind, what, x, y, z, yaw, eye, view, outs: [Vector3, ...]}
var _in: Dictionary = {}           # room -> its numbers
var _street: Array[int] = []       # numbers of the props, in the order of places.json
var _nth: Dictionary = {}          # and the other way round


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func setup(p_inside: Interiors, p_players: Players, p_props: Props) -> void:
	inside = p_inside
	players = p_players
	props = p_props
	var kinds: Dictionary = table().street
	for i in (props.spares if props != null else 0):
		if kinds.has(props.list[i][0]) and _street.size() < 4000:
			_nth[i] = _street.size()
			_street.append(i)


func _ready() -> void:
	players.spots.hides = row
	players.spots.hide_near = near
	Net.calls.on(&"hide_open", func(_peer: int, x: Array) -> void: opened.emit(int(x[0]), bool(x[1])))
	inside.came.connect(_came)
	inside.went.connect(_went)
	for r: Rooms.Room in inside.live:
		_came(r)


func _exit_tree() -> void:
	Net.calls.off(&"hide_open")
	players.spots.hides = Callable()
	players.spots.hide_near = Callable()


# ------------------------------------------------------------------------------------------------------------ where they are
## The sides of it, as directions in its own meters.
static func _side(s: String) -> Vector3:
	return {"f": Vector3(0, 0, 1), "b": Vector3(0, 0, -1), "l": Vector3(-1, 0, 0), "r": Vector3(1, 0, 0)}[s]


## at: the middle of its foot, turn: of its front (+z). free: (Vector3) -> can one stand there?
static func _made(what: String, kind: Dictionary, at: Vector3, turn: float, free: Callable) -> Dictionary:
	var b := Basis(Vector3.UP, turn)
	var half := Vector3(float(kind.size[0]) * 0.5, 0.0, float(kind.size[1]) * 0.5)
	var outs: Array[Vector3] = []
	var face := Vector3.ZERO
	for s: String in String(kind.sides).split(""):
		var d := _side(s)
		var p := at + b * (d * (absf(d.dot(half)) + OFF))
		if bool(free.call(p)):
			outs.append(p)
			if face == Vector3.ZERO:
				face = d
	if outs.is_empty():
		return {}
	var on := at + b * (face * (absf(face.dot(half)) - 0.12))
	var out := b * face
	return {"kind": "hide", "what": what, "x": on.x, "y": at.y, "z": on.z, "yaw": atan2(-out.x, -out.z), "eye": float(kind.eye), "view": String(kind.view), "noise": kind.noise, "outs": outs}


func _came(r: Rooms.Room) -> void:
	if r.of.is_empty():
		return
	var kinds: Dictionary = table().rooms
	var n := inside.all.find(r)
	var mine: Array[int] = []
	var models: Array = (r.row.get("models", []) as Array).duplicate()
	for part: Dictionary in r.row.get("more", []):
		models.append_array(part.get("models", []))
	var solids: Array = r.row.solids
	for m: Array in models:
		if mine.size() == A_ROOM or not kinds.has(m[0]) or String(m[4]) != "furniture":
			continue
		var x := _made(String(m[0]), kinds[m[0]], Vector3(m[2][0], m[2][1], m[2][2]), float(m[3]), func(p: Vector3) -> bool: return _stands(solids, p))
		if x.is_empty():
			continue
		var at := r.spot([x.x, x.y, x.z])
		x.x = at.x
		x.y = at.y
		x.z = at.z
		x.yaw = wrapf(float(x.yaw) + r.yaw, -PI, PI)
		x.outs = (x.outs as Array).map(func(p: Vector3) -> Vector3: return r.spot([p.x, p.y + 0.03, p.z]))
		var i := Spots.HIDE + n * A_ROOM + mine.size()
		if i >= STREET:
			break
		_rows[i] = x
		mine.append(i)
	_in[r] = mine


func _went(r: Rooms.Room) -> void:
	for i: int in _in.get(r, []):
		_rows.erase(i)
	_in.erase(r)


## Room for somebody there, and a floor under them?
static func _stands(solids: Array, p: Vector3) -> bool:
	var floor_ := false
	for s: Array in solids:
		var dx := absf(float(s[1][0]) - p.x) - float(s[0][0]) * 0.5
		var dz := absf(float(s[1][2]) - p.z) - float(s[0][2]) * 0.5
		if dx > SHOULDER or dz > SHOULDER:
			continue
		var low := float(s[1][1]) - float(s[0][1]) * 0.5 - p.y
		var high := low + float(s[0][1])
		if low < 1.8 and high > 0.25:
			return false
		floor_ = floor_ or dx < 0.0 and dz < 0.0 and absf(high) < 0.1
	return floor_


## What is known of that one, {} when it isn't there (any more). src/actors/spots.gd asks.
func row(i: int) -> Dictionary:
	if i < STREET:
		return _rows.get(i, {})
	if i - STREET >= _street.size():
		return {}
	var n := _street[i - STREET]
	if props.broken(n):
		return {}
	var t := props.place(n)
	if t.basis.y.y < 0.8:              # it lies on its side
		return {}
	var kind: Dictionary = table().street[props.list[n][0]]
	return _made(String(props.list[n][0]), kind, t.origin, t.basis.get_euler().y, func(_p: Vector3) -> bool: return true)


## The one within reach of somebody who stands there, or -1.
func near(p: Vector3) -> int:
	var best := -1
	var least := 0.8
	for i in around(p, 3.0):
		for o: Vector3 in row(i).outs:
			var d := Vector2(o.x - p.x, o.z - p.z).length()
			if absf(o.y - p.y) < 0.7 and d < least:
				least = d
				best = i
	return best


## Numbers of those within that many m, on the same floor.
func around(p: Vector3, far: float) -> Array[int]:
	var out: Array[int] = []
	var r := inside.at(p)
	if r != null:
		for i: int in _in.get(r, []):
			if absf(float(_rows[i].y) - p.y) < 1.2 and Vector2(float(_rows[i].x) - p.x, float(_rows[i].z) - p.z).length() < far:
				out.append(i)
		return out
	for n: int in (props.about(p, far) if props != null else []):
		if _nth.has(n):
			var x := row(STREET + int(_nth[n]))
			if not x.is_empty() and absf(float(x.y) - p.y) < 1.5 and Vector2(float(x.x) - p.x, float(x.z) - p.z).length() < far:
				out.append(STREET + int(_nth[n]))
	return out


# --------------------------------------------------------------------------------------------------- host: officers who look
## Who is in that one, 0 = nobody.
func who(i: int) -> int:
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.hidden() and b.spot == i:
			return Players.id_of(peer)
	return 0


## o has got to where they wanted to: if that was before one of these, they open it. True: they did.
func arrived(o: Object, c: Object, at: Vector3) -> bool:
	if o.peek == 0:
		return false
	var i: int = o.peek
	o.peek = 0
	var x := row(i)
	if x.is_empty() or not (x.outs as Array).any(func(p: Vector3) -> bool: return p.distance_to(at) < 1.9):
		return false
	return _look_in(o, c, i)


## Do they look into something here? INF = no. Otherwise where to stand for that.
func next(o: Object, c: Object, at: Vector3, dice: RandomNumberGenerator) -> Vector3:
	var t: Dictionary = table().check
	var now: float = police.now()
	var ago := now - float(c.seen) if float(c.seen) >= 0.0 else INF
	for i in around(at, float(t.passes)):
		if c.hides.has(i):
			continue
		var x := row(i)
		var here := Vector3(x.x, x.y, x.z)
		var last: float = here.distance_to(c.last)
		var id := who(i)
		var sure: bool = id != 0 and c.suspects.has(id) and (last < 1.6 and ago < float(t.late) + 30.0 or _puffs(id) and here.distance_to(at) < float(t.puffing))
		var chance := float(t.any) + (float(t.near) if last < float(t.close) and ago < float(t.fresh) else 0.0) + (float(t.open) if i >= STREET else 0.0)
		if dice.randf() < chance or sure:
			c.hides[i] = true
			var to := here
			var least := INF
			for p: Vector3 in x.outs:
				if p.distance_to(at) < least:
					least = p.distance_to(at)
					to = p
			o.peek = i
			o.face = here
			return to
		c.hides[i] = false
	return Vector3.INF


func _puffs(id: int) -> bool:
	var b: Body = players.bodies.get(Players.peer_of(id))
	return b != null and (b.winded or b.stamina < 0.3)


## True: somebody was in it.
func _look_in(o: Object, c: Object, i: int) -> bool:
	count.checked += 1
	var id := who(i)
	Net.calls.send(&"hide_open", [i, id != 0])
	if id == 0:
		return false
	count.found += 1
	var b := drag_out(id, (o.body as Body).at())
	police._say([null, o], "found")
	if c.suspects.has(id):
		police._spot(c, id, b, 1.0, 1.0)
	return true


## Out of there, whether they want to or not: toward whoever that is.
func drag_out(id: int, to: Vector3) -> Body:
	var b: Body = players.bodies.get(Players.peer_of(id))
	if b == null or not b.hidden():
		return b
	b.leave_hide(to)
	b.stun = maxf(b.stun, 0.7)
	return b
