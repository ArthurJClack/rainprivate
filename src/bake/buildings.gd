extends RefCounted
## Lots become buildings, plus the halls on the piers and the furniture on the street. What a building looks like comes
## from data/building_styles.json, who rents it from data/brands.json, and every choice from the lot's seed: two bakes
## give the same town. The low version is the bare shell. Every front door is a real one: the wall is open there and at the
## windows beside it, the paving and the ground are cut away under the rooms (`src.holes`), and what is behind it is worked
## out by src/interiors/plan.gd when somebody comes near. Its numbers are in places.rooms. The few whose rooms were made by
## hand (`inside`, data/interiors.json) are in there too, theirs are part of the bake.
##
## facade: UV = (m along, m up), UV2 = (style + 0.5 with windows + what is behind them (window_rooms.gd), seed), COLOR = tint, alpha = (window layout + 1) / 32
## backdrop: what is seen of a room from far away, gone up close, stops nothing
## paint / glow: COLOR = color, UV2.x = how much it shines at night (glow stops nothing, paint does)

const Service := preload("res://src/bake/service.gd")
const ChopShop := preload("res://src/bake/chop_shop.gd")
const Garden := preload("res://src/bake/garden.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Cells := preload("res://src/world/cells.gd")
const Sewers := preload("res://src/world/sewers.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const Structures := preload("res://src/bake/structure_bake.gd")
const StoreRules := preload("res://src/crime/store_rules.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Walls := preload("res://src/interiors/walls.gd")
const Rng := preload("res://src/core/rng.gd")
const DRAINS := 60                 # of 100 basements beside a storm drain that have a door into it
const Windows := preload("res://src/render/window_rooms.gd")
const VFont := preload("res://src/ui/vfont.gd")
const Signs := preload("res://src/bake/sign_kit.gd")
const Scenes := preload("res://src/bake/scenes.gd")
const Grime := preload("res://src/bake/grime.gd")
const Roofs := preload("res://src/bake/roofs.gd")
const Homes := preload("res://src/bake/homes.gd")
const Trades := preload("res://src/core/trades.gd")
const Kit := preload("res://src/render/kit_models.gd")
const C := Merge.Class
const WALL := {"siding": 0.0, "brick": 1.0, "concrete": 2.0, "metal": 3.0, "logs": 4.0, "stucco": 5.0, "roof": 6.0}
const PLAIN := 1.0                 # alpha of a facade without a layout
const PARAPET := 0.9
const PARAPET_OUT := 0.97          # alphas of a facade: the two sides of a parapet with its metal cap
const PARAPET_IN := 0.94
const IRON := Color(0.035, 0.04, 0.042)
## Lamp -> [m its light lands in front of it, half size of the pool, color]
const POOLS := {"lamp_low": [0.0, 6.0, Color(1.0, 0.72, 0.42)]}
const GLASS := Color(0.05, 0.06, 0.065)
const USES := ["shop", "cafe", "bar", "hotel", "offices", "warehouse", "apartments"]
const DOOR_WALL := 1.3             # m to either side of a back door that _rear makes
const STEP_UP := 0.51              # m, the floor of a home
const APART := 150.0               # m between two shops of a chain, at least
const DOOR := 1.16                 # m wide, every front door

static var _styles: Dictionary = {}
static var _layouts: Dictionary = {}
static var _brands: Dictionary = {}
static var _called: Dictionary = {}     # data/trade_names.json
static var _chains: Dictionary = {}     # trade -> the brands with branches in it
static var _names: Dictionary = {}
static var _rooms: Dictionary = {} # data/interiors.json
static var _kit: Dictionary = {}   # furniture key -> {parts, blocks: [[size, middle], ...]}

var src: MapSource
var full: bool
var _tone: Array = []             # [color, wall, seed] of the front being built
var _passage: Array = []             # the one behind the rooms being built: [x, long]
var _lives := 0                    # who is behind the windows of the building being built: Windows.program()
var _glassy: Array = []            # its walls with windows: [Merge, where they begin in it]
var _late_row := 0                 # leave that many rows over the front out for now
var _mouths: Array = []             # sides of the building with a tunnel below the pavement: 1 = right, 3 = left
var _over: Dictionary = {}         # the row of windows over the front being built, if its rooms are real too
var _late: Array = []              # what is painted behind the panes of planned rooms, and the windows over them: known once they are planned
var _dressed: Array = []          # what scenes.gd needs to know about every building
var _planned: Array = []          # rows of places.rooms whose inner doors are still to be hung
var _cells: Dictionary
var _m: Merge                      # the cell being written to, and its corner
var _o := Vector3.ZERO
var _used: Dictionary = {}         # brand -> how many there are
var _signs: Dictionary = {}        # made-up brands: id -> {text, color, look}
var _taken: Dictionary = {}        # names that are on a sign already
var _branches: Dictionary = {}     # chain -> where it has shops


static func _load() -> void:
	if not _styles.is_empty():
		return
	_brands = JSON.parse_string(FileAccess.get_file_as_string("res://data/brands.json"))
	_names = _brands._made_up
	for k: String in ["_schema", "_made_up"]:
		_brands.erase(k)
	_called = JSON.parse_string(FileAccess.get_file_as_string("res://data/trade_names.json"))
	_chains = {}
	for id: String in _brands:
		if (_brands[id] as Dictionary).has("chain"):
			(_chains.get_or_add(String(_brands[id].chain.trade), []) as Array).append(id)
	Trades.prepare()
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/building_styles.json"))
	_layouts = s._windows.rows
	for k: String in s.keys():
		if k.begins_with("_"):
			s.erase(k)
	_styles = s
	Signs.load_all()
	_rooms = JSON.parse_string(FileAccess.get_file_as_string("res://data/interiors.json"))


func _init(source: MapSource, cells: Dictionary, p_full: bool) -> void:
	_load()
	src = source
	_cells = cells
	full = p_full


func bake() -> void:
	for p: Dictionary in src.pads:
		_pad(p)
	for p: Dictionary in src.parcels:
		if p.brand != "":
			_used[p.brand] = int(_used.get(p.brand, 0)) + 1
			_branch(p.brand, p)
	for p: Dictionary in src.parcels:
		_lot(p)
	_inner_doors()
	for h: Dictionary in src.halls:
		_hall(h)
	for b: Dictionary in src.boxes:
		var xf: Transform3D = b.xf
		_at(xf.origin)
		if b.mat == "pile":
			_pile(b.size, xf.origin - _o, b.color)
		elif full or b.cls == C.ALWAYS:
			_m.box(StringName(b.mat), b.cls, b.size, xf.translated(-_o), b.color, b.info)
	for g: Dictionary in src.signs:
		_at(g.at)
		_text((g.at as Vector3) - _o, g.n, g.text, float(g.h), g.color, 1.6, C.ALWAYS)
	if not full:
		return
	ChopShop.make(self)
	for c: Dictionary in src.copies:
		_furniture(c)
	for t: Array in src.street_trees:
		src.places.blocks.append([snappedf(float(t[0]), 0.01), snappedf(float(t[2]), 0.01), 0.25])
		_street_tree(t)
	for l: Dictionary in src.ladders:
		if not l.has("lid"):          # those are down there: src/view/sewer_view.gd
			_ladder(l)
	src.places.ladders = src.ladders
	var scenes := Scenes.new(src)
	scenes.run(_dressed)
	Grime.new(self, scenes).run(_dressed)


## A round pile that stands in the sea: iron bands, a cone on top, and what the tide left on it. at: its middle.
func _pile(size: Vector3, at: Vector3, c: Color) -> void:
	var sides := 11 if full else 5
	var r := size.x * 0.5
	var top := at.y + size.y * 0.5
	var y := maxf(at.y - size.y * 0.5, -4.0)
	var lean := fposmod(at.x * 0.37 + at.z * 0.71, 1.0) * TAU
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var ring := func(k: int, h: float, wide: float) -> Vector3:
		var a := lean + TAU * k / sides
		return Vector3(at.x, h, at.z) + Vector3(cos(a), 0.0, sin(a)) * wide
	# [up to, how wide, color]: below the water, slime and mussels, barnacles, wood; the bands sit on it
	var parts: Array = [[-1.4, 1.02, Color(0.045, 0.055, 0.035)], [0.35, 1.13, Color(0.055, 0.052, 0.050)], [1.0, 1.07, Color(0.31, 0.29, 0.25)], [1.6, 1.0, c * 0.55], [top - 0.62, 1.0, c]]
	if full:
		parts += [[top - 0.56, 1.045, Color(0.13, 0.065, 0.035)], [top - 0.20, 1.0, c * 1.1], [top - 0.14, 1.045, Color(0.13, 0.065, 0.035)]]
	parts.append([top, 1.0, c * 1.2])
	for part: Array in parts:
		var to := float(part[0])
		if to <= y:
			continue
		for k in sides:
			var w := r * float(part[1])
			_m.quad(&"foliage", C.ALWAYS, [ring.call(k + 1, y, w), ring.call(k + 1, to, w), ring.call(k, to, w), ring.call(k, y, w)] as Array[Vector3], none, (part[2] as Color) * (0.85 + 0.3 * fposmod(k * 0.618, 1.0)))
		y = to
	var white := Color(0.62, 0.62, 0.58)
	for k in sides:
		_m.quad(&"paint", C.ALWAYS, [ring.call(k + 1, top - 0.05, r * 1.09), ring.call(k + 1, top + 0.03, r * 1.09), ring.call(k, top + 0.03, r * 1.09), ring.call(k, top - 0.05, r * 1.09)] as Array[Vector3], none, white * 0.85)
		_m.tri(&"paint", C.ALWAYS, [ring.call(k + 1, top + 0.03, r * 1.09), Vector3(at.x, top + 0.22, at.z), ring.call(k, top + 0.03, r * 1.09)] as Array[Vector3], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], white)
	if full:
		_m.block(size, Transform3D(Basis(), at), Merge.Kind.WOOD)


## Everything from here on goes into the cell that holds this point.
func _at(p: Vector3) -> void:
	var id := Cells.at(p.x, p.z)
	if not _cells.has(id):
		_cells[id] = Merge.new()
	_m = _cells[id]
	_o = Vector3(floorf(p.x / Cells.SIZE) * Cells.SIZE, 0.0, floorf(p.z / Cells.SIZE) * Cells.SIZE)


static func _lin(hex: String) -> Color:
	return Color(hex).srgb_to_linear()


# ---------------------------------------------------------------------------------------------------------- paving
func _pad(p: Dictionary) -> void:
	if p.get("mat", "") == "lawn":
		_lawn(p)
		return
	var mat := &"tarmac" if p.get("mat", "") == "tarmac" else &"concrete"
	var xs := _cut(p.xs, p.ys)
	var holes := _holes_in(p)
	var zs: Array = [float(p.z0)]
	var z := (floorf(float(p.z0) / Cells.SIZE) + 1.0) * Cells.SIZE
	while z < float(p.z1):
		zs.append(z)
		z += Cells.SIZE
	zs.append(float(p.z1))
	for i in xs.size() - 1:
		var x0: float = xs[i][0]
		var x1: float = xs[i + 1][0]
		var y0: float = xs[i][1]
		var y1: float = xs[i + 1][1]
		for j in zs.size() - 1:
			var z0: float = zs[j]
			var z1: float = zs[j + 1]
			_at(Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5))
			for c: Rect2 in _around(Rect2(x0, z0, x1 - x0, z1 - z0), holes):
				var a := c.position
				var b := c.end
				var ya := lerpf(y0, y1, (a.x - x0) / (x1 - x0))
				var yb := lerpf(y0, y1, (b.x - x0) / (x1 - x0))
				var q: Array[Vector3] = [Vector3(a.x, ya, b.y) - _o, Vector3(a.x, ya, a.y) - _o, Vector3(b.x, yb, a.y) - _o, Vector3(b.x, yb, b.y) - _o]
				_m.quad(mat, C.ALWAYS, q, [Vector2(a.x, b.y), Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y)] as Array[Vector2], Color(0.86, 0.86, 0.84))
			# Its sides, for alleys and the odd gap.
			if i == 0 or i == xs.size() - 2:
				for k: int in [0, 1]:
					if (k == 0 and i > 0) or (k == 1 and i < xs.size() - 2):
						continue
					var x := x0 if k == 0 else x1
					var y := y0 if k == 0 else y1
					# Less deep where a passage goes through under it.
					var under := src.holes.filter(func(h: Array) -> bool: return h.size() > 2 and (h[0] as Rect2).position.x < x and (h[0] as Rect2).end.x > x)
					var cuts: Array = [z0, z1]
					for h: Array in under:
						cuts.append_array([clampf((h[0] as Rect2).position.y, z0, z1), clampf((h[0] as Rect2).end.y, z0, z1)])
					cuts.sort()
					for n in cuts.size() - 1:
						var za: float = cuts[n]
						var zb: float = cuts[n + 1]
						if zb - za < 0.01:
							continue
						var a := Vector3(x, y, za if k == 0 else zb) - _o
						var b := Vector3(x, y, zb if k == 0 else za) - _o
						var deep := 0.3 if under.any(func(h: Array) -> bool: return (h[0] as Rect2).position.y < (za + zb) * 0.5 and (h[0] as Rect2).end.y > (za + zb) * 0.5) else 0.7
						var down := Vector3.DOWN * deep
						_m.quad(&"concrete", C.ALWAYS, [a + down, a, b, b + down] as Array[Vector3], [Vector2(za, 0), Vector2(za, deep), Vector2(zb, deep), Vector2(zb, 0)] as Array[Vector2], Color(0.8, 0.8, 0.78))


## Grass at the height of the sidewalk, drawn like the open ground.
func _lawn(p: Dictionary) -> void:
	var xs := _cut(p.xs, p.ys)
	var holes := _holes_in(p)
	var z := float(p.z0)
	while z < float(p.z1) - 0.01:
		var z1 := minf((floorf(z / Cells.SIZE) + 1.0) * Cells.SIZE, float(p.z1))
		for i in xs.size() - 1:
			var x0: float = xs[i][0]
			var x1: float = xs[i + 1][0]
			_at(Vector3((x0 + x1) * 0.5, 0, (z + z1) * 0.5))
			for c: Rect2 in _around(Rect2(x0, z, x1 - x0, z1 - z), holes):
				var a := c.position
				var b := c.end
				var ya := lerpf(xs[i][1], xs[i + 1][1], (a.x - x0) / (x1 - x0))
				var yb := lerpf(xs[i][1], xs[i + 1][1], (b.x - x0) / (x1 - x0))
				var q: Array[Vector3] = [Vector3(a.x, ya, b.y) - _o, Vector3(a.x, ya, a.y) - _o, Vector3(b.x, yb, a.y) - _o, Vector3(b.x, yb, b.y) - _o]
				_m.quad(&"ground", C.ALWAYS, q, [Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)] as Array[Vector2], Color(Color(0.30, 0.33, 0.19).srgb_to_linear(), 1.0))
		z = z1


