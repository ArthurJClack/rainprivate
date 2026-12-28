extends RigidBody3D
## A car: Shitbox Rally's full simulation (docs/systems/cars.md). Seven rays a wheel, eight tire and drivetrain substeps
## a tick, everything that rolls, spins, heats up and breaks. No drawing here, that is src/view/car_view.gd.
##
## Whoever drives sets steer_input, throttle_input, brake_input, handbrake_input and clutch_input before the tick and
## calls shift_up / shift_down / select. What kind of gearbox it has is the car's: a manual only ever changes gear when
## it is told to, an automatic picks its own. Assists never change that.

const Wheel := preload("res://src/vehicles/car/wheel.gd")
const Drivetrain := preload("res://src/vehicles/car/drivetrain.gd")
const Fluids := preload("res://src/vehicles/car/fluids.gd")
const Brakes := preload("res://src/vehicles/car/brakes.gd")
const Shell := preload("res://src/vehicles/car/shell.gd")
const Damage := preload("res://src/vehicles/car/damage.gd")
const Hull := preload("res://src/vehicles/car/hull.gd")
const Steering := preload("res://src/vehicles/car/steering.gd")
const AutoBox := preload("res://src/vehicles/car/auto_box.gd")
const Under := preload("res://src/world/underfoot.gd")
const NATIVE := preload("res://src/vehicles/car/native/native.gd")
const NL := preload("res://src/vehicles/car/native/layout.gd")

enum Sel { PARK, REVERSE, NEUTRAL, DRIVE, MANUAL }
enum Sim { FULL, NEAR, FAR }        # how finely it is worked out: ours or close by, in sight, far off
const GRAVITY := 9.81
const RHO := 1.225                  # kg/m^3 the air numbers were set at
const SUBSTEPS := 8
const YAW_DRAG := 2.0
const PITCH_CL := 0.01              # Cl per degree of nose-up
const PITCH_FRONT := 0.65           # share of it at the front
const ROLL_K := 0.015               # lift lost per degree of roll
const PNEU_TRAIL := 0.25            # of the patch length
const LAYER := 16                   # vehicles
const STOP := 1 << 21               # what only cars run into: the stop at the end of a boat's deck
const MASK := 1 | 16 | 32 | STOP    # the world, cars, loose things. People stop at a car, a car doesn't at people

signal warned(kind: String)
signal impact(dv: float, local: Vector3)
signal gear_changed(gear: int)

var spec: Dictionary
var drivetrain := Drivetrain.new()
var wheels: Array[Wheel] = []
var fluids := Fluids.new()
var brakes_hyd := Brakes.new()
var damage: Damage = null
var shell_contact: Shell

# --- what the driver does
var steer_input := 0.0              # -1 left .. 1 right
var throttle_input := 0.0
var brake_input := 0.0
var handbrake_input := 0.0
var clutch_input := 0.0
var ignition := false               # the key held at START
var selector := Sel.PARK            # automatics and dual clutches; a manual has `drivetrain.gear` alone
var manual_mode := false            # this automatic lets you pick gears
var cold := false                  # no key, no wires: it won't start
var clamped := false               # a clamp on a wheel
var driven := false                 # someone is at the wheel
var bare := false                   # the test bench: whoever calls picks the gears of an automatic too

# --- help for the driver. None of it ever picks a gear for a manual
var auto_clutch := true
var clutch_assist := true
var allow_stall := false
var abs_on := false
var tc_on := false                  # on top of the car's own
var tc_room := 1.0                  # how much wheelspin it lets through
var factory_tc := true              # the car's own is left switched on
var esc := ""                       # "", "sport" or "full"
var auto_reverse := false           # an automatic goes into R when the brake is held at a standstill
var handbrake_clutch := true        # pulling the lever dips the clutch
var steer_help := 0.0               # 0 .. 1, src/vehicles/car/steering.gd
var stick := 0.0                    # what the thumb asks, before any shaping
var grip := 1.0                     # x the tires'
var steering := Steering.new()
var box: AutoBox = null             # an automatic's brain, see fit_box; null: a manual, or Shitbox Rally's own rule
var rig := Vector3.ZERO             # what a trailer needs to be backed up: m from the rear axle to the ball, m from there to its axle, rad folded. src/vehicles/towing/towing.gd
var trailing := 0.0                 # kg hanging on the hitch
var rolls := false                  # nobody in it, but it is being pulled: no brake on, out of gear
var deck_kg := 0.0                  # another car stands on it, its weight and where: src/vehicles/towing/towing.gd
var deck_at := Vector3.ZERO

# --- the car
var fuel_tank := 50.0
var fuel_l := 35.0
var thirst := 1.0                  # how many times what physics says it takes (src/vehicles/life/life.gd)
var motor: Array = []              # electric: [W, N at the road, m/s at most], [] = an engine
var light_mode := 0                 # 0 off, 1 low, 2 high
var twist_scale := 1.0
var _dry_mass := 1000.0
var _steer_lock := 0.6
var _ackermann := 0.6
var steer_play := 0.0
var _brake_torque := 1500.0
var _brake_bias := 0.66
var _handbrake_torque := 1400.0
var _rear_valve := true
var _tcs := false
var _drag := 0.4
var _lift_f := 0.0
var _lift_r := 0.0
var _axle_z := 1.25
var _rh_f := 1.2
var _rh_r := 0.8
var _q_area := 1.2
var _side_air := 2.0
var _side_arm := 0.5
var _arb_front := 8000.0
var _arb_rear := 4000.0
var _geo_lambda := 0.5
var _c0f := 0.1
var _c0r := 0.1
var air_rho := 1.2
var wheelbase := 2.5
var track_f := 1.45
var track_r := 1.45
var solid_rear := false
var _crank_axis := Vector3.BACK
var _kp_hub := 0.06
var rack_kss := 20000.0
var rack_scrub := 0.015
var rim_deg := 900.0
var _power_steering := true
var _cold_air := false
var ambient_c := 16.0

# --- what it is doing
var speed := 0.0                    # m/s forward
var airborne := false
var surface_under := "tarmac"
var wetness := 0.0
var air_speed := 0.0
var draft := 0.0                    # share of the air a car ahead takes for us: src/vehicles/cars.gd
var tcs_cut := 0.0
var esc_active := 0.0
var lift_front := 0.0
var lift_rear := 0.0
var asleep := false                 # parked and still: costs nothing until something touches it
var sim_level := Sim.FULL:
	set(v):
		if v != sim_level:
			sim_level = v
			_apply_sim_level()
var _substeps := SUBSTEPS
var _exclude: Array[RID] = []
var _prev_velocity := Vector3.ZERO
var _rack := 0.0
var _ambient := -1000.0
var _valve_k := 1.0
var _esc_bt := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _kp_steer := 0.0
var _kp_lat := 0.0
var _reverse_timer := 0.0
var _still := 0.0
var _g_horiz := 0.0
var _lat_g := 0.0
var _starve := 0.0
var cargo_kg := 0.0                # what lies in the trunk, and where: src/smuggling/loads.gd
var cargo_at := Vector3.ZERO
var _com := Vector3.ZERO
var _mass_t := 0.0
var _mech_cool := 0.0
var _hit_win := 0.0
var _hit_dv := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _steer_was := 0.0
var _caught := 9.0                  # s since the engine caught


