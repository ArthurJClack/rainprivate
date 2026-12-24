extends Node
## Ground for bodies the host moves where it isn't looking: colliders of the cells around players on other machines, and
## nothing to see. The Streamer already keeps the ones around the local player. Child of the floating origin.

const Replay := preload("res://src/core/replay.gd")
const Cells := preload("res://src/world/cells.gd")
const Origin := preload("res://src/world/origin.gd")
const Baked := preload("res://src/world/baked_source.gd")
const AROUND := 40.0               # m past a player that has to stand
const KEEP := 20.0                 # s a cell stays after the last player left

var world: Origin
var source: Baked
var _have: Dictionary = {}         # cell -> {node, task, out, used}
var _time := 0.0


## Keeps the cells around this spot standing. Call it every step for everyone who needs it. True once their own is there.
func want(x: float, z: float) -> bool:
	for dx: float in [-AROUND, AROUND]:
		for dz: float in [-AROUND, AROUND]:
			_touch(Cells.at(x + dx, z + dz))
	return ready_at(x, z)


func ready_at(x: float, z: float) -> bool:
	var id := Cells.at(x, z)
	return Streamer.state_of(id) == Streamer.State.FULL or (_have.has(id) and _have[id].node != null)


func _touch(id: int) -> void:
	if _have.has(id):
		_have[id].used = _time
		return
	if Streamer.state_of(id) == Streamer.State.FULL:
		return
	var out := {"built": null}
	var from := source
	var coord := Cells.unpack(id)
	var task := WorkerThreadPool.add_task(func() -> void: out.built = from.build_solid(coord), true, "solid")
	_have[id] = {"node": null, "task": task, "out": out, "used": _time}
	if Replay.strict:
		_collect(id)


func _physics_process(delta: float) -> void:
	_time += delta
	for id: int in _have.keys():
		var h: Dictionary = _have[id]
		if h.node == null:
			if WorkerThreadPool.is_task_completed(int(h.task)):
				_collect(id)
				return                 # one a step
		elif _time - float(h.used) > KEEP:
			(h.node as Node3D).queue_free()
			_have.erase(id)


func _collect(id: int) -> void:
	var h: Dictionary = _have[id]
	WorkerThreadPool.wait_for_task_completion(int(h.task))
	var n := source.place(h.out.built, Baked.FULL)
	var c := Cells.unpack(id)
	n.position = world.from_world(c.x * Cells.SIZE, 0.0, c.y * Cells.SIZE)
	world.add_child(n)
	h.node = n
	h.out = {}


func _exit_tree() -> void:
	for h: Dictionary in _have.values():
		if h.node == null:
			WorkerThreadPool.wait_for_task_completion(int(h.task))
	_have.clear()
