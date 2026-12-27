extends Camera3D
## The player's camera: over the shoulder, or through the eyes of the same body. The view only; aim comes from Controls.

const Body := preload("res://src/actors/body.gd")
const BACK := 2.7                  # m behind the shoulder
const SIDE := 0.48
const FOV := 68.0                  # as it comes; what the player chose is fov_

var shoulder := 1.0
var blend := 0.0                   # 0 third person .. 1 first
var zoom := 1.0                    # field of view of the gun in hand, times ours, when aiming all the way
var ads := 0.0                     # how far that is
var shake := 0.0
var mirror := INF                  # looking at ourselves from in front, this far round (src/ui/wardrobe.gd); INF: not
var _height := 1.6
var _back := BACK
var _side := SIDE
var _dip := 0.0
var _y := INF
var step := 0.0                    # 0 .. 1 through two steps: src/view/person.gd phase()
var pace := 0.0                    # how much of that is felt, eased
var _drop := 0.0                   # m the last landing pushed it down
var _drop_v := 0.0
var _fell := 0.0
var _tilt := 0.0                   # rad, going sideways
var fov_ := FOV
var sway := 1.0
var _down := 0.0                   # 0 on our feet .. 1 the camera is with whoever falls
var _at := Vector3.ZERO            # where they are, softly
var _was := Vector3.ZERO
var _fast := Vector3.ZERO          # their speed, m/s, at once and
var _slow := Vector3.ZERO          #   a moment ago: what is between the two is a blow
var _probe := SphereShape3D.new()


func _init() -> void:
	near = 0.08
	far = 12000.0
	fov = FOV
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = 0.16


## feet: where the body is drawn this frame. lies: the middle of it while it falls, INF = it stands.
func follow(delta: float, body: Body, feet: Vector3, yaw: float, pitch: float, first: bool, lies: Vector3 = Vector3.INF) -> void:
	var ease_in := func(rate: float) -> float: return 1.0 - exp(-rate * delta)
	_live(delta, body, turn_side(body, yaw))
	blend = move_toward(blend, 1.0 if first else 0.0, delta / 0.18)
	# Curbs and stairs come up softly, jumps don't lag.
	if absf(_y - feet.y) > 0.8 or body.mode != Body.Mode.GROUND:
		_y = feet.y
	else:
		_y = lerpf(_y, feet.y, ease_in.call(18.0))
	var tall := body.eye()
	if body.mode == Body.Mode.REST:
		tall = 1.25 if not body.hidden() else float(body.spots.row(body.spot).get("eye", 1.2))
	_height = lerpf(_height, tall, ease_in.call(12.0))
	_dip = lerpf(_dip, 0.22 if body.stun > 0.0 else 0.0, ease_in.call(14.0))
	var turn := Basis(Vector3.UP, yaw)
	shake *= exp(-(11.0 if _down <= 0.0 else 6.0) * delta)
	_fall(delta, lies)
	basis = turn * Basis(Vector3.RIGHT, pitch)
	# Two dips to a double step, and once from side to side.
	var close := smoothstep(0.0, 1.0, blend) * (1.0 - 0.75 * ads)
	var bob := pace * lerpf(0.010, 0.026, close) * (1.0 - 0.8 * ads)
	var eye := Vector3(feet.x, _y + _height - _dip - _drop * lerpf(0.55, 1.0, close) + cos(step * TAU * 2.0) * bob, feet.z) + turn * Vector3(sin(step * TAU) * bob * 0.7, 0, 0)
	basis *= Basis(Vector3.BACK, _tilt * close + sin(step * TAU) * pace * 0.0035) * Basis(Vector3.RIGHT, -_drop * 0.12)
	var inside := eye + turn * Vector3(0, 0.02, -0.1)
	if blend >= 1.0 and mirror == INF:
		position = inside
		fov = lerpf(fov, (fov_ + 4.0 + 5.0 * smoothstep(5.0, 7.0, Vector2(body.velocity.x, body.velocity.z).length())) * lerpf(1.0, zoom, ads), ease_in.call(24.0))
		basis *= Basis(Vector3.BACK, sin(shake * 31.0) * shake * 0.012)
		return
	h_offset = 0.0
	if mirror != INF:
		var round_ := Basis(Vector3.UP, body.yaw + PI + mirror)
		var middle := feet + Vector3.UP * 0.98
		fov = 42.0
		basis = round_
		position = middle + _clear(middle, round_ * Vector3(0, 0, 3.1))
		h_offset = -_clear(position, round_ * Vector3(-0.62, 0, 0)).length()      # we stand right of the list
		_back = 1.0
		return
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var aim := body.aiming
	_side = lerpf(_side, SIDE * shoulder * (1.15 if aim else 1.0), ease_in.call(10.0))
	fov = lerpf(fov, fov_ * minf(zoom, 0.86) - 4.0 if aim else fov_ + 7.0 * smoothstep(5.0, 7.0, speed), ease_in.call(8.0))
	var with := smoothstep(0.0, 1.0, _down)
	var pivot := (eye + Vector3.UP * 0.06).lerp(_at + Vector3.UP * 0.42, with)
	var out := _clear(pivot, turn * Vector3(_side * (1.0 - 0.7 * with), 0, 0))
	var away := (1.5 if aim else BACK + 0.35 * smoothstep(4.0, 7.0, speed) * sway) + with * (0.5 + 1.9 * smoothstep(3.0, 13.0, _slow.length()))
	var back := basis * Vector3(0, 0, away)
	var want := _clear(pivot + out, back).length()
	_back = want if want < _back else lerpf(_back, want, ease_in.call(5.0))
	position = (pivot + out + basis.z * _back).lerp(inside, smoothstep(0.0, 1.0, blend))
	if with > 0.0:                     # a flight takes the horizon along a little, a landing shakes it
		var across := basis.x.dot(_slow)
		basis *= Basis(Vector3.BACK, clampf(-across * 0.012, -0.12, 0.12) * with * sway + sin(shake * 29.0) * shake * 0.03 * sway) * Basis(Vector3.RIGHT, sin(shake * 21.0) * shake * 0.022 * sway)


