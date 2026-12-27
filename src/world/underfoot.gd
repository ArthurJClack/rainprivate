extends RefCounted
## What a tire (or a shoe) stands on at one point: which row of data/surfaces.json, how rough it is there, and the
## puddles and the shape of a worn road. Puddles, potholes, patches and manhole covers are the same formulas on the same world
## coordinates as in src/render/road.gdshader, so a wheel drops into the hole you see and splashes in the water you see.

const Surfaces := preload("res://src/world/surfaces.gd")
const HOLE_CELL := 3.2             # m: at most one pothole in each square of this size
const HOLE_DEEP := 0.055
const SWELL := 6.4                 # m between the points the long waves run through (every size here is a multiple of HOLE_CELL)
const SWELL_HIGH := 0.052          # m from the lowest to the highest a wave can be
const PATCH_CELL := 12.8           # m: at most one repair in each
const COVER_CELL := 16.0           # m: at most one manhole cover in each
const COVER_R := 0.36
const COVER_LOW := 0.016           # m a cover lies under the road
const SLAB := 4.8                  # m from joint to joint of a street poured in concrete; those streets run along x
const SLAB_TILT := 0.011           # m one end of a slab can stand over its middle
const RUMBLE := 0.305              # m from groove to groove of a rumble strip, milled across the shoulder of a freeway
const RUMBLE_DEEP := 0.013
const BLOCK := 96.0                # m over which a street goes from good to bad
const EDGE := 0.09                 # m a patch or a cover takes to go up or down
const POOL_DEEP := 0.014
const WRAP := 256.0                # lattice points before the noise repeats: keeps 32-bit shaders exact
## `faces` of data/materials.json -> surface. Asphalt and bare ground ask the 2 m grid of the cell.
const FACES := ["concrete", "", "dirt", "planks", "concrete", "planks", "concrete", "concrete", "concrete", "tarmac_rumble"]

const WILD := ["grass", "forest_floor", "sand", "mud", "rock", "leaves"]      # never what asphalt is made of

static var offset := Vector2.ZERO  # world position of local zero (Origin keeps it)
static var wetness := 0.45         # 0 dry .. 1 soaked. These three come from src/world/weather.gd
static var pools := 0.8            # 0 none .. 1 every puddle full
static var snow_line := 800.0      # m above the sea: snow from there on up
static var slick: Dictionary = {}  # half-meter square of the world -> [share of the grip left, height m, m/s one falls from]: src/world/liquids.gd
static var _of: Dictionary = {}    # collider -> its one surface, or [kinds, place of the solid shape, grid]
static var _names: PackedStringArray = []
static var _fine: FastNoiseLite
static var _tiles: Dictionary = {} # HOLE_CELL square of the world -> [4 corners of the wave, hash of its hole, how bad the road is, patch, cover]: _tile()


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
	var paved := false
	if shape == int(a[1]):
		var kinds: PackedByteArray = a[0]
		var s: String = FACES[kinds[face]] if face >= 0 and face < kinds.size() else "concrete"
		if s != "":
			return s
		paved = true
	var grid: PackedByteArray = a[2]
	if grid.is_empty():
		return "tarmac"
	var on := name_of(grid[int(fposmod(p.z + offset.y, 128.0) * 0.5) * 64 + int(fposmod(p.x + offset.x, 128.0) * 0.5)])
	return "tarmac" if paved and on in WILD else on      # a ramp in the air: the grid means the ground under it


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


## 0 smooth .. 1 falling apart: `age` in the shader. Plain "tarmac" (freeways) is flat.
static func age(s: String) -> float:
	match s:
		"tarmac_bumpy", "tarmac_slabs": return 0.3
		"tarmac_rumble": return 0.1
		"tarmac_washed": return 0.6
		"tarmac_broken": return 1.0
	return 0.0


## m the road stands above its mesh here (below: negative). p in local coordinates, s = its surface. Never jumps.
static func relief(x: float, z: float, s: String) -> float:
	var worn := age(s)
	if worn <= 0.0:
		return 0.0
	x += offset.x
	z += offset.y
	if s == "tarmac_rumble":           # freeways run along x or z: either way the sum counts the meters
		return -RUMBLE_DEEP * (0.5 - 0.5 * cos((x + z) * TAU / RUMBLE))
	var key := Vector2i(floori(x / HOLE_CELL), floori(z / HOLE_CELL))
	var known: Variant = _tiles.get(key)
	if known == null:
		known = _tile(key)
	var t: PackedFloat64Array = known
	# The long waves.
	var fx := fposmod(x / SWELL, 1.0)
	var fz := fposmod(z / SWELL, 1.0)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var h := (lerpf(lerpf(t[0], t[1], fx), lerpf(t[2], t[3], fx), fz) - 0.5) * SWELL_HIGH * (0.6 + 0.6 * worn)
	if t[14] > 0.0:                    # a patch: cx, cz, half wide, half long, height
		var e := minf(t[8] - absf(x - t[6]), t[9] - absf(z - t[7]))
		if e > 0.0:
			h += t[10] * smoothstep(0.0, EDGE, e)
	if t[11] > 0.0 and worn < 0.9:
		var r := sqrt((x - t[12]) * (x - t[12]) + (z - t[13]) * (z - t[13]))
		h -= COVER_LOW * (1.0 - smoothstep(COVER_R - 0.02, COVER_R - 0.02 + EDGE, r))
	if s == "tarmac_slabs":
		return h + _slab(x)            # concrete breaks at its joints, not in the middle
	if t[4] < hole_chance(worn, t[5]):
		h -= _hole(x, z)
	return h


