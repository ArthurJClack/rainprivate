extends RefCounted
## The shooting range of a map (data/range.json): a table of guns, dummies that fall over and get up again, and panels
## of different stuff in front of some of them. The solid parts are here; src/view/gun_view.gd draws it all.

const Ids := preload("res://src/core/ids.gd")
const Origin := preload("res://src/world/origin.gd")
const PATH := "res://data/range.json"
const DOWN_FOR := 3.0              # s a dummy lies there
const NUMBERS := 0xffff00
const TABLE := Vector3(0.7, 0.9, 10.0)

var y := 0.0
var at := Vector3.ZERO             # the table, on the floor
var guns: Array = []               # {gun, x, z}
var dummies: Dictionary = {}       # id -> {at, yaw, shape}
var start: Array = []
var boxes: Array = []              # {at, yaw, size, material}: what bullets meet; for the view to draw: model = [prop, look], [] = nothing
var dress: Array = []              # {model, at, yaw}: what is only seen


## Null where there is none.
static func load_map(map: String) -> RefCounted:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if d.get(map) is String:           # the same place on another map
		map = d[map]
	return new()._fill(d[map]) if d.has(map) else null


func _fill(d: Dictionary) -> RefCounted:
	y = float(d.table.y)
	at = Vector3(float(d.table.x), y, float(d.table.z))
	start = d.get("start", [])
	boxes.append({"at": at + Vector3.UP * TABLE.y * 0.5, "yaw": 0.0, "size": TABLE, "material": "wood", "model": ["range_bench", 0]})
	for g: Array in d.guns:
		guns.append({"gun": String(g[0]), "x": float(g[1]), "z": float(g[2])})
	for i in (d.targets as Array).size():
		var t: Array = d.targets[i]
		var p := Vector3(float(t[0]), y, float(t[1]))
		dummies[(Ids.Kind.PROP << Ids.SHIFT) | (NUMBERS + i)] = {"at": p, "yaw": float(t[2]), "shape": int(t[3])}
		if String(t[4]) != "":
			var ahead := Vector3(-sin(float(t[2])), 0, -cos(float(t[2])))
			boxes.append({"at": p + ahead * 0.8 + Vector3.UP * 0.75, "yaw": float(t[2]), "size": Vector3(1.2, 1.5, 0.05), "material": String(t[4]), "model": ["range_screen", int(d.panels[t[4]])]})
	for x: Array in d.get("dress", []):
		var stands := Vector3(float(x[2]), y, float(x[3]))
		if String(x[0]) != "":
			dress.append({"model": [String(x[0]), int(x[1])], "at": stands, "yaw": deg_to_rad(float(x[4]))})
		if String(x[5]) != "":
			boxes.append({"at": stands + Vector3.UP * float(x[7]), "yaw": deg_to_rad(float(x[4])), "size": Vector3(x[6][0], x[6][1], x[6][2]), "material": String(x[5]), "model": []})
	return self


func build(world: Origin) -> void:
	for b: Dictionary in boxes:
		var s := StaticBody3D.new()
		s.set_meta(&"material", b.material)
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = b.size
		c.shape = shape
		s.add_child(c)
		var p: Vector3 = b.at
		world.add_child(s)
		s.position = world.from_world(p.x, p.y, p.z)
		s.rotation.y = float(b.yaw)
