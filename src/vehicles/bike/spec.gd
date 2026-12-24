extends RefCounted
## From a row of data/bikes.json to the numbers src/vehicles/car/car.gd runs on (the same shape as data/car_specs/<id>.json).
##
## A bike is worked out as a car whose left and right wheels stand in the same place: each axle is one tire cut in two, so
## the compiled tire and drivetrain core runs it as it is. What keeps it up is in bike.gd.

const RIDER := 78.0                # kg, dressed
const G := 9.81
## The rubber by surface, x what the ground gives. As data/car_specs.
const RUBBER := {
	"sport": {"category": "sport", "tarmac": 1.0, "wet": 0.95, "gravel": 0.72, "dirt": 0.7, "sand": 0.6, "mud": 0.5, "snow": 0.6, "ice": 0.8, "stiff": 1.1, "water": 5.0, "tread_mm": 5.0},
	"touring": {"category": "touring", "tarmac": 0.98, "wet": 0.98, "gravel": 0.9, "dirt": 0.9, "sand": 0.8, "mud": 0.75, "snow": 0.8, "ice": 0.85, "stiff": 0.98, "water": 6.0, "tread_mm": 6.0},
	"trail": {"category": "trail", "tarmac": 0.96, "wet": 0.97, "gravel": 1.12, "dirt": 1.15, "sand": 1.0, "mud": 1.0, "snow": 1.0, "ice": 0.88, "stiff": 0.92, "water": 6.5, "tread_mm": 9.0},
	"knobby": {"category": "knobby", "tarmac": 0.88, "wet": 0.86, "gravel": 1.35, "dirt": 1.45, "sand": 1.35, "mud": 1.5, "snow": 1.2, "ice": 0.9, "stiff": 0.85, "water": 7.0, "tread_mm": 14.0},
	"slick": {"category": "road", "tarmac": 1.0, "wet": 0.9, "gravel": 0.7, "dirt": 0.72, "sand": 0.5, "mud": 0.5, "snow": 0.55, "ice": 0.7, "stiff": 1.1, "water": 9.0, "tread_mm": 1.5}}


static func build(row: Dictionary) -> Dictionary:
	var b: Dictionary = row.bike
	var shape: Dictionary = row.shape
	var ride := float(shape.ride)
	var mass := float(b.mass)
	var wb := float(b.wheelbase)
	var all := mass + RIDER
	# Where the weight is with someone on it, which is what springs and tires are set up for.
	var seat := Vector2(float(shape.seat[0]) - 0.08, float(shape.seat[1]) + 0.28)
	var cg := (Vector2(float(b.cg[0]), float(b.cg[1])) * mass + seat * RIDER) / all
	var share := clampf(0.5 - cg.x / wb, 0.3, 0.65)      # of the weight on the front
	var rf := float(b.wheels[0])
	var rr := float(b.wheels[1])
	var ff := float(b.brakes[0]) * rf
	var fr := float(b.brakes[1]) * rr
	var engine := String(b.push) == "none"
	var kw := float(b.power[0]) / 1000.0 if engine else 1.0
	var torque := float(b.torque[0]) if engine else 5.0
	var liters := maxf(kw / 90.0, 0.05)
	var open := {"type": "open", "preload": 0.0, "ramp": 0.0, "viscous": 0.0}
	return {
		"size": [float(shape.width), float(shape.height), float(shape.back) - float(shape.nose)],
		"boxes": [{"size": [float(shape.width) * 0.6, float(shape.height) - 0.2, float(shape.back) - float(shape.nose)],
			"offset": [0.0, 0.2 + (float(shape.height) - 0.2) * 0.5 - ride, (float(shape.back) + float(shape.nose)) * 0.5]}],
		"wheelbase": wb, "track": [0.0, 0.0], "solid_rear": false, "kingpin": 0.0,
		"car": {"mass": mass, "dry_mass": mass - float(b.tank) * 0.74, "fuel_tank": float(b.tank), "steer_lock": deg_to_rad(float(b.lock)), "ackermann": 0.0, "steer_play": 0.0,
			"brake_torque": ff + fr, "brake_bias": ff / (ff + fr), "handbrake_torque": fr, "rear_valve": false, "tcs": String(b.abs) == "lean",
			"drag": float(b.drag) * 0.6, "lift_f": 0.0, "lift_r": 0.0, "axle_z": wb * 0.5, "rh_f": 0.0, "rh_r": 0.0, "q_area": 0.4, "side_air": 0.4, "side_arm": 0.0,
			"arb_front": 0.0, "arb_rear": 0.0, "geo_lambda": 0.5, "c0f": 0.0, "c0r": 0.0, "air_rho": 1.2},
		"com": [0.0, float(b.cg[1]) - ride, float(b.cg[0])],
		"inertia": inertia(row, 0),
		"drive": {"torque_scale": 1.0, "idle_rpm": float(b.idle), "rev_limit": float(b.red) * 1.03, "redline": float(b.red), "engine_inertia": clampf(torque * 0.00028, 0.004, 0.06),
			"reverse_ratio": 2.5, "final_drive": float(b.primary) * float(b.final), "efficiency": 0.93, "tc_k": _converter(b) if String(row.gearbox) == "automatic" and engine else 0.0, "tc_tr": 1.0,
			"shift_time": float(b.shift), "box_kind": "auto" if String(row.gearbox) == "automatic" and engine else "seq", "clutch_capacity": torque * 1.6, "lash_deg": 0.8, "shaft_k": 9000.0,
			"layout": "RWD", "front_diff": open, "rear_diff": open, "center_diff": {"type": "viscous", "split": 0.5, "viscous": 60.0}, "turbo": {}, "lc_rpm": 0.0, "als": 0.0, "flat_shift": false, "air": 1.0},
		"fluids": {"power_kw": kw, "liters": liters, "core_m2": 0.02 + kw * 0.0032, "foul": 0.1, "clutch_fan": false, "air_cooled": false, "c_engine": 4.0 + mass * 0.09, "baffle": 1.0, "cool_k": 1.0},
		"hyd": {"booster": false, "ratio": 1.0, "fluid_bp": 190.0, "line_tau": 0.03, "pad_cold": 0.95, "pad_warm_t": 80.0},
		"engine": _curve(b, torque),
		"crank": [1, 0, 0],
		"rack": {"rim_deg": 90.0, "kss": 20000.0, "scrub_r": 0.0, "assist_type": "manual"},
		"twist": [20.0, 10.0], "cold_air": false, "ambient": 16.0,
		"front": _wheel(b, 0, all * share * G * 0.5, ride, wb),
		"rear": _wheel(b, 1, all * (1.0 - share) * G * 0.5, ride, wb)}


