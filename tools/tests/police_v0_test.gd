extends "res://tools/tests/test_base.gd"
## The police in the real game (src/police/police.gd): a robbery nobody saw, one somebody saw, giving up, getting away, a
## shootout, a car chase, and a guest who sees all of it. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Minds := preload("res://src/pop/minds.gd")
const Police := preload("res://src/police/police.gd")
const Officer := preload("res://src/police/officer.gd")
const Book := preload("res://src/police/book.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const OUT := "user://tests/police.json"
const AT := Vector3(-70, 5.2, 70)              # 1st Avenue, in the middle of a block
const M := Residents.M
const S := Police.S

var play: Node
var folk: Residents
var minds: Minds
var police: Police
var me: Body
var cmd := Cmd.new()
var calls: Array = []
var notes: Array = []
var lines: Array = []
var heats: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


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
	Game.state.people.clear()
	Game.state.cash.clear()
	Game.state.police.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	minds = play.minds
	police = play.police
	police.noted.connect(func(what: String, sum: int) -> void: notes.append([what, sum]))
	minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Events.crime_reported.connect(func(c: Dictionary) -> void: calls.append(c))
	Events.heat_changed.connect(func(peer: int, _agency: int, h: int) -> void: heats.append([peer, h]))
	me = play.players.mine()
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.5)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["beat", _beat], ["alone", _alone], ["seen", _seen], ["caught", _caught], ["away", _away], ["chase", _chase], ["guns", _guns], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			await (p[1] as Callable).call()
	note("police %.3f ms a frame now, %.3f at most; officers %.3f, %.3f" % [Cost.avg(&"police"), Cost.peak(&"police"), Cost.avg(&"officers"), Cost.peak(&"officers")])
	Game.to_menu()
	await get_tree().process_frame
	done("POLICE_V0")


# ------------------------------------------------------------------------------------------------------------------ help
## Nobody on the street near us, no case open, every car on its beat and away from here.
func _calm(at: Vector3 = AT) -> void:
	cmd = Cmd.new()
	(play.combat.wounds[Players.id_of(1)] as Object).mend()
	for c in police.cases():
		police._end(c, false)
	police.amnesty()
	if me.mode == Body.Mode.RIDE:
		me._step_down()
	me.velocity = Vector3.ZERO
	me.put(at)
	for i in range(1, me.arms.carried.size()):
		me.arms.carried[i] = {}
	me.arms.cur = 0
	for l: Residents.Life in folk.out.values():
		if l.at.distance_to(at) < 170.0:
			folk._vanish(l)
			l.mode = M.IN
			l.plan = [l.plan[-1]] as Array[Days.Step]
			l.plan[0].until = Clock.game_s + Days.DAY * 20.0
			l.k = 0
	for slot: int in minds.memory.store.keys():
		minds.memory.forget(slot)
	minds._recent.clear()
	minds._calls.clear()
	calls.clear()
	notes.clear()
	lines.clear()
	for u in police.units:             # start over, far from here
		if u.row != null and (u.state != S.BEAT or u.row.trip == null or u.row.at.distance_to(at) < 130.0):
			for o in u.crew:
				police._take_away(o)
			var id := u.id
			police._lose(u)
			play.town.wrecks.erase(play.cars.rows.get(id))
			play.cars.remove(id)
		if u.row == null:
			for n in 80:
				var p: Object = police._on_beat(u)
				if p != null and p.length > 30.0 and (p.at(p.length * 0.5)[0] as Vector3).distance_to(at) > 180.0 and police._man(u, play.town.send_out("patrol", p, p.length * 0.5, 120.0)):
					break
	await _until(func() -> bool: return play.players._stands(me), 20.0)
	await _wait(0.6)
	heats.clear()


