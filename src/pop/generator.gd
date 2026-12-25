extends RefCounted
## Who somebody is, out of a number: body, hair, walk, habits, taste, voice, what goes on in them and where they come from.
## The same number gives the same person on every machine, so none of it is sent or saved. What a number can't know (how old
## they are, and whether they had to be changed because a neighbor looked the same) travels in `bits` with their kit
## (src/clothing/clothes.gd). Rows are in data/pop/gen. Faces aren't part of it: nobody ever sees one.

const DIR := "res://data/pop/gen/"
const YOUNG := 32                  # years, below that
const OLD := 60                    # and from here on
const CHAPTERS := ["from", "came", "before", "family", "turn", "dream"]

static var told: Dictionary = {}   # number -> bits, of those who live here
static var _t: Dictionary = {}     # file -> what is in it
static var _lots: Dictionary = {}  # name -> _lot()


static func row(file: String) -> Dictionary:
	if not _t.has(file):
		_t[file] = JSON.parse_string(FileAccess.get_file_as_string(DIR + file + ".json"))
	return _t[file]


## Reads everything, so that threads only look.
static func prepare() -> void:
	if _lots.is_empty():
		for f: String in ["look", "tastes", "mind", "voices", "story", "regulars"]:
			row(f)
		_lot("tastes", row("tastes"))
		for k: String in ["hair", "cuts", "builds", "walks", "habits"]:
			_lot(k, row("look")[k])
		for k: String in ["hobbies", "quirks", "fears", "values", "pets"]:
			_lot(k, row("mind")[k])
		for k: String in ["bases", "ways", "tics"]:
			_lot(k, row("voices")[k])


