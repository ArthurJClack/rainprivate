extends "res://src/vehicles/car/car.gd"
## A boat one steers. It has a car's seats, locks and place in the world, but nothing of what a car does on a road: here the
## water of src/world/sea.gd carries it. docs/systems/skiffs.md
##
## Six points along the bottom each push up as far as they are under. Fast enough, the ones amidships and aft push harder, and
## the whole boat climbs on top of the water: it planes. The screw hangs at the back and pushes where it is turned to, so it is
## the stern that swings out and not the nose that goes in. Holes let water in, and a boat full of water goes down.
##
## With nobody at the helm it lies tied up, or at anchor: no physics then, only the sea lifting it (lie()), which every
## machine works out for itself.

const Spec := preload("res://src/vehicles/boat/spec.gd")
const Sea := preload("res://src/world/sea.gd")
const PERSON := 78.0
const DENSE := 1025.0
const SHARE := [0.24, 0.40, 0.36]    # of the hull's lift: bow, amidships, stern
const WIDE := 0.36                   # of its width: how far out the points are
const TURN := 0.46                   # rad the outboard, or the oars, turn it
const LEAK := 0.007                  # of all it can hold, a second and hole
const HOLED := 9.0                   # m/s lost at once that break the bottom
const SWAMP := 0.12                  # a second, with water coming over the side
const RESTS := 0.45                  # m/s under which it can be tied up
const ANCHOR := 7.0                  # s after which the anchor goes over the side, whatever it does
const SHUT := 1.31                   # rad a bow ramp stands up when it is closed
const STAIR := 1.0                   # m the steps up to the helm take
const OVER := 0.15                   # up.y under which everybody is in the water

signal threw(why: String, vel: Vector3)
signal struck(dv: float)             # it came down on the water: m/s

var row: Dictionary
var boat: Dictionary
var riders: Array = []               # the seats that are taken: src/vehicles/cars.gd
var offset := Vector3.ZERO           # of the floating origin
var fill := 0.0                      # 0 dry .. 1 full
var holes := 0
var adrift := 0.0                     # s since somebody was at the helm
var tied := false                    # nobody at the helm: it lies
var yaw := 0.0                       # which way, while it does
var under := 0.0                     # how much of it is in the water, 1 = as drawn
var planing := 0.0                   # 0 .. 1
var stroke := 0.0                    # rad, where the oars are
var pull := 0.0                      # how hard they are pulled, + = ahead
var screw := 0.0                     # what the engines push right now, -1 .. 1
var _z := PackedFloat32Array()       # of the three stations
var _x := 0.8
var _keel := 0.0                     # y of the bottom, its own space
var _side := 1.0                     # m from the bottom to the rail
var _draft := 0.3
var _area := 1.0                     # m2 of one whole layer of it
var _was_wet := PackedFloat32Array([1, 1, 1, 1, 1, 1])
var _turned := 0.0                   # s upside down
var _thrown := false
var _way := 0.0                      # gear, eased: -1 .. 1
var _lift := 0.0                     # lie(): the height it has now
var _lean := Vector2.ZERO
var deck: Dictionary = {}            # where a car can stand, {} = nowhere: src/vehicles/boat/decks.gd
var ramp := SHUT                     # rad it is up from level, below 0 it reaches down
var ground := Vector2(-1000.0, -1000.0)      # world y of what lies under the bow and the stern, where decks.gd felt any
var _gate: CollisionShape3D = null   # what of the ramp can be stood on


func setup_row(p_row: Dictionary, rng_seed: int = 1) -> void:
	row = p_row
	boat = row.boat
	setup(Spec.build(row), rng_seed)
	var s: Dictionary = row.shape
	_z = PackedFloat32Array([float(s.nose) * 0.68, float(s.nose) * 0.05, float(s.back) * 0.86])
	_x = float(s.width) * WIDE
	_keel = -float(s.ride)
	_side = float(s.belt)
	_draft = float(boat.draft)
	_area = float(boat.gross) / (DENSE * _draft)
	deck = boat.get("deck", {})
	drivetrain.no_start = oars()
	drivetrain.running = false
	drivetrain.omega_e = 0.0
	drivetrain.gear = 0
	fuel_l = fuel_tank * 0.6
	_hull()
	_weigh()
	physics_material_override.friction = 0.22 if deck.is_empty() else 0.12      # made to be run ashore
	physics_material_override.bounce = 0.12


