extends RefCounted
## Guns on screen, built from the boxes, tubes, rings and rails of data/gunsmith.json (or data/guns.json for what can't be
## worked on): the grip at the origin, the muzzle toward -z. `of()` is all of it in one mesh, for hands across the street,
## the ground and the back. What has a model (assets/guns/<gun or part>, <part>__<what it moves with>; tools/blender/models/guns.py)
## wears that instead of its boxes. `rig()` is the same with its moving parts and its glass apart, for our own hands and the bench.

const Guns := preload("res://src/combat/guns.gd")
const Kit := preload("res://src/combat/kit.gd")
const Models := preload("res://src/render/kit_models.gd")
const MOVING := ["", "slide", "bolt", "charge", "pump", "mag", "trigger", "hammer", "cylinder"]
## linear color, roughness, metal
const STUFF := {"steel": [Color(0.060, 0.063, 0.070), 0.40, 0.45], "dark": [Color(0.026, 0.026, 0.029), 0.55, 0.2], "bright": [Color(0.22, 0.22, 0.23), 0.3, 0.8], "polymer": [Color(0.036, 0.036, 0.038), 0.70, 0.0],
	"rubber": [Color(0.022, 0.022, 0.023), 0.9, 0.0], "wood": [Color(0.075, 0.030, 0.012), 0.5, 0.0], "brass": [Color(0.42, 0.24, 0.06), 0.35, 0.8], "glass": [Color(0.03, 0.02, 0.06), 0.06, 0.0], "red": [Color(0.24, 0.025, 0.015), 0.5, 0.25],
	"red_lens": [Color(0.3, 0.01, 0.01), 0.1, 0.0], "glow_dot": [Color(0.35, 0.9, 0.3), 0.6, 0.0]}
const SURFACE := preload("res://src/render/gun.gdshader")
const FINISH := {"steel": 0, "dark": 0, "bright": 0, "red": 0, "polymer": 1, "rubber": 1, "wood": 2}      # its `kind`
const SIDES := 14                  # of a tube
const TOOTH := 0.01                # m from one rail tooth to the next
const MOST := 90

static var _made: Dictionary = {}
static var _stuff: Dictionary = {}


## The boxes: [slot, offset, box].
static func _boxes(id: String, kit: PackedByteArray) -> Array:
	if Kit.has(id):
		return Kit.boxes(id, kit)
	return (Guns.row(id).parts as Array).map(func(b: Array) -> Array: return ["", Vector3.ZERO, b])


## The models: [slot, offset, model, what it moves with], and which slots ("" = the gun itself) they stand in for.
static func _models(id: String, kit: PackedByteArray) -> Array:
	var out: Array = []
	var done: Dictionary = {}
	if not Kit.has(id):
		return [out, done]
	for slot: String in [""] + Array(Kit.SLOTS) + ["front"]:
		if slot != "" and Kit.slot(id, "sight" if slot == "front" else slot).is_empty():
			continue
		var name := id if slot == "" else Kit.part_in(id, kit, "sight" if slot == "front" else slot)
		if slot == "front":
			if Models.count("guns", name + "__front") > 0:
				out.append([slot, Kit.spot(id, kit, slot), name + "__front", ""])
				done[slot] = true
			continue
		for moves: String in MOVING:
			var file := name + ("__" + moves if moves != "" else "")
			if Models.count("guns", file) > 0:
				out.append([slot, Kit.spot(id, kit, slot) if slot != "" else Vector3.ZERO, file, moves])
				done[slot] = true
	return [out, done]


static func of(id: String, kit: PackedByteArray = PackedByteArray(), near: bool = false) -> ArrayMesh:
	var key := [id, kit, near]
	if not _made.has(key):
		if _made.size() > MOST:
			_made.clear()
		var m := _models(id, kit)
		_made[key] = _join(m[0], _boxes(id, kit).filter(func(b: Array) -> bool: return not (m[1] as Dictionary).has(b[0])), SIDES / 2, 0 if near else 1)
	return _made[key]


