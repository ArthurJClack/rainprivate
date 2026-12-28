extends RefCounted
## A clothed low-poly person made of lofted rings, skinned to a 17-bone skeleton: 900 to 2,000 triangles, one surface. What
## they wear comes in layers (src/clothing/outfit.gd `parts`); only what shows is built: the top one, what is under it where
## that is open or has no sleeves, collars, hoods, skirts of coats.
## Rest pose: standing, arms hanging, facing -z, every bone unrotated. No face is modelled, ever: the head is a smooth
## egg and src/render/face_mosaic.gdshader covers its front. Real models take over with 1.8.

enum B { HIPS, SPINE, CHEST, NECK, HEAD, ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R, THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R }

const FIST := &"fist"              # blend shape 0: 1 = the hands are closed
const NAMES := ["hips", "spine", "chest", "neck", "head", "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
const PARENT := [-1, 0, 1, 2, 3, 2, 5, 6, 2, 8, 9, 0, 11, 12, 0, 14, 15]
const REST: Array[Vector3] = [Vector3(0, 0.95, 0), Vector3(0, 1.07, 0), Vector3(0, 1.26, 0), Vector3(0, 1.49, 0.01), Vector3(0, 1.57, 0),
	Vector3(-0.185, 1.42, 0), Vector3(-0.2, 1.14, 0), Vector3(-0.205, 0.88, 0), Vector3(0.185, 1.42, 0), Vector3(0.2, 1.14, 0), Vector3(0.205, 0.88, 0),
	Vector3(-0.095, 0.91, 0), Vector3(-0.1, 0.49, 0), Vector3(-0.1, 0.08, 0), Vector3(0.095, 0.91, 0), Vector3(0.1, 0.49, 0), Vector3(0.1, 0.08, 0)]
const ZONE := [2, 2, 1, 0, 0, 3, 3, 3, 4, 4, 4, 5, 5, 5, 6, 6, 6]      # bone -> src/combat/targets.gd Zone, for wounds
const SIDES := 16
## How a garment sits: pad = m over the body, sleeve = 0 none, 1 short, 2 long, hem = how low the front ends, and what else it has.
const CUTS := {
	"tank": {"pad": -0.010, "sleeve": 0, "hem": 0.90}, "tee": {"pad": -0.008, "sleeve": 1, "hem": 0.895}, "long": {"pad": -0.008, "sleeve": 2, "hem": 0.90},
	"shirt": {"pad": -0.003, "sleeve": 2, "hem": 0.90, "collar": 0.010}, "polo": {"pad": -0.004, "sleeve": 1, "hem": 0.90, "collar": 0.008}, "sweater": {"pad": 0.004, "sleeve": 2, "hem": 0.90, "band": true},
	"hoodie": {"pad": 0.008, "sleeve": 2, "hem": 0.895, "band": true, "hood": true}, "jacket": {"pad": 0.010, "sleeve": 2, "hem": 0.895, "band": true, "collar": 0.014},
	"shell": {"pad": 0.013, "sleeve": 2, "hem": 0.86, "hood": true}, "puffer": {"pad": 0.026, "sleeve": 2, "hem": 0.90, "hood": true, "rolls": true},
	"coat": {"pad": 0.013, "sleeve": 2, "hem": 0.52, "collar": 0.018}, "blazer": {"pad": 0.007, "sleeve": 2, "hem": 0.84, "collar": 0.010, "vee": true}, "vest": {"pad": 0.018, "sleeve": 0, "hem": 0.93},
	"thin": {"pad": 0.008, "sleeve": 0, "hem": 0.98}, "carrier": {"pad": 0.040, "sleeve": 0, "hem": 1.04}}
## The far mesh carries no colors of its own but which piece it is, so that one mesh serves everyone.
const PIECES := ["top", "under", "pants", "shoes", "skin", "hair", "hat_color"]

var _belly := 1.0                  # how they are built: data/pop/gen/look.json, builds
var _broad := 1.0
var _hips := 1.0
var _sides := SIDES
var _far := false
var _arrays: Array = []
var _shapes: Array[Array] = []
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _p := PackedVector2Array()     # pattern, zone * 2 + m up
var _pat := 0
var _b := PackedInt32Array()
var _w := PackedFloat32Array()
var _i := PackedInt32Array()
var _shut: Array = []              # [first corner, where they are in a fist, which way they look]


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
	b._build(o)
	return b.done()


## o: src/clothing/outfit.gd look().
static func build(o: Dictionary) -> ArrayMesh:
	var b := new()
	b.sew(o)
	return b.done()


## Any thread: all the work. What comes of it is put together by done(), on the main thread: only that one may make meshes.
func sew(o: Dictionary) -> void:
	_build(o)


## One layer over the trunk: [center, half width, half depth, bone, other bone, its share] from the hem up.
func _trunk(k: float, pad: float, hem: float, rolls: bool) -> Array:
	var g := pad
	var out: Array = []
	if hem < 0.86:                     # the skirt of a coat goes with both legs
		for y: float in [hem, lerpf(hem, 0.9, 0.5), 0.88]:
			var low := (0.95 - y) / 0.45
			out.append([Vector3(0, y, 0), 0.176 * k * _hips + g + 0.040 * low, 0.126 * k * lerpf(1.0, _hips, 0.8) + g + 0.034 * low, B.HIPS, -1, 0.92 * clampf(low * 3.0, 0.0, 1.0)])
	else:
		out.append([Vector3(0, hem, 0), 0.176 * k * _hips + g, 0.126 * k * lerpf(1.0, _belly, 0.4) + g, B.HIPS, -1, 0.35])
	var round_ := maxf(_belly - 1.0, 0.0)      # a belly hangs in front
	out.append_array([[Vector3(0, maxf(0.985, hem + 0.01), -0.05 * round_), 0.171 * k * _hips + g, 0.121 * k * lerpf(1.0, _belly, 0.7) + g, B.SPINE, B.HIPS, 0.5],
		[Vector3(0, 1.13, -0.11 * round_), 0.166 * k * lerpf(1.0, _belly, 0.6) + g, 0.116 * k * _belly + g, B.SPINE, B.CHEST, 0.3],
		[Vector3(0, 1.28, -0.005 - 0.03 * round_), 0.185 * lerpf(k, 1.0, 0.4) * _broad + g, 0.126 * k * lerpf(1.0, _belly, 0.3) + g, B.CHEST, B.SPINE, 0.2], [Vector3(0, 1.39, 0), 0.196 * _broad + g * 0.6, 0.118 * lerpf(k, 1.0, 0.5) + g, B.CHEST, B.CHEST, 0.0],
		[Vector3(0, 1.455, 0.005), 0.165 + g * 0.3, 0.096 + g * 0.6, B.CHEST, B.CHEST, 0.0], [Vector3(0, 1.505, 0.012), 0.078 + g * 0.3, 0.075 + g * 0.3, B.CHEST, B.NECK, 0.4]])
	if rolls:
		var thick: Array = []
		for i in out.size():
			thick.append(out[i])
			if i > 0 and i < out.size() - 3:
				for q: float in [0.33, 0.66]:
					var x: Array = [(out[i][0] as Vector3).lerp(out[i + 1][0], q), lerpf(out[i][1], out[i + 1][1], q), lerpf(out[i][2], out[i + 1][2], q), out[i][3], out[i][4], out[i][5]]
					var bulge := -0.012 if q < 0.5 else 0.006
					x[1] += bulge
					x[2] += bulge
					thick.append(x)
		out = thick
	return out


## A flat piece sewn on in front: a grid of points [x, y], `cols` of them a row, that far off the cloth. thick: its edges go down to it.
func _patch(rings: Array, pts: Array, cols: int, c: Color, off: float, back: bool = false) -> void:
	var rows := pts.size() / cols
	var base := _v.size()
	for lift: float in [off, 0.0]:
		for p: Vector2 in pts:
			var i := 0
			while i < rings.size() - 2 and (rings[i + 1][0] as Vector3).y < p.y:
				i += 1
			var a: Array = rings[i]
			var b: Array = rings[i + 1]
			var t := clampf((p.y - (a[0] as Vector3).y) / maxf((b[0] as Vector3).y - (a[0] as Vector3).y, 0.001), 0.0, 1.0)
			var wide := lerpf(a[1], b[1], t)
			var z := lerpf(a[2], b[2], t) * sqrt(maxf(1.0 - pow(p.x / wide, 2.0), 0.02)) + lift
			var from: Array = a if t < 0.5 else b
			_vertex(Vector3(p.x, p.y, lerpf((a[0] as Vector3).z, (b[0] as Vector3).z, t) + (z if back else -z)), Vector3(p.x * 4.0, 0, 1.0 if back else -1.0).normalized(), c, Vector2(p.x + 0.5, p.y), from[3], maxi(int(from[4]), 0), float(from[5]) if int(from[4]) >= 0 else 0.0)
	var n := pts.size()
	var flip := ((pts[1] as Vector2).x > (pts[0] as Vector2).x) == ((pts[cols] as Vector2).y > (pts[0] as Vector2).y)
	if back:
		flip = not flip
	var face := func(q: Array) -> void:
		var e: Array = q if flip else [q[1], q[0], q[3], q[2]]
		_i.append_array([base + e[0], base + e[1], base + e[2], base + e[1], base + e[3], base + e[2]])
	for r in rows - 1:
		for k in cols - 1:
			var p := r * cols + k
			face.call([p, p + 1, p + cols, p + cols + 1])
	for k in cols - 1:                     # around the edge
		face.call([k + n, k + 1 + n, k, k + 1])
		var top := (rows - 1) * cols + k
		face.call([top, top + 1, top + n, top + 1 + n])
	for r in rows - 1:
		var p := r * cols
		face.call([p + n, p, p + cols + n, p + cols])
		var q := p + cols - 1
		face.call([q, q + n, q + cols, q + cols + n])


## A strip from one point to the next, w to either side.
func _strip(rings: Array, line: Array, w: float, c: Color, off: float) -> void:
	var pts: Array = []
	for i in line.size():
		var d: Vector2 = ((line[mini(i + 1, line.size() - 1)] as Vector2) - (line[maxi(i - 1, 0)] as Vector2)).normalized()
		var side := Vector2(d.y, -d.x) * w
		pts.append_array([(line[i] as Vector2) - side, (line[i] as Vector2) + side])
	_patch(rings, pts, 2, c, off)


func _pocket(rings: Array, x: float, y: float, w: float, h: float, c: Color, flap: bool, back: bool = false, pat: int = 0) -> void:
	_pat = pat                         # cut from the same cloth
	_patch(rings, [Vector2(x - w, y - h * 0.86), Vector2(x, y - h), Vector2(x + w, y - h * 0.86), Vector2(x - w, y + h), Vector2(x, y + h), Vector2(x + w, y + h)], 3, c, 0.004, back)
	_pat = 0
	if flap:
		_patch(rings, [Vector2(x - w * 1.05, y + h * 0.45), Vector2(x, y + h * 0.2), Vector2(x + w * 1.05, y + h * 0.45), Vector2(x - w * 1.05, y + h * 1.12), Vector2(x, y + h * 1.12), Vector2(x + w * 1.05, y + h * 1.12)], 3, _dark(c).lerp(c, 0.5), 0.007, back)
		_button(rings, x, y + h * 0.42, 0.0045, Color(0.35, 0.33, 0.3, 0.3), 0.0085)


func _button(rings: Array, x: float, y: float, r: float, c: Color, off: float = 0.006) -> void:
	_patch(rings, [Vector2(x - r * 0.5, y - r), Vector2(x + r * 0.5, y - r), Vector2(x - r, y), Vector2(x + r, y), Vector2(x - r * 0.5, y + r), Vector2(x + r * 0.5, y + r)], 2, c, off)


## What is sewn on a garment: buttons, zips, pockets, lapels, strings.
func _sewn(cut: String, rings: Array, c: Color, open: bool) -> void:
	var pat := _pat
	_pat = 0
	var low := (rings[0][0] as Vector3).y
	var seam := _dark(c).lerp(c, 0.35)
	var steel := Color(0.30, 0.30, 0.31, 0.2)
	var bone := Color(0.42, 0.40, 0.35, 0.3) if c.get_luminance() < 0.35 else Color(0.10, 0.08, 0.06, 0.3)
	var middle := func(from: float, to: float) -> Array:
		var line: Array = []
		for i in 7:
			line.append(Vector2(0.0, lerpf(from, to, i / 6.0)))
		return line
	match cut:
		"shirt", "polo":
			var from := low + 0.012 if cut == "shirt" else 1.30
			_strip(rings, middle.call(from, 1.492), 0.014, seam.lerp(c, 0.5), 0.0035)
			for i in (7 if cut == "shirt" else 3):
				_button(rings, 0.0, (1.468 - i * 0.082) if cut == "shirt" else 1.465 - i * 0.058, 0.0050, bone)
			if cut == "shirt":
				_pocket(rings, 0.082, 1.315, 0.040, 0.047, c, true, false, pat)
				_pocket(rings, -0.082, 1.315, 0.040, 0.047, c, true, false, pat)
			for s: float in [-1.0, 1.0]:   # the points of the collar
				_patch(rings, [Vector2(s * 0.012, 1.492), Vector2(s * 0.070, 1.488), Vector2(s * 0.022, 1.500), Vector2(s * 0.066, 1.503)] if s > 0.0 else [Vector2(-0.070, 1.488), Vector2(-0.012, 1.492), Vector2(-0.066, 1.503), Vector2(-0.022, 1.500)], 2, seam, 0.009)
				_patch(rings, [Vector2(s * 0.036, 1.455), Vector2(s * 0.040, 1.457), Vector2(minf(s * 0.010, s * 0.070), 1.492), Vector2(maxf(s * 0.010, s * 0.070), 1.492)], 2, seam, 0.008)
		"hoodie":
			_patch(rings, [Vector2(-0.125, 0.955), Vector2(0.0, 0.950), Vector2(0.125, 0.955), Vector2(-0.125, 1.03), Vector2(0.0, 1.03), Vector2(0.125, 1.03), Vector2(-0.075, 1.125), Vector2(0.0, 1.13), Vector2(0.075, 1.125)], 3, c, 0.007)
			for s: float in [-1.0, 1.0]:
				_strip(rings, [Vector2(s * 0.126, 1.028), Vector2(s * 0.101, 1.078), Vector2(s * 0.076, 1.124)], 0.004, seam, 0.0085)
				_strip(rings, [Vector2(s * 0.030, 1.497), Vector2(s * 0.032, 1.44), Vector2(s * 0.028, 1.38), Vector2(s * 0.031, 1.335 + s * 0.012)], 0.0032, Color(0.5, 0.49, 0.46, 1.0), 0.007)
				_button(rings, s * 0.031, 1.330 + s * 0.012, 0.0045, steel, 0.009)
		"jacket", "shell", "puffer", "vest":
			var soft := cut == "jacket"
			if open:
				for s: float in [-0.056, 0.056]:
					_strip(rings, (middle.call(low + 0.01, 1.49) as Array).map(func(p: Vector2) -> Vector2: return Vector2(s, p.y)), 0.0045, steel if soft else seam, 0.006)
			else:
				_strip(rings, middle.call(low + 0.008, 1.495), 0.013, seam, 0.0035)
				_strip(rings, middle.call(low + 0.010, 1.495), 0.0035, steel, 0.0055)
				_patch(rings, [Vector2(-0.004, 1.425), Vector2(0.004, 1.425), Vector2(-0.004, 1.455), Vector2(0.004, 1.455)], 2, steel, 0.010)
			for s: float in [-1.0, 1.0]:
				_strip(rings, [Vector2(s * 0.140, 0.965), Vector2(s * 0.124, 1.03), Vector2(s * 0.108, 1.09)], 0.008, seam, 0.0045)
				if not soft:
					_strip(rings, [Vector2(s * 0.140, 0.970), Vector2(s * 0.108, 1.088)], 0.0028, steel, 0.0065)
			if cut == "shell":                 # a chest pocket, taped
				_strip(rings, [Vector2(0.070, 1.27), Vector2(0.070, 1.37)], 0.006, seam, 0.0045)
				_strip(rings, [Vector2(0.070, 1.275), Vector2(0.070, 1.365)], 0.0025, steel, 0.006)
			elif soft:
				for x: float in [-0.092, 0.092]:
					_pocket(rings, x, 1.300, 0.038, 0.042, c, true)
				_strip(rings, [Vector2(-0.170, 1.375), Vector2(-0.11, 1.366), Vector2(-0.06, 1.363)], 0.0022, seam, 0.003)
				_strip(rings, [Vector2(0.060, 1.363), Vector2(0.11, 1.366), Vector2(0.170, 1.375)], 0.0022, seam, 0.003)
		"coat":
			for s: float in [-1.0, 1.0]:
				_pocket(rings, s * 0.115, 0.925, 0.046, 0.030, c, true)
				var edge := 0.060 if open else 0.010
				_patch(rings, [Vector2(s * edge, 1.245), Vector2(s * (edge + 0.006), 1.243), Vector2(s * edge, 1.37), Vector2(s * (edge + 0.062), 1.372), Vector2(s * edge, 1.39), Vector2(s * (edge + 0.048), 1.392), Vector2(s * edge, 1.492), Vector2(s * (edge + 0.040), 1.486)], 2, seam, 0.007)
				if s > 0.0 or not open:
					for i in 4:
						_button(rings, s * (0.068 if open else 0.042), 1.205 - i * 0.105, 0.0085, Color(0.03, 0.025, 0.02, 0.4), 0.007)
		"blazer":
			for s: float in [-1.0, 1.0]:       # lapels along the opening, _front()
				var row: Array = []
				for q: Array in [[1.105, 0.002], [1.22, 0.030], [1.335, 0.052], [1.365, 0.062], [1.372, 0.040], [1.475, 0.030]]:
					var x := lerpf(0.004, 0.062, clampf((float(q[0]) - 1.1) / 0.36, 0.0, 1.0))
					row.append_array([Vector2(s * x, q[0]), Vector2(s * (x + float(q[1])), q[0])])
				_patch(rings, row, 2, seam, 0.007)
				_pocket(rings, s * 0.110, 0.960, 0.050, 0.022, c, true)
			for i in 2:
				_button(rings, 0.012, 1.085 - i * 0.085, 0.0085, Color(0.02, 0.018, 0.016, 0.5), 0.006)
			_strip(rings, [Vector2(0.075, 1.318), Vector2(0.128, 1.326)], 0.009, seam, 0.0045)
	_pat = pat


## The rings of the topmost thing somebody wears on their trunk, for what goes over it (src/view/gear.gd).
static func around(o: Dictionary) -> Array:
	var b := new()
	b._belly = float(o.get("belly", 1.0))
	b._broad = float(o.get("chest", 1.0))
	b._hips = float(o.get("hips", 1.0))
	var parts: Dictionary = o.get("parts", {})
	var pad := -0.016
	for slot: String in ["base", "mid", "armor", "outer"]:
		if parts.has(slot) and CUTS.has(parts[slot][0]) and parts[slot][0] != "carrier":
			pad = maxf(float(CUTS[parts[slot][0]].pad), 0.004)
	return b._trunk(float(o.get("bulk", 1.0)), pad, 0.90, false)


## At that height: half its width, from the middle to the front, and to the back.
static func girth(rings: Array, y: float) -> Vector3:
	for i in rings.size() - 1:
		var a: Vector3 = rings[i][0]
		var b: Vector3 = rings[i + 1][0]
		if y <= b.y or i == rings.size() - 2:
			var t := clampf((y - a.y) / maxf(b.y - a.y, 0.001), 0.0, 1.0)
			var deep := lerpf(rings[i][2], rings[i + 1][2], t)
			var mid := lerpf(a.z, b.z, t)
			return Vector3(lerpf(rings[i][1], rings[i + 1][1], t), deep - mid, deep + mid)
	return Vector3.ONE


## A strip down the front, a hair outside of `rings`: what an open jacket shows. vee: narrower the lower, only above the belt.
func _front(rings: Array, c: Color, vee: bool, low: float = 0.0, top: float = 1.5) -> void:
	var base := _v.size()
	var n := 0
	for r: Array in rings:
		var y := (r[0] as Vector3).y
		if vee and y < 1.1 or y > top + 0.001 or y < low - 0.001:
			continue
		var w := 0.05 if not vee else lerpf(0.004, 0.062, clampf((y - 1.1) / 0.36, 0.0, 1.0))
		for x: float in [-w, 0.0, w]:
			var z := -(float(r[2]) + 0.0035) * sqrt(maxf(1.0 - pow(x / float(r[1]), 2.0), 0.0))
			_vertex(Vector3(x, y, (r[0] as Vector3).z + z), Vector3(x * 3.0, 0, -1).normalized(), c, Vector2(x + 0.5, y), r[3], int(r[4]) if int(r[4]) >= 0 else (B.THIGH_L if x < 0.0 else B.THIGH_R), float(r[5]) * (1.0 if int(r[4]) >= 0 else smoothstep(0.0, 0.35, absf(x) / float(r[1]))))
		n += 1
	for r in n - 1:
		for i in 2:
			var p := base + r * 3 + i
			_i.append_array([p, p + 1, p + 3, p + 1, p + 4, p + 3])


func _vertex(at: Vector3, n: Vector3, c: Color, uv: Vector2, bone: int, other: int, share: float) -> void:
	_v.append(at)
	_n.append(n)
	_c.append(c)
	_u.append(uv)
	_p.append(Vector2(_pat, ZONE[bone] * 2.0 + clampf(at.y, 0.0, 1.95)))
	_b.append_array([bone, other, 0, 0])
	_w.append_array([1.0 - share, share, 0.0, 0.0])


static func _with(rings: Array, c: Color) -> Array:
	return rings.map(func(r: Array) -> Array: return r + [c])


func _dark(c: Color) -> Color:
	return Color(c.r * (1.0 if _far else 0.6), c.g * 0.6, c.b * 0.6, c.a)


func _sleeve(x: float, arm: int, pad: float, long: bool, c: Color, cuff: Color) -> void:
	var g := pad
	var rings := [
		[Vector3(x * 0.136, 1.474, 0.006), 0.012, 0.03, B.CHEST, arm, 0.15, c], [Vector3(x * 0.158, 1.460, 0.004), 0.030 + g * 0.5, 0.047 + g * 0.5, B.CHEST, arm, 0.35, c],
		[Vector3(x * 0.178, 1.436, 0.001), 0.042 + g * 0.8, 0.056 + g * 0.8, arm, B.CHEST, 0.4, c], [Vector3(x * 0.191, 1.400, 0), 0.049 + g * 0.9, 0.060 + g * 0.9, arm, B.CHEST, 0.12, c],
		[Vector3(x * 0.198, 1.340, 0), 0.052 + g, 0.060 + g, arm, arm, 0.0, c], [Vector3(x * 0.2, 1.270, 0), 0.051 + g, 0.057 + g, arm, arm, 0.0, c]]
	if long:
		rings.append_array([[Vector3(x * 0.2, 1.2, 0), 0.049 + g, 0.053 + g, arm, arm + 1, 0.15, c],
			[Vector3(x * 0.2, 1.14, 0), 0.047 + g, 0.051 + g, arm, arm + 1, 0.5, c], [Vector3(x * 0.2, 1.08, 0), 0.046 + g, 0.05 + g, arm + 1, arm, 0.15, c],
			[Vector3(x * 0.204, 0.93, 0), 0.040 + g, 0.043 + g, arm + 1, arm + 1, 0.0, c], [Vector3(x * 0.204, 0.895, 0), 0.041 + g, 0.044 + g, arm + 1, arm + 1, 0.0, cuff],
			[Vector3(x * 0.204, 0.9, 0), 0.026, 0.032, arm + 1, arm + 2, 0.5, cuff]])
	else:
		rings.append_array([[Vector3(x * 0.2, 1.235, 0), 0.056 + g, 0.060 + g, arm, arm, 0.0, c], [Vector3(x * 0.2, 1.24, 0), 0.038, 0.042, arm, arm, 0.0, cuff]])
	_tube(rings)


func _build(o: Dictionary) -> void:
	var k := float(o.get("bulk", 1.0))
	_belly = float(o.get("belly", 1.0))
	_broad = float(o.get("chest", 1.0))
	_hips = float(o.get("hips", 1.0))
	var skin := Color(o.skin, 0.0)
	var hair := Color(o.hair, 0.7)
	var parts: Dictionary = o.get("parts", {})
	if parts.is_empty():               # the one for far away
		parts = {"base": ["tee", o.under, 0, false], "outer": ["jacket", o.top, 0, false], "legs": ["pants", o.pants, 0, false], "feet": ["shoe", o.shoes, 0, false]}
	var top := Color(o.top, 1.0)
	# What is worn on the trunk, from the skin out: [cut, color, pattern, open].
	var on: Array = []
	for slot: String in ["base", "mid", "armor", "outer"]:
		if parts.has(slot) and CUTS.has(parts[slot][0]) and parts[slot][0] != "carrier":
			on.append([CUTS[parts[slot][0]], Color(parts[slot][1], 0.12 if int(parts[slot][2]) == 9 or parts[slot][0] in ["shell", "puffer"] else 1.0), int(parts[slot][2]), bool(parts[slot][3]), parts[slot][0]])
	var seat := Color(parts.legs[1], 1.0) if parts.has("legs") else skin
	_tube(_with([[Vector3(0, 0.85, 0), 0.05 * k, 0.05 * k, B.HIPS, B.HIPS, 0.0], [Vector3(0, 0.87, 0), 0.146 * k, 0.100 * k, B.HIPS, B.HIPS, 0.0], [Vector3(0, 1.0, 0), 0.154 * k, 0.104 * k, B.HIPS, B.SPINE, 0.2]], seat) + _with(_trunk(k, -0.016, 1.0, false).slice(1), skin))
	if not on.is_empty():
		var t: Array = on[-1]
		var cut: Dictionary = t[0]
		if float(cut.pad) < 0.004:         # nothing over it: it hangs outside of the pants
			cut = cut.merged({"pad": 0.004}, true)
		var c: Color = t[1]
		var rings := _trunk(k, float(cut.pad), float(cut.hem), bool(cut.get("rolls", false)))
		_pat = t[2]
		var skirt := float(cut.hem) < 0.86
		var body := _with(rings, c)
		if bool(cut.get("band", false)):
			body = _with([[Vector3(0, float(cut.hem) + 0.045, 0), 0.172 * k * _hips + float(cut.pad), 0.122 * k * lerpf(1.0, _belly, 0.5) + float(cut.pad), B.HIPS, B.SPINE, 0.4]], _dark(c)) + body.slice(1)
			body.push_front(_with([[Vector3(0, float(cut.hem), 0), 0.176 * k * _hips + float(cut.pad), 0.126 * k * lerpf(1.0, _belly, 0.4) + float(cut.pad), B.HIPS, -1, 0.35]], _dark(c))[0])
		var inside := _with([[rings[0][0] + Vector3(0, 0.03 if skirt else 0.0, 0), float(rings[0][1]) - 0.03, float(rings[0][2]) - 0.03, B.HIPS, rings[0][4], rings[0][5]]], _dark(c))
		var collar := float(cut.get("collar", 0.0))
		var neck := [[Vector3(0, 1.514, 0.012), 0.074, 0.073, B.CHEST, B.NECK, 0.4, _dark(c)], [Vector3(0, 1.500, 0.012), 0.060, 0.061, B.CHEST, B.NECK, 0.4, _dark(c)]]
		if collar > 0.0:
			neck = [[Vector3(0, 1.528 + collar * 0.5, 0.014), 0.070 + collar, 0.070 + collar, B.NECK, B.CHEST, 0.5, c], [Vector3(0, 1.510, 0.012), 0.058, 0.060, B.CHEST, B.NECK, 0.4, _dark(c)]]
		_tube(inside + body + neck)
		if on.size() > 1 and (bool(t[3]) or bool(cut.get("vee", false))):
			_pat = on[-2][2]
			_front(rings, on[-2][1], bool(cut.get("vee", false)), 0.88)
			if skirt and not bool(cut.get("vee", false)):      # what is under it ends at the belt
				_pat = 0
				_front(rings, seat, false, 0.0, 0.88)
		if not _far:
			_sewn(String(t[4]), rings, c, bool(t[3]))
		if bool(cut.get("hood", false)):
			_pat = 0
			_tube(_with([[Vector3(0, 1.40, 0.10), 0.03, 0.012, B.CHEST, B.CHEST, 0.0], [Vector3(0, 1.45, 0.095), 0.088, 0.038, B.CHEST, B.CHEST, 0.0],
				[Vector3(0, 1.51, 0.080), 0.098, 0.044, B.CHEST, B.NECK, 0.3], [Vector3(0, 1.545, 0.066), 0.080, 0.030, B.CHEST, B.NECK, 0.4], [Vector3(0, 1.55, 0.062), 0.03, 0.006, B.CHEST, B.NECK, 0.4]], _dark(c).lerp(c, 0.6)))
	var worn: Array = o.get("worn", [])      # models too: src/view/gear.gd
	if parts.get("armor", ["", 0])[0] == "carrier" and not "carrier" in worn:
		var c := Color(parts.armor[1], 0.6)
		var g := float(CUTS.carrier.pad)
		_pat = 0
		_tube(_with([[Vector3(0, 1.05, 0), 0.12, 0.09, B.SPINE, B.CHEST, 0.3], [Vector3(0, 1.05, 0), 0.155 * k + g * 0.6, 0.116 * k + g, B.SPINE, B.CHEST, 0.3], [Vector3(0, 1.2, -0.003), 0.168 * k + g * 0.5, 0.122 * k + g, B.CHEST, B.SPINE, 0.3],
			[Vector3(0, 1.36, -0.003), 0.150 + g * 0.3, 0.120 * lerpf(k, 1.0, 0.5) + g, B.CHEST, B.CHEST, 0.0], [Vector3(0, 1.45, 0.003), 0.110, 0.100 + g * 0.6, B.CHEST, B.CHEST, 0.0], [Vector3(0, 1.45, 0.003), 0.07, 0.06, B.CHEST, B.CHEST, 0.0]], c))
		for x: float in [-0.085, 0.0, 0.085]:                       # pouches
			_tube(_with([[Vector3(x, 1.07, -0.118 * k - g), 0.004, 0.004, B.SPINE, B.CHEST, 0.4], [Vector3(x, 1.075, -0.118 * k - g), 0.036, 0.026, B.SPINE, B.CHEST, 0.4], [Vector3(x, 1.19, -0.122 * k - g), 0.036, 0.024, B.SPINE, B.CHEST, 0.6], [Vector3(x, 1.195, -0.122 * k - g), 0.004, 0.004, B.SPINE, B.CHEST, 0.6]], _dark(c)), 6)
	_pat = 0
	_tube([[Vector3(0, 1.485, 0.012), 0.069, 0.067, B.NECK, B.CHEST, 0.5, skin], [Vector3(0, 1.518, 0.011), 0.061, 0.062, B.NECK, B.CHEST, 0.3, skin], [Vector3(0, 1.552, 0.008), 0.054, 0.057, B.NECK, B.HEAD, 0.2, skin],
		[Vector3(0, 1.62, 0.005), 0.054, 0.057, B.HEAD, B.NECK, 0.3, skin]])
	var rings: Array = []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		var r := cos(a)
		var jaw := 1.0 - 0.2 * maxf(-sin(a), 0.0)
		rings.append([Vector3(0, 1.682 + sin(a) * 0.118, -0.004 * (1.0 - r)), maxf(0.079 * r * jaw, 0.002), maxf(0.098 * r * jaw, 0.002), B.HEAD, B.HEAD, 0.0, skin])
	_tube(rings)
	var hat := String(o.get("hat", ""))
	var hung: Array = o.get("hung", [])      # models: src/view/head_mesh.gd
	_pat = int(parts.head[2]) if parts.has("head") else 0
	if not bool(o.get("bald", false)) and not bool(o.get("hair_made", false)):  # under a helmet or a hood
		_hair(String(o.get("cut", "short")), skin, hair, hat if not hat in hung else "hung", Color(o.get("hat_color", _dark(top)), 1.0 if hat != "hard" else 0.0))
	_pat = 0
	if parts.has("eyes") and not String(parts.eyes[0]) in hung:
		_glasses(Color(parts.eyes[1], 0.0), parts.eyes[0] == "dark")
	if parts.has("extra") and not String(parts.extra[0]) in worn:
		_neckwear(String(parts.extra[0]), Color(parts.extra[1], 1.0), int(parts.extra[2]))
	var hands := Color(parts.hands[1], 0.3) if parts.has("hands") else skin
	var legs: Array = parts.get("legs", ["", skin, 0, false])
	var pants := Color(legs[1], 1.0) if legs[0] != "" else skin
	for side: float in [-1.0, 1.0]:
		var arm := B.ARM_L if side < 0.0 else B.ARM_R
		var leg := B.THIGH_L if side < 0.0 else B.THIGH_R
		var x := side
		# Sleeves: from the top down until one is long.
		var bare := true
		for i in range(on.size() - 1, -1, -1):
			var kind := int(on[i][0].sleeve)
			if kind > 0:
				_pat = on[i][2]
				_sleeve(x, arm, float(on[i][0].pad), kind == 2, on[i][1], _dark(on[i][1]))
			if kind == 2:
				bare = false
				break
		_pat = 0
		if bare:
			_sleeve(x, arm, -0.012, true, skin, skin)
			if bool(o.get("ink", false)):      # tattoos: bands and a patch, no two arms the same
				var blue := Color(skin.r * 0.30, skin.g * 0.36, skin.b * 0.55, 0.0)
				var r := int(o.get("seed", 0)) * 2 + int(side > 0.0)
				for i in 2 + r % 3:
					var y := 1.17 - i * 0.075 - 0.01 * (r / 3 % 3)
					var w := lerpf(0.0385, 0.0305, clampf((1.2 - y) / 0.3, 0.0, 1.0))
					_tube([[Vector3(x * 0.2, y, 0), w, w + 0.004, arm if y > 1.14 else arm + 1, arm + 1 if y > 1.14 else arm, 0.15, blue], [Vector3(x * 0.2, y - 0.018 - 0.012 * (r / 7 % 3), 0), w - 0.001, w + 0.003, arm if y > 1.14 else arm + 1, arm + 1 if y > 1.14 else arm, 0.15, blue]])
		_hand(x, arm + 2, hands)
		_pat = int(legs[2])
		var feet: Array = parts.get("feet", ["", skin, 0, false])
		_leg(x, leg, k * lerpf(1.0, _hips, 0.8), String(legs[0]), pants, skin, {"boot": 0.236, "tall_boot": 0.366}.get(feet[0], 0.0))
		_pat = 0
		_shoe(x * 0.1, leg + 2, Color(feet[1], 0.2) if feet[0] != "" else skin, String(feet[0]), 0.90 if String(feet[0]) in worn else 1.0)
	_gather()


func _leg(x: float, leg: int, k: float, cut: String, c: Color, skin: Color, boot: float = 0.0) -> void:
	var g := 0.008 if cut == "cargo" else 0.0
	var rings := [[Vector3(x * 0.075, 0.97, 0), 0.066 * k, 0.092 * k, B.HIPS, leg, 0.2, c], [Vector3(x * 0.088, 0.88, 0), 0.084 * k, 0.098 * k, leg, B.HIPS, 0.45, c], [Vector3(x * 0.094, 0.76, 0), 0.083 * k + g, 0.092 * k + g, leg, leg, 0.0, c]]
	var shin := [[Vector3(x * 0.1, 0.49, -0.004), 0.060 + g, 0.065 + g, leg, leg + 1, 0.5], [Vector3(x * 0.1, 0.42, 0.004), 0.058 + g, 0.064 + g, leg + 1, leg, 0.15],
		[Vector3(x * 0.1, 0.3, 0.008), 0.056 + g, 0.063 + g, leg + 1, leg + 1, 0.0], [Vector3(x * 0.1, 0.1, 0.004), 0.054 + g, 0.062 + g, leg + 1, leg + 1, 0.0], [Vector3(x * 0.1, 0.07, 0.004), 0.030, 0.036, leg + 1, leg + 1, 0.0]]
	if boot > 0.0:                         # tucked in
		shin = shin.filter(func(r: Array) -> bool: return (r[0] as Vector3).y > boot + 0.02)
		shin.append_array([[Vector3(x * 0.1, boot + 0.016, 0.006), 0.059 + g * 0.8, 0.066 + g * 0.8, leg + 1, leg + 1, 0.0], [Vector3(x * 0.1, boot - 0.012, 0.006), 0.050, 0.056, leg + 1, leg + 1, 0.0], [Vector3(x * 0.1, boot - 0.05, 0.006), 0.03, 0.036, leg + 1, leg + 1, 0.0]])
	if cut == "shorts" or cut == "":
		if cut == "shorts":
			rings.append_array([[Vector3(x * 0.098, 0.55, 0), 0.078, 0.082, leg, leg + 1, 0.15, c], [Vector3(x * 0.098, 0.556, 0), 0.05, 0.054, leg, leg + 1, 0.15, _dark(c)]])
			_tube(rings)
			rings = [[Vector3(x * 0.097, 0.62, 0), 0.05, 0.054, leg, leg + 1, 0.1, skin]]
		_pat = 0
		for r: Array in shin:
			rings.append([r[0], float(r[1]) * 0.8, float(r[2]) * 0.82, r[3], r[4], r[5], skin])
		_tube(rings)
		return
	rings.append([Vector3(x * 0.098, 0.56, 0), 0.064 + g, 0.068 + g, leg, leg + 1, 0.15, c])
	var striped := _pat == 2             # on pants they run down the side
	if striped:
		_pat = 0
	_tube(rings + _with(shin, c))
	if striped:
		_piping((rings + shin).slice(1, -1), signf(x), Color(0.55, 0.54, 0.51, 0.8) if c.get_luminance() < 0.3 else Color(0.02, 0.02, 0.03, 0.8))
	if cut == "cargo":
		_tube(_with([[Vector3(x * 0.172, 0.60, 0.0), 0.006, 0.02, leg, leg, 0.0], [Vector3(x * 0.176, 0.605, 0.0), 0.022, 0.056, leg, leg, 0.0], [Vector3(x * 0.178, 0.73, 0.0), 0.020, 0.056, leg, leg, 0.0], [Vector3(x * 0.176, 0.735, 0.0), 0.006, 0.02, leg, leg, 0.0]], _dark(c).lerp(c, 0.5)), 6)


## Two stripes down the outside of a leg.
func _piping(rings: Array, side: float, c: Color) -> void:
	for z: float in [-0.011, 0.011]:
		var base := _v.size()
		for r: Array in rings:
			for w: float in [-0.007, 0.007]:
				var out := float(r[1]) * sqrt(1.0 - pow((z + w) / float(r[2]), 2.0)) + 0.0025
				_vertex((r[0] as Vector3) + Vector3(side * out, 0.0, z + w), Vector3(side, 0, 0), c, Vector2(w, (r[0] as Vector3).y), r[3], r[4], r[5])
		for k in rings.size() - 1:
			var p := base + k * 2
			_i.append_array([p, p + 1, p + 2, p + 1, p + 3, p + 2] if side < 0.0 else [p, p + 2, p + 1, p + 1, p + 2, p + 3])


## In front of the eyes. The mosaic leaves out what dark ones cover (person.gd).
func _glasses(c: Color, dark: bool) -> void:
	var tall := 0.017 if dark else 0.005
	for y: float in ([0.0] if dark else [-0.016, 0.016]):
		for x: float in [-0.034, 0.034]:
			_tube(_with([[Vector3(x, 1.702 + y - tall, -0.092), 0.004, 0.004, B.HEAD, B.HEAD, 0.0], [Vector3(x, 1.702 + y - tall, -0.092), 0.029, 0.013, B.HEAD, B.HEAD, 0.0],
				[Vector3(x, 1.702 + y + tall, -0.092), 0.030, 0.013, B.HEAD, B.HEAD, 0.0], [Vector3(x, 1.702 + y + tall, -0.092), 0.004, 0.004, B.HEAD, B.HEAD, 0.0]], c), 6)
	# The bridge, and an arm along each temple to the ear.
	for bar: Array in [[0.0, -0.096, 0.008, 0.002], [-0.0745, -0.045, 0.0022, 0.046], [0.0745, -0.045, 0.0022, 0.046]]:
		var at := Vector3(bar[0], 1.706, bar[1])
		_tube(_with([[at, 0.0005, 0.0005, B.HEAD, B.HEAD, 0.0], [at, bar[2], bar[3], B.HEAD, B.HEAD, 0.0], [at + Vector3.UP * 0.006, bar[2], bar[3], B.HEAD, B.HEAD, 0.0], [at + Vector3.UP * 0.006, 0.0005, 0.0005, B.HEAD, B.HEAD, 0.0]], c), 6)


func _neckwear(shape: String, c: Color, pat: int) -> void:
	if shape == "scarf":
		_pat = pat
		_tube(_with([[Vector3(0, 1.478, 0.006), 0.075, 0.075, B.CHEST, B.NECK, 0.5], [Vector3(0, 1.482, 0.004), 0.098, 0.100, B.CHEST, B.NECK, 0.5], [Vector3(0, 1.53, 0.004), 0.100, 0.102, B.NECK, B.CHEST, 0.4],
			[Vector3(0, 1.565, 0.006), 0.084, 0.088, B.NECK, B.CHEST, 0.3], [Vector3(0, 1.555, 0.006), 0.05, 0.055, B.NECK, B.CHEST, 0.3]], c))
		_tube(_with([[Vector3(0.05, 1.24, -0.150), 0.01, 0.004, B.CHEST, B.CHEST, 0.0], [Vector3(0.05, 1.245, -0.150), 0.036, 0.010, B.CHEST, B.CHEST, 0.0], [Vector3(0.045, 1.47, -0.112), 0.034, 0.014, B.CHEST, B.CHEST, 0.0], [Vector3(0.04, 1.52, -0.09), 0.02, 0.01, B.CHEST, B.NECK, 0.4]], c), 6)
		_pat = 0
	elif shape == "chain":
		_tube(_with([[Vector3(0, 1.500, 0.004), 0.084, 0.088, B.CHEST, B.NECK, 0.4], [Vector3(0, 1.510, 0.006), 0.084, 0.086, B.CHEST, B.NECK, 0.4]], Color(c.r * 1.6, c.g * 1.5, c.b, 0.0)))


## A cap of hair over the back and top, open at the front, where the mosaic is, and what the cut adds to it.
func _hair(cut: String, skin: Color, hair: Color, hat: String, hat_color: Color) -> void:
	var h := B.HEAD
	var tight := hat != ""
	if cut == "bald" and not tight:
		return
	var c := hat_color if hat == "beanie" else (skin if cut == "bald" else hair)
	var low := 1.655 if hat != "beanie" else 1.705
	var grow: float = 1.05 if tight else {"buzz": 0.955, "crop": 1.0, "curly": 1.09, "afro": 1.0, "receding": 0.965, "mohawk": 0.95, "locs": 1.05}.get(cut, 1.0)
	var neck := skin if cut in ["bald", "bun", "pony"] else hair
	var up := 1.0 if tight or cut != "receding" else 0.0
	_tube([[Vector3(0, low - 0.045, 0.040), 0.066, 0.055, h, h, 0.0, neck], [Vector3(0, low + 0.02, 0.026), 0.084 * grow, 0.082 * grow, h, h, 0.0, c],
		[Vector3(0, 1.735, 0.008 + 0.012 * (1.0 - up)), 0.086 * grow, 0.102 * grow, h, h, 0.0, c], [Vector3(0, 1.775, 0.004 + 0.018 * (1.0 - up)), 0.078 * grow * lerpf(0.98, 1.0, up), 0.096 * grow * lerpf(0.86, 1.0, up), h, h, 0.0, c if up > 0.0 else skin],
		[Vector3(0, 1.808, 0.004), 0.052 * grow, 0.066 * grow, h, h, 0.0, c if up > 0.0 else skin], [Vector3(0, 1.82, 0.006), 0.004, 0.004, h, h, 0.0, c if up > 0.0 else skin]])
	if not _far:
		_cut(cut, hair, tight)
	if hat in ["bucket", "brim", "hard"]:
		var wide: float = {"bucket": 0.032, "brim": 0.062, "hard": 0.014}[hat]
		var high: float = {"bucket": 0.0, "brim": 0.018, "hard": 0.012}[hat]
		var flat := 0.030 if hat == "bucket" else 0.004
		_tube(_with([[Vector3(0, 1.744 - flat, 0.0), 0.088 + wide, 0.106 + wide, B.HEAD, B.HEAD, 0.0], [Vector3(0, 1.748, 0.004), 0.093, 0.111, B.HEAD, B.HEAD, 0.0], [Vector3(0, 1.80 + high, 0.004), 0.084, 0.101, B.HEAD, B.HEAD, 0.0],
			[Vector3(0, 1.838 + high, 0.004), 0.062 if hat != "hard" else 0.05, 0.078 if hat != "hard" else 0.066, B.HEAD, B.HEAD, 0.0], [Vector3(0, 1.842 + high, 0.004), 0.004, 0.004, B.HEAD, B.HEAD, 0.0]], hat_color))
		_tube(_with([[Vector3(0, 1.742 - flat, 0.0), 0.08, 0.098, B.HEAD, B.HEAD, 0.0], [Vector3(0, 1.744 - flat, 0.0), 0.088 + wide, 0.106 + wide, B.HEAD, B.HEAD, 0.0]], _dark(hat_color)))
	if hat == "cap":
		_tube([[Vector3(0, 1.738, 0.004), 0.092, 0.110, B.HEAD, B.HEAD, 0.0, hat_color], [Vector3(0, 1.79, 0.004), 0.084, 0.102, B.HEAD, B.HEAD, 0.0, hat_color],
			[Vector3(0, 1.832, 0.004), 0.05, 0.062, B.HEAD, B.HEAD, 0.0, hat_color], [Vector3(0, 1.84, 0.004), 0.004, 0.004, B.HEAD, B.HEAD, 0.0, hat_color]])
		_tube([[Vector3(0, 1.735, -0.10), 0.075, 0.075, B.HEAD, B.HEAD, 0.0, hat_color], [Vector3(0, 1.745, -0.10), 0.075, 0.078, B.HEAD, B.HEAD, 0.0, hat_color],
			[Vector3(0, 1.75, -0.09), 0.004, 0.004, B.HEAD, B.HEAD, 0.0, hat_color]])


## What hangs, stands or is tied. tight: under a hat, where only what hangs below it shows.
func _cut(cut: String, c: Color, tight: bool) -> void:
	var h := B.HEAD
	var n := B.NECK
	match cut:
		"short":
			if not tight:              # a bit of a wave in front
				_tube(_with([[Vector3(0.012, 1.792, -0.058), 0.052, 0.030, h, h, 0.0], [Vector3(0.010, 1.818, -0.040), 0.050, 0.040, h, h, 0.0], [Vector3(0.0, 1.834, -0.014), 0.034, 0.036, h, h, 0.0], [Vector3(0.0, 1.838, -0.010), 0.004, 0.004, h, h, 0.0]], c), 8)
		"curly":
			if not tight:
				for k in 13:
					var a := TAU * k / 13.0 * 2.0
					var up := 0.5 + 0.5 * k / 13.0
					var at := Vector3(sin(a) * 0.076 * sqrt(maxf(1.15 - up * up, 0.02)), 1.742 + up * 0.085, 0.014 + cos(a) * 0.088 * sqrt(maxf(1.15 - up * up, 0.02)))
					_ball(at, 0.030 + 0.006 * (k % 3), c)
		"afro":
			if not tight:
				_tube(_with([[Vector3(0, 1.655, 0.050), 0.055, 0.045, h, h, 0.0], [Vector3(0, 1.690, 0.036), 0.104, 0.092, h, h, 0.0], [Vector3(0, 1.745, 0.022), 0.128, 0.128, h, h, 0.0], [Vector3(0, 1.805, 0.014), 0.126, 0.134, h, h, 0.0],
					[Vector3(0, 1.862, 0.012), 0.092, 0.100, h, h, 0.0], [Vector3(0, 1.892, 0.012), 0.045, 0.050, h, h, 0.0], [Vector3(0, 1.899, 0.012), 0.004, 0.004, h, h, 0.0]], c))
			else:
				for x: float in [-1.0, 1.0]:
					_ball(Vector3(x * 0.080, 1.690, 0.030), 0.045, c)
				_ball(Vector3(0, 1.680, 0.088), 0.055, c)
		"long":
			_tube(_with([[Vector3(0, 1.375, 0.112), 0.050, 0.010, B.CHEST, n, 0.2], [Vector3(0, 1.400, 0.116), 0.082, 0.020, B.CHEST, n, 0.3], [Vector3(0, 1.500, 0.094), 0.094, 0.032, n, B.CHEST, 0.5], [Vector3(0, 1.600, 0.070), 0.096, 0.044, h, n, 0.3],
				[Vector3(0, 1.690, 0.046), 0.093, 0.064, h, h, 0.0], [Vector3(0, 1.740, 0.040), 0.086, 0.066, h, h, 0.0], [Vector3(0, 1.745, 0.040), 0.02, 0.02, h, h, 0.0]], c))
		"bob":
			_tube(_with([[Vector3(0, 1.590, 0.040), 0.060, 0.050, h, n, 0.2], [Vector3(0, 1.588, 0.036), 0.100, 0.082, h, n, 0.2], [Vector3(0, 1.640, 0.034), 0.105, 0.086, h, h, 0.0], [Vector3(0, 1.710, 0.026), 0.097, 0.088, h, h, 0.0], [Vector3(0, 1.750, 0.022), 0.086, 0.086, h, h, 0.0], [Vector3(0, 1.752, 0.022), 0.02, 0.02, h, h, 0.0]], c))
		"pony":
			_ball(Vector3(0, 1.742 if not tight else 1.690, 0.112), 0.026, _dark(c))
			_tube(_with([[Vector3(0, 1.470, 0.150), 0.004, 0.004, h, n, 0.5], [Vector3(0, 1.500, 0.152), 0.020, 0.016, h, n, 0.5], [Vector3(0, 1.590, 0.150), 0.032, 0.024, h, n, 0.3], [Vector3(0, 1.690, 0.140), 0.027, 0.022, h, h, 0.0], [Vector3(0, 1.735, 0.122), 0.016, 0.014, h, h, 0.0]], c), 8)
		"bun":
			if not tight:
				_ball(Vector3(0, 1.812, 0.072), 0.042, c)
				_ball(Vector3(0, 1.790, 0.056), 0.030, _dark(c))
		"mohawk":
			if not tight:
				for k in 7:
					var a := -0.55 + k * 0.42
					_tube(_with([[Vector3(0, 1.735 + 0.068 * cos(a), 0.004 + 0.096 * sin(a)), 0.013, 0.030, h, h, 0.0], [Vector3(0, 1.735 + 0.150 * cos(a) + 0.002, 0.004 + 0.150 * sin(a)), 0.003, 0.014, h, h, 0.0]], c), 6)
		"locs":
			for k in 11:
				var a := lerpf(-1.75, 1.75, k / 10.0)
				var at := Vector3(sin(a) * 0.092, 0.0, 0.018 + cos(a) * 0.086)
				var end := 1.44 + 0.03 * (k * 7 % 4)
				_tube(_with([[Vector3(at.x * 1.02, end, at.z + 0.030), 0.006, 0.006, n, B.CHEST, 0.4], [Vector3(at.x * 1.05, 1.560, at.z + 0.022), 0.015, 0.015, h, n, 0.4], [Vector3(at.x * 1.04, 1.680, at.z + 0.004), 0.016, 0.016, h, h, 0.0], [Vector3(at.x * 0.90, 1.752, at.z - 0.004), 0.012, 0.012, h, h, 0.0]], c), 5)
		"receding":
			for x: float in [-1.0, 1.0]:   # what is left, over the ears
				_ball(Vector3(x * 0.074, 1.715, 0.020), 0.030, c)


func _ball(at: Vector3, r: float, c: Color) -> void:
	_tube(_with([[at + Vector3(0, -r, 0), 0.003, 0.003, B.HEAD, B.HEAD, 0.0], [at + Vector3(0, -r * 0.6, 0), r * 0.8, r * 0.8, B.HEAD, B.HEAD, 0.0], [at, r, r, B.HEAD, B.HEAD, 0.0], [at + Vector3(0, r * 0.6, 0), r * 0.8, r * 0.8, B.HEAD, B.HEAD, 0.0], [at + Vector3(0, r, 0), 0.003, 0.003, B.HEAD, B.HEAD, 0.0]], c), 7)


## k: a bit smaller than the model over it.
func _shoe(x: float, bone: int, c: Color, cut: String = "shoe", k: float = 1.0) -> void:
	var sole := Color(0.02, 0.02, 0.02, 0.0) if cut != "sneaker" else Color(0.5, 0.5, 0.48, 0.0)
	_tube([[Vector3(x, 0.004, -0.045), 0.002, 0.002, bone, bone, 0.0, sole], [Vector3(x, 0.004, -0.045), 0.046 * k, 0.132 * k, bone, bone, 0.0, sole],
		[Vector3(x, 0.028, -0.045), 0.048 * k, 0.136 * k, bone, bone, 0.0, sole], [Vector3(x, 0.03, -0.043), 0.045 * k, 0.130 * k, bone, bone, 0.0, c],
		[Vector3(x, 0.062 * k, -0.03 * k), 0.042 * k, 0.108 * k, bone, bone, 0.0, c], [Vector3(x, 0.088 * k, 0.005), 0.038 * k, 0.066 * k, bone, bone, 0.0, c],
		[Vector3(x, 0.125, 0.012), 0.036 * k, 0.048 * k, bone, bone, 0.0, c]])
	if cut in ["boot", "tall_boot"]:
		var tall := (0.23 if cut == "boot" else 0.36) - (0.01 if k < 1.0 else 0.0)
		var g := (0.006 if cut == "boot" else 0.012) - (0.007 if k < 1.0 else 0.0)
		_tube(_with([[Vector3(x, 0.10, 0.006), 0.044 + g, 0.056 + g, bone - 1, bone, 0.4], [Vector3(x, 0.16, 0.006), 0.052 + g, 0.060 + g, bone - 1, bone, 0.1], [Vector3(x, tall, 0.007), 0.056 + g, 0.064 + g, bone - 1, bone - 1, 0.0], [Vector3(x, tall - 0.006, 0.007), 0.044, 0.05, bone - 1, bone - 1, 0.0]], c))


## Hanging down, thumb to the front. The fingers close to a fist with the blend shape FIST. From far away a mitten will do.
func _hand(x: float, bone: int, c: Color) -> void:
	var rings: Array = [[Vector3(x * 0.205, 0.91, 0), 0.024, 0.030, bone - 1, bone, 0.5, c], [Vector3(x * 0.205, 0.85, -0.004), 0.024, 0.041, bone, bone, 0.0, c],
		[Vector3(x * 0.204, 0.80, -0.005), 0.020, 0.043, bone, bone, 0.0, c]]
	if _far:
		_tube(rings + [[Vector3(x * 0.196, 0.73, -0.004), 0.016, 0.034, bone, bone, 0.0, c], [Vector3(x * 0.194, 0.715, -0.002), 0.004, 0.012, bone, bone, 0.0, c]])
		return
	_tube(rings + [[Vector3(x * 0.202, 0.785, -0.004), 0.013, 0.038, bone, bone, 0.0, c], [Vector3(x * 0.202, 0.782, -0.004), 0.002, 0.006, bone, bone, 0.0, c]])
	for i in 4:                            # from the pointing one to the little one
		var z := -0.034 + i * 0.0205
		var long_: float = [0.074, 0.083, 0.077, 0.060][i]
		var r := 0.0098 if i < 3 else 0.0086
		_finger([[Vector3(0.203, 0.798, z), r, r], [Vector3(0.200, 0.798 - long_ * 0.5, z), r * 0.95, r * 0.95], [Vector3(0.194, 0.798 - long_ * 0.93, z), r * 0.78, r * 0.78], [Vector3(0.192, 0.798 - long_, z), 0.002, 0.002]],
			[[Vector3(0.201, 0.802, z), 0.014, r], [Vector3(0.195, 0.778, z), 0.021, r * 1.06], [Vector3(0.191, 0.764, z), 0.015, r * 0.95], [Vector3(0.190, 0.758, z), 0.003, 0.003]], x, bone, c)
	_finger([[Vector3(0.202, 0.865, -0.032), 0.013, 0.015], [Vector3(0.196, 0.82, -0.055), 0.0115, 0.0125], [Vector3(0.191, 0.782, -0.063), 0.009, 0.0095], [Vector3(0.190, 0.772, -0.064), 0.002, 0.002]],
		[[Vector3(0.202, 0.865, -0.030), 0.013, 0.015], [Vector3(0.186, 0.822, -0.042), 0.0115, 0.013], [Vector3(0.174, 0.790, -0.030), 0.0095, 0.013], [Vector3(0.173, 0.781, -0.028), 0.002, 0.003]], x, bone, c)


## rings of [middle, half as wide, half as deep], open and in a fist, as many of each.
func _finger(open: Array, fist: Array, x: float, bone: int, c: Color) -> void:
	var whole := func(r: Array) -> Array: return [Vector3((r[0] as Vector3).x * x, (r[0] as Vector3).y, (r[0] as Vector3).z), r[1], r[2], bone, bone, 0.0, c]
	_tube(open.map(whole), 5)
	var kept := [_v.size(), _i.size()]
	_tube(fist.map(whole), 5)              # only where its corners are: the rest is the open one's
	var n: int = _v.size() - int(kept[0])
	_shut.append([int(kept[0]) - n, _v.slice(kept[0]), _n.slice(kept[0])])
	for a: Variant in [_v, _n, _c, _u, _p]:
		a.resize(kept[0])
	_b.resize(int(kept[0]) * 4)
	_w.resize(int(kept[0]) * 4)
	_i.resize(kept[1])


## Skin over a stack of flat ellipses. The order of the rings gives the way out: bottom to top or top to bottom both work.
func _tube(rings: Array, sides: int = 0) -> void:
	sides = mini(sides, _sides) if sides > 0 else _sides
	var up := (rings[rings.size() - 1][0] as Vector3).y > (rings[0][0] as Vector3).y
	var base := _v.size()
	var run := 0.0
	var girth := 0.0                       # one for all rings, from the middle of the front: else checks and stripes lean where it narrows
	for ring: Array in rings:
		girth = maxf(girth, 6.0 * float(ring[1]))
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
			var other := int(ring[4])
			var share := float(ring[5])
			if other < 0:                  # each half with its own leg
				other = B.THIGH_L if out.x < 0.0 else B.THIGH_R
				share *= smoothstep(0.0, 0.35, absf(out.x))
			_vertex(mid + Vector3(out.x * float(ring[1]), 0, out.z * float(ring[2])), (Vector3(out.x / float(ring[1]), 0, out.z / float(ring[2])).normalized() * rise + Vector3.UP * tilt * (1.0 if up else -1.0)).normalized(),
				ring[6], Vector2((float(i) / sides - 0.75) * girth + 0.5, run), int(ring[3]), other, share)
	for r in rings.size() - 1:
		for i in sides:
			var p := base + r * (sides + 1) + i
			var q := p + sides + 1
			_i.append_array([p, p + 1, q, p + 1, q + 1, q] if up else [p, q, p + 1, p + 1, q, q + 1])


func _gather() -> void:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _u
	a[Mesh.ARRAY_TEX_UV2] = _p
	if _far:
		var c := PackedFloat32Array()
		for i in _v.size():
			c.append_array([float(_b[i * 4]), float(_b[i * 4 + 1]), _w[i * 4 + 1], 0.0])
		a[Mesh.ARRAY_CUSTOM0] = c
		a[Mesh.ARRAY_TEX_UV] = null
		a[Mesh.ARRAY_TEX_UV2] = null
	else:
		a[Mesh.ARRAY_BONES] = _b
		a[Mesh.ARRAY_WEIGHTS] = _w
	a[Mesh.ARRAY_INDEX] = _i
	_arrays = a
	if not _shut.is_empty():
		var v := _v.duplicate()
		var n := _n.duplicate()
		for s: Array in _shut:
			for i in (s[1] as PackedVector3Array).size():
				v[int(s[0]) + i] = s[1][i]
				n[int(s[0]) + i] = s[2][i]
		var to: Array = []
		to.resize(Mesh.ARRAY_MAX)
		to[Mesh.ARRAY_VERTEX] = v
		to[Mesh.ARRAY_NORMAL] = n
		_shapes.append(to)


## Main thread.
func done() -> ArrayMesh:
	var m := ArrayMesh.new()
	if not _shapes.is_empty():
		m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		m.add_blend_shape(FIST)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays, _shapes, {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if _far else 0)
	m.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 3.2, 2.4))
	return m
