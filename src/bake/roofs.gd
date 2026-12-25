extends RefCounted
## What a roof is made of, how old it is and what stands on it. Every choice comes from the lot's seed, with dice of its own, so
## nothing else about the building changes. The look is src/render/roof.gdshader, the things are rows of data/rooftops.json that
## src/view/rooftops_view.gd draws; here they only get something to bump into. docs/systems/roofs.md

const TABLE := "res://data/rooftops.json"
const KINDS := ["gravel", "felt", "membrane", "rubber", "shingle", "metal"]      # the order in roof.gdshader
const BAY := 15.0                  # m of width one drain takes care of
const DRAINS_FROM := 7.5           # m half as deep as that: smaller ones run off at the back
const FOOD := ["cafe", "bar", "hotel"]

static var table: Dictionary = {}


static func prepare() -> void:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


static func dice(p: Dictionary, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(p.seed) * 31 + salt
	return r


## {kind, age 0 .. 1} for a lot. Which kinds suit a style: `roofs` in data/building_styles.json.
static func of(p: Dictionary, style: Dictionary) -> Dictionary:
	var r := dice(p, 5501)
	var fits: Array = style.roofs
	return {"kind": KINDS.find(String(fits[r.randi() % fits.size()])), "age": clampf(r.randfn(0.52, 0.24), 0.0, 1.0), "tint": r.randf()}


static func drains(w: float, half: float) -> int:
	return clampi(ceili(w * 2.0 / BAY), 1, 15) if half >= DRAINS_FROM else 0


static func info(roof: Dictionary, seed_v: float) -> Vector2:
	return Vector2(float(roof.kind) + 0.9 * float(roof.age), seed_v)


## Everything small on a flat roof. b: src/bake/buildings.gd, writing to the right cell; at: the middle of the roof, in the cell.
## spots: [[where, how wide], ...] what stands there already.
static func dress(b: RefCounted, p: Dictionary, at: Vector3, n: Vector3, w: float, half: float, spots: Array) -> void:
	prepare()
	var r := dice(p, 7703)
	var place := func(size: float, rim: float) -> Vector3:
		for tries in 8:
			var q := Vector3(r.randf_range(-1, 1) * maxf(w - size - rim, 0.0), 0, r.randf_range(-1, 1) * maxf(half - size - rim, 0.0))
			if spots.all(func(s: Array) -> bool: return q.distance_to(s[0]) > size + float(s[1]) + 0.3):
				spots.append([q, size])
				return q
		return Vector3.INF
	var area := w * half * 4.0
	for row: Array in table._on:       # [thing, uses, one per so many m2, at most, chance]
		if not (row[1] as Array).is_empty() and not p.use in row[1] or r.randf() > float(row[4]):
			continue
		var thing: Dictionary = table[row[0]]
		for k in clampi(roundi(area / float(row[2])), 1, int(row[3])):
			var q: Vector3 = place.call(float(thing.room), 0.7)
			if q != Vector3.INF:
				put(b, String(row[0]), at, n, q, r.randi() % 4 if thing.has("any_way") else 0)


## turned: quarters.
static func put(b: RefCounted, what: String, at: Vector3, n: Vector3, q: Vector3, turned: int = 0) -> void:
	prepare()
	var turn := Basis(Vector3.UP.cross(n), Vector3.UP, n)
	var here := Transform3D(turn * Basis(Vector3.UP, turned * PI * 0.5), at + turn * q)
	var o: Vector3 = here.origin + (b._o as Vector3)
	(b.src.places.get_or_add("roofs", []) as Array).append([what, snappedf(o.x, 0.01), snappedf(o.y, 0.01), snappedf(o.z, 0.01), snappedf(atan2(here.basis.z.x, here.basis.z.z), 0.001)])
	for box: Array in (table[what] as Dictionary).get("blocks", []):
		b._m.block(Vector3(box[0][0], box[0][1], box[0][2]), here.translated_local(Vector3(box[1][0], box[1][1], box[1][2])))
