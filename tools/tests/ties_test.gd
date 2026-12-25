extends "res://tools/tests/props_test.gd"
## Crates, pallets and barrels strapped down in a bed: by hand in, along for the ride, saved, out again, and all over the
## street after a crash.

const Loads := preload("res://src/smuggling/loads.gd")
const Life := preload("res://src/vehicles/life/life.gd")
const Models := preload("res://src/vehicles/models.gd")
const Ties := preload("res://src/props/ties.gd")

var loads: Loads
var raw := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}


func _go() -> void:
	await _in_and_out()
	Game.close_world()
	done("TIES")


func _more() -> void:
	cars.read_drive = func(_c: Car) -> Dictionary: return raw
	loads = Loads.new()
	loads.setup(players, props, cars)
	add_child(loads)
	var life := Life.new()
	life.setup(cars, players)
	cars.add_child(life)
	await _steps(5)


func _press(b: int, n: int) -> void:
	cmd.buttons = b
	await _steps(n)
	cmd.buttons = 0
	await _steps(6)


## Stands there and looks at it.
func _stand(at: Vector3, to: Vector3) -> void:
	var me := players.mine()
	me.put(Vector3(at.x, 0.05, at.z))
	me.yaw = atan2(-(to - at).x, -(to - at).z)
	cmd.yaw = me.yaw
	await _steps(20)


## Picks number i up and takes it to the tail.
func _load(i: int, tail: Vector3, mid: Vector3) -> void:
	var p := props.place(i).origin
	await _stand(p + Vector3(0, 0, 0.8), p)
	await _press(Cmd.B.USE, 4)
	check(players.mine().holds == i + 1, "picked up %d (%s)" % [i, players.mine().prompt()])
	await _stand(tail, mid)
	check(players.mine().prompt() == "PUT IN THE BED", "at the tail with %s (%s)" % [props.called(i + 1), players.mine().prompt()])
	await _press(Cmd.B.USE, 4)


