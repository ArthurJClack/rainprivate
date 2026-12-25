extends "res://src/phone/app.gd"
## Nobody: who they think we are. Each agency on one line: do they have our face, or are they looking for a stranger who happens
## to wear our jacket, and what would give us away. And other names to go by. Worked out by src/identity/identity.gd.

const Aliases := preload("res://src/identity/aliases.gd")
const NAMES := "res://data/pop/names.json"

var known: Array = []              # ours: identity.summary()
var names: Dictionary = {"list": [], "use": 0}
var _said: Dictionary = {}         # host: peer -> what they were told
var _words: Dictionary = {}         # not static: a script that is loaded while playing and has a static keeps every script it preloads


func start() -> void:
	if phone.identity != null:
		phone.identity.told.connect(welcome)


func stop() -> void:
	if phone.identity != null and phone.identity.told.is_connected(welcome):
		phone.identity.told.disconnect(welcome)


func welcome(peer: int) -> void:
	if phone.identity == null:
		return
	var now := [phone.identity.summary(peer), Aliases.of(Wallet.key_of(peer)).duplicate(true)]
	if now != _said.get(peer, []):
		_said[peer] = now
		phone.say(peer, id, "me", now)


func second() -> void:
	if int(Clock.play_s) % 4 != 0:
		return
	for peer: int in phone.there():
		var key := Wallet.key_of(peer)
		for a: Dictionary in Aliases.of(key).list:
			if not bool(a.get("came", false)) and Clock.game_s >= float(a.ready):
				a.came = true
				phone.buzz(peer, id, "Your papers are ready", String(a.name), ["go", "names"])
		welcome(peer)


func asked(peer: int, what: String, arg: Variant) -> void:
	var key := Wallet.key_of(peer)
	match what:
		"order":
			if not arg is String:
				return
			var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NAMES))
			var no := Aliases.order(key, peer, arg, Clock.game_s, Game.state.rng.stream("identity"), all)
			phone.buzz(peer, id, "Nobody", no if no != "" else "Ordered. Give it %d hours" % int(Aliases.tier(arg).hours), ["go", "names"])
		"use":
			if arg is int:
				Aliases.use(key, arg, Clock.game_s)
		"bin":
			if arg is int:
				Aliases.bin(key, arg)
		_:
			return
	welcome(peer)


func got(_what: String, x: Variant) -> void:
	known = x[0]
	names = x[1]


func badge() -> int:
	return known.filter(func(a: Dictionary) -> bool: return bool(a.knows)).size()


func crime(what: String) -> String:
	if _words.is_empty():
		_words = (JSON.parse_string(FileAccess.get_file_as_string("res://data/police/lines.json")) as Dictionary).radio_words
	var s := String(_words.get(what, what.replace("_", " ")))
	return s.left(1).to_upper() + s.substr(1)


func _name() -> String:
	for a: Dictionary in names.list:
		if int(a.n) == int(names.use):
			return String(a.name)
	return "Your own name"


func page(name: String, arg: Variant) -> Dictionary:
	match name:
		"home":
			var out: Array = [line(_name(), "What your papers say", ">", ["go", "names"], int(names.use) != 0), head("What they have on you")]
			for i in known.size():
				var a: Dictionary = known[i]
				var open: int = (a.open as Array).size()
				var text := "Knows your face" if a.knows else ("Looking for a stranger who fits you" if open > 0 else ("Has your face from last time" if int(a.priors) > 0 else "Nothing"))
				out.append(line(String(a.who), text, ">" if a.knows or open > 0 else "", ["go", "agency", i] if a.knows or open > 0 else [], bool(a.knows) or open > 0))
			return {"title": "Nobody", "rows": out}
		"agency":
			if int(arg) >= known.size():
				return page("home", null)
			var a: Dictionary = known[int(arg)]
			var out: Array = [big("They know you" if a.knows else "Unknown suspect", String(a.who))]
			if a.knows:
				for w: String in a.wanted:
					out.append(line(crime(w), "Wanted for it"))
				out.append(words(String(row.tip.known)))
			for o: Dictionary in a.open:
				out.append(head(crime(String(o.what))))
				out.append(words("They look for %s." % o.looks))
				if bool(o.wears):
					out.append(words(String(row.tip.wears)))
				if String(o.plate) != "":
					out.append(line("Plate %s" % o.plate, String(row.tip.plate)))
			return {"title": String(a.who), "rows": out}
		"names":
			var out: Array = [line("Your own name", "Always works, always you", "In use" if int(names.use) == 0 else "", ["ask", "use", 0], int(names.use) == 0)]
			for a: Dictionary in names.list:
				var ready := Clock.game_s >= float(a.ready)
				var sub := "Burned" if bool(a.burned) else ("Reported missing" if a.has("told") else String(Aliases.tier(String(a.tier)).name) if ready else "Ready in %d h" % ceili((float(a.ready) - Clock.game_s) / 3600.0))
				out.append(line(String(a.name), sub, "In use" if int(names.use) == int(a.n) else ("Throw out" if bool(a.burned) else ""), ["ask", "bin" if bool(a.burned) else "use", int(a.n)] if ready or bool(a.burned) else [], int(names.use) == int(a.n)))
			out.append(button("Get another name", ["go", "order"]))
			return {"title": "Names", "rows": out, "foot": "A car goes on whatever name you use when you get its papers."}
		"order":
			var out: Array = [words("An officer at your window reads the papers, not your mind. Better ones get read twice less often. Get caught with a name and it is gone.")]
			for k: String in Aliases.rows().tiers:
				var t := Aliases.tier(k)
				if t.has("found"):
					continue
				out.append(line(String(t.name), "%s %d hours" % [t.note, int(t.hours)], money(int(t.price)), ["ask", "order", k]))
			return {"title": "Another name", "rows": out}
	return {}


func pages() -> Array:
	var out: Array = [["home", null], ["names", null], ["order", null]]
	for i in known.size():
		if bool(known[i].knows) or not (known[i].open as Array).is_empty():
			out.append(["agency", i])
	return out
