extends Node3D
## What makes a food cart or a street musician (src/world/stands.gd) look and sound open: the umbrella up, steam and a lamp,
## the case with what fell into it, the buckets, the music. The cart itself is a thing in the street, drawn by things.gd.
## Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Stands := preload("res://src/world/stands.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 150.0                 # m from the camera from where on there is nothing
const EAR := 62.0                  # m a musician is heard
const FOLDS := 8

class Set:
	var node: Node3D
	var up: Node3D                 # there while somebody is
	var top: Node3D                # umbrella
	var steam: CPUParticles3D
	var lamp: OmniLight3D
	var bulb: MeshInstance3D
	var coins: Array[MeshInstance3D] = []
	var music: AudioStreamPlayer3D
	var open := 0.0
	var fresh := true

var world: Origin
var stands: Stands
var sets: Dictionary = {}          # number -> Set, those near the camera
var _clink: AudioStream
var _bites: AudioStream
var _clinks: AudioStreamPlayer3D
var _look := 0.0
static var _paint: Dictionary = {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void: position = Vector3.ZERO)
	_clink = Locks._wav(0.5, func(t: float, _d: RandomNumberGenerator) -> float:
		var second := maxf(t - 0.11, 0.0)
		return 0.35 * (sin(t * TAU * 3920.0) + 0.6 * sin(t * TAU * 6275.0)) * exp(-t * 26.0) + (0.25 * sin(second * TAU * 4410.0) * exp(-second * 30.0) if t > 0.11 else 0.0))
	_bites = Locks._wav(0.35, func(t: float, d: RandomNumberGenerator) -> float: return d.randf_range(-0.35, 0.35) * exp(-t * 14.0) * (0.4 + 0.6 * absf(sin(t * 70.0))))
	_clinks = AudioStreamPlayer3D.new()
	_clinks.bus = &"SFX"
	_clinks.unit_size = 3.0
	_clinks.max_distance = 30.0
	add_child(_clinks)
	stands.tipped.connect(func(n: int, _by: int) -> void: _sound(n, _clink))
	stands.bought.connect(func(n: int, _peer: int) -> void:
		if stands.all[n].sells():
			_sound(n, _bites))


func _sound(n: int, what: AudioStream) -> void:
	if sets.has(n):
		_clinks.position = _local(stands.all[n].front()) + Vector3.UP * 0.4
		_clinks.stream = what
		_clinks.play()


func _local(p: Vector3) -> Vector3:
	return world.from_world(p.x, p.y, p.z)


## dark: 0 .. 1.
func update(delta: float, eye: Vector3, dark: float) -> void:
	var t0 := Cost.begin()
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		for s: Stands.Stand in stands.all:
			var near := _local(s.at).distance_to(eye) < FAR
			if near and not sets.has(s.n):
				sets[s.n] = _make(s)
			elif not near and sets.has(s.n):
				(sets[s.n] as Set).node.queue_free()
				sets.erase(s.n)
	for n: int in sets:
		_show(sets[n], stands.all[n], delta, eye, dark)
	Cost.end(&"stands_view", t0)


func _show(v: Set, s: Stands.Stand, delta: float, eye: Vector3, dark: float) -> void:
	var on := s.who != 0
	var to := 1.0 if on else 0.0
	var turns := v.open != to or v.fresh
	v.fresh = false
	v.open = move_toward(v.open, to, delta * 1.4)
	var at := _local(s.at)
	v.node.position = at
	if s.prop >= 0:
		if _look == 0.5:
			v.node.visible = stands.stands(s)
		if turns:
			v.top.scale = Vector3(lerpf(0.13, 1.0, v.open), lerpf(2.6, 1.0, v.open), lerpf(0.13, 1.0, v.open))
		v.steam.emitting = on and v.node.visible
		v.bulb.visible = on and dark > 0.15
		v.lamp.visible = v.bulb.visible and v.node.visible and at.distance_to(eye) < 60.0
		return
	v.up.visible = on
	if s.row.has("below"):
		v.lamp.visible = on and at.distance_to(eye) < 45.0
		v.lamp.light_energy = 1.25 + 0.2 * sin(Clock.play_s * 11.0) * sin(Clock.play_s * 7.3)
		v.steam.emitting = on
		return
	for i in v.coins.size():
		v.coins[i].visible = s.tips > i * 2
	var hears := on and at.distance_to(eye) < EAR
	if hears and not v.music.playing:
		var plays: Array = s.row.plays
		v.music.stream = load("res://assets/audio/street/%s.ogg" % plays[(Clock.day() + s.n) % plays.size()])
		v.music.play(fposmod(Clock.play_s, v.music.stream.get_length()))      # everybody hears the same bar
	elif not hears and v.music.playing:
		v.music.stop()