func _in_and_out() -> void:
	var things := [["crate", 6.0, 0.0, 4.0, 0.0], ["crate", 8.0, 0.0, 4.0, 0.0], ["pallet", 10.0, 0.0, 4.0, 0.0], ["barrel", 0.6, 0.0, 3.6, 0.0], ["cone", 12.0, 0.0, 4.0, 0.0], ["dumpster", -8.0, 0.0, 4.0, 0.0], ["hydrant", -10.0, 0.0, 4.0, 0.0]]
	var spare := Loads.spares() + Loads.Bags.spares()
	await _set_up(things)
	props.free()
	props = Props.new()
	props.setup(world, players, cars, things, spare)
	add_child(props)
	for id: int in cars.rows.keys():
		cars.remove(id)
	var truck := cars.add("timberline", 0, Vector3(0, float(Models.row("timberline").shape.ride) + 0.02, 0), 0.0)
	await _more()
	await _steps(60)
	var me := players.mine()
	var tail: Vector3 = truck.xf() * Loads.behind("timberline")
	check(not props.ties.takes(5) and not props.ties.takes(6), "no dumpster and no hydrant")
	var empty := truck.car.mass
	await _load(2, tail, truck.at)
	check(me.holds == 0 and props.ties.on.has(2) and not props.live.has(2), "a pallet is in (%s %s %s)" % [me.holds, props.ties.on, props.live.has(2)])
	await _load(0, tail, truck.at)
	await _load(1, tail, truck.at)
	await _load(4, tail, truck.at)
	check((props.ties.of[truck.id] as Array).size() == 4, "four things in the bed")
	await _stand(Vector3(1.5, 0, 4.2), Vector3(0.6, 0, 3.6))
	check(me.prompt() == "LOAD IT UP", "a barrel is too heavy to carry, not to load (%s)" % me.prompt())
	await _press(Cmd.B.USE, 90)
	check(props.ties.on.has(3), "it is in as well")
	await _steps(60)
	var kg := 0.0
	for i in 5:
		kg += props.weight(i + 1)
	check(absf(truck.car.mass - empty - kg) < 8.0, "the truck carries it (%.0f of %.0f kg)" % [truck.car.mass - empty, kg])
	# Nothing in anything else, all of it between the rails.
	var s: Dictionary = Models.row("timberline").shape
	for i in 5:
		var a: Vector3 = (props.ties.on[i][1] as Transform3D).origin
		var sa := Ties.size_of(props.row_of(i))
		check(absf(a.x) + sa.x * 0.5 <= float(s.width) * 0.5 - 0.1 and a.z - sa.z * 0.5 >= float(s.bed[0]) and a.z + sa.z * 0.5 <= float(s.bed[1]), "%s fits (%s)" % [props.called(i + 1), a])
		for k in i:
			var b: Vector3 = (props.ties.on[k][1] as Transform3D).origin
			var sb := Ties.size_of(props.row_of(k))
			check(absf(a.x - b.x) >= (sa.x + sb.x) * 0.5 - 0.001 or absf(a.z - b.z) >= (sa.z + sb.z) * 0.5 - 0.001 or a.y >= b.y + sb.y - 0.02 or b.y >= a.y + sa.y - 0.02, "%s and %s don't share a place" % [props.called(i + 1), props.called(k + 1)])
	# A bike has no room there any more.
	var bike := cars.add("scree", 0, truck.xf() * Vector3(0.7, 0, float(s.back) + 1.2), 0.0)
	await _steps(30)
	check(cars.towing._bed_near(bike) == null, "a bike doesn't go on top")
	cars.remove(bike.id)
	# Along for the ride.
	me.put(truck.xf() * ((Models.seats("timberline")[0].out as Vector3) + Vector3.UP * 0.05))
	await _steps(20)
	await _press(Cmd.B.ENTER, 5)
	await _steps(130)
	check(cars.mine() == truck, "at the wheel")
	raw.throttle = 0.6
	await _steps(240)
	raw.steer = 0.3
	await _steps(60)
	raw.steer = 0.0
	var off := 0.0
	for i in 5:
		off = maxf(off, props.place(i).origin.distance_to(truck.xf() * (props.ties.on[i][1] as Transform3D).origin))
	check(truck.vel.length() > 8.0 and off < 0.001 and props.moved[0][0].distance_to(Vector3(6, 0, 4)) > 10.0, "all of it comes along at %.0f m/s" % truck.vel.length())
	raw.throttle = 0.0
	raw.brake = 1.0
	await _steps(300)
	check(props.ties.on.size() == 5, "hard braking doesn't shift it")
	await _press(Cmd.B.ENTER, 5)
	raw.brake = 0.0
	await _steps(120)
	# The save.
	cars._keep(truck)
	var id := truck.id
	var file := Game.state.save.capture(Game.state.meta())
	var data: Dictionary = bytes_to_var(var_to_bytes(file.sections.props.data))
	check((data.tied as Dictionary).size() == 5, "it is in the save")
	loads.queue_free()
	await _clear()
	await _set_up([])
	props.free()
	Game.state.props.assign(data)
	props = Props.new()
	props.setup(world, players, cars, things, spare)
	add_child(props)
	truck = cars.rows.get(id)
	await _more()
	me = players.mine()
	check(truck != null and props.ties.on.size() == 5 and (props.ties.of[id] as Array).size() == 5, "tied down after loading")
	me.put(truck.at + Vector3(-4, 0, 0))
	await _steps(120)
	tail = truck.xf() * Loads.behind("timberline")
	await _stand(tail, truck.at)
	var top := int((props.ties.of[id] as Array)[-1])
	check(me.prompt() == "TAKE OUT " + props.called(top + 1), "out again (%s)" % me.prompt())
	for n in 5:                        # the last one in is the first one out
		if not props.ties.any(id):
			break
		var i := int((props.ties.of[id] as Array)[-1])
		await _stand(tail, truck.at)
		await _press(Cmd.B.USE, 4)
		check(not props.ties.on.has(i) and (me.holds == i + 1 or not props.row_of(i).has("carry") and props.place(i).origin.y < 0.6), "%s is out" % props.called(i + 1))
		if n == 1:                     # and straight back in
			await _press(Cmd.B.USE, 4)
			check(props.ties.on.has(i), "and back in")
			break
		if me.holds != 0:
			await _stand(tail + Basis(truck.q) * Vector3(2.0 + n, 0, 1.0), truck.at)
			await _press(Cmd.B.USE, 4)
	var left := props.ties.on.keys()
	check(left.size() >= 3, "some of it is still there (%d)" % left.size())
	# A wall.
	await _stand(tail + Basis(truck.q) * Vector3(-5, 0, 1.0), truck.at)
	cars.hit.emit(truck, 12.0, truck.at)
	await _steps(5)
	check(props.ties.on.is_empty(), "a crash like that tears the straps")
	await _steps(180)
	var low := 0
	for i: int in left:
		low += int(props.broken(i) or props.place(i).origin.distance_to(truck.at) < 25.0 and props.place(i).origin.y > -0.5)
	check(low == left.size(), "and everything lies about (%d of %d)" % [low, left.size()])
	check(truck.car.cargo_kg < 1.0, "the truck is empty (%.0f kg)" % truck.car.cargo_kg)
	# Its car goes away for good: the things are back where the city has them.
	props.put_back(0)
	check(props.ties.tie(0, id), "one more")
	cars.remove(id)
	await _steps(90)
	check(props.ties.on.is_empty() and props.place(0).origin.distance_to(Vector3(6, 0, 4)) < 0.1, "a truck that is gone gives them back")
	loads.queue_free()
	await _clear()
