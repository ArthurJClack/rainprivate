extends "res://tools/tests/test_base.gd"
## Pulling things: a trailer on a ball, a car on a strap, a car on a deck. First the bare physics on a flat pad, then with
## a player's own hands and the list in cars.gd (tools/tests/towing_net_test.gd has it between two of them, in the district).
## TRACE=1 prints every run.

const Car := preload("res://src/vehicles/car/car.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Models := preload("res://src/vehicles/models.gd")
const Under := preload("res://src/world/underfoot.gd")
const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Spots := preload("res://src/actors/spots.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const DT := 1.0 / 60.0

## What src/vehicles/life/life.gd passes on.
class Care:
	var cars: Cars
	func offer(b: Body) -> Dictionary: return cars.towing.offer(b) if b.mode == Body.Mode.GROUND else {}
	func at_work(b: Body, what: int, id: int) -> Dictionary: return cars.towing.at_work(b, what, id)
	func done(b: Body, what: int, id: int) -> void: cars.towing.done(b, what, id)
	func low(_what: int) -> bool: return false
	func press(_b: Body, _o: Dictionary) -> void: pass

var world: Origin
var players: Players
var cars: Cars
var raw := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var cmd := Cmd.new()

var _left := 0


func _ready() -> void:
	Under.wetness = 0.0
	Under.pools = 0.0
	Models.prepare()
	for one: Callable in [] if OS.get_environment("HANDS") != "" else [_stands.bind("landing"), _stands.bind("dovetail"), _pulls.bind("timberline", "dovetail"), _pulls.bind("overlook", "lunchbox"), _pulls.bind("timberline", "stowaway"), _backs, _backs_with_help.bind("timberline", "landing", 1.0), _backs_with_help.bind("overlook", "stowaway", -1.0), _straps]:
		_left += 1
		_do(one)
	while _left > 0:
		await get_tree().physics_frame
	await _by_hand()
	done("TOWING")


func _do(one: Callable) -> void:
	await one.call()
	_left -= 1


func _pad() -> SubViewport:
	var room := SubViewport.new()
	room.own_world_3d = true
	add_child(room)
	var pad := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 9000)
	cs.shape = box
	pad.add_child(cs)
	pad.position.y = -1.0
	pad.set_meta(&"surface", "tarmac")
	room.add_child(pad)
	return room


func _car(room: Node, id: String, z: float) -> Car:
	var c: Car
	if Models.trailer(id):
		var t := Trailer.new()
		t.setup_row(Models.row(id))
		c = t
	else:
		c = Car.new()
		c.setup(Models.spec(id))
		c.fit_box(id)
	c.damage = null
	room.add_child(c)
	c.set_physics_process(false)
	c.global_transform = Transform3D(Basis(), Vector3(0, float(Models.row(id).shape.ride) + 0.03, z))
	c.drivetrain.on_reset()
	return c


func _steps(cars: Array, s: float, each := Callable()) -> void:
	for n in roundi(s * 60.0):
		await get_tree().physics_frame
		if each.is_valid() and each.call(n) == true:
			return
		for c: Car in cars:
			c._physics_process(DT)


func _say(x: String) -> void:
	if OS.get_environment("TRACE") != "":
		print("  " + x)


func _stands(id: String) -> void:
	var t := _car(_pad(), id, 0.0)
	await _steps([t], 4.0)
	var at := t.position
	var tip := rad_to_deg(t.basis.get_euler().x)
	_say("%s stands: %.3f high, nose %.1f deg, %.0f kg" % [id, at.y, tip, t.mass])
	check(absf(tip) < 6.0 and Vector2(at.x, at.z).length() < 0.1, "%s stands on its jack (%.1f degrees)" % [id, tip])
	await _steps([t], 3.0)
	check(t.position.distance_to(at) < 0.02, "%s stays there" % id)


## Somebody at the wheel, a trailer on the ball.
func _rig(tower: String, id: String) -> Array:
	var room := _pad()
	var c := _car(room, tower, 0.0)
	var s: Dictionary = Models.row(tower).shape
	var hook := Pull.hook(s, 1.0)
	var t: Trailer = _car(room, id, hook.z - float(Models.row(id).shape.nose))
	c.driven = true
	c.esc = "sport"
	c.abs_on = true
	t.abs_on = true
	c.select(Car.Sel.DRIVE)
	c.brake_input = 1.0
	t.driven = true
	t.stand(false)
	c.trailing = t.mass
	c.set_meta(&"j", Pull.ball(c, hook, t, t.cup()))
	await _steps([c, t], 1.5)
	c.brake_input = 0.0
	return [c, t, hook]


func _gap(rig: Array) -> float:
	return ((rig[0] as Car).transform * (rig[2] as Vector3)).distance_to((rig[1] as Car).transform * (rig[1] as Trailer).cup())


func _fold(rig: Array) -> float:
	return rad_to_deg((rig[0] as Car).basis.z.signed_angle_to((rig[1] as Car).basis.z, Vector3.UP))


func _pulls(tower: String, id: String) -> void:
	var rig := await _rig(tower, id)
	var c: Car = rig[0]
	var t: Trailer = rig[1]
	var name_ := "%s with a %s" % [tower, id]
	check(_gap(rig) < 0.03, "%s: the cup sits on the ball (%.3f m)" % [name_, _gap(rig)])
	var worst := [0.0, 0.0, 0.0]
	var look := func(_n: int) -> void:
		t.brake_input = Pull.pedal(c)
		worst[0] = maxf(worst[0], _gap(rig))
		worst[1] = maxf(worst[1], absf(_fold(rig)))
		worst[2] = maxf(worst[2], absf(t.basis.get_euler().z))
	c.throttle_input = 1.0
	var t0 := [0.0]
	await _steps([c, t], 40.0, func(n: int) -> bool:
		look.call(n)
		t0[0] = n * DT
		return c.speed > 22.0)
	_say("%s: to %.1f m/s in %.1f s, gap %.3f fold %.1f" % [name_, c.speed, t0[0], worst[0], worst[1]])
	check(c.speed > 21.9 and float(t0[0]) > 5.0 and float(t0[0]) < 38.0, "%s gets to 50 mph in %.1f s" % [name_, t0[0]])
	check(float(worst[1]) < 7.0 and absf(_fold(rig)) < 3.0, "%s runs straight (%.1f degrees at worst)" % [name_, worst[1]])
	# A quick lane change and it settles again.
	c.throttle_input = 0.25
	worst.fill(0.0)
	await _steps([c, t], 5.0, func(n: int) -> void:
		look.call(n)
		c.steer_input = 0.12 if n < 25 else (-0.12 if n < 50 else 0.0))
	_say("%s: lane change, fold %.1f, roll %.2f, after %.1f" % [name_, worst[1], worst[2], _fold(rig)])
	check(float(worst[1]) > 0.5 and float(worst[1]) < 25.0 and absf(_fold(rig)) < 2.0, "%s sways and settles (%.1f degrees, then %.1f)" % [name_, worst[1], _fold(rig)])
	c.throttle_input = 0.0
	c.brake_input = 0.7
	var from := c.position.z
	var v := c.speed
	await _steps([c, t], 12.0, func(n: int) -> bool:
		look.call(n)
		return c.speed < 0.2)
	_say("%s: stops from %.1f in %.0f m, gap %.3f fold %.1f" % [name_, v, from - c.position.z, worst[0], _fold(rig)])
	check(c.speed < 0.3 and v * v / 2.0 / maxf(from - c.position.z, 0.1) > 4.0, "%s stops (%.0f m from %.0f m/s)" % [name_, from - c.position.z, v])
	check(float(worst[0]) < 0.06, "%s stays on the ball (%.3f m at worst)" % [name_, worst[0]])
	check(t.position.y > 0.3 and t.basis.y.y > 0.99, "%s is on its wheels" % name_)
	# Waiting at a light: nothing shakes.
	await _steps([c, t], 1.5, func(_n: int) -> void: t.brake_input = Pull.pedal(c))
	var was := PackedFloat32Array([t.wheels[2].compression, t.wheels[3].compression])
	var shake := [0.0]
	await _steps([c, t], 1.5, func(_n: int) -> void:
		t.brake_input = Pull.pedal(c)
		for i in 2:
			shake[0] = maxf(shake[0], absf(t.wheels[2 + i].compression - was[i]) / DT)
			was[i] = t.wheels[2 + i].compression)
	check(float(shake[0]) < 0.01, "%s stands still (springs at %.3f m/s)" % [name_, shake[0]])


## Backward with the wheel turned it folds, and stops folding when they touch.
func _backs() -> void:
	var rig := await _rig("timberline", "landing")
	var c: Car = rig[0]
	var t: Trailer = rig[1]
	c.select(Car.Sel.REVERSE)
	c.throttle_input = 0.25
	c.steer_input = 0.7
	var most := [0.0]
	await _steps([c, t], 9.0, func(_n: int) -> void:
		most[0] = maxf(most[0], absf(_fold(rig)))
		c.throttle_input = 0.25 if c.speed > -2.0 else 0.0)
	_say("backs up: folds to %.0f, gap %.3f, up %.2f, %.1f m/s" % [most[0], _gap(rig), t.basis.y.y, c.speed])
	check(float(most[0]) > 40.0, "backing up folds it (%.0f degrees)" % most[0])
	check(float(most[0]) < 125.0 and _gap(rig) < 0.12, "but never through the truck")


func _straps() -> void:
	var room := _pad()
	var c := _car(room, "timberline", 0.0)
	var b := _car(room, "plover", 9.0)
	c.driven = true
	c.esc = "sport"
	c.select(Car.Sel.DRIVE)
	c.brake_input = 1.0
	b.engine_off()
	b.park()
	await _steps([c, b], 1.5)
	c.brake_input = 0.0
	var ha := Pull.hook(Models.row("timberline").shape, 1.0)
	var hb := Pull.hook(Models.row("plover").shape, -1.0)
	var most := [0.0, INF]
	b.rolls = true
	var tie := func(_n: int) -> void:
		var pa := c.transform * ha
		var pb := b.transform * hb
		var gap := pa.distance_to(pb)
		most[1] = minf(most[1], gap)
		most[0] = maxf(most[0], Pull.strap(c, ha, b, hb, c.linear_velocity, b.linear_velocity, 4.5, true, true))
		Pull.follow(b, hb, pa, gap, (b.linear_velocity - c.linear_velocity).dot((pa - pb).normalized()), Pull.pedal(c))
	c.throttle_input = 0.35
	await _steps([c, b], 9.0, tie)
	_say("strap: %.1f and %.1f m/s, %.0f N at most, closest %.1f" % [c.speed, b.speed, most[0], most[1]])
	check(b.speed > 5.0 and absf(b.speed - c.speed) < 1.5, "a car on a strap comes along (%.1f and %.1f m/s)" % [c.speed, b.speed])
	check(float(most[0]) < float(Pull.table().strap.holds), "a gentle start doesn't snap it (%.0f N)" % most[0])
	c.steer_input = 0.35
	c.throttle_input = 0.15
	await _steps([c, b], 6.0, tie)
	check(b.basis.z.angle_to(c.basis.z) < 1.0 and (b.transform * hb).distance_to(c.transform * ha) < 5.2, "round a bend too (%.0f degrees)" % rad_to_deg(b.basis.z.angle_to(c.basis.z)))
	c.steer_input = 0.0
	await _steps([c, b], 2.0, tie)
	c.throttle_input = 0.0
	c.brake_input = 0.5
	most[1] = INF
	await _steps([c, b], 6.0, tie)
	_say("strap: stopped, closest %.2f, %.1f m/s" % [most[1], b.speed])
	check(float(most[1]) > 0.3 and absf(b.speed) < 0.3, "and stops without running into the truck (%.1f m)" % most[1])


# ------------------------------------------------------------------------------------------------------------ by hand
func _wait(s: float) -> void:
	for i in roundi(s * 60.0):
		await get_tree().physics_frame


func _open() -> void:
	world = Origin.new()
	add_child(world)
	world.focus = Node3D.new()
	world.add_child(world.focus)
	var pad := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1500, 2, 1500)
	cs.shape = box
	cs.position.y = -1
	pad.add_child(cs)
	pad.set_meta(&"surface", "tarmac")
	world.add_child(pad)
	players = Players.new()
	players.setup(world, Spots.new(), null)
	players.read_input = func() -> Cmd: return cmd
	add_child(players)
	cars = Cars.new()
	cars.setup(world, players)
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	add_child(cars)


