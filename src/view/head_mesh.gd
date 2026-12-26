extends RefCounted
## What goes over a head: cloths, masks, helmets and a hood, each one mesh in the space of the head bone, sewn once per shape and
## color. Rings from the bottom up like in src/view/person_mesh.gd, but a ring may be open: from one angle to another, 0 = in
## front. src/view/person.gd hangs them on.

const MID := Vector3(0.0, 0.112, 0.0)      # of the head
const SIDES := 20
const Kit := preload("res://src/render/kit_models.gd")
const NEAR := Vector2(3.5, 11.0)       # m, where a model gets simpler
const VISORS := ["full", "full_clear", "riot"]      # their second look has it up

static var _made: Dictionary = {}

var _t := SurfaceTool.new()


## Is there a model of it (tools/blender/models/wear.py)?
static func made(shape: String) -> bool:
	return Kit.count("clothing", shape) > 0


## One to hang on the head bone. seed_: of who wears it, picks one of its looks.
static func hang(shape: String, c: Color, up: bool, seed_: int) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	if not made(shape):
		n.mesh = build(shape, c, up)
		return n
	var look := int(up) if shape in VISORS else absi(hash(seed_ * 5 + 1)) % Kit.count("clothing", shape)
	n.add_child(Kit.node("clothing", shape, look, {"a": Color(c, 1.0)}, true, NEAR))
	return n


static func build(shape: String, c: Color, up: bool) -> ArrayMesh:
	var key := "%s %s %s" % [shape, c.to_html(), up]
	if not _made.has(key):
		var h: RefCounted = (load("res://src/view/head_mesh.gd") as GDScript).new()
		_made[key] = h._build(shape, Color(c, 1.0), up)
	return _made[key]


