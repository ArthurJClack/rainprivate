extends "res://tools/tests/test_base.gd"
## Boats one steers (docs/systems/skiffs.md): the hulls on a flat sea, then at the docks: moored, boarded, driven, holed, seen by a guest.
## `-- only <part ...>` runs just those: rows float run turn reverse row swell sink tip moored ride wet cases shot dock guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Berths := preload("res://src/vehicles/boat/berths.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Sea := preload("res://src/world/sea.gd")
const OUT := "user://tests/skiffs.json"

var play: Node
var me: Body
var cmd := Cmd.new()
var drive := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	var want := func(p: String) -> bool: return parts.is_empty() or parts.has(p)
	Sea.prepare()
	Sea.still = true
	Sea.set_to(0.0, 0.0, 0.0, 235.0)
	if want.call("rows"):
		_rows()
	for p: Array in [["float", _float], ["run", _run], ["turn", _turn], ["reverse", _reverse], ["row", _row], ["swell", _swell], ["sink", _sink], ["tip", _tip]]:
		if want.call(p[0]):
			await (p[1] as Callable).call()
	var last: Array = [["moored", _moored], ["ride", _ride], ["wet", _wet], ["cases", _cases], ["shot", _shot], ["dock", _dock], ["guest", _guest_sees]].filter(func(p: Array) -> bool: return want.call(p[0]))
	if not last.is_empty():
		await _play()
		for p: Array in last:
			cmd = Cmd.new()
			drive.merge({"steer": 0.0, "throttle": 0.0, "brake": 0.0}, true)
			await (p[1] as Callable).call()
		Game.to_menu()
		await get_tree().process_frame
	done("SKIFFS")


# ------------------------------------------------------------------------------------------------------------- on a flat sea
func _rows() -> void:
	check(Models.boats().size() >= 4, "%d kinds" % Models.boats().size())
	for id: String in Models.boats():
		var r := Models.row(id)
		check(Models.id_of(Models.number(id)) == id and Models.number(id) >= Models.WET, "")
		check(Models.seats(id).size() == int(r.seats) and Models.doors(id).is_empty() and Models.bare(id), "")


func _boat(id: String, at: Vector3 = Vector3.ZERO, crew: Array = [0]) -> Boat:
	var b := Boat.new()
	b.setup_row(Models.row(id))
	b.freeze = false
	add_child(b)
	b.put(Transform3D(Basis(), at))
	b.riders = crew
	b.driven = true
	return b


func _steps(n: int, each: Callable = Callable()) -> void:
	for i in n:
		await get_tree().physics_frame
		if each.is_valid():
			each.call(i / 60.0)


func _clear(all: Array) -> void:
	for b: Boat in all:
		b.queue_free()
	await get_tree().process_frame


func _fleet(crew: Array = [0]) -> Array:
	var all: Array = []
	for i in Models.boats().size():
		all.append(_boat(Models.boats()[i], Vector3(i * 60.0, 0.1, 0), crew))
	return all


func _float() -> void:
	var all := _fleet()
	await _steps(420)
	for b: Boat in all:
		var up := b.basis.y
		check(absf(b.position.y) < 0.14 and b.linear_velocity.length() < 0.05, "%s lies still, %.2f m off its line" % [b.row.name, b.position.y])
		check(rad_to_deg(up.angle_to(Vector3.UP)) < 7.0, "%s lies level: %.1f degrees, bow %.1f" % [b.row.name, rad_to_deg(up.angle_to(Vector3.UP)), rad_to_deg(asin(-b.basis.z.y))])
	await _clear(all)


