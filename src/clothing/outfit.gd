extends RefCounted
## What someone wears and looks like. The body (skin, hair, build, beard) comes from a number, the same on every machine. What
## they wear is a set: twelve slots from the skin out, three bytes each (piece, color, pattern: data/clothing), made from the
## same number unless src/clothing/clothes.gd was told something else. `says` is what a witness can tell: only what is on top.

const Ids := preload("res://src/core/ids.gd")
const Gen := preload("res://src/pop/generator.gd")
const NUMBERS := 0xffffff00        # person numbers from here on are players
const STORY := 0x4000000           # person numbers from here to twice that: src/story/cast.gd
const DIR := "res://data/clothing/"
const SLOTS := ["base", "mid", "outer", "armor", "legs", "feet", "head", "eyes", "hands", "extra", "face", "helmet"]
enum { BASE, MID, OUTER, ARMOR, LEGS, FEET, HEAD, EYES, HANDS, EXTRA, FACE, HELMET }
const BYTES := 36                  # of a set
const PATTERNS := ["plain", "plaid", "stripes", "camo", "knit", "quilted", "hivis", "check", "denim", "leather"]
const PATTERN_WORDS := {"plaid": "plaid", "stripes": "striped", "camo": "camo", "check": "checked"}

static var pieces: Dictionary = {}     # id -> row of pieces.json, with `id`
static var by_n: Dictionary = {}       # n -> the same row
static var colors: Dictionary = {}     # name -> [n, linear color]
static var color_n: Dictionary = {}    # n -> name
static var kits: Dictionary = {}
static var shops: Dictionary = {}
static var _racks: Dictionary = {}     # kit + taste -> for every slot, piece -> how often
static var _story: Array = []
static var _made: Dictionary = {}      # person number -> look, as long as nobody was told anything else


static func prepare() -> void:
	if not pieces.is_empty():
		return
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "colors.json"))
	for k: String in c:
		if k != "_schema":
			colors[k] = [int(c[k].n), Color(String(c[k].hex)).srgb_to_linear() * 1.5]
			color_n[int(c[k].n)] = k
	kits = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kits.json"))
	shops = JSON.parse_string(FileAccess.get_file_as_string(DIR + "shops.json"))
	var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pieces.json"))
	for k: String in p:
		if k != "_schema":
			p[k].id = k
			by_n[int(p[k].n)] = p[k]
	p.erase("_schema")
	Gen.prepare()
	for kit: String in kits:
		if kits[kit] is Dictionary and (kits[kit] as Dictionary).has("base"):
			for taste: String in Gen.row("tastes"):
				if taste != "_schema":
					_racks[kit + taste] = SLOTS.map(func(slot: String) -> Dictionary: return _liked(kits[kit].get(slot, {}), Gen.row("tastes")[taste].likes))
	pieces = p


# ------------------------------------------------------------------------------------------------------------------ sets
static func empty() -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(BYTES)
	return s


## The row of what is in that slot, or {}.
static func at(wear: PackedByteArray, slot: int) -> Dictionary:
	return by_n.get(wear[slot * 3], {})


static func put(wear: PackedByteArray, id: String, color: String = "", pat: String = "") -> void:
	var p: Dictionary = pieces[id]
	put_raw(wear, [int(p.n), int(colors[color if color != "" else String(p.colors[0])][0]), PATTERNS.find(pat if pat != "" else String(p.pats[0]))])


## x: [piece, color, pattern] as numbers.
static func put_raw(wear: PackedByteArray, x: Array) -> void:
	var slot := SLOTS.find(String((by_n[int(x[0])] as Dictionary).slot))
	for i in 3:
		wear[slot * 3 + i] = int(x[i])


static func take_off(wear: PackedByteArray, slot: int) -> Array:
	var x := [wear[slot * 3], wear[slot * 3 + 1], wear[slot * 3 + 2]]
	for i in 3:
		wear[slot * 3 + i] = 0
	return x