func _build(shape: String, c: Color, up: bool) -> ArrayMesh:
	_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out := ArrayMesh.new()
	var dark := Color(c.r * 0.55, c.g * 0.55, c.b * 0.55)
	var black := Color(0.006, 0.006, 0.008)
	var rough := 0.95
	var glass := false
	match shape:
		"cloth":
			_cloth(c)
		"gaiter":
			_shell([[-0.075, 0.068, 0.074, 0.012], [-0.03, 0.070, 0.078, 0.006], [0.02, 0.078, 0.098, 0.0], [0.075, 0.086, 0.106, 0.0], [0.118, 0.087, 0.107, 0.0]], c)
		"medic":
			_shell([[0.012, 0.062, 0.090, -0.004], [0.030, 0.076, 0.106, -0.003], [0.062, 0.082, 0.116, 0.0], [0.092, 0.083, 0.112, 0.0], [0.108, 0.084, 0.106, 0.0]], c, -1.05, 1.05)
			for y: float in [0.040, 0.098]:
				_shell([[y - 0.003, 0.0835, 0.102, 0.0], [y + 0.003, 0.0835, 0.102, 0.0]], Color(0.6, 0.6, 0.6))
		"ski":
			_shell([[-0.065, 0.066, 0.072, 0.012], [-0.02, 0.066, 0.076, 0.006], [0.025, 0.076, 0.096, 0.0], [0.072, 0.084, 0.105, 0.0], [0.112, 0.086, 0.106, 0.0]], c)
			_shell([[0.112, 0.086, 0.106, 0.0], [0.146, 0.086, 0.106, 0.0]], c, 0.92, TAU - 0.92)
			_shell([[0.146, 0.086, 0.106, 0.0], [0.180, 0.081, 0.100, 0.0], [0.212, 0.062, 0.077, 0.0], [0.232, 0.032, 0.040, 0.0], [0.238, 0.001, 0.001, 0.0]], c)
			_shell([[0.106, 0.0872, 0.1072, 0.0], [0.113, 0.0878, 0.1078, 0.0]], dark, -1.0, 1.0)
			_shell([[0.145, 0.0878, 0.1078, 0.0], [0.152, 0.0868, 0.1068, 0.0]], dark, -1.0, 1.0)
		"bear":
			_egg(Vector3(0, 0.125, 0.004), Vector3(0.124, 0.150, 0.136), c)
			_shell([[-0.075, 0.084, 0.088, 0.01], [0.02, 0.100, 0.110, 0.004]], c)
			_egg(Vector3(0, 0.080, -0.136), Vector3(0.048, 0.040, 0.050), c.lerp(Color(0.6, 0.45, 0.28), 0.5))
			_egg(Vector3(0, 0.100, -0.184), Vector3(0.018, 0.013, 0.010), black)
			for x: float in [-1.0, 1.0]:
				_egg(Vector3(x * 0.088, 0.258, 0.0), Vector3(0.036, 0.038, 0.016), c)
				_egg(Vector3(x * 0.088, 0.256, -0.010), Vector3(0.021, 0.023, 0.012), dark)
				_egg(Vector3(x * 0.046, 0.152, -0.120), Vector3(0.013, 0.015, 0.010), black)
			rough = 0.7
		"king":
			var wax := Color(0.55, 0.36, 0.24)
			_egg(Vector3(0, 0.112, 0.0), Vector3(0.106, 0.142, 0.126), wax)
			_egg(Vector3(0, 0.106, -0.130), Vector3(0.016, 0.030, 0.022), wax)
			_egg(Vector3(0, 0.012, -0.066), Vector3(0.078, 0.080, 0.062), Color(0.42, 0.41, 0.38))
			for x: float in [-1.0, 1.0]:
				_egg(Vector3(x * 0.040, 0.138, -0.112), Vector3(0.017, 0.008, 0.012), black)
				_egg(Vector3(x * 0.040, 0.158, -0.114), Vector3(0.024, 0.006, 0.014), Color(0.42, 0.41, 0.38))
			_shell([[0.192, 0.104, 0.122, 0.0], [0.225, 0.108, 0.126, 0.0]], c)
			for k in 10:
				var a := TAU * k / 10.0
				var at := Vector3(sin(a) * 0.108, 0.225, -cos(a) * 0.126)
				_egg(at + Vector3(0, 0.014, 0), Vector3(0.014, 0.034, 0.014), c)
			rough = 0.55
		"moon":
			_egg(Vector3(0, 0.112, -0.098), Vector3(0.112, 0.128, 0.034), c)
			for x: float in [-1.0, 1.0]:
				_egg(Vector3(x * 0.040, 0.138, -0.128), Vector3(0.015, 0.019, 0.008), black)
			for q: Vector4 in [Vector4(0.050, 0.070, 0.017, 0.0), Vector4(-0.060, 0.080, 0.011, 0.0), Vector4(0.010, 0.200, 0.014, 0.0), Vector4(-0.030, 0.050, 0.008, 0.0)]:
				_egg(Vector3(q.x, q.y, -0.098 - 0.031 * sqrt(maxf(1.0 - pow(q.x / 0.112, 2.0) - pow((q.y - 0.112) / 0.128, 2.0), 0.0))), Vector3(q.z, q.z, 0.004), dark)
			_shell([[0.126, 0.0875, 0.106, 0.0], [0.133, 0.0875, 0.106, 0.0]], black, 0.6, TAU - 0.6)
		"hockey":
			_shell([[0.004, 0.052, 0.088, -0.006], [0.030, 0.074, 0.110, -0.004], [0.075, 0.090, 0.120, 0.0], [0.130, 0.092, 0.120, 0.0], [0.175, 0.088, 0.114, 0.0], [0.205, 0.070, 0.096, 0.0]], c, -1.25, 1.25)
			for x: float in [-1.0, 1.0]:
				_egg(Vector3(x * 0.037, 0.134, -0.108), Vector3(0.018, 0.012, 0.007), black)
				for y in 3:
					_egg(Vector3(x * (0.018 + 0.014 * (y % 2)), 0.070 - y * 0.017, -0.1175 + y * 0.004), Vector3(0.004, 0.004, 0.003), black)
			for y: float in [0.055, 0.165]:
				_shell([[y - 0.005, 0.0885, 0.107, 0.0], [y + 0.005, 0.0885, 0.107, 0.0]], black, 1.1, TAU - 1.1)
			rough = 0.4
		"full", "full_clear":
			_shell([[-0.050, 0.080, 0.092, 0.004], [-0.035, 0.104, 0.124, -0.002], [0.010, 0.118, 0.148, -0.006], [0.062, 0.123, 0.150, -0.002]], c)
			_shell([[-0.050, 0.080, 0.092, 0.004], [-0.046, 0.070, 0.080, 0.006]], black)
			_shell([[0.062, 0.123, 0.150, -0.002], [0.115, 0.125, 0.146, 0.0], [0.170, 0.122, 0.142, 0.0]], c, 1.18, TAU - 1.18)
			_shell([[0.170, 0.122, 0.142, 0.0], [0.215, 0.104, 0.124, 0.002], [0.250, 0.070, 0.086, 0.004], [0.268, 0.030, 0.038, 0.005], [0.272, 0.001, 0.001, 0.005]], c)
			_shell([[0.060, 0.1235, 0.1505, -0.002], [0.067, 0.1235, 0.1505, -0.002]], black, -1.2, 1.2)
			for y: float in [0.200]:                           # a stripe over the brow
				_shell([[y, 0.1125, 0.132, 0.001], [y + 0.012, 0.107, 0.127, 0.002]], dark)
			for k in 5:                                          # breathing holes in the chin bar
				_egg(Vector3(-0.024 + k * 0.012, 0.020, -0.152), Vector3(0.0035, 0.007, 0.004), black)
			rough = 0.18
			glass = true
		"open", "snow":
			_shell([[0.030, 0.108, 0.120, 0.010], [0.085, 0.118, 0.134, 0.004], [0.150, 0.120, 0.138, 0.0]], c, 1.35, TAU - 1.35)
			_shell([[0.150, 0.120, 0.138, 0.0], [0.200, 0.110, 0.128, 0.002], [0.238, 0.080, 0.096, 0.004], [0.262, 0.036, 0.044, 0.005], [0.268, 0.001, 0.001, 0.005]], c)
			_shell([[0.148, 0.1215, 0.1395, 0.0], [0.156, 0.1215, 0.1395, 0.0]], black)
			_shell([[-0.012, 0.050, 0.060, -0.008], [-0.006, 0.054, 0.066, -0.008]], black, -1.4, 1.4)
			for x: float in [-1.0, 1.0]:
				_egg(Vector3(x * 0.092, 0.035, -0.012), Vector3(0.004, 0.052, 0.007), black)
			rough = 0.25
		"bike":
			_shell([[0.158, 0.098, 0.128, 0.004], [0.166, 0.106, 0.140, 0.006], [0.200, 0.098, 0.134, 0.010], [0.232, 0.070, 0.106, 0.016], [0.250, 0.034, 0.060, 0.020], [0.254, 0.001, 0.001, 0.020]], c)
			for x: float in [-0.046, 0.0, 0.046]:                 # the air goes through
				_egg(Vector3(x, 0.232 - absf(x) * 0.35, 0.006), Vector3(0.007, 0.012, 0.074), black)
			for x: float in [-1.0, 1.0]:
				_egg(Vector3(x * 0.086, 0.070, -0.010), Vector3(0.003, 0.095, 0.005), black)
			rough = 0.4
		"riot":
			_shell([[0.020, 0.110, 0.122, 0.012], [0.085, 0.120, 0.136, 0.004], [0.158, 0.122, 0.140, 0.0]], c, 1.3, TAU - 1.3)
			_shell([[0.158, 0.122, 0.140, 0.0], [0.206, 0.110, 0.128, 0.002], [0.244, 0.078, 0.094, 0.004], [0.264, 0.034, 0.042, 0.005], [0.268, 0.001, 0.001, 0.005]], c)
			_shell([[0.150, 0.127, 0.148, 0.0], [0.166, 0.127, 0.148, 0.0]], black, -1.5, 1.5)
			rough = 0.4
			glass = true
		"hood":
			_shell([[-0.070, 0.088, 0.086, 0.022], [-0.020, 0.098, 0.108, 0.012], [0.050, 0.104, 0.122, 0.006], [0.120, 0.107, 0.126, 0.004], [0.180, 0.104, 0.122, 0.004]], c, 0.62, TAU - 0.62)
			_shell([[0.180, 0.104, 0.122, 0.004], [0.215, 0.088, 0.110, 0.010], [0.244, 0.056, 0.078, 0.018], [0.258, 0.001, 0.001, 0.026]], c)
	_t.generate_normals()
	_t.commit(out)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.surface_set_material(0, m)
	if glass:
		_visor(out, shape, up)
	return out


