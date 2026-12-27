extends RefCounted
## Ground meshes, colliders and surface patches out of a GroundGrid. Four levels: 4 m (full cells), 8 m (low cells),
## 16 m and 32 m (far tiles, near and beyond FAR_SPLIT). Neighbors on the same level share their edge samples exactly;
## between levels a skirt hangs down from every edge and hides the crack.

const Cells := preload("res://src/world/cells.gd")
const Grid := preload("res://src/bake/ground_grid.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const LODS := [1, 2, 4, 8]         # in grid steps
const SKIRT := [0.6, 1.5, 4.0, 8.0]


## Mesh arrays for the square that starts at grid sample (i0, j0), `quads` steps wide, relative to its corner.
## Empty if the whole square lies deep under the sea.
static func mesh(g: Grid, i0: int, j0: int, steps: int, lod: int, skirt: bool = true) -> Array:
	var by: int = LODS[lod]
	var n := steps / by
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var top := -INF
	for j in n + 1:
		for i in n + 1:
			var gi := i0 + i * by
			var gj := j0 + j * by
			var y := g.h[gj * g.nx + gi]
			top = maxf(top, y)
			verts.append(Vector3(i * by * Grid.STEP, y, j * by * Grid.STEP))
			norms.append(g.normal(gi, gj))
			cols.append(_color(g, gi, gj))
			var made := _made_of(g, gi, gj)
			uv.append(Vector2(made.x, made.y))
			uv2.append(Vector2(made.z, made.w))
	if top < -6.0:
		return []
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	if skirt:
		var ring := PackedInt32Array()
		for i in n: ring.append(i)
		for j in n: ring.append(j * (n + 1) + n)
		for i in n: ring.append(n * (n + 1) + n - i)
		for j in n: ring.append((n - j) * (n + 1))
		var base := verts.size()
		for k in ring:
			verts.append(verts[k] + Vector3.DOWN * float(SKIRT[lod]))
			norms.append(norms[k])
			cols.append(cols[k])
			uv.append(uv[k])
			uv2.append(uv2[k])
		for k in ring.size():
			var k2 := (k + 1) % ring.size()
			idx.append_array([ring[k], base + k, ring[k2], ring[k2], base + k, base + k2])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = uv2
	out[Mesh.ARRAY_INDEX] = idx
	return out


## The average color of the surface samples that touch a grid sample. Alpha: 1 for grass, 0.6 for forest floor, STONY for gravel.
## Road surfaces count as the dirt beside them: the road mesh covers the rest.
static func _color(g: Grid, gi: int, gj: int) -> Color:
	var sum := Color(0, 0, 0, 0)
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var si := clampi(gi * 2 + d.x, 0, g.sx - 1)
		var sj := clampi(gj * 2 + d.y, 0, g.sz - 1)
		var c: Array = _tints()[g.surf[sj * g.sx + si]]
		sum += Color(c[0].r, c[0].g, c[0].b, c[1])
	return Color(sum.r * 0.25, sum.g * 0.25, sum.b * 0.25, sum.a * 0.25)


## How much grass, forest floor, sand and rock is at a grid sample; what's missing to 1 is mud and dirt.
static func _made_of(g: Grid, gi: int, gj: int) -> Vector4:
	var sum := Vector4.ZERO
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var k: int = _kind[g.surf[clampi(gj * 2 + d.y, 0, g.sz - 1) * g.sx + clampi(gi * 2 + d.x, 0, g.sx - 1)]]
		if k < 4:
			sum[k] += 0.25
	return sum


const STONY := 0.3                 # src/render/ground.gdshader knows it too
static var _tint: Array = []
static var _kind := PackedInt32Array()     # surface row -> 0 grass, 1 forest floor, 2 sand, 3 rock, 4 anything else


static func _tints() -> Array:
	return _tint


## Call before threads start asking for colors.
static func prepare() -> void:
	var out: Array = []
	for i in Surfaces.rows().size():
		var id := String(Surfaces.row(i).id)
		var c := Surfaces.color(i)
		if id.begins_with("tarmac") or id == "concrete":
			c = Color(0.29, 0.27, 0.22)
		elif id == "grass":
			c = Color(0.30, 0.33, 0.19)      # the meadow grass of a wet coast, not a lawn
		elif id == "sand":
			c = Color(0.52, 0.48, 0.41)      # gray Pacific beach sand
		out.append([c.srgb_to_linear(), 1.0 if id == "grass" else (0.6 if id == "forest_floor" else (STONY if id.begins_with("gravel") else 0.0))])
	_tint = out
	var kinds := PackedInt32Array()
	for i in Surfaces.rows().size():
		var k := ["grass", "forest_floor", "sand", "rock"].find(String(Surfaces.row(i).id))
		kinds.append(k if k >= 0 else 4)
	_kind = kinds


## The 33 x 33 collider of one cell. Heights are divided by the step because the shape is scaled up by it evenly.
static func collider(g: Grid, i0: int, j0: int) -> PackedFloat32Array:
	var n := int(Cells.SIZE / Grid.STEP) + 1
	var data := PackedFloat32Array()
	data.resize(n * n)
	for j in n:
		for i in n:
			data[j * n + i] = g.h[(j0 + j) * g.nx + i0 + i] / Grid.STEP
	return data


## 64 x 64 surface rows of one cell.
static func surfaces(g: Grid, cx: int, cz: int) -> PackedByteArray:
	var n := int(Cells.SIZE / Grid.SURF)
	var out := PackedByteArray()
	var i0 := int((cx * Cells.SIZE - g.x0) / Grid.SURF)
	var j0 := int((cz * Cells.SIZE - g.z0) / Grid.SURF)
	for j in n:
		out.append_array(g.surf.slice((j0 + j) * g.sx + i0, (j0 + j) * g.sx + i0 + n))
	return out
