extends "res://tools/tests/store_test.gd"
## Who minds the money on the top floor of a bar (src/crime/counting.gd), on the waterfront: where they stand, what lies there by the hour, their
## rounds, a look around while they are away, the first word and what comes after it, a bang, money for some air, a gun in their
## face, closing time, and a guest who takes from the same table. `-- only <part ...>`.

const Counting := preload("res://src/crime/counting.gd")
const Players := preload("res://src/actors/players.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Footing := preload("res://src/interiors/footing.gd")

var counting: Counting
var bar: Vault.Place


func _title() -> String:
	return "COUNTING"


func _cheap() -> void:
	check(Cost.avg(&"counting") < 0.05, "they cost %.3f ms a frame, %.3f at most" % [Cost.avg(&"counting"), Cost.peak(&"counting")])


func _parts() -> Array:
	counting = play.counting
	for p in vault.all:
		if bar == null and not p.room.of.is_empty() and p.room.of.use == "bar" and Plan.make(p.room.of).has("watch"):
			bar = p
	return [["where", _where], ["hours", _hours_], ["rounds", _rounds], ["warned", _warned], ["bang", _bang], ["pay", _pays], ["gun", _gun], ["guest", _guest_sees]]


# ------------------------------------------------------------------------------------------------------------------- help
func _at(p: Array) -> Vector3:
	return bar.room.spot(p) + Vector3.UP * 0.05


func _w() -> Counting.Watch:
	return counting.watches.get(bar.i)


## That hour of the evening, somebody behind the bar, somebody new upstairs, ourselves at the door.
func _evening(h: float = 21.0, who: bool = true) -> void:
	_hour(h)
	me.put(bar.room.spot([float(bar.room.of.door), 7.0]) + Vector3.UP * 0.3)
	me.arms.raised = 0.0
	await _until(func() -> bool: return bar.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(bar, true)
	counting._state.clear()
	counting.watches.erase(bar.i)
	play.police.amnesty()
	Game.state.cash[Wallet.key_of(1)] = 0
	burg.state(bar.room).taken = 0
	await _until(func() -> bool: return _w() != null and _w().came, 8.0)
	if who:
		check(_w() != null and _w().came and Residents.heavy(_w().l), "somebody is up there")
	notes.clear()
	lines.clear()


## On the top floor, in another room than the money.
func _hide() -> Vector3:
	var row: Dictionary = bar.room.row
	var best := Vector3.INF
	var post := _p(row.watch.at)
	for m: Dictionary in row.more:
		if m.name != "up2":
			continue
		for q: Array in m.rooms:
			if q[0] in ["count", "corridor"]:
				continue
			var f := Footing.make(row.solids, Vector3(float(bar.room.of.door), 0.0, -0.75)) as Footing
			var at := f.nearest(Vector3((float(q[1][0]) + float(q[1][1])) * 0.5, post.y, (float(q[1][2]) + float(q[1][3])) * 0.5))
			if best == Vector3.INF or at.distance_to(post) > best.distance_to(post):
				best = at
	return best


static func _p(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Where one stands to reach the table.
func _before_table() -> Vector3:
	var row: Dictionary = bar.room.row
	var t := Counting._table_of(bar.room)
	var f := Footing.make(row.solids, Vector3(float(bar.room.of.door), 0.0, -0.75)) as Footing
	return f.nearest(Vector3(t[0], float(row.watch.at[1]), t[2]))


func _to_table() -> void:
	var t := Counting._table_of(bar.room)
	me.put(_at([_before_table().x, _before_table().y, _before_table().z]))
	await _until(func() -> bool: return play.players._stands(me), 3.0)
	await _face(bar.room.spot([t[0], t[1], t[2]]))


# ------------------------------------------------------------------------------------------------------------------ parts
func _where() -> void:
	var n := 0
	var posts := 0
	var fits := 0
	for map: String in ["waterfront", "halloway"]:
		var path := "res://baked/%s/places.json" % map
		if not FileAccess.file_exists(path):
			continue
		for r: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path)).rooms:
			if (r.get("of", {}) as Dictionary).get("use", "") != "bar" or Plan.floors(r.of) < 2:
				continue
			var row := Plan.make(r.of)
			if not (row.loot as Array).any(func(l: Array) -> bool: return l[3] == "count"):
				continue
			n += 1
			if not row.has("watch"):
				note("nobody minds %s" % r.id)
				continue
			posts += 1
			var w: Dictionary = row.watch
			var free := true
			for s: Array in row.solids:
				var a: Array = s[0]
				var c: Array = s[1]
				if float(c[1]) + float(a[1]) * 0.5 > float(w.at[1]) + 0.3 and float(c[1]) - float(a[1]) * 0.5 < float(w.at[1]) + 1.8 and absf(float(c[0]) - float(w.at[0])) < float(a[0]) * 0.5 + 0.2 and absf(float(c[2]) - float(w.at[2])) < float(a[2]) * 0.5 + 0.2:
					free = false
			var up := absf(Counting._p3(w.way[int(w.head)]).y - float(w.at[1])) < 0.05
			fits += int(free and up and (w.way as Array).size() > int(w.head) + 1)
	check(n >= 1 and posts == n and fits == n, "%d counting rooms, %d have somebody inside the door, %d of them stand free with a way to the stairs" % [n, posts, fits])


func _hours_() -> void:
	await _evening(16.0)
	var early := counting.pile(bar)
	_hour(23.0)
	await _wait(1.2)
	var late := counting.pile(bar)
	check(early >= 100 and late > early + 300 and counting.money(bar.room) > early, "$%d at four, $%d at eleven" % [early, late])
	var l := _w().l
	check(l.at.distance_to(bar.room.spot(bar.room.row.watch.at)) < 0.4 and float(l.one.traits.brave) >= 0.6, "%s, %d, stands inside the door" % [l.one.title, l.one.age])
	_staff(bar, false)
	await _until(func() -> bool: return not vault.is_open(bar), 12.0)
	await _until(func() -> bool: return counting.money(bar.room) == 0 and not Residents.heavy(l), 12.0)
	check(counting.money(bar.room) == 0 and not Residents.heavy(l), "when they close, whoever minds it goes home")


func _rounds() -> void:
	await _evening()
	var w := _w()
	var home := bar.room.spot(bar.room.row.watch.at)
	w.t = 0.0
	w.next = 2.0
	await _until(func() -> bool: return w.at == Counting.P.STAIRS and w.l.prowl == 0 and w.t > 0.0, 20.0)
	var head := Counting._p3(bar.room.row.watch.way[int(bar.room.row.watch.head)])
	check(w.at == Counting.P.STAIRS and w.l.at.distance_to(bar.room.spot([head.x, head.y, head.z])) < 0.5, "they go and look down the stairs, %.1f m from the money" % w.l.at.distance_to(home))
	w.look = 60.0
	await _to_table()
	var there := counting.pile(bar)
	check(me.prompt() == "TAKE THE MONEY", "meanwhile: %s" % me.prompt())
	await _tap()
	await _until(func() -> bool: return Wallet.has(1) > 0, 8.0)
	check(Wallet.has(1) >= there and counting.pile(bar) < 50, "$%d of $%d" % [Wallet.has(1), there])
	await _until(func() -> bool: return counting.money(bar.room) == 0, 2.0)
	await _wait(0.6)
	check(me.prompt() != "TAKE THE MONEY" and w.foes.is_empty(), "nothing more to take, and nobody saw it")
	check(play.police.cases().is_empty(), "nobody calls the police")
	_put(bar.room.spot([float(bar.room.of.door), 7.0]))
	lines.clear()
	w.look = 0.0
	await _until(func() -> bool: return w.alert > 0.0, 20.0)
	check(w.alert > 0.0 and lines.size() > 0, "back at the table: %s" % [lines])
	await _until(func() -> bool: return w.at == Counting.P.STAIRS, 14.0)
	check(w.at == Counting.P.STAIRS and w.l.mode in [M.OUT, M.WALK], "and they look for whoever it was")


func _warned() -> void:
	await _evening()
	var w := _w()
	w.next = 500.0
	var post: Dictionary = bar.room.row.watch
	var by := [float(post.at[0]) - sin(float(post.face)) * 1.1, post.at[1], float(post.at[2]) - cos(float(post.face)) * 1.1]
	me.put(_at(by))
	note("post %s, we %s, table %s, rooms %s" % [post, by, Counting._table_of(bar.room), bar.room.row.more[-1].rooms])
	await _wait(0.3)
	var t0 := Clock.tick_count
	await _until(func() -> bool: return not lines.is_empty(), 5.0)
	check(not lines.is_empty() and w.foes.is_empty(), "a word first: %s" % [lines])
	me.put(_at([bar.room.of.door, -1.2]))
	await _wait(2.0)
	check(w.warned.is_empty() and w.foes.is_empty(), "whoever goes is left alone")
	me.put(_at(by))
	await _until(func() -> bool: return not w.foes.is_empty(), 9.0)
	check(w.foes.has(1), "whoever stays is not, after %.1f s" % ((Clock.tick_count - t0) / 30.0))
	var full := me.health
	await _until(func() -> bool: return me.health < full or me.stun > 0.0, 20.0)
	check(me.health < full or me.stun > 0.0, "they come swinging: %d of %d left, %.1f m away, mode %d" % [int(me.health), int(full), w.l.at.distance_to(me.at()), w.l.mode])
	check(play.police.cases().is_empty(), "and no police: %s" % [_known()])
	me.put(bar.room.spot([float(bar.room.of.door), 30.0]) + Vector3.UP * 0.3)
	me.health = full
	await _until(func() -> bool: return w.over or w.l.mode == M.OUT and w.l.at.distance_to(bar.room.spot(post.at)) < 1.0, 40.0)
	note("afterwards: over %s, mode %d, %.1f m from the post" % [w.over, w.l.mode, w.l.at.distance_to(bar.room.spot(post.at))])


func _bang() -> void:
	await _evening()
	var w := _w()
	w.next = 500.0
	await _wait(1.0)
	counting.bang(bar.room.spot([0.0, 1.0, -3.0]), 30.0)
	check(w.at == Counting.P.STAIRS and not lines.is_empty(), "a bang downstairs: %s" % [lines])
	await _until(func() -> bool: return w.l.prowl == 0 and w.t > 2.0, 20.0)
	w.t = w.look
	await _until(func() -> bool: return w.at == Counting.P.POST and w.l.prowl == 0, 20.0)
	counting.bang(bar.room.spot([0.0, 1.0, -3.0]), 30.0)
	check(w.at == Counting.P.POST, "right after it, a second one doesn't get them there again")


func _pays() -> void:
	await _evening()
	var w := _w()
	w.next = 500.0
	Game.state.cash[Wallet.key_of(1)] = 1000
	w.l.one.traits.honest = 0.9
	counting.bribed(w.l, 1)
	check(w.at == Counting.P.POST and Wallet.has(1) == 1000, "an honest one won't: %s" % [lines])
	w.l.one.traits.honest = 0.3
	play.minds._bribe(w.l, me, 1, "", [])
	var paid := 1000 - Wallet.has(1)
	check(w.at == Counting.P.STAIRS and paid >= 60 and paid <= 300, "another needs some air for $%d: %s" % [paid, lines.back()])
	await _until(func() -> bool: return w.l.prowl == 0 and w.t > 0.0, 20.0)
	await _to_table()
	await _tap()
	await _until(func() -> bool: return Wallet.has(1) > 1000, 8.0)
	check(Wallet.has(1) > 1000 and w.foes.is_empty(), "$%d in our pockets" % Wallet.has(1))


func _gun() -> void:
	await _evening()
	var w := _w()
	w.next = 500.0
	w.l.one.traits.brave = 0.6
	w.l.gesture = Residents.HANDS
	w.l.held = 60.0
	await _to_table()
	await _tap()
	await _until(func() -> bool: return Wallet.has(1) > 0, 8.0)
	check(Wallet.has(1) > 0 and w.foes.is_empty(), "with their hands up they watch it go: $%d" % Wallet.has(1))
	w.l.gesture = 0
	w.l.held = 0.0
	await _until(func() -> bool: return w.foes.has(1), 6.0)
	check(w.foes.has(1), "and come after us as soon as they can: %s" % [lines])
	me.put(bar.room.spot([float(bar.room.of.door), 30.0]) + Vector3.UP * 0.3)
	await _wait(1.0)


func _guest_sees() -> void:
	await _evening()
	check(Game.host() == OK, "the district can be hosted")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/counting_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 60.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	if _w() == null or _w().over or not _w().came:
		await _evening()
	var w := _w()
	w.paid = 900.0
	counting._go(w, Counting.P.STAIRS, 900.0)
	me.put(_at([_hide().x, _hide().y, _hide().z]))
	var to := _before_table()
	(play.players.bodies[2] as Body).put(_at([to.x, to.y, to.z]))
	var there := counting.pile(bar)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.saw) >= there - 60 and String(x.prompt) == "TAKE THE MONEY", "the guest sees $%d of $%d on the table" % [x.saw, there])
	check(Wallet.has(2) >= there and int(x.left) == 0 and counting.money(bar.room) == 0, "takes it, and it is gone for both")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"saw": 0, "prompt": "", "left": -1}
	await _until(func() -> bool: return bar.room.ready and counting.near_money(bar.room, me.at()) and counting.money(bar.room) > 0, 40.0)
	await _wait(1.0)
	if counting.money(bar.room) > 0:
		var t := Counting._table_of(bar.room)
		x.saw = counting.money(bar.room)
		await _face(bar.room.spot([t[0], t[1], t[2]]))
		await _until(func() -> bool: return me.prompt() == "TAKE THE MONEY", 8.0)
		x.prompt = me.prompt()
		await _tap()
		await _until(func() -> bool: return counting.money(bar.room) == 0, 10.0)
		x.left = counting.money(bar.room)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
