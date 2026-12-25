extends "res://src/vehicles/car/car.gd"
## Two wheels. The tires, the engine, the gearbox and the springs are the car's (car.gd; an axle is one tire cut in two, see
## spec.gd). What is different is that nothing holds it up: the push of the road goes in where the tire touches, so it falls
## over unless it turns under itself. The rider leans it by steering the other way for a moment, as on a real one, and has
## their own weight to move. Take the grip away and it goes down.
##
## `steer_input` is how far the rider wants to lean, `reach` where they put their weight. Feet hold it up at a crawl.

const Spec := preload("res://src/vehicles/bike/spec.gd")
const STAND := -0.17                # rad it leans on its side stand
const FALLEN := 1.22                # rad: past that nobody gets it back
const DRAG_AT := 0.86               # rad past which something of it touching the road means it is down
const THROWN := 5.5                 # m/s lost at once that a rider doesn't hold on through
const SNAP := 4.6                   # rad/s it stands up by itself after a slide: a highside
const CAMBER := 0.062               # rad of slip angle a leaning tire is worth per rad of lean
const RAISE := 0.8                  # s to pick it up
const HOPS := ["bmx", "mountain bike", "full suspension", "fixie", "road bike", "trials"]

signal threw(why: String, vel: Vector3)      # low, high, over, back, hit. vel: m/s of whoever came off

var row: Dictionary
var bike: Dictionary
var people := 1                     # on it, when it is driven
var reach := 0.0                    # -1 the weight all the way back .. 1 over the bars
var reach_input := 0.0
var hop_input := false
var downed := false                 # lies on its side
var lean := 0.0                     # rad, + = to the right
var pitch := 0.0                    # rad, + = the front is up
var legs := 1.0                     # what is left in them
var cog := 1                        # gear of a bicycle
var cadence := 0.0                  # turns a minute
var crank_at := 0.0                 # rad
var hopped := false
var _aim := 0.0                     # rad of lean the rider is after
var _roll := 0.0                    # rad/s
var _back_t := 0.0
var _up_t := 0.0
var _from := Quaternion()
var _slid := 9.0                    # s since the rear slid sideways
var _front_slid := 9.0
var _gas := 0.0                     # how far open it was a moment ago
var _bitten := 9.0                  # s since it did that all at once
var _bite := 0.0                    # how hard the rear takes hold again after a slide
var _planar: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _weighed := Vector3(-1, 0, 0)
var _all := 0.0                     # kg; car.gd puts its own number in now and then
var _soft := 1.0                    # what is left of the springs: they are set up for it with a rider on
var _tall := 0.6                    # m from the road to the weight
var _roll_i := 40.0
var _hop_was := false
var _flew := 0.0
var _off := false                   # they came off, until someone gets on


func setup_row(p_row: Dictionary, rng_seed: int = 1) -> void:
	row = p_row
	bike = row.bike
	setup(Spec.build(row), rng_seed)
	if String(bike.push) != "none":
		drivetrain.no_start = true
		drivetrain.running = false
		drivetrain.omega_e = 0.0
	for w in wheels:
		w.tyre_k_base = w.static_load / 0.007
		w.pressure_effects()
	_hull()
	_weigh(0.0)


## Narrow at the bottom, so it can lean; the bars are the widest.
func _hull() -> void:
	for cs: Node in get_children():
		if cs is CollisionShape3D:
			remove_child(cs)
			cs.free()
	var s: Dictionary = row.shape
	var ride := float(s.ride)
	var low := minf(float(s.pegs[1]) - 0.06, 0.24)
	var bars: Array = s.bars
	var pts := PackedVector3Array()
	var wb := float(bike.wheelbase)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.24 * wb, 0.24 * wb]:
			pts.append(Vector3(side * 0.07, low - ride, z))
		for z: float in [float(s.nose) + 0.16, float(s.back) - 0.16]:
			pts.append(Vector3(side * 0.05, float(bike.wheels[0]) + 0.05 - ride, z))
		pts.append(Vector3(side * float(s.pegs[2]), float(s.pegs[1]) - ride, float(s.pegs[0])))
		pts.append(Vector3(side * float(bars[2]), float(bars[1]) - ride, float(bars[0])))
		pts.append(Vector3(side * 0.09, float(s.seat[1]) - ride, float(s.back) - 0.22))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	var one := CollisionShape3D.new()
	one.shape = hull
	one.set_meta(&"new", pts)
	add_child(one)
	set_meta(&"shapes", ["sheet_metal"])
	set_meta(&"guards", [])


