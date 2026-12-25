extends RefCounted
## From a row of data/trailers.json to the numbers src/vehicles/car/car.gd runs on (the same shape as data/car_specs/<id>.json).
##
## A trailer is a car whose four wheels stand close together and that has no engine. One axle is two that stand in the same
## place, each with half of the tire, as src/vehicles/bike/spec.gd does it the other way round.

const Rubber := preload("res://src/vehicles/bike/spec.gd")
const G := 9.81


static func build(row: Dictionary) -> Dictionary:
	var t: Dictionary = row.trailer
	var shape: Dictionary = row.shape
	var ride := float(shape.ride)
	var mass := float(t.mass)
	var wb := maxf(float(t.gap), 0.02)
	var open := {"type": "open", "preload": 0.0, "ramp": 0.0, "viscous": 0.0}
	var stop := float(t.gross) * G * 0.55 * float(t.wheel[0])
	var long := float(shape.back) - float(t.box[0])
	return {
		"size": [float(shape.width), float(shape.height), float(shape.back) - float(shape.nose)],
		"boxes": [{"size": [float(shape.width), 0.2, long], "offset": [0.0, float(t.box[2]) - 0.1 - ride, (float(shape.back) + float(t.box[0])) * 0.5]}],
		"wheelbase": wb, "track": [float(t.track), float(t.track)], "solid_rear": true, "kingpin": 0.0,
		"car": {"mass": mass, "dry_mass": mass, "fuel_tank": 1.0, "steer_lock": 0.001, "ackermann": 0.0, "steer_play": 0.0,
			"brake_torque": stop, "brake_bias": 0.5, "handbrake_torque": stop, "rear_valve": false, "tcs": false,
			"drag": float(t.drag) * 0.6, "lift_f": 0.0, "lift_r": 0.0, "axle_z": wb * 0.5, "rh_f": 0.0, "rh_r": 0.0, "q_area": float(t.drag),
			"side_air": 0.6 + float(t.box[3]) * long, "side_arm": 0.0,
			"arb_front": 0.0, "arb_rear": 0.0, "geo_lambda": 0.5, "c0f": 0.0, "c0r": 0.0, "air_rho": 1.2},
		"com": [0.0, float(t.cg[1]) - ride, float(t.cg[0])],
		"inertia": inertia(row),
		"drive": {"torque_scale": 1.0, "idle_rpm": 800.0, "rev_limit": 3000.0, "redline": 3000.0, "engine_inertia": 0.05, "reverse_ratio": 2.5, "final_drive": 3.0, "efficiency": 0.93,
			"tc_k": 0.0, "tc_tr": 1.0, "shift_time": 0.2, "box_kind": "seq", "clutch_capacity": 10.0, "lash_deg": 0.8, "shaft_k": 9000.0, "layout": "RWD", "front_diff": open, "rear_diff": open,
			"center_diff": {"type": "viscous", "split": 0.5, "viscous": 60.0}, "turbo": {}, "lc_rpm": 0.0, "als": 0.0, "flat_shift": false, "air": 1.0},
		"fluids": {"power_kw": 1.0, "liters": 0.1, "core_m2": 0.05, "foul": 0.1, "clutch_fan": false, "air_cooled": false, "c_engine": 20.0, "baffle": 1.0, "cool_k": 1.0},
		"hyd": {"booster": false, "ratio": 1.0, "fluid_bp": 190.0, "line_tau": 0.08, "pad_cold": 0.95, "pad_warm_t": 80.0},
		"engine": {"rpm": [500.0, 2000.0], "on": [1.0, 1.0], "off": [-0.5, -0.5], "gears": [1.0]},
		"crank": [0, 0, 1], "rack": {"rim_deg": 90.0, "kss": 20000.0, "scrub_r": 0.0, "assist_type": "manual"},
		"twist": [20.0, 10.0], "cold_air": false, "ambient": 16.0,
		"front": _wheel(t, -0.5, ride, wb), "rear": _wheel(t, 0.5, ride, wb)}


## [pitch, yaw, roll] in kg m2, empty.
static func inertia(row: Dictionary) -> Array:
	var t: Dictionary = row.trailer
	var m := float(t.mass)
	var wide := float(row.shape.width)
	var long := (float(row.shape.back) - float(t.box[0])) * 1.1
	var tall := 0.3 + float(t.box[3])
	return [m * (long * long + tall * tall) / 12.0, m * (long * long + wide * wide) / 12.0, m * (wide * wide + tall * tall) / 12.0]


## Sprung for two thirds of what it may weigh: empty it rides high and hard.
static func _wheel(t: Dictionary, end: float, ride: float, wb: float) -> Dictionary:
	var r := float(t.wheel[0])
	var full := float(t.gross) * 0.9 * G * 0.25
	var here := float(t.mass) * 0.9 * G * 0.25
	var k := full * 0.66 / 0.055
	var sag := here / k
	var long := 0.16
	var one := int(t.axles) == 1
	var crit := 2.0 * sqrt(k * full * 0.6 / G)
	return {"radius": r, "width": float(t.wheel[1]) * (0.5 if one else 1.0), "inertia": 0.6 if one else 1.1, "max_length": long, "spring_k": k, "bump_damp": crit * 0.22, "rebound_damp": crit * 0.34,
		"damp_knee": 0.2, "damp_slow": 1.4, "bump_fast": 1.0, "rebound_fast": 1.0, "bumpstop_k": k * 4.0, "packer": 0.0, "preload_n": 0.0, "driven": end > 0.0,
		"grip_scale": 0.92, "nominal_load": full * 0.7, "ref_load": full * 0.7, "static_load": here, "unsprung_mass": 14.0 if one else 24.0, "tyre_c": 260.0, "brake_cap": float(t.gross) * G * 0.25 * r * 1.3,
		"psi_rec": 50.0, "psi_cold": 50.0, "camber": 0.0, "toe": 0.0, "caster": 0.0, "roll_gain": 0.0, "bump_camber": 0.0, "comp0": sag, "bump_toe": 0.0, "brake_toe": 0.0, "lat_toe": 0.0,
		"geo_rc_k": 0.0, "geo_tan": 0.0, "tread_mm": 7.0,
		"position": [-float(t.track) * 0.5, r - ride + long - sag, wb * end],
		"brake_fade": [450.0, 750.0], "window": [5.0, 95.0], "tyre": Rubber.RUBBER.touring, "kin": {}}