func _shut() -> void:
	cars.queue_free()
	players.queue_free()
	world.queue_free()
	await _wait(0.1)


func _press(b: int, s: float) -> void:
	cmd.buttons = b
	await _wait(s)
	cmd.buttons = 0
	await _wait(0.1)


func _aboard(r: Cars.Row) -> bool:
	var door: Vector3 = r.xf() * (Models.seats(r.model)[0].out as Vector3)
	players.mine().put(door + Vector3.UP * 0.05)
	await _wait(0.3)
	await _press(Cmd.B.ENTER, 0.07)
	await _wait(1.8)
	return cars.mine() == r


func _off() -> void:
	for k: String in ["throttle", "steer"]:
		raw[k] = 0.0
	raw.brake = 1.0
	for i in 600:
		await get_tree().physics_frame
		if cars.mine().vel.length() < 0.1:
			break
	await _press(Cmd.B.ENTER, 0.07)
	raw.brake = 0.0
	await _wait(1.6)


## Stands at `at` with empty hands, reads what there is to do and holds USE.
func _work(at: Vector3, face: Vector3, s: float) -> String:
	var me := players.mine()
	me.put(Vector3(at.x, 0.05, at.z))
	var to := face - at
	me.yaw = atan2(-to.x, -to.z)
	await _wait(0.4)
	var o := cars.towing.offer(me)
	await _press(Cmd.B.USE, s)
	return String(o.get("text", ""))


