extends "res://tools/tests/smuggle_v0_test.gd"
## The Phase 1 gate: one session from waking up in the safehouse to counting the money, in a world where everything runs.
## Take a job on the pier, load up, a friend joins halfway and gets in, too fast past the State Patrol, a chase, the
## delivery, and the corner store on the way home. The friend is a second process on a bad line (150 ms, 2% lost). Between
## the acts both worlds are compared. Nothing is drawn: the frame rate on real hardware is tools/perf/gate.tscn's job.

const SLICE_OUT := "user://tests/slice.json"
const Holdup := preload("res://src/crime/holdup.gd")
const Ways := preload("res://src/traffic/ways.gd")
const BUDGET := 64.0               # kbit/s to one client on average, docs/ARCHITECTURE.md
const PEAK := 256.0

var _say_: Variant = null          # host: what the friend sees, when asked
var _frames: Array[float] = []
var _bits: Array[float] = []
var _pid := 0
var _t0 := 0
var _second := 0


func _process(delta: float) -> void:
	_frames.append(delta * 1000.0)
	if Net.is_host() and Net.is_ready(2) and Net.meter.seconds != _second:
		_second = Net.meter.seconds
		_bits.append(Net.meter.kbit(2))
		if _bits[-1] > 0.6 * PEAK:       # who talks that much
			note("  %.0f kbit/s after %d s with them:%s" % [_bits[-1], _bits.size(), " ".join(Net.meter_lines())])


func _go() -> void:
	_start()
	DirAccess.remove_absolute(SLICE_OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.smuggling, Game.state.stores, Game.state.lockers, Game.state.props, Game.state.doors]:
		d.clear()
	for kind: int in [Ids.Kind.LOAD, Ids.Kind.CAR]:      # what other tests left standing about
		for id: int in Game.state.entities.of_kind(kind).duplicate():
			Game.state.entities.remove(id)
	Clock.game_s = (floorf(Clock.game_s / Days.DAY / 7.0) + 1.0) * 7.0 * Days.DAY + Days.DAY + 10.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.dye.luck = 0.0                # every dollar is counted here: jeweler_test.gd has the packs
	_t0 = Clock.tick_count
	for o: Object in [runs, police, play.holdup, play.home]:
		o.connect(&"noted", func(what: String, sum: int) -> void: notes.append([what, sum]))
	play.minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Net.calls.on(&"slice", func(_from: int, x: Dictionary) -> void: _say_ = x, true)
	check(Game.host() == OK, "the world is open to others from the start")
	var r := await _wakes()
	await _loads(r)
	await _runs_it(r)
	await _delivers(r)
	await _robs(r)
	_sums_up()
	OS.kill(_pid)
	Game.to_menu()
	await get_tree().process_frame
	done("SLICE")


# ---------------------------------------------------------------------------------------------------------------- the acts
func _wakes() -> Cars.Row:
	var home: Node = play.home
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.6)
	check(home.room.holds(me.at() + Vector3.UP * 0.5), "we wake up in the safehouse")
	check(play.cars.rows.size() > 150 and play.residents.folk.locals == 300, "outside there are %d cars and %d people with a day" % [play.cars.rows.size(), play.residents.lives.size()])
	check(await _walk(home.room.spot([1.6, -1.2]), 0.3) and await _walk(home.room.spot([1.6, 2.5]), 0.5), "and walk out of the door")
	_act("on the pier")
	var r := await _car("marquess")
	me.put(PIER + Vector3(-3, 0.2, 4))
	await _until(func() -> bool: return play.players._stands(me) and r.car != null, 20.0)
	await _job("smokes", 3, 300)
	return r


func _loads(r: Cars.Row) -> void:
	# The friend starts the game now, while we carry cases.
	_frames.clear()
	_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/slice_test.tscn", "--", "joins"])
	var at := [Vector3.INF, 0.0]
	var see := func(peer: int) -> void:
		if peer == 2:
			at[0] = (play.players.bodies[2] as Body).at()
			at[1] = (at[0] as Vector3).distance_to(me.at())
	play.players.entered.connect(see)
	for i in 3:
		check(await _load(r), "case %d goes in the trunk" % (i + 1))
	await _until(func() -> bool: return play.players.bodies.has(2) and Net.is_ready(2), 45.0)
	play.players.entered.disconnect(see)
	check(play.players.bodies.has(2), "a friend joins in the middle of it")
	if not play.players.bodies.has(2):
		return
	check(float(at[1]) < 4.0, "and stands beside us, %.1f m away" % float(at[1]))
	_frames.sort()
	note("our frames meanwhile: p95 %.1f, worst %.1f ms" % [_frames[int(_frames.size() * 0.95)], _frames[-1]])
	check(_frames[-1] < 150.0, "without us noticing (worst frame %.0f ms)" % _frames[-1])
	await _sit(r)
	await _until(func() -> bool: return r.riders.has(1), 30.0)
	check(r.riders.has(1), "they get in next to us")
	await _same("loaded up")


