extends RefCounted
## Dogs: rings around a spine like in src/view/person_mesh.gd, a body, a neck, a head and a tail in one mesh and four legs that
## swing from the hip. It looks along -z and stands 0.6 m at the shoulder. Which kind: ears up or hanging, tail, nose, coat.

const Kit := preload("res://src/render/kit_models.gd")
const SIDES := 9
const COATS := 3                   # each kind has that many as a model (tools/blender/models/animals.py)
const COLLARS := [Color(0.45, 0.04, 0.03), Color(0.04, 0.12, 0.32), Color(0.05, 0.05, 0.055), Color(0.30, 0.17, 0.07), Color(0.05, 0.22, 0.12)]
const KINDS := [
	{"name": "shepherd", "ears": "up", "tail": "low", "nose": 1.0, "leg": 1.0, "deep": 1.0, "coat": "saddle"}, {"name": "hound", "ears": "down", "tail": "up", "nose": 1.05, "leg": 1.05, "deep": 0.94, "coat": "patches"},
	{"name": "retriever", "ears": "down", "tail": "flag", "nose": 0.9, "leg": 0.95, "deep": 1.08, "coat": "plain"}, {"name": "terrier", "ears": "half", "tail": "up", "nose": 0.8, "leg": 0.8, "deep": 1.0, "coat": "patches"},
	{"name": "stubby", "ears": "up", "tail": "none", "nose": 0.75, "leg": 0.55, "deep": 1.12, "coat": "saddle"}, {"name": "bulldog", "ears": "half", "tail": "none", "nose": 0.4, "leg": 0.72, "deep": 1.25, "coat": "plain"}]

static var _fur: StandardMaterial3D = null

var _t := SurfaceTool.new()


## legs: filled with the four hips, front left, front right, back left, back right.
## coat: which of its models.
static func build(kind: Dictionary, fur: Color, other: Color, vest: bool, legs: Array, coat: int = 0) -> Node3D:
	if Kit.count("animals", "dog") >= KINDS.size() * COATS:
		return _made(KINDS.find(kind), posmod(coat, COATS), vest, legs)
	return new()._build(kind, fur, other, vest, legs)


static func _made(kind: int, coat: int, vest: bool, legs: Array) -> Node3D:
	var out := Node3D.new()
	var look := kind * COATS + coat
	var near := Vector2(4.0, 12.0)
	var k: Dictionary = KINDS[kind]
	out.add_child(Kit.node("animals", "dog", look, {}, true, near))
	if vest:
		out.add_child(Kit.node("animals", "dog_vest", kind, {}, true, near, 45.0))
	else:
		out.add_child(Kit.node("animals", "dog_collar", kind, {"cloth": COLLARS[(look * 7 + 2) % COLLARS.size()]}, true, near, 25.0, false))
	for i in 4:
		var front := i < 2
		var hip := Node3D.new()
		hip.position = Vector3((-0.068 if i % 2 == 0 else 0.068) * float(k.deep), 0.46 * float(k.leg), -0.215 if front else 0.255)
		hip.add_child(Kit.node("animals", "dog_fore" if front else "dog_hind", look, {}, true, near))
		out.add_child(hip)
		legs.append(hip)
	return out


