extends "res://src/view/car_view.gd"
## One boat close by: outboards that turn with the wheel, a propeller, oars that go with the strokes, fenders over the side
## while it lies at a dock.

const BoatMesh := preload("res://src/view/boat_mesh.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Rods := preload("res://src/view/rods.gd")
const SWEEP := 0.52                  # rad an oar goes ahead and back

var _motors: Array[Node3D] = []
var _props: Array[Node3D] = []
var _oars: Array[Node3D] = []
var _fenders: Node3D = null
var _ramp: Node3D = null             # a landing craft's, and the cables that hold it
var _cables: Array[MeshInstance3D] = []
var _bilge: MeshInstance3D           # the water that stands in it
var _rods: Rods = null
var _turn_ := 0.0
var _tilt := 0.0                       # rad the engines are up: on a trailer they would scrape
var _spin := 0.0


func setup(p_row: Cars.Row) -> void:
	row = p_row
	car = row.car
	_parts = BoatMesh.boat_of(row.model)
	_paint.shader = preload("res://src/render/car.gdshader")
	_repaint(_paint)
	_more = Vector4(0, 0, 0, 0.1 + 0.5 * (hash(row.id) & 255) / 255.0)
	_paint.set_shader_parameter("more", _more)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_plain = _paint
	_hung.append([_paint, Vector3.ZERO, false])
	_piece(_parts.body, _paint, self)
	if _parts.has("glass"):
		_window(_parts.glass, Vector3.ZERO, self)
	for at: Vector3 in _parts.motors:
		var size := Vector3.ONE * float(_parts.size)
		var which := 0 if size.x < 0.85 else 1 if size.x < 1.1 else 2
		var m: Node3D = _fit("motor", which, Transform3D(Basis.from_scale(size), Vector3.ZERO), self, true) if Kit.count("helm", "motor") > 0 else _piece(_parts.outboard, _paint, self)
		m.position = at
		_motors.append(m)
		var p: Node3D = _fit("screw", mini(which, 1), Transform3D(Basis.from_scale(size), Vector3.ZERO), m, true) if Kit.count("helm", "screw") > 0 else _piece(_parts.prop, _paint, m)
		p.position = _parts.shaft
		_props.append(p)
	if _parts.has("oar"):
		for i in 2:
			_oars.append(_fit("oar", hash(row.id), Transform3D(), self, true) if Kit.count("helm", "oar") > 0 else _piece(_parts.oar, _paint, self))
	if _parts.has("ramp"):
		_ramp = _piece(_parts.ramp, _paint, self)
		_ramp.position = (car as Boat).hinge()
		var wire := StandardMaterial3D.new()
		wire.albedo_color = Color(0.10, 0.10, 0.10)
		wire.metallic = 0.6
		wire.roughness = 0.5
		for i in 2:
			var c := MeshInstance3D.new()
			var rope := BoxMesh.new()
			rope.size = Vector3(0.014, 0.014, 1.0)
			c.mesh = rope
			c.material_override = wire
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(c)
			_cables.append(c)
	if _parts.has("rim"):
		_rim = _piece(_parts.rim.mesh, _paint, self)
		_rim.position = _parts.rim.at
	for f: Array in _parts.fitted:
		_fit(f[0], f[1], f[2], self)
	if _parts.fenders != null:
		_fenders = _piece(_parts.fenders, _paint, self)
	else:
		_fenders = Node3D.new()
		add_child(_fenders)
		for at: Transform3D in _parts.beside:
			_fit("fender", 1 if _parts.has("oar") else 0, at, _fenders)
	if Models.row(row.model).has("says"):
		_write(String(Models.row(row.model).says))
	elif String(Models.row(row.model).kind) != "gofast":
		_rods = Rods.new()
		add_child(_rods)
		_rods.setup(Models.row(row.model))
	_bilge = MeshInstance3D.new()
	_bilge.mesh = _pool()
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.05, 0.10, 0.09, 0.72)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.08
	_bilge.material_override = wet
	_bilge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bilge)


## One of assets/helm. moves: in a node of its own, that somebody turns. What is small goes sooner.
func _fit(what: String, n: int, at: Transform3D, into: Node3D, moves: bool = false) -> Node3D:
	var many := Kit.count("helm", what)
	var tall := Kit.box("helm", what, n % many).get_longest_axis_size()
	var near := Vector2(3.0, 9.0) + Vector2(4.0, 11.0) * minf(tall, 1.0)
	var m: Node3D = Kit.node("helm", what, n % many, {"a": Models.color(row.model, row.color)}, true, near, 0.0 if moves or tall > 0.5 else 45.0, tall > 0.3)
	m.transform = at
	if not moves:
		into.add_child(m)
		return m
	var hub := Node3D.new()
	hub.add_child(m)
	into.add_child(hub)
	return hub


## Along both sides, aft of the slashes.
func _write(says: String) -> void:
	var s: Dictionary = Models.row(row.model).shape
	for k: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = says
		l.font_size = 64
		l.outline_size = 0
		l.pixel_size = 0.0036
		l.modulate = Color(0.03, 0.09, 0.14)
		l.shaded = true
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		l.rotation = Vector3(0.0, k * PI * 0.5, 0.0)
		l.position = Vector3(k * (BoatMesh.beam(row.model, 0.62, float(s.belt) - 0.36) + 0.02), float(s.belt) - 0.36 - float(s.ride), lerpf(float(s.nose), float(s.back), 0.62))
		add_child(l)


