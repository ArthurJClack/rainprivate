extends Node3D
## One car close by: doors, wheels, dials, lamps, headlight beams. src/view/fleet.gd says which cars get one and moves it.
## Reads the car and its row, writes nothing back.

const Kit := preload("res://src/render/kit_models.gd")
const CLOSE := Vector2(5.0, 14.0)   # m, where what is inside gives way to its second and third level of detail
const Mats := preload("res://src/view/materials.gd")
const Headlight := preload("res://src/view/headlight.gd")
const Lamplight := preload("res://src/view/lamplight.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Models := preload("res://src/vehicles/models.gd")
const CarMesh := preload("res://src/view/car_mesh.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const DentLook := preload("res://src/view/dent_look.gd")
const F := Cars.F
const P := Dents.Part
const Hang := Dents.Hang
const BOOT := Cars.BOOT
const SWING := 1.12                # rad a door opens
const SPEEDO := 62.6               # m/s at the end of the dial: 140 mph
const TACHO := 9000.0
const BRIGHT := 2.6                # the light inside, at noon
const GLOW := 3.0                  #   and at night, from the dials

var row: Cars.Row
var car: Car
var beam: SpotLight3D = null
var _road: Headlight = null         # what it does to the road
var _parts: Dictionary
var _paint := ShaderMaterial.new()
var _wheels: Array[Node3D] = []
var _doors: Array[Node3D] = []
var _panes: Array = []             # the window of each door,
var down: Dictionary = {}          #   door -> frame somebody last leaned out of it
var _open := PackedFloat32Array()
var _rim: Node3D
var _lids: Dictionary = {}         # Dents.Part -> the piece
var _hung: Array = []              # [material, where it sits, is it glass] of everything that dents
var _color := -1
var _plain := ShaderMaterial.new() # wheels and the steering wheel: no dents
var _seen: Array = [null, 0]       # the dents on it now, and which blow
var _lid := 0.0                    # how far the trunk is up, 0 .. 1
var _sway := 0.0                   # rad: how loose things swing, from the car's own movement
var _sway_v := 0.0
var _was_v := Vector3.ZERO
var _lamps := Vector4(-1, 0, 0, 0)
var _dash := Vector4(-1, 0, 0, 0)
var _cluster: Texture2D = null
var _cluster_wide := 0.0
var _sky: OmniLight3D = null          # what falls in through the windows
var _more := Vector4(-1, 0, 0, 0)
var _rush := Vector3(0.0, 0.0, 0.0)  # what the wind does to the drops on the glass: car_glass.gdshader
var rain := 0.0                    # what comes down, 0 .. 1: src/view/fleet.gd
var wiping := -1.0                 # the wipers, 0 .. TAU for once up and down; -1 parked
var _pause := 0.0                  # s until they go again


func setup(p_row: Cars.Row) -> void:
	row = p_row
	car = row.car
	_parts = CarMesh.of(row.model)
	_paint.shader = preload("res://src/render/car.gdshader")
	_repaint(_paint)
	if bool(Models.row(row.model).shape.get("stripes", false)) and row.color % 2 == 0:
		_paint.set_shader_parameter("stripe", Vector3(0.012, 0.012, 0.013))
	if Models.row(row.model).shape.has("police"):
		_paint.set_shader_parameter("stripe", Vector3(0.62, 0.62, 0.60))
	_more = Vector4(0, 0, 0, 0.12 + 0.5 * (hash(row.id) & 255) / 255.0)
	_paint.set_shader_parameter("more", _more)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_plain = _paint.duplicate()
	_hung.append([_paint, Vector3.ZERO, false])
	_piece(_parts.body, _paint, self)
	_window(_parts.glass, Vector3.ZERO, self)
	for l: Array in [[P.HOOD, "hood"], [P.TRUNK, "trunk"], [P.FRONT, "front"], [P.REAR, "rear"]]:
		if _parts.has(l[1]):
			var o: Dictionary = _parts[l[1]]
			_lids[l[0]] = _piece(o.mesh, _coat(o.at), self)
			(_lids[l[0]] as Node3D).position = o.at
	for d: Dictionary in _parts.doors:
		var hinge := Node3D.new()
		hinge.position = d.at
		add_child(hinge)
		_piece(d.mesh, _coat(d.at), hinge)
		_window(d.glass, d.at, hinge)
		_panes.append(hinge.get_child(-1))
		_doors.append(hinge)
	_open.resize(_doors.size())
	for i in 4:
		var wheel := wheel_of(row.model, i / 2)
		if wheel != null:
			add_child(wheel)
		_wheels.append(wheel if wheel != null else _piece(_parts.wheels[i / 2], _plain, self))
	if Kit.count("cabins", row.model) > 0:
		var cabin := Kit.node("cabins", row.model, 0, {}, false, CLOSE)
		Lamplight.touch(cabin)
		_light_up(cabin)
		add_child(cabin)
	if Kit.count("rims", row.model) > 0:
		_rim = Kit.node("rims", row.model, 0, {}, false, CLOSE)
		Lamplight.touch(_rim)
		_light_up(_rim)
		add_child(_rim)
	else:
		_rim = _piece(_parts.rim.mesh, _plain, self)
	_rim.position = _parts.rim.at


## A wheel of that car, axle: 0 front, 1 rear. null: there is no model of it.
static func wheel_of(model: String, axle: int) -> Node3D:
	var looks := Kit.count("wheels", model)
	return Kit.node("wheels", model, mini(axle, looks - 1), {}, true, CLOSE) if looks > 0 else null


## src/view/car_life_view.gd: how dark the glass is, what it drove through, and whom it hit.
func soil(tint: float, mud: float, blood: float) -> void:
	var w := clampf(0.12 + 0.3 * (hash(row.id) & 255) / 255.0 + mud * 1.5, 0.0, 1.7) if mud > 0.0 or blood > 0.0 or row.used >= 0.0 else _more.w
	_more.w = w
	for h: Array in _hung:
		var m: ShaderMaterial = h[0]
		if bool(h[2]):
			m.set_shader_parameter("tint", tint)
		else:
			m.set_shader_parameter("blood", blood)
			m.set_shader_parameter("nose", float(Models.row(row.model).shape.nose))
			var x: Vector4 = m.get_shader_parameter("more") if m.get_shader_parameter("more") != null else _more
			x.w = w
			m.set_shader_parameter("more", x)


## The paint again, for a piece that sits somewhere else.
func _coat(at: Vector3) -> ShaderMaterial:
	var m: ShaderMaterial = _plain.duplicate()
	_hung.append([m, at, false])
	return m


func _window(mesh: ArrayMesh, at: Vector3, to: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/car_glass.gdshader")
	m.set_shader_parameter("wipers", not Models.bare(row.model))
	_hung.append([m, at, true])
	_piece(mesh, m, to).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Its dents, if they changed.
func _bend() -> void:
	var s: Dents = row.shape
	if _seen[0] == s and (s == null or int(_seen[1]) == s.number):
		return
	_seen = [s, s.number if s != null else 0]
	var tex: Texture3D = DentLook.texture(s) if s != null else null
	for h: Array in _hung:
		DentLook.dress(h[0], s, tex, h[1])
		DentLook.holes(h[0], s, Dents.WIND if bool(h[2]) else 255)
		if bool(h[2]):
			(h[0] as ShaderMaterial).set_shader_parameter("panes", s.panes if s != null else 0)
	DentLook.out(_paint, s)


func _state(p: int) -> int:
	return row.shape.part(p) if row.shape != null else Hang.ON


## What came loose hangs, swings and rattles; what came off is gone.
func _hang(delta: float) -> void:
	var side := clampf((row.vel - _was_v).dot(basis.x) / maxf(delta, 0.001), -25.0, 25.0)
	_was_v = row.vel
	_sway_v += (-_sway * 60.0 - _sway_v * 3.0 + side * 1.2) * delta
	_sway = clampf(_sway + _sway_v * delta, -0.5, 0.5)
	var fast := clampf(row.vel.length() / 25.0, 0.0, 1.0)
	var rattle := sin(Time.get_ticks_msec() * 0.031) * 0.02 * fast
	for p: int in _lids:
		var n: Node3D = _lids[p]
		var how := _state(p)
		n.visible = how != Hang.OFF
		if how != Hang.LOOSE:
			n.basis = Basis(Vector3.RIGHT, -1.2 * smoothstep(0.0, 1.0, _lid)) if p == P.TRUNK and _lid > 0.001 else Basis()
			continue
		match p:
			P.HOOD: n.basis = Basis(Vector3.RIGHT, 0.13 + 0.16 * fast + rattle + absf(_sway) * 0.2)
			P.TRUNK: n.basis = Basis(Vector3.RIGHT, -0.32 - absf(_sway) * 0.4 - rattle)
			_:
				# One end let go.
				var end := -1.0 if hash(row.id + p) & 1 else 1.0
				var o: Vector3 = _parts["front" if p == P.FRONT else "rear"].at
				var pin := Vector3(end * float(Models.row(row.model).shape.width) * 0.42, 0, 0)
				var turn := Basis(Vector3.BACK, end * (0.13 + rattle + _sway * 0.15))
				n.transform = Transform3D(turn, o + pin - turn * pin)
	for i in _doors.size():
		var how := _state(i)
		_doors[i].visible = how != Hang.OFF
		if how == Hang.LOOSE:
			var s := float(_parts.doors[i].side)
			_doors[i].rotation.y = s * maxf(SWING * _open[i], clampf(0.16 + _sway * s * 1.6 + rattle, 0.03, 0.9))


func _piece(mesh: ArrayMesh, m: Material, to: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.layers |= Lamplight.LAYER
	to.add_child(n)
	return n


## doors: how far each is open, 0 .. 1. glow: it is dark out.
func _repaint(m: ShaderMaterial) -> void:
	var c := Models.color(row.model, row.color)
	m.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
	_color = row.color


func update(delta: float, eye: Vector3, doors: PackedFloat32Array, night: bool, time: float) -> void:
	var d := position.distance_to(eye)
	var x := row.look
	if row.color != _color:            # somebody paid for that
		for h: Array in _hung:
			if not bool(h[2]):
				_repaint(h[0])
		_repaint(_plain)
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
	_bend()
	_beam(on)
	_wipe(delta, flags & F.RUNNING != 0)
	if d < 14.0 and Underfoot.wetness > 0.02:
		_blow(delta)
	for i in 4:
		var w := car.wheels[i]
		var side := -1.0 if i % 2 == 0 else 1.0
		var turn := Basis(Vector3.UP, w.steer_angle) * Basis(Vector3.BACK, deg_to_rad(w.camber + w.bent_camber + (w.arm_camber if _state(P.WHEEL0 + i) != Hang.LOOSE else 11.0)) * -side) * Basis(Vector3.UP, PI if side < 0.0 else 0.0) * Basis(Vector3.RIGHT, w.spin_angle * -side)
		_wheels[i].visible = _state(P.WHEEL0 + i) != Hang.OFF
		_wheels[i].transform = Transform3D(turn, Vector3(w.position.x, w.position.y - w.susp_length, w.position.z))
	for i in _doors.size():
		_panes[i].visible = Engine.get_process_frames() - int(down.get(i, -99)) > 20
		_open[i] = lerpf(_open[i], doors[i] if i < doors.size() else 0.0, 1.0 - exp(-14.0 * delta))
		_doors[i].rotation.y = float(_parts.doors[i].side) * SWING * _open[i]
	_lid = move_toward(_lid, 1.0 if row.windows & BOOT else 0.0, delta * 2.6)
	_hang(delta)
	_rim.basis = Basis(Vector3.RIGHT, -float(_parts.rim.tilt)) * Basis(Vector3.BACK, -rim_angle())
	if d < 6.0:
		var dash := Vector4(absf(car.speed) / SPEEDO, car.rpm() / TACHO, car.drivetrain.redline / TACHO, car.fuel_l / car.fuel_tank)
		if (dash - _dash).length() > 0.002:
			_dash = dash
			_paint.set_shader_parameter("dials", dash)


## Drops run down the glass, and the faster we go the more the wind takes them along.
func _blow(delta: float) -> void:
	var v := absf(car.speed)
	_rush.z = smoothstep(7.0, 24.0, v)
	_rush.x = fposmod(_rush.x + delta * (1.0 - _rush.z), 3600.0)
	_rush.y = fposmod(_rush.y + delta * v * 0.16, 3600.0)
	for h: Array in _hung:
		if bool(h[2]):
			(h[0] as ShaderMaterial).set_shader_parameter("rush", _rush)


## Wipers go when it rains and the engine runs, in a drizzle only now and then. They finish what they began.
func _wipe(delta: float, on: bool) -> void:
	if wiping < 0.0:
		_pause -= delta
		if not on or rain < 0.05 or _pause > 0.0:
			return
		wiping = 0.0
	var round_ := lerpf(1.5, 0.95, rain)
	wiping += TAU * delta / round_
	if wiping >= TAU:
		_pause = 0.0 if rain > 0.45 else lerpf(3.5, 0.6, rain / 0.45)
		wiping = wiping - TAU if on and rain > 0.45 else -1.0
	(_hung[1][0] as ShaderMaterial).set_shader_parameter("wipe", Vector2(wiping, round_))


## The picture for the panel with the dials, null: the plain ones.
func cluster(t: Texture2D, wide: float) -> void:
	_day(t != null)
	if t == _cluster and is_equal_approx(wide, _cluster_wide):
		return
	_cluster = t
	_cluster_wide = wide
	_paint.set_shader_parameter("cluster", t)
	_paint.set_shader_parameter("cluster_wide", wide if t != null else 0.0)


func _light_up(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers |= Lamplight.CABIN
	for c: Node in n.get_children():
		_light_up(c)


## The sky through the windows, for whoever looks out of this car: without it a dark dash is a black hole under a bright street.
func _day(on: bool) -> void:
	if on and _sky == null:
		_sky = OmniLight3D.new()
		_sky.light_cull_mask = Lamplight.CABIN
		_sky.light_specular = 0.25
		_sky.omni_range = 3.2
		_sky.omni_attenuation = 0.6
		_sky.position = Vector3(0.0, 0.95, -0.15)
		add_child(_sky)
	if _sky != null:
		_sky.visible = on
		var night := clampf(Mats.night_now, 0.0, 1.0)
		_sky.light_energy = lerpf(BRIGHT, GLOW, night)
		_sky.light_color = Color(0.90, 0.95, 1.0).lerp(Color(1.0, 0.70, 0.42), night)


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
	var dead := row.shape.lamps & 3 if row.shape != null else 0
	if on == 0 or dead == 3:
		if beam != null:
			beam.visible = false
			_road.visible = false
		return
	if beam == null:
		beam = SpotLight3D.new()
		beam.light_cull_mask = 0xfffff & ~Lamplight.DEEP
		beam.light_color = Color(1.0, 0.93, 0.80)
		beam.spot_attenuation = 1.1
		beam.light_specular = 0.12
		beam.position = Vector3(0, float(Models.row(row.model).shape.hood[0]) - float(Models.row(row.model).shape.ride) - 0.05, float(Models.row(row.model).shape.nose) - 0.05)
		add_child(beam)
		_road = Headlight.new()
		add_child(_road)
	beam.visible = true
	var shape: Dictionary = Models.row(row.model).shape
	_road.tell(on, dead, Vector3(0.0, -float(shape.ride), float(shape.nose)), Models.bike(row.model) or Models.pedal(row.model))
	# It comes in flat: most of it is lost on the road.
	beam.light_energy = (45.0 if on == 1 else 90.0) * (1.0 if dead == 0 else 0.55)
	beam.position.x = 0.0 if dead == 0 else (0.55 if dead == 1 else -0.55)
	beam.spot_range = 38.0 if on == 1 else 85.0
	beam.spot_angle = 40.0 if on == 1 else 28.0
	beam.rotation.x = -0.10 if on == 1 else -0.03
