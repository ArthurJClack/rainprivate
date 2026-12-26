extends "res://src/phone/app.gd"
## Lineup: where the street races start, what they cost, how long they are and our best time. src/races/races.gd knows all of it.

const RaceHud := preload("res://src/ui/race_hud.gd")


func page(name_: String, arg: Variant) -> Dictionary:
	var races: Node = phone.races
	if races == null or (races.meets as Dictionary).is_empty():
		return {"title": "Lineup", "rows": [], "empty": String(row.none)}
	if name_ == "race" and (races.meets as Dictionary).has(arg):
		return _one(races, String(arg))
	var out: Array = []
	var list: Array = (races.meets as Dictionary).keys()
	list.sort_custom(func(a: String, b: String) -> bool: return _far(races, a) < _far(races, b))
	for id: String in list:
		var c: RefCounted = races.meets[id].course
		var best := float((races.mine.get("best", {}) as Dictionary).get(id, 0.0))
		out.append(line(String(c.row.name), "%s, %s%s" % [_kind(c), money(int(c.row.stake)), ", " + RaceHud.time(best) if best > 0.0 else ""], far(_far(races, id)), ["go", "race", id], _there(races, id)))
	out.append(words(String(row.about)))
	return {"title": "Lineup", "rows": out}


func _one(races: Node, id: String) -> Dictionary:
	var c: RefCounted = races.meets[id].course
	var best := float((races.mine.get("best", {}) as Dictionary).get(id, 0.0))
	var wins := int((races.mine.get("wins", {}) as Dictionary).get(id, 0))
	var out: Array = [big(money(int(c.row.stake)) + " in", "%s, %s" % [_kind(c), far(c.total())])]
	out.append(words(String(c.row.about)))
	out.append(line("Best time", "", RaceHud.time(best) if best > 0.0 else "none"))
	out.append(line("Won", "", str(wins)))
	out.append(line("At the line", "", String(row.now if _there(races, id) else row.empty)))
	if c.row.get("pinks", false):
		out.append(words(String(row.pinks)))
	out.append(button("Take me there", ["route", c.at(18.0), String(c.row.name)]))
	return {"title": String(c.row.name), "map": true, "rows": out}


func pages() -> Array:
	var out: Array = [["home", null]]
	if phone.races != null:
		for id: String in phone.races.meets:
			out.append(["race", id])
	return out


func _kind(c: RefCounted) -> String:
	return "%d laps" % c.laps if c.loop else String(row.kinds[String(c.row.kind)])


func _far(races: Node, id: String) -> float:
	return (races.meets[id].course.start() as Vector3).distance_to(phone.at())


func _there(races: Node, id: String) -> bool:
	return not ((races.word.get(id, [0, 0, "", [], []]) as Array)[3] as Array).is_empty()
