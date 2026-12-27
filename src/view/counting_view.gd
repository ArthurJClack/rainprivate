extends Node3D
## The money on the table over a bar (src/crime/counting.gd): more of it every hour, none once somebody has been at it. The table itself is
## furniture, this lies on it: `count_money` in tools/blender/models/below.py.

const Origin := preload("res://src/world/origin.gd")
const Counting := preload("res://src/crime/counting.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Cost := preload("res://src/core/cost.gd")
const TOP := 0.768                 # m, the table
const EVERY := 12                  # frames
const SEES := 26.0                 # m

var world: Origin
var counting: Counting
var _on: Dictionary = {}           # number of the shop -> [which one, node, where: Vector3, yaw]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for i: int in _on:
			_stand(_on[i]))


## Which of the heaps lies there, -1 = none.
func heap(p: Vault.Place) -> int:
	var many := Kit.count("items", "count_money")
	if counting.vault.is_open(p):
		var k := clampi(p.tier, 0, 2)
		var sum := counting.money(p.room)
		var most := float(Counting.table().base[k]) + float(Counting.table().rate[k]) * 10.0
		return clampi(int(float(sum) / most * many), 0, many - 1) if sum > 0 else -1
	var s: Object = counting.vault.burglary.state(p.room)       # what they left there for the night
	var list: Array = p.room.row.loot
	for i in list.size():
		if list[i][3] == Counting.KIND:
			return 1 if s != null and s.taken & (1 << i) == 0 else -1
	return -1


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % EVERY != 7:
		return
	var t0 := Cost.begin()
	var near := {}
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		var w := world.to_world(eye.global_position)
		for i in counting.vault.holdup.active:
			var p := counting.vault.all[i]
			if not p.room.ready or not p.room.row.has("watch") or p.room.off(Vector3(w[0], w[1], w[2])) > SEES:
				continue
			near[i] = true
			var n := heap(p)
			if int((_on[i] if _on.has(i) else [-1])[0]) != n:
				_drop(i)
				if n >= 0:
					_lay(i, p, n)
	for i: int in _on.keys():
		if not near.has(i):
			_drop(i)
	Cost.end(&"counting_view", t0)


func _lay(i: int, p: Vault.Place, n: int) -> void:
	for part: Dictionary in p.room.row.more:
		for m: Array in part.get("models", []):
			if m[0] == "count_table":
				if not Kit.has("items", "count_money", n):       # it comes from another thread
					return
				var node := Kit.node("items", "count_money", n, {}, false, Vector2(4, 9), SEES)
				add_child(node)
				_on[i] = [n, node, p.room.spot(m[2]) + Vector3.UP * TOP, p.room.yaw + float(m[3])]
				_stand(_on[i])
				return


func _stand(o: Array) -> void:
	var at: Vector3 = o[2]
	(o[1] as Node3D).transform = Transform3D(Basis(Vector3.UP, float(o[3])), world.from_world(at.x, at.y, at.z))


func _drop(i: int) -> void:
	if _on.has(i):
		(_on[i][1] as Node).queue_free()
		_on.erase(i)
