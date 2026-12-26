extends RefCounted
## Buildings, trees, creeks and ponds into the cell mergers. Buildings are shells: walls with windows drawn by
## src/render/facade.gdshader, a roof, a door. Interiors and the proper building generator are 1.2 and 2.6.
## facade UV = (m along the wall, m up), UV2 = (style + 0.5 if it has windows, seed), COLOR = tint

const Merge := preload("res://src/bake/cell_merge.gd")
const Cells := preload("res://src/world/cells.gd")
const Rng := preload("res://src/core/rng.gd")
const Grid := preload("res://src/bake/ground_grid.gd")

const STYLE := {"siding": 0.0, "brick": 1.0, "concrete": 2.0, "metal": 3.0, "logs": 4.0, "shop": 5.0, "roof": 6.0}
## type -> [wall style, windows, roof pitch (0 = flat), palette]
const TYPES := {
	"house": ["siding", true, 0.55, "house"], "cabin": ["logs", true, 0.6, "cabin"], "brick": ["brick", true, 0.0, "brick"],
	"shopflat": ["brick", true, 0.0, "house"], "row": ["siding", true, 0.35, "house"], "trailer": ["siding", true, 0.0, "pale"],
	"barn": ["metal", false, 0.66, "barn"], "metal": ["metal", false, 0.3, "metal"], "concrete": ["concrete", true, 0.0, "pale"],
	"rich": ["concrete", true, 0.0, "pale"], "civic": ["concrete", true, 0.0, "pale"], "church": ["siding", true, 1.0, "pale"],
	"motel": ["siding", true, 0.0, "pale"], "arcade": ["brick", true, 0.0, "house"], "pad": ["concrete", false, 0.0, "pale"]}
const COLORS := {
	"house": ["d9cfb8", "a9b8b0", "b98a70", "8da3ae", "c7ac78", "a96a5e", "ddd7ca", "7f9583", "b9a29b"],
	"cabin": ["6b4f38", "7a5c42", "5b4a3a", "84694c"], "brick": ["9a5b47", "87503f", "a8735a", "7d6a5d"],
	"pale": ["cfc9bb", "bfbdb2", "d6d2c8", "b5b8b4"], "barn": ["8c4537", "857d6e", "73392e"], "metal": ["8d9695", "7b8a8c", "9b8f7e", "6f7f78"],
	"roof": ["5c5b5d", "685c54", "50585a", "73655a", "586660"]}

var grid: Grid
var _cells: Dictionary
var _trees: Array = []


func _init(g: Grid, cells: Dictionary) -> void:
	grid = g
	_cells = cells
	for k in KEYS.size():
		_trees.append(tree_of(k))


func _merger(x: float, z: float) -> Merge:
	var id := Cells.at(x, z)
	if not _cells.has(id):
		_cells[id] = Merge.new()
	return _cells[id]


func building(b: Dictionary, index: int) -> void:
	var t: Array = TYPES.get(String(b.type), TYPES.house)
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(index, "building")
	var x := float(b.x)
	var z := float(b.z)
	var m := _merger(x, z)
	var o := Vector3(floorf(x / Cells.SIZE) * Cells.SIZE, 0.0, floorf(z / Cells.SIZE) * Cells.SIZE)
	var half := Vector3(float(b.w) * 0.5, 0.0, float(b.d) * 0.5)
	var h := float(b.h)
	# three.js and Godot agree on what a positive turn about Y is.
	var turn := Basis(Vector3.UP, float(b.rot))
	# Down to the lowest ground under it, so nothing floats on a slope.
	var low := INF
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var p := turn * Vector3(half.x * cx, 0.0, half.z * cz)
			low = minf(low, grid.height(x + p.x, z + p.z))
	var base := minf(low - float(b.y), 0.0) - 0.4
	var at := Transform3D(turn, Vector3(x, float(b.y), z) - o)
	var wall := _pick(r, String(t[3]))
	var roof := _pick(r, "roof")
	var seed_v := float(index % 997)
	var info := Vector2(float(STYLE[t[0]]) + (0.5 if t[1] else 0.0), seed_v)
	var pitch := float(t[2])
	var along_x := half.x >= half.z
	var rise := pitch * (half.z if along_x else half.x)
	var dirs: Array[Vector3] = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]
	for k in 4:
		var n := dirs[k]
		var right := Vector3.UP.cross(n)
		var w := absf(right.dot(half))
		var out := n * absf(n.dot(half))
		var style := info
		if k == 0 and b.type in ["brick", "shopflat", "arcade", "row"] and h > 5.0:
			_wall(m, at, out, right, w, base, 3.6, wall.darkened(0.25), Vector2(float(STYLE.shop) + 0.5, seed_v))
			_wall(m, at, out, right, w, 3.6, h, wall, style)
		else:
			_wall(m, at, out, right, w, base, h, wall, style)
		if rise > 0.0 and absf(n.dot(Vector3.RIGHT if along_x else Vector3.BACK)) > 0.5:
			var g: Array[Vector3] = [at * (out - right * w + Vector3.UP * h), at * (out + Vector3.UP * (h + rise)), at * (out + right * w + Vector3.UP * h)]
			var guv: Array[Vector2] = [Vector2(-w, h), Vector2(0, h + rise), Vector2(w, h)]
			m.tri(&"facade", Merge.Class.ALWAYS, g, guv, wall, Vector2(float(STYLE[t[0]]), seed_v))
	var ri := Vector2(float(STYLE.roof), seed_v)
	if rise > 0.0:
		var ridge := Vector3.RIGHT if along_x else Vector3.BACK
		var length := absf(ridge.dot(half)) + 0.45
		for side: float in [-1.0, 1.0]:
			var n := (Vector3.BACK if along_x else Vector3.RIGHT) * side
			var span := absf(n.dot(half))
			var eave := n * (span + 0.5) + Vector3.UP * (h - pitch * 0.5)
			var top := Vector3.UP * (h + rise + 0.05)
			var rt := Vector3.UP.cross(n) * length
			var slope := eave.distance_to(top)
			_face(m, at, [eave - rt, top - rt, top + rt, eave + rt], length, slope, roof, ri)
			_face(m, at, [eave + rt, top + rt, top - rt, eave - rt], length, slope, roof.darkened(0.5), ri)      # underside of the overhang
	else:
		_face(m, at, [Vector3(-half.x, h, half.z), Vector3(-half.x, h, -half.z), Vector3(half.x, h, -half.z), Vector3(half.x, h, half.z)], half.x, half.z * 2.0, roof, ri)
		if b.type != "trailer":
			for k in 4:                    # parapet
				var n := dirs[k]
				var right := Vector3.UP.cross(n)
				var w := absf(right.dot(half))
				var out := n * absf(n.dot(half))
				_wall(m, at, out, right, w, h, h + 0.6, wall.darkened(0.15), Vector2(float(STYLE[t[0]]), seed_v))
				_wall(m, at, out, -right, w, h, h + 0.6, wall.darkened(0.35), Vector2(float(STYLE[t[0]]), seed_v))


