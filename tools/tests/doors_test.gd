extends "res://tools/tests/test_base.gd"
## Gates: walked through, opened and shut, kicked in, shouldered, shot, driven through, and the state they are left in.

const Origin := preload("res://src/world/origin.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Spots := preload("res://src/actors/spots.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Doors := preload("res://src/doors/doors.gd")
const Cost := preload("res://src/core/cost.gd")
const GO := Vector2(0, 1)

var world := Origin.new()
var players := Players.new()
var cars := Cars.new()
var doors := Doors.new()
var cmd := Cmd.new()
var heard: Array = []


func _ready() -> void:
	Game.open_world("doors_test", 1)
	Game.state.doors.clear()           # the last run left some open
	add_child(world)
	world.focus = Node3D.new()
	world.add_child(world.focus)
	_box(Vector3(0, -1, 0), Vector3(400, 2, 400))
	players.setup(world, Spots.new(), null)
	players.read_input = func() -> Cmd: return cmd
	add_child(players)
	cars.setup(world, players)
	add_child(cars)
	# Six gates in a row, 10 m apart, each in a gap in a fence along x.
	var list: Array = []
	for i in 6:
		var x := i * 10.0
		list.append({"kind": "steel_gate" if i == 5 else "board_gate", "x": x - 0.58, "y": 0.0, "z": 0.0, "yaw": 0.0, "locked": i in [1, 2, 3, 4]})
		if i != 4:
			_box(Vector3(x - 0.6 - 1.5, 1.0, 0), Vector3(3.0, 2.05, 0.05))
			_box(Vector3(x + 0.6 + 1.5, 1.0, 0), Vector3(3.0, 2.05, 0.05))
	doors.setup(world, players, cars, list)
	doors.went.connect(func(i: int, how: String, _at: Vector3) -> void: heard.append([i, how]))
	add_child(doors)
	_go()


func _box(at: Vector3, size: Vector3) -> void:
	var s := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	c.shape = shape
	s.add_child(c)
	s.position = at
	s.set_meta(&"surface", "tarmac")
	world.add_child(s)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _press(b: int, n: int = 3) -> void:
	cmd.buttons |= b
	await _steps(n)
	cmd.buttons &= ~b


func _stand(x: float, z: float, yaw: float = 0.0) -> Body:
	var me := players.mine()
	cmd = Cmd.new()
	cmd.yaw = yaw
	me.put(Vector3(x, 0.05, z))
	me.velocity = Vector3.ZERO
	me.mode = Body.Mode.GROUND
	me.stun = 0.0
	me.yaw = yaw
	heard.clear()
	await _steps(10)
	return me


func _go() -> void:
	await _steps(5)
	var me := await _stand(0, 3)
	cmd.move = GO
	await _steps(90)
	check(me.at().z < -1.5 and heard == [[0, "open"]], "walks through one that isn't locked (z %.1f, %s)" % [me.at().z, heard])
	me = await _stand(0.4, -1.2, PI)
	check(me.prompt() == "CLOSE", "and can shut it again (%s)" % me.prompt())
	await _press(Cmd.B.USE)
	await _steps(60)
	check(absf(doors.list[0].angle) < 0.01 and heard == [[0, "shut"]], "it is shut")
	check(me.prompt() == "OPEN", "and opens by hand")
	await _press(Cmd.B.USE)
	await _steps(60)
	check(doors.list[0].angle < -1.5, "away from whoever opens it (%.1f)" % doors.list[0].angle)

	me = await _stand(0.4, 0.75, PI * 0.5)
	cmd.move = GO
	await _steps(60)
	check(doors.list[0].angle < -2.0 and heard == [[0, "open"]], "an open leaf goes on round with whoever walks against it (%.2f, %s)" % [doors.list[0].angle, heard])
	me = await _stand(-1.9, 0.5, -PI * 0.5)
	doors._turn_to(0, -1.75, 9.0, doors.list[0].flags, "open")
	await _steps(20)
	heard.clear()
	cmd.move = GO
	await _steps(60)
	check(heard.size() > 0 and heard[0] == [0, "shut"] and me.at().x > -0.3, "and from its other side it shuts (%s, x %.1f)" % [heard, me.at().x])
	doors._turn_to(0, 0.0, 9.0, doors.list[0].flags, "shut")

	me = await _stand(10, 0.8)
	check(me.prompt() == "KICK IN", "a locked one says so (%s)" % me.prompt())
	cmd.move = GO
	await _steps(40)
	check(me.at().z > 0.2 and heard.is_empty(), "and stays shut for someone who walks into it")
	cmd.move = Vector2.ZERO
	await _press(Cmd.B.USE)
	check(me.strike > 0.0, "a kick is on its way")
	await _steps(50)
	check(heard == [[1, "kick"]] and doors.locked(1), "one kick shakes it (%s)" % [heard])
	await _press(Cmd.B.USE)
	await _steps(60)
	check(heard.back() == [1, "burst"] and not doors.locked(1) and doors.list[1].angle > 1.5, "the second opens it (%s)" % [heard])

	me = await _stand(20, 4)
	cmd.move = GO
	cmd.buttons = Cmd.B.SPRINT
	await _steps(48)
	check(heard == [[2, "kick"]] and me.at().z > 0.2 and me.velocity.z > -1.0, "running into it throws you back (%s, z %.1f)" % [heard, me.at().z])
	await _stand(20, 4)
	cmd.move = GO
	cmd.buttons = Cmd.B.SPRINT
	await _steps(80)
	check(heard.back() == [2, "burst"] and me.at().z < -0.5, "the next run goes through (%s, z %.1f)" % [heard, me.at().z])

	doors.blow(doors.handle(3), 1100.0)
	await _steps(4)
	check(not doors.locked(3), "a rifle opens a lock")
	doors.blow(doors.handle(4) + Vector3(-0.7, 0, 0), 3000.0)
	check(doors.locked(4), "but not by hitting the boards")
	await _stand(60, 20)
	var r := cars.add("packmule", 0, Vector3(40, 0, 9), 0.0)
	await _steps(30)
	r.car.wake()
	r.car.linear_velocity = Vector3(0, 0, -9)
	await _steps(75)
	check(doors.list[4].flags & Doors.F.BURST != 0 and r.at.z < 1.0 and r.vel.length() > 4.0, "a car goes through it (z %.1f, %.1f m/s)" % [r.at.z, r.vel.length()])
	check(doors.list[4].body.collision_layer == 1 or doors.list[4].soft > 0.0, "and it is there again after")
	cars.remove(r.id)

	me = await _stand(50, 3)
	cmd.move = GO
	await _steps(120)
	cmd.move = Vector2.ZERO
	check(doors.list[5].goal != 0.0, "the steel one opens")
	me = await _stand(50.2, -0.5)
	await _steps(60 * 11)
	check(absf(doors.list[5].angle) > 0.05 and absf(doors.list[5].angle) < 1.69, "falls shut by itself, but not on someone (%.2f)" % doors.list[5].angle)
	await _stand(50, 6)
	await _steps(120)
	check(doors.list[5].angle == 0.0, "then it is shut")

	doors._keep()
	var saved: Dictionary = Game.state.doors.duplicate(true)
	check(saved.moved.has(1) and saved.moved.has(4) and not saved.moved.has(5), "what isn't as it was gets saved (%s)" % [saved.moved.keys()])
	var again := Doors.new()
	doors.queue_free()
	await _steps(2)
	Game.state.doors.assign(saved)
	var list: Array = []
	for i in 6:
		list.append({"kind": "board_gate", "x": i * 10.0, "y": 0.0, "z": 50.0, "yaw": 0.0, "locked": i in [1, 2, 3, 4]})
	again.setup(world, players, cars, list)
	add_child(again)
	await _steps(2)
	check(not again.locked(1) and absf(again.list[1].angle) > 1.5, "and is so again when the world is opened")
	note("doors: %.3f ms a step" % Cost.avg(&"doors"))
	check(Cost.avg(&"doors") < 0.15, "cheap")
	Game.close_world()
	done("DOORS")
