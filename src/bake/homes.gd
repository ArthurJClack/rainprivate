extends RefCounted
## Which kind of house stands on a lot, and everything of it above and around the four walls: the roof with its gables and dormers,
## the porch, trim, shutters, chimneys, bay windows, corner towers, garages. The kinds are rows of data/homes.json; what a row
## leaves open the lot's own seed decides. src/bake/buildings.gd asks for it (`of`) and still makes walls, front door and rooms.
## Measures: u to the right as seen from the street, y over the street, z toward the street from the middle of the house. docs/systems/homes.md

const Merge := preload("res://src/bake/cell_merge.gd")
const Roofs := preload("res://src/bake/roofs.gd")
const Rng := preload("res://src/core/rng.gd")
const Windows := preload("res://src/render/window_rooms.gd")
const C := Merge.Class
const TABLE := "res://data/homes.json"
const SIDE := 1.6                  # m a house keeps from its neighbor's lot
const DRIVE := 5.6                 # m of a lot that a driveway and the gaps beside the house take
const GARAGE_AT := 12.0            # m from the sidewalk, behind where the car stands
const GARAGE_DEEP := 5.6
const RAKE := 0.45                 # m a roof sticks out over a gable
const FOOTING := Color(0.30, 0.29, 0.27)
const FOOT := 3.0                   # how far the foundation reaches, most of it into the ground: the street climbs along a house
const DARK := Color(0.055, 0.057, 0.06)
const FRONT: Array[Vector3] = [Vector3.BACK]
const BOARD: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK]
const UPRIGHT: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
const SHINGLES := ["5c5b5d", "685c54", "50585a", "586660", "4a4038", "6e4a40", "74706a", "3e4246"]
const SHEETS := ["585c5e", "3a4a40", "6a3a30", "4a5058", "7a7c7a"]

static var table: Dictionary = {}

var b: RefCounted                  # src/bake/buildings.gd, writing to the right cell
var home: Dictionary
var s: Dictionary                  # its style
var r := RandomNumberGenerator.new()
var mid := Vector3.ZERO            # the middle of the house on the ground, in the cell
var n := Vector3.ZERO
var right := Vector3.ZERO
var turn := Basis()
var w := 0.0                       # half as wide and half as deep as it is, m
var half := 0.0
var h := 0.0                       # m from the street to the top of the walls
var tint := Color()
var trim := Color()
var up_tint := Color()             # what is up in the gables
var roof_tint := Color()
var made: Dictionary = {}          # Roofs.of
var seed_v := 0.0
var _bay_at := INF


# ------------------------------------------------------------------------------------------------------------- which one
static func rows() -> Dictionary:
	if table.is_empty():
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		t.erase("_schema")
		table = t
	return table


static func family(p: Dictionary) -> String:
	return "flats" if float(p.get("wide", 0.0)) >= 15.0 else String(p.get("homes", "town"))


## The house on a lot: {kind, wide, deep, back, style (a row of building_styles.json), and what the dice said}. base: the style it
## starts from. apart: houses that stand beside it and shouldn't be the same.
static func of(p: Dictionary, base: Dictionary, apart: Array = []) -> Dictionary:
	if p.has("home"):
		return p.home
	var dice := RandomNumberGenerator.new()
	dice.seed = Rng.mix(int(p.seed), "home")
	var broad := float(p.z1) - float(p.z0)
	var where := family(p)
	var fits := {}
	var kinds := rows()
	for k: String in kinds:
		var often := float((kinds[k].often as Dictionary).get(where, 0.0))
		if often > 0.0 and float(kinds[k].wide[0]) <= broad - SIDE * 2.0:
			fits[k] = often if not apart.any(func(o: Dictionary) -> bool: return o.kind == k) else often * 0.08
	if fits.is_empty():                # a sliver of a lot
		fits["cottage"] = 1.0
	var row: Dictionary = kinds[_pick(fits, dice)]
	var home := {"kind": kinds.find_key(row), "form": String(row.form)}
	var least := float(row.wide[0])
	var most := broad - DRIVE if broad - DRIVE >= least and where != "flats" else broad - SIDE * 2.0
	home.wide = snappedf(minf(dice.randf_range(least, float(row.wide[1])), maxf(most, 6.0)), 0.05)
	home.deep = snappedf(dice.randf_range(float(row.deep[0]), float(row.deep[1])), 0.05)
	home.back = snappedf(dice.randf_range(3.9, 5.0), 0.05)
	home.pitch = snappedf(dice.randf_range(float(row.pitch[0]), float(row.pitch[1])), 0.01)
	home.cross = _nth(row.get("cross", [1]), dice)
	home.dormers = _nth(row.get("dormers", [1]), dice)
	home.porch = _pick(row.porch, dice)
	home.posts = _pick(row.posts, dice)
	home.rail = _pick(row.rail, dice)
	for k: String in ["shutters", "chimney", "bay", "garage", "timber"]:
		home[k] = dice.randf() < float(row.get(k, 0.0))
	home.turret = row.get("turret", false)
	home.scallops = row.get("scallops", false)
	home.picture = row.get("picture", false)
	home.side = 1.0 if dice.randf() < 0.5 else -1.0       # which way round it is built
	home.door = home.side * float(row.get("door", dice.randf_range(0.12, 0.4)))
	home.hedge = dice.randf()
	var colors: Array = row.colors
	var color: String = colors[dice.randi() % colors.size()]
	for i in 4:                        # not the color next door either
		if apart.any(func(o: Dictionary) -> bool: return (o.style.colors as Array)[0] == color):
			color = colors[dice.randi() % colors.size()]
	var style := base.duplicate()
	style.merge({"colors": [color], "trim": row.trims[dice.randi() % (row.trims as Array).size()], "roofs": row.roofs, "wall": row.wall, "windows": row.windows,
		"pitch": home.pitch if home.form != "flat" else 0.0, "min_floors": int(row.floors[0]), "max_floors": int(row.floors[1]), "deep": home.deep, "setback": [home.back, SIDE]}, true)
	if row.has("lower"):
		style.lower = row.lower
		style.lower_color = row.lowers[dice.randi() % (row.lowers as Array).size()]
	var gables: Array = row.get("gables", [])
	home.gable = String(gables[dice.randi() % gables.size()]) if not gables.is_empty() and dice.randf() < 0.6 else ""
	home.eave = float(row.get("eave", 0.5))
	home.dress = int(row.get("dress", 0))
	home.style = style
	p.home = home
	return home


static func _pick(weights: Dictionary, dice: RandomNumberGenerator) -> String:
	var sum := 0.0
	for k: String in weights:
		sum += float(weights[k])
	var at := dice.randf() * sum
	for k: String in weights:
		at -= float(weights[k])
		if at <= 0.0:
			return k
	return weights.keys()[0]


