extends "res://tools/tests/store_test.gd"
## The little safe behind a picture in the offices of shops (src/crime/strongbox.gd), on the waterfront: where they hang, what is in
## them, the dial by feel, a note in a desk, somebody at gunpoint, a drill, the books and what they pay, full again after a
## week, and a guest who sees and does the same. `-- only <part ...>`.

const Strongbox := preload("res://src/crime/strongbox.gd")
const Players := preload("res://src/actors/players.gd")
const Bank := preload("res://src/economy/bank.gd")
const Plan := preload("res://src/interiors/plan.gd")

var strong: Strongbox
var houses: Array = []             # Vault.Place with a picture, and something behind it


func _title() -> String:
	return "STRONGBOX"


func _cheap() -> void:
	check(Cost.avg(&"strongbox") < 0.05, "they cost %.3f ms a frame, %.3f at most" % [Cost.avg(&"strongbox"), Cost.peak(&"strongbox")])


func _parts() -> Array:
	strong = play.strongbox
	for p in vault.all:
		if not p.room.of.is_empty() and Strongbox.real(p.id) and not _in_plan(p).is_empty():
			houses.append(p)
	return [["where", _where], ["feel", _feel], ["note", _note], ["told", _told], ["drill", _drill], ["books", _books], ["again", _again], ["guest", _guest_sees]]


# ------------------------------------------------------------------------------------------------------------------- help
static func _in_plan(p: Vault.Place) -> Array:
	return Plan.make(p.room.of).loot.filter(func(l: Array) -> bool: return l[3] == Strongbox.KIND)


func _box_of(p: Vault.Place) -> Strongbox.Box:
	return strong.box(p)