static func _pick(r: RandomNumberGenerator, palette: String) -> Color:
	var list: Array = COLORS[palette]
	return Color(String(list[r.randi() % list.size()])).srgb_to_linear() * r.randf_range(0.85, 1.05)


static func _wall(m: Merge, at: Transform3D, out: Vector3, right: Vector3, w: float, y0: float, y1: float, c: Color, info: Vector2) -> void:
	var p: Array[Vector3] = [at * (out - right * w + Vector3.UP * y0), at * (out - right * w + Vector3.UP * y1), at * (out + right * w + Vector3.UP * y1), at * (out + right * w + Vector3.UP * y0)]
	var uv: Array[Vector2] = [Vector2(-w, y0), Vector2(-w, y1), Vector2(w, y1), Vector2(w, y0)]
	m.quad(&"facade", Merge.Class.ALWAYS, p, uv, c, info)


static func _face(m: Merge, at: Transform3D, c: Array, w: float, len_v: float, col: Color, info: Vector2) -> void:
	var p: Array[Vector3] = []
	for v: Vector3 in c:
		p.append(at * v)
	var uv: Array[Vector2] = [Vector2(-w, 0), Vector2(-w, len_v), Vector2(w, len_v), Vector2(w, 0)]
	m.quad(&"facade", Merge.Class.ALWAYS, p, uv, col, info)


## Returns false if a road runs through it.
func tree(t: Array, index: int, full: bool) -> bool:
	var x := float(t[0])
	var z := float(t[2])
	var id := grid.surf[clampi(int((z - grid.z0) / Grid.SURF), 0, grid.sz - 1) * grid.sx + clampi(int((x - grid.x0) / Grid.SURF), 0, grid.sx - 1)]
	if not id in _soft():
		return false
	var o := Vector3(floorf(x / Cells.SIZE) * Cells.SIZE, 0.0, floorf(z / Cells.SIZE) * Cells.SIZE)
	var k := clampi(int(t[4]), 0, 1)
	var s := float(t[3])
	var turn := fposmod(index * 2.399, TAU)
	var xf := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(s, s * (0.9 + 0.25 * fposmod(index * 0.618, 1.0)), s)), Vector3(x, grid.height(x, z) - 0.15, z) - o)
	k = k + kind_at(x, z) if k == 1 else conifer_at(x, z, index)
	_merger(x, z).copy(KEYS[k] if full else StringName(KEYS[k] + "_low"), Merge.Class.ALWAYS, _trees[k][0 if full else 1], xf)
	return true


static var _soft_ids: Array = []


static func _soft() -> Array:
	if _soft_ids.is_empty():
		var S := preload("res://src/world/surfaces.gd")
		_soft_ids = [S.index("grass"), S.index("forest_floor"), S.index("rock"), S.index("sand")]
	return _soft_ids


