extends "res://tools/tests/test_base.gd"
## What traffic brings along (src/traffic/hauls.gd): a trailer stays on the ball round every corner, one that is hit is a real
## trailer from then on and comes along when its driver finds the lane again, what a player takes is in the save, and what
## nobody took is gone. Birdie buys what is towed in. Then a second game sees the same.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Hauls := preload("res://src/traffic/hauls.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Save := preload("res://src/core/save.gd")
const OUT := "user://tests/hauls.json"
const AT := Vector3(52.0, 13.2, 60.0)          # in the northbound lane of 2nd Avenue

var play: Node
var cars: Cars
var town: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	(_go if OS.get_cmdline_user_args().is_empty() or OS.get_cmdline_user_args()[0] != "guest" else _guest).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	cars = play.cars
	town = play.town
	town.set_busy(0.0)
	me = play.players.mine()
	me.put(AT + Vector3(5.0, 0.4, 0))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 20.0)
	for r: Cars.Row in cars.rows.values():
		if r.trip == null and absf(r.at.x - AT.x) < 5.0 and absf(r.at.z - AT.z) < 130.0:
			cars.remove(r.id)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["mix", _mix], ["corners", _corners], ["hit", _hit], ["taken", _taken], ["gone", _gone], ["garage", _garage], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	Game.to_menu()
	await get_tree().process_frame
	done("HAULS")


## A pickup with that behind it, `m` before AT on the avenue, or on that lane.
func _send(m: float, trailer: String, model: String = "timberline") -> Cars.Row:
	for t: Traffic.Trip in town.traffic.trips.duplicate():
		town.traffic.remove(t)
	var on: Array = []
	for p in town.traffic.ways.lanes:
		var s: float = p.nearest(AT)
		if (p.at(s)[0] as Vector3).distance_to(AT) < 1.5 and s > m:
			on = [p, s - m]
	if on.is_empty():
		return null
	var had: Dictionary = Hauls.table().cars
	Hauls.table().cars = {}
	var t: Traffic.Trip = town.traffic._start(on[0], on[1], 0.0, model)
	Hauls.table().cars = had
	if t == null:
		return null
	t.habits = Traffic.Habits.of("normal", town.traffic.rng)
	var r: Cars.Row = cars.rows[t.id]
	if trailer != "":
		town.hauls.hitch(r, t, trailer)
	return r


func _mix() -> void:
	var before: int = cars.towing.links.size()      # the boat that stands by the ramp
	town.set_busy(1.0)
	var many := {}
	var tied := 0
	var piled := 0
	for n in 400:
		var p = town.traffic.ways.lanes[town.traffic.rng.randi() % town.traffic.ways.lanes.size()]
		if p.length < 40.0:
			continue
		var t: Traffic.Trip = town.traffic._start(p, 20.0, 0.0, ["timberline", "packmule", "overlook"][n % 3])
		if t == null:
			continue
		var r: Cars.Row = cars.rows[t.id]
		for id: int in [r.tows, r.decked]:
			if id != 0:
				var b: Cars.Row = cars.rows[id]
				many[b.model] = int(many.get(b.model, 0)) + 1
				piled += int(b.decked != 0)
				check(b.pulled.by == r.id and (Models.trailer(b.model) == (b.pulled.kind == Towing.RAIL)), "%s on the %s" % [b.model, r.model])
		tied += int(play.props.ties.any(r.id))
	note("%s; %d beds with things, %d trailers with a car on, %d things in all" % [many, tied, piled, play.props.ties.on.size()])
	check(town.hauls.trailers() > 5 and town.hauls.trailers() <= int(Hauls.table().busy), "%d trailers" % town.hauls.trailers())
	check(tied >= 4 and play.props.ties.on.size() >= 14, "beds with things in them")
	var tops: int = town.hauls.mine.size()
	town.set_busy(0.0)
	await get_tree().create_timer(2.5).timeout
	check(tops > 0 and town.hauls.mine.is_empty() and play.props.ties.on.is_empty() and cars.towing.links.size() == before, "all of it leaves with the traffic (%d, %d, %d)" % [town.hauls.mine.size(), play.props.ties.on.size(), cars.towing.links.size() - before])
	var back := 0
	for i in range(play.props.pool, play.props.list.size()):
		back += int(not play.props.moved.has(i))
	check(back == play.props.list.size() - play.props.pool, "and every crate is there for the next one (%d of %d)" % [back, play.props.list.size() - play.props.pool])