## Weight and where it is, with whoever sits on it.
func _weigh(dt: float) -> void:
	reach = move_toward(reach, clampf(reach_input, -1.0, 1.0) if driven and not downed else 0.0, dt * 4.0)
	var n := people if driven and not _off else 0
	var now := Vector3(n, reach, snappedf(fuel_l, 0.5))
	if now.is_equal_approx(_weighed) and is_equal_approx(mass, _all):
		return
	_weighed = now
	var own := _dry_mass + fuel_l * 0.74 + cargo_kg
	var com := _com
	var s: Dictionary = row.shape
	var ride := float(s.ride)
	var all := own
	var sit: Array = s.seat
	var tuck := sin(deg_to_rad(float(s.tuck)))
	var stands := bool(s.get("stand", false))
	var hips := Vector3(0, (0.95 if stands else float(sit[1]) + 0.30) - ride - absf(reach) * 0.03, float(sit[0]) - 0.05 - 0.22 * tuck + reach * -0.2)
	for i in n:
		var at := hips + Vector3(0, 0.03, 0.30) * i
		com = (com * all + at * Spec.RIDER) / (all + Spec.RIDER)
		all += Spec.RIDER
	if cargo_kg > 0.0:
		com = com.lerp(cargo_at, cargo_kg / all)
	mass = all
	_all = all
	center_of_mass = com
	var i0 := _vec(Spec.inertia(row, n))
	var far := own * _com.distance_squared_to(com) + n * Spec.RIDER * hips.distance_squared_to(com)
	_soft = minf(own / (own + Spec.RIDER), 1.0) if n == 0 else 1.0
	inertia = i0 + Vector3(far, far * 0.6, far * 0.8)
	_tall = com.y + ride
	_roll_i = inertia.z


# ------------------------------------------------------------------------------------------------------------ the rider
func _posture(xf: Transform3D) -> void:
	var n := Vector3.ZERO
	for w in wheels:
		if w.contact:
			n += w.contact_normal
	n = n.normalized() if n.length_squared() > 0.01 else Vector3.UP
	var ahead := -xf.basis.z
	lean = atan2(-xf.basis.x.y, xf.basis.y.y) if absf(ahead.y) < 0.97 else 0.0
	pitch = asin(clampf(ahead.dot(n), -1.0, 1.0))
	_roll = angular_velocity.dot(ahead)


func _settle(_dt: float, _xf: Transform3D) -> void:
	pass                               # the rider holds it


func step(dt: float) -> void:
	var said := [throttle_input, brake_input, handbrake_input, clutch_input]
	_posture(global_transform)
	auto_reverse = true
	if not driven:
		_off = false
		_up_t = 0.0
		if not downed and absf(lean - STAND) > 0.65:
			downed = true
		elif linear_velocity.length_squared() < 0.09 and absf(lean - STAND) < 0.2:      # the stand has it
			linear_velocity *= 0.85
			angular_velocity *= 0.7
	elif _off:
		throttle_input = 0.0
		brake_input = 0.0
		handbrake_input = 0.0
	elif downed:
		_pick_up(dt)
		_weigh(dt)
		return
	else:
		_rider(dt)
	super(dt)
	_weigh(dt)
	throttle_input = said[0]
	brake_input = said[1]
	handbrake_input = said[2]
	clutch_input = said[3]
	if driven and not _off:
		_hold_on(dt)


