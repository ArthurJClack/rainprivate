extends Node3D
## What lies in the glass cases of src/crime/cases.gd, tray by tray, the glass over it, and how that goes: shards that fly,
## teeth left in the frame, crumbs on the velvet. One mesh a shop, made anew when something in there changed.

const Origin := preload("res://src/world/origin.gd")
const Cases := preload("res://src/crime/cases.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Materials := preload("res://src/view/materials.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Marks := preload("res://src/view/marks.gd")
const Cost := preload("res://src/core/cost.gd")
const Kit := preload("res://src/render/kit_models.gd")
const NEAR := Vector2(2.6, 7.0)    # m, where a tray gets simpler
const FAR := 30.0
const REACH := 20.0                # m from the door of a shop to its last case
const VELVET := Color(0.012, 0.014, 0.03)
const GLASS := Color(0.55, 0.68, 0.7)

var world: Origin
var cases: Cases
var guns: GunView
var _on: Dictionary = {}           # Place -> {node, looks}
var _pane: StandardMaterial3D
var _trays: Dictionary = {}        # Place -> {node, all: {case: [node, what lies in it]}, looks: when all of them were right}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Materials.prepare()
	_pane = StandardMaterial3D.new()
	_pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pane.albedo_color = Color(0.7, 0.85, 0.88, 0.1)
	_pane.roughness = 0.05
	_pane.metallic_specular = 0.9
	_pane.vertex_color_use_as_albedo = false
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for p: Vault.Place in _on:
			_stand(p, _on[p].node)
		for p: Vault.Place in _trays:
			_stand(p, _trays[p].node))
	cases.broke.connect(_broke)


func _stand(p: Vault.Place, n: Node3D) -> void:
	n.transform = Transform3D(Basis(Vector3.UP, p.room.yaw), world.from_world(p.room.at.x, p.room.at.y, p.room.at.z))


func _process(_delta: float) -> void:
	var t0 := Cost.begin()
	var here := {}
	for i in cases.holdup.active:
		var p := cases.vault.all[i]
		var n := Cases.of(p).size()
		if n == 0:
			continue
		here[p] = true
		var looks := PackedInt32Array([(cases.shops[i] as Cases.Shop).n if cases.shops.has(i) else 0])
		for k in n:
			looks.append(cases.left(p, k) | int(cases.broken(p, k)) << 20)
		if not _on.has(p) or _on[p].looks != looks:
			_drop(p)
			var node := _made(p)
			add_child(node)
			_on[p] = {"node": node, "looks": looks}
			_stand(p, node)
			break                      # one a frame
		if _trays.has(p) and _trays[p].looks == looks or not _close(p):
			continue                   # nothing changed since, or too far to be seen
		if _fill(p, n, looks):
			break
	for p: Vault.Place in _on.keys():
		if not here.has(p) and not cases.holdup.active.has(p.i):
			_drop(p)
	for p: Vault.Place in _trays.keys():
		if not here.has(p) and not cases.holdup.active.has(p.i):
			(_trays[p].node as Node).queue_free()
			_trays.erase(p)
	Cost.end(&"cases_view", t0)


func _drop(p: Vault.Place) -> void:
	if _on.has(p):
		(_on[p].node as Node).queue_free()
		_on.erase(p)


## Does anybody here look at it from where trays are drawn?
func _close(p: Vault.Place) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam == null or cam.global_position.distance_to((_on[p].node as Node3D).global_position) < FAR + REACH


