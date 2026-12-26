extends Node3D
## Draws the boats of src/world/moored.gd and what stands on the floating docks. A boat is only there for whoever is close
## enough to see it, and its file is read by another thread on the way.

const Moored := preload("res://src/world/moored.gd")
const Docks := preload("res://src/world/docks.gd")
const Kit := preload("res://src/render/kit_models.gd")
const FAR := 620.0
const NEAR := Vector2(22, 80)      # m, where a boat gets simpler

var moored: Moored
var _shown: Array[Node3D] = []     # by boat, null = too far away
var _aboard: Array[Node3D] = []


func setup(p_moored: Moored) -> void:
	moored = p_moored
	_shown.resize(moored.boats.size())
	_aboard.resize(moored.aboard.size())


## cam: local.
func show_boats(cam: Vector3) -> void:
	for i in _shown.size():
		var b: Moored.Boat = moored.boats[i]
		_shown[i] = _see(_shown[i], b.folder, b.id, b.look, b.body, Transform3D(), cam, FAR if b.folder == "boats" else 180.0, NEAR)
	for i in _aboard.size():
		var a: Array = moored.aboard[i]
		_aboard[i] = _see(_aboard[i], a[1], a[2], a[3], (a[0] as Docks.Dock).deck, a[4], cam, 160.0, Vector2(8, 28))


func _see(node: Node3D, folder: String, id: String, look: int, on: Node3D, at: Transform3D, cam: Vector3, far: float, near: Vector2) -> Node3D:
	var where := on.get_global_transform_interpolated() * at
	var off := where.origin.distance_to(cam)
	if node == null:
		if off > far or not Kit.has(folder, id, look):
			return null
		node = Kit.node(folder, id, look, {}, true, near, far + 20.0)
		add_child(node)
	elif off > far + 40.0:
		node.queue_free()
		return null
	node.global_transform = where
	return node
