extends "res://tools/tests/test_base.gd"
## Traffic on the real streets (src/traffic/town.gd): it stops for someone in the road, a crash makes a real car of it whose
## driver drives on, it stays out of the save, and what 150 cars cost. Then a second game: the guest sees the same cars in
## the same places, and one it hits is hit for everybody.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Town := preload("res://src/traffic/town.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Cost := preload("res://src/core/cost.gd")
const Body := preload("res://src/actors/body.gd")
const Ids := preload("res://src/core/ids.gd")
const OUT := "user://tests/town.json"
const AT := Vector3(52.0, 13.2, 60.0)          # in the northbound lane of 2nd Avenue

var play: Node
var cars: Cars
var town: Town
var cmd := Cmd.new()


func _ready() -> void:
	(_go if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


func _start() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")


func _go() -> void:
	_start()
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	cars = play.cars
	town = play.town
	# How much depends on the hour the test happens to run at.
	var due := town.traffic.want
	check(due >= 15 and town.traffic.trips.size() >= due * 0.9, "there is traffic (%d cars, %d due)" % [town.traffic.trips.size(), due])
	var me: Body = play.players.mine()
	me.put(AT + Vector3(5.0, 0.4, 0))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 20.0)
	await get_tree().create_timer(2.0).timeout
	for r: Cars.Row in cars.rows.values():     # wrecks another test left in the same world
		if not r.npc and absf(r.at.x - AT.x) < 5.0 and absf(r.at.z - AT.z) < 90.0:
			cars.remove(r.id)
	await _stands_in_the_road(me)
	await _on_the_roof(me)
	await _crash(me)
	_unsaved()
	await _costs(me)
	await _guest_sees(me)
	await _crawls(me)                  # last: an ambulance with its lights on stirs the traffic up
	Game.to_menu()
	await get_tree().process_frame
	done("TOWN")


## The next car up the avenue has to stop for us.
func _stands_in_the_road(me: Body) -> void:
	me.put(AT + Vector3(0, 0.2, 0))
	var t := _send(28.0)
	check(t != null, "a car comes up the avenue")
	if t == null:
		return
	var nearest := INF
	var rolled := 0.0
	var honked := false
	var r: Cars.Row = cars.rows[t.id]
	for n in 60 * 9:
		await get_tree().physics_frame
		if r.trip == null:
			break
		if r.car != null:
			rolled = maxf(rolled, absf(r.car.wheels[0].omega))
		honked = honked or r.look[16] & Cars.F.HORN != 0
		nearest = minf(nearest, r.at.distance_to(me.at()) - t.length * 0.5)
	if nearest >= 6.0:
		note("%s; in the way: %s" % ["at %s v %.1f stuck %.1f turn %s cleared %s side %.1f" % [t.at, t.v, t.stuck, t.piece.turn, t.cleared, t.side], str(town.traffic._first(t, town.traffic.things, t.aside, 14.0))])
	check(me.mode == Body.Mode.GROUND and nearest > 0.6 and nearest < 6.0, "it stops %.1f m short of us" % nearest)
	check(r.car != null and rolled > 10.0, "it has a car, and its wheels turned")
	check(honked, "and honks")
	me.put(AT + Vector3(5.0, 0.4, 0))
	await get_tree().create_timer(3.0).timeout
	check(r.vel.length() > 2.5, "then it drives on (%.1f m/s)" % r.vel.length())


## A car like the others, `m` behind AT in its lane.
func _send(m: float, kind: String = "normal", model: String = "plover") -> Traffic.Trip:
	var best = null
	for p in town.traffic.ways.lanes:
		var s := preload("res://src/traffic/driver.gd")._nearest(p, AT)
		if (p.at(s)[0] as Vector3).distance_to(AT) < 1.5 and s > m:
			best = [p, s - m]
	if best == null:
		return null
	for k in range(town.traffic.trips.size() - 1, -1, -1):      # a clear lane
		if town.traffic.trips[k].piece == best[0]:
			town.traffic.remove(town.traffic.trips[k])
	var t := town.traffic._start(best[0], best[1], 0.0, model)
	if t != null:
		t.habits = Traffic.Habits.of(kind, town.traffic.rng)
	return t