## The trays of one more case, where there are models of them (tools/blender/models/jewels.py). false: nothing was new.
func _fill(p: Vault.Place, n: int, looks: PackedInt32Array) -> bool:
	if Kit.count("items", "tray_empty") == 0:
		return false
	if not _trays.has(p):
		var node := Node3D.new()
		add_child(node)
		_trays[p] = {"node": node, "all": {}, "looks": null}
		_stand(p, node)
	var all: Dictionary = _trays[p].all
	var ready := true
	for k in n:
		var bits := cases.left(p, k)
		var c: Array = Cases.of(p)[k]
		var tall := float(c[5]) > 0.6
		var want: Array = []
		var there := true
		var list := cases.goods(p, k)
		for j in list.size():
			var g: Array = list[j]
			var bust: bool = tall and g[2] == "chain"
			var of: Array = g[4] if bits & (1 << j) else []
			var id := String(of[0]) if not of.is_empty() else "tray_empty"
			var look := (int(of[1]) + (2 if bust else 0)) if not of.is_empty() else int(bust)
			want.append([id, look])
			there = Kit.has("items", id, look) and there
		ready = ready and there
		if not there or all.has(k) and all[k][1] == want:
			continue
		if all.has(k):
			(all[k][0] as Node).queue_free()
		all[k] = [_case(c, want), want]
		(_trays[p].node as Node3D).add_child(all[k][0])
		return true
	if ready:
		_trays[p].looks = looks
	return false


## Up close each tray is its own, from further away all of a case are one mesh.
func _case(c: Array, want: Array) -> Node3D:
	var out := Node3D.new()
	out.transform = Transform3D(Basis(Vector3.UP, float(c[3])), Vector3(c[0], float(c[1]) - float(c[5]) * 0.5, c[2]))
	var whole := AABB(Vector3(float(c[4]) * -0.5, 0, float(c[6]) * -0.5), Vector3(c[4], c[5], c[6]))
	for lod in 3:
		var tools := {}                # role -> SurfaceTool
		for j in want.size():
			var at := Transform3D(Basis(), Vector3(((j + 0.5) / want.size() - 0.5) * (float(c[4]) - 0.06), 0, 0.02))
			for s: Array in Kit.meshes("items", want[j][0], want[j][1])[lod]:
				if lod == 0:
					_hang(out, s[0], s[1], 0, at, at.affine_inverse() * whole)
					continue
				if not tools.has(s[1]):
					tools[s[1]] = SurfaceTool.new()
				(tools[s[1]] as SurfaceTool).append_from(s[0], 0, at)
		for role: String in tools:
			_hang(out, (tools[role] as SurfaceTool).commit(), role, lod, Transform3D.IDENTITY, whole)
	return out


func _hang(to: Node3D, mesh: Mesh, role: String, lod: int, at: Transform3D, whole: AABB) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.transform = at
	m.custom_aabb = whole              # all levels are measured from the same middle
	m.material_override = Kit.material(role)
	m.visibility_range_begin = [0.0, NEAR.x, NEAR.y][lod]
	m.visibility_range_end = [NEAR.x, NEAR.y, FAR][lod]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)


func _made(p: Vault.Place) -> Node3D:
	var m := Merge.new()
	var panes := SurfaceTool.new()
	panes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var whole := false
	for k in Cases.of(p).size():
		var c: Array = Cases.of(p)[k]
		var turn := Basis(Vector3.UP, float(c[3]))
		var foot := Transform3D(turn, Vector3(c[0], float(c[1]) - float(c[5]) * 0.5, c[2]))
		var size := Vector3(c[4], c[5], c[6])
		var bits := cases.left(p, k)
		var list := cases.goods(p, k)
		for j in list.size() if Kit.count("items", "tray_empty") == 0 else 0:
			var x := ((j + 0.5) / list.size() - 0.5) * (size.x - 0.06)
			var g: Array = list[j]
			_tray(m, foot * Transform3D(Basis(), Vector3(x, 0, 0.02)), String(g[2]), Color(g[3][0], g[3][1], g[3][2]), size.y, bits & (1 << j) != 0, hash([p.id, k, j]))
		if cases.broken(p, k):
			_teeth(m, foot, size, hash([p.id, k]))
		else:
			whole = true
			_panes(panes, foot, size)
	var out := Node3D.new()
	var mesh := ArrayMesh.new()
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
			mesh.surface_set_material(mesh.get_surface_count() - 1, Materials.named(s[0]))
	if whole:
		panes.set_material(_pane)
		panes.commit(mesh)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 30.0
	out.add_child(n)
	return out