func _stage(slot: int, at: Vector3, yaw: float, traits: Dictionary) -> Residents.Life:
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._work(l, -1)
	folk._leave_seat(l)
	minds.hush(l)
	var s := Days.Step.new()
	s.act = Days.Act.STROLL
	s.place = folk.walks.nearest(at)
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]]
	l.k = 0
	l.fled = false
	l.scared = 0.0
	l.nerve = -1.0
	l.held = 0.0
	l.gesture = 0
	l.gaze_t = 0.0
	folk._arrive(l)
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.at = at
	l.yaw = yaw
	l.look = yaw
	for t: String in ["social", "calm", "brave", "honest", "greedy", "restless"]:
		l.one.traits[t] = float(traits.get(t, 0.5))
	folk._rank(l)
	minds._mood.erase(l)
	return l


func _on_foot() -> Array:
	var out: Array = []
	for u in police.units:
		for o in u.crew:
			if o.body != null:
				out.append(o)
	return out


func _closest() -> float:
	var d := INF
	for u in police.units:
		if u.row != null:
			d = minf(d, u.row.at.distance_to(me.at()))
	return d


# ----------------------------------------------------------------------------------------------------------------- parts
func _beat() -> void:
	check(police.units.filter(func(u: Object) -> bool: return u.force.n == 0).size() == 4 and police.units.all(func(u: Object) -> bool: return u.row != null), "four cars are out there")
	var was := police.units.map(func(u: Object) -> Vector3: return u.row.at)
	await _wait(12.0)
	var moved := 0
	for i in 4:
		moved += int(police.units[i].row != null and police.units[i].row.at.distance_to(was[i]) > 15.0)
	check(moved >= 3, "and drive about (%d moved)" % moved)
	check(police.units.all(func(u: Object) -> bool: return u.row == null or u.row.windows & Cars.BEACON == 0), "without lights")


func _alone() -> void:
	await _calm()
	minds.deed("carjacking", Players.id_of(1), me.at())
	await _wait(14.0)
	check(calls.is_empty() and police.book.cases.is_empty() and heats.is_empty(), "nobody saw it: nobody comes")


## A carjacking with one honest witness: the call, the car, the officers.
func _robbery(what: String = "carjacking") -> Object:
	var l := _stage(10, me.at() + Vector3(7.5, 0.0, -6.0), 0.0, {"honest": 1.0, "brave": 0.7})
	l.yaw = atan2(l.at.x - me.at().x, l.at.z - me.at().z)
	l.look = l.yaw
	minds.deed(what, Players.id_of(1), me.at())
	await _until(func() -> bool: return not calls.is_empty(), 50.0)
	return l


func _seen() -> void:
	await _calm()
	var far := _closest()
	var l: Object = await _robbery()
	check(calls.size() == 1, "a witness calls it in")
	await get_tree().physics_frame
	check(police.book.cases.size() == 1 and police.heat_of(1) == 0 or police.heat_of(1) == 2, "that makes a case")
	var c: Book.Case = police.book.cases[0] if not police.book.cases.is_empty() else null
	if c == null:
		return
	# Out of sight, to watch them come.
	var spawned := INF
	var jump := 0.0
	var lights := false
	var last := {}
	var top := 0.0
	var t0 := Clock.tick_count
	while c.here < 0.0 and (Clock.tick_count - t0) * Clock.DT < 130.0:
		await get_tree().physics_frame
		for u in police.units:
			if u.row == null:
				continue
			if not last.has(u.id):
				if t0 != Clock.tick_count and last.size() >= 4:
					spawned = minf(spawned, u.row.at.distance_to(me.at()))
			else:
				jump = maxf(jump, (last[u.id] as Vector3).distance_to(u.row.at))
			last[u.id] = u.row.at
			if u.case == c and OS.get_cmdline_user_args().has("trace") and Engine.get_physics_frames() % 60 == 0:
				var t: Object = u.row.trip
				print("   %s %s v %.1f a %.1f lane %d s %.0f/%.0f side %.1f/%.1f cleared %s turn %.1f goal %.0f near %s" % [S.keys()[u.state], u.row.at.round(), u.row.vel.length(), t.a if t else 0.0, t.piece.lane if t else -9, t.s if t else 0.0, t.piece.length if t else 0.0, t.side if t else 0.0, t.aside if t else 0.0, t.cleared if t else false, t.turn.speed if t and t.turn else 0.0, t.goal if t else 0.0, t.close if t else false])
			if u.case == c:
				lights = lights or u.row.windows & 96 == 96
				top = maxf(top, u.row.vel.length())
	note("the closest car was %.0f m away; there after %.1f s, up to %.0f mph" % [far, c.here - c.opened, top * 2.237])
	check(c.here >= 0.0 and c.here - c.opened >= float(police.agency.arrive[0]) and c.here - c.opened <= float(police.agency.arrive[1]), "a car gets there in time (%.1f s)" % (c.here - c.opened))
	check(jump < 2.5 and spawned > 60.0, "on the road all the way (%.2f m at most between two steps)" % jump)
	check(lights, "with lights and siren")
	await _wait(2.5)
	check(_on_foot().size() >= 2, "two officers get out (%d)" % _on_foot().size())
	check(police.heat_of(1) == 2, "and know who they want: heat %d" % police.heat_of(1))
	check(bool(police.me.seen) and int(police.me.heat) == 2, "the player is told they are seen")
	check(l != null, "")


