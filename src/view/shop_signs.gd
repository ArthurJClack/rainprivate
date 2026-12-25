extends Node3D
## The OPEN and CLOSED signs behind the glass of the nearest doors people can shop, eat, drink or sleep behind. Child of
## the floating origin. Which are open: src/pop/residents.gd, the same on every machine.

const Origin := preload("res://src/world/origin.gd")
const Residents := preload("res://src/pop/residents.gd")
const MOST := 12
const FAR := 45.0                  # m
const USES := ["cafe", "shop", "bar", "hotel"]

var world: Origin
var residents: Residents
var hiring: Dictionary = {}        # door -> true: somebody who worked there is dead. src/pop/lifecycle.gd
var firms: Node = null             # src/economy/firms.gd: which are for sale, and which just were
var _doors := PackedInt32Array()
var _signs: Array[Node3D] = []
var _of := PackedInt32Array()      # which door each hangs in, -1: none
var _wait := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in residents.walks.doors.size():
		if String(residents.walks.doors[i].use) in USES:
			_doors.append(i)
	var board := BoxMesh.new()
	board.size = Vector3(0.44, 0.19, 0.012)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.035, 0.035, 0.04)
	m.roughness = 0.6
	board.material = m
	for k in MOST:
		var n := MeshInstance3D.new()
		n.mesh = board
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := Label3D.new()
		l.font_size = 48
		l.outline_size = 0
		l.pixel_size = 0.0022
		l.position.z = 0.009
		n.add_child(l)
		var paper := MeshInstance3D.new()      # taped under it
		var sheet := QuadMesh.new()
		sheet.size = Vector2(0.27, 0.35)
		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.74, 0.71, 0.62)
		white.roughness = 0.95
		sheet.material = white
		paper.mesh = sheet
		paper.position = Vector3(0.03, -0.34, 0.004)
		paper.rotation.z = 0.05
		paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hand := Label3D.new()
		hand.text = "HELP\nWANTED"
		hand.font_size = 40
		hand.outline_size = 0
		hand.line_spacing = -6.0
		hand.pixel_size = 0.0013
		hand.modulate = Color(0.45, 0.03, 0.02)
		hand.position.z = 0.003
		paper.add_child(hand)
		n.add_child(paper)
		n.visible = false
		add_child(n)
		_signs.append(n)
		_of.append(-1)
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_wait = 0.0)
	residents.opened.connect(func(_door: int, _on: bool) -> void: _wait = 0.0)


## `eye` in world coordinates.
func update(delta: float, eye: Vector3) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	var near: Array = []
	for i in _doors:
		var d := residents.walks.door(i).distance_to(eye)
		if d < FAR:
			near.append([d, i])
	near.sort()
	for k in MOST:
		var n := _signs[k]
		n.visible = k < near.size()
		_of[k] = int(near[k][1]) if n.visible else -1
		if not n.visible:
			continue
		var at := residents.walks.before(_of[k], 0.165) + Vector3.UP * 1.55
		n.position = world.from_world(at.x, at.y, at.z)
		n.rotation.y = float(residents.walks.doors[_of[k]].yaw)
		var note: String = "HELP\nWANTED" if hiring.has(_of[k]) else (firms.paper(_of[k]) if firms != null else "")
		(n.get_child(1) as Node3D).visible = note != ""
		(n.get_child(1).get_child(0) as Label3D).text = note
		var on := residents.open.has(_of[k])
		var l: Label3D = n.get_child(0)
		l.text = "OPEN" if on else "CLOSED"
		l.modulate = Color(0.35, 1.0, 0.55) if on else Color(0.62, 0.2, 0.16)


## Is the other one up as well?
func wants(door: int) -> bool:
	var k := _of.find(door)
	return paper(door).begins_with("HELP") if k >= 0 else false


## What is taped under it.
func paper(door: int) -> String:
	var k := _of.find(door)
	return (_signs[k].get_child(1).get_child(0) as Label3D).text if k >= 0 else ""


## What the sign in a door says, "" if it is too far away to have one.
func says(door: int) -> String:
	var k := _of.find(door)
	return (_signs[k].get_child(0) as Label3D).text if k >= 0 else ""
