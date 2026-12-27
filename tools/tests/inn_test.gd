extends "res://tools/tests/store_test.gd"
## Rooms for the night (src/economy/inn.gd), on the waterfront: what is upstairs, a key from the desk, a bed and a bath, a door
## that locks behind one, somebody else's room and suitcase, the card behind the desk, people asleep in their own beds, the next
## morning, and a guest who does the same. `-- only <part ...>`.

const Inn := preload("res://src/economy/inn.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Players := preload("res://src/actors/players.gd")
const Clothes := preload("res://src/clothing/clothes.gd")

var inn: Inn
var houses: Array = []             # Vault.Place with guest rooms


func _title() -> String:
	return "INN"


func _cheap() -> void:
	check(Cost.avg(&"inn") < 0.05, "they cost %.3f ms a tick, %.3f at most" % [Cost.avg(&"inn"), Cost.peak(&"inn")])


func _parts() -> Array:
	inn = play.inn
	for p in vault.all:
		if p.kind == Inn.KIND and Plan.climb(p.room.of) > 0.0:
			houses.append(p)
	return [["where", _where], ["rent", _rent], ["morning", _next_morning], ["thief", _thief], ["card", _card], ["asleep", _asleep], ["maid", _maid], ["seen", _maid_sees], ["breakfast", _breakfast], ["supper", _supper], ["guest", _guest_sees]]


# ------------------------------------------------------------------------------------------------------------------- help
## In the lobby, the house loaded, nobody after us.
func _before(p: Vault.Place, hour: float, staffed: bool) -> void:
	_hour(hour)
	me.put(p.room.spot([float(p.room.of.door), 0.1, -1.0]))
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(p, staffed)
	play.police.amnesty()
	if burg.state(p.room) != null:
		burg.state(p.room).alarm = A.OFF
	(inn._state.rent as Dictionary).clear()
	(inn._state.cards as Dictionary).clear()
	inn._sent.clear()
	await _until(func() -> bool: return inn.full.has(p.room.door), 3.0)
	await _until(func() -> bool: return range(Inn.rooms(p.room).size()).all(func(k: int) -> bool: return absf(play.doors.list[Inn.leaf(p.room, k)].angle) < 0.02), 6.0)      # shut since the last part
	await _wait(0.6)
	notes.clear()
	lines.clear()


## By the door of a room: that far into it (in the hall: below 0), looking at the door or past it.
func _by(r: Rooms.Room, k: int, into: float) -> Vector3:
	var d: Object = play.doors.list[Inn.leaf(r, k)]
	var h: Vector3 = play.doors.handle(Inn.leaf(r, k))
	var out := Basis(Vector3.UP, d.yaw) * Vector3(0, 0, into)
	return Vector3(h.x, r.at.y + float(Inn.rooms(r)[k].y), h.z) + out + (d.at - h) * Vector3(0.3, 0, 0.3) + Vector3.UP * 0.05


func _desk(p: Vault.Place) -> void:
	var reg: Array = p.room.row.register
	await _put(p.room.spot([reg[0], 0.0, float(p.room.row.back_at) + 2.6]))
	var s := signf(float(reg[0]))
	for far: float in [0.9, 1.1, 1.3]:
		await _put(p.room.spot([float(reg[0]) - s * far, 0.0, reg[2]]))
		await _face(p.room.spot(reg))
		if me.prompt().begins_with("A ROOM"):
			return


## One where nobody of the town stays, and one where somebody does.
func _one(p: Vault.Place, full: bool) -> int:
	for k in Inn.rooms(p.room).size():
		if inn.taken(p.room, k) == full:
			return k
	return -1


## Stands somewhere free by that thing in a room and looks at it. false: no prompt there that starts like this.
func _at(at: Vector3, floor_: float, starts: String) -> bool:
	for far: float in [0.8, 0.6, 1.0]:
		for a in 12:
			var q := Vector3(at.x, floor_ + 0.05, at.z) + Basis(Vector3.UP, a * TAU / 12.0) * Vector3(0, 0, far)
			var r := inside.at(q)
			if r == null or Inn.room_at(r, q) != Inn.room_at(r, Vector3(at.x, floor_ + 0.05, at.z)):
				continue
			me.put(q)
			await _wait(0.15)
			if Vector2(me.at().x - q.x, me.at().z - q.z).length() > 0.25 or absf(me.at().y - q.y) > 0.25:
				continue
			await _face(at)
			if me.prompt().begins_with(starts):
				return true
	return false


## With a key: once for the lock, once for the door.
func _opens(leaf: int) -> void:
	for i in 3:
		if absf(play.doors.list[leaf].goal) < 0.3:
			await _tap()
			await _wait(0.5)


func _hold(s: float) -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(s)
	cmd.buttons = 0
	await _wait(0.2)


# ------------------------------------------------------------------------------------------------------------------ parts
func _where() -> void:
	check(houses.size() >= 2, "%d hotels have rooms upstairs" % houses.size())
	var seen: Dictionary = {}
	for p: Vault.Place in houses:
		var row := Plan.make(p.room.of)
		seen[(row.inn as Array).size()] = true
		check((row.inn as Array).size() >= 2 and (row.inn as Array).all(func(q: Dictionary) -> bool: return int(q.door) >= 0 and int(q.bed) < (row.beds as Array).size()), "%s: %d, each with a door and a bed" % [p.room.of.name, (row.inn as Array).size()])
		check(row.loot.filter(func(l: Array) -> bool: return l[3] == "suitcase").size() == (row.inn as Array).size(), "and a rack for a suitcase")
	var p: Vault.Place = houses[0]
	await _before(p, 14.0, true)
	for k in Inn.rooms(p.room).size():
		check(play.doors.locked(Inn.leaf(p.room, k)), "room %d is locked" % int(Inn.rooms(p.room)[k].no))
		check(Inn.room_at(p.room, _by(p.room, k, 0.8)) == k and Inn.room_at(p.room, _by(p.room, k, -0.7)) < 0, "and is where its door is")


func _rent() -> void:
	var p: Vault.Place = houses[0]
	var r := p.room
	await _before(p, 14.0, true)
	Wallet.change(1, -Wallet.has(1), &"test")
	Wallet.change(1, 30, &"test")
	# Whoever lives there has a room already: send them off, so there is one.
	await _empty(p)
	await _desk(p)
	check(me.prompt().begins_with("A ROOM FOR $"), "at the desk: \"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return not notes.is_empty(), 2.0)
	check(notes.has("NOT ENOUGH CASH") and inn.own(1, r) < 0, "$30 is not enough")
	Wallet.change(1, 900, &"test")
	notes.clear()
	var had := Wallet.has(1)
	await _tap()
	await _until(func() -> bool: return inn.own(1, r) >= 0, 2.0)
	var k := inn.own(1, r)
	check(k >= 0 and had - Wallet.has(1) == inn.price(r, k), "a room for $%d %s" % [had - Wallet.has(1), notes])
	if k < 0:
		return
	check(not me.prompt().begins_with("A ROOM"), "one is enough: \"%s\"" % me.prompt())
	var leaf := Inn.leaf(r, k)
	var other := (k + 1) % Inn.rooms(r).size()
	await _put(_by(r, other, -0.7))
	await _face(play.doors.handle(Inn.leaf(r, other)))
	await _tap()
	await _wait(0.5)
	check(play.doors.locked(Inn.leaf(r, other)), "the key doesn't fit next door")
	await _put(_by(r, k, -0.7))
	await _face(play.doors.handle(leaf))
	note("before our door: %s" % me.prompt())
	check(me.latch.has(leaf), "the key is for it")
	await _opens(leaf)
	check(absf(play.doors.list[leaf].goal) > 0.3, "ours opens with it")
	await _put(_by(r, k, 0.9))
	check(inside.at(me.at()) == r and Inn.room_at(r, me.at()) == k, "and we are in")
	await _until(func() -> bool: return absf(play.doors.list[leaf].goal) < 0.1 and play.doors.locked(leaf), 12.0)
	check(play.doors.locked(leaf), "it falls shut and locks")
	# Well again.
	Clothes.soiled[Players.id_of(1)] = PackedFloat32Array([0.5, 0.6, 0.7, 0.4, 0.5])
	var up := r.at.y + float(Inn.rooms(r)[k].y)
	check(await _at(inn.where(p, Inn.W.BATH, k), up, "WASH UP"), "the bath: \"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return notes.has("CLEAN AGAIN"), 2.0)
	var s: PackedFloat32Array = Clothes.soiled.get(Players.id_of(1), PackedFloat32Array([0, 0, 0, 0, 0]))
	check(s[2] < 0.01 and s[4] < 0.01 and absf(s[3] - 0.4) < 0.05, "takes off blood and dye, and mends nothing %s" % [s])
	check(await _at(inn.where(p, Inn.W.BED, k), up, "REST"), "the bed: \"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return notes.has("RESTED"), 2.0)
	check(notes.has("RESTED"), "makes one well")
	# Out needs no key.
	await _put(_by(r, k, 0.6))
	await _face(play.doors.handle(leaf))
	check(me.prompt().begins_with("OPEN"), "from inside it just opens: \"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return absf(play.doors.list[leaf].goal) > 0.3, 2.0)
	check(absf(play.doors.list[leaf].goal) > 0.3, "and out")


## Nobody of the town stays in there (until the next part).
func _empty(p: Vault.Place) -> void:
	for l in folk.lives:
		if l.one.home == p.room.door:
			l.set_meta("home", l.one.home)
			l.one.home = folk.lives[9].one.home if folk.lives[9].one.home != p.room.door else folk.lives[12].one.home
	inn._ranked = -1
	inn._sent.clear()
	await _until(func() -> bool: return _one(p, true) < 0, 4.0)


## Somebody lives there: their first room is ours to visit.
func _full(p: Vault.Place) -> Residents.Life:
	for l in folk.lives:
		if l.has_meta("home"):
			l.one.home = l.get_meta("home")
			l.remove_meta("home")
	var l: Residents.Life = null
	for o in folk.lives:
		if o.one.home == p.room.door:
			l = o
			break
	if l == null:
		l = folk.lives[20]
		l.one.home = p.room.door
	inn._ranked = -1
	inn._sent.clear()
	await _until(func() -> bool: return inn.taken(p.room, inn.room_of(l)), 4.0)
	return l


func _next_morning() -> void:
	var p: Vault.Place = houses[0]
	var r := p.room
	await _before(p, 14.0, true)
	await _empty(p)
	Wallet.change(1, 900, &"test")
	await _desk(p)
	await _tap()
	await _until(func() -> bool: return inn.own(1, r) >= 0, 2.0)
	var k := inn.own(1, r)
	check(k >= 0, "a room")
	Clock.game_s = (Clock.day() + 1) * Days.DAY + 10.5 * Days.H
	await _wait(1.0)
	check(inn.own(1, r) == k, "ours until eleven the next day")
	_hour(11.2)
	await _until(func() -> bool: return inn.own(1, r) < 0, 14.0)
	check(inn.own(1, r) < 0 and not inn.leaves(1).has(Inn.leaf(r, maxi(k, 0))), "then the key stops working")


func _thief() -> void:
	var p: Vault.Place = houses[0]
	var r := p.room
	await _before(p, 14.0, false)
	var l: Residents.Life = await _full(p)
	_send(l, -1, Days.Act.HOME)
	var k := inn.room_of(l)
	check(k >= 0 and inn.taken(r, k), "somebody stays in room %d" % int(Inn.rooms(r)[k].no))
	check(inn.leaf_of(l) == [Inn.leaf(r, k)], "their key fits it")
	var leaf := Inn.leaf(r, k)
	await _put(_by(r, k, -0.7))
	await _face(play.doors.handle(leaf))
	check(play.doors.locked(leaf) and not me.prompt().is_empty(), "from the hall: \"%s\"" % me.prompt())
	var heard: Array = []
	var hear := func(i: int, how: String, _at_: Vector3) -> void:
		if i == leaf:
			heard.append(how)
	play.doors.went.connect(hear)
	await _hold(6.0)
	check(heard.has("pick") and not play.doors.locked(leaf), "its lock can be picked %s" % [heard])
	play.doors.went.disconnect(hear)
	play.doors.picked(leaf)
	await _put(_by(r, k, 0.9))
	check(burg.trespasses(1, r), "in there we are a thief")
	var bags := -1
	for i in (r.row.loot as Array).size():
		var x: Array = r.row.loot[i]
		if x[3] == "suitcase" and Inn.room_at(r, r.spot([x[0], x[1], x[2]])) == k:
			bags = i
	var at: Array = r.row.loot[bags]
	check(await _at(r.spot([at[0], at[1], at[2]]), r.at.y + float(Inn.rooms(r)[k].y), "SEARCH"), "a suitcase: \"%s\"" % me.prompt())
	notes.clear()
	await _hold(0.2)
	await _until(func() -> bool: return burg.state(r).taken & (1 << bags) != 0, 8.0)
	check(burg.state(r).taken & (1 << bags) != 0, "we have been through it %s" % [notes])
	# An empty room has nothing to take.
	await _empty(p)
	await _put(_by(r, k, 0.9))
	check(not burg.trespasses(1, r) or not burg.inside.is_open(r), "a room nobody has is nobody's")
	check(not inn.has_bags(r, me.at()), "and nothing is in it")


func _card() -> void:
	var p: Vault.Place = houses[0]
	var r := p.room
	await _before(p, 14.0, false)
	var at := inn.where(p, Inn.W.CARD)
	me.put(r.spot(r.row.clerk.at) + Vector3.UP * 0.1 if (r.row.clerk.at as Array).size() == 3 else r.spot([r.row.clerk.at[0], 0.1, r.row.clerk.at[1]]))
	await _wait(0.4)
	await _face(at)
	check(me.prompt().begins_with("TAKE THE KEY CARD"), "behind the desk: \"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return notes.has("A CARD FOR EVERY ROOM"), 2.0)
	var all := Inn.rooms(r)
	check(range(all.size()).all(func(k: int) -> bool: return inn.leaves(1).has(Inn.leaf(r, k))), "it fits every door")
	for k: int in [0, all.size() - 1]:
		await _put(_by(r, k, -0.7))
		await _face(play.doors.handle(Inn.leaf(r, k)))
		await _opens(Inn.leaf(r, k))
		check(absf(play.doors.list[Inn.leaf(r, k)].goal) > 0.3, "room %d opens" % int(all[k].no))
	Clock.game_s += 9.0 * Days.H
	await _wait(0.5)
	check(inn.leaves(1).is_empty(), "by night it has been changed")


func _asleep() -> void:
	var p: Vault.Place = houses[1]
	var r := p.room
	await _before(p, 3.0, false)
	var l: Residents.Life = await _full(p)
	l.one.traits.calm = 0.3
	l.one.traits.brave = 0.4
	l.one.gun = ""
	_send(l, r.door, Days.Act.HOME)
	var k := inn.room_of(l)
	await _until(func() -> bool: return l.pose == 2, 5.0)
	check(l.pose == 2 and Inn.room_at(r, l.at) == k, "asleep in room %d, in their own bed" % int(Inn.rooms(r)[k].no))
	await _put(_by(r, k, -0.7))
	burg._loud(burg.state(r), 1.2)
	await _wait(1.0)
	check(l.pose == 2, "noise in the hall stays there")
	play.doors.picked(Inn.leaf(r, k))
	await _put(_by(r, k, 0.8))
	burg._loud(burg.state(r), 1.2)
	await _until(func() -> bool: return l.pose != 2, 4.0)
	check(l.pose != 2 and not lines.is_empty(), "beside their bed it wakes them: %s" % [lines])
	await _until(func() -> bool: return play.police.cases().any(func(c: Object) -> bool: return c.what in ["break_in", "burglary"]), 60.0)
	check(play.police.cases().any(func(c: Object) -> bool: return c.what in ["break_in", "burglary"]), "and they call the police")


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	var p: Vault.Place = houses[0]
	await _before(p, 14.0, true)
	await _empty(p)
	inn.maids.rounds.clear()
	me.put(p.room.at + Basis(Vector3.UP, p.room.yaw) * Vector3(0, 0.1, 4.0))
	_hour(9.55)
	await _until(func() -> bool: return inn.maids.cart_at(p.room) == 0, 8.0)
	check(inn.maids.cart_at(p.room) == 0, "somebody has begun to clean")
	if inn.maids.cart_at(p.room) == 0:
		inn.maids.rounds[p.room.door].l.held = 9999.0      # and stays at the first door
	check(Game.host() == OK, "the district can be hosted")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/inn_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 30.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	Wallet.change(2, 900, &"test")
	await _desk(p)
	var by := me.at()
	me.put(p.room.spot([float(p.room.of.door), 0.1, -1.0]))
	(play.players.bodies[2] as Body).put(by + Vector3.UP * 0.05)
	await _until(func() -> bool: return inn.own(2, p.room) >= 0, 40.0)
	var k := inn.own(2, p.room)
	check(k >= 0, "the guest gets a room")
	if k >= 0:
		(play.players.bodies[2] as Body).put(_by(p.room, k, -0.7))
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.room) == k and bool(x.open), "knows which, and opens it")
	check(bool(x.cart), "and sees the cart where it is")


## Down to the buffet, to a table, and up again; and a plate for us.
func _breakfast() -> void:
	var eats: Node = inn.breakfast
	var laid := 0
	var with: Array = []
	for q: Vault.Place in houses:
		var row := Plan.make(q.room.of)
		if row.has("meals") and row.has("buffet"):
			laid += 1
			with.append(q)
		else:
			note("none in %s, %s m, meals %s, buffet %s" % [q.room.of.name, row.size, row.has("meals"), row.has("buffet")])
	check(laid * 10 >= houses.size() * 7, "%d of %d hotels have a buffet and tables" % [laid, houses.size()])
	var p: Vault.Place = with[0]
	var r := p.room
	_staff(p, true)
	play.police.amnesty()              # for what the parts before this one did
	me.put(r.at + Basis(Vector3.UP, r.yaw) * Vector3(1.6, 0.1, 1.4))      # on the sidewalk, not where cars drive
	_hour(5.5)
	await _until(func() -> bool: return inside.live.has(r) and r.ready, 14.0)
	await _full(p)
	for l in folk.lives:
		if l.one.home == p.room.door and l.plan.size() > 0:
			_send(l, r.door, Days.Act.HOME)
	eats.meals.clear()
	eats._been.clear()
	eats._next.clear()
	await _wait(1.0)
	check(eats.meals.is_empty(), "nothing at half past five")
	_hour(7.0)
	await _until(func() -> bool: return not eats.meals.is_empty(), 6.0)
	check(not eats.meals.is_empty(), "somebody sits there at seven")
	if eats.meals.is_empty():
		return
	var m: Object = eats.meals[0]
	var l: Residents.Life = m.l
	await _wait(0.7)
	check(l.pose == 1 and l.gesture != 0 and l.at.distance_to(r.spot(r.row.meals[m.sit].at)) < 0.4, "on a chair, eating")
	me.put(r.spot([float(r.of.door), 0.1, -1.0]))       # off the street, where cars are
	m.t = 500.0
	await _until(func() -> bool: return m.p == 3 and l.mode == Residents.M.WALK, 5.0)
	check(l.mode == Residents.M.WALK, "and gets up again")
	play.police.amnesty()              # whoever saw us in the part before may have called by now
	await _until(func() -> bool: return eats.of(l) == null, 90.0)
	check(eats.of(l) == null and l.mode == Residents.M.IN and l.booked.is_empty(), "back in their room")
	check(absf(play.doors.list[Inn.leaf(r, m.k)].goal) > 0.3 or play.doors.locked(Inn.leaf(r, m.k)), "by its door")
	# The whole way once.
	eats.meals.clear()
	eats._been.clear()
	eats._next[r.door] = 0
	await _until(func() -> bool: return not eats.meals.is_empty(), 4.0)
	check(not eats.meals.is_empty(), "the next one comes down")
	if eats.meals.is_empty():
		return
	m = eats.meals[0]
	l = m.l
	check(m.p == 0 and Inn.room_at(r, l.at) == m.k, "out of room %d" % int(Inn.rooms(r)[m.k].no))
	check(inn.leaf_of(l) == [Inn.leaf(r, m.k)], "with its key in their pocket")
	play.police.amnesty()              # whoever saw us in the part before may have called by now
	await _until(func() -> bool: return m.p == 1 and l.mode == Residents.M.OUT, 90.0)
	check(m.p == 1 and l.at.distance_to(r.spot(r.row.buffet.at)) < 0.4, "to the buffet")
	await _until(func() -> bool: return m.p == 2 and l.mode == Residents.M.OUT, 40.0)
	check(m.p == 2 and l.pose == 1, "and to a table")
	# For us.
	(inn._state.rent as Dictionary).clear()
	await _put(r.spot(r.row.buffet.at) + Vector3.UP * 0.05)
	await _face(r.spot(r.row.buffet.top))
	check(me.prompt().begins_with("BREAKFAST FOR $"), "one can have a plate: \"%s\"" % me.prompt())
	Wallet.change(1, 100, &"test")
	var had := Wallet.has(1)
	await _tap()
	await _until(func() -> bool: return me.eats > Clock.tick_count, 2.0)
	check(me.eats > Clock.tick_count and Wallet.has(1) == had - eats.price(1, r), "for $%d" % (had - Wallet.has(1)))
	_hour(10.5)
	await _wait(0.3)
	check(not eats.served(r), "until ten")
	me.eats = 0


## Dinner on a tray: for whoever stays there, for us, and as a way into somebody's room.
func _supper() -> void:
	var ups: Node = inn.supper
	var p: Vault.Place = houses.filter(func(q: Vault.Place) -> bool: return Plan.make(q.room.of).has("buffet"))[0]
	var r := p.room
	_staff(p, true)
	me.put(r.at + Basis(Vector3.UP, r.yaw) * Vector3(0, 0.1, 4.0))
	_hour(17.0)
	await _until(func() -> bool: return inside.live.has(r) and r.ready, 14.0)
	await _full(p)
	_staff(p, true)
	for l in folk.lives:
		if l.one.home == r.door and l.plan.size() > 0 and l.plan[l.k].act != Days.Act.WORK:
			_send(l, r.door, Days.Act.HOME)
	ups.shifts.clear()
	ups.diners.clear()
	ups._fed.clear()
	(inn._state.rent as Dictionary).clear()
	await _wait(0.7)
	check(ups.shifts[r.door].l == null, "nobody carries anything at five")
	_hour(19.0)
	await _until(func() -> bool: return ups.shifts.has(r.door) and ups.shifts[r.door].l != null, 5.0)
	var x: Object = ups.shifts.get(r.door)
	check(x != null and x.l != null, "somebody does at seven")
	if x == null or x.l == null:
		return
	var l: Residents.Life = x.l
	check(l.at.distance_to(r.spot(r.row.buffet.at)) < 0.5, "and waits by the buffet")
	# The whole way once.
	me.put(r.spot([float(r.of.door), 0.1, -1.0]))
	x.next = 0
	await _until(func() -> bool: return x.tray >= 0, 6.0)
	check(x.tray >= 0 and not play.props.broken(x.tray), "a tray stands there")
	if x.tray < 0:
		return
	var k := int(x.orders[0][0])
	await _wait(1.0)
	check(play.props.place(x.tray).origin.distance_to(r.spot(r.row.buffet.tray)) < 0.12, "and keeps standing, %.2f m off" % play.props.place(x.tray).origin.distance_to(r.spot(r.row.buffet.tray)))
	await _until(func() -> bool: return x.carries, 15.0)
	check(x.carries and l.gesture == Residents.TRAY, "it goes up in their hands")
	await _until(func() -> bool: return x.p == 1 and l.mode == Residents.M.OUT, 90.0)
	check(x.p == 1 and Inn.room_at(r, l.at) < 0 and absf(l.at.y - r.at.y - float(Inn.rooms(r)[k].y)) < 0.4, "to the door of %d" % int(Inn.rooms(r)[k].no))
	await _until(func() -> bool: return absf(play.doors.list[Inn.leaf(r, k)].goal) > 0.3, 8.0)
	check(absf(play.doors.list[Inn.leaf(r, k)].goal) > 0.3, "which is opened")
	await _until(func() -> bool: return ups.dish(null, r, k) >= 0, 15.0)
	check(ups.dish(null, r, k) >= 0, "dinner is on the bed")
	await _wait(1.0)
	check(ups.dish(null, r, k) >= 0 and play.props.place(ups.dish(null, r, k)).origin.y > r.at.y + float(Inn.rooms(r)[k].y) + 0.4 and play.props.place(ups.dish(null, r, k)).basis.y.y > 0.9, "and stays there, the right way up")
	await _until(func() -> bool: return x.p == 0, 15.0)
	await _until(func() -> bool: return play.doors.locked(Inn.leaf(r, k)), 12.0)
	check(x.p == 0 and play.doors.locked(Inn.leaf(r, k)), "they go, and the door is locked again")
	var d: Object = ups._diner(r, k)
	check(d != null and d.p == 2, "somebody eats")
	if d != null:
		d.t = 900.0
	await _until(func() -> bool: return ups._diner(r, k) == null, 5.0)
	var out := range(ups.first + ups.EACH, ups.first + 2 * ups.EACH).filter(func(i: int) -> bool: return play.props.moved.has(i) and play.props.place(i).origin.distance_to(play.doors.handle(Inn.leaf(r, k))) < 2.0)
	check(ups._diner(r, k) == null and out.size() == 1 and ups.dish(null, r, k) < 0, "and what is left stands outside, %d of them" % out.size())
	# We take the next one.
	await _until(func() -> bool: return l.mode == Residents.M.OUT and x.p == 0, 90.0)
	ups._fed.clear()
	x.next = 0
	await _until(func() -> bool: return x.tray >= 0, 6.0)
	await _wait(0.5)
	var tray: int = x.tray
	await _put(r.spot(r.row.buffet.at) + Vector3.UP * 0.05)
	await _face(play.props.place(tray).origin)
	x.t = -60.0
	me.holds = tray + 1
	await _wait(0.6)
	check(me.holds == tray + 1 and ups.brings(me), "or in our hands")
	lines.clear()
	await _until(func() -> bool: return x.tray < 0, 3.0)
	x.t = -900.0
	x.next = 1 << 40
	var n := -1
	for q in Inn.rooms(r).size():
		if ups._guest(r, q) != null:
			n = q
	check(n >= 0, "somebody is in")
	if n < 0:
		return
	await _put(_by(r, n, -0.75))
	await _face(play.doors.handle(Inn.leaf(r, n)))
	if ups.door_by(me, r) != n:
		await _put(_by(r, n, 0.75))
		await _face(play.doors.handle(Inn.leaf(r, n)))
	check(me.prompt() == "KNOCK", "at a door with it: \"%s\"" % me.prompt())
	var had := Wallet.has(1)
	await _tap()
	await _until(func() -> bool: return absf(play.doors.list[Inn.leaf(r, n)].goal) > 0.3, 6.0)
	check(absf(play.doors.list[Inn.leaf(r, n)].goal) > 0.3 and me.holds != 0, "they open")
	var host: Object = ups._diner(r, n)
	check(host != null and Inn.room_at(r, host.l.at) == n, "and stand there")
	if host == null:
		return
	var way: Array = r.row.beds[Inn.rooms(r)[n].bed].way
	await _put(r.spot(way[-3]) + Vector3.UP * 0.05)
	check(Inn.room_at(r, me.at()) == n and inn.taken(r, n) and not inn.intrudes(1, r), "nobody minds us in there")
	me.holds = 0
	await _until(func() -> bool: return Wallet.has(1) > had, 4.0)
	check(Wallet.has(1) > had, "$%d for the stairs" % (Wallet.has(1) - had))
	await _until(func() -> bool: return inn.intrudes(1, r), 14.0)
	check(inn.intrudes(1, r), "but not for long")
	# One of our own.
	await _put(r.spot([float(r.of.door), 0.1, -1.0]))
	ups.diners.clear()
	Wallet.change(1, 2000, &"test")
	for q in range(Inn.rooms(r).size() - 1, -1, -1):       # somebody moves out if need be
		for o in folk.lives:
			if inn.vacant(r, 5000) < 0 and o != l and o.one.home == r.door and inn.room_of(o) >= q:
				o.set_meta("home", o.one.home)
				o.one.home = folk.lives[9].one.home
		inn._sent.clear()
		await _wait(0.8)
		if inn.vacant(r, 5000) >= 0:
			break
	var own := inn.vacant(r, 5000)
	check(own >= 0, "a room is free")
	if own < 0:
		return
	if ups.dish(null, r, own) >= 0:    # the one we brought: that was their room
		play.props.take_away(ups.dish(null, r, own))
	(inn._state.rent as Dictionary)[r.id] = {own: [Wallet.key_of(1), inn.until()]}
	inn._sent.clear()
	await _until(func() -> bool: return inn.own(1, r) == own, 3.0)
	x.orders.clear()
	x.t = 0.0
	had = Wallet.has(1)
	ups.order(1, r)
	check(x.orders.size() == 1 and Wallet.has(1) == had - ups.price(r), "ordered for $%d" % ups.price(r))
	ups.order(1, r)
	check(x.orders.size() == 1, "once")
	await _put(r.spot(r.row.beds[Inn.rooms(r)[own].bed].way[-1]) + Vector3.UP * 0.05)
	await _until(func() -> bool: return x.p == 1 and l.mode == Residents.M.OUT, 110.0)
	check(x.p == 1 and x.n == own, "they knock at ours")
	await _wait(2.0)
	check(absf(play.doors.list[Inn.leaf(r, own)].goal) < 0.3, "and wait")
	play.doors.let(Inn.leaf(r, own), me.at())
	await _until(func() -> bool: return ups.dish(null, r, own) >= 0, 15.0)
	var ours: int = ups.dish(null, r, own)
	check(ours >= 0, "in it comes")
	if ours < 0:
		return
	await _until(func() -> bool: return x.p == 0, 10.0)
	check(await _at(play.props.place(ours).origin, r.at.y + float(Inn.rooms(r)[own].y), "HAVE DINNER"), "one can have it: \"%s\"" % me.prompt())
	me.eats = 0
	await _tap()
	await _until(func() -> bool: return me.eats > Clock.tick_count, 2.0)
	check(me.eats > Clock.tick_count and ups.dish(null, r, own) < 0, "eaten")
	me.eats = 0


## A morning: from room to room, the door open meanwhile, a card in the pocket.
func _maid() -> void:
	var maids: Node = inn.maids
	var p: Vault.Place = houses[0]
	var r := p.room
	_staff(p, true)
	me.put(Vector3(r.at.x, r.at.y, r.at.z) + Basis(Vector3.UP, r.yaw) * Vector3(0, 0.1, 4.0))
	_hour(8.0)
	await _wait(1.0)
	maids.rounds.clear()
	await _until(func() -> bool: return inside.live.has(r) and r.ready, 14.0)
	var all := Inn.rooms(r)
	check(maids.cart_at(r) < 0, "nobody cleans at eight")
	lines.clear()
	_hour(9.55)
	await _until(func() -> bool: return maids.cart_at(r) == 0, 6.0)
	var x: Object = maids.rounds.get(r.door)
	check(x != null and x.l != null and x.n == 0, "somebody does from half past nine")
	if x == null or x.l == null:
		return
	var l: Residents.Life = x.l
	await _until(func() -> bool: return maids.carts.has(r.door), 3.0)
	var cart: Object = maids.carts.get(r.door)
	check(cart != null and cart.body.get_child_count() > 0, "with a cart at room %d" % int(all[0].no))
	check(Clothes.KITS[int(play.clothes.kits[l.one.id]) & 15] == "maid", "in uniform")
	var leaf := Inn.leaf(r, 0)
	await _until(func() -> bool: return Inn.room_at(r, l.at) == 0, 14.0)
	check(Inn.room_at(r, l.at) == 0 and absf(play.doors.list[leaf].goal) > 0.3, "in they go, and the door is open")
	check(lines.any(func(t: String) -> bool: return t.to_lower().contains("housekeeping")), "after a word at the door %s" % [lines])
	await _wait(6.0)
	check(absf(play.doors.list[leaf].goal) > 0.3, "and stays open")
	var free := not inn.taken(r, 0)
	if free:
		lines.clear()
		await _put(_by(r, 0, 1.4))
		await _until(func() -> bool: return not lines.is_empty(), 4.0)
		check(not lines.is_empty(), "to us they say %s" % [lines])
	me.put(r.spot([float(r.of.door), 0.1, -1.0]))
	var way: Array = []
	await _until(func() -> bool:
		if x.p == 3 and l.mode == Residents.M.OUT and way.is_empty():
			way.append(l.at.distance_to(r.spot(r.row.beds[int(all[0].bed)].way[-1])))
		return x.n == 1, 75.0)
	check(not way.is_empty() and way[0] < 0.3, "they get to the bed")
	check(x.n == 1, "and on to the next room")
	await _until(func() -> bool: return play.doors.locked(leaf), 8.0)
	check(play.doors.locked(leaf), "the first one is locked again")
	await _until(func() -> bool: return cart.at == cart.goal and l.mode == Residents.M.OUT, 20.0)
	check(cart.at.distance_to(maids.beside(r, 1)) < 0.05 and l.at.distance_to(r.spot([cart.at.x, cart.at.y, cart.at.z])) < 5.0, "the cart goes along: at %s of %s, they %.1f m from it" % [cart.at, maids.beside(r, 1), l.at.distance_to(r.spot([cart.at.x, cart.at.y, cart.at.z]))])
	check(inn.leaf_of(l).size() == all.size(), "their keys fit every door")
	(inn._state.cards as Dictionary).clear()
	check(maids.asked(1, l) and inn.leaves(1).has(leaf), "with a gun in their face they give the card away")
	(inn._state.cards as Dictionary).clear()
	# The keys are gone: no way into the next one.
	play.pockets.bare[l.one.id] = 4
	await _until(func() -> bool: return x.over, 80.0)
	check(x.over and maids.cart_at(r) < 0, "without their keys they go home")
	play.pockets.bare.erase(l.one.id)
	await _until(func() -> bool: return l.nook.is_empty(), 40.0)
	check(l.nook.is_empty() and l.booked.is_empty(), "out of the house")


## Whoever goes through somebody's suitcase while they clean is seen.
func _maid_sees() -> void:
	var maids: Node = inn.maids
	var p: Vault.Place = houses[0]
	var r := p.room
	_staff(p, true)
	await _full(p)
	me.put(Vector3(r.at.x, r.at.y, r.at.z) + Basis(Vector3.UP, r.yaw) * Vector3(0, 0.1, 4.0))
	_hour(8.0)
	await _wait(1.0)
	maids.rounds.clear()
	await _until(func() -> bool: return inside.live.has(r) and r.ready, 14.0)
	var all := Inn.rooms(r)
	_hour(9.5 + 0.55 * (all.size() - 1) + 0.03)
	await _until(func() -> bool: return maids.cart_at(r) >= 0, 6.0)
	check(maids.cart_at(r) == all.size() - 1, "later in the morning they are at the last room")
	maids.rounds.clear()
	_hour(8.0)
	await _wait(1.0)
	_hour(9.55)
	await _until(func() -> bool: return maids.cart_at(r) == 0, 6.0)
	var x: Object = maids.rounds.get(r.door)
	if x == null or x.l == null:
		check(false, "somebody cleans")
		return
	check(inn.taken(r, 0), "somebody stays in the first room")
	await _until(func() -> bool: return x.p == 2 and x.l.mode == Residents.M.OUT, 40.0)
	notes.clear()
	me.put(_by(r, 0, 1.2))
	await _until(func() -> bool: return notes.has("SOMEBODY SAW YOU") or notes.has("SOMEBODY IS HOME"), 10.0)
	check(notes.has("SOMEBODY SAW YOU") or notes.has("SOMEBODY IS HOME"), "they see a stranger in there %s" % [notes])
	await _until(func() -> bool: return x.over, 10.0)
	check(x.over, "and that was that for today")
	play.police.amnesty()


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	inn = play.inn
	var x := {"room": -1, "open": false, "cart": false, "said": ""}
	await _until(func() -> bool: return inside.at(me.at()) != null and not Inn.rooms(inside.at(me.at())).is_empty(), 30.0)
	var r := inside.at(me.at())
	if r != null:
		await _face(r.spot(r.row.register))
		await _until(func() -> bool: return me.prompt().begins_with("A ROOM"), 8.0)
		x.said = me.prompt()
		await _tap()
		await _until(func() -> bool: return inn.own(Net.my_peer(), r) >= 0, 5.0)
		x.room = inn.own(Net.my_peer(), r)
		if int(x.room) >= 0:
			var leaf := Inn.leaf(r, x.room)
			await _until(func() -> bool: return me.at().distance_to(play.doors.handle(leaf)) < 2.0, 15.0)
			await _wait(0.6)
			for i in 4:
				await _face(play.doors.handle(leaf))
				if absf(play.doors.list[leaf].goal) < 0.3:
					await _tap()
					await _wait(0.7)
			x.open = absf(play.doors.list[leaf].goal) > 0.3
		var cart: Object = inn.maids.carts.get(r.door)
		x.cart = cart != null and cart.k == 0 and cart.body.global_position.distance_to(play.world.from_world(r.spot([cart.at.x, cart.at.y, cart.at.z]).x, r.spot([cart.at.x, cart.at.y, cart.at.z]).y, r.spot([cart.at.x, cart.at.y, cart.at.z]).z)) < 0.1
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