## Standing still with empty hands: cuffs, a fine, the station.
func _caught() -> void:
	if _on_foot().is_empty():
		await _calm()
		await _robbery()
	Game.state.cash[Wallet.key_of(1)] = 240
	me.arms.take("harbor_9", 10, 20)
	me.arms.cur = 0
	cmd.slot = 0
	await _until(func() -> bool: return notes.any(func(n: Array) -> bool: return n[0] == "arrested"), 120.0)
	check(notes.any(func(n: Array) -> bool: return n[0] == "arrested"), "they put the cuffs on")
	check(notes.has(["arrested", 240]) and Wallet.has(1) == 0, "$180 of it is the fine, the rest is evidence ($%d left, %s)" % [Wallet.has(1), notes])
	check(me.arms.has("harbor_9") == 0, "and the gun")
	var id := Players.id_of(1)
	var screen: Object = play.hud.busted
	check(screen.on() and screen.visible, "BUSTED has the screen")
	var w: RefCounted = play.combat.wounds[id]
	w.hurt(1, 500.0)
	check(w.health > 99.0, "nothing hurts us in cuffs")
	var says: Dictionary = Minds.worn(id).duplicate()
	await _wait(1.0)                   # and somebody who calls it in only now
	police.book.report({"what": "robbery", "x": me.at().x, "y": me.at().y, "z": me.at().z, "desc": says, "car": {}}, Police.now())
	police.forces[1].book.put_on_file("robbery", 2, says, {}, [], me.at(), Clock.game_s)
	check(lines.any(func(x: Array) -> bool: return Officer.is_one(int(x[0]))), "they say something about it")
	await _until(func() -> bool: return notes.any(func(n: Array) -> bool: return n[0] == "out"), 10.0)
	check(screen.dark() == 1.0, "it is dark while we are moved")
	await _wait(0.4)
	check(me.at().distance_to(police.forces[0].door) < 4.0 and me.mode == Body.Mode.GROUND, "out of the station's door (%.0f m)" % me.at().distance_to(police.forces[0].door))
	check(police.heat_of(1) == 0 and police.book.cases.is_empty(), "with nothing left against us")
	check(police.forces.all(func(f: Object) -> bool: return f.book.on_file(says, {}).is_empty()), "with no agency")
	check(not w.safe, "and we can be hurt again")
	await _until(func() -> bool: return not screen.visible, 12.0)
	check(not screen.visible and not screen.on(), "and it is light again")
	await _until(func() -> bool: return _on_foot().is_empty(), 60.0)
	check(_on_foot().is_empty(), "the officers get back in")
	await _until(func() -> bool: return police.units.all(func(u: Object) -> bool: return u.state in [S.LOST, S.POST] or u.row != null and u.row.trip != null), 40.0)
	check(police.units.all(func(u: Object) -> bool: return u.state in [S.LOST, S.POST] or u.row.trip != null and u.row.windows & 96 == 0), "and everyone drives on")


