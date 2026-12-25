extends Node3D
## The bridges to the port, from src/world/drawbridge.gd: the halves of the deck, the arms and their lamps, the bell, and the
## ship that all of this is for. Child of the floating origin.

const Bridges := preload("res://src/world/drawbridge.gd")
const Origin := preload("res://src/world/origin.gd")
const Mats := preload("res://src/view/materials.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Sea := preload("res://src/world/sea.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 900.0                 # m
const WAY := 230.0                 # m the ship is there before and after the bridge
const GREEN := Color(0.10, 0.24, 0.20)
const RATE := 22050

class Look:
	var span: Bridges.Span
	var leaves: Array[Node3D] = []
	var arms: Array[Node3D] = []   # turn about their own z
	var lamps: Array[MeshInstance3D] = []
	var ship: Node3D
	var sail := 1.0                # which way it goes
	var bell: AudioStreamPlayer3D
	var motor: AudioStreamPlayer3D
	var horn: AudioStreamPlayer3D
	var blew := false
	var was := 0

var world: Origin
var bridges: Bridges
var cars: Node = null              # src/vehicles/cars.gd: who drives through an arm
var snapped := Callable()          # (at: Vector3 world): an arm broke
var _looks: Array[Look] = []
var _lit: StandardMaterial3D
var _dark: StandardMaterial3D
static var _sounds: Dictionary = {}


func _ready() -> void:
	Mats.prepare()
	world.shifted.connect(func(_by: Vector3) -> void: position = Vector3.ZERO)      # all of it is placed every frame
	if _sounds.is_empty():
		_sounds = {"bell": _bell(), "motor": _hum(), "horn": _horn()}
	_lit = StandardMaterial3D.new()
	_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lit.albedo_color = Color(1.0, 0.12, 0.06)
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color(0.16, 0.02, 0.02)
	for s in bridges.spans:
		_looks.append(_build(s))


func _build(s: Bridges.Span) -> Look:
	var l := Look.new()
	l.span = s
	var long := s.a.distance_to(s.mid)
	for k in 2:
		var m := Merge.new()
		_road(m, s, long)
		var leaf := _node(m)
		add_child(leaf)
		l.leaves.append(leaf)
	var d := s.dir()
	var side := Vector3(-d.z, 0, d.x)
	for k: float in [-1.0, 1.0]:           # an arm at each end, over the lane that comes
		var at := s.mid + d * k * Bridges.GATE + side * k * -(s.half + 0.5)
		at.y = (s.a if k < 0.0 else s.b).y - 0.25
		var post := Merge.new()
		post.box(&"paint", 0, Vector3(0.45, 1.5, 0.45), Transform3D(Basis(), Vector3(0, 0.75, 0)), Color(0.30, 0.30, 0.28))
		post.box(&"paint", 0, Vector3(0.12, 3.4, 0.12), Transform3D(Basis(), Vector3(0.0, 1.7, 0.45)), Color(0.10, 0.11, 0.11))
		post.box(&"paint", 0, Vector3(0.9, 0.42, 0.08), Transform3D(Basis(), Vector3(0.0, 3.0, 0.50)), Color(0.02, 0.02, 0.02))
		var foot := _node(post)
		foot.set_meta(&"at", at)
		foot.basis = Basis(side * k, Vector3.UP, (side * k).cross(Vector3.UP))
		add_child(foot)
		var bar := Merge.new()
		var reach := s.half * 2.0 + 0.6
		for i in 8:
			bar.box(&"paint", 0, Vector3(reach / 8.0, 0.13, 0.07), Transform3D(Basis(), Vector3((i + 0.5) * reach / 8.0, 0, 0)), Color(0.55, 0.05, 0.04) if i % 2 == 0 else Color(0.66, 0.65, 0.61))
		bar.box(&"paint", 0, Vector3(0.9, 0.3, 0.2), Transform3D(Basis(), Vector3(-0.5, 0, 0)), Color(0.12, 0.12, 0.12))
		var arm := _node(bar)
		arm.position = Vector3(0, 1.2, 0.26)
		foot.add_child(arm)
		l.arms.append(arm)
		for i: float in [-0.27, 0.27]:
			var lamp := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.13
			ball.height = 0.26
			ball.radial_segments = 8
			ball.rings = 4
			lamp.mesh = ball
			lamp.position = Vector3(i, 3.0, 0.56)
			foot.add_child(lamp)
			l.lamps.append(lamp)
	l.ship = _ship()
	l.ship.visible = false
	add_child(l.ship)
	l.bell = _player("bell", 9.0, 260.0)
	l.motor = _player("motor", 14.0, 300.0)
	l.horn = _player("horn", 60.0, 1800.0)
	return l


func _player(n: String, size: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _sounds[n]
	p.unit_size = size
	p.max_distance = far
	p.bus = &"City" if AudioServer.get_bus_index(&"City") >= 0 else &"Master"
	add_child(p)
	return p


static func _node(m: Merge) -> Node3D:
	var out := Node3D.new()
	for part: Dictionary in m.commit():
		for f: Array in part.surfaces:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f[1])
			var n := MeshInstance3D.new()
			n.mesh = mesh
			n.material_override = Mats.named(f[0])
			out.add_child(n)
	return out


## One half: the road as the baker paints it, sidewalks, rails, and the steel under it that one sees once it is up.
static func _road(m: Merge, s: Bridges.Span, long: float) -> void:
	var h := s.half
	m.quad(&"road", 0, [Vector3(-h, 0, 0), Vector3(-h, 0, -long), Vector3(h, 0, -long), Vector3(h, 0, 0)] as Array[Vector3],
		[Vector2(-h, 0), Vector2(-h, long), Vector2(h, long), Vector2(h, 0)] as Array[Vector2], Color.WHITE, Vector2(h, 0.0))
	for k: float in [-1.0, 1.0]:
		m.box(&"concrete", 0, Vector3(s.walk, 0.3, long), Transform3D(Basis(), Vector3(k * (h + s.walk * 0.5), -0.01, -long * 0.5)), Color(0.86, 0.86, 0.84))
		var x := k * (h + s.walk + 0.15)
		for y: float in [0.45, 0.75, 1.02]:
			m.box(&"paint", 0, Vector3(0.08, 0.07, long), Transform3D(Basis(), Vector3(x, y, -long * 0.5)), GREEN)
		for i in 9:
			m.box(&"paint", 0, Vector3(0.1, 1.05, 0.1), Transform3D(Basis(), Vector3(x, 0.5, -0.1 - i * (long - 0.2) / 8.0)), GREEN)
		for i in 5:                        # girders, deep at the hinge
			var deep := lerpf(1.9, 0.7, i / 4.0)
			m.box(&"paint", 0, Vector3(0.35, deep, long / 5.0), Transform3D(Basis(), Vector3(k * h * 0.72, -0.35 - deep * 0.5, -(i + 0.5) * long / 5.0)), GREEN * 0.8)
	for i in 7:
		m.box(&"paint", 0, Vector3(h * 2.0 + s.walk * 2.0, 0.5, 0.25), Transform3D(Basis(), Vector3(0, -0.45, -0.5 - i * (long - 1.0) / 6.0)), GREEN * 0.7)
	m.box(&"paint", 0, Vector3(h * 2.0, 0.1, long), Transform3D(Basis(), Vector3(0, -0.12, -long * 0.5)), Color(0.06, 0.065, 0.065))
	m.box(&"paint", 0, Vector3(h * 2.0, 0.09, 0.22), Transform3D(Basis(), Vector3(0, -0.03, -long + 0.11)), Color(0.33, 0.33, 0.31))


## A small working ship, along -z, water at y 0.
static func _ship() -> Node3D:
	var m := Merge.new()
	var hull := Color(0.035, 0.07, 0.10)
	var rust := Color(0.17, 0.055, 0.035)
	var pale := Color(0.62, 0.61, 0.56)
	var ribs: Array = [[-13.5, 0.15, 3.3], [-11.0, 2.0, 2.9], [-7.0, 3.2, 2.4], [2.0, 3.4, 2.0], [10.0, 3.3, 2.1], [12.5, 2.7, 2.3]]      # z, half its width, how high
	for i in ribs.size() - 1:
		var a: Array = ribs[i]
		var b: Array = ribs[i + 1]
		for k: float in [-1.0, 1.0]:
			for band: Array in [[-1.4, 0.35, rust, 0.75, 0.9], [0.35, 1.0, hull, 0.9, 1.0]]:
				var y0a: float = band[0] if float(band[0]) < 0.0 else 0.35
				var tops := [0.35, 0.35] if float(band[1]) < 0.5 else [float(a[2]), float(b[2])]
				var p: Array[Vector3] = [Vector3(k * float(a[1]) * float(band[3]), y0a, a[0]), Vector3(k * float(a[1]) * float(band[4]), tops[0], a[0]),
					Vector3(k * float(b[1]) * float(band[4]), tops[1], b[0]), Vector3(k * float(b[1]) * float(band[3]), y0a, b[0])]
				if k < 0.0:
					p.reverse()
				m.quad(&"paint", 0, p, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], band[2])
		m.quad(&"planks", 0, [Vector3(-float(a[1]), float(a[2]) - 0.5, a[0]), Vector3(float(a[1]), float(a[2]) - 0.5, a[0]), Vector3(float(b[1]), float(b[2]) - 0.5, b[0]), Vector3(-float(b[1]), float(b[2]) - 0.5, b[0])] as Array[Vector3],
			[Vector2(-3, float(a[0])), Vector2(3, float(a[0])), Vector2(3, float(b[0])), Vector2(-3, float(b[0]))] as Array[Vector2], Color(0.9, 0.85, 0.75))
	m.quad(&"paint", 0, [Vector3(2.7, -1.0, 12.5), Vector3(2.7, 2.3, 12.5), Vector3(-2.7, 2.3, 12.5), Vector3(-2.7, -1.0, 12.5)] as Array[Vector3], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], hull)
	m.box(&"paint", 0, Vector3(4.4, 2.6, 5.4), Transform3D(Basis(), Vector3(0, 2.9, 6.6)), pale)
	m.box(&"paint", 0, Vector3(3.6, 2.2, 3.4), Transform3D(Basis(), Vector3(0, 5.3, 6.0)), pale)
	m.box(&"glow", 0, Vector3(3.66, 0.8, 3.46), Transform3D(Basis(), Vector3(0, 5.7, 6.0)), Color(0.10, 0.12, 0.12))
	m.box(&"paint", 0, Vector3(4.0, 0.15, 4.0), Transform3D(Basis(), Vector3(0, 6.45, 6.0)), rust)
	m.box(&"paint", 0, Vector3(0.9, 2.2, 0.9), Transform3D(Basis(), Vector3(0, 7.4, 8.4)), rust * 1.3)
	m.box(&"paint", 0, Vector3(0.2, 9.0, 0.2), Transform3D(Basis(), Vector3(0, 10.8, 5.4)), pale * 0.7)
	m.box(&"paint", 0, Vector3(0.28, 11.0, 0.28), Transform3D(Basis(), Vector3(0, 7.4, -2.0)), pale * 0.8)
	for k: float in [-1.0, 1.0]:           # booms out of the way, for the nets
		m.box(&"paint", 0, Vector3(0.14, 8.5, 0.14), Transform3D(Basis(Vector3.BACK, k * -0.35), Vector3(k * 1.6, 8.0, -2.0)), pale * 0.8)
	m.box(&"glow", 0, Vector3(0.18, 0.18, 0.18), Transform3D(Basis(), Vector3(0, 15.3, 5.4)), Color(1.0, 0.95, 0.8), Vector2(4.0, 0.0))
	m.box(&"glow", 0, Vector3(0.18, 0.18, 0.18), Transform3D(Basis(), Vector3(2.05, 5.2, 4.4)), Color(0.1, 1.0, 0.3), Vector2(4.0, 0.0))
	m.box(&"glow", 0, Vector3(0.18, 0.18, 0.18), Transform3D(Basis(), Vector3(-2.05, 5.2, 4.4)), Color(1.0, 0.1, 0.08), Vector2(4.0, 0.0))
	for i in 5:
		m.box(&"paint", 0, Vector3(1.3, 0.6, 1.3), Transform3D(Basis(Vector3.UP, i * 0.7), Vector3((i % 2) * 2.0 - 1.0, 2.0, -7.5 + i * 1.7)), [Color(0.42, 0.13, 0.04), Color(0.08, 0.2, 0.18)][i % 2])
	return _node(m)


