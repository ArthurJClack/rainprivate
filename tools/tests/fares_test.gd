extends "res://tools/tests/traffic_rules_test.gd"
## Riding along (src/traffic/fares.gd): the bus with its fare and its bell, a cab that is waved down, drives to where the map
## points and is paid, skipping the ride, asking it to pull over, a gun in the back, and police behind it.

const Fares := preload("res://src/traffic/fares.gd")
const Models := preload("res://src/vehicles/models.gd")

const HEARD := "user://tests/fares.json"

var said: Array = []


func _name_() -> String:
	return "FARES"


func _parts() -> Array:
	play.fares.said.connect(func(_car: int, what: String) -> void: said.append(what))
	Wallet.change(1, 500 - Wallet.has(1), &"test")
	return [["seats", _seats], ["bus", _ride_bus], ["end", _end_of_line], ["cab", _ride_cab], ["light", _at_a_light], ["skip", _skipped], ["gun", _gun], ["heat", _hunted], ["talk", _chats], ["phone", _by_phone], ["guest", _guest_rides]]


func _look_at(at: Vector3) -> void:
	var to := at - me.at()
	cmd.yaw = atan2(-to.x, -to.z)
	cmd.aim_yaw = cmd.yaw


func _seats() -> void:
	check(Models.fare("longliner") == "bus" and Models.fare("fareway") == "cab" and Models.fare("marquess") == "", "a bus, a cab and neither")
	var on := Models.seats("longliner")
	check(on.size() == 4 and on.all(func(s: Dictionary) -> bool: return s == on[0] or s.out == on[1].out), "three benches on the bus, one door to all of them")
	var x := Cars.seated("longliner", 3, 1.0)
	check((x.at as Vector3).distance_to(on[3].at) < 0.02 and absf(float(x.yaw)) < 0.01, "one ends up on the bench, looking ahead")
	x = Cars.seated("longliner", 3, 0.6)
	check(absf((x.at as Vector3).x) < 0.35, "by the aisle, not through the seats (%s)" % x.at)
	check(town.traffic._bag.has("fareway"), "cabs drive about")


## The bus that means to stop near us.
func _call_bus() -> Array:
	var stops: Dictionary = town.traffic.bus_stops
	for p: Ways.Piece in stops:
		var s := float(stops[p][0])
		if s < 60.0 or p.length - s < 14.0 or p.turn:
			continue
		var r: Cars.Row = null
		await _go_to(_walkway(p, s + 3.7))
		r = town.send_out("longliner", p, s - 45.0, 0.0, 0)
		if r == null:
			continue
		town.traffic._plan(r.trip)
		return [r, p, s]
	return []


func _get_on(r: Cars.Row, seat: int) -> bool:
	var got: bool = await _when(func() -> bool: return r.trip != null and (r.trip as Traffic.Trip).rest > 0.0 and r.vel.length() < 0.3, 40.0)
	if not got:
		note("never stands: %s" % [r.trip.errand if r.trip != null else "off the rails"])
		return false
	var door := r.xf() * (Models.seats(r.model)[seat].out as Vector3)
	me.put(door + Vector3.UP * 0.12 + (door - r.at).normalized() * 0.2)
	_look_at(r.at)
	await _wait(0.2)
	note("%s in front of us: %s" % [r.model, _word("enter")])
	await _press(Cmd.B.ENTER)
	return await _when(func() -> bool: return me.mode == Body.Mode.RIDE and me.ride == r.id and me.way_t >= 1.0, 6.0)