## Past the State Patrol, too fast.
func _runs_it(r: Cars.Row) -> void:
	_act("past the State Patrol")
	var u: Police.Unit = police.units.filter(func(x: Police.Unit) -> bool: return not x.post.is_empty())[0]
	check(u.state == S.POST, "their car stands by the ramp")
	u.force.row.stops.search = 1.0
	notes.clear()
	var way := _streets(r.at, [Vector3(-212, 0, 380), Vector3(-212, 0, 530), Vector3(-67, 0, 440), Vector3(-67, 0, 100), Vector3(-67, 0, -100), Vector3(50, 0, -300), Vector3(50, 0, 0), Vector3(-67, 0, -100)])
	check(way.size() > 100, "there is a way round (%d points)" % way.size())
	var seen := {"stop": false, "chase": false, "most": 0}
	var chase_from := [0]
	var look := func(_dt: float) -> void:
		seen.stop = bool(seen.stop) or police.units.any(func(x: Police.Unit) -> bool: return x.stop != null)      # any patrol on the way may be first
		seen.most = maxi(int(seen.most), police.heat_of(1))
		if not bool(seen.chase) and police.units.any(func(x: Police.Unit) -> bool: return x.state == S.CHASE):
			seen.chase = true
			chase_from[0] = Clock.tick_count
	Clock.tick.connect(look)
	_clear_road(way, 60)               # nobody dawdles in front of us on the first stretch
	var fast := [0.0]
	Clock.tick.connect(func(_dt: float) -> void: fast[0] = maxf(fast[0], r.vel.length()) if is_instance_valid(r) else 0.0)
	await _drive(r, way, 23.0, 100.0, func() -> bool: 
		var t := (Clock.tick_count - int(chase_from[0])) * Clock.DT
		return bool(seen.chase) and (t > 12.0 and police.heat_of(1) == 0 or t > 25.0))      # much longer and they box us in: stops_test's business
	Clock.tick.disconnect(look)
	check(bool(seen.stop) and notes.any(func(x: Array) -> bool: return x[0] == "pull"), "they want us to pull over")
	check(bool(seen.chase) and int(seen.most) > 0, "we don't, and it is a chase (heat %d)" % int(seen.most))
	note("%.0f m/s at most" % float(fast[0]))
	var free: bool = police.heat_of(1) == 0
	note("%s, at %s, %s" % ["lost them ourselves" if free else "still after us, called off by the test", me.at().round(), notes])
	if not free:
		for c in police.cases():
			police._end(c, false)
	check(me.mode == Body.Mode.RIDE and loads.aboard(r.id).size() == 3 and r.riders.has(1), "we are still in the car, with three cases and a friend (mode %d, %d cases, riders %s)" % [me.mode, loads.aboard(r.id).size(), r.riders])
	await _same("after the chase")