func _holes_in(p: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if full:
		var all := Rect2(float(p.xs[0]), float(p.z0), float(p.xs[-1]) - float(p.xs[0]), float(p.z1) - float(p.z0))
		for h: Array in src.holes:
			if all.intersects(h[0]) and h.size() < 3:          # a third one: the paving stays
				out.append(h[0])
	return out


## What is left of a rectangle around the holes in it.
static func _around(whole: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var left: Array[Rect2] = [whole]
	for h in holes:
		if not whole.intersects(h):
			continue
		var next: Array[Rect2] = []
		for r in left:
			var c := r.intersection(h)
			if c.size.x <= 0.001 or c.size.y <= 0.001:
				next.append(r)
				continue
			for q: Rect2 in [Rect2(r.position, Vector2(c.position.x - r.position.x, r.size.y)), Rect2(c.end.x, r.position.y, r.end.x - c.end.x, r.size.y),
					Rect2(c.position.x, r.position.y, c.size.x, c.position.y - r.position.y), Rect2(c.position.x, c.end.y, c.size.x, r.end.y - c.end.y)]:
				if q.size.x > 0.001 and q.size.y > 0.001:
					next.append(q)
		left = next
	return left


## The profile with an extra point on every cell border.
static func _cut(xs: Array, ys: Array) -> Array:
	var out: Array = [[xs[0], ys[0]]]
	for i in xs.size() - 1:
		var x := (floorf(float(xs[i]) / Cells.SIZE) + 1.0) * Cells.SIZE
		while x < float(xs[i + 1]) - 0.01:
			if x > float(xs[i]) + 0.01:
				out.append([x, lerpf(ys[i], ys[i + 1], (x - float(xs[i])) / (float(xs[i + 1]) - float(xs[i])))])
			x += Cells.SIZE
		out.append([xs[i + 1], ys[i + 1]])
	return out


# ------------------------------------------------------------------------------------------------------------ walls
## A wall `w` m to each side of `mid` (street level, on the wall), facing n. With a layout the windows are fitted so a
## whole number of them fills it, and rows start at `row0`.
func _wall(mid: Vector3, n: Vector3, w: float, y0: float, y1: float, tint: Color, wall: String, seed_v: float, layout: String = "", row0: float = 0.0, cls: int = C.ALWAYS, from: float = -INF, to: float = INF, room: float = -1.0) -> void:
	if y1 - y0 < 0.02 or w < 0.05 or to - from < 0.02:
		return
	var u0 := maxf(from, -w)
	var u1 := minf(to, w)
	var right := Vector3.UP.cross(n)
	var p: Array[Vector3] = [mid + right * u0 + Vector3.UP * y0, mid + right * u0 + Vector3.UP * y1, mid + right * u1 + Vector3.UP * y1, mid + right * u1 + Vector3.UP * y0]
	var info := Vector2(float(WALL[wall]), seed_v)
	var c := tint
	c.a = PLAIN
	var ux := w
	var shift := 0.0
	var vy := -row0
	if layout != "":
		var l: Array = _layouts[layout]
		var pitch := float(l[0])
		var count := maxi(roundi(w * 2.0 / pitch), 1)
		ux = count * pitch * 0.5
		shift = 0.0 if count % 2 == 0 else pitch * 0.5
		vy += float(l[1])              # row 0 would get doors
		info.x += 0.5 + (room if room >= 0.0 else Windows.code(_lives, count))
		c.a = (_layouts.keys().find(layout) + 1) / 32.0
	var uv: Array[Vector2] = [Vector2(shift + ux * u0 / w, y0 + vy), Vector2(shift + ux * u0 / w, y1 + vy), Vector2(shift + ux * u1 / w, y1 + vy), Vector2(shift + ux * u1 / w, y0 + vy)]
	if layout != "" and room < 0.0:
		_glassy.append([_m, (_m.slot(&"facade", cls).v as PackedVector3Array).size()])
	_m.quad(&"facade", cls, p, uv, c, info)


## Its name is known only once the walls stand: who is behind their windows depends on it.
func _rename(lives: int) -> void:
	for q: Array in _glassy:
		var s := (q[0] as Merge).slot(&"facade", C.ALWAYS)
		for i in range(int(q[1]), int(q[1]) + 4):
			s.w[i] = (s.w[i] as Vector2) + Vector2(8.0 * (lives - _lives), 0.0)
	_lives = lives
	if not _over.is_empty():
		_over.lives = lives


## A back wall in bands [from, to, layout, row0, tint] around the piece of it that _rear makes: x, y, where its door stands.
func _wall_with_door(mid: Vector3, n: Vector3, w: float, bands: Array, wall: String, seed_v: float, x: float, y: float) -> void:
	var from := maxf(x - DOOR_WALL, -w)
	var to := minf(x + DOOR_WALL, w)
	for b: Array in bands:
		var y0 := float(b[0])
		var y1 := float(b[1])
		var a := clampf(y - 0.42, y0, y1)
		var c := clampf(y + 2.75, y0, y1)
		for q: Array in [[-w, w, y0, a], [-w, from, a, c], [to, w, a, c], [-w, w, c, y1]]:
			_wall(mid, n, w, q[2], q[3], b[4], wall, seed_v, b[2], b[3], C.ALWAYS, q[0], q[1])


## A box in facade material: ledges, pilasters, chimneys. `at` is its middle. on: where on the wall that is (m along it, m up), for
## a piece of a wall that has to match the pieces round it.
func _trim(size: Vector3, xf: Transform3D, tint: Color, seed_v: float, cls: int = C.BUILDINGS, wall: String = "concrete", on: Vector2 = Vector2.ZERO) -> void:
	_m.box(&"facade", cls, size, xf, Color(tint, PLAIN), Vector2(float(WALL[wall]), seed_v), Merge.SIDES, on)


func _paint(size: Vector3, xf: Transform3D, c: Color, cls: int = C.PROPS) -> void:
	_m.box(&"paint", cls, size, xf, c)


const FRONT: Array[Vector3] = [Vector3.BACK]
const WALLED: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK]
const UPRIGHT: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
const ROUND: Array[Vector3] = Merge.SIDES


## Painted wood, only the sides of it that anybody sees: there are a lot of houses.
func _board(cls: int, size: Vector3, xf: Transform3D, c: Color, sides: Array[Vector3]) -> void:
	_m.box(&"paint", cls, size, xf, c, Vector2.ZERO, sides)


## Glass with a made-up room behind it (`set_` of window_rooms.gd, in the colors `shades`), lit at night if `lit`. room: how wide and
## tall that is. on: where in it the middle of the pane is, m from its middle and over its floor.
func _pane(size: Vector3, xf: Transform3D, lit: bool, set_: String, shades: int, room: Vector2, on: Vector2) -> void:
	_m.box(&"glow", C.PROPS, size, xf, Color(room.x / 32.0, room.y / 8.0, 0.0), Vector2(1.0 if lit else 0.0, Windows.pane(Windows.id_of(set_), shades, false)), ROUND, on)


func _glow(size: Vector3, xf: Transform3D, c: Color, power: float, cls: int = C.PROPS) -> void:
	_m.box(&"glow", cls, size, xf, c, Vector2(power, 0.0))


# ------------------------------------------------------------------------------------------------------------- lots
## The body of what stands on a lot, from its seed. Draws the first few numbers of `r`.
static func _body(p: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var s: Dictionary = _style(p)
	var tint := _lin(String(s.colors[r.randi() % (s.colors as Array).size()])) * r.randf_range(0.85, 1.1)
	var back_yard := r.randf_range(0.0, 5.0)
	var set_back := float(p.home.back) if p.has("home") else float(p.get("back", s.setback[0]))
	var wide := float(p.home.wide) if p.has("home") else float(p.get("wide", 999.0))
	return {"tint": tint, "back": set_back, "w": minf((float(p.z1) - float(p.z0)) * 0.5 - float(s.setback[1]), wide * 0.5),
		"deep": minf(float(p.x1) - float(p.x0) - set_back - back_yard, float(p.home.deep) if p.has("home") else minf(float(s.get("deep", 99.0)), float(p.get("deep", 99.0))))}


## The row of building_styles.json a lot is built by. A house has one of its own, src/bake/homes.gd.
static func _style(p: Dictionary) -> Dictionary:
	var s: Dictionary = _styles[p.style]
	return Homes.of(p, s).style if s.get("homes", false) else s


static func _is_home(p: Dictionary) -> bool:
	_load()
	return (_styles[p.style] as Dictionary).get("homes", false) and p.use != "parking" and not p.use in Service.USES


## Picks the house for a lot, unlike the ones beside it.
static func _settle(p: Dictionary, beside: Array) -> void:
	Homes.of(p, _styles[p.style], beside.filter(func(q: Dictionary) -> bool: return q.has("home")).map(func(q: Dictionary) -> Dictionary: return q.home))


static func _floors(p: Dictionary, s: Dictionary) -> int:
	return clampi(maxi(int(p.floors), 1), int(s.get("min_floors", 1)), int(s.get("max_floors", 99)))


## How the front at street level is made.
static func _ground_of(p: Dictionary) -> String:
	var ground := String(_style(p).ground)
	if ground == "shop" and p.use in ["apartments", "warehouse"]:
		return "stoop" if p.use == "apartments" else "dock"
	if ground == "dock" and p.use in ["shop", "bar", "cafe"]:
		return "shop"
	return ground


## The rooms behind a front door: {w, deep, h, up (the floor, m over the street)}. Empty: nothing one could walk into.
static func _behind(p: Dictionary, body: Dictionary) -> Dictionary:
	if p.coarse or String(p.get("inside", "")) != "" or not p.use in USES:
		return {}
	var out := {"w": snappedf(minf(float(body.w) * 2.0 - 0.3, Plan.WIDE), 0.01), "deep": snappedf(minf(float(body.deep) - 0.35, Plan.DEEP), 0.01), "up": STEP_UP if _ground_of(p) not in ["shop", "dock", "lobby"] else 0.0}
	out.h = snappedf(minf(float(_style(p).ground_h) - float(out.up) - 0.15, 4.2 if p.use == "warehouse" else 3.4), 0.01)
	if float(out.w) < 4.6 or float(out.deep) < 4.8:
		return {}
	if _floors(p, _style(p)) > 1 and p.use in ["apartments", "shop", "cafe", "bar", "offices", "hotel"]:
		out.top = snappedf(_tall(p) - float(out.up), 0.01)
	if p.use != "apartments" and float(out.up) == 0.0 and float(out.deep) >= 8.5 and float(body.deep) - float(out.deep) > 2.0:
		var side := 1.0 if (int(p.seed) >> 3) % 2 == 0 else -1.0
		out.back = [snappedf(side * (float(out.w) * 0.5 - 1.35), 0.01), snappedf(float(body.deep) - 0.2 - float(out.deep), 0.01)]
	return out


## The same for the rooms made by hand: `back` in data/interiors.json is where in the back wall the door is.
static func _hand_back(p: Dictionary, body: Dictionary) -> Array:
	var room: Dictionary = _rooms.get(String(p.get("inside", "")), {})
	return [float(room.back), snappedf(float(body.deep) - 0.2 - float(room.size[2]), 0.01)] if room.has("back") else []


## The hall to the back door: [x, how long, how far up the door is]. In the hills the alley lies higher or lower than the street,
## so the door goes where the alley is. Empty: there is none, or stairs that long don't fit, or the roof lies lower than that.
static func _hall_of(source: MapSource, p: Dictionary, body: Dictionary, rooms: Dictionary) -> Array:
	var out: Array = (rooms.get("back", _hand_back(p, body)) as Array).duplicate()
	if out.is_empty():
		return out
	var s: Dictionary = _style(p)
	var side := float((p.face as Vector2).x)
	var x := (float(p.x0) if side < 0.0 else float(p.x1)) - side * (float(body.back) + float(body.deep) + 0.7)
	var z := (float(p.z0) + float(p.z1)) * 0.5 + float(p.get("shift", 0.0)) - side * float(out[0])
	var y := _paved(source, x, z)
	var lift := 0.0 if is_nan(y) else snappedf(y - float(p.y), 0.01)
	if absf(lift) < 0.05:
		lift = 0.0
	var floors := _floors(p, s)
	var tall := float(s.ground_h) + (floors - 1) * float((_layouts[s.windows] as Array)[1])
	if int(Plan.stairs(float(out[1]), lift)[0]) < 0 or lift + 3.0 > tall or lift < -5.0:
		return []
	out.append(lift)
	return out


## What there is besides the room at the front: Plan.extras, {} for homes. A basement only where nobody sees the pit it needs.
static func _more_of(source: MapSource, p: Dictionary, body: Dictionary, rooms: Dictionary, hall: Array) -> Dictionary:
	if rooms.is_empty() or not Plan.has_more(p.use) or float(rooms.up) > 0.0:
		return {}
	var from := INF
	var side := float(rooms.w) * 0.5
	for x: float in [0.0, 3.0, 5.0]:
		if _hidden(source, _rect(p, body, [-side, side, -x, -float(rooms.deep)])):
			from = x
			break
	p.pit = from                       # where a basement could begin, for `_tunnels`
	return Plan.extras({"seed": p.seed, "use": p.use, "w": rooms.w, "deep": rooms.deep, "h": rooms.h, "top": rooms.get("top", 0.0)}, float(body.deep) - 0.2 - float(rooms.deep), float(hall[0]) if not hall.is_empty() else INF, from)


## [x0, x1, z0, z1] in a room's own meters, on the map.
static func _rect(p: Dictionary, body: Dictionary, r: Array) -> Rect2:
	var side := float((p.face as Vector2).x)
	var front := (float(p.x0) if side < 0.0 else float(p.x1)) - side * float(body.back)
	var z := (float(p.z0) + float(p.z1)) * 0.5 + float(p.get("shift", 0.0))
	var a := Vector2(front + side * float(r[2]), z - side * float(r[0]))
	var b := Vector2(front + side * float(r[3]), z - side * float(r[1]))
	return Rect2(a.min(b), (a - b).abs())


## The ground is a grid of 4 m, so a pit reaches past what is in it. Is there paving over all of that? street: [x0, x1] of one that runs
## along there, which has its own.
static func _hidden(source: MapSource, r: Rect2, street: Vector2 = Vector2.ZERO) -> bool:
	const G := 4.0
	var a := (r.position / G).floor() * G - Vector2(G, G)
	var b := (r.end / G).ceil() * G + Vector2(G, G)
	var pads := source.pads.filter(func(q: Dictionary) -> bool: return float(q.z1) > a.y and float(q.z0) < b.y and float(q.xs[-1]) > a.x and float(q.xs[0]) < b.x)
	var x := a.x + 0.5
	while x < b.x:
		var z := a.y + 0.5
		while z < b.y:
			if not r.has_point(Vector2(x, z)) and not (x > street.x and x < street.y) and not pads.any(func(q: Dictionary) -> bool: return z >= float(q.z0) - 0.1 and z <= float(q.z1) + 0.1 and x >= float(q.xs[0]) - 0.1 and x <= float(q.xs[-1]) + 0.1):
				return false
			z += 1.0
		x += 1.0
	return true


## m from the street to the roof of the lower part.
static func _tall(p: Dictionary) -> float:
	var s: Dictionary = _style(p)
	var floors := _floors(p, s)
	return float(s.ground_h) + ((int(s.tower) / 2 if floors > int(s.tower) else floors) - 1) * float((_layouts[s.windows] as Array)[1])


## Where the paving and the ground have to make way for them: [[Rect2 in x and z, floor y], ...]. Before the ground is shaped.
static func holes(source: MapSource) -> Array:
	_load()
	var out: Array = []
	var shops: Array = []
	for p: Dictionary in source.parcels:
		if p.use == "parking" or p.use in Service.USES:
			continue
		var r := RandomNumberGenerator.new()
		r.seed = int(p.seed)
		var body := _body(p, r)
		var b := _behind(p, body)
		var hall := _hall_of(source, p, body, b)
		var side := float((p.face as Vector2).x)
		var front := (float(p.x0) if side < 0.0 else float(p.x1)) - side * float(body.back)
		var z := (float(p.z0) + float(p.z1)) * 0.5 + float(p.get("shift", 0.0))
		if not b.is_empty():
			out.append([Rect2(front if side < 0.0 else front - float(b.deep), z - float(b.w) * 0.5, float(b.deep), float(b.w)), float(p.y) + float(b.up)])
			p.more = _more_of(source, p, body, b, hall)
			if p.more.has("below"):
				out.append([_rect(p, body, [float(b.w) * -0.5, float(b.w) * 0.5, -float(p.more.below_from), -float(b.deep)]), float(p.y) - float(p.more.below)])
			if p.more.has("rear"):
				var r_: Array = p.more.rear
				out.append([_rect(p, body, [r_[0], r_[1], -float(b.deep), -float(b.deep) - float(r_[2])]), float(p.y)])
			if p.has("pit"):
				p.shop = {"body": body, "w": float(b.w), "front": front, "z": z, "side": side}
				shops.append({"p": p, "body": body, "w": float(b.w), "deep": float(b.deep), "front": front, "z": z, "side": side, "back": front - side * float(b.deep)})
		if not hall.is_empty():
			var from := float(b.deep) if not b.is_empty() else float(_rooms[p.inside].size[2])
			var wide := Plan.PASS + Plan.WALL * 2.0
			# x to the right seen from the street: that is -z where the front looks east.
			var zh := z - side * float(hall[0]) - wide * 0.5
			var turn := minf(Plan.STAIRS_AT, float(hall[1]))
			for c: Array in [[from, turn, minf(float(hall[2]), 0.0) * 0.5], [from + turn, float(hall[1]) - turn, minf(float(hall[2]), 0.0)]]:
				if float(c[1]) > 0.01:
					out.append([Rect2(front + float(c[0]) if side < 0.0 else front - float(c[0]) - float(c[1]), zh, float(c[1]), wide), float(p.y) + float(c[2])])
	_tunnels(source, shops, out)
	return out


## Basements of neighbors that somebody has joined below the pavement: two shops side by side whose fronts look the same way, on the same
## level. Each gets `links` = [{x: which side, z: how far back, to: id of the other, half: m to the middle between them, door: is
## the door on this side, knob: from which side it opens without a key}]. Where only one has a basement the other may get one too.
static func _tunnels(source: MapSource, shops: Array, out: Array) -> void:
	for i in shops.size():
		for k in range(i + 1, shops.size()):
			var a: Dictionary = shops[i]
			var b: Dictionary = shops[k]
			var gap := absf(float(a.z) - float(b.z)) - (float(a.w) + float(b.w)) * 0.5
			var off := absf(float(a.back) - float(b.back))
			if a.side != b.side or gap < 0.0 or gap > 6.0 or off > 1.05 or absf(float(a.p.y) - float(b.p.y)) > 0.02:
				continue
			var two: Array = [a, b]
			var have := two.filter(func(s: Dictionary) -> bool: return (s.p.more as Dictionary).has("below")).size()
			var dice := posmod(Rng.mix(int(a.p.seed) ^ int(b.p.seed), "tunnel"), 1000)
			if dice >= int([320, 600, 900][have]) or not two.all(func(s: Dictionary) -> bool:
				return ((s.p.more as Dictionary).has("below") or not ((s.p.more as Dictionary).has("up") and (s.p.more as Dictionary).has("rear"))) \
						and float(s.w) >= Plan._flight(Plan.DOWN) + Plan.FOOT * 2.0 + 3.3 and float(s.deep) - float(s.p.pit) >= 7.1 + off):
				continue
			# In both the passage at the back runs from wall to wall. The one that reaches less far back says where.
			var x := maxf(float(a.back) * float(a.side), float(b.back) * float(b.side)) * float(a.side) + float(a.side) * Plan.TUNNEL_AT
			var z := (float(a.z) + float(b.z)) * 0.5 + signf(float(b.z) - float(a.z)) * (float(a.w) - float(b.w)) * 0.25
			var under := _paved(source, x, z)
			var hole := Rect2(x - 0.8, z - gap * 0.5, 1.6, gap)
			# Its roof has to stay under the pavement, which may lie lower back there than the street. In a crack between two walls nobody looks.
			if is_nan(under) or under - float(a.p.y) < (-0.42 if gap > 0.5 else -1.2) or not _hidden(source, hole):
				continue
			out.append([hole, float(a.p.y) - Plan.DOWN, true])
			for s: Dictionary in two:
				var more: Dictionary = s.p.more
				if not more.has("below"):
					more.below = Plan.DOWN
					more.below_from = s.p.pit
					out.append([_rect(s.p, s.body, [float(s.w) * -0.5, float(s.w) * 0.5, -float(s.p.pit), -float(s.deep)]), float(s.p.y) - Plan.DOWN])
				(more.get_or_add("links", []) as Array).append({"x": signf(float(s.z) - z) * float(s.side), "z": snappedf(float(s.side) * (x - float(s.front)), 0.01), "to": (b if s == a else a).p.id,
					"half": snappedf(gap * 0.5, 0.001), "door": s == a, "knob": 1.0 if dice % 2 == 0 else -1.0})


## Basements beside a storm drain that have a way into it: under the front of the house and the sidewalk to a steel door in the wall of the
## drain. `drain` = {far: m from the front of the house to that wall, low: how far under the pavement one walks there, free: [[x0, x1], ...]
## where along the front the door may be, knob: from which side it opens without a key}. Where in there it is, Plan decides: it knows the rooms.
static func drains(source: MapSource) -> void:
	for p: Dictionary in source.parcels:
		if not p.has("shop") or not (p.get("more", {}) as Dictionary).has("below"):
			continue
		var s: Dictionary = p.shop
		var side: float = s.side
		for i in (source.places.sewers as Array).size():
			var r: Dictionary = source.places.sewers[i]
			var far := (float(r.x) - float(s.front)) * side - Sewers.HALF
			var low := float(p.y) - float(r.y)
			if far < 4.0 or far > 17.0 or low < Plan.DOWN or low > Plan.DOWN + 1.3:
				continue
			var dice := posmod(Rng.mix(int(p.seed), "drain"), 100)
			if dice >= DRAINS:
				continue
			var half := float(s.w) * 0.5 - 0.9
			var a := maxf(float(s.z) - half, Sewers.z0(r) + 1.0)
			var b := minf(float(s.z) + half, Sewers.z1(r) - 1.0)
			var hole := _rect(p, s.body, [-float(s.w) * 0.5, float(s.w) * 0.5, far, -float(p.more.below_from)])
			if b - a < 1.0 or not _hidden(source, hole, Vector2(float(r.x) - 9.4, float(r.x) + 9.4)):
				continue
			var taken: Array = []          # what is on that wall of the drain already: [z, half as wide]
			for q: Array in r.stops:
				taken.append([float(q[0]), Sewers.STUB + 1.2])
			for k in (r.lids as Array).size():
				taken.append([float(r.lids[k][0]), 1.5])
				var brick := Sewers.brick(r, k)
				if not brick.is_empty():
					taken.append([float(brick[1]), 1.3])
			for k in int((b - Sewers.z0(r)) / Sewers.LAMPS) + 1:
				taken.append([Sewers.lamp(r, k).z, 1.0])
			taken.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
			var free: Array = []
			var from := a
			for t: Array in taken + [[b + 50.0, 50.0]]:
				var to := minf(float(t[0]) - float(t[1]), b)
				if to - from > 0.3:        # z runs against x where the front looks east
					free.append([snappedf(minf((float(s.z) - from) * side, (float(s.z) - to) * side), 0.01), snappedf(maxf((float(s.z) - from) * side, (float(s.z) - to) * side), 0.01)])
				from = maxf(from, float(t[0]) + float(t[1]))
			if free.is_empty():
				continue
			source.holes.append([hole, float(r.y) - 0.5, true])
			p.more.drain = {"far": snappedf(far, 0.001), "low": snappedf(low, 0.001), "free": free, "knob": -1.0 if dice % 10 < 7 else 1.0, "row": i}
			break


func _lot(p: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(p.seed)
	var face: Vector2 = p.face
	var n := Vector3(face.x, 0, face.y)
	var front := Vector3(float(p.x0) if face.x < 0.0 else float(p.x1), float(p.y), (float(p.z0) + float(p.z1)) * 0.5 + float(p.get("shift", 0.0)))
	_at(Vector3((float(p.x0) + float(p.x1)) * 0.5, 0, front.z))
	front -= _o
	var rec: Dictionary = {"id": p.id, "x0": p.x0, "x1": p.x1, "z0": p.z0, "z1": p.z1, "y": p.y, "use": p.use, "style": p.style, "beat": p.beat, "juris": p.juris, "brand": ""}
	if p.use == "parking" or p.use in Service.USES:
		if full:
			if p.use == "parking":
				_parking(p, front, n)
			else:
				Service.make(self, p, front, n)
			src.places.parcels.append(rec)
		return
	var s: Dictionary = _style(p)
	var body := _body(p, r)
	if p.has("home"):
		p.home.body = {"w": body.w, "deep": body.deep}
	var tint: Color = body.tint
	var trim := _lin(String(s.trim))
	var seed_v := float(int(p.seed) % 997)
	var wall_seed := seed_v + (1000.0 * int(p.home.dress) if p.has("home") else 0.0)      # says how its siding is laid, too
	var side_gap := float(s.setback[1])
	var w: float = body.w
	var set_back: float = body.back
	var deep: float = body.deep
	var floors := _floors(p, s)
	var fh := float((_layouts[s.windows] as Array)[1])
	var gh := float(s.ground_h)
	var h := gh + (floors - 1) * fh
	var mid := front - n * (set_back + deep * 0.5)
	var fmid := front - n * set_back
	# The body, and for a tall one a slimmer tower on top of it.
	var steps := floors > int(s.tower)
	var home: RefCounted = null
	var h1 := gh + (int(s.tower) / 2 - 1) * fh if steps else h
	var roof := Roofs.of(p, s)
	if p.has("home"):
		home = Homes.on(self, p, mid, n, w, deep * 0.5, h, tint, seed_v, roof)
	var open_side := [side_gap > 0.4 or int(p.corner) == 1, side_gap > 0.4 or int(p.corner) == -1]     # north, south
	var inside: Dictionary = _rooms[p.inside] if full and String(p.get("inside", "")) != "" else {}
	var rooms := _behind(p, body) if full else {}
	var hall := _hall_of(src, p, body, rooms) if full else []
	if not rooms.is_empty():
		_tone = [_low_tint(s, tint).darkened(0.12), String(s.get("lower", s.wall)), wall_seed]
		var more: Dictionary = p.get("more", {})       # worked out when the ground was shaped
		if Plan.has_more(p.use) and not more.has("up"):
			rooms.erase("top")
		elif more.get("up", 0) == 1:           # and nothing over that
			rooms.top = minf(rooms.top, snappedf(Plan.climb({"use": p.use, "w": rooms.w, "deep": rooms.deep, "h": rooms.h, "top": rooms.top}) + Plan.UP_H + 0.3, 0.01))
		for k: String in ["below", "below_from", "rear", "links", "drain"]:
			if more.has(k):
				rooms[k] = more[k]
	_lives = Windows.program(p.use, String(_sign_of(p.brand).get("text", "")) if p.brand != "" else "", String(s.windows) == "loft")
	_over = {}
	_glassy.clear()
	_late_row = 0
	if full and rooms.has("top") and h1 > gh + 0.1:
		_late_row = 2 if Plan.floors({"use": p.use, "w": rooms.w, "deep": rooms.deep, "h": rooms.h, "top": rooms.top}) == 2 else 1
	_mouths = (rooms.get("links", []) as Array).map(func(l: Dictionary) -> int: return 1 if float(l.x) > 0.0 else 3) + ([0] if rooms.has("drain") else [])
	_volume(mid, n, w, deep * 0.5, h1, gh, -6.0, tint, s, wall_seed, open_side, not inside.is_empty() or not rooms.is_empty(), [-float(hall[0]), float(hall[2])] if not hall.is_empty() else [])
	_late_row = 0
	_mouths = []
	if steps:
		var inset := clampf(minf(w, deep * 0.5) * 0.18, 2.0, 5.0)
		_volume(mid + Vector3.UP * h1, n, w - inset, deep * 0.5 - inset, h - h1, 0.0, 0.0, tint, s, seed_v + 1.0, [true, true])
		_roof(mid + Vector3.UP * h1, n, w, deep * 0.5, seed_v, roof)
		mid += Vector3.UP * h1
		_roof(mid + Vector3.UP * (h - h1), n, w - inset, deep * 0.5 - inset, seed_v, roof)
		if full:
			_clutter(mid + Vector3.UP * (h - h1), n, w - inset, deep * 0.5 - inset, p, s, r, tint, seed_v)
		if floors > 30:
			_crown(mid + Vector3.UP * (h - h1), minf(w, deep * 0.5) - inset, p)
	elif home != null and float(s.pitch) > 0.0:
		home.roof()
	else:
		_roof(mid + Vector3.UP * h, n, w, deep * 0.5, seed_v, roof)
		if full and not p.coarse:
			_clutter(mid + Vector3.UP * h, n, w, deep * 0.5, p, s, r, tint, seed_v)
	if not full:
		return
	var brand := _brand(p, r)
	rec.brand = brand
	rec.name = String(_sign_of(brand).get("text", ""))
	_rename(Windows.program(p.use, rec.name, String(s.windows) == "loft"))
	if not p.coarse:
		_passage = hall
		_front(p, s, fmid, n, w, gh, h1, trim, tint, seed_v, r, brand, rec, inside, rooms, home)
		if home != null:
			var garage: Dictionary = p.get("garage", {})
			home.dress(floors, gh, fh, signf((float(garage.z) - fmid.z - _o.z) * Vector3.UP.cross(n).z) if not garage.is_empty() else 0.0)
			if not garage.is_empty():
				home.garage(garage, fmid, _ground)
		elif float(s.cornice) >= 0.3:
			_brackets(fmid, n, w, h1, float(s.cornice), trim * 0.9)
		if not hall.is_empty():
			_rear(p, s, fmid - n * deep, -n, w, tint, seed_v, -float(hall[0]), float(hall[2]))
			(src.places.rooms[-1] as Dictionary).back = hall
			(src.places.rooms[-1] as Dictionary).rear = (src.places.gates as Array).size() - 1
			if not rooms.is_empty():
				(src.places.rooms[-1] as Dictionary).of.back = hall
		if r.randf() < float(s.escape) and floors >= 3 and floors <= 8:
			_escape(fmid - n * deep, -n, w, gh, fh, floors, h, r, -float(hall[0]) if not hall.is_empty() else INF)
		_dressed.append({"p": p, "house": home != null, "front": fmid + _o, "n": n, "w": w, "deep": deep, "set_back": set_back, "yard": float(p.x1) - float(p.x0) - set_back - deep, "walk": float(p.get("walk", 3.6)), "gh": gh, "fh": fh, "h": h1,
			"name": rec.name, "ground": _ground_of(p), "wall": String(s.wall), "seen": open_side, "tint": tint})
	src.places.parcels.append(rec)


func _volume(mid: Vector3, n: Vector3, w: float, half: float, h: float, gh: float, base: float, tint: Color, s: Dictionary, seed_v: float, open_side: Array, hollow: bool = false, gap: Array = []) -> void:
	var right := Vector3.UP.cross(n)
	var layout := String(s.windows)
	var wall := String(s.wall)
	var lower := String(s.get("lower", wall))
	var low_tint := _low_tint(s, tint)
	for k in 4:
		var d: Vector3 = [n, right, -n, -right][k]
		var along := w if k % 2 == 0 else half
		var out := half if k % 2 == 0 else w
		var at := mid + d * out
		var windows := k % 2 == 0
		if k % 2 == 1:
			windows = open_side[0 if d.z < 0.0 else 1]
		if k == 2 and not gap.is_empty():
			_wall_with_door(at, d, along, [[base, gh, "", 0.0, low_tint], [gh, h, layout if windows else "", gh, tint if windows else tint.darkened(0.08)]], wall, seed_v, float(gap[0]), float(gap[1]))
			continue
		if gh > 0.0:
			_wall(at, d, along, base if not _mouths.has(k) else -0.5, 0.0 if k == 0 and hollow else gh, low_tint.darkened(0.12) if k == 0 else low_tint, lower, seed_v)
		if windows and k == 0 and _late_row > 0:
			var up := gh + float((_layouts[layout] as Array)[1]) * _late_row
			_over = {"m": _m, "at": at, "n": d, "w": along, "y0": gh, "y1": up, "rows": _late_row, "tint": tint, "wall": wall, "seed": seed_v, "layout": layout, "lives": _lives}
			_wall(at, d, along, up, h, tint, wall, seed_v, layout, gh)
		elif windows:
			_wall(at, d, along, gh, h, tint, wall, seed_v, layout, gh)
		else:
			_wall(at, d, along, gh, h, tint.darkened(0.08), wall, seed_v)
	if full:
		for k in 4:                    # parapet
			var d: Vector3 = [n, right, -n, -right][k]
			var along := w if k % 2 == 0 else half - 0.3
			var out := half if k % 2 == 0 else w
			if float(s.pitch) == 0.0:
				var turn := Basis(Vector3.UP.cross(d), Vector3.UP, d)
				_parapet(mid + d * out + Vector3.UP * h, d, along, tint.darkened(0.1), seed_v, wall, half if k % 2 == 1 else w)


## The color of the ground floor, which a house may have in another material than the rest.
static func _low_tint(s: Dictionary, tint: Color) -> Color:
	return _lin(String(s.lower_color)) if s.has("lower_color") else tint


## What stands up around a flat roof: outside, inside and the metal over it, which src/render/facade.gdshader draws.
## outside: half of what one sees from the street, which goes round the corner even where the rest makes room for the next side.
func _parapet(at: Vector3, d: Vector3, along: float, tint: Color, seed_v: float, wall: String, outside: float) -> void:
	const DEEP := 0.3
	var right := Vector3.UP.cross(d)
	var up := Vector3.UP * PARAPET
	var info := Vector2(float(WALL[wall]), seed_v)
	for k in 3:
		var long := outside if k == 0 else along
		var a := at + right * -long
		var b := at + right * long
		var p: Array[Vector3] = [a, a + up, b + up, b]
		var y0 := 0.0
		var y1 := PARAPET
		if k == 1:
			p = [b - d * DEEP, b - d * DEEP + up, a - d * DEEP + up, a - d * DEEP]
		elif k == 2:
			p = [a + up, a + up - d * DEEP, b + up - d * DEEP, b + up]
			y0 = PARAPET - 0.02
		_m.quad(&"facade", C.ALWAYS, p, [Vector2(-long, y0), Vector2(-long, y1), Vector2(long, y1), Vector2(long, y0)] as Array[Vector2], Color(tint, PARAPET_IN if k == 1 else PARAPET_OUT), info)


## A flat one. What the numbers mean: src/render/roof.gdshader.
func _roof(at: Vector3, n: Vector3, w: float, half: float, seed_v: float, roof: Dictionary) -> void:
	var right := Vector3.UP.cross(n)
	var p: Array[Vector3] = [at + right * -w + n * half, at + right * -w - n * half, at + right * w - n * half, at + right * w + n * half]
	var uv: Array[Vector2] = [Vector2(-w, half), Vector2(-w, -half), Vector2(w, -half), Vector2(w, half)]
	if (p[2] - p[0]).cross(p[1] - p[0]).y < 0.0:
		p.reverse()
		uv.reverse()
	_m.quad(&"roof", C.ALWAYS, p, uv, Color(minf(w / 64.0, 1.0), minf(half / 64.0, 1.0), Roofs.drains(w, half) / 16.0, float(roof.tint)), Roofs.info(roof, seed_v))


## A pitched roof with its gable to the street.
func _gable(at: Vector3, n: Vector3, w: float, half: float, pitch: float, tint: Color, seed_v: float, r: RandomNumberGenerator, made: Dictionary) -> void:
	var right := Vector3.UP.cross(n)
	var rise := w * pitch
	for k: float in [1.0, -1.0]:
		var e := at + n * half * k
		var rr := right * k
		_m.tri(&"facade", C.ALWAYS, [e - rr * w, e + Vector3.UP * rise, e + rr * w] as Array[Vector3], [Vector2(-w, 9), Vector2(0, 9 + rise), Vector2(w, 9)] as Array[Vector2], Color(tint, PLAIN), Vector2(0, seed_v))
	var roof := _lin(["5c5b5d", "685c54", "50585a", "586660"][r.randi() % 4])
	var info := Vector2(float(WALL.roof), seed_v)
	for k: float in [1.0, -1.0]:
		var d := right * k
		var eave := at + d * (w + 0.5) - Vector3.UP * pitch * 0.5
		var top := at + Vector3.UP * (rise + 0.05)
		var a := d.cross(Vector3.UP) * (half + 0.45)
		var slope := eave.distance_to(top)
		var len_ := half + 0.45
		var uv: Array[Vector2] = [Vector2(-len_, 0), Vector2(-len_, slope), Vector2(len_, slope), Vector2(len_, 0)]
		_m.quad(&"roof", C.ALWAYS, [eave - a, top - a, top + a, eave + a] as Array[Vector3], uv, Color(roof * (0.85 if Roofs.KINDS[made.kind] == "shingle" else 1.3), minf(slope / 16.0, 1.0)), Roofs.info(made, seed_v))
		_m.quad(&"facade", C.ALWAYS, [eave + a, top + a, top - a, eave - a] as Array[Vector3], uv, Color(roof.darkened(0.5), PLAIN), info)


## Under the cornice of a flat-roofed one.
func _brackets(at: Vector3, n: Vector3, w: float, h: float, out: float, c: Color) -> void:
	var turn := Basis(Vector3.UP.cross(n), Vector3.UP, n)
	var many := maxi(roundi(w * 2.0 / 1.15), 2)
	for i in many + 1:
		var x := lerpf(-w + 0.12, w - 0.12, float(i) / many)
		_board(C.PROPS, Vector3(0.13, 0.13, out * 0.5), Transform3D(turn, at + turn.x * x + n * out * 0.25 + Vector3.UP * (h - 0.91)), c, WALLED)
		_board(C.PROPS, Vector3(0.13, 0.11, out * 0.3), Transform3D(turn, at + turn.x * x + n * out * 0.15 + Vector3.UP * (h - 1.02)), c, WALLED)


## The tower's top: a lit frame and its name.
func _crown(at: Vector3, half: float, p: Dictionary) -> void:
	for k in 4:
		var d := Basis(Vector3.UP, k * PI * 0.5) * Vector3.BACK
		var turn := Basis(Vector3.UP.cross(d), Vector3.UP, d)
		_m.box(&"paint", C.ALWAYS, Vector3(half * 2.0, 5.0, 0.4), Transform3D(turn, at + d * half + Vector3.UP * 4.0), Color(0.12, 0.14, 0.15))
		_m.box(&"glow", C.ALWAYS, Vector3(half * 2.0, 0.3, 0.5), Transform3D(turn, at + d * half + Vector3.UP * 6.4), Color(0.7, 0.9, 1.0), Vector2(2.0, 0))
		if full and p.name != "":
			_text(at + d * (half + 0.26) + Vector3.UP * 5.0, d, p.name, 2.6, Color(0.8, 0.95, 1.0), 2.5, C.ALWAYS)
	_m.box(&"paint", C.ALWAYS, Vector3(0.5, 22.0, 0.5), Transform3D(Basis(), at + Vector3.UP * 11.0), Color(0.3, 0.05, 0.04))
	_m.box(&"glow", C.ALWAYS, Vector3(0.9, 0.9, 0.9), Transform3D(Basis(), at + Vector3.UP * 22.2), Color(1.0, 0.06, 0.03), Vector2(4.0, -1.0))


# --------------------------------------------------------------------------------------------------------- the front
func _brand(p: Dictionary, r: RandomNumberGenerator) -> String:
	if p.brand != "":
		return p.brand
	var fits: Array = []
	for id: String in _brands:
		var b: Dictionary = _brands[id]
		if p.use in b.use and int(_used.get(id, 0)) < (1 if b.get("once", false) else 3):
			fits.append(id)
	if fits.is_empty():
		return _invent(p, r)
	# The least used one first, so a street doesn't get the same shop twice in a row.
	var low := 99
	for id: String in fits:
		low = mini(low, int(_used.get(id, 0)))
	fits = fits.filter(func(id: String) -> bool: return int(_used.get(id, 0)) == low)
	var pick: String = fits[r.randi() % fits.size()]
	_used[pick] = low + 1
	var one: Dictionary = _brands[pick].get("one", {})
	if low > 0 and one.has(p.use):         # there is only one of those: somebody else has this shop
		var id := "%s_%d" % [pick, low + 1]
		_signs[id] = {"text": _name(p.use, one[p.use], id), "color": _brands[pick].color, "look": _brands[pick].look}
		return id
	_branch(pick, p)
	return pick


## A one-off name for a lot nobody on the list wants.
func _invent(p: Dictionary, r: RandomNumberGenerator) -> String:
	if not (_names.kinds as Dictionary).has(p.use):
		return ""
	var kinds: Array = _names.kinds[p.use]
	for tries in 20:
		var word: String = _names.words[r.randi() % (_names.words as Array).size()]
		var kind: String = kinds[r.randi() % kinds.size()]
		var id := ("%s_%s" % [word, kind]).to_lower().replace(" & ", "_").replace(" ", "_")
		if not _signs.has(id):
			_signs[id] = {"text": word + " " + kind, "color": _names.colors[r.randi() % (_names.colors as Array).size()], "look": "neon" if r.randf() < (0.8 if p.use == "bar" else 0.3) else "board"}
			var chain := _chain(kind, id, p)
			if chain != "":
				return chain
			var name_ := _name(p.use, kind, id)
			if name_ != "":
				_signs[id].text = name_
			return id
	return ""


## The next name of that trade nobody has, "" if there are none left. Which one follows from the shop, so one more shop in a street
## doesn't rename all the others.
func _name(use: String, trade: String, id: String) -> String:
	var list: Array = (_called.get(use, {}) as Dictionary).get(trade, [])
	for k in list.size():
		var n: String = list[posmod(Rng.mix(11, id) + k, list.size())]
		if not _taken.has(n):
			_taken[n] = true
			return n
	return ""


## The chain that has this shop, "" = it is somebody's own.
func _chain(trade: String, id: String, p: Dictionary) -> String:
	var x := float(Rng.mix(12, id) & 0xffff) / 65536.0
	var at := Vector2(float(p.x0) + float(p.x1), float(p.z0) + float(p.z1)) * 0.5
	for c: String in _chains.get(trade, []):
		var share := float(_brands[c].chain.share)
		if x < share and not (_branches.get(c, []) as Array).any(func(q: Vector2) -> bool: return q.distance_to(at) < APART):
			_branch(c, p)
			return c
		x -= share
		if x < 0.0:
			return ""
	return ""


func _branch(id: String, p: Dictionary) -> void:
	(_branches.get_or_add(id, []) as Array).append(Vector2(float(p.x0) + float(p.x1), float(p.z0) + float(p.z1)) * 0.5)


func _sign_of(brand: String) -> Dictionary:
	return _brands[brand] if _brands.has(brand) else _signs.get(brand, {})


func _front(p: Dictionary, s: Dictionary, at: Vector3, n: Vector3, w: float, gh: float, h: float, trim: Color, tint: Color, seed_v: float, r: RandomNumberGenerator, brand: String, rec: Dictionary, inside: Dictionary = {}, rooms: Dictionary = {}, home: RefCounted = null) -> void:
	var right := Vector3.UP.cross(n)
	var turn := Basis(right, Vector3.UP, n)
	var ground := _ground_of(p)
	# Ledges, pilasters and the cornice.
	if float(s.cornice) > 0.0:
		var out := float(s.cornice)
		_trim(Vector3(w * 2.0 + 0.1, 0.35, out), Transform3D(turn, at + n * out * 0.5 + Vector3.UP * (h - 0.2)), trim, seed_v)
		_trim(Vector3(w * 2.0 + 0.1, 0.5, out * 0.55), Transform3D(turn, at + n * out * 0.275 + Vector3.UP * (h - 0.6)), trim * 0.85, seed_v)
	if ground != "stoop" or float(s.bays) > 0.0:
		_trim(Vector3(w * 2.0, 0.3, 0.22), Transform3D(turn, at + n * 0.11 + Vector3.UP * (gh - 0.15)), trim, seed_v)
	var fh := float((_layouts[s.windows] as Array)[1])
	if int(s.belts) > 0:
		var y := gh + fh * int(s.belts)
		while y < h - 2.0:
			_trim(Vector3(w * 2.0, 0.22, 0.16), Transform3D(turn, at + n * 0.08 + Vector3.UP * y), trim, seed_v)
			y += fh * int(s.belts)
	if float(s.bays) > 0.0:
		var bays := maxi(roundi(w * 2.0 / float(s.bays)), 1)
		var foot := gh + (1.6 if ground == "dock" and brand != "" else 0.0)
		for k in bays + 1:
			# Only the ones at the corners reach the ground: the others would stand in doors, shop windows and names.
			var low := 0.0 if k == 0 or k == bays else foot
			var tall := h - 0.7 - low
			if tall < 1.5:
				continue
			var by := at + right * (w - 0.3) * (2.0 * k / bays - 1.0)
			_trim(Vector3(0.6, tall, 0.24), Transform3D(turn, by + n * 0.12 + Vector3.UP * (low + tall * 0.5)), tint.lerp(trim, 0.25), seed_v, C.BUILDINGS, s.wall)
			if low > gh:
				_trim(Vector3(0.72, 0.22, 0.32), Transform3D(turn, by + n * 0.16 + Vector3.UP * low), trim, seed_v)
	var color := _lin(String(_sign_of(brand).get("color", "d8d0b8")))
	match "inside" if not inside.is_empty() else ground:
		"inside": _room(at, n, w, gh, p, tint, String(s.wall), seed_v, color, rec, inside)
		"shop": _shopfront(at, n, w, gh, s, r, p, brand, color, rec, rooms)
		"dock": _dock(at, n, w, gh, r, p, rec, rooms)
		"lobby": _lobby(at, n, w, gh, p, rec, rooms)
		_: _stoop(at, n, w, gh, r, p, rec, trim, rooms, home)
	if brand != "":
		r.randf()                      # what used to pick the side of the blade sign: the draws after it stay the same
		var signs := Signs.new(_m, n)
		signs.gives_way = Signs.MODEL if Kit.count("signs", brand) > 0 else Signs.OWN
		var hung := signs.hang(at, w, gh, h, ground, brand, _sign_of(brand), p.use, int(p.seed), float(s.pitch) <= 0.0)
		var b := _sign_of(brand).duplicate()
		for k: String in ["use", "open", "titles", "chain", "one", "look"]:
			b.erase(k)
		var o := at + _o
		src.places.signs.append({"id": p.id, "brand": brand, "x": snappedf(o.x, 0.001), "y": snappedf(o.y, 0.001), "z": snappedf(o.z, 0.001), "yaw": snappedf(atan2(n.x, n.z), 0.0001), "w": snappedf(w, 0.001), "gh": snappedf(gh, 0.001),
			"h": snappedf(h, 0.001), "ground": ground, "use": p.use, "seed": int(p.seed), "flat": float(s.pitch) <= 0.0, "b": b, "out": hung.get("out", [])})
		if not src.places.rooms.is_empty() and String(((src.places.rooms[-1] as Dictionary).get("of", {}) as Dictionary).get("id", "")) == String(p.id):
			(src.places.rooms[-1] as Dictionary).of.hung = hung


## A row of data/props.json that belongs to a front, its own front to the street.
func _hang(kind: String, at: Vector3, n: Vector3) -> void:
	var q := (at + _o).snappedf(0.001)
	src.places.props.append([kind, q.x, q.y, q.z, snappedf(atan2(-n.x, -n.z), 0.0001)])


func _door(at: Vector3, n: Vector3, wide: float, tall: float, c: Color, glass: bool, p: Dictionary, rec: Dictionary, main: bool = true) -> void:
	var turn := Basis(Vector3.UP.cross(n), Vector3.UP, n)
	_paint(Vector3(wide + 0.24, tall + 0.12, 0.16), Transform3D(turn, at + Vector3.UP * (tall + 0.12) * 0.5 + n * 0.02), c * 0.6)
	_paint(Vector3(wide, tall, 0.1), Transform3D(turn, at + Vector3.UP * tall * 0.5 + n * 0.09), c)
	if glass:
		_glow(Vector3(wide - 0.3, tall - 0.75, 0.02), Transform3D(turn, at + Vector3.UP * (tall * 0.5 + 0.22) + n * 0.145), GLASS, 0.0)
	_paint(Vector3(0.05, 0.3, 0.07), Transform3D(turn, at + turn.x * (wide * 0.5 - 0.14) + Vector3.UP * 1.05 + n * 0.17), Color(0.5, 0.42, 0.25))
	if main:
		var o := at + _o
		src.places.doors.append({"id": "%s_door" % p.id, "x": o.x, "y": o.y, "z": o.z, "yaw": atan2(n.x, n.z), "use": p.use, "brand": rec.brand, "name": rec.get("name", "")})


func _shopfront(at: Vector3, n: Vector3, w: float, gh: float, s: Dictionary, r: RandomNumberGenerator, p: Dictionary, brand: String, color: Color, rec: Dictionary, rooms: Dictionary) -> void:
	var right := Vector3.UP.cross(n)
	var turn := Basis(right, Vector3.UP, n)
	var frame := [IRON * 2.0, _lin("2f3d34"), _lin("4a2f26"), _lin("3a3a36")][r.randi() % 4] as Color
	var door_at := clampf(r.randf_range(-0.5, 0.5) * w, -w + 1.2, w - 1.2)
	var spans: Array = [[-w + 0.4, door_at - 0.8], [door_at + 0.8, w - 0.4]]
	if not rooms.is_empty():
		door_at = snappedf(clampf(door_at, -float(rooms.w) * 0.5 + 1.0, float(rooms.w) * 0.5 - 1.0), 0.01)
		_open(at, n, w, gh, rooms, door_at, 0.45, 99, frame, "front_%s" % ["red", "green", "oak"][int(p.seed) % 3] if p.use == "bar" else "glass_door", r.randf() < 0.75, p, rec)
		spans = []
	else:
		_door(at + right * door_at, n, 1.05, 2.25, frame, true, p, rec)
	# Glass on either side of the door, over a knee wall.
	for span: Array in spans:
		var a := float(span[0])
		var b := float(span[1])
		if b - a < 1.0:
			continue
		var panes := maxi(roundi((b - a) / 2.2), 1)
		var pw := (b - a) / panes
		var lit := r.randf() < 0.75
		var shades := r.randi() % 90 % 6
		_paint(Vector3(b - a, 0.5, 0.14), Transform3D(turn, at + right * (a + b) * 0.5 + Vector3.UP * 0.25 + n * 0.07), frame)
		_paint(Vector3(b - a, 0.14, 0.14), Transform3D(turn, at + right * (a + b) * 0.5 + Vector3.UP * 2.9 + n * 0.07), frame)
		for k in panes:
			var mid := at + right * (a + pw * (k + 0.5))
			_pane(Vector3(pw - 0.1, 2.4, 0.04), Transform3D(turn, mid + Vector3.UP * 1.7 + n * 0.05), lit, "shop_" + Plan.kind_of(p.use, rec.get("name", "")), shades, Vector2(w * 2.0, 3.4), Vector2(a + pw * (k + 0.5), 1.7))
			_paint(Vector3(0.1, 2.5, 0.14), Transform3D(turn, mid + right * pw * 0.5 + Vector3.UP * 1.7 + n * 0.07), frame)
	if r.randf() < float(s.awning):
		_awning(at + Vector3.UP * 3.05, n, w - 0.3, [_lin("2e4a3e"), _lin("6e2f28"), _lin("2c3f55"), _lin("7a6a3e"), color * 0.35][r.randi() % 5])
	# A lamp over the door.
	_glow(Vector3(0.3, 0.14, 0.2), Transform3D(turn, at + right * door_at + Vector3.UP * 2.55 + n * 0.2), Color(1.0, 0.78, 0.5), 3.5)
	_wash(Transform3D(turn, at + right * door_at), 2.55, 1.7, Color(1.0, 0.78, 0.5))
	if brand != "" and p.use in ["cafe", "bar"]:       # tables outside
		for k: float in [-0.6, 0.6]:
			var t := at + right * clampf(door_at + k * w, -w + 1.0, w - 1.0) + n * 0.8
			var paved := _paved(src, t.x + _o.x, t.z + _o.z)
			t.y = t.y if is_nan(paved) else paved - _o.y
			src.places.blocks.append([snappedf(t.x + _o.x, 0.01), snappedf(t.z + _o.z, 0.01), 0.5])
			_hang("cafe_set", t, n)


## A front with a door that opens and windows that break. Returns the middles of those. What is behind them is made up as soon
## as somebody is near; from further away it is painted on.
func _open(at: Vector3, n: Vector3, w: float, gh: float, rooms: Dictionary, door_at: float, sill: float, most: int, frame: Color, leaf: String, lit: bool, p: Dictionary, rec: Dictionary) -> Array:
	var up: float = rooms.up
	var xf := Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), at + Vector3.UP * up)
	var yaw := atan2(n.x, n.z)
	var f := Plan.front(rooms.w, door_at, DOOR, sill, most)
	var gaps: Array = [[door_at - DOOR * 0.5, door_at + DOOR * 0.5, 0.0, 2.12]]
	for x: float in f.panes:
		gaps.append([x - 0.79, x + 0.79, sill, sill + 1.75])
	_holed(xf, w, -up, gh - up, gaps)
	var bar := func(x: float, y: float, wide: float, tall: float) -> void:
		_paint(Vector3(wide, tall, 0.1), xf.translated_local(Vector3(x, y, 0.03)), frame)
	var looks: Array = []
	for g: Array in gaps:
		var x := (float(g[0]) + float(g[1])) * 0.5
		var wide := float(g[1]) - float(g[0])
		var y := (float(g[2]) + float(g[3])) * 0.5
		var tall := float(g[3]) - float(g[2])
		bar.call(x, float(g[3]) + 0.05, wide + 0.2, 0.1)
		bar.call(x - wide * 0.5 - 0.05, y, 0.1, tall)
		bar.call(x + wide * 0.5 + 0.05, y, 0.1, tall)
		if float(g[2]) > 0.0:
			bar.call(x, float(g[2]) - 0.05, wide + 0.2, 0.1)
		var glass := float(g[2]) > 0.0 or leaf == "glass_door"
		if glass:
			looks.append([_m, Vector3(wide, tall, 0.02), xf.translated_local(Vector3(x, y, -0.17)), lit, Vector2(x, y), &"backdrop"])
		else:
			_m.box(&"backdrop", C.PROPS, Vector3(wide, tall, 0.02), xf.translated_local(Vector3(x, y, -0.17)), frame)
	var out := func(q: Vector3) -> Vector3: return (xf * q + _o).snappedf(0.001)
	for x: float in f.panes:
		var q: Vector3 = out.call(Vector3(x, sill, -0.1))
		src.places.props.append(["pane", q.x, q.y, q.z, snappedf(yaw, 0.001)])
	var h: Vector3 = out.call(Vector3(door_at - DOOR * 0.5 + 0.01, 0.0, -0.1))
	var id := "%s_door" % p.id
	var o: Vector3 = out.call(Vector3(door_at, 0.0, 0.0))
	src.places.doors.append({"id": id, "x": o.x, "y": o.y, "z": o.z, "yaw": yaw, "use": p.use, "brand": rec.brand, "name": rec.get("name", ""), "guard": StoreRules.guarded(p.id, Plan.kind_of(p.use, rec.get("name", "")), p.beat)})
	var mid: Vector3 = out.call(Vector3.ZERO)
	var room := {"id": p.id, "kind": "plan", "door": id, "x": mid.x, "y": mid.y, "z": mid.z, "yaw": yaw, "leaf": (src.places.gates as Array).size(), "inner": 0, "panes": f.panes, "sill": sill,
		"of": {"id": p.id, "tier": StoreRules.tier(p.id, Plan.kind_of(p.use, rec.get("name", "")), p.beat), "beat": p.beat, "seed": int(p.seed), "use": p.use, "name": rec.get("name", ""), "w": rooms.w, "deep": rooms.deep, "h": rooms.h, "gh": snappedf(gh, 0.01), "door": door_at}}
	if rooms.has("top") and Plan.goes_up(p.use, rec.get("name", "")):               # there may be a floor upstairs
		room.of.top = rooms.top
	if p.has("home"):                  # and rooms under the roof
		var under := Homes.loft(p, _floors(p, _style(p)), snappedf(_tall(p) - float(rooms.up), 0.01))
		if not under.is_empty():
			room.of.loft = under
			if Plan.floors(room.of) < (2 if Plan.climb(room.of.merged({"loft": {"form": "full"}}, true)) > 0.0 else 1):
				room.of.erase("loft")
				p.home.erase("loft")
	for k: String in ["below", "below_from", "rear", "links", "drain"]:
		if rooms.has(k) and Plan.goes_up(p.use, rec.get("name", "")):
			room.of[k] = rooms[k]
	if leaf == "glass_door" and p.use != "office":
		_hang("shop_step", xf * Vector3(door_at, 0.0, 0.0), xf.basis.z)
	src.places.gates.append({"kind": leaf, "x": h.x, "y": h.y, "z": h.z, "yaw": snappedf(yaw, 0.0001), "locked": p.use == "apartments"})
	src.places.rooms.append(room)
	_planned.append(room)
	_late.append({"panes": looks, "over": _over})
	_over = {}
	return f.panes


## The back door: the piece of wall around it, a lamp over it and a step before it. x: where, seen from behind; y: how far
## over the street in front.
func _rear(p: Dictionary, s: Dictionary, at: Vector3, n: Vector3, w: float, tint: Color, seed_v: float, x: float, y: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), at + Vector3.UP * y)
	_tone = [tint, String(s.wall), seed_v]
	var x0 := maxf(x - DOOR_WALL, -w)
	var x1 := minf(x + DOOR_WALL, w)
	for q: Array in [[x0, x - DOOR * 0.5, -0.42, 2.75], [x + DOOR * 0.5, x1, -0.42, 2.75], [x - DOOR * 0.5, x + DOOR * 0.5, 2.12, 2.75], [x - DOOR * 0.5, x + DOOR * 0.5, -0.42, 0.0]]:
		_trim(Vector3(float(q[1]) - float(q[0]), float(q[3]) - float(q[2]), 0.2), xf.translated_local(Vector3((float(q[0]) + float(q[1])) * 0.5, (float(q[2]) + float(q[3])) * 0.5, -0.1)), tint, seed_v, C.ALWAYS, String(s.wall),
			Vector2((float(q[0]) + float(q[1])) * 0.5, (float(q[2]) + float(q[3])) * 0.5 + y))
	var frame := Color(0.045, 0.05, 0.05)
	_paint(Vector3(DOOR + 0.2, 0.1, 0.12), xf.translated_local(Vector3(x, 2.17, 0.02)), frame)
	for k: float in [-1.0, 1.0]:
		_paint(Vector3(0.1, 2.12, 0.12), xf.translated_local(Vector3(x + k * (DOOR * 0.5 + 0.05), 1.06, 0.02)), frame)
	_m.box(&"concrete", C.ALWAYS, Vector3(1.7, 0.4, 1.0), xf.translated_local(Vector3(x, -0.21, 0.5)), Color(0.72, 0.71, 0.68))
	_hang("back_step", xf * Vector3(x, 0.0, 0.0), n)
	_paint(Vector3(0.22, 0.12, 0.2), xf.translated_local(Vector3(x, 2.52, 0.1)), IRON * 2.0)
	_glow(Vector3(0.16, 0.05, 0.14), xf.translated_local(Vector3(x, 2.44, 0.12)), Color(1.0, 0.72, 0.42), 3.0)
	_wash(xf.translated_local(Vector3(x, 0.0, 0.02)), 2.44, 1.5, Color(1.0, 0.72, 0.42))
	var h: Vector3 = (xf * Vector3(x - DOOR * 0.5 + 0.01, 0.0, -0.1) + _o).snappedf(0.001)
	src.places.gates.append({"kind": "back_door", "x": h.x, "y": h.y, "z": h.z, "yaw": snappedf(atan2(n.x, n.z), 0.0001), "locked": true})


