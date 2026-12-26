extends RefCounted
## The cases that lie in cars close by (src/smuggling/loads.gd): seen in a pickup's bed, behind a van's window, and in a
## trunk while its lid is up. They hang on the car's own view, so they go when it does.

const Fleet := preload("res://src/view/fleet.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Props := preload("res://src/props/props.gd")
const Things := preload("res://src/view/things.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Kit := preload("res://src/render/kit_models.gd")
const STEP := Vector3(0.70, 0.36, 0.46)

var fleet: Fleet
var loads: Loads
var _meshes: Dictionary = {}       # goods -> [[mesh, material], ...]
var _put: Dictionary = {}          # car -> [its view, what was put there, the node]


func update() -> void:
	for id: int in _put.keys():
		if not fleet.near.has(id) or fleet.near[id] != _put[id][0] or not loads.manifest.has(id):
			if is_instance_valid(_put[id][2]):
				(_put[id][2] as Node).queue_free()
			_put.erase(id)
	for id: int in loads.manifest:
		if not fleet.near.has(id):
			continue
		var list: Array = loads.manifest[id]
		var had: Array = _put.get(id, [])
		if had.is_empty() or had[1] != list.size():
			if not had.is_empty():
				(had[2] as Node).queue_free()
			_put[id] = [fleet.near[id], list.size(), _pile(id, list)]
		var r: Cars.Row = fleet.cars.rows[id]
		(_put[id][2] as Node3D).visible = r.windows & Cars.BOOT != 0 or not Models.row(r.model).shape.has("deck") or Loads.in_the_open(r.model) or Models.row(r.model).shape.has("cargo")


## [[mesh, material], ...]
static func _case(thing: String) -> Array:
	var out: Array = []
	var model := Kit.prop(thing, Props.rows[thing])
	if Kit.count(model[0], model[1]) > 0:
		for s: Array in Kit.meshes(model[0], model[1], 0)[1]:
			out.append([s[0], Kit.material(s[1], Color.WHITE, true)])
	else:
		for p: Array in Things.pieces_of(Props.rows[thing]):
			out.append([p[0], Things._material(p[1])])
	return out


func _pile(id: int, list: Array) -> Node3D:
	var n := Node3D.new()
	var model := (fleet.cars.rows[id] as Cars.Row).model
	var s: Dictionary = Models.row(model).shape
	var ride := float(s.ride)
	if s.has("bike"):                  # shut away in the boxes
		(fleet.near[id] as Node3D).add_child(n)
		return n
	var bed := s.has("bed")
	var van := s.has("cargo")
	var back := (float(s.bed[1]) if bed else float(s.back)) - 0.42
	var front := float(s.bed[0]) + 0.3 if bed else (float(s.back) - 2.2 if van else float(s.deck[0]) + 0.25)
	var low := (float(s.tail) - 0.52 if bed else (Models.floor_of(model) + 0.1 if van else float(s.tail) - 0.40)) - ride
	if s.has("bed") and Models.boat(model):
		low = float(Models.row(model).boat.get("stand", Models.row(model).boat.floor)) + 0.02 - ride
	var deep := maxi(int((back - front) / STEP.z) + 1, 1)
	for i in list.size():
		var goods := String(list[i][0])
		if not _meshes.has(goods):
			_meshes[goods] = _case(String(Loads.row_of(goods).case))
		var level := i / (deep * 2)
		if level > (3 if van else (1 if bed else 0)):
			break
		var k := i % (deep * 2)
		var at := Vector3((k % 2 - 0.5) * STEP.x, low + level * STEP.y, back - (k / 2) * STEP.z)
		for p: Array in _meshes[goods]:
			var m := MeshInstance3D.new()
			m.mesh = p[0]
			m.material_override = p[1]
			m.position = at
			m.scale = Vector3.ONE * (1.0 if bed or van else 0.86)
			n.add_child(m)
	(fleet.near[id] as Node3D).add_child(n)
	return n
