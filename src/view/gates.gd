extends Node3D
## Draws and sounds the doors of src/doors/doors.gd. Child of the floating origin.

const Doors := preload("res://src/doors/doors.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Materials := preload("res://src/view/materials.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Origin := preload("res://src/world/origin.gd")
const SEEN := 170.0                # m
const NOISE := {"wood": "wood", "sheet_metal": "metal"}

var world: Origin
var doors: Doors
var guns: GunView
var _leaf: Array[Node3D] = []
var _jolt: Dictionary = {}         # number -> how much it still shakes in its lock


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Materials.prepare()
	var made: Dictionary = {}
	for d in doors.list:
		if not made.has(d.row):
			made[d.row] = _mesh(d.row)
		var n := Node3D.new()
		for part: Array in made[d.row]:
			var m := MeshInstance3D.new()
			m.mesh = part[0]
			m.material_override = part[1]
			m.visibility_range_end = SEEN
			n.add_child(m)
		add_child(n)
		_leaf.append(n)
	_put()
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_put())
	doors.went.connect(_went)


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
	for i in _leaf.size():
		var d := doors.list[i]
		_leaf[i].transform = Transform3D(Basis(Vector3.UP, d.yaw + d.angle), world.from_world(d.at.x, d.at.y, d.at.z))


func _process(delta: float) -> void:
	for i: int in doors._busy:
		var d := doors.list[i]
		var shake := 0.0
		if _jolt.has(i):
			_jolt[i] = float(_jolt[i]) - delta
			shake = sin(float(_jolt[i]) * 70.0) * maxf(float(_jolt[i]), 0.0) * 0.16
			if float(_jolt[i]) <= 0.0:
				_jolt.erase(i)
		var now := _leaf[i].basis.get_euler().y
		_leaf[i].basis = Basis(Vector3.UP, lerp_angle(now, d.yaw + d.angle, 1.0 - exp(-40.0 * delta)) + shake)


func _went(i: int, how: String, at: Vector3) -> void:
	var d := doors.list[i]
	var of := String(NOISE.get(d.row.of, "wood"))
	match how:
		"open", "shut":
			guns.sound.say("mag_out", at, -6.0, 3.0, 0.7)
			guns.sound.say(of, at, -14.0, 3.0, 0.8)
		"slam": guns.sound.say(of, at, 0.0, 6.0, 0.62)
		"kick":
			_jolt[i] = 0.45
			guns.sound.say(of, at, 4.0, 8.0, 0.5)
			guns.sound.say("mag_in", at, -4.0, 4.0, 0.6)
		"burst":
			guns.sound.say(of, at, 7.0, 11.0, 0.45)
			guns.sound.say("metal", at, 0.0, 8.0, 1.2)