## [near parts, far parts], each [[material, arrays]]. A tree at scale 1 is about 13 m tall. Crowns are pictures of tufts
## (assets/effects/leaves.png) stuck on a dark core, lit as if the whole crown were one round thing.
## CONIFERS: 0 a fir, 1 a cedar whose boughs hang to the ground round a trunk with a wide foot, 2 a hemlock, thin, with a top that nods.
## boughs: [lowest m, highest m, longest, shortest, rows, how far their tips hang (of their length), how wide].
const CONIFERS := [
	{"bark": Color(0.10, 0.075, 0.05), "foot": 0.22, "core": 0.72, "low": Color(0.075, 0.145, 0.07), "high": Color(0.12, 0.21, 0.09), "nod": 0.0,
		"boughs": [1.9, 11.6, 3.1, 0.9, 12, 0.33, 0.62], "skirts": [[0.9, 6.0, 3.0], [4.0, 9.4, 2.15], [7.6, 13.2, 1.3]]},
	{"bark": Color(0.135, 0.10, 0.075), "foot": 0.46, "core": 0.80, "low": Color(0.095, 0.165, 0.055), "high": Color(0.135, 0.215, 0.07), "nod": 0.0,
		"boughs": [1.5, 11.8, 3.3, 0.65, 13, 0.66, 0.56], "skirts": [[0.4, 6.4, 3.0], [3.6, 9.8, 2.0], [7.6, 13.0, 1.05]]},
	{"bark": Color(0.115, 0.095, 0.075), "foot": 0.20, "core": 0.50, "low": Color(0.085, 0.165, 0.085), "high": Color(0.145, 0.245, 0.115), "nod": 1.0,
		"boughs": [2.6, 11.9, 2.6, 0.7, 12, 0.46, 0.50], "skirts": [[1.6, 6.6, 2.5], [4.6, 9.8, 1.75], [8.0, 13.0, 1.05]]}]


static func _conifer(which: int = 0) -> Array:
	var look: Dictionary = CONIFERS[which]
	var b: Array = look.boughs
	var bark: Color = look.bark
	var foot := float(look.foot)
	var near := Merge.new()
	if which == 1:                         # it spreads into the ground, in folds
		for k in 7:
			var a := TAU * k / 7.0 + 0.3 * (k % 2)
			_limb(near, Vector3(cos(a) * foot * 1.35, -0.3, sin(a) * foot * 1.35), Vector3(cos(a) * 0.12, 1.9 + 0.3 * (k % 3), sin(a) * 0.12), 0.15, bark * (0.85 + 0.1 * (k % 3)))
	_cone(near, 0.0, 2.6, foot, 0.16 if which != 1 else 0.21, 5 if which != 1 else 8, bark)
	_cone(near, 2.4, 12.8 - 0.8 * float(look.nod), 0.17 if which != 1 else 0.20, 0.02, 5, bark * 0.93)
	_cone(near, 2.6, 12.0 - 0.6 * float(look.nod), float(look.core), 0.0, 6, Color(0.026, 0.050, 0.026))
	var dice := RandomNumberGenerator.new()
	dice.seed = 71 + which
	var rows := int(b[4])
	for k in rows:
		var t := k / float(rows - 1)
		var y := lerpf(float(b[0]), float(b[1]), t)
		var r := lerpf(float(b[2]), float(b[3]), pow(t, 0.9)) * (1.0 if which != 2 else dice.randf_range(0.82, 1.12))
		var c := (look.low as Color).lerp(look.high, t)
		var n := 7 if k < 7 else 6
		for i in n:
			var a := TAU * (i + k * 0.41) / n + dice.randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0, sin(a))
			var hang := float(b[5])
			var tip := out * r * dice.randf_range(0.85, 1.12) + Vector3.UP * maxf(y - r * dice.randf_range(hang * 0.67, hang * 1.36), 0.15)
			var roll := dice.randf_range(0.3, 0.75) * (1.0 if i % 2 == 0 else -1.0)
			var side := Vector3(-sin(a), 0, cos(a)) * cos(roll) + Vector3.UP * sin(roll)
			_card(near, out * 0.1 + Vector3.UP * (y + 0.35), tip, side * r * float(b[6]), 1, c * dice.randf_range(0.8, 1.2))
	for i in 3:                            # the top
		var a := TAU * i / 3.0
		_card(near, Vector3.UP * 10.9, Vector3(0.85, -0.5, 0.3) * float(look.nod) + Vector3.UP * 13.4, Vector3(cos(a), 0, sin(a)) * 0.55, 1, look.high)
	var far := Merge.new()
	_cone(far, 0.0, 2.6, foot * 1.1, 0.2, 3, bark)
	for skirt: Array in look.skirts:
		_skirt(far, skirt[0], skirt[1], skirt[2], (look.low as Color) * 0.9 * (0.85 + 0.03 * float(skirt[0])))
	return [_parts(near, 3.0), _weld(_parts(far, 3.0, true))]


