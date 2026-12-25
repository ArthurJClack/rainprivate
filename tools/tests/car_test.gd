extends "res://tools/tests/test_base.gd"
## Cars as a player meets them: whose job the gears are, what stalls and what doesn't, getting in and out, being hit by
## one, and every car driving round a block of the waterfront by itself.

const Origin := preload("res://src/world/origin.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Spots := preload("res://src/actors/spots.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Handling := preload("res://src/vehicles/handling.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Under := preload("res://src/world/underfoot.gd")

var world := Origin.new()
var players := Players.new()
var cars := Cars.new()
var raw := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var cmd := Cmd.new()
var pad: StaticBody3D


func _ready() -> void:
	Under.wetness = 0.0
	Under.pools = 0.0
	Game.open_world("car_test", 1)
	add_child(world)
	world.focus = Node3D.new()
	world.add_child(world.focus)
	pad = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1500, 2, 1500)
	cs.shape = box
	cs.position.y = -1
	pad.add_child(cs)
	pad.set_meta(&"surface", "tarmac")
	world.add_child(pad)
	players.setup(world, Spots.new(), null)
	players.read_input = func() -> Cmd: return cmd
	add_child(players)
	cars.setup(world, players)
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	add_child(cars)
	_go()


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## A car on the pad with us at the wheel.
func _in(model: String, preset: String, help: bool = true) -> Cars.Row:
	Settings.put("driving/handling", preset)
	Settings.put("driving/auto_clutch", help)
	for k: String in raw:
		if k != "keys":
			raw[k] = 0.0
	cmd = Cmd.new()
	var me := players.mine()
	me.mode = Body.Mode.GROUND
	me._collider.disabled = false
	me.velocity = Vector3.ZERO
	for id: int in cars.rows.keys():
		cars.remove(id)
	await _steps(2)
	var r := cars.add(model, 0, Vector3(0, 0, 0), 0.0)
	var door: Vector3 = (Models.seats(model)[0] as Dictionary).out
	me.put(Vector3(-1.6, 0.05, 0.2) if door.z > -1.5 else Vector3(door.x, 0.05, door.z))      # a bus has it at the very front
	await _steps(30)
	cmd.buttons = Cmd.B.ENTER
	await _steps(4)
	cmd.buttons = 0
	await _steps(90)
	check(me.mode == Body.Mode.RIDE and cars.mine() == r, "%s: got in (%s)" % [model, Body.Mode.keys()[me.mode]])
	return r


func _go() -> void:
	await _steps(5)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["gears", _gearboxes], ["doors", _in_and_out], ["hit", _hit_by], ["slides", _slides], ["steps", _steps_up], ["laps", _laps]]:
		if parts.is_empty() or parts.has(p[0]):
			await (p[1] as Callable).call()
	Game.close_world()
	done("CAR")


## A curb is driven over, a knee-high block and a wall are run into: nobody climbs them, and nobody ends up on the roof.
func _steps_up() -> void:
	for id: String in ["overlook", "timberline", "plover"]:
		for w: Array in [["a curb", 0.15, true], ["a block", 0.45, false], ["a wall", 8.0, false]]:
			for yaw: float in [0.0, 0.7]:
				var r := await _in(id, "arcade")
				var b := StaticBody3D.new()
				var cs := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(60, float(w[1]), 1.0 if not w[2] else 20.0)
				cs.shape = box
				b.add_child(cs)
				b.position = Vector3(0, float(w[1]) * 0.5, -40 - box.size.z * 0.5)
				world.add_child(b)
				cars.put(r, Vector3(0, 0.7, -28), Quaternion(Vector3.UP, yaw))
				await _steps(30)
				raw.throttle = 1.0
				if r.car.manual():
					cars.act("gear_up")
				var least := 1.0
				var far := 0.0
				for i in 260:
					await get_tree().physics_frame
					least = minf(least, r.car.global_basis.y.y)
					far = minf(far, r.car.position.z)
				check(least > 0.9, "%s stays on its wheels at %s (leaned %.0f deg)" % [id, w[0], rad_to_deg(acos(clampf(least, -1.0, 1.0)))])
				check((far < -45.0) == bool(w[2]), "%s %s %s (got to %.0f m)" % [id, "gets over" if w[2] else "is stopped by", w[0], far])
				raw.throttle = 0.0
				b.queue_free()


