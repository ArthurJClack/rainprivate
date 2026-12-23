extends RefCounted
## Guns on screen, built from the boxes in data/guns.json: the grip at the origin, the muzzle toward -z. Real models take
## over through docs/systems/assets.md; the places for hands, muzzle and sights stay in the data.

const Guns := preload("res://src/combat/guns.gd")
## linear color, roughness
const STUFF := {"steel": [Color(0.016, 0.017, 0.019), 0.55], "polymer": [Color(0.009, 0.009, 0.010), 0.8], "wood": [Color(0.055, 0.026, 0.013), 0.6], "glass": [Color(0.05, 0.02, 0.06), 0.08], "red": [Color(0.24, 0.025, 0.015), 0.5]}

static var _made: Dictionary = {}
static var _stuff: Dictionary = {}


static func of(id: String) -> ArrayMesh:
	if _made.has(id):
		return _made[id]
	var tools: Dictionary = {}
	for p: Array in Guns.row(id).parts:
		var name := String(p[0])
		if not tools.has(name):
			tools[name] = SurfaceTool.new()
			(tools[name] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		_box(tools[name], Guns.vec(p[1]), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(float(p[3]))), Guns.vec(p[2])))
	var m := ArrayMesh.new()
	for name: String in tools:
		(tools[name] as SurfaceTool).commit(m)
		m.surface_set_material(m.get_surface_count() - 1, _material(name))
	_made[id] = m
	return m


## A box with its long edges cut off, so it catches the light like something machined.
static func _box(t: SurfaceTool, size: Vector3, xf: Transform3D) -> void:
	var h := size * 0.5
	var c := minf(minf(size.x, size.y), size.z) * 0.22
	var ring := PackedVector2Array([Vector2(-h.x + c, -h.y), Vector2(h.x - c, -h.y), Vector2(h.x, -h.y + c), Vector2(h.x, h.y - c), Vector2(h.x - c, h.y), Vector2(-h.x + c, h.y), Vector2(-h.x, h.y - c), Vector2(-h.x, -h.y + c)])
	for i in 8:
		var a := ring[i]
		var b := ring[(i + 1) % 8]
		var n := xf.basis * Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		_quad(t, xf, n, Vector3(a.x, a.y, h.z), Vector3(a.x, a.y, -h.z), Vector3(b.x, b.y, -h.z), Vector3(b.x, b.y, h.z))
	for s: float in [1.0, -1.0]:
		t.set_normal(xf.basis * Vector3(0, 0, s))
		for i in range(1, 7):
			for k: int in ([0, i + 1, i] if s > 0.0 else [0, i, i + 1]):
				t.add_vertex(xf * Vector3(ring[k].x, ring[k].y, h.z * s))


static func _quad(t: SurfaceTool, xf: Transform3D, n: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	t.set_normal(n)
	for v: Vector3 in [a, c, b, a, d, c]:
		t.add_vertex(xf * v)


static func _material(name: String) -> StandardMaterial3D:
	if not _stuff.has(name):
		var m := StandardMaterial3D.new()
		m.albedo_color = (STUFF[name][0] as Color).linear_to_srgb()
		m.roughness = float(STUFF[name][1])
		m.metallic = 0.25 if name == "steel" else 0.0
		m.metallic_specular = 0.25
		_stuff[name] = m
	return _stuff[name]


## Height of the line the eye looks along over the top of the gun, m above the grip.
static func sight(id: String) -> float:
	var top := 0.0
	for p: Array in Guns.row(id).parts:
		top = maxf(top, float(p[2][1]) + (float(p[1][1]) * 0.5 if float(p[3]) == 0.0 else 0.0))
	return top + 0.008
