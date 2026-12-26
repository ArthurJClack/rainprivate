extends "res://tools/tests/test_base.gd"
## Everybody else on the water (docs/systems/afloat.md): skippers who steer, other people's boats, and the Coastal Patrol:
## its rounds, its stops, what it does with somebody who runs, swims or shoots. The last part looks at it as a guest.
## `-- only <part ...>` runs just those: steer meet taxi land crowd fish guns sinks thief rounds stop papers search dump unseen haul gas chase outrun swim ashore shoot board guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Boats := preload("res://src/world/boats.gd")
const Skipper := preload("res://src/vehicles/boat/skipper.gd")
const Afloat := preload("res://src/traffic/afloat.gd")
const Police := preload("res://src/police/police.gd")
const Stops := preload("res://src/police/stops.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Strays := preload("res://src/pop/strays.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Days := preload("res://src/pop/days.gd")
const Sea := preload("res://src/world/sea.gd")
const S := Police.S
const OUT := "user://tests/afloat.json"
const HERE := Vector3(-600.0, 0.0, 330.0)

var play: Node
var police: Police
var water: Afloat
var me: Body
var cmd := Cmd.new()
var drive := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var notes: Array = []
var lines: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	Engine.max_fps = 60
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	water.most = 0
	police.stops.spared.clear()
	police.noted.connect(func(what: String, _sum: int) -> void: notes.append(what))
	play.minds.said.connect(func(_id: int, text: String, _s: float) -> void: lines.append(text))
	me.put(Vector3(-262.0, 1.3, 70.0))
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	for p: Array in [["steer", _steer], ["meet", _meet], ["taxi", _taxi], ["land", _land], ["crowd", _crowd], ["fish", _fish], ["guns", _guns], ["sinks", _sinks], ["thief", _thief],
			["rounds", _rounds], ["stop", _stop], ["papers", _papers], ["search", _search], ["dump", _dump], ["unseen", _unseen], ["haul", _haul], ["gas", _gas], ["chase", _chase], ["outrun", _outrun], ["swim", _swim], ["ashore", _ashore], ["shoot", _shoot], ["board", _board], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			await _tidy()
			await (p[1] as Callable).call()
	note("afloat %.3f ms a tick, police %.3f" % [Cost.avg(&"afloat"), Cost.avg(&"police")])
	Game.to_menu()
	await get_tree().process_frame
	done("AFLOAT")


# --------------------------------------------------------------------------------------------------------------- helpers
func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return drive
	me = play.players.mine()
	police = play.police
	water = play.afloat


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(yes: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not yes.call() and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().physics_frame


func _tidy() -> void:
	await _until(func() -> bool: return police._jail.is_empty(), 8.0)
	police.amnesty()
	notes.clear()
	lines.clear()
	drive.merge({"steer": 0.0, "throttle": 0.0, "brake": 0.0}, true)
	cmd = Cmd.new()
	if me.mode != Body.Mode.GROUND:
		me.put(Vector3(-262.0, 1.3, 70.0))
	me.health = 100.0
	for b: Afloat.Boater in water.list.duplicate():
		b.row.pilot = null
		play.cars.remove(b.row.id)
	water.list.clear()
	for r: Cars.Row in play.cars.rows.values():
		if Models.boat(r.model) and r.at.x < Skipper.EAST and police._unit_of(r) == null:
			play.cars.remove(r.id)
	police.stops._rest.clear()
	for u: Police.Unit in police.units:
		if u.force.afloat():
			if u.row != null:
				police._go_home(u)
			u.helm = null
			u.ask = 9999.0             # none until a part asks for one
	await _wait(0.3)


## A boat of ours out there, and we at the helm.
func _own(model: String, at: Vector3, yaw: float = 0.0) -> Cars.Row:
	var r: Cars.Row = play.cars.add(model, 0, at - Vector3.UP * float(Models.row(model).shape.ride), yaw)
	r.sec = 0
	me.put(at + Vector3(4.0, -1.0, 0))
	await _until(func() -> bool: return r.car != null and me.mode == Body.Mode.SWIM, 8.0)
	me.put(r.xf() * (Models.seats(model)[0].out as Vector3) + Vector3.DOWN * 0.7)
	await _wait(1.5)
	note("mode %d, %s, boat %s, out %s, %s, %s" % [me.mode, me.at(), r.at, r.xf() * (Models.seats(model)[0].out as Vector3), play.cars.door_near(me.at()), me.prompt()])
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.15)
	cmd.buttons = 0
	await _until(func() -> bool: return play.cars.mine() == r and me.way_t >= 1.0, 6.0)
	check(play.cars.mine() == r, "we are at the helm of the %s" % model)
	return r


func _unit() -> Police.Unit:
	for u: Police.Unit in police.units:
		if u.force.afloat():
			return u
	return null


## The patrol boat, right there.
func _patrol(at: Vector3, yaw: float = 0.0) -> Police.Unit:
	var u := _unit()
	police._man(u, water.boat("shearwater", at, yaw, 0))
	u.ask = 60.0
	u.off = false
	await _until(func() -> bool: return u.row != null and u.row.car != null and not u.row.car.freeze, 8.0)
	return u


func _boater(plan: String, model: String, at: Vector3) -> Afloat.Boater:
	var b := water.launch(at, plan, model)
	await _until(func() -> bool: return b.row.car != null and not b.row.car.freeze, 8.0)
	return b


# ------------------------------------------------------------------------------------------------------------- skippers
func _steer() -> void:
	me.put(HERE + Vector3(40, -1, 0))
	var all: Array[Afloat.Boater] = []
	for model: String in ["sculpin", "mudhen", "kittiwake", "shearwater", "nocturne"]:
		var b := await _boater("tour", model, HERE + Vector3(-80.0 * all.size(), 0, 0))
		b.helm.to = b.row.at + Vector3(20, 0, -50) * (1.0 if model == "sculpin" else 3.0)
		b.helm.speed = float(Models.row(model).boat.top) * 0.7
		b.helm.reach = 8.0
		b.kind = {"plan": "fish", "stay": [90, 91]}
		b.t = 99.0
		all.append(b)
	await _until(func() -> bool: return all.all(func(b: Afloat.Boater) -> bool: return b.helm.there), 45.0)
	await _wait(3.0)
	for b in all:
		check(b.helm.there, "%s gets there" % b.row.model)
		check(b.row.vel.length() < 3.0, "and stops: %.1f m/s, %.0f m from there" % [b.row.vel.length(), b.row.at.distance_to(b.helm.to)])


## Two that come at each other, two whose ways cross.
func _meet() -> void:
	me.put(HERE + Vector3(60, -1, 30))
	var pairs: Array = []
	for way: Array in [[Vector3(0, 0, -90), Vector3(1, 0, 90)], [Vector3(0, 0, -90), Vector3(90, 0, 0)], [Vector3(0, 0, -90), Vector3(-90, 0, 0)]]:
		var mid := HERE + Vector3(-60, 0, (pairs.size() - 1) * 400.0)
		var a := water.launch(mid + (way[0] as Vector3), "cross", "mudhen")
		var b := water.launch(mid + (way[1] as Vector3), "cross", "kittiwake")
		a.helm.to = mid - (way[0] as Vector3) * 1.5
		b.helm.to = mid - (way[1] as Vector3) * 1.5
		for x: Afloat.Boater in [a, b]:
			x.helm.speed = 11.0
			x.kind = {"plan": "fish", "stay": [90, 91]}
			x.t = 99.0
		pairs.append([a, b, 999.0])
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 50_000 and not pairs.all(func(p: Array) -> bool: return p[0].helm.there and p[1].helm.there):
		await get_tree().physics_frame
		for p: Array in pairs:
			p[2] = minf(float(p[2]), (p[0].row.at as Vector3).distance_to(p[1].row.at))
	for p: Array in pairs:
		check(float(p[2]) > 4.5, "they pass %.1f m from each other" % float(p[2]))
		check(p[0].helm.there and p[1].helm.there, "and both get where they were going")


## Nobody runs into a water taxi.
func _taxi() -> void:
	var t: Boats.Boat = Boats.fleet[0] if Boats.fleet[0].vel.length() > 5.0 or Boats.fleet[1].vel.length() < 5.0 else Boats.fleet[1]
	await _until(func() -> bool: return t.vel.length() > 9.0 and absf(t.vel.x) < 1.0, 75.0)
	var on := t.vel.normalized()
	var at := t.xf.origin + on * 150.0
	me.put(at + Vector3(-70, -1, 0))
	var b := await _boater("cross", "kittiwake", at)
	b.helm.to = t.xf.origin - on * 60.0
	b.end = b.helm.to
	b.helm.speed = 10.0
	var least := 999.0
	for i in 900:
		await get_tree().physics_frame
		var p := t.xf.affine_inverse() * b.row.at
		least = minf(least, maxf(absf(p.x) - Boats.HALF.x, absf(p.z) - Boats.HALF.y))
	check(least > 2.0, "%.1f m between the two hulls at the closest" % least)


## The shortest way is over an island, which we put there.
func _land() -> void:
	var a := Vector3(-570, 0, -60)
	var z := Vector3(-570, 0, -290)
	var was := Sea.floor_.duplicate()
	for j in Sea.fh:
		for i in Sea.fw:
			if Vector2(Sea.fx0 + i * Sea.fcell + 562.0, Sea.fz0 + j * Sea.fcell + 175.0).length() < 38.0:
				Sea.floor_[j * Sea.fw + i] = 1.0
	check(not Skipper.open_way(a, z), "there is something in between")
	me.put(Vector3(-640, -1, -120))
	var b := await _boater("cross", "mudhen", a)
	b.helm.to = z
	b.helm.speed = 11.0
	b.kind = {"plan": "fish", "stay": [90, 91]}
	var high := -99.0
	b.helm.reach = 12.0
	var t0 := Time.get_ticks_msec()
	while not b.helm.there and Time.get_ticks_msec() - t0 < 70_000:
		await get_tree().physics_frame
		high = maxf(high, Sea.ground(b.row.at.x, b.row.at.z))
		if Engine.get_physics_frames() % 180 == 0:
			note("%s %.1f m/s, off %.2f, slow %.2f" % [b.row.at, b.row.vel.length(), b.helm._off, b.helm._slow])
	check(b.helm.there, "round it and there, %.0f m left" % b.row.at.distance_to(z))
	check(high < -0.8 and (b.row.car as Boat).holes == 0, "with %.1f m under it at the least" % -high)
	Sea.floor_ = was


# ----------------------------------------------------------------------------------------------------- other people's boats
func _crowd() -> void:
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	check(water.share() > 0.9, "at noon everybody is out")
	Clock.game_s = 9.0 * Days.DAY + 2.0 * Days.H
	check(water.share() < 0.3, "at two in the morning hardly anybody")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	water.most = -1
	me.put(HERE + Vector3(0, -1, 0))
	await _until(func() -> bool: return water.list.size() >= 6, 60.0)
	check(water.list.size() == 6, "%d of them around us" % water.list.size())
	var from := {}
	for b in water.list:
		from[b] = b.row.at
		check(not Game.state.entities.has(b.row.id), "")
	note("%s" % [water.list.map(func(b: Afloat.Boater) -> String: return "%s %s %.0f m off%s" % [b.kind.plan, b.row.model, b.row.at.distance_to(me.at()), ", two" if b.row.mate else ""])])
	await _wait(12.0)
	var moved := from.keys().filter(func(b: Afloat.Boater) -> bool: return b.row.at.distance_to(from[b]) > 8.0).size()
	check(moved >= 4, "%d of them go somewhere" % moved)
	check(water.list.all(func(b: Afloat.Boater) -> bool: return b.row.car == null or b.row.car.basis.y.y > 0.8 and (b.row.car as Boat).fill < 0.1), "all of them the right side up and dry")
	water.most = 0
	me.put(Vector3(-262.0, 1.3, -570.0))
	await _wait(1.0)
	me.put(Vector3(200.0, 6.0, 900.0))
	await _until(func() -> bool: return water.list.is_empty(), 25.0)
	check(water.list.is_empty(), "nobody is out there once nobody is there to see it (%d)" % water.list.size())


func _fish() -> void:
	me.put(HERE + Vector3(60, -1, 0))
	var b := await _boater("fish", "mudhen", HERE)
	b.helm.to = HERE + Vector3(0, 0, 60)
	b.t = 8.0
	await _until(func() -> bool: return b.helm.stay, 40.0)
	await _wait(5.0)
	check(b.helm.stay and b.row.vel.length() < 1.2, "it lies there and fishes, %.1f m/s" % b.row.vel.length())
	var to := b.helm.to
	await _until(func() -> bool: return not b.helm.stay, 10.0)
	check(not b.helm.stay and b.helm.to != to, "and then tries somewhere else")


func _guns() -> void:
	me.put(HERE + Vector3(60, -1, 0))
	var b := await _boater("fish", "kittiwake", HERE)
	b.helm.stay = true
	b.t = 99.0
	await _wait(1.0)
	var id := Players.id_of(1)
	play.combat.shot.emit(id, "harbor_9", me.at(), PackedVector3Array([Vector3.LEFT]), true)
	check(b.runs > 0.0 and lines.size() == 1, "a shot scares them: '%s'" % [lines])
	await _until(func() -> bool: return b.row.vel.length() > 11.0, 14.0)
	check(b.row.vel.length() > 11.0 and (b.row.at - me.at()).dot(b.row.vel) > 0.0, "off they go, %.1f m/s" % b.row.vel.length())
	await _wait(0.5)
	var f := police.forces[-1]
	check(f.book.cases.size() == 1 and f.book.cases[0].what == "shots", "and the Coastal Patrol has heard of it")
	check(police.radio.place(HERE).begins_with("the water off "), "'%s'" % police.radio.place(HERE))


func _sinks() -> void:
	me.put(HERE + Vector3(30, -1, 0))
	var b := await _boater("tour", "mudhen", HERE)
	var r := b.row
	b.helm.stay = true                 # or they are far off by the time it goes down
	(r.car as Boat).holes = 9
	await _until(func() -> bool: return not water.list.has(b), 40.0)
	check(not water.list.has(b) and not r.npc, "they are out before it goes down")
	await _wait(1.0)
	check(play.players.strays.has(Strays.id_of(r.id)), "somebody swims")
	if play.players.strays.has(Strays.id_of(r.id)):
		var s: Body = play.players.strays[Strays.id_of(r.id)]
		await _wait(4.0)
		check(s.mode == Body.Mode.SWIM and s.health > 50.0, "(%d, %.0f)" % [s.mode, s.health])


## What a pair of hands can do on the road it can do out here.
func _thief() -> void:
	var b := await _boater("fish", "mudhen", HERE)
	b.helm.stay = true
	b.t = 99.0
	await _until(func() -> bool: return b.row.vel.length() < 0.8, 12.0)
	var r := b.row
	me.put(r.xf() * Vector3(1.7, -0.7, 0.5))
	await _until(func() -> bool: return me.mode == Body.Mode.SWIM, 5.0)
	me.put(r.xf() * Vector3(1.7, -0.7, 0.5))
	await _wait(0.4)
	note("%s" % [me.choices().map(func(c: Dictionary) -> String: return c.text)])
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.2)
	cmd.buttons = 0
	await _until(func() -> bool: return play.cars.mine() == r and me.way_t >= 1.0, 9.0)
	check(play.cars.mine() == r and not r.npc, "it's ours now")
	await _until(func() -> bool: return Game.state.entities.has(r.id), 12.0)
	check(not water.list.has(b) and Game.state.entities.has(r.id), "and in the save like any other")
	drive.throttle = 1.0
	await _wait(4.0)
	check(r.vel.length() > 4.0, "off with it, %.1f m/s" % r.vel.length())


# ------------------------------------------------------------------------------------------------------- the Coastal Patrol
func _rounds() -> void:
	var f := police.forces[-1]
	check(f.afloat() and String(f.row.short) == "CCP", "the last agency has boats")
	check(police.agencies.whose(HERE) == f and police.agencies.whose(Vector3(-262, 1.3, 70)) != f and police.agencies.whose(Vector3(-420, 0, 70)) == f, "the water is theirs, the docks are not")
	var u := _unit()
	u.ask = 0.0
	u.off = true
	me.put(Vector3(-262.0, 1.3, 70.0))
	await _until(func() -> bool: return u.row != null, 20.0)
	check(u.row != null and u.state == S.BEAT, "a boat goes on its rounds")
	if u.row == null:
		return
	var from := u.row.at
	check(police._off(from) > 400.0, "%.0f m off" % police._off(from))
	await _wait(8.0)
	check(u.row != null and u.row.at.distance_to(from) > 20.0, "it is on its way, %s" % ["as a place on the map" if u.row.car == null else "as a boat"])
	u.row.pilot = null
	if u.row.car != null:
		play.cars._drop_car(u.row)
	u.row.at = Vector3(-700, 0, 880)
	me.put(Vector3(-600, -1, 300))
	await _wait(2.0)
	check(u.row.pilot == null and u.row.car == null, "nobody works out a boat %.0f m away" % police._off(u.row.at))
	me.put(Vector3(-600, -1, 640))
	await _until(func() -> bool: return u.row.car != null and u.row.vel.length() > 2.0, 10.0)
	check(u.row.car != null, "nearer it is one")


## Too fast by the docks.
func _stop() -> void:
	var r := await _own("kittiwake", Vector3(-370, 0, 330))
	var u := await _patrol(Vector3(-440, 0, 280), 0.0)
	drive.throttle = 0.62
	await _until(func() -> bool:
		drive.steer = clampf(-(r.at.x + 360.0) * 0.03 + r.spin.y * 1.2, -0.6, 0.6)      # north, along the shore
		return u.stop != null, 25.0)
	check(u.stop != null and u.stop.why == "wake", "we are too fast here (%s, %.1f m/s, x %.0f)" % [u.stop.why if u.stop != null else "-", r.vel.length(), r.at.x])
	check(u.row.windows & Cars.BEACON != 0 and notes.has("pull"), "lights on")
	drive.merge({"throttle": 0.0, "steer": 0.0}, true)
	await _until(func() -> bool:
		if Engine.get_physics_frames() % 120 == 0:
			note("%s v %.1f d %.1f, theirs %.1f in (%.1f %.1f %.1f) side %.0f beside %s off %.2f slow %.2f" % [r.at, r.vel.length(), u.row.at.distance_to(r.at), u.row.vel.length(), u.row.car.throttle_input, u.row.car.brake_input, u.row.car.steer_input, u.helm._side, u.helm.beside, u.helm._off, u.helm._slow])
		return u.stop == null or u.stop.phase == Stops.Phase.ASK, 45.0)
	check(u.stop != null and u.stop.phase == Stops.Phase.ASK, "they come alongside, %.1f m" % u.row.at.distance_to(r.at))
	if u.stop == null:
		return
	check(police.flotilla.said.get("stop", 0) > 0 and lines.size() > 1, "%s" % [lines])
	await _until(func() -> bool: return not police.window.is_empty(), 4.0)
	check(not police.window.is_empty(), "we can answer: %s" % [police.window])
	var far := 0.0
	for i in 150:
		await get_tree().physics_frame
		far = maxf(far, u.row.at.distance_to(r.at)) if u.stop != null else far
	check(far < 6.5, "the two lie side by side, %.1f m at most" % far)
	check((r.car as Boat).holes == 0 and (u.row.car as Boat).holes == 0, "without a scratch")
	police.stops.mood = 0.9
	if u.stop != null:
		police.stops.say(1, "silent")
	await _until(func() -> bool:
		if u.stop != null and u.stop.phase == Stops.Phase.ASK and u.stop.win.options(500).has("let"):
			police.stops.say(1, "let")
		return u.stop == null and u.state == S.BEAT, 30.0)
	check(u.stop == null and u.state == S.BEAT and me.mode == Body.Mode.RIDE, "and off they go again (%s)" % [notes])
	check(notes.has("ticket") or notes.has("warning"), "")
	police.stops.mood = -1.0


## All the reasons there are.
func _papers() -> void:
	var r := await _own("mudhen", HERE)
	var u := await _patrol(HERE + Vector3(30, 0, 10), 0.0)
	u.force.row = u.force.row.duplicate(true)
	u.force.row.stops.check = 0.0
	for i in 40:
		police.flotilla.look(u, 1, me, 30.0)
	check(u.stop == null, "nothing wrong with us")
	u.force.row.stops.curious = 1.0
	var l: Object = play.loads.make("smokes", r.at, 0.0)
	l.rec.car = r.id
	play.loads.manifest[r.id] = [["smokes", 0, 0, 0.0]]
	police.flotilla.look(u, 1, me, 30.0)
	check(u.stop != null and u.stop.why == "cargo", "crates in an open boat (%s)" % [u.stop.why if u.stop != null else "-"])
	play.loads.manifest.erase(r.id)
	play.loads.destroy(l, "tidied")


## What we carry is found, and we with it.
func _search() -> void:
	var r := await _own("mudhen", HERE)
	var l: Object = play.loads.make("smokes", me.at(), 0.0)
	play.loads.put_in(l, r.id)
	await _wait(0.8)
	check(play.loads.manifest.has(r.id), "a case is aboard")
	var u := await _patrol(HERE + Vector3(26, 0, 10), 0.0)
	police.stops.begin(u, 1, r, "cargo")
	police.stops.mood = 0.1
	await _until(func() -> bool: return u.stop == null or u.stop.phase == Stops.Phase.ASK, 40.0)
	await _wait(1.6)
	police.stops.say(1, "papers")
	await _until(func() -> bool: return u.stop == null, 25.0)
	check(notes.has("seized"), "they find it: %s, %s" % [notes, lines.slice(-3)])
	await _until(func() -> bool: return notes.has("arrested"), 25.0)
	check(notes.has("arrested"), "and take us in")
	await _until(func() -> bool: return me.at().x > -250.0, 8.0)
	check(me.at().x > -250.0, "to the city's cells (%.0f)" % me.at().x)
	police.stops.mood = -1.0


## With them close enough to see it: no questions, a chase, and one of them stops for the case.
func _dump() -> void:
	var r := await _own("kittiwake", HERE)
	var l: Object = play.loads.make("pistols", me.at(), 0.0)
	play.loads.put_in(l, r.id)
	var u := await _patrol(HERE + Vector3(55, 0, 30), 0.0)
	police.stops.begin(u, 1, r, "check")
	await _wait(0.6)
	cmd.yaw = PI * 0.5                 # over the left side
	await _wait(0.1)
	Net.calls.send(&"overboard", 0, 1)
	await _wait(1.6)
	var at: Vector3 = play.loads.place(l)
	var side := (r.xf().affine_inverse() * at).x
	check(int(l.rec.car) == 0 and not play.loads.manifest.has(r.id) and side < -0.8, "it is out, over the side we looked at (%.1f m)" % side)
	check(at.y > -0.8 and at.y < 0.3, "and floats (%.2f m)" % at.y)
	check(u.case != null and u.case.what == "gunrunning" and u.stop == null and int(police.flotilla.said.get("dumped", 0)) > 0, "they saw that: %s" % [u.case.what if u.case != null else "-"])
	drive.throttle = 1.0               # and off we go
	for i in 15:
		await _until(func() -> bool: return not play.loads.all.has(l.id), 2.0)
		if play.loads.all.has(l.id) and u.row != null:
			var h: Skipper = u.helm
			note("%.1f m, %.1f m/s, stay %s there %s to %s speed %.1f, in it %s" % [u.row.at.distance_to(play.loads.place(l)), u.row.vel.length(), h.stay, h.there, h.to, h.speed, u.row.xf().affine_inverse() * play.loads.place(l)])
	note("level %d, state %d, %s, %s m from it, ours %.0f" % [u.case.level if u.case != null else -1, u.state, police.flotilla._hook, u.row.at.distance_to(play.loads.place(l)) if u.row != null and play.loads.all.has(l.id) else -1.0, u.row.at.distance_to(r.at) if u.row != null else -1.0])
	check(not play.loads.all.has(l.id) and int(police.flotilla.said.get("fished", 0)) > 0, "they fish it out")
	var d := u.row.at.distance_to(r.at) if u.row != null else 0.0
	check(d > 60.0, "which gets us %.0f m" % d)
	drive.throttle = 0.0


## Nobody saw it: a search finds nothing, but what lies in the water they take along.
func _unseen() -> void:
	var r := await _own("kittiwake", HERE)
	var l: Object = play.loads.make("smokes", me.at(), 0.0)
	play.loads.put_in(l, r.id)
	var u := await _patrol(HERE + Vector3(-60, 0, 330), 0.0)
	Net.calls.send(&"overboard", 0, 1)
	await _wait(1.0)
	check(not play.loads.manifest.has(r.id) and u.case == null and u.force.book.cases.is_empty(), "%.0f m off nobody sees it" % u.row.at.distance_to(r.at))
	var was := float(l.rec.cond)
	await _wait(5.0)
	check(float(l.rec.cond) < was - 0.01, "smokes don't like the water (%.2f to %.2f)" % [was, float(l.rec.cond)])
	u.row.car.global_position += Vector3(30, 0, -290)
	u.ask = 0.0
	await _until(func() -> bool: return not play.loads.all.has(l.id), 40.0)
	check(not play.loads.all.has(l.id) and u.case == null, "they come across it, and it could be anybody's")


## Thrown out and hauled in again.
func _haul() -> void:
	var r := await _own("mudhen", HERE)
	for g: String in ["geoduck", "pistols"]:
		play.loads.put_in(play.loads.make(g, me.at(), 0.0), r.id)
	for i in 3:
		Net.calls.send(&"overboard", 0, 1)
		await _wait(0.7)
	check(not play.loads.manifest.has(r.id), "both are out")
	var n: int = play.loads.overboard.beside(r)
	for l: Object in play.loads.all.values():
		if l.goods in ["geoduck", "pistols"] and int(l.rec.car) == 0 and play.loads.place(l).distance_to(r.at) < 80.0:
			note("%s at %s, wet %s, %.1f m/s" % [l.goods, r.xf().affine_inverse() * play.loads.place(l), play.loads.overboard.wet(l.n), r.vel.length()])
	check(n >= 0 and play.loads.overboard.word(r, n) == "HAUL IT IN", "one is within reach")
	var list: Array = []
	play._side_prompts(list, me)
	check(list.size() == 1 and list[0].act == "use", "and there is a button for it %s" % [list])
	for i in 2:
		await _until(func() -> bool: return play.loads.overboard.beside(r) >= 0, 6.0)
		Net.calls.send(&"haul_in", play.loads.overboard.beside(r), 1)
		await _wait(0.8)
	check((play.loads.manifest.get(r.id, []) as Array).size() == 2, "both are in again")
	r.car.linear_velocity = Vector3(0, 0, -9)
	Net.calls.send(&"overboard", 0, 1)
	await _wait(0.4)
	check(play.loads.overboard.beside(r) < 0, "not at speed")
	for l: Object in play.loads.all.values():
		if l.goods in ["geoduck", "pistols"] and (int(l.rec.car) == r.id or play.loads.place(l).distance_to(r.at) < 80.0):
			play.loads.destroy(l, "tidied")


## The pump at the dock.
func _gas() -> void:
	var dock := -1
	for i in play.life.sites.size():
		if play.life.sites[i].kind == "dock" and dock < 0:
			dock = i
	check(dock >= 0, "there is a pump")
	var p: Dictionary = play.life.sites[dock].pumps[0]
	for r: Cars.Row in play.cars.rows.values():
		if Models.boat(r.model) and Vector2(r.at.x - float(p.x), r.at.z - float(p.z)).length() < 14.0:
			play.cars.remove(r.id)
	var b: Dictionary = Cars.Berths.all(play.players.spots.data.docks)[0]
	var lie := Cars.Berths.lay(b, Models.row("kittiwake").shape)
	var r: Cars.Row = play.cars.add("kittiwake", 0, lie[0], lie[1])
	r.sec = 0
	me.put(Vector3(float(p.x), float(p.y) + 0.1, float(p.z)))
	cmd.yaw = PI
	await _until(func() -> bool: return r.car != null and me.mode == Body.Mode.GROUND, 8.0)
	await _wait(0.6)
	r.car.fuel_l = 20.0
	await _wait(0.3)
	check(absf(me.at().y - float(p.y)) < 0.35 and Vector2(me.at().x - float(p.x), me.at().z - float(p.z)).length() < 0.4, "we stand in front of it (%s, %s)" % [me.at(), p])
	check(me.prompt().begins_with("FILL UP THE"), "'%s'" % me.prompt())
	Wallet.change(1, 200, &"test")
	var had := Wallet.has(1)
	cmd.buttons = Cmd.B.USE
	await _wait(0.15)
	cmd.buttons = 0
	await _wait(3.0)
	check(r.car.fuel_l > 25.0 and not play.life.pumping.is_empty(), "it runs (%.1f l, %s)" % [r.car.fuel_l, play.life.pumping])
	check(me.prompt().begins_with("STOP AT $"), "'%s'" % me.prompt())
	for i in 2:
		cmd.buttons = Cmd.B.USE
		await _wait(0.15)
		cmd.buttons = 0
		await _wait(0.6)
	check(play.life.pumping.is_empty() and Wallet.has(1) < had, "and is paid for ($%d left)" % Wallet.has(1))
	r.car.fuel_l = r.car.fuel_tank
	await _wait(0.2)
	check(not me.prompt().begins_with("FILL"), "nothing for a full tank")


## Somebody who doesn't stop, in a boat that is slower than theirs.
func _chase() -> void:
	var r := await _own("mudhen", HERE, 0.0)
	var u := await _patrol(HERE + Vector3(40, 0, 30), 0.0)
	police.stops.begin(u, 1, r, "check")
	drive.throttle = 1.0
	await _until(func() -> bool: return u.case != null, 40.0)
	check(u.case != null and u.case.what == "evading" and notes.has("ran"), "we run (%s)" % [notes])
	await _until(func() -> bool: return u.state == S.CHASE and u.helm.beside, 30.0)
	check(u.helm.beside, "they are beside us at %.1f m/s, %.1f m" % [r.vel.length(), u.row.at.distance_to(r.at)])
	var with := 0
	for i in 480:
		await get_tree().physics_frame
		with += int(u.row.at.distance_to(r.at) < 14.0)
	check(with > 380, "and stay there, %d of 480" % with)
	drive.throttle = 0.0
	await _until(func() -> bool: return notes.has("arrested"), 30.0)
	check(notes.has("arrested"), "we give up, and that is that")
	check(u.state in [S.BEAT, S.RESPOND], "")


## The black one is faster.
func _outrun() -> void:
	me.put(Vector3(-262.0, 1.3, 70.0))
	var r := await _own("nocturne", Vector3(-700, 0, 700), 0.0)
	var u := await _patrol(Vector3(-660, 0, 730), 0.0)
	police._assign(u, police._witness(u.force, "evading", Players.id_of(1), me, r.at, 0, 0.8))
	drive.throttle = 1.0
	var most := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 42_000 and police.heat_of(1) > 0 or Time.get_ticks_msec() - t0 < 3000:
		await get_tree().physics_frame
		drive.steer = clampf((r.at.x + 690.0) * -0.02 + r.spin.y * 1.0 + 0.0, -0.4, 0.4)
		if r.at.z < -950.0:
			drive.throttle = 0.0
		if u.row != null:
			most = maxf(most, u.row.at.distance_to(r.at))
	check(most > 150.0, "%.0f m between us" % most)


func _swim() -> void:
	me.put(HERE + Vector3(0, -1, 0))
	var u := await _patrol(HERE + Vector3(60, 0, 40), 0.0)
	await _until(func() -> bool: return me.mode == Body.Mode.SWIM, 5.0)
	police._assign(u, police._witness(u.force, "contraband", Players.id_of(1), me, me.at(), 0, 0.8))
	await _until(func() -> bool:
		if Engine.get_physics_frames() % 180 == 0 and u.row != null:
			note("%s, state %d, %.1f m off at %.1f, %s" % [me.at(), u.state, u.row.at.distance_to(me.at()), u.row.vel.length(), police._cuff])
		return notes.has("arrested"), 45.0)
	check(notes.has("arrested"), "a swimmer is fished out, %s" % [lines])
	check(me.health > 60.0, "and not run over (%.0f)" % me.health)


func _ashore() -> void:
	me.put(Vector3(-262.0, 1.3, 70.0))
	var u := await _patrol(Vector3(-420, 0, 70), 0.0)
	var c := police._witness(u.force, "contraband", Players.id_of(1), me, me.at(), 0, 0.8)
	police._assign(u, c)
	for i in 18:
		police._spot(c, Players.id_of(1), me)
		await _wait(1.0)
	check(u.row != null and u.row.at.x < Skipper.EAST and u.row.at.distance_to(me.at()) < 110.0, "they wait outside, %.0f m off" % u.row.at.distance_to(me.at()))
	check(c.told.size() > 0, "and tell the city")
	check(police.forces[0].book.cases.size() > 0, "which comes on wheels")


func _shoot() -> void:
	var r := await _own("mudhen", HERE, 0.0)
	var u := await _patrol(HERE + Vector3(24, 0, 0), 0.0)
	var c := police._witness(u.force, "killing", Players.id_of(1), me, me.at(), 0, 0.8)
	c.level = maxi(c.level, 3)
	police._assign(u, c)
	var shots := [0]
	play.combat.shot.connect(func(id: int, _g: String, from: Vector3, _r: PackedVector3Array, _m: bool) -> void:
		if id == u.crew[1].id:
			shots[0] += 1
			if from.distance_to(u.row.at) > 4.0:
				shots[0] -= 100)
	drive.throttle = 0.9
	await _until(func() -> bool: return shots[0] >= 6 or me.health <= 0.0, 40.0)
	check(shots[0] >= 4, "they shoot back at somebody like that: %d shots, we are at %.0f" % [shots[0], me.health])
	check((u.row.car as Boat).holes == 0, "not at themselves")
	me.health = 100.0
	r.car.fuel_l = r.car.fuel_l


## Somebody takes theirs.
func _board() -> void:
	var u := await _patrol(HERE, 0.0)
	var r := u.row
	u.helm.stay = true
	u.t = 0.0
	u.helm.to = r.at
	await _until(func() -> bool: return r.vel.length() < 0.8, 12.0)
	var out: Vector3 = Models.seats(r.model)[0].out
	me.put(r.xf() * out + Vector3.DOWN * 0.7)
	await _until(func() -> bool: return me.mode == Body.Mode.SWIM, 5.0)
	await _wait(1.0)
	me.put(r.xf() * out * Vector3(1, 0, 1) + Vector3.DOWN * 1.4)
	await _wait(0.1)
	note("%s %.1f m off, %.1f m/s" % [me.choices().map(func(c: Dictionary) -> String: return c.text), me.at().distance_to(r.at), r.vel.length()])
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.2)
	cmd.buttons = 0
	await _until(func() -> bool: return play.cars.mine() == r and me.way_t >= 1.0, 9.0)
	await _wait(0.4)
	check(play.cars.mine() == r and u.row == null and u.state == S.LOST, "theirs is ours (%s, %d, npc %s, mode %d, %s, %s)" % [play.cars.mine() == r, u.state, r.npc, me.mode, u.row, notes])
	check(police.heat_of(1) >= 2, "and they mind: %d" % police.heat_of(1))


