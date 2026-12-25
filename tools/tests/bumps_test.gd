extends "res://tools/tests/test_base.gd"
## The shape of worn streets (src/world/underfoot.gd relief): flat on a freeway, never a step, worse where a block is badly
## kept, and felt in a car without wearing it out.

const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Spots := preload("res://src/actors/spots.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Under := preload("res://src/world/underfoot.gd")

var world := Origin.new()
var players := Players.new()
var cars := Cars.new()
var pad := StaticBody3D.new()


func _ready() -> void:
	Under.wetness = 0.0
	Under.pools = 0.0
	Under.offset = Vector2.ZERO
	_shape()
	Game.open_world("bumps_test", 1)
	add_child(world)
	world.focus = Node3D.new()
	world.add_child(world.focus)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3000, 2, 3000)
	cs.shape = box
	cs.position.y = -1
	pad.add_child(cs)
	world.add_child(pad)
	players.setup(world, Spots.new(), null)
	players.read_input = func() -> Cmd: return Cmd.new()
	add_child(players)
	cars.setup(world, players)
	add_child(cars)
	_go()


func _shape() -> void:
	var steep := 0.0
	var low := 0.0
	var high := 0.0
	var holes := {"tarmac_bumpy": 0, "tarmac_washed": 0, "tarmac_broken": 0, "tarmac_slabs": 0}
	var flat := true
	for s: String in holes:
		for line in 40:
			var z := line * 37.7 - 700.0
			var was := Under.relief(-600.0, z, s)
			for i in range(1, 12000):
				var x := -600.0 + i * 0.1
				var h := Under.relief(x, z, s)
				steep = maxf(steep, absf(h - was))
				if s == "tarmac_bumpy":
					low = minf(low, h)
					high = maxf(high, h)
				holes[s] += int(h < -0.05 and was >= -0.05)
				was = h
				flat = flat and (i % 50 != 0 or Under.relief(x, z, "tarmac") == 0.0 and Under.relief(x, z, "concrete") == 0.0)
	check(flat, "a freeway and a sidewalk are flat")
	check(steep < 0.055, "nothing jumps: %.0f mm at most over 10 cm" % (steep * 1000.0))
	check(low > -0.13 and low < -0.03 and high > 0.012 and high < 0.05, "streets go from %.0f to +%.0f mm" % [low * 1000.0, high * 1000.0])
	note("deep holes met in 48 km: %s" % holes)
	check(int(holes.tarmac_bumpy) > 20 and int(holes.tarmac_broken) > 2 * int(holes.tarmac_bumpy), "alleys are worse than streets")
	# Slabs: the road steps at every joint, and there is one every 4.8 m.
	var steps := 0
	for i in 400:
		var x := i * Under.SLAB
		steps += int(absf(Under.relief(x + 0.09, 3.0, "tarmac_slabs") - Under.relief(x - 0.09, 3.0, "tarmac_slabs")) > 0.004)
	check(steps > 160, "%d of 400 joints of a concrete street can be felt" % steps)
	# The world is the same wherever local zero is.
	var a := Under.relief(412.3, -871.9, "tarmac_broken")
	Under.offset = Vector2(384, -896)
	check(absf(Under.relief(412.3 - 384.0, -871.9 + 896.0, "tarmac_broken") - a) < 0.0001, "and stay where they are when the origin moves")
	Under.offset = Vector2.ZERO
	var t0 := Time.get_ticks_usec()
	for i in 20000:
		Under.relief(i * 0.013, 5.0, "tarmac_bumpy")
	note("%.2f us a look" % ((Time.get_ticks_usec() - t0) / 20000.0))


func _go() -> void:
	for id: String in ["marquess", "kite", "packmule"]:
		var felt := {}
		for s: String in ["tarmac", "tarmac_bumpy", "tarmac_slabs", "tarmac_washed", "tarmac_broken"]:
			felt[s] = await _ride(id, s, {"tarmac": 14.0, "tarmac_bumpy": 14.0, "tarmac_slabs": 14.0, "tarmac_washed": 11.0, "tarmac_broken": 7.0}[s])
			note("%s on %s: %s" % [id, s, felt[s]])
		check(float(felt.tarmac_bumpy.shake) > 0.15 + float(felt.tarmac.shake) and float(felt.tarmac_bumpy.shake) > 0.25, "%s: a street is felt (%.2f against %.2f m/s2)" % [id, felt.tarmac_bumpy.shake, felt.tarmac.shake])
		check(float(felt.tarmac_bumpy.shake) < 2.2, "%s: but isn't a rally stage" % id)
		check(float(felt.tarmac_bumpy.air) < 0.02 and float(felt.tarmac_bumpy.off) < float(felt.tarmac.off) + 0.6, "%s: the wheels stay down and the car on its line" % id)
		for s: String in felt:
			check(int(felt[s].hurt) == 0, "%s: two minutes of %s wear nothing out" % [id, s])
	Game.close_world()
	done("BUMPS")


## Two minutes back and forth. shake: m/s2 up and down, RMS. air: share of time a wheel is off the ground.
func _ride(id: String, on: String, top: float) -> Dictionary:
	for k: int in cars.rows.keys():
		cars.remove(k)
	pad.set_meta(&"surface", on)
	Under._of.clear()
	players.mine().put(Vector3(-3, 0.1, 0))
	var r := cars.add(id, 0, Vector3(0, 0, 0), 0.0)
	var p := Pilot.new()
	for k in 40:
		p.points.append(Vector3(110.0 - cos(k * TAU / 40.0) * 110.0, 0.0, -sin(k * TAU / 40.0) * 110.0))
	p.at = 1
	p.laps = true
	p.top = top
	r.pilot = p
	for i in 400:
		await get_tree().physics_frame
	p.worst = 0.0
	var sum := 0.0
	var n := 0
	var air := 0
	var was := r.car.linear_velocity.y
	for i in 60 * 110:
		await get_tree().physics_frame
		if r.car == null:
			break
		var a := (r.car.linear_velocity.y - was) * 60.0
		was = r.car.linear_velocity.y
		sum += a * a
		n += 1
		for w in r.car.wheels:
			air += int(not w.contact)
	var hurt := 0
	if r.car != null:
		for w in r.car.wheels:
			hurt += int(w.leak > 0.0) + int(w.rim_bend > 0.02) + int(absf(w.bent_toe) > 0.002)
	return {"shake": snappedf(sqrt(sum / maxf(n, 1.0)), 0.01), "air": snappedf(air / maxf(n * 4.0, 1.0), 0.0001), "off": snappedf(p.worst, 0.1), "hurt": hurt, "v": roundi(r.car.speed) if r.car != null else -1}
