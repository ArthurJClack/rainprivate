extends "res://tools/tests/landing_test.gd"
## The car ferry over the lake (docs/systems/ferry.md): its timetable, the spans and the tide, on foot up to the cabin, a car driven
## aboard and off again on the other side, traffic that comes along, the save, a guest.
## `-- only <part ...>` runs just those: table spans walk drive traffic saved guest.

const Boats := preload("res://src/world/boats.gd")
const Ferry := preload("res://src/world/ferry.gd")
const Crossing := preload("res://src/traffic/crossing.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const OUT_F := "user://tests/ferry.json"

var line: Ferry


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	if not Baker.up_to_date("halloway"):
		check(Baker.new().run("halloway") == OK, "the city bakes")
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 12.0)
	_find()
	play.town.set_busy(0.0)
	play.afloat.most = 0
	Sea.still = true
	Sea.hold = 0.0
	line = Boats.lines[0]
	for p: Array in [["table", _table], ["spans", _spans], ["walk", _aboard], ["drive", _drives], ["traffic", _others], ["saved", _saves], ["guest", _guest_sails]]:
		if parts.is_empty() or parts.has(p[0]):
			await _clean()
			play.town.set_busy(0.0)
			await (p[1] as Callable).call()
	await _clean()
	Sea.hold = NAN
	Game.to_menu()
	await get_tree().process_frame
	done("FERRY")


## On in the timetable until a boat has lain at that landing for `after` s.
func _to_landing(end: int, after: float) -> Boats.Boat:
	for i in 40000:
		var t := Clock.tick_count + i * 3
		var k := line.lies(end, t)
		if k >= 0 and absf(float(line.course(k, t).t) - after) < 0.11:
			Clock.jump(i * 3)
			await _wait(0.5)
			return Boats.fleet.filter(func(b: Boats.Boat) -> bool: return b.line == line and b.nth == k)[0]
	return null


func _pier(end: int, back: float, x: float) -> Vector3:
	var l := line.ends[end]
	return l.hinge - l.out * back + l.right() * x + Vector3.UP * 0.2


func _go_there(at: Vector3) -> void:
	me.put(at)
	await _wait(0.5)
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 60.0)


func _table() -> void:
	check(Boats.lines.size() == 1 and Boats.fleet.size() == 4 and Boats.taxis().size() == 2, "one line with two boats, and the taxis")
	var jump := 0.0
	var turn := 0.0
	var spin := 0.0
	var least := INF
	var dry := INF
	var was: Array = [null, null]
	for i in int(line.slot * 2.0 * 5.0):
		var tick := i * 0.2 * Clock.TICK_HZ
		var at: Array = []
		for k in 2:
			var p := line.pose(k, tick)
			var xf: Transform3D = p[0]
			at.append(xf.origin)
			for z: float in [-26.0, 0.0, 26.0]:
				var q := xf * Vector3(0, 0, z)
				dry = minf(dry, -1.9 - 2.4 - Sea.ground(q.x, q.z))
			if was[k] != null:
				var w: Transform3D = was[k]
				jump = maxf(jump, (xf.origin - w.origin - (p[1] as Vector3) * 0.2).length())
				var by := angle_difference(w.basis.get_euler().y, xf.basis.get_euler().y) / 0.2
				turn = maxf(turn, absf(by))
				spin = maxf(spin, absf(by - float(p[2])))
			was[k] = xf
		least = minf(least, (at[0] as Vector3).distance_to(at[1]))
	check(jump < 0.06 and turn < 0.05, "a smooth way: %.3f m of a jump, %.3f rad/s" % [jump, turn])
	check(spin < 0.004, "and it says how it turns: %.4f rad/s off" % spin)
	check(least > 40.0, "they pass each other %.0f m apart" % least)
	check(dry > 0.0, "never aground at the lowest tide, %.1f m to spare" % dry)
	check(line.slot < 300.0, "one leaves each side every %.0f s, %.0f of them under way" % [line.slot, line.goes])
	var d := line.due(1, 5000.0)
	var then := 5000.0 + (float(d[0]) - 0.2) * Clock.TICK_HZ
	check(line.lies(1, then) >= 0 and line.lies(1, then + 12.0) < 0, "the board is right about when it leaves (%.0f s)" % float(d[0]))


