extends "res://tools/tests/test_base.gd"
## The body on foot. A scripted run through a small course of boxes, each piece with where it has to end; the same run
## again from a saved state in the middle has to end in the same place, which is what online play stands on.

const Origin := preload("res://src/world/origin.gd")
const Body := preload("res://src/actors/body.gd")
const Spots := preload("res://src/actors/spots.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const M := Body.Mode

var world := Origin.new()
var spots := Spots.new()
var b: Body
var todo: Array = []               # [steps, move, buttons, stance]
var seen: Dictionary = {}          # modes since the last run()
var fastest := 0.0
var log_ := PackedVector3Array()
signal ran


func _ready() -> void:
	add_child(world)
	process_physics_priority = 10
	# Everything along -z, start at the origin; a course per lane, 20 m apart.
	_box(Vector3(0, -0.5, -40), Vector3(300, 1, 100))
	for i in 5:
		_box(Vector3(0, 0.09 + 0.18 * i, -6 - 0.3 * i - 2.0), Vector3(4, 0.18, 4.0))       # stairs
	_box(Vector3(20, 0.54, -10), Vector3(6, 1.08, 0.12))        # a quay railing
	_box(Vector3(40, 1.1, -12), Vector3(6, 2.2, 6))             # a wall to climb onto
	_box(Vector3(60, 1.75, -11), Vector3(6, 0.5, 6))            # a slab to crouch under, 1.5 m clear
	_box(Vector3(80, 3.0, -8), Vector3(6, 6.0, 6))              # a block with a ladder
	_box(Vector3(100, 1.8, -8), Vector3(6, 3.6, 0.3))           # too high to climb
	_box(Vector3(120, 0.5, -8), Vector3(6, 1.0, 0.5))           # low cover
	spots.fill({"ladders": [{"x": 80.0, "y": 0.0, "z": -4.9, "top": 6.0, "yaw": 0.0}], "seats": [{"x": 0.0, "y": 0.0, "z": 10.0, "yaw": 0.0}]})
	b = Body.new()
	b.world = world
	b.spots = spots
	world.add_child(b)
	_play()


func _box(at: Vector3, size: Vector3) -> void:
	var s := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	c.shape = shape
	s.add_child(c)
	s.position = at
	world.add_child(s)


func _physics_process(_delta: float) -> void:
	if todo.is_empty():
		return
	var t: Array = todo[0]
	var c := Cmd.new()
	c.move = t[1]
	c.buttons = t[2]
	c.stance = t[3]
	b.step(Cmd.unpack(c.pack()))
	seen[b.mode] = true
	fastest = maxf(fastest, Vector2(b.velocity.x, b.velocity.z).length())
	log_.append(b.at())
	t[0] = int(t[0]) - 1
	if int(t[0]) <= 0:
		todo.pop_front()
		if todo.is_empty():
			ran.emit()


func run(what: Array, from: Vector3 = Vector3.INF) -> void:
	if from != Vector3.INF:
		b.put(from)
		b.velocity = Vector3.ZERO
		b.mode = M.GROUND
		b.stance = Body.Stance.STAND
		b._size()
		b.yaw = 0.0
	seen.clear()
	fastest = 0.0
	todo = what.duplicate(true)
	await ran


func _play() -> void:
	const GO := Vector2(0, 1)
	const NO := Vector2.ZERO
	await get_tree().physics_frame
	await run([[30, NO, 0, 0], [60, GO, 0, 0]], Vector3(10, 0.1, 0))
	check(absf(fastest - Body.JOG) < 0.05 and absf(b.at().y) < 0.03, "jogs at %.1f m/s, feet on the ground" % fastest)
	await run([[60, GO, Cmd.B.SPRINT, 0]], Vector3(10, 0.05, 0))
	check(absf(fastest - Body.SPRINT) < 0.05 and b.stamina < 1.0, "sprints at %.1f m/s and tires" % fastest)
	var z := b.at().z
	await run([[14, NO, 0, 0]])
	check(b.velocity.length() < 0.1 and z - b.at().z < 0.9, "stops within a step (%.2f m)" % (z - b.at().z))
	await run([[110, GO, 0, 0]], Vector3(0, 0.05, -2))
	check(absf(b.at().y - 0.9) < 0.05 and not seen.has(M.AIR), "walks up stairs without leaving the ground (%.2f m up)" % b.at().y)

	# The railing at a sprint: over it without slowing down.
	await run([[62, GO, Cmd.B.SPRINT, 0], [1, GO, Cmd.B.SPRINT | Cmd.B.JUMP, 0], [50, GO, Cmd.B.SPRINT, 0]], Vector3(20, 0.05, -2.2))
	check(seen.has(M.CLIMB) and b.at().z < -12.5 and b.at().y < 0.05, "vaults a railing at a sprint (at z %.1f)" % b.at().z)
	var slowest := 99.0
	for i in range(log_.size() - 60, log_.size()):
		slowest = minf(slowest, Vector2(log_[i].x - log_[i - 1].x, log_[i].z - log_[i - 1].z).length() * 60.0)
	check(slowest > 4.5, "and hardly slows for it (%.1f m/s at the slowest)" % slowest)
	await run([[70, GO, 0, 0], [1, GO, Cmd.B.JUMP, 0], [70, NO, 0, 0]], Vector3(40, 0.05, -5))
	check(absf(b.at().y - 2.2) < 0.06, "climbs onto a 2.2 m wall (%.2f)" % b.at().y)
	await run([[70, GO, 0, 0], [1, GO, Cmd.B.JUMP, 0], [70, GO, 0, 0]], Vector3(100, 0.05, -4))
	check(b.at().z > -8.0 and b.at().y < 0.05, "but not a 3.6 m one")
	await run([[150, GO, 0, 0]], Vector3(60, 0.05, -5))
	check(b.at().z > -8.4, "a low slab stops you standing")
	await run([[90, GO, 0, 1], [40, GO, 0, 0]])
	check(b.at().z < -8.5 and b.stance == Body.Stance.CROUCH, "goes under it crouched, and can't stand up there")
	await run([[260, GO, 0, 0]])
	check(b.stance == Body.Stance.STAND and b.at().z < -15.0, "stands up again on the far side")
	await run([[30, GO, 0, 2], [40, GO, 0, 2]], Vector3(10, 0.05, 0))
	check(b.stance == Body.Stance.PRONE and b._shape.height < 0.7 and absf(b.velocity.z) < 1.0, "crawls")

	await run([[30, GO, 0, 0]], Vector3(80, 0.05, -3.4))
	check(b.mode == M.LADDER, "walks onto a ladder")
	await run([[185, GO, 0, 0], [60, NO, 0, 0]])
	check(absf(b.at().y - 6.0) < 0.06 and b.mode == M.GROUND, "and gets off on the roof (%.2f)" % b.at().y)
	await run([[20, GO, 0, 0], [2, NO, Cmd.B.COVER, 0], [40, Vector2(1, 0), 0, 0]], Vector3(120, 0.05, -5.8))
	check(b.mode == M.COVER and b.stance == Body.Stance.CROUCH and b.at().x > 120.5, "ducks behind low cover and moves along it")
	await run([[120, Vector2(1, 0), 0, 0]])
	check(b.mode == M.COVER and b.at().x < 123.1, "and stops at its corner (x %.2f)" % b.at().x)
	await run([[20, Vector2(0, -1), 0, 0]])
	check(b.mode == M.GROUND, "pulling away leaves cover")
	await run([[2, NO, Cmd.B.USE, 0]], Vector3(0.4, 0.05, 10.6))
	check(b.mode == M.REST and b.prompt() == "GET UP", "sits down on a bench")
	await run([[20, GO, 0, 0]])
	check(b.mode == M.GROUND, "and gets up by walking off")

	# Off the edge of the world and into the sea.
	await run([[20, NO, 0, 0], [140, GO, 0, 0], [120, NO, 0, 0]], Vector3(140, 1.0, -88))
	check(b.mode == M.SWIM and absf(b.at().y - Body.FLOAT) < 0.2, "falls into the water and floats (%.2f)" % b.at().y)
	await run([[90, GO, 0, 1]])
	check(b.at().y < -2.5 and b.breath < 1.0, "dives")
	await run([[90, GO, Cmd.B.JUMP, 0]])
	check(absf(b.at().y - Body.FLOAT) < 0.3, "and comes up")

	# Tired: sprinting until there is nothing left turns into a jog, not a stop.
	b.stamina = 0.02
	await run([[80, GO, Cmd.B.SPRINT, 0]], Vector3(10, 0.05, 0))
	check(b.winded and absf(b.velocity.z + Body.JOG) < 0.1, "out of breath it jogs on")
	b.stamina = 1.0
	b.winded = false

	# The replay: same state, same commands, same end. Through a vault, so that every kind of state is in it.
	await run([[60, GO, Cmd.B.SPRINT, 0], [3, GO, Cmd.B.SPRINT | Cmd.B.JUMP, 0]], Vector3(20, 0.05, -2.2))
	check(b.mode == M.CLIMB, "(caught in the middle of a vault)")
	var state := b.snapshot()
	var rest := [[40, Vector2(0.4, 0.9), Cmd.B.SPRINT, 0], [1, GO, Cmd.B.JUMP, 0], [50, Vector2(-0.7, 0.3), 0, 1]]
	await run(rest)
	var first := b.at()
	await run([[30, Vector2(-1, -1), 0, 0]])
	check(b.restore(state) and not b.restore(PackedByteArray([1, 2, 3])), "a state goes in, garbage doesn't")
	await run(rest)
	check(b.at().distance_to(first) < 0.002, "replaying from a saved state ends in the same place (%.5f m apart)" % b.at().distance_to(first))
	check(state.size() < 170, "a state is small (%d bytes)" % state.size())

	# The floating origin moves under a running body without a hitch.
	world.recenter(Vector3(Origin.SNAP * 2.0, 0, 0), 1.0)
	await get_tree().physics_frame
	check(b.at().distance_to(first) < 0.05, "the origin can shift under it (%.3f m)" % b.at().distance_to(first))

	var luck := RandomNumberGenerator.new()
	luck.seed = 4
	var sane := true
	for i in 400:
		var junk := PackedByteArray()
		for k in Cmd.SIZE:
			junk.append(luck.randi() & 255)
		var c := Cmd.unpack(junk)
		sane = sane and c.move.length() < 1.001 and c.stance <= 2 and absf(c.pitch) <= 1.5
	check(sane, "no bytes make an illegal command")
	done("PLAYER")
