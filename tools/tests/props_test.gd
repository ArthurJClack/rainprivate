extends "res://tools/tests/test_base.gd"
## Things in the street: pushing, driving into, breaking, tearing off, carrying, throwing, saving. Then 500 of them
## knocked about for a while, with what that costs.

const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Spots := preload("res://src/actors/spots.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Props := preload("res://src/props/props.gd")
const Under := preload("res://src/world/underfoot.gd")

var world: Origin
var players: Players
var cars: Cars
var props: Props
var cmd := Cmd.new()
var broke: Array = []
var spilt: Array = []


func _ready() -> void:
	Under.wetness = 0.0
	Game.open_world("props_test", 1)
	Game.state.props = {}
	_go()


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## A flat pad with these things on it.
func _set_up(things: Array) -> void:
	world = Origin.new()
	add_child(world)
	world.focus = Node3D.new()
	world.add_child(world.focus)
	var pad := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(800, 2, 800)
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
	add_child(cars)
	props = Props.new()
	props.setup(world, players, cars, things)
	broke.clear()
	spilt.clear()
	props.broke.connect(func(i: int, _at: Vector3, _v: Vector3) -> void: broke.append(i))
	props.spilt.connect(func(i: int, _at: Vector3) -> void: spilt.append(i))
	add_child(props)
	cmd = Cmd.new()
	players.mine().put(Vector3(0, 0.05, 6))
	await _steps(30)


func _clear() -> void:
	for n: Node in [props, cars, players, world]:
		n.queue_free()
	await _steps(2)


func _go() -> void:
	if OS.has_environment("MANY"):
		await _many()
		get_tree().quit()
		return
	_rows()
	await _on_foot()
	await _by_car()
	await _kept()
	await _many()
	Game.close_world()
	done("PROPS")


func _rows() -> void:
	Props.prepare()
	for id: String in Props.rows:
		var r: Dictionary = Props.rows[id]
		check(r.has_all(["name", "mass", "of", "hold", "break", "stops", "reach", "parts"]) and (r.has("box") or r.has("round")), "%s: a whole row" % id)
		check(Players.Arms.Guns != null and float(r.break) == 0.0 or r.has("pieces"), "%s breaks into something" % id)


func _on_foot() -> void:
	await _set_up([["cone", 0.0, 0.0, 3.0, 0.0], ["dumpster", 8.0, 0.0, 3.0, 0.0], ["crate", 0.0, 0.0, -8.0, 0.0], ["crate", 0.0, 0.502, -8.0, 0.0], ["pane", 14.0, 0.0, 3.0, 0.0], ["bin", -8.0, 0.0, 3.0, 0.0], ["hydrant", -14.0, 0.0, 3.0, 0.0]])
	var me := players.mine()
	check(props.live.size() == 7, "what is close has a body (%d)" % props.live.size())
	check(props.moved.is_empty(), "and nothing moved by itself")
	cmd.move = Vector2(0, 1)
	await _steps(90)
	check(me.at().z < 1.5, "a cone doesn't stop anyone (z %.1f)" % me.at().z)
	check(props.place(0).origin.distance_to(Vector3(0, 0, 3)) > 0.5, "it gets kicked away")
	me.put(Vector3(8, 0.05, 6))
	await _steps(90)
	check(me.at().z > 3.5 and props.place(1).origin.distance_to(Vector3(8, 0, 3)) < 0.1, "a dumpster stays where it is")
	me.put(Vector3(-8, 0.05, 6))
	await _steps(100)
	check(props.place(5).origin.distance_to(Vector3(-8, 0, 3)) > 0.6 and me.at().z < 3.6, "a trash can can be pushed over (%s, z %.1f)" % [props.place(5).origin, me.at().z])
	me.put(Vector3(-14, 0.05, 6))
	await _steps(90)
	check(me.at().z > 3.2 and props.moved.get(6) == null, "a hydrant can't")
	cmd.move = Vector2.ZERO
	# Carrying.
	me.put(Vector3(0, 0.05, -7.0))
	me.yaw = 0.0
	await _steps(20)
	check(me.prompt() == "PICK UP CRATE", "the top crate can be picked up (%s)" % me.prompt())
	cmd.buttons = Cmd.B.USE
	await _steps(3)
	cmd.buttons = 0
	await _steps(40)
	check(me.holds == 4, "it is the upper one (%d)" % me.holds)
	var hand := props.place(3).origin
	check(hand.y > 0.5 and Vector2(hand.x - me.at().x, hand.z - me.at().z).length() < 1.1, "and in front of us (%s)" % hand)
	check(me.choices().any(func(c: Dictionary) -> bool: return c.text == "THROW"), "it says we can throw it")
	cmd.yaw = PI
	cmd.move = Vector2(0, 1)
	await _steps(60)
	check(me.holds == 4 and props.place(3).origin.distance_to(me.at()) < 1.6, "it comes along")
	cmd.move = Vector2.ZERO
	await _steps(20)
	var snap := me.snapshot()
	var twin := Body.new()
	twin.world = world
	check(twin.restore(snap) and twin.holds == 4 and twin.snapshot() == snap, "what we hold is in the body's state")
	twin.free()
	cmd.hands = Cmd.H.FIRE
	cmd.aim_yaw = PI
	await _steps(2)
	cmd.hands = 0
	check(me.holds == 0, "thrown")
	await _steps(70)
	check(broke.has(3) or props.place(3).origin.distance_to(me.at()) > 4.0, "a thrown crate flies, or bursts (%s)" % [broke])
	# Blows.
	props.blow(Vector3(14, 1, 3.01), Vector3(0, 0, -4), 20.0)
	check(not props.broken(4), "glass takes a knock")
	props.blow(Vector3(14, 1, 3.01), Vector3(0, 0, -4), 300.0)
	check(props.broken(4) and broke.has(4) and not props.live.has(4), "and shatters from a bullet")
	await _clear()


func _by_car() -> void:
	await _set_up([["lamp", 0.0, 0.0, -20.0, 0.0, 0.0, 0.0], ["hydrant", 6.0, 0.0, -20.0, 0.0], ["crate", 12.0, 0.0, -20.0, 0.0], ["pane", 18.0, 0.0, -20.0, 0.0], ["newsbox", 24.0, 0.0, -20.0, 0.0], ["lamp", 30.0, 0.0, -20.0, 0.0, 0.0, 0.0], ["bench", 36.0, 0.0, -20.0, 0.0], ["cone", 6.0, 0.0, -20.6, 0.0]])
	var me := players.mine()
	var left: Dictionary = {}
	for t: Array in [[0, 0.0, 18.0], [1, 6.0, 15.0], [2, 12.0, 14.0], [3, 18.0, 14.0], [4, 24.0, 14.0], [5, 30.0, 5.0], [6, 36.0, 15.0]]:
		me.put(Vector3(float(t[1]) + 3.5, 0.05, -12.0))
		var r := cars.add("overlook", 0, Vector3(float(t[1]), 0.45, -10.0), 0.0)
		await _steps(12)
		check(r.car != null, "a car to do it with")
		r.car.driven = true
		r.car.wake()
		r.car.drivetrain.gear = 0
		r.car.linear_velocity = Vector3(0, 0, -float(t[2]))
		await _steps(80)
		left[t[0]] = r.vel.length()
		if t[0] == 1:
			check(props.flags(1) & Props.F.JET != 0, "water where the hydrant was")
			var high := 0.0
			var c: Props.Live = props.live[7]
			c.body.transform = Transform3D(Basis(), world.from_world(6.0, 0.3, -20.0))
			c.body.linear_velocity = Vector3.ZERO
			for n in 40:
				await _steps(1)
				high = maxf(high, props.place(7).origin.y)
			check(high > 1.0, "it throws up what lies over it (%.1f m)" % high)
		cars.remove(r.id)
		await _steps(3)
	note("speeds left: %s" % left)
	var up: float = props.place(0).basis.y.y
	check(props.flags(0) & Props.F.LOOSE != 0 and up < 0.7, "18 m/s snaps a lamp post, and it falls (up %.2f)" % up)
	check(float(left[0]) > 6.0, "without stopping the car dead (%.1f m/s left)" % float(left[0]))
	check(props.broken(2) and float(left[2]) > 11.0, "a crate bursts and hardly slows it (%.1f)" % float(left[2]))
	check(props.broken(3) and float(left[3]) > 11.0, "so does a pane of glass (%.1f)" % float(left[3]))
	check(props.place(4).origin.distance_to(props.home[4].origin) > 2.0 and spilt.has(4), "a news box flies and spills its papers")
	check(props.flags(5) & Props.F.LOOSE == 0 and props.place(5).basis.y.y > 0.99 and float(left[5]) < 3.0, "5 m/s doesn't: the post stands and throws the car back (%.1f)" % float(left[5]))
	check(props.flags(6) != 0 and float(left[6]) > 7.0, "a bench gives way (%.1f)" % float(left[6]))


func _kept() -> void:
	var was := props.moved.duplicate(true)
	var file := Game.state.save.capture(Game.state.meta())
	var data: Dictionary = bytes_to_var(var_to_bytes(file.sections.props.data))
	check(data.moved.size() == was.size() and was.size() >= 6, "what moved is in the save (%d)" % was.size())
	var things := props.list.duplicate(true)
	await _clear()
	Game.state.props = data
	await _set_up(things)
	check(props.broken(2) and props.flags(0) & Props.F.LOOSE != 0 and props.place(0).basis.y.y < 0.7, "and is still so after loading")
	var gone := props.moved.size()
	players.mine().put(Vector3(300, 0.05, 300))
	await _steps(30)
	props._grow_old(76.0)
	check(props.flags(1) & Props.F.JET == 0, "the water stops after a while")
	await _steps(400)                  # and what it threw about lands
	props._grow_old(Props.PUT_BACK + 1.0)
	check(gone > 0 and props.moved.is_empty() and not props.broken(2), "much later, with nobody near, it is all back in place")
	await _clear()
	Game.state.props = {}


## Everything at once, for a minute.
func _many() -> void:
	var things: Array = []
	var ids := ["crate", "cone", "bin", "box", "barrel", "chair", "table", "bag", "newsbox", "pallet"]
	for n in 500:
		things.append([ids[n % ids.size()], (n % 25) * 1.6 - 19.0, 0.0, (n / 25) * 1.6 - 16.0, n * 0.7])
	await _set_up(things)
	players.mine().put(Vector3(0, 0.05, 0))
	await _steps(260)
	var cost := PackedFloat32Array()
	var all := PackedFloat32Array()
	var most := 0
	var rng := RandomNumberGenerator.new()
	for n in 1200:
		if n % 20 == 0:                # a blast somewhere
			var c := Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-15, 15))
			for i: int in props.about(c, 5.0):
				var l: Props.Live = props.live.get(i)
				if l != null and not props._bolted(l) and l.body.position.distance_to(c) < 5.0:
					props._touch(l)
					l.quiet = 2
					l.body.apply_central_impulse(((l.body.position - c).normalized() + Vector3.UP) * l.body.mass * 4.0)
		var t0 := Time.get_ticks_usec()
		props._physics_process(1.0 / 60.0)
		cost.append((Time.get_ticks_usec() - t0) / 1000.0)
		await _steps(1)
		if OS.has_environment("MANY") and n % 100 == 0:
			print(n, " awake ", props.stirring.size(), " ms ", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, " pairs ", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), " active ", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
		all.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		most = maxi(most, props.stirring.size())
	var lost := 0
	for i in 500:
		var at := props.place(i).origin
		lost += int(not at.is_finite() or at.y < -0.5)
	check(lost == 0, "nothing fell through the ground (%d)" % lost)
	all.sort()
	note("up to %d awake: rules p95 %.2f ms a step, the whole physics step usually %.2f ms" % [most, p95(cost), all[all.size() / 2]])
	check(most > 60 and most <= Props.AWAKE + 60, "many at once, but not all (%d)" % most)
	check(p95(cost) < 6.0, "the rules stay cheap")
	await _clear()
