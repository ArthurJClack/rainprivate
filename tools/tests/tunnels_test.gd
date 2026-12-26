extends "res://tools/tests/store_test.gd"
## Basements that lead to the one next door (`links`, src/bake/buildings.gd `_tunnels`), on the waterfront: both ends fit, one walks
## through, the steel door opens from one side only, the alarm next door hears one, the Jotter remembers, and a guest does the same.
## `-- only <part ...>`.

const Plan := preload("res://src/interiors/plan.gd")
const Doors := preload("res://src/doors/doors.gd")

var pairs: Array = []              # [Place with the door, Place at the other end, its row in `links` of the first, of the second]


func _title() -> String:
	return "TUNNELS"


func _cheap() -> void:
	check(Cost.avg(&"interiors") < 0.6, "rooms cost %.3f ms a tick" % Cost.avg(&"interiors"))


func _parts() -> Array:
	var by := {}
	for p in vault.all:
		by[p.id] = p
	for p in vault.all:
		for l: Dictionary in p.room.of.get("links", []):
			if l.door and by.has(l.to):
				for o: Dictionary in by[l.to].room.of.get("links", []):
					if o.to == p.id:
						pairs.append([p, by[l.to], l, o])
	return [["fit", _fit], ["walk", _walk], ["bolt", _bolt], ["alarm", _alarm], ["guest", _guest_sees]]


## A point in the tunnel or before it: `past` m from the outer wall of that house, toward the middle.
static func _at(r: Rooms.Room, l: Dictionary, past: float) -> Vector3:
	return r.spot([float(l.x) * (float(r.row.size[0]) * 0.5 + past), -float(r.of.below) + 0.05, float(l.z)])


func _leaf(r: Rooms.Room, l: Dictionary) -> int:
	for i in r.doors:
		if play.doors.list[i].kind == "cellar_door" and r.spot_of(play.doors.list[i].at).x * float(l.x) > 0.0:
			return i
	return -1


func _before(q: Array, hour: float) -> void:
	_hour(hour)
	for k in 2:
		var p: Vault.Place = q[k]
		me.put(p.room.spot([float(p.room.of.door), 0.1, 2.5]))
		await _until(func() -> bool: return q[0].room.ready and q[1].room.ready and Streamer.running(), 14.0)
		_staff(p, false)
	play.police.amnesty()
	for k in 2:
		if burg.state(q[k].room) != null:
			burg.state(q[k].room).alarm = A.OFF
	await _wait(0.4)
	notes.clear()


## On foot to there, straight. How long it took, -1: stuck.
func _go_to(to: Vector3, s: float = 12.0) -> float:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		var way := to - me.at()
		if Vector2(way.x, way.z).length() < 0.35:
			cmd.move = Vector2.ZERO
			return (Time.get_ticks_msec() - t0) / 1000.0
		cmd.yaw = atan2(-way.x, -way.z)
		cmd.aim_yaw = cmd.yaw
		cmd.move = Vector2(0, 1)
		await get_tree().process_frame
	cmd.move = Vector2.ZERO
	return -1.0


# ------------------------------------------------------------------------------------------------------------------ parts
func _fit() -> void:
	check(pairs.size() >= 5, "%d tunnels in the district" % pairs.size())
	var bad: Array = []
	for q: Array in pairs:
		var a := _at(q[0].room, q[2], q[2].half)
		var b := _at(q[1].room, q[3], q[3].half)
		if a.distance_to(b) > 0.06 or _leaf(q[0].room, q[2]) < 0:
			bad.append([q[0].id, q[1].id, a.distance_to(b)])
	check(bad.is_empty(), "their halves meet in the middle, and each has its door %s" % [bad])
	for q: Array in pairs:
		for k in 2:
			var row := Plan.make(q[k].room.of)
			var part: Array = row.more.filter(func(m: Dictionary) -> bool: return m.name == "down")
			if part.is_empty() or (row.ways as Dictionary).get("down", []).is_empty():
				bad.append(q[k].id)
				continue
			# Through the passage at the back from the foot of the stairs to the opening: nothing stands in it.
			var foot: Array = (row.ways.down as Array)[-1]
			var l: Dictionary = q[2 + k]
			for i in 21:
				var x := lerpf(float(foot[0]), float(l.x) * (float(row.size[0]) * 0.5 - 0.6), i / 20.0)
				for s: Array in row.solids:
					if absf(float(s[1][1]) + float(q[k].room.of.below) - 1.0) < 0.9 + float(s[0][1]) * 0.5 - 0.25 and absf(x - float(s[1][0])) < float(s[0][0]) * 0.5 + 0.28 and absf(float(foot[2]) - float(s[1][2])) < float(s[0][2]) * 0.5 + 0.28:
						bad.append([q[k].id, i, s])
						break
	check(bad.is_empty(), "nothing stands in the way to them %s" % [bad.slice(0, 4)])


