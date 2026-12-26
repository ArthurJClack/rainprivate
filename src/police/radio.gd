extends RefCounted
## The police radio, on the host: every so often it looks at the open cases, and puts into words what changed. Whoever can hear
## it gets the line: near an officer, in one of their cars, or when it is about them. Lines: data/police/lines.json, radio_*.

const Streets := preload("res://src/roads/streets.gd")
const Memory := preload("res://src/pop/memory.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Models := preload("res://src/vehicles/models.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Book := preload("res://src/police/book.gd")
signal spoke(c: Book.Case, from: String, text: String, what: String)      # whoever can hear it or not: src/phone/apps/scancat

const EVERY := 10                  # ticks
const EAR := 13.0                  # m an officer's radio is heard

var police: Node
var said: Array = []               # the last lines, [who, text], for tests
var _knew: Dictionary = {}         # case -> what was said of it: {state, units, here, level, desc, seen}


func tick() -> void:
	var there := {}
	for c: Book.Case in police.cases():
		there[c] = true
		var k: Dictionary = _knew.get_or_add(c, {"state": Book.State.OPEN, "units": [], "here": false, "level": 0, "desc": 0, "trail": 0.0})
		var t: float = police.now()
		var knows := c.desc.size() + c.car.size()
		if c.level != int(k.level) and not c.units.is_empty():
			if c.state == Book.State.OPEN and int(k.level) == 0:
				_say(c, "", "radio_call")
			elif int(k.level) != 0:
				_say(c, "", "radio_worse")
			k.level = c.level
			k.desc = knows
		for u: Object in c.units:
			if not (k.units as Array).has(u):
				(k.units as Array).append(u)
				if c.state != Book.State.CHASE:
					_say(c, _name(u), "radio_going")
		if c.here >= 0.0 and not bool(k.here):
			k.here = true
			if c.state != Book.State.CHASE:
				_say(c, _name(c.units[0] if not c.units.is_empty() else null), "radio_there")
		if int(k.level) != 0 and knows > int(k.desc) and c.state != Book.State.CHASE:
			k.desc = knows
			_say(c, "", "radio_looks")
		if c.state != int(k.state):
			if c.state == Book.State.CHASE:
				_say(c, _name(c.units[0] if not c.units.is_empty() else null), "radio_car" if _drives(c) else "radio_foot")
				k.trail = t
			elif c.state == Book.State.SEARCH:
				_say(c, _name(c.units[0] if not c.units.is_empty() else null), "radio_lost")
			k.state = c.state
		elif c.state == Book.State.CHASE and t - float(k.trail) > 11.0:
			k.trail = t
			_say(c, _name(c.units[0] if not c.units.is_empty() else null), "radio_still")
	for c: Book.Case in _knew.keys():
		if not there.has(c):
			var k: Dictionary = _knew[c]
			_knew.erase(c)
			if int(k.level) != 0:
				_say(c, "", {"caught": "radio_caught", "lost": "radio_over", "left": "radio_left"}.get(c.why, "radio_nothing"))


func _name(u: Object) -> String:
	if u == null:
		return ""
	return "UNIT %d" % u.nr if u.force.n == 0 else "%s %d" % [u.force.row.short, u.nr]


## One agency tells another: heard where the first one's radio is.
func handed(c: Book.Case, x: Book.Case, _to: RefCounted) -> void:
	_say(c, "", "radio_handoff", {"to": String(police.forces[x.force].row.short)})


## The crime center has put two and two together.
func center(c: Book.Case) -> void:
	_say(c, "CRIME CENTER", "radio_center", {}, true)


## Whole numbers people say.
static func feet(m: float) -> String:
	var ft := m * 3.28084
	return "%d ft" % (ceili(ft / 100.0) * 100) if ft < 2600.0 else "%.1f miles" % (ft / 5280.0)


func _drives(c: Book.Case) -> bool:
	for id: int in c.suspects:
		var b: Body = police._body(id)
		if b != null and b.mode == Body.Mode.RIDE:
			return true
	return false


## In words: the way someone goes.
static func toward(v: Vector3) -> String:
	if Vector2(v.x, v.z).length() < 0.8:
		return ""
	return ["east", "southeast", "south", "southwest", "west", "northwest", "north", "northeast"][posmod(roundi(atan2(v.z, v.x) / (PI / 4.0)), 8)]


## "a blue Halden Marquess"
static func car_words(car: Dictionary) -> String:
	if car.is_empty():
		return ""
	var row := Models.row(String(car.model))
	var hex := String((row.colors as Array)[posmod(int(car.color), (row.colors as Array).size())]) if row.has("colors") else ""
	return ("%s %s" % [color_word(Color(hex)), row.name] if hex != "" else String(row.name))


static func color_word(c: Color) -> String:
	if c.s < 0.16 or c.v < 0.2:
		return "black" if c.v < 0.24 else ("gray" if c.v < 0.72 else "white")
	var h := c.h * 360.0
	if h < 16.0 or h > 340.0:
		return "red" if c.v > 0.4 else "maroon"
	if h < 48.0:
		return "tan" if c.s < 0.5 and c.v > 0.5 else ("orange" if c.v > 0.7 else "brown")
	return "yellow" if h < 70.0 else ("green" if h < 170.0 else ("blue" if h < 262.0 else "purple"))


func _say(c: Book.Case, who: String, what: String, more: Dictionary = {}, all: bool = false) -> void:
	var list: Array = police._lines[what]
	var text := String(list[randi() % list.size()])
	var looks := Memory.words(c.desc) if c.desc.has("top") or c.desc.has("build") else ""
	var car := car_words(c.car)
	if looks != "" and car != "":
		looks += ", in a " + car
	elif car != "":
		looks = "a " + car
	var dir := toward(c.vel)
	if looks == "" and text.contains("{desc}"):
		text = String((police._lines.radio_blank as Array)[0])
	text = text.format(more).format({"what": String((police._lines.radio_words as Dictionary).get(c.what + ("_sea" if Models.boat(String(c.car.get("model", ""))) else ""), (police._lines.radio_words as Dictionary).get(c.what, c.what.replace("_", " ")))),
		"at": place(c.last if what in ["radio_car", "radio_foot", "radio_lost", "radio_still", "radio_handoff", "radio_left", "radio_cam", "radio_plate", "radio_tracker"] else c.at), "desc": looks, "dir": "heading " + dir if dir != "" else "standing still"})
	var from := who if who != "" else ("DISPATCH" if c.force == 0 else "%s DISPATCH" % police.forces[c.force].row.short)
	said.append([from, text])
	spoke.emit(c, from, text, what)
	if said.size() > 40:
		said.pop_front()
	for peer: int in police.players.bodies:
		if all or hears(peer, c):
			Net.calls.send(&"radio", [from, text], peer)


## Where that is, in words.
func place(at: Vector3) -> String:
	var name := Streets.place(police.town.graph, at)
	return name if not police.flotilla.at_sea(at) or name == "" else "the water off " + name.get_slice(" and ", 0).get_slice(" near ", 0)


func hears(peer: int, c: Book.Case) -> bool:
	var id := Players.id_of(peer)
	var b: Body = police.players.bodies[peer]
	if c.suspects.has(id) or police.heat_of(peer) >= c.level:
		return true
	if b.mode == Body.Mode.RIDE and police.cars.rows.has(b.ride) and Models.row((police.cars.rows[b.ride] as Cars.Row).model).shape.get("police", false):
		return true
	for u: Object in police.units:
		for o: Object in u.crew:
			if o.body != null and (o.body as Body).at().distance_to(b.at()) < EAR:
				return true
	return false
