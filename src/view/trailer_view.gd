extends "res://src/view/car_view.gd"
## One trailer close by: wheels that follow the road, lamps that follow the car in front, a jack that comes down when
## nothing holds it up.

const TrailerMesh := preload("res://src/view/trailer_mesh.gd")

var _jack: MeshInstance3D
var _up := 0.0
var _ramps: MeshInstance3D = null
var _down := 0.0                   # the ramps: 0 folded up .. 1 on the ground


func setup(p_row: Cars.Row) -> void:
	row = p_row
	car = row.car
	_parts = TrailerMesh.trailer_of(row.model)
	_paint.shader = preload("res://src/render/car.gdshader")
	_repaint(_paint)
	_more = Vector4(0, 0, 0, 0.2 + 0.6 * (hash(row.id) & 255) / 255.0)
	_paint.set_shader_parameter("more", _more)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_plain = _paint
	_hung.append([_paint, Vector3.ZERO, false])
	_piece(_parts.body, _paint, self)
	for i in 4 if int(Models.row(row.model).trailer.axles) > 1 else 2:
		_wheels.append(_piece(_parts.wheel, _paint, self))
	_jack = _piece(_parts.jack.mesh, _paint, self)
	if _parts.has("ramps"):
		_ramps = _piece(_parts.ramps.mesh, _paint, self)
		_ramps.position = _parts.ramps.at
	_up = 1.0 if row.pulled != null else 0.0


func update(delta: float, _eye: Vector3, _doors_: PackedFloat32Array, _night: bool, time: float) -> void:
	if row.color != _color:
		_repaint(_paint)
	var flags := row.look[16]
	var on := flags & 3
	var blink := 1.0 if fmod(time, 0.72) < 0.38 else 0.0
	var lamps := Vector4(0.4 if on > 0 else 0.0, (0.35 if on > 0 else 0.0) + (1.0 if flags & F.BRAKE else 0.0), blink if flags & F.LEFT else 0.0, blink if flags & F.RIGHT else 0.0)
	if lamps != _lamps:
		_lamps = lamps
		_paint.set_shader_parameter("lamps", lamps)
	for i in _wheels.size():
		var w := car.wheels[i]
		var side := -1.0 if i % 2 == 0 else 1.0
		_wheels[i].transform = Transform3D(Basis(Vector3.UP, PI if side < 0.0 else 0.0) * Basis(Vector3.RIGHT, w.spin_angle * -side), Vector3(w.position.x, w.position.y - w.susp_length, w.position.z))
	_up = move_toward(_up, 1.0 if row.pulled != null else 0.0, delta * 1.4)
	_jack.position = (_parts.jack.at as Vector3) + Vector3.UP * float(_parts.lift) * smoothstep(0.0, 1.0, _up)
	if _ramps != null:
		_down = move_toward(_down, 1.0 if row.ramp else 0.0, delta * 1.6)
		_ramps.rotation.x = -0.1 + _down * (0.1 + PI * 0.5 + asin(minf(float(Models.row(row.model).trailer.box[2]) / TrailerMesh.RAMP, 1.0)))


func rim_angle() -> float:
	return 0.0


func ajar() -> float:
	return 1.0


func _bend() -> void:
	pass
