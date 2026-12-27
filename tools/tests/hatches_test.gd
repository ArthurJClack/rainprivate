extends "res://tools/tests/store_test.gd"
## Basements with a door into a storm drain (`drains` in src/bake/buildings.gd, `_culvert` in src/interiors/plan.gd), on the waterfront:
## every one fits, one walks through and comes up somewhere else, the door opens from one side only, the alarm hears who comes in
## that way, the Jotter remembers, and a guest does the same. `-- only <part ...>`; `-- only city` = whether they fit on the big map.

const Plan := preload("res://src/interiors/plan.gd")
const Sewers := preload("res://src/world/sewers.gd")

var all: Array = []                # [Place, row of the drain, its row in `doors`]


func _title() -> String:
	return "HATCHES"


func _cheap() -> void:
	check(Cost.avg(&"interiors") < 0.6, "rooms cost %.3f ms a tick" % Cost.avg(&"interiors"))


func _map() -> String:
	return "halloway" if OS.get_cmdline_user_args().slice(1) == PackedStringArray(["city"]) else "waterfront"


func _parts() -> Array:
	if _map() == "halloway":
		return [["city", _fit]]
	var by := {}
	for p in vault.all:
		by[p.id] = p
	for r: Dictionary in play.sewers.list:
		for d: Dictionary in r.doors:
			if by.has(d.id):
				all.append([by[d.id], r, d])
	return [["fit", _fit], ["walk", _walk], ["bolt", _bolt], ["alarm", _alarm], ["guest", _guest_sees]]


## In the passage, `past` m from the wall of the drain toward the basement; less than 0 = out in the drain.
static func _spot(q: Array, past: float) -> Vector3:
	var x := float(q[1].x) + float(q[2].side) * (Sewers.HALF + past)
	var y := float(q[1].y) if past < 1.7 else float(q[0].room.at.y) - Plan.DOWN
	return Vector3(x, y + 0.05, float(q[2].z))


func _leaf(q: Array) -> int:
	for i in q[0].room.doors:
		if play.doors.list[i].kind == "cellar_door" and q[0].room.spot_of(play.doors.list[i].at).z > 0.0:
			return i
	return -1