func _ride_bus() -> void:
	var on := await _call_bus()
	check(not on.is_empty(), "a bus comes")
	if on.is_empty():
		return
	var r: Cars.Row = on[0]
	var had := Wallet.has(1)
	var got := await _get_on(r, 1)
	check(got and me.spot > 0, "we get on, seat %d" % me.spot)
	if not got:
		return
	await _wait(0.3)
	check(had - Wallet.has(1) == int(Fares.table().bus), "that is $%d" % (had - Wallet.has(1)))
	check(r.npc and r.trip != null, "its driver stays where they are")
	var from := r.at
	got = await _when(func() -> bool: return r.at.distance_to(from) > 25.0, 60.0)
	check(got and me.mode == Body.Mode.RIDE and me.at().distance_to(r.at) < 6.0, "off we go, inside it")
	await _when(func() -> bool: return r.vel.length() > 3.0 and not r.trip.piece.turn, 20.0)
	await _press(Cmd.B.ENTER)
	check(me.mode == Body.Mode.RIDE and me.wire < 0.0 and not me.way_high, "getting out while it rolls rings the bell")
	got = await _when(func() -> bool: return me.mode == Body.Mode.GROUND, 60.0)
	check(got and r.vel.length() < 0.5 and me.stun <= 0.0 and me.health >= 99.0, "it stops and we are out, on our feet")
	var at := r.at
	got = await _when(func() -> bool: return not play.cars.rows.has(r.id) or r.at.distance_to(at) > 10.0, 40.0)
	check(got, "and it drives on")


func _end_of_line() -> void:
	var p: Ways.Piece = null
	for q in ways.lanes:
		if q.ends and q.length > 105.0 and (q.left == null or q.left.ends) and (q.right == null or q.right.ends):
			p = q
	check(p != null, "a street that leaves the map")
	await _go_to(_walkway(p, p.length - 60.0))
	var r: Cars.Row = town.send_out("longliner", p, maxf(p.length - 180.0, 12.0), 0.0, 0)
	if r == null:
		check(false, "a bus on it")
		return
	me._get_in(r.id, 1)
	var got: bool = await _when(func() -> bool: return r.trip != null and (r.trip as Traffic.Trip).rest > 0.0, 30.0)
	var t: Traffic.Trip = r.trip
	check(got and t.errand.kind == "end", "it stops before it leaves, with us in it (%s)" % [[t.v, t.rest, t.errand, t.stuck, t.by, t.s, t.piece.length, t.piece.ends, t.turn, r.riders, r.npc, me.mode, me.ride == r.id] if t != null else ["off the rails", play.cars.rows.has(r.id), r.at.round(), r.vel.length(), r.npc, r.pilot != null, me.mode, me.at().round(), p.length, p.at(p.length)[0]]])
	await _press(Cmd.B.ENTER)
	got = await _when(func() -> bool: return me.mode == Body.Mode.GROUND, 6.0)
	check(got, "everybody out")
	got = await _when(func() -> bool: return not play.cars.rows.has(r.id), 30.0)
	check(got, "then it is gone")


## A cab that comes up the lane we stand beside.
func _call_cab() -> Cars.Row:
	var good := ways.lanes.filter(func(q: Ways.Piece) -> bool: return q.length > 115.0 and not q.ends and q.speed < 18.0)
	check(good.size() > 3, "%d streets for it" % good.size())
	for k in mini(good.size(), 6):
		var p: Ways.Piece = good[k]
		await _go_to(_walkway(p, 92.0, 6.0))
		var r: Cars.Row = town.send_out("fareway", p, 50.0, 0.0, 0)
		if r == null:
			continue
		await _wait(0.4)
		var seen: int = play.fares.in_sight(me.at() + Vector3.UP * 1.6, (r.at + Vector3.UP - me.at() - Vector3.UP * 1.6).normalized())
		check(seen == r.id, "a cab we could wave down")
		check(play.fares.in_sight(me.at() + Vector3.UP * 1.6, (me.at() - r.at).normalized()) != r.id, "not with our back to it")
		play.fares.wave(r.id)
		await _wait(0.2)
		check(play.fares.busy.has(r.id), "it is ours now, everybody knows")
		return r
	return null


## A place some way off, by the street.
func _afar(r: Cars.Row, least: float) -> Vector3:
	var best := Vector3.INF
	for p in ways.lanes:
		if p.ends or p.length < 60.0 or p.speed > 18.0:
			continue
		var at := _walkway(p, p.length * 0.5, 4.0)
		var d := at.distance_to(r.at)
		if d > least and (best == Vector3.INF or d < best.distance_to(r.at)) and not ways.way(r.trip.piece if not r.trip.piece.turn else r.trip.piece.to, p.lane).is_empty():
			best = at
	return best