## p_spec: data/car_specs/<id>.json. `rng_seed` decides how its hits break it: the same on every machine.
func setup(p_spec: Dictionary, rng_seed: int = 1) -> void:
	spec = p_spec
	_rng.seed = rng_seed
	drivetrain.setup(spec)
	drivetrain.gear_changed.connect(func(g: int) -> void: gear_changed.emit(g))
	var c: Dictionary = spec.car
	for k: String in ["dry_mass", "steer_lock", "ackermann", "brake_torque", "brake_bias", "handbrake_torque", "rear_valve", "tcs", "drag", "lift_f", "lift_r",
			"axle_z", "rh_f", "rh_r", "q_area", "side_air", "side_arm", "arb_front", "arb_rear", "geo_lambda", "c0f", "c0r"]:
		set("_" + k, c[k])
	for k: String in ["mass", "fuel_tank", "steer_play", "air_rho"]:
		set(k, c[k])
	fuel_l = fuel_tank * 0.7
	wheelbase = float(spec.wheelbase)
	track_f = float(spec.track[0])
	track_r = float(spec.track[1])
	solid_rear = bool(spec.solid_rear)
	_kp_hub = float(spec.kingpin)
	_crank_axis = _vec(spec.crank)
	rack_kss = maxf(float(spec.rack.kss), 1000.0)
	rack_scrub = float(spec.rack.scrub_r)
	rim_deg = float(spec.rack.rim_deg)
	_power_steering = String(spec.rack.assist_type) != "manual"
	_cold_air = bool(spec.cold_air)
	ambient_c = float(spec.ambient)
	fluids.setup(spec.fluids)
	fluids.ambient = ambient_c
	brakes_hyd.setup(spec.hyd)
	_twist_look()
	can_sleep = false
	continuous_cd = true
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.05
	contact_monitor = true
	max_contacts_reported = 6
	collision_layer = LAYER
	collision_mask = MASK
	var pm := PhysicsMaterial.new()
	pm.friction = 0.45
	pm.bounce = 0.05
	physics_material_override = pm
	Hull.build(self, spec.boxes, wheelbase)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = _vec(spec.com)
	_com = center_of_mass
	inertia = _vec(spec.inertia)
	for i in 4:
		wheels.append(_wheel(spec.front if i < 2 else spec.rear, i))
	Hull.guards(self, spec)
	shell_contact = Shell.new(self)
	_exclude = [get_rid()]
	damage = Damage.new()
	damage.setup(self, rng_seed)
	if not manual():
		selector = Sel.PARK


## All of the car's boxes in one, its own space.
func body_box() -> AABB:
	var out := AABB()
	for b: Dictionary in spec.boxes:
		var size := _vec(b.size)
		var one := AABB(_vec(b.offset) - size * 0.5, size)
		out = one if out.size == Vector3.ZERO else out.merge(one)
	return out


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _wheel(s: Dictionary, i: int) -> Wheel:
	var w := Wheel.new()
	w.name = ["FL", "FR", "RL", "RR"][i]
	w.front = i < 2
	w.left = i % 2 == 0
	const NUMBERS := ["radius", "width", "inertia", "max_length", "spring_k", "bump_damp", "rebound_damp", "damp_knee", "damp_slow", "bump_fast", "rebound_fast",
		"bumpstop_k", "packer", "preload_n", "driven", "grip_scale", "nominal_load", "ref_load", "static_load", "unsprung_mass", "brake_cap", "psi_rec", "psi_cold",
		"camber", "toe", "caster", "roll_gain", "bump_camber", "comp0", "bump_toe", "brake_toe", "lat_toe", "geo_rc_k", "geo_tan", "tread_mm"]
	for k: String in NUMBERS:
		w.set(k, s[k])
	var p := _vec(s.position)
	w.position = p if w.left else Vector3(-p.x, p.y, p.z)
	w.brake_fade = Vector2(float(s.brake_fade[0]), float(s.brake_fade[1]))
	w.tyre_window = Vector2(float(s.window[0]), float(s.window[1]))
	w.tyre = s.tyre
	w.psi_set = w.psi_cold
	w.apply_carcass()
	w.susp_length = w.max_length
	var kin: Dictionary = {}
	for k: String in s.kin:
		var v: Variant = s.kin[k]
		kin[k] = PackedFloat32Array(v as Array) if v is Array else int(v)
	w.kin = kin
	add_child(w)
	return w


func _apply_sim_level() -> void:
	_substeps = [SUBSTEPS, 4, 2][sim_level]
	drivetrain.torsion = sim_level == Sim.FULL
	for w in wheels:
		w.rays = Wheel.RAY_SETS[sim_level]
		w.susp_substeps = [8, 8, 4][sim_level]


# ----------------------------------------------------------------------------------------------------------- gears
## You change the gears of this one.
func manual() -> bool:
	return drivetrain.box_kind in ["synchro", "dog", "seq"]


func gear_now() -> int:
	return drivetrain.pending_gear if drivetrain.is_shifting() else drivetrain.gear


## P R N D and numbers, for the dash.
func gear_text() -> String:
	var g := gear_now()
	if manual():
		return "R" if g < 0 else ("N" if g == 0 else str(g))
	return ["P", "R", "N", "D%d" % maxi(g, 1), ("M%d" if manual_mode else "L%d") % maxi(g, 1)][selector]


## The automatic this model left the factory with (data/vehicles/gearboxes.json).
func fit_box(model: String) -> void:
	if manual() or not motor.is_empty() or not drivetrain.box_kind in ["auto", "dct"]:
		return
	box = AutoBox.new()
	box.setup(drivetrain, AutoBox.style_of(model, drivetrain.box_kind))


## True if the lever moved.
func shift_up() -> bool:
	return _ask(1)


func shift_down() -> bool:
	return _ask(-1)


func _ask(by: int) -> bool:
	var g := gear_now()
	if manual():
		return ask_gear(clampi(g + by, -1, drivetrain.gears.size()))
	if manual_mode and selector >= Sel.DRIVE:
		# The lever over to M, or the paddles.
		selector = Sel.MANUAL
		var to := clampi(g + by, 1, drivetrain.gears.size())
		var revs := absf(speed) / maxf(wheels[2].radius, 0.1) * drivetrain.gear_ratio(to) * 60.0 / TAU
		return revs < drivetrain.rev_limit and drivetrain.shift_to(to, speed)      # it won't let you blow it up
	return select(clampi(selector + by, Sel.PARK, Sel.MANUAL if box != null else Sel.DRIVE))


## The lever of an automatic. P and R only at a crawl.
func select(to: int) -> bool:
	if manual() or to == selector or (to == Sel.PARK and absf(speed) > 1.5) or (to == Sel.REVERSE and speed > 2.5) or (to >= Sel.DRIVE and speed < -2.5):
		return false
	if to == Sel.MANUAL and not manual_mode and box == null:
		return false
	selector = to as Sel
	match to:
		Sel.REVERSE:
			drivetrain.shift_to(-1, speed)
		Sel.PARK, Sel.NEUTRAL:
			drivetrain.shift_to(0, speed)
		_:
			if gear_now() < 1:
				drivetrain.shift_to(1, speed)
	return true


## The lever of a manual to gear g (-1 reverse, 0 neutral). With the clutch up and the revs wrong it grinds and stays out.
func ask_gear(g: int) -> bool:
	if not manual():
		return false
	var now := gear_now()
	if g == now:
		return false
	if drivetrain.box_kind == "seq" and g > 0 and now > 0:
		g = now + signi(g - now)
	if g == -1 and speed > 0.6:
		damage.grind.emit(0.5)           # no synchro on reverse
		return false
	if not damage.allow_shift(g, auto_clutch or clutch_input > 0.6):
		return false
	return drivetrain.shift_to(g, speed)


## Turns the key off.
func engine_off() -> void:
	drivetrain.running = false
	drivetrain._starter = 0.0
	drivetrain._auto_crank = -1.0


## Left where it is: P, or in neutral on the handbrake.
func park() -> void:
	driven = false
	steer_input = 0.0
	throttle_input = 0.0
	brake_input = 0.0
	clutch_input = 0.0
	ignition = false
	if manual():
		drivetrain.shift_to(0, speed)
	elif absf(speed) < 1.5:
		selector = Sel.PARK
		drivetrain.shift_to(0, speed)


# ---------------------------------------------------------------------------------------------------------- the tick
func _physics_process(dt: float) -> void:
	if asleep:
		if sleeping:
			return
		asleep = false
		_still = 0.0
	step(dt)