static func _box(m: Merge, size: Vector3, at: Transform3D, off: Vector3, c: Color, glow: float = 0.0, tilt: float = 0.0) -> void:
	m.box(&"glow" if glow > 0.0 else &"paint", Merge.Class.PROPS, size, at * Transform3D(Basis(Vector3.RIGHT, tilt), off), c, Vector2(glow, 0.0))


## One tray: its velvet stays, what lay on it goes. tall: of the glass over it, there is room for a bust or there isn't.
static func _tray(m: Merge, at: Transform3D, look: String, c: Color, tall: float, full: bool, seed_: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	if look != "box":
		_box(m, Vector3(0.25, 0.03, 0.2), at, Vector3(0, 0.03, 0), VELVET, 0.0, 0.18)
	if tall > 0.6 and look == "chain":
		_box(m, Vector3(0.05, 0.1, 0.05), at, Vector3(0, 0.08, -0.05), VELVET)
		_box(m, Vector3(0.17, 0.17, 0.05), at, Vector3(0, 0.2, -0.05), VELVET, 0.0, -0.25)
		_box(m, Vector3(0.07, 0.12, 0.06), at, Vector3(0, 0.33, -0.07), VELVET)
	if not full:
		return
	match look:
		"rings":
			for x in 4:
				for z in 2:
					var foot := Vector3(-0.09 + 0.06 * x, 0.055 - 0.012 * z, -0.045 + 0.08 * z)
					_box(m, Vector3(0.022, 0.014, 0.022), at, foot, c, 0.35)
					_box(m, Vector3(0.012, 0.012, 0.012), at, foot + Vector3(0, 0.013, 0), Color(1, 1, 1) if dice.randf() < 0.7 else Color(0.2, 0.5, 1.0), 1.4)
		"chain":
			for i in 11:
				var a := (i / 10.0 - 0.5) * 2.0
				var p := Vector3(a * 0.075, 0.28 - 0.14 * (1.0 - a * a), -0.005 - 0.02 * absf(a)) if tall > 0.6 else Vector3(a * 0.09, 0.053 - 0.01 * (1.0 - a * a), -0.05 + 0.1 * (1.0 - a * a))
				_box(m, Vector3.ONE * (0.014 if i != 5 else 0.024), at, p, c, 0.5 if i != 5 else 1.2)
		"watch":
			for x in 3:
				var p := Vector3(-0.08 + 0.08 * x, 0.06, 0.0)
				_box(m, Vector3(0.022, 0.012, 0.13), at, p, Color(0.05, 0.03, 0.02) if dice.randf() < 0.5 else Color(0.32, 0.33, 0.35), 0.0, 0.18)
				_box(m, Vector3(0.04, 0.016, 0.04), at, p + Vector3(0, 0.008, 0), Color(0.5, 0.42, 0.25), 0.25, 0.18)
				_box(m, Vector3(0.028, 0.004, 0.028), at, p + Vector3(0, 0.018, 0), c, 0.5, 0.18)
		"stones":
			for i in 9:
				var p := Vector3(-0.08 + 0.08 * (i % 3), 0.055, -0.06 + 0.055 * (i / 3))
				_box(m, Vector3.ONE * dice.randf_range(0.012, 0.022), at, p, c.lightened(dice.randf() * 0.3), 1.1)
		_:
			for i in 2:
				var s := Vector3(dice.randf_range(0.08, 0.12), dice.randf_range(0.06, 0.13), dice.randf_range(0.08, 0.2))
				var x := -0.07 + 0.14 * i
				_box(m, s, at, Vector3(x, s.y * 0.5 + 0.005, 0), c * dice.randf_range(0.7, 1.5))
				_box(m, Vector3(s.x * 0.5, 0.012, 0.01), at, Vector3(x, s.y * 0.7, s.z * 0.5), Color(0.45, 0.4, 0.3))
	_box(m, Vector3(0.05, 0.022, 0.002), at, Vector3(0.085, 0.035, 0.115), Color(0.75, 0.73, 0.66), 0.0, -0.4)      # what it costs


static func _panes(t: SurfaceTool, at: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	for f: Array in [[Vector3.UP, Vector3.RIGHT, h.y * 2.0, h.x, h.z], [Vector3.BACK, Vector3.RIGHT, h.z, h.x, h.y], [Vector3.FORWARD, Vector3.LEFT, h.z, h.x, h.y], [Vector3.RIGHT, Vector3.FORWARD, h.x, h.z, h.y], [Vector3.LEFT, Vector3.BACK, h.x, h.z, h.y]]:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v := n.cross(u)
		var mid := n * float(f[2]) + (Vector3.UP * h.y if n != Vector3.UP else Vector3.ZERO)
		var c := [mid - u * float(f[3]) - v * float(f[4]), mid + u * float(f[3]) - v * float(f[4]), mid + u * float(f[3]) + v * float(f[4]), mid - u * float(f[3]) + v * float(f[4])]
		t.set_normal(at.basis * n)
		for i: int in [0, 2, 1, 0, 3, 2]:
			t.add_vertex(at * (c[i] as Vector3))


## What the frame keeps, and what fell in.
static func _teeth(m: Merge, at: Transform3D, size: Vector3, seed_: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	for i in 14:
		var x := ((i + dice.randf()) / 14.0 - 0.5) * size.x
		var long := dice.randf_range(0.02, 0.09)
		_box(m, Vector3(dice.randf_range(0.03, 0.09), long, 0.004), at, Vector3(x, long * 0.5, size.z * 0.5), GLASS * 0.5, 0.0, dice.randf_range(-0.15, 0.15))
		if i % 2 == 0:
			_box(m, Vector3(dice.randf_range(0.03, 0.08), 0.004, long), at, Vector3(-x, size.y, -size.z * 0.5 + long * 0.5), GLASS * 0.5)
	for i in 22:
		var w := dice.randf_range(0.008, 0.035)
		_box(m, Vector3(w, 0.004, w * dice.randf_range(0.4, 1.0)), at, Vector3((dice.randf() - 0.5) * size.x, 0.012 + dice.randf() * 0.03, (dice.randf() - 0.5) * size.z), GLASS * dice.randf_range(0.4, 0.9), 0.12)


func _broke(i: int, k: int) -> void:
	var p := cases.vault.all[i]
	if k >= Cases.of(p).size():
		return
	var c: Array = Cases.of(p)[k]
	var at := Cases.where(p, k)
	var turn := Basis(Vector3.UP, p.room.yaw + float(c[3]))
	var here := world.from_world(at.x, at.y, at.z)
	var foot := world.from_world(at.x, p.room.at.y, at.z)
	for n in 42:
		var off := turn * (Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * Vector3(c[4], c[5], c[6]))
		var out := off.normalized() * randf_range(0.4, 1.8) + Vector3.UP * randf_range(0.3, 2.0) + turn.z * randf_range(0.0, 1.2)
		guns._bit(here + off, out, randf_range(0.012, 0.04), 0.0, randf_range(3.0, 8.0), Color(0.55, 0.68, 0.7, 0.85), 0.25, 1.0, foot.y)
	for n in 3:
		guns.impacts._splinters(foot + turn * Vector3(randf_range(-0.6, 0.6), 0.004, float(c[6]) * 0.5 + randf_range(0.1, 0.5)), 0.7)
	guns.sound.say("glass", at, 3.0, 11.0, 1.15)
	guns.sound.say("glass", at, -2.0, 11.0, 0.72)
