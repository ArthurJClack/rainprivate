extends RefCounted
## Whoever was driving when something hit the car: stands on the brakes, sits there a moment with the hazards on, then drives
## on along the nearest lane until they are part of the traffic again. If the car won't, it is left where it is.

const Ways := preload("res://src/traffic/ways.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Models := preload("res://src/vehicles/models.gd")

var town                               # src/traffic/town.gd
var row
var pilot: Pilot = null
var wait := 0.0
var tries := 0
var gave_up := false
var _t := 0.0
var _look := 0.0
var _piece: Ways.Piece = null


func setup(p_town: Node, p_row: RefCounted) -> void:
	town = p_town
	row = p_row
	wait = town.traffic.rng.randf_range(3.0, 7.0)


func drive(c: Car, dt: float) -> void:
	c.driven = not gave_up
	_t += dt
	if gave_up:
		return
	if pilot == null:
		c.throttle_input = 0.0
		c.brake_input = 0.9
		c.steer_input = move_toward(c.steer_input, 0.0, dt)
		c.clutch_input = 1.0 if c.manual() else 0.0
		row.signals = 6                # both
		if _t > wait and absf(c.speed) < 0.5:
			_plan(c)
		return
	c.clutch_input = 0.0
	pilot.drive(c, dt)
	_look -= dt
	if _look <= 0.0:
		_look = 0.2
		if _on_line() or pilot.done or pilot.stuck() or _t > 60.0:
			if not _on_line() or not town.back_on(row, _piece, _along(row.at)):
				if pilot.done or pilot.stuck() or _t > 60.0:
					_plan(c)


## The nearest lane that goes about our way, and a line that runs into it.
func _plan(c: Car) -> void:
	tries += 1
	_t = 0.0
	pilot = null
	wait = 4.0
	if tries > 3 or c.basis.y.y < 0.6 or not _runs(c) or _done_for():
		_leave(c)
		return
	var ahead: Vector3 = -c.basis.z
	var best := INF
	for p: Ways.Piece in town.traffic.ways.lanes:
		if p.pts[0].distance_to(row.at) > p.length + 40.0:
			continue
		var s := _nearest(p, row.at)
		if s > p.length - 18.0:
			continue
		var on := p.at(s)
		var off: float = ((on[0] as Vector3) - row.at).length() + 12.0 * (1.0 - ahead.dot(on[1]))
		if off < best:
			best = off
			_piece = p
	if _piece == null or best > 40.0:
		_leave(c)
		return
	row.signals = 0
	pilot = Pilot.new()
	pilot.world = town.cars.world
	pilot.top = 7.0
	var s := _nearest(_piece, row.at)
	pilot.points.append(row.at + ahead * 2.0)
	var m := s + 9.0
	while m < _piece.length:
		pilot.points.append(_piece.at(m)[0])
		m += 6.0
	if pilot.points.size() < 2:
		_leave(c)


## Would anyone still drive this?
func _done_for() -> bool:
	var s: Dents = row.shape
	if s == null:
		return false
	for i in 4:
		if s.part(Dents.Part.WHEEL0 + i) != Dents.Hang.ON:
			return true
	return s.pane(Dents.WIND) == Dents.Pane.GONE or s.moved(Vector3(0, 0.1, float(Models.row(row.model).shape.nose))).z > 0.42


static func _runs(c: Car) -> bool:
	return c.drivetrain.running or c.fuel_l > 0.0


func _leave(c: Car) -> void:
	gave_up = true
	row.signals = 6
	c.park()


func _along(at: Vector3) -> float:
	return _nearest(_piece, at)


func _on_line() -> bool:
	var s := _along(row.at)
	if _piece == null or s < 4.0 or s > _piece.length - 6.0:
		return false
	var on := _piece.at(s)
	var d: Vector3 = (row.at - (on[0] as Vector3)) * Vector3(1, 0, 1)
	return d.length() < 0.45 and (Basis(row.q) * Vector3.FORWARD).dot(on[1]) > 0.985


static func _nearest(p: Ways.Piece, at: Vector3) -> float:
	var best := INF
	var s := 0.0
	for k in p.pts.size() - 1:
		var on := Geometry3D.get_closest_point_to_segment(at, p.pts[k], p.pts[k + 1])
		var d := on.distance_squared_to(at)
		if d < best:
			best = d
			s = p.cum[k] + on.distance_to(p.pts[k])
	return s
