extends Node3D
## What a bigger chase brings along: spike strips on the road, the helicopter with its light, the police dog. Where they are
## comes from src/police/pursuit.gd, on every machine. Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const RATE := 22050
const HEARD := 900.0               # m
const PAINT := Color(0.045, 0.06, 0.10)
const STRIPE := Color(0.70, 0.72, 0.74)
const DARK := Color(0.03, 0.03, 0.035)
const GLASS := Color(0.05, 0.08, 0.10)
const FUR := Color(0.16, 0.095, 0.045)
const BLACK := Color(0.03, 0.027, 0.025)

var world: Origin
var police: Node = null            # src/police/police.gd
var _strips: Dictionary = {}       # number -> node
var _heli: Node3D = null
var _rotor: Node3D
var _tail: Node3D
var _lamp: SpotLight3D
var _beam: MeshInstance3D
var _blink: MeshInstance3D
var _noise: AudioStreamPlayer3D
var _dog: Node3D = null
var _legs: Array[Node3D] = []
var _at := Vector3.ZERO            # world: what is shown of the helicopter
var _vel := Vector3.ZERO
var _look := Vector3.ZERO
var _dog_at := Vector3.ZERO
var _time := 0.0
static var _thump: AudioStreamWAV = null
static var _mats: Dictionary = {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_place_strips())


func update(delta: float, night: bool) -> void:
	_time += delta
	_lay()
	_fly(delta, night)
	_run(delta)


# ------------------------------------------------------------------------------------------------------------ the strips
func _lay() -> void:
	var all: Dictionary = police.pursuit.strips
	var new := false
	for n: int in _strips.keys():
		if not all.has(n):
			(_strips[n] as Node).queue_free()
			_strips.erase(n)
	for n: int in all:
		if not _strips.has(n):
			_strips[n] = _strip(float(all[n][2]) * 2.0)
			add_child(_strips[n])
			new = true
	if new:
		_place_strips()


func _place_strips() -> void:
	for n: int in _strips:
		var s: Array = police.pursuit.strips.get(n, [])
		if s.is_empty():
			continue
		var at: Vector3 = s[0]
		var node: Node3D = _strips[n]
		var road: Dictionary = police.combat._wall(at + Vector3.UP * 1.5, at + Vector3.DOWN * 1.5)      # as high as it really is there
		if not road.is_empty():
			at.y = float(road.at.y)
		node.position = world.from_world(at.x, at.y + 0.02, at.z)
		node.rotation.y = float(s[1])


## A folding lattice with rows of hollow points, one mesh.
static func _strip(wide: float) -> MeshInstance3D:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 0.42
	var n := int(wide / step)
	for i in n:
		var x := -wide * 0.5 + (i + 0.5) * step
		for k: float in [-1.0, 1.0]:
			_beam_box(t, Vector3(x - step * 0.5, 0.012, -0.17 * k), Vector3(x + step * 0.5, 0.012, 0.17 * k), 0.035, Color(0.09, 0.09, 0.1))
		for z: float in [-0.17, 0.0, 0.17]:
			for side in 3:
				var a := side * TAU / 3.0
				var b := a + TAU / 3.0
				t.set_color(Color(0.62, 0.64, 0.67))
				t.set_normal(Vector3(cos(a + 1.0), 0.4, sin(a + 1.0)).normalized())
				t.add_vertex(Vector3(x, 0.10, z))
				t.add_vertex(Vector3(x + cos(b) * 0.014, 0.01, z + sin(b) * 0.014))
				t.add_vertex(Vector3(x + cos(a) * 0.014, 0.01, z + sin(a) * 0.014))
	var m := MeshInstance3D.new()
	m.mesh = t.commit()
	m.material_override = _painted(0.4)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func _beam_box(t: SurfaceTool, a: Vector3, b: Vector3, thick: float, c: Color) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized() * thick * 0.5
	var up := Vector3.UP * thick * 0.4
	t.set_color(c)
	t.set_normal(Vector3.UP)
	for p: Vector3 in [a - side + up, b + side + up, b - side + up, a - side + up, a + side + up, b + side + up]:
		t.add_vertex(p)


