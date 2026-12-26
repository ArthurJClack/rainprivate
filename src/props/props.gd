extends Node
## Everything in the street that moves or breaks: data/props.json says what a thing is, the baked map's places.json where
## it stands. A thing nobody touched is only a row in that list. What was moved or broken is in `moved`, which the host
## saves and shares. Bodies exist only around players.
##
## The host's word counts, but nobody waits for it: whoever walks, drives or shoots into something moves it on their own
## machine at once, and what they see runs over into the host's version when they leave it alone.
##
## Parts that came off cars share Game.props too, with much higher numbers: src/vehicles/scrap.gd.
##
## A thing's number is its place in the list, +1 on the network and in Body.holds (0 = nothing).

const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Afloat := preload("res://src/world/afloat.gd")
const Ties := preload("res://src/props/ties.gd")
const Cost := preload("res://src/core/cost.gd")
const Bend := preload("res://src/props/bend.gd")
const Poles := preload("res://src/props/poles.gd")
const TABLE := "res://data/props.json"
const LAYER := 32
const NEAR := 34.0                 # m around a player where things have bodies
const FAR := 52.0                  # past this they lose them again
const CELL := 16.0
const AWAKE := 180                 # more than this and the first ones to move are told to lie still
const A_STEP := 14                 # bodies made in one step
const EXTRA := 7                   # bytes others get: turn, flags. A bent post has Bend.SIZE more
const OWN := 0.7                   # s after our own touch before the host's version takes over
const GUESS := 1.2                 # s a client believes something broke without hearing so
const PUT_BACK := 1200.0           # s until something is put back where it belongs, once nobody is close
const BLOW := 130.0                # J of a fist or a bat
const G := 9.8
const LIFT := {"wood": 1.9, "drywall": 2.0}      # how much the water carries of it, against its weight, where the row has no `floats`

enum F { BROKEN = 1, LOOSE = 2, JET = 4, SPILT = 8, AWAY = 16, DARK = 32 }      # AWAY: one of the spares, and nowhere right now. DARK: a lamp that was shot out

signal knocked(i: int, strong: float, at: Vector3)     # m/s it changed speed by; at: world
signal broke(i: int, at: Vector3, vel: Vector3)
signal spilt(i: int, at: Vector3)
signal changed(i: int)                                 # there or gone, whole or broken: worth drawing at once
signal darkened(i: int, at: Vector3)                    # the glass of a lamp comes down
signal struck(i: int, at: Vector3, energy: float)      # a bullet or a blow, J

class Live:
	var i := 0
	var row: Dictionary
	var body: RigidBody3D
	var was := Vector3.ZERO        # its speed a step ago
	var quiet := 0                 # steps its speed changes because of us, not of a blow
	var own := 0.0                 # client: s left of believing our own version
	var soft := 0.0                # s left of people passing through it
	var holder := 0                # who carries it
	var half := 0.4                # m from the middle to the side, roughly
	var mid := 0.4                 # m from the ground to the middle
	var woke := 0                  # step
	var still := true
	var lift := 0.35               # over 1: it floats
	var bent := PackedByteArray()  # posts: src/props/bend.gd
	var thick := 0.1               # m, half a post
	var tall := 1.0                # m
	var apart: Dictionary = {}     # cars it holds up without touching them: src/props/poles.gd

static var rows: Dictionary = {}
static var kinds: Array = []

var world: Origin
var players: Players
var cars: Cars
var list: Array = []               # what places.json says: [kind, x, y, z, yaw, ...]
var home: Array[Transform3D] = []  # world
var moved: Dictionary = {}         # number -> [at, turn, flags, s since], and its bend if it has one
var live: Dictionary = {}          # number -> Live
var stirring: Dictionary = {}      # numbers of what is on the move
var spares := 0                    # numbers from here on don't stand anywhere by themselves: src/smuggling/loads.gd
var pool := 0                      # and from here on they are what traffic has in its beds: src/traffic/hauls.gd
var _grid: Dictionary = {}         # Vector2i -> [numbers]
var _cell: PackedVector2Array      # which of those each one is in
var _guess: Dictionary = {}        # client: number -> [s left, what it was]
var heavy: Dictionary = {}         # number -> kg on top of its own: what is in a bag. src/items/bags.gd
var lob := Callable()              # (number, body, m/s) -> how to throw it so that it gets there, or INF: src/items/bags.gd
var let_by: Dictionary = {}        # number -> [who threw or dropped it last, step]
var _held: Dictionary = {}         # number -> who carried it last step
var ties := Ties.new()             # what is strapped down on a car: no body, and it is where that car is
var poles := Poles.new()           # what bends before it breaks
var _step := 0
var _age := 0.0


static func prepare() -> void:
	if not rows.is_empty():
		return
	rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	rows.erase("_schema")
	kinds = rows.keys()


func setup(p_world: Origin, p_players: Players, p_cars: Cars, places: Array, more: Array = [], cargo: Array = []) -> void:
	prepare()
	world = p_world
	players = p_players
	cars = p_cars
	for p: Array in places:
		if rows.has(p[0]):
			_put_in(p)
	spares = list.size()
	for p: Array in more:
		_put_in(p)
	pool = list.size()
	for p: Array in cargo:
		_put_in(p)
	if Net.is_host() and Game.state != null and int(Game.state.props.get("of", 0)) == list.size():
		moved = Game.state.props.moved
		for i: int in moved:
			_sort_in(i, moved[i][0])


