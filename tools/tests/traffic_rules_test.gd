extends "res://tools/tests/lock_test.gd"
## The rules of the road (src/traffic/): signs, lights and who knows them, crashes, tow trucks, crews, an officer in the
## crossing, tempers, the curb, the bus, and a guest with 150 ms. `-- only <part ...>` runs just those.

const Traffic := preload("res://src/traffic/traffic.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Works := preload("res://src/traffic/works.gd")
const Habits := preload("res://src/traffic/habits.gd")
const Driver := preload("res://src/traffic/driver.gd")
const Signals := preload("res://src/view/signals.gd")
const Light := Ways.Graph.Light
const Gone := Ways.Graph.Out
const SAID := "user://tests/traffic_rules.json"

var town: Node
var works: Works
var ways: Ways
var g: Ways.Graph
var rules: Dictionary


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _begin).call_deferred()


func _begin() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path("waterfront"), i))
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _when(func() -> bool: return _up(), 10.0)
	play = get_tree().current_scene
	town = play.town
	works = town.works
	ways = town.traffic.ways
	g = ways.graph
	rules = Habits.rules()
	town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	sec = play.security
	me = play.players.mine()
	play.minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	me.put(AT)
	await _when(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in _parts():
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
			_tidy()
	note("traffic %.3f ms a frame, works %.3f, at most %.3f" % [Cost.avg(&"traffic"), Cost.avg(&"works"), Cost.peak(&"works")])
	check(Cost.avg(&"works") < 0.3, "all of it costs next to nothing")
	Game.to_menu()
	await get_tree().process_frame
	done(_name_())


func _name_() -> String:
	return "TRAFFIC RULES"


func _parts() -> Array:
	return [["kinds", _kinds], ["hour", _hour], ["sign", _sign], ["dark", _dark], ["lamps", _lamps], ["crew", _crew], ["cop", _cop], ["tow", _tow], ["crash", _crash], ["steal", _steal], ["rage", _rage], ["curb", _curb], ["bus", _bus], ["pedal", _pedal], ["guest", _guest_looks]]


func _when(ok: Callable, s: float) -> bool:
	await _until(ok, s)
	return bool(ok.call())


func _tidy() -> void:
	town.set_busy(0.0)
	works.jobs.clear()
	for p: Works.Person in works.people.duplicate():
		works._end(p, true)
	for t: Traffic.Trip in town.traffic.trips.duplicate():
		if t.duty == 0:
			town.traffic.remove(t)
	for r: Cars.Row in town.wrecks.duplicate():
		play.cars.remove(r.id)
	town.wrecks.clear()
	for n: int in town.control.said().keys():
		town.lights(n, Gone.WORKS)
	for i: int in town.control.fallen():
		play.props.put_back(i)
	town.control.look()


## Traffic of its own on the same streets, with no cars to look at.
func _alone(seed_: int, n: int) -> Traffic:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var t := Traffic.new(ways, rng)
	t.control = town.control
	t.who = town._who
	t.want = n
	return t


func _go_to(at: Vector3) -> void:
	me.put(at + Vector3.UP * 0.2)
	await _when(func() -> bool: return play.players._stands(me), 25.0)
	await get_tree().create_timer(0.4).timeout


## Beside a lane, on the sidewalk.
func _walkway(p: Ways.Piece, s: float, m: float = 7.0) -> Vector3:
	var on := p.at(s)
	var d: Vector3 = on[1]
	return (on[0] as Vector3) + Vector3(-d.z, 0, d.x) * m


# --------------------------------------------------------------------------------------------------------------------- who
func _kinds() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var noon := {}
	var late := {}
	var home := 0
	for i in 600:
		var h: Habits = Habits.roll(dice, 12.0, town._who() if i % 4 != 0 else {})
		noon[h.kind] = int(noon.get(h.kind, 0)) + 1
		home += int(h.slot >= 0 and h.at_home(h.knows[0]))
		var k: Habits = Habits.roll(dice, 1.5, {"slot": 1, "age": 40, "traits": {}, "knows": []})
		late[k.kind] = int(late.get(k.kind, 0)) + 1
	note("at noon %s, at night %s" % [noon, late])
	check(noon.size() >= 6 and not noon.has("drunk") and int(late.get("drunk", 0)) > 20, "all kinds of drivers, the drunk ones at night")
	check(int(noon.get("tourist", 0)) > 20 and not late.has("tourist"), "only people from elsewhere are lost")
	check(home > 300, "who lives here knows the crossings near home")


# -------------------------------------------------------------------------------------------------------- signs and lights
func _hour() -> void:
	var t := _alone(11, 150)
	t.fill()
	var t0 := Time.get_ticks_usec()
	var n := 0
	var shut := 0
	var stood := 0
	while n < 30 * 600:
		t.step(1.0 / 30.0)
		n += 1
		if n % 300 == 0:
			for x in t.trips:
				stood += int(x.v < 0.2)
			shut += t.trips.size()
		if n % 900 == 0:
			await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	note("ten minutes with %d drivers: %d crashes, %.0f%% standing, %.2f ms a step" % [t.trips.size(), t.crashes, 100.0 * stood / maxf(shut, 1.0), ms])
	check(t.crashes == 0, "with every sign up nobody hits anybody at a crossing")
	check(stood < shut * 0.6 and t.trips.size() > 120, "and it keeps moving")


func _stop_lane() -> Ways.Piece:
	for p in ways.lanes:
		if p.rule == Ways.Rule.STOP and not p.stops_all and p.length > 70.0 and p.next.size() > 1 and town.control.signs.has(Works.Signs.key(p, g)):
			return p
	return null


func _knock_down(i: int) -> void:
	var at: Transform3D = play.props.home[i]
	if play.props.live.has(i):
		play.props._drop(i)
	play.props.moved[i] = [at.origin + Vector3.UP * 0.1, Quaternion(at.basis * Basis(Vector3.RIGHT, 1.5)), 2, 0.0]
	play.props._tell(i, Vector3.ZERO)
	town.control.look()


## Slowest it was on the last 12 m, with `h` at the wheel, on an empty street.
func _through(p: Ways.Piece, h: Habits) -> float:
	var t := _alone(3, 0)
	var x := t._start(p, p.length - 60.0, 0.0, "plover", 0)
	x.habits = h
	var slowest := INF
	for n in 900:
		t.step(1.0 / 30.0)
		if x.gone or x.piece != p:
			break
		if p.length - x.s < 12.0:
			slowest = minf(slowest, x.v)
	return slowest


func _sign() -> void:
	var p := _stop_lane()
	check(p != null, "there is a stop sign where a side street meets a bigger one")
	if p == null:
		return
	var dice := RandomNumberGenerator.new()
	var here: Vector3 = g.nodes[p.node].pos
	var guest: Habits = Habits.of("tourist", dice)
	var local: Habits = Habits.of("normal", dice)
	local.knows = PackedVector3Array([here + Vector3(200, 0, 0)])
	var a := [_through(p, guest), _through(p, local)]
	check(a[0] < 0.3 and a[1] < 0.3, "with the sign up everybody stops (%.1f, %.1f m/s)" % a)
	var i: int = town.control.signs[Works.Signs.key(p, g)]
	_knock_down(i)
	check(not town.control.stands(p), "down it is gone for whoever comes that way")
	var b := [_through(p, guest), _through(p, local)]
	note("without the sign: from elsewhere %.1f m/s at the line, from here %.1f" % b)
	check(b[0] > 1.5, "who has never been here rolls right through")
	check(b[1] < 0.6, "who lives round the corner stops anyway")
	# With a stream of cars across, now and then somebody is unlucky.
	var t := _alone(9, 0)
	var ran := 0
	var across: Array[Ways.Piece] = []
	for c in p.next[0].crosses:
		if not across.has(c.from) and c.from != p:
			across.append(c.from)
	for n in 30 * 420:
		if n % 100 == 0:
			var x := t._start(p, p.length - 55.0, 0.0, "wren", 1)
			if x != null:
				x.habits = Habits.of("distracted" if n % 200 == 0 else "tourist", dice)
				ran += 1
		if n % 45 == 0 and not across.is_empty():
			var q: Ways.Piece = across[(n / 45) % across.size()]
			t._start(q, maxf(q.length - 70.0, 5.0), 0.0, "overlook", 1)
		t.step(1.0 / 30.0)
	note("%d drove at it blind, %d crashes in seven minutes" % [ran, t.crashes])
	check(t.crashes > 0 and t.crashes < ran * 0.6, "and some of them get hit")
	play.props.put_back(i)
	town.control.look()
	check(town.control.stands(p) and _through(p, guest) < 0.3, "put up again it works again")


func _big_node() -> int:
	var best := -1
	var least := INF
	for n in g.nodes.size():
		if not (g.nodes[n].signal as Dictionary).is_empty() and town.control.by_node.has(n) and (int(g.nodes[n].signal.big) < 0 or best < 0):
			var d := (g.nodes[n].pos as Vector3).distance_to(AT) + (0.0 if int(g.nodes[n].signal.big) < 0 else 5000.0)
			if d < least:
				least = d
				best = n
	return best


func _dark() -> void:
	var n := _big_node()
	check(n >= 0, "there is a crossing with lights")
	var post: int = town.control.by_node[n][0]
	for k in int(rules.shots):
		play.props.struck.emit(post, play.props.home[post].origin, 900.0)
	check(int(g.out.get(n, 0)) == Gone.DARK and g.light(n, g.nodes[n].edges[0], 3.0) == Light.DARK, "%d bullets and the lights are out" % int(rules.shots))
	var t := _alone(21, 0)
	var arms: Array = ways.lanes.filter(func(p: Ways.Piece) -> bool: return p.node == n and p.length > 60.0)
	var into := 0
	var rolled := 0
	var through := 0
	var stood := {}
	for step_ in 30 * 240:
		if step_ % 40 == 0:
			var p: Ways.Piece = arms[(step_ / 40) % arms.size()]
			var x := t._start(p, p.length - 58.0, 0.0, "plover", 1)
			if x != null:
				x.habits = Habits.of("normal", t.rng)
				into += 1
		t.step(1.0 / 30.0)
		for x in t.trips.duplicate():
			if x.piece.node == n and not x.piece.turn and x.v < 0.4 and x.piece.length - x.s < 14.0:
				stood[x.id] = true
			elif x.piece.turn and x.piece.node == n and not stood.has(x.id):
				rolled += 1
				stood[x.id] = true
			elif not x.piece.turn and x.piece.node != n:
				through += 1
				t.remove(x)
	note("a dark crossing: %d came, %d got through in four minutes, %d didn't stop, %d crashes" % [into, through, rolled, t.crashes])
	check(rolled == 0 and t.crashes == 0, "at a dark crossing everybody stops first")
	check(through > 40, "and then they take turns")
	town.lights(n, Gone.WORKS)
	_knock_down(post)
	check(int(g.out.get(n, 0)) == Gone.FLASH and g.light(n, g.nodes[n].edges[0], 3.0) == Light.FLASH_RED, "one post knocked over and the others blink red")
	play.props.put_back(post)
	town.control.look()
	check(not g.out.has(n), "until it stands again")


func _lamps() -> void:
	var arrows := 0
	var bad := 0
	var walk := 0
	for n: int in town.control.by_node:
		var s: Dictionary = g.nodes[n].signal
		for k in 90:
			var t := k * 0.5
			for e: int in s.groups:
				var on := Signals.shows(g, n, e, t)
				if on & 4 != 0:
					arrows += 1
					for o: int in s.groups:
						bad += int(o != e and g.light(n, o, t) != Light.RED)
				if on >> 3 == 2:
					walk += 1
					bad += int(g.light(n, e, t) != Light.RED)
	note("%d arrows, %d times walk" % [arrows, walk])
	check(arrows > 50 and walk > 500 and bad == 0, "a green arrow or a walk sign only while everybody else has red")
	g.night = true
	var kinds := {}
	for n: int in town.control.by_node:
		if int(g.nodes[n].signal.big) >= 0:
			for e: int in g.nodes[n].signal.groups:
				kinds[g.light(n, e, 10.0)] = true
	g.night = false
	check(kinds.size() == 2 and kinds.has(Light.FLASH_RED) and kinds.has(Light.FLASH_YELLOW), "at night the small ones only blink")


# ------------------------------------------------------------------------------------------------------------- the city works
func _quick() -> void:
	for k: String in ["crew", "tow", "cop"]:
		rules[k] = 0.5
	rules.crew_for = 3.0
	rules.tow_for = 3.0


func _truck(kind: String) -> Works.Job:
	for j in works.jobs:
		if j.kind == kind and j.truck != null:
			return j
	return null


func _crew() -> void:
	_quick()
	var p := _stop_lane()
	var i: int = town.control.signs[Works.Signs.key(p, g)]
	var at: Vector3 = play.props.home[i].origin
	await _go_to(_walkway(p, maxf(p.length - 30.0, 5.0)))
	_knock_down(i)
	await _when(func() -> bool: return _truck("fix") != null, 15.0)
	var j := _truck("fix")
	check(j != null, "somebody is sent to put the sign back")
	if j == null:
		return
	note("%s sets out %.0f m away" % [j.truck.model, j.truck.at.distance_to(at)])
	check(j.truck.at.distance_to(me.at()) > 90.0, "from where nobody sees it appear")
	await _when(func() -> bool: return j.worker != null, 90.0)
	check(j.worker != null and j.truck.at.distance_to(at) < 30.0, "a city truck stops there and somebody gets out (%.0f m away)" % j.truck.at.distance_to(at))
	var got: bool = await _when(func() -> bool: return town.control.stands(p), 40.0)
	check(got and not play.props.moved.has(i), "the sign stands again")
	got = await _when(func() -> bool: return not works.jobs.has(j), 30.0)
	check(got and j.truck.npc and j.truck.trip != null, "and off they drive")
	var was := j.truck.at
	await get_tree().create_timer(6.0).timeout
	check(not play.cars.rows.has(j.truck.id) or j.truck.at.distance_to(was) > 10.0, "really")


func _cop() -> void:
	_quick()
	rules.crew = 400.0
	var n := _big_node()
	var mid: Vector3 = g.nodes[n].pos
	await _go_to(mid + Vector3(14, 0, 14))
	town.lights(n, Gone.DARK)
	await _when(func() -> bool: return _truck("cop") != null, 15.0)
	var j := _truck("cop")
	check(j != null, "a patrol car is sent to the dark crossing")
	if j == null:
		return
	var got: bool = await _when(func() -> bool: return int(g.out.get(n, 0)) == Gone.COP, 120.0)
	check(got, "an officer stands in it and directs traffic")
	if got:
		check(j.worker.body.at().distance_to(mid) < 7.0, "in the middle (%.1f m)" % j.worker.body.at().distance_to(mid))
		var seen := {}
		for k in 60:
			var both := 0
			for e: int in g.nodes[n].signal.groups:
				both |= 1 << int(g.nodes[n].signal.groups[e]) if g.light(n, e, k * 0.5) == Light.GREEN else 0
			seen[both] = true
		check(seen.has(1) and seen.has(2) and not seen.has(3), "one side, then the other")
		town.lights(n, Gone.WORKS)
		got = await _when(func() -> bool: return not works.jobs.has(j), 40.0)
		check(got and j.truck.npc, "once the lights work they get back into their car")


func _near_lane(long: float, not_this: Ways.Piece = null) -> Ways.Piece:
	var best: Ways.Piece = null
	var least := INF
	for p in ways.lanes:
		if p != not_this and p.length > long and p.right == null and p.other != null and works._into.has(p) and p.speed < 16.0:
			var d := (p.at(p.length * 0.5)[0] as Vector3).distance_to(AT)
			if d < least:
				least = d
				best = p
	return best


func _tow() -> void:
	_quick()
	var p := _near_lane(110.0)
	await _go_to(_walkway(p, p.length * 0.4))
	var r: Cars.Row = town.send_out("marquess", p, p.length * 0.4, 0.0, 1)
	check(r != null, "a car on the street")
	await _when(func() -> bool: return r.car != null, 5.0)
	town.derail(r)
	(r.pilot as Driver).tries = 9          # this one won't drive on
	(r.pilot as Driver).wait = 0.5
	await _when(func() -> bool: return works.jobs.any(func(j: Works.Job) -> bool: return j.wreck == r), 20.0)
	var j: Works.Job = works.jobs.filter(func(x: Works.Job) -> bool: return x.wreck == r)[0] if works.jobs.any(func(x: Works.Job) -> bool: return x.wreck == r) else null
	check(j != null, "a wreck in the street gets a truck")
	if j == null:
		return
	check(not r.npc and works._person_of(r) != null, "its driver waits beside it")
	await _until(func() -> bool: return j.worker != null, 100.0)
	check(j.worker != null, "a flatbed stops in front of it")
	var got: bool = await _when(func() -> bool: return works.carried.has(r.id) and works.carried[r.id][1] != null, 60.0)
	check(got and r.at.y > p.at(p.length * 0.4)[0].y + 1.1, "and winches it up onto the deck (%.1f m up)" % (r.at.y - p.at(p.length * 0.4)[0].y))
	await _when(func() -> bool: return not works.jobs.has(j), 30.0)
	await _when(func() -> bool: return not play.cars.rows.has(j.truck.id) or j.truck.vel.length() > 1.5, 45.0)      # there may be a red light
	if play.cars.rows.has(j.truck.id):
		var d: Vector3 = j.truck.xf().affine_inverse() * r.at
		check(absf(d.x) < 0.3 and d.z > 0.0 and d.z < 4.0 and j.truck.vel.length() > 1.0, "off it goes with the wreck on its back (%s in its space, %.1f m/s, still at work: %s)" % [d, j.truck.vel.length(), works.jobs.has(j)])
		town.derail(r)
		check(not works.carried.has(r.id) and r.trip == null and j.truck.trip == null, "hit it and it comes off")


# ------------------------------------------------------------------------------------------------------------------ people
func _two(p: Ways.Piece) -> Array:
	var a: Cars.Row = town.send_out("plover", p, p.length * 0.5, 0.0, 1)
	var b: Cars.Row = town.send_out("wren", p, p.length * 0.5 - 16.0, 0.0, 1)
	(a.trip as Traffic.Trip).v = 0.0
	(b.trip as Traffic.Trip).v = 0.0
	await _when(func() -> bool: return a.car != null and b.car != null, 5.0)
	(a.trip as Traffic.Trip).v = 0.5
	(b.trip as Traffic.Trip).v = 0.5
	return [a, b]


func _crash() -> void:
	rules.trade = [6, 7]
	var p := _near_lane(110.0)
	await _go_to(_walkway(p, p.length * 0.5))
	var two: Array = await _two(p)
	var a: Cars.Row = two[0]
	var b: Cars.Row = two[1]
	lines.clear()
	town.traffic.crashed.emit(a.trip, b.trip)
	check(a.trip == null and b.trip == null, "off the rails, both")
	var got: bool = await _when(func() -> bool: return works._person_of(a) != null and works._person_of(b) != null, 12.0)
	check(got, "both drivers get out")
	if not got:
		return
	var x := works._person_of(a)
	var y := works._person_of(b)
	got = await _when(func() -> bool: return lines.size() >= 2 and (x.body.gesture == Works.TALK or y.body.gesture == Works.TALK), 14.0)
	check(got and x.body.at().distance_to(y.body.at()) < 14.0, "and have a word: %s" % [lines.map(func(l: Array) -> String: return l[1])])
	got = await _when(func() -> bool: return a.npc and b.npc, 45.0)
	check(got, "then they get back in")
	got = await _when(func() -> bool: return a.trip != null or not play.cars.rows.has(a.id), 60.0)
	check(got, "and drive on")


func _steal() -> void:
	rules.trade = [20, 21]
	var p := _near_lane(110.0)
	await _go_to(_walkway(p, p.length * 0.5))
	var two: Array = await _two(p)
	var a: Cars.Row = two[0]
	town.traffic.crashed.emit(a.trip, (two[1] as Cars.Row).trip)
	await _when(func() -> bool: return works._person_of(a) != null, 12.0)
	await get_tree().create_timer(3.0).timeout
	lines.clear()
	me.put((play.cars.place(a.id, 0, 0.0).at as Vector3) + Vector3.UP * 0.05)
	await _wait(0.3)
	await _press(Cmd.B.ENTER)
	var got: bool = await _when(func() -> bool: return int(a.riders.get(0, 0)) != 0, 6.0)
	check(got, "while they talk somebody else gets in")
	await get_tree().create_timer(1.0).timeout
	check(lines.any(func(l: Array) -> bool: return (works._lines.theft as Array).has(l[1])), "and they notice: %s" % [lines])
	me._step_down()


func _rage() -> void:
	var p := _near_lane(110.0, _near_lane(110.0))      # what the wreckers left behind stands on that one
	var s := p.length * 0.5
	await _go_to(p.at(s)[0])
	var r: Cars.Row = town.send_out("overlook", p, s - 30.0, 0.0, 1)
	var t: Traffic.Trip = r.trip
	t.habits = Habits.of("aggressive", town.traffic.rng)
	var honks := [0]
	town.traffic.honked.connect(func(_t: Traffic.Trip) -> void: honks[0] += 1)
	lines.clear()
	var hits := [0]
	play.combat.struck.connect(func(_at: Vector3, _n: Vector3, _m: String, what: String, _b: Object) -> void: hits[0] += int(what == "blow"))
	var got: bool = await _when(func() -> bool:
		me.health = 100.0
		t.stuck = minf(t.stuck, 4.9)       # with room on the other side some would rather go round
		return works._person_of(r) != null, 60.0)
	note("honked %d times, anger %.2f" % [honks[0], t.anger])
	check(honks[0] >= 2, "stand in their way and they honk")
	check(got, "and at some point they get out")
	if not got:
		return
	got = await _when(func() -> bool:
		me.health = 100.0
		return hits[0] > 0, 14.0)
	check(got and lines.size() > 0, "with something to say (%s) and swinging" % [lines.map(func(l: Array) -> String: return l[1])])
	got = await _when(func() -> bool:
		me.health = 100.0
		return r.npc or not play.cars.rows.has(r.id), 45.0)
	check(got, "then it isn't worth it any more")


func _curb() -> void:
	var p: Ways.Piece = null
	var list: Array = []
	var k := 0
	for q in ways.lanes:
		if q.length < 100.0 or q.next.is_empty() or not works._into.has(q):
			continue
		list = works._places(q)
		for i in range(3, list.size() - 2):
			if p == null and float(list[i][0]) >= 62.0 and works._door_near(Works._bay(q, list[i])) != Vector3.INF:
				p = q
				k = i
		if p != null:
			break
	check(p != null, "there is a street with places at the curb, and a door")
	if p == null:
		return
	var bay := Works._bay(p, list[k])
	await _go_to(_walkway(p, float(list[k][0]) + 14.0))
	for o: Cars.Row in play.cars.rows.values():
		if o.at.distance_to(bay) < 24.0:
			play.cars.remove(o.id)
	var r: Cars.Row = town.send_out("estate22", p, float(list[k][0]) - 45.0, 0.0, 1)
	check(r != null, "somebody comes along")
	if r == null:
		return
	town.traffic.order(r.trip, "park", p, float(list[k][0]), float(list[k][1]), 1.4)
	var got: bool = await _when(func() -> bool: return r.trip == null, 40.0)
	var off := (r.at - bay) * Vector3(1, 0, 1)
	check(got and off.length() < 1.3, "and parks at the curb (%.1f m off)" % off.length())
	check(Game.state.entities.has(r.id), "from now on it is one of the parked ones, in the save")
	got = await _when(func() -> bool: return works._person_of(r) == null and not r.npc, 40.0)
	check(got, "they get out and go inside")
	await get_tree().create_timer(1.0).timeout
	r.owner = -1
	r.whose = false
	var was := works.leaves
	for o: Cars.Row in play.cars.rows.values():
		if o != r and o.trip == null and o.at.distance_to(bay) < 60.0:
			o.keep = true
	works._drive_off()
	got = await _when(func() -> bool: return r.trip != null, 50.0)
	check(got and works.leaves > was and not Game.state.entities.has(r.id), "later somebody comes out of a door, gets in and pulls out")
	await get_tree().create_timer(6.0).timeout
	check(not play.cars.rows.has(r.id) or r.at.distance_to(bay) > 8.0, "and is off")
	for o: Cars.Row in play.cars.rows.values():
		o.keep = false


## Somebody with a long way to go gets on, and somebody who is out of sight gets off.
func _riders(p: Ways.Piece, s: float, r: Cars.Row) -> void:
	var residents: Node = play.residents
	var riders: RefCounted = residents.riders
	check(riders._halts.has(r.trip), "it is known who takes it")
	if not riders._halts.has(r.trip):
		return
	var h: RefCounted = riders._halts[r.trip]
	var way: Array = p.at(s)
	var right: Vector3 = (way[1] as Vector3).cross(Vector3.UP)
	check((h.door - way[0]).dot(right) > 1.0 and h.door.distance_to(way[0]) < 7.0, "its door is at the curb")
	h.off = 0
	h.on.clear()
	var far: RefCounted = null
	var near: RefCounted = null
	for l: RefCounted in residents.lives:
		if not riders._walks(l) or residents.close.has(l.one.id):
			continue
		if far == null and riders._to_go(l, h.door) > 250.0 and riders._stop_for(l, h.door) != Vector3.INF:
			far = l
		elif near == null and l != far:
			near = l
	check(far != null and near != null, "two on their way")
	if far == null or near == null:
		return
	# One comes along the sidewalk.
	var goal: int = far.plan[far.k].place
	riders._put(far, h.door + (way[1] as Vector3) * -9.0 + right)
	h.on.append(far)
	riders._waits[far] = h
	h.to[far] = riders._stop_for(near, h.door) if riders._stop_for(near, h.door) != Vector3.INF else (way[0] as Vector3) + Vector3(900, 0, 0)
	residents._follow(far, PackedVector3Array([far.at, h.door]), PackedInt64Array(), PackedVector3Array())
	far.fled = true
	var was: int = riders.stats.on
	check(residents.out.has(far.one.id) and far.at.distance_to(h.door) > 5.0, "somebody hurries to it")
	var got: bool = await _when(func() -> bool: return int(riders.stats.on) > was, 14.0)
	check(got and far.at.distance_to(h.door) > 50.0 and far.plan[far.k].place == goal, "gets on, and is off to the same place (%.0f m away)" % far.at.distance_to(h.door))
	check(not h.on.has(far) and not riders._waits.has(far), "and nobody waits for them any more")
	# And one of those who are out of sight gets off.
	near.pts = PackedVector3Array([near.at, h.door + right * 20.0])
	near.due = 0
	near.at = h.door + Vector3(400, 0, 300)
	was = riders.stats.off
	if (r.trip as Traffic.Trip).rest > 0.0:
		var ok: bool = riders._get_off(h)
		check(ok and int(riders.stats.off) == was + 1, "somebody gets off")


## Bicycles: they keep right, cars go round them without crossing the center line, and nobody is held up for long.
func _pedal() -> void:
	var t := _alone(5, 0)
	t.hour = 12.0
	var p := _near_lane(100.0)
	var speeds := {}
	for q in ways.lanes:
		speeds[snappedf(q.speed, 0.1)] = int(speeds.get(snappedf(q.speed, 0.1), 0)) + 1
		if p == null or q.length > p.length and q.right == null and q.other != null and q.speed < 14.0:
			p = q
	note("lanes by speed: %s; this one %.0f m, %.1f m/s, %.1f m across" % [speeds, p.length, p.speed, p.across])
	var bike := t._start(p, 30.0, 0.0, "rainline", 0)
	var car := t._start(p, 14.0, 0.0, "marquess", 0)
	check(bike != null and car != null and bike.legs > 4.0 and bike.legs < 7.5, "a bicycle at %.1f m/s, a car behind it" % bike.legs)
	t.eyes = PackedVector3Array([p.at(60.0)[0]])
	bike.legs = 4.6
	bike.v = 4.0
	var was := PackedStringArray()
	var by := INF
	var over := 0.0
	var fast := 0.0
	var s := 0.0
	while s < 40.0 and bike.piece == p and car.piece == p and car.s < bike.s + 9.0:
		t.step(1.0 / 30.0)
		s += 1.0 / 30.0
		if fmod(s, 1.0) < 1.0 / 30.0:
			was.append("%.0f/%.0f %.1f %.1f" % [car.s, bike.s, car.v, car.side])
		fast = maxf(fast, bike.v)
		over = maxf(over, car.side)
		if absf(car.s - bike.s) < 3.0:
			by = minf(by, Vector2(car.at.x - bike.at.x, car.at.z - bike.at.z).length())
	note("car/bicycle, v, out: %s" % ", ".join(was))
	check(car.piece != p or car.s > bike.s + 8.0, "the car is past it after %.0f s" % s)
	check(by > 1.75 and by < 4.0, "%.2f m from it, middle to middle" % by)
	check(over < p.across * 0.5 - 0.8, "and stays on its side of the street (%.2f of %.2f m)" % [over, p.across * 0.5])
	check(fast <= bike.legs + 0.1, "legs are legs (%.1f m/s)" % fast)
	t = _alone(8, 150)
	t.hour = 12.0
	t.fill()
	var hits := [0]
	t.crashed.connect(func(_a: Traffic.Trip, _b: Traffic.Trip) -> void: hits[0] += 1)
	var n := 0
	var went := 0.0
	var held := 0.0
	var turned := {}
	for k in 30 * 150:
		t.step(1.0 / 30.0)
		if k % 30 == 0:
			for o in t.trips:
				if o.legs > 0.0:
					n += 1
					went += o.v
					turned[o.id] = true
					held = maxf(held, o.stopped)
	check(turned.size() > 3 and went / maxi(n, 1) > 2.0, "%d on bicycles in a town of 150, %.1f m/s on average" % [turned.size(), went / maxi(n, 1)])
	note("%d crashes in 150 s" % hits[0])
	# One of them for real, with somebody on it.
	await _go_to(_walkway(p, 60.0))
	var r: Cars.Row = town.send_out("rootline", p, 30.0, 5.0, 0)
	await get_tree().create_timer(3.0).timeout
	check(r != null and r.trip != null and r.npc and r.vel.length() > 2.0, "somebody rides by (%.1f m/s)" % (r.vel.length() if r != null else -1.0))


func _bus() -> void:
	var stops: Dictionary = town.traffic.bus_stops
	note("%d lanes with bus stops" % stops.size())
	check(stops.size() > 10, "every shelter has its lane")
	for p: Ways.Piece in stops:
		var s := float(stops[p][0])
		if s < 60.0 or p.length - s < 14.0:
			continue
		await _go_to(_walkway(p, s))
		var r: Cars.Row = town.send_out("longliner", p, s - 45.0, 0.0, 0)
		if r == null:
			continue
		town.traffic._plan(r.trip)
		check((r.trip as Traffic.Trip).errand.get("kind", "") == "bus", "a bus means to stop here")
		var got: bool = await _when(func() -> bool: return (r.trip as Traffic.Trip).rest > 0.0, 30.0)
		check(got and r.at.distance_to(p.at(s)[0]) < 4.0, "it does (%.1f m off)" % r.at.distance_to(p.at(s)[0]))
		note("pulled over %.1f m, wanted %.1f; %d stops on %d lanes have room for that" % [(r.trip as Traffic.Trip).side, float((r.trip as Traffic.Trip).errand.get("side", 0.0)), town.traffic.bus_bays.size(), stops.size()])
		var at := r.at
		await _riders(p, s, r)
		got = await _when(func() -> bool: return r.at.distance_to(at) > 12.0, 40.0)
		var t: Traffic.Trip = r.trip
		check(got, "and goes on (%s)" % ["" if got else ["off the rails"] if t == null else [t.v, t.rest, t.errand, t.stuck, t.s, t.piece.length, t.side]])
		return
	check(false, "a stop to try")


# --------------------------------------------------------------------------------------------------------------- the guest
func _guest_looks() -> void:
	DirAccess.remove_absolute(SAID)
	check(Game.host() == OK, "the district can be hosted")
	for k: String in ["crew", "cop", "tow"]:
		rules[k] = 900.0
	var n := _big_node()
	town.lights(n, Gone.DARK)
	var p := _stop_lane()
	me.put(_walkway(p, p.length - 30.0) + Vector3.UP * 0.2)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/traffic_rules_test.tscn", "--", "joins", str(n), str(town.control.signs[Works.Signs.key(p, g)])])
	var got: bool = await _when(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not got:
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	await _wait(3.0)
	_knock_down(town.control.signs[Works.Signs.key(p, g)])
	await _until(func() -> bool: return FileAccess.file_exists(SAID), 40.0)
	town.lights(n, Gone.COP)
	await _until(func() -> bool: return not OS.is_process_running(pid), 15.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAID))
	if OS.is_process_running(pid):
		OS.kill(pid)
	note("guest: %s" % JSON.stringify(x))
	check(x is Dictionary and int(x.first) == Gone.DARK, "a guest who comes later finds the lights out")
	check(x is Dictionary and x.sign, "and sees the sign go down")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _up(), 15.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	var args := OS.get_cmdline_user_args()
	var n := int(args[1])
	var i := int(args[2])
	await _until(func() -> bool: return play.town.graph.out.has(n), 12.0)
	var out := {"first": play.town.graph.out.get(n, -1), "sign": false}
	out.sign = await _when(func() -> bool: return play.town.control.down(i), 20.0)
	var f := FileAccess.open(SAID + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(SAID + ".tmp", SAID)
	await _wait(2.0)
	get_tree().quit()