func step(dt: float) -> void:
	var auto_box := not manual() and not bare
	var on_clutch: bool = auto_clutch or not manual()
	var throttle := throttle_input
	var brake := brake_input
	var handbrake := handbrake_input
	if driven and (steer_help > 0.0 or rig.y > 0.0):
		_help(dt)
	if driven and not (drivetrain.running or not _power_steering):
		# The pump stopped with the engine: slow going at the rim.
		steer_input = move_toward(_steer_was, steer_input, dt * lerpf(1.1, 6.0, smoothstep(2.0, 20.0, absf(speed))))
	_steer_was = steer_input
	if auto_box:
		if auto_reverse and driven:
			_auto_reverse(dt)
			if selector == Sel.REVERSE:
				throttle = brake_input
				brake = throttle_input
		if box != null:
			box.hold = selector == Sel.MANUAL and not manual_mode
			box.tick(dt, throttle if drivetrain.running else 0.0, brake, speed, wheels[2].radius, selector == Sel.DRIVE or box.hold, mass + trailing)
			if selector == Sel.MANUAL and manual_mode and gear_now() > 1 and speed * drivetrain.gear_ratio(gear_now() - 1) / maxf(wheels[2].radius, 0.1) < drivetrain.idle_rpm * 1.5 * TAU / 60.0:
				drivetrain.shift_to(gear_now() - 1, speed)      # it won't let you stall it either
			# Paddles left alone at a steady cruise: it takes over again, like the real ones.
			if selector == Sel.MANUAL and manual_mode and drivetrain.since_shift > 10.0 and throttle < 0.5 and rpm() < drivetrain.rev_limit * 0.45:
				selector = Sel.DRIVE
		elif selector == Sel.DRIVE:
			drivetrain.update_auto(throttle, absf(speed) / maxf(wheels[2].radius, 0.1))
	if rolls and not driven:
		pass
	elif not driven and not bare:
		handbrake = 1.0
	elif selector == Sel.PARK and auto_box:
		handbrake = maxf(handbrake, 1.0)       # the pawl
	elif auto_box and handbrake > 0.5 and throttle < 0.05 and absf(speed) < 2.0:
		brake = maxf(brake, 0.3)               # or the front axle of a truck in D drags the locked rear one along
	if clamped:                              # it jams against the body: nothing turns
		handbrake = 1.0
		brake = 1.0
	if not cold and not drivetrain.running and (ignition or (throttle_input > 0.02 and on_clutch)):
		drivetrain.crank()
	if not drivetrain.running:
		throttle = 0.0
		_caught = 0.0
	elif _caught < 0.7 and not bare:        # ours, not in the recordings
		# It catches and flares: the idle valve is wide open for a moment, or it would die again at once.
		if _caught == 0.0:
			drivetrain.omega_e = maxf(drivetrain.omega_e, drivetrain.idle_rpm * 0.9 * TAU / 60.0)
			drivetrain._man = 0.2
		_caught += dt
		throttle = maxf(throttle, 0.16 * (1.0 - _caught / 0.7) + 0.02)
	var clutch := clutch_input
	if handbrake_input > 0.05 and drivetrain.layout != "FWD" and handbrake_clutch:
		clutch = maxf(clutch, clampf(handbrake_input * 1.5, 0.0, 1.0))
	if not bare and drivetrain.running and throttle < 1.0:
		# With a clutch only as far as it is in: pulling away the help reads the pedal for its revs.
		throttle = lerpf(throttle, Drivetrain.breath(throttle, rpm() / maxf(drivetrain.rev_limit, 1.0)), 1.0 if drivetrain.tc_k > 0.0 else drivetrain.engagement)
	throttle = _traction_control(dt, throttle)
	throttle = _stability_control(dt, throttle)
	throttle = _shift_throttle(throttle, on_clutch)
	if box != null:
		throttle = maxf(throttle, box.creep) * (1.0 - box.cut)
	drivetrain.update(dt)

	wetness = Under.wetness
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	var on := 0
	for w in wheels:
		if w.contact:
			on += 1
	var mu := shell_contact.tick(st, on, wetness, surface_under)
	if absf(physics_material_override.friction - mu) > 0.01:
		physics_material_override.friction = mu
	var xf := global_transform
	var up := xf.basis.y
	speed = -linear_velocity.dot(xf.basis.z)
	_steer_wheels(dt, xf)

	var space := get_world_3d().direct_space_state
	var contacts := 0
	for w in wheels:
		if w.cast(space, _exclude, up, dt):
			contacts += 1
	airborne = contacts == 0
	_anti_roll(wheels[0], wheels[1], _arb_front)
	_anti_roll(wheels[2], wheels[3], _arb_rear)
	_prepare_wheels(dt, st, xf, brake, handbrake)
	_chassis_twist(dt)
	_live_axle()
	_most_under()

	var h := dt / _substeps
	drivetrain.clutch_assist = clutch_assist
	drivetrain.pedal_hands = driven
	drivetrain.set_active_inputs(dt, throttle, brake, handbrake, steer_input, speed, surface_under)
	drivetrain.prep_substeps(wheels)
	var stalls := allow_stall and not on_clutch
	if not _native_substeps(h, dt, throttle, clutch, on_clutch, stalls):
		for w: Wheel in wheels:
			w.prep_substeps(h, dt)
			w.compute_tire_force()
		for i in _substeps:
			drivetrain.step(h, wheels, throttle, clutch, on_clutch, stalls)
			for w: Wheel in wheels:
				w.integrate(i < _substeps - 1)
	_engine_upkeep(dt, throttle)
	_update_temperatures(dt)
	_apply_wheel_forces(dt, xf, up)
	_wheel_reaction(dt, xf)
	_settle(dt, xf)
	_intake_air(dt)
	var v := linear_velocity
	_apply_aero(xf, v)
	_judge_hits(dt, v)
	_prev_velocity = v
	_rest(dt, v)


func _help(dt: float) -> void:
	steering.help(dt, self)


const CALM_V := 3.0                # m/s it has to be under
const RUB := 0.35                  # share of the sideways creep of an axle that goes every step


## A tire that hardly rolls is a spring sideways, and one worked out sixty times a second pushes a little too late every time:
## a light car, or one that stands high, would rock a few millimeters at a red light for good. The rubber rubs that away.
func _settle(dt: float, xf: Transform3D) -> void:
	if bare or asleep:
		return
	var calm := 1.0 - linear_velocity.length() / CALM_V
	if calm <= 0.0:
		return
	var com := xf.basis * center_of_mass
	var side := xf.basis.x
	for a: int in [0, 2]:
		var l: Wheel = wheels[a]
		var r: Wheel = wheels[a + 1]
		if not l.contact or not r.contact:
			continue
		var at := (l.contact_point + r.contact_point) * 0.5 - xf.origin
		var arm := at - com
		var v := (linear_velocity + angular_velocity.cross(arm)).dot(side)
		var turn := xf.basis.transposed() * arm.cross(side)
		var give := 1.0 / mass + turn.x * turn.x / inertia.x + turn.y * turn.y / inertia.y + turn.z * turn.z / inertia.z
		var most := (l.load + r.load) * 0.2 * dt
		apply_impulse(side * clampf(-v * RUB * calm / give, -most, most), at)


## Parked, engine off and still for a second: asleep until something bumps it.
func _rest(dt: float, v: Vector3) -> void:
	if driven or bare or drivetrain.running or v.length() > 0.12 or angular_velocity.length() > 0.12 or airborne:
		_still = 0.0
		return
	if wheels.any(func(w: Wheel) -> bool: return w.leak > 0.5):      # still sinking onto a rim
		return
	_still += dt
	if _still > 1.0:
		asleep = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_prev_velocity = Vector3.ZERO
		sleeping = true


func wake() -> void:
	asleep = false
	_still = 0.0
	sleeping = false


## The surface most wheels are on.
func _most_under() -> void:
	var best := 0
	for i in 4:
		if not wheels[i].contact:
			continue
		var n := 0
		for w in wheels:
			n += int(w.contact and w.surface == wheels[i].surface)
		if n > best:
			best = n
			surface_under = wheels[i].surface