## A dead one: gray, broken off, stubs of branches, holes that woodpeckers made, shelves of fungus.
static func _snag() -> Array:
	const GRAY := Color(0.27, 0.25, 0.22)
	var near := Merge.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = 404
	var y := 0.0
	var thick := 0.34
	for step: Array in [[0.7, 0.27], [2.6, 0.235], [5.0, 0.20], [7.4, 0.165]]:
		_cone(near, y, step[0], thick, step[1], 8, GRAY * (0.9 + 0.04 * y))
		y = step[0]
		thick = step[1]
	for k in 5:                            # splinters where it broke
		var a := TAU * k / 5.0
		var foot := Vector3(cos(a), 0, sin(a)) * 0.10 + Vector3.UP * 7.2
		_limb(near, foot, foot + Vector3(cos(a) * 0.05, dice.randf_range(0.5, 1.5), sin(a) * 0.05), 0.075, Color(0.30, 0.24, 0.17))
	for k in 17:
		var a := k * 2.39996
		var h := 1.6 + k * 0.35
		var out := Vector3(cos(a), 0, sin(a))
		var long := dice.randf_range(0.25, 0.7) if k % 4 != 1 else dice.randf_range(1.1, 2.0)
		var tip := out * (0.18 + long) + Vector3.UP * (h + long * dice.randf_range(-0.35, 0.25))
		_limb(near, out * 0.1 + Vector3.UP * h, tip, 0.030 + long * 0.016, GRAY * 0.9)
		if long > 1.0:
			_limb(near, tip * 0.6 + (out * 0.1 + Vector3.UP * h) * 0.4, tip + Vector3(-out.z, 0.35, out.x) * 0.4, 0.020, GRAY * 0.85)
	for hole: Array in [[3.3, 0.4, 0.07], [3.85, 0.7, 0.05], [5.6, 3.6, 0.075], [4.4, 2.2, 0.05]]:
		_disc(near, _on_snag(hole[0], hole[1]), hole[1], hole[2], Color(0.012, 0.010, 0.008))
	for k in 6:                            # fungus
		var a := 1.2 + 0.35 * (k % 3)
		var at := _on_snag(0.9 + k * 0.27, a) + Vector3(cos(a), 0, sin(a)) * 0.01
		var side := Vector3(-sin(a), 0, cos(a))
		var w := 0.15 - 0.012 * k
		var out := Vector3(cos(a), 0, sin(a)) * w
		var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		near.quad(&"foliage", Merge.Class.ALWAYS, [at + side * w, at + side * w * 0.6 + out, at - side * w * 0.6 + out, at - side * w] as Array[Vector3], none, Color(0.46, 0.33, 0.19))
		near.quad(&"foliage", Merge.Class.ALWAYS, [at - side * w + Vector3.DOWN * 0.07, at - side * w * 0.6 + out, at + side * w * 0.6 + out, at + side * w + Vector3.DOWN * 0.07] as Array[Vector3], none, Color(0.55, 0.50, 0.40))
	var far := Merge.new()
	_cone(far, 0.0, 7.4, 0.30, 0.17, 4, GRAY)
	_cone(far, 7.3, 8.5, 0.14, 0.0, 3, GRAY)
	return [_parts(near), _weld(_parts(far))]


static func _on_snag(y: float, a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a)) * lerpf(0.262, 0.165, clampf((y - 0.7) / 6.7, 0.0, 1.0)) + Vector3.UP * y


static func _disc(m: Merge, at: Vector3, yaw: float, r: float, c: Color) -> void:
	var side := Vector3(-sin(yaw), 0, cos(yaw))
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var out := Vector3(cos(yaw), 0, sin(yaw)) * 0.012
		m.tri(&"foliage", Merge.Class.ALWAYS, [at + out, at + out + (side * cos(b) + Vector3.UP * sin(b) * 1.3) * r, at + out + (side * cos(a) + Vector3.UP * sin(a) * 1.3) * r] as Array[Vector3], none, c)


## Fir branches from far away: a cone whose rim is a star, its points hanging.
static func _skirt(m: Merge, y0: float, y1: float, r: float, c: Color) -> void:
	const POINTS := 4
	var rim: Array[Vector3] = []
	for k in POINTS * 2:
		var a := PI * k / POINTS + y0
		var out := r * ((0.88 + 0.24 * fposmod(k * 0.618 + y0, 1.0)) if k % 2 == 0 else 0.6)
		rim.append(Vector3(cos(a) * out, y0 if k % 2 == 0 else lerpf(y0, y1, 0.2), sin(a) * out))
	for k in rim.size():
		m.tri(&"foliage", Merge.Class.ALWAYS, [rim[(k + 1) % rim.size()], Vector3.UP * y1, rim[k]] as Array[Vector3], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], c * (0.85 + 0.3 * fposmod(k * 0.618, 1.0)))