func _by_hand() -> void:
	Settings.put("driving/handling", "arcade")
	Game.open_world("towing_test", 1)
	_open()
	var care := Care.new()
	care.cars = cars
	await _wait(0.1)
	var me := players.mine()
	me.care = care
	for id: int in cars.rows.keys():
		cars.remove(id)
	var truck := cars.add("timberline", 0, Vector3.ZERO, 0.0)
	var ball := Pull.hook(Models.row("timberline").shape, 1.0)
	var bed := cars.add("dovetail", 0, Vector3(0.5, 0, ball.z + 4.35 + 0.9), 0.05)
	var sick := cars.add("plover", 0, Vector3(14, 0, 0), 0.0)
	me.put(Vector3(-8, 0.05, 0))
	await _wait(1.5)
	check(not cars.vacant(bed.id, 0), "nobody gets into a trailer")
	var cup: Vector3 = bed.xf() * Trailer.cup_of(Models.row("dovetail"))
	var said := await _work(cup + Vector3(-0.9, 0, 0), cup, 1.3)
	check(said == "HITCH IT TO THE TIMBERLINE", "what there is to do at the drawbar (%s)" % said)
	check(bed.pulled != null and truck.tows == bed.id, "it is on the ball")
	var gap := func() -> float: return (truck.xf() * ball).distance_to(bed.xf() * Trailer.cup_of(Models.row("dovetail")))
	await _wait(0.5)
	check(float(gap.call()) < 0.05, "right on it (%.3f m)" % float(gap.call()))
	# Away with it.
	check(await _aboard(truck), "back in the truck")
	raw.throttle = 0.6
	await _wait(6.0)
	check(truck.vel.length() > 8.0 and float(gap.call()) < 0.08, "off they go, %.1f m/s, %.3f m apart" % [truck.vel.length(), float(gap.call())])
	check(truck.car.trailing > 900.0, "and the gearbox knows what hangs on it (%.0f kg)" % truck.car.trailing)
	check(bed.look[16] & Cars.F.BRAKE == 0, "no brake lights yet")
	raw.throttle = 0.0
	raw.brake = 0.6
	await _wait(0.4)
	bed.look = Cars.look(bed)
	check(bed.look[16] & Cars.F.BRAKE != 0, "its brake lights are the truck's")
	await _off()
	check(me.mode == Body.Mode.GROUND and truck.vel.length() < 0.1, "stopped and out")
	# A car up on the deck.
	var back := float(Models.row("dovetail").shape.back)
	cars.put(sick, bed.xf() * Vector3(0.6, float(Models.row("plover").shape.ride) - 0.55, back + 4.5), Quaternion(Vector3.UP, Basis(bed.q).get_euler().y + 0.2))
	await _wait(1.0)
	var tail: Vector3 = bed.xf() * Vector3(0, 0, back + 0.4)
	said = await _work(tail, sick.at, 1.1)
	check(said == "WINCH THE PLOVER UP", "the winch reaches it (%s)" % said)
	check(sick.pulled != null and bed.decked == sick.id and bed.ramp, "it is on its way")
	await _wait(9.0)
	var on := bed.xf().affine_inverse() * sick.at
	check((sick.pulled as Towing.Link).t >= 1.0 and absf(on.y - (0.62 + float(Models.row("plover").shape.ride) - 0.55)) < 0.05 and absf(on.x) < 0.05, "and up it is (%s)" % on)
	check(bed.car.mass > 1900.0 and not bed.ramp, "the trailer feels it (%.0f kg)" % bed.car.mass)
	check(not cars.vacant(sick.id, 0), "nobody drives it off there")
	check(await _aboard(truck), "back in the truck again")
	raw.throttle = 0.7
	await _wait(5.0)
	raw.steer = 0.25
	await _wait(3.0)
	raw.steer = 0.0
	on = bed.xf().affine_inverse() * sick.at
	check(truck.vel.length() > 6.0 and absf(on.x) < 0.1 and sick.at.y > 0.9, "it stays up there (%.1f m/s, %s)" % [truck.vel.length(), on])
	check(bed.car.transform.basis.y.y > 0.97, "and the trailer on its wheels")
	await _off()
	# The save has all of it.
	for r: Cars.Row in [truck, bed, sick]:
		cars._keep(r)
	var ids := [truck.id, bed.id, sick.id]
	await _shut()
	_open()
	await _wait(0.1)
	me = players.mine()
	care.cars = cars
	me.care = care
	truck = cars.rows.get(ids[0])
	bed = cars.rows.get(ids[1])
	sick = cars.rows.get(ids[2])
	check(truck != null and bed.pulled != null and sick.pulled != null and truck.tows == bed.id and bed.decked == sick.id, "hitched and loaded after a save")
	me.put(truck.at + Vector3(-9, 0, 0))
	await _wait(2.0)
	on = bed.xf().affine_inverse() * sick.at
	check(sick.car != null and absf(on.x) < 0.05 and on.y > 0.4, "it still stands there (%s)" % on)
	# Down again, off the ball.
	tail = bed.xf() * Vector3(0, 0, back + 0.4)
	said = await _work(tail, bed.at, 1.0)
	check(said == "LET IT DOWN", "down it comes (%s)" % said)
	me.put(truck.at + Vector3(-5, 0, 0))
	await _wait(9.0)
	check(sick.pulled == null and bed.decked == 0 and sick.at.y < 0.6 and sick.at.distance_to(bed.at) > 4.0, "and stands on the road (%.2f, %.1f m off)" % [sick.at.y, sick.at.distance_to(bed.at)])
	check(cars.vacant(sick.id, 0), "somebody can drive it")
	check(bed.car.mass < 1050.0, "the trailer is empty (%.0f kg)" % bed.car.mass)
	cup = bed.xf() * Trailer.cup_of(Models.row("dovetail"))
	said = await _work(cup + Vector3(-0.9, 0, 0), cup, 1.1)
	check(said == "UNHITCH IT" and bed.pulled == null and truck.tows == 0, "off the ball (%s)" % said)
	await _wait(1.5)
	check(Basis(bed.q).y.y > 0.99, "it stands on its jack")
	# A strap, from the car we came in to the nose of another.
	check(await _aboard(truck), "into the truck a last time")
	raw.throttle = 0.4
	await _wait(3.0)
	await _off()
	cars.put(sick, truck.xf() * Vector3(0.4, float(Models.row("plover").shape.ride) - float(Models.row("timberline").shape.ride), ball.z + 5.4), truck.q)
	await _wait(1.0)
	var nose: Vector3 = sick.xf() * Pull.hook(Models.row("plover").shape, -1.0)
	said = await _work(nose + truck.car.basis.x * -0.8, nose, 1.5)
	check(said == "STRAP IT TO THE TIMBERLINE" and sick.pulled != null, "a strap between them (%s)" % said)
	check(await _aboard(truck), "to the wheel")
	raw.throttle = 0.35
	await _wait(7.0)
	check(sick.vel.length() > 4.0 and absf(sick.vel.length() - truck.vel.length()) < 2.0, "it comes along (%.1f, %.1f m/s)" % [sick.vel.length(), truck.vel.length()])
	check(sick.pulled != null, "the strap holds")
	# Off with it by brute force.
	var why := [""]
	cars.towing.parted.connect(func(_l: Towing.Link, w: String) -> void: why[0] = w)
	sick.car.linear_velocity = -sick.car.linear_velocity * 1.5
	await _wait(1.0)
	check(why[0] == "snap" and sick.pulled == null, "a jerk like that snaps it (%s)" % why[0])
	await _off()
	# Bikes: into the back of the pickup and onto the open trailer.
	for id: int in cars.rows.keys():
		if id != truck.id:
			cars.remove(id)
	await _bikes(truck, truck, "sidewinder")
	var small := cars.add("landing", 0, truck.xf() * Vector3(7.0, float(Models.row("landing").shape.ride) - float(Models.row("timberline").shape.ride), 0), Basis(truck.q).get_euler().y)
	await _wait(1.0)
	await _bikes(truck, small, "scree")
	await _seat(truck, small)
	await _shut()
	Game.close_world()


