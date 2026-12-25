extends RefCounted
## The car through the pad: the light motor hums as the tires near their limit and pulses once they are past it, the heavy
## one takes bumps, shifts and blows. Shitbox Rally's, without the trigger motors.

const Controls := preload("res://src/view/controls.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const EVERY := 0.05                # s between words to the pad

var weak := 0.0
var strong := 0.0
var _t := 0.0
var _said := 0.0
var _gear := 0
var _kick := 0.0
var _car: Car = null


## Every frame. c: the car we drive, or null.
func update(delta: float, c: Car) -> void:
	if c != _car:
		if _car != null and is_instance_valid(_car):
			_car.impact.disconnect(_hit)
		_car = c
		_kick = 0.0
		if c != null:
			_gear = c.drivetrain.gear
			c.impact.connect(_hit)
		else:
			weak = 0.0
			strong = 0.0
			for pad: int in Input.get_connected_joypads():
				Input.stop_joy_vibration(pad)
	if c == null:
		return
	_t += delta
	work(delta, c)
	_said += delta
	if _said < EVERY or not Controls.pad:
		return
	_said = 0.0
	var k := 1.0 if bool(Settings.value("driving/rumble")) else 0.0
	for pad: int in Input.get_connected_joypads():
		if maxf(weak, strong) * k > 0.02:
			Input.start_joy_vibration(pad, weak * k, strong * k, EVERY * 3.0)
		else:
			Input.stop_joy_vibration(pad)


func _hit(dv: float, _local: Vector3) -> void:
	_kick = maxf(_kick, clampf(dv / 7.0, 0.3, 1.0))


func work(delta: float, c: Car) -> void:
	var front := 0.0
	var slide := 0.0
	var spin := 0.0
	var bump := 0.0
	var loose := 0.0
	for w in c.wheels:
		if not w.contact:
			continue
		var v := absf(w.v_long)
		loose += w.cover * 0.25 * clampf(v / 30.0, 0.0, 1.0)
		bump = maxf(bump, absf(w.hub_v))
		if absf(w.omega * w.radius) < v or w.driven:
			spin = maxf(spin, absf(w.kappa) / maxf(w._peak_slip, 0.02))
		if v > 4.0:
			var lat := absf(w.slip_lat) / maxf(tan(w._peak_angle), 0.02)
			slide = maxf(slide, lat)
			if w.front:
				front = maxf(front, lat)
	# The fronts scrub from 70 % of what they can do, and stutter past it.
	var scrub := smoothstep(0.7, 1.0, front) * 0.16 + smoothstep(1.0, 1.6, front) * 0.18
	if front > 1.0 and fmod(_t * 18.0, 1.0) > 0.6:
		scrub *= 0.55
	var chatter := smoothstep(0.9, 3.0, spin) * 0.35 * (1.0 if fmod(_t * 14.0, 1.0) < 0.55 else 0.3) * clampf(maxf(c.brake_input, c.throttle_input) * 3.0, 0.0, 1.0)
	var light := maxf(maxf(smoothstep(0.85, 2.6, slide) * 0.5 + loose * 0.08, scrub), chatter)
	if c.drivetrain._limiter > 0.0 and c.throttle_input > 0.5:
		light = maxf(light, 0.2)
	if c.drivetrain.gear != _gear:
		_gear = c.drivetrain.gear
		if _gear != 0:
			_kick = maxf(_kick, 0.3 if c.manual() else 0.18)
	_kick = move_toward(_kick, 0.0, delta * 3.5)
	var heavy := maxf(smoothstep(0.35, 2.2, bump) * 0.7, _kick)
	weak = lerpf(weak, light, 0.7 if light > weak else 0.2)
	strong = lerpf(strong, heavy, 0.7 if heavy > strong else 0.2)