## Broad-leaved ones: 0 a round maple, 1 a tall narrow one, 2 a birch one can see through, 3 a madrona, red and crooked, green all
## winter, 4 an alder, a few gray stems out of one foot. stems: [from, to, thick] in place of one straight trunk.
const CROWNS := [
	{"bark": Color(0.17, 0.15, 0.12), "leaf": Color(0.15, 0.225, 0.065), "mid": 5.3, "cards": 15, "core": 0.62,
		"balls": [[Vector3(0.1, 6.7, -0.1), 2.1], [Vector3(1.5, 5.5, 0.6), 1.75], [Vector3(-1.3, 5.8, -1.0), 1.8], [Vector3(-0.4, 5.1, 1.5), 1.55], [Vector3(0.9, 5.0, -1.5), 1.3]]},
	{"bark": Color(0.13, 0.12, 0.10), "leaf": Color(0.10, 0.185, 0.06), "mid": 5.8, "cards": 14, "core": 0.6,
		"balls": [[Vector3(0.1, 8.3, 0.0), 1.25], [Vector3(-0.2, 6.9, 0.2), 1.6], [Vector3(0.25, 5.4, -0.15), 1.75], [Vector3(-0.1, 4.0, 0.1), 1.45]]},
	{"bark": Color(0.62, 0.60, 0.55), "leaf": Color(0.20, 0.26, 0.07), "mid": 5.8, "cards": 11, "core": 0.0,
		"balls": [[Vector3(0.2, 7.8, 0.1), 1.35], [Vector3(-0.8, 6.5, 0.5), 1.3], [Vector3(0.9, 6.1, -0.5), 1.3], [Vector3(-0.3, 5.0, -0.9), 1.25], [Vector3(0.4, 4.6, 1.0), 1.15]]},
	{"bark": Color(0.27, 0.105, 0.050), "leaf": Color(0.085, 0.165, 0.060), "mid": 5.4, "cards": 13, "core": 0.42, "green": true, "far": Vector3(2.7, 2.3, 2.5),
		"stems": [[Vector3(0, -0.2, 0), Vector3(0.45, 1.7, 0.15), 0.25], [Vector3(0.42, 1.6, 0.14), Vector3(0.2, 3.6, 0.75), 0.17], [Vector3(0.44, 1.65, 0.15), Vector3(1.7, 3.4, -0.5), 0.14],
			[Vector3(0.24, 3.4, 0.7), Vector3(-1.2, 5.4, 0.9), 0.11], [Vector3(0.22, 3.4, 0.7), Vector3(0.7, 6.4, 1.5), 0.10], [Vector3(1.6, 3.3, -0.45), Vector3(2.0, 5.6, -0.6), 0.09], [Vector3(1.2, 2.8, -0.25), Vector3(0.0, 5.6, -1.4), 0.08], [Vector3(0.44, 1.8, 0.15), Vector3(-0.8, 2.9, -0.5), 0.05]],
		"balls": [[Vector3(-1.2, 5.6, 0.9), 1.35], [Vector3(0.7, 6.7, 1.5), 1.4], [Vector3(2.0, 5.9, -0.6), 1.45], [Vector3(0.0, 6.0, -1.4), 1.4], [Vector3(0.4, 7.2, 0.1), 1.2]]},
	{"bark": Color(0.53, 0.54, 0.47), "leaf": Color(0.125, 0.205, 0.062), "mid": 6.0, "cards": 11, "core": 0.0, "far": Vector3(2.2, 3.1, 2.1),
		"stems": [[Vector3(0, -0.2, 0), Vector3(0.75, 7.6, 0.2), 0.17], [Vector3(-0.08, -0.2, 0.1), Vector3(-1.0, 6.8, 0.8), 0.14], [Vector3(0, -0.2, -0.1), Vector3(-0.1, 6.6, -1.2), 0.13],
			[Vector3(0.45, 4.6, 0.12), Vector3(1.6, 6.2, -0.2), 0.05], [Vector3(-0.6, 4.2, 0.5), Vector3(-1.7, 5.4, 0.2), 0.045]],
		"balls": [[Vector3(0.75, 8.0, 0.2), 1.4], [Vector3(-1.0, 7.0, 0.8), 1.35], [Vector3(-0.1, 6.8, -1.2), 1.3], [Vector3(1.5, 6.2, -0.2), 1.15], [Vector3(-1.5, 5.3, 0.2), 1.05], [Vector3(0.3, 5.2, 0.9), 1.1]]}]