## The doors between the rooms: the plans are worked out on every core, then hung in the order of the lots.
func _inner_doors() -> void:
	Plan.prepare()
	var by := {}
	for room: Dictionary in _planned:
		by[room.id] = room.of
	for of: Dictionary in by.values():     # a tunnel needs two ends: a jail has no basement
		if of.has("links"):
			of.links = (of.links as Array).filter(func(l: Dictionary) -> bool: return (by.get(l.to, {}) as Dictionary).has("links"))
	var made: Array = []
	made.resize(_planned.size())
	var looks: Array = []              # not made.duplicate(): the two would share their memory until the first write, and that comes from many threads at once
	looks.resize(_planned.size())
	var todo := _planned
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var row := Plan.make(todo[i].of)
		made[i] = row.doors
		looks[i] = {"pal": row.pal, "kind": row.kind, "tables": (row.tables as Array).size(), "over": row.get("over", []), "drain": row.get("drain", {})}
		if row.has("camera"):
			looks[i].camera = row.camera, todo.size(), -1, true, "plans")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i in todo.size():
		var room: Dictionary = todo[i]
		if int(looks[i].tables) > 0:
			room.of.tables = looks[i].tables
		_painted(_late[i], room.of, looks[i])
		if (looks[i] as Dictionary).has("camera"):
			room.camera = looks[i].camera
		var xf := Transform3D(Basis(Vector3.UP, float(room.yaw)), Vector3(room.x, room.y, room.z))
		if not (looks[i].drain as Dictionary).is_empty():      # the drain has to know where its wall is open
			var of: Dictionary = room.of.drain
			var r: Dictionary = src.places.sewers[int(of.row)]
			var q := xf * Vector3(float(looks[i].drain.x), 0.0, float(of.far))
			(r.doors as Array).append({"z": snappedf(q.z, 0.001), "side": signf(q.x - float(r.x)), "long": snappedf(float(of.far) - float(looks[i].drain.z), 0.01), "id": room.id, "knob": of.knob})
		room.first = (src.places.gates as Array).size()
		room.inner = (made[i] as Array).size()
		for d: Array in made[i]:
			var q := (xf * Vector3(d[1], float(d[4]) if d.size() > 4 else 0.0, d[2])).snappedf(0.001)
			src.places.gates.append({"kind": d[0], "x": q.x, "y": q.y, "z": q.z, "yaw": snappedf(float(room.yaw) + float(d[3]), 0.0001), "locked": d[0] == "cellar_door"})


