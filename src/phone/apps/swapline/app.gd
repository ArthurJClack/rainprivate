extends "res://src/phone/app.gd"
## Swapline: things people get rid of. Residents put up clothes and cars, one can ask for less, and what is bought waits at the
## seller's door or at a curb by their house. Players put up what hangs in their closet and the car they have papers for; a
## resident takes it after a while, sooner for less, or another player does at once. It all goes through the bank.
##
##   ad   {n, kind (clothes, car), who: name, key: the player's character or "", person: id or 0, x: a piece as in
##         src/clothing/outfit.gd, model, color, title: it has papers, car: the player's own, ask, text, door, until}
##   rec  {deals: {number: price agreed}, picks: [{what, kind, x, at, place}]}

const Streets := preload("res://src/roads/streets.gd")
const Folk := preload("res://src/pop/folk.gd")
const Residents := preload("res://src/pop/residents.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Models := preload("res://src/vehicles/models.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Radio := preload("res://src/police/radio.gd")
const Garage := preload("res://src/economy/garage.gd")
const Shops := preload("res://src/phone/apps/swapline/shops.gd")

var ads: Array = []                # what our phone has, newest first
var mine: Dictionary = {}          # our own rec
var shops := Shops.new()           # whole shops
var _dice: RandomNumberGenerator
var _was := 0.0                    # host: game s of the last look


func start() -> void:
	Outfit.prepare()
	shops.phone = phone
	shops.id = id
	if Net.is_host() and Game.state != null and phone.residents != null:
		_dice = Game.state.rng.stream("swapline")
		_was = Clock.game_s
		_fill()


func stop() -> void:
	shops.phone = null


func _list() -> Array:
	return phone.shared(id).get_or_add("ads", [])


func welcome(peer: int) -> void:
	phone.say(peer, id, "ads", _list().map(_shown))
	_tell(peer)


func _tell(peer: int) -> void:
	phone.say(peer, id, "me", phone.rec(peer, id).duplicate(true))


## What others may know: not how low they would go.
static func _shown(a: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	out.erase("least")
	return out


static func car_price(model: String) -> float:
	return float((Lock.table().cars as Dictionary).get(model, {"price": 4000}).price)


static func what(a: Dictionary) -> String:
	if a.kind == "clothes":
		return title(Outfit.title(a.x))
	var t := Radio.car_words({"model": a.model, "color": a.color})
	return t.left(1).to_upper() + t.substr(1)


# ------------------------------------------------------------------------------------------------------------ residents' ads
func _fill() -> void:
	var list := _list()
	for i in range(list.size() - 1, -1, -1):
		if Clock.game_s > float(list[i].until):
			if String(list[i].key) != "":
				_comes_back(list[i])
			list.remove_at(i)
	var theirs := list.filter(func(a: Dictionary) -> bool: return String(a.key) == "").size()
	while theirs < int(row.ads):
		theirs += 1
		var one: Folk.One = phone.residents.anybody(_dice).one
		var a := {"kind": "car" if _dice.randf() < float(row.cars) else "clothes", "who": one.name, "key": "", "person": one.id, "door": one.home, "title": true}
		var part := lerpf(float(row.least_pay[1]), float(row.least_pay[0]), float(one.traits.greedy))
		if one.home < 0:
			continue
		if a.kind == "car":
			var models := Array(Models.ids()).filter(func(m: String) -> bool: return int(Models.row(m).parked) > 0 and not Models.row(m).shape.has("police"))
			a.model = models[_dice.randi() % models.size()]
			a.color = _dice.randi() % (Models.row(a.model).colors as Array).size()
			a.title = _dice.randf() > float(row.untitled)
			var k: Array = row.car if bool(a.title) else row.no_title
			a.ask = roundi(car_price(a.model) * _dice.randf_range(float(k[0]), float(k[1])) / 10.0) * 10
			a.text = pick(row.text.car if bool(a.title) else row.text.no_title, _dice)
		else:
			var ids: Array = Outfit.pieces.keys().filter(func(p: String) -> bool: return not (Outfit.pieces[p].tags as Array).has("armor"))
			var p: Dictionary = Outfit.pieces[ids[_dice.randi() % ids.size()]]
			a.x = [int(p.n), int(Outfit.colors[p.colors[_dice.randi() % (p.colors as Array).size()]][0]), Outfit.PATTERNS.find(String(p.pats[_dice.randi() % (p.pats as Array).size()]))]
			a.ask = maxi(roundi(float(p.price) * _dice.randf_range(float(row.worn[0]), float(row.worn[1]))), 3)
			a.text = pick(row.text.clothes, _dice)
		a.least = maxi(ceili(float(a.ask) * part), 2)
		a.until = Clock.game_s + _dice.randf_range(float(row.days[0]), float(row.days[1])) * 86400.0
		_put(a)


func _put(a: Dictionary) -> void:
	var s: Dictionary = phone.shared(id)
	s.n = int(s.get("n", 0)) + 1
	a.n = s.n
	_list().push_front(a)
	phone.say_all(id, "ad", _shown(a))


func _ad(n: Variant) -> Dictionary:
	for a: Dictionary in _list():
		if n is int and int(a.n) == n:
			return a
	return {}


func _gone(a: Dictionary) -> void:
	_list().erase(a)
	phone.say_all(id, "gone", int(a.n))


# -------------------------------------------------------------------------------------------------------------------- asked
func asked(peer: int, does: String, arg: Variant) -> void:
	if _dice == null:
		return
	if does.begins_with("shop_"):
		shops.asked(peer, does, arg)
		return
	match does:
		"offer":
			if arg is Array and (arg as Array).size() == 2 and arg[1] is int:
				_haggle(peer, _ad(arg[0]), clampi(arg[1], 1, 100))
		"buy": _buy(peer, _ad(arg))
		"sell":
			if arg is Array and (arg as Array).size() == 2 and arg[0] is int and arg[1] is String and (row.sell as Dictionary).has(arg[1]):
				_sell(peer, arg[0], arg[1])
		"take_back":
			var a := _ad(arg)
			if not a.is_empty() and a.key == Wallet.key_of(peer):
				_gone(a)
				_comes_back(a)


func _text(peer: int, a: Dictionary, words_: String, fill: Dictionary = {}) -> void:
	phone.apps.burnr.call(&"say_to", peer, "r:%d" % int(a.person), String(a.who), pick(row.answers[words_], _dice).format(fill).replace("$$", "$"))


func _haggle(peer: int, a: Dictionary, percent: int) -> void:
	if a.is_empty() or String(a.key) != "":
		return
	var deals: Dictionary = phone.rec(peer, id).get_or_add("deals", {})
	var n := int(a.n)
	var now := int(deals.get(n, a.ask))
	var sum := maxi(roundi(float(a.ask) * percent / 100.0), 1)
	if sum >= now:
		return
	if sum >= int(a.least):
		deals[n] = sum
		_text(peer, a, "deal", {"n": sum})
		_tell(peer)
	elif float(sum) > float(a.least) * 0.8:
		if int(a.least) < now:
			deals[n] = int(a.least)
		_text(peer, a, "no", {"n": mini(int(a.least), now)})
		_tell(peer)
	else:
		_text(peer, a, "lol")


func _buy(peer: int, a: Dictionary) -> void:
	if a.is_empty() or a.key == Wallet.key_of(peer):
		return
	var r: Dictionary = phone.rec(peer, id)
	var sum := int((r.get("deals", {}) as Dictionary).get(int(a.n), a.ask))
	var curb := {}
	if Bank.has(peer) < sum:
		phone.buzz(peer, id, "Swapline", "Not enough in the bank for that")
		return
	if a.kind == "car":
		if String(a.key) != "":            # another player's goes to whoever pays, where it stands
			var own: Cars.Row = phone.theft.cars.rows.get(int(a.car))
			if own == null or not own.riders.is_empty():
				phone.buzz(peer, id, "Swapline", "They are driving it right now")
				return
		else:
			curb = phone.theft.curb(phone.residents.walks.door(int(a.door)))
			if curb.is_empty():
				phone.buzz(peer, id, "Swapline", "They aren't answering. Try again in a minute")
				return
	elif String(a.key) != "" and not phone.clothes.room_for(peer):
		phone.buzz(peer, id, "Swapline", "Your closet is full")
		return
	Bank.pay(peer, sum, what(a))
	_gone(a)
	(r.get_or_add("deals", {}) as Dictionary).erase(int(a.n))
	if String(a.key) != "":
		_from_player(peer, a, sum)
	elif a.kind == "car":
		var c: Cars.Row = phone.theft.cars.add(String(a.model), int(a.color), Vector3(float(curb.x), float(curb.y) + 0.03, float(curb.z)), float(curb.yaw))
		c.theft = {"bugs": [], "cut": true}
		c.owner = -1
		c.used = Clock.game_s
		c.keep = true
		if bool(a.title):
			phone.theft.make_own(peer, c)
		else:
			c.theft.told = Clock.game_s        # somebody misses it
			c.sec = 0
			phone.theft.security.give_key(peer, c.id)
		var place := Streets.place(phone.town.graph, c.at)
		_text(peer, a, "sold_car", {"place": place})
		phone.buzz(peer, id, "It's yours", place, ["route", c.at])
	else:
		var at: Vector3 = phone.residents.walks.before(int(a.door), 0.8)
		var place := Streets.place(phone.town.graph, at)
		(r.get_or_add("picks", []) as Array).append({"what": what(a), "x": a.x, "at": [at.x, at.y, at.z], "place": place})
		_text(peer, a, "sold", {"place": place})
	_tell(peer)


## From one player to another.
func _from_player(peer: int, a: Dictionary, sum: int) -> void:
	var seller := _peer_of(String(a.key))
	if a.kind == "car":
		var c: Cars.Row = phone.theft.cars.rows[int(a.car)]
		phone.theft.give_up(String(a.key))
		phone.theft.make_own(peer, c)
		phone.buzz(peer, id, "It's yours", Streets.place(phone.town.graph, c.at), ["route", c.at])
	else:
		phone.clothes.give(peer, a.x)
		phone.buzz(peer, id, "Swapline", "%s is in your closet" % what(a))
	_paid(String(a.key), seller, sum, a, phone.name_of(peer))


func _paid(key: String, seller: int, sum: int, a: Dictionary, by: String) -> void:
	if seller != 0:
		Bank.change(seller, sum, "Sold: %s" % what(a))
		phone.buzz(seller, id, by, pick(row.answers.bought, _dice).format({"n": sum}).replace("$$", "$"), ["app", "cedar", "home"])
	else:
		Bank.book(key, sum, "Sold: %s" % what(a))


func _peer_of(key: String) -> int:
	for p: int in phone.players.bodies:
		if Wallet.key_of(p) == key:
			return p
	return 0


# ------------------------------------------------------------------------------------------------------------- one's own ads
## i: a piece in the closet, or -1 for the car.
func _sell(peer: int, i: int, how: String) -> void:
	var key := Wallet.key_of(peer)
	if _list().filter(func(a: Dictionary) -> bool: return a.key == key).size() >= int(row.most):
		phone.buzz(peer, id, "Swapline", "Four ads at once is the limit")
		return
	var a := {"who": phone.name_of(peer), "key": key, "person": 0, "door": -1, "title": true, "how": how, "text": String(row.sell[how].name).capitalize() + ".", "until": Clock.game_s + float(row.gives_up) * 3600.0}
	if i < 0:
		var c: Cars.Row = phone.theft.cars.rows.get(phone.theft.own(peer))
		if c == null or _list().any(func(o: Dictionary) -> bool: return o.key == key and o.kind == "car"):
			return
		a.merge({"kind": "car", "car": c.id, "model": c.model, "color": c.color, "ask": roundi(car_price(c.model) * float(row.sell_car[how]) * lerpf(0.3, 1.0, Garage.shape(c)) / 10.0) * 10})
	else:
		var x: Array = phone.clothes.take(peer, i)
		if x.is_empty():
			return
		a.merge({"kind": "clothes", "x": x, "ask": maxi(roundi(float(Outfit.by_n[int(x[0])].price) * float(row.sell[how].k)), 2)})
	a.least = a.ask
	_put(a)


## Nobody wanted it, or its owner thought better of it.
func _comes_back(a: Dictionary) -> void:
	var peer := _peer_of(String(a.key))
	if a.kind == "clothes":
		phone.clothes.give_to(String(a.key), a.x)
	if peer != 0:
		phone.buzz(peer, id, "Swapline", "Your ad is down: %s" % what(a))
		if a.kind == "clothes":
			phone.clothes.tell(peer)


func second() -> void:
	if _dice == null:
		return
	var h := (Clock.game_s - _was) / 3600.0
	_was = Clock.game_s
	if h <= 0.0:
		return
	for a: Dictionary in _list().filter(func(x: Dictionary) -> bool: return String(x.key) != ""):
		if _dice.randf() < 1.0 - exp(-h / float(row.sell[a.how].h)):
			_bite(a)
	_fill()
	for peer: int in phone.there():
		_collect(peer)


## A resident takes it.
func _bite(a: Dictionary) -> void:
	var by: String = phone.residents.anybody(_dice).one.name
	var seller := _peer_of(String(a.key))
	if a.kind == "car":
		var c: Cars.Row = phone.theft.cars.rows.get(int(a.car))
		if c == null or String(c.theft.get("mine", "")) != String(a.key):
			_gone(a)
			return
		if not c.riders.is_empty():
			return
		phone.theft.give_up(String(a.key))
		phone.garage._take_away(c)
	_gone(a)
	_paid(String(a.key), seller, int(a.ask), a, by)


## What was left at a door for them, once they stand there.
func _collect(peer: int) -> void:
	var picks: Array = phone.rec(peer, id).get("picks", [])
	var at := (phone.players.bodies[peer] as Body).at()
	for i in range(picks.size() - 1, -1, -1):
		var p := Vector3(float(picks[i].at[0]), float(picks[i].at[1]), float(picks[i].at[2]))
		if p.distance_to(at) < float(row.reach) and phone.clothes.room_for(peer):
			var x: Dictionary = picks.pop_at(i)
			phone.clothes.give(peer, x.x)
			phone.buzz(peer, id, "Got it", "%s. It's in your closet" % x.what)
			_tell(peer)


# ---------------------------------------------------------------------------------------------------------------- our phone
func got(does: String, x: Variant) -> void:
	match does:
		"ads": ads = (x as Array).duplicate(true)
		"ad": ads.push_front((x as Dictionary).duplicate(true))
		"gone": ads = ads.filter(func(a: Dictionary) -> bool: return int(a.n) != int(x))
		"me": mine = (x as Dictionary).duplicate(true)


func badge() -> int:
	return (mine.get("picks", []) as Array).size() + shops.badge()


func _ours(a: Dictionary) -> bool:
	return String(a.key) == Wallet.key_of(Net.my_peer())


func _rows_of(list: Array) -> Array:
	return list.map(func(a: Dictionary) -> Dictionary:
		var cut := (mine.get("deals", {}) as Dictionary).has(int(a.n))
		return line(what(a), "%s%s" % [a.who, "" if bool(a.title) else ", no title"], money(int(mine.deals[int(a.n)]) if cut else int(a.ask)), ["go", "ad", int(a.n)], cut))


func page(name: String, arg: Variant) -> Dictionary:
	var tabs := [["home", "Clothes"], ["cars", "Cars"], ["shops", "Shops"], ["selling", "Mine"]]
	match name:
		"shops", "shop":
			var out := shops.page(name, arg)
			if name == "shops" and not out.is_empty():
				out.tabs = tabs
			return out
		"shop_sell": return shops.sure(arg)
		"shop_share": return shops.share(arg)
		"shop_staff": return shops.staff(arg)
		"shop_post": return shops.post_(arg)
		"home", "cars":
			return {"title": "Swapline", "tabs": tabs, "empty": "Nothing right now.", "rows": _rows_of(ads.filter(func(a: Dictionary) -> bool: return a.kind == ("car" if name == "cars" else "clothes") and not _ours(a)))}
		"ad":
			var list := ads.filter(func(a: Dictionary) -> bool: return int(a.n) == int(arg))
			if list.is_empty():
				return {}
			var a: Dictionary = list[0]
			var deal := int((mine.get("deals", {}) as Dictionary).get(int(a.n), a.ask))
			var out: Array = [big(money(deal), what(a) if deal == int(a.ask) else "%s, down from %s" % [what(a), money(int(a.ask))]), words("\"%s\"" % a.text), line(String(a.who), "Selling it")]
			if _ours(a):
				out.append(button("Take the ad down", ["ask", "take_back", int(a.n)]))
				return {"title": "My ad", "rows": out}
			if a.kind == "car" and bool(a.title) and phone.theft != null and int(phone.theft.my_car) != 0:
				out.append(words("You can have papers for one car. The one you have now goes back on the street."))
			elif a.kind == "car" and not bool(a.title):
				out.append(words("Without papers a plate reader may know it."))
			out.append(button("Buy it for %s" % money(deal), ["ask", "buy", int(a.n)], int(phone.apps.cedar.sum) < deal))
			if String(a.key) == "" and deal == int(a.ask):
				for k: int in [90, 75, 60]:
					out.append(button("Offer %s" % money(maxi(roundi(float(a.ask) * k / 100.0), 1)), ["ask", "offer", [int(a.n), k]]))
			return {"title": "Ad", "rows": out}
		"selling":
			var out: Array = [button("Sell something", ["go", "sell"])]
			var picks: Array = mine.get("picks", [])
			if not picks.is_empty():
				out.append(head("Waiting for you"))
				for p: Dictionary in picks:
					out.append(line(String(p.what), String(p.place), ">", ["route", Vector3(float(p.at[0]), float(p.at[1]), float(p.at[2]))], true))
			out.append(head("My ads"))
			var own := ads.filter(_ours)
			out.append_array(_rows_of(own))
			if own.is_empty():
				out.append(words("None. Whatever hangs in your closet can go on here."))
			return {"title": "Swapline", "tabs": tabs, "rows": out}
		"sell":
			var out: Array = []
			if phone.theft != null and int(phone.theft.my_car) != 0:
				out.append(line("My car", "With its papers", ">", ["go", "price", -1]))
			var closet: Array = phone.clothes.mine.closet
			for i in closet.size():
				out.append(line(title(Outfit.title(closet[i])), "", ">", ["go", "price", i]))
			return {"title": "Sell something", "empty": "Your closet is empty.", "rows": out}
		"price":
			var i := int(arg)
			var closet: Array = phone.clothes.mine.closet
			if i >= closet.size():
				return {}
			var out: Array = [big("My car" if i < 0 else title(Outfit.title(closet[i])), "How do you want to put it?")]
			for k: String in row.sell:
				var sum := "" if i < 0 else money(maxi(roundi(float(Outfit.by_n[int(closet[i][0])].price) * float(row.sell[k].k)), 2))
				out.append(line(String(row.sell[k].name).capitalize(), {"gone": "Goes fast", "fair": "A few hours", "proud": "May take a day, or never"}[k], sum, ["ask", "sell", [i, k]]))
			return {"title": "Sell something", "rows": out}
	return {}


func pages() -> Array:
	var out: Array = [["home", null], ["cars", null], ["selling", null], ["sell", null]]
	for kind: String in ["car", "clothes"]:
		var list := ads.filter(func(a: Dictionary) -> bool: return a.kind == kind)
		if not list.is_empty():
			out.append(["ad", int(list[0].n)])
	if not (phone.clothes.mine.closet as Array).is_empty():
		out.append(["price", 0])
	out.append_array(shops.pages())
	return out