static func _broadleaf(which: int) -> Array:
	var look: Dictionary = CROWNS[which]
	var near := Merge.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = 31 + which
	var bark: Color = look.bark
	var thin := 0.55 if which == 2 else 1.0
	var stems: Array = look.get("stems", [])
	var turns := 0.0 if look.get("green", false) else 1.0
	for t: Array in stems:
		_limb(near, t[0], t[1], t[2], bark, 7 if float(t[2]) > 0.1 else 4)
	if stems.is_empty():
		_cone(near, 0.0, 4.0 if which != 2 else 7.0, 0.26 * thin, 0.18 * thin if which != 2 else 0.04, 6, bark)
	if which == 2:                         # black marks round a white trunk
		for k in 7:
			var y := 0.5 + k * 0.62
			_cone(near, y, y + 0.05 + 0.04 * (k % 3), 0.150 - y * 0.0145, 0.150 - y * 0.0145, 6, Color(0.05, 0.045, 0.04), k * 1.3)
	for ball: Array in look.balls:
		var at: Vector3 = ball[0]
		var r: float = ball[1]
		var from := Vector3(0, clampf(at.y - 2.6, 2.2, 4.0), 0)
		if stems.is_empty() and Vector2(at.x, at.z).length() > 0.3:      # a limb up into it
			_limb(near, from, at, 0.09 * thin, bark * 0.9)
		if float(look.core) > 0.0:
			_blob(near, at, r * float(look.core), (look.leaf as Color) * 0.42)
		var n := int(look.cards)
		for i in n:
			var up := 1.0 - 2.0 * (i + 0.5) / n
			var a := i * 2.39996 + at.x * 3.0
			var d := Vector3(cos(a) * sqrt(1.0 - up * up), up * 0.9, sin(a) * sqrt(1.0 - up * up))
			# Faces outward, but never quite.
			var face := (d + Vector3(dice.randf_range(-0.5, 0.5), dice.randf_range(-0.4, 0.4), dice.randf_range(-0.5, 0.5))).normalized()
			var u := face.cross(Vector3(0.1, 1.0, 0.05)).normalized().rotated(face, dice.randf() * TAU)
			var v := face.cross(u)
			var size := r * dice.randf_range(0.62, 0.82) * (1.0 if which != 2 else 0.9)
			var p := at + d * r * 0.72
			var c := (look.leaf as Color) * lerpf(0.62, 1.12, (up + 1.0) * 0.5) * dice.randf_range(0.88, 1.12)
			_card(near, p - v * size, p + v * size, u * size, 0, c, turns)
	var far := Merge.new()
	var leaf := (look.leaf as Color) * 1.05
	_cone(far, 0.0, 4.4, 0.24 * thin, 0.2 * thin, 3, bark)
	var wide: Vector3 = look.get("far", Vector3(3.0, 2.7, 2.9) if which == 0 else Vector3(1.85, 3.3, 1.75))
	_crown(far, Vector3(0.0, 6.1, 0.0) if which == 0 else Vector3(0.0, 6.3, 0.0), wide, leaf, which, turns)
	return [_parts(near, float(look.mid)), _weld(_parts(far, float(look.mid), true))]


## Leaves from far away: one lump, wider and narrower by turns, darker underneath.
static func _crown(m: Merge, at: Vector3, half: Vector3, c: Color, salt: int, turns := 1.0) -> void:
	const SIDES := 5
	const RINGS := 4
	var point := func(i: int, j: int) -> Vector3:
		var up := PI * j / RINGS - PI * 0.5
		var a := TAU * (i + 0.5 * (j % 2)) / SIDES
		var lump := 0.82 + 0.34 * fposmod(sin((i % SIDES) * 12.9 + j * 78.2 + salt * 31.0) * 43.7, 1.0)
		return at + Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up)) * half * (lump if j > 0 and j < RINGS else 0.95)
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for j in RINGS:
		for i in SIDES:
			var shade := c * (0.6 + 0.5 * (j + 0.5) / RINGS) * (0.9 + 0.2 * fposmod((i + j * 2) * 0.618, 1.0))
			var o := (j + 1) % 2           # which of the two rings stands half a step ahead
			var low: Array = [point.call(i, j), point.call(i + 1, j)]
			var high: Array = [point.call(i, j + 1), point.call(i + 1, j + 1)]
			if j > 0:
				m.tri(&"foliage", Merge.Class.ALWAYS, [low[1], high[1 - o] if o == 1 else high[1], low[0]] as Array[Vector3], none, shade, Vector2(turns, 0.0))
			if j < RINGS - 1:
				m.tri(&"foliage", Merge.Class.ALWAYS, [high[1], high[0], low[1] if o == 1 else low[0]] as Array[Vector3], none, shade, Vector2(turns, 0.0))


## A picture from the sheet of leaves between two points. cell: 0 a tuft, 1 a spray of fir with its stem at `from`.
## In UV.x 1 .. 3 is the sheet; turns: leaves of this kind change their color in the fall.
static func _card(m: Merge, from: Vector3, to: Vector3, half: Vector3, cell: int, c: Color, turns := 0.0) -> void:
	var a := 1.002 + cell
	var b := 1.998 + cell
	m.quad(&"foliage", Merge.Class.ALWAYS, [from - half, to - half, to + half, from + half] as Array[Vector3],
		[Vector2(a, 1.0), Vector2(a, 0.0), Vector2(b, 0.0), Vector2(b, 1.0)] as Array[Vector2], c, Vector2(turns, 0.0))


