extends "res://tools/tests/test_base.gd"
## The sea (docs/systems/water.md): the same height for everyone, a tide that uncovers the beach on time, docks that go
## with it, and what swims, floats and sinks. `-- only <part ...>` runs just those: sums tide dock swim floats car guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Sea := preload("res://src/world/sea.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Docks := preload("res://src/world/docks.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/water.json"
const HOUR := 3600.0
const SPOTS: Array[Vector2] = [Vector2(-420, 60), Vector2(-700, -300), Vector2(-255, -200), Vector2(-300, 210), Vector2(-900, 500)]

var play: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.props.clear()
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	Sea.still = false
	await _wait(0.2)
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	for p: Array in [["sums", _sums], ["tide", _tide], ["dock", _dock], ["swim", _swim], ["floats", _floats], ["car", _car], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			await (p[1] as Callable).call()
	Clock.use_own_day()
	Game.to_menu()
	await get_tree().process_frame
	done("WATER")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()


func _sums() -> void:
	Sea.set_to(500.0, 30.0 * HOUR, 15.0, 235.0)
	var a := SPOTS.map(func(p: Vector2) -> float: return Sea.height(p.x, p.y))
	Sea.set_to(9000.0, 80.0 * HOUR, 3.0, 20.0)
	var b := SPOTS.map(func(p: Vector2) -> float: return Sea.height(p.x, p.y))
	Sea.set_to(500.0, 30.0 * HOUR, 15.0, 235.0)
	check(a == SPOTS.map(func(p: Vector2) -> float: return Sea.height(p.x, p.y)) and a != b, "the same clock and wind give the same sea")
	var lo := INF
	var hi := -INF
	var sum := 0.0
	for i in 4000:
		var y := Sea.height(-800.0 - i * 0.7, i * 1.3) - Sea.level
		lo = minf(lo, y)
		hi = maxf(hi, y)
		sum += y
	check(hi - lo > 0.7 and hi - lo < 2.6 and hi > -lo and absf(sum / 4000.0) < 0.05, "a blow raises %.2f m over the level and digs %.2f under it (%.3f on average)" % [hi, -lo, sum / 4000.0])
	check(Sea.shoal(-243.0, -211.0) < 0.2 and Sea.shoal(-500.0, 0.0) == 1.0, "they run out on the beach")
	# What the picture adds up from its numbers is what floats feel: the longest four, at some offset.
	var v := Sea.for_shader(-400.0, 100.0)
	var x := -520.0
	var z := 37.0
	var y := 0.0
	for i in Sea.felt:
		y += v[i].z * (exp(sin(v[i].x * (x + 400.0) + v[i].y * (z - 100.0) + v[i].w) - 1.0) - Sea.MEAN) / Sea.SPAN
	check(absf(Sea.level + y * Sea.open_at(x) - Sea.height(x, z)) < 0.002, "and the picture shows the same waves")
	var t0 := Time.get_ticks_usec()
	var s := 0.0
	for i in 50000:
		s += Sea.height(-300.0 - i * 0.01, i * 0.02)
	var us := (Time.get_ticks_usec() - t0) / 50000.0
	note("%.2f us a question (%.1f)" % [us, s / 50000.0])
	check(us < 2.0 or OS.is_debug_build() and us < 4.0, "cheap to ask")


## Two high waters a day, and the beach dry at the low one.
func _tide() -> void:
	var tops: Array[float] = []
	var lows: Array[float] = []
	var t := 0.0
	while t < 72.0:
		var y := Sea.tide(t * HOUR)
		if y > Sea.tide((t - 0.1) * HOUR) and y >= Sea.tide((t + 0.1) * HOUR):
			tops.append(t)
		if y < Sea.tide((t - 0.1) * HOUR) and y <= Sea.tide((t + 0.1) * HOUR):
			lows.append(t)
		t += 0.1
	check(tops.size() in [5, 6] and lows.size() in [5, 6], "high water at %s h" % [tops.map(func(h: float) -> float: return snappedf(h, 0.1))])
	var dry := func(h: float) -> float:       # how far down the beach one walks with dry feet
		var y := Sea.tide(h * HOUR)
		var x := -241.0
		while Sea.ground(x, -205.0) > y and x > -330.0:
			x -= 0.5
		return -241.0 - x
	var high: float = dry.call(tops[1])
	var low: float = dry.call(lows[1])
	check(high < 14.0 and low - high > 15.0, "%.0f m of beach at high water, %.0f m at low" % [high, low])
	check(Sea.tide(tops[1] * HOUR) < 2.0, "it never comes over the quay (%.2f)" % Sea.tide(tops[1] * HOUR))


## Standing on the float while the tide runs out.
func _dock() -> void:
	var docks: Docks = play.docks
	check(docks.list.size() == 3, "floating docks")
	var d := docks.list[0]
	_to_tide(1.0)
	await _put(Vector3(d.mid.x, 5.0, d.mid.z))
	await _wait(1.5)
	check(me.is_on_floor() and absf(me.at().y - d.y) < 0.12, "one stands on it (%.2f, it is at %.2f)" % [me.at().y, d.y])
	var was := me.at()
	await _shift(d)
	was = me.at()
	Clock.set_day_minutes(0.9)         # a tide in half a minute
	var worst := 0.0
	var low := INF
	var end := Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		worst = maxf(worst, absf(me.at().y - d.y))
		low = minf(low, d.y)
	Clock.use_own_day()
	check(was.y - low > 0.8, "it goes down with the water (%.1f m; the water is at %.2f, %s)" % [was.y - low, Sea.level, Clock.stamp() if Clock.has_method(&"stamp") else str(fmod(Clock.game_s, 86400.0) / HOUR)])
	check(worst < 0.2 and Vector2(me.at().x - was.x, me.at().z - was.z).length() < 0.5, "and takes us along (%.2f m off at worst)" % worst)
	# Up the gangway to the quay.
	await _walk(Vector3(-238.0, 0, d.mid.z), 0.8, 14.0)
	check(me.at().x > -239.5 and me.at().y > 3.4, "the gangway leads up to the quay (%s)" % me.at().snapped(Vector3.ONE * 0.1))


## The floating origin moves everything back in one step: that is no speed for what lies on the float.
func _shift(d: Docks.Dock) -> void:
	var box := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	box.add_child(shape)
	play.world.add_child(box)
	box.global_position = d.deck.global_position + Vector3(4.0, 0.55, 0.0)
	await _wait(1.0)
	var lies := box.global_position - d.deck.global_position
	var at0 := d.deck.global_position
	play.world.recenter(d.deck.global_position + Vector3(300.0, 0.0, 200.0), 0.0)
	await _wait(1.0)
	var off := (box.global_position - d.deck.global_position).distance_to(lies)
	check(at0.distance_to(d.deck.global_position) > 60.0 and off < 0.3, "what lies on it stays when the world shifts (%.2f m)" % off)
	box.queue_free()


func _swim() -> void:
	play.weather.values.wind = 16.0
	await _put(Vector3(-430.0, 1.0, 60.0))
	await _wait(3.0)
	check(me.mode == Body.Mode.SWIM, "in the water one swims")
	var worst := 0.0
	var lo := INF
	var hi := -INF
	for n in 240:
		play.weather.values.wind = 16.0
		await get_tree().physics_frame
		var top := Sea.height(me.at().x, me.at().z)
		worst = maxf(worst, absf(me.at().y - (top + Body.FLOAT)))
		lo = minf(lo, me.at().y)
		hi = maxf(hi, me.at().y)
	check(hi - lo > 0.12 and worst < 0.5, "the waves lift us %.2f m, and we stay on top (%.2f m off at worst)" % [hi - lo, worst])
	play.weather.values.wind = 4.0
	# Out at a ladder, whatever the tide does.
	_to_tide(-1.0)
	await _wait(0.3)
	var l: Dictionary = {}
	for k: Dictionary in play.players.spots.ladders:
		if float(k.y) < 0.0 and absf(float(k.x) + 240.72) < 0.1 and (l.is_empty() or absf(float(k.z) - 60.0) < absf(float(l.z) - 60.0)):
			l = k
	await _put(Vector3(float(l.x) - 1.6, Sea.level - 1.2, float(l.z)))
	await _wait(1.0)
	cmd.yaw = -PI * 0.5
	cmd.move = Vector2(0, 1)
	cmd.buttons = Cmd.B.USE
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND and me.at().y > 3.4, 14.0)
	cmd = Cmd.new()
	check(me.at().y > 3.4, "the ladder reaches down to low water (%.1f): up on the quay at %s" % [Sea.level, me.at().round()])