static func _nth(odds: Array, dice: RandomNumberGenerator) -> int:
	var by := {}
	for i in odds.size():
		by[str(i)] = float(odds[i])
	return int(_pick(by, dice))


## How far the porch reaches from the wall, m, and [from, to] along it.
static func porch(p_home: Dictionary, p_w: float, door: float) -> Array:
	match String(p_home.porch):
		"full":
			return [2.0, -p_w + 0.02, p_w - 0.02]
		"half":                        # from the corner on the side of the door to a bit past it
			return [1.9, -p_w + 0.02, minf(door + 1.55, p_w)] if door <= 0.0 else [1.9, maxf(door - 1.55, -p_w), p_w - 0.02]
		"portico":
			return [1.5, door - 1.45, door + 1.45]
		"slab":
			return [1.6, door - 1.5, door + 1.5]
	return [0.0, door - 1.1, door + 1.1]


# ------------------------------------------------------------------------------------------------------------- building it
static func on(p_b: RefCounted, p: Dictionary, p_mid: Vector3, p_n: Vector3, p_w: float, p_half: float, p_h: float, p_tint: Color, p_seed: float, roof: Dictionary) -> RefCounted:
	var o := new()
	o.b = p_b
	o.home = p.home
	o.s = o.home.style
	o.r.seed = Rng.mix(int(p.seed), "house")
	o.mid = p_mid
	o.n = p_n
	o.right = Vector3.UP.cross(p_n)
	o.turn = Basis(o.right, Vector3.UP, p_n)
	o.w = p_w
	o.half = p_half
	o.h = p_h
	o.tint = p_tint
	o.trim = b_lin(String(o.s.trim)) * 0.85
	o.up_tint = b_lin(String(o.home.gable)) if o.home.gable != "" else p_tint
	o.made = roof
	o.seed_v = p_seed
	var tints: Array = SHINGLES if Roofs.KINDS[roof.kind] == "shingle" else SHEETS
	o.roof_tint = b_lin(tints[o.r.randi() % tints.size()]) * (0.85 if Roofs.KINDS[roof.kind] == "shingle" else 1.3)
	return o


static func b_lin(hex: String) -> Color:
	return Color(hex).srgb_to_linear()


func _at(u: float, y: float, z: float) -> Vector3:
	return mid + right * u + Vector3.UP * y + n * z


func _put(u: float, y: float, z: float, by: Basis = Basis()) -> Transform3D:
	return Transform3D(turn * by, _at(u, y, z))


func _wood(size: Vector3, xf: Transform3D, c: Color, sides: Array[Vector3] = BOARD, cls: int = C.PROPS) -> void:
	b._board(cls, size, xf, c, sides)


## m the roof lies over the top of the walls there.
func over(u: float, z: float) -> float:
	var pitch := float(home.pitch)
	match String(home.form):
		"front": return (w - absf(u)) * pitch
		"side": return (half - absf(z)) * pitch
		"hip": return minf(w - absf(u), half - absf(z)) * pitch
		"shed": return (z + half) * pitch
		"barn":
			var p := _barn()
			return lerpf(p[1].y, p[0].y, (absf(u) - p[1].x) / (p[0].x - p[1].x)) if absf(u) > p[1].x else lerpf(p[2].y, p[1].y, absf(u) / p[1].x)
	return 0.0


func rise() -> float:
	return over(0.0, half if home.form == "shed" else 0.0)


## The outline of a gambrel from the eave to the ridge: [m from the middle, m up].
func _barn() -> Array[Vector2]:
	return [Vector2(w, 0.0), Vector2(w * 0.66, w * 0.34 * 1.75), Vector2(0.0, w * 0.34 * 1.75 + w * 0.66 * float(home.pitch))]