## What a rider (or the electronics) does with the levers that the player didn't ask for.
func _rider(dt: float) -> void:
	var helped := steer_help > 0.0
	var smart := String(bike.abs) == "lean"
	var f := float(bike.forgive) if helped else 0.0
	var v := maxf(speed, 0.0)
	# Walking it back with the feet.
	_back_t = _back_t + dt if brake_input > 0.5 and throttle_input < 0.05 and speed < 0.4 else 0.0
	if _back_t > 0.35:
		brake_input = 0.0
		apply_central_force(global_transform.basis.z * clampf((speed + 1.0) * 900.0, -400.0, mass * 1.6))
	# What the bend leaves of the grip.
	var mu := maxf(_mu(), 0.05)
	var used := clampf(tan(minf(absf(lean), 1.2)) / mu, 0.0, 1.0) if v > 4.0 else 0.0
	var room := sqrt(1.0 - used * used)
	brake_input *= lerpf(1.0, maxf(room * room * (1.0 - minf(absf(lean), 0.8) * 1.1), 0.12), f)
	throttle_input *= lerpf(1.0, 0.3 + 0.7 * room, f)
	var rate := angular_velocity.dot(global_transform.basis.x)
	if helped and reach < 0.4:         # the rear stays down unless they lean over the bars
		brake_input *= clampf(1.0 - (-pitch - 0.05 - rate * 0.12) / 0.16, 0.15, 1.0)
	if (helped or smart) and reach > -0.4:
		throttle_input *= clampf(1.0 - (pitch - 0.04 + rate * 0.12) / 0.16, 0.0, 1.0)
	elif helped:                       # and up on the back wheel they keep it there
		throttle_input *= clampf(1.0 - (pitch - 0.30 + rate * 0.45) / 0.35, 0.0, 1.0)
		handbrake_input = maxf(handbrake_input, clampf((pitch - 0.62 + rate * 0.35) * 2.5, 0.0, 0.8))
	if helped and not wheels[0].contact and wheels[2].contact:      # and never let it come over backward
		apply_torque(global_transform.basis.x * -clampf(pitch - 0.36 + rate * 0.3, 0.0, 0.5) * 2.2 * mass * GRAVITY * _tall)
	# The rear stepped out. Ease off and it comes back by itself; slam it shut and it does so all at once, which throws the
	# bike up on the other side with everything on it.
	_gas = maxf(throttle_input, _gas - dt * 2.5)
	var out := absf(wheels[2].v_lat) if wheels[2].contact and v > 8.0 and absf(lean) > 0.3 else 0.0
	if out < 0.8:
		_bite = 0.0
	elif out > 2.2 and throttle_input < _gas - 0.1:
		_bite = maxf(_bite, 1.6 if _gas > 0.5 and throttle_input < 0.15 and not helped and not smart else 0.55)
	var hop := hop_input and not _hop_was
	_hop_was = hop_input
	hopped = false
	if hop and String(row.kind) in HOPS and wheels[0].contact and wheels[2].contact and legs > 0.08:
		hopped = true
		legs -= 0.05
		linear_velocity += Vector3.UP * 2.7
		_prev_velocity = linear_velocity
	if airborne:
		apply_torque(global_transform.basis.x * -reach * 70.0 * people)
		if helped and absf(reach) < 0.2:      # level in the air
			apply_torque(global_transform.basis.x * -clampf(pitch * 260.0 + rate * 90.0, -120.0, 120.0) * people)
	_flew = 0.4 if airborne else maxf(_flew - dt, 0.0)
	if _flew > 0.0 and not airborne and not hopped and linear_velocity.y > 0.3 and speed < 14.0:      # knees
		linear_velocity.y *= 0.8


func _mu() -> float:
	return (wheels[0].mu_now() + wheels[2].mu_now()) * 0.5


