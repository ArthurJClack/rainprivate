extends Node3D
## The city's cameras (src/police/cameras.gd): brackets over doors, domes and plate readers on their posts, a light on each,
## and while focus is held (N) the ground each one looks at. Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Pursuit := preload("res://src/view/pursuit_view.gd")
const Cost := preload("res://src/core/cost.gd")
const K := Cameras.K
const St := Cameras.St
const COLORS := {K.SHOP: Color(1.0, 0.62, 0.16), K.CLOUD: Color(0.28, 0.62, 1.0), K.READER: Color(0.78, 0.42, 1.0)}
const GRAY := Color(0.42, 0.44, 0.45)
const PALE := Color(0.62, 0.63, 0.62)
const DARK := Color(0.03, 0.032, 0.035)
const SHOWN := 75.0                # m, in focus
const RINGS := 5                   # steps from below the lens to as far as it sees
const RAYS := 90                   # a frame, while the ground is being felt out

var world: Origin
var cameras: Cameras
var focus := 0.0                   # 0 .. 1
var _lights: MultiMeshInstance3D
var _shops: MultiMeshInstance3D
var _thin: MultiMeshInstance3D     # the posts a car takes down
var _nth: Dictionary = {}          # camera number -> which of those it is
var _falls: Dictionary = {}        #   and how far over, while it goes
var _turned: Array = []            # cameras something happened to since the last frame
var _loops: Array = []             # the ones that blink
var _states := PackedInt32Array()
var _fields: Dictionary = {}       # camera number -> MeshInstance3D
var _felt: Dictionary = {}         # camera number -> [points in world coordinates, how many are done]
var _paint: Dictionary = {}
var _bang: GPUParticles3D
var _click: AudioStreamPlayer3D
var _blinks := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = world.from_world(0.0, 0.0, 0.0)       # what is in here has world coordinates
	var by := {K.SHOP: [], K.CLOUD: [], K.READER: []}
	var domes: Array = []              # small ones on a wall
	var thin: Array = []
	for c in cameras.list:
		(domes if c.cloud or c.wall else (thin if c.solar else by[c.kind] as Array)).append(c)
		_states.append(-1)
	_turned = cameras.list.duplicate()
	cameras.turned.connect(func(c: Cameras.Cam) -> void: _turned.append(c))
	_shops = _many(by[K.SHOP], _bracket())
	var boxes := {}                    # two cameras may share one
	var indoors: Array = []
	for c: Cameras.Cam in by[K.SHOP] + domes:
		if c.box == Vector3.INF:
			continue
		if c.box_turn == INF:
			boxes[c.box] = c.turn
		else:
			indoors.append(c)
	_many(domes, _eyeball())
	var low := _many(indoors, _recorder(false)).multimesh
	for i in indoors.size():
		low.set_instance_transform(i, Transform3D(Basis(Vector3.UP, indoors[i].box_turn), indoors[i].box))
	var mm_ := _many(by[K.SHOP].slice(0, boxes.size()), _recorder(true)).multimesh
	for i in boxes.size():
		mm_.set_instance_transform(i, Transform3D(Basis(Vector3.UP, boxes.values()[i]), boxes.keys()[i]))
	_many(by[K.CLOUD], _dome())
	_many(by[K.READER], _reader())
	_thin = _many(thin, _solar())
	for i in thin.size():
		_nth[(thin[i] as Cameras.Cam).n] = i
	_lights = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var ball := SphereMesh.new()
	ball.radius = 0.028
	ball.height = 0.056
	ball.radial_segments = 6
	ball.rings = 3
	mm.mesh = ball
	mm.instance_count = cameras.list.size()
	for c in cameras.list:
		mm.set_instance_transform(c.n, Transform3D(Basis(), _light_at(c)))
		mm.set_instance_color(c.n, Color.BLACK)
	_lights.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	_lights.material_override = m
	_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lights)