func _build(k: Dictionary, fur: Color, other: Color, vest: bool, legs: Array) -> Node3D:
	var out := Node3D.new()
	var leg := float(k.leg)
	var deep := float(k.deep)
	var up := Vector3(0, 0.46 * leg - 0.46, 0)
	var back: Color = other if k.coat == "saddle" else fur
	var spot: Color = other if k.coat == "patches" else fur
	var dark := Color(0.025, 0.022, 0.02)
	_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	# From the rump to the chest: deep in front, tucked up behind the ribs.
	_loft([[Vector3(0, 0.555, 0.335) + up, 0.01, 0.01, fur, back], [Vector3(0, 0.545, 0.315) + up, 0.070, 0.085, fur, back], [Vector3(0, 0.540, 0.240) + up, 0.098 * deep, 0.112 * deep, fur, back], [Vector3(0, 0.555, 0.110) + up, 0.088 * deep, 0.092 * deep, spot, back],
		[Vector3(0, 0.530, -0.040) + up, 0.106 * deep, 0.122 * deep, fur, back], [Vector3(0, 0.515, -0.190) + up, 0.112 * deep, 0.142 * deep, fur, back], [Vector3(0, 0.535, -0.290) + up, 0.094 * deep, 0.120 * deep, fur, spot], [Vector3(0, 0.555, -0.345) + up, 0.04, 0.05, fur, spot]])
	# Neck, up and forward.
	_loft([[Vector3(0, 0.575, -0.215) + up, 0.078 * deep, 0.098 * deep, fur, back], [Vector3(0, 0.670, -0.310) + up, 0.066 * deep, 0.080 * deep, fur, spot], [Vector3(0, 0.755, -0.375) + up, 0.058 * deep, 0.066, fur, spot]])
	# Head and nose.
	var n := float(k.nose)
	_loft([[Vector3(0, 0.800, -0.320) + up, 0.02, 0.02, spot, spot], [Vector3(0, 0.805, -0.345) + up, 0.062, 0.060, fur, spot], [Vector3(0, 0.812, -0.415) + up, 0.072, 0.066, fur, spot], [Vector3(0, 0.800, -0.470) + up, 0.058, 0.054, fur, spot], [Vector3(0, 0.780, -0.500) + up, 0.040, 0.038, fur, fur],
		[Vector3(0, 0.772, -0.500 - 0.095 * n) + up, 0.031, 0.030, fur, fur], [Vector3(0, 0.774, -0.500 - 0.112 * n) + up, 0.016, 0.016, dark, dark]])
	_loft([[Vector3(0, 0.793, -0.488 - 0.112 * n) + up, 0.004, 0.004, dark, dark], [Vector3(0, 0.793, -0.492 - 0.112 * n) + up, 0.016, 0.011, dark, dark], [Vector3(0, 0.790, -0.508 - 0.112 * n) + up, 0.010, 0.007, dark, dark]])
	for s: float in [-1.0, 1.0]:
		_loft([[Vector3(s * 0.036, 0.826, -0.466) + up, 0.009, 0.009, dark, dark], [Vector3(s * 0.037, 0.827, -0.477) + up, 0.004, 0.004, dark, dark]])
		match String(k.ears):
			"up": _cone(Vector3(s * 0.045, 0.855, -0.385) + up, Vector3(s * 0.058, 0.965, -0.395) + up, 0.030, 0.012, back)
			"half":
				_cone(Vector3(s * 0.050, 0.855, -0.390) + up, Vector3(s * 0.066, 0.900, -0.400) + up, 0.030, 0.012, back)
				_cone(Vector3(s * 0.066, 0.898, -0.398) + up, Vector3(s * 0.082, 0.858, -0.430) + up, 0.022, 0.010, back)
			"down": _loft([[Vector3(s * 0.062, 0.850, -0.375) + up, 0.012, 0.026, back, back], [Vector3(s * 0.080, 0.800, -0.385) + up, 0.012, 0.036, back, back], [Vector3(s * 0.082, 0.735, -0.392) + up, 0.009, 0.028, back, back], [Vector3(s * 0.080, 0.715, -0.394) + up, 0.003, 0.010, back, back]])
	match String(k.tail):
		"low": _tail([Vector3(0, 0.585, 0.315), Vector3(0, 0.530, 0.400), Vector3(0, 0.420, 0.445), Vector3(0, 0.330, 0.480)], [0.026, 0.036, 0.034, 0.008], up, back)
		"up": _tail([Vector3(0, 0.600, 0.315), Vector3(0, 0.690, 0.370), Vector3(0, 0.790, 0.375), Vector3(0, 0.860, 0.345)], [0.022, 0.017, 0.013, 0.005], up, back)
		"flag": _tail([Vector3(0, 0.595, 0.315), Vector3(0, 0.620, 0.410), Vector3(0, 0.660, 0.500), Vector3(0, 0.730, 0.560)], [0.024, 0.042, 0.040, 0.008], up, back)
		_: _tail([Vector3(0, 0.595, 0.305), Vector3(0, 0.630, 0.345)], [0.024, 0.010], up, back)
	if vest:
		var blue := Color(0.03, 0.05, 0.10)
		_loft([[Vector3(0, 0.535, 0.020) + up, 0.116 * deep, 0.130 * deep, blue, blue], [Vector3(0, 0.520, -0.200) + up, 0.121 * deep, 0.151 * deep, blue, blue]])
	else:                              # a collar
		_loft([[Vector3(0, 0.676, -0.322) + up, 0.072 * deep, 0.086 * deep, Color(0.4, 0.04, 0.03), Color(0.4, 0.04, 0.03)], [Vector3(0, 0.694, -0.336) + up, 0.071 * deep, 0.084 * deep, Color(0.4, 0.04, 0.03), Color(0.4, 0.04, 0.03)]])
	out.add_child(_done())
	for i in 4:
		var front := i < 2
		var hip := Node3D.new()
		hip.position = Vector3((-0.068 if i % 2 == 0 else 0.068) * deep, 0.46 * leg, -0.215 if front else 0.255)
		_t.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sock: Color = other if k.coat == "patches" else fur
		if front:
			_down([[Vector3(0, 0.045, 0.0), 0.040, 0.058], [Vector3(0, -0.10, 0.008), 0.034, 0.042], [Vector3(0, -0.21, 0.004), 0.023, 0.026], [Vector3(0, -0.36, -0.004), 0.018, 0.020], [Vector3(0, -0.405, -0.010), 0.022, 0.026]], leg, fur, sock)
		else:                          # the knee forward, the hock back
			_down([[Vector3(0, 0.055, -0.02), 0.046, 0.082], [Vector3(0, -0.07, -0.035), 0.042, 0.068], [Vector3(0, -0.17, -0.020), 0.028, 0.038], [Vector3(0, -0.25, 0.045), 0.019, 0.024], [Vector3(0, -0.38, 0.030), 0.017, 0.020], [Vector3(0, -0.41, 0.022), 0.021, 0.025]], leg, fur, sock)
		var z := -0.022 if front else 0.010
		_loft([[Vector3(0, -0.438 * leg, z + 0.035), 0.018, 0.016, sock, sock], [Vector3(0, -0.440 * leg, z), 0.028, 0.020, sock, sock], [Vector3(0, -0.444 * leg, z - 0.040), 0.024, 0.014, sock, sock], [Vector3(0, -0.446 * leg, z - 0.052), 0.008, 0.006, dark, dark]])
		hip.add_child(_done())
		out.add_child(hip)
		legs.append(hip)
	return out


