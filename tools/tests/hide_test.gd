extends "res://tools/tests/indoors_test.gd"
## Hiding places (src/crime/hideouts.gd), on the waterfront: which ones there are, getting in and out of every kind, nobody sees whoever
## is in one, officers walk past or look in, find who they saw get in and hear who is out of breath, and a dumpster in the street.
## `-- only <part ...>`: count in unseen checked puffs street.

const Hideouts := preload("res://src/crime/hideouts.gd")

var hide: Hideouts


func _title() -> String:
	return "HIDE"


func _parts() -> Array:
	super._parts()
	hide = play.hideouts
	return [["count", _count], ["in", _in_and_out], ["unseen", _unseen], ["checked", _checked], ["puffs", _puffs], ["street", _street]]


# ------------------------------------------------------------------------------------------------------------------- help
## A place whose room has one of those that somebody can get at: [room, number]. The room is there when this comes back.
func _find_one(kinds: Array, use: String = "") -> Array:
	for r: Rooms.Room in play.interiors.all:
		if r.of.is_empty() or use != "" and String(r.of.use) != use:
			continue
		var row := Plan.make(r.of)
		var models: Array = row.models
		if not models.any(func(m: Array) -> bool: return m[0] in kinds):
			continue
		me.put(r.spot([float(r.of.door), 0.1, 1.5]))
		await _until(func() -> bool: return play.interiors.live.has(r), 6.0)
		for i: int in hide._in.get(r, []):
			var x := hide.row(i)
			if x.what in kinds and absf(float(x.y) - r.at.y) < 0.3:
				return [r, i]
	return []


func _press(b: int) -> void:
	await _until(func() -> bool: return play.players._stands(me), 8.0)
	cmd.buttons = b
	await _wait(0.1)
	cmd.buttons = 0
	await _wait(0.15)


func _get_in(i: int) -> bool:
	var x := hide.row(i)
	for k in 2:                        # once to have the place there, once to stand in it
		me.put((x.outs[0] as Vector3) + Vector3.UP * 0.05)
		await _until(func() -> bool: return play.players._stands(me), 8.0)
		await _wait(0.4)
	await _press(Cmd.B.COVER)
	return me.hidden() and me.spot == i


# ------------------------------------------------------------------------------------------------------------------ parts
## Of every room there is.
func _count() -> void:
	var by := {}
	var with := 0
	var homes := 0
	var kinds: Dictionary = Hideouts.table().rooms
	for r: Rooms.Room in play.interiors.all:
		if r.of.is_empty():
			continue
		var row := Plan.make(r.of)
		var models: Array = row.models.duplicate()
		for part: Dictionary in row.get("more", []):
			models.append_array(part.get("models", []))
		var n := 0
		for m: Array in models:
			if not kinds.has(m[0]):
				continue
			var x := Hideouts._made(m[0], kinds[m[0]], Vector3(m[2][0], m[2][1], m[2][2]), float(m[3]), func(p: Vector3) -> bool: return Hideouts._stands(row.solids, p))
			var key := "%s%s" % [m[0], "" if not x.is_empty() else " (no way in)"]
			by[key] = int(by.get(key, 0)) + 1
			n += int(not x.is_empty())
		if String(r.of.use) == "apartments":
			homes += 1
			with += int(n > 0)
	note("%s, %d dumpsters" % [by, hide._street.size()])
	check(with > homes * 0.8, "%d of %d homes have one" % [with, homes])
	check(hide._street.size() > 3, "and so has the street")


func _in_and_out() -> void:
	for kind: String in ["wardrobe", "bed", "bed_single", "lockers"]:
		var q := await _find_one([kind])
		if q.is_empty():
			note("no %s on a ground floor here" % kind)
			continue
		var x := hide.row(q[1])
		check(await _get_in(q[1]), "into a %s (%s)" % [kind, x.view])
		cmd.move = Vector2(0, 1)
		await _wait(0.5)
		cmd.move = Vector2.ZERO
		check(me.hidden() and me.prompt() == "GET OUT", "walking doesn't give us away: %s" % me.prompt())
		await _press(Cmd.B.USE)
		check(not me.hidden() and me.mode == Body.Mode.GROUND and (x.outs as Array).any(func(p: Vector3) -> bool: return p.distance_to(me.at()) < 0.4), "and out again")


