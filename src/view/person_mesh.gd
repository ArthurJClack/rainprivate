extends RefCounted
## A clothed low-poly person made of lofted rings, skinned to a 17-bone skeleton: about 900 triangles, one surface.
## Rest pose: standing, arms hanging, facing -z, every bone unrotated. No face is modelled, ever: the head is a smooth
## egg and src/render/face_mosaic.gdshader covers its front. Real models take over with 1.8.

enum B { HIPS, SPINE, CHEST, NECK, HEAD, ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R, THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R }

const NAMES := ["hips", "spine", "chest", "neck", "head", "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
const PARENT := [-1, 0, 1, 2, 3, 2, 5, 6, 2, 8, 9, 0, 11, 12, 0, 14, 15]
const REST: Array[Vector3] = [Vector3(0, 0.95, 0), Vector3(0, 1.07, 0), Vector3(0, 1.26, 0), Vector3(0, 1.49, 0.01), Vector3(0, 1.57, 0),
	Vector3(-0.185, 1.42, 0), Vector3(-0.2, 1.14, 0), Vector3(-0.205, 0.88, 0), Vector3(0.185, 1.42, 0), Vector3(0.2, 1.14, 0), Vector3(0.205, 0.88, 0),
	Vector3(-0.095, 0.91, 0), Vector3(-0.1, 0.49, 0), Vector3(-0.1, 0.08, 0), Vector3(0.095, 0.91, 0), Vector3(0.1, 0.49, 0), Vector3(0.1, 0.08, 0)]
const SIDES := 10
## The far mesh carries no colors of its own but which piece it is, so that one mesh serves everyone.
const PIECES := ["top", "under", "pants", "shoes", "skin", "hair", "hat_color"]

var _sides := SIDES
var _far := false
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _b := PackedInt32Array()
var _w := PackedFloat32Array()
var _i := PackedInt32Array()


static func skeleton() -> Skeleton3D:
	var s := Skeleton3D.new()
	for i in NAMES.size():
		s.add_bone(NAMES[i])
		if PARENT[i] >= 0:
			s.set_bone_parent(i, PARENT[i])
		s.set_bone_rest(i, Transform3D(Basis(), REST[i] - (REST[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO)))
	s.reset_bone_poses()
	return s


## For src/view/crowd.gd: COLOR = (piece / 8, shade), CUSTOM0 = (bone, other bone, its share), a third of the triangles.
static func build_far() -> ArrayMesh:
	var o := {"hat": "beanie", "bulk": 1.0}
	for i in PIECES.size():
		o[PIECES[i]] = Color(i / 8.0, 1.0, 0.0)
	var b := new()
	b._sides = 5
	b._far = true
	return b._build(o)


## outfit: linear colors {top, under, pants, shoes, skin, hair}, hat: "" / "beanie" / "cap", bulk 0.85..1.25.
static func build(o: Dictionary) -> ArrayMesh:
	return new()._build(o)


func _build(o: Dictionary) -> ArrayMesh:
	var k := float(o.get("bulk", 1.0))
	var top := Color(o.top, 1.0)
	var pants := Color(o.pants, 1.0)
	var skin := Color(o.skin, 0.0)
	var shoes := Color(o.shoes, 0.2)
	var hair := Color(o.hair, 0.7)
	var under := Color(o.under, 1.0)
	var dark := Color(top.r * 0.6, top.g * 0.6, top.b * 0.6, 1.0)
	# [center, half width, half depth, bone, other bone, its share, color]
	_tube([
		[Vector3(0, 0.86, 0), 0.05 * k, 0.05 * k, B.HIPS, B.HIPS, 0.0, pants], [Vector3(0, 0.88, 0), 0.155 * k, 0.108 * k, B.HIPS, B.HIPS, 0.0, pants],
		[Vector3(0, 0.99, 0), 0.158 * k, 0.108 * k, B.HIPS, B.SPINE, 0.2, pants], [Vector3(0, 0.93, 0), 0.176 * k, 0.126 * k, B.HIPS, B.SPINE, 0.2, dark],
		[Vector3(0, 0.98, 0), 0.172 * k, 0.122 * k, B.HIPS, B.SPINE, 0.4, dark],
		[Vector3(0, 1.0, 0), 0.170 * k, 0.120 * k, B.SPINE, B.HIPS, 0.5, top], [Vector3(0, 1.13, 0), 0.166 * k, 0.116 * k, B.SPINE, B.CHEST, 0.3, top],
		[Vector3(0, 1.28, -0.005), 0.185 * lerpf(k, 1.0, 0.4), 0.126 * k, B.CHEST, B.SPINE, 0.2, top], [Vector3(0, 1.39, 0), 0.196, 0.118 * lerpf(k, 1.0, 0.5), B.CHEST, B.CHEST, 0.0, top],
		[Vector3(0, 1.455, 0.005), 0.165, 0.096, B.CHEST, B.CHEST, 0.0, top], [Vector3(0, 1.505, 0.012), 0.078, 0.075, B.CHEST, B.NECK, 0.4, top],
		[Vector3(0, 1.54, 0.012), 0.072, 0.074, B.NECK, B.CHEST, 0.3, dark], [Vector3(0, 1.525, 0.012), 0.056, 0.058, B.NECK, B.CHEST, 0.3, under]])
	_tube([[Vector3(0, 1.47, 0.012), 0.052, 0.054, B.NECK, B.CHEST, 0.4, skin], [Vector3(0, 1.62, 0.005), 0.052, 0.056, B.HEAD, B.NECK, 0.3, skin]])
	var rings: Array = []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		var r := cos(a)
		var jaw := 1.0 - 0.2 * maxf(-sin(a), 0.0)
		rings.append([Vector3(0, 1.682 + sin(a) * 0.118, -0.004 * (1.0 - r)), maxf(0.079 * r * jaw, 0.002), maxf(0.098 * r * jaw, 0.002), B.HEAD, B.HEAD, 0.0, skin])
	_tube(rings)
	_hair(hair, String(o.get("hat", "")), Color(o.get("hat_color", dark), 1.0))
	for side: float in [-1.0, 1.0]:
		var arm := B.ARM_L if side < 0.0 else B.ARM_R
		var leg := B.THIGH_L if side < 0.0 else B.THIGH_R
		var x := side
		_tube([
			[Vector3(x * 0.135, 1.478, 0.004), 0.012, 0.03, B.CHEST, arm, 0.2, top], [Vector3(x * 0.158, 1.468, 0.002), 0.036, 0.052, B.CHEST, arm, 0.4, top],
			[Vector3(x * 0.18, 1.438, 0), 0.052, 0.064, arm, B.CHEST, 0.35, top],
			[Vector3(x * 0.198, 1.38, 0), 0.058, 0.066, arm, arm, 0.0, top], [Vector3(x * 0.2, 1.2, 0), 0.049, 0.053, arm, arm + 1, 0.15, top],
			[Vector3(x * 0.2, 1.14, 0), 0.047, 0.051, arm, arm + 1, 0.5, top], [Vector3(x * 0.2, 1.08, 0), 0.046, 0.05, arm + 1, arm, 0.15, top],
			[Vector3(x * 0.204, 0.93, 0), 0.040, 0.043, arm + 1, arm + 1, 0.0, top], [Vector3(x * 0.204, 0.895, 0), 0.041, 0.044, arm + 1, arm + 1, 0.0, dark],
			[Vector3(x * 0.204, 0.9, 0), 0.026, 0.032, arm + 1, arm + 2, 0.5, skin]])
		_tube([
			[Vector3(x * 0.205, 0.91, 0), 0.024, 0.030, arm + 1, arm + 2, 0.5, skin], [Vector3(x * 0.205, 0.85, -0.004), 0.024, 0.042, arm + 2, arm + 2, 0.0, skin],
			[Vector3(x * 0.203, 0.79, -0.006), 0.022, 0.042, arm + 2, arm + 2, 0.0, skin], [Vector3(x * 0.196, 0.73, -0.004), 0.016, 0.034, arm + 2, arm + 2, 0.0, skin],
			[Vector3(x * 0.194, 0.715, -0.002), 0.004, 0.012, arm + 2, arm + 2, 0.0, skin]])
		_tube([[Vector3(x * 0.2, 0.86, -0.034), 0.012, 0.013, arm + 2, arm + 2, 0.0, skin], [Vector3(x * 0.194, 0.80, -0.062), 0.010, 0.011, arm + 2, arm + 2, 0.0, skin],
			[Vector3(x * 0.192, 0.785, -0.066), 0.002, 0.002, arm + 2, arm + 2, 0.0, skin]], 5)
		_tube([
			[Vector3(x * 0.075, 0.97, 0), 0.06 * k, 0.09 * k, B.HIPS, leg, 0.2, pants], [Vector3(x * 0.088, 0.88, 0), 0.086 * k, 0.102 * k, leg, B.HIPS, 0.45, pants],
			[Vector3(x * 0.094, 0.76, 0), 0.083 * k, 0.092 * k, leg, leg, 0.0, pants], [Vector3(x * 0.098, 0.56, 0), 0.064, 0.068, leg, leg + 1, 0.15, pants],
			[Vector3(x * 0.1, 0.49, -0.004), 0.060, 0.065, leg, leg + 1, 0.5, pants], [Vector3(x * 0.1, 0.42, 0.004), 0.058, 0.064, leg + 1, leg, 0.15, pants],
			[Vector3(x * 0.1, 0.3, 0.008), 0.056, 0.063, leg + 1, leg + 1, 0.0, pants], [Vector3(x * 0.1, 0.1, 0.004), 0.054, 0.062, leg + 1, leg + 1, 0.0, pants],
			[Vector3(x * 0.1, 0.07, 0.004), 0.030, 0.036, leg + 1, leg + 1, 0.0, pants]])
		_shoe(x * 0.1, leg + 2, shoes)
	return _commit()


func _hair(hair: Color, hat: String, hat_color: Color) -> void:
	# A cap of hair over the back and top, open at the front, where the mosaic is.
	var c := hair if hat != "beanie" else hat_color
	var low := 1.655 if hat != "beanie" else 1.705
	var grow := 1.0 if hat == "" else 1.05
	_tube([[Vector3(0, low - 0.045, 0.040), 0.066, 0.055, B.HEAD, B.HEAD, 0.0, hair], [Vector3(0, low + 0.02, 0.026), 0.084 * grow, 0.082 * grow, B.HEAD, B.HEAD, 0.0, c],
		[Vector3(0, 1.735, 0.008), 0.086 * grow, 0.102 * grow, B.HEAD, B.HEAD, 0.0, c], [Vector3(0, 1.775, 0.004), 0.078 * grow, 0.096 * grow, B.HEAD, B.HEAD, 0.0, c],
		[Vector3(0, 1.808, 0.004), 0.052 * grow, 0.066 * grow, B.HEAD, B.HEAD, 0.0, c], [Vector3(0, 1.82, 0.006), 0.004, 0.004, B.HEAD, B.HEAD, 0.0, c]])
	if hat == "cap":
		_tube([[Vector3(0, 1.738, 0.004), 0.092, 0.110, B.HEAD, B.HEAD, 0.0, hat_color], [Vector3(0, 1.79, 0.004), 0.084, 0.102, B.HEAD, B.HEAD, 0.0, hat_color],
			[Vector3(0, 1.832, 0.004), 0.05, 0.062, B.HEAD, B.HEAD, 0.0, hat_color], [Vector3(0, 1.84, 0.004), 0.004, 0.004, B.HEAD, B.HEAD, 0.0, hat_color]])
		_tube([[Vector3(0, 1.735, -0.10), 0.075, 0.075, B.HEAD, B.HEAD, 0.0, hat_color], [Vector3(0, 1.745, -0.10), 0.075, 0.078, B.HEAD, B.HEAD, 0.0, hat_color],
			[Vector3(0, 1.75, -0.09), 0.004, 0.004, B.HEAD, B.HEAD, 0.0, hat_color]])


func _shoe(x: float, bone: int, c: Color) -> void:
	var sole := Color(0.02, 0.02, 0.02, 0.0)
	_tube([[Vector3(x, 0.0, -0.045), 0.002, 0.002, bone, bone, 0.0, sole], [Vector3(x, 0.0, -0.045), 0.046, 0.132, bone, bone, 0.0, sole],
		[Vector3(x, 0.028, -0.045), 0.048, 0.136, bone, bone, 0.0, sole], [Vector3(x, 0.03, -0.043), 0.045, 0.130, bone, bone, 0.0, c],
		[Vector3(x, 0.062, -0.03), 0.042, 0.108, bone, bone, 0.0, c], [Vector3(x, 0.088, 0.005), 0.038, 0.066, bone, bone, 0.0, c],
		[Vector3(x, 0.125, 0.012), 0.036, 0.048, bone, bone, 0.0, c]])


## Skin over a stack of flat ellipses. The order of the rings gives the way out: bottom to top or top to bottom both work.
func _tube(rings: Array, sides: int = 0) -> void:
	sides = mini(sides, _sides) if sides > 0 else _sides
	var up := (rings[rings.size() - 1][0] as Vector3).y > (rings[0][0] as Vector3).y
	var base := _v.size()
	var run := 0.0
	for r in rings.size():
		var ring: Array = rings[r]
		var mid: Vector3 = ring[0]
		if r > 0:
			run += mid.distance_to(rings[r - 1][0]) + absf(float(ring[1]) - float(rings[r - 1][1]))
		var before: Array = rings[maxi(r - 1, 0)]
		var after: Array = rings[mini(r + 1, rings.size() - 1)]
		var tilt := (float(before[1]) - float(after[1]))
		var rise := absf((after[0] as Vector3).y - (before[0] as Vector3).y) + 0.001
		for i in sides + 1:
			var a := TAU * i / sides
			var out := Vector3(cos(a), 0, sin(a))
			_v.append(mid + Vector3(out.x * float(ring[1]), 0, out.z * float(ring[2])))
			_n.append((Vector3(out.x / float(ring[1]), 0, out.z / float(ring[2])).normalized() * rise + Vector3.UP * tilt * (1.0 if up else -1.0)).normalized())
			_c.append(ring[6])
			_u.append(Vector2(float(i) / sides * 6.0 * float(ring[1]), run))
			_b.append_array([int(ring[3]), int(ring[4]), 0, 0])
			_w.append_array([1.0 - float(ring[5]), float(ring[5]), 0.0, 0.0])
	for r in rings.size() - 1:
		for i in sides:
			var p := base + r * (sides + 1) + i
			var q := p + sides + 1
			_i.append_array([p, p + 1, q, p + 1, q + 1, q] if up else [p, q, p + 1, p + 1, q, q + 1])


func _commit() -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _u
	if _far:
		var c := PackedFloat32Array()
		for i in _v.size():
			c.append_array([float(_b[i * 4]), float(_b[i * 4 + 1]), _w[i * 4 + 1], 0.0])
		a[Mesh.ARRAY_CUSTOM0] = c
		a[Mesh.ARRAY_TEX_UV] = null
	else:
		a[Mesh.ARRAY_BONES] = _b
		a[Mesh.ARRAY_WEIGHTS] = _w
	a[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if _far else 0)
	m.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 3.2, 2.4))
	return m