## Does that come in that color and pattern? What a client sends isn't to be believed.
static func real(x: Variant) -> bool:
	if not x is Array or (x as Array).size() != 3 or not (x as Array).all(func(v: Variant) -> bool: return v is int):
		return false
	var p: Dictionary = by_n.get(x[0], {})
	return not p.is_empty() and (p.colors as Array).has(color_n.get(x[1], "")) and x[2] >= 0 and x[2] < PATTERNS.size() and (p.pats as Array).has(PATTERNS[x[2]])


const HEADS := [HEAD, EYES, FACE, HELMET]

static func zones_of(p: Dictionary) -> Array:
	return p.get("zones", {"head": ["head"], "eyes": ["eyes"]}.get(p.slot, []))


## Why that doesn't go with what is on already, "" = it does. x: [piece, color, pattern].
static func clash(wear: PackedByteArray, x: Array) -> String:
	var p: Dictionary = by_n[int(x[0])]
	var slot := SLOTS.find(String(p.slot))
	if not slot in HEADS or bool(p.get("thin", false)):
		return ""
	for i: int in HEADS:
		var q := at(wear, i)
		if i == slot or q.is_empty() or bool(q.get("thin", false)):
			continue
		if zones_of(p).any(func(z: String) -> bool: return zones_of(q).has(z)):
			return ("NOT OVER THE %s" if slot == HELMET or slot == FACE and i != HELMET else "NOT UNDER THE %s") % String(q.name)
	return ""


## "RED PLAID FLANNEL"
static func title(x: Array) -> String:
	var p: Dictionary = by_n[int(x[0])]
	var tone := _tone(int(x[1]), int(x[2])).to_upper()
	return "%s %s" % [tone, String(p.name).trim_prefix("HI-VIS ") if tone.begins_with("HI-VIS") else String(p.name)]


static func _tone(color: int, pat: int) -> String:
	var w := String(PATTERN_WORDS.get(PATTERNS[pat], ""))
	return String(color_n.get(color, "gray")) + (" " + w if w != "" else "")


static func warmth(wear: PackedByteArray) -> float:
	var sum := 0.0
	for i in SLOTS.size():
		sum += float(at(wear, i).get("warm", 0.0))
	return sum


## 0 .. 1 of the rain that stays out: mostly what is on top counts, then the head and the legs.
static func dry(wear: PackedByteArray) -> float:
	var body := 0.0
	for i: int in [BASE, MID, OUTER]:
		body = maxf(body, float(at(wear, i).get("rain", 0.0)))
	var head := maxf(float(at(wear, HEAD).get("rain", 0.0)), body if bool(at(wear, OUTER).get("hood", false)) else 0.0)
	return clampf(body * 0.7 + head * 0.12 + float(at(wear, LEGS).get("rain", 0.0)) * 0.12 + float(at(wear, FEET).get("rain", 0.0)) * 0.06, 0.0, 1.0)


## cm of a gun nobody sees under it.
static func hides(wear: PackedByteArray) -> float:
	var most := 0.0
	for i: int in [BASE, MID, OUTER]:
		most = maxf(most, float(at(wear, i).get("hides", 0.0)))
	return most + float(at(wear, EXTRA).get("tucks", 0.0))


static func number(wear: PackedByteArray, slot: int, key: String, plain: float = 1.0) -> float:
	return float(at(wear, slot).get(key, plain))


## Which torso layer is on top. -1: bare.
static func top_of(wear: PackedByteArray) -> int:
	if bool(at(wear, ARMOR).get("over", false)):
		return ARMOR
	for i: int in [OUTER, MID, BASE]:
		if wear[i * 3] != 0:
			return i
	return -1


# -------------------------------------------------------------------------------------------------------------- dressing up
static func _pick(r: RandomNumberGenerator, from: Dictionary, ok: Callable = Callable()) -> String:
	var keys: Array = from.keys() if not ok.is_valid() else from.keys().filter(ok)
	var sum := 0.0
	for k: String in keys:
		sum += float(from[k])
	var x := r.randf() * sum
	for k: String in keys:
		x -= float(from[k])
		if x <= 0.0:
			return k
	return ""