## One flat piece of roof with its dark underside. p: its corners in order, along: the way its eave runs, foot: a point on the eave.
func _sheet(p: Array[Vector3], along: Vector3, foot: Vector3, under: bool = true, cls: int = C.ALWAYS) -> void:
	if (p[2] - p[0]).cross(p[1] - p[0]).y < 0.0:
		p.reverse()
	var up := (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	var slope := up.cross(along).normalized()
	if slope.y < 0.0:
		slope = -slope
	var uv: Array[Vector2] = []
	var long := 0.1
	for q in p:
		uv.append(Vector2((q - mid).dot(along), (q - foot).dot(slope)))
		long = maxf(long, uv[-1].y)
	var info := Roofs.info(made, seed_v)
	var c := Color(roof_tint, minf(long / 16.0, 1.0))
	if p.size() == 3:
		b._m.tri(&"roof", cls, p, uv, c, info)
	else:
		b._m.quad(&"roof", cls, p, uv, c, info)
	if under:
		p.reverse()
		uv.reverse()
		var below := Color(roof_tint.darkened(0.5), b.PLAIN)
		var look := Vector2(float(b.WALL.roof), seed_v)
		if p.size() == 3:
			b._m.tri(&"facade", cls, p, uv, below, look)
		else:
			b._m.quad(&"facade", cls, p, uv, below, look)


## A piece of wall by its corners, as seen from `out`.
func _face(p: Array[Vector3], out: Vector3, c: Color, wall: String, cls: int = C.ALWAYS) -> void:
	if (p[2] - p[0]).cross(p[1] - p[0]).dot(out) < 0.0:
		p.reverse()
	var side := Vector3.UP.cross(out)
	var uv: Array[Vector2] = []
	for q in p:
		uv.append(Vector2((q - mid).dot(side), q.y - mid.y + 3.0))
	var info := Vector2(float(b.WALL[wall]), dressed())
	if p.size() == 3:
		b._m.tri(&"facade", cls, p, uv, Color(c, b.PLAIN), info)
	else:
		b._m.quad(&"facade", cls, p, uv, Color(c, b.PLAIN), info)


## The seed of its walls says how its siding is laid, too.
func dressed() -> float:
	return seed_v + 1000.0 * int(home.dress)


## Roof over a gable that looks along `out`: profile = [m from the middle, m up] from the wall to the ridge. at: the middle, at the top of the walls.
func _gabled(at: Vector3, out: Vector3, long: float, profile: Array[Vector2], eave: float, ends: Array, c: Color) -> void:
	var side := Vector3.UP.cross(out)
	var wall := "siding" if home.gable != "" else String(s.wall)
	for e: float in ends:
		var f := at + out * long * e
		for k: float in [-1.0, 1.0]:
			for i in profile.size() - 1:
				var a := f + side * k * profile[i].x + Vector3.UP * profile[i].y
				var z := f + side * k * profile[i + 1].x + Vector3.UP * profile[i + 1].y
				_face([f, a, z] as Array[Vector3], out * e, c, wall)
	var reach := long + RAKE
	var tail := profile[0] + (profile[0] - profile[1]) / (profile[0].x - profile[1].x) * eave
	for k: float in [-1.0, 1.0]:
		for i in profile.size() - 1:
			var lo := at + side * k * (tail.x if i == 0 else profile[i].x) + Vector3.UP * ((tail.y if i == 0 else profile[i].y) + 0.05)
			var hi := at + side * k * profile[i + 1].x + Vector3.UP * (profile[i + 1].y + 0.05)
			_sheet([lo - out * reach, hi - out * reach, hi + out * reach, lo + out * reach] as Array[Vector3], out, lo)


func roof() -> void:
	var pitch := float(home.pitch)
	var eave := float(home.eave)
	var top := _at(0.0, h, 0.0)
	match String(home.form):
		"front": _gabled(top, n, half, [Vector2(w, 0.0), Vector2(0.0, w * pitch)] as Array[Vector2], eave, [1.0, -1.0], up_tint)
		"barn": _gabled(top, n, half, _barn(), eave, [1.0, -1.0], up_tint)
		"side": _gabled(top, right, w, [Vector2(half, 0.0), Vector2(0.0, half * pitch)] as Array[Vector2], eave, [1.0, -1.0], tint)
		"hip":
			var a := w + eave
			var d := half + eave
			var low := -eave * pitch + 0.05
			var high := minf(w, half) * pitch + 0.05
			var ru := maxf(w - half, 0.0)
			var rz := maxf(half - w, 0.0)
			for k: float in [-1.0, 1.0]:
				_sheet(_corners([_at(-a, h + low, d * k), _at(-ru, h + high, rz * k), _at(ru, h + high, rz * k), _at(a, h + low, d * k)]), right, _at(0, h + low, d * k))
				_sheet(_corners([_at(a * k, h + low, -d), _at(ru * k, h + high, -rz), _at(ru * k, h + high, rz), _at(a * k, h + low, d)]), n, _at(a * k, h + low, 0))
		"shed":
			var high := half * 2.0 * pitch
			_face([_at(-w, h, half), _at(-w, h + high, half), _at(w, h + high, half), _at(w, h, half)] as Array[Vector3], n, up_tint, String(s.wall))
			for k: float in [-1.0, 1.0]:
				_face([_at(w * k, h, -half), _at(w * k, h, half), _at(w * k, h + high, half)] as Array[Vector3], right * k, tint, String(s.wall))
			var z := half + 0.9
			var y0 := h - eave * pitch + 0.06
			var y1 := h + high + 0.9 * pitch + 0.06
			_sheet([_at(-w - eave, y0, -half - eave), _at(-w - eave, y1, z), _at(w + eave, y1, z), _at(w + eave, y0, -half - eave)] as Array[Vector3], right, _at(0, y0, -half - eave))
	for x: float in crossings():
		_cross(x)


## Without the two that lie on one spot, where a hip has no ridge.
static func _corners(p: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for q: Vector3 in p:
		if out.is_empty() or out[-1].distance_to(q) > 0.05:
			out.append(q)
	return out


## What src/interiors/loft.gd has to know of the roof, {} = nobody could stand under it. base: m the walls are high over the floor inside.
static func loft(p: Dictionary, floors: int, base: float) -> Dictionary:
	var h: Dictionary = p.home
	if family(p) == "flats":
		return {}
	var out := {}
	if floors >= 3:
		out = {"form": "full"}
	elif h.form in ["front", "side", "hip", "barn"]:
		var body: Dictionary = h.body
		out = {"form": h.form, "w": snappedf(body.w, 0.001), "half": snappedf(float(body.deep) * 0.5, 0.001), "pitch": h.pitch, "base": base}
	if not out.is_empty():
		h.loft = out
	return out


## Where the small gables over the front stand: only on a roof that slopes toward the street.
func crossings() -> Array:
	if not String(home.form) in ["side", "hip"]:
		return []
	match int(home.cross):
		1: return [home.side * w * (0.38 if home.turret else -0.46)]
		2: return [-w * 0.5, w * 0.5]
		3: return [-w * 0.66, 0.0, w * 0.66]
	return []


func _cross_half() -> float:
	return [0.0, minf(w * 0.44, 2.7), minf(w * 0.36, 2.2), w * 0.24][int(home.cross)]


func _cross_pitch() -> float:
	return minf(maxf(float(home.pitch) * 1.05, 0.6), rise() * 0.94 / _cross_half())


func _cross(x: float) -> void:
	var g := _cross_half()
	var pitch := float(home.pitch)
	var steep := _cross_pitch()
	var high := g * steep
	var z := half + 0.03
	_face([_at(x - g, h, z), _at(x, h + high, z), _at(x + g, h, z)] as Array[Vector3], n, up_tint, "siding" if home.gable != "" else String(s.wall))
	var e := 0.28
	for k: float in [-1.0, 1.0]:
		var lo := h - e * steep + 0.06
		var u := x + k * (g + e)
		_sheet([_at(u, lo, half + RAKE), _at(x, h + high + 0.06, half + RAKE), _at(x, h + high + 0.06, half - high / pitch), _at(u, lo, half + e * steep / pitch)] as Array[Vector3], n, _at(u, lo, half))


## Everything that only shows from near.
func dress(floors: int, gh: float, fh: float, garage_side: float) -> void:
	var form := String(home.form)
	var pitch := float(home.pitch)
	var eave := float(home.eave)
	var white := trim
	var tall := h - 0.55
	for k: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			if String(s.wall) != "brick":
				var sides: Array[Vector3] = [Vector3.RIGHT * k, Vector3.BACK * e]
				var from := gh if s.has("lower") else 0.42
				_wood(Vector3(0.16, h - from, 0.16), _put(k * (w - 0.045), (h + from) * 0.5, e * (half - 0.045)), white, sides, C.BUILDINGS)
		b._trim(Vector3(0.08, FOOT, half * 2.0 + 0.08), _put(k * w, 0.42 - FOOT * 0.5, 0.0), FOOTING, seed_v)
	b._trim(Vector3(w * 2.0 + 0.08, FOOT, 0.05), _put(0.0, 0.42 - FOOT * 0.5, half), FOOTING, seed_v, C.PROPS)
	var behind: Array[Vector3] = [Vector3.FORWARD, Vector3.UP]
	b._m.box(&"facade", C.BUILDINGS, Vector3(w * 2.0 + 0.08, FOOT, 0.08), _put(0.0, 0.42 - FOOT * 0.5, -half), Color(FOOTING, b.PLAIN), Vector2(float(b.WALL.concrete), seed_v), behind)
	if floors > 1:                     # a board between the floors, where the wall changes
		for e: float in [-1.0, 1.0] if s.has("lower") else [1.0]:
			_wood(Vector3(w * 2.0 + 0.1, 0.2, 0.07), _put(0.0, gh, e * (half + 0.02)), white, BOARD if e > 0.0 else UPRIGHT)
	_edges(form, pitch, eave, white)
	if form in ["front", "barn"]:
		if home.gable != "" or r.randf() < 0.6:
			_wood(Vector3(w * 2.0 - 0.12, 0.2, 0.06), _put(0.0, h - 0.09, half + 0.02), white, BOARD, C.BUILDINGS)
		_in_gable(0.0, w, rise(), half)
	for x: float in crossings():
		_in_gable(x, _cross_half(), _cross_half() * _cross_pitch(), half + 0.03)
		_rakes(x, _cross_half(), _cross_pitch(), 0.28)
	if form == "shed":
		var many := maxi(roundi(w / 1.3), 2)
		var high := rise()
		if high > 1.1:
			for i in many:
				_window((i + 0.5) / many * 2.0 * w - w, h + high * 0.52, half, Vector2(w * 2.0 / many - 0.5, minf(high - 0.7, 0.8)), false)
	_dormers(pitch)
	if home.bay:
		_bay(floors, gh, fh)
	if home.shutters:
		_shutters(floors, gh, fh)
	if home.timber:
		_timber(floors, gh)
	if home.turret:
		_turret(gh)
	_sides(gh, garage_side)
	if home.chimney:
		_chimney(garage_side)
	if form != "flat":
		var u: float = home.side * w * 0.4
		b._drum(&"paint", _at(u, h + over(u, -half * 0.4) - 0.15, -half * 0.4), 0.05, 0.05, 0.6, Color(0.25, 0.25, 0.25))


## Boards and gutters along the edges of the roof, and the cap on its ridge.
func _edges(form: String, pitch: float, eave: float, white: Color) -> void:
	var gutter := func(size: Vector3, xf: Transform3D) -> void: _wood(size, xf, white * 0.9, Merge.SIDES, C.BUILDINGS)
	var pipe := func(u: float, z: float) -> void:
		var long := h - eave * pitch - 0.35
		_wood(Vector3(0.07, long, 0.07), _put(u, long * 0.5, z), white * 0.9, UPRIGHT)
	var low := h - eave * pitch - 0.03
	match form:
		"front", "barn":
			var fall: float = pitch if form == "front" else 1.75
			if form == "front":
				_rakes(0.0, w, pitch, eave)
			else:
				var p := _barn()
				for k: float in [-1.0, 1.0]:
					for e: float in [-1.0, 1.0]:
						_rake(Vector2(k * (w + eave), -eave * fall), Vector2(k * p[1].x, p[1].y), e, 0.0)
						_rake(Vector2(k * p[1].x, p[1].y), Vector2(0.0, p[2].y), e, 0.0)
			for k: float in [-1.0, 1.0]:
				gutter.call(Vector3(0.12, 0.11, half * 2.0 + 0.9), _put(k * (w + eave + 0.05), h - eave * fall - 0.03, 0.0))
				pipe.call(k * (w + 0.06), half - 0.25)
			_wood(Vector3(0.26, 0.05, half * 2.0 + 0.9), _put(0.0, h + rise() + 0.06, 0.0), roof_tint * 0.6, BOARD, C.BUILDINGS)
		"side":
			var lean := atan(pitch)
			for k: float in [-1.0, 1.0]:
				gutter.call(Vector3(w * 2.0 + 0.9, 0.11, 0.12), _put(0.0, low, k * (half + eave + 0.05)))
				pipe.call(k * (w - 0.1), half + 0.06)
				for e: float in [-1.0, 1.0]:       # up the two gables
					var long := Vector2(half + eave, (half + eave) * pitch).length()
					var by := Basis(Vector3.RIGHT, e * lean)
					_wood(Vector3(0.05, 0.22, long), Transform3D(turn * by, _at(k * (w + RAKE), h + (half - eave) * 0.5 * pitch - 0.04, e * (half + eave) * 0.5)), white, Merge.SIDES, C.BUILDINGS)
			_wood(Vector3(w * 2.0 + 0.9, 0.05, 0.26), _put(0.0, h + rise() + 0.06, 0.0), roof_tint * 0.6, UPRIGHT + ([Vector3.UP] as Array[Vector3]), C.BUILDINGS)
		"hip":
			for k: float in [-1.0, 1.0]:
				gutter.call(Vector3(w * 2.0 + eave * 2.0 + 0.1, 0.13, 0.1), _put(0.0, low, k * (half + eave + 0.02)))
				gutter.call(Vector3(0.1, 0.13, half * 2.0 + eave * 2.0), _put(k * (w + eave + 0.02), low, 0.0))
				pipe.call(k * (w - 0.1), half + 0.06)
		"shed":
			var high := half * 2.0 * pitch
			_wood(Vector3(w * 2.0 + eave * 2.0, 0.24, 0.06), _put(0.0, h + high + 0.9 * pitch - 0.03, half + 0.9), white, Merge.SIDES, C.BUILDINGS)
			var long := Vector2(half * 2.0 + eave + 0.9, (half * 2.0 + eave + 0.9) * pitch).length()
			for k: float in [-1.0, 1.0]:
				_wood(Vector3(0.06, 0.22, long), Transform3D(turn * Basis(Vector3.RIGHT, -atan(pitch)), _at(k * (w + eave), h + (half * 2.0 + 0.9 - eave) * 0.5 * pitch - 0.02, (0.9 - eave) * 0.5)), white, Merge.SIDES, C.BUILDINGS)
			gutter.call(Vector3(w * 2.0 + eave * 2.0, 0.11, 0.12), _put(0.0, h - eave * pitch, -half - eave - 0.05))


## The boards along the slopes of a gable of half width g at x. Only the main one has a back.
func _rakes(x: float, g: float, pitch: float, eave: float) -> void:
	for k: float in [-1.0, 1.0]:
		for e: float in ([-1.0, 1.0] if x == 0.0 and g == w else [1.0]):
			_rake(Vector2(x + k * (g + eave), -eave * pitch), Vector2(x, g * pitch), e, 0.0 if g == w else 0.01)


## a, z: [u, m over the walls].
func _rake(a: Vector2, z: Vector2, e: float, out: float) -> void:
	var d := z - a
	if d.x < 0.0:
		d = -d
	var by := Basis(Vector3.BACK, d.angle())
	var c := (a + z) * 0.5
	_wood(Vector3(d.length(), 0.22, 0.05), Transform3D(turn * by, _at(c.x, h + c.y - 0.04, e * (half + RAKE + out))), trim, Merge.SIDES, C.BUILDINGS)


## Something in a gable of half width g: a vent, a window, two of them, or scalloped shingles with a sunburst.
func _in_gable(x: float, g: float, high: float, z: float) -> void:
	var which := r.randi() % 5
	var y := h + high * 0.38
	if home.timber:
		for k: float in [-0.5, 0.0, 0.5]:
			_wood(Vector3(0.16, high * (1.0 - absf(k)) - 0.05, 0.04), _put(x + k * g, h + high * (1.0 - absf(k)) * 0.5, z + 0.02), trim, BOARD, C.BUILDINGS)
		_wood(Vector3(g * 1.1, 0.16, 0.045), _put(x, h + high * 0.42, z + 0.02), trim, BOARD, C.BUILDINGS)
		return
	if high < 1.5 or which == 0:
		var size := Vector2(0.6, 0.8) if high > 1.6 else Vector2(0.7, 0.36)
		_wood(Vector3(size.x, size.y, 0.07), _put(x, y, z + 0.02), trim, BOARD, C.BUILDINGS)
		_wood(Vector3(size.x - 0.16, size.y - 0.16, 0.03), _put(x, y, z + 0.055), trim * 0.35, FRONT)
	elif which < 3 or g < 2.4:
		_window(x, y, z, Vector2(0.8, minf(1.15, high * 0.45)), true)
	else:
		for k: float in [-1.0, 1.0]:
			_window(x + k * 0.6, y, z, Vector2(0.75, minf(1.15, high * 0.45)), true)
	if home.scallops:                  # turned work in the peak
		var top := h + high
		_wood(Vector3(0.09, high * 0.3, 0.09), _put(x, top - high * 0.15, z + RAKE - 0.08), trim, UPRIGHT)
		_wood(Vector3(g * 0.62, 0.09, 0.07), _put(x, top - high * 0.29, z + RAKE - 0.08), trim, BOARD)
		for k: float in [-1.0, 1.0]:
			_wood(Vector3(g * 0.28, 0.06, 0.05), Transform3D(turn * Basis(Vector3.BACK, k * 0.9), _at(x + k * g * 0.13, top - high * 0.17, z + RAKE - 0.08)), trim, BOARD)
	elif g == w and home.form == "front" and home.posts == "pier":      # braces under the eaves
		for k: float in [-0.72, 0.72]:
			var at := _at(k * w, h + high * (1.0 - absf(k)) - 0.32, half)
			_wood(Vector3(0.12, 0.12, 0.45), Transform3D(turn, at + n * 0.22 + Vector3.UP * 0.12), trim * 0.9)
			_wood(Vector3(0.09, 0.09, 0.52), Transform3D(turn * Basis(Vector3.RIGHT, -0.8), at + n * 0.19 - Vector3.UP * 0.10), trim * 0.9)


## A window by itself with a frame, on the wall at z facing the street, or on a side: out = which way.
func _window(u: float, y: float, z: float, size: Vector2, cross: bool, by: Basis = Basis()) -> void:
	var xf := Transform3D(turn * by, _at(u, y, z))
	_wood(Vector3(size.x + 0.2, size.y + 0.2, 0.08), xf.translated_local(Vector3(0, 0, 0.02)), trim, BOARD, C.BUILDINGS)
	b._pane(Vector3(size.x, size.y, 0.04), xf.translated_local(Vector3(0, 0, 0.055)), r.randf() < 0.35, ["study", "bedroom", "kitchen", "living_small"][r.randi() % 4], r.randi() % 8, Vector2(3.4, 2.7), Vector2(0.0, 1.45))
	if cross:
		_wood(Vector3(size.x, 0.045, 0.05), xf.translated_local(Vector3(0, 0, 0.065)), trim, FRONT)
	_wood(Vector3(size.x + 0.34, 0.07, 0.16), xf.translated_local(Vector3(0, -size.y * 0.5 - 0.12, 0.07)), trim, BOARD)


func _dormers(pitch: float) -> void:
	var many := int(home.dormers)
	if many == 0 or not String(home.form) in ["side", "hip"] or not crossings().is_empty():
		return
	var g := 0.85
	var z := half * 0.62
	var foot := h + over(0.0, z)
	var y1 := foot + minf(1.3, (z - 0.25) * pitch)
	var high := y1 - foot
	if high < 0.8:
		return
	for i in many:
		var x := (i - (many - 1) * 0.5) * (w * 1.05 if many == 2 else 0.0)
		_face([_at(x - g, foot, z), _at(x - g, y1, z), _at(x + g, y1, z), _at(x + g, foot, z)] as Array[Vector3], n, up_tint, "siding", C.BUILDINGS)
		var peak := g * 0.75
		_face([_at(x - g, y1, z), _at(x, y1 + peak, z), _at(x + g, y1, z)] as Array[Vector3], n, up_tint, "siding", C.BUILDINGS)
		for k: float in [-1.0, 1.0]:
			_face([_at(x + k * g, foot, z), _at(x + k * g, y1, z), _at(x + k * g, y1, z - high / pitch)] as Array[Vector3], right * k, up_tint, "siding", C.BUILDINGS)
			var u := x + k * (g + 0.2)
			var lo := y1 - 0.15 + 0.05
			_sheet([_at(u, lo, z + 0.25), _at(x, y1 + peak + 0.05, z + 0.25), _at(x, y1 + peak + 0.05, maxf(z - (high + peak) / pitch, 0.0)), _at(u, lo, z - high / pitch)] as Array[Vector3], n, _at(u, lo, z), true, C.BUILDINGS)
		_window(x, foot + high * 0.52, z, Vector2(0.95, high * 0.72), true)


func _shutters(floors: int, gh: float, fh: float) -> void:
	var l: Array = b._layouts[s.windows]
	var c: Color = b_lin(["2c3a30", "2a3444", "5a2a24", "26282a", "4a4a3a"][r.randi() % 5])
	var count := maxi(roundi(w * 2.0 / float(l[0])), 1)
	var wide := float(l[2]) * w * 2.0 / (count * float(l[0]))
	if w * 2.0 / count - wide * 2.0 < 0.9:
		return
	for f in floors - 1:
		for i in count:
			var u := (i + 0.5) / count * 2.0 * w - w
			if absf(u - _bay_at) < 1.9 and f == 0:
				continue
			for k: float in [-1.0, 1.0]:
				_wood(Vector3(0.36, float(l[3]) * 2.0 + 0.1, 0.05), _put(u + k * (wide + 0.30), gh + (f + 0.5) * fh, half + 0.02), c, BOARD)


## Dark boards over plaster.
func _timber(floors: int, gh: float) -> void:
	if floors < 2:
		return
	for z: float in [1.0, -1.0]:
		var count := maxi(roundi(w * 2.0 / float((b._layouts[s.windows] as Array)[0])), 1)
		for i in count + 1:
			var u := clampf(float(i) / count * 2.0 * w - w, -w + 0.1, w - 0.1)
			_wood(Vector3(0.15, h - gh, 0.045), _put(u, (h + gh) * 0.5, z * (half + 0.02)), trim, UPRIGHT)
			if (i == 0 or i == count) and z > 0.0:
				_wood(Vector3(0.12, 1.5, 0.04), Transform3D(turn * Basis(Vector3.BACK, 0.45 if i == 0 else -0.45), _at(u + (0.32 if i == 0 else -0.32), gh + 0.75, half + 0.015)), trim, UPRIGHT)
		_wood(Vector3(w * 2.0, 0.17, 0.05), _put(0.0, h - 0.1, z * (half + 0.02)), trim, BOARD)


## A tower on the corner away from the door. The quarter of it that would stand in the rooms isn't there.
func _turret(gh: float) -> void:
	var k := -float(home.side)
	var c := _at(k * w, 0.0, half)
	var wide := 1.55
	var top := h + 0.9
	var layout: Array = b._layouts["cottage"]
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var out := turn * Vector3(cos(a), 0.0, sin(a))
		var local := Vector2(cos(a) * k, sin(a))
		var face := wide * sin(PI / 8.0)
		var at := c + out * wide * cos(PI / 8.0)
		if local.x > 0.0 or local.y > 0.0:
			b._wall(at, out, face, -1.0, gh, tint.darkened(0.06), String(s.wall), dressed(), "", 0.0, C.ALWAYS)
			b._wall(at, out, face, gh, gh + float(layout[1]), tint, String(s.wall), dressed(), "cottage", gh, C.ALWAYS)
			if gh > 3.0:
				_wood(Vector3(0.62, 1.5, 0.07), Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at + Vector3.UP * 1.85), trim)
				b._pane(Vector3(0.46, 1.34, 0.04), Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at + Vector3.UP * 1.85 + out * 0.035), i % 3 == 0, "living_small", 3, Vector2(3.4, 2.7), Vector2(0.0, 1.45))
		b._wall(at, out, face, gh + float(layout[1]), top, up_tint, String(s.wall), dressed(), "", 0.0, C.ALWAYS)
		var side := Vector3.UP.cross(out)
		var r0 := wide + 0.3
		var lo := c + out * r0 * cos(PI / 8.0) + Vector3.UP * (top - 0.02)
		_sheet([lo - side * r0 * sin(PI / 8.0), c + Vector3.UP * (top + 2.9), lo + side * r0 * sin(PI / 8.0)] as Array[Vector3], side, lo)
	_wood(Vector3(0.06, 0.7, 0.06), Transform3D(turn, c + Vector3.UP * (top + 3.1)), DARK, UPRIGHT)


