extends RefCounted
## Dogs: rings around a spine like in src/view/person_mesh.gd: a body, a "Head" with the neck that turns on the shoulders, a "Tail"
## that wags, a "Tongue" that shows when they pant, and four legs that swing from the hip. It looks along -z and stands 0.6 m
## at the shoulder. Which kind: ears up or hanging, tail, nose, how long, how shaggy, coat.
##
##   size [least, most], long = the back, shag = m the coat stands off in tufts
##   coat: plain, saddle (dark on top), patches, spots, mask (pale face and chest under a dark cap), points (tan brows, chest and feet)

const Kit := preload("res://src/render/kit_models.gd")
const COATS := 3                   # every kind has that many as models: tools/blender/models/animals.py, DOGS and COATS
## Where the tongue of each kind starts, from the shoulders.
const MOUTHS := [Vector3(0, 0.113, -0.410), Vector3(0, 0.112, -0.420), Vector3(0, 0.112, -0.402), Vector3(0, 0.109, -0.400), Vector3(0, 0.109, -0.394), Vector3(0, 0.111, -0.347), Vector3(0, 0.112, -0.405), Vector3(0, 0.114, -0.418), Vector3(0, 0.121, -0.403), Vector3(0, 0.114, -0.407), Vector3(0, 0.107, -0.393), Vector3(0, 0.112, -0.408), Vector3(0, 0.112, -0.398)]
const SIDES := 12
const FINE := 3                    # rings drawn between two of those below
const KINDS := [
	{"name": "shepherd", "size": [0.85, 1.0], "ears": "up", "tail": "low", "nose": 1.0, "leg": 1.0, "deep": 1.0, "coat": "saddle"},
	{"name": "hound", "size": [0.7, 0.9], "ears": "down", "tail": "up", "nose": 1.05, "leg": 1.05, "deep": 0.94, "coat": "patches"},
	{"name": "retriever", "size": [0.8, 0.95], "ears": "down", "tail": "flag", "nose": 0.9, "leg": 0.95, "deep": 1.08, "coat": "plain", "shag": 0.004},
	{"name": "terrier", "size": [0.5, 0.65], "ears": "half", "tail": "up", "nose": 0.8, "leg": 0.8, "deep": 1.0, "coat": "patches", "shag": 0.004},
	{"name": "stubby", "size": [0.55, 0.7], "ears": "up", "tail": "none", "nose": 0.75, "leg": 0.55, "deep": 1.12, "coat": "mask", "long": 1.08},
	{"name": "bulldog", "size": [0.6, 0.75], "ears": "half", "tail": "none", "nose": 0.4, "leg": 0.72, "deep": 1.25, "coat": "plain"},
	{"name": "sled", "size": [0.8, 0.98], "ears": "up", "tail": "curl", "nose": 0.92, "leg": 0.98, "deep": 1.1, "coat": "mask", "shag": 0.005},
	{"name": "sausage", "size": [0.55, 0.65], "ears": "down", "tail": "low", "nose": 1.1, "leg": 0.42, "deep": 0.92, "coat": "points", "long": 1.22},
	{"name": "racer", "size": [0.9, 1.05], "ears": "half", "tail": "low", "nose": 1.2, "leg": 1.14, "deep": 0.84, "coat": "plain"},
	{"name": "spotted", "size": [0.8, 0.95], "ears": "down", "tail": "low", "nose": 1.0, "leg": 1.05, "deep": 0.96, "coat": "spots"},
	{"name": "mop", "size": [0.5, 0.7], "ears": "down", "tail": "flag", "nose": 0.7, "leg": 0.74, "deep": 1.2, "coat": "patches", "shag": 0.016},
	{"name": "curly", "size": [0.5, 0.9], "ears": "down", "tail": "up", "nose": 0.95, "leg": 0.98, "deep": 1.04, "coat": "plain", "shag": 0.011},
	{"name": "guard", "size": [0.9, 1.05], "ears": "half", "tail": "none", "nose": 0.85, "leg": 0.96, "deep": 1.15, "coat": "points"}]