## In front of the picture, at night, with nothing about to ring.
func _before(p: Vault.Place, night: bool = true) -> void:
	_hour(3.0 if night else 13.0)
	me.put(p.room.spot([float(p.room.of.door), 7.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	if night:
		_staff(p, false)
	play.police.amnesty()
	if burg.state(p.room) != null:
		burg.state(p.room).alarm = A.OFF
		burg.state(p.room).dog = Vector3.INF
	strong.boxes.erase(p.i)
	(vault._known(1) as Dictionary).erase(p.id)
	vault.notes.erase(p.id)
	me.put(_spot(p) + Vector3.UP * 0.05)
	await _until(func() -> bool: return play.players._stands(me), 3.0)
	await _face(strong.where(p))
	await _wait(0.2)
	notes.clear()


## Where one stands to reach it.
func _spot(p: Vault.Place) -> Vector3:
	var s := Strongbox.spot(p.room)
	var out := Basis(Vector3.UP, p.room.yaw + float(s[4])) * Vector3(0, 0, 0.45)
	return p.room.spot(s) + out + Vector3.DOWN * 1.5


func _opens(p: Vault.Place) -> void:
	if _box_of(p) == null:
		await _tap()
		await _wait(0.2)
	(vault._known(1).get_or_add(p.id, {}) as Dictionary).box = "SO"
	vault.notes[p.id] = {"box": "SO"}
	await _tap()
	await _until(func() -> bool: return _box_of(p) != null and _box_of(p).open, 6.0)


# ------------------------------------------------------------------------------------------------------------------ parts
func _where() -> void:
	var n := 0
	var with := 0
	var twice := 0
	var up := 0
	for p in vault.all:
		if p.room.of.is_empty():
			continue
		n += 1
		var l := _in_plan(p)
		with += int(not l.is_empty())
		twice += int(l.size() > 1)
		up += int(not l.is_empty() and absf(float(l[0][1]) - 1.5) > 1.0)
	var desks := houses.filter(func(p: Vault.Place) -> bool: return not (_room_of(p).row.get("staff", []) as Array).is_empty()).size()
	var papers := houses.filter(func(p: Vault.Place) -> bool: return Strongbox.paper(_room_of(p), 0) >= 0).size()
	note("%d with something behind it, %d with somebody at a desk, %d with a note" % [houses.size(), desks, papers])
	check(with >= 8 and twice == 0, "%d of %d shops have a picture in the office, %d of them upstairs or in the basement, none has two" % [with, n, up])
	var sums: Array = [0, 0, 0]
	var books := 0
	var things := 0
	for t in 3:
		for k in 300:
			var h := Strongbox.holds("x%d" % k, "shop", t, 0)
			sums[t] += int(h.money) / 300
			books += int(h.books)
			things += (h.things as Array).size()
	check(sums[0] > 250 and sums[1] > sums[0] and sums[2] > sums[1] and sums[2] < 4000, "about $%d, $%d, $%d by how good the shop is" % sums)
	check(books > 270 and books < 450 and things > 600 and things < 1200, "%d of 900 with other books, %d things" % [books, things])
	check(Strongbox.holds("a", "bar", 1, 0) == Strongbox.holds("a", "bar", 1, 0) and Strongbox.numbers("a", 0) != Strongbox.numbers("a", 1), "always the same, until it is filled again: %s, %s" % [Strongbox.numbers("a", 0), Strongbox.numbers("a", 1)])


func _feel() -> void:
	var p: Vault.Place = houses[0]
	await _before(p)
	note("%s, %s: %s" % [p.room.of.name, p.id, Strongbox.spot(p.room)])
	check(me.prompt() == "LOOK BEHIND THE PICTURE", "in front of it: \"%s\"" % me.prompt())
	await _tap()
	await _wait(0.3)
	check(_box_of(p) != null and _box_of(p).aside and me.prompt().begins_with("HOLD TO TURN THE DIAL: NUMBER 1"), "there is a dial behind it: \"%s\"" % me.prompt())
	await _turn()
	check(_box_of(p).got == 1, "one number found by feel")
	await _turn(0.4)
	check(_box_of(p).got == 0, "too far, and it is gone again")
	for i in 6:
		if not _box_of(p).open:
			await _turn()
	check(_box_of(p).open, "three of them, and it is open")
	var has := strong.left(p)
	var had := Wallet.has(1)
	Game.state.cash[Wallet.key_of(1)] = 0
	had = 0
	burg._swag(1).clear()
	check(me.prompt() == "TAKE WHAT IS IN THERE", "\"%s\"" % me.prompt())
	await _tap()
	await _wait(0.3)
	check(Wallet.has(1) - had == mini(int(has.money), Wallet.pocket()) and (burg._swag(1) as Array).size() == (has.things as Array).size(), "$%d and %d things of %s" % [Wallet.has(1) - had, burg._swag(1).size(), has])
	Game.state.cash[Wallet.key_of(1)] = 0
	if not strong.empty(p):
		await _tap()
		await _wait(0.3)
	check(strong.empty(p) and not me.prompt().begins_with("TAKE"), "nothing left: \"%s\"" % me.prompt())
	check(p.trace.has("box") != bool(strong.inside(p).books), "they call the police about it, unless there were other books in it")


func _note() -> void:
	var p: Vault.Place = null
	for q: Vault.Place in houses:
		if Strongbox.paper(_room_of(q), 0) >= 0:
			p = q
			break
	check(p != null, "some house has the numbers on a note")
	if p == null:
		return
	await _before(p)
	var k := Strongbox.paper(p.room, 0)
	var l: Array = p.room.row.loot[k]
	check(l[3] in ["desk", "files"], "it lies in the %s" % l[3])
	burg.state(p.room).taken = 0
	burg._work[1] = [int(burg.number[p.room]), k, 9.0, me.at()]
	await _wait(0.6)
	check(vault.knows(1, p, "box") and notes.any(func(t: String) -> bool: return t.contains(Strongbox.numbers(p.id, 0))), "searching it finds them: %s" % [notes])
	await _tap()
	await _wait(0.3)
	check(me.prompt() == "DIAL THE NUMBERS", "\"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return _box_of(p).open, 6.0)
	check(_box_of(p).open, "and they are the right ones")


## A room whose plan is there, though nobody is near.
func _room_of(p: Vault.Place) -> Rooms.Room:
	if not p.room.row.has("staff"):
		p.room.row = Plan.make(p.room.of)
	return p.room


func _told() -> void:
	var p: Vault.Place = null
	for q: Vault.Place in houses:
		if not (_room_of(q).row.get("staff", []) as Array).is_empty():
			p = q
			break
	check(p != null, "somebody works at a desk in one of those houses")
	if p == null:
		return
	await _before(p, false)
	var l: Residents.Life = folk.lives[6]
	_staff(p, true)
	_send(l, p.room.door, Days.Act.WORK)
	await _until(func() -> bool: return not l.nook.is_empty() and int(l.nook[1]) >= Residents.DESKS, 5.0)
	check(not l.nook.is_empty() and int(l.nook[1]) >= Residents.DESKS, "at their desk: %s" % [l.nook])
	lines.clear()
	l.gesture = Residents.HANDS
	l.one.traits.brave = 0.95
	play.minds.said_to.emit(1, l, "threaten")
	check(not vault.knows(1, p, "box"), "the brave ones say nothing: %s" % [lines])
	l.one.traits.brave = 0.2
	l.gesture = Residents.HANDS
	play.minds.said_to.emit(1, l, "threaten")
	check(vault.knows(1, p, "box") and lines.any(func(t: String) -> bool: return t.contains(Strongbox.numbers(p.id, 0))), "the others do: %s" % [lines])


func _drill() -> void:
	var p: Vault.Place = houses[1]
	await _before(p)
	await _tap()
	await _wait(0.2)
	burg._swag(1).clear()
	burg._tell_swag(1)
	check(vault.more().is_empty(), "no drill, no button")
	burg._swag(1).append(["POWER DRILL", 90])
	burg._tell_swag(1)
	await _wait(0.2)
	check(vault.more().size() == 1, "with one: %s" % [vault.more()])
	vault.ask("drill")
	await _wait(1.0)
	check(String(vault.busy[0]) == "DRILLING" and not _box_of(p).open, "it takes a while: %s" % [vault.busy])
	if strong._work.has(1):
		strong._work[1][2] = float(Strongbox.table().drill) - 0.5
	await _until(func() -> bool: return _box_of(p).open, 3.0)
	check(_box_of(p).open and _box_of(p).drilled, "then it is open")


func _books() -> void:
	var p: Vault.Place = null
	for q: Vault.Place in houses:
		if Strongbox.holds(q.id, q.kind, q.tier, 0).books and not (folk.folk.staff.get(q.room.door, []) as Array).is_empty():
			p = q
			break
	check(p != null, "one of them keeps other books")
	if p == null:
		return
	await _before(p)
	(strong._state.hush as Array).clear()
	p.trace = {}
	await _opens(p)
	await _tap()
	await _wait(0.3)
	var list: Array = strong._state.hush
	check(list.size() == 1 and p.trace.is_empty(), "they are ours, and nobody calls the police: %s" % [list])
	if list.is_empty():
		return
	var o: Array = list[0]
	var burnr: RefCounted = play.phone.apps.burnr
	var who := "r:%d" % folk.lives[int(o[1])].one.id
	var had := Bank.has(1)
	Clock.game_s = float(o[4]) + 10.0
	await _until(func() -> bool: return bool(o[7]), 6.0)
	check(bool(o[7]) and (burnr._of(1) as Dictionary).has(who) and Bank.has(1) == had, "%s writes: %s" % [o[2], (burnr._of(1).get(who, {}) as Dictionary).get("list", [])])
	for k in int(Strongbox.table().hush.times):
		var left := int(o[5])
		Clock.game_s = float(o[4]) + 10.0
		await _until(func() -> bool: return int(o[5]) < left, 6.0)
	check(Bank.has(1) == had + int(o[3]) * int(Strongbox.table().hush.times) and list.is_empty(), "and pays $%d, %d times, then never again" % [o[3], Strongbox.table().hush.times])


func _again() -> void:
	var p: Vault.Place = houses[2 % houses.size()]
	await _before(p)
	await _opens(p)
	Game.state.cash[Wallet.key_of(1)] = 0
	await _tap()
	await _wait(0.3)
	var n := _box_of(p).n
	check(_box_of(p).paid > 0 and vault.knows(1, p, "box"), "empty")
	check(int((strong._state.at[p.id] as Dictionary).paid) == _box_of(p).paid, "which is saved")
	Clock.game_s += 7.0 * Days.DAY
	_hour(13.0)
	_staff(p, true)
	await _until(func() -> bool: return _box_of(p).n > n, 8.0)
	var x := _box_of(p)
	check(x.n == n + 1 and not x.aside and not x.open and not strong.empty(p), "a week later it hangs there as if nothing had been, and is full")
	check(not vault.knows(1, p, "box"), "with other numbers")


func _guest_sees() -> void:
	var p: Vault.Place = houses[0]
	await _before(p)
	strong.boxes.erase(p.i)
	check(Game.host() == OK, "the district can be hosted")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/strongbox_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 30.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	me.put(_spot(p) + Vector3.UP * 0.05 + Basis(Vector3.UP, p.room.yaw + float(Strongbox.spot(p.room)[4])) * Vector3(0, 0, 0.9))
	(play.players.bodies[2] as Body).put(_spot(p) + Vector3.UP * 0.05)
	vault.learn(2, p, "box", "SO")
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(bool(x.aside) and bool(x.open) and _box_of(p).open, "the guest looks behind it, dials, and it opens for both")
	check(bool(x.empty) and strong.empty(p), "and it is empty for both")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	strong = play.strongbox
	var x := {"aside": false, "open": false, "empty": false}
	await _until(func() -> bool: return inside.at(me.at()) != null and not Strongbox.spot(inside.at(me.at())).is_empty(), 30.0)
	await _wait(1.0)
	var r := inside.at(me.at())
	if r != null:
		var p: Vault.Place = vault.of_room[r]
		await _face(strong.where(p))
		await _until(func() -> bool: return me.prompt() == "LOOK BEHIND THE PICTURE", 8.0)
		for i in 8:
			if strong.box(p) != null and strong.empty(p):
				break
			await _tap()
			await _wait(3.5 if strong.box(p) != null and not strong.box(p).open else 1.0)
		var b := strong.box(p)
		x = {"aside": b != null and b.aside, "open": b != null and b.open, "empty": strong.empty(p), "prompt": me.prompt()}
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
