extends "res://tools/tests/slips_test.gd"
## Cars on boats (docs/systems/skiffs.md): the landing craft at the launch ramp. Its ramp goes down by itself, one drives on, the
## car is lashed, the helm shuts the ramp, it sails with it, and on land one drives off again. Also: on foot, the tide, what
## goes down with it, the save, a guest at the helm.
## `-- only <part ...>` runs just those: stands ramp aboard high sail off walk tide sinks two saved guest. `-- only lake` runs on the big map: aboard
## on one side of the lake, ashore on the other.

const Decks := preload("res://src/vehicles/boat/decks.gd")
const SHORE := -273.6                # x of its middle with the bow on the ramp and the sea at 0
const OUT_L := "user://tests/landing.json"


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var lake := parts == ["lake"]
	Game.to_play("waterfront" if not lake else "halloway")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	play.afloat.most = 0
	if lake:
		await _crosses()
		Sea.hold = NAN
		Game.to_menu()
		await get_tree().process_frame
		done("LANDING")
		return
	me.put(Vector3(-232.0, 3.9, float(ramp.z) + 6.0))
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	await _wait(1.0)
	for p: Array in [["stands", _at_dock], ["ramp", _lets_down], ["aboard", _drives_on], ["high", _gets_off], ["sail", _sails], ["off", _drives_off], ["walk", _walks], ["tide", _tides], ["sinks", _goes_down], ["two", _second], ["saved", _saved], ["guest", _guest_steers]]:
		if parts.is_empty() or parts.has(p[0]):
			await _clean()
			Sea.still = true
			Sea.hold = 0.0
			await (p[1] as Callable).call()
	await _clean()
	Sea.hold = NAN
	Game.to_menu()
	await get_tree().process_frame
	done("LANDING")


## One that lies there with its bow on the ramp, and nobody in it.
func _craft(x: float = SHORE) -> Cars.Row:
	var r := cars.add("guillemot", 0, Vector3(x, -float(Models.row("guillemot").shape.ride), float(ramp.z)), EAST)
	r.sec = 0
	mine.append(r.id)
	await _until(func() -> bool: return r.car != null and (r.car as Boat).tied, 6.0)
	await _wait(0.5)
	return r


## Into the driver's seat of something, however far off it is.
func _into(r: Cars.Row) -> void:
	for go in 4:
		if me.mode == Body.Mode.RIDE:
			break
		me.put(r.xf() * (Models.seats(r.model)[0].out as Vector3) + Vector3.UP * 0.15)
		await _wait(0.5)
		await _press(Cmd.B.ENTER)
		await _wait(0.3)
	await _until(func() -> bool: return cars.mine() == r and me.way_t >= 1.0, 8.0)
	check(cars.mine() == r, "we are at the wheel of the %s" % r.model)