## What one sees of planned rooms from the other side of the street: this kind of shop, in its colors, with the counter on its side, and
## through the windows over it the rooms that really are up there.
func _painted(late: Dictionary, of: Dictionary, row: Dictionary) -> void:
	var set_ := Windows.id_of("shop_" + String(row.kind))
	for q: Array in late.panes:
		(q[0] as Merge).box(q[5], C.PROPS, q[1], q[2], Color(float(of.w) / 32.0, float(of.h) / 8.0, 0.0), Vector2(1.0 if q[3] else 0.0, Windows.pane(set_, int(row.pal), float(of.door) < -0.6)), ROUND, q[4])
	if (late.over as Dictionary).is_empty():
		return
	var o: Dictionary = late.over
	_m = o.m
	var count := maxi(roundi(float(o.w) * 2.0 / float((_layouts[o.layout] as Array)[0])), 1)
	var high := (float(o.y1) - float(o.y0)) / int(o.rows)
	for j in int(o.rows):
		var y0 := float(o.y0) + high * j
		var kinds: Array = row.over[j] if j < (row.over as Array).size() else []
		if kinds.is_empty() and String(row.kind) == "home" and Plan.climb(of) > 0.0:      # the living room is all along the front
			var n := maxi(roundi(float(o.w) * 2.0 / 6.0), 1)
			for k in n:
				kinds.append(["living", -float(o.w) + float(o.w) * 2.0 * (k + 1) / n])
		if kinds.is_empty() or count > Windows.HALF * 2 or count < kinds.size():
			_lives = o.lives
			_wall(o.at, o.n, o.w, y0, y0 + high, o.tint, o.wall, o.seed, o.layout, o.y0)
			continue
		var each := float(o.w) * 2.0 / count
		var a := 0
		for k in kinds.size():
			var b := count
			if k < kinds.size() - 1:   # each row over the front ends where its wall stands
				b = clampi(roundi((float(kinds[k][1]) + float(o.w)) / each), a + 1, count - (kinds.size() - 1 - k))
			_wall(o.at, o.n, o.w, y0, y0 + high, o.tint, o.wall, o.seed, o.layout, o.y0, C.ALWAYS, -float(o.w) + a * each, -float(o.w) + b * each, Windows.code_one(Windows.id_of(kinds[k][0]), a - count / 2, b - a))
			a = b