func _corners() -> void:
	for kind: String in ["dovetail", "landing"]:
		var r := _send(40.0, kind)
		check(r != null and r.tows != 0, "a pickup with a %s" % kind)
		if r == null:
			return
		var b: Cars.Row = cars.rows[r.tows]
		var path := PackedInt32Array([r.trip.piece.lane])      # right, left, right
		var p = r.trip.piece
		for k in 6:
			for turn in p.next:
				if turn.way == [1, -1][k % 2] and not turn.to.next.is_empty():
					p = turn.to
					path.append(p.lane)
					break
		town.traffic.send(r.trip, 0, path)
		var up: Cars.Row = cars.rows.get(b.decked)
		var ball := Pull.hook(Models.row(r.model).shape, 1.0)
		var gap := 0.0
		var skid := 0.0
		var fold := 0.0
		var off := 0.0
		var was := Vector3.INF
		var turned := 0.0
		var dir: Vector3 = r.trip.dir
		var bodies := 0
		var jump := 0.0
		for n in 60 * 45:
			await get_tree().physics_frame
			if not cars.rows.has(r.id) or r.trip == null:
				break
			me.put(r.at + Vector3(9.0, 0.5, 0))      # we come along
			turned += absf(dir.signed_angle_to(r.trip.dir, Vector3.UP))
			dir = r.trip.dir
			if b.car == null or r.car == null:
				was = Vector3.INF
				continue
			bodies += 1
			gap = maxf(gap, (r.car.transform * ball).distance_to(b.car.transform * (b.car as Trailer).cup()))
			fold = maxf(fold, absf(Basis(r.q).z.signed_angle_to(Basis(b.q).z, Vector3.UP)))
			if was != Vector3.INF:
				var step := b.at - was
				skid = maxf(skid, absf(step.dot(b.car.transform.basis.x)))
				jump = maxf(jump, step.length())
			was = b.at
			if up != null and up.car != null:
				off = maxf(off, up.car.position.distance_to(b.car.transform * (up.pulled as Towing.Link).seat.origin))
		note("%s: %d steps, turned %.0f degrees, cup %.3f m off the ball, %.3f m sideways in a step, folded %.0f degrees, load %.3f m off, %.2f m a step" % [kind, bodies, rad_to_deg(turned), gap, skid, rad_to_deg(fold), off, jump])
		check(bodies > 600 and turned > 1.2, "it went round corners")
		check(gap < 0.12, "on the ball all the way (%.3f m)" % gap)
		check(skid < 0.03 and jump < 0.6, "its wheels roll, they don't slide (%.3f, %.2f m)" % [skid, jump])
		check(fold < 1.2, "it doesn't fold up (%.0f degrees)" % rad_to_deg(fold))
		check(b.car.wheels[0].omega > 3.0 or r.vel.length() < 1.5, "and turn")
		check(b.look[16] & (Cars.F.BRAKE | Cars.F.LEFT | Cars.F.RIGHT) == r.look[16] & (Cars.F.BRAKE | Cars.F.LEFT | Cars.F.RIGHT), "its lamps do what the pickup's do")
	me.put(AT + Vector3(5.0, 0.4, 0))
	await _until(func() -> bool: return play.players._stands(me), 10.0)


## Into the side of the trailer.
func _hit() -> void:
	me.put(AT + Vector3(6.5, 0.4, 14.0))
	var r := _send(40.0, "dovetail")   # a light one goes on its side
	var b: Cars.Row = cars.rows[r.tows]
	if b.decked == 0:
		town.hauls.carry(b, "plover")
	var ram := cars.add("plover", 1, AT + Vector3(-6.4, 0.1, 0), -PI * 0.5)
	await _until(func() -> bool: return ram.car != null and b.car != null and b.at.z < AT.z + b.vel.length() * 0.7, 9.0)
	check(ram.car != null and r.trip != null, "on its way")
	ram.car.freeze = false
	ram.car.set_physics_process(true)
	ram.car.wake()
	ram.car.linear_velocity = Vector3(5.5, 0, 0)
	var why := [""]
	cars.towing.parted.connect(func(_l: Towing.Link, w: String) -> void: why[0] = w)
	var side := 0.0
	var gap := 0.0
	var ball := Pull.hook(Models.row(r.model).shape, 1.0)
	for n in 120:
		if r.trip != null and ram.at.x < AT.x - 1.0:      # nobody drives it: the curb would stop it first
			ram.car.linear_velocity.x = 5.5
		await get_tree().physics_frame
		side = maxf(side, absf(b.vel.x))
		if b.pulled != null and b.car != null:
			gap = maxf(gap, (r.car.transform * ball).distance_to(b.car.transform * (b.car as Trailer).cup()))
	check(r.trip == null and (b.pulled == null or b.pulled.kind == Towing.BALL), "a hit takes both off the rails")
	check(side > 0.4, "and throws the trailer sideways (%.1f m/s)" % side)
	check(gap < 0.4, "still on the ball (%.2f m)" % gap)
	cars.remove(ram.id)
	await _until(func() -> bool: return r.trip != null or (r.pilot != null and bool(r.pilot.gave_up)), 45.0)
	note("the driver %s" % ("is back in the traffic" if r.trip != null else "gave up"))
	check(r.trip != null or r.pilot != null and bool(r.pilot.gave_up), "its driver drives on with it, or gives up")
	if b.pulled == null:               # hit hard enough it rolls over, and that takes it off the ball
		check(why[0] == "roll", "it came off because it rolled over (%s)" % why[0])
	elif r.trip != null:
		await get_tree().create_timer(1.0).timeout
		check(b.pulled != null and b.pulled.kind == Towing.RAIL and r.trip.trail > 3.0, "on rails again, with the trailer (%s, %.1f m)" % [b.pulled.kind if b.pulled != null else "it came off: " + why[0], r.trip.trail])
		check((r.car.transform * ball).distance_to(b.car.transform * (b.car as Trailer).cup()) < 0.12, "and it is where it belongs")


