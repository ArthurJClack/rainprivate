extends "res://src/phone/app.gd"
## Burnr: texts and calls. Numbers in it are the ones in data/phone/burnr.json, other players, people from the story, and
## residents who liked somebody enough to give theirs. The host has every thread, `say_to` puts something in one; whoever is
## called picks up after a few rings with something to choose from.
##
##   who   a key of `people`, "p:<character>" for a player, "r:<person id>" for a resident, "s:<name>" for the story
##   rec   {threads: {who: {name, list: [[mine, text, game s], ...]}}, fake, day}

const Streets := preload("res://src/roads/streets.gd")
const Memory := preload("res://src/pop/memory.gd")
const Residents := preload("res://src/pop/residents.gd")
const Folk := preload("res://src/pop/folk.gd")
const Minds := preload("res://src/pop/minds.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Models := preload("res://src/vehicles/models.gd")
const Radio := preload("res://src/police/radio.gd")
const Book := preload("res://src/police/book.gd")
const QUIET := 3.0 * 3600.0        # game s between two texts from the skipper

var threads: Dictionary = {}       # ours: who -> {name, list, new}
var line_: Dictionary = {}         # the call we are in: {who, name, says: [...], options: [[id, text], ...], over}
var _calls: Dictionary = {}        # host: peer -> {who, wait, on}
var _later: Array = []             # host: [play s, Callable]
var _warned: Dictionary = {}       # host: "peer case" -> true
var _work := ""                    # host: what the skipper had when we last looked
var _worked := -1e9                # and when they last wrote, game s
var _dice: RandomNumberGenerator


func start() -> void:
	if not Net.is_host() or Game.state == null:
		return
	_dice = Game.state.rng.stream("burnr")
	if phone.minds != null:
		phone.minds.said_to.connect(_chatted)
	if phone.runs != null:
		phone.runs.settled.connect(_settled)
		phone.runs.met.connect(_met)


func stop() -> void:
	_later.clear()                   # each of them holds on to this app
	if _dice == null:
		return
	if phone.minds != null:
		phone.minds.said_to.disconnect(_chatted)
	if phone.runs != null:
		phone.runs.settled.disconnect(_settled)
		phone.runs.met.disconnect(_met)


func welcome(peer: int) -> void:
	phone.say(peer, id, "all", _of(peer).duplicate(true))


func _of(peer: int) -> Dictionary:
	return phone.rec(peer, id).get_or_add("threads", {})


# -------------------------------------------------------------------------------------------------------------------- texts
## Something into one's phone, from the host. mine: they wrote it themselves.
func say_to(peer: int, who: String, name_: String, text: String, mine: bool = false) -> void:
	var t: Dictionary = _of(peer).get_or_add(who, {"name": name_, "list": []})
	t.name = name_
	var x := [mine, text, Clock.game_s]
	(t.list as Array).append(x)
	while (t.list as Array).size() > int(row.keep):
		(t.list as Array).pop_front()
	phone.say(peer, id, "text", [who, name_, x])
	if not mine:
		phone.buzz(peer, id, name_, text, ["go", "thread", who])


## The same, but only ever once: the story sends its own again to whoever comes back.
func once(peer: int, who: String, name_: String, text: String) -> void:
	var t: Dictionary = _of(peer).get(who, {})
	if t.is_empty() or not (t.list as Array).any(func(x: Array) -> bool: return x[1] == text):
		say_to(peer, who, name_, text)


func _soon(least: float, most: float, what: Callable) -> void:
	_later.append([Clock.play_s + _dice.randf_range(least, most), what])


func _answer(peer: int, who: String, name_: String, what: String, fill: Dictionary = {}) -> void:
	var text := pick(row.lines[what], _dice).format(fill)
	_soon(2.0, 6.0, func() -> void:
		if phone.players.bodies.has(peer):
			say_to(peer, who, name_, text))


## The peer behind "p:<character>", or 0.
func _peer_of(who: String) -> int:
	for p: int in phone.players.bodies:
		if "p:" + Wallet.key_of(p) == who:
			return p
	return 0


## The resident behind "r:<id>", null if somebody else lives there now.
func _life(who: String) -> Residents.Life:
	var id_ := int(who.trim_prefix("r:"))
	var slot := Folk.slot_of(id_)
	if not who.begins_with("r:") or slot < 0 or phone.residents == null or slot >= phone.residents.lives.size():
		return null
	var l: Residents.Life = phone.residents.lives[slot]
	return l if l.one.id == id_ else null


func _chatted(peer: int, l: Residents.Life, what: String) -> void:
	var who := "r:%d" % l.one.id
	if what != "chat" or _of(peer).has(who):
		return
	var met: Dictionary = phone.rec(peer, id).get_or_add("met", {})
	met[who] = int(met.get(who, 0)) + 1
	if int(met[who]) < int(row.chats) or phone.minds.memory.opinion(l.one.slot, Minds.who(Players.id_of(peer)), Clock.game_s) < float(row.friend):
		return
	var first_name := l.one.name.get_slice(" ", 0)
	met.erase(who)
	_of(peer)[who] = {"name": l.one.name, "list": []}
	_answer(peer, who, l.one.name, "number", {"name": first_name})


func _settled(peers: Array) -> void:
	for p: int in peers:
		if not _of(p).has("skipper"):
			_of(p).skipper = {"name": String(row.people.skipper.name), "list": []}
			_answer(p, "skipper", String(row.people.skipper.name), "first")


## Somebody new who has cases. Not in the same breath as the pay.
func _met(peer: int, sid: String) -> void:
	if (row.people as Dictionary).has(sid) and not _of(peer).has(sid):
		_soon(8.0, 16.0, func() -> void:
			if phone.players.bodies.has(peer):
				once(peer, sid, String(row.people[sid].name), String(row.people[sid].meet)))


## What a supplier has: "4 untaxed smokes for $320".
func _offers(sid: String = "skipper") -> String:
	if phone.runs == null or not phone.runs.suppliers.has(sid):
		return ""
	var out: Array = []
	for o: Array in phone.runs._work(sid):
		out.append("%d %s for $%d" % [int(o[1]), String(Loads.rows[o[0]].name).to_lower(), int(o[2])])
	return ", ".join(out)


func second() -> void:
	if _dice == null:
		return
	for i in range(_later.size() - 1, -1, -1):
		if Clock.play_s > float(_later[i][0]):
			(_later.pop_at(i)[1] as Callable).call()
	for peer: int in _calls.keys():
		var c: Dictionary = _calls[peer]
		c.wait = float(c.wait) - 1.0
		if not bool(c.on) and float(c.wait) <= 0.0:
			c.on = true
			_picks_up(peer, String(c.who))
	var now := _offers()
	if now != _work:
		_work = now
		if now != "" and Clock.game_s - _worked > QUIET:
			_worked = Clock.game_s
			for peer: int in phone.there():
				if _of(peer).has("skipper"):
					_answer(peer, "skipper", String(row.people.skipper.name), "new_work", {"list": now.left(1).to_upper() + now.substr(1)})
	if phone.police != null:
		_tips()


## A friend who hears whom they look for, and thinks of somebody.
func _tips() -> void:
	for peer: int in phone.there():
		if phone.police.heat_of(peer) == 0:
			continue
		var c: Book.Case = phone.police._case_for(Players.id_of(peer))
		var key := "%d %d" % [peer, c.id if c != null else 0]
		if c == null or c.desc.is_empty() or _warned.has(key):
			continue
		_warned[key] = true
		var friends := _of(peer).keys().filter(func(w: String) -> bool: return _life(w) != null and phone.minds.memory.opinion(_life(w).one.slot, Minds.who(Players.id_of(peer)), Clock.game_s) > 0.0)
		if friends.is_empty() or _dice.randf() > float(row.tips):
			continue
		var who: String = friends[_dice.randi() % friends.size()]
		var text := pick(row.lines.tip, _dice).format({"desc": Memory.words(c.desc), "at": Streets.place(phone.town.graph, c.at)})
		var name_ := _life(who).one.name
		_soon(15.0, 40.0, func() -> void: say_to(peer, who, name_, text))


# -------------------------------------------------------------------------------------------------------------------- calls
func asked(peer: int, what: String, arg: Variant) -> void:
	match what:
		"text":
			if not arg is Array or (arg as Array).size() != 2 or not arg[1] is String:
				return
			var text: String = phone.clean(arg[0])
			var who := String(arg[1])
			if text != "":
				_write(peer, who, text)
		"call":
			if arg is String and _name(peer, arg) != "":
				_calls[peer] = {"who": arg, "wait": _dice.randf_range(float(row.rings[0]), float(row.rings[1])), "on": false}
		"hang_up":
			_calls.erase(peer)
		"choose":
			var c: Dictionary = _calls.get(peer, {})
			if not c.is_empty() and bool(c.on) and arg is String:
				_calls.erase(peer)
				_choose(peer, String(c.who), arg)


## Whose number that is, for that player. "" = they don't have it.
func _name(peer: int, who: String) -> String:
	if who.begins_with("p:"):
		var p := _peer_of(who)
		return phone.name_of(p) if p != 0 and p != peer else ""
	if (row.people as Dictionary).has(who):
		return String(row.people[who].name) if bool(row.people[who].have) or _of(peer).has(who) else ""
	return String(_of(peer)[who].name) if _of(peer).has(who) else ""


func _write(peer: int, who: String, text: String) -> void:
	var name_ := _name(peer, who)
	if name_ == "":
		return
	say_to(peer, who, name_, text, true)
	var to := _peer_of(who)
	if to != 0:
		say_to(to, "p:" + Wallet.key_of(peer), phone.name_of(peer), text)
	elif _life(who) != null:
		_answer(peer, who, name_, "back")


func _picks_up(peer: int, who: String) -> void:
	var says := ""
	var options: Array = []
	var l := _life(who)
	if who.begins_with("p:"):
		says = "It rings where they are. What do you want to tell them?"
		options = row.mate_options
	elif (row.people as Dictionary).has(who):
		says = String(row.people[who].says)
		options = row.people[who].options
	elif l != null and not Residents.sleeps(l) and l.scared <= 0.0:
		says = pick(row.lines.hey, _dice)
		options = row.friend_options
	else:
		_over(peer, pick(row.lines.asleep, _dice))
		return
	phone.say(peer, id, "on", [says, options])


## Their last word, and they hang up.
func _over(peer: int, text: String) -> void:
	_calls.erase(peer)
	phone.say(peer, id, "over", text)


func _choose(peer: int, who: String, what: String) -> void:
	var at := (phone.players.bodies[peer] as Body).at()
	if who.begins_with("p:"):
		var to := _peer_of(who)
		if to != 0 and (row.mate_lines as Dictionary).has(what):
			var text := String(row.mate_lines[what]).format({"at": Streets.place(phone.town.graph, at) if phone.town != null else "the usual place"})
			say_to(peer, who, phone.name_of(to), text, true)
			_of(to).get_or_add("p:" + Wallet.key_of(peer), {"name": phone.name_of(peer), "list": []})
			var t: Dictionary = _of(to)["p:" + Wallet.key_of(peer)]
			(t.list as Array).append([false, text, Clock.game_s])
			phone.say(to, id, "text", ["p:" + Wallet.key_of(peer), phone.name_of(peer), [false, text, Clock.game_s]])
			phone.buzz(to, id, phone.name_of(peer), text, ["route", at] if what == "come" else ["go", "thread", "p:" + Wallet.key_of(peer)])
			_over(peer, "OK, they know.")
		return
	match what:
		"shots", "robbery", "car_theft":
			var r: Dictionary = phone.rec(peer, id)
			var day := int(Clock.game_s / 86400.0)
			if int(r.get("day", -1)) != day:
				r.day = day
				r.fake = 0
			r.fake = int(r.fake) + 1
			if int(r.fake) > int(row.fake) or phone.police == null:
				_over(peer, pick(row.lines.fake, _dice))
			else:
				phone.police.alarm(what, at)
				_over(peer, pick(row.lines.sent, _dice))
		"bring":
			if phone.theft == null or phone.theft.own(peer) == 0:
				_over(peer, pick(row.lines.no_car, _dice))
			else:
				phone.theft.call_car(peer)
				_over(peer, pick(row.lines.bring, _dice))
		"wants":
			var list: Array = phone.garage._list().map(func(w: Array) -> String: return "%s, $%d" % [Radio.car_words({"model": w[1], "color": w[2]}) if int(w[2]) >= 0 else String(Models.row(w[1]).name), int(w[3])]) if phone.garage != null else []
			_over(peer, pick(row.lines.wants, _dice).format({"list": "; ".join(list)}))
		"work":
			var now := _offers(who)
			_over(peer, pick(row.lines.no_work if now == "" else row.lines.work, _dice).format({"list": now.left(1).to_upper() + now.substr(1)}))
		"news":
			var posts: Array = phone.shared("puddle").get("posts", [])
			var real := posts.filter(func(p: Array) -> bool: return not (p[7] as Array).is_empty() and Clock.game_s - float(p[4]) < 20000.0)
			_over(peer, pick(row.lines.no_news, _dice) if real.is_empty() else pick(row.lines.news, _dice).format({"news": String(real[_dice.randi() % real.size()][3])}))
		"hey":
			var l := _life(who)
			if l != null:
				phone.minds.deed_seen("met", l, peer, 0.5)
			_over(peer, pick(row.lines.back, _dice))


# --------------------------------------------------------------------------------------------------------------- our phone
func got(what: String, x: Variant) -> void:
	match what:
		"all":
			threads = (x as Dictionary).duplicate(true)
			for t: Dictionary in threads.values():
				t.new = 0
		"text":
			var t: Dictionary = threads.get_or_add(x[0], {"name": x[1], "list": [], "new": 0})
			t.name = x[1]
			(t.list as Array).append((x[2] as Array).duplicate())
			while (t.list as Array).size() > int(row.keep):
				(t.list as Array).pop_front()
			if not bool(x[2][0]):
				t.new = int(t.get("new", 0)) + 1
		"on":
			if not line_.is_empty():
				(line_.says as Array).append(x[0])
				line_.options = x[1]
		"over":
			if not line_.is_empty():
				(line_.says as Array).append(x)
				line_.options = []
				line_.over = true


func badge() -> int:
	var n := 0
	for t: Dictionary in threads.values():
		n += int(t.get("new", 0))
	return n


func in_call() -> bool:
	return not line_.is_empty() and not bool(line_.over)


## Everybody one could call: [[who, name, what it says under it], ...]
func _contacts() -> Array:
	var out: Array = []
	for p: int in Net.players:
		if p != Net.my_peer():
			out.append([_key(p), phone.name_of(p), "In town"])
	for k: String in row.people:
		if bool(row.people[k].have) or threads.has(k):
			out.append([k, String(row.people[k].name), ""])
	for w: String in threads:
		if w.begins_with("r:"):
			out.append([w, String(threads[w].name), "Lives here"])
	return out


## A guest can't tell keys from names: the host's word for it is the key of the roster.
static func _key(peer: int) -> String:
	return "p:" + Wallet.key_of(peer)


func page(name: String, arg: Variant) -> Dictionary:
	var tabs := [["home", "Texts"], ["people", "People"]]
	match name:
		"home":
			line_ = {}
			var list := threads.keys().filter(func(w: String) -> bool: return not (threads[w].list as Array).is_empty())
			list.sort_custom(func(a: String, b: String) -> bool: return float(threads[a].list[-1][2]) > float(threads[b].list[-1][2]))
			return {"title": "Burnr", "tabs": tabs, "empty": "No texts yet.", "rows": list.map(func(w: String) -> Dictionary:
				var last: Array = threads[w].list[-1]
				return line(String(threads[w].name), ("You: " if bool(last[0]) else "") + String(last[1]), ago(float(last[2])), ["go", "thread", w], int(threads[w].get("new", 0)) > 0))}
		"people":
			line_ = {}
			return {"title": "Burnr", "tabs": tabs, "rows": _contacts().map(func(c: Array) -> Dictionary: return line(c[1], c[2], ">", ["go", "person", c[0]]))}
		"person":
			var c := _contacts().filter(func(x: Array) -> bool: return x[0] == arg)
			if c.is_empty():
				return {}
			line_ = {}
			var out: Array = [big(String(c[0][1])), button("Call", ["call", arg])]
			if threads.has(arg) and not (threads[arg].list as Array).is_empty():
				out.append(button("Texts", ["go", "thread", arg]))
			if _writes(String(arg)):
				out.append(button("Write", ["type", "text", "Text to %s" % c[0][1], arg]))
			return {"title": String(c[0][1]), "rows": out}
		"thread":
			if not threads.has(arg):
				return {}
			var t: Dictionary = threads[arg]
			t.new = 0
			var out: Array = []
			for x: Array in t.list:
				out.append(bubble(String(x[1]), bool(x[0])))
			if _writes(String(arg)):
				out.append(button("Write", ["type", "text", "Text to %s" % t.name, arg]))
			if not String(arg).begins_with("s:"):
				out.append(button("Call", ["call", arg]))
			return {"title": String(t.name), "rows": out, "end": true}
		"call":
			if line_.is_empty() or line_.who != arg:
				var c := _contacts().filter(func(x: Array) -> bool: return x[0] == arg)
				if c.is_empty():
					return {}
				line_ = {"who": arg, "name": c[0][1], "says": [], "options": [], "over": false}
			var out: Array = [caller(String(line_.name), "Call ended" if bool(line_.over) else ("Ringing" if (line_.says as Array).is_empty() else "On the line"), not bool(line_.over) and (line_.says as Array).is_empty())]
			for s: String in line_.says:
				out.append(bubble(s, false))
			for o: Array in line_.options:
				out.append(button(String(o[1]), ["ask", "choose", o[0]]))
			out.append(end("Hang Up", ["back"]) if not bool(line_.over) else button("Close", ["back"]))
			return {"title": "Call", "rows": out}
	return {}


static func _writes(who: String) -> bool:
	return who.begins_with("p:") or who.begins_with("r:")


func pages() -> Array:
	var out: Array = [["home", null], ["people", null]]
	for c: Array in _contacts():
		out.append(["person", c[0]])
	for w: String in threads:
		out.append(["thread", w])
	return out