func _delivers(r: Cars.Row) -> void:
	_act("the delivery")
	# They have our car on file now, and any patrol that sees it is after us again. Right, but police_v0_test's business.
	for c in police.cases():
		police._end(c, false)
	police.amnesty()
	await _until(func() -> bool: return not runs.runs.is_empty() and int(runs.runs[0].van) != 0, 10.0)
	if runs.runs.is_empty() or int(runs.runs[0].van) == 0:
		check(false, "the buyer waits")
		return
	var van: Cars.Row = play.cars.rows[int(runs.runs[0].van)]
	notes.clear()
	# Wherever the chase left us, maybe nose to nose with a patrol car: from a lane a few blocks south of the van.
	for u in police.units:
		if not u.post.is_empty():
			continue
		u.ask = 1e9                    # nobody new from the station either
		if u.row != null:
			for o in u.crew:
				police._take_away(o)
			if u.row.trip != null:
				play.town.traffic.remove(u.row.trip)
			var id := u.id
			police._lose(u)
			play.cars.remove(id)
			u.ask = 1e9
	var lane: Array = police._lane_near(Vector3(-67, 5, 300), false)
	var on: Array = lane[0].at(float(lane[1]))
	play.cars.put(r, (on[0] as Vector3) + Vector3.UP * (float(Cars.Models.row(r.model).shape.ride) + 0.15), Quaternion(Vector3.UP, atan2(-(on[1] as Vector3).x, -(on[1] as Vector3).z)))
	await _wait(1.0)
	var way := _streets(r.at, [Vector3(-67, 0, 100), Vector3(-67, 0, van.at.z)])
	_clear_road(way, way.size())
	play.town.set_busy(0.0)
	await _drive(r, way, 13.0, 100.0, func() -> bool: return r.at.distance_to(van.at) < 16.0)
	if r.at.distance_to(van.at) > 25.0:
		note("got to %s of %s, %s" % [r.at.round(), van.at.round(), notes])
		_near(r)
	check(r.at.distance_to(van.at) < 25.0, "we get to the buyer's van at %s" % van.at.round())
	r.car.linear_velocity = Vector3.ZERO
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 5.0)
	for c in police.cases():
		police._end(c, false)
	var had := [Wallet.has(1), Wallet.has(2)]
	for i in 3:
		me.put(r.xf() * (Loads.behind(r.model) + Vector3(0, 0.1, 0.25)))
		await _wait(0.4)
		await _face(r.at)
		await _press(Cmd.B.USE)
		me.put(van.xf() * (Loads.behind(van.model) + Vector3(0, 0.1, 0.25)))
		await _wait(0.4)
		await _face(van.at)
		await _press(Cmd.B.USE)
	await _wait(1.0)
	var got := [Wallet.has(1) - int(had[0]), Wallet.has(2) - int(had[1])]
	check(runs.job.is_empty() and int(got[0]) > 60 and absi(int(got[0]) - int(got[1])) <= 1, "all three delivered, $%d each" % int(got[0]))
	play.town.set_busy(1.0)
	await _same("paid")


func _robs(r: Cars.Row) -> void:
	_act("the store")
	var holdup: Holdup = play.holdup
	var store: Holdup.Store = holdup.stores[0]
	if r.riders.has(1):
		(play.players.bodies[2] as Body)._step_down()
	me.put(store.room.spot([-3.6, 0.1, -2.7]))
	(play.players.bodies[2] as Body).put(store.room.spot([-2.4, 0.1, -2.4]))
	await _until(func() -> bool: return play.players._stands(me) and store.clerk != null, 25.0)
	check(store.clerk != null, "someone is at the register")
	if store.clerk == null:
		return
	me.arms.take("harbor_9", 10, 20)
	cmd.slot = me.arms.has("harbor_9")
	await _wait(0.8)
	var aim := func(_dt: float) -> void:
		if store.clerk == null:
			return
		var to: Vector3 = store.clerk.at + Vector3.UP * 1.2 - (me.at() + Vector3.UP * 1.45)
		cmd.yaw = atan2(-to.x, -to.z)
		cmd.aim_yaw = cmd.yaw
		cmd.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		cmd.aim_pitch = cmd.pitch
	Clock.tick.connect(aim)
	cmd.buttons = Cmd.B.AIM
	await _until(func() -> bool: return store.phase != Holdup.P.QUIET, 5.0)
	if store.phase == Holdup.P.QUIET:
		note("clerk %s, at %s mode %d; we are at %s mode %d, gun %s aims %s, points %s" % [store.clerk != null, store.clerk.at if store.clerk != null else Vector3.ZERO, store.clerk.mode if store.clerk != null else -1,
			me.at(), me.mode, me.arms.armed(), me.aiming, store.clerk != null and Holdup._points_at(me, store.clerk.at)])
	check(store.phase != Holdup.P.QUIET, "a gun, and it is a robbery")
	store.how = Holdup.How.COMPLY       # which of the three they do is holdup_test's business
	await _until(func() -> bool: return store.phase == Holdup.P.BAG, 25.0)
	check(store.phase == Holdup.P.BAG, "the bag is on the counter (%s)" % Holdup.P.keys()[store.phase])
	Clock.tick.disconnect(aim)
	cmd = Cmd.new()
	await _wait(0.6)
	var had := Wallet.has(1)
	await _face(store.room.spot(store.room.row.bag))
	await _press(Cmd.B.USE)
	await _wait(0.4)
	cmd.hands = Cmd.H.RELOAD            # out of the bag, into the pocket
	await _wait(0.1)
	cmd.hands = 0
	await _until(func() -> bool: return Wallet.has(1) > had, 2.0)
	check(Wallet.has(1) > had, "$%d from the register" % (Wallet.has(1) - had))
	await _same("after the store")


