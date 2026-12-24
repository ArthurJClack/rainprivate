extends "res://src/view/car_view.gd"
## One bike close by. The front turns with the bars, the forks and the rear arm follow the wheels, the cranks go round. What
## the cars have and a bike doesn't, doors, dents and glass, stays empty.

const BikeMesh := preload("res://src/view/bike_mesh.gd")
const Bike := preload("res://src/vehicles/bike/bike.gd")

var crank_at := 0.0                # rad, the cranks: where the rider's feet go
var _front: Node3D
var _arm: MeshInstance3D
var _legs: MeshInstance3D = null
var _stand: MeshInstance3D


func setup(p_row: Cars.Row) -> void:
	row = p_row
	car = row.car
	_parts = BikeMesh.parts_of(row.model)
	_paint.shader = preload("res://src/render/car.gdshader")
	_repaint(_paint)
	if Models.row(row.model).shape.has("police"):
		_paint.set_shader_parameter("stripe", Vector3(0.62, 0.62, 0.60))
	_more = Vector4(0, 0, 0, 0.1 + 0.4 * (hash(row.id) & 255) / 255.0)
	_paint.set_shader_parameter("more", _more)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_plain = _paint                    # nothing bends, so one coat does for all of it
	_hung.append([_paint, Vector3.ZERO, false])
	_piece(_parts.body, _paint, self)
	_front = Node3D.new()
	_front.position = _parts.head
	add_child(_front)
	_piece(_parts.front, _paint, _front)
	_arm = _piece(_parts.arm, _paint, self)
	_arm.position = _parts.pivot
	_wheels.append(_piece(_parts.wheels[0], _paint, _front))
	_wheels.append(_piece(_parts.wheels[1], _paint, self))
	if _parts.has("cranks"):
		_legs = _piece(_parts.cranks, _paint, self)
		_legs.position = _parts.crank
	_stand = MeshInstance3D.new()
	var leg := CylinderMesh.new()
	leg.top_radius = 0.011
	leg.bottom_radius = 0.013
	leg.height = 0.30
	leg.radial_segments = 6
	leg.rings = 1
	_stand.mesh = leg
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.17, 0.17, 0.18)
	dark.roughness = 0.5
	_stand.material_override = dark
	add_child(_stand)


func update(delta: float, eye: Vector3, _doors_: PackedFloat32Array, night: bool, time: float) -> void:
	var d := position.distance_to(eye)
	if row.color != _color:
		_repaint(_paint)
	var flags := row.look[16]
	var on := flags & 3
	var blink := 1.0 if fmod(time, 0.72) < 0.38 else 0.0
	var brake := 1.0 if flags & F.BRAKE else 0.0
	var lamps := Vector4([0.0, 0.55, 1.0][mini(on, 2)], (0.35 if on > 0 else 0.0) + brake, blink if flags & F.LEFT else 0.0, blink if flags & F.RIGHT else 0.0)
	if lamps != _lamps:
		_lamps = lamps
		_paint.set_shader_parameter("lamps", lamps)
	var more := Vector4(0.0, 1.0 if on > 0 else (0.5 if night and flags & F.RUNNING else 0.0), brake, _more.w)
	if more != _more:
		_more = more
		_paint.set_shader_parameter("more", more)
	_beam(on)
	var f := car.wheels[0]
	var r := car.wheels[2]
	var tilt := float(_parts.tilt)
	_front.basis = Basis(_parts.axis as Vector3, f.steer_angle)
	var axle: Vector3 = _parts.axle[0]
	var up := clampf(f.position.y - f.susp_length - axle.y, -0.2, 0.25)
	_wheels[0].transform = Transform3D(Basis(Vector3.RIGHT, -f.spin_angle), axle - (_parts.head as Vector3) + (_parts.axis as Vector3) * (up / cos(tilt)))
	var pivot: Vector3 = _parts.pivot
	var rest: Vector3 = _parts.axle[1]
	var now := Vector3(0, clampf(r.position.y - r.susp_length, rest.y - 0.2, rest.y + 0.25), rest.z)
	_wheels[1].transform = Transform3D(Basis(Vector3.RIGHT, -r.spin_angle), now)
	_arm.basis = Basis(Vector3.RIGHT, atan2(rest.y - pivot.y, rest.z - pivot.z) - atan2(now.y - pivot.y, now.z - pivot.z))
	var b := car as Bike
	if _legs != null:
		if car.freeze:                 # someone else's: as fast as it rolls
			crank_at = fposmod(crank_at + (car.speed / float(b.bike.gears[clampi(row.look.decode_s8(13), 1, (b.bike.gears as Array).size()) - 1]) * TAU * delta if car.throttle_input > 0.02 else 0.0), TAU)
		else:
			crank_at = b.crank_at
		_legs.basis = Basis(Vector3.RIGHT, -crank_at)
	# The stand, when nobody holds it.
	var s: Dictionary = Models.row(row.model).shape
	var lone := row.riders.is_empty() and not row.npc and basis.y.y > 0.6
	_stand.visible = d < 25.0
	var foot := Vector3(-0.10, minf(float(s.pegs[1]) - 0.06, 0.26) - float(s.ride), 0.06)
	var turn := Basis(Vector3.BACK, -0.42) if lone else Basis(Vector3.RIGHT, 1.35)
	_stand.transform = Transform3D(turn, foot + turn * Vector3(0, -0.13, 0))
	if d < 5.0:
		var dash := Vector4(absf(car.speed) / SPEEDO, car.rpm() / TACHO * 0.5 if float(b.bike.red) > 9500.0 else car.rpm() / TACHO, car.drivetrain.redline / TACHO * (0.5 if float(b.bike.red) > 9500.0 else 1.0), car.fuel_l / maxf(car.fuel_tank, 0.1))
		if (dash - _dash).length() > 0.002:
			_dash = dash
			_paint.set_shader_parameter("dials", dash)


## rad the bars are turned, + = right.
func rim_angle() -> float:
	return -car.wheels[0].steer_angle


## Nothing between a rider and the world.
func ajar() -> float:
	return 1.0


func _bend() -> void:
	pass