func _engine_upkeep(dt: float, throttle: float) -> void:
	var la := global_transform.basis.inverse() * (linear_velocity - _prev_velocity) / dt / GRAVITY
	_g_horiz = lerpf(_g_horiz, minf(Vector2(la.x, la.z).length(), 3.0), clampf(dt * 5.0, 0.0, 1.0))
	_lat_g = lerpf(_lat_g, absf(la.x), clampf(dt * 5.0, 0.0, 1.0))
	fluids.g_horiz = _g_horiz
	fluids.air_rho = air_rho
	fluids.step(dt, drivetrain.running, maxf(drivetrain.engine_torque * drivetrain.omega_e, 0.0), drivetrain.rpm(), drivetrain.redline, speed)
	drivetrain.health = fluids.power_factor()
	if fluids.seized and not drivetrain.seized:
		drivetrain.seized = true
		drivetrain.running = false
		warned.emit("seized")
	_fuel(dt)
	if damage != null:
		damage.tick(dt, throttle)
	if drivetrain.over_rev > 0.0 and fluids.breaks:
		fluids.wear = minf(fluids.wear + drivetrain.over_rev * 0.8 * dt, 1.0)


## 9.4e-5 l a second per kW, plus what idling takes. Nearly empty, long corners uncover the pickup.
func _fuel(dt: float) -> void:
	if fuel_l <= 0.0:
		return
	if drivetrain.running:
		fuel_l = maxf(fuel_l - (maxf(drivetrain.engine_torque * drivetrain.omega_e, 0.0) / 1000.0 * 9.4e-5 + 0.00025) * thirst * dt, 0.0)
	_starve = _starve + dt if fuel_l < 4.0 and _lat_g > 0.55 else maxf(_starve - dt * 2.0, 0.0)
	if _starve > 0.4:
		drivetrain.health *= 0.25 if fmod(_starve, 0.3) < 0.15 else 0.7
	if fuel_l <= 0.0:
		drivetrain.fuel_out = true
		drivetrain.running = false
		warned.emit("out_of_fuel")
	_mass_t -= dt
	if _mass_t <= 0.0:
		_mass_t = 1.0
		mass = _dry_mass + fuel_l * 0.74 + cargo_kg + deck_kg
		var com := _com.lerp(cargo_at, cargo_kg / mass).lerp(deck_at, deck_kg / mass)
		if not com.is_equal_approx(center_of_mass):
			center_of_mass = com


func damage_engine() -> void:
	fluids.wear = 1.0
	fluids.seized = true
	drivetrain.seized = true
	fuel_l = 0.0
	drivetrain.fuel_out = true


func refuel(liters: float) -> void:
	fuel_l = minf(fuel_l + liters, fuel_tank)
	drivetrain.fuel_out = fuel_l <= 0.0


func _judge_hits(dt: float, v: Vector3) -> void:
	var by := v - _prev_velocity
	var dv := by.length()
	_mech_cool -= dt
	if dv < 1.6 and _hit_win <= 0.0:
		return
	var l := global_transform.basis.inverse() * by
	if dv > 1.6:
		impact.emit(dv, l)
		if damage != null and _mech_cool <= 0.0:
			_mech_cool = 0.25
			damage.on_body_hit(l, dv)
	# Radiator and sump: one roll per collision, on all the speed it took.
	if dv > 4.0 and _hit_win <= 0.0:
		_hit_win = 0.25
		_hit_dv = Vector3.ZERO
	if _hit_win > 0.0:
		_hit_dv += Vector3(absf(l.x), maxf(l.y, 0.0), maxf(l.z, 0.0))
		_hit_win -= dt
		if _hit_win <= 0.0:
			fluids.hit(_hit_dv, _rng)


## Something soft held it for a moment and took this much speed off it, m/s in its own space: a post that bent. What a hard
## bump does in one step.
func gave(l: Vector3) -> void:
	var dv := l.length()
	if dv > 1.6 and damage != null:
		damage.on_body_hit(l, dv)
	if dv > 4.0:
		fluids.hit(Vector3(absf(l.x), maxf(l.y, 0.0), maxf(l.z, 0.0)), _rng)


## Moved from outside (src/vehicles/cars.gd): the wheels turn and steer along, nothing is worked out.
func follow(dt: float) -> void:
	steer_input = clampf(steer_input, -1.0, 1.0)
	for w in wheels:
		w.omega = speed / maxf(w.radius, 0.1)
		w.spin_angle = fposmod(w.spin_angle + w.omega * dt, TAU)
		w.steer_angle = -steer_input * _steer_lock if w.front else 0.0
		w.susp_length = w.max_length - w.comp0
		w.contact = true


## Set down somewhere, standing still. Local coordinates.
func put(t: Transform3D) -> void:
	global_transform = t
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_velocity = Vector3.ZERO
	drivetrain.boost = 0.0
	drivetrain._shaft = 0.0
	forget_wheel_momentum()
	shell_contact.reset()
	for w in wheels:
		w.reset_state()
	reset_physics_interpolation()
	wake()


## Put there and still on the move, its wheels turning as fast as it rolls.
func carry_on(t: Transform3D, v: Vector3, spin: Vector3) -> void:
	put(t)
	linear_velocity = v
	angular_velocity = spin
	_prev_velocity = v
	var ahead := -v.dot(t.basis.z)
	for w in wheels:
		w.omega = ahead / maxf(w.radius, 0.1)


func forget_wheel_momentum() -> void:
	_l_ready = false
	_l_debt = Vector3.ZERO
	_le_ready = false


func rpm() -> float:
	return drivetrain.rpm()


## Everything that makes this car the car it is now, for saves and for handing it to another machine.
func state() -> Dictionary:
	return {"fluids": fluids.state(), "damage": damage.state(), "fuel": fuel_l, "gear": gear_now(), "sel": selector, "running": drivetrain.running, "rpm": rpm(),
		"lights": light_mode, "oil": box.oil_c if box != null else 0.0, "wheels": wheels.map(func(w: Wheel) -> Array: return [w.tread_mm, w.psi_cold, w.leak, w.rim_bend, w.bent_toe, w.bent_camber, w.tyre_temp, w.brake_temp, w.omega])}


func restore(s: Dictionary) -> void:
	fluids.setup(spec.fluids, s.fluids)
	fluids.ambient = ambient_c
	damage.restore(s.damage)
	fuel_l = float(s.fuel)
	drivetrain.fuel_out = fuel_l <= 0.0
	light_mode = int(s.lights)
	if box != null:
		box.oil_c = maxf(float(s.get("oil", 60.0)), 20.0)
	selector = int(s.sel) as Sel
	drivetrain.gear = int(s.gear)
	drivetrain.pending_gear = drivetrain.gear
	drivetrain.shift_timer = 0.0
	drivetrain.running = bool(s.running)
	drivetrain.omega_e = float(s.rpm) * TAU / 60.0
	for i in 4:
		var w: Wheel = wheels[i]
		var a: Array = s.wheels[i]
		w.tread_mm = float(a[0])
		w.psi_cold = float(a[1])
		w.leak = float(a[2])
		w.rim_bend = float(a[3])
		w.bent_toe = float(a[4])
		w.bent_camber = float(a[5])
		w.set_tyre_temp(float(a[6]))
		w.brake_temp = float(a[7])
		w.omega = float(a[8])
		w.flat = w.psi_cold < 10.0
		w.update_alignment()
	_ambient = ambient_c