static func _liked(from: Dictionary, likes: Dictionary) -> Dictionary:
	var out := {}
	for k: String in from:
		out[k] = float(from[k]) * float(likes.get(k, 1.0))
	return out


## A set for whoever has that number. cold: 0 mild, 1 cool, 2 cold. The same person in other weather puts on something else
## over the same clothes.
static func dressed(s: int, kit: String = "street", cold: int = 1, wet: bool = false) -> PackedByteArray:
	prepare()
	var k: Dictionary = kits[kit]
	var r := RandomNumberGenerator.new()
	var wear := empty()
	var of_taste := Gen.taste(s)
	var taste: Dictionary = Gen.row("tastes")[of_taste]
	var mine: Array = _racks[kit + of_taste]
	var salt := int(Gen.told.get(s, 0)) >> 2
	for i: int in [BASE, LEGS, FEET, HEAD, EYES, HANDS, EXTRA, MID, OUTER]:
		r.seed = hash("wear%d %s %d" % [s + salt * 100003, kit, i])
		var from: Dictionary = mine[i]
		var id := _pick(r, from)
		if i == MID and warmth(wear) >= float(kits.need[cold]) and cold == 0 and not (id != "" and pieces[id].has("uniform")):
			id = ""
		elif i == OUTER:
			var need := float(kits.need[cold]) - warmth(wear)
			var dry_ := float(kits.dry)
			if wet:                        # whatever of theirs is good for it
				var tight := _pick(r, from, func(p: String) -> bool: return float(pieces[p].rain) >= dry_)
				id = tight if tight != "" else id
			elif need <= 0.0 and not (id != "" and pieces[id].has("passes")):
				id = ""
			elif need > 4.0:
				var warm := _pick(r, from, func(p: String) -> bool: return float(pieces[p].warm) >= 5.0)
				id = warm if warm != "" else id
		elif i == LEGS and id == "shorts" and (cold > 0 or wet):
			id = "jeans"
		if id != "":
			var p: Dictionary = pieces[id]
			var in_: Array = p.colors
			if r.randf() < float(taste.sure):  # one of theirs, if it comes in it
				var good := in_.filter(func(c: String) -> bool: return (taste.colors as Array).has(c))
				in_ = good if not good.is_empty() else in_
			put(wear, id, String(in_[r.randi() % in_.size()]), String(p.pats[r.randi() % (p.pats as Array).size()]))
	return wear


## The kit of somebody with that job (a row of data/pop/templates.json) and pay.
static func kit_of(title_: String, use: String, pay: int) -> String:
	prepare()
	if (kits.title as Dictionary).has(title_):
		return kits.title[title_]
	if pay < int(kits.poor):
		return "broke"
	if (kits.use as Dictionary).has(use) and use == "warehouse":
		return kits.use[use]
	return "smart" if pay > int(kits.rich) else String((kits.use as Dictionary).get(use, "street"))


# -------------------------------------------------------------------------------------------------------------- how it looks
## Skin, hair, build: theirs for good (src/pop/generator.gd), but for a beard, which grows.
static func body(s: int) -> Dictionary:
	var o := Gen.body(s)
	o.beard = Gen.beard(o, Clock.day())
	return o


## Everything src/view needs to draw them, and `says`.
static func look(s: int, wear: PackedByteArray) -> Dictionary:
	prepare()
	var o := body(s)
	var parts := {}
	for i in SLOTS.size():
		var p := at(wear, i)
		if not p.is_empty():
			parts[SLOTS[i]] = [p.shape, _tint(wear, i), wear[i * 3 + 2], bool(p.get("open", false))]
	o.parts = parts
	var t := top_of(wear)
	var bare: Color = o.skin
	o.top = _tint(wear, t) if t >= 0 else bare          # for those too far off to be more than a few colors
	o.under = _tint(wear, BASE) if wear[0] != 0 else bare
	o.pants = _tint(wear, LEGS) if wear[LEGS * 3] != 0 else bare
	o.shoes = _tint(wear, FEET) if wear[FEET * 3] != 0 else bare
	o.hat = String(at(wear, HEAD).get("shape", ""))
	o.hat_color = _tint(wear, HEAD) if o.hat != "" else o.hair
	o.says = says_of(o, wear)
	return o