## One more thing in the list, at the end.
func _put_in(p: Array) -> int:
	var i := list.size()
	list.append(p)
	home.append(Transform3D(Basis(Vector3.UP, float(p[4])), Vector3(float(p[1]), float(p[2]), float(p[3]))))
	_cell.append(Vector2.INF)
	_sort_in(i, home[i].origin)
	return i


func _ready() -> void:
	process_physics_priority = -6      # after the bodies and the cars' rules, before the physics
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).loose = self)
	for b: Body in players.bodies.values():
		b.loose = self
	ties.setup(self)
	poles.setup(self)
	Clock.tick.connect(_share)
	if Net.is_host():
		if Game.state != null:
			Game.state.props.merge({"of": list.size(), "moved": moved}, true)
		for i: int in moved:
			_tell(i, Vector3.ZERO)
	else:
		Game.props.vanished.connect(_forget)


func _exit_tree() -> void:
	if Net.is_host():
		for l: Live in live.values():
			if l.holder != 0 or not l.still:
				_keep(l)
		for id: int in Game.props.ids():
			Game.props.drop(id)
	ties.close()
	for l: Live in live.values():
		l.body.queue_free()
	live.clear()


func row_of(i: int) -> Dictionary:
	return rows[list[i][0]]


func _sort_in(i: int, at: Vector3) -> void:
	var c := Vector2(floorf(at.x / CELL), floorf(at.z / CELL))
	if c == _cell[i]:
		return
	if _grid.has(_cell[i]):
		(_grid[_cell[i]] as Array).erase(i)
	_cell[i] = c
	(_grid.get_or_add(c, []) as Array).append(i)


## Numbers of everything that could be within `r` m of here.
func about(at: Vector3, r: float) -> Array:
	var out: Array = []
	for x in range(floori((at.x - r) / CELL), floori((at.x + r) / CELL) + 1):
		for z in range(floori((at.z - r) / CELL), floori((at.z + r) / CELL) + 1):
			out.append_array(_grid.get(Vector2(x, z), []))
	return out


# ------------------------------------------------------------------------------------------------------- where things are
func flags(i: int) -> int:
	var gone := F.AWAY if i >= spares else 0
	if Net.is_host():
		return int(moved[i][2]) if moved.has(i) else gone
	var f := int(_guess[i][1]) if _guess.has(i) else 0
	if gone != 0 and not Game.props.has(i + 1):
		return f | gone
	return f | (Game.props.extra(i + 1)[6] if Game.props.has(i + 1) else 0)


func broken(i: int) -> bool:
	return flags(i) & (F.BROKEN | F.AWAY) != 0


## One of the spares comes into the world, or into somebody's hands. Host.
func lay(i: int, at: Vector3, yaw: float, holder: Body = null) -> void:
	if live.has(i):
		_drop(i)
	moved[i] = [at, Quaternion(Vector3.UP, yaw), 0, 0.0]
	_sort_in(i, at)
	_tell(i, Vector3.ZERO)
	if holder != null:
		_make(i)
		holder.holds = i + 1
	changed.emit(i)


## And out of it again. A client believes it at once for a moment.
func take_away(i: int) -> void:
	if live.has(i):
		var l: Live = live[i]
		if l.holder != 0:
			_held.erase(i)
			_out_of_hands(i, l.holder)
		_drop(i)
	if not Net.is_host():
		_guess[i] = [GUESS, F.AWAY]
		changed.emit(i)
		return
	moved.erase(i)
	Game.props.drop(i + 1)
	_sort_in(i, home[i].origin)


## Host: where it belongs again, as good as new.
func put_back(i: int) -> void:
	if live.has(i):
		_drop(i)
	moved.erase(i)
	Game.props.drop(i + 1)
	_sort_in(i, home[i].origin)


func _out_of_hands(i: int, peer: int) -> void:
	var b: Body = players.bodies.get(peer)
	if b != null and b.holds == i + 1:
		b.holds = 0
	if b != null and b.slung == i + 1:
		b.slung = 0


## World. As this machine knows it: its own body if it has one, else the last word.
func place(i: int) -> Transform3D:
	if live.has(i):
		var b := (live[i] as Live).body
		return Transform3D(b.basis, b.position + Vector3(world.offset_x, 0, world.offset_z))
	return _word(i)


func _word(i: int) -> Transform3D:
	return ties.place(i) if ties.on.has(i) else _last(i)


func _last(i: int) -> Transform3D:
	if Net.is_host():
		return Transform3D(Basis(moved[i][1] as Quaternion), moved[i][0]) if moved.has(i) else home[i]
	if not Game.props.has(i + 1):
		return home[i]
	var p := Game.props.position(i + 1, players.view_tick())
	return Transform3D(Basis(_turned(Game.props.extra(i + 1))), Vector3(p[0], p[1], p[2]))


static func _turned(x: PackedByteArray) -> Quaternion:
	var v := Vector3(x.decode_s16(0), x.decode_s16(2), x.decode_s16(4)) / 32767.0
	return Quaternion(v.x, v.y, v.z, sqrt(maxf(1.0 - v.length_squared(), 0.0))).normalized()