## The ground floor's front wall from y0 to y1 with gaps in it: [from, to, bottom, top].
func _holed(xf: Transform3D, w: float, y0: float, y1: float, gaps: Array) -> void:
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var solid := func(x0: float, x1: float, a: float, b: float) -> void:
		if x1 - x0 > 0.01 and b - a > 0.01:
			_trim(Vector3(x1 - x0, b - a, 0.2), xf.translated_local(Vector3((x0 + x1) * 0.5, (a + b) * 0.5, -0.1)), _tone[0], _tone[2], C.ALWAYS, _tone[1], Vector2((x0 + x1) * 0.5, (a + b) * 0.5 - y0))
	var x := -w
	for g: Array in gaps:
		solid.call(x, float(g[0]), y0, y1)
		solid.call(float(g[0]), float(g[1]), y0, float(g[2]))
		solid.call(float(g[0]), float(g[1]), float(g[3]), y1)
		x = float(g[1])
	solid.call(x, w, y0, y1)


## A shop one can walk into: a front with real windows and a door that opens, and what stands behind it.
func _room(at: Vector3, n: Vector3, w: float, gh: float, p: Dictionary, tint: Color, wall: String, seed_v: float, color: Color, rec: Dictionary, room: Dictionary) -> void:
	var turn := Basis(Vector3.UP.cross(n), Vector3.UP, n)
	var xf := Transform3D(turn, at)
	var yaw := atan2(n.x, n.z)
	var f: Dictionary = room.front
	var sill := float(f.sill)
	var gaps: Array = [[float(f.door[0]) - float(f.door[1]) * 0.5, float(f.door[0]) + float(f.door[1]) * 0.5, 0.0, float(f.door[2])]]
	for x: float in f.panes:
		gaps.append([x - 0.79, x + 0.79, sill, sill + 1.75])
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var solid := func(x0: float, x1: float, y0: float, y1: float) -> void:
		if x1 - x0 > 0.01 and y1 - y0 > 0.01:
			_trim(Vector3(x1 - x0, y1 - y0, 0.2), xf.translated_local(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -0.1)), tint.darkened(0.12), seed_v, C.ALWAYS, wall, Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5))
	var x := -w
	for g: Array in gaps:
		solid.call(x, float(g[0]), 0.0, gh)
		solid.call(float(g[0]), float(g[1]), 0.0, float(g[2]))
		solid.call(float(g[0]), float(g[1]), float(g[3]), gh)
		x = float(g[1])
	solid.call(x, w, 0.0, gh)
	var boxes: Array = room.boxes
	if not _passage.is_empty():
		var more := Plan.passage(float(_passage[0]), -float(room.size[2]), float(_passage[1]), int(p.seed), float(_passage[2]))
		boxes = boxes + (more.boxes as Array) + (more.lamps as Array)
	for b: Array in boxes:
		var c: Array = b[3]
		if b.size() > 5:               # a model stands there: src/view/interior_view.gd
			_m.block(Vector3(b[1][0], b[1][1], b[1][2]), xf.translated_local(Vector3(b[2][0], b[2][1], b[2][2])))
			continue
		var info := Vector2(float(b[4]) if b.size() > 4 else 0.0, 0.0)
		if b[0] == "inner":
			info = Walls.info(Vector3(b[1][0], b[1][1], b[1][2]), Vector3(b[2][0], b[2][1], b[2][2]), info.x, 0.0, true)
		_m.box(StringName(b[0]), C.PROPS, Vector3(b[1][0], b[1][1], b[1][2]), xf.translated_local(Vector3(b[2][0], b[2][1], b[2][2])), Color(c[0], c[1], c[2]), info)
	var out := func(q: Vector3) -> Vector3: return (xf * q + _o).snappedf(0.001)
	for px: float in f.panes:
		var q: Vector3 = out.call(Vector3(px, sill, -0.1))
		src.places.props.append(["pane", q.x, q.y, q.z, snappedf(yaw, 0.001)])
	for d: Array in room.doors:
		var q: Vector3 = out.call(Vector3(float(d[1]), 0.0, float(d[2]) - (0.1 if float(d[2]) == 0.0 else 0.0)))
		src.places.gates.append({"kind": d[0], "x": q.x, "y": q.y, "z": q.z, "yaw": snappedf(yaw + float(d[3]), 0.0001), "locked": false})
	var o: Vector3 = out.call(Vector3(float(f.door[0]), 0.0, 0.0))
	src.places.doors.append({"id": "%s_door" % p.id, "x": o.x, "y": o.y, "z": o.z, "yaw": yaw, "use": p.use, "brand": rec.brand, "name": rec.get("name", "")})
	var mid: Vector3 = out.call(Vector3.ZERO)
	src.places.rooms.append({"id": p.id, "kind": p.inside, "door": "%s_door" % p.id, "x": mid.x, "y": mid.y, "z": mid.z, "yaw": yaw})
	_awning(at + Vector3.UP * 3.05, n, w - 0.3, color * 0.35)
	_glow(Vector3(0.3, 0.14, 0.2), xf.translated_local(Vector3(float(f.door[0]), 2.45, 0.1)), Color(1.0, 0.78, 0.5), 3.5)
	_wash(xf.translated_local(Vector3(float(f.door[0]), 0.0, 0.0)), 2.45, 1.7, Color(1.0, 0.78, 0.5))


