extends Node3D
## The set of work clothes on a hook in a back room (src/crime/workwear.gd): a hook, a hanger, the top with its sleeves, pants folded
## over behind it. Drawn by code in the colors of data/crime/workwear.json; gone once somebody wears it.

const Origin := preload("res://src/world/origin.gd")
const Workwear := preload("res://src/crime/workwear.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Cost := preload("res://src/core/cost.gd")
const EVERY := 12                  # frames
const SEES := 20.0                 # m
const AROUND := 56                 # corners of the cloth
const LINES := [[-0.085, 0.07, 0.030], [-0.105, 0.125, 0.036], [-0.14, 0.19, 0.040], [-0.17, 0.208, 0.042], [-0.24, 0.2, 0.046], [-0.38, 0.186, 0.044], [-0.55, 0.19, 0.047], [-0.72, 0.2, 0.052]]      # [m under the hook, half as wide, half as deep]
const LEGS := [[-0.2, 0.088, 0.016], [-0.6, 0.09, 0.022], [-0.98, 0.088, 0.026]]
const OUT := 0.075                 # m from the wall, the middle of it

var world: Origin
var workwear: Workwear
var _on: Dictionary = {}           # number of the shop -> [node, where: Vector3, yaw]
var _sets: Dictionary = {}         # role -> [[mesh, material], ...]
var _metal := StandardMaterial3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_metal.albedo_color = Color("8d8f92")
	_metal.metallic = 0.7
	_metal.roughness = 0.4
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for i: int in _on:
			_stand(_on[i]))


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % EVERY != 9:
		return
	var t0 := Cost.begin()
	var near := {}
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		var w := world.to_world(eye.global_position)
		for i in workwear.vault.holdup.active:
			var p := workwear.vault.all[i]
			if not p.room.ready or workwear.empty.has(i) or p.room.off(Vector3(w[0], w[1], w[2])) > SEES or workwear.hook(p).is_empty():
				continue
			near[i] = true
			if not _on.has(i):
				_hang(i, p)
	for i: int in _on.keys():
		if not near.has(i):
			(_on[i][0] as Node).queue_free()
			_on.erase(i)
	Cost.end(&"workwear_view", t0)


func _hang(i: int, p: Vault.Place) -> void:
	var node := Node3D.new()
	for x: Array in _made(Workwear.hung(p.kind)):
		var m := MeshInstance3D.new()
		m.mesh = x[0]
		m.material_override = x[1]
		node.add_child(m)
	add_child(node)
	var h := workwear.hook(p)
	var at: Vector3 = h[0]
	_on[i] = [node, p.room.spot([at.x, at.y, at.z]), p.room.yaw + float(h[1])]
	_stand(_on[i])


func _stand(o: Array) -> void:
	var at: Vector3 = o[1]
	(o[0] as Node3D).transform = Transform3D(Basis(Vector3.UP, float(o[2])), world.from_world(at.x, at.y, at.z))