## The bend of a post, empty while it is straight.
func bent(i: int) -> PackedByteArray:
	return (live[i] as Live).bent if live.has(i) else _word_bent(i)


func _word_bent(i: int) -> PackedByteArray:
	if Net.is_host():
		return moved[i][4] if moved.has(i) and (moved[i] as Array).size() > 4 else PackedByteArray()
	if not Game.props.has(i + 1):
		return PackedByteArray()
	var x := Game.props.extra(i + 1)
	return x.slice(EXTRA) if x.size() == EXTRA + Bend.SIZE else PackedByteArray()


## rad that what is up on a post leans from the bend alone. Lying about is another matter: flags() has LOOSE.
func lean(i: int) -> float:
	return Bend.lean(bent(i))


## World: where the point p of a thing (its own space, as its row has it) is now, and how it is turned there: on a bent or
## swinging post too. Standing straight this is place(i) moved to p.
func spot(i: int, p: Vector3) -> Transform3D:
	var at := place(i)
	var l := poles.line(i) if rows[list[i][0]].has("bend") else null
	return at * (Transform3D(Basis(), p) if l == null else Bend.spot(l, p))


## A post gets this shape. Whoever stands near sees it at once; the host's word counts in the end.
func bend_to(l: Live, b: PackedByteArray) -> void:
	l.bent = b
	l.own = OWN
	if Net.is_host():
		var at := _word(l.i)
		var had: Array = moved.get(l.i, [at.origin, at.basis.get_rotation_quaternion(), 0, 0.0])
		had.resize(5)
		had[3] = 0.0
		had[4] = b
		moved[l.i] = had


## And that is how it stays.
func settled(l: Live) -> void:
	_reshape(l)
	if Net.is_host():
		_tell(l.i, Vector3.ZERO)
	changed.emit(l.i)


func _reshape(l: Live) -> void:
	for c: Node in l.body.get_children():
		l.body.remove_child(c)
		c.free()
	_shapes(l)


## Client: the host put it back, or it is too far away to matter.
func _forget(id: int) -> void:
	var i := id - 1
	if i < 0 or i >= list.size():
		return
	if live.has(i) and (live[i] as Live).own <= 0.0:
		_drop(i)
	if not live.has(i) and not ties.on.has(i):
		_sort_in(i, home[i].origin)


# --------------------------------------------------------------------------------------------------------------- a step
func _physics_process(dt: float) -> void:
	var t0 := Cost.begin()
	_step += 1
	_age += dt
	if _step % 6 == 0:
		_around()
	_carry()
	for peer: int in players.bodies:
		if Net.is_host() or peer == Net.my_peer():
			walked_into(players.bodies[peer])
	if cars != null:
		for r: Cars.Row in cars.near_:
			_driven_into(r, dt)
	stirring.clear()
	ties.step(dt)
	poles.step(dt)
	var up := 0
	for i: int in live.keys():
		var l: Live = live[i]
		if Net.is_host() or l.own > 0.0:
			up += int(_own(l, dt))
		else:
			_follow(l, dt)
	if up > AWAKE:
		_calm(up - AWAKE)
	if Net.is_host():
		if _age > 1.0:
			_grow_old(_age)
			_age = 0.0
	else:
		for i: int in _guess.keys():
			_guess[i][0] = float(_guess[i][0]) - dt
			if float(_guess[i][0]) <= 0.0:
				_guess.erase(i)
	_jets()
	Cost.end(&"props", t0)


## Bodies for what is near somebody, none for what isn't.
func _around() -> void:
	var eyes: Array[Vector3] = []
	for peer: int in players.bodies:
		if Net.is_host() or peer == Net.my_peer():
			var b: Body = players.bodies[peer]
			var v := b.velocity * Vector3(1, 0, 1)
			eyes.append(b.at())
			if v.length() > 9.0:       # driving: what comes up
				eyes.append(b.at() + v * 0.9)
				eyes.append(b.at() + v * 1.8)
	for i: int in live.keys():
		var l: Live = live[i]
		if l.holder != 0 or not l.still:
			continue
		var at := place(i).origin
		var near := false
		for e: Vector3 in eyes:
			near = near or Vector2(e.x - at.x, e.z - at.z).length() < FAR
		if not near:
			_drop(i)
	if not Net.is_host():              # what the host moved isn't where it was built
		for id: int in Game.props.ids():
			if id > 0 and id <= list.size() and not live.has(id - 1):
				_sort_in(id - 1, _word(id - 1).origin)
	var n := 0
	for e: Vector3 in eyes:
		for i: int in about(e, NEAR):
			if live.has(i) or broken(i) or ties.on.has(i):
				continue
			var at := _word(i).origin
			if Vector2(e.x - at.x, e.z - at.z).length() > NEAR or players.solids != null and not players.solids.ready_at(at.x, at.z):
				continue
			_make(i)
			n += 1
			if n >= A_STEP:
				return