func _awning(at: Vector3, n: Vector3, w: float, c: Color) -> void:
	var right := Vector3.UP.cross(n)
	var bands := maxi(roundi(w * 2.0 / 0.8), 2)
	# Something to stop the rain, and what falls from above.
	var slope := (n * 1.27 + Vector3.DOWN * 0.55).normalized()
	_m.block(Vector3(w * 2.0, 0.06, 1.38), Transform3D(Basis(right, slope.cross(right), slope), at + n * 0.715 + Vector3.DOWN * 0.31))
	var none: Array[Vector2] = [Vector2.ZERO, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]
	var both := func(p: Array[Vector3], col: Color) -> void:
		_m.quad(&"glow", C.PROPS, p, none, col)
		_m.quad(&"glow", C.PROPS, [p[3], p[2], p[1], p[0]] as Array[Vector3], none, col * 0.5)
	var top := at + n * 0.08
	var low := at + n * 1.35 + Vector3.DOWN * 0.55
	var drop := Vector3.DOWN * 0.15
	for k in bands:
		var a := right * (-w + 2.0 * w * k / bands)
		var b := right * (-w + 2.0 * w * (k + 1) / bands)
		var col := c if k % 2 == 0 else c.lerp(Color(0.6, 0.58, 0.52), 0.75)
		both.call([low + a, top + a, top + b, low + b] as Array[Vector3], col)
		both.call([low + drop + a, low + a, low + b, low + drop + b] as Array[Vector3], col)
		both.call([low + drop * 1.75 + a.lerp(b, 0.24), low + drop + a, low + drop + b, low + drop * 1.75 + a.lerp(b, 0.76)] as Array[Vector3], col)      # its hem
	for k: float in [-1.0, 1.0]:       # closed at the ends
		var e := right * w * k
		both.call([low + drop + e, low + e, top + e, top + Vector3.DOWN * 0.7 + e] as Array[Vector3], c)
	# The frame it is stretched over.
	var turn := Basis(right, Vector3.UP, n)
	_paint(Vector3(w * 2.0, 0.03, 0.03), Transform3D(turn, low + Vector3.DOWN * 0.03 - n * 0.03), IRON * 2.0)
	for k in maxi(roundi(w * 2.0 / 2.4), 1) + 1:
		_paint(Vector3(0.025, 0.025, 1.36), Transform3D(Basis(right, slope.cross(right), slope), at + right * lerpf(-w + 0.05, w - 0.05, k / float(maxi(roundi(w * 2.0 / 2.4), 1))) + n * 0.70 + Vector3.DOWN * 0.31), IRON * 2.0)


## Loading doors, a post on either side of each, and a small door for people.
func _dock(at: Vector3, n: Vector3, w: float, gh: float, r: RandomNumberGenerator, p: Dictionary, rec: Dictionary, rooms: Dictionary) -> void:
	var right := Vector3.UP.cross(n)
	var turn := Basis(right, Vector3.UP, n)
	var way_in := w - 1.3 if rooms.is_empty() else snappedf(minf(w - 1.3, float(rooms.w) * 0.5 - 0.8), 0.01)
	if not rooms.is_empty():
		_open(at, n, w, gh, rooms, way_in, 0.45, 0, _lin("4c5a52"), "steel_door", false, p, rec)
	else:
		_door(at + right * way_in, n, 0.95, 2.15, _lin("4c5a52"), false, p, rec)
	var room := w * 2.0 - 3.2
	var doors := maxi(int(room / 5.0), 1)
	var c := [_lin("5d6b66"), _lin("7a4a38"), _lin("8b8878")][r.randi() % 3] as Color
	for k in doors:
		var mid := at + right * (-w + 0.6 + room * (k + 0.5) / doors)
		var dw := minf(room / doors - 0.9, 3.8)
		if absf((mid - at).dot(right) - way_in) < dw * 0.5 + 0.85:
			continue                   # the small door is there
		if dw >= 2.5:
			dw = 3.6 if dw >= 3.6 and k % 3 != 1 else 2.5
			_hang("dock_door" if dw > 3.0 else "dock_door_small", mid, n)
		else:
			for y in 7:
				_paint(Vector3(dw, 0.46, 0.08 + 0.03 * (y % 2)), Transform3D(turn, mid + Vector3.UP * (0.25 + y * 0.47) + n * 0.05), c)
			_paint(Vector3(dw + 0.4, 0.3, 0.2), Transform3D(turn, mid + Vector3.UP * 3.55 + n * 0.1), IRON * 3.0)
		for e: float in [-1.0, 1.0]:
			if absf((mid - at).dot(right) + e * (dw * 0.5 + 0.3) - way_in) < 1.3:
				continue               # not in front of the small door
			var post := _o + mid + right * e * (dw * 0.5 + 0.3) + n * 0.35       # keeps trucks off the frame, as long as it stands
			src.places.props.append(["bollard", snappedf(post.x, 0.001), snappedf(post.y, 0.001), snappedf(post.z, 0.001), 0.0])
		_glow(Vector3(0.5, 0.16, 0.3), Transform3D(turn, mid + Vector3.UP * minf(3.95, gh - 0.4) + n * 0.25), Color(1.0, 0.66, 0.32), 3.5)
		_wash(Transform3D(turn, mid), minf(3.95, gh - 0.4), 2.6, Color(1.0, 0.66, 0.32))


