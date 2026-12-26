extends "res://src/phone/app.gd"
## Waypoint: the map, places by what they are or by name, and how to get there. Everything on it is known to this machine
## already, so nothing goes to the host but our mark (src/crew/crew.gd). Which way it picks is a setting, map/route.

const Cards := preload("res://src/economy/cards.gd")
const Streets := preload("res://src/roads/streets.gd")
const Trades := preload("res://src/core/trades.gd")

var hours: Dictionary = {}         # door -> Vector2: only the host makes them up
var pins: Array = []               # [Vector2, color] other apps put on the map


## Door, from and to in quarters of an hour: 4 bytes each.
func welcome(peer: int) -> void:
	if phone.residents == null or phone.residents.folk == null:
		return
	var all: Dictionary = phone.residents.folk.hours
	var b := PackedByteArray()
	for i: int in all:
		if String(_doors()[i].get("name", "")) != "":
			var n := b.size()
			b.resize(n + 4)
			b.encode_u16(n, i)
			b[n + 2] = clampi(roundi((all[i] as Vector2).x * 4.0), 0, 255)
			b[n + 3] = clampi(roundi((all[i] as Vector2).y * 4.0), 0, 255)
	phone.say(peer, id, "hours", b)


func got(_what: String, x: Variant) -> void:
	hours.clear()
	for n in range(0, (x as PackedByteArray).size(), 4):
		hours[(x as PackedByteArray).decode_u16(n)] = Vector2(x[n + 2], x[n + 3]) / 4.0


func _doors() -> Array:
	return phone.residents.walks.doors if phone.residents != null else []


## What it says over the door by now.
func _called(i: int) -> String:
	return String(_doors()[i].get("called", _doors()[i].name))


func _goal() -> Vector3:
	return phone.lookout.call(&"goal") if phone.lookout != null else Vector3.INF


## Doors of the houses where somebody plays today.
func _games() -> Dictionary:
	var out := {}
	if phone.firms != null:
		for p: RefCounted in phone.firms.vault.all:
			if Cards.plays(p.room.of, Clock.day()):
				out[p.room.door] = true
	return out


func _near(want: Callable) -> Array:
	return _near_of(func(i: int) -> bool: return want.call(_doors()[i]))


func _near_of(want: Callable) -> Array:
	var out: Array = []
	var at: Vector3 = phone.at()
	var doors := _doors()
	for i in doors.size():
		if String(doors[i].get("name", "")) != "" and want.call(i):
			out.append([(phone.residents.walks.door(i) as Vector3).distance_to(at), i])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out.filter(func(x: Array) -> bool: return float(x[0]) < float(row.far)).slice(0, int(row.near))


func _rows_of(list: Array) -> Array:
	return list.map(func(x: Array) -> Dictionary:
		return line(title(_called(int(x[1]))), "Open" if phone.residents.open.has(int(x[1])) else "Closed", far(float(x[0])), ["go", "place", int(x[1])], phone.residents.open.has(int(x[1]))))