func _floats() -> void:
	var props: Node = play.props
	await _put(Vector3(-262.0, 3.9, 0.0))
	await _until(func() -> bool: return Streamer.idle(), 20.0)
	var got := {}
	for kind: String in ["crate", "barrel", "dumpster"]:
		for i in props.list.size():
			if props.list[i][0] == kind:
				got[kind] = i
				break
	check(got.size() == 3, "a crate, a drum and a dumpster")
	var n := 0
	for kind: String in got:
		props.lay(got[kind], Vector3(-262.0 - n * 3.0, 3.0, 19.0), 0.4)
		n += 1
	await _wait(0.2)
	for kind: String in got:
		if props.live.has(got[kind]):
			var l: Object = props.live[got[kind]]
			l.body.freeze = false
			l.body.sleeping = false
	await _wait(6.0)
	for kind: String in got:
		var i: int = got[kind]
		var p: Vector3 = props.place(i).origin
		var top := Sea.height(p.x, p.z)
		if kind == "dumpster":
			check(p.y < top - 2.0 or props.broken(i), "the dumpster is gone (%.1f)" % p.y)
		else:
			check(absf(p.y - top) < 0.7, "the %s floats, %.2f m from the top, %.1f m adrift" % [kind, p.y - top, p.distance_to(Vector3(-262.0, p.y, 19.0))])