## We land on the roof of one: this driver stands on the brakes, that one tries to shake us off.
func _on_the_roof(me: Body) -> void:
	for shakes: bool in [false, true]:
		me.rise()
		me.stamina = 1.0
		me.winded = false
		me.put(AT + Vector3(5.0, 0.4, 0))
		var t := _send(34.0, "aggressive" if shakes else "cautious")
		var r: Cars.Row = cars.rows[t.id]
		var was_boarded := [false]
		var on := func(x: Traffic.Trip) -> void:
			was_boarded[0] = true
			x.shakes = shakes
		town.traffic.boarded.connect(on)
		await _until(func() -> bool: return r.car != null and r.vel.length() > 6.0, 6.0)
		cmd = Cmd.new()
		cmd.buttons = Cmd.B.USE
		var shape: Dictionary = Cars.Models.row(r.model).shape
		me.put(r.xf() * Vector3(0, float(shape.height) - float(shape.ride) + 0.05, (float(shape.roof[0]) + float(shape.roof[1])) * 0.5))
		me.velocity = r.vel
		me.fall(Vector3.ZERO, 0.5)
		var stood := 99.0
		var hardest := 0.0
		var fastest := 0.0
		var off := 99.0
		for n in 60 * 13:
			await get_tree().physics_frame
			hardest = minf(hardest, t.a)
			fastest = maxf(fastest, t.v)
			if t.v < 0.3:
				stood = minf(stood, n / 60.0)
			if off > 90.0 and n > 30 and t.rider <= 0.0:
				off = n / 60.0
				if shakes:
					break
			if not shakes and off < 90.0 and n > off * 60.0 + 200:
				break
		town.traffic.boarded.disconnect(on)
		cmd = Cmd.new()
		note("on the roof, shakes %s: stood %.1f s, off %.1f s, brakes %.1f, up to %.1f m/s, now %.1f, strength %.2f, a %s driving a %s" % [shakes, stood, off, hardest, fastest, t.v, me.stamina, t.habits.kind, t.model])
		check(was_boarded[0] and hardest < -6.0, "a driver notices somebody on the roof")
		if shakes:
			check(off > 2.0 and off < 13.0, "this one shakes us off (%.1f s)" % off)
		else:
			check(stood < 5.0 and off < 9.0, "that one stops, and we get off (%.1f, %.1f s)" % [stood, off])
		await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 5.0)


## Whoever is badly hurt gets no further than all fours, and tries to get away on them.
func _crawls(me: Body) -> void:
	me.rise()
	var id: int = play.residents.folk.all[23].id
	var at := AT + Vector3(9.0, 0.4, -14.0)
	me.put(at + Vector3(0, 0.1, 4.0))
	var b: Body = play.strays.lend(id, at, 0.0, Vector3.ZERO, me.at())
	await get_tree().create_timer(0.4).timeout
	play.combat.strike(id, 2, b.at() + Vector3.UP, 78.0, 1)
	await _until(func() -> bool: return b.mode == Body.Mode.DOWN, 1.0)
	for n in 90:
		await get_tree().physics_frame
		if b.mode != Body.Mode.DOWN or b.velocity.length() < 0.05 and n > 45:
			break
	await get_tree().create_timer(0.15).timeout
	if b.mode == Body.Mode.DOWN:
		var seen := Game.people.position(id, Clock.tick_count + 60)
		check(Vector3(seen[0], seen[1], seen[2]).distance_to(b.at()) < 0.1, "and nobody sees them slide away while they lie still (%.2f m)" % Vector3(seen[0], seen[1], seen[2]).distance_to(b.at()))
	var from := b.at()
	var low := 0
	var stood := 0
	for n in 60 * 14:
		await get_tree().physics_frame
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			break
		if b.mode == Body.Mode.GROUND:
			from = b.at() if low == 0 else from
			low += int(b.stance == Body.Stance.PRONE)
			stood += int(b.stance == Body.Stance.STAND)
			if low > 300:
				break
	check(low > 200 and stood == 0, "somebody badly hurt crawls (%d steps, %d on their feet)" % [low, stood])
	check(is_instance_valid(b) and b.at().distance_to(from) > 0.8, "away from us (%.1f m)" % (b.at().distance_to(from) if is_instance_valid(b) else 0.0))