## Those somebody stands at, then those where nobody is yet.
func _carts() -> Array:
	var out: Array = []
	for s: RefCounted in phone.stands.all if phone.stands != null else []:
		if (s.row as Dictionary).has("prop"):
			out.append([(s.at as Vector3).distance_to(phone.at()), s, int(s.who) != 0 and phone.stands.stands(s)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[2] == b[2] else bool(a[2]))
	return out.filter(func(x: Array) -> bool: return float(x[0]) < float(row.far)).slice(0, int(row.near)).map(func(x: Array) -> Dictionary:
		return line(title(String(x[1].row.sign)), "%s, $%d" % ["Open" if x[2] else "Closed", int(x[1].row.price)], far(float(x[0])), ["route", x[1].front()], bool(x[2])))


func _style() -> String:
	var s := String(Settings.value("map/route"))
	return s if (row.styles as Dictionary).has(s) else "fast"


func page(name: String, arg: Variant) -> Dictionary:
	match name:
		"home": return {"title": "Waypoint", "map": true, "rows": _home()}
		"find":
			var out: Array = [button("Search by name", ["type", "=search", "Name of the place"])]
			for k: String in row.finds:
				out.append(line(title(String(row.finds[k].label)), "", ">", ["go", "list", k]))
				if k == "food" and phone.stands != null:
					out.append(line("Food carts", "", ">", ["go", "carts"]))
			return {"title": "Find a place", "rows": out}
		"carts": return {"title": "Food carts", "empty": "None around here.", "rows": _carts()}
		"list":
			var f: Dictionary = row.finds[String(arg)]
			if f.has("cards"):
				var games := _games()
				return {"title": title(String(f.label)), "empty": "None around here.", "rows": _rows_of(_near_of(func(i: int) -> bool: return games.has(i)))}
			return {"title": title(String(f.label)), "empty": "None around here.", "rows": _rows_of(_near(func(d: Dictionary) -> bool:
				return (f.uses as Array).has(d.use) and ((f.words as Array).is_empty() or (f.words as Array).any(func(w: String) -> bool: return Trades.words(String(d.name)).contains(w)))))}
		"results":
			var want := String(arg).to_upper()
			return {"title": "\"%s\"" % arg, "empty": "Nothing by that name.", "rows": _rows_of(_near(func(d: Dictionary) -> bool: return Trades.both(String(d.name)).contains(want) or String(d.get("called", "")).contains(want)))}
		"place":
			var i := int(arg)
			var at: Vector3 = phone.residents.walks.door(i)
			var h: Variant = hours.get(i)
			var out: Array = [big(title(_called(i)), far(at.distance_to(phone.at())) + " away"), words(Streets.place(phone.town.graph, at) if phone.town != null else "")]
			if h is Vector2:
				out.append(words("%s, %s to %s" % ["Open now" if phone.residents.open.has(i) else "Closed", _hour((h as Vector2).x), _hour((h as Vector2).y)]))
			out.append(button("Take me there", ["route", at]))
			return {"title": "Place", "rows": out}
		"ways":
			var out: Array = []
			for k: String in row.styles:
				out.append(line(title(String(row.styles[k].name)), String(row.styles[k].sub), "", ["do", "style", k], k == _style()))
			out.append(head("Directions"))
			out.append(line("Turn by turn", "On the GPS while you drive", "On" if bool(Settings.value("map/turns")) else "Off", ["do", "turns"]))
			out.append(line("Voice", "Reads the turns out", "On" if bool(Settings.value("map/voice")) else "Off", ["do", "voice"]))
			return {"title": "How to get there", "rows": out}
	return {}


func _home() -> Array:
	var out: Array = []
	var to := _goal()
	if to != Vector3.INF:
		var next: Array = phone.lookout.call(&"next_turn")
		out.append(line("%s to go" % far(float(phone.lookout.left)), "%s, %s" % [String(next[1]).capitalize(), title(String(next[2]))] if not next.is_empty() else (Streets.place(phone.town.graph, to) if phone.town != null else ""), far(float(next[0])) if not next.is_empty() else "", [], true))
		if phone.crew != null and phone.crew.call(&"own") != Vector3.INF:
			out.append(button("Remove my mark", ["do", "unmark"]))
	out.append(line("Find a place", "", ">", ["go", "find"]))
	out.append(line("Way there", title(String(row.styles[_style()].name)), ">", ["go", "ways"]))
	if phone.home != null:
		out.append(line("The room", "Home", far((phone.home.room.at as Vector3).distance_to(phone.at())), ["route", phone.home.room.at]))
	if phone.garage != null:
		out.append(line("Lowtide Auto", "Under the viaduct", far((phone.garage.place() as Vector3).distance_to(phone.at())), ["route", phone.garage.place()]))
	if phone.theft != null and int(phone.theft.my_car) != 0 and phone.theft.my_at != Vector3.INF:
		out.append(line("My car", "Where it was last", far((phone.theft.my_at as Vector3).distance_to(phone.at())), ["route", phone.theft.my_at]))
	return out


static func _hour(h: float) -> String:
	var m := int(roundf(h * 60.0)) % 1440
	var n := m / 60
	return "%d%s %s" % [12 if n % 12 == 0 else n % 12, ":%02d" % (m % 60) if m % 60 != 0 else "", "AM" if n < 12 else "PM"]


func pages() -> Array:
	var out: Array = [["home", null], ["find", null], ["results", "RO"], ["ways", null], ["carts", null], ["place", _near(func(_d: Dictionary) -> bool: return true)[0][1]]]
	for k: String in row.finds:
		out.append(["list", k])
	return out


func did(what: String, arg: Variant) -> Array:
	match what:
		"style": Settings.put("map/route", String(arg))
		"voice": Settings.put("map/voice", not bool(Settings.value("map/voice")))
		"turns": Settings.put("map/turns", not bool(Settings.value("map/turns")))
		"unmark": phone.crew.call(&"put", Vector3.INF)
		"search": return ["go", "results", String(arg[0])]
	return []