## The span lies on the deck at high and low water, and hangs clear of the boat before that.
func _spans() -> void:
	for end in 2:
		await _go_there(_pier(end, 30.0, 5.6))
		for tide: float in [-1.8, 0.0, 1.8]:
			Sea.hold = tide
			var b := await _to_landing(end, 12.0)
			await _wait(1.5)
			var l := line.ends[end]
			var tip := l.xf * Vector3(0, 0, -23.8)
			var on := b.xf.affine_inverse() * tip
			check(absf(on.y - 2.3) < 0.09 and absf(on.x) < 0.1 and absf(absf(on.z) - 26.4) < 0.4 and l.down == 1.0, "%s, sea at %.1f: it lies on the deck %s, %.0f%% steep" % [l.name, tide, on.snapped(Vector3.ONE * 0.01), (l.hinge.y - l.tip) / 24.0 * 100.0])
			var under := 0.0
			for q: float in [-40.0, -20.0, -6.0, -1.0, 0.4, 6.0, 14.0, 22.0, 24.6, 27.0, 40.0]:
				var p := line.way_on(end, b.xf, q, 2.0)
				var off := absf(_floor(p) - p.y)
				if off > 0.13:
					note("at %.1f: %.2f, floor %.2f" % [q, p.y, _floor(p)])
				under = maxf(under, off)
			check(under < 0.13, "one drives on it all the way: %.2f m off at worst" % under)
		Sea.hold = 0.0


func _floor(p: Vector3) -> float:
	var from: Vector3 = play.world.from_world(p.x, p.y + 1.5, p.z)
	var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _stroll(to: Callable, near: float, s: float) -> void:
	var end := Time.get_ticks_msec() + s * 1000.0
	while Time.get_ticks_msec() < end:
		var d: Vector3 = ((to.call() as Vector3) - me.at()) * Vector3(1, 0, 1)
		if d.length() < near:
			break
		cmd.yaw = atan2(-d.x, -d.z)
		cmd.move = Vector2(0, 1)
		await get_tree().physics_frame
	cmd.move = Vector2.ZERO


## On foot: along the pier, aboard, up the stairs, into the cabin, while it sails.
func _aboard() -> void:
	await _go_there(_pier(0, 8.0, 5.6))
	var b := await _to_landing(0, 10.0)
	await _stroll(func() -> Vector3: return line.way_on(0, b.xf, 3.0, 3.4), 0.4, 6.0)
	await _stroll(func() -> Vector3: return b.xf * Vector3(5.0, 0, 23.0), 0.4, 20.0)
	check(me.aboard == b.k + 1 and absf(me.at().y - b.y - 2.3) < 0.15, "aboard: %s" % (b.xf.affine_inverse() * me.at()).snapped(Vector3.ONE * 0.01))
	await _stroll(func() -> Vector3: return b.xf * Vector3(Ferry.stair_x(), 0, 21.4), 0.25, 6.0)
	await _stroll(func() -> Vector3: return b.xf * Vector3(Ferry.stair_x(), 0, 12.0), 0.3, 12.0)
	check(absf((b.xf.affine_inverse() * me.at()).y - 7.1) < 0.15, "up the stairs: %s" % (b.xf.affine_inverse() * me.at()).snapped(Vector3.ONE * 0.01))
	await _to_landing(0, 57.0)
	me.put(b.xf * Vector3(3.0, 7.2, 11.0))
	await _wait(1.0)
	var spot := b.xf.affine_inverse() * me.at()
	var worst := 0.0
	var from := me.at()
	var end := Time.get_ticks_msec() + 16000
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		worst = maxf(worst, (b.xf.affine_inverse() * me.at()).distance_to(spot))
	check(b.vel.length() > 3.0 and me.at().distance_to(from) > 15.0 and worst < 0.12, "it sails, %.1f m/s, and we stand where we stood: %.3f m off" % [b.vel.length(), worst])
	await _stroll(func() -> Vector3: return b.xf * Vector3(0, 0, 10.0), 0.3, 6.0)
	await _stroll(func() -> Vector3: return b.xf * Vector3(0, 0, 5.0), 0.3, 6.0)
	check((b.xf.affine_inverse() * me.at()).z < 6.0 and me.aboard == b.k + 1, "into the cabin, under way: %s" % (b.xf.affine_inverse() * me.at()).snapped(Vector3.ONE * 0.01))