## Nothing on the head: a cap is enough for a short look not to give a face (src/clothing/masks.gd).
func _bare() -> void:
	var id := Players.id_of(1)
	var w := Clothes.wear(id).duplicate()
	for slot in [Outfit.HEAD, Outfit.EYES, Outfit.FACE, Outfit.HELMET]:
		w[slot * 3] = 0
	Clothes.sets[id] = w


## Seen, then out of sight and away.
func _away() -> void:
	await _calm()
	_bare()
	await _robbery()
	await _until(func() -> bool: return police.heat_of(1) == 2 and bool(police.me.seen), 120.0)
	check(police.heat_of(1) == 2, "they come and see us")
	var c: Book.Case = police.book.cases[0] if not police.book.cases.is_empty() else null
	if c == null:
		return
	# Another car may be on its way there from anywhere: to where the closest one is farthest off.
	var to := Vector3(50, 13.2, -360)
	var most := 0.0
	for p: Vector3 in [Vector3(50, 13.2, -360), Vector3(50, 13.2, 330), Vector3(-195, 4.2, -330), Vector3(-195, 4.2, 330)]:
		var least := INF
		for e: Array in police._eyes():
			least = minf(least, (e[2] as Vector3).distance_to(p))
		if least > most:
			most = least
			to = p
	me.put(to)
	await _until(func() -> bool: return c.state == Book.State.SEARCH, 8.0)
	check(c.state == Book.State.SEARCH, "out of sight they start to look")
	await _until(func() -> bool: return police.heat_of(1) == 0, 60.0)
	check(c.why == "lost" and notes.any(func(n: Array) -> bool: return n[0] == "lost"), "after a while they give up (%s)" % c.why)
	check(police.heat_of(1) == 0 and police.book.files.size() == 1, "and put it on file")
	var f: Dictionary = police.book.files[0] if not police.book.files.is_empty() else {}
	note("on file: %s" % [f])
	check(int(f.get("warrant", 0)) == 2 and int(f.get("face", 0)) != 0, "with a warrant and a face")