const PARTS := ["dog", "dog_head", "dog_tail", "dog_fore", "dog_fore_low", "dog_fore_paw", "dog_hind", "dog_hind_low", "dog_hind_paw"]
const NEAR := Vector2(3.5, 11.0)   # m from which on it is simpler, and simplest
const PALE := Color(0.50, 0.46, 0.40)
const TAN := Color(0.21, 0.105, 0.042)
const DARK := Color(0.025, 0.022, 0.02)
const COLLARS := [Color(0.4, 0.04, 0.03), Color(0.03, 0.12, 0.35), Color(0.03, 0.22, 0.10), Color(0.45, 0.20, 0.02), Color(0.10, 0.06, 0.03), Color(0.30, 0.05, 0.22)]

static var _fur: ShaderMaterial = null

var _t := SurfaceTool.new()
var _off := Vector3.ZERO           # what turns has its own middle
var _shag := 0.0
var _spots := Color(0, 0, 0, 0)    # with some alpha: a spotted coat
var _seed := 0


## legs: filled with the four hips, front left, front right, back left, back right. seed_v: collar and where the spots are.
static func build(kind: Dictionary, fur: Color, other: Color, vest: bool, legs: Array, seed_v: int = 0) -> Node3D:
	var n := KINDS.find(kind)
	if n >= 0 and Kit.count("animals", "dog") >= KINDS.size() * COATS:
		return _modeled(n, posmod(seed_v, COATS), vest, legs, seed_v)
	return new()._build(kind, fur, other, vest, legs, seed_v)


## Are the models of this one read? If not, some other thread starts on them.
static func read(kind: Dictionary, seed_v: int) -> bool:
	var n := KINDS.find(kind)
	if n < 0 or Kit.count("animals", "dog") < KINDS.size() * COATS:
		return true
	var ok := true
	for id: String in PARTS:
		ok = Kit.has("animals", id, n * COATS + posmod(seed_v, COATS)) and ok
	return Kit.has("animals", "dog_collar", n) and Kit.has("animals", "dog_tongue", 0) and ok


## The same dog out of models: the same nodes in the same places, so it moves alike.
static func _modeled(kind: int, coat: int, vest: bool, legs: Array, seed_v: int) -> Node3D:
	var k: Dictionary = KINDS[kind]
	var leg := float(k.leg)
	var deep := float(k.deep)
	var long := float(k.get("long", 1.0))
	var up := Vector3(0, 0.46 * leg - 0.46, 0)
	var look := kind * COATS + coat
	var out := Node3D.new()
	_part(out, "Body", "dog", look, Vector3.ZERO)
	if vest:
		out.add_child(Kit.node("animals", "dog_vest", kind, {}, true, NEAR, 40.0))
	var head := _part(out, "Head", "dog_head", look, Vector3(0, 0.575, -0.215 * long) + up)
	if not vest:
		head.add_child(Kit.node("animals", "dog_collar", kind, {"cloth": COLLARS[seed_v / 7 % COLLARS.size()]}, true, NEAR, 25.0, false))
	_part(head, "Tongue", "dog_tongue", 0, MOUTHS[kind], false).visible = false
	_part(out, "Tail", "dog_tail", look, Vector3(0, 0.585, 0.305 * long) + up)
	for i in 4:
		var front := i < 2
		var id := "dog_fore" if front else "dog_hind"
		var hip := Node3D.new()
		hip.position = Vector3((-0.068 if i % 2 == 0 else 0.068) * deep, 0.46 * leg, (-0.215 if front else 0.255) * long)
		_part(hip, "Leg", id, look, Vector3.ZERO)
		var joint := Vector3(0, -0.21 * leg, 0.004) if front else Vector3(0, -0.25 * leg, 0.045)
		var low := _part(hip, "Low", id + "_low", look, joint)
		_part(low, "Paw", id + "_paw", look, Vector3(0, -0.43 * leg, -0.010 if front else 0.022) - joint, false)
		out.add_child(hip)
		legs.append(hip)
	return out


static func _part(to: Node3D, name_: String, id: String, look: int, at: Vector3, shadow: bool = true) -> Node3D:
	var n := Kit.node("animals", id, look, {}, true, NEAR, 0.0, shadow)
	n.name = name_
	n.position = at
	to.add_child(n)
	return n


## How high the hips are and how far apart front and back ones are, m at size 1.
static func stance(k: Dictionary) -> Vector2:
	return Vector2(0.46 * float(k.leg), 0.47 * float(k.get("long", 1.0)))