func _walk() -> void:
	for n in mini(pairs.size(), 3):
		var q: Array = pairs[n]
		await _before(q, 13.0)
		note("%s to %s, %.1f m" % [q[0].room.of.name, q[1].room.of.name, float(q[2].half) * 2.0])
		var leaf := _leaf(q[0].room, q[2])
		play.doors.picked(leaf)
		play.doors.use(leaf, _at(q[0].room, q[2], -1.0))
		me.put(_at(q[0].room, q[2], -1.6))
		await _wait(0.8)
		check(q[0].room.holds(me.at()) and me.at().y < q[0].room.at.y - 2.0, "in the first basement")
		var t := await _go_to(_at(q[1].room, q[3], -1.6))
		check(t >= 0.0 and q[1].room.holds(me.at()) and inside.at(me.at()) == q[1].room, "and %.1f s later in the second (%s)" % [t, me.at() - _at(q[1].room, q[3], -1.6)])
		check(notes.any(func(x: String) -> bool: return x.begins_with("NOTED: THE BASEMENT LEADS TO")) or float(q[2].half) < 0.6, "the Jotter has it %s" % [notes])
		check(await _go_to(_at(q[0].room, q[2], -1.6)) >= 0.0 or absf(play.doors.list[leaf].angle) < 0.3, "and back")


func _bolt() -> void:
	for want: float in [1.0, -1.0]:
		for q: Array in pairs:
			if float(q[2].knob) != want:
				continue
			await _before(q, 13.0)
			var r: Rooms.Room = q[0].room
			var leaf := _leaf(r, q[2])
			play.doors.open_till.erase(leaf)      # picked a moment ago
			play.doors.turn_key(leaf, true)
			await _wait(0.3)
			check(play.doors.locked(leaf), "%s: the steel door is locked" % r.of.name)
			var free := -1.0 if float(q[2].x) * float(q[2].knob) < 0.0 else 1.0      # on which side it just opens: 1 = in the tunnel
			for side: float in [-free, free]:
				var spot := _at(r, q[2], 0.75 * side - 0.06)
				if side > 0.0 and float(q[2].half) < 0.7:
					spot = _at(q[1].room, q[3], -0.55)
				me.put(spot)
				await _wait(0.4)
				await _face(play.doors.handle(leaf))
				note("%s: \"%s\"" % ["in the tunnel" if side > 0.0 else "in the basement", me.prompt()])
				if side == free:
					check(me.prompt().begins_with("OPEN"), "from one side it just opens")
					await _tap()
					await _until(func() -> bool: return absf(play.doors.list[leaf].goal) > 0.3, 2.0)
					check(absf(play.doors.list[leaf].goal) > 0.3, "and does")
				else:
					check(me.prompt().begins_with("KICK IN"), "from the other one it takes a pick or a boot")
			me.put(_at(r, q[2], -3.0))
			await _until(func() -> bool: return play.doors.locked(leaf), 12.0)
			check(play.doors.locked(leaf), "it falls shut and locks itself")
			break


func _alarm() -> void:
	for q: Array in pairs:
		if not vault.wired(q[1]):
			continue
		await _before(q, 3.0)
		burg.state(q[1].room).alarm = A.READY
		me.put(_at(q[0].room, q[2], -1.6))
		await _wait(1.0)
		check(burg.state(q[1].room).alarm == A.READY, "%s is quiet while we are next door" % q[1].room.of.name)
		play.doors.picked(_leaf(q[0].room, q[2]))
		me.put(_at(q[1].room, q[3], -1.6))
		await _until(func() -> bool: return burg.state(q[1].room).alarm == A.COUNTS, 4.0)
		check(burg.state(q[1].room).alarm == A.COUNTS, "and counts once we come up through its basement")
		burg.state(q[1].room).alarm = A.OFF
		return
	check(false, "one of them has an alarm")


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	var q: Array = pairs.filter(func(x: Array) -> bool: return float(x[2].half) > 0.6)[0]
	await _before(q, 13.0)
	check(Game.host() == OK, "the district can be hosted")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/tunnels_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 30.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	b.put(_at(q[0].room, q[2], -1.6))
	var leaf := _leaf(q[0].room, q[2])
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 50_000:
		if absf(play.doors.list[leaf].goal) < 0.3:      # held open for them
			play.doors.picked(leaf)
			play.doors.use(leaf, _at(q[0].room, q[2], -1.0))
		await _wait(0.5)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(x.from == q[0].id and x.to == q[1].id and q[1].room.holds(b.at()), "the guest walks through, and is there for both")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"from": "", "to": ""}
	await _until(func() -> bool: return inside.at(me.at()) != null and me.at().y < inside.at(me.at()).at.y - 2.0, 30.0)
	await _wait(1.5)
	var r := inside.at(me.at())
	if r != null:
		x.from = r.id
		for q: Array in pairs:
			if q[0].room == r and float(q[2].half) > 0.6:
				await _go_to(_at(q[1].room, q[3], -1.6), 20.0)
				break
		await _wait(0.6)
		x.to = inside.at(me.at()).id if inside.at(me.at()) != null else ""
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