## Rows to draw from, with the weights added up: [[key or row], [sums when young], [middle], [old]].
static func _lot(name_: String, from: Variant) -> void:
	var out: Array = [[], PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for old in 3:
		var sum := 0.0
		var sums := PackedFloat32Array()
		for k: Variant in from:
			if k is String and k == "_schema":
				continue
			sum += _weight(k if k is Dictionary else (from as Dictionary)[k], old)
			sums.append(sum)
			if old == 0:
				(out[0] as Array).append(k)
		out[1 + old] = sums
	_lots[name_] = out


static func draw(r: RandomNumberGenerator, name_: String, old: int = 1) -> Variant:
	if _lots.is_empty():
		prepare()
	var lot: Array = _lots[name_]
	var sums: PackedFloat32Array = lot[1 + old]
	var i := sums.bsearch(r.randf() * sums[-1], false)
	return lot[0][mini(i, sums.size() - 1)]


# ----------------------------------------------------------------------------------------------------------------- numbers
static func band_of(age: int) -> int:
	return 0 if age < YOUNG else (1 if age < OLD else 2)


## Never 0: that is somebody nobody was told about.
static func bits_of(age: int, salt: int) -> int:
	return 1 + band_of(age) + (salt << 2)


## 0 young, 1 middle, 2 old. Whoever nobody knows the age of is mostly in the middle.
static func band(s: int) -> int:
	var b := int(told.get(s, 0))
	return (b & 3) - 1 if b != 0 else [0, 0, 1, 1, 1, 1, 1, 2][absi(hash("age%d" % s)) % 8]


## looks: another one once they had to be changed.
static func dice(what: String, s: int, looks: bool = false) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s%d %d" % [what, s, int(told.get(s, 0)) >> 2 if looks else 0])
	return r


## A key of `from`, by `weight` (or by the weight for that age).
static func pick(r: RandomNumberGenerator, from: Dictionary, old: int = 1) -> String:
	var sum := 0.0
	for k: String in from:
		if k != "_schema":
			sum += _weight(from[k], old)
	var x := r.randf() * sum
	var last := ""
	for k: String in from:
		if k == "_schema" or _weight(from[k], old) <= 0.0:
			continue
		last = k
		x -= _weight(from[k], old)
		if x <= 0.0:
			break
	return last


static func _weight(x: Dictionary, old: int) -> float:
	var w: Variant = x.get("weight", x.get("age", 1.0))
	return float((w as Array)[old]) if w is Array else float(w)


# -------------------------------------------------------------------------------------------------------------- the outside
## Skin, hair, build, walk: theirs for good, but for the beard, which grows.
static func body(s: int) -> Dictionary:
	var t := row("look")
	var old := band(s)
	var r := dice("body", s, true)
	var skin := Color(String((t.skin as Array)[r.randi() % (t.skin as Array).size()])).srgb_to_linear() * 0.8
	var grey := skin.get_luminance()
	skin = Color(grey, grey, grey).lerp(skin, 0.6) + Color(0.017, 0.011, 0.008, 0.0)      # dark skin still shines: no holes in the picture
	var b: Dictionary = draw(r, "builds")
	var out := {"skin": skin, "seed": s, "build": b.word, "shape": b.name, "bulk": r.randf_range(float(b.bulk[0]), float(b.bulk[1])), "belly": float(b.belly), "chest": float(b.chest), "hips": float(b.hips),
		"tall": r.randf_range(float(b.tall[0]), float(b.tall[1]))}
	var hex: String = draw(r, "hair", old)
	var cut: String = draw(r, "cuts", old)
	out.hair = Color(hex).srgb_to_linear()
	out.cut = cut
	out.scalp = out.hair if cut != "bald" else skin      # what is up there
	var word := String((t.cuts[cut] as Dictionary).get("word", ""))
	out.hair_word = "no" if cut == "bald" else ("%s %s" % [word, t.hair[hex].word] if word != "" else String(t.hair[hex].word))
	out.shave = float(t.shave[r.randi() % (t.shave as Array).size()]) if r.randf() < float(t.bearded) else 0.0
	out.since = r.randi() % 30
	out.beard = beard(out, 0)
	out.ink = r.randf() < float(t.ink)
	if told.has(s):                    # the ones who live here have their own way of walking and of standing around
		out.walk = draw(r, "walks", old)
		out.habit = draw(r, "habits", old)
	return out


## How far it has grown that day: 0 none, 0.4 some, 1 a real one.
static func beard(b: Dictionary, day: int) -> float:
	var every := int(b.shave)
	if every == 0:
		return 0.0
	return clampf(((day + int(b.since)) % every if every < 30 else 30) * 0.14, 0.0, 1.0)


## A row of tastes.json.
static func taste(s: int) -> String:
	return draw(dice("taste", s, true), "tastes", band(s))


## What nobody should share with a neighbor, as one string: hair, build, clothes, walk. `look` is Outfit.look().
static func combo(o: Dictionary) -> String:
	var out := "%s %s %s" % [o.hair_word, o.shape, String((o.get("walk", {}) as Dictionary).get("name", ""))]
	var parts: Dictionary = o.parts
	for k: String in ["mid", "outer", "base", "legs", "head"]:
		if parts.has(k):
			out += " %s%s%d" % [parts[k][0], (parts[k][1] as Color).to_html(false), int(parts[k][2])]
	return out


## A car somebody with that pay and that taste would have.
static func car(s: int, pay: int) -> String:
	var mine := taste(s)
	var by := {}
	for c: Dictionary in row("look").cars:
		if pay >= int(c.pay[0]) and pay <= int(c.pay[1]):
			by[c.model] = {"weight": float(c.weight) * (3.0 if (c.get("taste", []) as Array).has(mine) else 1.0)}
	return pick(dice("car", s), by)


# --------------------------------------------------------------------------------------------------------------- the inside
## {base, pitch, rough, breath, speed, ways, tic}
static func voice(s: int) -> Dictionary:
	var t := row("voices")
	var r := dice("voice", s)
	var n: String = draw(r, "bases", band(s))
	var b: Dictionary = t.bases[n]
	return {"base": n, "pitch": float(b.pitch) * r.randf_range(0.94, 1.06), "rough": clampf(float(b.rough) + r.randf_range(-0.1, 0.1), 0.0, 1.0), "breath": clampf(float(b.breath) + r.randf_range(-0.1, 0.1), 0.0, 1.0),
		"speed": float(b.speed) * r.randf_range(0.92, 1.08), "ways": draw(r, "ways"), "tic": draw(r, "tics")}


## {hobby, quirk, fear, value, pet, called}
static func mind(s: int) -> Dictionary:
	var r := dice("mind", s)
	var out := {}
	for k: Array in [["hobby", "hobbies"], ["quirk", "quirks"], ["fear", "fears"], ["value", "values"], ["pet", "pets"]]:
		out[k[0]] = draw(r, k[1])
	out.called = called(s, out.pet)
	return out


static func called(s: int, pet: String) -> String:
	var names: Array = (row("mind").pets[pet] as Dictionary).get("names", [])
	return _any(dice("pet", s), names) if not names.is_empty() else ""


## What all of that does to their traits (name -> 0 .. 1).
static func temper(m: Dictionary, traits: Dictionary) -> void:
	var t := row("mind")
	for x: Dictionary in [t.hobbies[m.hobby], t.fears[m.fear], t.values[m.value]]:
		for k: String in x.traits:
			traits[k] = clampf(float(traits[k]) + float(x.traits[k]), 0.0, 1.0)


## One line of their life. chapter: one of CHAPTERS, or "secret".
static func story(s: int, chapter: String) -> String:
	var t := row("story")
	var r := dice("story", s)          # the same town and the same sister in every chapter
	var fill := {"town": _any(r, t.towns), "kin": _any(r, t.kin), "job": _any(r, t.jobs), "part": _any(r, t.parts), "years": str(r.randi_range(3, [9, 24, 45][band(s)]))}
	return _any(dice("story " + chapter, s), t[chapter]).format(fill)


static func _any(r: RandomNumberGenerator, list: Array) -> String:
	return list[r.randi() % list.size()]


## A line the way they say it. r: only which words, nothing hangs on it. chat: the tics come out when they have time.
static func says(s: int, text: String, r: RandomNumberGenerator, chat: bool) -> String:
	var v := voice(s)
	var t := row("voices")
	var words: Dictionary = t.ways[v.ways].words
	for w: String in words:
		text = _swap(text, w, words[w])
	var tic: Dictionary = t.tics[v.tic]
	if chat and r.randf() < float(tic.chance):
		if not (tic.before as Array).is_empty():
			text = _any(r, tic.before) + text
		else:
			text += _any(r, tic.after)
	return text


## Whole words only.
static func _swap(text: String, what: String, by: String) -> String:
	var at := text.find(what)
	while at >= 0:
		var end := at + what.length()
		if (at == 0 or not _letter(text[at - 1])) and (end >= text.length() or not _letter(text[end]) or not _letter(what[-1])):
			text = text.substr(0, at) + by + text.substr(end)
			end = at + by.length()
		at = text.find(what, end)
	return text


static func _letter(c: String) -> bool:
	return c.to_lower() != c.to_upper() or c == "'"
