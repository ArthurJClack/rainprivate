extends "res://tools/tests/test_base.gd"
## Towing between two players in the district, two processes, 150 ms apart with 2% loss. The guest finds a truck with a
## loaded trailer behind it, drives it up the street and takes the trailer off by hand. The host sees all three stay
## together the whole way, and has them again afterwards.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Models := preload("res://src/vehicles/models.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const OUT := "user://tests/towing_net.json"
const AT := Vector3(49.6, 13.4, 118.0)

var raw := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var cmd := Cmd.new()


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
	for r: Cars.Row in cars.rows.values():
		if absf(r.at.x - AT.x) < 5.0 and absf(r.at.z - AT.z) < 200.0:
			cars.remove(r.id)
	var truck := cars.add("timberline", 2, AT, 0.0)
	var ball := Pull.hook(Models.row("timberline").shape, 1.0)
	var bed := cars.add("dovetail", 0, AT + Vector3(0, 0, ball.z + 4.35), 0.0)
	var sick := cars.add("plover", 1, AT + Vector3(0, 0, ball.z + 4.35 + 7.0), 0.0)
	var l := Towing.Link.new()
	l.kind = Towing.BALL
	l.by = truck.id
	l.what = bed.id
	cars.towing.link(l)
	l = Towing.Link.new()
	l.what = sick.id
	cars.towing._load(l, bed, sick)
	l.t = 1.0
	cars.towing.link(l)
	# Two things out of the street in its bed.
	var tied: Array = []
	for i in play.props.spares:
		if tied.size() < 2 and play.props.row_of(i).has("carry") and play.props.ties.tie(i, truck.id):
			tied.append(i)
	check(tied.size() == 2, "two things tied down")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/towing_net_test.tscn", "--", "guest", str(truck.id), str(bed.id), str(sick.id)])
	await _until(func() -> bool: return play.players.bodies.has(2), 20.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if not play.players.bodies.has(2):
		OS.kill(pid)
		done("TOWING NET")
		return
	var b: Body = play.players.bodies[2]
	await get_tree().create_timer(1.0).timeout
	b.put(AT + Vector3(-1.5, 0.1, 0.2))
	var worst := 0.0
	var off := 0.0
	var top := 0.0
	var both := false
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 80_000:
		await get_tree().physics_frame
		if truck.far and bed.far and truck.car != null and bed.car != null and bed.pulled != null:
			both = true
			top = maxf(top, bed.vel.length())
			worst = maxf(worst, (truck.car.transform * ball).distance_to(bed.car.transform * (bed.car as Trailer).cup()))
			if sick.car != null:
				off = maxf(off, sick.car.position.distance_to(bed.car.transform * (sick.pulled as Towing.Link).seat.origin))
	check(both, "the guest works out the trailer too")
	check(top > 5.0, "it moved, %.1f m/s" % top)
	check(worst < 0.8, "the trailer never leaves the truck here (%.2f m at worst)" % worst)
	check(off < 0.05, "nor the car the trailer (%.3f m)" % off)
	check(cars.refused == 0, "nothing the driver said was refused (%d)" % cars.refused)
	note("%.2f m between ball and cup at worst, as the host sees it" % worst)
	await get_tree().create_timer(1.0).timeout
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	check(d is Dictionary, "the guest reports back")
	if d is Dictionary:
		check(bool(d.knew), "the guest knew what hangs on what")
		check(float(d.far) > 25.0, "the guest drove %.0f m, up to %.1f m/s" % [float(d.far), float(d.top)])
		check(float(d.gap) < 0.12, "on the guest's own machine it sits on the ball (%.3f m)" % float(d.gap))
		check(String(d.said).begins_with("UNHITCH"), "what the guest can do at the drawbar (%s)" % String(d.said))
		check(bool(d.off), "and the guest sees it come off")
		check(int(d.tied) == 2 and float(d.along) < 0.01, "what is in the bed is in the bed for the guest too (%d, %.3f m)" % [int(d.tied), float(d.along)])
		check(play.props.ties.on.size() == 1 and int(d.get("holds", 0)) in [tied[0] + 1, tied[1] + 1], "the guest took one of them out (%s, %d in there, holds %d)" % [String(d.took), play.props.ties.on.size(), int(d.get("holds", 0))])
	check(bed.pulled == null and truck.tows == 0, "the trailer is off")
	check(sick.pulled != null and bed.decked == sick.id, "with the car still on it")
	check(not bed.far and not truck.far, "and all of it is the host's again")
	OS.kill(pid)
	Game.to_menu()
	await get_tree().process_frame
	done("TOWING NET")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	var ids := Array(OS.get_cmdline_user_args().slice(1)).map(func(s: String) -> int: return int(s))
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	var play := get_tree().current_scene
	var cars: Cars = play.cars
	var me: Body = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	await _until(func() -> bool: return me.at().distance_to(AT) < 4.0 and Streamer.running() and play.players._stands(me) and Net.clock.synced and cars.rows.has(ids[0]) and cars.rows.has(ids[1]) and cars.rows.has(ids[2]), 25.0)
	await get_tree().create_timer(1.5).timeout
	var out := {"knew": false, "far": 0.0, "top": 0.0, "gap": 9.0, "said": "", "off": false}
	out.merge({"tied": 0, "along": 9.0, "took": ""})
	var ties = play.props.ties
	var truck: Cars.Row = cars.rows.get(ids[0])
	var bed: Cars.Row = cars.rows.get(ids[1])
	var sick: Cars.Row = cars.rows.get(ids[2])
	if truck != null and bed != null and sick != null:
		out.knew = bed.pulled != null and sick.pulled != null and truck.tows == bed.id
		await _press(Cmd.B.ENTER, 0.15)
		await _until(func() -> bool: return cars.mine() != null, 8.0)
		await get_tree().create_timer(1.0).timeout
		var from := truck.at
		var ball := Pull.hook(Models.row(truck.model).shape, 1.0)
		var t0 := Time.get_ticks_msec()
		var worst := 0.0
		while cars.mine() == truck and Time.get_ticks_msec() - t0 < 16_000:
			var t := (Time.get_ticks_msec() - t0) / 1000.0
			raw.throttle = 0.7 if t < 6.0 else 0.0
			raw.steer = 0.06 * sin(t * 2.2) if t < 6.0 else 0.0
			raw.brake = 0.7 if t > 6.0 else 0.0
			await get_tree().physics_frame
			out.top = maxf(out.top, truck.vel.length())
			if t > 1.0 and bed.car != null:
				worst = maxf(worst, (truck.car.transform * ball).distance_to(bed.car.transform * (bed.car as Trailer).cup()))
			if t > 8.0 and truck.vel.length() < 0.15:
				break
		out.gap = worst
		out.far = truck.at.distance_to(from)
		out.tied = ties.on.size()
		out.along = 0.0
		for i: int in ties.on:
			out.along = maxf(out.along, play.props.place(i).origin.distance_to(truck.xf() * (ties.on[i][1] as Transform3D).origin))
		await _press(Cmd.B.ENTER, 0.15)
		await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 6.0)
		raw.brake = 0.0
		await get_tree().create_timer(1.5).timeout
		# Walks back to the drawbar.
		var cup := func() -> Vector3: return bed.xf() * Trailer.cup_of(Models.row(bed.model)) + truck.xf().basis.x * -0.75
		var until := Time.get_ticks_msec() + 9000
		while Time.get_ticks_msec() < until:
			var goal: Vector3 = cup.call()
			var side := truck.xf().affine_inverse() * me.at()
			if side.x > -1.5 and side.z < 2.3:
				goal = truck.xf() * Vector3(-1.7, 0, 1.0)
			elif side.z < 2.3:
				goal = truck.xf() * Vector3(-1.7, 0, 2.9)
			var to := (goal - me.at()) * Vector3(1, 0, 1)
			if to.length() < 0.35 and side.z >= 2.3:
				break
			cmd.yaw = atan2(-to.x, -to.z)
			cmd.move = Vector2(0, 0.6)
			await get_tree().physics_frame
		cmd.move = Vector2.ZERO
		await get_tree().create_timer(0.5).timeout
		out.said = String((play.life.offer(me) as Dictionary).get("text", "nothing at %s, the cup %s" % [me.at(), cup.call()]))
		await _press(Cmd.B.USE, 1.6)
		await _until(func() -> bool: return bed.pulled == null, 4.0)
		out.off = bed.pulled == null and truck.tows == 0
		# A step away from the drawbar: what is in the bed.
		var by := Time.get_ticks_msec() + 5000
		var left := -truck.xf().basis.x
		while Time.get_ticks_msec() < by and not me.prompt().begins_with("TAKE OUT"):
			cmd.yaw = atan2(-left.x, -left.z)
			cmd.move = Vector2(0, 0.3)
			await get_tree().physics_frame
		cmd.move = Vector2.ZERO
		await get_tree().create_timer(0.4).timeout
		out.took = me.prompt()
		await _press(Cmd.B.USE, 0.15)
		await _until(func() -> bool: return me.holds != 0 and ties.on.size() == 1, 4.0)
		out.holds = me.holds
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(20.0).timeout
	get_tree().quit()


func _press(b: int, s: float) -> void:
	cmd.buttons = b
	await get_tree().create_timer(s).timeout
	cmd.buttons = 0


func _scene() -> String:
	return get_tree().current_scene.name if get_tree().current_scene != null else ""


func _until(what: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