func _leave() -> void:
	drive.merge({"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0}, true)
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 5.0)


func _on_deck(b: Cars.Row, c: Cars.Row) -> Vector3:
	return b.xf().affine_inverse() * c.at


func _load_up(b: Cars.Row, model: String) -> Cars.Row:
	var c := cars.add(model, 1, b.at + Vector3.UP * 1.0, EAST)
	c.sec = 0
	mine.append(c.id)
	await _until(func() -> bool: return c.car != null, 5.0)
	var s: Dictionary = Models.row(model).shape
	var on := Vector3(0, float(b.car.boat.floor) - float(b.car.row.shape.ride) + float(s.ride) + 0.03, -2.5 - (float(s.nose) + float(s.back)) * 0.5)
	cars.put(c, b.xf() * on, b.q)
	await _until(func() -> bool: return b.decked == c.id, 5.0)
	check(b.decked == c.id and c.pulled != null and c.pulled.kind == Towing.DECK, "what stands still on it is lashed: %s" % _on_deck(b, c))
	return c


func _at_dock() -> void:
	var all: Array = cars.rows.values().filter(func(r: Cars.Row) -> bool: return r.model == "guillemot")
	check(all.size() == 1, "one lies in the harbor: %d" % all.size())
	if all.size() == 1:
		var r: Cars.Row = all[0]
		check(Cars.Berths.beside(play.players.spots.data.docks, r.at, 3.0), "beside a dock: %s" % r.at)
		var near: Array = cars.rows.values().filter(func(o: Cars.Row) -> bool: return o != r and Models.boat(o.model) and o.at.distance_to(r.at) < 8.0)
		check(near.is_empty(), "with room round it: %s" % [near.map(func(o: Cars.Row) -> String: return o.model)])
	check(String(Models.row("guillemot").kind) == "lander" and Decks.has("guillemot") and not Decks.has("mudhen"), "it is the one with a deck")


func _lets_down() -> void:
	var b := await _craft()
	var c := b.car as Boat
	note("it lies at %s, draws %.2f, ground under it %s" % [b.at, c.draws(), c.ground])
	await _until(func() -> bool: return cars.decks.is_down(b), 6.0)
	check(cars.decks.is_down(b), "with land in front of it the ramp goes down: %.2f rad" % c.ramp)
	var tip: Vector3 = b.xf() * (c.hinge() + Basis(Vector3.RIGHT, c.ramp) * Vector3(0, 0, -float(c.deck.ramp)))
	check(absf(tip.y - _on(tip.x)) < 0.12, "to the ground: %.2f over it" % (tip.y - _on(tip.x)))
	cars.remove(b.id)
	b = await _craft(-300.0)
	await _wait(1.5)
	check((b.car as Boat).ramp > 1.2 and not cars.decks.is_down(b), "over deep water it stays shut")


## With pedals only, up the ramp and on.
func _drives_on() -> void:
	var b := await _craft()
	await _until(func() -> bool: return cars.decks.is_down(b), 6.0)
	var y := b.at.y
	var c := await _car("marquess", -257.0)
	cars.put(c, Vector3(-257.0, _on(-257.0) + 0.06, float(ramp.z)) + Vector3.UP * float(Models.row("marquess").shape.ride), (Basis(Vector3.BACK, atan(1.0 / float(ramp.slope))) * Basis(Vector3.UP, PI * 0.5)).get_rotation_quaternion())
	await _wait(0.5)
	await _into(c)
	drive.throttle = 0.35
	var t0 := Time.get_ticks_msec()
	var worst := 0.0
	while _on_deck(b, c).z < -2.9 and Time.get_ticks_msec() - t0 < 15000:
		drive.throttle = 0.35 if c.vel.length() < 2.4 else 0.0
		drive.brake = 0.25 if c.vel.length() > 3.4 else 0.0
		worst = maxf(worst, absf(c.vel.y))
		await get_tree().physics_frame
	drive.throttle = 0.0
	drive.brake = 1.0
	await _until(func() -> bool: return c.vel.length() < 0.1, 5.0)
	await _wait(1.0)
	drive.brake = 0.0
	drive.handbrake = 1.0
	var at := _on_deck(b, c)
	check(absf(at.x) < 0.5 and at.z > -4.0 and at.z < -1.0 and worst < 2.0, "it drives aboard: %s, %.1f m/s up or down at most" % [at, worst])
	check(b.decked == 0, "as long as we sit in it and the ramp is down it is free")
	check((b.car as Boat).deck_kg > 600.0, "the boat feels it: %.0f kg, %.2f m lower" % [(b.car as Boat).deck_kg, y - b.at.y])
	await _leave()
	check(me.mode != Body.Mode.RIDE and Decks.holds(b, me.at()) and me.mode != Body.Mode.SWIM, "we get out onto the deck: %s" % (b.xf().affine_inverse() * me.at()))
	await _until(func() -> bool: return b.decked == c.id, 4.0)
	check(b.decked == c.id, "and it is lashed down")
	await _into(b)
	await _until(func() -> bool: return (b.car as Boat).ramp > 1.25, 5.0)
	check((b.car as Boat).ramp > 1.25, "at the helm the ramp shuts")
	check(not cars.vacant(c.id, 0), "and nobody gets into the car")


## Run up far too high, by whoever was in a hurry.
func _gets_off() -> void:
	var b := await _craft(SHORE + 9.0)
	await _load_up(b, "marquess")
	await _until(func() -> bool: return cars.decks.is_down(b), 6.0)
	var c: Cars.Row = cars.rows[b.decked]
	await _into(c)
	drive.throttle = 0.45
	await _until(func() -> bool: return _on_deck(b, c).z < -9.0, 12.0)
	check(_on_deck(b, c).z < -8.5, "a car gets up the steeper deck too: %s" % _on_deck(b, c))
	await _leave()
	await _into(b)
	await _wait(2.0)
	drive.brake = 1.0
	await _until(func() -> bool: return b.at.x < -285.0, 15.0)
	check(b.at.x < -283.0, "it gets off again by itself: %.1f" % b.at.x)


func _sails() -> void:
	for model: String in ["", "marquess", "timberline"]:
		await _clean()
		var b := await _craft()
		var c: Cars.Row = null
		if model != "":
			c = await _load_up(b, model)
		await _into(b)
		await _wait(2.2)
		var was := _on_deck(b, c) if c != null else Vector3.ZERO
		drive.brake = 1.0
		await _until(func() -> bool: return b.at.x < -330.0, 40.0)
		check(b.at.x < -325.0, "%s: it backs off the ramp, out to %.0f at %.1f m/s" % [model, b.at.x, b.vel.length()])
		drive.brake = 0.0
		drive.throttle = 1.0
		drive.steer = 1.0
		var tilt := 0.0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 16000:
			drive.steer = 1.0 if Time.get_ticks_msec() - t0 < 7000 else 0.0
			tilt = maxf(tilt, acos(clampf(Basis(b.q).y.y, -1.0, 1.0)))
			await get_tree().physics_frame
		note("%s: %.1f m/s, leaned %.0f degrees at most, %.2f m deep, fill %.2f" % [model, b.vel.length(), rad_to_deg(tilt), (b.car as Boat).draws(), (b.car as Boat).fill])
		check(b.vel.length() > (11.0 if c == null else 6.0), "%s: it gets along: %.1f m/s" % [model, b.vel.length()])
		check(tilt < 0.42 and (b.car as Boat).fill < 0.05, "%s: and stays the right way up: %.0f degrees" % [model, rad_to_deg(tilt)])
		if c != null:
			check(_on_deck(b, c).distance_to(was) < 0.02 and b.decked == c.id, "%s: it hasn't moved: %.3f m" % [model, _on_deck(b, c).distance_to(was)])
		drive.throttle = 0.0


func _drives_off() -> void:
	var b := await _craft()
	var c := await _load_up(b, "marquess")
	await _until(func() -> bool: return cars.decks.is_down(b), 6.0)
	await _into(c)
	check(b.decked == 0 and c.pulled == null, "whoever gets in has it free")
	drive.throttle = 0.5
	await _wait(1.5)
	note("%s, gear %s, %.0f rpm, freeze %s, asleep %s, driven %s, %.2f m/s, brake %.1f" % [_on_deck(b, c), c.car.gear_text(), c.car.rpm(), c.car.freeze, c.car.asleep, c.car.driven, c.vel.length(), c.car.handbrake_input])
	await _until(func() -> bool: return c.at.x > -250.0, 15.0)
	check(c.at.x > -252.0 and absf(c.at.z - float(ramp.z)) < 3.0, "off it drives, up the slope: %s" % c.at)
	drive.throttle = 0.0
	drive.brake = 1.0
	await _wait(1.0)
	check((b.car as Boat).deck_kg < 1.0, "the boat is light again: %.0f kg" % (b.car as Boat).deck_kg)


## Up the ramp on foot, along the deck, up the step to the helm, and out of the helm again.
func _walks() -> void:
	var b := await _craft()
	await _until(func() -> bool: return cars.decks.is_down(b), 6.0)
	me.put(Vector3(-262.5, _on(-262.5) + 0.1, float(ramp.z)))
	await _wait(0.5)
	cmd.yaw = PI * 0.5
	cmd.move = Vector2(0, 1)
	var t0 := Time.get_ticks_msec()
	while (b.xf().affine_inverse() * me.at()).z < 0.0 and Time.get_ticks_msec() - t0 < 12000:
		await get_tree().physics_frame
	cmd.move = Vector2.ZERO
	await _wait(0.4)
	var p: Vector3 = b.xf().affine_inverse() * me.at()
	check(p.z > -0.4 and p.y > 0.1 and me.mode == Body.Mode.GROUND, "one walks aboard: %s" % p)
	me.put(b.xf() * Vector3(-1.25, 0.35, 0.4))
	await _wait(0.4)
	cmd.move = Vector2(0, 1)
	t0 = Time.get_ticks_msec()
	while (b.xf().affine_inverse() * me.at()).z < 2.0 and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().physics_frame
	cmd.move = Vector2.ZERO
	await _wait(0.3)
	p = b.xf().affine_inverse() * me.at()
	check(p.y > 0.85, "up the step: %s" % p)
	var o: Dictionary = cars.door_near(me.at())
	check(int(o.get("id", 0)) == b.id and int(o.seat) == 0, "there is the helm: %s" % [o.get("seat")])
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return cars.mine() == b and me.way_t >= 1.0, 6.0)
	check(cars.mine() == b, "which one can take")
	await _leave()
	p = b.xf().affine_inverse() * me.at()
	check(Decks.holds(b, me.at()) and p.z > 0.9, "and one steps off it onto the deck: %s" % p)
	var out := await _craft(-300.0)
	me.put(out.xf() * Vector3(-2.7, -0.9, 2.5))
	await _wait(1.0)
	var low := 0
	for i in 40:                       # on the crest and in the trough of a wave
		await _wait(0.1)
		low += int(int(cars.door_near(me.at()).get("id", 0)) != out.id)
	check(low == 0, "whatever the waves do (%d of 40 out of reach)" % low)
	o = cars.door_near(me.at())
	check(me.mode == Body.Mode.SWIM and int(o.get("id", 0)) == out.id, "from the water one climbs in beside the helm: %s, %s, mode %d" % [o.get("seat"), out.xf().affine_inverse() * me.at(), me.mode])