func oars() -> bool:
	return String(boat.push) == "oars"


## Half its width at t: 0 the bow .. 1 the stern. What is seen and what keeps the water out go by the same line.
## blunt: as wide in front as behind, for a ramp.
static func plan(t: float, blunt: bool = false) -> float:
	if blunt:
		return 1.0
	return 1.0 - pow(clampf((0.52 - t) / 0.52, 0.0, 1.0), 2.3) - 0.10 * smoothstep(0.6, 1.0, t)


## The line of the rail, m above the keel.
static func rail(p_row: Dictionary, t: float) -> float:
	return lerpf(float(p_row.boat.bow), float(p_row.shape.belt), smoothstep(0.0, 0.6, t))


## m the bottom lies over the keel's lowest: the bow comes up.
static func rake(p_row: Dictionary, t: float) -> float:
	if p_row.boat.has("deck"):
		return float(p_row.boat.floor) * 0.72 * pow(1.0 - minf(t / 0.15, 1.0), 1.6)
	return float(p_row.shape.ride) * 1.6 * pow(1.0 - minf(t / 0.3, 1.0), 2.0)


func _hull() -> void:
	for cs: Node in get_children():
		if cs is CollisionShape3D:
			remove_child(cs)
			cs.free()
	if not deck.is_empty():
		_open_hull()
		return
	var s: Dictionary = row.shape
	var pts := PackedVector3Array()
	var long := float(s.back) - float(s.nose)
	var ride := float(s.ride)
	for t: float in [0.0, 0.1, 0.28, 0.6, 1.0]:
		var w := maxf(float(s.width) * 0.5 * plan(t), 0.03)
		var z := float(s.nose) + long * t
		var low := rake(row, t)
		for k: float in [-1.0, 1.0]:
			pts.append(Vector3(k * w, rail(row, t) - ride, z))
			pts.append(Vector3(k * w * 0.72, low + ride * 0.45 - ride, z))
			pts.append(Vector3(k * w * 0.12, low - ride, z))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	var one := CollisionShape3D.new()
	one.shape = hull
	one.set_meta(&"new", pts)
	add_child(one)
	set_meta(&"shapes", ["wood" if oars() else ("sheet_metal" if String(row.kind) == "skiff" else "polymer")])
	set_meta(&"guards", [])


## One a car can be driven into: a bottom, sides, a step up to where the helm stands, and the ramp, which moves.
func _open_hull() -> void:
	var s: Dictionary = row.shape
	var ride := float(s.ride)
	var half := float(s.width) * 0.5
	var n0 := float(s.nose)
	var n1 := float(s.back)
	var low := float(boat.floor) - ride
	var high := float(boat.stand) - ride
	var z1 := float(deck.z[1])
	var in_ := float(deck.half)
	var list: Array = []
	var pts := PackedVector3Array()
	for t: float in [0.0, 0.05, 0.15, 1.0]:
		for k: float in [-1.0, 1.0]:
			pts.append(Vector3(k * half * 0.94, rake(row, t) - ride, lerpf(n0, n1, t)))
			pts.append(Vector3(k * half, low, lerpf(n0, n1, t)))
	list.append(pts)
	for k: float in [-1.0, 1.0]:
		for part: Array in [[0.0, 0.34], [0.34, 0.62], [0.62, 1.0]]:
			var side := PackedVector3Array()
			for t: float in part:
				for x: float in [in_, half]:
					side.append(Vector3(k * x, low - 0.1, lerpf(n0, n1, t)))
					side.append(Vector3(k * x, rail(row, t) - ride, lerpf(n0, n1, t)))
			list.append(side)
	for b: Array in [[Vector3(-in_, low, z1 + STAIR), Vector3(in_, high, n1)], [Vector3(-0.92, low, z1), Vector3(in_, high, z1 + STAIR)],
			[Vector3(-in_, high, n1 - 0.16), Vector3(in_, float(s.belt) - ride, n1)], [Vector3(-0.72, high, float(boat.helm[2]) - 0.52), Vector3(0.72, float(boat.helm[1]) - ride, float(boat.helm[2]) - 0.14)]]:
		var a: Vector3 = b[0]
		var c: Vector3 = b[1]
		list.append(PackedVector3Array([a, Vector3(c.x, a.y, a.z), Vector3(a.x, c.y, a.z), Vector3(a.x, a.y, c.z), Vector3(c.x, c.y, a.z), Vector3(c.x, a.y, c.z), Vector3(a.x, c.y, c.z), c]))
	var stairs := PackedVector3Array()   # to feet they are a slope
	for x: float in [-in_, -0.92]:
		stairs.append_array([Vector3(x, low, z1 - 0.16), Vector3(x, high, z1 + STAIR), Vector3(x, low, z1 + STAIR)])
	list.append(stairs)
	var made: Array = []
	for at: PackedVector3Array in list:
		var one := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		hull.points = at
		one.shape = hull
		one.set_meta(&"new", at)
		add_child(one)
		made.append("sheet_metal")
	_gate = CollisionShape3D.new()
	var plate := ConvexPolygonShape3D.new()
	var long := float(deck.ramp)
	var flat := PackedVector3Array()
	for k: float in [-1.0, 1.0]:         # its top is level with the deck, thin where it meets the ground
		flat.append_array([Vector3(k * (in_ - 0.06), 0, 0), Vector3(k * (in_ - 0.06), -0.12, 0), Vector3(k * (in_ - 0.06), 0, -long), Vector3(k * (in_ - 0.06), -0.03, -long)])
	plate.points = flat
	_gate.shape = plate
	_gate.set_meta(&"new", flat)
	add_child(_gate)
	made.append("sheet_metal")
	swing(ramp)
	set_meta(&"shapes", made)
	set_meta(&"guards", [])
	collision_layer = LAYER | 1          # to wheels and feet it is ground
	_stop(low, z1, in_)