static func _light_at(c: Cameras.Cam) -> Vector3:
	if c.solar:
		return c.at + Basis(Vector3.UP, c.turn) * Vector3(0.0, 0.13, -0.02)
	if c.kind == K.SHOP or c.wall:
		return c.at + Basis(Vector3.UP, c.yaw + PI if not c.wall else c.turn) * Vector3(0.0, -0.05, 0.05)
	return c.at + Basis(Vector3.UP, c.turn) * Vector3(0.0, 0.16, 0.12)


func _many(list: Array, mesh: ArrayMesh) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var c: Cameras.Cam = list[i]
		var stretch := Vector3(1, 1, 1) if c.kind != K.READER or c.solar else Vector3(absf(c.arm), 1, 1)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, c.turn) * Basis.from_scale(stretch), c.foot))
	n.multimesh = mm
	n.material_override = Pursuit._painted(0.5)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


## Its foot is on the wall, +z away from it.
static func _bracket() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	Pursuit._block(t, Vector3(0.12, 0.16, 0.03), Vector3(0, 0, 0.015), GRAY)
	Pursuit._block(t, Vector3(0.035, 0.035, 0.36), Vector3(0, 0.03, 0.2), GRAY)
	Pursuit._block(t, Vector3(0.05, 0.1, 0.05), Vector3(0, 0.0, 0.36), GRAY)
	t.generate_normals()
	return t.commit()


## The gray box its wire runs into, a small window with the time in its door.
static func _recorder(piped: bool) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	Pursuit._block(t, Vector3(0.3, 0.4, 0.14), Vector3.ZERO, GRAY)
	Pursuit._block(t, Vector3(0.26, 0.36, 0.02), Vector3(0, 0, 0.075), PALE)
	Pursuit._block(t, Vector3(0.14, 0.05, 0.02), Vector3(0, 0.1, 0.082), DARK)
	Pursuit._block(t, Vector3(0.025, 0.07, 0.03), Vector3(0.1, -0.04, 0.09), DARK)
	if piped:
		Pursuit._block(t, Vector3(0.03, 1.1, 0.03), Vector3(0, 0.75, -0.04), GRAY)
	t.generate_normals()
	return t.commit()


## The kind that sends its pictures away: a small ball on an arm.
static func _eyeball() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	Pursuit._block(t, Vector3(0.14, 0.14, 0.03), Vector3(0, 0, 0.015), PALE)
	Pursuit._block(t, Vector3(0.05, 0.05, 0.26), Vector3(0, 0, 0.14), PALE)
	Pursuit._block(t, Vector3(0.18, 0.07, 0.18), Vector3(0, -0.05, 0.25), PALE)
	Pursuit._block(t, Vector3(0.14, 0.07, 0.14), Vector3(0, -0.115, 0.25), DARK)
	Pursuit._block(t, Vector3(0.08, 0.04, 0.08), Vector3(0, -0.165, 0.25), DARK)
	t.generate_normals()
	return t.commit()


static func _dome() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	Pursuit._block(t, Vector3(0.34, 0.3, 0.34), Vector3(0, 0.15, 0), DARK)
	Pursuit._block(t, Vector3(0.15, 7.7, 0.15), Vector3(0, 3.85, 0), GRAY)
	Pursuit._block(t, Vector3(1.0, 0.08, 0.08), Vector3(-0.45, 7.62, 0), GRAY)
	Pursuit._block(t, Vector3(0.3, 0.42, 0.2), Vector3(0.05, 3.0, 0.16), PALE)      # its cabinet
	Pursuit._block(t, Vector3(0.34, 0.12, 0.34), Vector3(-0.9, 7.54, 0), PALE)
	for k in 8:                        # half a ball of dark glass
		var a := k * TAU / 8.0
		var b := (k + 1) * TAU / 8.0
		for r in 2:
			var h0 := 7.48 - 0.13 * r
			var h1 := 7.35 - 0.05 * r
			var w0 := 0.16 - 0.04 * r
			var w1 := 0.12 - 0.12 * r
			t.set_smooth_group(0)
			t.set_color(DARK)
			var m := Vector3(-0.9, 0, 0)
			var p := [m + Vector3(cos(a) * w0, h0, sin(a) * w0), m + Vector3(cos(b) * w0, h0, sin(b) * w0), m + Vector3(cos(b) * w1, h1, sin(b) * w1), m + Vector3(cos(a) * w1, h1, sin(a) * w1)]
			for i: int in [0, 2, 1, 0, 3, 2]:
				t.add_vertex(p[i])
	t.generate_normals()
	return t.commit()


