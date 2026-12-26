extends "res://tools/tests/test_base.gd"
## Boats on trailers (docs/systems/towing.md) at the launch ramp: what stands there, letting one float off, winching it on and
## pulling it out, too shallow, too big, a trailer that goes under, cases found in the boat, traffic that brings one, a guest.
## `-- only <part ...>` runs just those: rows stands launch winch out sizes sinks police birdie traffic guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Days := preload("res://src/pop/days.gd")
const Sea := preload("res://src/world/sea.gd")
const Do := Towing.Do
const OUT := "user://tests/slips.json"
const EAST := -PI * 0.5              # the truck looks away from the water

var play: Node
var me: Body
var cars: Cars
var ramp: Dictionary
var cmd := Cmd.new()
var drive := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var mine: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	play.afloat.most = 0
	me.put(Vector3(-232.0, 3.9, float(ramp.z) + 6.0))
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	await _wait(1.0)
	for p: Array in [["rows", _rows], ["stands", _stands], ["launch", _launch], ["winch", _winch], ["out", _out], ["sizes", _sizes], ["sinks", _sinks], ["police", _police], ["birdie", _birdie], ["traffic", _traffic], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			await _clean()
			Sea.still = true
			await (p[1] as Callable).call()
	await _clean()
	Game.to_menu()
	await get_tree().process_frame
	done("SLIPS")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return drive
	me = play.players.mine()
	cars = play.cars
	ramp = play.players.spots.data.ramps[0]


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(yes: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not yes.call() and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().physics_frame


## Whatever the last part left on the ramp, and we stand beside it again.
func _clean() -> void:
	cmd = Cmd.new()
	drive.merge({"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0}, true)
	if me.mode == Body.Mode.RIDE:
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 4.0)
	for id: int in mine:
		if cars.rows.has(id):
			cars.remove(id)
	mine.clear()
	me.put(Vector3(-232.0, 3.9, float(ramp.z) + 6.0))
	await _wait(0.6)


func _press(b: int, s: float = 0.15) -> void:
	cmd.buttons = b
	await _wait(s)
	cmd.buttons = 0
	await _wait(0.1)


## m the ramp is at there, and which way it leans.
func _on(x: float) -> float:
	return float(ramp.high) - maxf(float(ramp.x) - x - 1.5, 0.0) / float(ramp.slope)


func _car(id: String, x: float) -> Cars.Row:
	var down := x < float(ramp.x) - 3.0
	var lean := Basis(Vector3.BACK, atan(1.0 / float(ramp.slope))) if down else Basis()
	var q := (lean * Basis(Vector3.UP, EAST)).get_rotation_quaternion()
	var r := cars.add(id, 0, Vector3(x, _on(x), float(ramp.z)), EAST)
	r.sec = 0
	mine.append(r.id)
	await _until(func() -> bool: return r.car != null, 5.0)
	cars.put(r, Vector3(x, _on(x) + 0.06, float(ramp.z)) + Basis(q).y * float(Models.row(id).shape.ride), q)
	return r


## [truck, trailer, boat or null]: the tail of the trailer at `x`, all of it on the ramp.
func _rig(trailer: String, boat: String, x: float, truck: String = "timberline") -> Array:
	var st: Dictionary = Models.row(trailer).shape
	var t := await _car(trailer, x + float(st.back))
	var hook := Pull.hook(Models.row(truck).shape, 1.0)
	var a := await _car(truck, x + float(st.back) - Trailer.cup_of(Models.row(trailer)).z + hook.z)
	a.car.handbrake_input = 1.0
	var l := Towing.Link.new()
	l.what = t.id
	l.kind = Towing.BALL
	l.by = a.id
	cars.towing.link(l)
	var b: Cars.Row = null
	if boat != "":
		b = cars.add(boat, 0, t.at, 0.0)
		b.sec = 0
		mine.append(b.id)
		await _until(func() -> bool: return b.car != null, 5.0)
		var on := Towing.Link.new()
		on.what = b.id
		cars.towing.seat_on(on, t, b)
		cars.towing.link(on)
	await _wait(1.6)
	return [a, t, b]


## What there is to do at the winch, once we stand there.
func _at_winch(t: Cars.Row) -> Dictionary:
	var p: Vector3 = cars.towing._spots(t)[0]
	me.put(Vector3(p.x, _on(p.x) + 0.1, p.z))
	await _wait(0.7)
	return cars.towing.offer(me)


func _rows() -> void:
	for id: String in ["slipway", "longslip"]:
		check(Models.trailer(id) and Models.id_of(Models.number(id)) == id and Models.row(id).shape.has("cradle"), "%s is a trailer for boats" % id)
	for id: String in Models.boats():
		var t := "slipway" if float(Models.row(id).shape.back) - float(Models.row(id).shape.nose) < 6.2 else "longslip"
		var on := Towing.rest_on(t, id)
		var s: Dictionary = Models.row(id).shape
		check(on.origin.z + float(s.nose) > float(Models.row(t).shape.cradle.post) and on.origin.z + float(s.nose) > float(Models.row(t).shape.nose) + 0.6, "%s doesn't lean over the ball of the %s" % [id, t])


func _stands() -> void:
	var here: Array = cars.rows.values().filter(func(r: Cars.Row) -> bool: return Models.row(r.model).shape.has("cradle") and absf(r.at.z - float(ramp.z)) < 40.0)
	check(here.size() == 2, "two trailers for boats stand by the ramp: %d" % here.size())
	var b: Cars.Row = null
	for r: Cars.Row in here:
		if r.decked != 0:
			b = cars.rows[r.decked]
	check(b != null and Models.boat(b.model) and b.at.y > 3.9, "one with a boat on it")
	if b != null:
		var y := b.at.y
		await _wait(1.0)
		check(absf(b.at.y - y) < 0.05 and b.car != null and not (b.car as Boat).tied, "which stays up there")
		me.put(b.xf() * Vector3(1.6, 0, 0))
		await _wait(0.4)
		check(not cars.vacant(b.id, 0), "nobody gets in")
	for x: float in [-250.0, -262.0, -280.0]:
		me.put(Vector3(x, _on(x) + 0.2, float(ramp.z)))
		await _wait(0.6)
		check(absf(me.at().y - _on(x)) < 0.2 or me.mode == Body.Mode.SWIM, "one can walk down it: %.2f m at %.0f, it lies at %.2f" % [me.at().y, x, _on(x)])


## Dry it stays where it is. With the tail in the water it floats off, and lies at anchor.
func _launch() -> void:
	var up := await _rig("slipway", "kittiwake", -256.0)
	var o := await _at_winch(up[1])
	check(int(o.get("do", 0)) == Do.LOWER and float(o.s) == 0.0 and o.text == "TOO SHALLOW", "not on dry land: %s" % [o])
	await _clean()
	var rig := await _rig("slipway", "kittiwake", -272.5)
	var a: Cars.Row = rig[0]
	var t: Cars.Row = rig[1]
	var b: Cars.Row = rig[2]
	check(t.pulled != null and t.car.mass > 1300.0, "it weighs on the trailer: %.0f kg" % t.car.mass)
	check(a.vel.length() < 0.3 and a.at.x > -266.0, "the handbrake holds all of it on the slope: %.2f m/s" % a.vel.length())
	o = await _at_winch(t)
	note("water at the tail %.2f m, it draws %.2f; %s; we %s" % [cars.towing._water(t), (b.car as Boat).draws(), o, me.mode])
	check(int(o.get("do", 0)) == Do.LOWER and float(o.s) > 0.0, "with the tail under water it can float off")
	cars.towing.done(me, Do.LOWER, b.id)
	await _until(func() -> bool: return b.pulled == null, 12.0)
	check(b.pulled == null and t.decked == 0, "it floats")
	await _wait(1.5)
	check((b.car as Boat).tied and absf(b.at.y - Sea.height(b.at.x, b.at.z)) < 0.25 and b.q.get_euler().x < 0.1, "and lies on the water: %.2f m" % b.at.y)
	check(t.car.mass < 700.0, "the trailer is light again: %.0f kg" % t.car.mass)
	check(b.at.x + 2.65 > -290.0 and b.at.x < t.at.x - 4.5, "behind the trailer: %.1f and %.1f" % [b.at.x, t.at.x])
	mine.append(b.id)


func _winch() -> void:
	var rig := await _rig("slipway", "", -271.0)
	var t: Cars.Row = rig[1]
	var b := cars.add("mudhen", 1, Vector3(-279.0, -float(Models.row("mudhen").shape.ride), float(ramp.z) + 1.2), 0.9)
	b.sec = 0
	mine.append(b.id)
	await _until(func() -> bool: return b.car != null and (b.car as Boat).tied, 6.0)
	var o := await _at_winch(t)
	check(int(o.get("do", 0)) == Do.WINCH and int(o.car) == b.id and float(o.s) > 0.0, "a boat behind it can be winched up: %s" % [o])
	cars.towing.done(me, Do.WINCH, b.id)
	check(b.pulled != null and b.pulled.kind == Towing.DECK, "it is on the rope")
	var far := 0.0
	var was := b.at
	var t0 := Time.get_ticks_msec()
	while b.pulled != null and b.pulled.t < 1.0 and Time.get_ticks_msec() - t0 < 14000:
		await get_tree().physics_frame
		far = maxf(far, b.at.distance_to(was))
		was = b.at
	check(b.pulled != null and b.pulled.t >= 1.0, "it comes up")
	check(far < 0.25, "without a jump: %.2f m in a step at most" % far)
	await _wait(0.5)
	var on: Transform3D = t.xf().affine_inverse() * b.xf()
	check(on.origin.distance_to(Towing.rest_on("slipway", "mudhen").origin) < 0.1 and on.basis.z.z > 0.99, "and rests on the bunks: %s" % on.origin)


## The whole way: up the ramp with it, onto the promenade.
func _out() -> void:
	var rig := await _rig("slipway", "kittiwake", -271.0)
	var a: Cars.Row = rig[0]
	var b: Cars.Row = rig[2]
	me.put(a.xf() * (Models.seats(a.model)[0].out as Vector3) + Vector3.UP * 0.2)
	await _wait(0.5)
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return cars.mine() == a and me.way_t >= 1.0, 8.0)
	check(cars.mine() == a, "we are at the wheel")
	drive.throttle = 0.75
	await _until(func() -> bool: return a.at.x > -229.0, 25.0)
	check(a.at.x > -229.0, "a pickup pulls it out: %.1f, %.1f m/s" % [a.at.x, a.vel.length()])
	drive.throttle = 0.0
	drive.brake = 1.0
	await _until(func() -> bool: return a.vel.length() < 0.2, 6.0)
	check(b.pulled != null and rig[1].pulled != null and b.at.y > 2.0, "boat and all: %.1f m up" % b.at.y)
	drive.brake = 0.0
	# And back down again, with only the pedals.
	await _wait(0.4)
	drive.brake = 1.0
	await _until(func() -> bool: return a.car.speed < -2.0, 6.0)
	drive.brake = 0.45
	await _until(func() -> bool: return b.at.x < -250.0, 25.0)
	drive.brake = 0.0
	drive.throttle = 0.6
	await _until(func() -> bool: return a.vel.length() < 0.5, 4.0)
	drive.throttle = 0.0
	drive.handbrake = 1.0
	check(b.at.x < -249.0 and absf(b.at.z - float(ramp.z)) < 3.4 and b.at.y < 4.4, "back down it goes too: %s" % b.at)


func _sizes() -> void:
	var rig := await _rig("slipway", "", -271.0)
	var b := cars.add("nocturne", 1, Vector3(-281.0, -float(Models.row("nocturne").shape.ride), float(ramp.z)), EAST)
	b.sec = 0
	mine.append(b.id)
	await _until(func() -> bool: return b.car != null and (b.car as Boat).tied, 6.0)
	var o := await _at_winch(rig[1])
	check(int(o.get("do", 0)) != Do.WINCH, "31 feet don't go on a trailer for 19: %s" % [o])
	for r: Cars.Row in [rig[0], rig[1]]:
		cars.remove(r.id)
	rig = await _rig("longslip", "", -271.0)
	o = await _at_winch(rig[1])
	check(int(o.get("do", 0)) == Do.WINCH, "but on the long one: %s, %s, %s" % [o, b.at, rig[1].at])
	cars.towing.done(me, Do.WINCH, b.id)
	await _until(func() -> bool: return b.pulled != null and b.pulled.t >= 1.0, 16.0)
	check(b.pulled != null and b.pulled.t >= 1.0, "it is up")


## Too far down: the trailer goes under, the boat doesn't.
func _sinks() -> void:
	var t := await _car("slipway", -262.0)
	var b := cars.add("mudhen", 0, t.at, 0.0)
	mine.append(b.id)
	await _until(func() -> bool: return b.car != null, 5.0)
	var on := Towing.Link.new()
	on.what = b.id
	cars.towing.seat_on(on, t, b)
	cars.towing.link(on)
	cars.put(t, Vector3(-300.0, -0.6, float(ramp.z)), t.q)
	await _until(func() -> bool: return b.pulled == null, 10.0)
	await _wait(3.0)
	check(b.pulled == null and absf(b.at.y - Sea.height(b.at.x, b.at.z)) < 0.3, "the boat stays up: %.2f" % b.at.y)
	check(t.at.y < -1.5, "the trailer goes down: %.2f" % t.at.y)


func _police() -> void:
	var rig := await _rig("slipway", "mudhen", -250.0)
	var stops = play.police.stops
	check(stops.notices(rig[0]) == 0.0 and not stops._holds(rig[0].id), "a boat behind a truck is nothing")
	var loads = play.loads
	var goods: String = loads.rows.keys()[0]
	loads.manifest[rig[2].id] = [[goods, 0.0, 0.0]]
	check(stops.notices(rig[0]) > 0.9, "with cases in it everybody sees them")
	loads.manifest.erase(rig[2].id)
	check(stops._behind(rig[0].id).size() == 2, "what is behind it is two things")


func _birdie() -> void:
	var g = play.garage
	var at: Vector3 = g.place()
	var t := cars.add("slipway", 0, at + Vector3(2.0, 0, 0), 0.0)
	var b := cars.add("mudhen", 0, at, 0.0)
	mine.append_array([t.id, b.id])
	me.put(at + Vector3(0, 0.3, 0))
	await _until(func() -> bool: return b.car != null and t.car != null, 20.0)
	check(g.brought(1) != b, "nobody carries a boat in")
	var on := Towing.Link.new()
	on.what = b.id
	cars.towing.seat_on(on, t, b)
	cars.towing.link(on)
	t.used = Clock.game_s
	b.used = Clock.game_s
	await _wait(0.3)
	check(g.brought(1) == b, "on a trailer it can be sold: %s" % g.brought(1))
	check(int(g.offer(b)[0]) > 150, "for $%d" % int(g.offer(b)[0]))
	g._take_away(b)
	check(not cars.rows.has(b.id) and cars.rows.has(t.id) and t.decked == 0, "they keep it, the trailer is still ours")


func _traffic() -> void:
	var hauls = play.town.hauls
	play.town.set_busy(1.0)
	var r: Cars.Row = null
	var t0 := Time.get_ticks_msec()
	while r == null and Time.get_ticks_msec() - t0 < 25000:
		await _wait(0.25)
		for x: Cars.Row in cars.rows.values():
			if x.trip != null and x.tows == 0 and x.model in ["timberline", "packmule", "overlook"]:
				r = x
				break
	check(r != null, "something that can pull one drives about")
	if r == null:
		return
	var b: Cars.Row = null
	for n in 12:
		b = hauls.hitch(r, r.trip, "slipway")
		if b.decked != 0:
			break
		cars.remove(b.id)
	check(b != null and b.decked != 0 and Models.boat((cars.rows[b.decked] as Cars.Row).model), "it brings a boat")
	if b != null and b.decked != 0:
		var o: Cars.Row = cars.rows[b.decked]
		await _wait(2.0)
		check(o.at.distance_to(b.at) < 2.5 and o.vel.distance_to(b.vel) < 1.5, "which goes along: %.1f m off, %.1f m/s" % [o.at.distance_to(b.at), o.vel.length()])
	play.town.set_busy(0.0)


func _guest_sees() -> void:
	DirAccess.remove_absolute(OUT)
	var rig := await _rig("slipway", "kittiwake", -272.5)
	var b: Cars.Row = rig[2]
	check(Game.host() == OK, "it can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/slips_test.tscn", "--", "joins", str(b.id)])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if play.players.bodies.has(2):
		var p: Vector3 = cars.towing._spots(rig[1])[0]
		(play.players.bodies[2] as Body).put(Vector3(p.x, _on(p.x) + 0.1, p.z))
		await _until(func() -> bool: return b.pulled != null and b.pulled.way < 0.0, 45.0)
		check(b.pulled == null or b.pulled.way < 0.0, "the guest let it go")
		await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
		await _wait(0.3)
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
		check(d is Dictionary and bool(d.decked) and bool(d.saw) and bool(d.off), "it saw it on the trailer, could do it, and saw it float: %s" % [d])
		check(d is Dictionary and Vector3(d.at[0], d.at[1], d.at[2]).distance_to(b.at) < 0.6, "in the same place: %s and %s" % [d, b.at])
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
	var out := {"decked": false, "saw": false, "off": false, "at": [0, 0, 0]}
	await _until(func() -> bool: return cars.rows.has(id) and cars.rows[id].car != null and Streamer.running() and me.at().x < -245.0, 30.0)
	await _wait(2.0)
	var b: Cars.Row = cars.rows.get(id)
	if b != null:
		out.decked = b.pulled != null and b.pulled.kind == Towing.DECK
		out.saw = int(cars.towing.offer(me).get("do", 0)) == Do.LOWER
		cmd.buttons = Cmd.B.USE
		await _until(func() -> bool: return b.pulled != null and b.pulled.way < 0.0, 6.0)
		cmd.buttons = 0
		await _until(func() -> bool: return b.pulled == null, 14.0)
		await _wait(3.0)
		out.off = b.pulled == null and (b.car as Boat).tied
		out.at = [b.at.x, b.at.y, b.at.z]
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
