extends Node3D
## The water of src/world/hoses.gd: drops along the way it takes, mist where it lands, the hose on the street and the hiss.
## Child of the floating origin; one MultiMesh for all of it.

const EVERYWHERE := AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)      # for MultiMeshes: or the engine works out their box anew each time one moves
const Origin := preload("res://src/world/origin.gd")
const Hoses := preload("res://src/world/hoses.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Cost := preload("res://src/core/cost.gd")
const MOST := 4                    # jets drawn at once, the nearest
const DROPS := 110                 # of each in the air
const MIST := 34                   # and where it lands
const LINKS := 12                  # pieces of hose

var world: Origin
var hoses: Hoses
var fleet: Fleet
var _water: MultiMeshInstance3D
var _pipe: MultiMeshInstance3D
var _hiss: Array[AudioStreamPlayer3D] = []
var _soft: Dictionary = {}         # person id -> [from, way], local, as drawn
var _time := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(by: Vector3) -> void:
		position = Vector3.ZERO
		for s: Array in _soft.values():
			s[0] += by)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dot()
	m.set_meta(&"retro_skip", true)
	var q := QuadMesh.new()
	q.material = m
	_water = _many(q, MOST * (DROPS + MIST))
	var c := CylinderMesh.new()
	c.top_radius = 0.035
	c.bottom_radius = 0.035
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 0
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.62, 0.55, 0.25)
	cloth.roughness = 0.95
	c.material = cloth
	_pipe = _many(c, MOST * LINKS)
	for k in 2:
		var p := AudioStreamPlayer3D.new()
		var wav := Locks._wav(0.8, func(t: float, d: RandomNumberGenerator) -> float: return d.randf_range(-0.5, 0.5) * (0.85 + 0.15 * sin(t * TAU * 7.5)))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(0.8 * Locks.RATE)
		p.stream = wav
		p.bus = &"SFX"
		p.unit_size = 5.0
		p.max_distance = 90.0
		p.volume_db = -7.0
		add_child(p)
		_hiss.append(p)


static func _dot() -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t


func _many(mesh: Mesh, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = mesh is QuadMesh
	mm.mesh = mesh
	mm.custom_aabb = EVERYWHERE
	mm.instance_count = n
	mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 160, 800))
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return i


func update(delta: float, eye: Vector3) -> void:
	var t0 := Cost.begin()
	_time += delta
	var near: Array = []
	for id: int in hoses.jets:
		var j: Hoses.Jet = hoses.jets[id]
		var from := world.from_world(j.from.x, j.from.y, j.from.z)
		if j.cannon and fleet.cars.rows.has(j.car):       # sits on the roof as that is drawn
			var r: Cars.Row = fleet.cars.rows[j.car]
			from = fleet.drawn(j.car) * (r.xf().affine_inverse() * Hoses.muzzle(r))
		var s: Array = _soft.get_or_add(id, [from, j.way])
		var k := 1.0 - exp(-14.0 * delta)
		s[0] = from if j.cannon else (s[0] as Vector3).lerp(from, k)
		s[1] = (s[1] as Vector3).lerp(j.way, k)
		near.append([(s[0] as Vector3).distance_to(eye), id])
	for id: int in _soft.keys():
		if not hoses.jets.has(id):
			_soft.erase(id)
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n := 0
	var links := 0
	for i in mini(near.size(), MOST):
		var j: Hoses.Jet = hoses.jets[near[i][1]]
		var s: Array = _soft[near[i][1]]
		n = _jet(n, s[0], s[1], world.from_world(j.to.x, j.to.y, j.to.z), 1.5 if j.cannon else 0.8)
		if not j.cannon and fleet.cars.rows.has(j.car):
			links = _hose(links, fleet.drawn(j.car), Models.row((fleet.cars.rows[j.car] as Cars.Row).model).shape, s[0])
	_water.multimesh.visible_instance_count = n
	_pipe.multimesh.visible_instance_count = links
	for k in _hiss.size():
		var p := _hiss[k]
		if k < near.size() and float(near[k][0]) < 90.0:
			p.position = _soft[near[k][1]][0]
			if not p.playing:
				p.play(k * 0.31)
		elif p.playing:
			p.stop()
	Cost.end(&"hose_view", t0)


## Each drop is somewhere on its way at any time; nothing is remembered.
func _jet(n: int, from: Vector3, way: Vector3, to: Vector3, size: float) -> int:
	var flat := Vector2(way.x, way.z).length()
	var last := clampf(Vector2(to.x - from.x, to.z - from.z).length() / maxf(flat, 1.0), 0.1, 4.0)
	for k in DROPS:
		var a := fposmod(k * 0.618034, 1.0)
		var b := fposmod(k * 0.754877, 1.0)
		var t := fposmod(k / float(DROPS) + _time / last, 1.0) * last
		var u := t / last
		var p := from + way * t + Vector3.DOWN * 0.5 * Hoses.FALLS * t * t
		var wide := (0.02 + 0.42 * u * u) * size
		p += Vector3(a - 0.5, b - 0.5, fposmod(a + b, 1.0) - 0.5) * 2.0 * wide
		var big := lerpf(0.10, 0.52, u) * size * (0.7 + 0.6 * b)
		_water.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * big), p))
		_water.multimesh.set_instance_color(n, Color(0.82, 0.88, 0.93, lerpf(0.75, 0.22, u)))
		n += 1
	for k in MIST:
		var a := fposmod(k * 0.618034, 1.0) * TAU
		var t := fposmod(k * 0.381966 + _time * 1.7, 1.0)
		var out := Vector3(cos(a), 0, sin(a)) * (0.3 + 1.5 * t) * size
		var p := to + out + Vector3.UP * (0.15 + 1.3 * t * (1.0 - 0.55 * t)) * size
		_water.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * (0.35 + 0.8 * t) * size), p))
		_water.multimesh.set_instance_color(n, Color(0.85, 0.89, 0.93, 0.28 * (1.0 - t)))
		n += 1
	return n


## Off the pump, along the street with some slack, up to their hands.
func _hose(n: int, car: Transform3D, s: Dictionary, hand: Vector3) -> int:
	var a := car * Vector3(float(s.width) * 0.5, 0.95 - float(s.ride), -0.9)
	var b := hand
	var floor_ := minf(a.y - 0.9, b.y - 1.05)
	var side := (b - a).cross(Vector3.UP).normalized() * minf(a.distance_to(b) * 0.12, 1.4)
	var was := a
	for k in LINKS:
		var u := float(k + 1) / LINKS
		var p := a.lerp(b, u) + side * sin(u * PI * 2.0)
		p.y = lerpf(lerpf(a.y, floor_ + 0.04, smoothstep(0.0, 0.22, u)), b.y, smoothstep(0.80, 1.0, u))
		var along := p - was
		var y := along / maxf(along.length(), 0.01)
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		_pipe.multimesh.set_instance_transform(n, Transform3D(Basis(x, y * (along.length() + 0.03), x.cross(y)), (p + was) * 0.5))
		n += 1
		was = p
	return n
