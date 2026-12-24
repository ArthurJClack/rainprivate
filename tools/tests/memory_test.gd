extends "res://tools/tests/test_base.gd"
## What a witness can make out and how long they know it (src/pop/senses.gd, memory.gd, src/clothing/outfit.gd). No world.

const Senses := preload("res://src/pop/senses.gd")
const Memory := preload("res://src/pop/memory.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const DAY := Memory.DAY


func _ready() -> void:
	var worn: Dictionary = Outfit.of(11).says
	check(worn == Outfit.of(11).says and range(40).any(func(i: int) -> bool: return Outfit.of(i).says.top != worn.top), "the same number, the same clothes")
	# 20 m off in the rain at night, between two lamps; and 5 m off by day.
	var eye := Vector3(0, 1.6, 0)
	var wet := Senses.detail(eye, Vector3(0, 1.3, -20), Senses.lit(Vector3(0, 0, -20), []), 0.65)
	var bad := Senses.made_out(worn, wet)
	var good := Senses.made_out(worn, Senses.detail(eye, Vector3(0, 1.3, -5), 1.0, 1.0))
	note("20 m, night, rain: %.2f, \"%s\"; 5 m by day: \"%s\"" % [wet, Memory.words(bad), Memory.words(good)])
	check(bad.get("top") == worn.top and wet < 0.3 and not bad.has("face") and not bad.has("hair"), "a jacket in the rain at night, and not much more")
	check(good.get("face") == worn.face and good.top == worn.top and good.hair == worn.hair, "close by in daylight: the face")
	check(Senses.detail(eye, Vector3(0, 1.3, -45), 1.0, 1.0) > 0.2 and Senses.detail(eye, Vector3(0, 1.3, -45), 0.12, 0.65) == 0.0, "nothing at 45 m in a downpour")
	check(Senses.lit(Vector3(3, 0, 0), [Vector2.ZERO]) > 0.6 and Senses.lit(Vector3(30, 0, 0), [Vector2.ZERO]) < 0.2, "a street lamp helps")
	check(Senses.in_view(eye, 0.0, Vector3(0, 0, -9)) == 1.0 and Senses.in_view(eye, 0.0, Vector3(0, 0, 9)) == 0.0 and Senses.in_view(eye, 0.0, Vector3(9, 0, -3)) > 0.0, "nobody has eyes in the back of the head")
	check(Senses.hears(40, 60, false) and not Senses.hears(40, 60, true), "a wall takes half of a noise")
	var store := {}
	var m := Memory.new(store)
	var rec := func(what: String, at: float, desc: Dictionary, sure: float, who: String = "") -> Dictionary:
		return {"what": what, "who": who, "desc": desc, "car": {}, "by_ear": false, "x": 0.0, "z": 0.0, "at": at, "sure": sure}
	var small: Dictionary = m.add(1, rec.call("break_in", 0.0, good, 0.9, "me"))
	m.add(1, rec.call("killing", 10.0, good, 0.9, "me"))
	check(Memory.left(small, 0.0) > 0.8 and Memory.left(small, DAY * 1.5) < 0.5 and Memory.left(small, DAY * 3.0) == 0.0, "it fades over three days")
	check(Memory.desc_left(small, DAY * 2.2).size() < good.size(), "the details go first")
	m.tidy(1, DAY * 3.5)
	check(m.of(1).size() == 1 and m.of(1)[0].what == "killing", "but not a killing")
	check(m.recognizes(1, good, DAY).what == "killing", "they know the face again")
	var others: Dictionary = Outfit.of(12).says
	check(m.recognizes(1, others, DAY).is_empty(), "and nobody else's")
	m.add(2, rec.call("shots", 0.0, Senses.made_out(worn, 0.5), 0.5))
	var far := Senses.made_out(worn, 0.5)
	check(m.recognizes(2, far, 3600.0).get("what", "") == "shots", "the same clothes will do")
	far.top = "none such"
	check(m.recognizes(2, far, 3600.0).is_empty(), "another jacket and they aren't sure")
	m.add(3, rec.call("shots", 0.0, {}, 0.1))
	m.add(3, rec.call("shots", 300.0, good, 0.9, "me"))
	check(m.of(3).size() == 1 and m.of(3)[0].who == "me" and is_equal_approx(m.of(3)[0].sure, 0.9), "a second look at the same thing adds to the first")
	check(m.opinion(3, "me", 400.0) < -0.4 and m.opinion(3, "a friend", 400.0) == 0.0, "a friend who wasn't there is nobody to them")
	for i in 40:
		m.add(4, rec.call("met", i * 2000.0, good, 0.9, "p%d" % i))
	m.add(4, rec.call("killing", 0.0, good, 0.9, "me"))
	for i in 20:
		m.add(4, rec.call("met", i * 2000.0 + 90000.0, good, 0.9, "q%d" % i))
	check(m.of(4).size() <= Memory.MOST and m.of(4).any(func(r: Dictionary) -> bool: return r.what == "killing"), "only so much fits, and what matters stays")
	done("MEMORY")