func _ride_cab() -> void:
	said.clear()
	var r := await _call_cab()
	if r == null:
		check(false, "a cab comes by")
		return
	var got: bool = await _when(func() -> bool: return r.trip.rest > 0.0, 40.0)
	check(got and r.at.distance_to(me.at()) < 25.0, "it stops for us (%.1f m off)" % r.at.distance_to(me.at()))
	got = await _get_on(r, 3)
	check(got and me.spot >= 2, "in the back, seat %d" % me.spot)
	await _wait(1.4)
	check(said.has("ask") and int(play.fares.cab[1]) == Fares.S.ASKS and r.vel.length() < 0.2, "where to?")
	var had := Wallet.has(1)
	var to := _afar(r, 150.0)
	play.fares.head_for(to)
	await _wait(0.3)
	check(said.has("go") and int(play.fares.cab[1]) == Fares.S.DRIVES, "it knows the way")
	for k in 9:
		await _until(func() -> bool: return int(play.fares.cab[1]) == Fares.S.THERE, 12.0)
		if int(play.fares.cab[1]) == Fares.S.THERE:
			break
		note("%s: %.1f m/s, %s, errand %s" % [play.fares.cab, r.vel.length(), r.at.round(), r.trip.errand.get("kind", "none") if r.trip != null else "off the rails"])
	got = int(play.fares.cab[1]) == Fares.S.THERE
	var pays: int = had - Wallet.has(1)
	check(got and r.at.distance_to(to) < 30.0, "it gets there (%.0f m from it, %s)" % [r.at.distance_to(to), play.fares.cab])
	check(pays > int(Fares.table().cab.base) and pays < 60, "that is $%d" % pays)
	check(me.mode == Body.Mode.RIDE and r.vel.length() < 0.3, "and waits for us to get out")
	await _press(Cmd.B.ENTER)
	await _when(func() -> bool: return me.mode == Body.Mode.GROUND, 5.0)
	check(me.mode == Body.Mode.GROUND and Wallet.has(1) == had - pays, "nothing more to pay")
	me.put(me.at() + (me.at() - r.at).normalized() * 2.5)      # nobody drives off over our toes
	got = await _when(func() -> bool: return not play.fares.busy.has(r.id) and r.vel.length() > 2.0, 30.0)
	check(got, "it is free again and off (%s)" % [[r.trip.v, r.trip.rest, r.trip.errand, r.trip.path, r.trip.stuck, r.trip.by, r.trip.s, r.trip.piece.length, r.trip.cleared, me.at() - r.at] if r.trip != null else "off the rails"])


func _at_a_light() -> void:
	var r := await _call_cab()
	if r == null:
		return
	await _when(func() -> bool: return r.trip.rest > 0.0, 40.0)
	await _get_on(r, 3)
	await _wait(0.4)
	var to := _afar(r, 300.0)
	play.fares.head_for(to)
	await _when(func() -> bool: return r.vel.length() > 5.0 and not r.trip.piece.turn, 20.0)
	var had := Wallet.has(1)
	await _press(Cmd.B.ENTER)
	var got: bool = await _when(func() -> bool: return me.mode == Body.Mode.GROUND, 40.0)
	check(got and said.has("out") and me.stun <= 0.0, "asked to pull over it does")
	await _wait(0.3)
	check(had > Wallet.has(1), "and wants to be paid for it, $%d" % (had - Wallet.has(1)))


func _skipped() -> void:
	var r := await _call_cab()
	if r == null:
		return
	await _when(func() -> bool: return r.trip.rest > 0.0, 40.0)
	await _get_on(r, 3)
	await _wait(0.4)
	var to := _afar(r, 520.0)
	play.fares.head_for(to)
	await _when(func() -> bool: return play.fares.can_skip(), 5.0)
	check(play.fares.can_skip(), "far enough to skip (%s)" % [play.fares.cab])
	var had := Wallet.has(1)
	var from := r.at
	play.fares.skip()
	await _wait(0.2)
	check(play.fares.dark > 0.0, "it gets dark")
	var got: bool = await _when(func() -> bool: return r.at.distance_to(from) > 200.0, 6.0)
	await _wait(0.1)
	check(got and me.mode == Body.Mode.RIDE and me.at().distance_to(r.at) < 4.0, "and there we are, in the cab, %.0f m on" % r.at.distance_to(from))
	got = await _when(func() -> bool: return int(play.fares.cab[1]) == Fares.S.THERE, 40.0)
	check(got and r.at.distance_to(to) < 30.0, "it drives the last bit (%.0f m from it)" % r.at.distance_to(to))
	check(had - Wallet.has(1) > int(Fares.table().cab.base) + 1, "all of the way is paid for, $%d" % (had - Wallet.has(1)))