func _steer_to(c: Cars.Row, p: Vector3) -> float:
	var d := (p - c.at) * Vector3(1, 0, 1)
	var ahead := -Basis(c.q).z
	return clampf(Vector2(ahead.x, ahead.z).angle_to(Vector2(d.x, d.z)) * 1.6, -0.7, 0.7)


## Along q, x of a landing (see Ferry.way_on) at a walk.
func _drive_to(c: Cars.Row, b: Boats.Boat, end: int, q: float, x: float, on: bool, s: float) -> void:
	var stop := Time.get_ticks_msec() + s * 1000.0
	while Time.get_ticks_msec() < stop:
		var l := line.ends[end]
		var at := (c.at - l.hinge).dot(l.out)
		if on and at > q or not on and at < q:
			break
		drive.steer = _steer_to(c, line.way_on(end, b.xf, at + (9.0 if on else -9.0), x))
		var v := c.vel.length()
		drive.throttle = 0.45 if v < 4.5 else 0.0
		drive.brake = 0.4 if v > 6.0 else 0.0
		await get_tree().physics_frame
	drive.throttle = 0.0
	drive.steer = 0.0
	drive.brake = 1.0
	await _until(func() -> bool: return c.vel.length() < 0.1, 5.0)


func _brought(end: int, back: float) -> Cars.Row:
	var l := line.ends[end]
	var c := cars.add("marquess", 1, _pier(end, back, 2.0), atan2(-l.out.x, -l.out.z))
	c.sec = 0
	mine.append(c.id)
	await _until(func() -> bool: return c.car != null, 6.0)
	return c


## Aboard at the wheel, out and in again under way, off on the other side.
func _drives() -> void:
	await _go_there(_pier(0, 12.0, 5.6))
	var c := await _brought(0, 12.0)
	Wallet.change(1, 50 - Wallet.has(1), &"test")
	await _into(c)
	var b := await _to_landing(0, 8.0)
	await _drive_to(c, b, 0, 50.0, 0.0, true, 25.0)
	var on := b.xf.affine_inverse() * c.at
	check(b.bears(on) and absf(on.x) < 1.0 and absf(on.y - 2.3 - float(Models.row("marquess").shape.ride)) < 0.2, "from the pier onto the deck: %s" % on.snapped(Vector3.ONE * 0.01))
	await _to_landing(0, 54.5)
	await _until(func() -> bool: return Towing.sails(c), 6.0)
	check(Towing.sails(c), "it is lashed when she leaves, with us in it")
	await _wait(2.0)
	check(Wallet.has(1) == 44, "that was $6: %d left" % Wallet.has(1))
	on = b.xf.affine_inverse() * c.at
	await _wait(8.0)
	check(b.vel.length() > 2.0 and (b.xf.affine_inverse() * c.at).distance_to(on) < 0.02 and me.mode == Body.Mode.RIDE, "it goes along, %.1f m/s" % b.vel.length())
	await _leave()
	await _wait(1.5)
	check(me.mode == Body.Mode.GROUND and me.aboard == b.k + 1 and me.velocity.length() < 0.3, "one gets out under way: %s, %s" % [(b.xf.affine_inverse() * me.at()).snapped(Vector3.ONE * 0.01), me.velocity.snapped(Vector3.ONE * 0.1)])
	await _wait(3.0)
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return cars.mine() == c and me.way_t >= 1.0, 6.0)
	check(cars.mine() == c and Towing.sails(c), "and in again")
	# The rest of the way is only water.
	await _to_landing(1, 0.3)
	check(b.line.lies(1, Clock.tick_count) == b.nth, "she is on the other side")
	await _until(func() -> bool: return Streamer.idle() and not Towing.sails(c), 30.0)
	check(not Towing.sails(c), "once the span is down we can drive")
	await _drive_to(c, b, 1, -16.0, -2.0, false, 30.0)
	var l := line.ends[1]
	check((c.at - l.hinge).dot(l.out) < -10.0 and absf(c.at.y - l.hinge.y) < 1.0 and c.trip == null, "off and onto the pier: %s" % c.at)
	await _leave()


