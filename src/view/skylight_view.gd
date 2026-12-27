extends Node3D
## The roof windows of attics (src/crime/skylights.gd): a frame with the sky behind it under the slope, and out on the roof a sash that
## swings up. Whether the light is on in there shows from outside.

const Origin := preload("res://src/world/origin.gd")
const Skylights := preload("res://src/crime/skylights.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const GunView := preload("res://src/view/gun_view.gd")
const SkyView := preload("res://src/view/sky.gd")
const SWING := 0.95                # rad
const BOARD := 0.07                # m

var world: Origin
var skylights: Skylights
var guns: GunView
var sky: SkyView
var _on: Dictionary = {}           # Room -> {node, sash, panes: [MeshInstance3D], turn}
var _in := StandardMaterial3D.new()
var _dark := StandardMaterial3D.new()
var _lit := StandardMaterial3D.new()
var _wood := StandardMaterial3D.new()
var _metal := StandardMaterial3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_in.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dark.albedo_color = Color(0.035, 0.045, 0.055)
	_dark.roughness = 0.06
	_dark.metallic = 0.4
	_lit.albedo_color = Color(0.2, 0.16, 0.1)
	_lit.roughness = 0.1
	_lit.emission_enabled = true
	_lit.emission = Color(1.0, 0.72, 0.4)
	_lit.emission_energy_multiplier = 0.7
	_wood.albedo_color = Color(0.62, 0.52, 0.38)
	_wood.roughness = 0.6
	_metal.albedo_color = Color(0.1, 0.105, 0.11)
	_metal.roughness = 0.45
	_metal.metallic = 0.5
	skylights.changed.connect(_changed)
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for r: Rooms.Room in _on:
			_stand(r))


func _stand(r: Rooms.Room) -> void:
	var x: Dictionary = skylights.rows[r]
	(_on[r].node as Node3D).transform = Transform3D(Basis(Vector3.UP, x.yaw) * Basis(Vector3.RIGHT, x.tilt), world.from_world(x.mid.x, x.mid.y, x.mid.z))


## y: straight out of the roof, z: down the slope.
func _make(r: Rooms.Room) -> void:
	var x: Dictionary = skylights.rows[r]
	var node := Node3D.new()
	add_child(node)
	var w := Skylights.WIDE
	var l := Skylights.LONG
	var top := float(x.skin) + 0.05
	for k: float in [-1.0, 1.0]:
		_box(node, _wood, Vector3(BOARD, 0.12, l), Vector3(k * (w - BOARD) * 0.5, -0.03, 0.0))
		_box(node, _wood, Vector3(w, 0.12, BOARD), Vector3(0.0, -0.03, k * (l - BOARD) * 0.5))
		_box(node, _metal, Vector3(BOARD, 0.16, l + 0.1), Vector3(k * (w + 0.03) * 0.5, top, 0.0))
		_box(node, _metal, Vector3(w + 0.1, 0.16, BOARD), Vector3(0.0, top, k * (l + 0.03) * 0.5))
	_box(node, _metal, Vector3(0.14, 0.025, 0.03), Vector3(0.0, -0.1, (l - BOARD) * 0.5))      # its handle
	_box(node, _in, Vector3(w - BOARD, 0.01, l - BOARD), Vector3(0.0, -0.015, 0.0))
	var sash := Node3D.new()
	sash.position = Vector3(0.0, top + 0.09, -l * 0.5)
	node.add_child(sash)
	for k: float in [-1.0, 1.0]:
		_box(sash, _metal, Vector3(BOARD, 0.05, l), Vector3(k * (w - BOARD) * 0.5, 0.0, l * 0.5))
		_box(sash, _metal, Vector3(w, 0.05, BOARD), Vector3(0.0, 0.0, l * 0.5 + k * (l - BOARD) * 0.5))
	var pane := _box(sash, _dark, Vector3(w - BOARD, 0.015, l - BOARD), Vector3(0.0, 0.0, l * 0.5))
	var hole := _box(node, _dark, Vector3(w - BOARD, 0.01, l - BOARD), Vector3(0.0, top - 0.02, 0.0))      # the room below, when it stands open
	_on[r] = {"node": node, "sash": sash, "pane": pane, "hole": hole, "turn": SWING if x.open else 0.0}
	_stand(r)


static func _box(to: Node3D, m: Material, size: Vector3, at: Vector3) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = m
	b.mesh = mesh
	b.position = at
	to.add_child(b)
	return b


func _process(delta: float) -> void:
	for r: Rooms.Room in _on.keys():
		if not skylights.rows.has(r):
			(_on[r].node as Node3D).queue_free()
			_on.erase(r)
	for r: Rooms.Room in skylights.rows:
		if not _on.has(r):
			_make(r)
			break                      # one a frame
	if _on.is_empty():
		return
	_in.albedo_color = sky.tone.lightened(0.12) if sky != null else Color(0.6, 0.66, 0.72)
	for r: Rooms.Room in _on:
		var it: Dictionary = _on[r]
		var to := SWING if skylights.rows[r].open else 0.0
		if it.turn != to or (it.sash as Node3D).rotation.x == 0.0 and to > 0.0:
			it.turn = move_toward(float(it.turn), to, delta * 3.2)
			(it.sash as Node3D).rotation.x = -float(it.turn)
		var m := _lit if skylights.inside.lit(r) else _dark
		(it.pane as MeshInstance3D).material_override = m if to == 0.0 else _dark
		(it.hole as MeshInstance3D).material_override = m


func _changed(r: Rooms.Room, how: String) -> void:
	var at: Vector3 = skylights.rows[r].mid
	if how == "smash":
		if _on.has(r):
			(_on[r].pane as Node3D).visible = false
		guns.sound.say("glass", at, 3.0, 11.0, 0.95)
		guns.sound.say("glass", at, -2.0, 11.0, 0.7)
	else:
		guns.sound.say("door", at, -8.0, 5.0, 1.5 if how == "open" else 1.25)
