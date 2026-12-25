extends "res://tools/tests/store_test.gd"
## The hospital (src/pop/ward.gd), on the waterfront: a ward full of beds that never closes, somebody we hurt who lies in one of
## them and knows us, or doesn't, going home from there, the desk that patches us up and tells on us, waking up outside with a
## bill, saves, and a guest who sees and does it too. `-- only <part ...>`.

const Ward := preload("res://src/pop/ward.gd")
const Bank := preload("res://src/economy/bank.gd")
const Players := preload("res://src/actors/players.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Clothes := preload("res://src/clothing/clothes.gd")

var ward: Ward


func _title() -> String:
	return "WARD"


func _cheap() -> void:
	check(Cost.avg(&"ward") < 0.1, "hospitals cost %.3f ms a frame" % Cost.avg(&"ward"))


func _parts() -> Array:
	ward = play.ward
	ward.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	return [["room", _room], ["masked", _masked], ["pays", _pays], ["home", _home], ["desk", _desk], ["wakes", _wakes], ["victim", _victim], ["guest", _guest_sees]]


func _inside(hour: float = 13.0) -> Vault.Place:
	for slot: int in ward._save:                           # nobody from the last part remembers anything
		ward._save[slot].paid = true
	ward._calls.clear()
	var p := ward.places[0]
	_hour(hour)
	me.put(p.room.spot([float(p.room.of.door), -1.5]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	if not vault.staffed(p):                               # that clears the room
		_staff(p, true)
	await _until(func() -> bool: return vault.staffed(p), 4.0)
	play.police.amnesty()
	play.clothes.rested(1)
	play.combat.nurse(Players.id_of(1))
	ward._calls.clear()
	ward._tells.clear()
	ward._shot.clear()
	notes.clear()
	lines.clear()
	Game.state.cash[Wallet.key_of(1)] = 1000
	return p


## Somebody who isn't seen right now is hurt by us, and taken there.
func _hurt(p: Vault.Place, by: int) -> Residents.Life:
	var l: Residents.Life = null
	for o in folk.lives:
		if o.mode == Residents.M.IN and o.away == "" and o.post < 0 and o.one.slot < folk.folk.locals and not folk.close.has(o.one.id):
			l = o
			break
	play.lifecycle._by[l.one.id] = by
	play.lifecycle._hurt[l.one.id] = {"least": 20.0, "zones": {"leg_l": 60.0}}
	play.lifecycle.hospital(l)
	ward._save[l.one.slot].door = p.room.door
	await _until(func() -> bool: return ward.beds.has(l), 5.0)
	if not ward.beds.has(l):
		note("%s isn't in bed: mode %d away '%s', %d beds taken, me %s health %.0f, room %s, saved %s" % [l.one.name, l.mode, l.away, ward.beds.size(), me.at(), me.health, folk.rooms.has(p.room.door), ward._save.get(l.one.slot)])
	return l


## Where one can stand beside them.
func _by_bed(l: Residents.Life) -> void:
	await _stand_by(ward.beds[l][0], l.at, 1.3)


func _room() -> void:
	var p := await _inside()
	var row := p.room.row
	check(p.kind == "hospital" and p.room.of.name == "MERCY POINT HOSPITAL", "%s, %s m" % [p.room.of.name, row.size])
	check((row.beds as Array).size() >= 8, "%d beds" % (row.beds as Array).size())
	var posts: Array = folk.folk.staff[p.room.door]
	var titles: Array = posts.map(func(k: int) -> String: return folk.lives[k].one.title)
	check(posts.size() >= 3 and titles.all(func(t: String) -> bool: return t in ["nurse", "doctor", "orderly"]), "open all night: %s" % [titles])
	await _until(func() -> bool: return ward.beds.size() >= int(Ward.table().ill), 6.0)
	await _until(func() -> bool: return ward.beds.keys().all(func(l: Residents.Life) -> bool: return Game.people.has(l.one.id)), 3.0)
	check(ward.beds.size() >= int(Ward.table().ill), "%d people lie in there" % ward.beds.size())
	var spots := {}
	var flat := 0
	for l: Residents.Life in ward.beds:
		spots[ward.beds[l][1]] = true
		flat += int(l.mode == Residents.M.OUT and l.pose == 2 and p.room.holds(l.at) and l.away == "hospital" and Game.people.has(l.one.id))
	check(spots.size() == ward.beds.size() and flat == ward.beds.size(), "a bed each, lying down, for everybody to see")
	var one: Residents.Life = ward.beds.keys()[0]
	await _by_bed(one)
	play.minds.said_to.emit(1, one, "greet")
	await _until(func() -> bool: return not lines.is_empty(), 2.0)
	check(not lines.is_empty(), "they are glad of company: %s" % [lines])
	check(ward._calls.is_empty(), "and have nothing against us")
	# Away from there nobody is drawn, but they are still in the hospital.
	me.put(p.room.at + Vector3(0, 0.5, 0) + Basis(Vector3.UP, p.room.yaw).z * 90.0)
	await _until(func() -> bool: return ward.beds.is_empty(), 20.0)
	check(ward.beds.is_empty() and one.mode == Residents.M.GONE and one.away == "hospital", "with nobody near they are just away")


func _victim() -> void:
	var p := await _inside()
	var l := await _hurt(p, Players.id_of(1))
	check(ward.beds.has(l), "%s lies there because of us" % l.one.name)
	await _by_bed(l)
	await _until(func() -> bool: return ward._calls.has(l), 4.0)
	check(ward._calls.has(l), "and knows it: %s" % [lines])
	await _until(func() -> bool: return play.police.cases().size() > 0, 9.0)
	check(play.police.cases().size() > 0, "they press the button: %s" % [_known()])
	play.police.amnesty()


func _masked() -> void:
	var p := await _inside()
	var l := await _hurt(p, 0)
	await _by_bed(l)
	await _wait(1.5)
	check(not ward._calls.has(l), "somebody else's doing: they leave us alone")
	play.clothes.dress(1, [int(Clothes.Outfit.pieces.ski_mask.n), 0, 0])
	play.masks.put(Players.id_of(1), Masks.MASK)
	var m := await _hurt(p, Players.id_of(1))
	await _by_bed(m)
	await _wait(2.0)
	check(Masks.cover(Players.id_of(1)) > 0.5 and not ward._calls.has(m), "ours, but with a mask over our face: who is that?")
	play.masks.put(Players.id_of(1), 0)
	await _until(func() -> bool: return ward._calls.has(m), 4.0)
	check(ward._calls.has(m), "until it comes off: %s" % [lines.slice(-1)])


func _pays() -> void:
	var p := await _inside()
	var l := await _hurt(p, Players.id_of(1))
	l.one.traits.honest = 0.1
	l.one.traits.greedy = 0.9
	await _by_bed(l)
	await _until(func() -> bool: return ward._calls.has(l), 4.0)
	play.minds.said_to.emit(1, l, "bribe")
	await _wait(0.4)
	check(Wallet.has(1) < 1000 and not ward._calls.has(l), "$%d and they fell down some stairs" % (1000 - Wallet.has(1)))
	await _wait(3.0)
	check(not ward._calls.has(l) and play.police.cases().is_empty(), "nobody calls anybody")
	var m := await _hurt(p, Players.id_of(1))
	m.one.traits.brave = 0.2
	await _by_bed(m)
	play.minds.said_to.emit(1, m, "threaten")
	await _wait(2.0)
	check(not ward._calls.has(m) and play.police.cases().is_empty(), "or they are too scared to: %s" % [lines.slice(-2)])


func _home() -> void:
	var p := await _inside()
	var l := await _hurt(p, 0)
	var name_ := l.one.name
	l.back = Clock.game_s
	await _until(func() -> bool: return l.mode == Residents.M.WALK, 30.0)
	check(l.mode == Residents.M.WALK and l.away == "" and not ward.beds.has(l), "%s gets up" % name_)
	check(not Game.state.people.gone.has(l.one.slot) and not ward._save.has(l.one.slot) and not play.minds.busy.has(l), "and is one of us again")
	check(play.lifecycle.marks.has(l.one.id), "with something to show for it")
	await _until(func() -> bool: return not p.room.holds(l.at), 40.0)
	check(not p.room.holds(l.at) and l.one.name == name_, "out of the door")
	# Shot in their bed: no coming back from that.
	var m := await _hurt(p, 0)
	await _by_bed(m)
	var died := [false]
	play.residents.died.connect(func(o: Residents.Life) -> void: died[0] = died[0] or o == m)
	folk.flesh(m.one.id, me.at())
	check(m.away == "" and not Game.state.people.gone.has(m.one.slot), "whoever is dragged out of bed isn't away any more")
	play.combat.wounds[m.one.id] = play.combat.Wounds.new()
	play.combat.wounds[m.one.id].health = 0.0
	play.combat._report(m.one.id, 1, 0, 100.0, play.combat.wounds[m.one.id], m.at)
	await _until(func() -> bool: return died[0], 30.0)
	check(died[0] and m.away == "", "the dead don't walk out of a hospital")


func _desk() -> void:
	var p := await _inside()
	var id := Players.id_of(1)
	await _stand_by(p, ward.where(p))
	check(ward.near(me, p) == 0, "nothing wrong with us: no doctor (\"%s\")" % me.prompt())
	play.combat.wounds[id].health = 40.0
	await _wait(0.3)
	check(me.prompt() == "GET PATCHED UP, $%d" % Ward.price(me) and Ward.price(me) > 100, "hurt: \"%s\"" % me.prompt())
	var sum := Ward.price(me)
	await _tap()
	await _wait(0.3)
	check(me.health > 99.0 and absi(Wallet.has(1) - (1000 - sum)) <= 10, "good as new for $%d: %s" % [1000 - Wallet.has(1), lines])
	check(ward._tells.is_empty(), "a fall is nobody's business")
	play.combat.wounds[id].health = 40.0
	ward._shot[1] = Clock.tick_count
	Game.state.cash[Wallet.key_of(1)] = 0
	Bank.change(1, 500 - Bank.has(1), "Test")
	await _wait(0.3)
	await _tap()
	await _wait(0.3)
	check(me.health > 99.0 and Bank.has(1) < 500, "no cash: from the account")
	check(ward._tells.size() == 1, "a bullet is: %s" % [lines.slice(-1)])
	ward._tells[0][0] = 0.1
	await _until(func() -> bool: return play.police.cases().size() > 0, 3.0)
	check(_known().any(func(c: Array) -> bool: return c[0] == "bullet"), "and the police hear of it %s" % [_known()])
	play.police.amnesty()
	play.combat.wounds[id].health = 40.0
	Game.state.cash[Wallet.key_of(1)] = 0
	Bank.change(1, -Bank.has(1), "Test")
	await _wait(0.3)
	await _tap()
	await _wait(0.3)
	check(me.health < 60.0 and not notes.is_empty() and String(notes[-1]).contains("YOU HAVE"), "without money: %s" % [notes.slice(-1)])
	play.combat.nurse(id)


func _wakes() -> void:
	var p := await _inside()
	var id := Players.id_of(1)
	Bank.change(1, 5000 - Bank.has(1), "Test")
	me.put(p.room.at + Basis(Vector3.UP, p.room.yaw).z * 40.0 + Vector3.UP * 0.4)
	await _wait(1.0)
	play.combat.wounds[id].health = 0.0
	play.combat._report(id, 1, 0, 100.0, play.combat.wounds[id], me.at())
	await _until(func() -> bool: return play.combat.is_down(id), 2.0)
	check(play.combat.is_down(id), "down")
	await _until(func() -> bool: return not play.combat.is_down(id), 12.0)
	await _wait(0.5)
	var door := folk.walks.door(p.room.door)
	check(me.at().distance_to(door) < 4.0 and me.health > 99.0 and me.mode == Body.Mode.GROUND, "awake %.1f m from the door of the hospital" % me.at().distance_to(door))
	check(Bank.has(1) == 4700 and notes.has("HOSPITAL BILL: $300"), "with a bill of $%d" % (5000 - Bank.has(1)))


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	var p := await _inside()
	await _until(func() -> bool: return ward.beds.size() >= int(Ward.table().ill), 6.0)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/ward_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	Game.state.cash[Wallet.key_of(2)] = 500
	Wallet.change(2, 0, &"test")
	var b: Body = play.players.bodies[2]
	b.put(_beside(p, ward.where(p), 0.85))
	var before: int = ward.count.patched
	await _until(func() -> bool:
		if ward.count.patched == before:                  # they get better by themselves, slowly
			play.combat.wounds[Players.id_of(2)].health = 50.0
		return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.lying) >= 3, "the guest sees %d people in bed" % int(x.lying))
	check(String(x.asked).begins_with("GET PATCHED UP"), "is offered help")
	check(bool(x.told) and Wallet.has(2) < 500 and b.health > 99.0, "and gets it for $%d" % (500 - Wallet.has(2)))


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"lying": 0, "asked": "", "told": false, "beds": 0, "people": 0, "at": ""}
	await _until(func() -> bool: return inside.at(me.at()) != null and inside.at(me.at()).ready, 30.0)
	await _until(func() -> bool:
		x.lying = 0
		for id: int in Game.people.ids():
			var extra := Game.people.extra(id)
			x.lying = int(x.lying) + int(extra.size() == Players.LOOKS and extra[3] & 15 == Body.Mode.DOWN)
		return int(x.lying) >= 3, 12.0)
	await _until(func() -> bool: return me.at().distance_to(ward.where(ward.places[0])) < 1.9, 8.0)
	await _face(ward.where(ward.places[0]))
	await _until(func() -> bool: return me.prompt() != "", 6.0)
	x.asked = me.prompt()
	await _tap()
	await _until(func() -> bool: return notes.any(func(t: String) -> bool: return t.begins_with("PATCHED UP")), 5.0)
	x.people = Game.people.ids().size()
	x.beds = play.world.get_node("WardView").shown if play.world.has_node("WardView") else -1
	x.at = "%s, desk %s, health %.0f, staffed %s" % [me.at(), ward.where(ward.places[0]), me.health, vault.staffed(ward.places[0])]
	x.told = notes.any(func(t: String) -> bool: return t.begins_with("PATCHED UP"))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