func _make(s: Stands.Stand) -> Set:
	var v := Set.new()
	v.node = Node3D.new()
	add_child(v.node)
	v.node.rotation.y = s.yaw
	v.open = 1.0 if s.who != 0 else 0.0
	if s.row.has("prop"):
		_cart(v, s)
	elif s.row.has("below"):
		_bed(v)
	else:
		_player(v, s)
	return v


func _cart(v: Set, s: Stands.Stand) -> void:
	v.top = _mesh(v.node, _umbrella(Color(String(s.row.canopy[0])), Color(String(s.row.canopy[1]))), Vector3(-0.1, 2.28, -0.2), Color.WHITE)
	var sign_ := Label3D.new()
	sign_.text = String(s.row.sign)
	sign_.font_size = 48
	sign_.pixel_size = 0.0038
	sign_.outline_size = 0
	sign_.modulate = Color(String(s.row.canopy[0]))
	sign_.position = Vector3(0, 0.68, 0.33)
	sign_.shaded = true
	sign_.double_sided = false
	sign_.visibility_range_end = 40.0
	v.node.add_child(sign_)
	_steam(v, v.node, Vector3(-0.42, 1.12, 0))
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.1
	ball.radial_segments = 8
	ball.rings = 4
	v.bulb = _mesh(v.node, ball, Vector3(0.12, 2.12, -0.05), Color(1.0, 0.86, 0.6), true)
	v.lamp = OmniLight3D.new()
	v.lamp.position = Vector3(0.12, 2.0, 0.15)
	v.lamp.omni_range = 4.5
	v.lamp.light_energy = 1.5
	v.lamp.light_color = Color(1.0, 0.82, 0.55)
	v.node.add_child(v.lamp)


## A flame under the pot, lit while somebody is home. The bed itself is part of the drain: src/view/sewer_view.gd.
func _bed(v: Set) -> void:
	v.up = Node3D.new()
	v.node.add_child(v.up)
	var pot := Vector3(-0.57, 0.0, 0.60)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.085
	ring.bottom_radius = 0.10
	ring.height = 0.02
	ring.radial_segments = 10
	ring.rings = 0
	_mesh(v.up, ring, pot + Vector3(0, 0.375, 0), Color(0.35, 0.55, 1.0), true)
	var glass := CylinderMesh.new()    # a lantern on the crate by the bed
	glass.top_radius = 0.045
	glass.bottom_radius = 0.055
	glass.height = 0.13
	glass.radial_segments = 8
	glass.rings = 0
	_mesh(v.up, glass, Vector3(0.0, 0.41, -0.50), Color(1.0, 0.80, 0.46), true)
	v.lamp = OmniLight3D.new()
	v.lamp.position = Vector3(0.0, 0.75, -0.2)
	v.lamp.omni_range = 5.0
	v.lamp.light_color = Color(1.0, 0.72, 0.42)
	v.node.add_child(v.lamp)
	_steam(v, v.node, pot + Vector3(0, 0.58, 0))


func _steam(v: Set, to: Node3D, at: Vector3) -> void:
	v.steam = CPUParticles3D.new()
	v.steam.position = at
	v.steam.amount = 9
	v.steam.lifetime = 1.6
	v.steam.direction = Vector3.UP
	v.steam.spread = 14.0
	v.steam.gravity = Vector3(0.12, 0.25, 0.05)
	v.steam.initial_velocity_min = 0.25
	v.steam.initial_velocity_max = 0.5
	v.steam.scale_amount_min = 0.7
	v.steam.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	v.steam.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2(0.24, 0.24)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = preload("res://src/view/hose_view.gd")._dot()
	m.set_meta(&"retro_skip", true)
	puff.material = m
	v.steam.mesh = puff
	v.steam.visibility_range_end = 45.0
	to.add_child(v.steam)