## name -> mesh: "" for what stays put, then what moves by itself; with `apart`, one for each slot instead.
static func rig(id: String, kit: PackedByteArray, apart: bool = false) -> Dictionary:
	var models: Dictionary = {}
	var by: Dictionary = {}
	var m := _models(id, kit)
	for p: Array in m[0]:
		var k := String(p[0] if apart else p[3])
		(models.get_or_add(k, []) as Array).append(p)
		by.get_or_add(k, [])
	for b: Array in _boxes(id, kit):
		if (m[1] as Dictionary).has(b[0]):
			continue
		var row: Array = b[2]
		(by.get_or_add(String(b[0]) if apart else (String(row[5]) if row.size() > 5 else ""), []) as Array).append(b)
	var out := {}
	for k: String in by:
		out[k] = _join(models.get(k, []), by[k], SIDES, 0)
	return out


## One part by itself, its zero at the origin. Null where it has no shape.
static func part(name: String) -> ArrayMesh:
	var models: Array = []
	for moves: String in MOVING:
		var file := name + ("__" + moves if moves != "" else "")
		if Models.count("guns", file) > 0:
			models.append(["", Vector3.ZERO, file, moves])
	var boxes: Array = (Kit.parts[name] as Dictionary).get("parts", []) if models.is_empty() else []
	if models.is_empty() and boxes.is_empty():
		return null
	return _join(models, boxes.map(func(b: Array) -> Array: return ["", Vector3.ZERO, b]), SIDES, 0)


## The models of a list in one surface, and one more for each stuff its boxes are made of.
static func _join(models: Array, boxes: Array, sides: int, level: int) -> ArrayMesh:
	var mesh := _sew(boxes, sides)
	if models.is_empty():
		return mesh
	var t := SurfaceTool.new()
	for p: Array in models:
		for s: Array in Models.meshes("guns", String(p[2]), 0)[level]:
			t.append_from(s[0], 0, Transform3D(Basis(), p[1]))
	t.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, Models.material("", {}, false, true))
	return mesh


static func _sew(boxes: Array, sides: int) -> ArrayMesh:
	var tools: Dictionary = {}
	for b: Array in boxes:
		var p: Array = b[2]
		var name := String(p[0])
		if not tools.has(name):
			tools[name] = SurfaceTool.new()
			(tools[name] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			(tools[name] as SurfaceTool).set_color(Color.BLACK)      # white: an edge, where the finish goes first
		var xf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(float(p[3]))), (b[1] as Vector3) + Guns.vec(p[2]))
		var size := Guns.vec(p[1])
		match String(p[4]) if p.size() > 4 else "box":
			"tube": _tube(tools[name], size, xf, sides)
			"ring": _ring(tools[name], size, xf, sides * 2)
			"rail": _rail(tools[name], size, xf)
			_: _box(tools[name], size, xf)
	var mesh := ArrayMesh.new()
	for name: String in tools:
		(tools[name] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(name))
	return mesh


## A box with its long edges cut off, so it catches the light like something machined.
static func _box(t: SurfaceTool, size: Vector3, xf: Transform3D) -> void:
	var h := size * 0.5
	var c := minf(minf(minf(size.x, size.y), size.z) * 0.22, 0.006)
	var ring := PackedVector2Array([Vector2(-h.x + c, -h.y), Vector2(h.x - c, -h.y), Vector2(h.x, -h.y + c), Vector2(h.x, h.y - c), Vector2(h.x - c, h.y), Vector2(-h.x + c, h.y), Vector2(-h.x, h.y - c), Vector2(-h.x, -h.y + c)])
	_prism(t, ring, h.z, xf, false)


static func _round(d: float, sides: int) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in sides:
		ring.append(Vector2.from_angle(TAU * i / sides - PI * 0.5) * d * 0.5)
	return ring


static func _tube(t: SurfaceTool, size: Vector3, xf: Transform3D, sides: int) -> void:
	_prism(t, _round(size.x, sides), size.z * 0.5, xf, true)


