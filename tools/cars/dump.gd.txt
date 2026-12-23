extends Node3D
## Writes each car's settled physics numbers, and a drive of each on a flat pad to compare a port with.
const IDS := ["crownvic", "corolla", "civic_ek", "wrx_wagon", "s13_240sx", "sierra_04", "astro_awd_99", "camaro", "volvo240", "grand_cherokee_98", "gtr_r35", "datsun510"]
const W := ["radius", "width", "inertia", "max_length", "spring_k", "bump_damp", "rebound_damp", "damp_knee", "damp_slow", "bump_fast", "rebound_fast", "bumpstop_k", "packer", "preload_n", "driven", "grip_scale", "nominal_load", "ref_load", "static_load", "unsprung_mass", "tyre_c", "brake_cap", "psi_rec", "psi_cold", "camber", "toe", "caster", "roll_gain", "bump_camber", "comp0", "bump_toe", "brake_toe", "lat_toe", "geo_rc_k", "geo_tan", "tread_mm"]
const KIN := ["hs", "us", "cam", "toe", "dx", "dz", "toe0", "nu"]
const DRV := ["torque_scale", "idle_rpm", "rev_limit", "redline", "engine_inertia", "reverse_ratio", "final_drive", "efficiency", "tc_k", "tc_tr", "shift_time", "box_kind", "clutch_capacity", "lash_deg", "shaft_k", "layout", "front_diff", "rear_diff", "center_diff", "turbo", "lc_rpm", "als", "flat_shift", "air"]
const CAR := ["mass", "_dry_mass", "fuel_tank", "_steer_lock", "_ackermann", "steer_play", "_brake_torque", "_brake_bias", "_handbrake_torque", "_rear_valve", "_tcs", "_drag", "_lift_f", "_lift_r", "_axle_z", "_rh_f", "_rh_r", "_q_area", "_side_air", "_side_arm", "_arb_front", "_arb_rear", "_geo_lambda", "_c0f", "_c0r", "air_rho"]
const FL := ["_power_kw", "_liters", "_core_m2", "_foul", "_clutch_fan", "_air_cooled", "_c_engine", "_baffle", "_cool_k"]
const HY := ["booster", "ratio", "fluid_bp", "line_tau", "pad_cold", "pad_warm_t"]
var car: Car
var out := {}
var trace: Array = []
var i := -1
var tick := 0

static func plain(v: Variant) -> Variant:
	if v is Vector3: return [v.x, v.y, v.z]
	if v is Vector2: return [v.x, v.y]
	if v is Array or v is PackedFloat32Array or v is PackedFloat64Array: return Array(v).map(func(x): return plain(x))
	if v is StringName: return String(v)
	if v is Dictionary:
		var d := {}
		for k in v: d[k] = plain(v[k])
		return d
	return v

func take(o: Object, keys: Array) -> Dictionary:
	var d := {}
	for k: String in keys: d[k] = plain(o.get(k))
	return d

func _ready() -> void:
	Settings.data.gameplay.merge({"transmission": "manual", "auto_clutch": true, "allow_stall": false, "clutch_assist": true, "tc_assist": "off", "esc": "off", "steer_assist": 0.0, "abs": false, "abs_auto": false, "traction_control": true, "handbrake_clutch": true}, true)
	Engine.physics_ticks_per_second = 60
	var pad := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 2, 4000)
	cs.shape = box
	cs.position.y = -1
	pad.add_child(cs)
	pad.set_meta("surface", "tarmac")
	pad.set_meta("drivable", true)
	add_child(pad)
	_next()