## Where a car on the deck comes to rest: just short of the stairs, or its tail rides up them and its wheels hang in the air.
func _stop(low: float, z1: float, wide: float) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = STOP
	wall.collision_mask = 0
	var one := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide * 2.0, 1.1, 0.12)
	one.shape = box
	one.position = Vector3(0, low + 0.6, z1 - 0.2)
	wall.add_child(one)
	add_child(wall)
	add_collision_exception_with(wall)


## Where the ramp hangs, its own space.
func hinge() -> Vector3:
	return Vector3(0, float(boat.floor) + _keel, float(deck.z[0]))


func swing(to: float) -> void:
	ramp = to
	if _gate != null:
		_gate.transform = Transform3D(Basis(Vector3.RIGHT, to), hinge())


## With everybody, their cases, what stands on its deck and the water in it.
func _weigh() -> void:
	var own := _dry_mass + (fuel_l * 0.74 if not oars() else 0.0)
	var all := own
	var com := Vector3(0, float(row.shape.ride) * 0.15, SHARE[0] * _z[0] + SHARE[1] * _z[1] + SHARE[2] * _z[2])
	var seats: Array = boat.seats
	for i: int in riders:
		if i < seats.size():
			var at := Vector3(float(seats[i][0]) * 0.8, float(seats[i][2]) + 0.25 + _keel, lerpf(com.z, float(seats[i][1]), 0.55))
			com = (com * all + at * PERSON) / (all + PERSON)
			all += PERSON
	if cargo_kg > 0.0:
		com = com.lerp(Vector3(cargo_at.x, minf(cargo_at.y, 0.2), lerpf(com.z, cargo_at.z, 0.5)), cargo_kg / (all + cargo_kg))
		all += cargo_kg
	if deck_kg > 0.0:
		com = com.lerp(Vector3(deck_at.x * 0.6, minf(deck_at.y, 0.3), deck_at.z), deck_kg / (all + deck_kg))
		all += deck_kg
	if absf(all - mass) > 0.5 or not com.is_equal_approx(center_of_mass):
		mass = all
		center_of_mass = com
		inertia = _vec(Spec.inertia(row, all))


