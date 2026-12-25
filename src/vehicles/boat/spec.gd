extends RefCounted
## From a row of data/boats.json to the numbers src/vehicles/car/car.gd wants to be set up with (the same shape as
## data/car_specs/<id>.json). A boat never uses its wheels, they are only there for whoever asks a car for them; the engine
## is a curve for the sound and the fuel. What the water does is in boat.gd.

const Trailer := preload("res://src/vehicles/towing/spec.gd")
const IDLE := 720.0
const RED := 5900.0


static func build(row: Dictionary) -> Dictionary:
	var b: Dictionary = row.boat
	var s: Dictionary = row.shape
	var long := float(s.back) - float(s.nose)
	var mass := float(b.mass)
	# A trailer with everything about it that rolls left standing.
	var out := Trailer.build({"shape": s, "trailer": {"mass": mass, "gross": float(b.gross), "cg": [0.0, float(s.ride)], "axles": 1, "gap": 0.0, "wheel": [0.2, 0.1], "track": 1.0,
		"box": [float(s.nose), float(s.back), float(b.floor), 0.0], "drag": 0.6}})
	out.boxes = [{"size": [float(s.width), float(s.belt), long], "offset": [0.0, float(s.belt) * 0.5 - float(s.ride), (float(s.back) + float(s.nose)) * 0.5]}]
	out.car.fuel_tank = float(b.tank)
	out.inertia = inertia(row, mass)
	var peak := float(b.hp) * 745.7 / (RED * 0.92 * TAU / 60.0) * 1.15 if float(b.hp) > 0.0 else 1.0
	out.drive.merge({"idle_rpm": IDLE, "rev_limit": RED * 1.03, "redline": RED, "box_kind": "auto"}, true)
	out.engine = {"rpm": [500.0, 2000.0, 4200.0, RED, RED * 1.1], "on": [peak * 0.6, peak * 0.85, peak, peak * 0.9, peak * 0.6], "off": [-peak * 0.08, -peak * 0.1, -peak * 0.14, -peak * 0.2, -peak * 0.2], "gears": [1.0]}
	return out


## [pitch, yaw, roll] in kg m2 at that weight.
static func inertia(row: Dictionary, kg: float) -> Array:
	var s: Dictionary = row.shape
	var long := (float(s.back) - float(s.nose)) * 0.85
	var wide := float(s.width) * 0.95
	var tall := float(s.belt)
	return [kg * (long * long + tall * tall) / 12.0, kg * (long * long + wide * wide) / 12.0, kg * (wide * wide + tall * tall) / 9.0]
