extends "res://src/phone/app.gd"
## Puddle: what residents, shops and players write. The host makes the posts out of what really happens, so a phone is one more
## pair of eyes: who saw a shooting may write about it, whoever's car is gone asks around, the weather is always a topic. A
## post travels as a small list. How many like it follows from its age, on every machine by itself.
##
##   post  [number, name, handle, text, game s, the most likes, likes by players, [x, y, z] or []]

const Streets := preload("res://src/roads/streets.gd")
const Memory := preload("res://src/pop/memory.gd")
const Radio := preload("res://src/police/radio.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Residents := preload("res://src/pop/residents.gd")
const Folk := preload("res://src/pop/folk.gd")
const Gen := preload("res://src/pop/generator.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Book := preload("res://src/police/book.gd")

var feed: Array = []               # ours, newest first
var liked: Dictionary = {}         # ours: number -> true
var _seen := 0                     # the newest number we looked at
var _said: Array = []              # host: what was written lately, before names went into it, oldest first
var _later: Array = []             # host: [play s, Callable that writes it]
var _next := 0.0                   # host: game s of the next one about nothing much
var _wrote: Dictionary = {}        # host: what it was about -> play s
var _sky := ""
var _chased: Dictionary = {}       # host: case -> true
var _dice: RandomNumberGenerator


func start() -> void:
	if not Net.is_host() or phone.residents == null or Game.state == null:
		return
	_dice = Game.state.rng.stream("puddle")
	Events.crime_seen.connect(_crime)
	Events.crime_filmed.connect(_video)
	Events.car_stolen.connect(_stolen)
	Events.passed_away.connect(_gone)
	_next = Clock.game_s + _dice.randf_range(1.0, float(row.every[0])) * 60.0
	_sky = phone.weather.kind if phone.weather != null else ""


func stop() -> void:
	_later.clear()                 # what is in there holds on to us
	if Events.crime_seen.is_connected(_crime):
		Events.crime_seen.disconnect(_crime)
		Events.crime_filmed.disconnect(_video)
		Events.car_stolen.disconnect(_stolen)
		Events.passed_away.disconnect(_gone)


func _posts() -> Array:
	return phone.shared(id).get_or_add("posts", [])


func welcome(peer: int) -> void:
	if _dice != null and _posts().is_empty():
		for i in 60:                   # a town that has been here for a while
			if _posts().size() < 8:
				_nothing_much(Clock.game_s - (8 - _posts().size()) * 1500.0)
	phone.say(peer, id, "feed", [_posts().slice(0, int(row.sees)), (phone.rec(peer, id).get_or_add("liked", {}) as Dictionary).keys()])


# ------------------------------------------------------------------------------------------------------------- writing one
static func handle_of(name_: String) -> String:
	return "@" + name_.to_lower().replace(" ", "").replace("'", "").replace("&", "").left(18)


func write(name_: String, text: String, kind: String, at: Vector3 = Vector3.INF, when: float = -1.0) -> Array:
	var s: Dictionary = phone.shared(id)
	s.n = int(s.get("n", 0)) + 1
	var p := [s.n, name_, handle_of(name_), text, when if when >= 0.0 else Clock.game_s, roundi(float(row.likes[kind]) * pow(_dice.randf(), 1.6)) if _dice != null else 0, 0, [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)] if at != Vector3.INF else []]
	var list := _posts()
	list.push_front(p)
	list.resize(mini(list.size(), int(row.keep)))
	phone.say_all(id, "post", p)
	return p


## Somebody who would write it: awake, the more social the likelier.
func _somebody(use: String = "") -> Folk.One:
	for n in 24:
		var l: Residents.Life = phone.residents.anybody(_dice)
		if l.mode != Residents.M.GONE and _dice.randf() < float(l.one.traits.social) and not Residents.sleeps(l) and (use == "" or l.one.work >= 0 and String(phone.residents.walks.doors[l.one.work].use) == use):
			return l.one
	return null


func _place(at: Vector3) -> String:
	return Streets.place(phone.town.graph, at) if phone.town != null else "the corner"


## No more than one every so often about the same thing.
func _may(what: String) -> bool:
	if Clock.play_s - float(_wrote.get(what, -9999.0)) < float(row.again):
		return false
	_wrote[what] = Clock.play_s
	return true


func _crime(crime: Dictionary) -> void:
	var one: Folk.One = null
	var slot := Folk.slot_of(int(crime.get("witness", 0)))
	if slot >= 0:
		one = phone.residents.lives[slot].one
	if one == null or _dice.randf() > float(row.share) * float(one.traits.social) or not _may("%s %d" % [crime.what, int(crime.get("case", 0))]):
		return
	var list: Array = row.crime.get(String(crime.what), row.crime.any)
	var desc := Memory.words(crime.desc)
	var car := Radio.car_words(crime.car)
	list = list.filter(func(t: String) -> bool: return not (t.contains("{car}") and car == ""))
	if list.is_empty():
		return
	var at := Vector3(float(crime.x), 0.0, float(crime.z))
	var text := pick(list, _dice).format({"at": _place(at), "desc": desc if car == "" else "%s in a %s" % [desc, car], "car": "a " + car if car != "" else "a car"})
	_soon(func() -> void: write(one.name, text, "crime", at))


## Whoever has it on video puts it up, and everybody reads what they looked like.
func _video(crime: Dictionary) -> void:
	var slot := Folk.slot_of(int(crime.get("witness", 0)))
	if slot < 0 or not _may("video %d" % int(crime.get("case", 0))):
		return
	var at := Vector3(float(crime.x), 0.0, float(crime.z))
	var text := pick(row.video, _dice).format({"at": _place(at), "desc": Memory.words(crime.desc)})
	var who: String = phone.residents.lives[slot].one.name
	_soon(func() -> void: write(who, text, "crime", at))


func _stolen(car: int, _by: int, owner: int) -> void:
	var slot := Folk.slot_of(owner) if owner != 0 else -1
	var r: Cars.Row = phone.theft.cars.rows.get(car) if phone.theft != null else null
	if slot < 0 or r == null or not _may("lost %d" % car):
		return
	var at := r.at
	var text := pick(row.lost, _dice).format({"car": Radio.car_words({"model": r.model, "color": r.color}), "at": _place(at), "plate": Dossier.plate(car)})
	var who: String = phone.residents.lives[slot].one.name
	_soon(func() -> void: write(who, text, "lost", at))


## The dead, by whoever knew them or knew of them; when their friends meet; and a place that is open again.
func _gone(news: Dictionary) -> void:
	var one := _somebody()
	if one == null or not _may("%s %s" % [news.kind, news.name]):
		return
	var at := Vector3(float(news.x), 0.0, float(news.z))
	var text := pick(row[news.kind], _dice).format({"name": news.name, "title": String(news.title).capitalize(), "at": _place(at), "shop": title(String(news.name)) if news.kind == "filled" else ""})
	_soon(func() -> void: write(one.name, text, "gone" if news.kind != "filled" else "shop", at))


func _soon(what: Callable) -> void:
	_later.append([Clock.play_s + _dice.randf_range(float(row.late[0]), float(row.late[1])), what])


## Something nobody said lately, or whatever is longest ago once everything has been said.
func _new_one(list: Array) -> String:
	if _said.is_empty():                       # a saved world: what is still in the feed
		_said = _posts().map(func(p: Array) -> String: return String(p[3]))
		_said.reverse()
	var left := list.filter(func(t: String) -> bool: return not t in _said)
	var out := pick(left, _dice) if not left.is_empty() else ""
	if left.is_empty():
		var oldest := _said.size()
		for t: String in list:
			var k := _said.find(t)
			if k < oldest:
				oldest = k
				out = t
	_said.erase(out)
	_said.append(out)
	if _said.size() > 200:
		_said.pop_front()
	return out


## What they would write about: what they do for fun, what is odd about them, the animal at home.
func _own(one: Folk.One) -> Array:
	var t := Gen.row("mind")
	var out: Array = []
	out.append_array(t.hobbies[one.mind.hobby].lines)
	if one.mind.quirk in row.quirks:           # the rest only works said to somebody's face
		out.append_array(t.quirks[one.mind.quirk].lines)
	for q: String in t.pets[one.mind.pet].get("lines", []):
		out.append(q.format({"pet": one.mind.called}))
	return out


func _nothing_much(when: float = -1.0) -> void:
	var h := fposmod(when if when >= 0.0 else Clock.game_s, 86400.0) / 3600.0
	var doors: Array = phone.residents.walks.doors
	var k := _dice.randf()
	if k < 0.16 and h > 7.0 and h < 22.0 and not phone.residents.open.is_empty():
		var door: int = phone.residents.open.keys()[_dice.randi() % phone.residents.open.size()]
		var use := String(doors[door].use)
		if (row.shop as Dictionary).has(use) and String(doors[door].get("name", "")) != "":
			write(title(String(doors[door].name)), _new_one(row.shop[use]), "shop", phone.residents.walks.door(door), when)
			return
	var one := _somebody()
	if one == null:
		return
	if k < 0.4 and one.work >= 0 and (row.job as Dictionary).has(String(doors[one.work].use)):
		write(one.name, _new_one(row.job[String(doors[one.work].use)]), "day", Vector3.INF, when)
		return
	if k < 0.4 + float(row.own):
		write(one.name, _new_one(_own(one)), "day", Vector3.INF, when)
		return
	for d: Array in row.day:
		if h >= float(d[0]) and h < float(d[1]):
			var named := doors.filter(func(x: Dictionary) -> bool: return x.use in ["cafe", "bar"] and String(x.get("name", "")) != "")
			write(one.name, _new_one(d[2]).format({"shop": title(String(named[_dice.randi() % named.size()].name)) if not named.is_empty() else "the place on the corner"}), "day", Vector3.INF, when)
			return


func second() -> void:
	if _dice == null:
		return
	for i in range(_later.size() - 1, -1, -1):
		if Clock.play_s > float(_later[i][0]):
			(_later.pop_at(i)[1] as Callable).call()
	if Clock.game_s > _next:
		_next = Clock.game_s + _dice.randf_range(float(row.every[0]), float(row.every[1])) * 60.0
		_nothing_much()
	if phone.weather != null and phone.weather.kind != _sky:
		_sky = phone.weather.kind
		for n in 1 + _dice.randi() % 2:
			var one := _somebody()
			if one != null and (row.weather as Dictionary).has(_sky):
				var text := _new_one(row.weather[_sky])
				_soon(func() -> void: write(one.name, text, "weather"))
	if phone.police != null:
		_police()


## A chase goes past somebody; a road is closed.
func _police() -> void:
	for c: Book.Case in phone.police.cases():
		if c.state == Book.State.CHASE and not _chased.has(c):
			_chased[c] = true
			var one := _somebody()
			var car := Radio.car_words(c.car)
			if one != null and _may("chase"):
				var at := c.last
				var text := pick((row.police.chase as Array).filter(func(t: String) -> bool: return car != "" or not t.contains("{car}")), _dice).format({"at": _place(at), "car": "a " + car})
				_soon(func() -> void: write(one.name, text, "police", at))
	for c: Book.Case in _chased.keys():
		if c.state == Book.State.CLOSED or not phone.police.cases().has(c):
			_chased.erase(c)
	for u: Object in phone.police.units:
		if String((u.get(&"hold") as Dictionary).get("what", "")) == "block" and _may("block"):
			var one := _somebody()
			var at: Vector3 = u.get(&"hold").at
			if one != null:
				write(one.name, pick(row.police.block, _dice).format({"at": _place(at)}), "police", at)


func asked(peer: int, what: String, arg: Variant) -> void:
	match what:
		"write":
			var text: String = phone.clean((arg as Array)[0] if arg is Array and not (arg as Array).is_empty() else null)
			if text == "" or not _may("player %d" % peer):
				return
			var p := write(phone.name_of(peer), text, "player")
			var by := _somebody() if _dice != null else null
			if by != null and _dice.randf() < 0.6:
				var list: Array = row.reply.any
				for w: String in row.reply:
					if text.to_lower().contains(w):
						list = row.reply[w]
						break
				var says := pick(list, _dice)
				var who := by.name
				_soon(func() -> void:
					write(who, "%s %s" % [p[2], says], "day")
					phone.buzz(peer, id, who, says, ["go", "home"]))
		"like":
			var mine: Dictionary = phone.rec(peer, id).get_or_add("liked", {})
			for p: Array in _posts():
				if arg is int and int(p[0]) == arg:
					p[6] = int(p[6]) + (-1 if mine.has(arg) else 1)
					if mine.has(arg):
						mine.erase(arg)
					else:
						mine[arg] = true
					phone.say(peer, id, "liked", mine.keys())
					phone.say_all(id, "likes", [p[0], p[6]])
					return


# ---------------------------------------------------------------------------------------------------------------- our phone
func got(what: String, x: Variant) -> void:
	match what:
		"feed":
			feed = (x[0] as Array).duplicate(true)
			got("liked", x[1])
		"post":
			feed.push_front((x as Array).duplicate())
			feed.resize(mini(feed.size(), int(row.sees)))
		"liked":
			liked.clear()
			for n: int in x:
				liked[n] = true
		"likes":
			for p: Array in feed:
				if p[0] == x[0]:
					p[6] = x[1]


func likes(p: Array) -> int:
	var age := maxf(Clock.game_s - float(p[4]), 0.0) / (Clock._game_per_tick * Clock.TICK_HZ)
	return int(float(p[5]) * (1.0 - pow(0.5, age / float(row.grows)))) + int(p[6])


func badge() -> int:
	return 0


func page(name: String, arg: Variant) -> Dictionary:
	match name:
		"home":
			var out: Array = [button("Write something", ["type", "write", "What's going on?"])]
			for p: Array in feed:
				out.append(post(String(p[1]), String(p[2]), String(p[3]), ago(float(p[4])), "%d like%s" % [likes(p), "" if likes(p) == 1 else "s"], ["go", "post", int(p[0])]))
			return {"title": "Puddle", "rows": out}
		"post":
			for p: Array in feed:
				if int(p[0]) == int(arg):
					var out: Array = [post(String(p[1]), String(p[2]), String(p[3]), ago(float(p[4])), "%d likes" % likes(p)), button("Take the like back" if liked.has(int(p[0])) else "Like it", ["ask", "like", int(p[0])])]
					if not (p[7] as Array).is_empty():
						out.append(button("Where is that", ["route", Vector3(float(p[7][0]), float(p[7][1]), float(p[7][2]))]))
					return {"title": "Post", "rows": out}
	return {}


func pages() -> Array:
	return [["home", null]] + ([["post", int(feed[0][0])]] if not feed.is_empty() else [])