# ------------------------------------------------------------------------------------------------------------ under way
func step(dt: float) -> void:
	_weigh()
	var xf := global_transform
	var up := xf.basis.y
	var ahead := -xf.basis.z
	speed = linear_velocity.dot(ahead)
	_engine(dt)
	var com := xf * center_of_mass
	var flow := Vector2.ZERO
	var deep := 0.0
	var floats := 1.0 - 0.87 * fill
	var g := GRAVITY
	planing = clampf(inverse_lerp(float(boat.planes) * 0.6, float(boat.planes) * 1.7, absf(speed)), 0.0, 1.0) if float(boat.planes) > 0.0 else 0.0
	planing = smoothstep(0.0, 1.0, planing) * smoothstep(0.0, 0.5, under)
	var over_side := false
	var slam := 0.0
	var omega := sqrt(g / _draft)
	for i in 6:
		var at := Vector3(_x if i & 1 else -_x, _keel, _z[i / 2])
		if i < 2:
			at.x *= 0.55
		var p := xf * at
		var top := Sea.height(p.x + offset.x, p.z + offset.z)
		var d := (top - p.y) / maxf(up.y, 0.4)
		if i == 2:
			flow = Sea.current(p.x + offset.x, p.z + offset.z)
		if d > _side * 0.97 and up.y > 0.0:
			over_side = true
		d = clampf(d, 0.0, _side)
		if d <= 0.0:
			_was_wet[i] = maxf(_was_wet[i] - dt * 3.0, 0.0)
			continue
		var part := float(SHARE[i / 2]) * 0.5
		var arm := p - com
		var v := linear_velocity + angular_velocity.cross(arm)
		if _was_wet[i] <= 0.0 and v.y < -2.2:
			slam = maxf(slam, -v.y)
		_was_wet[i] = 1.0
		deep += d / _draft * part
		var lift := DENSE * _area * part * d * g * floats
		if planing > 0.0:                # the water it runs over pushes too, and the more the deeper it digs
			lift += mass * g * part * planing * 1.5 * minf(d / _draft, 1.6) * (0.45 if i < 2 else 1.18)
		var stiff := mass * part * 2.0 * omega * (0.42 if v.y > 0.0 else 0.62)
		apply_force(Vector3.UP * (lift - clampf(v.y * stiff, -mass * part * 34.0, mass * part * 34.0)), p - xf.origin)
	under = deep
	if deep < 0.05:                      # in the air it keeps its shape: whoever steers sees to that
		angular_velocity *= maxf(1.0 - 1.2 * dt, 0.0)
	airborne = deep < 0.02
	if slam > 0.0:
		struck.emit(slam)
	var wet := clampf(deep, 0.0, 1.3)
	if wet > 0.0:
		_resist(xf, ahead, Vector3(flow.x, 0.0, flow.y), wet, dt)
	_push(xf, ahead, wet)
	_right(up, dt)
	_take_water(dt, over_side)
	_judge_hits(dt, linear_velocity)
	_prev_velocity = linear_velocity
	surface_under = "water"


## Ahead it slips along, sideways the keel holds it. Getting over its own bow wave costs the most.
func _resist(xf: Transform3D, ahead: Vector3, flow: Vector3, wet: float, dt: float) -> void:
	var v := linear_velocity - flow
	var along := v.dot(ahead)
	var right := xf.basis.x
	var side := v.dot(right)
	var full := float(boat.thrust)
	var u := absf(along) / float(boat.top)
	var heavy := mass / float(boat.gross)
	var r := u * u
	if float(boat.planes) > 0.0:
		var hump := exp(-pow((absf(along) - float(boat.planes)) / (float(boat.planes) * 0.45), 2.0))
		r = 0.42 * u + 0.58 * u * u + 0.24 * heavy * heavy * hump
	r *= smoothstep(0.0, 0.4, wet) * (1.0 + 2.5 * fill)
	apply_central_force(-ahead * signf(along) * minf(full * r, mass * absf(along) * 0.5 / dt))
	var slip := (1.0 + 1.1 * absf(side)) / float(boat.slip) * (1.0 - 0.25 * planing) * wet
	var hold := xf.basis * Vector3(center_of_mass.x, _keel * 0.3, center_of_mass.z + (float(row.shape.back) - center_of_mass.z) * 0.16)
	apply_force(-right * clampf(side * mass * minf(slip, 0.4 / dt), -mass * 16.0, mass * 16.0), hold)
	# The water round a hull that turns, and one that rocks.
	var w := xf.basis.transposed() * angular_velocity
	var calm := Vector3(0.9, (1.1 if oars() else 2.2) + 0.09 * absf(along) + 2.0 * (1.0 - minf(absf(steer_input) * 8.0, 1.0)), 2.4) * maxf(wet, 0.5)
	angular_velocity -= xf.basis * Vector3(w.x * minf(calm.x * dt, 0.5), w.y * minf(calm.y * dt, 0.5), w.z * minf(calm.z * dt, 0.5))
	# Into the bend, as far as it goes round, and the nose up while it climbs.
	var stiff := mass * GRAVITY / _draft * _x * _x
	var lean := clampf(along * w.y / GRAVITY, -1.0, 1.0) * 0.75 * minf(planing + 0.25, 1.0)
	apply_torque(xf.basis.z * stiff * lean * wet)
	var climb := exp(-pow((along - float(boat.planes)) / maxf(float(boat.planes) * 0.55, 0.1), 2.0)) if float(boat.planes) > 0.0 else 0.0
	var level := Vector3(right.x, 0.0, right.z).normalized()       # one that heels must not turn because its nose is up
	apply_torque(level * mass * GRAVITY * (float(row.shape.back) - float(row.shape.nose)) * wet * (0.21 * climb * maxf(screw, 0.0) + 0.075 * planing))