func _build(k: Dictionary, fur: Color, other: Color, vest: bool, legs: Array, seed_v: int) -> Node3D:
	var out := Node3D.new()
	var leg := float(k.leg)
	var deep := float(k.deep)
	var long := float(k.get("long", 1.0))
	var coat := String(k.coat)
	_seed = seed_v
	var up := Vector3(0, 0.46 * leg - 0.46, 0)
	if coat == "spots":
		fur = Color(0.55, 0.53, 0.49)
		other = DARK
		_spots = Color(other, 1.0)
	elif coat == "points":
		fur = [DARK, Color(0.10, 0.045, 0.02)][seed_v % 2]
		other = TAN
	if coat == "saddle" and other.get_luminance() > fur.get_luminance():      # dark goes on top
		other = DARK
	var back: Color = other if coat == "saddle" else fur
	var spot: Color = other if coat == "patches" else fur
	var belly: Color = PALE if coat == "mask" else fur
	var chest: Color = PALE if coat == "mask" else other if coat == "points" else fur
	var muzzle: Color = PALE if coat == "mask" else other if coat == "points" else fur.lerp(DARK, 0.6) if coat == "saddle" or k.name == "bulldog" else fur
	_shag = float(k.get("shag", 0.0))
	_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	# From the rump to the chest: deep in front, tucked up behind the ribs.
	var trunk := [[Vector3(0, 0.555, 0.335), 0.01, 0.01, belly, back], [Vector3(0, 0.545, 0.315), 0.070, 0.085, belly, back], [Vector3(0, 0.540, 0.240), 0.098 * deep, 0.112 * deep, belly, back], [Vector3(0, 0.555, 0.110), 0.088 * deep, 0.092 * deep, belly if coat == "mask" else spot, back],
		[Vector3(0, 0.530, -0.040), 0.106 * deep, 0.122 * deep, belly, back], [Vector3(0, 0.515, -0.190), 0.112 * deep, 0.142 * deep, belly, back], [Vector3(0, 0.535, -0.290), 0.094 * deep, 0.120 * deep, chest, spot], [Vector3(0, 0.555, -0.345), 0.04, 0.05, chest, chest]]
	for r: Array in trunk:
		r[0] = Vector3(0, (r[0] as Vector3).y, (r[0] as Vector3).z * long) + up
	_loft(_smooth(trunk))
	if vest:
		var blue := Color(0.03, 0.05, 0.10)
		_loft([[Vector3(0, 0.535, 0.020) + up, 0.116 * deep, 0.130 * deep, blue, blue], [Vector3(0, 0.520, -0.200) + up, 0.121 * deep, 0.151 * deep, blue, blue]], true)
	out.add_child(_done("Body"))

	# Neck, up and forward, and everything on it. It turns where it comes out of the shoulders.
	var ahead := Vector3(0, 0, -0.215 * (long - 1.0))
	_off = Vector3(0, 0.575, -0.215) + up
	_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft(_smooth([[Vector3(0, 0.560, -0.190) + up, 0.074 * deep, 0.092 * deep, fur, back], [Vector3(0, 0.600, -0.240) + up, 0.075 * deep, 0.093 * deep, chest, back], [Vector3(0, 0.670, -0.310) + up, 0.066 * deep, 0.080 * deep, chest, spot], [Vector3(0, 0.755, -0.375) + up, 0.058 * deep, 0.066, chest, spot]]))
	var n := float(k.nose)
	var nose := -0.500 - 0.112 * n
	_loft(_smooth([[Vector3(0, 0.800, -0.320) + up, 0.02, 0.02, spot, spot], [Vector3(0, 0.805, -0.345) + up, 0.062, 0.060, fur, spot], [Vector3(0, 0.812, -0.415) + up, 0.072, 0.066, muzzle if coat == "mask" else fur, spot], [Vector3(0, 0.800, -0.470) + up, 0.058, 0.054, muzzle, spot], [Vector3(0, 0.780, -0.500) + up, 0.040, 0.038, muzzle, fur],
		[Vector3(0, 0.772, -0.500 - 0.095 * n) + up, 0.031, 0.030, muzzle, muzzle], [Vector3(0, 0.774, nose) + up, 0.016, 0.016, muzzle, muzzle]]))
	var shag := _shag
	var spots := _spots
	_shag = 0.0
	_spots = Color(0, 0, 0, 0)
	_loft([[Vector3(0, 0.793, nose + 0.012) + up, 0.004, 0.004, DARK, DARK], [Vector3(0, 0.793, nose + 0.008) + up, 0.016, 0.011, DARK, DARK], [Vector3(0, 0.790, nose - 0.008) + up, 0.010, 0.007, DARK, DARK]])
	_loft([[Vector3(0, 0.760, -0.478) + up, 0.034, 0.010, DARK, DARK], [Vector3(0, 0.757, -0.500 - 0.090 * n) + up, 0.029, 0.007, DARK, DARK], [Vector3(0, 0.762, nose - 0.001) + up, 0.012, 0.004, DARK, DARK]])      # lips
	for s: float in [-1.0, 1.0]:
		_loft([[Vector3(s * 0.036, 0.826, -0.466) + up, 0.009, 0.009, DARK, DARK], [Vector3(s * 0.037, 0.827, -0.477) + up, 0.004, 0.004, DARK, DARK]])
		if coat == "points" or coat == "mask":            # brows
			_loft([[Vector3(s * 0.030, 0.850, -0.440) + up, 0.012, 0.007, muzzle, muzzle], [Vector3(s * 0.030, 0.844, -0.466) + up, 0.007, 0.004, muzzle, muzzle]])
		var pink := Color(0.30, 0.13, 0.10)
		match String(k.ears):
			"up":
				_cone(Vector3(s * 0.045, 0.855, -0.385) + up, Vector3(s * 0.058, 0.965, -0.395) + up, 0.030, 0.004, back)
				_cone(Vector3(s * 0.047, 0.865, -0.402) + up, Vector3(s * 0.057, 0.942, -0.403) + up, 0.017, 0.003, pink)
			"half":
				_cone(Vector3(s * 0.050, 0.855, -0.390) + up, Vector3(s * 0.066, 0.900, -0.400) + up, 0.030, 0.012, back)
				_cone(Vector3(s * 0.066, 0.898, -0.398) + up, Vector3(s * 0.082, 0.858, -0.430) + up, 0.022, 0.006, back)
			"down":
				_shag = shag * 0.6
				_loft(_smooth([[Vector3(s * 0.056, 0.862, -0.372) + up, 0.010, 0.020, back, back], [Vector3(s * 0.074, 0.835, -0.380) + up, 0.012, 0.031, back, back], [Vector3(s * 0.082, 0.785, -0.387) + up, 0.012, 0.036, back, back], [Vector3(s * 0.082, 0.735, -0.392) + up, 0.009, 0.028, back, back], [Vector3(s * 0.080, 0.712, -0.394) + up, 0.003, 0.008, back, back]]))
				_shag = 0.0
	if not vest:                       # a collar with a tag
		var c: Color = COLLARS[seed_v / 7 % COLLARS.size()]
		var thick := shag * 0.8
		_loft([[Vector3(0, 0.676, -0.322) + up, 0.072 * deep + thick, 0.086 * deep + thick, c, c], [Vector3(0, 0.694, -0.336) + up, 0.071 * deep + thick, 0.084 * deep + thick, c, c]], true)
		var under := Vector3(0, 0.672 - 0.084 * deep - thick, -0.334) + up
		_loft([[under + Vector3(0, -0.012, 0.002), 0.012, 0.014, Color(0.55, 0.47, 0.22), Color(0.55, 0.47, 0.22)], [under + Vector3(0, -0.012, -0.002), 0.012, 0.014, Color(0.55, 0.47, 0.22), Color(0.55, 0.47, 0.22)]], true)
	var head := _done("Head")
	head.position = _off + ahead
	out.add_child(head)
	_off = Vector3(0, 0.764, -0.500 - 0.060 * n) + up
	_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color(0.42, 0.10, 0.10)
	_loft([[_off + Vector3(0, -0.002, 0.03), 0.013, 0.004, red, red], [_off + Vector3(0, -0.010, -0.052 * n - 0.004), 0.015, 0.004, red, red], [_off + Vector3(0, -0.036, -0.052 * n - 0.012), 0.014, 0.004, red, red], [_off + Vector3(0, -0.052, -0.052 * n - 0.013), 0.006, 0.003, red, red]])
	var tongue := _done("Tongue")
	tongue.position = _off - head.position + ahead
	tongue.visible = false
	head.add_child(tongue)

	_shag = shag
	_spots = spots
	_off = Vector3(0, 0.585, 0.305) + up
	_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip: Color = PALE if coat == "mask" or coat == "patches" else back
	match String(k.tail):
		"low": _tail([Vector3(0, 0.585, 0.300), Vector3(0, 0.545, 0.385), Vector3(0, 0.440, 0.435), Vector3(0, 0.330, 0.480)], [0.024, 0.030 if deep > 0.95 else 0.018, 0.026 if deep > 0.95 else 0.012, 0.005], up, back, tip)
		"up": _tail([Vector3(0, 0.590, 0.300), Vector3(0, 0.680, 0.365), Vector3(0, 0.785, 0.378), Vector3(0, 0.860, 0.345)], [0.022, 0.017, 0.013, 0.005], up, back, tip)
		"flag": _tail([Vector3(0, 0.590, 0.300), Vector3(0, 0.615, 0.405), Vector3(0, 0.655, 0.495), Vector3(0, 0.730, 0.560)], [0.024, 0.042, 0.040, 0.006], up, back, tip)
		"curl": _tail([Vector3(0, 0.590, 0.300), Vector3(0, 0.690, 0.365), Vector3(0.01, 0.765, 0.300), Vector3(0.03, 0.730, 0.215), Vector3(0.05, 0.680, 0.225)], [0.026, 0.044, 0.048, 0.036, 0.008], up, back, tip)
		_: _tail([Vector3(0, 0.590, 0.295), Vector3(0, 0.615, 0.330), Vector3(0, 0.632, 0.350)], [0.026, 0.018, 0.005], up, back, back)
	var tail := _done("Tail")
	tail.position = _off + Vector3(0, 0, 0.305 * (long - 1.0))
	out.add_child(tail)

	for i in 4:
		var front := i < 2
		var hip := Node3D.new()
		hip.position = Vector3((-0.068 if i % 2 == 0 else 0.068) * deep, 0.46 * leg, (-0.215 if front else 0.255) * long)
		var sock: Color = other if coat == "patches" or coat == "points" else PALE if coat == "mask" else fur
		# Two halves and a paw: the wrist folds back, the hock forward.
		var hip_c: Color = fur.lerp(PALE, 0.3) if coat == "mask" else fur
		var knee: Color = fur.lerp(PALE, 0.6) if coat == "mask" else fur
		var upper: Array = _smooth([[Vector3(0, 0.092, 0.0), 0.012, 0.018, hip_c, hip_c], [Vector3(0, 0.045, 0.0), 0.040, 0.058, hip_c, hip_c], [Vector3(0, -0.10, 0.008), 0.034, 0.042, fur, fur], [Vector3(0, -0.21, 0.004), 0.023, 0.026, knee, knee], [Vector3(0, -0.225, 0.004), 0.016, 0.018, knee, knee]]) if front \
			else _smooth([[Vector3(0, 0.112, -0.015), 0.012, 0.028, hip_c, hip_c], [Vector3(0, 0.055, -0.02), 0.046, 0.082, hip_c, hip_c], [Vector3(0, -0.07, -0.035), 0.042, 0.068, fur, fur], [Vector3(0, -0.17, -0.020), 0.028, 0.038, knee, knee], [Vector3(0, -0.25, 0.045), 0.019, 0.024, knee, knee], [Vector3(0, -0.262, 0.045), 0.012, 0.016, knee, knee]])
		var lower: Array = _smooth([[Vector3(0, -0.190, 0.004), 0.020, 0.022, knee, knee], [Vector3(0, -0.21, 0.004), 0.023, 0.026, knee, knee], [Vector3(0, -0.36, -0.004), 0.018, 0.020, sock, sock], [Vector3(0, -0.412, -0.010), 0.020, 0.024, sock, sock], [Vector3(0, -0.436, -0.012), 0.020, 0.024, sock, sock]]) if front \
			else _smooth([[Vector3(0, -0.235, 0.045), 0.014, 0.016, knee, knee], [Vector3(0, -0.25, 0.045), 0.019, 0.024, knee, knee], [Vector3(0, -0.38, 0.030), 0.017, 0.020, sock, sock], [Vector3(0, -0.41, 0.022), 0.019, 0.023, sock, sock], [Vector3(0, -0.436, 0.018), 0.019, 0.023, sock, sock]])
		_t.begin(Mesh.PRIMITIVE_TRIANGLES)
		_off = Vector3.ZERO
		_down(upper, leg)
		hip.add_child(_done("Leg"))
		var joint := Vector3(0, -0.21 * leg, 0.004) if front else Vector3(0, -0.25 * leg, 0.045)
		_off = joint
		_t.begin(Mesh.PRIMITIVE_TRIANGLES)
		_down(lower, leg)
		var low := _done("Low")
		low.position = joint
		hip.add_child(low)
		var z := -0.022 if front else 0.010
		_off = Vector3(0, -0.43 * leg, z + 0.012)
		var y := -0.46 * leg           # the ground
		_shag = 0.0
		_t.begin(Mesh.PRIMITIVE_TRIANGLES)
		_loft([[Vector3(0, y + 0.020, z + 0.035), 0.018, 0.016, sock, sock], [Vector3(0, y + 0.022, z), 0.028, 0.021, sock, sock], [Vector3(0, y + 0.017, z - 0.040), 0.024, 0.015, sock, sock]])
		for toe in 3:
			_loft([[Vector3((toe - 1) * 0.015, y + 0.014, z - 0.030), 0.009, 0.012, sock, sock], [Vector3((toe - 1) * 0.016, y + 0.012, z - 0.052), 0.008, 0.009, sock, sock], [Vector3((toe - 1) * 0.016, y + 0.007, z - 0.062), 0.003, 0.003, DARK, DARK]])
		_shag = shag
		var paw := _done("Paw")
		paw.position = _off - joint
		low.add_child(paw)
		out.add_child(hip)
		legs.append(hip)
	return out


