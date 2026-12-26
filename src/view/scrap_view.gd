extends Node3D
## Draws what came off cars (src/vehicles/scrap.gd) and, when a window goes, its crumbs. Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Scrap := preload("res://src/vehicles/scrap.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Models := preload("res://src/vehicles/models.gd")
const CarMesh := preload("res://src/view/car_mesh.gd")
const DentLook := preload("res://src/view/dent_look.gd")
const CarView := preload("res://src/view/car_view.gd")
const Things := preload("res://src/view/things.gd")
const GunView := preload("res://src/view/gun_view.gd")
const REACH := 140.0

var world: Origin
var players: Players
var cars: Cars
var scrap: Scrap
var things: Things
var guns: GunView
var _nodes: Dictionary = {}        # number -> Node3D
var _panes: Dictionary = {}        # car -> its panes as last seen


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO)
	cars.bodywork.bent.connect(_bent)


func update(eye: Vector3) -> void:
	for id: int in Game.props.ids():
		if id < Scrap.FIRST:
			continue
		var p := Game.props.position(id, players.view_tick())
		var at := world.from_world(p[0], p[1], p[2])
		var x := Game.props.extra(id)
		if x.size() != Scrap.EXTRA or at.distance_to(eye) > REACH:
			if _nodes.has(id):
				(_nodes[id] as Node3D).visible = false
			continue
		if not _nodes.has(id):
			_nodes[id] = _make(x)
		var n: Node3D = _nodes[id]
		n.visible = true
		var own: Scrap.Piece = scrap.pieces.get(id)
		if own != null:
			n.transform = own.body.get_global_transform_interpolated()
		else:
			var q := Cars._turned(PackedByteArray([0, 0]) + x)
			n.transform = Transform3D(Basis(n.quaternion.slerp(q, 0.4)), at)
	for id: int in _nodes.keys():
		if not Game.props.has(id):
			(_nodes[id] as Node).queue_free()
			_nodes.erase(id)


func _make(x: PackedByteArray) -> Node3D:
	var model := Models.id_of(x[7])
	var part := x[9]
	var all := CarMesh.of(model)
	var n := Node3D.new()
	add_child(n)
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/car.gdshader")
	var c := Models.color(model, x[8])
	m.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("more", Vector4(0, 0, 0, 0.3))
	var mesh: ArrayMesh
	var at := Vector3.ZERO
	if part < 4:
		mesh = all.doors[mini(part, all.doors.size() - 1)].mesh
		at = all.doors[mini(part, all.doors.size() - 1)].at
	elif part >= Dents.Part.WHEEL0:
		var wheel := CarView.wheel_of(model, (part - Dents.Part.WHEEL0) / 2)
		if wheel != null:
			n.add_child(wheel)
			return n
		mesh = all.wheels[(part - Dents.Part.WHEEL0) / 2]
	else:
		var key: String = {Dents.Part.HOOD: "hood", Dents.Part.TRUNK: "trunk", Dents.Part.FRONT: "front", Dents.Part.REAR: "rear"}[part]
		mesh = all[key].mesh
		at = all[key].at
	# As bent as the car it came off, if we know that one.
	if part < Dents.Part.WHEEL0:
		for r: Cars.Row in cars.near_:
			if r.id & 0xffffffff == x.decode_u32(10) and r.shape != null:
				DentLook.dress(m, r.shape, DentLook.texture(r.shape), at)
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	n.add_child(i)
	return n


## Glass that just went.
func _bent(r: Cars.Row, blow: PackedByteArray) -> void:
	var was := int(_panes.get(r.id, 0))
	if r.shape == null:
		_panes.erase(r.id)
		return
	var now := r.shape.panes
	_panes[r.id] = now
	if blow.is_empty() or now == was or r.car == null:
		return
	for m: Array in r.shape._marks():
		if not String(m[0]).begins_with("g"):
			continue
		var p := int(String(m[0]).substr(1))
		var a := was >> (p * 2) & 3
		var b := now >> (p * 2) & 3
		if a == b:
			continue
		var at: Vector3 = r.car.transform * (m[1] as Vector3)
		var w := r.xf() * (m[1] as Vector3)
		if b == Dents.Pane.GONE:
			var flat := r.car.basis * (Vector3(0.6, 0.2, 0.1) if p < 2 else Vector3(0.04, 0.2, 0.35))
			things.crumbs(at, flat.abs(), r.vel, 34, r.car.position.y - float(Models.row(r.model).shape.ride))
		if guns != null:
			guns.sound.say("glass", w, 2.0 if b == Dents.Pane.GONE else -5.0, 8.0, 1.0 if b == Dents.Pane.GONE else 1.5)