## [pitch, yaw, roll] in kg m2 with `n` people on it.
static func inertia(row: Dictionary, n: int) -> Array:
	var b: Dictionary = row.bike
	var m := float(b.mass)
	var wb := float(b.wheelbase)
	return [m * wb * wb * 0.13 + 14.0 * n + 1.0, m * wb * wb * 0.12 + 5.0 * n + 1.0, m * 0.055 + 9.0 * n + 0.6]


## The converter of a scooter stands in for its belt and centrifugal clutch: it takes up at a third of the revs.
static func _converter(b: Dictionary) -> float:
	return float(b.red) * 0.52 * TAU / 60.0 / sqrt(maxf(float(b.torque[0]) * 0.85, 0.5))


static func _curve(b: Dictionary, torque: float) -> Dictionary:
	if String(b.push) != "none":
		return {"rpm": [500.0, 2000.0], "on": [1.0, 1.0], "off": [-0.5, -0.5], "gears": [1.0]}
	var red := float(b.red)
	var peak := float(b.torque[1])
	var at := float(b.power[1])
	var top := float(b.power[0]) / (at * TAU / 60.0)      # torque where the power peaks
	var points := [[0.0, torque * 0.45], [peak * 0.35, torque * 0.72], [peak * 0.7, torque * 0.93], [peak, torque], [at, top], [red, top * at / red * 0.93], [red * 1.12, top * 0.4]]
	var out := {"rpm": [], "on": [], "off": [], "gears": b.gears}
	for i in 14:
		var r := lerpf(float(b.idle) * 0.7, red * 1.1, i / 13.0)
		var t := 0.0
		for k in range(1, points.size()):
			if r <= float(points[k][0]) or k == points.size() - 1:
				t = remap(minf(r, float(points[k][0])), float(points[k - 1][0]), float(points[k][0]), float(points[k - 1][1]), float(points[k][1]))
				break
		out.rpm.append(r)
		out.on.append(t)
		out.off.append(-torque * (0.05 + 0.17 * r / red))
	return out


## Half of a tire: two of these stand in each other. load: N on it at rest.
static func _wheel(b: Dictionary, i: int, load_: float, ride: float, wb: float) -> Dictionary:
	var r := float(b.wheels[i])
	var travel := float(b.travel)
	var m := load_ / G
	var hz := 2.3 if travel > 0.08 else 4.5
	var k := m * pow(TAU * hz, 2.0)
	var sag := load_ / k
	var long := maxf(travel, 0.05) + 0.03
	var weight := (0.9 + float(b.mass) * 0.032) * (0.5 if i == 0 else 0.62)
	var crit := 2.0 * sqrt(k * m)
	return {"radius": r, "width": float(b.tires[i]) * 0.5, "inertia": maxf(weight * 0.55 * r * r, 0.008), "max_length": long, "spring_k": k, "bump_damp": crit * 0.28, "rebound_damp": crit * 0.42,
		"damp_knee": 0.2, "damp_slow": 1.4, "bump_fast": 1.0, "rebound_fast": 1.0, "bumpstop_k": k * 8.0, "packer": 0.0, "preload_n": 0.0, "driven": i == 1,
		"grip_scale": float(b.grip), "nominal_load": load_, "ref_load": load_, "static_load": load_, "unsprung_mass": maxf(weight, 1.2), "tyre_c": 60.0 + load_ * 0.12, "brake_cap": 600.0 + load_ * 1.5,
		"psi_rec": 34.0, "psi_cold": 34.0, "camber": 0.0, "toe": 0.0, "caster": 0.0, "roll_gain": 0.0, "bump_camber": 0.0, "comp0": sag, "bump_toe": 0.0, "brake_toe": 0.0, "lat_toe": 0.0,
		"geo_rc_k": 0.0, "geo_tan": 0.0, "tread_mm": float(RUBBER[b.tyre].tread_mm),
		"position": [0.0, r - ride + long - sag, wb * (-0.5 if i == 0 else 0.5)],
		"brake_fade": [500.0, 850.0], "window": [15.0, 105.0], "tyre": RUBBER[b.tyre], "kin": {}}
