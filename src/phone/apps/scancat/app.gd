extends "res://src/phone/app.gd"
## ScanCat: the police radio in writing. For free it is the city's own dispatcher, a while behind and without saying where; who
## pays hears every agency at once, sees where, and can have it buzz for what is near. The lines come from src/police/radio.gd.

const Streets := preload("res://src/roads/streets.gd")

var log_: Array = []               # ours: [who, text, game s, [x, z] or []] newest first
var until := 0.0                   # game s it is paid until
var alerts := false
var _late: Array = []              # host: [play s, line], for those who don't pay
var _recent: Array = []            # host: [[line, all of it or only the free part], ...] for who comes later


func start() -> void:
	if phone.police != null:
		phone.police.radio.spoke.connect(_spoke)


func stop() -> void:
	if phone.police != null and phone.police.radio.spoke.is_connected(_spoke):
		phone.police.radio.spoke.disconnect(_spoke)


func _pays(peer: int) -> bool:
	return Clock.game_s < float(phone.rec(peer, id).get("until", 0.0))


func welcome(peer: int) -> void:
	var r: Dictionary = phone.rec(peer, id)
	phone.say(peer, id, "me", [float(r.get("until", 0.0)), bool(r.get("alerts", false))])


func _spoke(c: RefCounted, from: String, text: String, what: String) -> void:
	var at: Vector3 = c.get(&"last") if c.get(&"last") != Vector3.ZERO else c.get(&"at")
	var x := [from, text, Clock.game_s, [at.x, at.y, at.z]]
	for peer: int in phone.there():
		if _pays(peer):
			phone.say(peer, id, "line", x)
			if bool(phone.rec(peer, id).get("alerts", false)) and what == "radio_call" and (phone.players.bodies[peer] as Body).at().distance_to(at) < float(row.near):
				phone.buzz(peer, id, "Near you", text, ["go", "home"])
	if int(c.get(&"force")) == 0 and (row.free as Array).has(what):
		_late.append([Clock.play_s + float(row.late), [from, text, Clock.game_s, []]])


func second() -> void:
	while not _late.is_empty() and Clock.play_s > float(_late[0][0]):
		var x: Array = _late.pop_front()[1]
		for peer: int in phone.there():
			if not _pays(peer):
				phone.say(peer, id, "line", x)


func asked(peer: int, what: String, arg: Variant) -> void:
	var r: Dictionary = phone.rec(peer, id)
	match what:
		"pay":
			if not Bank.pay(peer, int(row.price), "ScanCat Pro"):
				phone.buzz(peer, id, "ScanCat", "Your bank said no. Pro is %s" % money(int(row.price)))
				return
			r.until = maxf(float(r.get("until", 0.0)), Clock.game_s) + float(row.days) * 86400.0
		"alerts": r.alerts = bool(arg)
		_: return
	welcome(peer)


func got(what: String, x: Variant) -> void:
	if what == "me":
		until = float(x[0])
		alerts = bool(x[1])
	else:
		log_.push_front(x)
		log_.resize(mini(log_.size(), int(row.keep)))


func page(name: String, arg: Variant) -> Dictionary:
	var pro := Clock.game_s < until
	match name:
		"home":
			var out: Array = []
			if pro:
				out.append(line("Buzz for calls near me", "Pro until %s" % Clock.DAY_NAMES[int(until / 86400.0) % 7].capitalize(), "On" if alerts else "Off", ["ask", "alerts", not alerts], true))
			else:
				out.append(line("Get Pro", "Every agency, live, and where", money(int(row.price)), ["go", "pro"]))
			for i in log_.size():
				var x: Array = log_[i]
				out.append(post(title(String(x[0])) if not String(x[0]).contains("PHPB") else String(x[0]), "", String(x[1]), ago(float(x[2])), "Show where" if not (x[3] as Array).is_empty() else "", ["go", "call", [x[1], x[3]]] if not (x[3] as Array).is_empty() else []))
			return {"title": "ScanCat", "rows": out, "empty": "", "foot": "Quiet out there." if log_.is_empty() else ""}
		"pro":
			return {"title": "ScanCat Pro", "rows": [big(money(int(row.price)), "For %d days" % int(row.days)), words("Free is the city's dispatcher, %d seconds behind. Pro is everybody: units, sheriff, state patrol, the moment they say it. Tap a call to see where." % int(row.late)), button("Pay from my account", ["ask", "pay"], pro)]}
		"call":
			var at := Vector3(float(arg[1][0]), float(arg[1][1]), float(arg[1][2]))
			return {"title": "Call", "rows": [words(String(arg[0])), line(Streets.place(phone.town.graph, at), "Around there", far(at.distance_to(phone.at()))), button("Take me there", ["route", at])]}
	return {}


func pages() -> Array:
	var out: Array = [["home", null], ["pro", null]]
	for x: Array in log_:
		if not (x[3] as Array).is_empty():
			out.append(["call", [x[1], x[3]]])
			break
	return out