func _run() -> void:
	var all := _fleet()
	await _steps(60)
	var there := {}
	var bow := {}
	await _steps(1500, func(t: float) -> void:
		for b: Boat in all:
			b.throttle_input = 1.0
			bow[b] = maxf(float(bow.get(b, 0.0)), asin(-b.basis.z.y))
			if not there.has(b) and b.speed > float(b.boat.top) * 0.8:
				there[b] = t)
	for b: Boat in all:
		var top := float(b.boat.top)
		check(absf(b.speed / top - 1.0) < 0.15, "%s does %.1f m/s, %.0f mph (meant for %.1f)" % [b.row.name, b.speed, b.speed * 2.237, top])
		check(there.has(b) and float(there[b]) < 14.0, "%s takes %.1f s to 80%% of that" % [b.row.name, float(there.get(b, 99.0))])
		check(float(bow[b]) < 0.35 and b.basis.y.y > 0.95, "%s keeps its nose down: %.0f degrees at most, %.1f now, %.2f m up" % [b.row.name, rad_to_deg(bow[b]), rad_to_deg(asin(-b.basis.z.y)), b.position.y])
		check(absf(b.position.x - all.find(b) * 60.0) < 30.0, "%s runs straight: %.1f m off" % [b.row.name, b.position.x - all.find(b) * 60.0])
	await _clear(all)


func _turn() -> void:
	var all := _fleet()
	var yaw := {}
	var lean := {}
	var slip := {}
	await _steps(1080, func(t: float) -> void:
		for b: Boat in all:
			b.throttle_input = 0.8
			b.steer_input = 1.0 if t > 12.0 else 0.0
			if t > 15.0:
				yaw[b] = float(yaw.get(b, 0.0)) - b.angular_velocity.y / 180.0
				lean[b] = float(lean.get(b, 0.0)) + atan2(-b.basis.x.y, b.basis.y.y) / 180.0
				slip[b] = maxf(float(slip.get(b, 0.0)), absf(b.linear_velocity.dot(b.basis.x))))
	for b: Boat in all:
		var g := float(yaw[b]) * b.speed / 9.81
		check(float(yaw[b]) > 0.2 and g < 1.1, "%s goes round to the right: %.2f rad/s at %.1f m/s, %.2f g, a circle of %.0f m, slips %.1f m/s" % [b.row.name, yaw[b], b.speed, g, b.speed / float(yaw[b]) * 2.0, slip[b]])
		check(b.basis.y.y > 0.75 and (b.oars() or float(lean[b]) > 0.03), "%s leans into it: %.0f degrees" % [b.row.name, rad_to_deg(lean[b])])
	await _clear(all)


func _reverse() -> void:
	var all := _fleet()
	await _steps(600, func(t: float) -> void:
		for b: Boat in all:
			b.throttle_input = 1.0 if t < 3.0 else 0.0
			b.brake_input = 1.0 if t > 3.0 else 0.0)
	for b: Boat in all:
		check(b.speed < -0.5 and b.speed > -7.0, "%s backs up at %.1f m/s" % [b.row.name, -b.speed])
	await _clear(all)


func _row() -> void:
	var b := _boat("sculpin")
	var turns := [0.0, 0.0]
	await _steps(600, func(_t: float) -> void:
		b.throttle_input = 1.0
		turns[0] += absf(angle_difference(float(turns[1]), b.stroke))
		turns[1] = b.stroke)
	check(b.speed > 1.8 and not b.drivetrain.running, "rowed at %.1f m/s without an engine" % b.speed)
	check(float(turns[0]) / TAU > 4.0 and float(turns[0]) / TAU < 8.0, "%.1f strokes in 10 s" % (float(turns[0]) / TAU))
	await _clear([b])


