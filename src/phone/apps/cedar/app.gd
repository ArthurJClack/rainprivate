extends "res://src/phone/app.gd"
## Cedar Federal: what is in the account, what went in and out, money to other players, and cash over the counter when one stands
## at a branch while it is open. The account: src/economy/bank.gd. And the account a crew has together: src/economy/crew.gd.

const Crew := preload("res://src/economy/crew.gd")
const Streets := preload("res://src/roads/streets.gd")

var sum := 0                       # our own
var log_: Array = []
var today: Array = [0, 0]          # out of and into machines
var crew: Dictionary = {}          # {sum, names: [...], log, ask: [who, sum, is it us] or []}, {}: in none
var asks := ""                     # who wants us in theirs
var _branches: Array = []          # doors
var _invited: Dictionary = {}      # host: peer -> [crew's id, by whom]


func start() -> void:
	Events.money_changed.connect(_moved)
	if phone.residents != null:
		var doors: Array = phone.residents.walks.doors
		for i in doors.size():
			if doors[i].use == "offices" and Bank.is_branch(String(doors[i].get("name", ""))):
				_branches.append(i)


func stop() -> void:
	Events.money_changed.disconnect(_moved)


func welcome(peer: int) -> void:
	var a := Bank.account(peer)
	var key := Wallet.key_of(peer)
	var c := Crew.of(key)
	var ours := {}
	if not c.is_empty():
		var ask: Dictionary = c.ask
		if not ask.is_empty() and Clock.game_s > float(ask.till):
			c.ask = {}
			ask = {}
		ours = {"sum": c.sum, "names": (c.names as Dictionary).values(), "log": c.log, "ask": [] if ask.is_empty() else [c.names[ask.by], ask.sum, ask.by == key]}
	phone.say(peer, id, "account", [a.sum, a.log, [int(a.get("atm_out", 0)), int(a.get("atm_in", 0))], ours, _invited[peer][1] if _invited.has(peer) else ""])


## Everybody in that crew who is here hears of it. but: not this one.
func _all_of(c: Dictionary, text: String = "", but: String = "") -> void:
	for p: int in phone.players.bodies:
		var key := Wallet.key_of(p)
		if (c.names as Dictionary).has(key):
			welcome(p)
			if text != "" and key != but:
				phone.buzz(p, id, "Cedar Federal", text, ["go", "crew"])


func _moved(peer: int, kind: StringName, _by: int, _why: StringName) -> void:
	if Net.is_host() and kind == &"bank":
		welcome(peer)


func got(_what: String, x: Variant) -> void:
	sum = int(x[0])
	log_ = x[1]
	today = x[2]
	crew = x[3]
	asks = String(x[4])


## The branch we stand at, or -1.
func _at(at: Vector3) -> int:
	for i: int in _branches:
		if (phone.residents.walks.door(i) as Vector3).distance_to(at) < float(row.reach):
			return i
	return -1


static func _mates() -> Array:
	return Net.players.keys().filter(func(p: int) -> bool: return p != Net.my_peer())