func _make(i: int) -> Live:
	var l := Live.new()
	l.i = i
	l.row = row_of(i)
	var b := RigidBody3D.new()
	l.body = b
	b.mass = weight(i + 1)
	b.set_meta(&"material", String(l.row.of))
	b.set_meta(&"prop", i)
	b.physics_material_override = _stuff()
	b.angular_damp = 0.5
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	l.bent = _word_bent(i)
	_shapes(l)
	for key: String in ["box", "box2", "box3"]:
		if l.row.has(key):
			var size := _vec(l.row[key][0])
			if key != "box" and _vec(l.row[key][1]).y > 3.0:
				continue               # over everybody's head
			l.half = maxf(l.half if key != "box" else 0.0, minf(maxf(size.x, size.z) * 0.5, 0.9))
			l.mid = _vec(l.row[key][1]).y if key == "box" else l.mid
	if l.row.has("round"):
		l.half = float(l.row.round[0])
		l.mid = float(l.row.round[1]) * 0.5
	l.tall = l.mid * 2.0
	l.thick = l.half
	if l.row.has("box"):
		l.thick = minf(float(l.row.box[0][0]), float(l.row.box[0][2])) * 0.5
	var at := _word(i)
	b.transform = Transform3D(at.basis, world.from_world(at.origin.x, at.origin.y, at.origin.z))
	b.freeze = _bolted(l) or not Net.is_host()
	b.sleeping = not (moved.has(i) and Afloat.maybe(at.origin.y))
	l.still = b.sleeping
	l.lift = float(l.row.get("floats", LIFT.get(String(l.row.of), 0.35))) * sqrt(float(l.row.mass) / b.mass)      # the fuller, the deeper
	live[i] = l
	_layers(l)
	world.add_child(b)
	b.reset_physics_interpolation()
	return l


## What of it can be bumped into. The main box of a bent post is a few pieces along it.
func _shapes(l: Live) -> void:
	for key: String in ["box", "box2", "box3"]:
		if not l.row.has(key):
			continue
		var size := _vec(l.row[key][0])
		var mid := _vec(l.row[key][1])
		var parts: Array = [[size, Transform3D(Basis(), mid)]]
		if key == "box" and l.bent.size() == Bend.SIZE:
			parts = Bend.boxes(Bend.line(l.bent), size, mid)
		for p: Array in parts:
			var box := BoxShape3D.new()
			box.size = p[0]
			_shape(l.body, box, p[1])
	if l.row.has("round"):
		var c := CylinderShape3D.new()
		c.radius = float(l.row.round[0])
		c.height = float(l.row.round[1])
		_shape(l.body, c, Transform3D(Basis(), Vector3(0, c.height * 0.5, 0)))


static var _mat: PhysicsMaterial

static func _stuff() -> PhysicsMaterial:
	if _mat == null:
		_mat = PhysicsMaterial.new()
		_mat.friction = 0.65
		_mat.bounce = 0.12
	return _mat