# ------------------------------------------------------------------------------------------------ ported from car.gd
## The links' share of the load transfer, from last tick's tire forces. Sideways through each
## axle's roll center: the axle's whole side force x rc / track moves from the inside tire to the
## outside one without going through the springs (no net lift, like a panhard bar). Fore-aft
## through the arms' instant centers: front, braking lifts the nose and drive pulls it down; rear,
## drive lifts the tail and braking pulls it down.
func _geo_jacks(xf: Transform3D) -> void:
	var right := xf.basis.x
	var fwd := -xf.basis.z
	var n := float(_substeps)
	var lat := [0.0, 0.0, 0.0, 0.0]
	var lon := [0.0, 0.0, 0.0, 0.0]
	for k in 4:
		var w: Wheel = wheels[k]
		if w.contact and w.load > 0.0:
			var f := w.fwd_dir * (w.fx_sum / n) + w.side_dir * (w.fy_sum / n)
			lat[k] = f.dot(right)
			lon[k] = f.dot(fwd)
	# The roll moment the links carry, shared between the axles the way the springs and bars share
	# the rest (_geo_lambda): the body rolls less, but each axle ends up with the same load transfer
	# as before, so every car keeps the balance it was tuned with.
	var m_geo := 0.0
	for axle in 2:
		var tr := absf(wheels[axle * 2].position.x) * 2.0
		m_geo += (float(lat[axle * 2]) + float(lat[axle * 2 + 1])) * wheels[axle * 2].geo_rc_k * 0.5 * tr
	for axle in 2:
		var l: Wheel = wheels[axle * 2]
		var r: Wheel = wheels[axle * 2 + 1]
		# Side force towards +x (right) loads the left tire: the body is pushed the other way.
		var share := _geo_lambda if axle == 0 else 1.0 - _geo_lambda
		var dw: float = m_geo * share / maxf(absf(l.position.x) * 2.0, 0.5)
		for k in 2:
			var w: Wheel = l if k == 0 else r
			if not w.contact or w.load <= 0.0:
				w.geo_jack = 0.0
				continue
			var fl: float = lon[axle * 2 + k]
			var j := (dw if k == 0 else -dw) + (fl if not w.front else -fl) * w.geo_tan
			var cap := w.load * 0.8
			w.geo_jack = clampf(j, -cap, cap)


const SHIFT_MATCH_RPM := 400.0


## The game works the throttle through a gear change when it works the clutch: off for an upshift until the revs match,
## a blip for a downshift.
func _shift_throttle(throttle: float, auto_clutch: bool) -> float:
	var d := drivetrain
	if not auto_clutch or not d.running or not d.is_shifting() or d.pending_gear <= 0 \
			or d.tc_k > 0.0 or d.flat_shift or d.pedal_own or d.shift_from <= 0:
		return throttle
	var want: float = d.box_out * absf(d.gear_ratio(d.pending_gear)) / maxf(float(d.final_drive), 0.01) * 60.0 / TAU
	if want < float(d.idle_rpm):
		return throttle       # pulling away / crawling: the clutch slips it in from idle anyway
	var match_thr := clampf((want - rpm()) / SHIFT_MATCH_RPM, 0.0, 1.0)
	if d.pending_gear > d.shift_from:
		return minf(throttle, match_thr)
	return maxf(throttle, match_thr * 0.7)


var _nbuf := PackedFloat64Array()


## The tire / drivetrain substeps in the C++ core: the wheels and the drivetrain are copied into its
## buffer, it runs prep_substeps + compute_tire_force for each wheel and then the substep loop, and
## what they wrote is copied back. False = no core (or it refused the buffer): nothing was changed,
## the scripts run instead.
func _native_substeps(h: float, dt: float, throttle: float, clutch: float, auto_clutch: bool, allow_stall: bool) -> bool:
	var nat: RefCounted = NATIVE.core()
	if nat == null or wheels.size() != 4:
		return false
	var b := _nbuf
	if b.size() != NL.BUF_SIZE:
		b.resize(NL.BUF_SIZE)
	var dt_: Drivetrain = drivetrain
	dt_.npack(b, _substeps, h, dt, throttle, clutch, auto_clutch, allow_stall)
	var o := NL.C_SIZE
	for w: Wheel in wheels:
		w.npack(b, o, dt_._driven.has(w))
		o += NL.W_SIZE
	var r: PackedFloat64Array = nat.call(&"car_substeps", b, dt_.curve_rpm, dt_.curve_on, dt_.curve_off, dt_.gears)
	if r.size() != NL.BUF_SIZE:
		return false
	_nbuf = r
	o = NL.C_SIZE
	for w: Wheel in wheels:
		w.nunpack(r, o)
		o += NL.W_SIZE
	dt_.nunpack(r)
	return true


## Traction control (factory, or the tc_assist driving aid): the throttle after its cut.
func _traction_control(dt: float, throttle: float) -> float:
	# The car's own, and the driving aid on any car. Neither slams it shut: they hold the slip near what the tires use.
	var factory := _tcs and factory_tc
	if factory or tc_on:
		# Allowed spin: a slip ratio at speed, a few m/s of absolute wheel speed when slow (a car
		# pulling away on gravel always spins a bit), more on loose ground where the tires have to dig.
		# Digging is a low-speed thing, so at speed loose ground only gets a little more than tarmac
		# (its grip peaks at ~14 % slip): it used to allow 42 %, way past the peak, so a big-torque
		# car on gravel sat at 40 % wheelspin in every gear and swapped ends.
		var over := 0.0
		for w in wheels:
			if w.driven and w.contact:
				var vw := w.omega * w.radius - absf(w.v_long)
				var allow := maxf(absf(w.v_long) * (0.12 + 0.06 * w.cover), 1.2 + 2.5 * w.cover) * (1.0 if factory else tc_room)
				over = maxf(over, (vw - allow) / allow)
		# Proportional, like the real systems: trims torque to hold the slip near the limit instead
		# of slamming the throttle shut, and it never pulls the engine down below where it makes its
		# torque (that's what bogged the car down on hills and gravel).
		var keep := smoothstep(drivetrain.idle_rpm * 1.4, drivetrain.idle_rpm * 3.2, rpm())
		# The keyboard aid may cut deeper: a key can't feather the throttle by itself.
		var want := clampf(over * 0.8, 0.0, 0.8 if tc_on and not factory else 0.6) * keep
		tcs_cut = move_toward(tcs_cut, want, dt * (5.0 if want > tcs_cut else 2.5))
		throttle *= 1.0 - tcs_cut
	else:
		tcs_cut = 0.0
	return throttle


## Stability control (`esc`). Like the real thing
## (ESC / VSC): it compares the yaw rate the car has with the one the front wheels and the grip ask
## for. Tail coming round faster than asked (oversteer, or the body slip past its room): it brakes
## the outside front and trims the throttle, which swings the nose back out of the spin. Nose not
## coming round (understeer): a touch of brake on the inside rear and less throttle. Sport lets the
## car slide a good way first, full steps in early; both give loose ground more room, where a slide
## is how the car turns. Never with the handbrake held (a flick still throws the tail out), behind
## the pace or below walking-ish speeds. Touches only brakes and throttle, never the tires.
const ESC_MODES := {
	#         yaw slack (rad/s)  slip room (rad)  brake share per rad/s  max brake share
	"sport": [0.35,              0.26,            1.2,                   0.55],
	"full":  [0.12,              0.10,            1.4,                   0.6],
}
const ESC_V0 := 5.0             # m/s: off below this, fully on 4 m/s later
func _stability_control(dt: float, throttle: float) -> float:
	var m: Array = ESC_MODES.get(esc, [])
	var want := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var cut := 0.0
	var xf := global_transform
	var v := xf.basis.inverse() * linear_velocity
	var fwd := -v.z
	if not m.is_empty() and driven \
			and handbrake_input < 0.05 and fwd > ESC_V0 and wheels.size() == 4 \
			and (wheels[0].contact or wheels[1].contact) and (wheels[2].contact or wheels[3].contact):
		var on := smoothstep(ESC_V0, ESC_V0 + 4.0, fwd)
		var loose := 0.0
		var mu := 0.0
		for w in wheels:
			loose += w.cover * 0.25
			mu += w.mu_now() * 0.25
		var wide := lerpf(1.0, 1.4, smoothstep(0.15, 0.6, loose))
		var slack: float = float(m[0]) * wide
		var wb: float = wheelbase
		# Steer units: + = right. The yaw turns +y = left.
		var r := -angular_velocity.dot(xf.basis.y)
		var delta := -0.5 * (wheels[0].steer_angle + wheels[1].steer_angle)
		var r_max := mu * 9.81 / fwd
		var r_ref := clampf(fwd * tan(delta) / wb, -r_max, r_max)
		var over := 0.0
		if absf(r) > 0.05:
			# Same way as asked: only the part past it. The other way (countersteering and still
			# rotating, or no lock at all): all of it.
			var same := signf(r) == signf(r_ref) and absf(r_ref) > 0.03
			over = maxf(absf(r) - (absf(r_ref) if same else 0.0) - slack, 0.0)
			# Travel off to the left while turning right = the tail is out.
			var tail := -atan2(v.x, fwd) * signf(r)
			over += maxf(tail - float(m[1]) * wide, 0.0) * 2.0
		var under := 0.0
		if absf(r_ref) > 0.08 and over <= 0.0 and signf(r) != -signf(r_ref):
			under = maxf(absf(r_ref) - absf(r) - slack * 1.5, 0.0)
		var gain: float = m[2]
		var top: float = m[3]
		if over > 0.0:
			# The outside front: turning right (r > 0) that's the left one (index 0).
			want[0 if r > 0.0 else 1] = clampf(over * gain, 0.0, top) * on
			cut = clampf(over * 1.5, 0.0, 0.7) * on
		elif under > 0.0:
			# The inside rear: a right turn's is the right one (index 3).
			want[3 if r_ref > 0.0 else 2] = clampf(under * gain * 0.5, 0.0, top * 0.5) * on
			cut = clampf(under * 0.8, 0.0, 0.5) * on
	esc_active = 0.0
	for i in 4:
		_esc_bt[i] = move_toward(_esc_bt[i], want[i], dt * (6.0 if want[i] > _esc_bt[i] else 3.0))
		esc_active = maxf(esc_active, _esc_bt[i])
	return throttle * (1.0 - cut)