func _gun() -> void:
	var r := await _call_cab()
	if r == null:
		return
	await _when(func() -> bool: return r.trip.rest > 0.0, 40.0)
	await _get_on(r, 3)
	play.fares._heat[1] = 0.8
	me.aiming = true
	me.arms.give("harbor_9") if me.arms.has_method("give") else null
	var drawn: bool = me.arms.armed()
	if drawn:
		await _wait(1.2)
		check(not r.npc and said.has("gun"), "nobody drives with a gun at their neck")
	else:
		play.cars.bail(r)
		await _wait(0.4)
	check(not r.npc and not play.fares.busy.has(r.id) and play.fares.cab.is_empty(), "a cab without a driver is a car like any other")
	check(me.mode == Body.Mode.RIDE and play.cars.vacant(r.id, 0), "we still sit in it, and the wheel is free")
	cmd.buttons = 0


func _hunted() -> void:
	var r := await _call_cab()
	if r == null:
		return
	await _when(func() -> bool: return r.trip.rest > 0.0, 40.0)
	await _get_on(r, 3)
	await _wait(0.4)
	play.fares.head_for(_afar(r, 300.0))
	await _when(func() -> bool: return r.vel.length() > 4.0, 20.0)
	var id: int = play.players.id_of(1)
	play.police._heat[id] = 2
	var got: bool = await _when(func() -> bool:
		play.police._heat[id] = 2
		return said.has("heat") and r.vel.length() < 0.2, 30.0)
	check(got, "not with cops behind it")
	play.police._heat.erase(id)


func _chats() -> void:
	said.clear()
	var r := await _call_cab()
	if r == null:
		return
	await _when(func() -> bool: return r.trip.rest > 0.0, 40.0)
	check(play.fares.says().is_empty(), "nobody to talk to on the sidewalk")
	await _get_on(r, 3)
	await _wait(1.0)
	var one: Fares.Ride = play.fares.rides[r.id]
	check(play.fares.says().size() == 2, "standing, one can chat and tip")
	play.fares.speak("hurry")
	await _wait(0.2)
	check(not one.haste, "no hurry while it stands")
	play.fares.head_for(_afar(r, 450.0))
	await _when(func() -> bool: return r.vel.length() > 3.0, 20.0)
	for n in 4:
		one.quiet = 0.0
		play.fares.speak("chat")
		await _wait(0.2)
	check(play.speech.text_of(r.id) != "", "one can read what they say")
	var twice := one.told.filter(func(t: String) -> bool: return one.told.count(t) > 1)
	check(said.count("chat") == 4 and one.told.size() == 4 and twice.is_empty(), "four things on their mind, none of them twice: %s" % [one.told])
	play.fares.speak("chat")
	await _wait(0.2)
	check(said.count("chat") == 4, "they finish what they say first")
	var knows: float = Fares.table().talk.knows
	Fares.table().talk.knows = 1.0
	one.told.clear()
	town.send_out("patrol", ways.lanes.filter(func(q: Ways.Piece) -> bool: return q.length > 60.0 and not q.ends and (q.at(30.0)[0] as Vector3).distance_to(r.at) < 300.0 and (q.at(30.0)[0] as Vector3).distance_to(r.at) > 60.0)[0], 30.0, 0.0, 0)
	(play.phone.shared("puddle").posts as Array).push_front([1, "x", "@x", "a boat hit pier 38", Clock.game_s, 0, 0, [0.0, 0.0, 0.0]])
	var heard: Array = []
	for n in 12:
		var it: Array = play.fares._topic(one, r)
		heard.append(it[1])
		one.told.append(it[0])
	(play.phone.shared("puddle").posts as Array).pop_front()
	Fares.table().talk.knows = knows
	note("%s" % [heard])
	check(heard.any(func(t: String) -> bool: return t.contains("a boat hit pier 38")), "they pass on what the town talks about")
	check(one.told.has("cops"), "and where they saw a police car")
	var had := Wallet.has(1)
	one.quiet = 0.0
	play.fares.speak("hurry")
	await _wait(0.2)
	var limit: float = r.trip.mood
	check(one.haste and had - Wallet.has(1) == 5 and is_equal_approx(limit, 1.5) and play.fares.says()[2][0] == "easy", "five dollars and it goes faster, %.2f times the limit" % limit)
	one.quiet = 0.0
	play.fares.speak("easy")
	await _wait(0.2)
	check(not one.haste and r.trip.mood < 1.3, "or not")
	var id: int = play.players.id_of(1)
	for n in 20:
		play.police._heat[id] = 1
		await _wait(0.05)
	check(one.state == Fares.S.DRIVES, "tipped, they don't mind one star")
	var got: bool = await _when(func() -> bool:
		play.police._heat[id] = 2
		return one.state == Fares.S.STOPS or one.state == Fares.S.THERE, 5.0)
	check(got and said.has("heat"), "two are too many")
	play.police._heat.erase(id)
	one.quiet = 0.0
	Wallet.change(1, -Wallet.has(1), &"test")
	play.fares.speak("tip")
	await _wait(0.2)
	check(said.has("broke"), "no tip out of empty pockets")
	Wallet.change(1, 500, &"test")