func _sums_up() -> void:
	var s := (Clock.tick_count - _t0) * Clock.DT
	_bits.sort()
	var sum := 0.0
	for b in _bits:
		sum += b
	var avg := sum / maxf(_bits.size(), 1.0)
	var all: Array = Net.meter.total.keys().filter(func(k: Variant) -> bool: return k is String)
	all.sort_custom(func(a: String, b: String) -> bool: return Net.meter.total[a] > Net.meter.total[b])
	note("sent in all: " + ", ".join(all.map(func(k: String) -> String: return "%s %.0f KB" % [k, Net.meter.total[k] / 1000.0])))
	note("%.0f s of play. To the friend %.1f kbit/s on average, p95 %.1f, %.1f at most" % [s, avg, _bits[int(_bits.size() * 0.95)] if not _bits.is_empty() else 0.0, _bits[-1] if not _bits.is_empty() else 0.0])
	check(_bits.size() > 60 and avg < BUDGET and _bits[-1] < PEAK, "inside the budget of %.0f, %.0f at most" % [BUDGET, PEAK])
	check(Net.players.has(2), "and they are still with us")


# ------------------------------------------------------------------------------------------------------------- both worlds
## What everybody must agree on, exactly, and what may be a moment behind.
func _world() -> Dictionary:
	var open: Array = []
	for i in play.doors.list.size():
		if absf(play.doors.list[i].goal) > 0.01 or play.doors.list[i].flags != play.doors.list[i].was:
			open.append([i, snappedf(play.doors.list[i].goal, 0.1), play.doors.list[i].flags])
	var cargo: Array = []
	for id: int in loads.manifest:
		cargo.append([id, loads.manifest[id]])
	cargo.sort()
	var stores: Array = []
	for i in play.holdup.stores.size():
		stores.append([i, int(play.holdup.stores[i].phase), bool(play.holdup.stores[i].empty)])
	var same := [Game.state.name, Game.state.rng.world_seed, open, cargo, stores, play.weather.kind]
	var stand := {}                    # parked round us both
	for c: Cars.Row in play.cars.rows.values():
		if c.vel.length() < 0.05 and c.riders.is_empty() and not c.npc and c.at.distance_to(me.at()) < 70.0:
			stand[str(c.id)] = [c.model, c.color, snappedf(c.at.x, 0.01), snappedf(c.at.z, 0.01)]
	return {"same": str(same), "hash": str(same).hash(), "stand": stand, "hour": Clock.game_s, "tick": Clock.tick_count, "x": me.at().x, "z": me.at().z}


## Asks until the friend's world says the same as ours: what is on its way needs a moment.
func _same(when: String) -> void:
	var theirs := {}
	var ours := {}
	var bad := ""
	for n in 12:
		_say_ = null
		Net.calls.send(&"slice", {}, 2)
		ours = _world()
		await _until(func() -> bool: return _say_ != null, 2.0)
		if _say_ == null:
			bad = "no answer"
			continue
		theirs = _say_
		bad = ""
		if int(theirs.hash) != int(ours.hash):
			bad = "\n   here  %s\n   there %s" % [ours.same, theirs.same]
		var wrong := 0
		for id: String in ours.stand:
			var a: Array = ours.stand[id]
			if not (theirs.all as Dictionary).has(id):
				wrong += 1
				continue
			var b: Array = theirs.all[id]
			if a[0] != b[0] or a[1] != b[1] or absf(float(a[2]) - float(b[2])) > 0.3 or absf(float(a[3]) - float(b[3])) > 0.3:
				wrong += 1
		if wrong > 0:
			bad += " %d of %d parked cars" % [wrong, ours.stand.size()]
		if absf(float(theirs.hour) - Clock.game_s) > 45.0:
			bad += " the clock, %.0f s" % (float(theirs.hour) - Clock.game_s)
		if bad == "":
			break
		await _wait(0.5)
	check(bad == "", "both worlds are the same %s: %08x, %d parked cars%s" % [when, int(ours.hash), (ours.get("stand", {}) as Dictionary).size(), "" if bad == "" else ". NOT: " + bad])


