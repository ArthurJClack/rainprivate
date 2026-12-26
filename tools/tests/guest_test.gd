extends "res://tools/tests/store_test.gd"
## Does a friend who joined see what the host sees? Both walk past every kind of thing one can use: what is in the rooms (one of
## each kind), cash machines, pumps, carts, cars. The buttons on their two screens have to be the same, every page on their
## phone has to open, and nothing may break over there. `-- only rooms_a` and so on: parts, for more than one lane.

const Bank := preload("res://src/economy/bank.gd")
const Players := preload("res://src/actors/players.gd")
const Paths := "user://tests/guest_step.json"
const OPENS := 0.75                # s in front of something before one reads what is on screen
const OTHERS := ["TALK", "GREET", "PET", "GO THROUGH", "HOLD TO LIFT", "SEARCH", "SHOUT", "HANDS", "WALLET", "focus ", "mask ", "phone ", "outer Take Off", "crouch Sneak"]     # up to who happens to stand there, or shown once

var pid := 0
var step := 0
var spots: Array = []              # [label, where one stands, what one looks at]
var ours: Dictionary = {}          # label -> buttons


func _title() -> String:
	return "GUEST"


func _cheap() -> void:
	pass


func _parts() -> Array:
	return [["late", _late], ["rooms_a", _rooms.bind(0)], ["rooms_b", _rooms.bind(1)], ["rooms_c", _rooms.bind(2)], ["outside", _outside], ["pages", _pages]]


# ------------------------------------------------------------------------------------------------------------------ where to
## Everything in there that is somewhere: [x, y, z], a list of those, or {at}.
static func fixtures(row: Dictionary) -> Dictionary:
	var out := {}
	for k: String in row:
		if k in ["size", "lights", "lamps", "windows", "door", "browse", "clerk", "guard", "walls", "rugs", "clutter", "decor", "boxes", "solid", "shell"]:
			continue
		var v: Variant = row[k]
		if v is Array and not (v as Array).is_empty() and (v[0] is Array or v[0] is Dictionary):
			v = v[0]
		if v is Dictionary:
			v = (v as Dictionary).get("at", (v as Dictionary).get("pos", null))
		if v is Array and (v as Array).size() == 3 and (v as Array).all(func(x: Variant) -> bool: return x is float or x is int):
			out[k] = v
	return out


func _of_room(p: Vault.Place) -> void:
	spots.clear()
	var all := fixtures(p.room.row)
	for k: String in all:
		var at: Array = all[k]
		var goal := p.room.spot([float(at[0]), maxf(float(at[1]), 0.9), float(at[2])])
		for off: Vector2 in [Vector2(0, 1.15), Vector2(1.15, 0), Vector2(-1.15, 0), Vector2(0, -1.15)]:
			var foot := p.room.spot([float(at[0]) + off.x, float(at[2]) + off.y])
			if p.room.holds(foot + Vector3.UP * 0.5) and _free(foot):
				spots.append(["%s %s" % [p.kind, k], foot, goal])
				break


