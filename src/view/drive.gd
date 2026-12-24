extends RefCounted
## Keys and pad at the wheel. What they do to the pedals is src/vehicles/handling.gd's business.

const Controls := preload("res://src/view/controls.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const ACTS := ["gear_up", "gear_down", "lights", "signal_left", "signal_right", "hazards", "window", "engine", "siren"]


## Every step, for the car we drive.
func read(_c: Car) -> Dictionary:
	if Controls.away:                  # foot off everything, hands stay on the wheel
		return {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "horn": false, "start": false, "keys": true}
	return {"steer": Input.get_axis(&"p_steer_left", &"p_steer_right"), "throttle": Input.get_action_strength(&"p_throttle"), "brake": Input.get_action_strength(&"p_brake"),
		"handbrake": Input.get_action_strength(&"p_handbrake"), "clutch": Input.get_action_strength(&"p_clutch"), "horn": Controls.held("horn"), "start": Controls.held("engine"), "keys": not Controls.pad}


## Every frame.
func press(cars: Cars) -> void:
	for a: String in ACTS:
		if Controls.hit(a):
			cars.act(a.trim_prefix("signal_"))
