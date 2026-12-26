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
const SIDES := 12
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
	return b._build(o)


## o: src/clothing/outfit.gd look().
static func build(o: Dictionary) -> ArrayMesh:
	return new()._build(o)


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
		[Vector3(x * 0.140, 1.468, 0.005), 0.012, 0.03, B.CHEST, arm, 0.2, c], [Vector3(x * 0.160, 1.456, 0.003), 0.034 + g * 0.5, 0.052 + g * 0.5, B.CHEST, arm, 0.4, c],
		[Vector3(x * 0.181, 1.426, 0), 0.049 + g, 0.063 + g, arm, B.CHEST, 0.35, c], [Vector3(x * 0.198, 1.38, 0), 0.058 + g, 0.066 + g, arm, arm, 0.0, c]]
	if long:
		rings.append_array([[Vector3(x * 0.2, 1.2, 0), 0.049 + g, 0.053 + g, arm, arm + 1, 0.15, c],
			[Vector3(x * 0.2, 1.14, 0), 0.047 + g, 0.051 + g, arm, arm + 1, 0.5, c], [Vector3(x * 0.2, 1.08, 0), 0.046 + g, 0.05 + g, arm + 1, arm, 0.15, c],
			[Vector3(x * 0.204, 0.93, 0), 0.040 + g, 0.043 + g, arm + 1, arm + 1, 0.0, c], [Vector3(x * 0.204, 0.895, 0), 0.041 + g, 0.044 + g, arm + 1, arm + 1, 0.0, cuff],
			[Vector3(x * 0.204, 0.9, 0), 0.026, 0.032, arm + 1, arm + 2, 0.5, cuff]])
	else:
		rings.append_array([[Vector3(x * 0.2, 1.235, 0), 0.056 + g, 0.060 + g, arm, arm, 0.0, c], [Vector3(x * 0.2, 1.24, 0), 0.038, 0.042, arm, arm, 0.0, cuff]])
	_tube(rings)


func _build(o: Dictionary) -> ArrayMesh:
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
			on.append([CUTS[parts[slot][0]], Color(parts[slot][1], 0.12 if int(parts[slot][2]) == 9 or parts[slot][0] in ["shell", "puffer"] else 1.0), int(parts[slot][2]), bool(parts[slot][3])])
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
		var neck := [[Vector3(0, 1.512, 0.012), 0.070, 0.070, B.CHEST, B.NECK, 0.4, _dark(c)], [Vector3(0, 1.500, 0.012), 0.056, 0.058, B.CHEST, B.NECK, 0.4, _dark(c)]]
		if collar > 0.0:
			neck = [[Vector3(0, 1.528 + collar * 0.5, 0.014), 0.070 + collar, 0.070 + collar, B.NECK, B.CHEST, 0.5, c], [Vector3(0, 1.510, 0.012), 0.058, 0.060, B.CHEST, B.NECK, 0.4, _dark(c)]]
		_tube(inside + body + neck)
		if on.size() > 1 and (bool(t[3]) or bool(cut.get("vee", false))):
			_pat = on[-2][2]
			_front(rings, on[-2][1], bool(cut.get("vee", false)), 0.88)
			if skirt and not bool(cut.get("vee", false)):      # what is under it ends at the belt
				_pat = 0
				_front(rings, seat, false, 0.0, 0.88)
		if bool(cut.get("hood", false)):
			_pat = 0
			_tube(_with([[Vector3(0, 1.40, 0.10), 0.03, 0.012, B.CHEST, B.CHEST, 0.0], [Vector3(0, 1.45, 0.095), 0.088, 0.038, B.CHEST, B.CHEST, 0.0],
				[Vector3(0, 1.51, 0.080), 0.098, 0.044, B.CHEST, B.NECK, 0.3], [Vector3(0, 1.545, 0.066), 0.080, 0.030, B.CHEST, B.NECK, 0.4], [Vector3(0, 1.55, 0.062), 0.03, 0.006, B.CHEST, B.NECK, 0.4]], _dark(c).lerp(c, 0.6)))
	if parts.get("armor", ["", 0])[0] == "carrier":
		var c := Color(parts.armor[1], 0.6)
		var g := float(CUTS.carrier.pad)
		_pat = 0
		_tube(_with([[Vector3(0, 1.05, 0), 0.12, 0.09, B.SPINE, B.CHEST, 0.3], [Vector3(0, 1.05, 0), 0.155 * k + g * 0.6, 0.116 * k + g, B.SPINE, B.CHEST, 0.3], [Vector3(0, 1.2, -0.003), 0.168 * k + g * 0.5, 0.122 * k + g, B.CHEST, B.SPINE, 0.3],
			[Vector3(0, 1.36, -0.003), 0.150 + g * 0.3, 0.120 * lerpf(k, 1.0, 0.5) + g, B.CHEST, B.CHEST, 0.0], [Vector3(0, 1.45, 0.003), 0.110, 0.100 + g * 0.6, B.CHEST, B.CHEST, 0.0], [Vector3(0, 1.45, 0.003), 0.07, 0.06, B.CHEST, B.CHEST, 0.0]], c))
		for x: float in [-0.085, 0.0, 0.085]:                       # pouches
			_tube(_with([[Vector3(x, 1.07, -0.118 * k - g), 0.004, 0.004, B.SPINE, B.CHEST, 0.4], [Vector3(x, 1.075, -0.118 * k - g), 0.036, 0.026, B.SPINE, B.CHEST, 0.4], [Vector3(x, 1.19, -0.122 * k - g), 0.036, 0.024, B.SPINE, B.CHEST, 0.6], [Vector3(x, 1.195, -0.122 * k - g), 0.004, 0.004, B.SPINE, B.CHEST, 0.6]], _dark(c)), 6)
	_pat = 0
	_tube([[Vector3(0, 1.47, 0.012), 0.052, 0.054, B.NECK, B.CHEST, 0.4, skin], [Vector3(0, 1.62, 0.005), 0.052, 0.056, B.HEAD, B.NECK, 0.3, skin]])
	var rings: Array = []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		var r := cos(a)
		var jaw := 1.0 - 0.2 * maxf(-sin(a), 0.0)
		rings.append([Vector3(0, 1.682 + sin(a) * 0.118, -0.004 * (1.0 - r)), maxf(0.079 * r * jaw, 0.002), maxf(0.098 * r * jaw, 0.002), B.HEAD, B.HEAD, 0.0, skin])
	_tube(rings)
	var hat := String(o.get("hat", ""))
	_pat = int(parts.head[2]) if parts.has("head") else 0
	if not bool(o.get("bald", false)):  # under a helmet or a hood
		_hair(String(o.get("cut", "short")), skin, hair, hat, Color(o.get("hat_color", _dark(top)), 1.0 if hat != "hard" else 0.0))
	_pat = 0
	if parts.has("eyes"):
		_glasses(Color(parts.eyes[1], 0.0), parts.eyes[0] == "dark")
	if parts.has("extra"):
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
		_leg(x, leg, k * lerpf(1.0, _hips, 0.8), String(legs[0]), pants, skin)
		_pat = 0
		var feet: Array = parts.get("feet", ["", skin, 0, false])
		_shoe(x * 0.1, leg + 2, Color(feet[1], 0.2) if feet[0] != "" else skin, String(feet[0]))
	return _commit()


