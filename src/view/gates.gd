extends Node3D
## Draws and sounds the doors of src/doors/doors.gd. Child of the floating origin.

const Doors := preload("res://src/doors/doors.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Materials := preload("res://src/view/materials.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Origin := preload("res://src/world/origin.gd")
const SEEN := 80.0                 # m, past that a painted one stands in for a front door
const LOOK := 0.3                  # s
const NOISE := {"wood": "wood", "sheet_metal": "metal"}

var world: Origin
var doors: Doors
var guns: GunView
var _leaf: Dictionary = {}         # number -> its node
var _made: Dictionary = {}         # row -> meshes
var _look := 9.0
var _jolt: Dictionary = {}         # number -> how much it still shakes in its lock


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Materials.prepare()
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_put())
	doors.went.connect(_went)


## Which of its looks: from where it hangs, the same for everybody. -1 = it has no model.
static func look_of(d: Doors.Door) -> int:
	var many := Kit.count("furniture", String(d.row.get("model", "")))
	if many == 0:
		return -1
	var h := absi(hash([snappedf(d.at.x, 0.1), snappedf(d.at.y, 0.1), snappedf(d.at.z, 0.1)]))
	var odds: Array = d.row.get("odds", [])
	if odds.is_empty():
		return h % many
	var sum := 0.0
	for o: float in odds:
		sum += o
	var at := float(h % 10007) / 10007.0 * sum
	for k in mini(odds.size(), many):
		at -= float(odds[k])
		if at < 0.0:
			return k
	return 0


## False: its file is still being read.
func _build(i: int) -> bool:
	var d := doors.list[i]
	var look := look_of(d)
	if look >= 0:
		if not Kit.has("furniture", d.row.model, look):
			return false
		var c: Array = d.row.get("color", [1.0, 1.0, 1.0])
		var wide := float(d.row.size[0])
		var m := Kit.node("furniture", d.row.model, look, {"a": Color(float(c[0]), float(c[1]), float(c[2]))}, not d.row.has("inside"), Vector2(5.0, 14.0) * maxf(wide / 1.14, 1.0))
		add_child(m)
		_leaf[i] = m
		_stand(i)
		return true
	if not _made.has(d.row):
		_made[d.row] = _mesh(d.row)
	var n := Node3D.new()
	for part: Array in _made[d.row]:
		var m := MeshInstance3D.new()
		m.mesh = part[0]
		m.material_override = part[1]
		n.add_child(m)
	add_child(n)
	_leaf[i] = n
	_stand(i)
	return true


func _stream() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position + Vector3(world.offset_x, 0.0, world.offset_z)
	var fresh := 0
	for i: int in doors.around(eye, SEEN):
		var d := doors.list[i].at.distance_to(eye)
		if not _leaf.has(i) and d < (SEEN if doors.fronts.has(i) or not doors.inner.has(i) else 40.0) and fresh < 40:
			if _build(i):
				fresh += 1
	for i: int in _leaf.keys():
		if doors.list[i].at.distance_to(eye) > (SEEN if not doors.inner.has(i) else 40.0) + 8.0:
			(_leaf[i] as Node3D).queue_free()
			_leaf.erase(i)


static func _mesh(row: Dictionary) -> Array:
	var m := Merge.new()
	for p: Array in row.parts:
		var c: Array = p[3]
		m.box(StringName(p[0]), Merge.Class.PROPS, _vec(p[1]), Transform3D(Basis(), _vec(p[2])), Color(float(c[0]), float(c[1]), float(c[2])), Vector2.ZERO)
	var out: Array = []
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
			out.append([mesh, Materials.named(s[0])])
	return out


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _put() -> void:
	for i: int in _leaf:
		_stand(i)


func _stand(i: int) -> void:
	var d := doors.list[i]
	(_leaf[i] as Node3D).transform = Transform3D(Basis(Vector3.UP, d.yaw + d.angle), world.from_world(d.at.x, d.at.y, d.at.z))


func _process(delta: float) -> void:
	_look += delta
	if _look > LOOK:
		_look = 0.0
		_stream()
	for i: int in doors._busy:
		if not _leaf.has(i):
			continue
		var d := doors.list[i]
		var shake := 0.0
		if _jolt.has(i):
			_jolt[i] = float(_jolt[i]) - delta
			shake = sin(float(_jolt[i]) * 70.0) * maxf(float(_jolt[i]), 0.0) * 0.16
			if float(_jolt[i]) <= 0.0:
				_jolt.erase(i)
		var leaf: Node3D = _leaf[i]
		var now := leaf.basis.get_euler().y
		leaf.basis = Basis(Vector3.UP, lerp_angle(now, d.yaw + d.angle, 1.0 - exp(-40.0 * delta)) + shake)


func _went(i: int, how: String, at: Vector3) -> void:
	var d := doors.list[i]
	var of := String(NOISE.get(d.row.of, "wood"))
	match how:
		"open", "shut":
			guns.sound.say("mag_out", at, -6.0, 3.0, 0.7)
			guns.sound.say(of, at, -14.0, 3.0, 0.8)
		"pick": guns.sound.say("mag_in", at, -14.0, 2.0, 1.5)
		"slam": guns.sound.say(of, at, 0.0, 6.0, 0.62)
		"kick":
			_jolt[i] = 0.45
			guns.sound.say(of, at, 4.0, 8.0, 0.5)
			guns.sound.say("mag_in", at, -4.0, 4.0, 0.6)
		"burst":
			guns.sound.say(of, at, 7.0, 11.0, 0.45)
			guns.sound.say("metal", at, 0.0, 8.0, 1.2)