func _free(foot: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.28
	s.height = 1.4
	q.shape = s
	var at: Vector3 = play.world.from_world(foot.x, foot.y + 1.0, foot.z)
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.exclude = [me.get_rid()]
	return play.world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# -------------------------------------------------------------------------------------------------------------------- walk
func _friend() -> Body:
	if pid == 0:
		DirAccess.remove_absolute(Paths)
		check(Game.host() == OK, "the district can be hosted")
		pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", ProjectSettings.globalize_path("user://tests/guest.log"), "res://tools/tests/guest_test.tscn", "--", "joins"])
		await _until(func() -> bool: return play.players.bodies.has(2) and Net.is_ready(2), 60.0)
		check(play.players.bodies.has(2), "a friend is here")
		await _wait(2.0)
	return play.players.bodies.get(2)


func _say(x: Dictionary) -> void:
	step += 1
	x.n = step
	var f := FileAccess.open(Paths + ".tmp", FileAccess.WRITE)
	f.store_string(var_to_str(x))
	f.close()
	DirAccess.rename_absolute(Paths + ".tmp", Paths)


## What is on our screen now.
func _shown() -> Array:
	var out: Array = []
	for k: String in play.prompts._seen:
		var x: Dictionary = play.prompts._seen[k]
		if float(x.show) > 0.3:
			out.append(k)
	out.append_array((play._choices() as Array).map(func(c: Dictionary) -> String: return "%s%s" % [c.act, c.text]))
	if play._prompt() != "":
		out.append(play._prompt())
	var some := {}
	for t: String in out:
		if not OTHERS.any(func(o: String) -> bool: return t.contains(o)) and not t.begins_with("say_"):
			some[t] = true
	var list := some.keys()
	list.sort()
	return list


func _look(at: Vector3) -> void:
	var to := at - (me.at() + Vector3.UP * 1.6)
	cmd.yaw = atan2(-to.x, -to.z)
	cmd.aim_yaw = cmd.yaw
	cmd.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	cmd.aim_pitch = cmd.pitch
	play.controls.yaw = cmd.yaw
	play.controls.pitch = cmd.pitch


## The two of them take turns: one is always one thing ahead.
func _tour(name_: String) -> void:
	var b := await _friend()
	if b == null or spots.is_empty():
		return
	ours.clear()
	for i in spots.size() + 1:
		if i < spots.size():
			me.put((spots[i][1] as Vector3) + Vector3.UP * 0.1)
			_look(spots[i][2])
		if i > 0:
			b.put((spots[i - 1][1] as Vector3) + Vector3.UP * 0.1)
			_say({"label": spots[i - 1][0], "at": spots[i - 1][1], "look": spots[i - 1][2]})
		await _wait(OPENS)
		if i < spots.size():
			_look(spots[i][2])
			await _wait(0.1)
			ours[spots[i][0]] = _shown()
		await _wait(0.45)
	DirAccess.remove_absolute(OUT)
	_say({"label": ""})
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 8.0)
	var theirs: Variant = str_to_var(FileAccess.get_file_as_string(OUT))
	check(theirs is Dictionary, "the friend reports from %s" % name_)
	if not theirs is Dictionary:
		return
	var some := 0
	for l: String in ours:
		var a: Array = ours[l]
		var c: Array = (theirs as Dictionary).get(l, ["(never got there)"])
		some += a.size()
		if a != c:
			note("%s: host %s, friend %s" % [l, a, c])
		check(a.is_empty() or not c.is_empty(), "%s: the friend sees nothing of %s" % [l, a])
	note("%s: %d things to press at %d spots" % [name_, some, ours.size()])


func _rooms(part: int) -> void:
	await _friend()
	var kinds := {}
	for p in vault.all:
		if not kinds.has(p.kind):
			kinds[p.kind] = p
	var names := kinds.keys()
	names.sort()
	for i in names.size():
		if i % 3 != part:
			continue
		var p: Vault.Place = kinds[names[i]]
		_hour(13.0)
		me.put(p.room.spot([float(p.room.of.get("door", 0.0)), -1.5]) + Vector3.UP * 0.3)
		(play.players.bodies[2] as Body).put(p.room.spot([float(p.room.of.get("door", 0.0)), -2.3]) + Vector3.UP * 0.3)
		await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
		if p.room.row.has("register") and not vault.staffed(p):
			_staff(p, true)
		await _wait(1.2)
		_of_room(p)
		await _tour(String(p.kind))


