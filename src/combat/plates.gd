extends RefCounted
## Armor plates: what one does to a bullet, and what the bullet does to it. Four places in a carrier; a set is eight bytes,
## for each place which plate (its `n`, 0 = none) and how much of it is left, 0 to 100. Numbers in data/gun_store.json.

const Targets := preload("res://src/combat/targets.gd")
const Ballistics := preload("res://src/combat/ballistics.gd")
const PATH := "res://data/gun_store.json"
enum { FRONT, BACK, LEFT, RIGHT }
const FACES := 4
const BYTES := 8
const SQUARE := 0.7                # how squarely something has to come from the front or the back to meet that plate

static var table: Dictionary = {}
static var by_n: Dictionary = {}   # n -> row, with its id in it


static func prepare() -> void:
	if table.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		for id: String in d.plates:
			d.plates[id].id = id
			by_n[int(d.plates[id].n)] = d.plates[id]
		table = d


static func none() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	return out


## The ids of four plates as new, "" for an empty pocket.
static func of(ids: Array) -> PackedByteArray:
	prepare()
	var out := none()
	for i in mini(ids.size(), FACES):
		if ids[i] != "":
			out[i * 2] = int(table.plates[ids[i]].n)
			out[i * 2 + 1] = 100
	return out


## Any bytes in, a set out.
static func clean(b: PackedByteArray) -> PackedByteArray:
	prepare()
	b = b.duplicate()
	b.resize(BYTES)
	for i in FACES:
		if not by_n.has(int(b[i * 2])) or b[i * 2 + 1] == 0:
			b[i * 2] = 0
			b[i * 2 + 1] = 0
		b[i * 2 + 1] = mini(b[i * 2 + 1], 100)
	return b


static func is_empty(b: PackedByteArray) -> bool:
	return b.size() != BYTES or b[0] + b[2] + b[4] + b[6] == 0


static func small(face: int) -> float:
	return float(table.small) if face >= LEFT else 1.0


static func weight(b: PackedByteArray) -> float:
	var kg := 0.0
	if b.size() == BYTES:
		for i in FACES:
			if b[i * 2] != 0:
				kg += float(by_n[int(b[i * 2])].kg) * small(i)
	return kg


## What it costs in that place, less what the shop gives for the one in there.
static func price(b: PackedByteArray, face: int, id: String) -> int:
	return roundi(float(table.plates[id].price) * small(face)) - worth(b, face)


static func worth(b: PackedByteArray, face: int) -> int:
	if b.size() != BYTES or b[face * 2] == 0:
		return 0
	return floori(float(by_n[int(b[face * 2])].price) * small(face) * float(table.back) * b[face * 2 + 1] / 100.0)


## The pocket something flying that way through this zone goes into, -1 = past all of them. way: in the body's own space, which
## faces z-. The big ones cover the chest, the small ones the ribs from the chest down to the belly.
static func face(zone: int, way: Vector3) -> int:
	var flat := Vector2(way.x, way.z).normalized()
	if absf(flat.y) >= SQUARE:
		return (FRONT if flat.y > 0.0 else BACK) if zone == Targets.Zone.CHEST else -1
	if flat == Vector2.ZERO or not zone in [Targets.Zone.CHEST, Targets.Zone.BELLY]:
		return -1
	return LEFT if flat.x > 0.0 else RIGHT


## A bullet of that energy (J) and area (cm2) meets this plate with `have` percent left: [share of its energy behind it, share of its
## harm that comes through, percent left of the plate].
static func meet(p: Dictionary, have: float, energy: float, area: float, size: float = 1.0) -> Array:
	var dense := energy / maxf(area, 0.05)
	var holds := float(p.holds) * (1.0 - float(p.frail) * (1.0 - have / 100.0))
	var took := 100.0 / (float(p.takes) * size)
	if dense <= holds:
		return [0.0, float(p.blunt), maxf(have - energy * took, 0.0)]
	var left := 1.0 - holds / dense * 0.75
	return [left, sqrt(left), maxf(have - (energy * (1.0 - left) + holds * area * 0.5) * took, 0.0)]