## Leaning and steering: the wheel goes the way that makes the bike fall to where the rider wants it. To go down to the
## right that is to the left first.
func _steer_wheels(dt: float, xf: Transform3D) -> void:
	var v := maxf(speed, 0.0)
	var rides := driven and not _off and not downed
	var w0 := smoothstep(1.5, 5.0, v) if rides else 0.0
	var stick_ := clampf(steer_input, -1.0, 1.0) if rides else 0.0
	var h := maxf(_tall, 0.2)
	var h_all := h + _roll_i / (mass * h)
	var most := deg_to_rad(float(bike.lean))
	if steer_help > 0.0:
		most = minf(most, atan(_mu() * 0.7))
	most = minf(most, atan(v * v / (GRAVITY * (1.4 + 2.8 * wheelbase))))
	_aim = move_toward(_aim, stick_ * most, dt * 2.4)
	var quick := float(bike.quick) * lerpf(0.5, 0.85, smoothstep(3.0, 12.0, v))
	var want := _aim if rides else STAND
	var soon := lean + _roll * 0.07    # by the time the tires push
	var fall := clampf(quick * quick * (want - soon) - 1.8 * quick * _roll, -14.0, 14.0)      # rad/s2
	# On two wheels it is the road that rolls it. Two parts: the bend that holds this lean, and what tips it further. A
	# quick turn of the bars pushes at once, long before the bike has turned: slowly rolling, a little of it does a lot.
	var c := maxf(cos(lean), 0.3)
	var most_g := 1.05 * _mu() * GRAVITY
	var holds := clampf(GRAVITY * tan(clampf(lean, -1.25, 1.25)), -most_g, most_g)
	var tips := clampf(-h_all * fall, -most_g, most_g)
	var by_lean := atan(wheelbase * holds / maxf(v * v, 5.0)) / c + atan(wheelbase * tips / maxf(v * v, 78.0 * wheelbase)) * 0.6 * smoothstep(4.0, 11.0, v)
	var lock := clampf(lerpf(stick_ * _steer_lock * lerpf(1.0, 0.35, smoothstep(0.5, 4.0, v)), by_lean, w0), -_steer_lock, _steer_lock)
	var now := -wheels[0].steer_angle
	now = move_toward(now, lock, dt * 9.0) if rides else move_toward(now, -0.45 * _steer_lock if not downed else now, dt)
	for w in wheels:
		w.body_roll = 0.0
		w.update_alignment()
		w.steer_angle = -now if w.front else 0.0
		w.camber_steer = -lean * CAMBER * signf(speed) if absf(speed) > 1.0 else 0.0
	if downed:
		return
	# Feet at a crawl, the stand when parked, and at any speed a little by moving about on it. Slowly rolling the tires
	# answer late, and it is the body that does the balancing.
	var w1 := smoothstep(2.5, 10.0, v) if rides else 0.0
	var tip := mass * GRAVITY * h
	var arms := 50.0 + 60.0 * people
	if not wheels[0].contact and rides:
		arms += 220.0
	if steer_help > 0.0 and rides:     # further over than they asked for: with the help on it is caught, not dropped
		arms += tip * clampf((absf(lean) - most - 0.08) * 3.0, 0.0, 1.2)
	var bend := -angular_velocity.dot(Vector3.UP) * speed
	var need := mass * h * (h_all * fall - GRAVITY * sin(lean) + bend * cos(lean))
	var cap := lerpf(tip * 1.1, arms, w1)
	apply_torque(-xf.basis.z * clampf(need * lerpf(1.0, 0.5, w1), -cap, cap))


## What to ask of it to go round a bend of 1/m, right positive: for those who drive by numbers.
func stick_for(bend: float) -> float:
	var v := maxf(speed, 0.0)
	var most := deg_to_rad(float(bike.lean))
	if steer_help > 0.0:
		most = minf(most, atan(_mu() * 0.7))
	most = minf(most, atan(v * v / (GRAVITY * (1.4 + 2.8 * wheelbase))))
	var by_lean := atan(v * v * bend / GRAVITY) / maxf(most, 0.02)
	var by_hand := atan(bend * wheelbase) / _steer_lock
	return clampf(lerpf(by_hand, by_lean, smoothstep(1.5, 5.0, v)), -1.0, 1.0)


func _help(_dt: float) -> void:
	pass


func _stability_control(_dt: float, throttle: float) -> float:
	return throttle


func _auto_reverse(_dt: float) -> void:
	if selector != Sel.DRIVE and throttle_input > 0.05 and not (downed or _off):
		select(Sel.DRIVE)


# ------------------------------------------------------------------------------------------------------------ the forces
## The springs work along the bike, the road pushes straight up: leaning over, the tire carries what is left when the side
## force has done its share.
func _prepare_wheels(dt: float, st: PhysicsDirectBodyState3D, xf: Transform3D, brake: float, handbrake: float) -> void:
	super(dt, st, xf, brake, handbrake)
	for i in 4:
		var w: Wheel = wheels[i]
		if w.contact:
			w.load = _upright(w, w.load * _soft, xf.basis.y, _planar[i])


static func _upright(w: Wheel, along: float, up: Vector3, planar: Vector3) -> float:
	return clampf((along - planar.dot(up)) / maxf(w.contact_normal.dot(up), 0.35), 0.0, along * 2.0 + 50.0)