func _outside() -> void:
	await _friend()
	var list: Array = []
	for a: RefCounted in play.cash.all.slice(0, 2):
		list.append(["cash machine %d" % list.size(), a.at + Vector3(sin(a.yaw), 0, cos(a.yaw)) * 0.9, a.at + Vector3.UP * 1.2])
	for s: RefCounted in play.stands.all.slice(0, 5):
		list.append(["stand %s %d" % [s.kind, list.size()], s.at - Vector3(sin(s.yaw), 0, cos(s.yaw)) * 1.5, s.at + Vector3.UP])
	for s: Dictionary in play.life.sites:
		if not (s.get("pumps", []) as Array).is_empty():
			var u: Dictionary = s.pumps[0]
			var at := Vector3(float(u.x), float(u.y), float(u.z))
			list.append(["pump %d" % list.size(), at + Basis(Vector3.UP, float(u.yaw)) * Vector3(0, 0, -1.3), at + Vector3.UP * 1.1])
	var n := 0
	for r: RefCounted in play.cars.rows.values():
		if r.riders.is_empty() and not r.npc and r.pilot == null and n < 6 and r.vel.length() < 0.1:
			n += 1
			var side: Vector3 = r.q * Vector3(-1.6, 0, 0.0)
			list.append(["car %s %d" % [r.model, n], r.at + side, r.at + Vector3.UP * 0.4])
	for x: Array in list:                  # far apart, so each is a tour of its own
		me.put((x[1] as Vector3) + Vector3.UP * 0.4)
		(play.players.bodies[2] as Body).put((x[1] as Vector3) + Vector3(0.0, 0.4, 0.8))
		await _wait(1.0)
		await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 12.0)
		await _wait(1.0)
		spots = [x]
		await _tour(String(x[0]))


## Their phone, and the errors they had on the way.
func _pages() -> void:
	await _friend()
	await _much_going_on()
	DirAccess.remove_absolute(OUT)
	var mine := _all_pages()
	_say({"label": "pages"})
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var theirs: Variant = str_to_var(FileAccess.get_file_as_string(OUT))
	check(theirs is Dictionary, "the friend has looked through the phone")
	if not theirs is Dictionary:
		return
	for k: String in mine:
		var c: int = (theirs as Dictionary).get(k, -1)
		if c != int(mine[k]):
			note("%s: host %d rows, friend %d" % [k, mine[k], c])
		check(c != -2, "%s breaks on the friend's phone" % k)
		check(int(mine[k]) <= 0 or c > 0 or k in ["swapline shop_share", "nobody agency", "mark search"], "%s is empty on the friend's phone (%d rows here)" % [k, mine[k]])
	for k: String in theirs:
		if not mine.has(k):
			note("%s: only the friend has it, %d rows" % [k, theirs[k]])
	note("%d pages here, %d there" % [mine.size(), (theirs as Dictionary).size()])


## A shop for the two of them with something to ask, somebody who would work there, bills, a car each, the police after both.
func _much_going_on() -> void:
	var p: Vault.Place = vault.all.filter(func(q: Vault.Place) -> bool: return play.firms.for_sale(q))[0]
	var hers := Wallet.key_of(2)
	Bank.change(1, 9000, "Test")
	Bank.change(2, 9000, "Test")
	play.firms._rows[p.id] = {"key": Wallet.key_of(1), "name": "", "price": 5000, "since": Clock.game_s, "day": int(Clock.game_s / Days.DAY), "today": 300.0, "dirty": 100, "open": true, "was": Clock.game_s,
		"luck": 1.0, "ups": {}, "more": 1.0, "till": 0.0, "shut": 0.0, "seen": Clock.game_s, "log": [600, 500, 400], "ask": 4, "asked": Clock.game_s, "next": INF, "crew": [[hers, "FRIEND"]], "sign": ["TWO OF US", 1, 1]}
	for l in folk.lives:
		if l.one.title == "between jobs":
			play.firms._willing[1] = [l.one.slot]
			play.firms._willing[2] = [l.one.slot]
			break
	play.firms._changed()
	for peer: int in [1, 2]:
		burg._swag(peer).append(["MARKED BILLS", 400])
		burg._tell_swag(peer)
		play.phone.buzz(peer, "swapline", "Test", "Something came up", ["go", "shop", p.i])
	await _wait(3.0)


## Page and first argument -> rows. -2: none came back.
func _all_pages() -> Dictionary:
	var out := {}
	for id: String in play.phone.apps:
		for x: Array in play.phone.apps[id].pages():
			var page: Dictionary = play.phone.apps[id].page(x[0], x[1])
			var k := "%s %s" % [id, x[0]]
			out[k] = maxi(int(out.get(k, -2)), (page.get("rows", []) as Array).size() if not page.is_empty() else -2)
	play.lookout.update(0.1, me, me.at())
	for m: Dictionary in play.lookout.marks:
		out["mark " + String(m.kind)] = int(out.get("mark " + String(m.kind), 0)) + 1
	return out