func _by_phone() -> void:
	var app: RefCounted = play.phone.apps.curbline
	var p: Ways.Piece = ways.lanes.filter(func(q: Ways.Piece) -> bool: return q.length > 115.0 and not q.ends and q.speed < 18.0)[0]
	await _go_to(_walkway(p, 92.0, 6.0))
	var id: int = play.players.id_of(1)
	play.police._heat[id] = 2
	check(play.fares.order(1) == "heat", "no cab with police on us")
	play.police._heat.erase(id)
	var before: int = play.cars.rows.size()
	play.phone.ask("curbline", "order")
	await _when(func() -> bool: return not (app.get(&"cab") as Array).is_empty(), 3.0)
	var one: Fares.Ride = play.fares.ordered(1)
	check(one != null and one.state == Fares.S.COMES, "one is on its way (%s)" % app.get(&"why"))
	if one == null:
		return
	var r: Cars.Row = play.cars.rows[one.id]
	note("%s, %d m to drive, %d m off, %d cars before and %d now" % [r.model, play.fares.still(one), r.at.distance_to(me.at()), before, play.cars.rows.size()])
	check(play.fares.order(1) == "" and play.fares.rides.values().filter(func(x: Fares.Ride) -> bool: return x.by == 1).size() == 1, "asking twice doesn't send two")
	await _wait(0.3)
	check(play.lookout.marks.any(func(m: Dictionary) -> bool: return m.kind == "cab"), "it is on the map")
	play.phone.ask("curbline", "cancel")
	await _wait(0.5)
	check(play.fares.ordered(1) == null and (app.get(&"cab") as Array).is_empty() and not play.fares.busy.has(r.id), "canceled, it is anybody's again")
	play.phone.ask("curbline", "order")
	await _wait(0.5)
	one = play.fares.ordered(1)
	check(one != null, "and another one")
	if one == null:
		return
	r = play.cars.rows[one.id]
	await _go_to(_walkway(p, 30.0, 6.0))         # we don't stand still either
	var got: bool = await _when(func() -> bool: return one.state == Fares.S.WAITS or play.fares.ordered(1) == null, 100.0)
	check(got and one.state == Fares.S.WAITS and r.at.distance_to(me.at()) < 30.0, "it finds us where we walked to (%.0f m off, state %d)" % [r.at.distance_to(me.at()), one.state])
	await _wait(1.2)
	check(int(app.get(&"cab")[1]) == Fares.S.WAITS and play.hud.phone.shell.notes.any(func(n: Dictionary) -> bool: return n.app == "curbline"), "the phone says that it is here")
	got = await _get_on(r, 3)
	await _wait(1.2)
	check(got and (app.get(&"cab") as Array).is_empty() and int(play.fares.cab[1]) == Fares.S.ASKS, "in we get, and it asks where to")