## A post, an arm of 1 m (stretched to what the road needs) and the box at its end.
static func _reader() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	Pursuit._block(t, Vector3(0.05, 6.0, 0.18), Vector3(0, 3.0, 0), GRAY)
	Pursuit._block(t, Vector3(1.0, 0.1, 0.1), Vector3(-0.5, 5.9, 0), GRAY)
	for z: float in [-0.28, 0.28]:
		Pursuit._block(t, Vector3(0.09, 0.2, 0.34), Vector3(-1.0, 5.7, z), PALE)
		Pursuit._block(t, Vector3(0.065, 0.13, 0.02), Vector3(-1.0, 5.7, z * 1.64), DARK)
	t.generate_normals()
	return t.commit()


## A thin post at the curb: a panel turned to the south, a box and one lens that looks down the road (-z).
static func _solar() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	Pursuit._block(t, Vector3(0.26, 0.06, 0.26), Vector3(0, 0.03, 0), GRAY)
	Pursuit._block(t, Vector3(0.075, 4.1, 0.075), Vector3(0, 2.05, 0), DARK)
	Pursuit._block(t, Vector3(0.16, 0.2, 0.3), Vector3(0, 3.5, -0.08), PALE)
	Pursuit._block(t, Vector3(0.18, 0.02, 0.36), Vector3(0, 3.61, -0.11), PALE)          # its hood
	Pursuit._block(t, Vector3(0.1, 0.1, 0.03), Vector3(0, 3.52, -0.24), DARK)
	Pursuit._block(t, Vector3(0.1, 0.04, 0.03), Vector3(0, 3.44, -0.24), Color(0.16, 0.02, 0.03))
	Pursuit._block(t, Vector3(0.2, 0.26, 0.12), Vector3(0, 2.9, 0.08), GRAY)             # its battery
	var tilt := deg_to_rad(38.0)
	var lean := Basis(Vector3.RIGHT, -tilt)       # the panel: a dark sheet in a pale frame, its back pale too
	var mid := Vector3(0, 4.14, 0)
	for q: Array in [[Vector2(0.36, 0.3), 0.0, PALE, true], [Vector2(0.36, 0.3), -0.012, GRAY, false], [Vector2(0.33, 0.27), 0.004, Color(0.012, 0.022, 0.06), true]]:
		var h: Vector2 = q[0]
		var p := [Vector3(-h.x, q[1], -h.y), Vector3(h.x, q[1], -h.y), Vector3(h.x, q[1], h.y), Vector3(-h.x, q[1], h.y)]
		t.set_color(q[2])
		for i: int in ([0, 1, 2, 0, 2, 3] if bool(q[3]) else [0, 2, 1, 0, 3, 2]):
			t.add_vertex(mid + lean * (p[i] as Vector3))
	t.generate_normals()
	return t.commit()


## Standing, or lying where the car went, with a little way to fall.
func _topple(c: Cameras.Cam, delta: float) -> void:
	var k: float = move_toward(float(_falls.get(c.n, 0.0)), 1.0 if c.state == St.DOWN else 0.0, delta * 1.9 if c.state == St.DOWN else 9.0)
	_falls[c.n] = k
	var over := Basis(Vector3.UP, c.turn) * Vector3.RIGHT
	var angle := ease(k, 2.4) * deg_to_rad(87.0)
	_thin.multimesh.set_instance_transform(int(_nth[c.n]), Transform3D(Basis(over, -angle) * Basis(Vector3.UP, c.turn), c.foot + Vector3.UP * 0.05 * k))
	if k <= 0.0 or k >= 1.0:
		_falls.erase(c.n)


