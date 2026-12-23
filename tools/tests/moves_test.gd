extends "res://tools/tests/test_base.gd"
## Getting about with the hands: a course of every move, each with where it has to end and nothing stuck inside a wall on
## the way; then the same run again from a saved state, which is what online play stands on.

const Origin := preload("res://src/world/origin.gd")
const Body := preload("res://src/actors/body.gd")
const Moves := preload("res://src/actors/moves.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const M := Body.Mode
const GO := Vector2(0, 1)
const NO := Vector2.ZERO
const LEFT := Vector2(-1, 0)
const RIGHT := Vector2(1, 0)
const BACK := Vector2(0, -1)

var world := Origin.new()
var b: Body
var todo: Array = []               # [steps, move, buttons, stance]
var seen: Dictionary = {}
var slowest := 0.0                 # m/s over the last run, after its first quarter of a second
var stuck := 0                     # steps with the body inside something
var ms := PackedFloat32Array()
var _n := 0
signal ran


func _ready() -> void:
	add_child(world)
	process_physics_priority = 10
	_box(Vector3(100, -0.5, -40), Vector3(400, 1, 100))
	_box(Vector3(0, 1.45, -10), Vector3(6, 2.9, 6))             # a wall to hang from, x -3..3, z -13..-7
	_box(Vector3(20, 1.45, -10), Vector3(3, 2.9, 3))            # a block to go all round, 18.5..21.5
	_box(Vector3(40, 1.45, -10), Vector3(6, 2.9, 6))            # with an inner corner on its right
	_box(Vector3(44.5, 1.45, -7), Vector3(3, 2.9, 12))
	_box(Vector3(60, 0.55, -8), Vector3(6, 1.1, 0.3))           # a low wall
	_box(Vector3(80, 0.5, -10), Vector3(6, 1.0, 5))             # a loading dock
	_box(Vector3(97.7, 1.5, -10), Vector3(4, 3, 4))             # two blocks, 0.46 m apart at x 100
	_box(Vector3(102.2, 1.5, -10), Vector3(4.08, 3, 4))
	_box(Vector3(117.8, 1.5, -10), Vector3(4, 3, 4))            # and 0.3 m: too narrow for anyone
	_box(Vector3(122.1, 1.5, -10), Vector3(4, 3, 4))
	_box(Vector3(140, 2.0, -10), Vector3(6, 4.0, 6))            # a roof to climb down from
	_box(Vector3(160, 1.45, -8), Vector3(6, 2.9, 0.25))         # a fence nobody can stand on
	_box(Vector3(160, 1.45, -60), Vector3(6, 2.9, 6))
	_box(Vector3(160, 4.3, -59.7), Vector3(6, 1.6, 5.4))        # a ledge with no room on it
	b = Body.new()
	b.world = world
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
	var t0 := Time.get_ticks_usec()
	b.step(Cmd.unpack(c.pack()))
	ms.append((Time.get_ticks_usec() - t0) / 1000.0)
	seen[b.mode] = true
	_n += 1
	if _n > 15:
		slowest = minf(slowest, Vector2(b.velocity.x, b.velocity.z).length())
	if b.mode != M.CLIMB and not b._fits(b.at(), 0.15, 1.0):
		stuck += 1
		print("STUCK ", M.keys()[b.mode], b.at(), b.stance)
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
		b.thin = false
		b._size()
		b.yaw = 0.0
	seen.clear()
	slowest = 99.0
	_n = 0
	todo = what.duplicate(true)
	await ran


func _play() -> void:
	const J := Cmd.B.JUMP
	await get_tree().physics_frame
	# A 2.9 m wall, a tap of jump: caught.
	await run([[45, GO, 0, 0], [1, GO, J, 0], [26, GO, 0, 0], [40, NO, 0, 0]], Vector3(0, 0.05, -4.5))
	check(b.mode == M.HANG and absf(b.at().y - (2.9 - Moves.HANDS)) < 0.05 and absf(b.at().z + 7.0 - Moves.OFF) < 0.03, "a jump at a 2.9 m wall ends hanging from it (%s, %s)" % [M.keys()[b.mode], b.at()])
	check(b.choices().size() == 2, "and it says how to go on")
	var x := b.at().x
	await run([[60, RIGHT, 0, 0]])
	check(b.mode == M.HANG and absf(b.at().x - x - Moves.SHIMMY) < 0.15, "shimmies along it (%.2f m in a second)" % (b.at().x - x))
	await run([[1, NO, J, 0], [70, NO, 0, 0]])
	check(b.mode == M.GROUND and absf(b.at().y - 2.9) < 0.05, "pulls up onto it (%.2f)" % b.at().y)
	await run([[45, GO, 0, 0], [1, GO, J, 0], [120, GO, 0, 0]], Vector3(0, 0.05, -4.5))
	check(b.at().y > 2.8 and b.at().z < -8.0, "pushing on goes up without another press")
	await run([[45, GO, 0, 0], [1, GO, J, 0], [26, GO, 0, 0], [20, NO, 0, 0], [40, NO, 0, 1]], Vector3(0, 0.05, -4.5))
	check(b.mode == M.GROUND and b.at().y < 0.05, "crouch lets go")
	await run([[45, GO, 0, 0], [1, GO, J, 0], [26, GO, 0, 0], [20, NO, 0, 0], [1, BACK, J, 0], [60, NO, 0, 0]], Vector3(0, 0.05, -4.5))
	check(b.mode == M.GROUND and b.at().z > -5.6, "away and jump leaps off (z %.1f)" % b.at().z)

	# All the way round a block of 3 x 3 m.
	await run([[45, GO, 0, 0], [1, GO, J, 0], [26, GO, 0, 0], [30, NO, 0, 0]], Vector3(20, 0.05, -5.8))
	check(b.mode == M.HANG, "hangs from the block")
	var sides := {}
	for i in 1500:
		var along: Vector3 = b.wall.cross(Vector3.UP)      # always to the same hand
		await run([[1, Vector2(along.x, -along.z), Cmd.B.SPRINT, 0]])
		sides[Vector2i(b.wall.round().x, b.wall.round().z)] = true
		if b.mode != M.HANG or sides.size() == 4 and b.wall.z > 0.9:
			break
	check(b.mode == M.HANG and sides.size() == 4, "goes round four corners without letting go (%d sides, %s)" % [sides.size(), M.keys()[b.mode]])
	await run([[45, GO, 0, 0], [1, GO, J, 0], [26, GO, 0, 0], [200, RIGHT, Cmd.B.SPRINT, 0]], Vector3(41, 0.05, -4.5))
	check(b.mode == M.HANG and b.wall.x < -0.9, "and round an inner one (%s, wall %s)" % [M.keys()[b.mode], b.wall])

	# Nobody stops for what is lower than their chest.
	await run([[110, GO, 0, 0]], Vector3(60, 0.05, -4.5))
	check(b.at().z < -9.5 and seen.has(M.CLIMB), "jogs over a low wall without asking (z %.1f)" % b.at().z)
	await run([[80, GO, Cmd.B.SPRINT, 0]], Vector3(60, 0.05, -3))
	check(b.at().z < -10.0 and slowest > 3.5, "sprints over it (never under %.1f m/s)" % slowest)
	await run([[110, GO, 0, 0]], Vector3(80, 0.05, -4.5))
	check(b.at().z < -8.5 and absf(b.at().y - 1.0) < 0.05, "and up onto a loading dock")
	await run([[60, NO, 0, 0], [110, GO, 0, 1]], Vector3(80, 0.05, -4.5))
	check(b.at().z > -7.4, "but not crouched: that is for hiding behind it")

	# Between two walls.
	await run([[300, GO, 0, 0]], Vector3(100.1, 0.05, -6))
	check(b.at().z < -13.0 and not b.thin, "sideways through a gap of 46 cm (z %.1f)" % b.at().z)
	await run([[200, GO, 0, 0]], Vector3(119.9, 0.05, -6))
	check(b.at().z > -8.2, "not through one of 30 cm")

	# Down from a roof, feet first.
	await run([[30, NO, 0, 1], [170, BACK, 0, 1]], Vector3(140, 4.05, -8.5))
	check(b.mode == M.HANG and absf(b.at().y - (4.0 - Moves.HANDS)) < 0.08, "crouching over the edge of a roof hangs from it (%s, y %.2f)" % [M.keys()[b.mode], b.at().y])
	await run([[60, NO, 0, 0]])
	check(b.mode == M.GROUND and b.at().y < 0.05 and b.stun <= 0.0, "and drops from there without a stumble")
	await run([[30, NO, 0, 0], [110, BACK, 0, 0]], Vector3(140, 4.05, -8.5))
	check(not seen.has(M.HANG), "walking off it upright just falls")

	await run([[45, GO, 0, 0], [1, GO, J, 0], [150, GO, 0, 0]], Vector3(160, 0.05, -5.3))
	check(b.at().z < -8.4 and b.at().y < 0.05, "over a high thin wall and down the other side (%s)" % b.at())
	await run([[45, GO, 0, 0], [1, GO, J, 0], [26, GO, 0, 0], [60, NO, 0, 0], [60, GO, 0, 0]], Vector3(160, 0.05, -54.5))
	check(b.mode == M.HANG, "stays hanging where there is no room to stand")

	# From a saved state in the middle of each, the same end.
	for e: Array in [["hanging", Vector3(0, 0.05, -4.5), [[45, GO, 0, 0], [1, GO, J, 0], [26, GO, 0, 0], [30, NO, 0, 0]], [[50, RIGHT, 0, 0], [1, NO, J, 0], [60, GO, 0, 0]]],
			["in the gap", Vector3(100.1, 0.05, -6), [[70, GO, 0, 0]], [[90, GO, 0, 0]]],
			["against a low wall", Vector3(60, 0.05, -5.5), [[33, GO, 0, 0]], [[70, GO, 0, 0]]]]:
		await run(e[2], e[1])
		var s := b.snapshot()
		await run(e[3])
		var first := b.at()
		await run([[20, Vector2(-1, -1), 0, 0]])
		check(b.restore(s), "%s: the state goes in" % e[0])
		await run(e[3])
		check(b.at().distance_to(first) < 0.003, "%s: and gives the same end (%.4f m apart)" % [e[0], b.at().distance_to(first)])
	check(stuck == 0, "never inside a wall (%d steps)" % stuck)
	note("a step: p95 %.3f ms, worst %.2f ms" % [p95(ms), Array(ms).max()])
	done("MOVES")