func _bikes(truck: Cars.Row, into: Cars.Row, id: String) -> void:
	var me := players.mine()
	var name_ := into.model + ": "
	var shape: Dictionary = Models.row(into.model).shape
	var high := float(Models.row(id).shape.ride) - float(shape.ride)
	var bike := cars.add(id, 0, into.xf() * Vector3(0.7, high, float(shape.back) + 1.2), Basis(into.q).get_euler().y + 1.2)
	await _wait(1.0)
	var empty := into.car.mass
	var said := await _work(bike.at + Basis(into.q).x * 1.0, bike.at, 1.8)
	check(said == "LOAD IT UP" and bike.pulled != null and into.decked == bike.id, name_ + "a bike goes in (%s)" % said)
	await _wait(5.0)
	var on := into.xf().affine_inverse() * bike.at
	var kg := float(Models.row(id).bike.mass)
	check(absf(on.x) < 0.05 and absf(on.y - high - Towing.floor_of(shape)) < 0.05 and Basis(bike.q).y.y > 0.97, name_ + "upright on the floor of it (%s)" % on)
	check(into.car.mass > empty + kg * 0.8, name_ + "it weighs something (%.0f kg more)" % (into.car.mass - empty))
	check(not cars.vacant(bike.id, 0), name_ + "nobody rides it up there")
	if into == truck:
		check(await _aboard(truck), "off with it")
		raw.throttle = 0.6
		await _wait(3.0)
		raw.steer = 0.3
		await _wait(2.0)
		on = into.xf().affine_inverse() * bike.at
		check(truck.vel.length() > 5.0 and absf(on.x) < 0.1 and on.y > high + 0.5, "it stays in there (%s)" % on)
		await _off()
	await _work(into.xf() * Vector3(0, 0, float(shape.back) + 0.4), into.at, 1.1)
	me.put(into.at + Basis(into.q).x * -4.0)
	await _wait(6.0)
	check(bike.pulled == null and into.decked == 0 and cars.vacant(bike.id, 0) and absf((into.xf().affine_inverse() * bike.at).y - high) < 0.25, name_ + "and out again")
	cars.remove(bike.id)