func _process(delta: float) -> void:
	var t0 := Cost.begin()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	for l in _looks:
		var s := l.span
		var mid := world.from_world(s.mid.x, s.mid.y, s.mid.z)
		var near := eye.distance_to(mid) < FAR
		for k in 2:
			var xf := Bridges.place(s, k)
			l.leaves[k].transform = Transform3D(xf.basis, world.from_world(xf.origin.x, xf.origin.y, xf.origin.z))
		for k in 2:
			var foot := l.arms[k].get_parent() as Node3D
			var at: Vector3 = foot.get_meta(&"at")
			foot.position = world.from_world(at.x, at.y, at.z)
			l.arms[k].rotation.z = (1.0 - s.arms) * 1.42
			_through(l, k, at)
			var on := s.shut()
			var beat := int(Time.get_ticks_msec() / 420) % 2
			for i in 2:
				l.lamps[k * 2 + i].material_override = _lit if on and beat == i else _dark
		l.bell.position = mid + Vector3.UP * 3.0
		l.motor.position = mid
		_play(l.bell, near and s.shut() and (s.state == Bridges.Is.WARNS or s.t() < 6.0 or s.arms < 1.0))
		_play(l.motor, near and s.tilt > 0.0 and s.tilt < Bridges.STEEP)
		_sail(l, delta, near)
		l.was = s.state
	Cost.end(&"bridges", t0)