## One leg: a = how far it swings, forward is positive, fold = how far the wrist or the hock bends. The paw stays level.
static func bend(leg: Node3D, a: float, fold: float) -> void:
	leg.rotation.x = a
	var low: Node3D = leg.get_node(^"Low")
	low.rotation.x = fold
	(low.get_node(^"Paw") as Node3D).rotation.x = -a - fold


## More rings between the given ones, on a curve through all of them.
func _smooth(rings: Array) -> Array:
	var out: Array = []
	for r in rings.size() - 1:
		var a: Array = rings[maxi(r - 1, 0)]
		var b: Array = rings[r]
		var c: Array = rings[r + 1]
		var d: Array = rings[mini(r + 2, rings.size() - 1)]
		for i in FINE:
			var t := float(i) / FINE
			out.append([(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t), maxf(cubic_interpolate(b[1], c[1], a[1], d[1], t), 0.002), maxf(cubic_interpolate(b[2], c[2], a[2], d[2], t), 0.002), (b[3] as Color).lerp(c[3], t), (b[4] as Color).lerp(c[4], t)])
	out.append(rings[-1])
	return out


## Rings [middle, half width, half height, color below, color on top], facing along the way they are strung. plain: no fur on it.
func _loft(rings: Array, plain: bool = false) -> void:
	for r in rings.size() - 1:
		for i in SIDES:
			for v: Array in [[r, i], [r + 1, i], [r, i + 1], [r, i + 1], [r + 1, i], [r + 1, i + 1]] if (rings[r + 1][0] as Vector3).z < (rings[r][0] as Vector3).z else [[r, i], [r, i + 1], [r + 1, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				_point(rings, v[0], int(v[1]) % SIDES, plain)


func _point(rings: Array, n: int, i: int, plain: bool) -> void:
	var r: Array = rings[n]
	var a := TAU * i / SIDES
	var out := Vector3(cos(a), sin(a), 0)
	var before: Array = rings[maxi(n - 1, 0)]
	var after: Array = rings[mini(n + 1, rings.size() - 1)]
	var along: Vector3 = after[0] - before[0]
	var wider := (float(after[1]) - float(before[1])) * absf(out.x) + (float(after[2]) - float(before[2])) * absf(out.y)
	var at: Vector3 = r[0] + Vector3(out.x * float(r[1]), out.y * float(r[2]), 0)
	if not plain:
		at += out * _tuft(at)
	_t.set_color((r[3] as Color).lerp(r[4], smoothstep(-0.1, 0.35, out.y)) if plain else _dye((r[3] as Color).lerp(r[4], smoothstep(-0.1, 0.35, out.y))))
	_t.set_uv(Vector2(_seed % 97, 0))
	_t.set_normal((out * maxf(along.length(), 0.001) - along.normalized() * wider).normalized())
	_t.add_vertex(at - _off)


## m a shaggy coat stands off here.
func _tuft(at: Vector3) -> float:
	return _shag * (0.35 + 1.1 * _hash(at)) if _shag > 0.0 else 0.0


## The shader paints the spots where alpha is 0.
func _dye(c: Color) -> Color:
	return Color(c, 1.0 - _spots.a)


func _hash(at: Vector3) -> float:
	return (hash(Vector3i((at * 500.0).round()) + Vector3i(_seed % 9999, 0, 0)) & 0xffff) / 65535.0


## Down a leg: rings that lie flat, [middle, half width, half depth, color].
func _down(rings: Array, leg: float) -> void:
	for r in rings.size() - 1:
		for i in SIDES:
			for v: Array in [[r, i], [r, i + 1], [r + 1, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				var x: Array = rings[int(v[0])]
				var a := TAU * (int(v[1]) % SIDES) / SIDES
				var out := Vector3(cos(a), 0, sin(a))
				var at: Vector3 = x[0]
				var here := Vector3(at.x, at.y * (leg if at.y < 0.0 else 1.0), at.z) + Vector3(out.x * float(x[1]), 0, out.z * float(x[2]))
				_t.set_color(_dye(x[3]))
				_t.set_uv(Vector2(_seed % 97, 0))
				_t.set_normal(out)
				_t.add_vertex(here + out * _tuft(here) * 0.7 - _off)


func _tail(at: Array, thick: Array, up: Vector3, c: Color, tip: Color) -> void:
	var fine: Array = []
	var w: Array = []
	for r in at.size() - 1:
		for i in FINE:
			var t := float(i) / FINE
			fine.append((at[r] as Vector3).cubic_interpolate(at[r + 1], at[maxi(r - 1, 0)], at[mini(r + 2, at.size() - 1)], t) + up)
			w.append(lerpf(thick[r], thick[r + 1], t))
	fine.append(at[-1] + up)
	w.append(thick[-1])
	for i in fine.size() - 1:
		var from: Vector3 = fine[i + 1] - fine[maxi(i - 1, 0)]
		var to: Vector3 = fine[mini(i + 2, fine.size() - 1)] - fine[i]
		_cone(fine[i], fine[i + 1], w[i], w[i + 1], c.lerp(tip, smoothstep(0.6, 0.85, float(i) / fine.size())), from, to)


## from, to: which way it goes on at either end, so that a chain of them bends without gaps.
func _cone(a: Vector3, b: Vector3, ra: float, rb: float, c: Color, from: Vector3 = b - a, to: Vector3 = b - a) -> void:
	var ends: Array = []
	for e: Array in [[a, ra, from.normalized()], [b, rb, to.normalized()]]:
		var y: Vector3 = e[2]
		var x := (Vector3.RIGHT - y * y.x).normalized() if absf(y.x) < 0.9 else (Vector3.UP - y * y.y).normalized()
		ends.append([e[0], e[1], x, x.cross(y)])
	for i in 8:
		for v: Array in [[0, i], [0, i + 1], [1, i], [0, i + 1], [1, i + 1], [1, i]]:
			var e: Array = ends[int(v[0])]
			var q := TAU * int(v[1]) / 8.0
			var out: Vector3 = (e[2] as Vector3) * cos(q) + (e[3] as Vector3) * sin(q)
			_t.set_color(_dye(c))
			_t.set_uv(Vector2(_seed % 97, 0))
			_t.set_normal(out)
			_t.add_vertex((e[0] as Vector3) + out * float(e[1]) - _off)


func _done(name_: String) -> MeshInstance3D:
	if _fur == null:
		_fur = ShaderMaterial.new()
		_fur.shader = preload("res://src/render/fur.gdshader")
	var m := MeshInstance3D.new()
	m.name = name_
	m.mesh = _t.commit()
	m.material_override = _fur
	_t = SurfaceTool.new()
	return m