## From where the screw is, or from the oarlocks.
func _push(xf: Transform3D, ahead: Vector3, wet: float) -> void:
	var s := clampf(steer_input, -1.0, 1.0)
	if oars():
		if not driven:
			return
		var way := throttle_input - brake_input
		var force := float(boat.thrust) * (way if way > 0.0 else way * float(boat.back)) * (1.0 + 0.9 * sin(stroke)) * wet
		apply_central_force(ahead * force)
		apply_torque(-xf.basis.y * s * (0.55 if absf(way) > 0.1 else 0.8) * float(boat.thrust) * 1.9 * (1.0 + 0.8 * sin(stroke)) * wet)
		return
	var v := maxf(absf(speed), 0.0)
	var angle := s * TURN * lerpf(1.0, 0.45, smoothstep(6.0, 28.0, v))
	var at := xf.basis * Vector3(center_of_mass.x, _keel * 0.8, float(row.shape.back))      # somebody on one side must not make it pull
	var foot := global_position + at
	var water := smoothstep(-0.10, 0.25, Sea.height(foot.x + offset.x, foot.z + offset.z) - foot.y + 0.12)
	var line := (ahead * cos(angle) - xf.basis.x * sin(angle)).normalized()      # the stern goes left for a bend to the right
	apply_force(line * float(boat.thrust) * screw * water, at)
	# The leg under it steers a little even with the engine shut off.
	apply_force(-xf.basis.x * sin(angle) * speed * absf(speed) * mass * 0.0125 * water, at)


## Revs, gears, fuel, and what the oars do.
func _engine(dt: float) -> void:
	var d := drivetrain
	if oars():
		var way := clampf(throttle_input - brake_input, -1.0, 1.0) if driven else 0.0
		var works := maxf(absf(way), absf(steer_input) * 0.8 if driven else 0.0)
		pull = move_toward(pull, way if absf(way) > 0.05 else works, dt * 4.0)
		if works > 0.05:
			stroke = fposmod(stroke + dt * TAU * lerpf(0.35, 0.62, works) * (1.0 if way >= 0.0 else -1.0), TAU)
		else:
			stroke = lerp_angle(stroke, PI, 1.0 - exp(-3.0 * dt))
		return
	d.fuel_out = fuel_l <= 0.0
	if not cold and not d.running and driven and (ignition or throttle_input > 0.02) and d._starter <= 0.0:
		d.crank()
	if d._starter > 0.0 and not d.running:
		d._starter -= dt
		d.omega_e = 230.0 * TAU / 60.0
		if d._starter < 0.75:
			d._starter = 0.0
			d.running = not d.fuel_out and not d.seized and fill < 0.8
	if fill > 0.85 or d.fuel_out:
		d.running = false
	var on := d.running and driven
	var want := 0
	if on:
		want = 1 if throttle_input > 0.03 else (-1 if brake_input > 0.05 else 0)
		if want < 0 and speed > float(boat.top) * 0.6:
			want = 0                     # nobody throws it into reverse flat out
	if want != d.gear and (d.gear == 0 or absf(_way) < 0.2):
		d.gear = want
		d.pending_gear = want
		selector = Sel.DRIVE if want > 0 else (Sel.REVERSE if want < 0 else Sel.NEUTRAL)
		gear_changed.emit(want)
	var asks := (throttle_input if d.gear > 0 else brake_input) if on and d.gear == want else 0.0
	_way = move_toward(_way, (0.12 + 0.88 * pow(asks, 1.25)) * d.gear if on and d.gear != 0 else 0.0, dt * (1.5 if asks > absf(_way) else 2.4))
	screw = _way if _way > 0.0 else _way * float(boat.back)
	var free := 1.0 + 0.10 * float(airborne)
	var rev := lerpf(Spec.IDLE, Spec.RED * 0.97, clampf(absf(_way) * lerpf(0.72, 1.0, clampf(absf(speed) / float(boat.top), 0.0, 1.0)), 0.0, 1.0)) * free
	if d._starter <= 0.0:
		d.omega_e = lerpf(d.omega_e, (minf(rev, d.rev_limit) if d.running else 0.0) * TAU / 60.0, 1.0 - exp(-(5.0 if d.running else 2.5) * dt))
	d.throttle_eff = asks if d.running else 0.0
	d.engine_torque = float(boat.hp) * 745.7 * absf(_way) / maxf(d.omega_e, 60.0) if d.running else 0.0
	if d.running:
		fuel_l = maxf(fuel_l - (float(boat.hp) * 0.7457 * absf(_way) * 9.4e-5 + 0.0004) * thirst * dt, 0.0)
		if fuel_l <= 0.0:
			d.fuel_out = true
			d.running = false
			warned.emit("out_of_fuel")


