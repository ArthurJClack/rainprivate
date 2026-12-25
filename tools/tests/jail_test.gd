extends "res://tools/tests/store_test.gd"
## The jail (src/pop/jail.gd), on the waterfront: cells nobody gets into, who sits in them and what they say, bail and being paid
## back, somebody we put there, guns taken in an arrest and handed back, a wanted face, saves, and a guest who sees and does it
## too. `-- only <part ...>`.

const Jail := preload("res://src/pop/jail.gd")
const Bank := preload("res://src/economy/bank.gd")
const Arms := preload("res://src/combat/arms.gd")
const Players := preload("res://src/actors/players.gd")

var jail: Jail


func _title() -> String:
	return "JAIL"


func _cheap() -> void:
	check(Cost.avg(&"jail") < 0.1, "the jail costs %.3f ms a frame" % Cost.avg(&"jail"))


func _parts() -> Array:
	jail = play.jail
	jail.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	return [["room", _room], ["talk", _talks], ["bail", _bails], ["brought", _brought], ["things", _things], ["breaks", _breaks], ["letter", _letter], ["wanted", _wanted], ["guest", _guest_sees]]


func _inside(hour: float = 13.0) -> Vault.Place:
	var p := jail.place
	_hour(hour)
	me.put(p.room.spot([float(p.room.of.door), -1.5]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	if not vault.staffed(p):                               # that clears the room
		_staff(p, true)
	await _until(func() -> bool: return vault.staffed(p), 4.0)
	play.police.amnesty()
	play.clothes.rested(1)
	play.combat.nurse(Players.id_of(1))
	jail._seen.clear()
	jail._pick.clear()
	jail._hang()
	notes.clear()
	lines.clear()
	Game.state.cash[Wallet.key_of(1)] = 2000
	await _until(func() -> bool: return jail.cells.size() >= int(Jail.table().held), 8.0)
	return p


func _desk_at(p: Vault.Place) -> Vector3:
	return p.room.spot(p.room.row.register)


## One of them, and what for.
func _one(what: String) -> Residents.Life:
	var l: Residents.Life = jail.cells.keys()[0]
	jail._save.in[l.one.slot] = what
	return l


## Outside the bars of theirs.
func _by_cell(l: Residents.Life) -> void:
	var r := jail.place.room
	var cell: Dictionary = r.row.beds[int(jail.cells[l])]
	var out := Basis(Vector3.UP, r.yaw_of(cell)) * Vector3(0, 0, -1.0)
	me.put(r.spot(cell.up) + out * 1.5 + Vector3.UP * 0.2)
	await _face(l.at)


func _room() -> void:
	var p := await _inside()
	var row := p.room.row
	check(p.kind == "jail" and p.room.of.name == "HALLOWAY CITY JAIL", "%s, %s m" % [p.room.of.name, row.size])
	check((row.beds as Array).size() >= 4 and (row.beds as Array).all(func(c: Dictionary) -> bool: return c.has("up")), "%d cells" % (row.beds as Array).size())
	check(folk.walks.door(p.room.door).distance_to(Vector3(play.police.forces[0].door)) < 3.0, "it is where the police let people out")
	var posts: Array = folk.folk.staff[p.room.door]
	check(posts.size() >= 3, "open all night, %d work there" % posts.size())
	check(jail.cells.size() >= int(Jail.table().held), "%d people sit in there" % jail.cells.size())
	await _until(func() -> bool: return jail.cells.keys().all(func(l: Residents.Life) -> bool: return Game.people.has(l.one.id)), 5.0)
	var spots := {}
	var fine := 0
	for l: Residents.Life in jail.cells:
		spots[jail.cells[l]] = true
		fine += int(l.mode == Residents.M.OUT and l.away == "jail" and p.room.holds(l.at) and Game.people.has(l.one.id))
	check(spots.size() == jail.cells.size() and fine == jail.cells.size(), "a cell each, for everybody to see")
	# Nobody walks in.
	var one: Residents.Life = jail.cells.keys()[0]
	await _by_cell(one)
	var from := me.at()
	var cell: Dictionary = row.beds[int(jail.cells[one])]
	cmd.move = Vector2(0, 1)
	await _wait(1.6)
	cmd.move = Vector2.ZERO
	var in_ := Basis(Vector3.UP, p.room.yaw_of(cell)) * Vector3(0, 0, 1.0)
	var deep := (me.at() - p.room.spot(cell.up)).dot(in_)
	check(from.distance_to(me.at()) > 0.2 and deep < -0.4, "the bars hold: %.2f m short of them" % -deep)
	# At night they lie down.
	me.put(p.room.at + Vector3(0, 0.5, 0) + Basis(Vector3.UP, p.room.yaw).z * 90.0)
	await _until(func() -> bool: return jail.cells.is_empty(), 20.0)
	check(jail.cells.is_empty() and one.mode == Residents.M.GONE and one.away == "jail", "with nobody near they are just away")
	await _inside(3.0)
	var flat := jail.cells.keys().filter(func(l: Residents.Life) -> bool: return l.pose == 2).size()
	check(flat > 0, "at three in the morning %d of %d lie on their bunks" % [flat, jail.cells.size()])


func _talks() -> void:
	await _inside()
	var l := _one("swing")
	await _by_cell(l)
	play.minds.said_to.emit(1, l, "greet")
	await _until(func() -> bool: return not lines.is_empty(), 2.0)
	check(not lines.is_empty() and String(lines[-1]) != "", "what they did: %s" % [lines])
	lines.clear()
	play.minds.said_to.emit(1, l, "greet")
	await _until(func() -> bool: return not lines.is_empty(), 2.0)
	check(str(lines).contains("$%d" % Jail.bail("swing")), "what it takes: %s" % [lines])
	lines.clear()
	play.minds.said_to.emit(1, l, "threaten")
	await _until(func() -> bool: return not lines.is_empty(), 2.0)
	check(not lines.is_empty() and jail.cells.has(l), "threats don't get through bars: %s" % [lines])
	var k := _one("killing")
	play.minds.said_to.emit(1, k, "greet")
	await _wait(0.4)
	check(not jail._offer(1).has("bail"), "no bail for a killing")


func _bails() -> void:
	var p := await _inside()
	jail._save.things.clear()
	jail._save.owed.clear()
	var l := _one("swing")
	l.one.traits.honest = 0.9
	var name_ := l.one.name
	await _stand_by(p, _desk_at(p))
	check(not me.prompt().begins_with("BAIL"), "nobody asked after: \"%s\"" % me.prompt())
	play.minds.said_to.emit(1, l, "greet")
	await _wait(0.5)
	var sum := Jail.bail("swing")
	check(me.prompt() == "BAIL %s, $%d" % [name_.get_slice(" ", 0).to_upper(), sum], "the desk: \"%s\"" % me.prompt())
	Game.state.cash[Wallet.key_of(1)] = 0
	Bank.change(1, -Bank.has(1), "Test")
	await _tap()
	await _wait(0.4)
	check(jail.cells.has(l) and notes.any(func(t: String) -> bool: return t.begins_with("THAT COSTS")), "not for nothing")
	Game.state.cash[Wallet.key_of(1)] = 2000
	Wallet.change(1, 0, &"test")
	await _wait(0.3)
	await _tap()
	await _wait(0.4)
	check(Wallet.has(1) == 2000 - sum and not jail.cells.has(l), "$%d, and the door opens: %s" % [2000 - Wallet.has(1), lines])
	await _until(func() -> bool: return l.mode == Residents.M.WALK, 10.0)
	check(l.mode == Residents.M.WALK and l.away == "" and not jail._save.in.has(l.one.slot) and not play.minds.busy.has(l), "%s is one of us again" % name_)
	await _until(func() -> bool: return not p.room.holds(l.at), 40.0)
	check(not p.room.holds(l.at), "out of the door")
	check(jail._save.owed.size() == 1, "an honest one means to pay it back")
	var had := Bank.has(1)
	jail._save.owed[0][4] = Clock.game_s
	await _until(func() -> bool: return jail.count.repaid == 1, 10.0)
	check(Bank.has(1) >= had + sum and jail._save.owed.is_empty(), "and does: $%d" % (Bank.has(1) - had))


func _brought() -> void:
	await _inside()
	var l: Residents.Life = null
	for o in folk.lives:
		if o.mode == Residents.M.IN and o.away == "" and o.post < 0 and o.one.slot < folk.folk.locals and not folk.close.has(o.one.id):
			l = o
			break
	play.lifecycle.jail(l)
	check(l.away == "jail" and jail._save.in.has(l.one.slot), "%s was arrested for %s" % [l.one.name, jail._save.in.get(l.one.slot)])
	await _until(func() -> bool: return jail.cells.has(l), 6.0)
	check(jail.cells.has(l) and jail.place.room.holds(l.at), "and sits in there now")
	l.back = Clock.game_s
	await _until(func() -> bool: return l.away == "", 30.0)
	check(l.away == "" and not jail.cells.has(l) and not jail._save.in.has(l.one.slot), "until their time is up")


func _things() -> void:
	var p := await _inside()
	jail._pick.clear()
	var id := Players.id_of(1)
	me.arms.carried[Arms.Slot.HAND_A] = {"gun": "harbor_9", "mag": 7, "spare": 21, "kit": PackedByteArray()}
	play.police._arrest(id, me, play.police.forces[0])
	check((me.arms.carried[Arms.Slot.HAND_A] as Dictionary).is_empty(), "an arrest takes the gun")
	await _until(func() -> bool: return notes.has("YOUR THINGS ARE AT THE DESK"), 12.0)
	check(notes.has("YOUR THINGS ARE AT THE DESK"), "let out %.1f m from the door" % me.at().distance_to(folk.walks.door(p.room.door)))
	var cost := int(jail._offer(1).get("things", 0))
	check(cost > 40, "they want $%d for it" % cost)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(jail._save.things.values()[0].guns[0], "", true, true))
	check(String(saved.gun) == "harbor_9", "it can be saved")
	await _until(func() -> bool: return play.players._stands(me), 8.0)
	Game.state.cash[Wallet.key_of(1)] = 1000
	Wallet.change(1, 0, &"test")
	await _stand_by(p, _desk_at(p))
	await _until(func() -> bool: return me.prompt() != "", 4.0)
	check(me.prompt() == "GET YOUR THINGS BACK, $%d" % cost, "\"%s\"" % me.prompt())
	await _tap()
	await _wait(0.4)
	var g: Dictionary = me.arms.carried[Arms.Slot.HAND_A]
	check(String(g.get("gun", "")) == "harbor_9" and int(g.get("mag", 0)) == 7 and int(g.get("spare", 0)) == 21, "the same gun, the same rounds: %s" % g)
	check(Wallet.has(1) == 1000 - cost and jail._save.things.is_empty(), "paid")
	jail._searched(id, [{"gun": "wasp", "mag": 1, "spare": 0}], 5)
	check(jail._save.things.is_empty(), "after something bad they are evidence")
	me.arms.carried[Arms.Slot.HAND_A] = {}
	me.arms.cur = 0


func _breaks() -> void:
	var p := await _inside()
	jail._save.owed.clear()
	jail._save.things.clear()
	var id := Players.id_of(1)
	var l := _one("killing")
	await _by_cell(l)
	play.minds.said_to.emit(1, l, "greet")
	await _wait(0.4)
	lines.clear()
	play.minds.said_to.emit(1, l, "greet")
	await _until(func() -> bool: return not lines.is_empty(), 2.0)
	check(str(lines).contains("$%d" % Jail.reward("killing")), "no bail, but an offer: %s" % [lines])
	check(not me.prompt().begins_with("OPEN"), "no keys, no opening")
	await _stand_by(p, _desk_at(p))
	check(not me.prompt().begins_with("TAKE THE KEYS"), "not with the clerk looking")
	var s: Object = play.holdup.stores[p.i]
	s.phase = 2
	check(jail._offer(1).has("hook"), "but with the clerk's hands up")
	s.phase = 0
	for o in folk.lives:                                   # everybody but those in the cells
		if o.away == "" and (not o.plan.is_empty() and o.plan[o.k].place == p.room.door or not o.nook.is_empty() and int(o.nook[0]) == p.room.door):
			_send(o, -1, Days.Act.HOME)
	folk._news[p.room.door] = Clock.tick_count - Residents.CLOSES
	await _until(func() -> bool: return jail.cells.size() >= int(Jail.table().held) and s.clerk == null, 10.0)
	l = _one("killing")
	await _until(func() -> bool: return me.prompt().begins_with("TAKE THE KEYS"), 5.0)
	check(me.prompt() == "TAKE THE KEYS TO THE CELLS", "nobody there: \"%s\"" % me.prompt())
	await _tap()
	await _wait(0.4)
	check(jail._keys == 1 and notes.has("KEYS TO THE CELLS"), "got them")
	await _by_cell(l)
	await _until(func() -> bool: return me.prompt() == "OPEN THE CELL", 4.0)
	check(me.prompt() == "OPEN THE CELL", "at the bars: \"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return l.away == "" and l.fled, 8.0)
	var bars: Node3D = play.world.get_node("JailView")
	check(bars.doors.size() == (p.room.row.beds as Array).size() and not bars._going.is_empty(), "%d doors, one of them open" % bars.doors.size())
	check(l.away == "" and l.fled and l.scared > 0.0 and not jail.cells.has(l), "out, and running: %s" % [lines.slice(-1)])
	check(play.lifecycle.offences.has(l), "still wanted for what they did")
	await _until(func() -> bool: return play.police.cases().size() > 0, 18.0)
	check(_known().any(func(c: Array) -> bool: return c[0] == "breakout"), "the alarm goes: %s" % [_known()])
	await _until(func() -> bool: return not p.room.holds(l.at), 20.0)
	check(not p.room.holds(l.at), "out of the door")
	check(jail._save.owed.size() == 1 and int(jail._save.owed[0][3]) == Jail.reward("killing"), "they mean to pay")
	var had := Bank.has(1)
	jail._save.owed[0][4] = Clock.game_s
	await _until(func() -> bool: return jail._save.owed.is_empty(), 10.0)
	check(Bank.has(1) == had + Jail.reward("killing"), "and do: $%d" % (Bank.has(1) - had))
	jail._searched(id, [], 0)
	check(jail._keys == 0, "an arrest takes the keys")
	play.police.amnesty()
	play.lifecycle.offences.clear()


func _letter() -> void:
	me.put(jail.place.room.at + Vector3(0, 0.5, 0) + Basis(Vector3.UP, jail.place.room.yaw).z * 90.0)
	await _until(func() -> bool: return jail.cells.is_empty(), 20.0)
	var l: Residents.Life = null
	for o in folk.lives:
		if o.mode == Residents.M.IN and o.away == "" and o.post < 0 and o.one.slot < folk.folk.locals and not folk.close.has(o.one.id):
			l = o
			break
	play.minds.deed_seen("bailed", l, 1, 1.0)
	var before: int = jail.count.wrote
	play.lifecycle.jail(l)
	await _until(func() -> bool: return jail.count.wrote > before, 25.0)
	check(jail.count.wrote == before + 1, "a friend writes from their cell")
	var list: Array = play.phone.apps.burnr._of(1).get("r:%d" % l.one.id, {}).get("list", [])
	check(str(list).contains("$%d" % Jail.bail("swing")), "%s" % [list])
	await _wait(12.0)
	check(jail.count.wrote == before + 1, "once")


func _wanted() -> void:
	var p := await _inside()
	var id := Players.id_of(1)
	await _stand_by(p, _desk_at(p))
	await _wait(1.0)
	check(jail._seen.is_empty(), "nobody looks twice at us")
	play.police._witness(play.police.forces[0], "robbery", id, me, me.at() + Vector3(0, 0, 420), 0, 1.0)
	await _until(func() -> bool: return jail.count.known > 0, 14.0)
	check(jail.count.known == 1, "until our face is on the wall: %s" % [lines])
	await _wait(0.2)
	check(play.police.forces[0].book.cases.any(func(c: Object) -> bool: return c.last.distance_to(me.at()) < 5.0), "and somebody is on the way")
	play.police.amnesty()


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	var p := await _inside()
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/jail_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	Game.state.cash[Wallet.key_of(2)] = 1500
	Wallet.change(2, 0, &"test")
	var l := _one("petty")
	var b: Body = play.players.bodies[2]
	b.put(_beside(p, _desk_at(p), 0.85))
	var before: int = jail.count.bailed
	var was: int = jail.count.out
	await _until(func() -> bool:
		if jail.count.bailed == before and jail.cells.has(l):
			play.minds.said_to.emit(2, l, "greet")
		elif jail.count.bailed > before and jail._keys == 0 and jail.count.out == was:
			jail._keys = 2
			var cell: Dictionary = p.room.row.beds[int(jail.cells.values()[0])]
			b.put(p.room.spot(cell.up) + Basis(Vector3.UP, p.room.yaw_of(cell)) * Vector3(0, 0, -1.3) + Vector3.UP * 0.2)
		return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.held) >= 3, "the guest sees %d people behind bars" % int(x.held))
	check(String(x.asked).begins_with("BAIL "), "is offered \"%s\"" % x.asked)
	check(bool(x.told) and Wallet.has(2) == 1500 - Jail.bail("petty") and jail.count.bailed == before + 1, "and pays $%d" % (1500 - Wallet.has(2)))
	check(String(x.cell) == "OPEN THE CELL" and jail.count.out == was + 1 and bool(x.swung), "with the keys they open one, too: \"%s\"" % x.cell)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"held": 0, "asked": "", "told": false, "cell": "", "swung": false}
	var p := jail.place
	await _until(func() -> bool: return inside.at(me.at()) != null and inside.at(me.at()).ready, 30.0)
	await _until(func() -> bool:
		x.held = 0
		for id: int in Game.people.ids():
			for c: Dictionary in p.room.row.get("beds", []):
				var at := Game.people.position(id, Clock.tick_count)
				var cell: Vector3 = p.room.spot(c.up)
				if at.size() == 3 and id != Players.id_of(2) and Vector2(at[0] - cell.x, at[2] - cell.z).length() < 1.6:
					x.held = int(x.held) + 1
					break
		return int(x.held) >= 3, 12.0)
	await _until(func() -> bool: return me.at().distance_to(_desk_at(p)) < 1.9, 8.0)
	await _face(_desk_at(p))
	await _until(func() -> bool: return me.prompt().begins_with("BAIL"), 10.0)
	x.asked = me.prompt()
	await _tap()
	await _until(func() -> bool: return notes.any(func(t: String) -> bool: return t.contains(" IS OUT")), 6.0)
	x.told = notes.any(func(t: String) -> bool: return t.contains(" IS OUT"))
	await _until(func() -> bool: return jail.me.has("keys") and me.at().distance_to(_desk_at(p)) > 1.9, 8.0)
	await _wait(0.5)
	for c: Dictionary in p.room.row.beds:
		if me.at().distance_to(p.room.spot(c.up)) < 1.7:
			await _face(p.room.spot(c.up) + Vector3.UP * 1.2)
	await _until(func() -> bool: return me.prompt() == "OPEN THE CELL", 5.0)
	x.cell = me.prompt()
	jail.opened.connect(func(_k: int) -> void: x.swung = true)
	await _tap()
	await _wait(1.0)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
