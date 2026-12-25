extends Node3D
## The signs players put over the doors of their shops (src/economy/firms.gd): a painted board across the whole front, before the
## sign the house was baked with. Letters are those of data/sign_letters.json, like on every other sign.

const Origin := preload("res://src/world/origin.gd")
const Firms := preload("res://src/economy/firms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Kit := preload("res://src/bake/sign_kit.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 170.0                 # m
const EVERY := 0.7                 # s
const OUT := 0.44                  # m before the wall: that covers any of them
const DEEP := 0.1

var world: Origin
var firms: Firms
var up: Dictionary = {}            # shop's number -> [node, what it says]
var _wait := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	firms.changed.connect(func() -> void: _wait = 0.0)
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for i: int in up:
			_place(i))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var t0 := Cost.begin()
	var me := firms.vault.players.mine()
	for i: int in up.keys():
		if me == null or not firms.signs.has(i) or str(firms.signs[i]) != up[i][1] or _far(i, me.at()) > FAR + 20.0:
			(up[i][0] as Node).queue_free()
			up.erase(i)
	for i: int in firms.signs:
		if me != null and not up.has(i) and _far(i, me.at()) < FAR:
			var n := _make(firms.vault.all[i], firms.signs[i])
			add_child(n)
			up[i] = [n, str(firms.signs[i])]
			_place(i)
	Cost.end(&"own_signs", t0)


func _far(i: int, at: Vector3) -> float:
	return firms.vault.all[i].room.at.distance_to(at)


func _place(i: int) -> void:
	var r := firms.vault.all[i].room
	(up[i][0] as Node3D).transform = Transform3D(Basis(Vector3.UP, r.yaw), world.from_world(r.at.x, r.at.y, r.at.z))


func _make(p: Vault.Place, s: Array) -> Node3D:
	Kit.load_all()
	var face: Array = Firms.letters()[int(s[1]) % Firms.letters().size()]
	var look: Array = Firms.boards()[int(s[2]) % Firms.boards().size()]
	var style := {"face": face[1], "lower": face.size() > 2}
	var size: Array = p.room.row.size
	var floor_ := float(p.room.of.gh)  # up to the next floor
	var tall := clampf((floor_ - 3.15) * 0.5, 0.45, 0.85)      # like sign_kit.gd's
	var high := tall * 2.1
	var wide := float(size[0]) - 0.8
	var mid := Vector3(0.0, floor_ - 0.72, OUT)
	var n := Node3D.new()
	_box(n, Vector3(wide, high, DEEP), mid, Color(String(look[1])))
	for k: float in [-1.0, 1.0]:       # a line round the edge
		_box(n, Vector3(wide - 0.16, 0.035, 0.012), mid + Vector3(0, k * (high * 0.5 - 0.09), DEEP * 0.5 + 0.004), Color(String(look[3])))
		_box(n, Vector3(0.035, high - 0.18, 0.012), mid + Vector3(k * (wide * 0.5 - 0.09), 0, DEEP * 0.5 + 0.004), Color(String(look[3])))
	var text := Kit.said(String(s[0]), style)
	var h := minf(high * 0.56, (wide - 0.7) / maxf(Kit._long(text, style), 1.0))
	var t := Kit.letters(text, h, style)
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var normals := PackedVector3Array()
	for q: Vector2 in t.v:
		v.append(Vector3(q.x, q.y, 0.0))
		normals.append(Vector3.BACK)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_INDEX] = t.i
	if not v.is_empty():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var ink := _paint(Color(String(look[2])), 0.45)
		ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, ink)
		var letters := MeshInstance3D.new()
		letters.mesh = mesh
		letters.position = mid + Vector3(0, 0, DEEP * 0.5 + 0.012)
		letters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(letters)
	return n


func _box(to: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = _paint(color, 0.1)
	m.mesh = b
	m.position = at
	to.add_child(m)


## glow: its lamps are on, day and night.
static func _paint(color: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = glow
	return m