## A stiff wind: nobody goes under, everybody moves.
func _swell() -> void:
	Sea.still = false
	Sea.hold = 0.0
	var all := _fleet([0, 1])
	var most := {}
	var least := {}
	var wet := {}
	await _steps(1500, func(t: float) -> void:
		Sea.set_to(t, 0.0, 14.0, 235.0)
		for b: Boat in all:
			b.throttle_input = 0.75 if t > 5.0 else 0.0
			most[b] = maxf(float(most.get(b, -9.0)), b.position.y)
			least[b] = minf(float(least.get(b, 9.0)), b.basis.y.y)
			wet[b] = maxf(float(wet.get(b, 0.0)), b.fill))
	for b: Boat in all:
		check(float(least[b]) > 0.6 and float(wet[b]) < 0.5, "%s rides it: up to %.2f m, %.0f degrees over at worst, %.0f%% water" % [b.row.name, most[b], rad_to_deg(acos(clampf(least[b], -1.0, 1.0))), float(wet[b]) * 100.0])
	await _clear(all)
	Sea.still = true
	Sea.hold = NAN
	Sea.set_to(0.0, 0.0, 0.0, 235.0)


func _sink() -> void:
	var all := _fleet()
	for b: Boat in all:
		b.holes = 6
	var when := {}
	await _steps(1800, func(t: float) -> void:
		for b: Boat in all:
			if b.position.y < -1.5 and not when.has(b):
				when[b] = t)
	for b: Boat in all:
		check(when.has(b) and float(when[b]) > 5.0, "%s goes down with six holes in it, after %.0f s" % [b.row.name, float(when.get(b, -1.0))])
	await _clear(all)
	var one := _boat("mudhen")
	one.holes = 1
	await _steps(600)
	check(one.fill < 0.02 and one.position.y > -0.2, "the pump keeps up with one")
	await _clear([one])


func _tip() -> void:
	var all := _fleet()
	var off := {}
	for b: Boat in all:
		b.threw.connect(func(_why: String, _v: Vector3) -> void: off[b] = true)
		b.put(Transform3D(Basis(Vector3.BACK, PI * 0.95), Vector3(b.position.x, 0.2, 0)))
	await _steps(30)
	for b: Boat in all:
		check(off.has(b), "%s upside down: everybody is out" % b.row.name)
		b.riders = []
		b.driven = false
	await _steps(900)
	for b: Boat in all:
		check(b.basis.y.y > 0.9 and b.position.y > -1.0, "%s comes round again (%.2f, %.2f m, %.0f%% water)" % [b.row.name, b.basis.y.y, b.position.y, b.fill * 100.0])
	await _clear(all)


# ------------------------------------------------------------------------------------------------------------- at the docks
func _play() -> void:
	Engine.max_fps = 60
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	me.put(Vector3(-262.0, 1.3, 70.0))
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return drive
	me = play.players.mine()


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(yes: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not yes.call() and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().physics_frame


func _press(button: int, s: float = 0.15) -> void:
	cmd.buttons = button
	await _wait(s)
	cmd.buttons = 0
	await _wait(0.15)


## A boat of ours, in a berth nobody lies in: the one that is there makes room.
func _own(model: String, n: int = 0) -> Cars.Row:
	var docks: Array = play.players.spots.data.docks
	var berth: Dictionary = Berths.all(docks)[n]
	var at: Vector3 = Berths.lay(berth, Models.row(model).shape)[0]
	for r: Cars.Row in play.cars.rows.values():
		if Models.boat(r.model) and Vector2(r.at.x - at.x, r.at.z - at.z).length() < 7.0:
			play.cars.remove(r.id)
	var r: Cars.Row = play.cars.moor(model, berth, Game.state.rng.stream("test"))
	r.sec = 0
	return r


## On the dock beside its helm.
func _beside(r: Cars.Row, seat: int = 0) -> void:
	var out: Vector3 = Models.seats(r.model)[seat].out
	var k := signf(r.xf().basis.x.x)      # berth 0 has its dock to the east
	var p := r.xf() * Vector3(absf(out.x) * k, 0.0, out.z)
	me.put(Vector3(p.x, Sea.level + 0.5, p.z))


func _aboard(r: Cars.Row) -> void:
	_beside(r)
	await _wait(0.6)
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return play.cars.mine() == r and me.way_t >= 1.0, 6.0)