## Every frame.
func update(delta: float, eye: Vector3, on: bool) -> void:
	var t0 := Cost.begin()
	position = world.from_world(0.0, 0.0, 0.0)
	var blink := fmod(Clock.tick_count * Clock.DT, 1.6) < 0.8
	if blink != _blinks:
		_turned.append_array(_loops)
	for c: Cameras.Cam in _turned:
		if _states[c.n] != c.state or c.state == St.LOOPED and blink != _blinks:
			if c.state == St.LOOPED and not _loops.has(c):
				_loops.append(c)
			elif c.state != St.LOOPED:
				_loops.erase(c)
			if c.state in [St.BROKEN, St.DOWN] and _states[c.n] >= 0:
				_break(c)
			if c.solar and (c.state == St.DOWN or _states[c.n] == St.DOWN):
				_falls[c.n] = 0.0 if c.state == St.DOWN else 1.0
			_states[c.n] = c.state
			var glow: Color = COLORS[c.kind] * 2.2 if c.state == St.ON else (COLORS[c.kind] * 1.4 if c.state == St.LOOPED and blink else Color(0.01, 0.01, 0.01))
			_lights.multimesh.set_instance_color(c.n, glow)
	_turned.clear()
	_blinks = blink
	for n: int in _falls.keys():
		_topple(cameras.list[n], delta)
	focus = move_toward(focus, float(on), delta * 5.0)
	_look_through(eye)
	Cost.end(&"cameras_view", t0)


# --------------------------------------------------------------------------------------------------------- what they see
func _look_through(eye: Vector3) -> void:
	if focus <= 0.0:
		for n: int in _fields:
			(_fields[n] as Node3D).visible = false
		return
	for k: int in K.values():
		var m: StandardMaterial3D = _paint_of(k)
		m.albedo_color = Color(COLORS[k], 0.26 * focus)
	var rays := RAYS
	for c in cameras.list:
		var near := c.at.distance_to(eye) < SHOWN and c.state == St.ON
		var n: MeshInstance3D = _fields.get(c.n)
		if n != null:
			n.visible = near
		elif near and rays > 0:
			rays = _feel(c, rays)


func _paint_of(k: int) -> StandardMaterial3D:
	if not _paint.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		_paint[k] = m
	return _paint[k]


## The ground it looks at, up to the first wall each way, a few rays a frame. Walls don't move, so it is done once.
func _feel(c: Cameras.Cam, rays: int) -> int:
	var all := c.wide >= PI
	var spokes := 40 if all else 18
	var f: Array = _felt.get_or_add(c.n, [[], 0])
	var lines: Array = f[0]
	while lines.size() < spokes + 1:
		if rays <= 0:
			return 0
		var a := c.yaw + (TAU * lines.size() / spokes if all else lerpf(-c.wide, c.wide, float(lines.size()) / spokes))
		var dir := Vector3(-sin(a), 0, -cos(a))
		var line := PackedVector3Array()
		var street := c.foot.y - (float(cameras.row.shop.high) if c.kind == K.SHOP or c.wall else 0.0)
		var last := _ground(c.at, street + 1.6, street)
		rays -= 1
		line.append(last)
		for r in RINGS:
			var out := c.far * (r + 1) / RINGS
			out = sqrt(maxf(out * out - pow(c.at.y - last.y, 2.0), 0.01))
			var p := _ground(Vector3(c.at.x, 0, c.at.z) + dir * out, last.y + 1.8, last.y)
			var stop := cameras.combat._wall(c.at, p + Vector3.UP * 0.9)
			rays -= 2
			if not stop.is_empty():
				var w: Vector3 = stop.at
				var d := maxf(Vector2(w.x - c.at.x, w.z - c.at.z).length() - 0.1, Vector2(last.x - c.at.x, last.z - c.at.z).length())
				last = Vector3(c.at.x, last.y, c.at.z) + dir * d
				while line.size() <= RINGS:
					line.append(last)
				break
			last = p
			line.append(p)
		lines.append(line)
	_felt.erase(c.n)
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in spokes:
		var a: PackedVector3Array = lines[i]
		var b: PackedVector3Array = lines[i + 1]
		for r in RINGS:
			var c0 := Color(1, 1, 1, 1.0 - 0.55 * r / RINGS)
			var c1 := Color(1, 1, 1, 1.0 - 0.55 * (r + 1) / RINGS)
			for v: Array in [[a[r], c0], [b[r + 1], c1], [b[r], c0], [a[r], c0], [a[r + 1], c1], [b[r + 1], c1]]:
				t.set_color(v[1])
				t.add_vertex((v[0] as Vector3) + Vector3.UP * 0.07)
		_edge(t, a[RINGS], b[RINGS])
	if not all:
		for l: PackedVector3Array in [lines[0], lines[spokes]]:
			for r in RINGS:
				_edge(t, l[r], l[r + 1])
	var n := MeshInstance3D.new()
	n.mesh = t.commit()
	n.material_override = _paint_of(c.kind)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	_fields[c.n] = n
	return rays