# ----------------------------------------------------------------------------------------------------------------- what it is made of
## The wall is at z = 0, the room toward +z, the hook at the origin.
func _made(role: String) -> Array:
	if _sets.has(role):
		return _sets[role]
	var h: Array = Workwear.table().roles[role].hook
	var vest := bool(h[2])
	var shirt := role == "jailer"
	var out: Array = []
	var color := Color(String(h[0]))
	var top := _cloth(color)
	var seam := _cloth(color.darkened(0.42))
	var pants := _cloth(Color(String(h[1])))
	out.append([_loft(LINES, Vector3(0, 0, OUT), 0.011, 0.13 if vest else 0.085), top])
	out.append([_strip(-0.708, 0.006, 0.0, PI, 0.0015), seam])
	for side: float in [-1.0, 1.0]:
		if not vest:                   # sleeves, pressed flat, with a hem
			var ends := [Vector3(side * 0.17, -0.155, OUT), Vector3(side * 0.222, -0.235, OUT + 0.004), Vector3(side * 0.252, -0.36, OUT + 0.006)]
			out.append([_tube(ends, [0.05, 0.062, 0.068], 0.55), top])
			out.append([_tube([ends[2] + Vector3(-side * 0.002, 0.012, 0), ends[2] + Vector3(0, -0.001, 0)], [0.0685, 0.0695], 0.56), seam])
		else:                          # nothing in the armholes, tape over the shoulders
			out.append([_fall(side * 0.105, -0.135, -0.70, 0.05, 0.003), _tape()])
		out.append([_loft(LEGS, Vector3(side * 0.088, 0, 0.036), 0.005, 0.0), pants])
	if vest:
		for y: float in [-0.43, -0.59]:
			out.append([_strip(y, 0.05, 0.0, PI, 0.004), _tape()])
	if vest or shirt:                  # a zip or a row of buttons down the front
		out.append([_fall(0.0, -0.225 if vest else -0.18, -0.715, 0.008 if vest else 0.026, 0.0035), seam])
	if shirt:
		for y: float in [-0.26, -0.35, -0.44, -0.53, -0.62]:
			out.append([_dot(Vector3(0.0, y, _front(0.0, y) + 0.004), 0.0055, 0.003), _cloth(Color("3a3024"))])
		out.append([_dot(Vector3(0.095, -0.30, _front(0.095, -0.30) + 0.003), 0.022, 0.004), _brass()])
	for side: float in ([-1.0, 1.0] if shirt else [1.0]):        # a pocket, its flap, and a pen in it
		if not vest:
			out.append([_patch(side * 0.095, -0.345, 0.085, 0.095, 0.0025), _cloth(color.darkened(0.08))])
			out.append([_patch(side * 0.095, -0.338, 0.088, 0.026 if shirt else 0.007, 0.004), seam])
	if role == "nurse":
		out.append([_tube([Vector3(0.115, -0.345, _front(0.115, -0.345) + 0.006), Vector3(0.115, -0.318, _front(0.115, -0.318) + 0.006)], [0.004, 0.004], 1.0), _cloth(Color("1c2a5a"))])
	out.append([_tube([Vector3(0, 0.03, 0.0), Vector3(0, 0.0, 0.045), Vector3(0, 0.0, 0.075), Vector3(0, 0.03, 0.09)], [0.006, 0.006, 0.006, 0.005], 1.0), _metal])
	out.append([_patch(0.0, 0.055, 0.05, 0.07, 0.0, 0.004), _metal])
	out.append([_tube([Vector3(0.0, 0.008, 0.06), Vector3(0.018, 0.0, OUT), Vector3(0, -0.035, OUT), Vector3(0, -0.09, OUT)], [0.0025, 0.0025, 0.0025, 0.0025], 1.0), _metal])
	for side: float in [-1.0, 1.0]:    # the hanger, seen in the neck
		out.append([_tube([Vector3(0, -0.088, OUT), Vector3(side * 0.09, -0.118, OUT), Vector3(side * 0.17, -0.155, OUT)], [0.007, 0.007, 0.005], 1.0), _wood()])
	if vest:
		out.append_array(_hat())
	_sets[role] = out
	return out


## On the same hook, by its band, the front to the room.
func _hat() -> Array:
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color("d8a514")
	yellow.roughness = 0.38
	var t := Transform3D(Basis(Vector3.RIGHT, 1.25), Vector3(0, 0.075, 0.028))
	var out: Array = []
	var shell := SphereMesh.new()
	shell.radius = 0.105
	shell.height = 0.125
	shell.is_hemisphere = true
	shell.radial_segments = 32
	shell.rings = 12
	out.append([_moved(shell, t * Transform3D(Basis.from_scale(Vector3(0.95, 1.05, 1.18)), Vector3.ZERO)), yellow])
	var rim := CylinderMesh.new()
	rim.top_radius = 0.111
	rim.bottom_radius = 0.114
	rim.height = 0.007
	out.append([_moved(rim, t * Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 1.18)), Vector3.ZERO)), yellow])
	out.append([_moved(rim, t * Transform3D(Basis.from_scale(Vector3(0.72, 1.0, 0.6)), Vector3(0, 0.001, 0.085))), yellow])      # its peak
	for x: float in [-0.032, 0.0, 0.032]:      # ribs over the crown
		var rib := TorusMesh.new()
		rib.inner_radius = 0.096
		rib.outer_radius = 0.107
		rib.rings = 32
		rib.ring_segments = 8
		out.append([_moved(rib, t * Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(1.22, 1.0, 1.16)), Vector3(x, 0.004, 0.0))), yellow])
	return out


static func _tape() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("c9cfc8")
	m.roughness = 0.3
	m.metallic = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _brass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("b8902c")
	m.roughness = 0.3
	m.metallic = 0.8
	return m


static func _wood() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("8a6236")
	m.roughness = 0.6
	return m


static func _along(y: float, k: int) -> float:
	for i in LINES.size() - 1:
		if y <= float(LINES[i][0]) and y >= float(LINES[i + 1][0]):
			return lerpf(LINES[i][k], LINES[i + 1][k], (y - float(LINES[i][0])) / (float(LINES[i + 1][0]) - float(LINES[i][0])))
	return float(LINES[-1][k])


static func _wide(y: float) -> float:
	return _along(y, 1)


static func _deep(y: float) -> float:
	return _along(y, 2)


## How far the cloth stands out from the wall there.
static func _front(x: float, y: float) -> float:
	var a := acos(clampf(x / _wide(y), -1.0, 1.0))
	return OUT + sin(a) * _deep(y) + _fold(a, y, 0.011)