## Upside down nobody stays in it, and after a while it comes round again.
func _right(up: Vector3, dt: float) -> void:
	if up.y < OVER:
		_turned += dt
		if not riders.is_empty() and not _thrown:
			_thrown = true
			threw.emit("hit", linear_velocity + Vector3.UP * 1.2)
	else:
		_turned = 0.0
		_thrown = false
	if up.y < 0.55 and under > 0.0:
		var axis := up.cross(Vector3.UP)
		axis = axis.normalized() if axis.length() > 0.05 else global_transform.basis.z
		apply_torque(axis * mass * GRAVITY * float(row.shape.width) * (0.35 if _turned < 1.5 else 0.75))


func _take_water(dt: float, over_side: bool) -> void:
	fill = soaked(fill, dt, over_side)


## What a second does to the water in it. Pumps run by themselves, and oars stand still while somebody bails.
func soaked(now: float, dt: float, over_side: bool) -> float:
	var out := float(boat.pump) if now > 0.0 and (not oars() or driven and absf(throttle_input) < 0.05) else 0.0
	var into := LEAK * holes * (1.0 + 2.0 * now)
	if over_side:
		into += SWAMP * (1.0 if now < 0.75 else 3.0)
	return clampf(now + (into - out) * dt, 0.0, 1.0)


func _judge_hits(dt: float, v: Vector3) -> void:
	var dv := (v - _prev_velocity).length()
	_mech_cool -= dt
	if dv < 1.6 or get_contact_count() == 0:
		return
	impact.emit(dv, global_transform.basis.inverse() * (v - _prev_velocity))
	if dv > HOLED * 0.62 and _mech_cool <= 0.0:
		_mech_cool = 0.5
		holes = mini(holes + 1 + int(dv > HOLED) * 2, 9)
	if dv > HOLED and not riders.is_empty():
		threw.emit("hit", _prev_velocity * 0.7 + Vector3.UP * 2.0)


# -------------------------------------------------------------------------------------------------------- tied up
## Nobody works out more of it than this: up and down with the sea, and leaning the way it lies.
func lie(at: Vector3, dt: float) -> Transform3D:
	var s: Dictionary = row.shape
	var turn := Basis(Vector3.UP, yaw)
	var f := turn * Vector3(0, 0, float(s.nose) * 0.7)
	var b := turn * Vector3(0, 0, float(s.back) * 0.8)
	var r := turn * Vector3(float(s.width) * 0.5, 0, 0)
	var hf := Sea.height(at.x + f.x, at.z + f.z)
	var hb := Sea.height(at.x + b.x, at.z + b.z)
	var hr := Sea.height(at.x + r.x, at.z + r.z)
	var hl := Sea.height(at.x - r.x, at.z - r.z)
	var y := (hf + hb + hr + hl) * 0.25 + _draft - draws()
	var lean := Vector2(atan2(hf - hb, f.distance_to(b)), atan2(hr - hl, r.length() * 2.0)) * 0.8
	var k := 1.0 - exp(-3.5 * dt) if dt > 0.0 else 1.0
	_lift = lerpf(_lift, y, k)
	if deck_kg > 0.0:                    # down by the end where the car stands
		var long := float(s.back) - float(s.nose)
		lean += Vector2(deck_kg * deck_at.z / (DENSE * _area * long * long / 12.0), -deck_kg * deck_at.x / (DENSE * _area * float(s.width) * float(s.width) / 12.0))
	_lean = _lean.lerp(lean, k)
	if not deck.is_empty():
		return _aground(at, turn)
	var ground := Sea.ground(at.x, at.z)
	return Transform3D(turn * Basis.from_euler(Vector3(_lean.x, 0.0, _lean.y)), Vector3(at.x, maxf(_lift, ground - _keel + 0.05), at.z))