const KP_COMPLIANCE := 0.00025     # rad at the road wheel per N m about the kingpins
const KP_MAX := 0.035
const KP_LAT_MAX := 0.06


## The front tires' forces twist each wheel about its kingpin, and rack, column and bushings give a little: torque steer,
## the tug of a split surface, the snatch out of a puddle, and most of a road car's understeer.
func _kingpin_steer(dt: float) -> float:
	var want := 0.0
	var want_lat := 0.0
	if sim_level == Sim.FULL:
		var scrub := rack_scrub
		var mz := 0.0
		for i in 2:
			var w: Wheel = wheels[i]
			if not w.contact:
				continue
			var fx: float = w.fx_sum / maxf(_substeps, 1)
			# A rearward pull on the left wheel turns the wheels left (+ = right, as steering_rack.gd).
			mz += fx * (_kp_hub if fx > 0.0 and w.driven else scrub) * (1.0 if w.left else -1.0)
		want = clampf(mz * KP_COMPLIANCE, -KP_MAX, KP_MAX) * clampf(absf(speed) / 3.0, 0.0, 1.0)
		want_lat = clampf(_aligning_kp() / rack_kss, -KP_LAT_MAX, KP_LAT_MAX) * clampf(absf(speed) / 3.0, 0.0, 1.0)
	_kp_steer = lerpf(_kp_steer, want, 1.0 - exp(-dt / 0.04))
	# (The linkage is a spring: it gives as fast as the tires load it, and they have their own lag.
	# A slow filter here let the wheels bite first and back off after, a kick in the yaw on turn-in.)
	_kp_lat = lerpf(_kp_lat, want_lat, 1.0 - exp(-dt / 0.015))
	return _kp_steer + _kp_lat


## Aligning torque about the kingpins, N m, + turns the wheels right.
func _aligning_kp() -> float:
	var mz := 0.0
	var vsign := -1.0 if speed < -0.5 else 1.0
	for i in 2:
		var w: Wheel = wheels[i]
		if not w.contact:
			continue
		var fy: float = w.fy_sum / maxf(_substeps, 1)
		mz += -fy * (_pneu_trail(w) + w.radius * tan(deg_to_rad(clampf(w.caster, 0.0, 12.0)))) * vsign
	return mz


## A tire's pneumatic trail right now (m): how far behind the middle of the patch its side force
## acts. A quarter of the patch at small slip, gone at the grip peak.
func _pneu_trail(w: Wheel) -> float:
	var x: float = absf(atan(w.slip_lat)) / maxf(w._peak_angle, 0.02)
	var t0: float = w.patch_len * PNEU_TRAIL
	return w.trail_mix(_trail(x, t0), t0)


static func _trail(x: float, t0: float) -> float:
	var th := minf(x, 1.0)
	var tp := t0 * pow(1.0 - th, 3.0) / maxf(1.0 - th + th * th / 3.0, 0.05)
	return tp - t0 * 0.1 * minf((x - 1.0) / 0.4, 1.0) if x > 1.0 else tp


## Steering input -> road wheel angles (rack play, damage, Ackermann), plus camber from body roll.
func _steer_wheels(dt: float, xf: Transform3D) -> void:
	# --- steering with Ackermann geometry (positive input = right turn = negative yaw)
	# Play: the rack only follows once the input has taken up the slack, and inside the slack the
	# self-centring of the tires drifts it back towards straight ahead. None at full lock.
	# A bent rack (car_damage.gd): the wheels point off to one side with the wheel straight, there's
	# more slack, and less lock.
	var s_in := steer_input + (damage.rack_pull if damage else 0.0)
	var band := (steer_play + (damage.rack * 0.04 if damage else 0.0)) * (1.0 - absf(steer_input))
	_rack = move_toward(_rack, 0.0, dt * clampf(absf(speed) / 15.0, 0.0, 1.0) * 0.08)
	_rack = clampf(_rack, s_in - band, s_in + band)
	var delta_base := _rack * _steer_lock * (damage.steer_lock_k() if damage else 1.0)
	var wb := wheelbase
	var tf := track_f
	var d_left := delta_base
	var d_right := delta_base
	if absf(delta_base) > 0.001:
		var turn_r := wb / tan(absf(delta_base))
		var inner := atan(wb / maxf(turn_r - tf * 0.5, 0.1))
		var outer := atan(wb / (turn_r + tf * 0.5))
		var s := signf(delta_base)
		d_right = s * lerpf(absf(delta_base), inner if s > 0 else outer, _ackermann)
		d_left = s * lerpf(absf(delta_base), outer if s > 0 else inner, _ackermann)
	for w in wheels:
		w.update_dyn_toe(dt, _substeps)
	var kp := _kingpin_steer(dt)
	wheels[0].steer_angle = -(d_left + kp) + wheels[0].toe_steer()
	wheels[1].steer_angle = -(d_right + kp) + wheels[1].toe_steer()
	wheels[2].steer_angle = wheels[2].toe_steer()
	wheels[3].steer_angle = wheels[3].toe_steer()
	# Body roll for the camber: how far the car's up leans towards its right, against the road the
	# wheels are on (their last contact normals), not against the sky: on a banked bend or a crowned
	# road a car sitting square on its springs has no camber change at all (measured against the
	# sky, every banked corner read as the tires leaning into it, and a cambered straight as roll).
	var road_up := Vector3.ZERO
	for w in wheels:
		if w.contact:
			road_up += w.contact_normal
	road_up = road_up.normalized() if road_up.length_squared() > 0.01 else Vector3.UP
	var roll_deg := rad_to_deg(asin(clampf(xf.basis.x.dot(road_up) * -1.0, -1.0, 1.0)))
	for w in wheels:
		w.body_roll = roll_deg
		w.update_alignment()


