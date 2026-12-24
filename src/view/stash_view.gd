extends Node3D
## Patches of fresh earth, and the brick, board or vent that isn't quite like the others (src/items/stashes.gd). Child of the
## floating origin.

const Origin := preload("res://src/world/origin.gd")
const Stashes := preload("res://src/items/stashes.gd")
const Persist := preload("res://src/core/persist.gd")
const FAR := 32.0
const LOOKS := {"brick": [Vector3(0.23, 0.085, 0.05), Color(0.36, 0.17, 0.12)], "board": [Vector3(0.62, 0.15, 0.04), Color(0.36, 0.29, 0.21)],
	"vent": [Vector3(0.42, 0.28, 0.05), Color(0.47, 0.48, 0.47)], "floor": [Vector3(0.16, 0.022, 0.85), Color(0.25, 0.17, 0.10)]}

var world: Origin
var stashes: Stashes
var left: Persist
var _nodes: Dictionary = {}        # number of the hole, or of the spot with its sign turned round -> Node3D


func _ready() -> void:
	world.shifted.connect(func(_by: Vector3) -> void: position = Vector3.ZERO)


func update() -> void:
	for n: int in _nodes.keys():
		if (n > 0 and not left.things.has(n)) or (n < 0 and not stashes.spots.has(-n)):
			(_nodes[n] as Node).queue_free()
			_nodes.erase(n)
	for n: int in stashes.spots:
		if not _nodes.has(-n):
			_nodes[-n] = _panel(stashes.spots[n])
	for n: int in left.things:
		if left.things[n].k == "hole" and not _nodes.has(n):
			_nodes[n] = _earth(n, left.things[n])


func _place(m: Node3D, at: Vector3) -> void:
	add_child(m)
	m.position = world.from_world(at.x, at.y, at.z)


func _panel(s: Stashes.Spot) -> Node3D:
	var look: Array = LOOKS[s.row]
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = look[0]
	m.mesh = box
	m.material_override = _flat(look[1])
	m.visibility_range_end = FAR
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place(m, s.at + s.out * 0.012)
	m.basis = Basis(Vector3.UP, atan2(s.out.x, s.out.z)) * Basis(Vector3.BACK, 0.035) if s.row != "floor" else Basis(Vector3.UP, 0.04)
	if s.row == "vent":
		for k in 5:
			var slat := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.36, 0.018, 0.02)
			slat.mesh = b
			slat.material_override = _flat(Color(0.12, 0.12, 0.13))
			slat.position = Vector3(0, -0.10 + k * 0.05, 0.026)
			slat.visibility_range_end = FAR
			m.add_child(slat)
	return m


## A low, uneven mound: rings of points, lower to the outside.
func _earth(n: int, t: Dictionary) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = n
	var rings: Array = [[Vector3(0, 0.13, 0)]]
	for r: Array in [[0.22, 0.115], [0.40, 0.055], [0.54, -0.04]]:
		var ring: Array = []
		for k in 11:
			var a := TAU * k / 11.0
			var d := float(r[0]) * dice.randf_range(0.82, 1.18)
			ring.append(Vector3(cos(a) * d, float(r[1]) + dice.randf_range(-0.03, 0.035), sin(a) * d * 0.8))
		rings.append(ring)
	for i in range(1, rings.size()):
		for k in 11:
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][(k + 1) % 11]
			var c: Vector3 = rings[i - 1][k if i > 1 else 0]
			var d: Vector3 = rings[i - 1][(k + 1) % 11 if i > 1 else 0]
			for v: Vector3 in [a, b, c] if i == 1 else [a, b, c, b, d, c]:
				st.set_smooth_group(-1)    # clods
				st.set_color(Color(1, 1, 1) * dice.randf_range(0.6, 1.5))
				st.add_vertex(v)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := _flat(Color(0.13, 0.085, 0.055))
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.visibility_range_end = FAR + 10.0
	_place(m, t.at)
	m.rotation.y = float(t.yaw)
	return m


static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m