func _before(q: Array, hour: float) -> void:
	_hour(hour)
	var r: Rooms.Room = q[0].room
	me.put(r.spot([float(r.of.door), 0.1, 2.5]))
	await _until(func() -> bool: return r.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(q[0], false)
	play.police.amnesty()
	if burg.state(r) != null:
		burg.state(r).alarm = A.OFF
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
## The doors of a map: where the plan of the room and the drain say it is has to be the same place, with nothing before it.
static func wrong(rows: Array, rooms: Array, gates: Array) -> Array:
	var by := {}
	for p: Dictionary in rooms:
		by[p.id] = p
	var bad: Array = []
	for r: Dictionary in rows:
		for d: Dictionary in r.doors:
			var p: Dictionary = by[d.id]
			var row := Plan.make(p.of)
			var xf := Transform3D(Basis(Vector3.UP, float(p.yaw)), Vector3(p.x, p.y, p.z))
			var end := xf * Vector3(float(row.drain.x), -float(p.of.drain.low), float(p.of.drain.far))
			if end.distance_to(Vector3(float(r.x) + float(d.side) * Sewers.HALF, float(r.y), float(d.z))) > 0.02:
				bad.append([d.id, "apart", end])
			var leaf := gates.filter(func(g: Dictionary) -> bool: return g.kind == "cellar_door" and Vector3(g.x, g.y, g.z).distance_to(end) < 0.75)
			if leaf.size() != 1:
				bad.append([d.id, "leaves", leaf.size()])
			for i in 30:                   # from 1 m inside the basement to the door
				var z := lerpf(float(row.drain.z) - 1.0, float(p.of.drain.far) - 0.5, i / 29.0)
				var y := -float(p.of.below) + 0.9 if z < float(p.of.drain.far) - 1.7 - 5 * 0.26 else -float(p.of.drain.low) + 1.5
				for s: Array in row.solids:
					if absf(float(s[1][0]) - float(row.drain.x)) < float(s[0][0]) * 0.5 + 0.3 and absf(float(s[1][1]) - y) < float(s[0][1]) * 0.5 + 0.35 and absf(float(s[1][2]) - z) < float(s[0][2]) * 0.5 + 0.1:
						bad.append([d.id, "in the way", s])
			for q: Array in r.stops:
				if absf(float(q[0]) - float(d.z)) < Sewers.STUB + 0.7:
					bad.append([d.id, "in a chamber"])
			for q: Array in r.lids:
				if absf(float(q[0]) - float(d.z)) < 1.2:
					bad.append([d.id, "at a ladder"])
	return bad


func _fit() -> void:
	var data: Dictionary = play.players.spots.data
	var many := 0
	for r: Dictionary in data.sewers:
		many += (r.doors as Array).size()
	check(many >= 5, "%d of them" % many)
	var bad := wrong(data.sewers, data.rooms, data.gates)
	check(bad.is_empty(), "they meet the wall of the drain, a door in each, nothing in the way %s" % [bad.slice(0, 4)])


func _walk() -> void:
	var q: Array = all[0]
	await _before(q, 13.0)
	var leaf := _leaf(q)
	check(leaf >= 0, "%s has its door" % q[0].room.of.name)
	var from := _spot(q, float(q[2].long) + 1.0)
	me.put(from)
	await _wait(0.8)
	check(q[0].room.holds(me.at()) and absf(me.at().y - from.y) < 0.15 and play.sewers.at(me.at()) < 0, "in the basement")
	var open := func() -> void:
		play.doors.picked(leaf)
		play.doors.use(leaf, _spot(q, 1.0))
	open.call()
	var t := await _go_to(_spot(q, -0.55))
	check(t >= 0.0 and play.sewers.at(me.at()) >= 0 and not q[0].room.holds(me.at()) and absf(me.at().y - float(q[1].y)) < 0.12, "%.1f s later in the drain, %s" % [t, me.at() - _spot(q, -0.55)])
	check(notes.any(func(x: String) -> bool: return x.contains("DRAIN")), "the Jotter has it %s" % [notes])
	var k := Sewers.near(q[1], float(q[2].z))
	note("the next manhole is %.0f m away" % absf(float(q[1].lids[k][0]) - float(q[2].z)))
	if absf(play.doors.list[leaf].goal) < 0.3:
		open.call()
	check(await _go_to(from) >= 0.0, "and back up the steps")
	check(q[0].room.holds(me.at()) and absf(me.at().y - from.y) < 0.15, "in the basement again")


func _bolt() -> void:
	var q: Array = all[0]
	await _before(q, 13.0)
	var leaf := _leaf(q)
	play.doors.open_till.erase(leaf)
	play.doors.turn_key(leaf, true)
	var was: float = play.doors.knobs[leaf]
	check(was == float(q[2].knob), "the knob is where the map says")
	for knob: float in [-1.0, 1.0]:
		play.doors.knobs[leaf] = knob
		for past: float in [0.75, -0.65]:
			me.put(_spot(q, past))
			await _until(func() -> bool: return play.doors.locked(leaf) and absf(play.doors.list[leaf].angle) < 0.02, 14.0)
			await _wait(0.4)
			await _face(play.doors.handle(leaf))
			var free := (knob < 0.0) == (past > 0.0)
			note("%s: \"%s\"" % ["passage" if past > 0.0 else "drain", me.prompt()])
			check(me.prompt().begins_with("OPEN" if free else "KICK IN"), "it opens freely" if free else "it takes a boot")
	play.doors.knobs[leaf] = was


func _alarm() -> void:
	var list := all.filter(func(q: Array) -> bool: return vault.wired(q[0]))
	if list.is_empty():
		note("none of them has an alarm")
		return
	var q: Array = list[0]
	await _before(q, 3.0)
	me.put(_spot(q, -0.8))
	await _wait(1.0)
	burg.state(q[0].room).alarm = A.READY
	await _wait(1.0)
	check(burg.state(q[0].room).alarm == A.READY, "it is quiet while we stand in the drain")
	me.put(_spot(q, 1.0))
	await _until(func() -> bool: return burg.state(q[0].room).alarm == A.COUNTS, 4.0)
	check(burg.state(q[0].room).alarm == A.COUNTS, "and counts once we are through the door")
	burg.state(q[0].room).alarm = A.OFF


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	var q: Array = all[0]
	await _before(q, 13.0)
	check(Game.host() == OK, "the district can be hosted")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/hatches_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 30.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	b.put(_spot(q, float(q[2].long) + 1.0))
	var leaf := _leaf(q)
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 50_000:
		if absf(play.doors.list[leaf].goal) < 0.3:      # held open for them
			play.doors.picked(leaf)
			play.doors.use(leaf, _spot(q, 1.0))
		await _wait(0.5)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(x.from == q[0].id and int(x.drain) >= 0 and play.sewers.at(b.at()) == int(x.drain), "the guest walks through into the drain, for both")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"from": "", "drain": -1}
	await _until(func() -> bool: return inside.at(me.at()) != null and me.at().y < inside.at(me.at()).at.y - 2.0, 30.0)
	await _wait(1.5)
	var r := inside.at(me.at())
	if r != null:
		x.from = r.id
		for q: Array in all:
			if q[0].room == r:
				await _go_to(_spot(q, -0.55), 20.0)
				break
		await _wait(0.6)
		x.drain = play.sewers.at(me.at())
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	Game.quit(0)
