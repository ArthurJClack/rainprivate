extends "res://tools/tests/test_base.gd"
## Crashes between two machines, 150 ms apart with 2% loss. The guest runs into a parked car (the host's), then into the
## host's own car standing still, then the host runs into the guest's, then the guest into a second guest's. Every time: whoever is hit gets away with a fair
## share of the speed, nobody drives into a wall, and both machines end up with the cars in the same places.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Players := preload("res://src/actors/players.gd")
const OUT := "user://tests/car_ram.json"
const AT := Vector3(49.6, 13.4, 118.0)
const GAP := 45.0

var raw := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var cmd := Cmd.new()
var cars: Cars
var play: Node
var ids: Array = []                    # guest's, parked, host's


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	(_host if a.is_empty() else (_third if a[0] == "third" else _guest)).call_deferred()


func _start() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")


## The street: guest's car, a parked one ahead of it, the host's ahead of that.
func _host() -> void:
	_start()
	for k in 5:
		DirAccess.remove_absolute(OUT + str(k))
		DirAccess.remove_absolute(OUT + "go%d" % k)
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	cars = play.cars
	check(Game.host() == OK, "the district can be hosted")
	for r: Cars.Row in cars.rows.values():
		if absf(r.at.x - AT.x) < 6.0 and absf(r.at.z - AT.z) < 260.0:
			cars.remove(r.id)
	var g := cars.add("overlook", 2, AT, 0.0)
	var p := cars.add("overlook", 1, _down(GAP), 0.0)
	var h := cars.add("overlook", 0, _down(GAP * 2.4), 0.0)
	ids = [g.id, p.id, h.id]
	var me: Body = play.players.mine()
	me.put(h.at + Vector3(-1.5, 0.1, 0.2))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/car_ram_test.tscn", "--", "guest"] + ids.map(func(i: int) -> String: return str(i)))
	await _until(func() -> bool: return play.players.bodies.has(2), 20.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	await get_tree().create_timer(1.5).timeout
	await _press_enter()
	if play.players.bodies.has(2):
		(play.players.bodies[2] as Body).put(g.at + Vector3(-1.5, 0.1, 0.2))
	await _until(func() -> bool: return cars.mine() == h and int(g.riders.get(0, 0)) == 2, 15.0)
	check(cars.mine() == h and int(g.riders.get(0, 0)) == 2, "each is at the wheel of their own")
	await get_tree().create_timer(1.5).timeout
	raw.brake = 0.0

	await _round(0, "the guest into a parked car", g, p, 1.0, 8.0)
	cars.remove(p.id)
	_line_up(g, h)
	await get_tree().create_timer(2.0).timeout
	await _round(1, "the guest into the host's car", g, h, 1.0, 14.0)
	# Back to the start and the other way about.
	_line_up(h, g)
	await get_tree().create_timer(2.0).timeout
	cars.refused = 0                   # it kept talking from the old place until it heard
	await _round(2, "the host into the guest's car", h, g, 1.0, 10.0)
	# Two guests: the host only passes it on.
	var from := AT + Vector3.UP * 0.6
	cars.put(g, from, Quaternion())    # out of the way first
	cars.bodywork.deal(g, cars.Dents.fix(g.model))
	await get_tree().create_timer(1.5).timeout
	var o := cars.add("overlook", 3, _down(GAP), 0.0)
	cars.put(h, _down(GAP * 2.8) + Vector3.UP * 0.5, Quaternion())
	ids[1] = o.id
	var pid2 := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/car_ram_test.tscn", "--", "third", str(o.id)])
	await _until(func() -> bool: return play.players.bodies.has(3), 20.0)
	if play.players.bodies.has(3):
		await get_tree().create_timer(1.0).timeout
		(play.players.bodies[3] as Body).put(o.at + Vector3(-1.5, 0.1, 0.2))
	await _until(func() -> bool: return int(o.riders.get(0, 0)) == 3 and o.far, 20.0)
	check(int(o.riders.get(0, 0)) == 3, "a second guest is at the wheel of another")
	cars.refused = 0
	await _round(3, "the guest into the second guest's car", g, o, 1.0, 10.0)
	await _until(func() -> bool: return FileAccess.file_exists(OUT + "4"), 6.0)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT + "4"))
	check(d is Dictionary and float(d.most) > 6.0 and Vector3(d.at[0], d.at[1], d.at[2]).distance_to(o.at) < 0.4, "whoever sat in it felt it too (%s)" % str(d))
	OS.kill(pid2)
	check(cars.refused == 0 and cars.bumps.refused == 0 and cars.bodywork.refused == 0, "nothing anyone said was refused (%d, %d, %d)" % [cars.refused, cars.bumps.refused, cars.bodywork.refused])
	OS.kill(pid)
	Game.to_menu()
	await get_tree().process_frame
	done("CAR RAM")