## With whoever is thrown rather than with where their feet would be.
func _fall(delta: float, lies: Vector3) -> void:
	var falls := lies != Vector3.INF
	if not falls or delta <= 0.0:
		_down = move_toward(_down, 0.0, delta / 0.5)
		_slow = _slow.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
		return
	if _down <= 0.0 or lies.distance_to(_at) > 8.0:
		_at = lies
		_was = lies
		_fast = Vector3.ZERO
		_slow = Vector3.ZERO
	_down = move_toward(_down, 1.0, delta / 0.22)
	var v := ((lies - _was) / delta).limit_length(30.0)
	_was = lies
	_fast = _fast.lerp(v, 1.0 - exp(-40.0 * delta))
	_slow = _slow.lerp(v, 1.0 - exp(-9.0 * delta))
	var blow := (_slow - _fast).length()
	if _fast.length() < _slow.length() and blow > 3.0:
		shake = maxf(shake, minf((blow - 2.0) * 0.22, 1.4))
	_at = _at.lerp(lies, 1.0 - exp(-16.0 * delta))


static func turn_side(body: Body, yaw: float) -> float:
	return body.velocity.dot(Basis(Vector3.UP, yaw).x)


## Steps, landings and leaning into a sidestep, as far as the player wants them.
func _live(delta: float, body: Body, side: float) -> void:
	fov_ = float(Settings.value("video/fov"))
	sway = float(Settings.value("video/sway"))
	var walks := body.mode == Body.Mode.GROUND
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	pace = lerpf(pace, sway * (smoothstep(0.4, 1.8, speed) * 0.55 + 0.75 * smoothstep(3.0, 7.0, speed)) if walks else 0.0, 1.0 - exp(-8.0 * delta))
	_tilt = lerpf(_tilt, -side * 0.0035 * sway if walks else 0.0, 1.0 - exp(-7.0 * delta))
	if body.mode == Body.Mode.AIR:
		_fell = maxf(-body.velocity.y, 0.0)
	elif _fell > 0.0:
		_drop_v += minf(_fell * 0.30, 3.2) * sway if walks and _fell > 1.5 else 0.0
		_fell = 0.0
	var dt := minf(delta, 0.03)
	_drop_v += (-_drop * 170.0 - _drop_v * 20.0) * dt
	_drop = clampf(_drop + _drop_v * dt, -0.05, 0.4)


## From where one sees that body best: from in front if there is room, else as near to it as there is.
func best_mirror(body: Body, feet: Vector3) -> float:
	var out := 0.0
	var most := 0.0
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.1, -2.1, PI]:
		var turn := Basis(Vector3.UP, body.yaw + PI + a)
		var back := _clear(feet + Vector3.UP * 0.98, turn * Vector3(0, 0, 3.1))
		var room := minf(back.length(), 2.7) + _clear(feet + Vector3.UP * 0.98 + back, turn * Vector3(-0.62, 0, 0)).length() - absf(a) * 0.25
		if room > most:
			most = room
			out = a
	return out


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