## The sea goes out from under it: it lies on the slope. It comes back: it floats.
func _tides() -> void:
	var b := await _craft()
	var y := b.at.y
	Sea.still = false
	Sea.hold = -1.2
	await _wait(3.0)
	check(b.at.y > y - 0.95 and b.at.y < y + 0.05, "at low water it lies on the ramp: %.2f m lower, bow %.1f degrees up" % [y - b.at.y, rad_to_deg(asin(-Basis(b.q).z.y))])
	check(-Basis(b.q).z.y > 0.05, "bow up")
	await _until(func() -> bool: return cars.decks.is_down(b), 4.0)
	check(cars.decks.is_down(b), "the ramp still reaches the ground: %.2f" % (b.car as Boat).ramp)
	Sea.hold = 0.8
	await _wait(3.0)
	check(b.at.y > 0.6 and absf(Basis(b.q).z.y) < 0.06, "and up it comes again: %.2f" % b.at.y)


func _goes_down() -> void:
	var b := await _craft(-330.0)
	var c := await _load_up(b, "marquess")
	(b.car as Boat).holes = 9
	(b.car as Boat).fill = 0.9
	await _until(func() -> bool: return b.decked == 0, 15.0)
	check(b.decked == 0 and c.pulled == null, "what sinks takes nobody's car along by the ropes")
	var t0 := Time.get_ticks_msec()
	while c.at.y > -0.8 and Time.get_ticks_msec() - t0 < 30000:
		if int((Time.get_ticks_msec() - t0) / 16) % 200 == 0 and b.car != null:
			note("boat %.2f, fill %.2f, car %.2f %s, bottom %.1f" % [b.at.y, (b.car as Boat).fill, c.at.y, _on_deck(b, c), Sea.ground(b.at.x, b.at.z)])
		await get_tree().physics_frame
	check(c.at.y < -0.45, "but it goes down by itself: %.1f" % c.at.y)


