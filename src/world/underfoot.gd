extends RefCounted
## What a tire (or a shoe) stands on at one point: which row of data/surfaces.json, how rough it is there, and the
## puddles and potholes. Puddles and potholes are the same formulas on the same world coordinates as in
## src/render/road.gdshader, so a wheel drops into the hole you see and splashes in the water you see.

const Surfaces := preload("res://src/world/surfaces.gd")
const HOLE_CELL := 3.2             # m: at most one pothole in each square of this size
const HOLE_DEEP := 0.045
const POOL_DEEP := 0.014
const WRAP := 256.0                # lattice points before the noise repeats: keeps 32-bit shaders exact
## `faces` of data/materials.json -> surface. Asphalt and bare ground ask the 2 m grid of the cell.
const FACES := ["concrete", "", "dirt", "planks", "concrete", "planks", "concrete", "concrete", "concrete"]

static var offset := Vector2.ZERO  # world position of local zero (Origin keeps it)
static var wetness := 0.45         # 0 dry .. 1 soaked. These three come from src/world/weather.gd
static var pools := 0.8            # 0 none .. 1 every puddle full
static var snow_line := 800.0      # m above the sea: snow from there on up
static var slick: Dictionary = {}  # half-meter square of the world -> [share of the grip left, height m, m/s one falls from]: src/world/liquids.gd
static var _of: Dictionary = {}    # collider -> its one surface, or [kinds, place of the solid shape, grid]
static var _names: PackedStringArray = []
static var _fine: FastNoiseLite


static func name_of(row: int) -> String:
	if _names.is_empty():
		for r: Dictionary in Surfaces.rows():
			_names.append(String(r.id))
	return _names[row]


## `p`: the point in local coordinates; shape and face as the ray gave them.
static func surface(col: Object, shape: int, face: int, p: Vector3) -> String:
	if col == null:
		return "tarmac"
	if p.y > snow_line and not (col is RigidBody3D):
		return "snow_packed" if _lies(col, shape, face, p).begins_with("tarmac") else "snow"
	return _lies(col, shape, face, p)


static func _lies(col: Object, shape: int, face: int, p: Vector3) -> String:
	var id := col.get_instance_id()
	var known: Variant = _of.get(id)
	if known == null:
		known = _look(col)
		_of[id] = known
	if known is String:
		return known
	var a: Array = known
	if shape == int(a[1]):
		var kinds: PackedByteArray = a[0]
		var s: String = FACES[kinds[face]] if face >= 0 and face < kinds.size() else "concrete"
		if s != "":
			return s
	var grid: PackedByteArray = a[2]
	if grid.is_empty():
		return "tarmac"
	return name_of(grid[int(fposmod(p.z + offset.y, 128.0) * 0.5) * 64 + int(fposmod(p.x + offset.x, 128.0) * 0.5)])


static func _look(col: Object) -> Variant:
	if _of.size() > 400:
		_of.clear()
	if col.has_meta(&"surface"):
		return String(col.get_meta(&"surface"))
	if col.has_meta(&"grid"):
		return [col.get_meta(&"kinds", PackedByteArray()), col.get_meta(&"solid", -1), col.get_meta(&"grid")]
	return "concrete" if col is StaticBody3D else "tarmac"


## What a puddle of oil leaves of a tire's grip. p: local.
static func grease(p: Vector3) -> float:
	var s: Array = slick.get(Vector2i(floori((p.x + offset.x) * 2.0), floori((p.z + offset.y) * 2.0)), [])
	return float(s[0]) if not s.is_empty() and absf(float(s[1]) - p.y) < 0.4 else 1.0


## Ground a body can lie and slide on, as against something it hits.
static func is_ground(col: Object) -> bool:
	return col.has_meta(&"surface") or col.has_meta(&"grid")


## The centimeter-high lumps no mesh carries, m for a surface whose `rough` is 1.
static func fine() -> FastNoiseLite:
	if _fine == null:
		_fine = FastNoiseLite.new()
		_fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
		_fine.frequency = 0.9
		_fine.fractal_octaves = 2
	return _fine


## 0 smooth .. 1 falling apart: `age` in the shader.
static func age(s: String) -> float:
	match s:
		"tarmac_washed": return 0.6
		"tarmac_broken": return 1.0
	return 0.0


## m the road is lower here than the mesh says.
static func hole(x: float, z: float, worn: float) -> float:
	if worn < 0.55:
		return 0.0
	x += offset.x
	z += offset.y
	var cx := fposmod(floorf(x / HOLE_CELL), WRAP)
	var cz := fposmod(floorf(z / HOLE_CELL), WRAP)
	if _hash(cx + 21.0, cz + 21.0) > worn * 0.16:
		return 0.0
	var dx := fposmod(x / HOLE_CELL, 1.0) - 0.5 - (_hash(cx + 1.0, cz + 1.0) - 0.5) * 0.4
	var dz := fposmod(z / HOLE_CELL, 1.0) - 0.5 - (_hash(cx + 2.0, cz + 2.0) - 0.5) * 0.4
	return (1.0 - smoothstep(0.08, 0.17, sqrt(dx * dx + dz * dz) + (noise(x * 5.0, z * 5.0) - 0.5) * 0.07)) * HOLE_DEEP


## m of standing water on a road here.
static func pool(x: float, z: float) -> float:
	var full := smoothstep(0.0, 0.3, pools) * (1.0 - 0.21484375 * (1.0 - pools))
	if full <= 0.0:
		return 0.0
	var edge := 0.82 - 0.2 * pools
	var u := x + offset.x
	var v := z + offset.y
	return smoothstep(edge, edge + 0.14, noise(u * 0.31 + 31.0, v * 0.31 + 31.0) + (noise(u * 1.3 + 7.0, v * 1.3 + 7.0) - 0.5) * 0.34 + (noise(u * 5.1, v * 5.1) - 0.5) * 0.10) * full * POOL_DEEP


## wnoise in src/render/noise.gdshaderinc.
static func noise(x: float, z: float) -> float:
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var x0 := fposmod(ix, WRAP)
	var x1 := fposmod(ix + 1.0, WRAP)
	var z0 := fposmod(iz, WRAP)
	var z1 := fposmod(iz + 1.0, WRAP)
	return lerpf(lerpf(_hash(x0, z0), _hash(x1, z0), fx), lerpf(_hash(x0, z1), _hash(x1, z1), fx), fz)


static func _hash(x: float, y: float) -> float:
	var a := fposmod(x * 0.1031, 1.0)
	var b := fposmod(y * 0.1031, 1.0)
	var c := a
	var d := a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33)
	return fposmod((a + b + d * 2.0) * (c + d), 1.0)