## Into the side of one: it is thrown about like any car, its driver comes to and drives on or gives up.
func _crash(me: Body) -> void:
	me.put(AT + Vector3(5.6, 0.4, 12.0))
	var t := _send(24.0)
	var r: Cars.Row = cars.rows[t.id]
	var hurt := [null]
	cars.hurt.connect(func(x: Cars.Row) -> void: hurt[0] = x)
	await _until(func() -> bool: return r.car != null and r.at.z < AT.z + 14.0, 8.0)
	var at := r.at + r.vel * 0.55
	var ram := cars.add("marquess", 1, Vector3(at.x - 6.6, AT.y + 0.1, at.z), -PI * 0.5)
	await _until(func() -> bool: return ram.car != null, 2.0)
	ram.car.freeze = false
	ram.car.set_physics_process(true)
	ram.car.wake()
	ram.car.linear_velocity = Vector3(12, 0, 0)
	var sideways := 0.0
	for n in 90:
		await get_tree().physics_frame
		sideways = maxf(sideways, absf(r.vel.x))
	check(hurt[0] == r and r.trip == null and town.wrecks.has(r), "a hit takes it off its rails")
	check(sideways > 1.5, "and throws it sideways (%.1f m/s)" % sideways)
	cars.remove(ram.id)
	var hit := r.at
	await _until(func() -> bool: return r.trip != null or (r.pilot != null and bool(r.pilot.gave_up)), 45.0)
	note("the driver %s" % ("is back in the traffic" if r.trip != null else ("gave up" if bool(r.pilot.gave_up) else "is %d m on, looking for a gap" % r.at.distance_to(hit))))
	check(r.trip != null or bool(r.pilot.gave_up) or r.at.distance_to(hit) > 12.0, "its driver drives on, or gives up")


func _unsaved() -> void:
	var there := 0
	for t in town.traffic.trips:
		there += int(Game.state.entities.has(t.id))
	check(there == 0, "traffic isn't in the save")


func _costs(me: Body) -> void:
	town.traffic.want = 150
	while town.traffic.trips.size() < 145:
		town.traffic._start(town.traffic.ways.lanes[randi() % town.traffic.ways.lanes.size()], 20.0, 0.0)
	var list: Array = []
	var parts := [0, 0]
	for n in 240:
		var u := Time.get_ticks_usec()
		town._tick(1.0 / 30.0)
		list.append((Time.get_ticks_usec() - u) / 1000.0)
		u = Time.get_ticks_usec()
		town._in_the_way()
		parts[0] += Time.get_ticks_usec() - u
		u = Time.get_ticks_usec()
		town.traffic.step(0.0001)
		parts[1] += Time.get_ticks_usec() - u
	list.sort()
	note("obstacles %.2f, rules %.2f ms, %d things, %d close" % [parts[0] / 240e3, parts[1] / 240e3, town.traffic.things.size(), town.traffic.trips.filter(func(t: Traffic.Trip) -> bool: return t.close).size()])
	note("%d cars: %.2f ms a tick usually, p95 %.2f" % [town.traffic.trips.size(), list[120], list[228]])
	check(float(list[120]) < 3.0, "%.2f ms" % float(list[120]))
	await get_tree().physics_frame
	me.put(AT + Vector3(5.0, 0.4, 0))