func _second() -> void:
	var b := await _craft()
	await _load_up(b, "marquess")
	var bike := cars.add("marquess", 0, Vector3(-250.0, 3.0, float(ramp.z)), EAST)
	mine.append(bike.id)
	await _until(func() -> bool: return bike.car != null, 5.0)
	var o: Dictionary = cars.towing.offer(me)
	check(o.is_empty() or int(o.car) != b.decked, "nothing about a winch")
	me.put(b.xf() * Vector3(-1.3, 0.3, -2.5))
	await _wait(0.6)
	o = cars.towing.offer(me)
	check(o.is_empty(), "not on the deck either: %s" % [o])


func _saved() -> void:
	var b := await _craft()
	var c := await _load_up(b, "marquess")
	var x: Array = cars.towing.save_of(c.id)
	check(x.size() == 10 and int(x[2]) == b.id, "the save has it")
	var at := _on_deck(b, c)
	cars.towing.cut(c.id)
	cars.towing.open({c.id: x})
	await _wait(0.5)
	check(b.decked == c.id and _on_deck(b, c).distance_to(at) < 0.02, "and puts it back: %.3f" % _on_deck(b, c).distance_to(at))


func _guest_steers() -> void:
	DirAccess.remove_absolute(OUT_L)
	var b := await _craft()
	var c := await _load_up(b, "marquess")
	check(Game.host() == OK, "it can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/landing_test.tscn", "--", "joins", str(b.id)])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if play.players.bodies.has(2):
		(play.players.bodies[2] as Body).put(b.xf() * (Models.seats(b.model)[0].out as Vector3) + Vector3.UP * 0.15)
		await _until(func() -> bool: return b.riders.has(0), 45.0)
		check(b.riders.has(0), "it takes the helm")
		await _until(func() -> bool: return b.at.x < -300.0, 40.0)
		check(b.at.x < -295.0 and b.decked == c.id and c.at.distance_to(b.at) < 4.0, "and leaves with the car: %.0f, %.1f m apart" % [b.at.x, c.at.distance_to(b.at)])
		await _until(func() -> bool: return FileAccess.file_exists(OUT_L), 30.0)
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT_L))
		check(d is Dictionary and bool(d.down) and bool(d.shut) and float(d.apart) < 0.05, "it saw the ramp down, then shut, and the car in its place: %s" % [d])
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	var id := int(OS.get_cmdline_user_args()[1])
	Net.join("127.0.0.1")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 15.0)
	_find()
	Sea.still = true
	Sea.hold = 0.0
	var out := {"down": false, "shut": false, "apart": 99.0}
	await _until(func() -> bool: return cars.rows.has(id) and cars.rows[id].car != null and Streamer.running() and me.at().x < -245.0, 30.0)
	await _wait(2.0)
	var b: Cars.Row = cars.rows.get(id)
	if b != null and b.decked != 0:
		var c: Cars.Row = cars.rows[b.decked]
		await _until(func() -> bool: return cars.decks.is_down(b), 6.0)
		out.down = cars.decks.is_down(b)
		var was := _on_deck(b, c)
		for go in 4:
			if me.mode != Body.Mode.RIDE:
				await _press(Cmd.B.ENTER)
				await _wait(0.4)
		await _until(func() -> bool: return cars.mine() == b and me.way_t >= 1.0, 6.0)
		await _wait(2.5)
		out.shut = (b.car as Boat).ramp > 1.2
		drive.brake = 1.0
		await _until(func() -> bool: return b.at.x < -305.0, 30.0)
		out.apart = _on_deck(b, c).distance_to(was)
	var f := FileAccess.open(OUT_L, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	await _wait(5.0)


func _off_to(at: Vector3) -> void:
	me.put(at)
	await _wait(1.0)
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 60.0)
	await _wait(1.0)


