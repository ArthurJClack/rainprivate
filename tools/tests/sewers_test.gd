extends "res://tools/tests/store_test.gd"
## The storm drains (src/world/sewers.gd) on the waterfront: they fit under the streets, one gets down a manhole and out of another,
## the police above lose sight of one, a loose brick keeps things, a friend sees one go, and it costs next to nothing.
## `-- only <part ...>`: fit down walk out hide brick rain guest. `-- only city` alone: every drain of the big map.

const Sewers := preload("res://src/world/sewers.gd")
const Spots := preload("res://src/actors/spots.gd")

var sewers: Sewers
var one: Dictionary


func _title() -> String:
	return "SEWERS"


func _map() -> String:
	return "halloway" if OS.get_cmdline_user_args().slice(1) == PackedStringArray(["city"]) else "waterfront"


func _cheap() -> void:
	pass


func _parts() -> Array:
	sewers = play.sewers
	one = sewers.list[0] if not sewers.list.is_empty() else {}
	if _map() == "halloway":
		return [["city", _city]]
	return [["fit", _fit], ["down", _down], ["walk", _walk_it], ["out", _out], ["hide", _hide], ["brick", _brick], ["rain", _rain], ["guest", _guest_sees]]


## In the third one, `z` m along from the manhole, on the walkway of its ladder.
func _spot(k: int, z: float, up: float = 0.05) -> Vector3:
	return Vector3(float(one.x) + float(one.lids[k][1]) * 1.1, float(one.y) + up, float(one.lids[k][0]) + z)


func _press(b: int) -> void:
	cmd.buttons |= b
	await _steps(9)
	cmd.buttons &= ~b
	await _steps(9)


## Steps of the game, not seconds: on a busy machine a press could fall between two of them.
func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _go_to(to: Vector3, s: float = 12.0) -> float:
	var t0 := Engine.get_physics_frames()
	while Engine.get_physics_frames() - t0 < s * 60.0:
		var way := to - me.at()
		if Vector2(way.x, way.z).length() < 0.4:
			cmd.move = Vector2.ZERO
			return (Engine.get_physics_frames() - t0) / 60.0
		cmd.yaw = atan2(-way.x, -way.z)
		cmd.aim_yaw = cmd.yaw
		cmd.move = Vector2(0, 1)
		await get_tree().physics_frame
	cmd.move = Vector2.ZERO
	return -1.0


## Onto the street beside a manhole, there when the ground is.
func _above(k: int) -> void:
	me.put(Vector3(float(one.x) + float(one.lids[k][1]) * 1.1, float(one.street) + 0.3, float(one.lids[k][0])))
	await _until(func() -> bool: return Streamer.running() and me.mode == Body.Mode.GROUND, 14.0)
	await _wait(0.8)


func _climb_down(k: int) -> void:
	await _above(k)
	await _press(Cmd.B.USE)
	await _until(func() -> bool: return me.mode == Body.Mode.LADDER, 1.5)
	cmd.move = Vector2(0, -1)
	await _until(func() -> bool: return me.mode != Body.Mode.LADDER, 6.0)
	cmd.move = Vector2.ZERO
	await _wait(0.3)


# ------------------------------------------------------------------------------------------------------------------ parts
func _fit() -> void:
	check(sewers.list.size() >= 1, "%d drains under the district" % sewers.list.size())
	var high: Array = []
	for r: Dictionary in sewers.list:
		check((r.lids as Array).size() >= 3, "%s: %d manholes, %d crossings, %.0f m" % [r.name, r.lids.size(), r.stops.size(), Sewers.z1(r) - Sewers.z0(r)])
		for k in (r.lids as Array).size():
			var up := Sewers.hole(r, k)
			var l: int = play.players.spots.ladder(up, 1.0)
			if l < 0 or absf(float(play.players.spots.ladders[l].y) - float(r.y)) > 0.05:
				high.append([r.name, k, "no ladder"])
			for s: Array in r.stops:
				if absf(float(s[0]) - float(r.lids[k][0])) < 12.0:
					high.append([r.name, k, "under a crossing"])
	check(high.is_empty(), "a ladder under each, none on a crossing %s" % [high.slice(0, 4)])
	# The ground makes room: look down from inside at every tenth meter near one of them.
	await _above(2)
	var bad: Array = []
	for i in range(-6, 7):
		for x: float in [-1.4, 0.0, 1.4]:
			var p := _spot(2, i * 8.0)
			var from: Vector3 = Vector3(float(one.x) + x, float(one.y) + 1.0, p.z)
			for way: Vector3 in [Vector3.UP * 1.6, Vector3.DOWN * 1.7]:
				var hit: Dictionary = me._ray(from, from + way)
				var want := float(one.y) + (Sewers.HIGH if way.y > 0.0 else (0.0 if x != 0.0 else -Sewers.LOW))
				if hit.is_empty() or absf((hit.position as Vector3).y - want) > 0.06:
					bad.append([i, x, way.y, null if hit.is_empty() else hit.position.y - float(one.y)])
	check(bad.is_empty(), "floor and roof are where they belong, no earth in it %s" % [bad.slice(0, 4)])