func _next() -> void:
	if car: car.free()
	i += 1
	if i >= IDS.size():
		var f := FileAccess.open("/tmp/cars_dump.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "", false, true))
		f.close()
		print("DUMP done")
		get_tree().quit()
		return
	var id: String = IDS[i]
	var def: Dictionary = Game.get_car(id).duplicate(true)
	if id == "gtr_r35": def.gearbox_kind = "dct"; def.shift_time = 0.08
	if id == "datsun510":
		def = preload("res://src/data/upgrades.gd").apply(def, {"engine": "stage2", "gearbox": "sequential", "brakes": "sport", "suspension": "sport", "clutch": "uprated", "diff": "plated", "cage": "half", "tyre": "falcon_rt615k"})
		def.gears = [2.9, 2.05, 1.6, 1.28, 1.05]
		def.wheel_width = 0.195
	car = Car.new()
	car.player_controlled = false
	car._setup_physics(def)
	car._build_wheels()
	car.damage = null
	add_child(car)
	var d := {"def": {}, "car": take(car, CAR), "com": plain(car.center_of_mass), "inertia": plain(car.inertia), "drive": take(car.drivetrain, DRV), "fluids": take(car.fluids, FL), "hyd": take(car.brakes_hyd, HY)}
	for k in ["dimensions", "collision", "wheelbase", "track_front", "track_rear", "rear_axle", "kingpin_offset", "steering", "name", "engine", "tyre", "gearbox_kind", "color", "engine_transverse", "drivetrain"]:
		if def.has(k): d.def[k] = plain(def[k])
	d.engine = {"rpm": plain(car.drivetrain.curve_rpm), "on": plain(car.drivetrain.curve_on), "off": plain(car.drivetrain.curve_off), "gears": plain(car.drivetrain.gears)}
	d.crank = plain(car._crank_axis)
	var rk: Object = car._rack_sim()
	d.rack = take(rk, ["rim_deg", "kss", "scrub_r", "assist_type"])
	d.twist = [preload("res://src/car/chassis.gd").knm_deg(def, 1.0), preload("res://src/car/chassis.gd").twist_hz(preload("res://src/car/chassis.gd").knm_deg(def, 1.0))]
	d.ambient = car._stage_ambient()
	for ax in 2:
		var w: Wheel = car.wheels[ax * 2]
		var ww := take(w, W)
		ww.position = plain(w.position)
		ww.brake_fade = plain(w.brake_fade)
		ww.window = plain(w.tyre_window)
		ww.tyre = plain(w.tyre)
		ww.kin = take_kin(w.kin)
		d["front" if ax == 0 else "rear"] = ww
	out[id] = d
	car.global_position = Vector3(0, 0.75, 0)
	car.reset_physics_interpolation()
	tick = 0
	trace = []
	out[id].trace = trace
	print("DUMP ", id, " mass ", car.mass, " box ", car.drivetrain.box_kind, " tc_k ", car.drivetrain.tc_k)

func take_kin(k: Dictionary) -> Dictionary:
	var d := {}
	if not k.is_empty():
		for n: String in KIN: d[n] = plain(k[n])
	return d

func _physics_process(_dt: float) -> void:
	if car == null: return
	var t := tick / 60.0
	if tick % 30 == 0:
		var p := car.global_position
		trace.append([p.x, p.y, p.z, car.speed, car.drivetrain.rpm(), car.drivetrain.gear, car.wheels[0].load, car.wheels[3].load, rad_to_deg(car.rotation.y)])
	if t >= 32.0:
		_next()
		return
	tick += 1
	# 1 s settle, 12 s flat out, 3 s of brakes, 5 s of throttle and steering, slide, hard stop
	var c := car
	c.throttle_input = 0.0; c.brake_input = 0.0; c.steer_input = 0.0; c.handbrake_input = 0.0; c.clutch_input = 0.0
	if t < 1.0:
		c.brake_input = 1.0
	elif t < 13.0:
		c.throttle_input = 1.0
	elif t < 15.0:
		c.brake_input = 0.45
	elif t < 19.0:
		c.throttle_input = 0.35; c.steer_input = 0.12
	elif t < 23.0:
		c.throttle_input = 0.5; c.steer_input = -0.2
	elif t < 24.0:
		c.steer_input = -0.35; c.handbrake_input = 1.0
	elif t < 27.0:
		c.throttle_input = 0.6; c.steer_input = 0.1
	else:
		c.brake_input = 1.0
	if c.throttle_input > 0.0 and c.drivetrain.gear == 0 and not c.drivetrain.is_shifting():
		c.drivetrain.shift_to(1, c.speed)
	c.drivetrain.update_auto(c.throttle_input, absf(c.speed) / maxf(c.wheels[2].radius, 0.1))