static func _shape(b: RigidBody3D, s: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.transform = at
	b.add_child(c)


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _drop(i: int) -> void:
	(live[i] as Live).body.queue_free()
	live.erase(i)
	poles.forget(i)


## Held by its bolts?
func _bolted(l: Live) -> bool:
	return float(l.row.hold) > 0.0 and flags(l.i) & F.LOOSE == 0


## Standing still it is part of the street for people, cameras and tires. Rolling about it isn't, so nobody gets stuck.
func _layers(l: Live) -> void:
	var solid := bool(l.row.stops) and l.still and l.soft <= 0.0
	l.body.collision_layer = 0 if l.holder != 0 else LAYER | int(solid)
	l.body.collision_mask = 0 if l.holder != 0 else 1 | 16 | LAYER


## One that this machine works out. True while it moves.
func _own(l: Live, dt: float) -> bool:
	var b := l.body
	l.own = maxf(l.own - dt, 0.0)
	l.soft = maxf(l.soft - dt, 0.0)
	if l.holder != 0:
		stirring[l.i] = true
		return false
	if b.freeze and not _bolted(l):
		b.freeze = false
		b.sleeping = l.still
	if b.freeze or b.sleeping:
		if not l.still:
			l.still = true
			_layers(l)
			_keep(l)
		elif l.soft <= 0.0 and bool(l.row.stops) and b.collision_layer == LAYER:
			_layers(l)
		l.was = Vector3.ZERO
		return false
	var v := b.linear_velocity
	if l.still:
		l.still = false
		l.woke = _step
		_layers(l)
	stirring[l.i] = true
	var at := place(l.i)
	_sort_in(l.i, at.origin)
	if Afloat.maybe(at.origin.y):
		Afloat.push(b, world.offset_x, world.offset_z, Vector3(0, l.mid, 0), maxf(l.mid, 0.08), l.lift, dt)
	# A blow is a change of speed that nothing else explains.
	var dv := (v - l.was + Vector3.UP * G * dt).length()
	l.was = v
	if l.quiet > 0:
		l.quiet -= 1
	elif dv > 1.1:
		_struck(l, 0.5 * b.mass * dv * dv, dv, at)
	if at.origin.y < -9.0:             # to the bottom of the bay
		_mark(l.i, F.BROKEN, at, v)
		_drop(l.i)
		return false
	if Net.is_host():
		_keep(l)
	return true


func _struck(l: Live, energy: float, dv: float, at: Transform3D) -> void:
	var mid := at * Vector3(0, l.mid, 0)
	knocked.emit(l.i, dv, mid)
	if l.row.has("spill") and dv > 3.5 and flags(l.i) & F.SPILT == 0:
		_mark(l.i, F.SPILT, at, Vector3.ZERO)
		spilt.emit(l.i, mid)
	if float(l.row.break) > 0.0 and energy > float(l.row.break):
		smash(l.i, l.was)


## Host: what it is now, for the save and for everyone.
func _keep(l: Live) -> void:
	if not Net.is_host():
		return
	var at := place(l.i)
	if not moved.has(l.i) and at.origin.distance_to(home[l.i].origin) < 0.06 and at.basis.get_rotation_quaternion().angle_to(home[l.i].basis.get_rotation_quaternion()) < 0.08:
		return                         # only settling
	var had: Array = moved.get(l.i, [at.origin, at.basis.get_rotation_quaternion(), 0, 0.0])
	had[0] = at.origin
	had[1] = at.basis.get_rotation_quaternion()
	had[3] = 0.0
	moved[l.i] = had
	if l.still and l.holder == 0:
		_tell(l.i, Vector3.ZERO)


func _mark(i: int, flag: int, at: Transform3D, _vel: Vector3) -> void:
	if not Net.is_host():
		var g: Array = _guess.get(i, [0.0, 0])
		_guess[i] = [GUESS, int(g[1]) | flag]
		changed.emit(i)
		return
	var had: Array = moved.get(i, [at.origin, at.basis.get_rotation_quaternion(), 0, 0.0])
	had[2] = int(had[2]) | flag
	had[3] = 0.0
	moved[i] = had
	_tell(i, Vector3.ZERO)
	changed.emit(i)


## Torn off its bolts. v: how fast by what, world: a post gets a kink from it.
func loosen(i: int, v: Vector3 = Vector3.ZERO) -> void:
	var l: Live = live.get(i)
	if l == null or not _bolted(l):
		return
	var snaps: bool = Poles.can(l.row) and l.row.bend.has("snaps")
	if snaps:
		poles.broken_off(l)
	elif Poles.can(l.row):
		if Bend.foot(l.bent) < 0.25:
			var kink := poles.kinked(l, v)
			if kink != l.bent:
				bend_to(l, kink)
				_reshape(l)
	poles.touches.erase(i)
	_mark(i, F.LOOSE | (F.JET if l.row.has("jet") else 0), place(i), Vector3.ZERO)
	_touch(l)
	if snaps:
		poles.fell(l, v)
	knocked.emit(i, 6.0, place(i) * Vector3(0, l.mid, 0))


## The light of a street lamp goes out for good, the rest of it stays. at: world, where the glass is.
func darken(i: int, at: Vector3) -> void:
	_mark(i, F.DARK, place(i), Vector3.ZERO)
	darkened.emit(i, at)


## In pieces, whatever it takes.
func smash(i: int, vel: Vector3) -> void:
	if broken(i):
		return
	var at := place(i)
	_mark(i, F.BROKEN, at, vel)
	if live.has(i):
		var l: Live = live[i]
		if l.holder != 0:
			_out_of_hands(i, l.holder)
		at.origin = at * Vector3(0, l.mid, 0)
		_drop(i)
	broke.emit(i, at.origin, vel)


## We do something to it: our version counts for a while.
## Steps since step n, as let_by has them.
func since(n: int) -> int:
	return _step - n


func _touch(l: Live) -> void:
	l.own = OWN
	if l.body.freeze and not _bolted(l) and l.holder == 0:
		l.body.freeze = false
	l.body.sleeping = false


# ------------------------------------------------------------------------------------------------------ what moves them
## People push what is loose out of their way.
func walked_into(b: Body) -> void:
	if not b.mode in [Body.Mode.GROUND, Body.Mode.AIR, Body.Mode.DOWN, Body.Mode.REEL]:
		return
	var v := b.wants if not b.mode in [Body.Mode.DOWN, Body.Mode.REEL] else b.velocity * Vector3(1, 0, 1)
	var speed := v.length()
	if speed < 0.5:
		return
	var at := b.at()
	var wide := 0.95 if b.mode == Body.Mode.DOWN else 0.42      # arms and legs go everywhere
	for i: int in about(at, 1.0 + wide):
		var l: Live = live.get(i)
		if l == null or l.holder != 0 or float(l.row.mass) > 60.0 or _bolted(l):
			continue
		var p := place(i) * Vector3(0, l.mid, 0)
		var to := (p - at) * Vector3(1, 0, 1)
		var gap := to.length() - l.half
		if gap > wide or absf(p.y - at.y - 0.5) > 1.0 or to.dot(v) <= 0.0:
			continue
		var out := (to.normalized() + v / speed).normalized()
		var k := clampf(1.15 - float(l.row.mass) / 90.0, 0.4, 1.1) * (1.0 - clampf((gap - 0.42) / 0.53, 0.0, 1.0) * 0.6)
		_touch(l)
		var now := l.body.linear_velocity
		var lack := speed * k - now.dot(out)
		if lack > 0.0:
			l.soft = 0.6
			l.quiet = 2
			# At the feet, so a tall thing tips the way it would.
			l.body.apply_impulse(out * lack * l.body.mass, Vector3(0, minf(l.mid * 0.4, 0.35), 0))
			if lack > 2.0:
				knocked.emit(i, lack * 0.5, p)


## Cars. Everything is decided just before they touch: what gives way must have given way by then, or it is a wall.
func _driven_into(r: Cars.Row, dt: float) -> void:
	var v := r.vel.length()
	if v < 0.05 or r.car == null:
		return
	var s: Dictionary = Models.row(r.model).shape
	var ahead := r.vel * dt * 2.5
	var back := r.xf().affine_inverse()
	var go := back.basis * ahead
	for i: int in about(r.at + ahead, 5.0):
		var l: Live = live.get(i)
		if l == null:
			continue
		var post := Poles.can(l.row) and _bolted(l)
		if v < 1.2 and not post:
			continue
		var p := back * (place(i) * Vector3(0, minf(l.mid, 0.6), 0))
		if post and (0.5 * r.car.mass * v * v < float(l.row.hold) * 1000.0 or poles.touches.has(i) or Bend.foot(l.bent) > Poles.DARK):
			var lies := 1.2 + sin(Bend.lean(l.bent)) * minf(l.tall, 3.0)      # some of it is here before its foot is
			if absf(p.x) < float(s.width) * 0.5 + lies and p.z > float(s.nose) - lies and p.z < float(s.back) + lies:
				poles.lean_on(l, r, dt)
			continue
		var w := l.half
		if absf(p.x) > float(s.width) * 0.5 + w + 0.05 + absf(go.x) or p.z < float(s.nose) - w - 0.05 + minf(go.z, 0.0) or p.z > float(s.back) + w + 0.05 + maxf(go.z, 0.0) or absf(p.y) > 1.6:
			continue
		if r.vel.dot((r.xf() * Vector3(p.x, 0, p.z)) - r.at) <= 0.0:
			continue
		var energy := 0.5 * r.car.mass * v * v
		var row := l.row
		if float(row.break) > 0.0 and 0.5 * minf(float(row.mass), 200.0) * v * v > float(row.break):
			smash(i, r.vel * 0.7)
			continue
		if _bolted(l):
			if energy < float(row.hold) * 1000.0:
				continue
			if post and l.row.bend.has("snaps"):      # it falls over the car, not in front of it
				if not l.apart.has(r.id):
					l.apart[r.id] = true
					l.body.add_collision_exception_with(r.car)
			elif l.apart.erase(r.id):
				l.body.remove_collision_exception_with(r.car)
			if post:
				poles.snap(l, r)
			loosen(i, r.vel)
		_touch(l)
		if l.soft <= 0.0:
			l.soft = 0.5
			_layers(l)
		l.soft = 0.5


## A bullet or a blow landed here: joules, and the push in N s.
func blow(at: Vector3, push: Vector3, energy: float) -> void:
	for i: int in about(at, 2.5):
		var l: Live = live.get(i)
		if l == null or l.holder != 0:
			continue
		var p := l.body.transform.affine_inverse() * world.from_world(at.x, at.y, at.z)
		if not _inside(l, p, 0.06):
			continue
		struck.emit(i, at, energy)
		if float(l.row.break) > 0.0 and energy > float(l.row.break):
			smash(i, push / float(l.row.mass))
		elif not _bolted(l):
			_touch(l)
			l.quiet = 2
			l.body.apply_impulse(push, l.body.basis * p)
		elif Poles.can(l.row):
			poles.nudge(l, push, false)
		elif l.row.has("fixed"):
			knocked.emit(i, 1.5, at)
		return


## Host: a push from no particular point, like the air of a bang. push: N s.
func shove(i: int, push: Vector3) -> void:
	var l: Live = live.get(i)
	if l == null or l.holder != 0:
		return
	if _bolted(l):
		if Poles.can(l.row) and push.length_squared() / (2.0 * float(l.row.mass)) < float(l.row.hold) * 150.0:
			poles.nudge(l, push, true)
		else:
			loosen(i, push / float(l.row.mass))
		return
	_touch(l)
	l.quiet = 2
	l.body.apply_impulse(push, Vector3(0.05, 0.1, 0))


static func _inside(l: Live, p: Vector3, more: float) -> bool:
	for c: Node in l.body.get_children():
		var s := (c as CollisionShape3D).shape
		var q := ((c as CollisionShape3D).transform.affine_inverse() * p).abs()
		var h := (s as BoxShape3D).size * 0.5 if s is BoxShape3D else Vector3((s as CylinderShape3D).radius, (s as CylinderShape3D).height * 0.5, (s as CylinderShape3D).radius)
		if q.x < h.x + more and q.y < h.y + more and q.z < h.z + more:
			return true
	return false


## Water from the mains throws up whatever is over it, cars too.
func _jets() -> void:
	if _step % 2 != 0:
		return
	for i: int in moved if Net.is_host() else _guess:
		if flags(i) & F.JET == 0:
			continue
		var at := home[i].origin
		for n: int in about(at, 2.0):
			var l: Live = live.get(n)
			if l != null and l.holder == 0 and not _bolted(l) and Vector2(l.body.position.x + world.offset_x - at.x, l.body.position.z + world.offset_z - at.z).length() < 0.7 and l.body.position.y - at.y < 3.0:
				_touch(l)
				l.quiet = 2
				l.body.apply_impulse(Vector3.UP * minf(l.body.mass * 0.9, 45.0), Vector3(0.05, 0, 0))
		if cars != null:
			for r: Cars.Row in cars.near_:
				if r.car == null or not cars.ours(r) or r.at.distance_to(at) > 4.0:
					continue
				# Only what is right over it, and less than a car weighs on one wheel: it rocks, it doesn't take off.
				var p := r.car.transform.affine_inverse() * world.from_world(at.x, at.y, at.z)
				var box: AABB = r.car.body_box()
				if absf(p.x) < box.size.x * 0.5 and absf(p.z) < box.size.z * 0.5 and r.car.basis.y.y > 0.8:
					r.car.apply_impulse(Vector3.UP * 85.0, r.car.basis * p)


# -------------------------------------------------------------------------------------------------------------- carrying
## Something light within reach of somebody standing here: its number + 1, or 0. Body asks.
func reach_for(at: Vector3, facing: Vector3) -> int:
	var best := 0
	var least := 1.35
	for i: int in about(at, 1.8):
		var l: Live = live.get(i)
		if l == null or not l.row.has("carry") or l.holder != 0 or l.body.linear_velocity.length() > 4.0:
			continue
		var p := place(i) * Vector3(0, l.mid, 0)
		var to := (p - at) * Vector3(1, 0, 1)
		var d := to.length() + (0.5 if to.normalized().dot(facing) < 0.3 else 0.0) - clampf(p.y - at.y, 0.0, 1.0) * 0.25      # the top of a stack first
		if d < least and p.y - at.y < 1.9 and p.y > at.y - 0.6:
			least = d
			best = i + 1
	return best


func called(id: int) -> String:
	return String(row_of(id - 1).name) if id > 0 and id <= list.size() else ""


func weight(id: int) -> float:
	return float(row_of(id - 1).mass) + float(heavy.get(id - 1, 0.0)) if id > 0 and id <= list.size() else 0.0


func middle(id: int) -> Vector3:
	return place(id - 1) * Vector3(0, float((live[id - 1] as Live).mid) if live.has(id - 1) else 0.3, 0)


## Its load changed: every machine is told, src/smuggling/loads.gd.
func load_up(i: int, kg: float) -> void:
	heavy[i] = kg
	if live.has(i):
		(live[i] as Live).body.mass = weight(i + 1)


func _carry() -> void:
	for i: int in _held.keys():
		var b: Body = players.bodies.get(int(_held[i]))
		if b == null or b.holds != i + 1 and b.slung != i + 1:
			_let_go(int(_held[i]), i)
			_held.erase(i)
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if not (Net.is_host() or peer == Net.my_peer()):
			continue
		if b.holds != 0:
			_bear(peer, b, b.holds - 1, false)
		if b.slung != 0:
			_bear(peer, b, b.slung - 1, true)


func _bear(peer: int, b: Body, i: int, back: bool) -> void:
	var l: Live = live.get(i)
	if l == null and back and Net.is_host() and moved.has(i) and not broken(i):
		l = _make(i)                   # back in the world with a bag on
	if l == null or l.holder != 0 and l.holder != peer or broken(i):
		if Net.is_host() or l == null:
			if back:
				b.slung = 0            # somebody else was quicker
			else:
				b.holds = 0
		return
	if l.holder == 0:
		l.holder = peer
		l.body.freeze = true
		_layers(l)
	_held[i] = peer
	l.own = OWN
	l.still = false
	var side := _lie(l)
	var to := b.at() + b.forward() * (0.34 + l.half * 0.7) + Vector3.UP * (b.eye() - 0.62)
	var right := b.forward().cross(Vector3.UP)
	if back:                           # flat against it, the long way across or up
		var long := l.half > l.mid * 1.6
		side = Basis(Vector3.BACK, 0.95) * Basis(Vector3.RIGHT, -PI * 0.5) if long and l.mid < 0.1 else (Basis(Vector3.BACK, 0.5) if long else Basis(Vector3.UP, PI))
		to = b.at() - b.forward() * (0.25 if not long else 0.29) + Vector3.UP * (b.eye() - 0.40)
	elif String(b.boots.call(&"grip", i + 1) if b.boots != null else "") == "one":
		side = Basis(Vector3.UP, PI * 0.5)
		to = b.at() - right * 0.36 + Vector3.UP * (b.eye() - 0.92 - l.mid)
	var turn := Basis(Vector3.UP, b.yaw) * side
	to -= turn * Vector3(0, l.mid, 0)
	var local := world.from_world(to.x, to.y, to.z)
	l.body.position = local if l.body.position.distance_to(local) > 2.0 else l.body.position.lerp(local, 0.35 if not back else 0.8)
	l.body.quaternion = l.body.quaternion.slerp(turn.get_rotation_quaternion(), 0.25 if not back else 0.7)
	_sort_in(i, to)
	if Net.is_host():
		_keep(l)


## Long flat things are carried on edge.
static func _lie(l: Live) -> Basis:
	return Basis(Vector3.RIGHT, PI * 0.5) if String(l.row.name) == "PALLET" else Basis()


func _let_go(peer: int, i: int) -> void:
	var l: Live = live.get(i)
	if l == null or l.holder != peer:
		return
	l.holder = 0
	l.body.freeze = false
	l.quiet = 3
	l.soft = 0.4
	_touch(l)
	_layers(l)
	var b: Body = players.bodies.get(peer)
	let_by[i] = [peer, _step]
	if b != null:
		var toss := b.toss
		var hard := clampf(13.0 - weight(i + 1) * 0.32, 4.0, 12.0)
		l.body.linear_velocity = b.velocity * Vector3(1, 0, 1) + (b.aim_dir() * 0.95 + Vector3.UP * 0.3) * toss * hard if toss > 0.0 else b.velocity * 0.5
		if toss > 0.0 and lob.is_valid():
			var v: Vector3 = lob.call(i, b, hard)
			if v != Vector3.INF:
				l.body.linear_velocity = v
				l.body.angular_damp = 6.0
		l.body.linear_velocity += b.drift()      # put down on a boat under way
		l.body.angular_velocity = b.forward().cross(Vector3.UP) * -3.0 * toss
		l.was = l.body.linear_velocity


# ------------------------------------------------------------------------------------------------------------ the network
## Host, 15 times a second: whatever moves.
func _share(_dt: float) -> void:
	if not Net.is_host() or Clock.tick_count % 2 != 0:
		return
	for i: int in stirring:
		if live.has(i):
			var l: Live = live[i]
			_tell(i, l.body.linear_velocity if l.holder == 0 else (players.bodies[l.holder] as Body).velocity if players.bodies.has(l.holder) else Vector3.ZERO)


func _tell(i: int, vel: Vector3) -> void:
	if not moved.has(i):
		return
	var m: Array = moved[i]
	var at: Vector3 = m[0]
	var q: Quaternion = m[1]
	q = q if q.w >= 0.0 else -q
	var x := PackedByteArray()
	x.resize(EXTRA)
	for k in 3:
		x.encode_s16(k * 2, roundi(clampf([q.x, q.y, q.z][k], -1.0, 1.0) * 32767.0))
	x[6] = int(m[2])
	if m.size() > 4 and (m[4] as PackedByteArray).size() == Bend.SIZE:
		x.append_array(m[4])
	Game.props.set_motion(i + 1, at.x, at.y, at.z, vel if vel.length() > 0.05 else Vector3.ZERO, x, 3.0 + minf(float(row_of(i).mass) * 0.05, 5.0))


## Client: over into the host's version.
func _follow(l: Live, dt: float) -> void:
	if flags(l.i) & F.AWAY != 0:
		_drop(l.i)
		return
	if broken(l.i):
		var at := place(l.i) * Vector3(0, l.mid, 0)
		_drop(l.i)
		broke.emit(l.i, at, Game.props.velocity(l.i + 1) if Game.props.has(l.i + 1) else Vector3.ZERO)
		return
	if not l.body.freeze:
		l.body.freeze = true
	var shape := _word_bent(l.i)
	if shape != l.bent:
		l.bent = shape
		_reshape(l)
		changed.emit(l.i)
	var to := _word(l.i)
	var local := world.from_world(to.origin.x, to.origin.y, to.origin.z)
	var off := l.body.position.distance_to(local)
	var turn := l.body.quaternion.angle_to(to.basis.get_rotation_quaternion())
	if off < 0.002 and turn < 0.005:
		if not l.still:
			l.still = true
			l.holder = 0
			_layers(l)
		return
	if l.still:
		l.still = false
		_layers(l)
		knocked.emit(l.i, 2.0, to.origin)
	stirring[l.i] = true
	var k := 1.0 - exp(-14.0 * dt)
	l.body.position = local if off > 4.0 or off < 0.004 else l.body.position.lerp(local, k)
	l.body.quaternion = l.body.quaternion.slerp(to.basis.get_rotation_quaternion(), k if turn > 0.01 else 1.0)
	_sort_in(l.i, to.origin)


# ---------------------------------------------------------------------------------------------------------------- upkeep
## Too much at once: what has been rolling longest lies down.
func _calm(n: int) -> void:
	var up: Array = live.values().filter(func(l: Live) -> bool: return not l.still and l.holder == 0)
	up.sort_custom(func(a: Live, b: Live) -> bool: return a.woke < b.woke)
	for k in mini(n, up.size()):
		var b := (up[k] as Live).body
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.sleeping = true


## Host: the city tidies up after a while, where nobody sees it.
func _grow_old(dt: float) -> void:
	for i: int in moved.keys():
		var m: Array = moved[i]
		m[3] = float(m[3]) + dt
		if int(m[2]) & F.JET != 0 and float(m[3]) > float(row_of(i).jet):
			m[2] = int(m[2]) & ~F.JET
			_tell(i, Vector3.ZERO)
		if i >= spares and i < pool or float(m[3]) < PUT_BACK or live.has(i) and ((live[i] as Live).holder != 0 or not (live[i] as Live).still):
			continue
		var seen := false
		for b: Body in players.bodies.values():
			seen = seen or b.at().distance_to(m[0]) < 110.0 or b.at().distance_to(home[i].origin) < 110.0
		if not seen:
			moved.erase(i)
			Game.props.drop(i + 1)
			_sort_in(i, home[i].origin)
			if live.has(i):
				_drop(i)