## We drive off in a car, round the blocks, with one of them behind us.
func _chase() -> void:
	await _calm()
	for id: int in play.cars.rows.keys():      # wrecks an earlier test left on the way round
		var o: Cars.Row = play.cars.rows[id]
		var on_it := (absf(o.at.x + 70.0) < 5.0 or absf(o.at.x - 50.0) < 5.0) and absf(o.at.z) < 145.0 or absf(absf(o.at.z) - 140.0) < 4.0 and o.at.x > -76.0 and o.at.x < 56.0
		if o.trip == null and on_it and not police.units.any(func(u: Object) -> bool: return u.row == o):
			play.cars.remove(id)
	var r: Cars.Row = play.cars.add("plover", 1, Vector3(-72.0, 5.02, 40.0), 0.0)
	play.town.set_busy(0.25)
	me.put(r.xf() * Vector3(-1.4, 0.2, 0.0))
	await _until(func() -> bool: return r.car != null, 5.0)
	await _wait(0.5)
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.2)
	cmd.buttons = 0
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
	check(me.mode == Body.Mode.RIDE and me.spot == 0, "we sit at the wheel")
	var p := Pilot.new()
	p.world = play.world
	p.top = 17.0
	p.laps = true
	for q: Array in [[-68, 15], [-68, -110], [-60, -138], [-30, -138], [30, -138], [48, -130], [48, -110], [48, 110], [40, 138], [10, 138], [-50, 138], [-68, 128], [-68, 110]]:
		p.points.append(Vector3(q[0], 0, q[1]))
	var hold := [true]                 # wait for them, then off
	play.cars.read_drive = func(c: Object) -> Dictionary:
		if hold[0]:
			return {"steer": 0.0, "throttle": 0.0, "brake": 1.0, "handbrake": 0.0, "clutch": 1.0, "keys": false}
		p.drive(c, 1.0 / 60.0)
		return {"steer": c.steer_input, "throttle": c.throttle_input, "brake": c.brake_input, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	var c := police.book.report({"what": "carjacking", "x": r.at.x, "y": r.at.y, "z": r.at.z, "desc": {}, "car": {"model": r.model, "color": r.color}}, police.now())
	# One of them comes up the street behind us. (Whoever is sent may come from ahead and box us in: that is an arrest, not a chase.)
	play.town.set_busy(0.0)
	var patrol: Cars.Row = play.cars.add("patrol", 1, r.at + Vector3(4.0, 0.3, 30.0), 0.0)
	patrol.npc = true
	await _until(func() -> bool: return patrol.car != null, 5.0)
	await _wait(0.5)
	police._lose(police.units[0])
	police._man(police.units[0], patrol)
	hold[0] = false
	await _until(func() -> bool: return r.vel.length() > 8.0, 8.0)      # someone who stands still is walked up to
	(patrol.car as RigidBody3D).linear_velocity = Vector3(0, 0, -11)
	police._witness(police.forces[0], "carjacking", Players.id_of(1), me, r.at, 0, 0.9)
	police._assign(police.units[0], police.book.case_of(Players.id_of(1)))
	var chased := 0.0
	var close := 0.0
	var on := 0.0
	var t0 := Clock.tick_count
	while (Clock.tick_count - t0) * Clock.DT < 75.0 and me.mode == Body.Mode.RIDE and close < 25.0:
		await get_tree().physics_frame
		var after := police.units.filter(func(u: Object) -> bool: return u.row != null and u.state == S.CHASE)
		if not after.is_empty():
			chased += 1.0 / 60.0
			if after.any(func(u: Object) -> bool: return u.row.at.distance_to(r.at) < 45.0):      # whichever of them is closest
				close += 1.0 / 60.0
		if int(police.me.heat) >= 2:
			on += 1.0 / 60.0
		if (Clock.tick_count - t0) % 300 == 0 and Engine.get_physics_frames() % 2 == 0:
			note("%d s: us %s %.0f m/s, %s" % [(Clock.tick_count - t0) / 30, r.at.round(), r.vel.length(), ", ".join(police.units.map(func(u: Object) -> String: return "%s %.0f m %.0f m/s" % [S.keys()[u.state], u.row.at.distance_to(r.at), u.row.vel.length()] if u.row != null else "none"))])
	check(chased > 5.0, "they chase us by car (%.0f s)" % chased)
	check(close > 5.0, "and keep up (%.0f s within 45 m)" % close)
	check(on > 8.0, "heat stays on (%.0f s)" % on)
	play.cars.read_drive = play.drive.read
	play.town.set_busy(1.0)


## We shoot at them: they shoot back, and one of them dies.
func _guns() -> void:
	await _calm(AT)
	await _robbery("killing")
	await _until(func() -> bool: return police.heat_of(1) == 3 and not _on_foot().is_empty(), 120.0)
	check(police.heat_of(1) == 3 and not _on_foot().is_empty(), "a killing is heat 3 (%d)" % police.heat_of(1))
	if _on_foot().is_empty():
		return
	me.arms.take("harbor_9", 10, 60)
	cmd.slot = me.arms.has("harbor_9")
	var shots: Array = []
	var on_shot := func(id: int, _g: String, _f: Vector3, _r: PackedVector3Array, _m: bool) -> void:
		if Officer.is_one(id):
			shots.append(id)
	play.combat.shot.connect(on_shot)
	var id := Players.id_of(1)
	var w: Object = play.combat.wounds[id]
	var t0 := Clock.tick_count
	var least := 100.0
	while (Clock.tick_count - t0) * Clock.DT < 40.0 and least > 60.0:
		await get_tree().physics_frame
		least = minf(least, w.health)
	var took := (Clock.tick_count - t0) * Clock.DT
	note("%d shots in %.0f s, health down to %.0f" % [shots.size(), took, least])
	check(shots.size() >= 2 and least < 100.0, "they shoot, and hit")
	check(took > 1.0 and least > 0.0, "but there is time to react")
	w.mend()
	var o: Officer = _on_foot()[0] if not _on_foot().is_empty() else null
	if o != null:
		var row: Cars.Row = o.unit.row
		play.combat._land(id, o.id, 1, o.body.at() + Vector3.UP * 1.2, 300.0, true, false)
		await _wait(0.4)
		check(o.dead and police.heat_of(1) == 4, "one of them goes down: heat 4 (%d)" % police.heat_of(1))
		check(row != null, "")
	w.mend()
	play.combat.shot.disconnect(on_shot)
	play.combat._land(police.units[0].crew[0].id if not police.units[0].crew.is_empty() else 1, id, 1, me.at(), 500.0, true, false)
	await _wait(0.5)
	check(police.heat_of(1) == 0, "once we are down it is over")
	await _wait(6.0)


func _guest_sees() -> void:
	await _calm()
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/police_v0_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	me.put(AT + Vector3(0, 0, 60))     # in the way of who comes from there, too
	b.put(AT + Vector3(0, 0.1, 0))
	await _wait(3.0)
	var l := _stage(10, b.at() + Vector3(7.5, 0, -6.0), 0.0, {"honest": 1.0, "brave": 0.7})
	l.yaw = atan2(l.at.x - b.at().x, l.at.z - b.at().z)
	l.look = l.yaw
	minds.deed("carjacking", Players.id_of(2), b.at())
	var t0 := Time.get_ticks_msec()
	police.freed.connect(func(id: int) -> void:       # and a while later they are shot
		await _wait(4.0)
		play.combat._land(0, id, 0, play.players.bodies[2].at() + Vector3.UP, 500.0, true, false))
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 170_000:
		await get_tree().physics_frame
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.heat) == 2 and police.heat_of(1) == 0, "the guest's heat is the guest's alone")
	check(bool(x.lights) and int(x.officers) >= 2, "they see the lights and %d officers" % int(x.officers))
	check(bool(x.seen) and float(x.cuff) > 0.3, "and that they are seen, and the cuffs going on (%.1f)" % float(x.cuff))
	check(bool(x.died) and bool(x.light), "shot: LIGHTS OUT for them, and light again")
	check(String(x.note) == "arrested" and float(x.door) < 6.0, "and get arrested like anyone (%s, %.0f m from the station)" % [x.note, x.door])


