extends "res://src/phone/app.gd"
## Slackwater: what smuggled goods go for in which neighborhood, what is going on that moves it, buyers who asked for something,
## and the suppliers we know. All of it is what src/smuggling/runs.gd tells this machine; a press only asks the host for a buyer.

const Runs := preload("res://src/smuggling/runs.gd")
const Market := preload("res://src/smuggling/market.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Streets := preload("res://src/roads/streets.gd")
const Chart := preload("res://src/ui/chart.gd")
const NEWS := 0.12                 # a price this far off a usual day is worth a word

var _said: Dictionary = {}         # host: character -> [game s of the last word about news, {what they heard of: true}]


func start() -> void:
	if phone.runs != null:
		phone.runs.told.connect(_new)


func stop() -> void:
	if phone.runs != null and phone.runs.told.is_connected(_new):
		phone.runs.told.disconnect(_new)


func _new() -> void:
	phone.changed.emit(id)


# --------------------------------------------------------------------------------------------------------------------- host
func asked(peer: int, what: String, arg: Variant) -> void:
	if phone.runs == null:
		return
	match what:
		"meet":
			if arg is String and phone.runs.meet(peer, arg):
				phone.buzz(peer, id, Market.name_of(arg), "Somebody is on the way with a van. Load it and tell them that's all", [])
			else:
				phone.buzz(peer, id, "Slackwater", "Nobody there can come right now", [])
		"order":
			if not phone.runs.take_order(peer):
				phone.buzz(peer, id, "Slackwater", "They can't take it just now", [])
		"drop":
			phone.runs.give_up(peer)


## A buyer who asks for something, and now and then what is going on: only about goods they can get, and not while they are busy.
func second() -> void:
	if phone.runs == null or not Net.is_host():
		return
	for peer: int in phone.there():
		var key := Wallet.key_of(peer)
		if not phone.runs._of(key).is_empty() or phone.police != null and int(phone.police.heat_of(peer)) > 0:
			continue
		var o: Dictionary = phone.runs._orders(key).open
		if not o.is_empty() and not o.has("said"):
			o["said"] = true
			phone.buzz(peer, id, "%d %s, %s" % [int(o.n), String(Loads.rows[o.goods].short).to_lower(), money(int(o.pay))],
				"%s. Until %s" % [_corner(int(o.drop)), _hour(float(o.till))], ["go", "order", null])
			continue
		var s: Array = _said.get_or_add(key, [-1e9, {}])
		if Clock.game_s - float(s[0]) < float(Market.table.tips) * 3600.0 and Clock.game_s >= float(s[0]):
			continue
		for n: Dictionary in phone.runs.market.news:
			var sign_ := "%d %s %d" % [int(n.row), n.at, int(n.till)]
			var from: String = phone.runs.source(n.goods)
			if (s[1] as Dictionary).has(sign_) or not bool((Market.table.news.rows[int(n.row)] as Dictionary).get("up", false)) or phone.runs.level_of(key, from) == 0 or float(n.till) - Clock.game_s < 7200.0:
				continue
			s[0] = Clock.game_s
			s[1] = {sign_: true}
			phone.buzz(peer, id, String(Loads.rows[n.goods].short), Market.words(n), ["go", "good", n.goods])
			break


# --------------------------------------------------------------------------------------------------------------- our phone
static func _hour(game_s: float) -> String:
	return Chart.clock(game_s).get_slice(" ", 1) + " " + Chart.clock(game_s).get_slice(" ", 2)


## "1ST AND BIRCH" -> "1st and Birch".
static func _corner(drop: int) -> String:
	return title(String(Runs.table.drops[drop].name)).replace(" And ", " and ")


func badge() -> int:
	return int(phone.runs != null and not phone.runs.order.is_empty())


func _known() -> Array:
	var out: Array = []
	for sid: String in phone.runs.trust:
		if phone.runs.suppliers.has(sid):
			out.append_array(phone.runs.suppliers[sid].goods)
	return out


static func _swing(by: float) -> String:
	return "%s%d%%" % ["+" if by > 0.0 else "-", absi(roundi(by * 100.0))] if absf(by) >= NEWS else "As usual"


func page(name: String, arg: Variant) -> Dictionary:
	if phone.runs == null:
		return {"title": "Slackwater", "rows": [], "empty": "Nobody is buying around here."}
	match name:
		"home":
			return _home()
		"people":
			return _people()
		"good":
			return _good(String(arg)) if arg is String and phone.runs.market.from.has(arg) else {}
		"sell":
			return _sell(String(arg)) if arg is String and phone.runs.market.where.has(arg) else {}
		"order":
			return _order()
	return {}


func pages() -> Array:
	if phone.runs == null:
		return [["home", null]]
	var out: Array = [["home", null], ["people", null]]
	for g: String in _known():
		out.append(["good", g])
	for r: String in phone.runs.market.where:
		out.append(["sell", r])
	if not phone.runs.order.is_empty():
		out.append(["order", null])
	return out


const TABS := [["home", "Prices"], ["people", "People"]]


func _home() -> Dictionary:
	var m: Market = phone.runs.market
	var out: Array = []
	if not phone.runs.job.is_empty() and bool(phone.runs.job.get("own", false)):
		var j: Dictionary = phone.runs.job
		out.append(line("A buyer is waiting", _corner(int(j.drop)), ">", ["route", Vector3(float(j.x), float(j.y), float(j.z))], true))
		if int(j.done) == 0:
			out.append(end("Call it off", ["ask", "drop", null]))
	elif not phone.runs.order.is_empty():
		var o: Dictionary = phone.runs.order
		out.append(line("Wanted: %d %s" % [int(o.n), String(Loads.rows[o.goods].short).to_lower()], "%s, until %s" % [_corner(int(o.drop)), _hour(float(o.till))], money(int(o.pay)), ["go", "order", null], true))
	var known := _known()
	for n: Dictionary in m.news:
		if known.has(n.goods):
			out.append(line(String(Loads.rows[n.goods].short), Market.words(n), ">", ["go", "good", n.goods]))
	out.append(head("Best price right now"))
	for g: String in known:
		var b := m.best(g)
		out.append(line(String(Loads.rows[g].short), Market.name_of(b[0]), money(int(b[1])), ["go", "good", g], m.swing(b[0], g) > 0.3))
	return {"title": "Slackwater", "tabs": TABS, "rows": out}


func _good(g: String) -> Dictionary:
	var m: Market = phone.runs.market
	var list: Array = m.where.keys()
	list.sort_custom(func(a: String, b: String) -> bool: return m.price(a, g) > m.price(b, g))
	var out: Array = [big(money(m.price(list[0], g)), "a case in %s" % Market.name_of(list[0]))]
	for n: Dictionary in m.news:
		if n.goods == g:
			out.append(words("%s. Until %s." % [Market.words(n), _hour(float(n.till))]))
	var sid: String = phone.runs.source(g)
	if phone.runs.trust.has(sid):
		var up := Runs.level(float(phone.runs.trust[sid]))
		var p: Dictionary = phone.runs.suppliers[sid]
		out.append(line("From %s" % _name(sid), title(String(p.name)), money(m.cost(g, up)) if up > 0 else "Jobs only", ["route", Vector3(float(p.x), float(p.y), float(p.z))]))
	if float(Loads.rows[g].fresh) > 0.0:
		out.append(line("Keeps", "", "%s hours" % String.num(float(Loads.rows[g].fresh), 1).trim_suffix(".0")))
	out.append(head("What they pay"))
	for r: String in list:
		out.append(line(Market.name_of(r), _swing(m.swing(r, g)), money(m.price(r, g)), ["go", "sell", r]))
	return {"title": String(Loads.rows[g].short), "rows": out}


func _sell(r: String) -> Dictionary:
	var m: Market = phone.runs.market
	var out: Array = []
	for g: String in _known():
		out.append(line(String(Loads.rows[g].short), _swing(m.swing(r, g)), money(m.price(r, g)), ["go", "good", g]))
	var busy: bool = not phone.runs.job.is_empty()
	out.append(button("Finish your job first" if busy else "Get a buyer over there", ["ask", "meet", r], busy))
	out.append(words("They take anything you load into their van, at the price of that moment. Each case makes the next one worth less there for a while."))
	return {"title": Market.name_of(r), "rows": out}


func _order() -> Dictionary:
	var o: Dictionary = phone.runs.order
	if o.is_empty():
		return {}
	var m: Market = phone.runs.market
	var d: Dictionary = Runs.table.drops[int(o.drop)]
	var sid: String = phone.runs.source(o.goods)
	var p: Dictionary = phone.runs.suppliers[sid]
	var up := Runs.level(float(phone.runs.trust.get(sid, 0.0)))
	var out: Array = [big(money(int(o.pay)), "for %d %s" % [int(o.n), String(Loads.rows[o.goods].short).to_lower()]),
		line("Where", Market.name_of(String(d.in)), _corner(int(o.drop))), line("Until", "Late pays less", _hour(float(o.till))),
		line("From %s" % _name(sid), title(String(p.name)), "%s each" % money(m.cost(o.goods, up)), ["route", Vector3(float(p.x), float(p.y), float(p.z))])]
	if int(o.streak) > 0:
		out.append(line("In a row", "Each one pays more", str(int(o.streak))))
	var busy: bool = not phone.runs.job.is_empty()
	out.append(button("Finish your job first" if busy else "I'll bring them", ["ask", "order", null], busy))
	return {"title": "Wanted", "rows": out}


func _name(sid: String) -> String:
	return String((phone.apps.burnr.row.people as Dictionary).get(sid, {"name": "somebody"}).name)


func _people() -> Dictionary:
	var out: Array = []
	var at: Vector3 = phone.at()
	for sid: String in phone.runs.suppliers:
		var p: Dictionary = phone.runs.suppliers[sid]
		if not phone.runs.trust.has(sid):
			out.append(line("Somebody %s knows" % _name(String(p.after)), "They have to trust you first", "?"))
			break                          # one step ahead, no more
		var pts := float(phone.runs.trust[sid])
		var up := Runs.level(pts)
		var to := Vector3(float(p.x), float(p.y), float(p.z))
		out.append(line(_name(sid), "%s, %s" % [title(String(p.name)), far(to.distance_to(at))], ">", ["route", to]))
		var next := up + 1
		if next < (Runs.table.levels as Array).size():
			var more := float(Runs.table.levels[next]) - pts
			var runs_ := ceili(more - 0.001)
			out.append(line(String(row.levels[up]), "In %d: %s" % [runs_, String(row.gives[up])], "%d/%d" % [up + 1, (Runs.table.levels as Array).size()]))
		else:
			out.append(line(String(row.levels[up]), "", "%d/%d" % [up + 1, (Runs.table.levels as Array).size()]))
	return {"title": "Slackwater", "tabs": TABS, "rows": out}