func _apply_wheel_forces(dt: float, xf: Transform3D, up: Vector3) -> void:
	var push := _push(dt)
	for i in 4:
		var w: Wheel = wheels[i]
		_planar[i] = Vector3.ZERO
		if w.droop_pull > 0.0:
			apply_force(-up * w.droop_pull * _soft, w.global_position - xf.origin)
		if not w.contact:
			continue
		var planar := w.fwd_dir * (w.fx_sum / _substeps) + w.side_dir * (w.fy_sum / _substeps)
		var vp := w.fwd_dir * w.v_long + w.side_dir * w.v_lat
		var vs := vp.length()
		if vs > 1e-3:
			var dir := -vp / vs
			var opposing := planar.dot(dir)
			var most := (w.load / GRAVITY) * vs / dt
			if opposing > most:
				planar -= dir * (opposing - most)
		if not w.front and push != 0.0:
			planar += w.fwd_dir * clampf(push * 0.5, -w.load * 0.5, w.load * maxf(w.mu_now() * 0.95, 0.05))
		if not w.front and _bite > 0.0:
			planar += w.side_dir * clampf(-w.v_lat * mass * 5.0, -w.load, w.load) * _bite if _bite > 1.0 else w.side_dir * clampf(-w.v_lat * mass * 2.5, -w.static_load * 0.6, w.static_load * 0.6) * _bite
		_planar[i] = planar
		apply_force(w.contact_normal * _upright(w, w.body_force * _soft, up, planar) + planar, w.contact_point - xf.origin)


## Legs and motors in the wheel: N at the road.
func _push(dt: float) -> float:
	var how := String(bike.push)
	if how == "none" or not driven or _off or downed or cold:
		return 0.0
	var v := maxf(speed, 0.0)
	var out := 0.0
	var e: Array = bike.get("motor", bike.get("electric", []))
	if not e.is_empty() and fuel_l > 0.0:
		var k := throttle_input
		if how == "legs":
			k *= 0.8
		out = minf(float(e[1]), float(e[0]) / maxf(v, 1.0)) * k * clampf((float(e[2]) - v) * 0.7, 0.0, 1.0)
		if how == "electric" and throttle_input < 0.03 and v > 2.0:
			out -= mass * 0.45         # the motor brakes and charges
		fuel_l = maxf(fuel_l - absf(out) * v * dt / (2.2e6 if float(e[0]) > 5000.0 else 1.6e6 / maxf(fuel_tank, 1.0)), 0.0)
	if how != "legs":
		return out
	var gear := float(bike.gears[clampi(cog, 1, (bike.gears as Array).size()) - 1])
	var hard := clutch_input > 0.5 and legs > 0.02
	var turning := throttle_input > 0.02 or bool(row.shape.get("fixed", false)) and v > 0.3
	cadence = lerpf(cadence, v / gear * 60.0 if turning else 0.0, 1.0 - exp(-8.0 * dt))
	crank_at = fposmod(crank_at + cadence / 60.0 * TAU * dt, TAU)
	if throttle_input > 0.02 and brake_input < 0.1:
		var watts := (980.0 if hard else 330.0) * throttle_input * (1.0 - smoothstep(105.0, 145.0, v / gear * 60.0))
		out += minf(watts / maxf(v, 0.8), (900.0 if hard else 620.0) / gear)
	legs = clampf(legs + (-0.075 * throttle_input if hard and throttle_input > 0.1 else (0.012 if throttle_input > 0.5 else 0.045)) * dt, 0.0, 1.0)
	return out


# ------------------------------------------------------------------------------------------------------------ coming off
func _hold_on(dt: float) -> void:
	var r: Wheel = wheels[2]
	var fr: Wheel = wheels[0]
	_slid += dt
	_bitten = 0.0 if _bite > 1.0 else _bitten + dt
	_front_slid += dt
	if r.contact and speed > 5.0 and absf(r.v_lat) > maxf(absf(r.v_long) * 0.14, 1.2):
		_slid = 0.0
	if fr.contact and speed > 3.0 and (absf(fr.v_lat) > maxf(absf(fr.v_long) * 0.16, 1.2) or absf(fr.omega * fr.radius) < absf(fr.v_long) * 0.35):
		_front_slid = 0.0
	var why := ""
	if absf(lean) > FALLEN or absf(lean) > DRAG_AT and shell_contact.touching:
		why = "low"
	elif _bitten < 0.4 and (not r.contact or _roll * signf(lean) < -2.0) or _slid < 0.45 and _roll * signf(lean) < -SNAP and absf(lean) > 0.15 and speed > 6.0:
		why = "high"
	elif pitch > 1.25:
		why = "back"
	elif pitch < -0.95:
		why = "over"
	if why != "":
		throw(why)