# ------------------------------------------------------------------------------------------------------- the helicopter
func _fly(delta: float, night: bool) -> void:
	var x: Dictionary = police.pursuit.air
	if x.is_empty() or Clock.tick_count - int(x.fresh) > 90:
		if _heli != null and _heli.visible:
			_heli.visible = false
			_lamp.visible = false
			_beam.visible = false
			_noise.stop()
		return
	if _heli == null:
		_build_heli()
	if not _heli.visible or _at.distance_to(x.at) > 60.0:
		_at = x.at
		_look = x.look
		_vel = Vector3.ZERO
	_heli.visible = true
	# Ten words a second make a smooth flight.
	var was := _at
	_at = _at.lerp(x.at, clampf(delta * 5.0, 0.0, 1.0))
	_look = _look.lerp(x.look, clampf(delta * 6.0, 0.0, 1.0))
	if delta > 0.0:
		_vel = _vel.lerp((_at - was) / delta, clampf(delta * 1.5, 0.0, 1.0))
	var flat := _vel * Vector3(1, 0, 1)
	var nose := flat if flat.length() > 4.0 else (_look - _at) * Vector3(1, 0, 1)
	var yaw := lerp_angle(_heli.rotation.y, atan2(-nose.x, -nose.z), clampf(delta * 1.2, 0.0, 1.0))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	_heli.position = world.from_world(_at.x, _at.y + sin(_time * 0.9) * 0.4, _at.z)
	_heli.rotation = Vector3(clampf(-flat.dot(fwd) * 0.008, -0.3, 0.2), yaw, clampf(-flat.dot(fwd.cross(Vector3.UP)) * 0.01, -0.3, 0.3))
	_rotor.rotation.y += delta * 41.0
	_tail.rotation.x += delta * 90.0
	_blink.visible = fmod(_time, 1.1) < 0.12
	var from := _heli.transform * Vector3(0, -1.25, -1.9)
	var to := world.from_world(_look.x, _look.y, _look.z)
	var far := from.distance_to(to)
	_lamp.visible = night
	_beam.visible = night and far > 5.0
	if night and far > 5.0:
		_lamp.look_at_from_position(from, to, Vector3.FORWARD if absf((to - from).normalized().y) > 0.98 else Vector3.UP)
		_lamp.spot_range = far + 40.0
		_beam.transform = _lamp.transform * Transform3D(Basis.from_scale(Vector3(far * 0.085, far * 0.085, far)), Vector3.ZERO)
	if not _noise.playing:
		_noise.play()
	_noise.position = _heli.position


func _build_heli() -> void:
	_heli = Node3D.new()
	add_child(_heli)
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sections of the body from the nose back: [z, half width, bottom, top, color].
	var hull: Array = [[-3.3, 0.12, -0.75, -0.45], [-2.9, 0.55, -1.05, -0.05], [-2.1, 0.88, -1.2, 0.72], [-1.0, 0.98, -1.25, 1.02], [0.6, 0.98, -1.2, 1.05], [1.7, 0.72, -0.85, 0.98], [2.4, 0.34, -0.12, 0.72], [6.4, 0.16, 0.25, 0.58]]
	for i in hull.size() - 1:
		_ring(t, hull[i], hull[i + 1], i)
	_ring(t, [-3.301, 0.01, -0.61, -0.59], hull[0], 0)
	_block(t, Vector3(0.05, 1.5, 0.75), Vector3(0, 1.05, 6.5), PAINT)
	_block(t, Vector3(1.9, 0.05, 0.42), Vector3(0, 0.45, 5.6), PAINT)
	_block(t, Vector3(0.95, 0.5, 1.9), Vector3(0, 1.22, 0.3), PAINT)
	_block(t, Vector3(0.12, 0.55, 0.12), Vector3(0, 1.65, 0.0), DARK)
	for x: float in [-1.0, 1.0]:
		_block(t, Vector3(0.09, 0.09, 3.9), Vector3(x * 1.12, -1.95, -0.3), DARK)
		for z: float in [-1.3, 0.7]:
			_block(t, Vector3(0.07, 0.85, 0.07), Vector3(x * 1.0, -1.55, z), DARK)
	_block(t, Vector3(0.36, 0.3, 0.42), Vector3(0, -1.28, -1.9), DARK)
	t.generate_normals()
	var body := MeshInstance3D.new()
	body.mesh = t.commit()
	body.material_override = _painted(0.35)
	_heli.add_child(body)
	for x: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "POLICE"
		l.font_size = 96
		l.outline_size = 0
		l.pixel_size = 0.0052
		l.modulate = STRIPE
		l.position = Vector3(x * 0.995, -0.42, -0.1)
		l.rotation.y = x * PI * 0.5
		_heli.add_child(l)
	_rotor = _blades(5.1, 0.3)
	_rotor.position = Vector3(0, 1.95, 0)
	_heli.add_child(_rotor)
	_tail = Node3D.new()
	_tail.position = Vector3(0.16, 1.0, 6.55)
	_heli.add_child(_tail)
	var small := _blades(0.85, 0.12)
	small.rotation.z = PI * 0.5
	_tail.add_child(small)
	_blink = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.14
	ball.height = 0.28
	ball.radial_segments = 8
	ball.rings = 4
	_blink.mesh = ball
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(4.0, 0.2, 0.1)
	_blink.material_override = red
	_blink.position = Vector3(0, -1.32, 0.6)
	_heli.add_child(_blink)
	_lamp = SpotLight3D.new()
	_lamp.spot_angle = 5.5
	_lamp.spot_angle_attenuation = 0.35
	_lamp.spot_attenuation = 0.15
	_lamp.light_energy = 14.0
	_lamp.light_color = Color(0.93, 0.96, 1.0)
	add_child(_lamp)
	_beam = MeshInstance3D.new()
	_beam.mesh = _cone()
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_noise = AudioStreamPlayer3D.new()
	_noise.stream = thump()
	_noise.unit_size = 45.0
	_noise.max_distance = HEARD
	_noise.volume_db = -3.0
	if AudioServer.get_bus_index(&"Street") >= 0:
		_noise.bus = &"Street"
	add_child(_noise)