## Slabs rock: water gets in at a joint, washes out what lies under it, and one end sinks. What a car says about it is ka-thunk.
static func _slab(x: float) -> float:
	var i := floorf(x / SLAB)
	var f := x - i * SLAB
	var e := minf(f, SLAB - f)
	var tilt := (_hash(fposmod(i, WRAP) + 81.0, 81.0) - 0.35) * 1.54 * SLAB_TILT
	return (f / SLAB - 0.5) * 2.0 * tilt * smoothstep(0.0, 0.07, e) - 0.006 * (1.0 - smoothstep(0.0, 0.035, e))


## The share of HOLE_CELL squares with a pothole. bad: 0 .. 1, this block.
static func hole_chance(worn: float, bad: float) -> float:
	return worn * worn * 0.16 + bad * bad * 0.10


## 0 good .. 1 bad: how a block is kept up. In world coordinates.
static func bad_at(x: float, z: float) -> float:
	return smoothstep(0.3, 0.8, noise(x / BLOCK + 5.0, z / BLOCK + 5.0))


## Everything about one square that doesn't change within it.
static func _tile(k: Vector2i) -> PackedFloat64Array:
	if _tiles.size() > 6000:
		_tiles.clear()
	var t := PackedFloat64Array()
	t.resize(15)
	var sx := floori(k.x / 2.0)
	var sz := floori(k.y / 2.0)
	for i in 4:
		t[i] = _hash(_wrap(sx + (i & 1)) + 51.0, _wrap(sz + (i >> 1)) + 51.0)
	t[4] = _hash(_wrap(k.x) + 21.0, _wrap(k.y) + 21.0)
	t[5] = bad_at((k.x + 0.5) * HOLE_CELL, (k.y + 0.5) * HOLE_CELL)
	var px := floori(k.x / 4.0)
	var pz := floori(k.y / 4.0)
	var hx := _wrap(px)
	var hz := _wrap(pz)
	if _hash(hx + 61.0, hz + 61.0) < 0.22 + 0.5 * bad_at((px + 0.5) * PATCH_CELL, (pz + 0.5) * PATCH_CELL):
		var long := 0.9 + 4.2 * _hash(hx + 62.0, hz + 62.0)
		var wide := 0.45 + 0.9 * _hash(hx + 63.0, hz + 63.0)
		var turned := _hash(hx + 64.0, hz + 64.0) < 0.5
		t[8] = long if turned else wide
		t[9] = wide if turned else long
		t[6] = px * PATCH_CELL + lerpf(t[8], PATCH_CELL - t[8], _hash(hx + 65.0, hz + 65.0))
		t[7] = pz * PATCH_CELL + lerpf(t[9], PATCH_CELL - t[9], _hash(hx + 66.0, hz + 66.0))
		t[14] = 1.0
		t[10] = lerpf(-0.024, 0.012, _hash(hx + 67.0, hz + 67.0))
	var cx := floori(k.x / 5.0)
	var cz := floori(k.y / 5.0)
	hx = _wrap(cx)
	hz = _wrap(cz)
	if _hash(hx + 71.0, hz + 71.0) < 0.4:
		t[11] = 1.0
		t[12] = (cx + 0.1 + 0.8 * _hash(hx + 72.0, hz + 72.0)) * COVER_CELL
		t[13] = (cz + 0.1 + 0.8 * _hash(hx + 73.0, hz + 73.0)) * COVER_CELL
	_tiles[k] = t
	return t


static func _wrap(i: int) -> float:
	return float(posmod(i, int(WRAP)))


## m a pothole is deep here, if its square has one. World coordinates.
static func _hole(x: float, z: float) -> float:
	var cx := fposmod(floorf(x / HOLE_CELL), WRAP)
	var cz := fposmod(floorf(z / HOLE_CELL), WRAP)
	var dx := fposmod(x / HOLE_CELL, 1.0) - 0.5 - (_hash(cx + 1.0, cz + 1.0) - 0.5) * 0.4
	var dz := fposmod(z / HOLE_CELL, 1.0) - 0.5 - (_hash(cx + 2.0, cz + 2.0) - 0.5) * 0.4
	var r := sqrt(dx * dx + dz * dz)
	if r > 0.21:
		return 0.0
	return (1.0 - smoothstep(0.08, 0.17, r + (noise(x * 5.0, z * 5.0) - 0.5) * 0.07)) * HOLE_DEEP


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