# ---------------------------------------------------------------------------------------------------------------- the friend
func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	Net.calls.on(&"slice", func(_from: int, _x: Dictionary) -> void:
		var w := _world()
		w["all"] = {}
		for c: Cars.Row in play.cars.rows.values():
			w.all[str(c.id)] = [c.model, c.color, snappedf(c.at.x, 0.01), snappedf(c.at.z, 0.01)]
		Net.calls.send(&"slice", w, 1))
	# Into the car the host sits in, on the other side.
	var r: Cars.Row = null
	while r == null:
		await _wait(0.2)
		for o: Cars.Row in play.cars.rows.values():
			if o.riders.get(0, 0) == 1:
				r = o
	for n in 4:
		var off := r.xf().affine_inverse() * me.at()
		if off.x < 1.4:                # round the corner of the car, not into it
			await _walk(r.xf() * Vector3(1.7, 0, maxf(off.z, 3.2)), 0.4, 6.0)
		await _walk(r.xf() * Vector3(1.5, 0, 0.1), 0.3, 8.0)
		await _face(r.at)
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return me.mode == Body.Mode.RIDE, 3.0)
		if me.mode == Body.Mode.RIDE:
			break
	while Net.active:
		await _wait(1.0)
	get_tree().quit()


# ------------------------------------------------------------------------------------------------------------------- help
func _act(what: String) -> void:
	note("%s, after %.0f s" % [what, (Clock.tick_count - _t0) * Clock.DT])


## Points along the lanes, through every place in `to`, the way the traffic would go. As _drive wants them.
func _streets(from: Vector3, to: Array) -> Array:
	var out: Array = []
	var ways: Ways = play.town.traffic.ways
	var end: Array = police._lane_near(from, false)
	if end.is_empty():
		return out
	var p: Ways.Piece = end[0]
	var s := float(end[1]) + 8.0
	for goal: Vector3 in to:
		var next: Array = police._lane_near(goal, false)
		if next.is_empty():
			continue
		var list: PackedInt32Array = play.town.graph.route(p.lane, (next[0] as Ways.Piece).lane)
		if list.is_empty():
			next = police._lane_near(goal, true, next[0])
			if next.is_empty():
				continue
			list = play.town.graph.route(p.lane, (next[0] as Ways.Piece).lane)
		for l in list:
			var q: Ways.Piece = ways.by_lane.get(l)
			if q == null or q == p:
				continue
			_along(p, s, p.length, out)
			for t: Ways.Piece in p.next:
				if t.turn and t.to == q:
					_along(t, 0.0, t.length, out)
					break
			p = q
			s = 0.0
		_along(p, s, float(next[1]), out)
		s = maxf(s, float(next[1]))
	return out


static func _along(p: Ways.Piece, a: float, b: float, out: Array) -> void:
	var s := a
	while s < b:
		var at: Vector3 = p.at(s)[0]
		out.append([at.x, at.z])
		s += 4.0


## The test's driver sees no other cars, so the ones in its way go first.
func _clear_road(way: Array, n: int) -> void:
	for o: Cars.Row in play.cars.rows.values():
		if o.keep or not o.riders.is_empty():
			continue
		for i in mini(n, way.size()):
			if Vector2(o.at.x - float(way[i][0]), o.at.z - float(way[i][1])).length() < (3.0 if o.trip == null else 12.0):
				play.cars.remove(o.id)
				break


func _near(r: Cars.Row) -> void:
	for x: Police.Unit in police.units:
		if x.row != null and x.row.at.distance_to(r.at) < 60.0:
			note("police %s for %.0f s at %s, for %s, stop %s, crew %s" % [S.keys()[x.state], x.t, x.row.at.round(), "nothing" if x.case == null else x.case.what, x.stop != null, x.crew.map(func(o: Object) -> String: return "in" if o.body == null else str(o.body.at().round()))])
	for o: Cars.Row in play.cars.rows.values():
		if o != r and o.at.distance_to(r.at) < 9.0:
			note("in the way? a %s at %s, trip %s, npc %s, speed %.1f" % [o.model, o.at.round(), o.trip != null, o.npc, o.vel.length()])
