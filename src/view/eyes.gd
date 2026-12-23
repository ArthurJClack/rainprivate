extends Camera3D
## The player's camera: over the shoulder, or through the eyes of the same body. The view only; aim comes from Controls.

const Body := preload("res://src/actors/body.gd")
const BACK := 2.7                  # m behind the shoulder
const SIDE := 0.48
const FOV := 68.0

var shoulder := 1.0
var blend := 0.0                   # 0 third person .. 1 first
var zoom := 1.0                    # field of view of the gun in hand, times ours, when aiming all the way
var ads := 0.0                     # how far that is
var shake := 0.0
var _height := 1.6
var _back := BACK
var _side := SIDE
var _dip := 0.0
var _y := INF
var _probe := SphereShape3D.new()


func _init() -> void:
	near = 0.08
	far = 12000.0
	fov = FOV
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = 0.16


## feet: where the body is drawn this frame.
func follow(delta: float, body: Body, feet: Vector3, yaw: float, pitch: float, first: bool) -> void:
	var ease_in := func(rate: float) -> float: return 1.0 - exp(-rate * delta)
	blend = move_toward(blend, 1.0 if first else 0.0, delta / 0.18)
	# Curbs and stairs come up softly, jumps don't lag.
	if absf(_y - feet.y) > 0.8 or body.mode != Body.Mode.GROUND:
		_y = feet.y
	else:
		_y = lerpf(_y, feet.y, ease_in.call(18.0))
	var tall := body.eye()
	if body.mode == Body.Mode.REST:
		tall = 1.25
	_height = lerpf(_height, tall, ease_in.call(12.0))
	_dip = lerpf(_dip, 0.22 if body.stun > 0.0 else 0.0, ease_in.call(14.0))
	var turn := Basis(Vector3.UP, yaw)
	shake *= exp(-11.0 * delta)
	basis = turn * Basis(Vector3.RIGHT, pitch)
	var eye := Vector3(feet.x, _y + _height - _dip, feet.z)
	var inside := eye + turn * Vector3(0, 0.02, -0.1)
	if blend >= 1.0:
		position = inside
		fov = lerpf(fov, (FOV + 4.0) * lerpf(1.0, zoom, ads), ease_in.call(24.0))
		basis *= Basis(Vector3.BACK, sin(shake * 31.0) * shake * 0.012)
		return
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var aim := body.aiming
	_side = lerpf(_side, SIDE * shoulder * (1.15 if aim else 1.0), ease_in.call(10.0))
	fov = lerpf(fov, FOV * minf(zoom, 0.86) - 4.0 if aim else FOV + 7.0 * smoothstep(5.0, 7.0, speed), ease_in.call(8.0))
	var pivot := eye + Vector3.UP * 0.06
	var out := _clear(pivot, turn * Vector3(_side, 0, 0))
	var back := basis * Vector3(0, 0, 1.5 if aim else BACK)
	var want := _clear(pivot + out, back).length()
	_back = want if want < _back else lerpf(_back, want, ease_in.call(5.0))
	position = (pivot + out + basis.z * _back).lerp(inside, smoothstep(0.0, 1.0, blend))


## Where the eyes are drawn above the feet, for whoever holds a gun up to them.
func height() -> float:
	return _height - _dip


## As much of this move as there is room for.
func _clear(from: Vector3, by: Vector3) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis(), (get_parent() as Node3D).to_global(from))
	q.motion = by
	q.collision_mask = 1
	return by * get_world_3d().direct_space_state.cast_motion(q)[0]