func page(name: String, arg: Variant) -> Dictionary:
	match name:
		"home":
			var out: Array = [big(money(sum), "In your account. %s on you" % money(int(phone.money)))]
			var here := _at(phone.at())
			if here >= 0 and Bank.is_open():
				out.append(button("Put cash in", ["go", "counter", 1]))
				out.append(button("Take cash out", ["go", "counter", -1]))
			else:
				out.append(line("Cash in and out", "The branch is closed. 9 to 5, not on Sundays" if here >= 0 else "At any branch, 9 to 5", ">", ["go", "branches"]))
			if not _mates().is_empty():
				out.append(line("Send money", "To anybody in town with a phone", ">", ["go", "send"]))
			if phone.cash != null and not phone.cash.all.is_empty():
				out.append(line("Cash machines", "%s more out today" % money(maxi(int(phone.cash.table().atm.out_day) - int(today[0]), 0)), ">", ["go", "machines"]))
			out.append(line("Crew account", "%s wants you in" % asks if asks != "" else ("%s asks for %s" % [crew.ask[0], money(int(crew.ask[1]))] if not crew.is_empty() and not (crew.ask as Array).is_empty() else ("One account, all of you" if crew.is_empty() else ", ".join(crew.names))), money(int(crew.sum)) if not crew.is_empty() else ">", ["go", "crew"], asks != ""))
			out.append(head("Lately"))
			for x: Array in log_:
				out.append(line(String(x[1]), ago(float(x[0])), ("+" if int(x[2]) > 0 else "") + money(int(x[2])), [], int(x[2]) > 0))
			return {"title": "Cedar Federal", "rows": out}
		"machines":
			if phone.cash == null:
				return {}
			var me: Vector3 = phone.at()
			var list: Array = phone.cash.all.map(func(a: Object) -> Array: return [(a.at as Vector3).distance_to(me), a])
			list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			var out: Array = [words("A machine gives %s and takes %s a day. It has a camera, and we keep what it sees." % [money(int(phone.cash.table().atm.out_day)), money(int(phone.cash.table().atm.in_day))])]
			for x: Array in list.slice(0, 12):
				out.append(line(title(String(x[1].place)), Streets.place(phone.town.graph, x[1].at) + (", no fee" if x[1].branch else ""), far(float(x[0])), ["route", x[1].at]))
			return {"title": "Cash machines", "rows": out}
		"crew":
			return {"title": "Crew account", "rows": _crew()}
		"crew_move":
			var way := int(arg)
			if crew.is_empty():
				return {}
			var have := sum if way > 0 else int(crew.sum)
			var out: Array = [big(money(have), "In your account" if way > 0 else "In the crew's account")]
			for n: float in row.sums:
				out.append(button(money(int(n)), ["ask", "crew_move", int(n) * way], int(n) > have))
			out.append(button("All of it", ["ask", "crew_move", have * way], have <= 0))
			return {"title": "Put money in" if way > 0 else "Take money out", "rows": out}
		"crew_invite":
			return {"title": "Who?", "empty": "Nobody else is around.", "rows": _mates().map(func(p: int) -> Dictionary: return line(phone.name_of(p), "", ">", ["ask", "crew_invite", p]))}
		"counter":
			var way := int(arg)
			var have: int = phone.money if way > 0 else sum
			var out: Array = [big(money(have), "On you" if way > 0 else "In your account")]
			for n: float in row.sums:
				out.append(button(money(int(n)), ["ask", "cash", int(n) * way], int(n) > have))
			out.append(button("All of it", ["ask", "cash", have * way], have <= 0))
			return {"title": "Put cash in" if way > 0 else "Take cash out", "rows": out}
		"branches":
			var list := _branches.map(func(i: int) -> Array: return [(phone.residents.walks.door(i) as Vector3).distance_to(phone.at()), i])
			list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			return {"title": "Branches and partners", "empty": "None on this map.", "rows": list.slice(0, 12).map(func(x: Array) -> Dictionary:
				return line(title(String(phone.residents.walks.doors[x[1]].name)), Streets.place(phone.town.graph, phone.residents.walks.door(x[1])), far(float(x[0])), ["route", phone.residents.walks.door(x[1])]))}
		"send":
			return {"title": "Send money", "empty": "Nobody else is around.", "rows": _mates().map(func(p: int) -> Dictionary: return line(phone.name_of(p), "", ">", ["go", "send_to", p]))}
		"send_to":
			if not Net.players.has(int(arg)):
				return {}
			var out: Array = [big(money(sum), "For %s" % phone.name_of(int(arg)))]
			for n: float in row.sums:
				out.append(button(money(int(n)), ["ask", "send", [int(arg), int(n)]], int(n) > sum))
			return {"title": "Send money", "rows": out}
	return {}