## Those that wait at the landing get on when it is empty, stand in rows, and drive on over there.
func _others() -> void:
	await _go_there(_pier(0, 20.0, 5.6))
	var x: Crossing = play.town.crossing
	var b := await _to_landing(0, 57.0)
	play.town.busy = 1.0
	await _wait(3.0)
	var p: Object = x.lanes[0][0][0]
	var road: Object = x._before(p)[0]
	var sent := 0
	for i in 4:
		var t: Object = play.town.traffic._start(road, float(road.length) - 6.0 - i * 13.0, 0.0, ["marquess", "wren", "vandal", "timberline"][i])
		sent += int(t != null)
	note("%d on their way, a lane of %.0f m after one of %.0f m" % [sent, p.length, road.length])
	await _until(func() -> bool: return play.town.traffic._on[p].size() + play.town.traffic._on[road].size() >= sent and play.town.traffic._on[p].size() > 0 and play.town.traffic._on[p][0].v < 0.1, 20.0)
	check(sent == 4 and play.town.traffic._on[p].size() > 0 and play.town.traffic._on[p][0].v < 0.1, "they wait: %d in the line, %.1f m from the end" % [play.town.traffic._on[p].size(), p.length - play.town.traffic._on[p][0].s])
	b = await _to_landing(0, 3.0)
	await _until(func() -> bool: return x.rides.filter(func(r: Crossing.Ride) -> bool: return r.boat == b.k and r.state == Crossing.Is.STANDS).size() >= 4, 45.0)
	var on := x.rides.filter(func(r: Crossing.Ride) -> bool: return r.boat == b.k and r.state == Crossing.Is.STANDS)
	check(on.size() == 4, "all of them get on: %d of %d" % [on.size(), x.rides.size()])
	var apart := INF
	for r: Crossing.Ride in on:
		var at := b.xf.affine_inverse() * (cars.rows[r.id] as Cars.Row).at
		check(b.bears(at) and Towing.sails(cars.rows[r.id]) and absf(absf(at.x) - 3.5) < 0.3 or absf(at.x) < 0.3, "%s stands at %s" % [r.trip.model, at.snapped(Vector3.ONE * 0.1)])
		for o: Crossing.Ride in on:
			if o != r:
				apart = minf(apart, (cars.rows[r.id] as Cars.Row).at.distance_to((cars.rows[o.id] as Cars.Row).at))
	check(apart > 3.2, "with room between them: %.1f m" % apart)
	me.put(b.xf * Vector3(1.8, 2.5, 20.0))
	await _to_landing(0, 57.0)
	await _wait(5.0)
	check(b.vel.length() > 0.5 and on.all(func(r: Crossing.Ride) -> bool: return b.bears(b.xf.affine_inverse() * (cars.rows[r.id] as Cars.Row).at)), "they come along")
	await _to_landing(1, 0.2)
	me.put(b.xf * Vector3(1.8, 2.5, 20.0))
	await _until(func() -> bool: return on.all(func(r: Crossing.Ride) -> bool: return not x.rides.has(r)), 45.0)
	var there := on.filter(func(r: Crossing.Ride) -> bool: return cars.rows.has(r.id) and (cars.rows[r.id] as Cars.Row).trip == r.trip and r.trip.piece.pts[0].x > 3300.0)
	check(there.size() == 4, "and drive on over there: %d of 4" % there.size())
	play.town.set_busy(0.0)