## Down over the face, or pushed up over the brow.
func _visor(out: ArrayMesh, shape: String, up: bool) -> void:
	_t.clear()
	_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clear := shape != "full"
	var c := Color(0.5, 0.6, 0.66, 0.24) if clear else Color(0.010, 0.012, 0.018, 1.0)
	if shape == "riot":
		var y := 0.150 if not up else 0.262
		_shell([[y - 0.185, 0.112, 0.156, -0.006], [y - 0.09, 0.124, 0.160, -0.004], [y, 0.126, 0.150, 0.0]] if not up else [[0.165, 0.128, 0.152, 0.0], [0.225, 0.112, 0.152, 0.0], [0.290, 0.086, 0.140, 0.0]], c, -1.25, 1.25)
	elif not up:
		_shell([[0.062, 0.1225, 0.1495, -0.002], [0.115, 0.1245, 0.1475, 0.0], [0.172, 0.1215, 0.1415, 0.0]], c, -1.2, 1.2)
	else:
		_shell([[0.168, 0.1245, 0.1465, 0.0], [0.214, 0.108, 0.130, 0.002], [0.254, 0.074, 0.094, 0.004]], c, -1.2, 1.2)
	_t.generate_normals()
	_t.commit(out)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.06
	m.metallic_specular = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if clear:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out.surface_set_material(1, m)