# ------------------------------------------------------------------------------------------------------------ two games
func _guest_sees(me: Body) -> void:
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/town_test.tscn", "--", "guest"])
	await _until(func() -> bool: return play.players.bodies.has(2), 20.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	await get_tree().create_timer(4.0).timeout
	var b0 := int(Net.meter.total.get("cars", 0))
	var track: Dictionary = {}             # tick -> {id: [x, z]}
	var t0 := Time.get_ticks_msec()
	var k0 := Clock.tick_count
	var sent := false
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().physics_frame
		if not sent and Time.get_ticks_msec() - t0 > 14_000:       # after the comparing: one that surely comes by close to them
			sent = _send(60.0) != null
		if not track.has(Clock.tick_count):
			var now := {}
			for t in town.traffic.trips:
				var r: Cars.Row = cars.rows[t.id]
				var p := r.at + r.vel * t.owed
				now[t.id] = [p.x, p.z]
			track[Clock.tick_count] = now
	note("near %d, trips near %d, awake %d" % [cars.near_.size(), cars.near_.filter(func(r: Cars.Row) -> bool: return r.trip != null).size(), cars.near_.filter(func(r: Cars.Row) -> bool: return not r.car.freeze and not r.car.sleeping).size()])
	note("host: %.1f ticks a second, frame %.1f ms, physics %.1f ms; %s" % [(Clock.tick_count - k0) * 1000.0 / (Time.get_ticks_msec() - t0), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, " ".join(Cost.systems().map(func(n: StringName) -> String: return "%s %.2f/%.1f" % [n, Cost.avg(n), Cost.peak(n)]))])
	var kbits := (int(Net.meter.total.get("cars", 0)) - b0) * 8.0 / float(Time.get_ticks_msec() - t0)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if not d is Dictionary:
		check(false, "the guest reports back")
		OS.kill(pid)
		return
	var off: Array = []
	var far: Array = []
	var stalls := 0
	var seen := 0
	for look: Array in d.looks:
		var then: Dictionary = track.get(int(look[0]), {})
		# Its first second and a half: still loading, and what it knows of each car is one old word.
		if not (look[1] as Array).is_empty():
			seen += 1
		if seen <= 12:
			continue
		# Two games on one busy machine: when no word of any car came for half a second, that is the link, not the driving.
		var newest := 0
		for c: Array in look[1]:
			newest = maxi(newest, int(c[3]))
		if int(look[0]) - newest > 15:
			stalls += 1
			continue
		for c: Array in look[1]:
			var id := (Ids.Kind.CAR << Ids.SHIFT) | int(c[0])
			if then.has(id):
				(off if Vector2(float(c[1]) - AT.x, float(c[2]) - AT.z).length() < 130.0 else far).append(Vector2(float(c[1]) - float(then[id][0]), float(c[2]) - float(then[id][1])).length())
	check(stalls * 4 <= (d.looks as Array).size(), "the word gets through (%d of %d looks in a stall)" % [stalls, (d.looks as Array).size()])
	off.sort()
	far.sort()
	if far.size() > 20:
		note("further than 130 m: %.2f m off usually, p95 %.2f" % [far[far.size() / 2], far[int(far.size() * 0.95)]])
	check(off.size() > 150, "%d looks at cars both have" % off.size())
	if off.size() > 0:
		note("the guest's traffic is %.2f m off usually, p95 %.2f; %d cars seen; %.1f kbit/s of cars" % [off[off.size() / 2], off[int(off.size() * 0.95)], int(d.most), kbits])
		check(float(off[int(off.size() * 0.95)]) < 0.8, "in the same places")
	check(int(d.most) > 15, "the guest sees plenty of it")
	check(int(d.drivers) > 0, "with people at the wheel")
	OS.kill(pid)


func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	play = get_tree().current_scene
	cars = play.cars
	play.players.read_input = func() -> Cmd: return cmd
	await _until(func() -> bool: return Streamer.running() and Net.clock.synced and cars.rows.size() > 5, 20.0)
	await get_tree().create_timer(3.0).timeout
	var out := {"looks": [], "most": 0, "drivers": 0}
	for n in 160:
		if n >= 60 and int(out.drivers) > 0:
			break                      # the rest is waiting for one to come by close enough to be drawn
		await get_tree().create_timer(0.15).timeout
		var tick := roundi(play.players.view_tick())
		var list: Array = []
		var there := 0
		var npc := 0
		for r: Cars.Row in cars.rows.values():
			if r.npc and Game.cars.has(r.id):
				there += 1
				npc += int(play.fleet.near.has(r.id))
				var p := Game.cars.position(r.id, tick)
				list.append([Ids.number_of(r.id), p[0], p[2], Game.cars.since(r.id), Game.cars.velocity(r.id).length()])
		if n < 60:
			out.looks.append([tick, list])
		out.most = maxi(out.most, there)
		out.drivers = maxi(out.drivers, npc)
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