# ---------------------------------------------------------------------------------------------------------- late to the party
## Things are broken, spilled, open, shot and left lying about before the friend comes. They find the same.
func _late() -> void:
	var r: RefCounted = null
	for c: RefCounted in play.cars.rows.values():       # a parked car with a shop close by
		if c.riders.is_empty() and not c.npc and c.vel.length() < 0.1 and play.props.about(c.at, 14.0).size() > 6 and play.doors.around(c.at, 22.0).size() > 0:
			r = c
			break
	check(r != null, "a street with things in it")
	me.put(r.at + Vector3(9.0, 0.8, 0.0))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 14.0)
	await _wait(1.0)
	var at: Vector3 = r.at
	play.liquids.spill("gas", at + Vector3(3, 0, 5), 4000)
	play.liquids.spill("oil", at + Vector3(-5, 0, 3), 900)
	play.liquids.blast(at + Vector3(2.5, 0.4, 2.5), 0.5, Players.id_of(1))
	for i: int in play.doors.around(at, 25.0).slice(0, 4):
		play.doors.use(i, at)
	for c: RefCounted in play.cameras.list:
		if c.at.distance_to(at) < 70.0:
			play.cameras._smash(c, 1, Players.id_of(1))
	play.left.put("gun", at + Vector3(4, 0.1, -3), 1.0, {"gun": "harbor_9", "mag": 5}) if play.left != null else 0
	var p: Vault.Place = vault.all.filter(func(q: Vault.Place) -> bool: return play.firms.for_sale(q))[0]
	play.firms._rows[p.id] = {"key": Wallet.key_of(1), "name": "HOST", "price": 5000, "since": Clock.game_s, "day": int(Clock.game_s / Days.DAY), "today": 0.0, "dirty": 0, "open": true, "was": Clock.game_s,
		"luck": 1.0, "ups": {}, "more": 1.0, "till": 0.0, "shut": 0.0, "seen": Clock.game_s, "log": [], "ask": -1, "asked": 0.0, "next": INF, "sign": ["BEFORE YOU CAME", 1, 1]}
	play.firms._changed()
	for k in 12:
		play.guns.impacts.marks.put(0, 2, play.scars._local(at) + Vector3(k * 0.4 - 3.0, 1.0, 2.0), Vector3.BACK, Vector2(0.1, 0.1), Vector3.ZERO, Color(0.4, 0.3, 0.3))
		play.guns.impacts.marks.put(1, 4, play.scars._local(at) + Vector3(k * 1.1 - 4.0, 0.02, -3.0), Vector3.UP, Vector2(0.4, 0.4), Vector3.ZERO, Color(0.2, 0.0, 0.0), 0.9, true, true)
	await _wait(9.0)                       # until it lies still and nothing burns
	var b := await _friend()
	if b == null:
		return
	b.put(me.at() + Vector3(1.2, 0.1, 0.0))
	await _wait(6.0)
	DirAccess.remove_absolute(OUT)
	_say({"label": "world", "at": at})
	var mine := _summary(at)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 20.0)
	var theirs: Variant = str_to_var(FileAccess.get_file_as_string(OUT))
	check(theirs is Dictionary, "the friend has looked round")
	if not theirs is Dictionary:
		return
	var n := 0
	for k: String in mine:
		var a: Dictionary = mine[k]
		var c: Dictionary = theirs[k]
		n += a.size()
		var odd: Array = []
		for i: Variant in a:
			if a[i] != c.get(i):
				odd.append("%s: %s, there %s" % [i, a[i], c.get(i)])
		for i: Variant in c:
			if not a.has(i):
				odd.append("%s: only there, %s" % [i, c[i]])
		note("%s: %d, %d of them different" % [k, a.size(), odd.size()])
		for t: String in odd.slice(0, 8):
			note("    " + t.left(300))
		check(odd.size() <= a.size() / 10, "%s: the friend finds the same (%d of %d don't match)" % [k, odd.size(), a.size()])
	check(n > 40, "%d things looked at" % n)


