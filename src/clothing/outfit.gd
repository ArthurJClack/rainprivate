extends RefCounted
## What someone wears and looks like, from a number: the same number, the same clothes, on every machine. The colors are for
## src/view/person.gd, the words (`says`) for whoever has to describe them. Layers come with 2.7.

const Ids := preload("res://src/core/ids.gd")
const NUMBERS := 0xffffff00        # person numbers from here on are players
const STORY := 0x4000000           # person numbers from here to twice that: src/story/cast.gd
const TOPS := {"3f4a3a": "olive", "5a2f2a": "maroon", "2f3d4f": "navy", "6a5a3c": "brown", "3a3a3e": "charcoal", "7a4a2a": "rust", "46585c": "teal", "8a7a55": "khaki"}
const UNDER := ["b0aca0", "2a2a2c", "6d3a34", "4a5a66"]
const PANTS := {"2c3444": "blue", "3a3632": "black", "4a4438": "brown", "23262b": "black", "55503f": "green"}
const SHOES := ["2a211b", "1b1b1d", "54402c", "8a867c"]
const SKIN := ["e0b394", "c68e6c", "a06a48", "7a4c33", "51321f", "d3a27c"]
const HAIR := {"17120e": "black", "35241a": "dark", "5c4028": "brown", "8a6a42": "blond", "6e6a66": "gray", "4a1f12": "red"}
const HATS := {"2b3a30": "green", "3b2a26": "brown", "26303c": "blue", "6a4a24": "tan", "1e1e20": "black"}

static var _story: Array = []


static func of(s: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("outfit%d" % s)
	var says := {}
	var pick := func(what: String, from: Variant, k: float = 1.5, vivid: float = 1.0) -> Color:
		var list: Array = (from as Dictionary).keys() if from is Dictionary else from
		var hex := String(list[r.randi() % list.size()])
		if from is Dictionary:
			says[what] = from[hex]
		var c := Color(hex).srgb_to_linear() * k
		var grey := c.get_luminance()
		return Color(grey, grey, grey).lerp(c, vivid)
	var o := {"top": pick.call("top", TOPS), "under": pick.call("under", UNDER), "pants": pick.call("pants", PANTS), "shoes": pick.call("shoes", SHOES),
		"skin": pick.call("skin", SKIN, 0.8, 0.6), "hair": pick.call("hair", HAIR, 1.0),
		"hat": ["", "", "beanie", "cap"][r.randi() % 4], "hat_color": pick.call("hat", HATS),
		"bulk": r.randf_range(0.9, 1.18), "beard": 1.0 if r.randf() < 0.3 else 0.0, "seed": s}
	says.hat = "%s %s" % [says.hat, o.hat] if o.hat != "" else ""
	says.build = "skinny" if float(o.bulk) < 0.97 else ("heavyset" if float(o.bulk) > 1.1 else "average")
	says.beard = float(o.beard) > 0.5
	says.face = s
	o.says = says
	return o


## jacket, pants, cap of an agency (data/police/agencies.json, uniform).
const UNIFORMS := {
	"city": [Color(0.030, 0.046, 0.105), Color(0.014, 0.018, 0.034), Color(0.020, 0.030, 0.070)],
	"county": [Color(0.150, 0.098, 0.045), Color(0.050, 0.045, 0.030), Color(0.085, 0.055, 0.026)],
	"state": [Color(0.120, 0.150, 0.190), Color(0.020, 0.028, 0.050), Color(0.050, 0.066, 0.095)],
}

## The same person in a uniform.
static func uniform(s: int, whose: String = "city") -> Dictionary:
	var o := of(s)
	var u: Array = UNIFORMS[whose]
	o.top = u[0]
	o.under = Color(0.012, 0.012, 0.016)
	o.pants = u[1]
	o.shoes = Color(0.006, 0.006, 0.006)
	o.hat = "cap"
	o.hat_color = u[2]
	return o


static func _cast() -> Array:
	if _story.is_empty():
		_story = (JSON.parse_string(FileAccess.get_file_as_string("res://data/story/intro.json")).cast as Dictionary).values()
	return _story


## The number behind what a person wears. Drivers keep theirs when they are pulled out: theirs is made from the car's.
static func number_of(id: int) -> int:
	var n := Ids.number_of(id)
	if n >= NUMBERS:
		return n - NUMBERS
	if n >= STORY and n < STORY * 2:
		return int(_cast()[n % 8].n)
	return n * 13 + 5
