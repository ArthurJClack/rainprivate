extends "res://src/world/cell_source.gd"
## Gray-box city blocks from a hash of the cell, to exercise streaming before there is a real map: ground, a road along
## each cell's south edge, box buildings. Full cells have colliders and window bands, low ones only the boxes, far tiles one mesh.

const Cells := preload("res://src/world/cells.gd")
const Rng := preload("res://src/core/rng.gd")
const ROAD_W := 12.0
const LOTS := 3

var world_seed := 1
var _mat := StandardMaterial3D.new()


func _init(p_seed: int = 1) -> void:
	world_seed = p_seed
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.85


## The boxes standing in one cell: [center, size, color] each. The same for every detail level, so nothing pops.
func boxes(cell: Vector2i) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(world_seed, "%d,%d" % [cell.x, cell.y])
	var out: Array = []
	var span := (Cells.SIZE - ROAD_W) / LOTS
	for i in LOTS:
		for j in LOTS:
			var roll := r.randf()
			var size := Vector3(r.randf_range(14.0, 30.0), r.randf_range(5.0, 12.0) if roll < 0.75 else r.randf_range(18.0, 60.0), r.randf_range(14.0, 30.0))
			var tint := Color.from_hsv(r.randf_range(0.03, 0.12) if r.randf() < 0.4 else r.randf_range(0.52, 0.6), r.randf_range(0.04, 0.22), r.randf_range(0.28, 0.55))
			if r.randf() < 0.15:
				continue
			out.append([Vector3((i + 0.5) * span, size.y * 0.5, ROAD_W + (j + 0.5) * span), size, tint])
	return out


func build(coord: Vector2i, detail: int) -> Variant:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := Cells.SIZE if detail != FAR else Cells.TILE
	_quad(st, Vector3.ZERO, size, size, Color(0.17, 0.19, 0.16))
	var shapes: Array = []
	if detail == FAR:
		for x in Cells.PER_TILE:
			for z in Cells.PER_TILE:
				for b: Array in boxes(coord * Cells.PER_TILE + Vector2i(x, z)):
					_box(st, (b[0] as Vector3) + Vector3(x, 0.0, z) * Cells.SIZE, b[1], b[2], false)
	else:
		_quad(st, Vector3(0.0, 0.03, 0.0), Cells.SIZE, ROAD_W, Color(0.09, 0.095, 0.1))
		for b: Array in boxes(coord):
			_box(st, b[0], b[1], b[2], detail == FULL)
			if detail == FULL:
				var s := BoxShape3D.new()
				s.size = b[1]
				shapes.append([b[0], s])
		if detail == FULL:
			for k in 8:
				_box(st, Vector3((k + 0.5) * Cells.SIZE / 8.0, 0.05, ROAD_W * 0.5), Vector3(4.0, 0.02, 0.2), Color(0.6, 0.56, 0.35), false)
			var ground := BoxShape3D.new()
			ground.size = Vector3(Cells.SIZE, 1.0, Cells.SIZE)
			shapes.append([Vector3(Cells.SIZE * 0.5, -0.5, Cells.SIZE * 0.5), ground])
	st.set_material(_mat)
	return {"mesh": st.commit(), "shapes": shapes}


func place(built: Variant, detail: int) -> Node3D:
	var d: Dictionary = built
	var mi := MeshInstance3D.new()
	mi.mesh = d.mesh
	if detail != FULL:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi
	var body := StaticBody3D.new()
	for s: Array in d.shapes:
		var cs := CollisionShape3D.new()
		cs.shape = s[1]
		cs.position = s[0]
		body.add_child(cs)
	mi.add_child(body)
	return mi


static func _quad(st: SurfaceTool, at: Vector3, w: float, d: float, c: Color) -> void:
	st.set_color(c)
	st.set_normal(Vector3.UP)
	for p: Vector2 in [Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, 0), Vector2(w, d), Vector2(0, d)]:
		st.add_vertex(at + Vector3(p.x, 0.0, p.y))


## Four walls and a roof. `bands` adds dark window strips a storey apart, set just off the wall.
static func _box(st: SurfaceTool, center: Vector3, size: Vector3, c: Color, bands: bool) -> void:
	var h := size * 0.5
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP]:
		var u := Vector3.UP if n.y == 0.0 else Vector3.FORWARD
		var r := u.cross(n)
		var half_w := absf(r.dot(h))
		var half_h := absf(u.dot(h))
		var mid := center + n * absf(n.dot(h))
		_face(st, mid, n, r * half_w, u * half_h, c if n.y == 0.0 else c.darkened(0.35))
		if bands and n.y == 0.0:
			var y := 1.6
			while y < size.y - 1.0:
				_face(st, mid + n * 0.04 + u * (y - half_h), n, r * (half_w - 0.8), u * 0.55, Color(0.07, 0.09, 0.11))
				y += 3.2


static func _face(st: SurfaceTool, mid: Vector3, n: Vector3, r: Vector3, u: Vector3, c: Color) -> void:
	st.set_color(c)
	st.set_normal(n)
	for v: Vector3 in [mid - r + u, mid + r + u, mid + r - u, mid - r + u, mid + r - u, mid - r - u]:
		st.add_vertex(v)