static func _play(p: AudioStreamPlayer3D, want: bool) -> void:
	if want and not p.playing:
		p.play()
	elif not want and p.playing:
		p.stop()


func _sail(l: Look, _delta: float, near: bool) -> void:
	var s := l.span
	var on := s.passage()
	if on < 0.0 or on > 1.0 or not near:
		l.ship.visible = false
		l.blew = false
		return
	l.sail = 1.0 if (s.since / 7) % 2 == 0 else -1.0
	var d := s.dir()
	var way := Vector3(-d.z, 0, d.x) * l.sail
	var at := s.mid + way * lerpf(-WAY, WAY, on)
	var y := Sea.height(at.x, at.z)
	l.ship.visible = true
	l.ship.basis = Basis(Vector3.UP, atan2(-way.x, -way.z)) * Basis(Vector3.BACK, sin(Clock.play_s * 0.9) * 0.02) * Basis(Vector3.RIGHT, sin(Clock.play_s * 0.7) * 0.012)
	l.ship.position = world.from_world(at.x, lerpf(Sea.level, y, 0.4), at.z)
	l.horn.position = l.ship.position + Vector3.UP * 6.0
	if not l.blew:
		l.blew = true
		l.horn.play()


## An arm that is down breaks off when a car goes through it.
func _through(l: Look, k: int, at: Vector3) -> void:
	if l.span.arms <= 0.0:
		l.arms[k].visible = true
		return
	if cars == null or l.span.arms < 0.7 or not l.arms[k].visible:
		return
	var foot := l.arms[k].get_parent() as Node3D
	for r: RefCounted in cars.get(&"near_"):
		var to: Vector3 = (r.get(&"at") as Vector3) - at
		if absf(to.y) < 3.0 and absf(to.dot(foot.basis.z)) < 1.6 and to.dot(foot.basis.x) > 0.0 and to.dot(foot.basis.x) < l.span.half * 2.0 and (r.get(&"vel") as Vector3).length() > 3.0:
			l.arms[k].visible = false
			if snapped.is_valid():
				snapped.call(at + foot.basis.x * l.span.half + Vector3.UP)
			return