## mid: how high the middle of the crown is. The tufts are lit as parts of it, not as the flat things they are.
## all: so is everything else but the trunk, for the far ones.
static func _parts(m: Merge, mid := 0.0, all := false) -> Array:
	var out: Array = m.commit()[0].surfaces
	if mid > 0.0:
		var a: Array = out[0][1]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in v.size():
			if uv[i].x >= 1.0 or all and Vector2(v[i].x, v[i].z).length() > 0.3:
				n[i] = ((v[i] - Vector3.UP * mid) * Vector3(1.0, 0.7, 1.0) + Vector3.UP * 1.2).normalized()
		a[Mesh.ARRAY_NORMAL] = n
	return out


## Corners that stand in one place become one, with the color between theirs. Every cell keeps its own far trees, so they
## have to be small, and the light runs round them more softly.
static func _weld(parts: Array) -> Array:
	for part: Array in parts:
		var a: Array = part[1]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var w: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var known: Dictionary = {}
		var to := PackedInt32Array()
		var many := PackedInt32Array()
		var out := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array()]
		for i in v.size():
			var at := Vector3i((v[i] * 100.0).round())
			if not known.has(at):
				known[at] = many.size()
				many.append(0)
				out[0].append(v[i])
				out[1].append(n[i])
				out[2].append(Color(0, 0, 0, 0))
				out[3].append(u[i])
				out[4].append(w[i])
			var k: int = known[at]
			to.append(k)
			many[k] += 1
			out[2][k] += c[i]
		for k in many.size():
			out[2][k] /= many[k]
		for i in idx.size():
			idx[i] = to[idx[i]]
		a[Mesh.ARRAY_VERTEX] = out[0]
		a[Mesh.ARRAY_NORMAL] = out[1]
		a[Mesh.ARRAY_COLOR] = out[2]
		a[Mesh.ARRAY_TEX_UV] = out[3]
		a[Mesh.ARRAY_TEX_UV2] = out[4]
		a[Mesh.ARRAY_INDEX] = idx
	return parts


## A squashed low-poly ball of leaves, darker underneath.
static func _blob(m: Merge, at: Vector3, r: float, c: Color) -> void:
	const SIDES := 7
	const RINGS := 4
	var point := func(i: int, j: int) -> Vector3:
		var up := PI * j / RINGS - PI * 0.5
		var a := TAU * i / SIDES
		var bump := 0.80 + 0.36 * fposmod(sin((i % SIDES) * 12.9 + j * 78.2 + at.x * 31.0) * 43.7, 1.0)
		return at + Vector3(cos(a) * cos(up), sin(up) * 0.85, sin(a) * cos(up)) * r * (bump if j > 0 and j < RINGS else 0.92)
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for j in RINGS:
		for i in SIDES:
			var p: Array[Vector3] = [point.call(i + 1, j), point.call(i + 1, j + 1), point.call(i, j + 1), point.call(i, j)]
			var shade := c * (0.55 + 0.45 * (j + 0.5) / RINGS)
			if j == 0:
				m.tri(&"foliage", Merge.Class.ALWAYS, [p[0], p[1], p[2]] as Array[Vector3], none, shade)
			elif j == RINGS - 1:
				m.tri(&"foliage", Merge.Class.ALWAYS, [p[0], p[1], p[3]] as Array[Vector3], none, shade)
			else:
				m.quad(&"foliage", Merge.Class.ALWAYS, p, none, shade)


static func _limb(m: Merge, from: Vector3, to: Vector3, thick: float, c: Color, sides: int = 3) -> void:
	var along := (to - from).normalized()
	var u := along.cross(Vector3.UP).normalized()
	var v := along.cross(u)
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for k in sides:
		var a := (u * cos(k * TAU / sides) + v * sin(k * TAU / sides)) * thick
		var b := (u * cos((k + 1) * TAU / sides) + v * sin((k + 1) * TAU / sides)) * thick
		m.quad(&"foliage", Merge.Class.ALWAYS, [from + a, to + a * 0.4, to + b * 0.4, from + b] as Array[Vector3], none, c * (0.8 + 0.4 * absf(k * 2.0 / sides - 1.0)))


static func _cone(m: Merge, y0: float, y1: float, r0: float, r1: float, sides: int, c: Color, turn: float = 0.0, turns := 0.0) -> void:
	for k in sides:
		var a := turn + TAU * k / sides
		var b := turn + TAU * (k + 1) / sides
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		var shade := c * (0.85 + 0.3 * fposmod(k * 0.618, 1.0))
		var p: Array[Vector3] = [db * r0 + Vector3.UP * y0, db * r1 + Vector3.UP * y1, da * r1 + Vector3.UP * y1, da * r0 + Vector3.UP * y0]
		if r1 == 0.0:
			m.tri(&"foliage", Merge.Class.ALWAYS, [p[0], p[1], p[3]] as Array[Vector3], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], shade, Vector2(turns, 0.0))
		else:
			m.quad(&"foliage", Merge.Class.ALWAYS, p, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], shade, Vector2(turns, 0.0))


const KEYS := [&"conifer", &"broadleaf", &"broadleaf_tall", &"birch", &"madrona", &"alder", &"cedar", &"hemlock", &"snag"]