## A player pulls the driver out and drives off with all of it.
func _taken() -> void:
	me.put(AT + Vector3(6.5, 0.4, 14.0))
	var r := _send(34.0, "dovetail")
	var b: Cars.Row = cars.rows[r.tows]
	if b.decked == 0:
		town.hauls.carry(b, "plover")
	var up: Cars.Row = cars.rows[b.decked]
	await _until(func() -> bool: return b.car != null and up.car != null and r.car != null, 9.0)
	town.derail(r)
	await _until(func() -> bool: return r.vel.length() < 0.4, 8.0)
	cars.bail(r)
	me.put(r.xf() * Vector3(-1.6, 0.0, -0.3))
	await get_tree().create_timer(0.4).timeout
	cmd.buttons = Cmd.B.ENTER
	await get_tree().create_timer(0.15).timeout
	cmd.buttons = 0
	await _until(func() -> bool: return cars.mine() == r, 9.0)
	check(cars.mine() == r, "in the driver's seat")
	await _until(func() -> bool: return Game.state.entities.has(up.id), 12.0)
	check([r, b, up].all(func(x: Cars.Row) -> bool: return Game.state.entities.has(x.id)), "the pickup, the trailer and the car on it are in the save now")
	check((Game.state.entities.section(b.id, &"car").tow as Array).size() == 10 and (Game.state.entities.section(up.id, &"car").tow as Array).size() == 10, "and what hangs on what")
	check(not town.hauls.mine.has(b.id) and not town.hauls.mine.has(up.id), "nobody clears them away")
	cmd.buttons = Cmd.B.ENTER
	await get_tree().create_timer(0.15).timeout
	cmd.buttons = 0
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 6.0)
	for x: Cars.Row in [up, b, r]:
		cars.remove(x.id)


## A trailer that lost its pickup, and nobody near.
func _gone() -> void:
	me.put(AT + Vector3(6.5, 0.4, 14.0))
	var r := _send(34.0, "lunchbox")
	var b: Cars.Row = cars.rows[r.tows]
	await _until(func() -> bool: return b.car != null and r.car != null, 9.0)
	town.derail(r)
	await get_tree().create_timer(0.3).timeout
	cars.towing.cut(b.id, "knock")
	await get_tree().create_timer(2.0).timeout
	check(cars.rows.has(b.id) and town.hauls.mine.has(b.id), "it stands there as long as we look")
	me.put(AT + Vector3(5.0, 0.4, -330.0))
	await _until(func() -> bool: return not cars.rows.has(b.id), 12.0)
	check(not cars.rows.has(b.id) and not town.hauls.mine.has(b.id), "and is gone when we are")
	me.put(AT + Vector3(5.0, 0.4, 0))