## Eight corners each, dark glass in front of the cabin and above its belt, a pale stripe below.
static func _ring(t: SurfaceTool, a: Array, b: Array, at: int) -> void:
	var p: Array = []
	for s: Array in [a, b]:
		var z := float(s[0])
		var w := float(s[1])
		var lo := float(s[2])
		var hi := float(s[3])
		var ring := PackedVector3Array()
		for k in 10:
			var q: Vector2 = [Vector2(0.55, 0.0), Vector2(1.0, 0.22), Vector2(1.0, 0.30), Vector2(1.0, 0.52), Vector2(0.62, 1.0), Vector2(-0.62, 1.0), Vector2(-1.0, 0.52), Vector2(-1.0, 0.30), Vector2(-1.0, 0.22), Vector2(-0.55, 0.0)][k]
			ring.append(Vector3(q.x * w, lerpf(lo, hi, q.y), z))
		p.append(ring)
	for k in 10:
		var n := (k + 1) % 10
		var c := PAINT
		if k == 1 or k == 7:
			c = STRIPE
		elif at < 4 and (k == 3 or k == 5) or at < 2 and k == 4:
			c = GLASS
		t.set_smooth_group(-1)
		t.set_color(c)
		for v: Vector3 in [p[0][k], p[1][k], p[0][n], p[0][n], p[1][k], p[1][n]]:
			t.add_vertex(v)


static func _block(t: SurfaceTool, size: Vector3, at: Vector3, c: Color) -> void:
	t.set_smooth_group(-1)
	t.set_color(c)
	var h := size * 0.5
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			var q: Array = [n - u - v, n + u - v, n + u + v, n - u + v]
			for k: int in [0, 2, 1, 0, 3, 2]:
				t.add_vertex(at + (q[k] as Vector3) * h)


## Two crossed blades and the blur they make.
static func _blades(long: float, wide: float) -> Node3D:
	var n := Node3D.new()
	for k in 2:
		var b := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(long * 2.0, 0.03, wide)
		b.mesh = box
		var m := StandardMaterial3D.new()
		m.albedo_color = DARK
		b.material_override = m
		b.rotation.y = k * PI * 0.5
		n.add_child(b)
	var disc := MeshInstance3D.new()
	var round_ := CylinderMesh.new()
	round_.top_radius = long
	round_.bottom_radius = long
	round_.height = 0.01
	round_.radial_segments = 24
	disc.mesh = round_
	var blur := StandardMaterial3D.new()
	blur.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.albedo_color = Color(0.05, 0.05, 0.055, 0.16)
	disc.material_override = blur
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(disc)
	return n


## What shows of the light in the air: from a point one meter wide per meter, fading out downwards.
static func _cone() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 20:
		var a := k * TAU / 20.0
		var b := a + TAU / 20.0
		for s in 6:
			var z0 := s / 6.0
			var z1 := (s + 1) / 6.0
			for q: Array in [[a, z0], [b, z1], [b, z0], [a, z0], [a, z1], [b, z1]]:
				t.set_color(Color(0.75, 0.85, 1.0, 0.055 * (1.0 - float(q[1])) + 0.004))
				t.add_vertex(Vector3(cos(float(q[0])) * float(q[1]), sin(float(q[0])) * float(q[1]), -float(q[1])))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	t.set_material(m)
	return t.commit()


