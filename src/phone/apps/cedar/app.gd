extends "res://src/phone/app.gd"
## Cedar Federal: what is in the account, what went in and out, money to other players, and cash over the counter when one stands
## at a branch while it is open. The account: src/economy/bank.gd.

const Streets := preload("res://src/roads/streets.gd")

var sum := 0                       # our own
var log_: Array = []
var _branches: Array = []          # doors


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
	phone.say(peer, id, "account", [a.sum, a.log])


func _moved(peer: int, kind: StringName, _by: int, _why: StringName) -> void:
	if Net.is_host() and kind == &"bank":
		welcome(peer)


func got(_what: String, x: Variant) -> void:
	sum = int(x[0])
	log_ = x[1]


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
			out.append(head("Lately"))
			for x: Array in log_:
				out.append(line(String(x[1]), ago(float(x[0])), ("+" if int(x[2]) > 0 else "") + money(int(x[2])), [], int(x[2]) > 0))
			return {"title": "Cedar Federal", "rows": out}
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


func pages() -> Array:
	var out: Array = [["home", null], ["counter", 1], ["counter", -1], ["branches", null], ["send", null]]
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
	if says != "":
		phone.buzz(peer, id, "Cedar Federal", says)