## Rings [middle, half width, half height, color below, color on top], facing along the way they are strung.
func _loft(rings: Array) -> void:
	for r in rings.size() - 1:
		for i in SIDES:
			var a: Array = rings[r]
			var b: Array = rings[r + 1]
			for v: Array in [[a, i], [b, i], [a, i + 1], [a, i + 1], [b, i], [b, i + 1]] if (b[0] as Vector3).z < (a[0] as Vector3).z else [[a, i], [a, i + 1], [b, i], [a, i + 1], [b, i + 1], [b, i]]:
				_point(v[0], TAU * int(v[1]) / SIDES)


func _point(r: Array, a: float) -> void:
	var out := Vector3(cos(a), sin(a), 0)
	_t.set_color((r[3] as Color).lerp(r[4], smoothstep(-0.1, 0.35, out.y)))
	_t.set_normal(out)
	_t.add_vertex(r[0] + Vector3(out.x * float(r[1]), out.y * float(r[2]), 0))


## Down a leg: rings that lie flat, [middle, half width, half depth].
func _down(rings: Array, leg: float, c: Color, foot: Color) -> void:
	for r in rings.size() - 1:
		for i in SIDES:
			for v: Array in [[r, i], [r, i + 1], [r + 1, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				var x: Array = rings[int(v[0])]
				var a := TAU * int(v[1]) / SIDES
				var out := Vector3(cos(a), 0, sin(a))
				var at: Vector3 = x[0]
				_t.set_color(c if int(v[0]) < rings.size() - 2 else foot)
				_t.set_normal(out)
				_t.add_vertex(Vector3(at.x, at.y * (leg if at.y < 0.0 else 1.0), at.z) + Vector3(out.x * float(x[1]), 0, out.z * float(x[2])))


func _tail(at: Array, thick: Array, up: Vector3, c: Color) -> void:
	for i in at.size() - 1:
		_cone(at[i] + up, at[i + 1] + up, thick[i], thick[i + 1], c)


func _cone(a: Vector3, b: Vector3, ra: float, rb: float, c: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.8 else Vector3.UP).normalized()
	var z := x.cross(y)
	for i in 6:
		for v: Array in [[a, ra, i], [a, ra, i + 1], [b, rb, i], [a, ra, i + 1], [b, rb, i + 1], [b, rb, i]]:
			var q := TAU * int(v[2]) / 6.0
			var out := x * cos(q) + z * sin(q)
			_t.set_color(c)
			_t.set_normal(out)
			_t.add_vertex(v[0] + out * float(v[1]))


func _done() -> MeshInstance3D:
	if _fur == null:
		_fur = StandardMaterial3D.new()
		_fur.vertex_color_use_as_albedo = true
		_fur.roughness = 0.95
		_fur.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := MeshInstance3D.new()
	m.mesh = _t.commit()
	m.material_override = _fur
	_t = SurfaceTool.new()
	return m