## Windows on the ground floor to the sides, where neighbors look in, and a chimney now and then.
func _sides(gh: float, garage_side: float) -> void:
	for k: float in [-1.0, 1.0]:
		for z: float in [half * 0.45, -half * 0.45]:
			if k == garage_side and z < 0.0 or home.turret and k == -home.side and z > half - 2.4:
				continue
			_window(k * w, 0.51 + 1.45, z + r.randf_range(-0.5, 0.5), Vector2(1.0, 1.2) if r.randf() < 0.6 else Vector2(0.7, 0.7), true, Basis(Vector3.UP, k * PI * 0.5))


func _chimney(garage_side: float) -> void:
	var brick := b_lin(["7a4a3a", "6b4038", "8a6a55", "75706a"][r.randi() % 4])
	var peak := h + rise()
	if home.form == "side" and r.randf() < 0.6:      # up the outside of a gable
		var k: float = -garage_side if garage_side != 0.0 else home.side
		var top := peak + 0.7
		b._trim(Vector3(0.6, 2.8, 1.5), _put(k * (w + 0.3), 1.2, 0.0), brick, seed_v, C.BUILDINGS, "brick")
		b._trim(Vector3(0.55, top - 2.4, 0.85), _put(k * (w + 0.27), (top + 2.4) * 0.5, 0.0), brick, seed_v, C.BUILDINGS, "brick")
		b._trim(Vector3(0.7, 0.12, 1.0), _put(k * (w + 0.27), top, 0.0), Color(0.32, 0.31, 0.29), seed_v)
		return
	var u: float = home.side * w * r.randf_range(0.12, 0.5)
	var z := half * r.randf_range(-0.55, 0.1)
	var foot := h + over(u, z) - 0.6
	var top := peak + 0.75
	if home.has("loft") and home.loft.form != "full":      # one meets it in there
		home.loft.stack = [snappedf(u, 0.01), snappedf(z - half, 0.01), [snappedf(brick.r, 0.001), snappedf(brick.g, 0.001), snappedf(brick.b, 0.001)]]
	b._trim(Vector3(0.72, top - foot, 0.56), _put(u, (top + foot) * 0.5, z), brick, seed_v, C.BUILDINGS, "brick")
	b._trim(Vector3(0.86, 0.12, 0.70), _put(u, top, z), Color(0.32, 0.31, 0.29), seed_v)
	b._drum(&"paint", _at(u, top + 0.05, z), 0.13, 0.11, 0.34, Color(0.33, 0.14, 0.08))


