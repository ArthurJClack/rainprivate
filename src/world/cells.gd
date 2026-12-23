extends RefCounted
## The world grid. A cell is 128 m square, a tile is 4 x 4 cells (512 m). Cell (0, 0) starts at the world origin.
## A cell id packs both coordinates into 32 bits; tiles use the same packing with tile coordinates.

const SIZE := 128.0
const PER_TILE := 4
const TILE := SIZE * PER_TILE
const BIAS := 32768


static func pack(x: int, z: int) -> int:
	return ((x + BIAS) << 16) | (z + BIAS)


static func unpack(cell: int) -> Vector2i:
	return Vector2i((cell >> 16) - BIAS, (cell & 0xFFFF) - BIAS)


## World coordinates come in as separate floats because those are 64-bit in GDScript and a Vector3's are not.
static func at(x: float, z: float) -> int:
	return pack(floori(x / SIZE), floori(z / SIZE))


static func tile_at(x: float, z: float) -> int:
	return pack(floori(x / TILE), floori(z / TILE))


static func tile_of(cell: int) -> int:
	var c := unpack(cell)
	return pack(floori(float(c.x) / PER_TILE), floori(float(c.y) / PER_TILE))


## Distance from a point to the nearest edge of a square, 0 inside it.
static func distance(coord: Vector2i, size: float, x: float, z: float) -> float:
	var dx := maxf(maxf(coord.x * size - x, x - (coord.x + 1) * size), 0.0)
	var dz := maxf(maxf(coord.y * size - z, z - (coord.y + 1) * size), 0.0)
	return sqrt(dx * dx + dz * dz)