## Per wheel, before the tire forces: contact frame + patch velocity, surface, brake torque (bias,
## rear valve, handbrake, ABS, fade).
func _prepare_wheels(dt: float, st: PhysicsDirectBodyState3D, xf: Transform3D, brake: float, handbrake: float) -> void:
	var rear_k := _rear_brake_valve(dt)
	var bias := _brake_bias
	_geo_jacks(xf)
	var p_line := brakes_hyd.step(dt, brake, drivetrain)
	for wi in wheels.size():
		var w: Wheel = wheels[wi]
		w.suspension_force(dt)
		var steer_basis := xf.basis * Basis(Vector3.UP, w.steer_angle + w.camber_steer)
		var fwd_raw := -steer_basis.z
		if w.contact:
			var n := w.contact_normal
			w.side_dir = fwd_raw.cross(n).normalized()
			w.fwd_dir = n.cross(w.side_dir)
			var v := st.get_velocity_at_local_position(w.contact_point - xf.origin)
			w.v_long = v.dot(w.fwd_dir)
			w.v_lat = v.dot(w.side_dir)
		else:
			w.fwd_dir = fwd_raw
			w.side_dir = steer_basis.x
			w.v_long = 0.0
			w.v_lat = 0.0
		w.prepare_surface(wetness)
		w._mu *= grip
		w._mu_l *= grip
		w._stud_mu *= grip
		var bt := p_line * _brake_torque * (bias if w.front else (1.0 - bias) * rear_k) * 0.5
		w.hb_share = 0.0
		if not w.front and handbrake > 0.0:
			var hb := handbrake * _handbrake_torque * 0.5
			bt += hb
			w.hb_share = hb / maxf(bt, 1.0)
		var esc_bt := (_esc_bt[wi] if wi < 4 else 0.0) * _brake_torque * 0.5
		bt += esc_bt
		if abs_on and w.contact and (brake > 0.05 or esc_bt > 1.0):
			bt *= w.abs_modulate(dt)
		else:
			w.abs_gain = 1.0
		w.brake_torque = bt * w.brake_fade_factor() * brakes_hyd.wheel_k(wi, w, dt)
		w.fx_sum = 0.0
		w.fy_sum = 0.0


## Brake and tire temperatures against the air.
func _update_temperatures(dt: float) -> void:
	if _ambient < -100.0:
		_ambient = ambient_c
		for w in wheels:
			w.brake_temp = _ambient + 15.0
			w.set_tyre_temp(_ambient + 5.0)
		brakes_hyd.setup(spec.hyd, _ambient)
	fluids.ambient = _ambient
	for w in wheels:
		w.update_thermal(dt, _ambient, speed, w.fx_sum / _substeps, w.fy_sum / _substeps)
	brakes_hyd.thermal(dt, wheels, _ambient)


## Each wheel's suspension and tire force onto the body, capped so friction never overshoots.
func _apply_wheel_forces(dt: float, xf: Transform3D, up: Vector3) -> void:
	for w in wheels:
		# A hub run out onto its top-out rubber (a crest, a wheel over a drop) tugs the body down.
		if w.droop_pull > 0.0:
			apply_force(-up * w.droop_pull, w.global_position - xf.origin)
		if not w.contact:
			continue
		var planar := w.fwd_dir * (w.fx_sum / _substeps) + w.side_dir * (w.fy_sum / _substeps)
		var vp := w.fwd_dir * w.v_long + w.side_dir * w.v_lat
		var vs := vp.length()
		if vs > 1e-3:
			# Never let friction push harder than needed to stop this corner within one tick.
			var dir := -vp / vs
			var opposing := planar.dot(dir)
			var max_opposing := (w.load / GRAVITY) * vs / dt
			if opposing > max_opposing:
				planar -= dir * (opposing - max_opposing)
		apply_force(up * w.body_force + planar, w.contact_point - xf.origin)
		# The tire's own aligning moment: its side force acts a pneumatic trail behind the middle of
		# the patch, so every tire is also twisting the car back towards where it is going (a little
		# understeer from the fronts, a little stability from the rears, both gone at the limit).
		apply_torque(w.contact_normal * (w.fy_sum / _substeps) * _pneu_trail(w))
		# A tire going sideways through water ploughs it. Rolling straight through is the drag in prepare_surface.
		if w.feature_water > 0.004:
			var u := -w.side_dir * w.v_lat
			u.y = 0.0
			var ul := u.length()
			if ul > 0.05:
				var area := w.width * minf(w.feature_water, w.radius)
				var fw := u * (0.5 * 1000.0 * 1.0 * area * ul)
				var cap := w.load * 0.6 + 200.0
				if fw.length() > cap:
					fw = fw.normalized() * cap
				apply_force(fw, w.contact_point - xf.origin)


## How much of the air ahead a car `ahead` m in front of our nose spares us: its wake is about a car wide and closes again
## over a few lengths. off: m to the side, width: its own, share: its speed over ours.
static func wake_of(ahead: float, off: float, width: float, share: float) -> float:
	if ahead <= 0.0 or ahead > 45.0:
		return 0.0
	return 0.45 * exp(-ahead / 11.0) * clampf(1.0 - absf(off) / (width * (0.55 + ahead * 0.012)), 0.0, 1.0) * clampf(share, 0.0, 1.0)


## Drag, lift per axle and side air. Still air until there is weather.
func _apply_aero(xf: Transform3D, v: Vector3) -> void:
	air_speed = v.length()
	var air_k := air_rho / RHO * (1.0 - draft)
	# Meeting the air at an angle it is a worse shape: a held slide costs speed.
	var lat := xf.basis.x.dot(v)
	var yaw_k := 1.0 + YAW_DRAG * lat * lat / maxf(air_speed * air_speed, 1.0)
	apply_central_force(-v * air_speed * _drag * air_k * yaw_k)
	var v_fwd := maxf(-xf.basis.z.dot(v), 0.0)
	var q := v_fwd * v_fwd * air_k
	var dcl := Vector2.ZERO
	if sim_level != Sim.FAR and q > 100.0:
		dcl = _aero_attitude(xf, v, v_fwd)
	lift_front = (_lift_f + _q_area * dcl.x) * q
	lift_rear = (_lift_r + _q_area * dcl.y) * q
	if q > 1.0:
		apply_force(xf.basis.y * lift_front, xf.basis * Vector3(0.0, 0.0, -_axle_z))
		apply_force(xf.basis.y * lift_rear, xf.basis * Vector3(0.0, 0.0, _axle_z))
	if absf(lat) > 0.5:
		apply_force(-xf.basis.x * (_side_air * air_rho / RHO * lat * absf(lat)), -xf.basis.z * _side_arm)


## How the car's attitude to the road and the air changes its lift: the
## change in Cl at [front, rear]. Ride height from each axle's travel against where it sits at rest
## (off the ground it's all the way up), nose-up to the air from the airflow over the body, and roll
## from the body's lean. Capped well inside what the car's own numbers are.
func _aero_attitude(xf: Transform3D, v_air: Vector3, v_fwd: float) -> Vector2:
	var cf := 0.0
	var cr := 0.0
	for w in wheels:
		var c := w.compression if w.contact else 0.0
		if w.front:
			cf += c * 0.5
		else:
			cr += c * 0.5
	var dh_f := clampf(_c0f - cf, -0.08, 0.06)
	var dh_r := clampf(_c0r - cr, -0.08, 0.06)
	var dcf := _rh_f * dh_f
	var dcr := _rh_r * dh_r
	# Angle of attack: the body nose-up to the air it's moving through (+), in degrees.
	var aoa := clampf(rad_to_deg(atan2(-xf.basis.y.dot(v_air), maxf(v_fwd, 1.0))), -6.0, 6.0)
	dcf += PITCH_CL * aoa * PITCH_FRONT
	dcr += PITCH_CL * aoa * (1.0 - PITCH_FRONT)
	# Rolled on its springs: everything the air does at each end (lift or downforce) shrinks a little.
	var roll := rad_to_deg(absf(wheels[0].compression - wheels[1].compression + wheels[2].compression - wheels[3].compression) \
		* 0.5 / maxf(absf(wheels[0].position.x) * 2.0, 0.5))
	var keep := clampf(1.0 - ROLL_K * roll, 0.8, 1.0)
	var base_f := _lift_f / _q_area
	var base_r := _lift_r / _q_area
	dcf -= (base_f + dcf) * (1.0 - keep)
	dcr -= (base_r + dcr) * (1.0 - keep)
	return Vector2(clampf(dcf, -0.2, 0.15), clampf(dcr, -0.2, 0.15))