## A car on a strap and one on a trailer, at Birdie's.
func _garage() -> void:
	var garage: Node = play.garage
	play.police.amnesty()
	for old: Cars.Row in cars.rows.values():
		if old.at.distance_to(garage.place()) < 30.0:
			cars.remove(old.id)
	me.put(garage.place() + Vector3(1.8, 0.1, 0))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 20.0)
	for how: String in ["strap", "deck"]:
		var truck := cars.add("timberline", 2, garage.place() + Vector3(5.0, 0.05, 10.2), PI)      # nose out: Birdie's things stand along the back
		truck.used = Clock.game_s
		var l := Towing.Link.new()
		var sick := cars.add("plover", 1, garage.place() + Vector3(5.0, 0.05, 0.6), PI)
		var bed: Cars.Row = null
		if how == "strap":
			l.kind = Towing.STRAP
			l.long = 5.0
			l.by = truck.id
			l.what = sick.id
			cars.towing.link(l)
		else:
			var ball := Pull.hook(Models.row("timberline").shape, 1.0)
			bed = cars.add("dovetail", 0, truck.at - Vector3(0, 0, ball.z + 4.35), PI)
			l.by = truck.id
			l.what = bed.id
			cars.towing.link(l)
			l = Towing.Link.new()
			l.what = sick.id
			cars.towing.seat_on(l, bed, sick)
			cars.towing.link(l)
		await _until(func() -> bool: return sick.car != null and truck.car != null and (bed == null or bed.car != null), 6.0)
		await get_tree().create_timer(1.2).timeout
		check(garage.brought(1) == sick, "%s: Birdie looks at the car, not at what brought it (%s)" % [how, garage.brought(1).model if garage.brought(1) != null else "nothing"])
		var cash := Wallet.has(1)
		var pay := int(garage.offer(sick)[0])
		garage.ask("sell")
		await get_tree().create_timer(0.5).timeout
		check(Wallet.has(1) == cash + pay, "%s: sold for $%d" % [how, Wallet.has(1) - cash])
		check(garage.brought(1) == truck, "%s: the truck is next, and still ours" % how)
		await _until(func() -> bool: return not cars.rows.has(sick.id) or sick.pulled == null and sick.npc and sick.vel.length() > 1.0, 14.0)
		check(not cars.rows.has(sick.id) or sick.pulled == null and sick.npc, "%s: and somebody takes it away" % how)
		check(truck.car != null and (bed == null or truck.tows == bed.id), "%s: without the truck" % how)
		for x: Cars.Row in [sick, bed, truck]:
			if x != null and cars.rows.has(x.id):
				cars.remove(x.id)
		await get_tree().create_timer(0.3).timeout
	me.put(AT + Vector3(5.0, 0.4, 0))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 20.0)


# ------------------------------------------------------------------------------------------------------------ two games
func _guest_sees() -> void:
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/hauls_test.tscn", "--", "guest"])
	await _until(func() -> bool: return play.players.bodies.has(2), 20.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	var t0 := Time.get_ticks_msec()
	var sent := -9999
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 70_000:
		await get_tree().physics_frame
		if Time.get_ticks_msec() - sent > 14_000:
			sent = Time.get_ticks_msec()
			var r := _send(60.0, "dovetail")
			if r != null and (cars.rows[r.tows] as Cars.Row).decked == 0:
				town.hauls.carry(cars.rows[r.tows], "plover")
			if r != null:
				town.hauls.fill(r)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	check(d is Dictionary, "the guest reports back")
	if d is Dictionary:
		check(int(d.steps) > 90, "the guest saw one go by (%d steps)" % int(d.steps))
		check(float(d.gap) < 0.15, "on the ball there too (%.3f m)" % float(d.gap))
		check(float(d.jump) < 0.6 and float(d.skid) < 0.06, "without a jump or a slide (%.2f, %.3f m)" % [float(d.jump), float(d.skid)])
		check(int(d.up) > 30, "with a car on it")
		check(int(d.tied) > 0, "and things in the bed")
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	play = get_tree().current_scene
	cars = play.cars
	play.players.read_input = func() -> Cmd: return cmd
	await _until(func() -> bool: return Streamer.running() and Net.clock.synced and cars.rows.size() > 5, 20.0)
	var out := {"steps": 0, "gap": 0.0, "jump": 0.0, "skid": 0.0, "up": 0, "tied": 0}
	var t0 := Time.get_ticks_msec()
	var was := {}
	while Time.get_ticks_msec() - t0 < 38_000 and int(out.steps) < 500:
		await get_tree().physics_frame
		var now := {}
		for l: Towing.Link in cars.towing.links.values():
			var a: Cars.Row = cars.rows.get(l.by)
			var b: Cars.Row = cars.rows.get(l.what)
			if l.kind != Towing.RAIL or a == null or b == null or a.car == null or b.car == null:
				continue
			out.steps += 1
			out.gap = maxf(out.gap, (a.car.transform * Pull.hook(Models.row(a.model).shape, 1.0)).distance_to(b.car.transform * (b.car as Trailer).cup()))
			out.up += int(b.decked != 0 and cars.rows.has(b.decked) and (cars.rows[b.decked] as Cars.Row).car != null)
			out.tied = maxi(out.tied, (play.props.ties.of.get(a.id, []) as Array).size())
			if was.has(b.id):
				var step: Vector3 = b.at - (was[b.id] as Vector3)
				out.jump = maxf(out.jump, step.length())
				out.skid = maxf(out.skid, absf(step.dot(b.car.transform.basis.x)))
			now[b.id] = b.at
		was = now
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(30.0).timeout
	get_tree().quit()


func _scene() -> String:
	var s := get_tree().current_scene
	return String(s.name) if s != null else ""


func _until(what: Callable, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await get_tree().process_frame