static func _tint(wear: PackedByteArray, slot: int) -> Color:
	return colors[color_n[wear[slot * 3 + 1]]][1] if wear[slot * 3] != 0 else Color.BLACK


static func bare_arms(wear: PackedByteArray) -> bool:
	for i: int in [BASE, MID, OUTER]:
		if wear[i * 3] != 0 and not String(at(wear, i).shape) in ["tank", "tee", "polo", "vest"]:
			return false
	return true


## top is a color, coat what it is: from far off one sees only the first.
static func says_of(o: Dictionary, wear: PackedByteArray) -> Dictionary:
	var says := {"hair": o.hair_word, "build": o.build, "beard": float(o.beard) > 0.5, "face": int(o.seed)}
	var t := top_of(wear)
	if t >= 0:
		says.top = _tone(wear[t * 3 + 1], wear[t * 3 + 2])
		says.coat = String(at(wear, t).noun)
	else:
		says.top = "bare"
		says.coat = "chest"
	says.pants = "%s %s" % [_tone(wear[LEGS * 3 + 1], wear[LEGS * 3 + 2]), at(wear, LEGS).noun] if wear[LEGS * 3] != 0 else "bare legs"
	says.hat = "%s %s" % [_tone(wear[HEAD * 3 + 1], wear[HEAD * 3 + 2]), at(wear, HEAD).noun] if wear[HEAD * 3] != 0 else ""
	if wear[EYES * 3] != 0:
		says.eyes = String(at(wear, EYES).noun)
	if bool(o.get("ink", false)) and bare_arms(wear):
		says.ink = "tattoos"
	return says


## Whoever nobody was told anything about.
static func of(s: int) -> Dictionary:
	if not _made.has(s):
		if _made.size() > 1500:
			_made.clear()
		_made[s] = look(s, dressed(s))
	return _made[s]


## jacket, pants, cap of an agency (data/police/agencies.json, uniform).
const UNIFORMS := {
	"city": [Color(0.030, 0.046, 0.105), Color(0.014, 0.018, 0.034), Color(0.020, 0.030, 0.070)],
	"county": [Color(0.150, 0.098, 0.045), Color(0.050, 0.045, 0.030), Color(0.085, 0.055, 0.026)],
	"state": [Color(0.120, 0.150, 0.190), Color(0.020, 0.028, 0.050), Color(0.050, 0.066, 0.095)],
	"coastal": [Color(0.520, 0.120, 0.012), Color(0.016, 0.022, 0.040), Color(0.016, 0.026, 0.052)],      # a float coat one can be found in
}

## The same person in a uniform.
static func uniform(s: int, whose: String = "city") -> Dictionary:
	var o := of(s).duplicate(true)
	var u: Array = UNIFORMS[whose]
	o.top = u[0]
	o.under = Color(0.012, 0.012, 0.016)
	o.pants = u[1]
	o.shoes = Color(0.006, 0.006, 0.006)
	o.hat = "cap"
	o.hat_color = u[2]
	o.parts = {"base": ["tee", o.under, 0, false], "outer": ["jacket", u[0], 0, false], "legs": ["pants", u[1], 0, false], "feet": ["boot", o.shoes, 0, false], "head": ["cap", u[2], 0, false]}
	var nth := UNIFORMS.keys().find(whose)
	o.gear = [["uniform", u[0], nth], ["duty_belt", u[0], int(nth == 0 or nth == 3)]]      # src/view/gear.gd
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