var _l_wheels := Vector3.ZERO        # the wheels' spin momentum last tick
var _l_ready := false
var _l_debt := Vector3.ZERO          # what the cap held back
const WHEEL_TORQUE_CAP := 3500.0
const WHEEL_DEBT_MAX := 900.0


## The wheels are four flywheels. Their spin angular momentum only changes if the body puts a
## torque on them, and the body gets the opposite: turn in at speed and the gyroscopic torque
## leans the car a touch; in the air, braking the spinning wheels pitches the nose down and
## flooring it lifts it - the real way to steer a car in the air. (On the ground the tire forces,
## applied at the contact patch, already carry the steady part; this is what's left over.)
func _wheel_reaction(dt: float, xf: Transform3D) -> void:
	if sim_level == Sim.FAR:
		_l_ready = false
		_le_ready = false
		return
	var l := Vector3.ZERO
	for w in wheels:
		# Spin axis: the wheel's own left-right axis, steered with it. Rolling forward (-Z) is a
		# rotation about -X (right-hand rule), hence the minus.
		var axle := xf.basis * Basis(Vector3.UP, w.steer_angle) * Vector3.RIGHT
		l += axle * (-w.omega * w.inertia)
	if _l_ready:
		# What the wheels gave up or took on this tick, plus whatever the cap held back from the last
		# ones. A hard stamp on the brake in the air stops the wheels in under a tenth of a second,
		# more than the cap passes in one go; the rest used to be thrown away, so most of the nose-down
		# never arrived. Now it is paid out over the next few ticks: all of it, just not as one kick.
		var want := -(l - _l_wheels) + _l_debt
		var tau := (want / dt).limit_length(WHEEL_TORQUE_CAP)
		apply_torque(tau)
		_l_debt = (want - tau * dt).limit_length(WHEEL_DEBT_MAX)
	_l_wheels = l
	_l_ready = true
	_engine_reaction(dt, xf)


const ENGINE_TORQUE_CAP := 900.0
var _le := Vector3.ZERO
var _le_ready := false
var _le_w := 0.0


## The flywheel is a fifth one: change the revs and the body twists the other way round the crank.
func _engine_reaction(dt: float, xf: Transform3D) -> void:
	var l := xf.basis * _crank_axis * (drivetrain.omega_e * drivetrain.engine_inertia)
	if _le_ready and absf(drivetrain.omega_e - _le_w) < 150.0:
		apply_torque((-(l - _le) / dt).limit_length(ENGINE_TORQUE_CAP))
	_le = l
	_le_w = drivetrain.omega_e
	_le_ready = true


## Load-sensing rear brake valve.
## Road cars don't send the rears a fixed share of the pedal: a valve on the rear axle (an LSPV on
## older cars, EBD on newer ones) cuts the rear pressure as weight comes off the back, so the rears
## don't lock before the fronts. Without it a hard stop - worse downhill, where the slope moves even
## more weight forward - locked the rears and the car swapped ends. The rears get at most ~90 % of
## their load share of the braking (last tick's wheel loads, smoothed over ~0.08 s).
func _rear_brake_valve(dt: float) -> float:
	if not _rear_valve:
		return 1.0
	var lf: float = wheels[0].load + wheels[1].load
	var lr: float = wheels[2].load + wheels[3].load
	var k := 1.0
	if lf + lr > 100.0:
		k = clampf(0.9 * lr / (lf + lr) / maxf(1.0 - _brake_bias, 0.05), 0.3, 1.0)
	_valve_k = lerpf(_valve_k, k, 1.0 - exp(-dt / 0.08))
	return _valve_k


const TWIST_ZETA := 0.06
var _twist := 0.0                    # front of the shell against the rear, rad
var _twist_w := 0.0
var _twist_k := 573000.0
var _twist_i := 40.0
var _twist_c := 300.0


## Creased in a crash it gives more.
func _twist_look() -> void:
	var knm := float(spec.twist[0]) * twist_scale
	_twist_k = knm * 1000.0 * 57.2958
	var wn := TAU * clampf(10.0 + 0.8 * knm, 12.0, 35.0)
	_twist_i = _twist_k / (wn * wn)
	_twist_c = 2.0 * TWIST_ZETA * sqrt(_twist_k * _twist_i)


## The shell is a lightly damped spring between the axles: a soft old car shakes through its body.
func _chassis_twist(dt: float) -> void:
	var m_f := (wheels[0].body_force - wheels[1].body_force) * track_f * 0.5
	var m_r := (wheels[2].body_force - wheels[3].body_force) * track_r * 0.5
	var m := (m_f - m_r) * 0.5
	var den := _twist_i + dt * _twist_c + dt * dt * _twist_k
	_twist_w = (_twist_i * _twist_w + dt * (m - _twist_k * _twist)) / den
	_twist += dt * _twist_w
	if absf(_twist) > 0.03:
		_twist = clampf(_twist, -0.03, 0.03)
		_twist_w = 0.0
	wheels[0].flex_off = -_twist * track_f * 0.25
	wheels[1].flex_off = _twist * track_f * 0.25
	wheels[2].flex_off = _twist * track_r * 0.25
	wheels[3].flex_off = -_twist * track_r * 0.25


## A live rear axle: the propshaft's torque tries to turn the whole axle housing
## the other way, which loads one rear tire and unloads the other - the right rear goes light and
## spins first under power - and rolls the body the opposite way through the engine mounts.
func _live_axle() -> void:
	if drivetrain.layout != "RWD" or not solid_rear:
		return
	if drivetrain.gear_ratio() == 0.0:
		return
	# The propshaft carries the gearbox's output, before the final drive multiplies it: the wheel
	# torque over the final drive ratio.
	var t_ds := drivetrain.shaft_torque / maxf(drivetrain.final_drive * drivetrain.efficiency, 0.1)
	var tr := track_r
	var df := clampf(t_ds / tr, -wheels[3].load, wheels[3].load)
	wheels[2].load += df
	wheels[3].load = maxf(wheels[3].load - df, 0.0)
	# The gearbox is bolted to the body, which takes the same torque the other way.
	apply_torque(global_transform.basis.z * (t_ds))


var _iat := 25.0                     # what the engine breathes, C
var _bay_soak := 0.0


func _intake_air(dt: float) -> void:
	var amb := _ambient
	var still := 1.0 - smoothstep(3.0, 22.0, absf(speed))
	_bay_soak += (still - _bay_soak) * (1.0 - exp(-dt / (40.0 if still > _bay_soak else 10.0)))
	var cool_t: float = fluids.coolant_temp
	var bay := amb + (cool_t - amb) * 0.45 * _bay_soak
	var t := lerpf(amb, bay, 0.25 if _cold_air else 0.6)
	var tb: Dictionary = drivetrain.turbo
	if not tb.is_empty():
		t += drivetrain.boost * 75.0 * (1.0 - float(tb.get("intercooler", 0.55)))
	_iat = lerpf(_iat, t, clampf(dt / 3.0, 0.0, 1.0))
	drivetrain.iat = clampf((273.15 + 25.0) / (273.15 + _iat), 0.82, 1.12)


func _anti_roll(l: Wheel, r: Wheel, k: float) -> void:
	var f := (l.compression - r.compression) * k
	l.arb_force = f if l.contact else 0.0
	r.arb_force = -f if r.contact else 0.0


## An automatic, with the help on: brake held at a standstill puts it in R, any gas puts it back in D.
func _auto_reverse(dt: float) -> void:
	var slow := absf(speed) < 1.0
	if selector != Sel.REVERSE and slow and brake_input > 0.5 and throttle_input < 0.05:
		_reverse_timer += dt
		if _reverse_timer > 0.35:
			select(Sel.REVERSE)
			_reverse_timer = 0.0
	elif selector != Sel.DRIVE and selector != Sel.MANUAL and slow and throttle_input > 0.1:
		select(Sel.DRIVE)
	else:
		_reverse_timer = 0.0