## Folds from the shoulders down: deep and few, small ones between them.
static func _fold(a: float, y: float, deep: float) -> float:
	var down := clampf((-0.12 - y) / 0.55, 0.0, 1.0)
	return (sin(a * 6.0 + 0.7 + y * 1.5) * 0.7 + sin(a * 13.0 + 2.1 - y * 3.0) * 0.3) * deep * down * absf(sin(a))


static func _cloth(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A closed shape through flat ovals, open at both ends. neck: how deep its collar is cut out in front.
static func _loft(lines: Array, at: Vector3, folds: float, neck: float) -> ArrayMesh:
	var fine: Array = []
	for i in lines.size() - 1:
		for n in 5:
			var f := n / 5.0
			fine.append([lerpf(lines[i][0], lines[i + 1][0], f), lerpf(lines[i][1], lines[i + 1][1], f), lerpf(lines[i][2], lines[i + 1][2], f)])
	fine.append(lines[-1])
	var rings: Array = []
	for l: Array in fine:
		var ring := PackedVector3Array()
		for k in AROUND + 1:
			var a := TAU * k / AROUND
			var x := cos(a) * float(l[1])
			var y := float(l[0])
			if neck > 0.0 and sin(a) > 0.0:       # everything in there slides down to the edge of the cut
				y = minf(y, float(lines[0][0]) - neck * maxf(1.0 - absf(x) / 0.072, 0.0))
			var z := sin(a) * float(l[2]) + _fold(a, y, folds)
			if y < float(l[0]):
				z = sin(a) * _deep(y) + _fold(a, y, folds)
			ring.append(at + Vector3(x, y, z))
		rings.append(ring)
	return _skin(rings)


static func _skin(rings: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := (rings[0] as PackedVector3Array).size()
	for r: PackedVector3Array in rings:
		for v in r:
			st.add_vertex(v)
	for r in rings.size() - 1:
		for k in n - 1:
			var a := r * n + k
			for v: int in [a, a + n, a + 1, a + 1, a + n, a + n + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()


## Sewn on around the front, from angle to angle: `tall` m high.
static func _strip(y: float, tall: float, from: float, to: float, off: float) -> ArrayMesh:
	var rings: Array = []
	for i in 3:
		var ring := PackedVector3Array()
		var h := y - tall * i * 0.5
		for k in 49:
			var a := lerpf(from, to, k / 48.0)
			ring.append(Vector3(cos(a) * (_wide(h) + off), h, OUT + sin(a) * (_deep(h) + off) + _fold(a, h, 0.011)))
		rings.append(ring)
	return _skin(rings)


## The same from top to bottom.
static func _fall(x: float, from: float, to: float, wide: float, off: float) -> ArrayMesh:
	var rings: Array = []
	for i in 41:
		var y := lerpf(from, to, i / 40.0)
		var ring := PackedVector3Array()
		for k in 5:
			var u := x + wide * (0.5 - k / 4.0)
			ring.append(Vector3(u, y, _front(u, y) + off))
		rings.append(ring)
	return _skin(rings)


## A patch on the front, or flat on the wall when `flat` says how far from it.
static func _patch(x: float, y: float, wide: float, tall: float, off: float, flat: float = -1.0) -> ArrayMesh:
	var rings: Array = []
	for i in 7:
		var h := y - tall * i / 6.0
		var ring := PackedVector3Array()
		for k in 7:
			var u := x + wide * (0.5 - k / 6.0)
			ring.append(Vector3(u, h, flat if flat >= 0.0 else _front(u, h) + off))
		rings.append(ring)
	return _skin(rings)


static func _dot(at: Vector3, r: float, thick: float) -> ArrayMesh:
	var m := CylinderMesh.new()
	m.top_radius = r * 0.85
	m.bottom_radius = r
	m.height = thick
	m.radial_segments = 14
	return _moved(m, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at))


## flat: how deep it is for its width.
static func _tube(points: Array, wide: Array, flat: float) -> ArrayMesh:
	var rings: Array = []
	for i in points.size():
		var along := ((points[mini(i + 1, points.size() - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		var x := along.cross(Vector3.BACK)
		x = x.normalized() if x.length() > 0.2 else Vector3.RIGHT
		var y := x.cross(along).normalized()
		var ring := PackedVector3Array()
		for k in 17:
			ring.append((points[i] as Vector3) + (x * cos(TAU * k / 16.0) - y * sin(TAU * k / 16.0) * flat) * float(wide[i]))
		rings.append(ring)
	return _skin(rings)


static func _moved(m: PrimitiveMesh, t: Transform3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.append_from(m, 0, t)
	return st.commit()