## Right in front of them.
func _unseen() -> void:
	var q := await _find_one(["wardrobe", "bed"])
	var x := hide.row(q[1])
	me.put(x.outs[0])
	await _wait(0.4)
	var eye: Vector3 = (x.outs[0] as Vector3) + Vector3(0.0, 1.6, 0.0) + ((x.outs[0] as Vector3) - Vector3(x.x, x.y, x.z)).normalized() * 0.5
	var before: float = play.minds.sees(folk.lives[3], me, true)
	var how: float = play.police.combat._wall(eye, me.at() + Vector3.UP).size()
	await _get_in(q[1])
	check(me.hidden() and play.minds.sees(folk.lives[3], me, true) == 0.0, "nobody sees us in there (%.2f, %d before)" % [before, how])
	var u := _patrol(q[0])
	u.crew[0].body.put(x.outs[0])
	check(play.police._sees([u, u.crew[0], eye, 0.0], me, true) == 0.0, "an officer in front of it neither")
	_dismiss(u)
	await _press(Cmd.B.USE)


## An officer who saw us get in opens it, one who didn't may walk past.
func _checked() -> void:
	var q := await _find_one(["wardrobe", "bed"])
	var r: Rooms.Room = q[0]
	var x := hide.row(q[1])
	await _known_floor(r)
	play.doors.picked(r.leaf)
	await _get_in(q[1])
	var u := _patrol(r)
	u.crew[0].body.put(r.spot([float(r.of.door), 0.05, -1.2]))
	u.crew[0].body.mode = Body.Mode.GROUND
	u.case.den = r.id
	u.case.den_sure = true
	u.case.last = Vector3(x.x, x.y, x.z)
	u.case.seen = play.police.now()
	var had: int = hide.count.found
	check(await _watch(u, r, func() -> bool: return hide.count.found > had, 30.0), "they saw it: out with us")
	check(not me.hidden() and me.at().distance_to(Vector3(x.x, x.y, x.z)) < 2.5, "dragged out of there")
	_dismiss(u)
	await _wait(1.5)
	# And how often otherwise.
	var c: Object = Police.Book.Case.new()
	c.last = Vector3(9999, 0, 9999)
	c.suspects[Players.id_of(1)] = true
	await _get_in(q[1])
	me.stamina = 1.0
	me.winded = false
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var looks := {}
	for near_ in [false, true]:
		var n := 0
		for k in 200:
			var o := Police.Officer.new()
			c.hides = {}
			c.last = Vector3(x.x, x.y, x.z) + (Vector3(4, 0, 0) if near_ else Vector3(400, 0, 0))
			c.seen = play.police.now() - 10.0
			hide.next(o, c, x.outs[0], dice)
			n += int(c.hides.get(q[1], false))
		looks[near_] = n / 200.0
	note("looked in: %s" % looks)
	check(looks[false] > 0.12 and looks[false] < 0.45 and looks[true] > looks[false] + 0.1 and looks[true] < 0.85, "most of the time they pass, less often close to where they lost us")
	await _press(Cmd.B.USE)


func _puffs() -> void:
	var q := await _find_one(["wardrobe", "bed"])
	var x := hide.row(q[1])
	await _get_in(q[1])
	var c: Object = Police.Book.Case.new()
	c.suspects[Players.id_of(1)] = true
	var dice := RandomNumberGenerator.new()
	var n := 0
	for k in 40:
		me.stamina = 0.1
		c.hides = {}
		c.last = Vector3(400, 0, 0)
		hide.next(Police.Officer.new(), c, x.outs[0], dice)
		n += int(c.hides.get(q[1], false))
	check(n == 40, "out of breath, they hear us every time (%d of 40)" % n)
	me.stamina = 1.0
	await _press(Cmd.B.USE)


func _street() -> void:
	var i := -1
	for k in hide._street.size():
		var x := hide.row(Hideouts.STREET + k)
		if x.is_empty():
			continue
		me.put((x.outs[0] as Vector3) + Vector3.UP * 0.2)
		await _until(func() -> bool: return play.players._stands(me), 8.0)
		await _wait(0.4)
		if me.mode == Body.Mode.GROUND and hide.near(me.at()) == Hideouts.STREET + k:
			i = Hideouts.STREET + k
			break
	check(i >= 0, "a dumpster to stand in front of")
	if i < 0:
		return
	await _press(Cmd.B.COVER)
	check(me.hidden(), "into it")
	await _wait(1.0)
	check(me.hidden() and play.hiding._pane.visible and play.cam.global_position.distance_to(play.players.world.from_world(hide.row(i).x, float(hide.row(i).y) + 1.24, hide.row(i).z)) < 0.6, "looking out from under the lid")
	await _press(Cmd.B.USE)
	check(not me.hidden() and me.at().distance_to(Vector3(hide.row(i).x, hide.row(i).y, hide.row(i).z)) > 0.6, "and out")
