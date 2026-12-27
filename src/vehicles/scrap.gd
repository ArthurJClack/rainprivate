extends Node
## What came off a car and lies in the road: doors, hoods, bumpers, wheels. The host has the bodies and shares where they
## are through Game.props; everybody draws them (src/view/scrap_view.gd). Once one lies still, src/core/persist.gd keeps it:
## its body goes when nobody is near and comes back with the next one who is.

const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Models := preload("res://src/vehicles/models.gd")
const Persist := preload("res://src/core/persist.gd")
const Cost := preload("res://src/core/cost.gd")
const FIRST := 1 << 30             # numbers in Game.props from here on are ours
const MOST := 60                   # pieces at once
const STAYS := 240.0               # s at least, and until nobody is near
const NEAR := 90.0
const LAYER := 64                  # their own: they feel cars and cars don't feel them. A bumper wedged under a car stopped it dead
const EXTRA := 14                  # bytes: turn, 0 (no flags), model, color, part, the car's number

class Piece:
	var id := 0
	var body: RigidBody3D
	var extra := PackedByteArray()
	var age := 0.0
	var told := Vector3.INF
	var still := false
	var calm := 0                  # looks in a row at which it hardly moved: on a car it trembles and never sleeps
	var n := 0                     # its number in persist.gd

var world: Origin
var players: Players
var cars: Cars
var pieces: Dictionary = {}        # number -> Piece, host
var _next := FIRST
var _t := 0.0
var left: Persist = null


func setup(p_world: Origin, p_players: Players, p_cars: Cars) -> void:
	world = p_world
	players = p_players
	cars = p_cars


func _ready() -> void:
	if Net.is_host():
		cars.bodywork.lost.connect(_lost)
		Clock.tick.connect(_share)
		if left != null:
			left.went.connect(func(n: int, t: Dictionary, _why: String) -> void:
				if t.k == "part":
					for id: int in pieces.keys():
						if (pieces[id] as Piece).n == n:
							_drop(id))


func _exit_tree() -> void:
	for p: Piece in pieces.values():
		p.body.queue_free()
		Game.props.drop(p.id)
	pieces.clear()


## [size, middle, kg] of a part, its own zero being where it hung: src/view/car_mesh.gd builds it the same way.
static func box_of(model: String, part: int) -> Array:
	var s: Dictionary = Models.row(model).shape
	var w := float(s.width)
	var nose := float(s.nose) + 0.1
	var back := float(s.back) - 0.08
	if part < 4:
		var d: Dictionary = Models.doors(model)[part]
		var long := float(d.z1) - float(d.z0)
		var low := Models.clear(model) - float(s.ride) + 0.08
		var high := float(s.height) - float(s.ride) - 0.1
		return [Vector3(0.12, high - low, long), Vector3(0, (high + low) * 0.5 + float(s.ride), long * 0.5) - Vector3(0, float(s.ride), 0), 28.0]
	if part == Dents.Part.HOOD:
		var long := float(s.cowl[0]) - nose - 0.05
		return [Vector3(w * 0.85, 0.05, long), Vector3(0, -0.02, -long * 0.5), 18.0]
	if part == Dents.Part.TRUNK:
		var long := back - float(s.deck[0]) - 0.05
		return [Vector3(w * 0.85, 0.05, long), Vector3(0, -0.02, long * 0.5), 14.0]
	if part < Dents.Part.WHEEL0:
		return [Vector3(w * 0.94, 0.2, 0.16), Vector3(0, 0, 0.0), 9.0]
	var spec := Models.spec(model)
	var ax: Dictionary = spec.front if part < Dents.Part.WHEEL2 else spec.rear
	return [Vector3(float(ax.width), float(ax.radius) * 2.0, float(ax.radius) * 2.0), Vector3.ZERO, 19.0]


## Where a part's own zero sits in the car.
static func seat_of(model: String, part: int) -> Vector3:
	var s: Dictionary = Models.row(model).shape
	if part < 4:
		var d: Dictionary = Models.doors(model)[part]
		return Vector3(float(d.side) * float(s.width) * 0.5 * 0.965, 0, float(d.z0))
	var ride := float(s.ride)
	match part:
		Dents.Part.HOOD: return Vector3(0, float(s.belt) - ride, float(s.cowl[0]))
		Dents.Part.TRUNK: return Vector3(0, float(s.belt) - ride, float(s.deck[0]))
		Dents.Part.FRONT: return Vector3(0, lerpf(Models.clear(model), float(s.hood[0]), 0.3) - ride, float(s.nose) + 0.1)
		Dents.Part.REAR: return Vector3(0, lerpf(Models.clear(model), float(s.tail), 0.3) - ride, float(s.back) - 0.08)
	var spec := Models.spec(model)
	var i := part - Dents.Part.WHEEL0
	var ax: Dictionary = spec.front if i < 2 else spec.rear
	return Vector3((-1.0 if i % 2 == 0 else 1.0) * absf(float(ax.position[0])), float(ax.radius) - ride, float(ax.position[2]))


func _make(model: String, color: int, part: int, car: int) -> Piece:
	var p := Piece.new()
	p.id = _next
	_next += 1
	var what := box_of(model, part)
	var b := RigidBody3D.new()
	b.mass = what[2]
	b.collision_layer = LAYER
	b.collision_mask = 1 | 16 | 32 | LAYER
	b.angular_damp = 0.6
	b.set_meta(&"material", "sheet_metal")
	var c := CollisionShape3D.new()
	if part >= Dents.Part.WHEEL0:
		var round_ := CylinderShape3D.new()
		round_.radius = (what[0] as Vector3).y * 0.5
		round_.height = (what[0] as Vector3).x
		c.shape = round_
		c.rotation.z = PI * 0.5
	else:
		var box := BoxShape3D.new()
		box.size = what[0]
		c.shape = box
	c.position = what[1]
	b.add_child(c)
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = what[1]
	p.body = b
	p.extra.resize(EXTRA)
	p.extra[7] = Models.number(model)
	p.extra[8] = color
	p.extra[9] = part
	p.extra.encode_u32(10, car & 0xffffffff)
	return p


