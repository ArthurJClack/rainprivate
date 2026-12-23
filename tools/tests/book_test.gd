extends "res://tools/tests/test_base.gd"
## What the police know and make of it (src/police/book.gd), without a world.

const Book := preload("res://src/police/book.gd")
const Outfit := preload("res://src/clothing/outfit.gd")

var agency: Dictionary


func _ready() -> void:
	agency = (JSON.parse_string(FileAccess.get_file_as_string("res://data/police/agencies.json")) as Dictionary).phpb
	_fits()
	_cases()
	_losing()
	_files()
	done("BOOK")


func _crime(what: String, desc: Dictionary, at: Vector3 = Vector3.ZERO, case: int = 0, car: Dictionary = {}) -> Dictionary:
	return {"what": what, "desc": desc, "car": car, "x": at.x, "y": at.y, "z": at.z, "case": case}


func _fits() -> void:
	var a: Dictionary = Outfit.of(1).says
	var far := {"top": a.top, "build": a.build, "pants": a.pants}
	check(Book.fits(far, {}, a, {}) == 3, "three things that fit")
	check(Book.fits(a, {}, a, {}) == 99, "a face is certain")
	var other := a.duplicate()
	other.face = 77
	check(Book.fits(a, {}, other, {}) == -1, "another face is somebody else, whatever they wear")
	other.erase("face")
	other.top = "purple"
	check(Book.fits(a, {}, other, {}) == -1, "and so is another jacket")
	var car := {"model": "plover", "color": 2}
	check(Book.fits({}, car, {"top": "olive"}, car) == 2 and Book.fits({}, car, {}, {"model": "plover", "color": 1}) == 0, "a car helps, the right one")


func _cases() -> void:
	var b := Book.new(agency, [])
	var a: Dictionary = Outfit.of(1).says
	var c := b.report(_crime("threat", {"top": a.top, "build": a.build}, Vector3.ZERO, 4), 10.0)
	check(c.level == 1 and b.cases.size() == 1, "a threat is level 1")
	b.report(_crime("carjacking", {"pants": a.pants}, Vector3(30, 0, 0), 5), 20.0)
	check(b.cases.size() == 1 and c.level == 2 and c.desc.size() == 3, "more by the same person goes into the same case")
	b.report(_crime("shots", {"top": "purple"}, Vector3(30, 0, 0), 6), 25.0)
	check(b.cases.size() == 2, "someone in another jacket is another case")
	b.report(_crime("killing", {}, Vector3(400, 0, 0), 7), 25.0)
	check(b.cases.size() == 3 and b.cases[2].level == 3, "far away too, and a killing is level 3")
	check(b.heat(11, a, {}) == 2, "whoever fits the description has the heat of it (%d)" % b.heat(11, a, {}))
	var other: Dictionary = Outfit.of(1).says.duplicate()
	other.top = "teal"
	check(b.heat(12, other, {}) == 0, "whoever doesn't has none")
	check(b.recognized(c, {"top": a.top, "build": a.build}, {}, Vector3(10, 0, 0), 40.0), "near the place two things will do")
	check(not b.recognized(c, {"top": a.top, "build": a.build}, {}, Vector3(200, 0, 0), 40.0), "elsewhere they won't")
	b.sighted(c, 12, Vector3(5, 0, 0), Vector3.ZERO, 50.0)
	check(b.heat(12, other, {}) == 2 and b.case_of(12) == c, "someone an officer follows stays wanted in any jacket")


func _losing() -> void:
	var b := Book.new(agency, [])
	var c := b.report(_crime("carjacking", {"top": "olive"}), 0.0)
	check(not b.step(c, 30.0, {}), "a call waits for a car")
	c.here = 31.0
	b.sighted(c, 5, Vector3.ZERO, Vector3.ZERO, 32.0)
	check(c.state == Book.State.CHASE, "in sight is a chase")
	b.step(c, 40.0, {5: Vector3(20, 0, 0)})
	check(c.state == Book.State.SEARCH, "out of sight a search")
	var lose := 32.0 + float(agency.lose[1]) + 1.0
	check(not b.step(c, lose, {5: Vector3(20, 0, 0)}), "hiding around the corner isn't enough at first")
	check(b.step(c, lose, {5: Vector3(300, 0, 0)}) and c.why == "lost", "being gone is")
	check(b.step(c, 32.0 + float(agency.stay[1]) + 1.0, {5: Vector3(20, 0, 0)}), "and in the end they leave anyway")


func _files() -> void:
	var files: Array = []
	var b := Book.new(agency, files)
	var a: Dictionary = Outfit.of(1).says
	b.close(b.report(_crime("killing", a), 0.0), true, 1000.0)
	b.close(b.report(_crime("shots", {}), 0.0), true, 1000.0)
	check(files.size() == 1 and b.cases.is_empty(), "a case with something in it is kept, an empty one isn't")
	check(not b.on_file(a, {}).is_empty(), "they know the face later")
	check(b.on_file({"top": a.top, "build": a.build, "pants": a.pants}, {}).is_empty(), "a jacket alone won't do after days")
	b.tidy(1000.0 + 86400.0 * (float(agency.files) + 1.0))
	check(files.is_empty(), "and one day it is forgotten")
	b.close(b.report(_crime("killing", a), 0.0), true, 1000.0)
	b.forget(a)
	check(files.is_empty(), "or when they are caught")
