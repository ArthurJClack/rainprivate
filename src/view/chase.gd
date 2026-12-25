extends RefCounted
## The camera for whoever is in a car: behind it, or at the eyes of the one sitting there. It turns with the car; looking
## around by hand holds for a moment and then swings back behind.

const Eyes := preload("res://src/view/eyes.gd")
const Controls := preload("res://src/view/controls.gd")
const Models := preload("res://src/vehicles/models.gd")
const Person := preload("res://src/view/person.gd")
const EYE := 0.94                  # m above where the feet would be
const HOLD := 1.3                  # s a look to the side stays

var _idle := 9.0
var _was := INF                    # the car's yaw last frame
var _y := INF
var _far := 0.0
var _aim := Vector2.ZERO           # controls.yaw and pitch as we left them
var _shift := Vector3.ZERO
var _v := Vector3.ZERO
var leaning := false               # out of the window with a gun: the camera comes round to that side
var _side := 0.0
var _tail := 0.0


## From the walking camera into this one.
func start(controls: Controls, car_yaw: float) -> void:
	_was = car_yaw
	_y = INF
	_idle = 0.6
	_far = 0.0
	_aim = Vector2(controls.yaw, controls.pitch)


## xf: where the car is drawn. vel: m/s. back: looking behind. tail: m of trailer behind it.
func follow(delta: float, cam: Eyes, controls: Controls, xf: Transform3D, vel: Vector3, model: String, seat: int, first: bool, back: bool, tail: float = 0.0) -> void:
	var e := func(rate: float) -> float: return 1.0 - exp(-rate * delta)
	var ahead := -xf.basis.z
	var car_yaw := atan2(-ahead.x, -ahead.z)
	var speed := vel.length()
	_idle = 0.0 if Vector2(controls.yaw, controls.pitch).distance_to(_aim) > 0.0005 else _idle + delta
	controls.yaw = wrapf(controls.yaw + angle_difference(_was, car_yaw), -PI, PI)
	_was = car_yaw
	# Behind where it goes more than where it points, so a slide is seen from the side.
	var way := car_yaw
	if speed > 4.0 and vel.dot(ahead) > 0.0 and not first:
		way += clampf(angle_difference(car_yaw, atan2(-vel.x, -vel.z)), -0.7, 0.7) * 0.65
	if _idle > HOLD and (speed > 2.0 or first):
		var k: float = e.call(3.2 if first else 1.2 + minf(speed * 0.12, 2.4))
		controls.yaw = lerp_angle(controls.yaw, way, k)
		controls.pitch = lerpf(controls.pitch, -0.04 if first else -0.17 - minf(_tail * 0.014, 0.14), k)
	_aim = Vector2(controls.yaw, controls.pitch)
	cam.blend = 1.0 if first else 0.0
	cam.shake *= exp(-9.0 * delta)
	var wobble := Basis(Vector3.BACK, sin(cam.shake * 31.0) * cam.shake * 0.014 * float(Settings.value("video/sway"))) * Basis(Vector3.RIGHT, sin(cam.shake * 23.0) * cam.shake * 0.010 * float(Settings.value("video/sway")))
	if first:
		var at: Vector3 = (Models.seats(model)[seat] as Dictionary).at
		var eye := Vector3(0, EYE, -0.04)
		var held := xf.basis.orthonormalized()
		if Models.bike(model):         # bent over the bars, and the head leans less than the bike
			var bs: Dictionary = Models.row(model).shape
			var bars := Vector3(0, float(bs.bars[1]) - float(bs.ride), float(bs.bars[0])) - at
			var a := Person.bend(Vector3(0, 0.33, 0.02), bars, deg_to_rad(float(bs.tuck))) if seat == 0 else 0.1
			eye = Vector3(0, 0.32 + 0.66 * cos(a), -0.66 * sin(a) + 0.04) if not bool(Models.row(model).shape.get("stand", false)) else Vector3(0, 1.62, -0.12)
			held = held.slerp(Basis.looking_at(ahead), 0.4)
		# The head lags behind what the car does.
		var pull := xf.basis.transposed() * (vel - _v) / maxf(delta, 0.001)
		_v = vel
		_shift = _shift.lerp((-pull * 0.004).limit_length(0.05), e.call(7.0))
		var look := angle_difference(car_yaw, controls.yaw) + (PI * 0.93 if back else 0.0)
		cam.basis = held * Basis(Vector3.UP, look) * Basis(Vector3.RIGHT, controls.pitch) * wobble
		cam.position = xf * (at + eye + _shift)
		cam.fov = lerpf(cam.fov, float(Settings.value("video/fov")) + 6.0, e.call(10.0))
		return
	_v = vel
	var s: Dictionary = Models.row(model).shape
	var long := float(s.back) - float(s.nose)
	var pivot := xf.origin + Vector3.UP * (float(s.height) - float(s.ride) - 0.02)
	_y = pivot.y if absf(_y - pivot.y) > 2.0 else lerpf(_y, pivot.y, e.call(14.0 if not Models.boat(model) else 4.5))      # not up and down with every wave
	pivot.y = _y
	_side = move_toward(_side, 1.0 if leaning else 0.0, delta * 4.0)
	var out := smoothstep(0.0, 1.0, _side)
	if out > 0.0:
		var at: Vector3 = (Models.seats(model)[seat] as Dictionary).at
		var by := xf * Vector3(signf(at.x) * (float(s.width) * 0.5 + 0.75), 0.0, at.z)
		pivot = pivot.lerp(Vector3(by.x, pivot.y - 0.1, by.z), out)
	cam.basis = Basis(Vector3.UP, controls.yaw + (PI if back else 0.0)) * Basis(Vector3.RIGHT, controls.pitch) * wobble
	if Models.boat(model):             # high enough to see the wake
		tail = 3.0 + long * 0.25
	_tail = lerpf(_tail, tail, e.call(1.5))
	pivot.y += _tail * 0.11
	var want := lerpf(long * 0.62 + _tail * 1.3 + 2.7 + minf(speed * 0.028, 1.3), 1.9, out)
	var room := cam._clear(pivot, cam.basis.z * want).length()
	_far = room if room < _far or _far == 0.0 else lerpf(_far, room, e.call(4.0 + 8.0 * out))
	cam.position = pivot + cam.basis.z * _far
	cam.fov = lerpf(cam.fov, float(Settings.value("video/fov")) - 6.0 + 16.0 * smoothstep(8.0, 55.0, speed), e.call(5.0))