# --------------------------------------------------------------------------------------------------------------------- sounds
static func _wav(x: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(x.size() * 2)
	for i in x.size():
		b.encode_s16(i * 2, int(clampf(x[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = x.size()
	return w


static func _bell() -> AudioStreamWAV:
	var x := PackedFloat32Array()
	x.resize(int(RATE * 0.9))
	for i in x.size():
		var t := float(i) / RATE
		var u := fmod(t, 0.45)
		var hit := minf(u * 900.0, 1.0) * exp(-u * 7.0)
		x[i] = hit * (sin(TAU * 1180.0 * t) * 0.4 + sin(TAU * 1932.0 * t) * 0.25 * exp(-u * 9.0) + sin(TAU * 2790.0 * t) * 0.16 * exp(-u * 16.0)) * 0.7
	return _wav(x, true)


static func _hum() -> AudioStreamWAV:
	var x := PackedFloat32Array()
	x.resize(RATE * 2)
	for i in x.size():
		var t := float(i) / RATE
		var teeth := 0.6 + 0.4 * sin(TAU * 11.0 * t)
		x[i] = (sin(TAU * 58.0 * t) * 0.30 + sin(TAU * 116.0 * t) * 0.18 + sin(TAU * 293.0 * t) * 0.07 * teeth + sin(TAU * 587.0 * t) * 0.04 * teeth) * 0.8
	return _wav(x, true)


static func _horn() -> AudioStreamWAV:
	var x := PackedFloat32Array()
	x.resize(int(RATE * 5.2))
	for i in x.size():
		var t := float(i) / RATE
		var on := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(3.4, 5.2, t)) if t < 5.2 else 0.0
		var s := 0.0
		for h: Array in [[1.0, 0.36], [2.0, 0.24], [3.0, 0.15], [4.0, 0.08], [5.0, 0.05]]:
			s += sin(TAU * 98.0 * float(h[0]) * t + 0.3 * sin(TAU * 4.6 * t)) * float(h[1])
		x[i] = s * on * 0.85
	return _wav(x, false)
