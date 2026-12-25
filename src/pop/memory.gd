extends RefCounted
## What the residents remember: records {what, who, desc, car, by_ear, x, z, at, sure, hush}, a few per person, fading over days.
## `store` is part of the save: slot -> list of records.
##   who   the player character it was, "" = never saw them
##   desc  what was visible of them: src/pop/senses.gd made_out()
##   sure  0 .. 1 when it happened
##   at    game time

const Senses := preload("res://src/pop/senses.gd")
const DAY := 86400.0
const MOST := 14
const TABLE := "res://data/pop/deeds.json"

var store: Dictionary
static var _deeds: Dictionary = {}


func _init(p_store: Dictionary) -> void:
	store = p_store


static func deed(what: String) -> Dictionary:
	if _deeds.is_empty():
		_deeds = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _deeds.get(what, {})


## 0 .. 1: what is left of it. Small things are gone after three days, a killing after two weeks.
static func left(rec: Dictionary, now: float) -> float:
	var days := (now - float(rec.at)) / DAY
	return float(rec.sure) * maxf(1.0 - days / float(deed(String(rec.what)).days), 0.0)


## What they could still say about who it was: the details go first.
static func desc_left(rec: Dictionary, now: float) -> Dictionary:
	var k := left(rec, now) / maxf(float(rec.sure), 0.001)
	var out := {}
	var order: Array = Senses.NEEDS.keys()
	for n: String in rec.desc:
		if k > float(order.find(n)) * 0.09:
			out[n] = rec.desc[n]
	if rec.desc.has("face") and k > 0.05:
		out.face = rec.desc.face       # you don't forget a face
	return out


func of(slot: int) -> Array:
	return store.get(slot, [])


## The same thing again within half a minute is the same thing, better seen.
func add(slot: int, rec: Dictionary) -> Dictionary:
	var list: Array = store.get_or_add(slot, [])
	for r: Dictionary in list:
		if r.what == rec.what and absf(float(r.at) - float(rec.at)) < 900.0 and (r.who == rec.who or r.who == "" or rec.who == ""):
			r.sure = maxf(float(r.sure), float(rec.sure))
			(r.desc as Dictionary).merge(rec.desc)
			(r.car as Dictionary).merge(rec.car)
			if r.who == "":
				r.who = rec.who
			r.by_ear = bool(r.by_ear) and bool(rec.by_ear)
			return r
	list.append(rec)
	if list.size() > MOST:
		tidy(slot, float(rec.at))
	while list.size() > MOST:
		var worst := 0
		for i in list.size():
			if _weight(list[i], float(rec.at)) < _weight(list[worst], float(rec.at)):
				worst = i
		list.remove_at(worst)
	return rec


static func _weight(r: Dictionary, now: float) -> float:
	return left(r, now) * (0.3 + float(deed(String(r.what)).grave))


func tidy(slot: int, now: float) -> void:
	var list: Array = store.get(slot, [])
	for i in range(list.size() - 1, -1, -1):
		if left(list[i], now) <= 0.04:
			list.remove_at(i)
	if list.is_empty():
		store.erase(slot)


func forget(slot: int) -> void:
	store.erase(slot)


## Everything they still have on someone, the gravest first.
func about(slot: int, who: String, now: float) -> Array:
	var out: Array = (store.get(slot, []) as Array).filter(func(r: Dictionary) -> bool: return r.who == who and left(r, now) > 0.04)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _weight(a, now) > _weight(b, now))
	return out


## What happened to themselves lately, or to a friend of theirs: src/pop/lifecycle.gd. {} = nothing.
func own(slot: int, now: float) -> Dictionary:
	var best := {}
	for r: Dictionary in store.get(slot, []):
		if String(r.what) in ["loss", "hospital", "jail"] and left(r, now) > 0.1 and (best.is_empty() or r.what == "loss"):
			best = r
	return best


## -1 hates them .. 1 likes them. Only someone whose face they know is anyone to them.
func opinion(slot: int, who: String, now: float) -> float:
	var sum := 0.0
	for r: Dictionary in store.get(slot, []):
		if r.who == who:
			sum += float(deed(String(r.what)).like) * left(r, now)
	return clampf(sum, -1.0, 1.0)


## The gravest thing they have on whoever looks like that. A face is certain; the rest takes a jacket, a build and one thing
## more that all fit, so a change of clothes helps.
func recognizes(slot: int, says: Dictionary, now: float) -> Dictionary:
	var best := {}
	for r: Dictionary in store.get(slot, []):
		if float(deed(String(r.what)).grave) < 1.0 or left(r, now) < 0.08:
			continue
		var d := desc_left(r, now)
		var fits := 0
		var off := false
		for k: String in says:
			if d.has(k) and k != "face":
				if d[k] == says[k]:
					fits += int(not k in Senses.VAGUE)
				elif not k in Senses.LOOSE:
					off = true
		if (d.has("face") and says.has("face") and d.face == says.face) or (not off and fits >= 4):
			if best.is_empty() or _weight(r, now) > _weight(best, now):
				best = r
	return best


## In words, for a witness or a police report: "a heavyset one in an olive jacket and black jeans, blue beanie".
static func words(desc: Dictionary) -> String:
	if not desc.has("top") and not desc.has("build"):
		return "somebody"
	var out := "somebody"
	if desc.has("build") and desc.build != "average":
		out = "somebody %s" % desc.build
	if desc.has("top"):
		out += " in %s" % wearing(desc) if String(desc.top) != "bare" else ", no shirt on"
		if desc.has("pants"):
			out += " and %s" % desc.pants
	if desc.has("hat") and desc.hat != "":
		out += ", %s" % desc.hat
	elif desc.has("hair"):
		out += ", %s hair" % desc.hair
	if desc.has("beard") and bool(desc.beard):
		out += ", beard"
	if desc.has("eyes"):
		out += ", %s" % desc.eyes
	if desc.has("ink"):
		out += ", tattooed arms"
	if String(desc.get("mask", "")) != "":
		out += ", %s" % (String(desc.mask) if String(desc.mask) == "hood up" else "a %s on" % desc.mask)
	if desc.has("bag"):
		out += ", with %s" % desc.bag
	if desc.has("blood"):
		out += ", blood on their clothes"
	if desc.has("dye"):
		out += ", red dye all over them"
	return out


## "an olive rain jacket", or from too far off to tell what it is "something olive".
static func wearing(desc: Dictionary) -> String:
	if not desc.has("coat"):
		return "something %s" % desc.top
	return "%s %s %s" % ["an" if String(desc.top)[0] in "aeiou" else "a", desc.top, desc.coat]