## [near parts, far parts] of KEYS[kind].
static func tree_of(kind: int) -> Array:
	if kind == 0:
		return _conifer()
	if kind <= CROWNS.size():
		return _broadleaf(kind - 1)
	return _conifer(kind - CROWNS.size()) if kind < KEYS.size() - 1 else _snag()


## Which conifer: one kind to a patch of wood, as each kind more is one more thing to draw. In some of them a dead one here and there.
static func conifer_at(x: float, z: float, index: int) -> int:
	var here := fposmod(sin(floorf(x / Cells.SIZE) * 39.346 + floorf(z / Cells.SIZE) * 11.135) * 437.585, 1.0)
	if fposmod(here * 7.0, 1.0) < 0.4 and fposmod(index * 0.7548777, 1.0) < 0.04:
		return KEYS.size() - 1
	return 0 if here < 0.5 else CROWNS.size() + (1 if here < 0.78 else 2)


## Which of the broad-leaved ones grows here: a street or a patch of wood has one kind.
static func kind_at(x: float, z: float) -> int:
	return int(fposmod(sin(floorf(x / Cells.SIZE) * 12.9898 + floorf(z / Cells.SIZE) * 78.233) * 437.585, 1.0) * CROWNS.size())


## Near parts of a tree, for whoever plants one outside the tree list. 0 conifer, 1 and on the broad-leaved ones (KEYS).
static func tree_parts(kind: int) -> Array:
	if _shared.is_empty():
		for k in KEYS.size():
			_shared.append(tree_of(k)[0])
	return _shared[kind]


static var _shared: Array = []


func creek(p: PackedVector3Array) -> void:
	for k in p.size() - 1:
		var mid := (p[k] + p[k + 1]) * 0.5
		if mid.y < 0.1:
			break
		var d0 := p[mini(k + 1, p.size() - 1)] - p[maxi(k - 1, 0)]
		var d1 := p[mini(k + 2, p.size() - 1)] - p[k]
		var r0 := Vector3(-d0.z, 0, d0.x).normalized() * 1.7
		var r1 := Vector3(-d1.z, 0, d1.x).normalized() * 1.7
		var o := Vector3(floorf(mid.x / Cells.SIZE) * Cells.SIZE, -0.12, floorf(mid.z / Cells.SIZE) * Cells.SIZE)
		var q: Array[Vector3] = [p[k] - r0 - o, p[k + 1] - r1 - o, p[k + 1] + r1 - o, p[k] + r0 - o]
		for c in 4:
			q[c].y = maxf(q[c].y, grid.height(q[c].x + o.x, q[c].z + o.z) + 0.05)
		_merger(mid.x, mid.z).quad(&"water", Merge.Class.ALWAYS, q, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], Color.WHITE)


## A timber deck on piles, cut into cells along its length.
func pier(d: Dictionary) -> void:
	var a := Vector2(float(d.a[0]), float(d.a[1]))
	var b := Vector2(float(d.b[0]), float(d.b[1]))
	var y := float(d.y)
	var half := float(d.hw)
	var n := maxi(ceili(a.distance_to(b) / 8.0), 1)
	var dir := (b - a).normalized()
	var turn := Basis(Vector3(-dir.y, 0, dir.x), Vector3.UP, Vector3(dir.x, 0, dir.y))
	if turn.determinant() < 0.0:
		turn.x = -turn.x
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n)
		var o := Vector3(floorf(p.x / Cells.SIZE) * Cells.SIZE, 0.0, floorf(p.y / Cells.SIZE) * Cells.SIZE)
		var m := _merger(p.x, p.y)
		var at := Transform3D(turn, Vector3(p.x, y - 0.25, p.y) - o)
		m.box(&"planks", Merge.Class.ALWAYS, Vector3(half * 2.0, 0.5, a.distance_to(b) / n), at, Color.WHITE)
		for side: float in [-1.0, 1.0]:
			m.box(&"planks", Merge.Class.ALWAYS, Vector3(0.45, 14.0, 0.45), at.translated_local(Vector3(side * (half - 0.5), -7.0, 0.0)), Color.WHITE)


func pond(d: Dictionary) -> void:
	var x := float(d.x)
	var z := float(d.z)
	var o := Vector3(floorf(x / Cells.SIZE) * Cells.SIZE, 0.0, floorf(z / Cells.SIZE) * Cells.SIZE)
	var c := Vector3(x, float(d.y), z) - o
	for k in 20:
		var a := TAU * k / 20.0
		var b := TAU * (k + 1) / 20.0
		var p: Array[Vector3] = [c, c + Vector3(cos(b) * float(d.rx), 0, sin(b) * float(d.rz)), c + Vector3(cos(a) * float(d.rx), 0, sin(a) * float(d.rz))]
		p = [p[0], p[2], p[1]]
		_merger(x, z).tri(&"water", Merge.Class.ALWAYS, p, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], Color.WHITE)