## Hands that keep a car that goes east on that line.
func _toward(c: Cars.Row, z: float) -> float:
	var ahead := -Basis(c.q).z
	return clampf((z - c.at.z) * 0.12 - ahead.z * 1.6, -0.6, 0.6)


## From the road on the west side aboard, and up to the road on the east side.
func _crosses() -> void:
	Sea.still = true
	var all: Array = play.players.spots.data.ramps
	check(all.size() == 3, "a ramp in the harbor and one on each side of the lake: %d" % all.size())
	var west: Dictionary = all.filter(func(p: Dictionary) -> bool: return float(p.way) > 0.0)[0]
	var east: Dictionary = all.filter(func(p: Dictionary) -> bool: return float(p.x) > 3000.0)[0]
	var there: Array = cars.rows.values().filter(func(r: Cars.Row) -> bool: return r.model == "guillemot" and r.at.x > 0.0)
	check(there.size() == 1, "a landing craft lies at the lake")
	var b: Cars.Row = there[0]
	b.sec = 0
	await _off_to(Vector3(float(west.x) - 2.0, float(west.high) + 0.4, float(west.z) - 2.0))
	await _until(func() -> bool: return b.car != null and cars.decks.is_down(b), 10.0)
	check(b.car != null and cars.decks.is_down(b), "with its ramp down: %s, %.2f" % [b.at, (b.car as Boat).ramp])
	var c := cars.add("marquess", 1, Vector3(1796.0, 3.9, float(west.z)), EAST)
	c.sec = 0
	mine.append(c.id)
	await _off_to(Vector3(1796.0, 4.1, float(west.z) + 2.6))
	await _into(c)
	var t0 := Time.get_ticks_msec()
	while _on_deck(b, c).z < -2.6 and Time.get_ticks_msec() - t0 < 40000:
		var ahead := b.at.x - c.at.x
		var want := 9.0 if ahead > 22.0 else 2.2
		drive.steer = _toward(c, float(west.z))
		drive.throttle = 0.5 if c.vel.length() < want else 0.0
		drive.brake = 0.5 if c.vel.length() > want + 1.0 else 0.0
		await get_tree().physics_frame
	drive.throttle = 0.0
	drive.brake = 1.0
	await _until(func() -> bool: return c.vel.length() < 0.1, 5.0)
	check(absf(_on_deck(b, c).x) < 0.7 and absf(_on_deck(b, c).z + 2.0) < 1.5, "from the road down onto the deck: %s" % _on_deck(b, c))
	await _leave()
	await _into(b)
	drive.brake = 1.0
	await _until(func() -> bool: return b.at.x > float(west.x) + 90.0, 40.0)
	check(b.at.x > float(west.x) + 80.0 and b.decked == c.id, "out on the lake: %s" % b.at)
	drive.brake = 0.0
	# The middle of it is only water.
	cars.put(b, Vector3(float(east.x) - 150.0, b.at.y, float(east.z)), Quaternion(Vector3.UP, EAST))
	await _wait(6.0)
	drive.throttle = 0.6
	await _until(func() -> bool: return b.at.x > float(east.x) - 60.0, 30.0)
	drive.throttle = 0.35
	await _wait(6.0)
	await _until(func() -> bool: return b.vel.length() < 0.15, 14.0)
	drive.throttle = 0.0
	check(b.at.x > float(east.x) - 52.0 and absf(b.at.z - float(east.z)) < 2.5, "it runs up on the other side: %.1f m from the top" % (float(east.x) - b.at.x))
	await _leave()
	await _until(func() -> bool: return cars.decks.is_down(b), 8.0)
	check(cars.decks.is_down(b), "down goes the ramp: %.2f" % (b.car as Boat).ramp)
	await _into(c)
	# It drove on nose first, so it backs off: the brake held at a standstill is reverse.
	t0 = Time.get_ticks_msec()
	while c.at.x < float(east.x) + 8.0 and Time.get_ticks_msec() - t0 < 60000:
		drive.steer = clampf((c.at.z - float(east.z)) * 0.12 + Basis(c.q).z.z * 1.6, -0.6, 0.6)
		drive.brake = 0.7 if c.vel.length() < 3.0 else 0.0
		await get_tree().physics_frame
	check(c.at.x > float(east.x) + 7.0 and absf(c.at.z - float(east.z)) < 3.0, "and off it backs, up to the top of the ramp: %s" % c.at)