static func _prism(t: SurfaceTool, ring: PackedVector2Array, hz: float, xf: Transform3D, smooth: bool) -> void:
	var n := ring.size()
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var flat := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		var na := Vector3(a.x, a.y, 0).normalized() if smooth else flat
		var nb := Vector3(b.x, b.y, 0).normalized() if smooth else flat
		t.set_color(Color.WHITE if not smooth and absf(flat.x * flat.y) > 0.1 else Color.BLACK)
		_quad(t, xf, na, nb, Vector3(a.x, a.y, hz), Vector3(a.x, a.y, -hz), Vector3(b.x, b.y, -hz), Vector3(b.x, b.y, hz))
	t.set_color(Color.BLACK)
	for s: float in [1.0, -1.0]:
		t.set_normal(xf.basis * Vector3(0, 0, s))
		for i in range(1, n - 1):
			for k: int in ([0, i + 1, i] if s > 0.0 else [0, i, i + 1]):
				t.add_vertex(xf * Vector3(ring[k].x, ring[k].y, hz * s))


## A tube with a hole through it: size.x across, size.y the hole.
static func _ring(t: SurfaceTool, size: Vector3, xf: Transform3D, sides: int) -> void:
	var out := _round(size.x, sides)
	var in_ := _round(size.y, sides)
	var h := size.z * 0.5
	for i in sides:
		var j := (i + 1) % sides
		var a := Vector3(out[i].x, out[i].y, 0)
		var b := Vector3(out[j].x, out[j].y, 0)
		var c := Vector3(in_[i].x, in_[i].y, 0)
		var d := Vector3(in_[j].x, in_[j].y, 0)
		var z := Vector3(0, 0, h)
		_quad(t, xf, a.normalized(), b.normalized(), a + z, a - z, b - z, b + z)
		_quad(t, xf, -d.normalized(), -c.normalized(), d + z, d - z, c - z, c + z)
		_quad(t, xf, Vector3.BACK, Vector3.BACK, c + z, a + z, b + z, d + z)
		_quad(t, xf, Vector3.FORWARD, Vector3.FORWARD, d - z, b - z, a - z, c - z)


## The strip and its teeth.
static func _rail(t: SurfaceTool, size: Vector3, xf: Transform3D) -> void:
	_box(t, Vector3(size.x * 0.76, size.y * 0.55, size.z), xf * Transform3D(Basis(), Vector3(0, -size.y * 0.22, 0)))
	var n := maxi(floori(size.z / TOOTH), 1)
	for i in n:
		_box(t, Vector3(size.x, size.y * 0.6, TOOTH * 0.55), xf * Transform3D(Basis(), Vector3(0, size.y * 0.2, size.z * 0.5 - (i + 0.5) * size.z / n)))


static func _quad(t: SurfaceTool, xf: Transform3D, na: Vector3, nb: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := xf.basis * na
	var v := xf.basis * nb
	for x: Array in [[u, a], [v, c], [u, b], [u, a], [v, d], [v, c]]:
		t.set_normal(x[0])
		t.add_vertex(xf * (x[1] as Vector3))


static func material(name: String) -> Material:
	if _stuff.has(name):
		return _stuff[name]
	var c: Color = (STUFF[name][0] as Color).linear_to_srgb()
	if FINISH.has(name):
		var f := ShaderMaterial.new()
		f.shader = SURFACE
		f.set_shader_parameter("tint", c)
		f.set_shader_parameter("rough", float(STUFF[name][1]))
		f.set_shader_parameter("metal", float(STUFF[name][2]))
		f.set_shader_parameter("kind", int(FINISH[name]))
		_stuff[name] = f
		return f
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = float(STUFF[name][1])
	m.metallic = float(STUFF[name][2])
	m.metallic_specular = 0.4
	if name == "glow_dot":
		m.emission_enabled = true
		m.emission = Color(0.25, 0.9, 0.3)
		m.emission_energy_multiplier = 0.8
	_stuff[name] = m
	return m


## Height of the line the eye looks along over the top of the gun, m above the grip.
static func sight(id: String, kit: PackedByteArray = PackedByteArray()) -> float:
	var g := Guns.row(id, kit)
	if g.has("sight"):
		return float(g.sight.y)
	var top := 0.0
	for p: Array in g.parts:
		top = maxf(top, float(p[2][1]) + (float(p[1][1]) * 0.5 if float(p[3]) == 0.0 else 0.0))
	return top + 0.008