## The help on: the trailer goes where the stick points, and comes in line again when it is let go.
func _backs_with_help(tower: String, id: String, way: float) -> void:
	var rig := await _rig(tower, id)
	var c: Car = rig[0]
	var t: Trailer = rig[1]
	var hook: Vector3 = rig[2]
	var name_ := "%s backs a %s up: " % [tower, id]
	var drive := func(stick: float) -> void:
		c.stick = stick
		c.steer_input = stick
		c.throttle_input = 0.3 if c.speed > -1.8 else 0.0
		c.rig = Vector3(hook.z - c.wheels[2].position.z, (t.wheels[0].position.z + t.wheels[2].position.z) * 0.5 - t.cup().z, t.basis.z.signed_angle_to(c.basis.z, Vector3.UP))
	c.select(Car.Sel.REVERSE)
	t.rotate_y(0.12)                   # not quite straight to begin with
	var most := [0.0]
	await _steps([c, t], 9.0, func(_n: int) -> void: drive.call(0.0))
	_say("%s fold %.1f, %.1f m/s" % [name_, _fold(rig), c.speed])
	check(absf(_fold(rig)) < 4.0 and c.speed < -1.0, name_ + "straight, hands off (%.1f degrees, %.1f m/s)" % [_fold(rig), c.speed])
	var was := t.basis.z
	await _steps([c, t], 7.0, func(_n: int) -> void:
		drive.call(way)
		most[0] = maxf(most[0], absf(_fold(rig))))
	var turned := rad_to_deg(was.signed_angle_to(t.basis.z, Vector3.UP))      # its tail to the right: turned to the left
	check(turned * way > 25.0, name_ + "it goes where the stick points (%.0f degrees)" % turned)
	check(float(most[0]) < 60.0, name_ + "and never jackknifes (%.0f degrees)" % most[0])
	await _steps([c, t], 9.0, func(_n: int) -> void: drive.call(0.0))
	check(absf(_fold(rig)) < 5.0, name_ + "in line again (%.1f degrees)" % _fold(rig))