func _lobby(at: Vector3, n: Vector3, w: float, gh: float, p: Dictionary, rec: Dictionary, rooms: Dictionary) -> void:
	var right := Vector3.UP.cross(n)
	var turn := Basis(right, Vector3.UP, n)
	var panes := maxi(roundi(w * 2.0 / 2.6), 2)
	var pw := (w * 2.0 - 0.6) / panes
	if not rooms.is_empty():
		_open(at, n, w, gh, rooms, 0.0, 0.45, 99, IRON * 4.0, "glass_door", true, p, rec)
		panes = 0
	for k in panes:
		var mid := at + right * (-w + 0.3 + pw * (k + 0.5))
		_pane(Vector3(pw - 0.14, gh - 1.0, 0.04), Transform3D(turn, mid + Vector3.UP * (gh - 1.0) * 0.5 + n * 0.05), true, "shop_" + Plan.kind_of(p.use, rec.get("name", "")), int(p.seed) % 6, Vector2(w * 2.0, gh - 0.3), Vector2(-w + 0.3 + pw * (k + 0.5), (gh - 1.0) * 0.5))
		_paint(Vector3(0.14, gh - 0.9, 0.2), Transform3D(turn, mid + right * pw * 0.5 + Vector3.UP * (gh - 0.9) * 0.5 + n * 0.1), IRON * 4.0)
	for k: float in [-0.62, 0.62] if panes > 0 else []:
		_door(at + right * k + n * 0.08, n, 1.1, 2.4, IRON * 4.0, true, p, rec, k < 0.0)
	# Low and short enough that whoever walks up to it still reads the sign over it.
	var low := 2.5 if not rooms.is_empty() else 2.75
	_hang("lobby_canopy", at + Vector3.UP * (low + 0.04), n)
	_m.block(Vector3(5.0, 0.22, 1.5), Transform3D(turn, at + Vector3.UP * (low + 0.12) + n * 0.75))
	_glow(Vector3(4.4, 0.04, 1.1), Transform3D(turn, at + Vector3.UP * low + n * 0.75), Color(1.0, 0.85, 0.65), 2.5)


func _stoop(at: Vector3, n: Vector3, w: float, gh: float, r: RandomNumberGenerator, p: Dictionary, rec: Dictionary, trim: Color, rooms: Dictionary, home: RefCounted = null) -> void:
	var right := Vector3.UP.cross(n)
	var turn := Basis(right, Vector3.UP, n)
	var x := snappedf(r.randf_range(-0.4, 0.4) * w, 0.01)
	var porch: Array = [0.0, 0.0, 0.0]
	if home != null:
		x = snappedf(float(p.home.door) * w, 0.01)
		porch = Homes.porch(p.home, w, x)
		home.make_porch(at, x, STEP_UP, gh)
	var deck := maxf(float(porch[0]) - 0.61, 0.0)      # how much further out the steps are
	var top := at + right * x
	var real: Array = []               # windows one can climb through
	var color := r.randi() % 4
	if not rooms.is_empty():
		real = _open(at, n, w, gh, rooms, x, 0.62, 1, trim * 0.8, "front_%s" % ["red", "blue", "green", "oak", "white"][r.randi() % 5], r.randf() < 0.5, p, rec)
	for k in 3:
		_trim(Vector3(1.9, 0.17 * (3 - k), 0.32), Transform3D(turn, top + n * (deck + 0.75 + k * 0.32) + Vector3.UP * 0.085 * (3 - k)), trim * 0.8, 3.0, C.BUILDINGS)
	if p.get("lawn", false):
		Garden.make(self, p, at, n, w, x, porch)
	if deck == 0.0:
		_trim(Vector3(1.9, 0.51, 0.62), Transform3D(turn, top + n * 0.3 + Vector3.UP * 0.255), trim * 0.8, 3.0, C.BUILDINGS)
	if rooms.is_empty():
		_door(top + Vector3.UP * STEP_UP, n, 0.95, 2.1, [_lin("5b2a24"), _lin("23405a"), _lin("33513f"), _lin("6a5632")][color], false, p, rec)
	if deck == 0.0:
		_hang("porch_hood", top, n)
		_m.block(Vector3(2.2, 0.12, 1.1), Transform3D(turn, top + n * 0.55 + Vector3.UP * 2.95))
		for k: float in [-1.0, 1.0]:
			_m.block(Vector3(0.1, 2.4, 0.1), Transform3D(turn, top + right * k * 0.95 + n * 0.98 + Vector3.UP * 1.7))
			_m.block(Vector3(0.06, 0.88, 0.88), Transform3D(turn, top + right * k * 0.95 + n * 0.48 + Vector3.UP * 0.95))
	_glow(Vector3(0.2, 0.2, 0.2), Transform3D(turn, top + right * 0.75 + n * 0.12 + Vector3.UP * 2.35), Color(1.0, 0.75, 0.45), 3.0)
	_wash(Transform3D(turn, top + right * 0.5 + Vector3.UP * STEP_UP), 1.9, 1.5, Color(1.0, 0.75, 0.45))
	# Windows at street level.
	var tower := -float(p.home.side) * w if home != null and p.home.turret else INF
	var wx := -w + 1.3
	while wx < w - 0.9:
		if absf(wx - x) > 1.7 and absf(wx - tower) > 2.4 and real.all(func(q: float) -> bool: return absf(wx - q) > 1.6):
			_paint(Vector3(1.3, 1.6, 0.1), Transform3D(turn, at + right * wx + Vector3.UP * 1.75 + n * 0.04), trim * 0.8)
			var lit := maxf(r.randf(), r.randf()) < 0.7      # two numbers: whatever is drawn after this must stay what it was
			var pane := Transform3D(turn, at + right * wx + Vector3.UP * 1.75 + n * 0.085)
			if not rooms.is_empty() and absf(wx) < float(rooms.w) * 0.5 - 0.6:      # the same home as behind the windows one can climb through
				(_late.back().panes as Array).append([_m, Vector3(1.1, 1.4, 0.04), pane, lit, Vector2(wx, 1.75 - float(rooms.up)), &"glow"])
			else:
				var k := absi(int(p.seed) + roundi(wx / 2.3))
				_pane(Vector3(1.1, 1.4, 0.04), pane, lit, ["living_small", "bedroom", "kitchen", "study", "living_small"][k % 5], k % 8, Vector2(3.4, 2.7), Vector2(0.0, 1.45))
		wx += 2.3


## Iron landings at every floor and a ladder beside them, from the ground to the roof. It can be climbed.
func _escape(at: Vector3, n: Vector3, w: float, gh: float, fh: float, floors: int, h: float, r: RandomNumberGenerator, door: float) -> void:
	var right := Vector3.UP.cross(n)
	var turn := Basis(right, Vector3.UP, n)
	var x := r.randf_range(-0.5, 0.5) * maxf(w - 3.0, 0.0)
	if absf(x + 1.8 - door) < 1.7:     # not in front of the back door
		x = door - 1.8 + (-1.7 if door > 0.0 else 1.7)
	for f in range(0, floors - 1):
		var mid := at + right * x + n * 0.6 + Vector3.UP * (gh + f * fh + 0.05)
		if mid.y < _ground(mid.x + _o.x, mid.z + _o.z) - _o.y + 2.4:
			continue                   # the alley climbs higher than the street out front
		_hang("fire_landing", mid + Vector3.UP * 0.02, n)
		_m.block(Vector3(2.8, 0.06, 1.2), Transform3D(turn, mid))
		for y: float in [0.5, 1.0]:
			_m.block(Vector3(2.8, 0.04, 0.04), Transform3D(turn, mid + n * 0.58 + Vector3.UP * y))
			_m.block(Vector3(0.04, 0.04, 1.2), Transform3D(turn, mid - right * 1.38 + Vector3.UP * y))
	var foot := at + right * (x + 1.8) + n * 0.2 + _o
	# The alley may lie above or below the street out front.
	foot.y = maxf(_ground(foot.x, foot.z), foot.y - 5.5)
	src.ladders.append({"x": foot.x, "y": foot.y, "z": foot.z, "top": at.y + h + PARAPET, "yaw": atan2(n.x, n.z)})


## The paving under a spot.
func _ground(x: float, z: float) -> float:
	var y := _paved(src, x, z)
	return 0.0 if is_nan(y) else y


static func _paved(source: MapSource, x: float, z: float) -> float:
	for p: Dictionary in source.pads:
		if z < float(p.z0) or z > float(p.z1):
			continue
		var xs: Array = p.xs
		for i in xs.size() - 1:
			if x >= float(xs[i]) and x <= float(xs[i + 1]):
				return lerpf(p.ys[i], p.ys[i + 1], (x - float(xs[i])) / (float(xs[i + 1]) - float(xs[i])))
	return NAN


## Drawn for every ladder in the map: {x, y, z, top, yaw}, the climber facing yaw.
func _ladder(l: Dictionary) -> void:
	var foot := Vector3(l.x, l.y, l.z)
	_at(foot)
	var turn := Basis(Vector3.UP, float(l.yaw))
	var tall := float(l.top) - foot.y
	for k: float in [-0.24, 0.24]:
		_m.box(&"glow", C.PROPS, Vector3(0.05, tall, 0.05), Transform3D(turn, foot - _o + turn.x * k + Vector3.UP * tall * 0.5), IRON * 1.5)
	var y := 0.3
	while y < tall:
		_m.box(&"glow", C.PROPS, Vector3(0.48, 0.035, 0.035), Transform3D(turn, foot - _o + Vector3.UP * y), IRON * 2.0)
		y += 0.32


# ------------------------------------------------------------------------------------------------------------- roofs
func _clutter(at: Vector3, n: Vector3, w: float, half: float, p: Dictionary, s: Dictionary, r: RandomNumberGenerator, tint: Color, seed_v: float) -> void:
	var turn := Basis(Vector3.UP.cross(n), Vector3.UP, n)
	var spots: Array = []
	var place := func(size: float) -> Vector3:
		for tries in 8:
			var at_ := Vector3(r.randf_range(-1, 1) * maxf(w - size - 0.8, 0.0), 0, r.randf_range(-1, 1) * maxf(half - size - 1.6, 0.0))
			if spots.all(func(q: Array) -> bool: return at_.distance_to(q[0]) > size + float(q[1])):
				spots.append([at_, size])
				return at_
		return Vector3.INF
	if w < 3.0 or half < 4.0 or float(s.clutter) <= 0.0:
		return
	var head: Vector3 = place.call(2.2)
	if head != Vector3.INF:            # the way up from inside
		_trim(Vector3(2.8, 2.6, 3.6), Transform3D(turn, at + turn * head + Vector3.UP * 1.3), tint.darkened(0.2), seed_v, C.BUILDINGS, s.wall)
		_paint(Vector3(0.9, 2.0, 0.08), Transform3D(turn, at + turn * (head + Vector3(0, 1.0, 1.83))), IRON * 4.0)
		Roofs.put(self, "door_lamp", at, n, head + Vector3(0, 2.25, 1.8))
		Roofs.put(self, "stair_house", at, n, head)
	if r.randf() < float(s.tank) and w > 5.0:
		var t: Vector3 = place.call(2.4)
		if t != Vector3.INF:
			for k in 4:
				_paint(Vector3(0.18, 2.4, 0.18), Transform3D(turn, at + turn * (t + Vector3(-1.1 if k % 2 == 0 else 1.1, 1.2, -1.1 if k < 2 else 1.1))), IRON * 2.0, C.BUILDINGS)
			_drum(&"planks", at + turn * (t + Vector3.UP * 2.4), 1.7, 1.7, 3.0, Color(0.9, 0.8, 0.7))
			_drum(&"paint", at + turn * (t + Vector3.UP * 5.4), 1.85, 0.1, 1.1, Color(0.10, 0.10, 0.10))
			Roofs.put(self, "tank_wood", at, n, t)
	for k in mini(int(w * half * 4.0 / 100.0 * float(s.clutter)) + 1, 9):
		var size := Vector3(r.randf_range(1.0, 2.6), r.randf_range(0.8, 1.7), r.randf_range(1.0, 2.2))
		var q: Vector3 = place.call(maxf(size.x, size.z) * 0.6)
		if q == Vector3.INF:
			continue
		r.randf()                      # was its color: whatever is drawn after this must stay what it was
		Roofs.put(self, "unit_big" if size.x > 2.1 and w > 7.0 else ("unit_mid" if size.x > 1.5 else "unit_small"), at, n, q)
	Roofs.dress(self, p, at, n, w, half, spots)


## An upright eight-sided drum or cone, sitting on `at`.
func _drum(mat: StringName, at: Vector3, r0: float, r1: float, h: float, c: Color) -> void:
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		var up := Vector3.UP * h
		var wide := r0 * TAU / 8.0
		_m.quad(mat, C.BUILDINGS, [at + db * r0, at + db * r1 + up, at + da * r1 + up, at + da * r0] as Array[Vector3],
			[Vector2(0, wide * (k + 1)), Vector2(h, wide * (k + 1)), Vector2(h, wide * k), Vector2(0, wide * k)] as Array[Vector2], c)


# ------------------------------------------------------------------------------------------------------------- signs
static func _text_width(t: String, h: float) -> float:
	return (t.length() * 0.92 - 0.25) * h


## Strokes of light, centered on `at`, facing n.
func _text(at: Vector3, n: Vector3, t: String, h: float, c: Color, power: float, cls: int = C.PROPS) -> void:
	var right := Vector3.UP.cross(n)
	var x := -_text_width(t, h) * 0.5
	for ch in t:
		_glyph(at + right * x, right, ch, h, c, power, cls)
		x += h * 0.92


## The same, one letter under the other.
func _text_down(at: Vector3, n: Vector3, t: String, h: float, c: Color, power: float, tall: float) -> void:
	var right := Vector3.UP.cross(n)
	var step := (tall - 0.4) / t.length()
	for k in t.length():
		_glyph(at - right * h * 0.33 + Vector3.UP * (tall * 0.5 - 0.2 - step * (k + 0.5)), right, t[k], minf(h, step * 0.8), c, power, C.BUILDINGS)


func _glyph(at: Vector3, right: Vector3, ch: String, h: float, c: Color, power: float, cls: int) -> void:
	var u := h / 6.0
	var half := maxf(h * 0.055, 0.018)
	for line: PackedVector2Array in VFont._strokes(ch):
		for k in line.size() - 1:
			var a := Vector2(line[k].x * u, (3.0 - line[k].y) * u)
			var b := Vector2(line[k + 1].x * u, (3.0 - line[k + 1].y) * u)
			var d := (b - a).normalized() * half
			var s := Vector2(-d.y, d.x)
			var p: Array[Vector3] = []
			for q: Vector2 in [a - d - s, a - d + s, b + d + s, b + d - s]:
				p.append(at + right * q.x + Vector3.UP * q.y)
			_m.quad(&"glow", cls, p, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], c, Vector2(power, 0.0))


