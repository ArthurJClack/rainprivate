extends "res://src/phone/app.gd"
## The part of Swapline with whole shops in it: what is for sale near us, and how our own are doing. Not an app by itself, the
## one beside it (app.gd) hands over what belongs here. The rules are src/economy/firms.gd's.

const Firms := preload("res://src/economy/firms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Streets := preload("res://src/roads/streets.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const LIST := 14                   # for sale at once on one page


func firms() -> Firms:
	return phone.firms


func _place(i: Variant) -> Vault.Place:
	return phone.vault.all[i] if i is int and int(i) >= 0 and int(i) < phone.vault.all.size() else null


func _where(p: Vault.Place) -> String:
	return Streets.place(phone.town.graph, p.room.at) if phone.town != null else ""


## Ours, best first come the ones close by.
func _offers() -> Array:
	var at: Vector3 = phone.at()
	var list: Array = phone.vault.all.filter(func(p: Vault.Place) -> bool: return firms().for_sale(p))
	list.sort_custom(func(a: Vault.Place, b: Vault.Place) -> bool: return a.room.at.distance_squared_to(at) < b.room.at.distance_squared_to(at))
	return list.slice(0, LIST)


func badge() -> int:
	return firms().mine.values().filter(func(r: Dictionary) -> bool: return int(r.ask) >= 0).size() if firms() != null else 0


# --------------------------------------------------------------------------------------------------------------- our phone
func page(_name: String, arg: Variant) -> Dictionary:
	if firms() == null or phone.vault == null:
		return {}
	return _list() if _name == "shops" else _shop(_place(arg))


func _list() -> Dictionary:
	var out: Array = []
	if not firms().mine.is_empty():
		out.append(head("Yours"))
		for i: int in firms().mine:
			var r: Dictionary = firms().mine[i]
			var p := _place(i)
			out.append(line(Firms.name_of(p), _state(p, r), money(int(r.today) + int(r.dirty)), ["go", "shop", i], int(r.ask) >= 0))
		out.append(head("For sale"))
	for p: Vault.Place in _offers():
		out.append(line(Firms.name_of(p), far(p.room.at.distance_to(phone.at())), money(Firms.price(p)), ["go", "shop", p.i]))
	return {"title": "Swapline", "rows": out, "empty": "Nobody is selling."}


func _state(p: Vault.Place, r: Dictionary) -> String:
	if float(r.shut) > Clock.game_s:
		return "The police have the books"
	return "Open" if phone.vault.is_open(p) else "Closed"


func _shop(p: Vault.Place) -> Dictionary:
	if p == null:
		return {}
	if firms().mine.has(p.i):
		return _own(p, firms().mine[p.i])
	if not firms().for_sale(p):
		return {"title": Firms.name_of(p), "rows": [words("Belongs to %s." % firms().taken[p.i] if firms().taken.has(p.i) else "Not for sale.")]}
	var sum := Firms.price(p)
	var inside: bool = p.room.holds(phone.at()) and phone.vault.staffed(p)
	var out: Array = [big(money(sum), Firms.name_of(p)), words("\"%s\"" % Firms.table().kinds[p.kind].text),
		line("On a normal day", "", money(roundi(Firms.day_of(p)))), line("Bills nobody asks about", "A day, over your own counter", money(Firms.books(p))),
		line("Go there", _where(p), ">", ["route", p.room.at])]
	out.append(button("Sign for %s" % money(sum) if inside else "Sign in the shop, while it's open", ["ask", "shop_buy", p.i], not inside or int(phone.apps.cedar.sum) < sum))
	return {"title": "For sale", "rows": out}


func _own(p: Vault.Place, r: Dictionary) -> Dictionary:
	var out: Array = [big(money(int(r.today) + int(r.dirty)), "So far today")]
	if int(r.ask) >= 0:
		var a: Dictionary = Firms.table().asks[int(r.ask)]
		out.append(bubble(String(a.text), false))
		for yes: bool in [true, false]:
			var x: Dictionary = a.yes if yes else a.no
			var sum := Firms.cost(p, float(x.get("cost", 0.0)))
			out.append(button(String(x.say) + (", %s" % money(sum) if sum > 0 else (", +%s" % money(-sum) if sum < 0 else "")), ["ask", "shop_say", [p.i, yes]], int(phone.apps.cedar.sum) < sum))
	out.append(line("Staff", ", ".join((r.staff as Array).map(func(x: Array) -> String: return x[1])), _state(p, r) if float(r.shut) <= Clock.game_s else "Closed", ["go", "shop_staff", p.i], not firms().willing.is_empty()))
	if int(r.dirty) > 0:
		out.append(line("In the books", "Clean at closing time", "%s of %s" % [money(int(r.dirty)), money(Firms.books(p))]))
	if not (r.under as Array).is_empty() or float(r.get("tip", 0.0)) > 0.0:
		var worth_ := 0
		var names := {}
		for x: Array in r.under:
			worth_ += int(x[1])
			names[title(String((Loads.rows.get(x[0], {}) as Dictionary).get("name", "")))] = true
		out.append(line("Under the counter", "The police are on their way" if float(r.get("tip", 0.0)) > 0.0 else ", ".join(names.keys()), money(worth_), [], float(r.get("tip", 0.0)) > 0.0))
	var days: Array = r.log
	for i in mini(days.size(), 3):
		out.append(line(["Last time", "Before that", "And before"][i], "", money(int(days[i]))))
	for u: String in Firms.table().ups:
		var row_: Dictionary = Firms.table().ups[u]
		var has: bool = (r.ups as Dictionary).has(u) and (float(r.ups[u]) == 0.0 or float(r.ups[u]) > Clock.game_s)
		var cost := Firms.cost(p, float(row_.cost))
		out.append(line(String(row_.name), String(row_.does), "Done" if has else money(cost), ["ask", "shop_up", [p.i, u]] if not has and int(phone.apps.cedar.sum) >= cost else [], has))
	out.append(line("Go there", _where(p), ">", ["route", p.room.at]))
	if bool(r.head):
		out.append_array(_sign(p))
	for k in (r.crew as Array).size():
		var me := bool(r.crew[k][1])
		if bool(r.head) or me:
			out.append(line("You" if me else String(r.crew[k][0]), "Partner, gets as much as everybody", "Leave" if me else "Remove", ["ask", "shop_part", [p.i, k]]))
		else:
			out.append(line(String(r.crew[k][0]), "Partner", ""))
	if not bool(r.head):
		out.append(words("%s owns it." % firms().taken.get(p.i, "Somebody")))
		return {"title": Firms.name_of(p), "rows": out}
	if (r.crew as Array).size() < int(Firms.table().partners) and not _others().is_empty():
		out.append(line("Take in a partner", "The keys and an equal share", ">", ["go", "shop_share", p.i]))
	out.append(button("Sell it for %s" % money(Firms.worth(r, p)), ["go", "shop_sell", p.i]))
	return {"title": Firms.name_of(p), "rows": out}


func _sign(p: Vault.Place) -> Array:
	var sum := Firms.cost(p, float(Firms.table().sign.cost))
	var out: Array = [line("New sign", "Your own name over the door", money(sum), ["type", "shop_sign", "What it says", p.i] if int(phone.apps.cedar.sum) >= sum else [])]
	var s: Array = firms().signs.get(p.i, [])
	if not s.is_empty():
		out.append(line("Letters", "", String(Firms.letters()[int(s[1])][0]), ["ask", "shop_paint", [p.i, 1]]))
		out.append(line("Colors", "", String(Firms.boards()[int(s[2])][0]), ["ask", "shop_paint", [p.i, 2]]))
	return out


func _others() -> Array:
	return Net.players.keys().filter(func(q: int) -> bool: return q != Net.my_peer())


func share(arg: Variant) -> Dictionary:
	var p := _place(arg)
	if p == null or firms() == null or not firms().mine.has(p.i):
		return {}
	return {"title": "Who?", "empty": "Nobody else is around.", "rows": _others().map(func(q: int) -> Dictionary: return line(phone.name_of(q), "", ">", ["ask", "shop_share", [p.i, q]]))}


func staff(arg: Variant) -> Dictionary:
	var p := _place(arg)
	if p == null or firms() == null or not firms().mine.has(p.i):
		return {}
	var out: Array = []
	for x: Array in firms().mine[p.i].staff:
		out.append(line(String(x[1]), String(x[2]), "%s to %s" % [_clock(x[4]), _clock(x[5])], ["go", "shop_post", [p.i, x[0]]]))
		if int(x[3]) > 0:
			out.append(words("The till was short %s with %s behind the counter." % ["once" if int(x[3]) == 1 else "%d times" % int(x[3]), String(x[1]).get_slice(" ", 0)]))
	out.append(head("Would work for you"))
	for x: Array in firms().willing:
		out.append(line(String(x[1]), String(x[2]), ""))
	if firms().willing.is_empty():
		out.append(words("Nobody yet. Ask people on the street."))
	return {"title": Firms.name_of(p), "rows": out}


static func _clock(h: float) -> String:
	var k := posmod(floori(h), 24)
	return "%d %s" % [posmod(k - 1, 12) + 1, "am" if k < 12 else "pm"]


## Who should have that one's place?
func post_(arg: Variant) -> Dictionary:
	var p := _place((arg as Array)[0]) if arg is Array and (arg as Array).size() == 2 else null
	if p == null or firms() == null or not firms().mine.has(p.i):
		return {}
	var who: Array = (firms().mine[p.i].staff as Array).filter(func(x: Array) -> bool: return x[0] == arg[1])
	if who.is_empty():                 # not any more
		return staff(p.i)
	var out: Array = [big(String(who[0][1]), String(who[0][2])), head("Give the job to")]
	for x: Array in firms().willing:
		out.append(line(String(x[1]), String(x[2]), money(int(x[3])), ["ask", "shop_hire", [p.i, x[0], arg[1]]] if int(phone.apps.cedar.sum) >= int(x[3]) else []))
	if firms().willing.is_empty():
		out.append(words("Ask people on the street if they want a job."))
	return {"title": Firms.name_of(p), "rows": out}


## Nobody sells a shop by pressing one button too many.
func sure(arg: Variant) -> Dictionary:
	var p := _place(arg)
	if p == null or firms() == null or not firms().mine.has(p.i):
		return {}
	return {"title": "Sell it?", "rows": [big(money(Firms.worth(firms().mine[p.i], p)), Firms.name_of(p)), button("Keep it", ["go", "shop", p.i]), button("Sell it", ["ask", "shop_sell", p.i])]}


func pages() -> Array:
	if firms() == null:
		return []
	var out: Array = [["shops", null]]
	var list := _offers()
	if not list.is_empty():
		out.append(["shop", (list[0] as Vault.Place).i])
	for i: int in firms().mine:
		out.append_array([["shop", i], ["shop_sell", i], ["shop_staff", i]])
		for x: Array in firms().mine[i].staff:
			out.append(["shop_post", [i, x[0]]])
		if bool(firms().mine[i].head) and not _others().is_empty():
			out.append(["shop_share", i])
	return out


# ------------------------------------------------------------------------------------------------------------------ the host
func asked(peer: int, does: String, arg: Variant) -> void:
	if firms() == null:
		return
	if does == "shop_sign":            # [what they wrote, which shop]
		var q := _place((arg as Array)[1]) if arg is Array and (arg as Array).size() == 2 else null
		if q != null:
			firms().write(peer, q, phone.clean((arg as Array)[0]))
		return
	if does == "shop_hire":            # [which shop, who, instead of whom]
		if arg is Array and (arg as Array).size() == 3 and arg[1] is int and arg[2] is int and _place(arg[0]) != null:
			firms().hire(peer, _place(arg[0]), arg[1], arg[2])
		return
	var two: Array = arg if arg is Array and (arg as Array).size() == 2 else [arg, null]
	var p := _place(two[0])
	if p == null:
		return
	match does:
		"shop_buy":
			var why := firms().buy(peer, p)
			phone.buzz(peer, id, "It's yours" if why == "" else "Swapline", Firms.name_of(p) if why == "" else why, ["go", "shop", p.i])
		"shop_sell":
			if firms().sell(peer, p):
				phone.buzz(peer, id, "Sold", Firms.name_of(p), ["go", "shops"])
		"shop_up":
			if two[1] is String:
				firms().improve(peer, p, two[1])
		"shop_paint":
			if two[1] is int:
				firms().paint(peer, p, two[1])
		"shop_share":
			if two[1] is int and firms().share(peer, p, two[1]):
				phone.buzz(peer, id, Firms.name_of(p), "%s is in" % phone.name_of(two[1]), ["go", "shop", p.i])
		"shop_part":
			if two[1] is int:
				firms().part(peer, p, two[1])
		"shop_say":
			if two[1] is bool:
				firms().answer(peer, p, two[1])