## One at the start and the other GAP up the street. The guest's is moved the way the host corrects a driver.
func _line_up(back: Cars.Row, front: Cars.Row) -> void:
	raw.brake = 0.0
	for r: Cars.Row in [back, front]:
		cars.bodywork.deal(r, cars.Dents.fix(r.model))      # or they would limp into the next one
	for r: Cars.Row in [back, front]:
		var at := (AT if r == back else _down(GAP)) + Vector3.UP * 0.6
		cars.put(r, at, Quaternion())


func _round(k: int, what: String, hitter: Cars.Row, hit: Cars.Row, throttle: float, longest: float) -> void:
	var tops := [0.0, 0.0, 0.0]        # hitter before, hitter just after, hit car's most
	var t := 0.0
	var met := -1.0
	var f := FileAccess.open(OUT + "go%d" % k, FileAccess.WRITE)
	f.close()
	while t < longest + 4.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if k == 2:
			raw.throttle = throttle if met < 0.0 else 0.0
			raw.brake = 0.5 if met > 0.0 and t > met + 1.2 else 0.0
		elif k == 1:                       # an automatic creeps
			raw.brake = 0.5 if met > 0.0 and t > met + 1.2 else 0.0
		var v := hitter.vel.length()
		var w := hit.vel.length()
		if met < 0.0:
			tops[0] = maxf(tops[0], v)
			if w > 0.7:
				met = t
		elif t < met + 0.6:
			tops[2] = maxf(tops[2], w)
		if met > 0.0 and absf(t - met - 0.4) < 0.01:
			tops[1] = v
		if met > 0.0 and t > met + 4.5:
			break
	check(met > 0.0, "%s: they meet" % what)
	if FileAccess.file_exists(OUT + str(k)) == false:
		await _until(func() -> bool: return FileAccess.file_exists(OUT + str(k)), 8.0)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT + str(k)))
	if not d is Dictionary:
		check(false, "the guest reports back")
		return
	if d.has("state"):
		note(str(d.state))
	note("%s. Here: hitter %.1f m/s, after %.1f, the other %.1f. There: %.1f, after %.1f, %.1f. Told %d and %d, added %d and %d" % [what, tops[0], tops[1], tops[2], float(d.before), float(d.after), float(d.other), cars.bumps.told, int(d.told), cars.bumps.taken, int(d.taken)])
	check(tops[2] > tops[0] * 0.38 and tops[2] < tops[0] * 0.85, "the one that is hit gets its share (%.1f of %.1f m/s)" % [tops[2], tops[0]])
	check(tops[1] > tops[0] * 0.15 and tops[1] < tops[0] * 0.8, "and the other isn't stopped as if by a wall (%.1f of %.1f m/s)" % [tops[1], tops[0]])
	check(absf(float(d.other) - tops[2]) < 0.3 * tops[0], "the guest saw much the same")
	var a := Vector3(d.a[0], d.a[1], d.a[2]).distance_to(_at(ids.find(hitter.id)))
	var b := Vector3(d.b[0], d.b[1], d.b[2]).distance_to(_at(ids.find(hit.id)))
	note("still rolling: %.2f and %.2f, there %.2f and %.2f; loose %s" % [hitter.vel.length(), hit.vel.length(), float(d.va), float(d.vb), str(d.loose)])
	note("%s here, %s there" % [_at(ids.find(hit.id)), str(d.b)])
	check(a < 0.4 and b < 0.4, "both machines have them in the same places (%.2f and %.2f m)" % [a, b])
	check(hitter.at.distance_to(hit.at) > 3.0, "and not in each other")
	check(hitter.shape != null and hit.shape != null and _dents(hitter) == String(d.da) and _dents(hit) == String(d.db), "both are dented, and the same on both machines (%s %s, there %s %s)" % [_dents(hitter), _dents(hit), d.da, d.db])


static func _dents(r: Cars.Row) -> String:
	return "as new" if r.shape == null else "%d:%08x" % [r.shape.number, hash([r.shape.grid, r.shape.parts, r.shape.panes, r.shape.lamps]) & 0xffffffff]