func throw(why: String) -> void:
	if _off or not driven:
		return
	_off = true
	downed = true
	var v := linear_velocity
	match why:
		"high": v += Vector3.UP * 3.2 + global_transform.basis.x * signf(-_roll) * -1.5
		"over": v += Vector3.UP * 2.0
		"hit": v = _prev_velocity * 0.8 + Vector3.UP * 1.6
	threw.emit(why, v)


func _judge_hits(dt: float, v: Vector3) -> void:
	var lost := v - _prev_velocity
	super(dt, v)
	if driven and not _off and Vector2(lost.x, lost.z).length() > THROWN:
		throw("hit")


## Back on its wheels, whoever got hold of it.
func _pick_up(dt: float) -> void:
	if _up_t == 0.0:
		_from = quaternion
	_up_t = minf(_up_t + dt / RAISE, 1.0)
	var ahead := -(Basis(_from).z) * Vector3(1, 0, 1)
	var flat := Basis.looking_at(ahead.normalized() if ahead.length() > 0.2 else Vector3.FORWARD)
	var k := smoothstep(0.0, 1.0, _up_t)
	quaternion = _from.slerp(flat.get_rotation_quaternion(), k)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_velocity = Vector3.ZERO
	var ask := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, global_position + Vector3.DOWN * 1.5, 1, _exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	if not hit.is_empty():
		global_position.y = lerpf(global_position.y, (hit.position as Vector3).y + float(row.shape.ride) + 0.02, k)
	if _up_t >= 1.0:
		downed = false
		_up_t = 0.0
		for w in wheels:
			w.reset_state()
		forget_wheel_momentum()
		shell_contact.reset()


func park() -> void:
	if absf(speed) > 2.5:
		downed = true                  # nobody holds it
	reach_input = 0.0
	super()


func put(t: Transform3D) -> void:
	super(t)
	downed = false
	_off = false
	_aim = 0.0
	_roll = 0.0


# ------------------------------------------------------------------------------------------------------------- the rest
func _ask_cog(by: int) -> bool:
	var to := clampi(cog + by, 1, maxi((bike.gears as Array).size(), 1))
	if to == cog:
		return false
	cog = to
	gear_changed.emit(cog)
	return true


func shift_up() -> bool:
	return _ask_cog(1) if String(bike.push) == "legs" else (super() if manual() and String(bike.push) == "none" else false)


func shift_down() -> bool:
	return _ask_cog(-1) if String(bike.push) == "legs" else (super() if manual() and String(bike.push) == "none" else false)


func gear_now() -> int:
	return cog if String(bike.push) == "legs" else super()


## Gears to change by hand.
func manual() -> bool:
	return super() if String(bike.push) == "none" else String(bike.push) == "legs" and (bike.gears as Array).size() > 1


func gear_text() -> String:
	if String(bike.push) == "legs":
		return str(cog)
	return super() if manual() and String(bike.push) == "none" else "D"


func rpm() -> float:
	return cadence if String(bike.push) == "legs" else super()


## Moved from outside: it steers into its bend.
func follow(dt: float) -> void:
	super(dt)
	_posture(global_transform)
	var v := maxf(absf(speed), 2.0)
	var a := clampf(atan(wheelbase * GRAVITY * tan(clampf(lean, -1.0, 1.0)) / (v * v)), -_steer_lock, _steer_lock) if absf(speed) > 1.5 else -steer_input * -_steer_lock
	wheels[0].steer_angle = -a
	wheels[1].steer_angle = -a


func state() -> Dictionary:
	var s := super()
	s.merge({"downed": downed, "legs": legs, "cog": cog})
	return s


func restore(s: Dictionary) -> void:
	super(s)
	downed = bool(s.get("downed", false))
	legs = float(s.get("legs", 1.0))
	cog = int(s.get("cog", 1))
	for w in wheels:
		w.tyre_k_base = w.static_load / 0.007
		w.pressure_effects()