# --------------------------------------------------------------------------------------------------------------- two players
func _guest_sees() -> void:
	check(Game.host() == OK, "it can be hosted")
	me.put(HERE + Vector3(30, -1, 0))
	var b := await _boater("tour", "kittiwake", HERE + Vector3(0, 0, 60))
	var u := await _patrol(HERE + Vector3(0, 0, -60), 0.0)
	u.row.windows |= 64
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/afloat_test.tscn", "--", "joins", str(b.row.id), str(u.id)])
	var round_ := func() -> void:      # close by all the time, however long the other game takes to start
		b.helm.there = false
		b.helm.to = HERE + Vector3(-60, 0, 0).rotated(Vector3.UP, Time.get_ticks_msec() * 0.0004)
	await _until(func() -> bool:
		round_.call()
		return play.players.bodies.has(2), 25.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if play.players.bodies.has(2):
		await _wait(0.5)
		(play.players.bodies[2] as Body).put(HERE + Vector3(26, -1, 6))
		var t0 := Time.get_ticks_msec()
		while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 60_000:
			await get_tree().physics_frame
			round_.call()
			u.helm.stay = true
			u.ask = 30.0
			u.row.windows |= 64
		await _wait(0.5)
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
		check(d is Dictionary, "the guest reports back")
		if d is Dictionary:
			check(bool(d.npc) and bool(d.ran), "it saw somebody at the helm, and the engine running %s" % [d])
			check(float(d.jump) < 1.2, "the boat goes along smoothly there: %.2f m at most in a frame" % float(d.jump))
			check(bool(d.beacon), "and the patrol's lights")
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	var ids := Array(OS.get_cmdline_user_args().slice(1)).map(func(s: String) -> int: return int(s))
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	_find()
	var cars: Cars = play.cars
	await _until(func() -> bool: return Streamer.running() and Net.clock.synced and cars.rows.has(ids[0]) and cars.rows.has(ids[1]) and me.at().x < -400.0, 30.0)
	var out := {"npc": false, "ran": false, "jump": 99.0, "beacon": false}
	var a: Cars.Row = cars.rows.get(ids[0])
	var b: Cars.Row = cars.rows.get(ids[1])
	if a != null and b != null:
		await _until(func() -> bool: return a.car != null and b.car != null, 10.0)
		await _wait(3.0)
		if a.car == null:
			out.gone = [-1, me.at(), a.at, cars.rows.get(ids[0]) == a]
		await _until(func() -> bool: return a.car != null, 10.0)
		var last := Vector3(a.car.position.x + play.world.offset_x, 0, a.car.position.z + play.world.offset_z)
		out.jump = 0.0
		for i in 400:
			await get_tree().physics_frame
			if a.car == null:          # out of our reach
				out.gone = [i, me.at(), a.at, cars.rows.get(ids[0]) == a]
				break
			var on := Vector3(a.car.position.x + play.world.offset_x, 0, a.car.position.z + play.world.offset_z)
			out.jump = maxf(out.jump, on.distance_to(last))
			last = on
		out.npc = a.npc
		out.ran = a.car != null and a.car.drivetrain.running
		out.beacon = b.windows & Cars.BEACON != 0
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	await _wait(1.0)
	get_tree().quit()