func _leave(r: Cars.Row) -> void:
	drive.merge({"steer": 0.0, "throttle": 0.0, "brake": 0.0}, true)
	if me.mode == Body.Mode.RIDE:
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 6.0)
	me.put(Vector3(-262.0, 1.3, 70.0))
	if r != null:
		play.cars.remove(r.id)
	await _wait(0.4)


func _moored() -> void:
	var all: Array = play.cars.rows.values().filter(func(r: Cars.Row) -> bool: return Models.boat(r.model) and not r.npc and r.pulled == null)
	check(all.size() >= 5, "%d boats lie at the docks" % all.size())
	var kinds := {}
	var out := 0
	for r: Cars.Row in all:
		kinds[r.model] = true
		if Berths.beside(play.players.spots.data.docks, r.at):
			out += 1
	check(kinds.size() >= 3 and out == all.size(), "%d kinds, %d of them beside a dock" % [kinds.size(), out])
	for a: Cars.Row in all:
		for b: Cars.Row in all:
			if a.id < b.id:
				check(Vector2(a.at.x - b.at.x, a.at.z - b.at.z).length() > 1.8, "")
	var r := _own("mudhen")
	me.put(Vector3(-266.0, 1.3, 74.0))
	await _until(func() -> bool: return r.car != null and (r.car as Boat).tied, 6.0)
	check(r.car != null and (r.car as Boat).tied and r.car.freeze, "a boat near us lies tied up")
	var y := r.at.y
	Sea.still = false
	Sea.hold = NAN
	var up := -9.0
	var down := 9.0
	for i in 300:
		Sea.set_to(Clock.tick_count / 30.0, 0.0, 14.0, 235.0)
		await get_tree().physics_frame
		up = maxf(up, r.at.y)
		down = minf(down, r.at.y)
	check(up - down > 0.02 and up - down < 1.6, "and goes up and down with the sea, %.2f m" % (up - down))
	Sea.still = true
	await _wait(1.0)
	check(absf(r.at.y - y) < 0.35, "")
	_beside(r)
	await _wait(0.5)
	check(me.choices().any(func(c: Dictionary) -> bool: return c.text == "TAKE THE HELM"), "it can be boarded from the dock (%s)" % [me.choices().map(func(c: Dictionary) -> String: return c.text)])
	await _leave(r)


func _ride() -> void:
	for model: String in ["mudhen", "sculpin"]:
		var r := _own(model)
		await _wait(0.5)
		await _aboard(r)
		check(play.cars.mine() == r, "at the helm of the %s" % model)
		await _wait(0.6)
		check(not (r.car as Boat).tied and not r.car.freeze, "the lines are off")
		var from := r.at
		drive.throttle = 1.0
		await _wait(7.0 if model == "mudhen" else 9.0)
		var far := Vector2(r.at.x - from.x, r.at.z - from.z).length()
		check(far > (40.0 if model == "mudhen" else 9.0), "%.0f m out, at %.1f m/s, engine %s" % [far, r.vel.length(), r.car.drivetrain.running])
		check(r.car.drivetrain.running == (model == "mudhen"), "")
		check(me.at().distance_to(r.at) < 3.0, "and we with it")
		drive.throttle = 0.0
		await _until(func() -> bool: return r.vel.length() < 1.0, 14.0)
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 6.0)
		await _wait(0.6)
		check(me.mode == Body.Mode.SWIM, "out here one goes over the side into the water (%d)" % me.mode)
		await _until(func() -> bool: return (r.car as Boat).tied, 12.0)
		check((r.car as Boat).tied, "and it lies at anchor")
		var lies := r.at
		await _wait(1.5)
		check(Vector2(r.at.x - lies.x, r.at.z - lies.z).length() < 0.05, "where it stays")
		await _leave(r)