## A low fence of light where it ends.
static func _edge(t: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var low := Color(1, 1, 1, 1.0)
	var high := Color(1, 1, 1, 0.0)
	for v: Array in [[a, low, 0.05], [b, low, 0.05], [b, high, 0.55], [a, low, 0.05], [b, high, 0.55], [a, high, 0.55]]:
		t.set_color(v[1])
		t.add_vertex((v[0] as Vector3) + Vector3.UP * float(v[2]))


func _ground(at: Vector3, from: float, or_else: float) -> Vector3:
	var h := cameras.combat._wall(Vector3(at.x, from, at.z), Vector3(at.x, from - 7.0, at.z))
	return Vector3(at.x, float(h.at.y) if not h.is_empty() else or_else, at.z)


# ------------------------------------------------------------------------------------------------------------- broken
func _break(c: Cameras.Cam) -> void:
	if _bang == null:
		_bang = GPUParticles3D.new()
		_bang.one_shot = true
		_bang.emitting = false
		_bang.amount = 26
		_bang.lifetime = 0.7
		_bang.explosiveness = 1.0
		var p := ParticleProcessMaterial.new()
		p.direction = Vector3(0, 0.3, 0)
		p.spread = 90.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 4.0
		p.scale_min = 0.4
		_bang.process_material = p
		var q := BoxMesh.new()
		q.size = Vector3(0.02, 0.02, 0.05)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(3.0, 1.9, 0.8)
		q.material = m
		_bang.draw_pass_1 = q
		add_child(_bang)
		_click = AudioStreamPlayer3D.new()
		_click.stream = _smash()
		_click.max_distance = 60.0
		_click.unit_size = 6.0
		if AudioServer.get_bus_index(&"Street") >= 0:
			_click.bus = &"Street"
		add_child(_click)
	_bang.position = c.at
	_bang.restart()
	_click.position = c.at
	_click.play()


## Glass, then a short in the wire.
static func _smash() -> AudioStreamWAV:
	var d := RandomNumberGenerator.new()
	d.seed = 8
	var n := int(0.55 * 22050)
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n:
		var t := i / 22050.0
		var v := d.randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.8
		for f: float in [2310.0, 3170.0, 4405.0]:
			v += sin(TAU * f * t) * exp(-t * (18.0 + f * 0.004)) * 0.16
		if t > 0.12:
			v += signf(sin(TAU * 118.0 * t)) * float(sin(t * 160.0) > 0.2) * exp(-(t - 0.12) * 9.0) * 0.2 * d.randf()
		b.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = b
	return w
