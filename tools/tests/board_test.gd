extends "res://tools/tests/store_test.gd"
## Shops that remember a thief (src/crime/board.gd), on the waterfront: what puts a picture up and when, the rest of the chain, what the
## staff says and does, paying for it, somebody known for worse, other clothes, taking it down, an arrest, and a guest who sees the
## same picture. `-- only <part ...>`.

const Board := preload("res://src/crime/board.gd")
const Players := preload("res://src/actors/players.gd")
const Minds := preload("res://src/pop/minds.gd")
const Senses := preload("res://src/pop/senses.gd")
const Memory := preload("res://src/pop/memory.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const KNOWN := [["tee", "white"], ["hoodie", "red"], ["jeans", "blue"], ["sneakers", "white"]]
const OTHER := [["tee", "black"], ["hoodie", "green"], ["jeans", "black"], ["sneakers", "black"], ["bandana", "black"]]

var board: Board
var p: Vault.Place


func _title() -> String:
	return "BOARD"


func _cheap() -> void:
	check(Cost.avg(&"board") < 0.05 and Cost.avg(&"board_view") < 0.1, "it costs %.3f ms a frame, %.3f at most, to look at %.3f and %.3f" % [Cost.avg(&"board"), Cost.peak(&"board"), Cost.avg(&"board_view"), Cost.peak(&"board_view")])


func _parts() -> Array:
	board = play.board
	for q in vault.all:
		if p == null and q.tier == 1 and q.kind in ["clothes", "tools", "liquor", "photo"] and not q.room.of.is_empty():
			p = q
	return [["list", _list], ["thief", _thief], ["settle", _settle], ["leave", _leave], ["worse", _worse], ["other", _other], ["down", _down], ["freed", _freed], ["guest", _guest_sees]]


# ------------------------------------------------------------------------------------------------------------------- help
func _on(ids: Array) -> void:
	var w := Outfit.empty()
	for x: Array in ids:
		Outfit.put(w, x[0], x[1])
	play.clothes._of(1).wear = Array(w)
	play.clothes._tell(1)


func _desc() -> Dictionary:
	return Senses.made_out(Minds.worn(Players.id_of(1)), 0.9)


## Nobody knows anything, noon, one at the counter who is honest and no fighter; we are outside.
func _noon() -> Residents.Life:
	_hour(12.0)
	me.put(p.room.spot([float(p.room.of.door), 7.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 14.0)
	_on(KNOWN)
	play.masks.put(Players.id_of(1), 0)
	board._state.clear()
	board.knows.clear()
	board.owe.clear()
	board._all()
	play.police.amnesty()
	play.minds._calls.clear()
	var l := _staff(p, true, 7)
	l.one.traits.brave = 0.3
	l.one.traits.honest = 0.9
	play.minds.memory.store.erase(l.one.slot)
	me.health = 100.0
	Game.state.cash[Wallet.key_of(1)] = 0
	await _wait(0.5)
	notes.clear()
	lines.clear()
	return l


func _picture(what: String, worth: int = 45) -> void:
	board.put(p, what, 1, _desc(), worth, true)
	Clock.game_s += 1000.0
	await _wait(0.5)


func _enter() -> void:
	await _put(p.room.spot([float(p.room.of.door), -1.2]))
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me) and vault.is_open(p) and vault.holdup.stores[p.i].clerk != null, 14.0)


func _known_here() -> Board.Known:
	return (board.knows.get(1, {}) as Dictionary).get(p.i)


# ------------------------------------------------------------------------------------------------------------------ parts
func _list() -> void:
	await _noon()
	board.put(p, "shoplifting", 1, _desc(), 45, true)
	await _wait(0.2)
	check(board.of(p).is_empty() and not board.shown.has(p.i), "nothing hangs there right away")
	Clock.game_s += 1000.0
	await _wait(0.5)
	check(board.of(p).size() == 1 and (board.shown.get(p.i, []) as Array).size() == 1, "a quarter of an hour later it does")
	board.put(p, "shoplifting", 1, _desc(), 30, true)
	check(board.of(p).size() == 1 and int(board.of(p)[0].worth) == 75, "the same one again: one picture, $%d" % int(board.of(p)[0].worth))
	board.put(p, "met", 1, _desc(), 0, true)
	check(board.of(p).size() == 1, "nobody hangs there for saying hello")
	var a: Vault.Place = null
	var b: Vault.Place = null
	for q in vault.all:
		for r in vault.all:
			if a == null and q.i < r.i and Board._chain(q, r):
				a = q
				b = r
	if a == null:                          # no two of a kind on this map: make them so
		a = p
		for q in vault.all:
			if b == null and q != p and q.kind == p.kind and not q.room.of.is_empty():
				b = q
		var was := String(b.room.of.name)
		b.room.of.name = a.room.of.name
		_chains(a, b)
		b.room.of.name = was
	else:
		_chains(a, b)
	await _noon()
	await _picture("shoplifting")
	Clock.game_s += 6.0 * Days.DAY
	await _wait(0.6)
	check(board.of(p).is_empty() and not board.shown.has(p.i) and board._state.is_empty(), "after some days it is thrown away")


func _chains(a: Vault.Place, b: Vault.Place) -> void:
	board._state.clear()
	board.put(a, "shoplifting", 1, _desc(), 45, true)
	Clock.game_s += 1000.0
	check(board.of(a).size() == 1 and board.of(b).is_empty(), "%s has it" % a.room.of.name)
	Clock.game_s += 11000.0
	check(board.of(b).size() == 1, "and hours later the other one of that name does")


## By hand: off the shelf, out of the door, seen.
func _thief() -> void:
	var l := await _noon()
	await _enter()
	await _stand_by(p, p.room.spot(p.room.row.shelves[1]), 0.7)
	await _tap()
	await _wait(0.3)
	if vault.basket.is_empty():
		check(false, "took something (\"%s\")" % me.prompt())
		return
	var x: Vault.Basket = vault._baskets[1]
	x.list[0][1] = 45
	x.eyes = {l: 0.8}
	await _put(p.room.spot([float(p.room.of.door), 2.5]))
	await _wait(0.6)
	check(notes.has("SOMEBODY SAW THAT") and board._state.has(p.id), "seen taking $45: %s" % [notes])
	Clock.game_s += 1000.0
	await _wait(0.5)
	var list := board.of(p)
	check(list.size() == 1 and int(list[0].worth) == 45 and (list[0].desc as Dictionary).has("top"), "it is up: %s" % [list.map(func(r: Dictionary) -> String: return Memory.words(r.desc))])
	burg.lose(1)
	await _put(p.room.spot([float(p.room.of.door), 7.0]))
	play.minds._calls.clear()
	play.police.amnesty()
	l = _staff(p, true, 9)                 # another day, another one at the counter
	lines.clear()
	await _enter()
	await _until(func() -> bool: return _known_here() != null, 8.0)
	check(_known_here() != null and not lines.is_empty(), "somebody who never saw us knows us: %s" % [lines])


func _settle() -> void:
	var l := await _noon()
	await _picture("shoplifting")
	play.minds.deed_seen("shoplifting", l, 1, 0.9)
	await _enter()
	await _until(func() -> bool: return board.owe.has(p.i), 8.0)
	check(int(board.owe.get(p.i, 0)) == 90 and notes.has("THEY KNOW YOU HERE"), "$45 cost $%d now" % int(board.owe.get(p.i, 0)))
	await _stand_by(p, p.room.spot(p.room.row.register), 1.3)
	check(me.prompt() == "SETTLE IT FOR $90", "at the register: \"%s\"" % me.prompt())
	await _tap()
	await _wait(0.3)
	check(not board.of(p).is_empty() and notes.any(func(t: String) -> bool: return t.begins_with("YOU ONLY HAVE")), "not without money")
	Wallet.change(1, 200, &"test")
	await _tap()
	await _wait(0.5)
	check(Wallet.has(1) == 110 and board.of(p).is_empty() and board.owe.is_empty() and not board.shown.has(p.i), "paid, and the picture is gone ($%d left)" % Wallet.has(1))
	check(not play.minds.memory.of(l.one.slot).any(func(r: Dictionary) -> bool: return r.what == "shoplifting"), "whoever saw it lets it go")
	await _wait(3.0)
	check(_known_here() == null and _known().is_empty() and vault.is_open(p), "and we may stay")


func _leave() -> void:
	var l := await _noon()
	await _picture("shoplifting")
	await _enter()
	await _until(func() -> bool: return _known_here() != null, 8.0)
	await _wait(3.0)
	check(_known().is_empty() and _known_here() != null and not _known_here().done, "they give us a moment")
	await _put(p.room.spot([float(p.room.of.door), 3.0]))
	await _wait(0.8)
	check(_known_here() == null and board.owe.is_empty() and _known().is_empty(), "out again, and that was it")
	await _enter()
	await _until(func() -> bool: return _known_here() != null, 8.0)
	await _until(func() -> bool: return _known_here() != null and _known_here().done, 14.0)
	check(_known_here() != null and _known_here().done, "who stays loses them their patience")
	await _until(func() -> bool: return not _known().is_empty(), 25.0)
	check(_known().any(func(c: Array) -> bool: return c[0] == "trespass"), "and they call: %s (%s)" % [_known(), l.mode])


func _worse() -> void:
	var l := await _noon()
	await _picture("burglary")
	await _enter()
	await _until(func() -> bool: return _known_here() != null, 8.0)
	check(_known_here() != null and not notes.has("THEY KNOW YOU HERE") and not board.owe.has(p.i), "known for worse, nobody says so: %s" % [lines])
	check(l.mode == M.OUT and l.fright == Vector3.INF or l.mode == M.OUT, "they stay where they are")
	await _until(func() -> bool: return not _known().is_empty(), 8.0)
	check(_known().any(func(c: Array) -> bool: return c[0] == "burglary" and int(c[1]) > 2), "but the police know where we are %s" % [_known()])


func _other() -> void:
	await _noon()
	await _picture("burglary")
	_on(OTHER)
	play.masks.turn()
	await _wait(0.4)
	await _enter()
	await _wait(4.0)
	check(_known_here() == null and not lines.any(func(t: String) -> bool: return t.contains("picture")), "other clothes and half a face: nobody knows us %s" % [Minds.worn(Players.id_of(1))])
	play.masks.put(Players.id_of(1), 0)
	await _stand_by(p, p.room.spot(p.room.row.register), 1.3)
	var l: Residents.Life = vault.holdup.stores[p.i].clerk
	folk.halt(l, 6.0, me.at())
	await _until(func() -> bool: return _known_here() != null, 8.0)
	check(_known_here() != null, "until the bandana comes down")


func _down() -> void:
	var l := await _noon()
	await _picture("burglary")
	_on(OTHER)
	play.masks.turn()
	await _enter()
	var at: Vector3 = Board.where(p, 0)[0]
	await _stand_by(p, at, 0.9)
	check(me.prompt() == "TAKE THE PICTURE DOWN", "in front of it: \"%s\"" % me.prompt())
	folk.halt(l, 4.0, me.at())
	lines.clear()
	await _wait(0.6)
	await _tap()
	await _wait(0.5)
	check(board.of(p).is_empty() and not board.shown.has(p.i), "gone")
	check(not lines.is_empty(), "under their eyes, they mind: %s" % [lines])
	await _noon()
	await _picture("burglary")
	_staff(p, false)
	await _put(p.room.spot([float(p.room.of.door), -1.2]))
	await _wait(1.0)
	await _stand_by(p, at, 0.9)
	lines.clear()
	if me.prompt() == "TAKE THE PICTURE DOWN":
		await _tap()
		await _wait(0.5)
		check(board.of(p).is_empty() and lines.is_empty(), "with nobody there nobody says a word")
	else:
		check(me.prompt().begins_with("EMPTY"), "nobody there: the register comes first (\"%s\")" % me.prompt())


func _freed() -> void:
	await _noon()
	await _picture("robbery")
	check(board.of(p).size() == 1, "up")
	play.police.freed.emit(Players.id_of(1))
	await _wait(0.3)
	check(board._state.is_empty() and board.shown.is_empty(), "who did their time starts over")


func _guest_sees() -> void:
	await _noon()
	await _picture("shoplifting")
	check(Game.host() == OK, "the district can be hosted")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/board_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 60.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	(play.players.bodies[2] as Body).put(p.room.spot([float(p.room.of.door), -1.4]) + Vector3.UP * 0.1)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.many) == 1 and int(x.drawn) == 1, "the guest sees the same picture")
	check(int(x.left) == 0 and board.of(p).is_empty(), "takes it down, and it is gone for both (\"%s\")" % x.prompt)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"many": 0, "drawn": 0, "prompt": "", "left": -1}
	await _until(func() -> bool: return p.room.ready and p.room.holds(me.at()) and board.shown.has(p.i), 40.0)
	await _wait(1.0)
	x.many = (board.shown.get(p.i, []) as Array).size()
	for v: Node in play.world.get_children():
		if v.get_script() == preload("res://src/view/board_view.gd"):
			x.drawn = (v._on as Dictionary).size()
	var at: Vector3 = Board.where(p, 0)[0]
	var goal := _beside(p, Vector3(at.x, p.room.at.y, at.z), 0.9)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and Vector2(me.at().x - goal.x, me.at().z - goal.z).length() > 0.4:
		var to := goal - me.at()
		cmd.yaw = atan2(-to.x, -to.z)
		cmd.aim_yaw = cmd.yaw
		cmd.move = Vector2(0, 1)
		await get_tree().process_frame
	cmd.move = Vector2.ZERO
	await _face(at)
	await _until(func() -> bool: return me.prompt() == "TAKE THE PICTURE DOWN", 8.0)
	x.prompt = me.prompt()
	await _tap()
	await _until(func() -> bool: return not board.shown.has(p.i), 10.0)
	x.left = (board.shown.get(p.i, []) as Array).size()
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