## The same at three places of every drain of the city, and nobody swims in one: the tide stays out.
func _city() -> void:
	var bad: Array = []
	for r: Dictionary in sewers.list:
		one = r
		for k: int in [0, (r.lids as Array).size() / 2, (r.lids as Array).size() - 1]:
			await _above(k)
			# From one end of the city to the other: until the street there has loaded, a body stays where it was put.
			await _until(func() -> bool: return me.at().y < float(r.street) + 0.25, 12.0)
			if absf(me.at().y - float(r.street)) > 0.25:
				bad.append([r.name, k, "street", me.at().y - float(r.street)])
			for i in range(-4, 5):
				for x: float in [-1.4, 0.0, 1.4]:
					var from := Vector3(float(r.x) + x, float(r.y) + 1.0, float(r.lids[k][0]) + i * 6.0)
					for way: Vector3 in [Vector3.UP * 1.6, Vector3.DOWN * 1.7]:
						var hit: Dictionary = me._ray(from, from + way)
						var want := float(r.y) + (Sewers.HIGH if way.y > 0.0 else (0.0 if x != 0.0 else -Sewers.LOW))
						if hit.is_empty() or absf((hit.position as Vector3).y - want) > 0.06:
							bad.append([r.name, k, i, x, way.y])
			me.put(_spot(k, 1.0))
			await _wait(0.5)
			if me.mode != Body.Mode.GROUND or absf(me.at().y - float(r.y)) > 0.12:
				bad.append([r.name, k, "stands", me.mode, me.at().y - float(r.y)])
	check(bad.is_empty(), "%d drains under the city, all of them clear %s" % [sewers.list.size(), bad.slice(0, 6)])


func _down() -> void:
	await _above(2)
	check(me.at().y > float(one.street) - 0.2, "the cover holds whoever stands on it: %.2f" % (me.at().y - float(one.street)))
	check(me.prompt() == "CLIMB", "asked: %s" % me.prompt())
	await _press(Cmd.B.USE)
	await _until(func() -> bool: return me.mode == Body.Mode.LADDER, 1.5)
	check(me.mode == Body.Mode.LADDER, "onto the ladder")
	await _wait(0.4)
	if play.below != null:
		var c: Dictionary = play.below._covers.get(Vector2i(0, 2), {})
		check(not c.is_empty() and float(c.open) > 0.5, "the cover lies beside its hole")
	cmd.move = Vector2(0, -1)
	await _until(func() -> bool: return me.mode != Body.Mode.LADDER, 6.0)
	cmd.move = Vector2.ZERO
	await _wait(0.5)
	check(me.mode == Body.Mode.GROUND and absf(me.at().y - float(one.y)) < 0.12, "down: %.2f over the walkway, %s" % [me.at().y - float(one.y), Body.Mode.keys()[me.mode]])
	check(sewers.at(me.at()) == 0, "in the drain")
	if play.below != null:
		await _wait(0.6)
		check(play.below.under == 1.0 and play.below._shown.size() >= 2, "dark, and there is something to see: %d pieces" % play.below._shown.size())
		check(play.below._covers.size() > 0 and float((play.below._covers.get(Vector2i(0, 2), {"open": 0.0}) as Dictionary).open) == 0.0, "it is shut again")


## From one manhole to the next, under a crossing, on foot. A few steps of it through the water.
func _walk_it() -> void:
	me.put(_spot(2, 0.0))
	await _until(func() -> bool: return Streamer.running(), 14.0)
	await _wait(0.5)
	cmd.buttons = Cmd.B.SPRINT
	var to := _spot(3, 0.0)
	var cross := float(one.stops[3][0])
	var lane := float(one.x) + float(one.lids[2][1]) * 1.1
	var s := await _go_to(Vector3(lane, 0, cross), 40.0)
	check(s > 0.0 and absf(me.at().y - float(one.y)) < 0.15, "to the chamber under %s in %.1f s" % [one.stops[3][1], s])
	s = await _go_to(Vector3(float(one.x) - signf(lane - float(one.x)) * 1.1, 0, cross + 3.5), 6.0)
	check(s > 0.0, "over the channel to the other side: %.1f s" % s)
	s = await _go_to(Vector3(to.x, 0, to.z - 2.0), 40.0)
	cmd.buttons = 0
	check(s > 0.0 and me.at().distance_to(to) < 3.0, "to the next ladder: %.1f s" % s)
	note("%.0f m under the street" % absf(float(one.lids[3][0]) - float(one.lids[2][0])))