## The car decides: nothing in the settings makes a manual shift itself or an automatic wait for a hand.
func _gearboxes() -> void:
	for preset: String in ["arcade", "sim"]:
		for id: String in Models.ids():
			var r := await _in(id, preset)
			var c := r.car
			if c == null:
				check(false, id + " never came to life")
				continue
			await _steps(60)
			check(c.drivetrain.running or Models.row(id).has("electric"), "%s: the engine runs (%s)" % [id, preset])
			if Models.row(id).has("electric"):       # nothing in it to start or to shift
				if preset == "sim":
					for k in 3:
						cars.act("gear_up")
					await _steps(30)
				raw.throttle = 1.0
				await _steps(420)
				check(c.gear_text() == "D" and c.speed > 12.0, "%s just goes (%s, %s at %.0f m/s)" % [id, preset, c.gear_text(), c.speed])
				raw.throttle = 0.0
				continue
			var changes: Array = []
			c.gear_changed.connect(func(g: int) -> void: changes.append(g))
			if Models.manual(id):
				check(c.manual(), id + " is a manual car")
				raw.throttle = 1.0
				await _steps(240)
				check(changes.is_empty() and c.gear_now() == 0 and absf(c.speed) < 0.5, "%s stays in neutral however hard you rev it (%s, gear %d)" % [id, preset, c.gear_now()])
				raw.throttle = 0.25
				cars.act("gear_up")
				await _steps(60)
				raw.throttle = 1.0
				await _steps(420)
				check(changes.size() == 1 and c.gear_now() == 1, "%s stays in first on the limiter (%s, %s)" % [id, preset, changes])
				check(c.speed > 6.0, "%s pulls away in it (%s, %.0f m/s, %.0f rpm, clutch %.2f, %s)" % [id, preset, c.speed, c.rpm(), c.drivetrain.engagement, c.surface_under])
				cars.act("gear_up")
				await _steps(90)
				check(c.gear_now() == 2, "%s takes second when asked" % id)
			else:
				check(not c.manual(), id + " is an automatic")
				if preset == "sim":
					cars.act("gear_up")
					cars.act("gear_up")
					cars.act("gear_up")
					await _steps(30)
				raw.throttle = 1.0
				await _steps(600)
				check(c.gear_now() >= 2 and c.speed > 15.0, "%s shifts by itself (%s, %s at %.0f m/s)" % [id, preset, c.gear_text(), c.speed])
			raw.throttle = 0.0
	await _stall()


func _stall() -> void:
	# A manual with nobody to work the clutch.
	var r := await _in("plover", "sim", false)
	var c := r.car
	raw.clutch = 1.0
	await _steps(40)
	check(c.drivetrain.running, "with the pedal down it runs")
	cars.act("gear_up")
	await _steps(40)
	check(c.gear_now() == 1, "first goes in with the pedal down (%d)" % c.gear_now())
	raw.clutch = 0.0
	await _steps(120)
	check(not c.drivetrain.running, "and it stalls when the clutch comes up without gas")
	raw.clutch = 1.0
	cars.act("engine")
	await _steps(90)
	check(c.drivetrain.running, "starts again")
	raw.throttle = 0.65
	await _steps(20)
	raw.clutch = 0.0
	await _steps(200)
	check(c.drivetrain.running and c.speed > 2.5, "pulls away with gas (%.1f m/s)" % c.speed)
	# An automatic creeps, and finds reverse in arcade.
	r = await _in("marquess", "arcade")
	c = r.car
	raw.throttle = 0.3
	await _steps(30)
	raw.throttle = 0.0
	await _steps(240)
	check(c.speed > 0.6 and c.speed < 6.0, "an automatic in D creeps (%.1f m/s)" % c.speed)
	raw.brake = 1.0
	await _steps(300)
	check(c.speed < -2.0 and c.gear_text() == "R", "the brake held at a standstill backs up (%.1f m/s, %s)" % [c.speed, c.gear_text()])


