extends RefCounted
## Keys and pad at the wheel. What they do to the pedals is src/vehicles/handling.gd's business.

const Controls := preload("res://src/view/controls.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const ACTS := ["gear_up", "gear_down", "lights", "signal_left", "signal_right", "hazards", "window", "engine", "siren", "unhitch"]


var holds := Callable()            # () -> bool: a race is about to start, nobody moves


## Every step, for the car we drive.
func read(c: Car) -> Dictionary:
	var x := _read()
	if holds.is_valid() and bool(holds.call()):
		x.merge(held(c, x), true)
	return x


## What stays of what they do while nobody may move: a manual can be revved.
static func held(c: Car, x: Dictionary) -> Dictionary:
	return {"brake": 0.0, "handbrake": 1.0, "clutch": 1.0, "throttle": x.throttle if c.manual() else 0.0}


func _read() -> Dictionary:
	if Controls.away:                  # foot off everything, hands stay on the wheel
		return {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "horn": false, "start": false, "keys": true}
	return {"steer": Input.get_axis(&"p_steer_left", &"p_steer_right"), "throttle": Input.get_action_strength(&"p_throttle"), "brake": Input.get_action_strength(&"p_brake"),
		"handbrake": Input.get_action_strength(&"p_handbrake"), "clutch": Input.get_action_strength(&"p_clutch"), "horn": Controls.held("horn"), "start": Controls.held("engine"), "keys": not Controls.pad,
		"reach": _reach(), "hop": Controls.held("hop")}


## The weight on a bike. The stick has to mean it: the same one steers.
static func _reach() -> float:
	var x := Input.get_axis(&"p_lean_back", &"p_lean_forward")
	return x if not Controls.pad else signf(x) * clampf((absf(x) - 0.55) / 0.4, 0.0, 1.0)


## Every frame.
func press(cars: Cars) -> void:
	for a: String in ACTS:
		if Controls.hit(a):
			cars.act(a.trim_prefix("signal_"))
