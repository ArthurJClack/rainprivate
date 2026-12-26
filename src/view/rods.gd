extends Node3D
## Two rods over the side of a boat somebody fishes from, their lines, and a float on each that goes under now and then. Child
## of src/view/boat_view.gd. Nobody sends any of it: a boat of the city's that lies still out there is fishing.

const Boat := preload("res://src/vehicles/boat/boat.gd")
const Sea := preload("res://src/world/sea.gd")
const STILL := 0.9                 # m/s it may drift
const AFTER := 3.0                 # s until they are out
const LONG := 2.3                  # m
const FAR := 45.0                  # m from which a line is thinner than anything

static var _rod: ArrayMesh = null
static var _float: ArrayMesh = null

var _tips := PackedVector3Array()
var _floats: Array[MeshInstance3D] = []
var _lines := ImmediateMesh.new()
var _ink := StandardMaterial3D.new()
var _still := 0.0
var _dip := PackedFloat32Array([0.0, 0.0])      # s left of a bite
var _dice := RandomNumberGenerator.new()      # only to look at


func setup(row: Dictionary) -> void:
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var s: Dictionary = row.shape
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.45
	for k: float in [-1.0, 1.0]:
		var z := lerpf(float(s.nose), float(s.back), 0.82 if k < 0.0 else 0.72)
		var foot := Vector3(k * (float(s.width) * 0.5 - 0.10), float(s.belt) - float(s.ride) - 0.12, z)
		var on := Basis(Vector3.UP, k * -0.35) * Basis(Vector3.BACK, -k * 0.95)
		var m := MeshInstance3D.new()
		m.mesh = _pole()
		m.material_override = skin
		m.transform = Transform3D(on, foot)
		add_child(m)
		_tips.append(m.transform * Vector3(0, LONG, 0))
		var f := MeshInstance3D.new()
		f.mesh = _bob()
		f.material_override = skin
		add_child(f)
		_floats.append(f)
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.albedo_color = Color(0.75, 0.80, 0.82, 0.38)
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var l := MeshInstance3D.new()
	l.mesh = _lines
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.extra_cull_margin = 4.0
	add_child(l)


func update(delta: float, b: Boat, theirs: bool, speed: float, eye: Vector3, time: float) -> void:
	_still = _still + delta if theirs and speed < STILL else 0.0
	visible = _still > AFTER
	if not visible or global_position.distance_to(eye) > FAR:
		return
	var inv := global_transform.affine_inverse()
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_LINES, _ink)
	for i in 2:
		_dip[i] = maxf(_dip[i] - delta, 0.0)
		if _dice.randf() < delta * 0.07:
			_dip[i] = 0.9
		var tip := global_transform * _tips[i]
		var out := (tip - global_position) * Vector3(1, 0, 1)
		var p := tip + out.normalized() * (1.7 + 0.12 * sin(time * 0.7 + i * 2.0))
		p.y = Sea.height(p.x + b.offset.x, p.z + b.offset.z) + 0.02 - 0.16 * absf(sin(_dip[i] * 10.0)) * minf(_dip[i] * 3.0, 1.0)
		_floats[i].global_transform = Transform3D(Basis(Vector3.RIGHT, 0.18 * sin(time * 1.9 + i)), p)
		# It hangs a little.
		var last := tip
		for k in range(1, 7):
			var t := k / 6.0
			var q := tip.lerp(p, t) + Vector3.DOWN * 0.22 * sin(t * PI)
			_lines.surface_add_vertex(inv * last)
			_lines.surface_add_vertex(inv * q)
			last = q
	_lines.surface_end()


static func _tube(st: SurfaceTool, rings: Array) -> void:      # [[y, radius, color, x], ...]
	for i in rings.size() - 1:
		for k in 6:
			var a := TAU * k / 6.0
			var b := TAU * (k + 1) / 6.0
			var p: Array = []
			for r: Array in [rings[i], rings[i + 1]]:
				for w: float in [a, b]:
					p.append([Vector3(float(r[3]) + cos(w) * float(r[1]), float(r[0]), sin(w) * float(r[1])), Vector3(cos(w), 0, sin(w)), r[2]])
			for n: int in [0, 1, 2, 1, 3, 2]:
				st.set_color(p[n][2])
				st.set_normal(p[n][1])
				st.add_vertex(p[n][0])


static func _pole() -> ArrayMesh:
	if _rod == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cork := Color(0.42, 0.27, 0.14)
		var blank := Color(0.03, 0.05, 0.07)
		_tube(st, [[-0.10, 0.0, cork, 0.0], [-0.10, 0.016, cork, 0.0], [0.26, 0.017, cork, 0.0], [0.27, 0.011, blank, 0.0], [1.0, 0.008, blank, 0.0], [1.7, 0.006, blank, 0.0], [LONG, 0.003, Color(0.6, 0.12, 0.05), 0.0]])
		var steel := Color(0.35, 0.36, 0.38)
		_tube(st, [[0.29, 0.0, steel, 0.045], [0.29, 0.036, steel, 0.045], [0.35, 0.036, steel, 0.045], [0.35, 0.0, steel, 0.045]])      # the reel
		_rod = st.commit()
	return _rod


static func _bob() -> ArrayMesh:
	if _float == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var red := Color(0.80, 0.03, 0.01)
		var white := Color(0.85, 0.85, 0.82)
		_tube(st, [[-0.05, 0.0, white, 0.0], [-0.025, 0.035, white, 0.0], [0.0, 0.045, white, 0.0], [0.0, 0.045, red, 0.0], [0.03, 0.034, red, 0.0], [0.05, 0.008, red, 0.0], [0.13, 0.006, red, 0.0], [0.13, 0.0, red, 0.0]])
		_float = st.commit()
	return _float
