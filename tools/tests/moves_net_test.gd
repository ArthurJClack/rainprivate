extends "res://tools/tests/test_base.gd"
## Two processes, 150 ms and 2% loss, on the real waterfront. The guest kicks a gate in, climbs a fence, hangs from a wall
## and goes along it, squeezes through a gap, pulls a driver out of a car and drives off in it. The host sees all of it
## and both end up agreeing.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Strays := preload("res://src/pop/strays.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const OUT := "user://tests/moves.json"
const LOT := Vector3(-11.6, 9.2, 0)   # in an alley by a locked gate; z from the map
const PLACE := Vector3(-200, 3.9, 20) # open quay for the rest
const M := Body.Mode

var cmd := Cmd.new()
var play: Node


func _ready() -> void:
	(_host if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


## The same few boxes on both machines: a 2.9 m wall and two blocks 0.46 m apart.
func _course() -> void:
	for b: Array in [[Vector3(0, 1.45, -6), Vector3(6, 2.9, 3)], [Vector3(-10.0 - 0.23 - 1.5, 1.5, -6), Vector3(3, 3, 3)], [Vector3(-10.0 + 0.23 + 1.5, 1.5, -6), Vector3(3, 3, 3)]]:
		var s := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = b[1]
		c.shape = shape
		s.add_child(c)
		var at: Vector3 = PLACE + (b[0] as Vector3) + Vector3.DOWN * 0.16
		s.position = play.world.from_world(at.x, at.y, at.z)
		play.world.add_child(s)


## The locked gate onto that alley nearest to the middle.
func _gate() -> int:
	var best := -1
	for i: int in play.doors.list.size():
		var d = play.doors.list[i]
		if absf(d.at.x + 13.55) < 0.1 and play.doors.locked(i) and (best < 0 or absf(d.at.z) < absf(play.doors.list[best].at.z)):
			best = i
	return best


func _host() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.doors.clear()           # the last run kicked one in
	Game.state.left.clear()            # and left its driver lying there
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return Cmd.new()
	_course()
	check(Game.host() == OK, "the district can be hosted")
	var g := _gate()
	check(g >= 0, "there is a locked gate")
	var gate: Vector3 = play.doors.handle(g)
	(play.players.mine() as Body).put(PLACE + Vector3(3, 0.1, 6))
	for old: Cars.Row in play.cars.rows.values():
		if old.at.distance_to(PLACE) < 60.0:
			play.cars.remove(old.id)       # the last run's getaway car
	var r: Cars.Row = play.cars.add("overlook", 1, PLACE + Vector3(-5, 0.4, 6), 0.0)
	r.npc = true
	var driver := r.id
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/moves_net_test.tscn", "--", "guest"])
	await _until(func() -> bool: return play.players.bodies.has(2), 20.0)
	if not play.players.bodies.has(2):
		check(false, "the guest has a body here")
		OS.kill(pid)
		done("MOVES NET")
		return
	var b: Body = play.players.bodies[2]
	b.put(Vector3(LOT.x, LOT.y, gate.z - 0.4))
	var seen: Dictionary = {}
	var thin := false
	var tug := false
	var burst := false
	var fence := false
	var moved := false
	var ran := 0.0
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 75_000:
		await get_tree().physics_frame
		seen[b.mode] = true
		thin = thin or b.thin
		tug = tug or b.mode == M.RIDE and b.way_t < 0.0
		burst = burst or not play.doors.locked(g)
		if not fence and b.at().x < -14.3 and b.at().x > -40.0:
			fence = seen.has(M.CLIMB)
		if burst and fence and not moved:
			moved = true
			await get_tree().create_timer(0.5).timeout
			b.put(PLACE + Vector3(0.0, 0.05, 1.5))
		for s: Strays.Stray in play.strays.list:
			ran = maxf(ran, s.body.at().distance_to(PLACE + Vector3(-5, 0, 6)))
	check(burst, "the gate gave on the host")
	check(fence, "and the guest got over the fence")
	check(seen.has(M.HANG), "the host sees it hang")
	check(thin, "and squeeze through the gap")
	check(tug, "and pull at the driver")
	check(not r.npc and int(r.riders.get(0, 0)) in [0, 2] and r.fastest >= 0.0, "who isn't at the wheel any more")
	check(play.strays.list.size() == 1 and Strays.car_of(play.strays.list[0].id) == driver, "but in the street")
	await _until(func() -> bool:
		for s: Strays.Stray in play.strays.list:
			ran = maxf(ran, s.body.at().distance_to(PLACE + Vector3(-5, 0, 6)))
		return ran > 15.0, 8.0)
	check(ran > 15.0, "and runs (%.0f m)" % ran)
	if not play.strays.list.is_empty():
		var s: Strays.Stray = play.strays.list[0]
		play.combat._land(Players.id_of(1), s.id, 0, s.body.at() + Vector3.UP * 1.6, 500.0, true, false)
		await get_tree().create_timer(play.combat.DOWN_FOR + 1.5).timeout
		check(s.body.mode == M.DOWN and play.strays.list.has(s), "shot, they stay down")
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if x is Dictionary:
		note("guest: %s" % JSON.stringify(x))
		check(String(x.fail) == "", "the guest did it all (%s)" % x.fail)
		check(int(x.strays) == 1, "the guest sees the driver too")
		check(bool(x.open), "and the gate open")
		check(float(x.worst) < 0.5 and int(x.corrections) < 14, "without being put right much (%d times, %.2f m at worst)" % [int(x.corrections), float(x.worst)])
		check(float(x.drove) > 8.0 and r.at.distance_to(Vector3(x.x, x.y, x.z)) < 3.0, "drives off, and both know where to (%.0f m, %.2f m apart)" % [float(x.drove), r.at.distance_to(Vector3(x.x, x.y, x.z))])
	else:
		check(false, "the guest reports back")
	OS.kill(pid)
	Game.to_menu()
	await get_tree().process_frame
	done("MOVES NET")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	play = get_tree().current_scene
	_course()
	var players: Players = play.players
	var me := players.mine()
	players.read_input = func() -> Cmd: return cmd
	var raw := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	play.cars.read_drive = func(_c: Object) -> Dictionary: return raw
	var out := {"fail": "", "x": 0.0, "y": 0.0, "z": 0.0, "drove": 0.0, "strays": 0, "open": false, "corrections": 0, "worst": 0.0}
	await _until(func() -> bool: return absf(me.at().x - LOT.x) < 1.0 and Streamer.running() and players._stands(me) and Net.clock.synced, 25.0)
	await get_tree().create_timer(1.0).timeout
	players.corrections = 0
	players.worst = 0.0
	var g := _gate()
	cmd.yaw = PI * 0.5                 # west, at the gate
	cmd.move = Vector2(0, 1)
	await _wait(0.6)
	cmd.move = Vector2.ZERO
	for i in 3:
		if play.doors.locked(g):
			await _press(Cmd.B.USE)
			await _wait(1.2)
	out.open = not play.doors.locked(g)
	if not out.open:
		out.fail += "gate (%s, %s) " % [me.at(), me.prompt()]
	# Beside it, over the boards.
	cmd.yaw = PI
	cmd.move = Vector2(0, 1)
	await _wait(0.45)
	cmd.yaw = PI * 0.5
	await _wait(0.4)
	await _press(Cmd.B.JUMP)
	await _wait(1.4)
	cmd.move = Vector2.ZERO
	if me.at().x > -14.0:
		out.fail += "fence (%s) " % me.at()
	await _until(func() -> bool: return me.at().distance_to(PLACE) < 5.0 and players._stands(me), 15.0)
	await _wait(1.2)
	players.worst = 0.0                # being moved there isn't a mistake
	cmd.yaw = 0.0
	cmd.move = Vector2(0, 1)
	await _wait(1.2)
	await _press(Cmd.B.JUMP)
	await _wait(0.3)
	cmd.move = Vector2.ZERO
	await _wait(0.6)
	if me.mode != M.HANG:
		out.fail += "hang (%s, %s) " % [M.keys()[me.mode], me.at()]
	cmd.move = Vector2(-1, 0)
	await _wait(1.5)
	cmd.move = Vector2.ZERO
	await _press(Cmd.B.JUMP)
	await _wait(1.2)
	if absf(me.at().y - PLACE.y - 2.74) > 0.2:
		out.fail += "up (%s, %s) " % [M.keys()[me.mode], me.at()]
	# Down on the near side and into the gap from there.
	await _walk(me, PLACE + Vector3(-1.5, 0, 0))
	await _walk(me, PLACE + Vector3(-10, 0, -3))
	await _walk(me, PLACE + Vector3(-10, 0, -9), 8.0)
	if me.at().z > PLACE.z - 7.8:
		out.fail += "gap (%s) " % me.at()
	await _walk(me, PLACE + Vector3(-14.5, 0, -8))
	await _walk(me, PLACE + Vector3(-14.5, 0, 6))
	await _walk(me, PLACE + Vector3(-6.7, 0, 6))
	await _wait(0.5)
	var id := int(play.cars.door_near(me.at()).get("id", 0))
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return play.cars.mine() != null, 6.0)
	if play.cars.mine() == null:
		out.fail += "car (%s at %s, %s) " % [M.keys()[me.mode], me.at(), id]
	else:
		var r: Cars.Row = play.cars.mine()
		var from := r.at
		await _wait(1.0)
		raw.throttle = 0.6
		await _wait(3.0)
		raw.throttle = 0.0
		raw.handbrake = 1.0            # the brake would back it up again
		var far := r.at.distance_to(from)
		await _until(func() -> bool: return r.vel.length() < 0.05, 14.0)      # rolling on, the host's moment is another one
		await _wait(1.0)
		if far < 5.0:
			out.fail += "slow (%.1f m, gear %s) " % [far, r.look]
		out.drove = r.at.distance_to(from)
		out.x = r.at.x
		out.y = r.at.y
		out.z = r.at.z
	for n: int in Game.people.ids():
		out.strays = int(out.strays) + int(Strays.is_one(n))
	out.corrections = players.corrections
	out.worst = players.worst
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await _wait(30.0)
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _press(b: int) -> void:
	cmd.buttons |= b
	await _wait(0.12)
	cmd.buttons &= ~b


func _walk(me: Body, to: Vector3, most: float = 5.0) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < most * 1000.0:
		var d := (to - me.at()) * Vector3(1, 0, 1)
		if d.length() < 0.25:
			break
		cmd.yaw = atan2(-d.x, -d.z)
		cmd.move = Vector2(0, 1) if d.length() > 0.8 else Vector2(0, 0.4)
		await get_tree().physics_frame
	cmd.move = Vector2.ZERO


func _scene() -> String:
	var s := get_tree().current_scene
	return String(s.name) if s != null else ""


func _until(what: Callable, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await get_tree().process_frame