func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	for a in OS.get_cmdline_user_args().slice(1):
		ids.append(int(a))
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	play = get_tree().current_scene
	cars = play.cars
	var me: Body = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	await _until(func() -> bool: return me.at().distance_to(AT) < 4.0 and Streamer.running() and play.players._stands(me) and Net.clock.synced and cars.rows.has(ids[0]), 25.0)
	await get_tree().create_timer(1.0).timeout
	await _press_enter()
	for k in 4:
		raw.throttle = 0.0
		raw.brake = 0.0
		raw.handbrake = 1.0
		await _until(func() -> bool: return FileAccess.file_exists(OUT + "go%d" % k), 90.0)
		if k == 3:                     # a new one by now
			for r: Cars.Row in cars.near_:
				if int(r.riders.get(0, 0)) == 3:
					ids[1] = r.id
		var hitter: Cars.Row = cars.rows[ids[2] if k == 2 else ids[0]]
		var hit: Cars.Row = cars.rows[[ids[1], ids[2], ids[0], ids[1]][k]]
		if k == 2:                     # as if it had only just come into view: it has to ask
			hitter.shape = null
		var out := {"before": 0.0, "after": 0.0, "other": 0.0}
		var met := -1.0
		var t := 0.0
		while t < 18.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if k != 2:
				raw.handbrake = 0.0
				raw.throttle = 1.0 if met < 0.0 else 0.0
				raw.brake = 0.5 if met > 0.0 and t > met + 1.2 else 0.0
			else:
				raw.handbrake = 1.0 if met < 0.0 else 0.0
				raw.brake = 0.5 if met > 0.0 and t > met + 1.2 else 0.0
			if met < 0.0:
				out.before = maxf(out.before, hitter.vel.length())
				if hit.vel.length() > 0.7:
					met = t
			elif t < met + 0.6:
				out.other = maxf(out.other, hit.vel.length())
			if met > 0.0 and absf(t - met - 0.4) < 0.01:
				out.after = hitter.vel.length()
			if met > 0.0 and t > met + 4.0 and (hit.vel.length() < 0.15 and hitter.vel.length() < 0.15 or t > met + 7.0):
				break
		if k == 3 and cars.mine() != null:
			var c := cars.mine().car
			out.state = "run %s rpm %.0f sel %d gear %d fuel %.1f thr %.1f brk %.1f hb %.1f frz %s v %.1f" % [c.drivetrain.running, c.rpm(), c.selector, c.gear_now(), c.fuel_l, c.throttle_input, c.brake_input, c.handbrake_input, c.freeze, c.speed]
		out.a = _list(hitter.at)
		out.b = _list(hit.at)
		out.va = hitter.vel.length()
		out.vb = hit.vel.length()
		out.loose = [hit.loose, hit.struck, hit.firm, hit.close]
		out.told = cars.bumps.told
		out.da = _dents(hitter)
		out.db = _dents(hit)
		out.taken = cars.bumps.taken
		var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "", true, true))
		f.close()
		DirAccess.rename_absolute(OUT + ".tmp", OUT + str(k))
	await get_tree().create_timer(60.0).timeout
	get_tree().quit()


## Sits in a car on the handbrake until something runs into it.
func _third() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	var id := int(OS.get_cmdline_user_args()[1])
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	play = get_tree().current_scene
	cars = play.cars
	var me: Body = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	raw.handbrake = 1.0
	await _until(func() -> bool: return Streamer.running() and Net.clock.synced and cars.rows.has(id) and me.at().distance_to((cars.rows[id] as Cars.Row).at) < 3.0 and play.players._stands(me), 25.0)
	await get_tree().create_timer(1.0).timeout
	await _press_enter()
	var r: Cars.Row = cars.rows[id]
	await _until(func() -> bool: return FileAccess.file_exists(OUT + "go3") and r.vel.length() > 0.7, 60.0)
	raw.handbrake = 0.0
	var most := 0.0
	for n in 240:
		await get_tree().physics_frame
		most = maxf(most, r.vel.length())
		raw.brake = 0.5 if n > 72 else 0.0
	var f := FileAccess.open(OUT + "4", FileAccess.WRITE)
	f.store_string(JSON.stringify({"most": most, "at": _list(r.at), "told": cars.bumps.told, "taken": cars.bumps.taken}))
	f.close()
	await get_tree().create_timer(30.0).timeout
	get_tree().quit()


func _at(k: int) -> Vector3:
	return (cars.rows[ids[k]] as Cars.Row).at if cars.rows.has(ids[k]) else Vector3.INF


func _list(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


## Up the street, on the road.
func _down(m: float) -> Vector3:
	var p := AT + Vector3(0, 0, -m)
	var least := INF
	for s: Dictionary in play.players.spots.data.parking:      # they know how high the road is
		var d := Vector2(float(s.x) - p.x, float(s.z) - p.z).length()
		if d < least:
			least = d
			p.y = float(s.y) + 0.15
	return p


func _press_enter() -> void:
	cmd.buttons = Cmd.B.ENTER
	await get_tree().create_timer(0.15).timeout
	cmd.buttons = 0


func _scene() -> String:
	var s := get_tree().current_scene
	return String(s.name) if s != null else ""


func _until(what: Callable, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await get_tree().process_frame