func _wet() -> void:
	var r := _own("kittiwake")
	await _wait(0.5)
	var p := r.xf() * Vector3(signf(r.xf().basis.x.x) * -1.7, 0.0, 0.5)
	me.put(Vector3(p.x, Sea.level - 1.0, p.z))
	await _until(func() -> bool: return me.mode == Body.Mode.SWIM, 5.0)
	await _wait(0.8)
	check(me.mode == Body.Mode.SWIM and not play.cars.door_near(me.at()).is_empty(), "swimming beside it")
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 6.0)
	check(me.mode == Body.Mode.RIDE and me.ride == r.id, "out of the water, over the side")
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 6.0)
	await _wait(0.8)
	check(me.mode == Body.Mode.GROUND and me.at().y > Sea.level + 0.2, "and out onto the dock, not into the water (%d at %.2f m)" % [me.mode, me.at().y])
	await _leave(r)


func _cases() -> void:
	var r := _own("mudhen")
	await _wait(0.5)
	var l: Object = play.loads.make("smokes", Vector3(-262.0, 1.3, 70.0), 0.0)
	var s: Dictionary = Models.row("mudhen").shape
	var k := signf(r.xf().basis.x.x)
	var p := r.xf() * Vector3(k * (float(s.width) * 0.5 + 0.45), 0.0, float(s.bed[0]) + 0.2)
	me.put(Vector3(p.x, Sea.level + 0.5, p.z))
	await _wait(0.5)
	me.holds = l.n + 1
	await _wait(0.4)
	check(me.prompt() == "PUT IN THE BOAT", "'%s'" % me.prompt())
	await _press(Cmd.B.USE)
	await _until(func() -> bool: return int(l.rec.car) == r.id, 3.0)
	check(int(l.rec.car) == r.id, "it is in there")
	await _wait(0.4)
	check(r.car.cargo_kg > 1.0 and Cars.Boat.PERSON > 0.0, "it weighs %.0f kg" % r.car.cargo_kg)
	check(me.prompt().begins_with("TAKE OUT"), "'%s'" % me.prompt())
	await _press(Cmd.B.USE)
	await _until(func() -> bool: return int(l.rec.car) == 0, 3.0)
	check(int(l.rec.car) == 0, "and out again")
	play.loads.destroy(l, "tidied")
	await _leave(r)


func _shot() -> void:
	var r := _own("sculpin")
	await _wait(0.6)
	var b := r.car as Boat
	for i in 4:
		play.cars.bodywork.shot(r.xf() * Vector3(0.3, -0.05, 0.2 * i), Vector3(0, -300, 0))
	play.cars.bodywork.shot(r.xf() * Vector3(0.6, 0.38, 0.0), Vector3(-300, 0, 0))
	check(b.holes == 4, "four shots under the waterline, four holes, one over it none (%d)" % b.holes)
	b.holes = 9
	var most := 0.0
	for i in 90:
		b.holes = 9
		await get_tree().physics_frame
		most = maxf(most, b.fill)
	check(most > 0.02, "water comes in, %.0f%%" % (most * 100.0))
	await _leave(r)


## Whoever keeps the harbor pumps out what lies at a dock, and fills it up.
func _dock() -> void:
	var r := _own("mudhen")
	await _wait(0.6)
	var b := r.car as Boat
	b.fill = 0.12
	b.holes = 3
	b.fuel_l = 5.0
	await _wait(8.0)
	check(b.holes == 0 and b.fill < 0.05, "holes %d, %.0f%% water" % [b.holes, b.fill * 100.0])
	check(b.fuel_l > 5.05, "%.2f liters in the tank" % b.fuel_l)
	var kept: Dictionary = b.state()
	check(kept.has("fill") and kept.has("holes"), "both are kept")
	await _leave(r)