## rows: [height, half width, half depth, how far back], from the bottom up. from, to: angles, 0 in front.
func _shell(rows: Array, c: Color, from: float = 0.0, to: float = TAU) -> void:
	var n := maxi(ceili(SIDES * (to - from) / TAU), 6)
	for r in rows.size() - 1:
		for k in n:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var a := lerpf(from, to, float(k + q.x) / n)
				var row: Array = rows[r + q.y]
				_t.set_smooth_group(0)
				_t.set_color(c)
				_t.add_vertex(Vector3(sin(a) * float(row[1]), float(row[0]), float(row[3]) - cos(a) * float(row[2])))


func _egg(at: Vector3, half: Vector3, c: Color) -> void:
	var rows: Array = []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		rows.append([at.y + sin(a) * half.y, maxf(cos(a), 0.01) * half.x, maxf(cos(a), 0.01) * half.z, at.z])
	var n := 10
	for r in rows.size() - 1:
		for k in n:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var a := TAU * (k + q.x) / n
				var row: Array = rows[r + q.y]
				_t.set_smooth_group(0)
				_t.set_color(c)
				_t.add_vertex(Vector3(at.x + sin(a) * float(row[1]), float(row[0]), float(row[3]) - cos(a) * float(row[2])))


## Half a shell round the lower face, tied behind, its corner hanging over the throat.
func _cloth(c: Color) -> void:
	var rows := [[0.10, 1.08], [-0.25, 1.14], [-0.62, 1.12], [-1.02, 1.0], [-1.55, 0.82]]      # height of the head, how far out
	for r in rows.size() - 1:
		for k in 16:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var a := (k + q.x) / 16.0 * 2.0 - 1.0
				var row: Array = rows[r + q.y]
				var y := float(row[0])
				if r + q.y == rows.size() - 1:
					y = lerpf(-1.55, -0.95, absf(a))      # a point in front
				elif r + q.y == 0:
					y += 0.10 * (1.0 - absf(a)) - 0.12 * absf(a)
				var out := float(row[1]) * maxf(sqrt(maxf(1.0 - minf(y * y, 0.62), 0.0)), 0.62)
				var turn := a * 2.05
				_t.set_smooth_group(0)
				_t.set_color(c if (k + r * 3) % 4 != 1 else c.lerp(Color(0.5, 0.45, 0.4), 0.10))
				_t.add_vertex(MID + Vector3(sin(turn) * 0.088 * out, y * 0.122, -cos(turn) * 0.107 * out))
