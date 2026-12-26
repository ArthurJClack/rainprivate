extends Node3D
## Two rods over the side of a boat somebody fishes from, their lines, and a float on each that goes under now and then. Child
## of src/view/boat_view.gd. Nobody sends any of it: a boat of the city's that lies still out there is fishing.

const Boat := preload("res://src/vehicles/boat/boat.gd")
const Sea := preload("res://src/world/sea.gd")
const Kit := preload("res://src/render/kit_models.gd")
const STILL := 0.9                 # m/s it may drift
const AFTER := 3.0                 # s until they are out
const LONG := 2.3                  # m
const FAR := 45.0                  # m from which a line is thinner than anything


var _tips := PackedVector3Array()
var _floats: Array[MeshInstance3D] = []
var _lines := ImmediateMesh.new()
var _ink := StandardMaterial3D.new()
var _still := 0.0
var _dip := PackedFloat32Array([0.0, 0.0])      # s left of a bite
var _dice := RandomNumberGenerator.new()      # only to look at


func setup(row: Dictionary) -> void:
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var s: Dictionary = row.shape
	for k: float in [-1.0, 1.0]:
		var z := lerpf(float(s.nose), float(s.back), 0.82 if k < 0.0 else 0.72)
		var foot := Vector3(k * (float(s.width) * 0.5 - 0.10), float(s.belt) - float(s.ride) - 0.12, z)
		var on := Basis(Vector3.UP, k * -0.35) * Basis(Vector3.BACK, -k * 0.95)
		var m := MeshInstance3D.new()
		m.mesh = piece("rod", 0 if k < 0.0 else 2, 1)
		m.material_override = Kit.material("", Color.WHITE, true)
		m.transform = Transform3D(on, foot)
		add_child(m)
		_tips.append(m.transform * Vector3(0, LONG, 0))
		var f := MeshInstance3D.new()
		f.mesh = piece("bobber", 0 if k < 0.0 else 1, 1)
		f.material_override = Kit.material("", Color.WHITE, true)
		add_child(f)
		_floats.append(f)
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.albedo_color = Color(0.75, 0.80, 0.82, 0.38)
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var l := MeshInstance3D.new()
	l.mesh = _lines
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.extra_cull_margin = 4.0
	add_child(l)


func update(delta: float, b: Boat, theirs: bool, speed: float, eye: Vector3, time: float) -> void:
	_still = _still + delta if theirs and speed < STILL else 0.0
	visible = _still > AFTER
	if not visible or global_position.distance_to(eye) > FAR:
		return
	var inv := global_transform.affine_inverse()
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_LINES, _ink)
	for i in 2:
		_dip[i] = maxf(_dip[i] - delta, 0.0)
		if _dice.randf() < delta * 0.07:
			_dip[i] = 0.9
		var tip := global_transform * _tips[i]
		var out := (tip - global_position) * Vector3(1, 0, 1)
		var p := tip + out.normalized() * (1.7 + 0.12 * sin(time * 0.7 + i * 2.0))
		p.y = Sea.height(p.x + b.offset.x, p.z + b.offset.z) + 0.02 - 0.16 * absf(sin(_dip[i] * 10.0)) * minf(_dip[i] * 3.0, 1.0)
		_floats[i].global_transform = Transform3D(Basis(Vector3.RIGHT, 0.18 * sin(time * 1.9 + i)), p)
		# It hangs a little.
		var last := tip
		for k in range(1, 7):
			var t := k / 6.0
			var q := tip.lerp(p, t) + Vector3.DOWN * 0.22 * sin(t * PI)
			_lines.surface_add_vertex(inv * last)
			_lines.surface_add_vertex(inv * q)
			last = q
	_lines.surface_end()


## One of the models of assets/fishing: tools/blender/models/angling.py. lod: 0 = in somebody's hands.
static func piece(id: String, n: int, lod: int) -> Mesh:
	return Kit.meshes("fishing", id, posmod(n, maxi(Kit.count("fishing", id), 1)))[lod][0][0]