func _lost(r: Cars.Row, part: int, blow: PackedByteArray) -> void:
	var p := _make(r.model, r.color, part, r.id)
	var b := p.body
	var xf := r.xf()
	var seat := seat_of(r.model, part)
	var out := (seat * Vector3(1, 0, 1)).normalized()
	var at := xf * (seat + out * 0.12)
	b.transform = Transform3D(xf.basis, world.from_world(at.x, at.y, at.z))
	# It goes on the way the car was going, and away from it.
	var way := Dents.way_of(blow) if blow[0] == Dents.Kind.CRASH else Vector3.ZERO
	var dv := Dents.speed_of(blow)
	b.linear_velocity = r.vel + xf.basis * (out * (1.0 + dv * 0.12) - way * dv * 0.45) + Vector3.UP * (1.2 + dv * 0.10)
	b.angular_velocity = xf.basis * Vector3(-out.z * 3.0, fmod(r.id * 7.0 + part, 5.0) - 2.5, out.x * 3.0)
	if part == Dents.Part.HOOD and blow[0] == Dents.Kind.PART:       # the wind took it
		b.linear_velocity = r.vel * 0.6 + Vector3.UP * 5.0
		b.angular_velocity = xf.basis * Vector3(7.0, 0.6, 0.0)
	_put_out(p)


func _put_out(p: Piece) -> void:
	world.add_child(p.body)
	p.body.reset_physics_interpolation()
	pieces[p.id] = p
	if pieces.size() > MOST:
		_drop(pieces.keys().min())
	_tell(p)


## Lies still: into the save. Moved a little since: that too.
func _keep(p: Piece) -> void:
	if left == null:
		return
	var at := p.body.position
	var w := Vector3(at.x + world.offset_x, at.y, at.z + world.offset_z)
	if p.n == 0:
		p.n = left.put("part", w, 0.0, {"id": Models.id_of(p.extra[7]), "color": p.extra[8], "part": p.extra[9], "car": p.extra.decode_u32(10)})
	elif (left.things[p.n].at as Vector3).distance_to(w) > 0.1:
		left.move(p.n, w, 0.0)
	if p.n != 0:
		left.things[p.n]["q"] = p.body.quaternion


## The ones on the list that somebody comes close to.
func _lay_out() -> void:
	var have := {}
	for p: Piece in pieces.values():
		have[p.n] = true
	for b: Body in players.bodies.values():
		for n in left.near(b.at(), NEAR - 12.0, "part"):
			var t: Dictionary = left.things[n]
			var at: Vector3 = t.at
			if have.has(n) or pieces.size() >= MOST or not Models.rows.has(t.id) or players.solids != null and not players.solids.ready_at(at.x, at.z):
				continue
			have[n] = true
			var p := _make(t.id, int(t.color), int(t.part), int(t.car))
			p.n = n
			p.body.transform = Transform3D(Basis(t.get("q", Quaternion.IDENTITY) as Quaternion), world.from_world(at.x, at.y + 0.02, at.z))
			_put_out(p)


func _drop(id: int) -> void:
	(pieces[id] as Piece).body.queue_free()
	pieces.erase(id)
	Game.props.drop(id)


static func set_turn(x: PackedByteArray, to: Quaternion) -> void:
	var q := to if to.w >= 0.0 else -to
	for i in 3:
		x.encode_s16(i * 2, roundi(clampf([q.x, q.y, q.z][i], -1.0, 1.0) * 32767.0))


func _tell(p: Piece) -> void:
	set_turn(p.extra, p.body.quaternion)
	var at := p.body.position
	p.told = at
	Game.props.set_motion(p.id, at.x + world.offset_x, at.y, at.z + world.offset_z, p.body.linear_velocity if not p.still else Vector3.ZERO, p.extra, 3.0)


func _share(dt: float) -> void:
	if left != null and Clock.tick_count % 20 == 0:
		_lay_out()
	if Clock.tick_count % 2 != 0 or pieces.is_empty():
		return
	var t0 := Cost.begin()
	_t += dt * 2.0
	for p: Piece in pieces.values():
		if not pieces.has(p.id):
			continue                   # one of the others made it go
		var slow := p.body.linear_velocity.length_squared() < 0.0004 and p.body.angular_velocity.length_squared() < 0.0025
		p.calm = p.calm + 1 if slow else 0
		var still := p.body.sleeping or p.calm > 15
		if still and p.still:
			continue
		p.still = still
		_tell(p)
		if still:
			_keep(p)
	if _t > 2.0:
		for id: int in pieces.keys():
			var p: Piece = pieces[id]
			p.age += _t
			if p.body.position.y < -40.0 or ((p.n != 0 or p.age > STAYS) and not _watched(p.body.position)):
				if p.body.position.y < -40.0 and p.n != 0:
					left.drop(p.n)
				if pieces.has(id):
					_drop(id)
		_t = 0.0
	Cost.end(&"props", t0)


func _watched(at: Vector3) -> bool:
	for b: Body in players.bodies.values():
		if b.position.distance_squared_to(at) < NEAR * NEAR:
			return true
	return false