# -------------------------------------------------------------------------------------------------------------- the dog
func _run(delta: float) -> void:
	var x: Dictionary = police.pursuit.hound
	if x.is_empty() or Clock.tick_count - int(x.fresh) > 60:
		if _dog != null:
			_dog.visible = false
		return
	if _dog == null:
		_build_dog()
	if not _dog.visible or _dog_at.distance_to(x.at) > 15.0:
		_dog_at = x.at
	_dog.visible = true
	_dog_at = _dog_at.lerp(x.at, clampf(delta * 11.0, 0.0, 1.0))
	var runs: bool = x.runs
	var p := fmod(_time * 2.7, 1.0) * TAU
	_dog.position = world.from_world(_dog_at.x, _dog_at.y + (absf(sin(p * 0.5)) * 0.12 if runs else 0.0), _dog_at.z)
	_dog.rotation = Vector3(sin(p) * 0.13 if runs else 0.0, lerp_angle(_dog.rotation.y, float(x.yaw), clampf(delta * 9.0, 0.0, 1.0)), 0.0)
	for k in 4:                        # a gallop: front pair and back pair
		_legs[k].rotation.x = sin(p + (0.0 if k < 2 else 2.6) + (k % 2) * 0.4) * 0.95 if runs else 0.0


## Nobody has a face here, but it isn't a person.
func _build_dog() -> void:
	_dog = dog(FUR, true, _legs)
	add_child(_dog)


## It looks along -z. legs: filled with the four hips. vest: it is on duty.
static func dog(fur: Color, vest: bool, legs: Array) -> Node3D:
	var out := Node3D.new()
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(t, Vector3(0.24, 0.30, 0.46), Vector3(0, 0.56, -0.16), fur)
	_block(t, Vector3(0.20, 0.24, 0.46), Vector3(0, 0.55, 0.24), BLACK)
	_block(t, Vector3(0.25, 0.10, 0.62), Vector3(0, 0.69, 0.02), BLACK)
	_block(t, Vector3(0.15, 0.26, 0.18), Vector3(0, 0.77, -0.42), fur)
	_block(t, Vector3(0.17, 0.17, 0.20), Vector3(0, 0.91, -0.52), fur)
	_block(t, Vector3(0.085, 0.085, 0.16), Vector3(0, 0.875, -0.69), BLACK)
	for s: float in [-1.0, 1.0]:
		_block(t, Vector3(0.05, 0.12, 0.03), Vector3(s * 0.055, 1.04, -0.47), BLACK)
	_block(t, Vector3(0.06, 0.06, 0.36), Vector3(0, 0.56, 0.62), BLACK)
	if vest:
		_block(t, Vector3(0.26, 0.16, 0.24), Vector3(0, 0.60, -0.14), Color(0.03, 0.05, 0.10))
	t.generate_normals()
	var b := MeshInstance3D.new()
	b.mesh = t.commit()
	b.material_override = _painted(0.9)
	out.add_child(b)
	for k in 4:
		var hip := Node3D.new()
		hip.position = Vector3(-0.09 if k % 2 == 0 else 0.09, 0.50, -0.30 if k < 2 else 0.36)
		var l := SurfaceTool.new()
		l.begin(Mesh.PRIMITIVE_TRIANGLES)
		_block(l, Vector3(0.075, 0.28, 0.10), Vector3(0, -0.12, 0), fur)
		_block(l, Vector3(0.05, 0.26, 0.055), Vector3(0, -0.36, 0.01 if k < 2 else 0.04), fur)
		_block(l, Vector3(0.06, 0.04, 0.10), Vector3(0, -0.48, -0.02), BLACK)
		l.generate_normals()
		var m := MeshInstance3D.new()
		m.mesh = l.commit()
		m.material_override = _painted(0.9)
		hip.add_child(m)
		out.add_child(hip)
		legs.append(hip)
	return out


# ---------------------------------------------------------------------------------------------------------------- shared
static func _painted(rough: float) -> StandardMaterial3D:
	if not _mats.has(rough):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = rough
		m.metallic = 0.2 if rough < 0.5 else 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED if rough == 0.4 else BaseMaterial3D.CULL_BACK
		_mats[rough] = m
	return _mats[rough]


## Two blades going round, a turbine above them: six beats that fit.
static func thump() -> AudioStreamWAV:
	if _thump != null:
		return _thump
	var beat := RATE / 13
	var n := beat * 6
	var b := PackedByteArray()
	b.resize(n * 2)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var low := 0.0
	for i in n:
		var s := float(i % beat) / RATE
		var hit := exp(-s * 48.0)
		low += (dice.randf_range(-1.0, 1.0) - low) * 0.18
		var x := sin(TAU * 78.0 * s * (1.0 - s * 3.0)) * hit * 0.8 + low * (0.25 + hit * 1.3)
		x += sin(TAU * roundf(1130.0 * n / RATE) * i / n) * 0.035 + sin(TAU * roundf(2210.0 * n / RATE) * i / n) * 0.02
		b.encode_s16(i * 2, int(tanh(x * 1.2) * 26000.0))
	_thump = AudioStreamWAV.new()
	_thump.format = AudioStreamWAV.FORMAT_16_BITS
	_thump.mix_rate = RATE
	_thump.data = b
	_thump.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_thump.loop_end = n
	return _thump