# --------------------------------------------------------------------------------------------- lots without a building
func _parking(p: Dictionary, front: Vector3, n: Vector3) -> void:
	var right := Vector3.UP.cross(n)
	var turn := Basis(right, Vector3.UP, n)
	var w := (float(p.z1) - float(p.z0)) * 0.5
	var deep := float(p.x1) - float(p.x0)
	var on := func(q: Vector3) -> Vector3: return Vector3(q.x, _ground((q + _o).x, (q + _o).z), q.z)
	var k := 0
	while 4.0 + k * 2.8 < deep - 2.0:
		for side: float in [-1.0, 1.0]:
			var a: Vector3 = on.call(front - n * (4.0 + k * 2.8) + right * side * (w - 0.4))
			var b: Vector3 = on.call(a - right * side * 5.0)       # the line follows the slope, or half of it is under the ground
			var along := (a - b).normalized() * side
			_m.box(&"glow", C.PROPS, Vector3(4.6, 0.02, 0.1), Transform3D(Basis(along, n.cross(along), n), (a + b) * 0.5 + Vector3.UP * 0.02), Color(0.42, 0.42, 0.40))
			var stop: Vector3 = on.call(front - n * (5.4 + k * 2.8) + right * side * (w - 0.8))
			_paint(Vector3(0.18, 0.13, 1.8), Transform3D(turn, stop + Vector3.UP * 0.065), Color(0.45, 0.45, 0.42))
		k += 1
	_paint(Vector3(1.6, 2.4, 1.6), Transform3D(turn, front - n * 1.6 + right * (w - 1.4) + Vector3.UP * 1.2), _lin("3c5a52"))
	_glow(Vector3(1.0, 0.8, 1.64), Transform3D(turn, front - n * 1.6 + right * (w - 1.4) + Vector3.UP * 1.6), Color(0.10, 0.085, 0.06), 6.0)
	_paint(Vector3(0.14, 4.6, 0.14), Transform3D(turn, front - n * 0.6 - right * (w - 0.8) + Vector3.UP * 2.3), IRON * 2.0, C.BUILDINGS)
	var sign_at := front - n * 0.6 - right * (w - 0.8) + Vector3.UP * 4.4
	_paint(Vector3(0.16, 1.5, 1.5), Transform3D(turn, sign_at), _lin("1d4e89"), C.BUILDINGS)
	for e: float in [-1.0, 1.0]:
		_text(sign_at + right * e * 0.1, right * e, "P", 1.1, Color(1, 1, 1), 2.0, C.BUILDINGS)
	_fence(on.call(front - n * (deep - 0.25)), n, w, int(p.seed))


## Boards across the back of a lot, with a gate to the alley. at: the middle, on the ground.
func _fence(at: Vector3, n: Vector3, w: float, seed_v: int) -> void:
	const GATE := 1.2
	const PANEL := 2.4
	var r := RandomNumberGenerator.new()
	r.seed = seed_v ^ 0x6a7e
	var right := Vector3.UP.cross(n)
	var fits := int((w * 2.0 - GATE) / PANEL)
	var before := r.randi_range(mini(1, fits), maxi(fits - 1, 0))      # whole panels up to the gate
	var hinge := -w + before * PANEL
	var steel := r.randf() < 0.4
	var yaw := atan2(-right.z, right.x)
	for i in before + ceili((w - hinge - GATE) / PANEL):
		var c := -w + PANEL * (i + 0.5) if i < before else hinge + GATE + PANEL * (i - before + 0.5)
		var over := c + PANEL * 0.5 - w    # the last one overlaps the one before instead of standing out
		var o := at + right * (c - maxf(over, 0.0)) + n * (0.05 if over > 0.0 else 0.0) + _o
		src.places.props.append(["sheets" if steel else "boards", snappedf(o.x, 0.001), snappedf(o.y, 0.001), snappedf(o.z, 0.001), snappedf(yaw, 0.001)])
	var h := at + right * (hinge + 0.02) + _o
	src.places.gates.append({"kind": "steel_gate" if steel else "board_gate", "x": snappedf(h.x, 0.001), "y": snappedf(h.y, 0.001), "z": snappedf(h.z, 0.001),
		"yaw": snappedf(yaw, 0.0001), "locked": r.randf() < 0.45})


# ------------------------------------------------------------------------------------------------------- pier halls
func _hall(h: Dictionary) -> void:
	var mid := Vector3((float(h.x0) + float(h.x1)) * 0.5, float(h.y), (float(h.z0) + float(h.z1)) * 0.5)
	_at(mid)
	mid -= _o
	var len_ := (float(h.x1) - float(h.x0)) * 0.5
	var half := (float(h.z1) - float(h.z0)) * 0.5
	var tall := float(h.h)
	var r := RandomNumberGenerator.new()
	r.seed = int(h.seed)
	var tint := _lin(["7d8f8a", "8c4537", "8b9a86", "70808c"][r.randi() % 4])
	if h.wall == "concrete":
		tint = _lin("b9b6aa")
	var sv := float(h.seed)
	var open: bool = h.market
	var gap := minf(half - 1.0, 4.0) if open else 0.0
	for k: float in [-1.0, 1.0]:
		var z := Vector3(0, 0, k)
		_wall(mid + z * half, z, len_, -0.2, tall, tint, h.wall, sv, "loft" if h.wall != "metal" else "", 0.0)
		if open and full:
			_wall(mid + z * (half - 0.2), -z, len_, 0.0, tall, tint * 0.8, h.wall, sv)
		var x := Vector3(k, 0, 0)
		for face: float in ([1.0, -1.0] if open and full else [1.0]):
			var at := mid + x * (len_ - (0.2 if face < 0.0 else 0.0))
			if gap > 0.0:
				for e: float in [-1.0, 1.0]:
					_wall(at + Vector3(0, 0, e * (half + gap) * 0.5), x * face, (half - gap) * 0.5, -0.2, tall, tint, h.wall, sv)
				_wall(at, x * face, gap, 4.6, tall, tint, h.wall, sv)
			else:
				_wall(at, x * face, half, -0.2, tall, tint, h.wall, sv)
	_gable(mid + Vector3.UP * tall, Vector3.RIGHT, half, len_, 0.42, tint, sv, r, {"kind": Roofs.KINDS.find("metal"), "age": 0.85, "tint": 0.5})
	if not full:
		return
	var text := String(h.sign)
	for k: float in [-1.0, 1.0]:
		var x := Vector3(k, 0, 0)
		var size := minf((half * 2.0 - 1.0) / (text.length() * 0.92), 1.5)
		var at := mid + x * (len_ + 0.12) + Vector3.UP * (tall - 1.0)
		var turn := Basis(Vector3.UP.cross(x), Vector3.UP, x)
		_paint(Vector3(_text_width(text, size) + size, size * 1.6, 0.14), Transform3D(turn, at), IRON * 1.5, C.BUILDINGS)
		_text(at + x * 0.09, x, text, size, Color(1.0, 0.36, 0.2) if open else Color(0.85, 0.8, 0.65), 3.0 if open else 0.6, C.BUILDINGS)
		if not open:
			_dock(mid + x * len_, x, minf(half, 6.0), 4.4, r, {"id": h.id + ("e" if k > 0 else "w"), "use": "warehouse"}, {"brand": ""}, {})
	if open:
		_inside(mid, len_, half, tall, r, String(h.wall) == "siding")


## Posts, lamps and stalls down both sides of an open hall; benches instead of stalls in the ferry terminal.
func _inside(mid: Vector3, len_: float, half: float, tall: float, r: RandomNumberGenerator, stalls: bool) -> void:
	var x := -len_ + 4.0
	var k := 0
	while x < len_ - 3.0:
		for e: float in [-1.0, 1.0]:
			_m.box(&"planks", C.BUILDINGS, Vector3(0.3, tall, 0.3), Transform3D(Basis(), mid + Vector3(x, tall * 0.5, e * (half - 3.6 if stalls else half - 0.6))), Color(1.3, 1.2, 1.0))
			_glow(Vector3(0.5, 0.18, 0.5), Transform3D(Basis(), mid + Vector3(x + 3.0, 3.7, e * maxf(half - 4.4, 1.6))), Color(1.0, 0.8, 0.52), 4.0)
			if stalls:
				var at := mid + Vector3(x + 3.0, 0, e * (half - 2.6))
				var c := [_lin("2e5a4e"), _lin("7a2f28"), _lin("2c4a66"), _lin("8a7434")][(k + int(e)) & 3] as Color
				_paint(Vector3(4.4, 0.9, 1.1), Transform3D(Basis(), at + Vector3.UP * 0.45), c)
				_paint(Vector3(4.3, 0.12, 1.3), Transform3D(Basis(Vector3.RIGHT, 0.16 * -e), at + Vector3.UP * 0.98), Color(0.62, 0.68, 0.70))
				for n in 7:            # the catch, on ice
					var fish := [Color(0.45, 0.16, 0.10), Color(0.24, 0.28, 0.30), Color(0.40, 0.38, 0.32)][r.randi() % 3] as Color
					_glow(Vector3(0.16, 0.09, 0.62), Transform3D(Basis(Vector3.UP, r.randf_range(-0.4, 0.4)), at + Vector3(-1.8 + n * 0.6, 1.09, r.randf_range(-0.2, 0.2))), fish, 0.0)
				_awning(at + Vector3(0, 3.0, e * 0.7), Vector3(0, 0, -e), 2.2, c)
			else:
				var at := mid + Vector3(x + 3.0, 0, e * (half - 1.6))
				_paint(Vector3(3.2, 0.1, 0.5), Transform3D(Basis(), at + Vector3.UP * 0.46), _lin("7a5a3a"))
				_paint(Vector3(3.0, 0.4, 0.1), Transform3D(Basis(), at + Vector3.UP * 0.2), IRON * 2.0)
				_paint(Vector3(3.2, 0.5, 0.08), Transform3D(Basis(), at + Vector3(0, 0.8, e * 0.25)), _lin("7a5a3a"))
		x += 6.0
		k += 1


# ------------------------------------------------------------------------------------------------- street furniture
static func _make_kit() -> void:
	if not _kit.is_empty():
		return
	var add := func(key: String, boxes: Array, blocks: Array) -> void:
		var m := Merge.new()
		for b: Array in boxes:         # [material, size, middle, color, shine, turn about x]
			var turn := Basis(Vector3.RIGHT, float(b[5])) if b.size() > 5 else Basis()
			m.box(StringName(b[0]), C.PROPS, b[1], Transform3D(turn, b[2]), b[3], Vector2(float(b[4]) if b.size() > 4 else 0.0, 0.0))
		_kit[key] = {"parts": m.commit()[0].surfaces, "blocks": blocks}
	var iron := Color(0.04, 0.055, 0.05)
	add.call("lamp_low", [["paint", Vector3(0.1, 3.4, 0.1), Vector3(0, 1.7, 0), iron], ["glow", Vector3(0.3, 0.4, 0.3), Vector3(0, 3.5, 0), Color(1.0, 0.75, 0.45), 5.0],
		["paint", Vector3(0.4, 0.08, 0.4), Vector3(0, 3.74, 0), iron]], [[Vector3(0.2, 3.4, 0.2), Vector3(0, 1.7, 0)]])
	var rail: Array = [["paint", Vector3(0.07, 0.06, 3.0), Vector3(0, 1.05, 0), iron], ["paint", Vector3(0.04, 0.04, 3.0), Vector3(0, 0.12, 0), iron]]
	for k in 15:
		rail.append(["paint", Vector3(0.025, 0.95, 0.025), Vector3(0, 0.58, -1.4 + k * 0.2), iron])
	rail.append(["paint", Vector3(0.09, 1.1, 0.09), Vector3(0, 0.55, -1.5), iron])
	add.call("rail", rail, [[Vector3(0.12, 1.08, 3.0), Vector3(0, 0.54, 0)]])
	add.call("curb", [["planks", Vector3(0.3, 0.24, 2.8), Vector3(0, 0.2, 0), Color(1.1, 1.0, 0.9)]], [[Vector3(0.3, 0.32, 3.0), Vector3(0, 0.16, 0)]])


func _furniture(c: Dictionary) -> void:
	_make_kit()
	var k: Dictionary = _kit[c.key]
	_at(c.at)
	var xf := Transform3D(Basis(Vector3.UP, float(c.yaw)), (c.at as Vector3) - _o)
	_m.copy(StringName(c.key), C.PROPS, k.parts, xf)
	if POOLS.has(c.key):
		_pool(c.at, float(c.yaw), POOLS[c.key])
	for b: Array in k.blocks:
		_m.block(b[0], xf.translated_local(b[1]))


## The light a lamp throws on the ground: a square laid over it that only adds light, and only at night. Far cheaper than
## a real light per lamp, of which the renderer takes eight per mesh.
func _pool(at: Vector3, yaw: float, look: Array) -> void:
	var mid := at + Basis(Vector3.UP, yaw) * Vector3(0, 0, float(look[0]))
	var half := float(look[1])
	var p: Array[Vector3] = []
	for k: Vector2 in [Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)]:
		var x := mid.x + k.x * half
		p.append(Vector3(x, at.y + (_ground(x, mid.z) - _ground(at.x, at.z) if _ground(x, mid.z) > 0.0 and _ground(at.x, at.z) > 0.0 else 0.0) + 0.02, mid.z + k.y * half) - _o)
	_m.quad(&"pool", C.BUILDINGS, p, [Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)] as Array[Vector2], look[2])


## The same for a lamp on a wall, `high` over the ground: down the wall and out onto the ground in front. foot: where the wall
## stands below it, z away from the wall.
func _wash(foot: Transform3D, high: float, wide: float, c: Color) -> void:
	var tall := minf(high * 0.62, wide * 1.15)
	var p: Array[Vector3] = []
	for k: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		p.append(foot * Vector3(k.x * wide, high - tall * 0.45 + k.y * tall, 0.03))
	_m.quad(&"pool", C.PROPS, p, [Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)] as Array[Vector2], c * 0.8)
	_pool(foot * Vector3(0.0, 0.0, wide * 0.7) + _o, 0.0, [0.0, wide * 1.25, c * 0.7])


func _street_tree(t: Array) -> void:
	var at := Vector3(t[0], t[1], t[2])
	_at(at)
	var k := float(t[3])
	var kind := 1 + Structures.kind_at(at.x, at.z)
	_m.copy(Structures.KEYS[kind], C.ALWAYS, Structures.tree_parts(kind), Transform3D(Basis(Vector3.UP, at.z).scaled(Vector3(k, k * 1.15, k)), at - _o))
	if t.size() < 5:
		_m.box(&"glow", C.PROPS, Vector3(1.3, 0.05, 1.3), Transform3D(Basis(), at - _o + Vector3.UP * 0.005), IRON * 1.5, Vector2(0.0, -8.0))
	_m.block(Vector3(0.3, 3.0, 0.3), Transform3D(Basis(), at - _o + Vector3.UP * 1.5), Merge.Kind.WOOD)