# --------------------------------------------------------------------------------------------------------------- two players
func _guest_sees() -> void:
	check(Game.host() == OK, "it can be hosted")
	var r := _own("mudhen")
	var other := _own("sculpin", 3)
	await _wait(0.6)
	play.cars.hole(other, Vector3(0, -0.1, 0))
	(other.car as Boat).holes = 0
	(other.car as Boat).fill = 0.6
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/skiffs_test.tscn", "--", "joins", str(r.id), str(other.id)])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if play.players.bodies.has(2):
		var b: Body = play.players.bodies[2]
		await _wait(1.0)
		var out: Vector3 = Models.seats(r.model)[0].out
		var k := signf(r.xf().basis.x.x)
		var p := r.xf() * Vector3(absf(out.x) * k, 0.0, out.z)
		b.put(Vector3(p.x, Sea.level + 0.5, p.z))
		var from := r.at
		var far := 0.0
		var drove := false
		var seen := 0.0
		var t0 := Time.get_ticks_msec()
		while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 70_000:
			await get_tree().physics_frame
			(other.car as Boat).fill = maxf((other.car as Boat).fill, 0.55) if other.car != null else 0.0
			far = maxf(far, Vector2(r.at.x - from.x, r.at.z - from.z).length())
			seen = maxf(seen, r.vel.length())
			drove = drove or r.far
		check(drove and far > 30.0 and seen > 6.0, "the guest took it out %.0f m, at up to %.1f m/s" % [far, seen])
		check(play.cars.refused == 0, "nothing it said was refused (%d)" % play.cars.refused)
		await _wait(1.0)
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
		check(d is Dictionary, "the guest reports back")
		if d is Dictionary:
			check(bool(d.sat) and float(d.far) > 30.0, "it sat at the helm, %.0f m by its own count" % float(d.far))
			check(absf(float(d.fill) - 0.57) < 0.12, "and saw the water in the other one (%.0f%%)" % (float(d.fill) * 100.0))
			check(float(d.apart) < 0.6, "it lay in the same place for both (%.2f m)" % float(d.apart))
			var lies := Vector2(d.lies[0], d.lies[1])
			check(bool(d.tied) and lies.distance_to(Vector2(r.at.x, r.at.z)) < 1.0, "where the guest left it, it lies for both (%.2f m apart)" % lies.distance_to(Vector2(r.at.x, r.at.z)))
	OS.kill(pid)
	await _leave(r)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	var ids := Array(OS.get_cmdline_user_args().slice(1)).map(func(s: String) -> int: return int(s))
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	_find()
	var cars: Cars = play.cars
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me) and Net.clock.synced and cars.rows.has(ids[0]) and cars.rows.has(ids[1]), 25.0)
	var out := {"sat": false, "far": 0.0, "fill": 0.0, "apart": 9.0, "tied": false, "lies": [0, 0]}
	var r: Cars.Row = cars.rows.get(ids[0])
	var other: Cars.Row = cars.rows.get(ids[1])
	if r != null and other != null:
		await _until(func() -> bool: return Vector2(me.at().x - r.at.x, me.at().z - r.at.z).length() < 2.6, 15.0)
		await _wait(1.5)
		out.fill = (other.car as Boat).fill if other.car != null else -1.0
		var berth: Vector3 = Berths.lay(Berths.all(play.players.spots.data.docks)[0], Models.row(r.model).shape)[0]
		out.apart = Vector2(berth.x - r.at.x, berth.z - r.at.z).length()
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return cars.mine() == r and me.way_t >= 1.0, 8.0)
		out.sat = cars.mine() == r
		var from := r.at
		drive.throttle = 1.0
		await _wait(7.0)
		drive.throttle = 0.0
		out.far = Vector2(r.at.x - from.x, r.at.z - from.z).length()
		await _until(func() -> bool: return r.vel.length() < 0.8, 14.0)
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 6.0)
		await _until(func() -> bool: return r.car != null and (r.car as Boat).tied, 14.0)
		await _wait(2.0)
		out.tied = r.car != null and (r.car as Boat).tied
		out.lies = [r.at.x, r.at.z]
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await _wait(30.0)
	get_tree().quit()