## Off the ball and on again without getting out.
func _seat(truck: Cars.Row, small: Cars.Row) -> void:
	var ball := Pull.hook(Models.row(truck.model).shape, 1.0)
	cars.put(small, truck.xf() * (ball + Vector3(0.3, 0, 0.35)) - Basis(truck.q) * Trailer.cup_of(Models.row(small.model)), truck.q)
	await _wait(1.0)
	check(await _aboard(truck), "in the seat")
	await _wait(1.0)
	check(cars.towing.seat_word(truck) == "HITCH", "the cup is over the ball (%s)" % cars.towing.seat_word(truck))
	cars.act("unhitch")
	await _wait(0.6)
	check(truck.tows == small.id and small.pulled != null, "hitched from the seat")
	check(truck.car.rig.y > 1.0, "the help knows the trailer (%s)" % truck.car.rig)
	raw.throttle = 0.5
	await _wait(2.0)
	check(cars.towing.seat_word(truck) == "", "not while it rolls")
	cars.act("unhitch")
	check(truck.tows == small.id, "so nothing happens")
	raw.throttle = 0.0
	raw.brake = 1.0
	for i in 600:
		await get_tree().physics_frame
		if truck.vel.length() < 0.1:
			break
	raw.brake = 0.0
	raw.handbrake = 1.0
	await _wait(0.5)
	cars.act("unhitch")
	await _wait(1.0)
	check(truck.tows == 0 and small.pulled == null and truck.car.rig == Vector3.ZERO, "and dropped")
	raw.handbrake = 0.0
	await _off()