# ------------------------------------------------------------------------------------------------------------- the front
## The porch, on whose floor one steps out of the door. at: the middle of the front on the ground. step_up: m its floor lies up.
func make_porch(at: Vector3, door: float, step_up: float, gh: float) -> void:
	var p := porch(home, w, door)
	var out := float(p[0])
	if out == 0.0:
		return
	var z0 := (at - mid).dot(n)
	var a := float(p[1])
	var e := float(p[2])
	var wide := e - a
	var c := (a + e) * 0.5
	var kind := String(home.porch)
	var wall: String = s.get("lower", s.wall)
	var stone := kind == "slab" or kind == "portico" or wall == "brick"
	# The floor.
	b._trim(Vector3(wide, 0.95, out), _put(c, step_up - 0.08 - 0.475, z0 + out * 0.5), FOOTING * (1.2 if stone else 0.8), seed_v, C.BUILDINGS)
	b._m.box(&"concrete" if stone else &"planks", C.BUILDINGS, Vector3(wide + 0.1, 0.08, out + 0.05), _put(c, step_up - 0.04, z0 + out * 0.5 + 0.02), Color(0.75, 0.74, 0.7) if stone else Color(0.7, 0.68, 0.64))
	var under := 2.86                  # m up, the beam the roof lies on
	var posts: Array = []
	if kind == "slab":
		posts = [a + 0.12 if home.side > 0.0 else e - 0.12]
	elif kind == "portico":
		posts = [a + 0.2, e - 0.2]
	else:
		var many := maxi(roundi(wide / 2.7), 1)
		for i in many + 1:
			var u := lerpf(a + 0.16, e - 0.16, float(i) / many)
			if absf(u - door) < 1.05:  # not in front of the door
				u = door + 1.05 * (1.0 if u >= door else -1.0)
			if u > a + 0.1 and u < e - 0.1 and posts.all(func(q: float) -> bool: return absf(q - u) > 0.5):
				posts.append(u)
	var z := z0 + out - 0.16
	for u: float in posts:
		_post(u, z, step_up, under, kind == "slab")
	if kind == "slab":
		_wood(Vector3(wide + 0.3, 0.2, out + 0.35), _put(c, under + 0.1, z0 + out * 0.5 + 0.17), trim, BOARD, C.BUILDINGS)
		return
	_wood(Vector3(wide, 0.2, 0.16), _put(c, under + 0.0, z), trim, BOARD, C.BUILDINGS)
	if kind == "portico":
		var g := wide * 0.5 + 0.12
		var top := Vector3.UP * (under + 0.1) + mid + right * c
		var high := g * 0.42
		_face([top - right * g + n * (z + 0.1), top + Vector3.UP * high + n * (z + 0.1), top + right * g + n * (z + 0.1)] as Array[Vector3], n, trim * 1.1, "siding", C.BUILDINGS)
		for k: float in [-1.0, 1.0]:
			_wood(Vector3(0.14, 0.18, out - 0.2), _put(c + k * (wide * 0.5 - 0.12), under + 0.01, z0 + out * 0.5 - 0.1), trim, BOARD)
			var lo := top + right * k * (g + 0.15) - Vector3.UP * 0.02
			var hi := top + Vector3.UP * (high + 0.05)
			_sheet([lo + n * z0, hi + n * z0, hi + n * (z + 0.3), lo + n * (z + 0.3)] as Array[Vector3], n, lo, true, C.BUILDINGS)
	else:
		var y0 := under + 0.08
		var y1 := minf(gh - 0.02, 3.42)
		var far := z + 0.42
		_sheet([_at(a - 0.2, y0, far), _at(a - 0.2, y1, z0), _at(e + 0.2, y1, z0), _at(e + 0.2, y0, far)] as Array[Vector3], right, _at(c, y0, far), true, C.BUILDINGS)
		_wood(Vector3(wide + 0.44, 0.13, 0.08), _put(c, y0 - 0.02, far), trim, BOARD, C.BUILDINGS)
		for k: float in [a, e]:
			_face([_at(k, under, z0), _at(k, y1 - 0.02, z0), _at(k, under, z)] as Array[Vector3], right * (1.0 if k == e else -1.0), tint, "siding", C.BUILDINGS)
	if home.rail == "none":
		return
	var stops: Array = posts.duplicate()
	stops.sort()
	for i in stops.size() - 1:         # not across the steps
		if float(stops[i]) < door - 0.2 and float(stops[i + 1]) > door + 0.2:
			_rail(door + 1.0, float(stops[i + 1]), z, step_up)
			_rail(float(stops[i]), door - 1.0, z, step_up)
		else:
			_rail(float(stops[i]), float(stops[i + 1]), z, step_up)
	for k: float in [a, e]:
		_rail(-(out - 0.2) * 0.5, (out - 0.2) * 0.5, 0.0, step_up, Transform3D(turn * Basis(Vector3.UP, PI * 0.5), _at(k + (0.12 if k == a else -0.12), 0.0, z0 + out * 0.5)))