func _in_and_out() -> void:
	var r := await _in("plover", "arcade")
	var me := players.mine()
	check(me.at().distance_to(r.xf() * (Models.seats("plover")[0].at as Vector3)) < 0.1, "sits in the driver's seat")
	cmd.buttons = Cmd.B.ENTER
	await _steps(3)
	cmd.buttons = 0
	await _steps(80)
	check(me.mode == Body.Mode.GROUND and me.at().x < -1.0 and me.at().y < 0.1, "gets out on the left (%.1f %.1f)" % [me.at().x, me.at().y])
	check(cars.mine() == null and not r.riders.has(0), "and the seat is empty")
	me.put(Vector3(1.6, 0.05, 0.1))
	await _steps(5)
	cmd.buttons = Cmd.B.ENTER
	await _steps(3)
	cmd.buttons = 0
	await _steps(120)
	check(me.spot == 0 and cars.mine() == r, "in from the right, over to the wheel (seat %d)" % me.spot)
	# Out while it rolls: a fall, with the speed of the car.
	cars.act("gear_up")
	raw.throttle = 1.0
	await _steps(200)
	var v := r.car.speed
	cmd.buttons = Cmd.B.ENTER
	await _steps(3)
	check(me.mode == Body.Mode.DOWN and me.velocity.length() > v * 0.6, "bailing out at %.0f m/s is a fall" % v)
	cmd.buttons = 0
	raw.throttle = 0.0
	await _steps(420)
	check(me.mode == Body.Mode.GROUND, "and gets up again")
	check(r.car != null and r.car.speed < 3.0, "the empty car comes to rest")
	var s: Dictionary = r.car.state()
	r.car.restore(s)
	check(r.car.state().hash() == s.hash(), "its state goes out and in unchanged")


func _hit_by() -> void:
	var me := players.mine()
	for id: int in cars.rows.keys():
		cars.remove(id)
	me.put(Vector3(0, 0.05, -30))
	me.rise()
	var r := cars.add("marquess", 0, Vector3.ZERO, 0.0)
	var got: Array = []
	cars.ran_over.connect(func(person: int, push: Vector3, _by: int) -> void:
		got.append([person, push])
		me.fall(push, 1.0))      # what src/combat/combat.gd does with it
	await _steps(10)
	var p := Pilot.new()
	p.points = PackedVector3Array([Vector3(0, 0, -10), Vector3(0, 0, -200)])
	p.top = 12.0
	r.pilot = p
	await _steps(560)
	check(got.size() >= 1 and (got[0][1] as Vector3).length() > 4.0, "a car runs someone over (%d)" % got.size())
	check(r.at.z < -45.0, "and isn't stopped by them (at %.0f)" % r.at.z)
	# Shut in a corner nobody gets hit by a parked one.
	r.pilot = null


## In Arcade a wet corner taken too fast is a slide that ends pointing the right way.
func _slides() -> void:
	Under.wetness = 0.6
	Under.pools = 0.8
	for id: String in ["vandal", "kite", "marquess"]:
		var r := await _in(id, "arcade")
		var c := r.car
		if c.manual():
			cars.act("gear_up")
		raw.throttle = 0.8
		for i in 260:
			await _steps(1)
			if c.manual() and c.rpm() > c.drivetrain.redline * 0.85 and not c.drivetrain.is_shifting() and c.gear_now() < 3:
				cars.act("gear_up")
		raw.throttle = 0.9
		raw.steer = 0.8
		var most := 0.0
		for i in 150:
			await _steps(1)
			var v := c.global_basis.transposed() * c.linear_velocity
			most = maxf(most, rad_to_deg(absf(atan2(v.x, -v.z))))
		raw.steer = 0.0
		raw.throttle = 0.4
		await _steps(150)
		var v := c.global_basis.transposed() * c.linear_velocity
		var left := rad_to_deg(absf(atan2(v.x, -v.z)))
		note("%s: %.0f degrees sideways in the wet, %.0f after letting go, %.0f m/s" % [id, most, left, c.speed])
		check(most < 75.0 and left < 8.0 and c.speed > 4.0, "%s slides and catches itself in Arcade" % id)
	Under.wetness = 0.0
	Under.pools = 0.0