## Off the end of the pier.
func _car() -> void:
	var r: Cars.Row = play.cars.add("plover", 0, Vector3(-330.0, 4.4, 0.0), PI * 0.5)
	await _put(r.xf() * Vector3(-1.45, 0.1, 0))
	await _until(func() -> bool: return Streamer.idle() and r.car != null, 20.0)
	await _wait(0.6)
	await _put(r.xf() * Vector3(-1.45, 0.1, 0))
	note("%s, car %s, %s" % [me.at(), r.at, me.prompt()])
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.2)
	cmd.buttons = 0
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t > 0.95, 5.0)
	check(me.mode == Body.Mode.RIDE, "at the wheel on Pier 42")
	if me.mode != Body.Mode.RIDE:
		return
	r.car.global_position += Vector3(-26.0, 1.0, 0.0)
	r.car.linear_velocity = Vector3(-9.0, 0.0, 0.0)
	var t0 := Time.get_ticks_msec()
	await _until(func() -> bool: return r.at.y < 1.2, 6.0)
	await _wait(4.5)
	var top := Sea.height(r.at.x, r.at.z)
	check(r.at.y > top - 0.9 and not me.drowned, "it floats at first (%.2f m from the top)" % (r.at.y - top))
	check(r.xf().basis.y.y > 0.6, "right way up")
	await _until(func() -> bool: return me.drowned, 60.0)
	check(me.drowned, "%.0f s later the roof goes under" % ((Time.get_ticks_msec() - t0) / 1000.0))
	check(not r.car.drivetrain.running, "the engine is long dead")
	await _wait(2.0)
	check(me.breath < 0.98, "and we hold our breath (%.2f)" % me.breath)
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.2)
	cmd.buttons = 0
	await _until(func() -> bool: return me.mode == Body.Mode.SWIM, 8.0)
	check(me.mode == Body.Mode.SWIM, "one can still get out")
	cmd.buttons = Cmd.B.JUMP
	await _until(func() -> bool: return me.at().y > Sea.level - 1.7, 10.0)
	cmd.buttons = 0
	check(me.at().y > Sea.level - 1.9, "and up to the air (%.1f)" % me.at().y)
	await _until(func() -> bool: return r.at.y < Sea.level - 5.0, 40.0)
	check(r.at.y < Sea.level - 3.0, "the car goes to the bottom (%.1f)" % r.at.y)
	note("cars %.2f ms, props %.2f ms a step" % [Cost.avg(&"cars"), Cost.avg(&"props")])
	await _put(Vector3(-262.0, 3.9, 0.0))
	play.tow.look()
	check(not play.cars.rows.has(r.id), "where nobody misses it")


func _guest_sees() -> void:
	Sea.still = false
	check(Game.host() == OK, "the district can be hosted")
	await _put(Vector3(-262.0, 3.9, 0.0))
	OS.set_environment("RAINSHADOW_STILL", "0")
	play.weather.values.wind = 11.0
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/water_test.tscn", "--", "joins"])
	OS.set_environment("RAINSHADOW_STILL", "1")
	var ours := {}
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().physics_frame
		if not ours.has(Clock.tick_count):
			ours[Clock.tick_count] = SPOTS.map(func(p: Vector2) -> float: return Sea.height(p.x, p.y)) + [Sea.level]
	OS.kill(pid)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	var worst := 0.0
	var seen := 0
	for t: String in x:
		if ours.has(int(t)):
			seen += 1
			for k in SPOTS.size() + 1:
				worst = maxf(worst, absf(float(x[t][k]) - float(ours[int(t)][k])))
	check(seen > 60 and worst < 0.02, "two machines, one sea: %d ticks compared, %.4f m apart at most" % [seen, worst])


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	await _wait(4.0)
	var out := {}
	while out.size() < 120:
		await get_tree().process_frame
		out[str(Clock.tick_count)] = SPOTS.map(func(p: Vector2) -> float: return Sea.height(p.x, p.y)) + [Sea.level]
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await _wait(10.0)
	get_tree().quit()


# ---------------------------------------------------------------------------------------------------------------- helpers
## On to the next high (1) or low (-1) water by day.
func _to_tide(way: float) -> void:
	for i in 2000:
		Clock.game_s += 180.0
		var y := Sea.tide(Clock.game_s) * way
		if y > 0.9 and y > Sea.tide(Clock.game_s - 180.0) * way and y >= Sea.tide(Clock.game_s + 180.0) * way:
			return


func _put(at: Vector3) -> void:
	cmd = Cmd.new()
	me.put(at)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)


func _walk(to: Vector3, near: float, s: float) -> void:
	var end := Time.get_ticks_msec() + s * 1000.0
	while Time.get_ticks_msec() < end:
		var d := (to - me.at()) * Vector3(1, 0, 1)
		if d.length() < near:
			break
		cmd.yaw = atan2(-d.x, -d.z)
		cmd.move = Vector2(0, 1)
		await get_tree().physics_frame
	cmd = Cmd.new()


func _scene() -> String:
	return "" if get_tree().current_scene == null else String(get_tree().current_scene.name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, most: float) -> void:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