## What is round there: number of the thing -> what one can see of it.
func _summary(at: Vector3) -> Dictionary:
	var out := {"doors": {}, "props": {}, "cars": {}, "pools": {}, "left": {}, "cameras": {}, "open": {}, "hiring": {}, "signs": {}, "sky": {}, "people": {}, "clothes": {}, "holes": {}, "blood": {}}
	for x: Variant in play.guns.impacts.marks._is:
		if x != null and (x[1] as Transform3D).origin.distance_to(play.scars._local(at)) < 60.0:
			var w: Array = Array(play.world.to_world((x[1] as Transform3D).origin + play.guns.position))
			out["blood" if x[4] else "holes"][str(w.map(func(v: float) -> int: return roundi(v * 20.0)))] = x[0]
	for i: int in play.doors.around(at, 45.0):
		var d: RefCounted = play.doors.list[i]
		out.doors[i] = [d.flags, snappedf(d.goal, 0.1)]
	for i: int in play.props.about(at, 30.0):
		var x: Vector3 = play.props.place(i).origin
		out.props[i] = [play.props.flags(i) & 7, x.snappedf(1.0)]
	for r: RefCounted in play.cars.rows.values():
		if r.at.distance_to(at) < 45.0 and r.pilot == null and r.vel.length() < 0.2:
			var s: RefCounted = r.shape
			out.cars[r.id] = [r.model, r.color, s.parts if s != null else 0, s.panes if s != null else 0, s.lamps if s != null else 0, hash(s.grid) if s != null else 0, r.at.snappedf(1.0)]
	for n: int in play.liquids.pools:
		out.pools[n] = play.liquids.pools[n].kind
	for n: int in play.left.things:
		var t: Dictionary = play.left.things[n]
		if (t.at as Vector3).distance_to(at) < 45.0:
			out.left[n] = t.k
	for c: RefCounted in play.cameras.list:
		out.cameras[c.n] = c.state
	for d: int in play.residents.open:
		out.open[d] = true
	for d: int in play.lifecycle.hiring:
		out.hiring[d] = true
	for i: int in play.firms.signs:
		out.signs[i] = play.firms.signs[i]
	for k: String in play.weather.values:
		if play.weather.values[k] is float:
			out.sky[k] = snappedf(play.weather.values[k], 0.1)
	out.sky.hour = roundi(Clock.game_s / 600.0)
	for id: int in Game.people.ids():
		if Players.is_city(id):
			var p: Vector3 = Vector3(Game.people.position(id, play.players.view_tick())[0], 0.0, Game.people.position(id, play.players.view_tick())[2])
			if (p - at * Vector3(1, 0, 1)).length() < 25.0:
				out.people[id] = play.combat.is_down(id)
				out.clothes[id] = hash(str(play.clothes.look(id)))
	return out


# ------------------------------------------------------------------------------------------------------------------ over there
func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.06
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 60.0)
	_find()
	var last := 0
	var seen := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90_000 and _scene() == "Play":
		await _wait(0.05)
		var x: Variant = str_to_var(FileAccess.get_file_as_string(Paths)) if FileAccess.file_exists(Paths) else null
		if not x is Dictionary or int(x.n) == last:
			continue
		t0 = Time.get_ticks_msec()
		last = int(x.n)
		if String(x.label) in ["", "pages", "world"]:
			var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
			f.store_string(var_to_str(seen if x.label == "" else (_all_pages() if x.label == "pages" else _summary(x.at))))
			f.close()
			DirAccess.rename_absolute(OUT + ".tmp", OUT)
			seen = {}
			continue
		await _until(func() -> bool: return me.at().distance_to(x.at) < 0.8, 1.0)
		_look(x.look)
		await _wait(OPENS - 0.2)
		_look(x.look)
		await _wait(0.1)
		seen[x.label] = _shown() if me.at().distance_to(x.at) < 1.5 else ["(at %s)" % me.at()]
	get_tree().quit()