## Up 1st Avenue, right on a cross street, down 2nd, and back: 12 cars, one behind the other.
func _laps() -> void:
	for id: int in cars.rows.keys():
		cars.remove(id)
	pad.queue_free()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var solids := preload("res://src/world/solids.gd").new()
	solids.world = world
	solids.source = Baked.new(Baker.dir_of("waterfront"))
	players.solids = solids
	add_child(solids)
	const WEST := -70.0
	const EAST := 50.0
	const LANE := 2.0
	var y := 5.0
	var line := PackedVector3Array()
	for z in range(120, -120, -12):
		line.append(Vector3(WEST + LANE, y, z))
	for p: Vector2 in [Vector2(WEST + LANE + 1.5, -130), Vector2(WEST + 9, -137.5), Vector2(WEST + 22, -137.5), Vector2(EAST - 22, -137.5), Vector2(EAST - 9, -137.5), Vector2(EAST - LANE - 1.5, -130)]:
		line.append(Vector3(p.x, y, p.y))
	for z in range(-118, 124, 12):
		line.append(Vector3(EAST - LANE, y, z))
	for p: Vector2 in [Vector2(EAST - LANE - 1.5, 130), Vector2(EAST - 9, 137.5), Vector2(EAST - 22, 137.5), Vector2(WEST + 22, 137.5), Vector2(WEST + 9, 137.5), Vector2(WEST + LANE + 1.5, 130)]:
		line.append(Vector3(p.x, y, p.y))
	players.mine().put(Vector3(-60, 5.3, 0))
	var out: Array = []
	var n := 0
	for id: String in Models.ids():
		var start := Vector3(WEST + LANE, 5.02, 114.0 - n * 220.0 / Models.ids().size())      # all of them on one side of the block
		var r := cars.add(id, n, start, 0.0)
		var p := Pilot.new()
		p.world = world
		p.points = line
		p.laps = true
		p.top = 12.0
		while line[p.at].z > start.z - 1.0:      # the first point in front of it
			p.at += 1
		r.pilot = p
		out.append([r, p, 0.0, r.at, 0])
		n += 1
	var spent := PackedFloat32Array()
	var apart := false                 # this is about driving: one that gets shoved wide at a corner says nothing (car_ram has crashes)
	for i in 60 * 90:
		await _steps(1)
		if not apart and out.all(func(o: Array) -> bool: return (o[0] as Cars.Row).car != null):
			apart = true
			for a: Array in out:
				for b: Array in out:
					if a != b:
						(a[0] as Cars.Row).car.add_collision_exception_with((b[0] as Cars.Row).car)
		spent.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		var all := true
		for o: Array in out:
			var r: Cars.Row = o[0]
			o[2] = float(o[2]) + Vector2(r.at.x - (o[3] as Vector3).x, r.at.z - (o[3] as Vector3).z).length()
			o[3] = r.at
			all = all and float(o[2]) > 760.0
		if all:
			break
	for o: Array in out:
		var r: Cars.Row = o[0]
		var p: Pilot = o[1]
		check(float(o[2]) > 760.0 and p.worst < 5.5, "%s: %.0f m round the block, %.1f m off the line at most, %s, %d shifts by hand, at %.0f %.1f %.0f" % [r.model, o[2], p.worst, r.car.gear_text() if r.car != null else "no car", p.shifts, r.at.x, r.at.y, r.at.z])
	check(apart, "all of them were simulated")
	note("12 cars in the city: physics p95 %.2f ms a tick" % p95(spent))