func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	play = get_tree().current_scene
	police = play.police
	police.noted.connect(func(what: String, _sum: int) -> void: notes.append(what))
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	var x := {"heat": 0, "lights": false, "officers": 0, "note": "", "door": 999.0, "cuff": 0.0, "seen": false}
	var t0 := Time.get_ticks_msec()
	while not notes.has("arrested") and Time.get_ticks_msec() - t0 < 150_000:
		await get_tree().physics_frame
		if not is_instance_valid(police):      # the host is gone
			get_tree().quit()
			return
		x.heat = maxi(int(x.heat), int(police.me.heat))
		x.cuff = maxf(float(x.cuff), float(police.me.cuff))
		x.seen = bool(x.seen) or bool(police.me.seen)
		for r: Cars.Row in play.cars.rows.values():
			x.lights = bool(x.lights) or r.windows & 96 == 96
		var n := 0
		for id: int in Game.people.ids():
			n += int(Officer.is_one(id))
		x.officers = maxi(int(x.officers), n)
	x.note = "arrested" if notes.has("arrested") else str(notes)
	await _until(func() -> bool: return notes.has("out"), 12.0)
	await _wait(1.0)
	x.door = me.at().distance_to(police.forces[0].door)
	var screen: Object = play.hud.busted
	await _until(func() -> bool: return screen.on() and screen._kind == "died", 9.0)
	x.died = screen.on() and screen._kind == "died"
	await _until(func() -> bool: return not screen.visible, 15.0)
	x.light = not screen.visible and me.health > 50.0
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(30.0).timeout
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