# --------------------------------------------------------------------------------------------------------------- the guest
func _guest_rides() -> void:
	DirAccess.remove_absolute(HEARD)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/fares_test.tscn", "--", "joins"])
	var got: bool = await _when(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not got:
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	Wallet.change(2, 200 - Wallet.has(2), &"test")
	var p: Ways.Piece = ways.lanes.filter(func(q: Ways.Piece) -> bool: return q.length > 115.0 and not q.ends and q.speed < 18.0)[0]
	var b: Body = play.players.bodies[2]
	me.put(_walkway(p, 100.0, 9.0) + Vector3.UP * 0.2)
	b.put(_walkway(p, 92.0, 6.0) + Vector3.UP * 0.2)
	await _when(func() -> bool: return play.players._stands(b), 20.0)
	await _wait(4.0)
	var r: Cars.Row = town.send_out("fareway", p, 45.0, 0.0, 0)
	got = await _when(func() -> bool: return r != null and r.trip != null and (r.trip as Traffic.Trip).rest > 0.0, 30.0)
	check(got and int(play.fares.busy.get(r.id, 0)) == 2, "the guest waves one down")
	var door := r.xf() * (Models.seats(r.model)[3].out as Vector3)
	b.put(door + Vector3.UP * 0.12 + (door - r.at).normalized() * 0.2)
	got = await _when(func() -> bool: return b.mode == Body.Mode.RIDE and b.way_t >= 1.0, 15.0)
	check(got and b.spot >= 2 and r.npc, "and gets in the back")
	await _until(func() -> bool: return FileAccess.file_exists(HEARD), 50.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(HEARD))
	OS.kill(pid)
	note("guest: %s" % JSON.stringify(x))
	check(x is Dictionary and int(x.state) == Fares.S.DRIVES and float(x.moved) > 25.0, "the guest is driven")
	check(x is Dictionary and float(x.off) < 5.0 and x.sits, "sees themselves in it, with the driver")
	check(x is Dictionary and float(x.worst) < 1.0, "and is not thrown about")
	check(said.has("tip"), "tips the driver")
	check(x is Dictionary and int(x.phoned) == 4 and play.fares.ordered(2) != null, "and orders the next one by phone")
	check(b.mode == Body.Mode.GROUND and Wallet.has(2) < 200, "rang, got out and paid ($%d)" % (200 - Wallet.has(2)))


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _up(), 15.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	var out := {"state": -1, "moved": 0.0, "off": 0.0, "sits": false, "worst": 0.0}
	var cab := 0
	var t0 := Time.get_ticks_msec()
	while cab == 0 and Time.get_ticks_msec() - t0 < 45_000:
		await _wait(0.2)
		for r: Cars.Row in play.cars.about.values():
			if r.model == "fareway":
				cab = play.fares.in_sight(me.at() + Vector3.UP * 1.6, (r.at + Vector3.UP - me.at() - Vector3.UP * 1.6).normalized())
	play.fares.wave(cab)
	await _when(func() -> bool: return String(play.cars.door_near(me.at()).get("fare", "")) == "cab", 30.0)
	await _wait(0.5)
	_look_at((play.cars.rows[cab] as Cars.Row).at)
	await _press(Cmd.B.ENTER)
	await _when(func() -> bool: return not play.fares.cab.is_empty(), 10.0)
	await _wait(1.0)
	var from: Vector3 = me.at()
	play.players.worst = 0.0
	play.fares.head_for(from + Vector3(260, 0, 0))
	for k in 20:
		await _wait(0.5)
		var r: Cars.Row = play.cars.rows.get(me.ride)
		if r != null:
			out.off = maxf(out.off, r.at.distance_to(me.at()))
			out.sits = r.npc and r.riders.values().has(2)
	play.fares.speak("tip")
	await _wait(0.5)
	out.moved = me.at().distance_to(from)
	out.state = int(play.fares.cab[1]) if not play.fares.cab.is_empty() else -1
	out.worst = play.players.worst
	await _press(Cmd.B.ENTER)
	await _when(func() -> bool: return me.mode == Body.Mode.GROUND, 15.0)
	await _wait(1.0)
	play.phone.ask("curbline", "order")
	await _when(func() -> bool: return not (play.phone.apps.curbline.cab as Array).is_empty(), 5.0)
	out.phoned = (play.phone.apps.curbline.cab as Array).size()
	out.why = play.phone.apps.curbline.why
	var f := FileAccess.open(HEARD + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(HEARD + ".tmp", HEARD)
	await _wait(2.0)
	get_tree().quit()