## Up again: walking into the wall under the arrow is enough.
func _out() -> void:
	me.put(_spot(3, 0.0))
	await _wait(0.6)
	await _press(Cmd.B.USE)
	await _until(func() -> bool: return me.mode == Body.Mode.LADDER, 1.5)
	cmd.move = Vector2(0, 1)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND and me.way_t >= 1.0 and me.at().y > float(one.street) - 0.3, 8.0)
	cmd.move = Vector2.ZERO
	await _wait(0.6)
	check(absf(me.at().y - float(one.street)) < 0.2 and me.mode == Body.Mode.GROUND, "out in the street: %.2f, %s" % [me.at().y - float(one.street), Body.Mode.keys()[me.mode]])
	check(sewers.at(me.at()) < 0, "and not in the drain any more")
	# Walking over one doesn't take anybody down.
	me.put(_spot(3, 4.0, Sewers.DEEP + 0.2))
	await _wait(0.4)
	await _go_to(_spot(3, -4.0), 8.0)
	check(me.at().y > float(one.street) - 0.3, "one walks over it like over any street")


## Nobody up there sees through the street, no camera either.
func _hide() -> void:
	me.put(_spot(2, 3.0))
	await _wait(0.4)
	var over := _spot(2, 3.0, Sewers.DEEP + 1.6)
	var hit: Dictionary = me._ray(over, me.at() + Vector3.UP * 1.4)
	check(not hit.is_empty() and (hit.position as Vector3).y > float(one.y) + Sewers.HIGH, "the street is in the way")
	var far: Dictionary = me._ray(me.at() + Vector3.UP * 1.5, me.at() + Vector3(0, 1.5, -18.0))
	check(far.is_empty(), "down here one sees along it")


func _brick() -> void:
	var found := 0
	for k in (one.lids as Array).size():
		me.put(_spot(k, 0.0))
		await _until(func() -> bool: return play.stashes.spots.values().any(func(s: Object) -> bool: return String(s.key).begins_with("d_") and s.at.distance_to(me.at()) < 25.0), 1.5)
		for s: Object in play.stashes.spots.values():
			if not String(s.key).begins_with("d_") or s.at.distance_to(me.at()) > 25.0:
				continue
			found += 1
			check(absf(s.at.y - float(one.y) - 0.75) < 0.1 and absf(absf(s.at.x - float(one.x)) - Sewers.HALF) < 0.05, "a loose brick in the wall, %.2f m up" % (s.at.y - float(one.y)))
			me.put(Vector3(s.at.x + s.out.x * 0.6, float(one.y) + 0.05, s.at.z))
			cmd.stance = Body.Stance.CROUCH
			await _wait(0.6)
			check(play.stashes.near(me) != 0, "within reach: %s" % me.prompt())
			cmd.stance = Body.Stance.STAND
			await _wait(0.4)
			return
	check(found > 0, "no loose brick in the whole drain")


func _rain() -> void:
	Sewers.hold = 0.0
	var dry := Sewers.depth()
	Sewers.hold = 1.0
	check(dry < 0.1 and Sewers.depth() > Sewers.LOW, "from %.2f to %.2f m of water" % [dry, Sewers.depth()])
	me.put(Vector3(float(one.x), float(one.y) + 0.1, float(one.lids[2][0])))
	await _wait(0.6)
	check(me.mode == Body.Mode.GROUND, "one still stands in it")
	Sewers.hold = NAN


## A friend goes down the same hole and along; both agree on where they are.
func _guest_sees() -> void:
	await _above(2)
	check(Game.host() == OK, "the district can be hosted")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/sewers_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 30.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	b.put(me.at() + Vector3(0.0, 0.1, 0.2))
	var down := [false]
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 60_000:
		down[0] = down[0] or sewers.at(b.at()) == 0 and b.mode == Body.Mode.GROUND
		await _wait(0.2)
	await _wait(0.5)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(down[0] and bool(x.down), "a friend climbs down, for both")
	check(Vector3(x.at[0], x.at[1], x.at[2]).distance_to(b.at()) < 1.0 and float(x.went) > 8.0, "and walks along: %.1f m, %.2f m apart" % [x.went, Vector3(x.at[0], x.at[1], x.at[2]).distance_to(b.at())])


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var hole := Sewers.hole(one, 2)
	await _until(func() -> bool: return me.at().distance_to(hole) < 2.5 and Streamer.running(), 30.0)
	await _wait(1.0)
	await _press(Cmd.B.USE)
	await _until(func() -> bool: return me.mode == Body.Mode.LADDER, 3.0)
	cmd.move = Vector2(0, -1)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND and me.at().y < float(one.y) + 0.3, 8.0)
	cmd.move = Vector2.ZERO
	var x := {"down": sewers.at(me.at()) == 0}
	var from := me.at()
	await _go_to(_spot(2, -12.0), 12.0)
	await _wait(1.5)
	x.went = from.distance_to(me.at())
	x.at = [me.at().x, me.at().y, me.at().z]
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
