extends RefCounted
## Help for thumbsticks, never for a mouse: the crosshair slows down over someone, and while the player is steering
## anyway it goes along with them a little. It never pulls toward anyone by itself.

const CONE := 0.075                # rad around the crosshair where it starts, for someone close
const REACH := 70.0                # m
const PER_S := 1.4                 # rad/s it follows at most

var _who := 0
var _was := Vector2.ZERO           # their yaw and pitch from here, last frame


## people: id -> chest position, any space `eye` is in, only those in sight. Returns (yaw to add, pitch to add, slowdown 0..1).
func update(delta: float, eye: Vector3, yaw: float, pitch: float, people: Dictionary, slow: float, magnet: float) -> Vector3:
	var best := 0
	var close := 0.0
	var where := Vector2.ZERO
	for id: int in people:
		var d: Vector3 = (people[id] as Vector3) - eye
		var far := d.length()
		if far < 1.0 or far > REACH:
			continue
		var a := Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		var off := Vector2(angle_difference(yaw, a.x) * cos(pitch), a.y - pitch).length()
		var cone := maxf(CONE * 12.0 / maxf(far, 12.0), 0.02) + 0.35 / far
		var k := 1.0 - off / cone
		if k > close:
			close = k
			best = id
			where = a
	var out := Vector3.ZERO
	if best != 0:
		out.z = slow * minf(close * 2.0, 1.0)
		if best == _who:
			var by := Vector2(angle_difference(_was.x, where.x), where.y - _was.y) * magnet * minf(close * 2.0, 1.0)
			by = by.limit_length(PER_S * delta)
			out.x = by.x
			out.y = by.y
	_who = best
	_was = where
	return out
