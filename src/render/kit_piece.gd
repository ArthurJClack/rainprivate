extends MeshInstance3D
## One model of assets/ as a single node that changes its mesh with the distance to the eye, instead of a node for every
## level and every material: what hangs on people and cars moves each frame, and each node that moves has its price.
## Made by kit_models.gd, node(). docs/systems/models.md

const TURNS := 6                   # frames until all of them were looked at once
const SLACK := 1.06                # a step back takes a little further, or it would flicker in between

static var _all: Array[MeshInstance3D] = []
static var _next := 0
static var _on := false

var levels: Array = []             # [mesh, [material per surface]] per level
var near := Vector2(7, 20)
var shadow := true
var level := -1
var _at := -1                      # where in _all


func _init(levels_: Array = [], near_: Vector2 = Vector2(7, 20), shadow_: bool = true) -> void:
	levels = levels_
	near = near_
	shadow = shadow_
	if not levels.is_empty():
		_wear(0)


func _enter_tree() -> void:
	if not _on:
		_on = true
		get_tree().process_frame.connect(_look)
	_at = _all.size()
	_all.append(self)


func _exit_tree() -> void:
	var last := _all[-1]
	_all[_at] = last
	last.set(&"_at", _at)
	_all.resize(_all.size() - 1)
	_at = -1


func _wear(to: int) -> void:
	level = to
	mesh = levels[to][0]
	var list: Array = levels[to][1]
	for i in list.size():
		set_surface_override_material(i, list[i])
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and to < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func turn(eye: Vector3) -> void:
	var s := global_transform
	var d := eye.distance_to(s * custom_aabb.get_center())
	var a := near.x * (SLACK if level == 0 else 1.0)
	var b := near.y * (SLACK if level == 1 else 1.0)
	var to := 0 if d < a else 1 if d < b else 2
	if to != level:
		_wear(to)


## Once a frame, a share of them.
static func _look() -> void:
	if _all.is_empty():
		return
	var cam := _all[0].get_tree().root.get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	for i in ceili(float(_all.size()) / TURNS):
		_next = (_next + 1) % _all.size()
		_all[_next].call(&"turn", eye)
