extends "res://tools/tests/test_base.gd"
## Cars between two players, in two processes, 150 ms apart with 2% loss. The guest gets into a car, drives it up the
## street on its own word and gets out; the host, far away, sees it drive the same line. Then the host's own car takes the
## guest along as a passenger.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const OUT := "user://tests/car_net.json"
const AT := Vector3(49.6, 13.4, 118.0)

var raw := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var cmd := Cmd.new()
var log_: Array = []                   # [unix time, x, y, z, how close to another car] of the car, as this machine shows it


func _ready() -> void:
	(_host if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


func _host() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	var cars: Cars = play.cars
	check(Game.host() == OK, "the district can be hosted")
	var me: Body = play.players.mine()
	me.put(Vector3(-226, 3.9, 450))
	# Nothing else in the way up the street.
	for r: Cars.Row in cars.rows.values():
		if absf(r.at.x - AT.x) < 3.0 and absf(r.at.z - AT.z) < 200.0:
			cars.remove(r.id)
	var car := cars.add("overlook", 2, AT, 0.0)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/car_net_test.tscn", "--", "guest", str(car.id)])
	await _until(func() -> bool: return play.players.bodies.has(2), 20.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if not play.players.bodies.has(2):
		OS.kill(pid)
		done("CAR NET")
		return
	var b: Body = play.players.bodies[2]
	await get_tree().create_timer(1.0).timeout
	b.put(AT + Vector3(-1.5, 0.1, 0.2))
	var rode := false
	var low := INF
	var t0 := Time.get_ticks_msec()
	var said := 0
	var was := cars.shares
	var drove := 0.0
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().physics_frame
		rode = rode or int(car.riders.get(0, 0)) == 2
		low = minf(low, car.at.y)
		if car.vel.length() > 1.0:
			drove += 1.0 / 60.0
			said += cars.shares - was
		was = cars.shares
		if car.far and car.car != null:
			_note_down(car, play.world)
	var kbit := said * (26 + Cars.LOOK + 1) * 8.0 / 1000.0 / maxf(drove, 0.1)
	check(kbit < 4.5, "%.1f kbit/s down for a car on the move (%.1f a second)" % [kbit, said / maxf(drove, 0.1)])
	note("%.1f kbit/s down for a car on the move" % kbit)
	check(rode, "the host has the guest at the wheel")
	check(low > AT.y - 12.0, "the car never fell through a world the host doesn't look at")
	check(cars.refused == 0, "nothing the driver said was refused")
	await get_tree().create_timer(0.5).timeout
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if d is Dictionary:
		_compare(d, car, b)
	else:
		check(false, "the guest reports back")
	await _passenger(play, cars, b)
	OS.kill(pid)
	Game.to_menu()
	await get_tree().process_frame
	done("CAR NET")


## The line the host saw against the line the guest drove, at the one delay that fits best.
func _compare(d: Dictionary, car: Cars.Row, b: Body) -> void:
	var there: Array = d.log
	if String(d.how) != "":
		note("the guest never got in: " + String(d.how))
	check(float(d.far) > 60.0, "the guest drove %.0f m, up to %.1f m/s" % [float(d.far), float(d.top)])
	check(log_.size() > 100, "the host watched (%d looks)" % log_.size())
	if there.size() < 10 or log_.size() < 10:
		return
	# Two things apart: is it on the line, and how late. That is one moment on an open road (players.view_tick) and another,
	# about now, beside other cars, where a crash has to be where the driver sees it (Row.close). Each has to be steady.
	var off := 0.0
	var soonest := [INF, INF]
	var latest := [-INF, -INF]
	var seen := [0, 0]
	for k in range(0, log_.size(), 3):
		var h: Array = log_[k]
		if float(h[0]) < float(there[0][0]):
			continue                   # still settling where it was put; the guest hadn't begun writing its line down
		var p := Vector3(h[1], h[2], h[3])
		var near := INF
		var when := 0.0
		for j in there.size() - 1:
			var a := Vector3(there[j][1], there[j][2], there[j][3])
			var b2 := Vector3(there[j + 1][1], there[j + 1][2], there[j + 1][3])
			var on := Geometry3D.get_closest_point_to_segment(p, a, b2)
			if on.distance_to(p) < near:
				near = on.distance_to(p)
				when = lerpf(there[j][0], there[j + 1][0], a.distance_to(on) / maxf(a.distance_to(b2), 0.0001))
				if a.distance_to(b2) < 0.1:
					when = -1.0          # under 6 m/s "when" means nothing
		off = maxf(off, near)
		var near_by := float(h[4])
		if when > 0.0 and (near_by == 0.0 or near_by == 1.0):
			var m := int(near_by)
			var by := float(h[0]) - when
			soonest[m] = minf(soonest[m], by)
			latest[m] = maxf(latest[m], by)
			seen[m] += 1
	note("%.2f m off the line at worst" % off)
	check(off < 0.25, "the host sees it on the same line (%.2f m off at worst)" % off)
	check(seen[0] + seen[1] > 40, "enough looks at speed to tell (%d open road, %d beside others)" % seen)
	for m in 2:
		if seen[m] < 5:
			continue
		var a: float = soonest[m]
		var z: float = latest[m]
		var where: String = ["on an open road", "beside other cars"][m]
		note("%s: %.0f to %.0f ms late, %d looks" % [where, a * 1000.0, z * 1000.0, seen[m]])
		# Bumps make a car surge a little: 100 ms were enough before the streets had any.
		check(z < [0.25, 0.12][m] and z - a < 0.14, "a steady moment later %s (%.0f to %.0f ms)" % [where, a * 1000.0, z * 1000.0])
	var last := Vector3(d.x, d.y, d.z)
	check(car.at.distance_to(last) < 0.6, "where the car was left is where it stands (%.2f m)" % car.at.distance_to(last))
	check(not car.far and int(car.riders.get(0, 0)) == 0, "and it's the host's again")
	check(b.mode == Body.Mode.GROUND and b.at().distance_to(car.at) < 3.5, "the guest stands beside it (%s, %.1f m)" % [Body.Mode.keys()[b.mode], b.at().distance_to(car.at)])
	check(float(car.kept.get("fuel", -1.0)) > 0.0, "with what is left in the tank")
	check(float(d.kbits) < 24.0, "%.1f kbit/s up while driving" % float(d.kbits))


## The host drives, the guest rides along.
func _passenger(play: Node, cars: Cars, b: Body) -> void:
	var me: Body = play.players.mine()
	var car := cars.add("overlook", 1, AT + Vector3(0, 0, 40), 0.0)
	me.put(car.at + Vector3(-1.5, 0.1, 0.2))
	await get_tree().create_timer(1.5).timeout
	cmd.buttons = Cmd.B.ENTER
	await get_tree().create_timer(0.15).timeout
	cmd.buttons = 0
	b.put(car.at + Vector3(1.5, 0.1, 0.2))
	await _until(func() -> bool: return int(car.riders.get(1, 0)) == 2 and cars.mine() == car, 12.0)
	check(cars.mine() == car, "the host is at the wheel")
	check(int(car.riders.get(1, 0)) == 2, "the guest is in the seat beside")
	if cars.mine() != car:
		return
	await get_tree().create_timer(1.5).timeout
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	raw.throttle = 0.6
	var from := car.at
	await get_tree().create_timer(3.0).timeout
	check(car.at.distance_to(from) > 10.0, "off they go (%.0f m)" % car.at.distance_to(from))
	check(b.mode == Body.Mode.RIDE and b.at().distance_to(car.at) < 2.5, "and the guest comes along (%.1f m)" % b.at().distance_to(car.at))


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	var id := int(OS.get_cmdline_user_args()[1])
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	var play := get_tree().current_scene
	var cars: Cars = play.cars
	var me: Body = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	await _until(func() -> bool: return me.at().distance_to(AT) < 4.0 and Streamer.running() and play.players._stands(me) and Net.clock.synced and cars.rows.has(id), 25.0)
	await get_tree().create_timer(1.0).timeout
	var door := cars.door_near(me.at())
	await _press_enter()
	await _until(func() -> bool: return cars.mine() != null, 8.0)
	var out := {"how": "" if cars.mine() != null else "door %s, at %s, %s, ride %d, way %.2f, car %s" % [door, me.at(), Body.Mode.keys()[me.mode], me.ride, me.way_t, cars.rows[id].riders if cars.rows.has(id) else "gone"], "far": 0.0, "top": 0.0, "log": [], "x": 0.0, "y": 0.0, "z": 0.0, "kbits": 0.0}
	var r := cars.mine()
	if r != null:
		await get_tree().create_timer(1.0).timeout
		var from := r.at
		var sent := 0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 14_000:
			var t := (Time.get_ticks_msec() - t0) / 1000.0
			raw.throttle = 0.7 if t < 5.5 else 0.0
			raw.steer = 0.12 * sin(t * 2.2) if t < 6.0 else 0.0
			raw.brake = 0.7 if t > 6.0 and r.vel.length() > 0.3 else 0.0
			await get_tree().physics_frame
			sent += Cars.PACKET if Engine.get_physics_frames() % 2 == 0 else 0
			_note_down(r, play.world)
			out.top = maxf(out.top, r.vel.length())
			if t > 8.0 and r.vel.length() < 0.2:
				break
		out.kbits = sent * 8.0 / 1000.0 / ((Time.get_ticks_msec() - t0) / 1000.0)
		out.far = r.at.distance_to(from)
		raw.brake = 0.0
		await _press_enter()
		await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 6.0)
		await get_tree().create_timer(1.0).timeout
		out.merge({"x": r.at.x, "y": r.at.y, "z": r.at.z}, true)
	out.log = log_
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", true, true))   # full precision: the times need it
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	# Along for the ride: into whatever passenger seat we are put beside.
	await _until(func() -> bool:
		var o := cars.door_near(me.at())
		return me.mode == Body.Mode.GROUND and not o.is_empty() and int(o.id) != id, 20.0)
	await get_tree().create_timer(0.5).timeout
	await _press_enter()
	await get_tree().create_timer(30.0).timeout
	get_tree().quit()


func _press_enter() -> void:
	cmd.buttons = Cmd.B.ENTER
	await get_tree().create_timer(0.15).timeout
	cmd.buttons = 0


func _note_down(r: Cars.Row, world: Node) -> void:
	var p: Array = Array(world.call(&"to_world", r.car.position))
	log_.append([Time.get_unix_time_from_system(), p[0], p[1], p[2], r.close])


func _scene() -> String:
	var s := get_tree().current_scene
	return String(s.name) if s != null else ""


func _until(what: Callable, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await get_tree().process_frame