func _post(u: float, z: float, foot: float, top: float, plain: bool) -> void:
	var tall := top - foot
	if plain:
		_wood(Vector3(0.12, tall, 0.12), _put(u, foot + tall * 0.5, z), trim, UPRIGHT, C.BUILDINGS)
		return
	match String(home.posts):
		"pier":                        # a short fat post on a pier
			var stone: Color = [b_lin("7a5a4c"), b_lin("8a8578"), tint][int(home.hedge * 2.99)]
			b._trim(Vector3(0.52, 1.1, 0.42), _put(u, foot + 0.45, z), stone, seed_v, C.BUILDINGS, "brick" if home.hedge < 0.34 else ("concrete" if home.hedge < 0.67 else "siding"))
			_wood(Vector3(0.6, 0.07, 0.5), _put(u, foot + 1.02, z), trim, BOARD)
			_wood(Vector3(0.28, tall - 1.05, 0.26), _put(u, foot + 1.05 + (tall - 1.05) * 0.5, z), trim, UPRIGHT, C.BUILDINGS)
		"round":
			b._drum(&"paint", _at(u, foot, z), 0.11, 0.09, tall, trim)
			_wood(Vector3(0.28, 0.1, 0.28), _put(u, foot + 0.05, z), trim, BOARD)
			_wood(Vector3(0.28, 0.1, 0.28), _put(u, top - 0.12, z), trim, BOARD)
		_:
			_wood(Vector3(0.15, tall, 0.15), _put(u, foot + tall * 0.5, z), trim, UPRIGHT, C.BUILDINGS)


