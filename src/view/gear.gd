extends RefCounted
## Models of what people wear below the head: armor, scarves, chains, ties, belts, badges, packs (tools/blender/models/gear.py).
## Each hangs on one bone and is made as wide and deep as whoever wears it, over what they have on. src/view/person.gd asks.

const Kit := preload("res://src/render/kit_models.gd")
const Mesh_ := preload("res://src/view/person_mesh.gd")
const NEAR := Vector2(3.5, 10.0)       # m, where a model gets simpler
const HIPS := ["duty_belt", "tool_belt", "hip_pack"]
const NECK := ["scarf", "chain", "tie", "tie_in", "lanyard", "stethoscope", "headphones"]      # in the way of our own eyes
const BIG := ["carrier", "backpack", "scarf"]
const BACK := ["backpack"]
const FEET := ["sneaker", "shoe", "boot", "tall_boot"]
## Half as wide and as deep as BODY of the models is there: [height, width, depth].
const LIKE := {"hips": [[0.985, 0.181, 0.131]], "chest": [[1.13, 0.176, 0.126], [1.28, 0.195, 0.140], [1.39, 0.202, 0.128]]}


static func made(shape: String) -> bool:
	return Kit.count("gear", shape) > 0


## What there is a model of among somebody's things: [shape, color, look or -1].
static func of(o: Dictionary) -> Array:
	var out: Array = []
	var parts: Dictionary = o.get("parts", {})
	for slot: String in ["feet", "armor", "extra"]:
		if parts.has(slot) and made(String(parts[slot][0])):
			var shape := String(parts[slot][0])
			if shape == "tie" and parts.has("outer") and String(parts.outer[0]) == "blazer":
				shape = "tie_in"               # only as much as its lapels leave open
			out.append([shape, parts[slot][1], -1])
			if slot == "feet" and made(shape + "_shaft"):
				out.append([shape + "_shaft", parts[slot][1], -1])
	for x: Array in o.get("gear", []):
		if made(String(x[0])):
			out.append(x)
	return out


static func bones(shape: String) -> Array:
	if shape.ends_with("_shaft"):
		return ["shin_r", "shin_l"]
	return ["foot_r", "foot_l"] if shape in FEET else ["hips" if shape in HIPS else "chest"]


## One to hang on that bone. o: src/clothing/outfit.gd look().
static func hang(x: Array, o: Dictionary, on: String) -> Node3D:
	var shape := String(x[0])
	var many := Kit.count("gear", shape)
	var look := int(x[2]) if int(x[2]) >= 0 else absi(hash(int(o.get("seed", 0)) * 7 + 3))
	if on.ends_with("_r") or on.ends_with("_l"):      # each look is there for the right and for the left; far off those of the mesh will do
		var side := int(on.ends_with("_l"))
		var hide := (x[1] as Color).lerp(Color.BLACK, 0.4)
		return Kit.node("gear", shape, look % (many / 2) * 2 + side, {"a": Color(hide, 1.0)}, true, Vector2(2.0, 5.0), 13.0, false)
	var c := x[1] as Color
	if shape == "uniform":                 # cloth of a model comes out brighter than what it is sewn on
		c = Color(c.r * 0.45, c.g * 0.45, c.b * 0.45)
	var n := Kit.node("gear", shape, look % many, {"a": Color(c, 1.0)}, true, NEAR, 70.0 if shape in BIG else 28.0, shape in BIG)
	var rings := Mesh_.around(o)
	var wide := 0.0
	var deep := 0.0
	var like: Array = LIKE[on]
	for l: Array in like:
		var r := Mesh_.girth(rings, float(l[0]))
		wide += r.x / float(l[1]) / like.size()
		deep = maxf(deep, (r.y if not shape in BACK else r.z) / float(l[2]))
	if shape in NECK:
		wide = lerpf(1.0, wide, 0.5)
	n.scale = Vector3(wide, 1.0, deep)
	return n