func _saves() -> void:
	await _go_there(_pier(0, 12.0, 5.6))
	var b := await _to_landing(0, 10.0)
	var c := await _brought(0, 12.0)
	cars.put(c, b.xf * Vector3(0, 2.36 + float(Models.row("marquess").shape.ride), 5.0), c.q)
	await _until(func() -> bool: return Towing.sails(c), 6.0)
	var x: Array = cars.towing.save_of(c.id)
	check(Towing.sails(c) and x.size() == 10, "lashed, and in the save")
	var at := b.xf.affine_inverse() * c.at
	cars.towing.cut(c.id)
	cars.towing.open({c.id: x})
	await _wait(0.3)
	check(Towing.sails(c) and (b.xf.affine_inverse() * c.at).distance_to(at) < 0.02, "it stands where it stood")


## Somebody else sees the car and us in the same places on a boat under way.
func _guest_sails() -> void:
	DirAccess.remove_absolute(OUT_F)
	await _go_there(_pier(0, 12.0, 5.6))
	var b := await _to_landing(0, 10.0)
	var c := await _brought(0, 12.0)
	cars.put(c, b.xf * Vector3(0, 2.36 + float(Models.row("marquess").shape.ride), 5.0), c.q)
	await _until(func() -> bool: return Towing.sails(c), 6.0)
	me.put(b.xf * Vector3(3.6, 2.5, 5.0))
	check(Game.host() == OK, "it can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/ferry_test.tscn", "--", "joins", str(c.id)])
	await _until(func() -> bool: return play.players.bodies.has(2), 40.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if play.players.bodies.has(2):
		await _wait(3.0)
		var guest: Body = play.players.bodies[2]
		guest.put(b.xf * Vector3(3.6, 2.5, 9.0))
		await _until(func() -> bool: return FileAccess.file_exists(OUT_F), 90.0)
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT_F))
		var at := b.xf.affine_inverse() * c.at
		note("%s" % [d])
		check(d is Dictionary and float(d.v) > 3.0 and bool(d.lashed) and Vector3(d.car[0], d.car[1], d.car[2]).distance_to(at) < 0.06, "to them the car stands there too, under way")
		check(d is Dictionary and int(d.aboard) == b.k + 1 and Vector2(float(d.host[0]) - 3.6, float(d.host[2]) - 5.0).length() < 0.5, "and so do we")
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	var id := int(OS.get_cmdline_user_args()[1])
	Net.join("127.0.0.1")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 30.0)
	_find()
	Sea.still = true
	Sea.hold = 0.0
	var out := {"v": 0.0, "lashed": false, "car": [0, 0, 0], "aboard": 0, "host": [0, 0, 0]}
	await _until(func() -> bool: return me.aboard > 0 and cars.rows.has(id) and cars.rows[id].car != null and Boats.of(me.aboard).vel.length() > 4.0, 80.0)
	await _wait(2.0)
	if me.aboard > 0 and cars.rows.has(id):
		var b := Boats.of(me.aboard)
		var at := b.xf.affine_inverse() * (cars.rows[id] as Cars.Row).at
		out = {"v": b.vel.length(), "lashed": Towing.sails(cars.rows[id]), "car": [at.x, at.y, at.z], "aboard": me.aboard, "host": [0, 0, 0]}
		var p: Object = play.people.shown.get(play.players.id_of(1))
		if p != null:
			var h: Vector3 = b.hull.get_global_transform_interpolated().affine_inverse() * p.position
			out.host = [h.x, h.y, h.z]
	var f := FileAccess.open(OUT_F + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT_F + ".tmp", OUT_F)
	await _wait(5.0)
	get_tree().quit()