func _leg(x: float, leg: int, k: float, cut: String, c: Color, skin: Color) -> void:
	var g := 0.008 if cut == "cargo" else 0.0
	var rings := [[Vector3(x * 0.075, 0.97, 0), 0.066 * k, 0.092 * k, B.HIPS, leg, 0.2, c], [Vector3(x * 0.088, 0.88, 0), 0.084 * k, 0.098 * k, leg, B.HIPS, 0.45, c], [Vector3(x * 0.094, 0.76, 0), 0.083 * k + g, 0.092 * k + g, leg, leg, 0.0, c]]
	var shin := [[Vector3(x * 0.1, 0.49, -0.004), 0.060 + g, 0.065 + g, leg, leg + 1, 0.5], [Vector3(x * 0.1, 0.42, 0.004), 0.058 + g, 0.064 + g, leg + 1, leg, 0.15],
		[Vector3(x * 0.1, 0.3, 0.008), 0.056 + g, 0.063 + g, leg + 1, leg + 1, 0.0], [Vector3(x * 0.1, 0.1, 0.004), 0.054 + g, 0.062 + g, leg + 1, leg + 1, 0.0], [Vector3(x * 0.1, 0.07, 0.004), 0.030, 0.036, leg + 1, leg + 1, 0.0]]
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
			_i.append_array([p, p + 1, p + 2, p + 1, p + 3, p + 2] if side > 0.0 else [p, p + 2, p + 1, p + 1, p + 2, p + 3])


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


func _shoe(x: float, bone: int, c: Color, cut: String = "shoe") -> void:
	var sole := Color(0.02, 0.02, 0.02, 0.0) if cut != "sneaker" else Color(0.5, 0.5, 0.48, 0.0)
	_tube([[Vector3(x, 0.0, -0.045), 0.002, 0.002, bone, bone, 0.0, sole], [Vector3(x, 0.0, -0.045), 0.046, 0.132, bone, bone, 0.0, sole],
		[Vector3(x, 0.028, -0.045), 0.048, 0.136, bone, bone, 0.0, sole], [Vector3(x, 0.03, -0.043), 0.045, 0.130, bone, bone, 0.0, c],
		[Vector3(x, 0.062, -0.03), 0.042, 0.108, bone, bone, 0.0, c], [Vector3(x, 0.088, 0.005), 0.038, 0.066, bone, bone, 0.0, c],
		[Vector3(x, 0.125, 0.012), 0.036, 0.048, bone, bone, 0.0, c]])
	if cut in ["boot", "tall_boot"]:
		var tall := 0.23 if cut == "boot" else 0.36
		var g := 0.006 if cut == "boot" else 0.012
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


func _commit() -> ArrayMesh:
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
	var m := ArrayMesh.new()
	var shapes: Array[Array] = []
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
		m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		m.add_blend_shape(FIST)
		shapes.append(to)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes, {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if _far else 0)
	m.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 3.2, 2.4))
	return m