## As wide as the hull inside, flat.
func _pool() -> ArrayMesh:
	var s: Dictionary = Models.row(row.model).shape
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	st.set_normal(Vector3.UP)
	for i in 13:
		var t := lerpf(0.06, 0.985, i / 12.0)
		var w := maxf(float(s.width) * 0.5 * Boat.plan(t, not (car as Boat).deck.is_empty()) - 0.09, 0.01)
		for k: float in [-1.0, 1.0]:
			st.add_vertex(Vector3(k * w, 0.0, lerpf(float(s.nose), float(s.back), t)))
	return st.commit()


func update(delta: float, eye: Vector3, _doors_: PackedFloat32Array, night: bool, time: float) -> void:
	var b := car as Boat
	if row.color != _color:
		_repaint(_paint)
	var flags := row.look[16]
	var on := flags & 3
	var lamps := Vector4([0.0, 0.5, 0.8][mini(on, 2)], 0.9 if on > 0 else 0.0, 0.0, 0.0)
	if lamps != _lamps:
		_lamps = lamps
		_paint.set_shader_parameter("lamps", lamps)
	var more := Vector4(0.0, 1.0 if on > 0 else (0.5 if night and flags & F.RUNNING else 0.0), 0.0, _more.w)
	if more != _more:
		_more = more
		_paint.set_shader_parameter("more", more)
	_beam(on if not b.oars() else 0)
	if _rods != null:
		_rods.update(delta, b, row.npc, Vector2(row.vel.x, row.vel.z).length(), eye, time)
	_tilt = move_toward(_tilt, 0.85 if row.pulled != null and row.pulled.t > 0.6 else 0.0, delta * 0.7)
	_turn_ = lerpf(_turn_, clampf(car.steer_input, -1.0, 1.0), 1.0 - exp(-9.0 * delta))
	if not _motors.is_empty():
		_spin = fposmod(_spin + b.screw * 55.0 * delta, TAU)
		var kick := 0.02 * absf(b.screw)      # it digs in and pushes itself up a little
		var hum := sin(time * 71.0) * 0.004 if flags & F.RUNNING else 0.0
		for i in _motors.size():
			_motors[i].basis = Basis(Vector3.UP, _turn_ * Boat.TURN) * Basis(Vector3.RIGHT, -0.03 - kick + hum - _tilt)
			_props[i].basis = Basis(Vector3.BACK, _spin * (1.0 if i % 2 == 0 else -1.0))
	for i in _oars.size():
		_oars[i].transform = oar(i)
	if _ramp != null:
		_ramp.basis = Basis(Vector3.RIGHT, b.ramp)
		for i in 2:
			var from: Vector3 = _parts.posts[i]
			var to := _ramp.transform * Vector3((-1.0 if i == 0 else 1.0) * (float(b.deck.half) - 0.10), 0.02, -float(b.deck.ramp) * 0.86)
			_cables[i].transform = Transform3D(Basis.looking_at(to - from, Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, from.distance_to(to))), (from + to) * 0.5)
	if _rim != null:
		_rim.basis = Basis(Vector3.RIGHT, -float(_parts.rim.tilt)) * Basis(Vector3.BACK, -rim_angle())
	_fenders.visible = b.tied and position.distance_to(eye) < 60.0
	var full := b.fill if not b.freeze or b.tied else row.look[22] / 255.0
	_bilge.visible = full > 0.02
	if _bilge.visible:
		var s: Dictionary = Models.row(row.model).shape
		var o: Dictionary = Models.row(row.model).boat
		_bilge.position.y = lerpf(float(o.floor) + 0.015, float(s.belt) - 0.05, full) - float(s.ride)
		# It runs to where it is lowest.
		_bilge.basis = Basis.from_euler(Vector3(clampf(-rotation.x, -0.10, 0.10), 0.0, clampf(-rotation.z, -0.2, 0.2)))
	if position.distance_to(eye) < 6.0 and _rim != null:
		var dash := Vector4(absf(car.speed) / SPEEDO, car.rpm() / TACHO, car.drivetrain.redline / TACHO, car.fuel_l / maxf(car.fuel_tank, 0.1))
		if (dash - _dash).length() > 0.002:
			_dash = dash
			_paint.set_shader_parameter("dials", dash)


## Where an oar is, 0 the left one. Turning on the spot, one goes the other way.
func oar(i: int) -> Transform3D:
	var b := car as Boat
	var k := -1.0 if i == 0 else 1.0
	var works := smoothstep(0.02, 0.4, absf(b.pull))
	var way := car.throttle_input - car.brake_input
	var against := absf(way) < 0.1 and works > 0.0 and car.steer_input * k > 0.1
	var s := TAU - b.stroke if against else b.stroke
	var weak := 1.0 - 0.75 * clampf(car.steer_input * k, 0.0, 1.0) if not against else 0.8
	var ahead := SWEEP * cos(s) * lerpf(0.3, 1.0, works) * weak
	var dip := lerpf(0.10, 0.20 + 0.17 * sin(s), works)
	var yaw := ahead if k > 0.0 else PI - ahead
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -dip), _parts.locks[i])


## Where the hands of whoever rows are, left and right.
func grips() -> Array:
	var out: Array = []
	for i in 2:
		out.append(oar(i) * Vector3(-BoatMesh.INBOARD + 0.02, 0, 0))
	return out


func rim_angle() -> float:
	return _turn_ * 2.4


func ajar() -> float:
	return 1.0


func _bend() -> void:
	pass
