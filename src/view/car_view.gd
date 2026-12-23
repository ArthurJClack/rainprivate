extends Node3D
## One car close by: doors, wheels, dials, lamps, headlight beams. src/view/fleet.gd says which cars get one and moves it.
## Reads the car and its row, writes nothing back.

const Car := preload("res://src/vehicles/car/car.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const CarMesh := preload("res://src/view/car_mesh.gd")
const F := Cars.F
const SWING := 1.12                # rad a door opens
const SPEEDO := 62.6               # m/s at the end of the dial: 140 mph
const TACHO := 9000.0

var row: Cars.Row
var car: Car
var beam: SpotLight3D = null
var _parts: Dictionary
var _paint := ShaderMaterial.new()
var _wheels: Array[MeshInstance3D] = []
var _doors: Array[Node3D] = []
var _open := PackedFloat32Array()
var _rim: MeshInstance3D
var _lamps := Vector4(-1, 0, 0, 0)
var _dash := Vector4(-1, 0, 0, 0)
var _more := Vector4(-1, 0, 0, 0)
static var _glass: ShaderMaterial


func setup(p_row: Cars.Row) -> void:
	row = p_row
	car = row.car
	_parts = CarMesh.of(row.model)
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://src/render/car_glass.gdshader")
	_paint.shader = preload("res://src/render/car.gdshader")
	var c := Models.color(row.model, row.color)
	_paint.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
	if bool(Models.row(row.model).shape.get("stripes", false)) and row.color % 2 == 0:
		_paint.set_shader_parameter("stripe", Vector3(0.012, 0.012, 0.013))
	_more = Vector4(0, 0, 0, 0.12 + 0.5 * (hash(row.id) & 255) / 255.0)
	_paint.set_shader_parameter("more", _more)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_piece(_parts.body, _paint, self)
	_piece(_parts.glass, _glass, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for d: Dictionary in _parts.doors:
		var hinge := Node3D.new()
		hinge.position = d.at
		add_child(hinge)
		_piece(d.mesh, _paint, hinge)
		_piece(d.glass, _glass, hinge).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_doors.append(hinge)
	_open.resize(_doors.size())
	for i in 4:
		_wheels.append(_piece(_parts.wheels[i / 2], _paint, self))
	_rim = _piece(_parts.rim.mesh, _paint, self)
	_rim.position = _parts.rim.at


func _piece(mesh: ArrayMesh, m: Material, to: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	to.add_child(n)
	return n


## doors: how far each is open, 0 .. 1. glow: it is dark out.
func update(delta: float, eye: Vector3, doors: PackedFloat32Array, night: bool, time: float) -> void:
	var d := position.distance_to(eye)
	var x := row.look
	var flags := x[16]
	var on := flags & 3
	var blink := 1.0 if fmod(time, 0.72) < 0.38 else 0.0
	var tail := 0.35 if on > 0 else 0.0
	var brake := 1.0 if flags & F.BRAKE else 0.0
	var volts: float = car.damage.lamp_k if car.damage != null else 1.0
	var lamps := Vector4([0.0, 0.55, 1.0][mini(on, 2)] * volts, tail + brake, blink if flags & F.LEFT else 0.0, blink if flags & F.RIGHT else 0.0)
	if lamps != _lamps:
		_lamps = lamps
		_paint.set_shader_parameter("lamps", lamps)
	var more := Vector4(1.0 if flags & F.REVERSE else 0.0, 1.0 if on > 0 else (0.5 if night and flags & F.RUNNING else 0.0), brake, _more.w)
	if more != _more:
		_more = more
		_paint.set_shader_parameter("more", more)
	_beam(on)
	for i in 4:
		var w := car.wheels[i]
		var side := -1.0 if i % 2 == 0 else 1.0
		var turn := Basis(Vector3.UP, w.steer_angle) * Basis(Vector3.BACK, deg_to_rad(w.camber + w.bent_camber) * -side) * Basis(Vector3.UP, PI if side < 0.0 else 0.0) * Basis(Vector3.RIGHT, w.spin_angle * -side)
		_wheels[i].transform = Transform3D(turn, Vector3(w.position.x, w.position.y - w.susp_length, w.position.z))
	for i in _doors.size():
		_open[i] = lerpf(_open[i], doors[i] if i < doors.size() else 0.0, 1.0 - exp(-14.0 * delta))
		_doors[i].rotation.y = float(_parts.doors[i].side) * SWING * _open[i]
	_rim.basis = Basis(Vector3.RIGHT, -float(_parts.rim.tilt)) * Basis(Vector3.BACK, -rim_angle())
	if d < 6.0:
		var dash := Vector4(absf(car.speed) / SPEEDO, car.rpm() / TACHO, car.drivetrain.redline / TACHO, car.fuel_l / car.fuel_tank)
		if (dash - _dash).length() > 0.002:
			_dash = dash
			_paint.set_shader_parameter("dials", dash)


## rad the steering wheel is turned, + = right.
func rim_angle() -> float:
	return car.steer_input * deg_to_rad(car.rim_deg) * 0.5


## How far the driver's window's worth of sound gets in: 0 shut .. 1 open.
func ajar() -> float:
	var most := 0.25 * (row.windows & 1)
	for o in _open:
		most = maxf(most, o)
	return most


func _beam(on: int) -> void:
	if on == 0:
		if beam != null:
			beam.visible = false
		return
	if beam == null:
		beam = SpotLight3D.new()
		beam.light_color = Color(1.0, 0.93, 0.80)
		beam.spot_attenuation = 1.1
		beam.light_specular = 0.12
		beam.position = Vector3(0, float(Models.row(row.model).shape.hood[0]) - float(Models.row(row.model).shape.ride) - 0.05, float(Models.row(row.model).shape.nose) - 0.05)
		add_child(beam)
	beam.visible = true
	beam.light_energy = 45.0 if on == 1 else 90.0          # it comes in flat: most of it is lost on the road
	beam.spot_range = 38.0 if on == 1 else 85.0
	beam.spot_angle = 40.0 if on == 1 else 28.0
	beam.rotation.x = -0.10 if on == 1 else -0.03