func _crew() -> Array:
	var out: Array = []
	if crew.is_empty():
		if asks != "":
			out.append(big(asks, "wants you in their crew"))
			out.append(button("I'm in", ["ask", "crew_answer", true]))
			out.append(button("No", ["ask", "crew_answer", false]))
		out.append(words("Everybody can put money in, and take %s a day out. For more than that somebody else in the crew has to say yes." % money(int(Crew.row().alone))))
		if asks == "":
			out.append(button("Open one", ["ask", "crew_open", null]))
		return out
	out.append(big(money(int(crew.sum)), ", ".join(crew.names)))
	var ask: Array = crew.ask
	if not ask.is_empty():
		out.append(words("Waiting for somebody to say yes to %s." % money(int(ask[1])) if bool(ask[2]) else "%s wants to take out %s." % [ask[0], money(int(ask[1]))]))
		if not bool(ask[2]):
			out.append(button("Yes", ["ask", "crew_ok", true]))
		out.append(button("Never mind" if bool(ask[2]) else "No", ["ask", "crew_ok", false]))
	out.append(button("Put money in", ["go", "crew_move", 1]))
	out.append(button("Take money out", ["go", "crew_move", -1]))
	if not _mates().is_empty():
		out.append(line("Ask somebody in", "", ">", ["go", "crew_invite"]))
	out.append(head("Lately"))
	for x: Array in crew.log:
		out.append(line(String(x[1]), ago(float(x[0])), "" if int(x[2]) == 0 else ("+" if int(x[2]) > 0 else "") + money(int(x[2])), [], int(x[2]) > 0))
	out.append(button("Close it" if (crew.names as Array).size() == 1 else "Leave the crew", ["ask", "crew_leave", null]))
	return out


func pages() -> Array:
	var out: Array = [["machines", null], ["crew", null], ["crew_invite", null], ["home", null], ["counter", 1], ["counter", -1], ["branches", null], ["send", null]]
	for p: int in _mates():
		out.append(["send_to", p])
	return out


func asked(peer: int, what: String, arg: Variant) -> void:
	var says := ""
	match what:
		"cash":
			if not arg is int or arg == 0:
				return
			if _at((phone.players.bodies[peer] as Body).at()) < 0 or not Bank.is_open():
				says = "You have to be at a branch, while it is open"
			else:
				says = Bank.counter(peer, arg)
		"send":
			if not arg is Array or (arg as Array).size() != 2 or not arg[0] is int or not arg[1] is int or arg[0] == peer or not phone.players.bodies.has(arg[0]):
				return
			says = Bank.send(peer, arg[0], arg[1], phone.name_of(peer), phone.name_of(arg[0]))
			if says == "":
				phone.buzz(arg[0], id, "Cedar Federal", "%s sent you %s" % [phone.name_of(peer), money(arg[1])], ["go", "home"])
				says = "Sent"
		_:
			says = _crew_asked(peer, what, arg)
	if says != "":
		phone.buzz(peer, id, "Cedar Federal", says)


## Host. What they are told about it.
func _crew_asked(peer: int, what: String, arg: Variant) -> String:
	var key := Wallet.key_of(peer)
	var name: String = phone.name_of(peer)
	var c := Crew.of(key)
	match what:
		"crew_open":
			_all_of(Crew.found(key, name))
			return ""
		"crew_answer":
			if not _invited.has(peer):
				return ""
			var to: Array = Crew.all().filter(func(x: Dictionary) -> bool: return int(x.id) == int(_invited[peer][0]))
			_invited.erase(peer)
			if arg != true or to.is_empty():
				welcome(peer)
				return ""
			var wrong := Crew.join(to[0], key, name)
			_all_of(to[0], "%s is in the crew" % name if wrong == "" else "", key)
			welcome(peer)
			return wrong
	if c.is_empty():
		return ""
	match what:
		"crew_invite":
			if not arg is int or arg == peer or not phone.players.bodies.has(arg):
				return ""
			if not Crew.of(Wallet.key_of(arg)).is_empty():
				return "They are in a crew already"
			_invited[arg] = [c.id, name]
			welcome(arg)
			phone.buzz(arg, id, "Cedar Federal", "%s wants you in their crew account" % name, ["go", "crew"])
			return "Asked"
		"crew_leave":
			Crew.leave(key)
			_all_of(c, "%s left the crew" % name)
			welcome(peer)
		"crew_ok":
			var ask: Dictionary = c.ask
			var by := Crew.answer(key, arg == true)
			if by != "":
				_all_of(c, "%s said %s to %s" % [name, "yes" if arg == true else "no", money(int(ask.sum))], key)
		"crew_move":
			if not arg is int or arg == 0:
				return ""
			if arg > 0:
				var wrong := Crew.put(peer, arg)
				_all_of(c)
				return wrong
			var says := Crew.take(key, -arg)
			_all_of(c, "%s wants to take out %s" % [name, money(-arg)] if says == "?" else "", key)
			return "Somebody else in the crew has to say yes first" if says == "?" else says
	return ""