## The same for one that is run ashore: each end floats, or lies on what is under it, whichever is higher.
func _aground(at: Vector3, turn: Basis) -> Transform3D:
	var z0 := lerpf(float(row.shape.nose), float(row.shape.back), 0.15)
	var z1 := float(row.shape.back) * 0.95
	var bow := maxf(_lift - z0 * tan(_lean.x), ground.x - _keel)
	var stern := maxf(_lift - z1 * tan(_lean.x), ground.y - _keel)
	var pitch := atan2(bow - stern, z1 - z0)
	var held := clampf(maxf(ground.x - _keel - _lift, ground.y - _keel - _lift) * 8.0, 0.0, 1.0)      # flat on the ground it doesn't roll
	return Transform3D(turn * Basis.from_euler(Vector3(pitch, 0.0, _lean.y * (1.0 - held))), Vector3(at.x, lerpf(bow, stern, -z0 / (z1 - z0)), at.z))


## m of it under water as it is loaded now.
func draws() -> float:
	return minf(mass / (DENSE * _area * maxf(1.0 - 0.87 * fill, 0.05)), _side * (1.0 if fill < 0.95 else 6.0))


## The same for one that is only a few numbers yet.
static func rest(p_row: Dictionary, at: Vector3) -> Vector3:
	return Vector3(at.x, Sea.height(at.x, at.z) + float(p_row.boat.draft) * 0.3, at.z)


func tie() -> void:
	tied = true
	var f := -global_transform.basis.z
	yaw = atan2(-f.x, -f.z)
	_lift = global_position.y
	_lean = Vector2.ZERO
	pull = 0.0
	screw = 0.0
	_way = 0.0
	speed = 0.0
	planing = 0.0


func park() -> void:
	driven = false
	steer_input = 0.0
	throttle_input = 0.0
	brake_input = 0.0
	ignition = false
	drivetrain.running = false


## Moved from outside: the oars and the outboard go along with what its driver does.
func follow(dt: float) -> void:
	steer_input = clampf(steer_input, -1.0, 1.0)
	screw = drivetrain.gear * throttle_input if drivetrain.gear >= 0 else -brake_input
	under = 1.0
	planing = smoothstep(0.6, 1.7, absf(speed) / float(boat.planes)) if float(boat.planes) > 0.0 else 0.0
	if oars():
		var works := maxf(maxf(throttle_input, brake_input), absf(steer_input) * 0.8)
		pull = move_toward(pull, works * (1.0 if brake_input < throttle_input + 0.05 else -1.0), dt * 4.0)
		if works > 0.05:
			stroke = fposmod(stroke + dt * TAU * lerpf(0.35, 0.62, works) * (1.0 if throttle_input >= brake_input else -1.0), TAU)


# ------------------------------------------------------------------------------------------------------------- the rest
func manual() -> bool:
	return false


func shift_up() -> bool:
	return false


func shift_down() -> bool:
	return false


func gear_text() -> String:
	return ["R", "N", "F"][clampi(drivetrain.gear, -1, 1) + 1]


func put(t: Transform3D) -> void:
	super(t)
	_turned = 0.0
	_thrown = false
	_lift = t.origin.y
	_was_wet.fill(1.0)
	if tied:
		tie()


func state() -> Dictionary:
	var s := super()
	s.merge({"fill": snappedf(fill, 0.001), "holes": holes})
	return s


func restore(s: Dictionary) -> void:
	super(s)
	fill = clampf(float(s.get("fill", 0.0)), 0.0, 1.0)
	holes = clampi(int(s.get("holes", 0)), 0, 9)
	fuel_l = clampf(fuel_l, 0.0, fuel_tank)
	_weigh()