## Between two posts, from u0 to u1.
func _rail(u0: float, u1: float, z: float, foot: float, xf: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)) -> void:
	var long := u1 - u0
	if long < 0.35:
		return
	if xf.basis.x == Vector3.ZERO:
		xf = _put(0.0, 0.0, z)
	var c := (u0 + u1) * 0.5
	if home.rail == "knee":
		b._trim(Vector3(long, 0.72, 0.12), xf.translated_local(Vector3(c, foot + 0.36, 0.0)), tint, dressed(), C.BUILDINGS, "siding")
		_wood(Vector3(long, 0.06, 0.2), xf.translated_local(Vector3(c, foot + 0.75, 0.0)), trim, Merge.SIDES)
		return
	_wood(Vector3(long, 0.07, 0.09), xf.translated_local(Vector3(c, foot + 0.92, 0.0)), trim, Merge.SIDES)
	if home.rail == "bars":
		for y: float in [0.25, 0.47, 0.69]:
			_wood(Vector3(long, 0.05, 0.03), xf.translated_local(Vector3(c, foot + y, 0.0)), trim, Merge.SIDES)
		return
	_wood(Vector3(long, 0.06, 0.05), xf.translated_local(Vector3(c, foot + 0.12, 0.0)), trim, Merge.SIDES)
	b._m.block(Vector3(long, 0.9, 0.06), xf.translated_local(Vector3(c, foot + 0.46, 0.0)), Merge.Kind.WOOD)
	var many := maxi(roundi(long / 0.19), 1)
	for i in many:
		var at := xf.translated_local(Vector3(u0 + (i + 0.5) / many * long, foot + 0.52, 0.0))
		b._m.box(&"glow", C.PROPS, Vector3(0.05, 0.76, 0.05), at, trim * 0.92, Vector2.ZERO, [Vector3.BACK, Vector3.FORWARD] as Array[Vector3])