func _player(v: Set, s: Stands.Stand) -> void:
	v.up = Node3D.new()
	v.node.add_child(v.up)
	var dark := Color(0.05, 0.045, 0.045)
	var red := Color(0.33, 0.04, 0.05)
	# The case, open, its lid leaning back: long side along the street.
	for b: Array in [[Vector3(1.04, 0.09, 0.38), Vector3(0, 0.045, 1.13), dark], [Vector3(0.96, 0.02, 0.31), Vector3(0, 0.085, 1.13), red], [Vector3(1.04, 0.28, 0.05), Vector3(0, 0.21, 0.92), dark], [Vector3(0.96, 0.23, 0.02), Vector3(0, 0.21, 0.952), red]]:
		_box(v.up, b[0], b[1], b[2])
	for i in 11:
		var paper := i % 3 == 0
		var c := _box(v.up, Vector3(0.12, 0.006, 0.06) if paper else Vector3(0.026, 0.008, 0.026), Vector3(-0.38 + fposmod(i * 0.37, 0.76), 0.10 + 0.002 * i, 1.03 + fposmod(i * 0.113, 0.2)), Color(0.28, 0.40, 0.26) if paper else Color(0.72, 0.62, 0.34))
		c.rotation.y = i * 1.3
		v.coins.append(c)
	if int(s.row.gesture) == 10:
		for b: Array in [[-0.34, 0.50, 0.16, Color(0.80, 0.80, 0.76)], [0.0, 0.60, 0.17, Color(0.85, 0.36, 0.06)], [0.34, 0.50, 0.16, Color(0.10, 0.22, 0.42)], [0.0, 0.0, 0.15, Color(0.78, 0.78, 0.74)]]:
			var c := CylinderMesh.new()
			c.top_radius = float(b[2]) * 0.86
			c.bottom_radius = b[2]
			c.height = 0.38
			c.radial_segments = 12
			c.rings = 0
			_mesh(v.up, c, Vector3(b[0], 0.19, b[1] if float(b[1]) > 0.0 else -0.08), b[3])
		var pan := CylinderMesh.new()
		pan.top_radius = 0.13
		pan.bottom_radius = 0.10
		pan.height = 0.10
		pan.radial_segments = 12
		pan.rings = 0
		_mesh(v.up, pan, Vector3(0.62, 0.05, 0.3), Color(0.55, 0.56, 0.58))
	v.music = AudioStreamPlayer3D.new()
	v.music.position = Vector3(0, 0.9, 0.2)
	v.music.bus = &"SFX"
	v.music.unit_size = 6.5
	v.music.max_distance = EAR
	v.music.attenuation_filter_cutoff_hz = 4500.0
	v.node.add_child(v.music)


func _box(to: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(to, m, at, color)


func _mesh(to: Node3D, mesh: Mesh, at: Vector3, color: Color, glows: bool = false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	n.visibility_range_end = FAR
	if mesh is PrimitiveMesh:
		var key := [color, glows]
		if not _paint.has(key):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = color
			mat.roughness = 0.75
			if glows:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_paint[key] = mat
		n.material_override = _paint[key]
	to.add_child(n)
	return n


## Eight panels, two colors, with a rim that hangs down a little.
static func _umbrella(a: Color, b: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in FOLDS:
		var u := TAU * k / FOLDS
		var w := TAU * (k + 1) / FOLDS
		var p := Vector3(cos(u), 0, sin(u)) * 0.98
		var q := Vector3(cos(w), 0, sin(w)) * 0.98
		var top := Vector3(0, 0.34, 0)
		st.set_color(a if k % 2 == 0 else b)
		for t: Array in [[top, p, q], [p, p + Vector3.DOWN * 0.13, q], [q, p + Vector3.DOWN * 0.13, q + Vector3.DOWN * 0.13]]:
			st.set_normal(((t[2] as Vector3) - (t[0] as Vector3)).cross((t[1] as Vector3) - (t[0] as Vector3)).normalized())
			for x: Vector3 in t:
				st.add_vertex(x)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	var out := st.commit()
	out.surface_set_material(0, m)
	return out
