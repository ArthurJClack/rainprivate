extends "res://src/phone/app.gd"
## Curbline: a cab to where one stands. It drives here through the traffic like any other, honks and waits a while. The driving is
## src/traffic/fares.gd; where it goes from here is wherever our map points, so the places here only set that.

const Streets := preload("res://src/roads/streets.gd")
const Fares := preload("res://src/traffic/fares.gd")

var cab: Array = []                # ours: [car, Fares.S, m it still has to drive, where it is], [] = none ordered
var why := ""                      # ours: why none comes, a key of row.no
var _had: Dictionary = {}          # host: peer -> what they were last told


# ------------------------------------------------------------------------------------------------------------ the host
func asked(peer: int, what: String, _arg: Variant) -> void:
	if phone.fares == null:
		return
	match what:
		"order": phone.say(peer, id, "no", String(phone.fares.order(peer)))
		"cancel":
			phone.fares.cancel(peer)
			_had.erase(peer)
			phone.say(peer, id, "cab", [])
			return
		_: return
	_tell(peer)


func second() -> void:
	if phone.fares == null:
		return
	for peer: int in phone.there():
		_tell(peer)
	for peer: int in _had.keys():
		if not phone.players.bodies.has(peer):
			_had.erase(peer)


func _tell(peer: int) -> void:
	var one: Fares.Ride = phone.fares.ordered(peer)
	var had: Array = _had.get(peer, [])
	var now: Array = []
	if one != null:
		var r: Fares.Cars.Row = phone.fares.cars.rows.get(one.id)
		now = [one.id, one.state, roundf(phone.fares.still(one)), r.at.round() if r != null else (had[3] if had.size() == 4 else one.to)]
	if now == had:
		return
	_had[peer] = now
	phone.say(peer, id, "cab", now)
	if not now.is_empty() and int(now[1]) == Fares.S.WAITS and (had.is_empty() or int(had[1]) != Fares.S.WAITS):
		_buzz(peer, row.here, int(now[0]), now[3])
	elif now.is_empty() and (phone.players.bodies[peer] as Body).ride != int(had[0]):
		_buzz(peer, row.left, int(had[0]), had[3])


func _buzz(peer: int, words_: Array, car: int, at: Vector3) -> void:
	phone.buzz(peer, id, String(words_[0]), String(words_[1]).format({"name": _driver(car), "at": Streets.place(phone.town.graph, at)}), ["go", "home"])


func _driver(car: int) -> String:
	return String(row.drivers[posmod(car, (row.drivers as Array).size())])


# --------------------------------------------------------------------------------------------------------------- our end
func got(what: String, x: Variant) -> void:
	if what == "no":
		why = String(x)
	else:
		cab = x
		if not cab.is_empty():
			why = ""


func badge() -> int:
	return int(not cab.is_empty() and int(cab[1]) == Fares.S.WAITS)


func page(_name: String, _arg: Variant) -> Dictionary:
	var out: Array = []
	var c: Dictionary = Fares.table().cab
	if not cab.is_empty():
		var waits := int(cab[1]) == Fares.S.WAITS
		out.append(big("It's here" if waits else "%d min" % maxi(ceili(float(cab[2]) / float(row.pace) / 60.0), 1), "%s, yellow cab, %s away" % [_driver(int(cab[0])), far((cab[3] as Vector3).distance_to(phone.at()))]))
		out.append(button("Cancel", ["ask", "cancel"]))
	else:
		if why != "":
			out.append(words(String(row.no[why])))
		out.append(button("Send a cab here", ["ask", "order"]))
	var to: Vector3 = phone.lookout.call(&"goal") if phone.lookout != null else Vector3.INF
	if to != Vector3.INF:
		out.append(line("Going to", Streets.place(phone.town.graph, to) if phone.town != null else "", "~" + money(int(c.base) + int(float(phone.lookout.left) / 1000.0 * float(c.km))), [], true))
	else:
		out.append(head("Where to"))
	if phone.home != null and (phone.home.room.at as Vector3).distance_to(phone.at()) > 60.0:
		out.append(line("The room", "Home", far((phone.home.room.at as Vector3).distance_to(phone.at())), ["route", phone.home.room.at]))
	out.append(line("Find a place", "", ">", ["app", "waypoint", "find", null]))
	out.append(words(String(row.about).format({"base": money(int(c.base)), "mile": money(roundi(float(c.km) * 1.609))})))
	return {"title": "Curbline", "map": true, "rows": out}