## A bay window upstairs, on the side away from the door. The real windows downstairs leave no room for one.
func _bay(floors: int, gh: float, fh: float) -> void:
	if floors < 2 or home.turret:
		return
	const OUT := 0.7
	var count := maxi(roundi(w * 2.0 / float((b._layouts[s.windows] as Array)[0])), 1)
	var each := w * 2.0 / count
	_bay_at = clampf(-home.side * (w - each * (1.0 if count > 3 else 0.5)), -w + 1.4, w - 1.4)      # over two windows, or one
	var u := _bay_at
	var low := gh + 0.12
	var top := gh + fh - 0.3
	var z := half
	for k: float in [-1.0, 0.0, 1.0]:
		var a := Vector2(u - 0.75, z + OUT) if k == 0.0 else Vector2(u + k * 0.75, z + OUT)
		var e := Vector2(u + 0.75, z + OUT) if k == 0.0 else Vector2(u + k * 1.3, z)
		var c := (a + e) * 0.5
		var out := (turn * Vector3(k * OUT, 0.0, 0.55)).normalized() if k != 0.0 else n
		var foot := _at(c.x, 0.0, c.y)
		var long := a.distance_to(e) * 0.5
		b._wall(foot, out, long, low, top, up_tint, "siding" if home.gable != "" else String(s.wall), dressed(), "", 0.0, C.BUILDINGS)
		var by := Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), foot + Vector3.UP * (low + top) * 0.5)
		_wood(Vector3(long * 2.0 - 0.04, 1.65, 0.05), by, trim)
		b._pane(Vector3(long * 2.0 - 0.24, 1.4, 0.03), by.translated_local(Vector3(0, 0, 0.03)), home.hedge > 0.5, "bedroom", int(home.hedge * 7.9), Vector2(3.4, 2.7), Vector2(k * 0.9, 1.45))
		var side := Vector3.UP.cross(out) * (long + 0.08)
		var lip := foot + out * 0.12
		_sheet([lip - side + Vector3.UP * top, _at(u, top + 0.42, z), lip + side + Vector3.UP * top] as Array[Vector3], Vector3.UP.cross(out), lip + Vector3.UP * top, true, C.BUILDINGS)
		_face([lip - side + Vector3.UP * low, _at(u, low - 0.3, z), lip + side + Vector3.UP * low] as Array[Vector3], (out + Vector3.DOWN).normalized(), trim, "siding", C.BUILDINGS)


# ------------------------------------------------------------------------------------------------------------- the garage
## Behind where the car stands, up against the house. g: {z (world), half, d: m from the sidewalk}, from src/bake/city.gd.
func garage(g: Dictionary, front: Vector3, ground: Callable) -> void:
	var o: Vector3 = b._o
	var u := (float(g.z) - (mid.z + o.z)) * right.z
	var z := half - (float(g.d) - float(home.back))
	var gw := float(g.half)
	var at := _at(u, 0.0, z)
	var y := float(ground.call(at.x + o.x, at.z + o.z)) - o.y - mid.y
	var back := _at(u, 0.0, z - GARAGE_DEEP)
	var y2 := float(ground.call(back.x + o.x, back.z + o.z)) - o.y - mid.y
	var top := maxf(y, y2) + 2.75
	var wall := String(s.wall)
	for k in 4:
		var d: Vector3 = [n, right, -n, -right][k]
		var c := _at(u, 0.0, z - GARAGE_DEEP * 0.5) + d * (GARAGE_DEEP * 0.5 if k % 2 == 0 else gw)
		b._wall(c, d, gw if k % 2 == 0 else GARAGE_DEEP * 0.5, minf(y, y2) - 0.8, top, tint, wall, dressed(), "", 0.0, C.BUILDINGS)
	var keep := [mid, h, half, w]
	if String(home.form) in ["flat", "shed"]:
		_wood(Vector3(gw * 2.0 + 0.4, 0.2, GARAGE_DEEP + 0.6), _put(u, top + 0.1, z - GARAGE_DEEP * 0.5 + 0.1), trim, Merge.SIDES, C.BUILDINGS)
	else:
		var pitch := clampf(float(home.pitch), 0.35, 0.8)
		var here := _at(u, top, z - GARAGE_DEEP * 0.5)
		for e: float in [-1.0, 1.0]:
			_face([here + n * e * GARAGE_DEEP * 0.5 - right * gw, here + n * e * GARAGE_DEEP * 0.5 + Vector3.UP * gw * pitch, here + n * e * GARAGE_DEEP * 0.5 + right * gw] as Array[Vector3], n * e, up_tint, wall, C.BUILDINGS)
			var lo := here + right * e * (gw + 0.25) + Vector3.UP * (0.05 - 0.25 * pitch)
			var hi := here + Vector3.UP * (gw * pitch + 0.05)
			var long := n * (GARAGE_DEEP * 0.5 + 0.3)
			_sheet([lo - long, hi - long, hi + long, lo + long] as Array[Vector3], n, lo, true, C.BUILDINGS)
		mid = here - Vector3.UP * top
		h = top
		half = GARAGE_DEEP * 0.5 - 0.17
		_rakes(0.001, gw, pitch, 0.25)
	mid = keep[0]
	h = keep[1]
	half = keep[2]
	w = keep[3]
	# The door: panels, and a row of small windows in some.
	var c: Color = trim if home.hedge < 0.5 else [b_lin("5a4030"), b_lin("4a5052"), tint * 0.7][int(home.hedge * 20.0) % 3]
	var wide := minf(gw * 2.0 - 0.6, 4.9)
	var gu: float = clampf(float(g.door) * right.z - mid.z * right.z - o.z * right.z, u - gw + wide * 0.5 + 0.2, u + gw - wide * 0.5 - 0.2)
	_wood(Vector3(wide + 0.24, 2.32, 0.08), _put(gu, y + 1.16, z + 0.02), trim, BOARD, C.BUILDINGS)
	for i in 4:
		_wood(Vector3(wide, 0.52, 0.05), _put(gu, y + 0.29 + i * 0.54, z + 0.06), c * (0.92 + 0.05 * (i % 2)), BOARD, C.BUILDINGS)
	if home.hedge > 0.3:
		var many := maxi(roundi(wide / 0.62), 3)
		for i in many:
			b._glow(Vector3(wide / many - 0.14, 0.26, 0.02), _put(gu + ((i + 0.5) / many - 0.5) * wide, y + 0.29 + 3 * 0.54, z + 0.085), b.GLASS, 0.0)
	b._glow(Vector3(0.16, 0.22, 0.14), _put(gu + wide * 0.5 + 0.24 if gu + wide * 0.5 + 0.4 < u + gw else gu - wide * 0.5 - 0.24, y + 2.0, z + 0.08), Color(1.0, 0.75, 0.45), 2.5)
