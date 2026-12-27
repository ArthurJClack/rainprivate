extends RefCounted
## What is behind a front door: the same lot always gives the same rooms, on every machine and in the baker. Pure numbers,
## safe on any thread. Furniture: data/interiors/pieces.json, how rooms are furnished: data/interiors/kits.json.
##
## make() gives a row like those of data/interiors.json (m from the middle of the front, x to the right seen from the street,
## z out to the street), with these on top:
##   solids  [[size, middle], ...] what one bumps into, floor and ceiling included
##   beds    like browse: where they sleep. In a home, browse is where they sit
##   lamps   boxes like the others, but they can be switched off
##   loot    [[x, y, z, row of data/interiors/loot.json], ...]
##   tables  [{at, sits: [{at, face, way}, x 4]}, ...] card tables people can play at
##   panel   [x, y, z, face] of the alarm
##   pal     which palette of kits.json it has, over = what its windows upstairs show (_seen)
##   look    a number that tells two layouts apart
##   more    [{name, boxes, lights, at: [x0, x1, y0, y1, z0, z1], hole}, ...]: what is upstairs ("up"), in the basement ("down") or
##           behind the back room ("rear"). Things to take, doors and lamps in there are in the same lists as all others; beds and
##           seats have floor = 1, -1 or 0 and three numbers for a place. hole [x0, x1, z0, z1] is where the stairs go through
##   climb, below   m the floor upstairs lies over this one, and the basement under it. `top` is where the ceiling up there is
##   staff   like browse: the desks in there somebody works at
##   ways    {name: [[x, y, z], ...]}: how one gets there from the front door of a shop
##   back    [x, from z, to z] of the hall from the back room to the back door, for places that have one
##   models  [[id, which one of them, foot, turn, folder, scale], ...] drawn instead of the boxes with a sixth entry; colors: what a, b,
##           cloth and wood are in here (assets/furniture/, docs/systems/models.md)
##   watch   who minds the money in a `watched` room: {at, face, way, head: which point of the way is the top of the stairs}
##   shelves [[x, y, z], ...] where customers reach for things, camera, guard: src/crime/store_security.gd
##
## Shops: an aisle along the front, from it one down every gap between the shelves and one behind the counter, which leads on
## to the back room. Homes: the living room at the front, a hall from there to the back, rooms on both sides of it. So
## everything can be reached by construction; interiors_test walks through all of them anyway.

const Rules := preload("res://src/crime/store_rules.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Decor := preload("res://src/interiors/decor.gd")
const Lights := preload("res://src/interiors/lights.gd")
const Suite := preload("res://src/interiors/suite.gd")
const Loft := preload("res://src/interiors/loft.gd")
const Inn := preload("res://src/interiors/inn.gd")
const Walls := preload("res://src/interiors/walls.gd")
const Rng := preload("res://src/core/rng.gd")
const Trades := preload("res://src/core/trades.gd")
const PIECES := "res://data/interiors/pieces.json"
const KITS := "res://data/interiors/kits.json"
const WALL := 0.12
const FRONT := 1.7                 # m deep, the aisle behind the front
const LANE := 1.0                  # behind the counter
const AISLE := 1.2
const DEEP := 13.0                 # no room goes further back
const WIDE := 22.0
const HALL := 1.3
const FLOORS := ["vinyl", "checks", "tiles", "screed", "rubber", "carpet", "boards", "parquet", "neon", "woven"]      # as in src/render/inner.gdshader, from 4 on
const TILED := 1.35                # m the tiles of a bathroom go up
const TILE: Array[float] = [0.6, 0.63, 0.6]
const BATH_FLOORS := [["tiles", [0.62, 0.62, 0.58]], ["checks", [0.6, 0.59, 0.54]], ["tiles", [0.16, 0.24, 0.27]], ["tiles", [0.5, 0.36, 0.3]], ["checks", [0.42, 0.5, 0.47]], ["vinyl", [0.5, 0.45, 0.35]]]
const KITCHEN_FLOORS := [["checks", [0.55, 0.52, 0.45]], ["vinyl", [0.52, 0.44, 0.32]], ["tiles", [0.42, 0.2, 0.12]], ["vinyl", [0.36, 0.42, 0.38]], ["checks", [0.52, 0.36, 0.26]]]
const SLAB := 0.2                  # m between the ceiling and the floor upstairs
const UP_H := 2.6                  # and how high the rooms are up there
const WELL := 4.6                  # m deep, the room with the stairs
const IN := 0.24                   # m, the front of the building downstairs reaches up behind the wall there
const SHADE := 0.2                 # m, how tall the lamps over tables are
const EIGHT := 8                   # lamps a mesh takes
const LOW := 3.4                   # m the light of a lamp over a table reaches
const STAIRS_W := 2.24             # m wide, both flights
const ENTRY := 1.3                 #   of which this much is floor on both levels
const TREAD := 0.26
const FLIGHT := 1.0                # m wide, the stairs in the back room of a shop
const FOOT := 0.95                 #   and the floor before them and after them
const HEAD := 0.45                 #   and how far the hole in the floor goes on past the last step down, for heads
const THIRD := 0.65                # how often there is a third floor where one fits
const STORE := 2.6                 # m deep, that back room
const DOWN := 2.85                 # m, how far below a basement lies,
const DOWN_H := 2.42               #   and how high it is
const TUNNEL_AT := 1.78            # m from the back of a basement to the middle of the way to the one next door,
const TUNNEL_W := 1.4              #   how wide that is
const TUNNEL_H := 2.2              #   and how high, which has to stay under the pavement
# What stands round a table: [on its left, on its right, before and behind it], in m.
const ROUND := {"desk": [0.0, 0.6, 0.0], "table_small": [0.0, 0.0, 0.5], "breakfast_table": [0.0, 0.0, 0.5], "meeting": [0.55, 0.55, 0.0], "card_table": [0.45, 0.45, 0.0]}
const LOOT := 9                    # places worth a look, more or less
const ARCH := 1.3                  # m, the way to the stairs of a hotel
const CULVERT_H := 2.13            # m, the way out to a storm drain: under the sidewalk
const LEAF := 1.16                 # an opening for data/doors.json `staff_door`, `room_door`
const PASS := 1.5                  # m wide, the hall to the back door
const PASS_H := 2.6
const TABLES := 4                  # card tables in one house people play at: src/economy/cards.gd
const CASES := 22                  # glass cases in one shop at most: src/crime/holdup.gd WHATS
const DRUMS := 60                  # machines in one laundry at most: src/economy/washers.gd
const RISE := 0.18                 # m, a step of its stairs at most,
const RUN := 0.29                  #   and how deep they are
const STAIRS_AT := 1.8             # m into it where they begin

static var _pieces: Dictionary = {}
static var _kits: Dictionary = {}

var _low: Array = []               # lights of the lamps that hang over tables: [x, y, z, m]
var _r := RandomNumberGenerator.new()
var _m := 1.0                      # -1: mirrored
var _w := 0.0
var _d := 0.0
var _h := 0.0
var _pal: Array
var _paper: Array                  # [color, style] of the walls: src/interiors/walls.gd
var _lid := 0.0                   # style of the ceiling
var _light: Dictionary = {}        # what hangs from it, a row of data/interiors/lights.json
var _kit: Dictionary
var _out: Dictionary
var _look := 17
var _told: Array = []              # every piece put down so far: [piece, u, z, faces]
var _way: Array = []               # [u, z] from the door to the room being furnished, or [u, z, y]
var _climb := 0.0                  # m up to the next floor, 0 = there is none
var _inn_ := false                 # a hotel with guest rooms upstairs,
var _drain: Dictionary = {}        # the way into a storm drain: `drains` in src/bake/buildings.gd
var _links: Array = []             # ways into the basements next door: `_tunnels` in src/bake/buildings.gd
var _aisle := 0.0                  #   and the way there past the desk
var _halls: Dictionary = {}        # what both floors have in common: _home
var _slant: RefCounted = null      # while the rooms under a roof are made: src/interiors/loft.gd
var _tops := 0                     # how many floors a home has over the first
var _below := 0.0                  # m down to the basement, 0 = there is none
var _rear: Array = []              # [u0, u1, how deep] of the rooms behind the back room, and u of the door to them


## Before the first make(), on the main thread.
static func prepare() -> void:
	if _kits.is_empty():
		_pieces = JSON.parse_string(FileAccess.get_file_as_string(PIECES))
		_kits = JSON.parse_string(FileAccess.get_file_as_string(KITS))
		Rules.prepare()
		Decor.prepare()
		Walls.prepare()
		Lights.prepare()


## What kind of place that is, by its sign.
static func kind_of(use: String, name: String) -> String:
	prepare()
	var says := Trades.words(name).to_upper()
	var rest := ""
	for k: String in _kits.kinds:
		var row: Dictionary = _kits.kinds[k]
		if not use in row.use:
			continue
		if name in row.get("names", []):
			return k
		if not row.has("words"):
			rest = k if rest == "" else rest
			continue
		for w: String in row.words:
			if says.contains(w):
				return k
	return rest


static func kit(kind: String) -> Dictionary:
	prepare()
	return _kits.kinds.get(kind, {})


## The front: where its door and its windows are, for a wall w m wide. door: middle x and width.
static func front(w: float, door_at: float, door_wide: float, sill: float, most: int = 99) -> Dictionary:
	var panes: Array = []
	for side: float in [-1.0, 1.0]:
		var from := door_at + side * (door_wide * 0.5 + 0.35)
		var room := w * 0.5 - 0.4 - from * side
		var n := mini(floori((room + 0.17) / 1.75), most)
		for k in n:
			panes.append(snappedf(from + side * (0.79 + 1.75 * k + (room - n * 1.75 + 0.17) * 0.5), 0.01))
	panes.sort()
	return {"door": [door_at, door_wide, 2.12], "panes": panes, "sill": sill}


## of: {seed, use, name, w, deep, h, door (x)}
static func make(of: Dictionary) -> Dictionary:
	var p: RefCounted = (load("res://src/interiors/plan.gd") as GDScript).new()
	return p.call(&"_make", of)


## m up to the rooms upstairs, 0 where there are none: too small, or no room under the roof (of.top).
static func climb(of: Dictionary) -> float:
	var up := snappedf(float(of.h) + SLAB, 0.01)
	var low := float(of.get("top", 0.0)) < up + UP_H + 0.15
	if String(of.use) == "apartments":
		if float(of.w) - WALL * 2.0 - HALL < 5.0 or float(of.deep) < 3.5 + WALL * 2.0 + WELL + 0.02:
			return 0.0
		return up if not low or of.has("loft") and of.loft.form != "full" and Loft.new(of.loft, up).fits(of.w, of.deep, up) else 0.0
	if low:
		return 0.0
	# A shop needs a back room as long as the stairs, the safe and the back door together.
	return up if float(of.deep) >= 8.5 and float(of.w) >= _flight(up) + FOOT * 2.0 + 3.3 else 0.0


## How many floors upstairs it has: 0, 1, or 2 where a shop, a bar, an office or a hotel lies in a building tall enough. Homes: 2 where
## there is room under the roof over the second floor, or a third one.
static func floors(of: Dictionary) -> int:
	var up := climb(of)
	if up == 0.0:
		return 0
	if String(of.use) == "apartments":
		var next := up + SLAB + UP_H
		if not of.has("loft") or float(of.get("top", 0.0)) < up + UP_H + 0.15:
			return 1
		return 2 if (float(of.top) >= next + UP_H + 0.15 if of.loft.form == "full" else Loft.new(of.loft, next).fits(of.w, of.deep, SLAB + UP_H)) else 1
	return 2 if has_more(String(of.use)) and float(of.top) >= up + SLAB + UP_H * 2.0 + 0.15 else 1


## What a shop, a bar or an office has besides the room at the front: {up (how many floors), below, below_from, rear}, drawn by lot from what fits.
## of: {seed, w, deep, h, top}. behind: m of the building past the rooms at the front, hall: x of the hall that goes through there,
## INF = none. from: a basement may begin that many m behind the front, INF = nowhere. The baker asks, because the ground has to make room.
static func extras(of: Dictionary, behind: float, hall: float, from: float) -> Dictionary:
	var out := {}
	if float(of.deep) < 8.5:
		return out
	var w := float(of.w)
	var up := climb(of) > 0.0
	var down := w >= _flight(DOWN) + FOOT * 2.0 + 3.3 and float(of.deep) - from >= 7.1
	var half := w * 0.5
	var side := 1.0 if hall == INF or hall < 0.0 else -1.0     # they lie on this side of the hall
	var free := w if hall == INF else half + absf(hall) - PASS * 0.5 - WALL
	var back := behind >= 4.9 and free >= 5.0 and w >= 7.4
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(int(of.seed), "extras")
	if String(of.use) == "hotel":          # the guest rooms, and maybe a basement under them
		back = false
	var lots: Array = []
	for x: Array in [[0.27, up, "up"], [0.25, down, "down"], [0.23, back, "back"], [0.1, up and down, "up down"], [0.08, back and down, "back down"], [0.07, true, ""]]:
		if x[1] and (String(of.use) != "hotel" or not up or String(x[2]).contains("up")):
			lots.append(x)
	var sum := 0.0
	for x: Array in lots:
		sum += float(x[0])
	var at := r.randf() * sum
	var got := ""
	for x: Array in lots:
		got = x[2]
		at -= float(x[0])
		if at < 0.0:
			break
	if got.contains("up"):
		r.seed = Rng.mix(int(of.seed), "third")      # its own dice, so nothing else moves
		out.up = floors(of) if r.randf() < THIRD else 1
	if got.contains("down"):
		out.below = DOWN
		out.below_from = from
	if got.contains("back"):
		var deep := minf(behind - 0.5, r.randf_range(5.0, 14.0))
		out.rear = [snappedf(half - free, 0.01), snappedf(half, 0.01), snappedf(deep, 0.01)] if side > 0.0 else [snappedf(-half, 0.01), snappedf(free - half, 0.01), snappedf(deep, 0.01)]
	return out


## How long straight stairs that go up that far are. The last step is the floor.
static func _flight(up: float) -> float:
	return (ceili(up / 0.19) - 1) * TREAD


## Does it take more than the room at the front?
static func has_more(use: String) -> bool:
	return use in ["shop", "cafe", "bar", "offices", "hotel"]


## Do places like that have a floor upstairs that belongs to them, if the building is tall enough?
static func goes_up(use: String, name: String) -> bool:
	return use == "apartments" or has_more(use) and not kit(kind_of(use, name)).get("flat", false)


func _make(of: Dictionary) -> Dictionary:
	var kind := kind_of(String(of.use), String(of.name))
	_kit = _kits.kinds[kind]
	_r.seed = int(of.seed)
	_w = float(of.w)
	_d = float(of.deep)
	_h = float(of.h)
	_climb = climb(of)
	if not _kit.get("flat", false):
		_below = float(of.get("below", 0.0))
		_rear = of.get("rear", [])
		_links = of.get("links", []) if _below > 0.0 else []
		_drain = of.get("drain", {}) if _below > 0.0 else {}
	var door := float(of.door)
	_m = signf(door) if absf(door) > 0.6 else (1.0 if _r.randf() < 0.5 else -1.0)      # the counter goes to the far side
	var which := _r.randi() % (_kits.palettes as Array).size()
	_pal = _kits.palettes[which]
	_paper = [_pal[0], float(_kit.get("walls", _r.randi() % 3))]
	_look = hash([kind, which, _paper[1], _m, snappedf(_w, 0.5), snappedf(_d, 0.5)])
	_paper[1] = Walls.pick(kind, _r.seed)
	_lid = Walls.above(kind, _r.seed)
	_light = Lights.pick(kind, _lid, _h, _r.seed)
	_low = []
	_out = {"kind": kind, "pal": which, "size": [_w, _h, _d], "boxes": [], "solids": [], "doors": [], "lights": [], "browse": [], "loot": [], "beds": [], "lamps": [], "shelves": [], "cases": [], "drums": [], "tables": [],
		"models": [], "colors": {"a": _pal[1], "b": _pal[2], "cloth": _pal[3], "wood": _pal[4]}}
	if _kit.get("dim", false):
		_out.dim = true
	_out.staff = []
	_out.more = []
	if not _rear.is_empty():
		var u0 := minf(float(_rear[0]) * _m, float(_rear[1]) * _m) + WALL
		var u1 := maxf(float(_rear[0]) * _m, float(_rear[1]) * _m) - WALL
		_rear = [u0, u1, float(_rear[2]), 0.0]
	_shell(of.get("back", []))
	if kind == "home":
		_home(door * _m)
	else:
		_shop()
		if _kit.has("till"):
			_guarded(of, door * _m)
		if _kit.has("gate"):           # what beeps, or lets members in, inside the door
			var gate := String(_kit.gate) if _kit.gate is String else "security_gate"
			_out.models.append(Kit.piece(gate, _pieces.get(gate, {}), 0, Vector3(door, 0.0, -1.32), 0.0))
	_out.look = _look
	Decor.add(_out, int(of.seed), _color, _kits.goods[_kit.get("shelf_goods", "mixed")])
	if kind != "home":                 # there they sit on things
		_out.browse = (_out.browse as Array).filter(func(b: Dictionary) -> bool:
			for k in 7:                # and not behind something
				if not _clear(lerpf(b.way[-1][0], b.at[0], k / 6.0), lerpf(b.way[-1][1], b.at[1], k / 6.0), 0.3):
					return false
			return true)
	if kind == "warehouse":            # stacks of crates can wall one in
		_out.loot = _reached(door * _m)
	_bulbs()
	if _climb > 0.0 and kind == "home":
		_tops = floors(of)
		var under_roof := float(of.get("top", 0.0)) < _climb + UP_H + 0.15      # nothing but that over the first floor
		if not under_roof:
			_upstairs(int(of.seed))
		if under_roof or _tops > 1:
			_loft(of, under_roof)
	elif kind != "home":
		var ground := _out
		var high := _h
		if _climb > 0.0:
			_out.over = []                 # what the windows of each floor show
			_over(int(of.seed), String(of.use), door * _m, floors(of))
		if _below > 0.0:
			_under(int(of.seed), String(of.use), door * _m, ground, float(of.get("below_from", 0.0)))
		if not _rear.is_empty():
			_h = high
			_behind(int(of.seed), String(of.use), door * _m, ground)
		_out.kind = kind
	var drop := func(l: Array) -> bool: return l[3] in ["crate", "table", "files", "desk", "drawer"]
	while _out.loot.size() > (LOOT + 4 * (_out.more as Array).size()) and (_out.loot as Array).any(drop):          # nobody searches forty boxes
		var k := _r.randi() % (_out.loot as Array).size()
		if drop.call(_out.loot[k]):
			_out.loot.remove_at(k)
	return _out


## Shades on cords low over a table or a counter: [how high, [where along it], [wide, deep]].
func _pendant(p: Array, u: float, z: float, b: Basis, swap: bool) -> void:
	var y := float(p[0])
	var along: Array = p[1]
	var wide: Array = p[2]
	for x: float in along:
		var at := b * Vector3(x, 0.0, 0.0)
		var here := Vector3(u + at.x, 0.0, z + at.z)
		var long := float(wide[0]) > 0.9          # one with three shades, that hangs from two cords
		var turn := b.x * 0.45
		for k: float in [-1.0, 1.0] if long else [0.0]:
			_box("paint", Vector3(0.008, maxf(_h - y - SHADE, 0.02), 0.008), here + turn * k + Vector3.UP * (_h + y + SHADE) * 0.5, [0.03, 0.03, 0.03])
		_out.lamps.append((_out.boxes as Array).size())
		_box("glow", Vector3(float(wide[1]), 0.12, float(wide[0])) if swap else Vector3(float(wide[0]), 0.12, float(wide[1])), here + Vector3.UP * (y + SHADE), [1.0, 0.76, 0.46], 2.4)
		(_out.boxes[-1] as Array).append_array([13 if long else 12, PI * 0.5 if swap else 0.0])
	var mid: Vector3 = Vector3(u, y - 0.12, z)
	_low.append([snappedf(mid.x * _m, 0.01), snappedf(mid.y, 0.01), snappedf(mid.z, 0.01), LOW])


## The lamps out of all the other boxes: they can be switched off.
func _bulbs() -> void:
	# As many low ones as a mesh still takes, spread over the room.
	var many := mini(_low.size(), EIGHT - (_out.lights as Array).size())
	for k in many:
		_out.lights.append(_low[int(float(k) * _low.size() / many)])
	_low = []
	var bulbs: Array = []
	for i in range((_out.lamps as Array).size() - 1, -1, -1):
		bulbs.append(_out.boxes[_out.lamps[i]])
		_out.boxes.remove_at(_out.lamps[i])
	_out.lamps = bulbs


## What guards it and what customers can reach. tier: of store_rules.gd, the baker has worked it out.
func _guarded(of: Dictionary, door: float) -> void:
	var t := int(of.get("tier", 0))
	_out.tier = t
	for i in (_out.loot as Array).size():
		if _out.loot[i][3] == "safe":
			_out.safe = _out.loot[i].slice(0, 3)
			_out.safe_face = _out.loot[i][4]
			_out.loot.remove_at(i)
			break
	var back := -float(_out.back_at)
	var desk: Array = _out.register
	var id := String(of.get("id", ""))
	if Rules.has(id, t, "recorder"):
		var u := _w * 0.5 - 0.55
		var at := [snappedf(u * _m, 0.01), minf(_h - 0.35, 2.75), snappedf(-back + 0.02, 0.01)]
		var to := Vector2(float(desk[0]) - float(at[0]), float(desk[2]) - float(at[2])).lerp(Vector2(door * _m - float(at[0]), -float(at[2])), 0.35)
		_out.camera = {"at": at, "wall": 0.0, "face": snappedf(atan2(-to.x, -to.y), 0.001), "cloud": bool(Rules.row(t).cloud)}
		if _out.has("store"):          # on the other side of that wall, next to the door
			_out.camera.box = [snappedf((float(_out.lane) + LEAF * 0.5 + 0.34) * _m, 0.01), 1.45, snappedf(-back - WALL - 0.09, 0.01)]
			_out.camera.turn = PI
		else:                          # under the counter
			_out.camera.box = [snappedf(float(_out.lane) * _m + 0.3 * _m, 0.01), 0.75, snappedf(float(desk[2]) - 0.55, 0.01)]
			_out.camera.turn = -PI * 0.5 * _m
	if bool(Rules.row(t).guard):       # just inside, where they see both the door and the room
		for u: float in [door + 1.25, door - 1.25, door + 1.7, door - 1.7, door + 0.95]:
			if absf(u) < _w * 0.5 - 0.5 and _clear(u * _m, -0.75, 0.33):
				_out.guard = {"at": [snappedf(u * _m, 0.01), -0.75], "face": _face("b" if absf(u) > 1.0 else "r"), "way": [[snappedf(door * _m, 0.01), -0.9]]}
				break
	var found: Array = []
	for s: Array in _out.shelves:      # out in the shop, with room to stand before it
		if float(s[2]) > -back + 0.1 and float(s[0]) * _m > float(desk[0]) * _m + 0.5 and _clear(s[3], s[4], 0.28):
			found.append([s[0], s[1], s[2]])
	while found.size() > 14:
		found.remove_at(_r.randi() % found.size())
	_out.shelves = found


## The things to take one can walk up to, from the door on.
func _reached(door: float) -> Array:
	const STEP := 0.2
	var seen := {}
	var todo: Array[Vector2i] = [Vector2i(roundi(door * _m / STEP), -3)]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or c.y > -2 or c.y * STEP < -_d + 0.3 or absf(c.x * STEP) > _w * 0.5 - 0.3 or not _clear(c.x * STEP, c.y * STEP):
			continue
		seen[c] = true
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			todo.append(c + d)
	return (_out.loot as Array).filter(func(l: Array) -> bool:
		var m := Vector2i(roundi(float(l[0]) / STEP), roundi(float(l[2]) / STEP))
		for x in range(-4, 5):
			for y in range(-4, 5):
				if x * x + y * y < 20 and seen.has(m + Vector2i(x, y)):
					return true
		return false)


## Room for somebody's shoulders there?
func _clear(x: float, z: float, wide: float = 0.31) -> bool:
	for s: Array in _out.solids:
		if float(s[1][1]) - float(s[0][1]) * 0.5 < 1.8 and float(s[1][1]) + float(s[0][1]) * 0.5 > 0.3 and absf(float(s[1][0]) - x) < float(s[0][0]) * 0.5 + wide and absf(float(s[1][2]) - z) < float(s[0][2]) * 0.5 + wide:
			return false
	return true


# --------------------------------------------------------------------------------------------------------- small helpers
func _box(mat: String, size: Vector3, at: Vector3, c: Array, shine: float = 0.0, solid: bool = false) -> void:
	var mid := [snappedf(at.x * _m, 0.001), at.y, at.z]
	_out.boxes.append([mat, [size.x, size.y, size.z], mid, c, shine])
	if solid:
		_out.solids.append([[size.x, size.y, size.z], mid])


## A piece of floor as the kit wants it, one of FLOORS, which src/render/inner.gdshader draws.
func _ground(size: Vector3, at: Vector3) -> void:
	var f: Array = _kit.floor
	var c: Array = f[1]
	if f[0] == "planks":
		_box("inner", size, at, c, 4.0 + FLOORS.find(f[2] if f.size() > 2 else "boards"), true)
		return
	if f.size() < 3:
		_box(f[0], size, at, c, 0.0, true)
		return
	_box("inner", size, at, [float(c[0]) * 0.5, float(c[1]) * 0.5, float(c[2]) * 0.5], 4.0 + FLOORS.find(f[2]), true)


func _color(n: Variant, goods: Array) -> Array:
	if n is Array:
		return n
	match String(n):
		"a": return _pal[1]
		"b": return _pal[2]
		"cloth": return _pal[3]
		"wood": return _pal[4]
		"g": return goods[_r.randi() % goods.size()]
	return _kits.colors[n]


## Walls and the like: inside, so any building may stand around it.
func _shell(back: Array) -> void:
	if _below == 0.0:                  # else it has a hole in it: _steps
		_ground(Vector3(_w, 0.3, _d), Vector3(0, -0.145, -_d * 0.5))
	if _climb == 0.0:                  # else it has a hole in it: _upstairs
		_box("inner", Vector3(_w, WALL, _d), Vector3(0, _h + 0.06, -_d * 0.5), [0.7, 0.69, 0.65], _lid, true)
	for k: float in [-1.0, 1.0]:
		_wall(Vector3(WALL, _h, _d), Vector3((_w * 0.5 - 0.06) * k, _h * 0.5, -_d * 0.5))
	var gaps: Array = []
	if not back.is_empty():
		gaps.append([float(back[0]) * _m, LEAF, "staff_door"])
	if not _rear.is_empty():           # not where the safe stands, nor before the back door
		var lo := maxf(float(_rear[0]) + 0.95, -_w * 0.5 + WALL + 1.75)
		var hi := float(_rear[1]) - 0.95
		if not gaps.is_empty() and float(gaps[0][0]) < 0.0:
			lo = maxf(lo, float(gaps[0][0]) + 2.75)
		elif not gaps.is_empty():
			hi = minf(hi, float(gaps[0][0]) - 1.75)
		if _below > 0.0:               # the stairs are at the far end
			hi = minf(hi, _w * 0.5 - WALL - FOOT * 2.0 - _flight(_below) - 0.75)
		if hi < lo:
			_rear = []
		else:
			_rear[3] = snappedf(_r.randf_range(lo, hi), 0.01)
			gaps.append([_rear[3], LEAF, "staff_door"])
			gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_across(-_d + 0.06, -_w * 0.5, _w * 0.5, gaps)
	if back.is_empty():
		return
	var lift := float(back[2]) if back.size() > 2 else 0.0
	_out.back = [float(back[0]), -_d, -_d - float(back[1]), lift]
	var hall := passage(float(back[0]), -_d, float(back[1]), int(_r.seed), lift)
	for b: Array in hall.lamps:
		_out.lamps.append((_out.boxes as Array).size())
		_out.boxes.append(b)
	for k: String in ["boxes", "solids", "lights"]:
		(_out[k] as Array).append_array(hall[k])


## The stairs in a hall `long` m deep whose back door lies `lift` m over the room: [steps, where they begin, m each goes up].
## No steps where none are needed, -1 where they don't fit.
static func stairs(long: float, lift: float) -> Array:
	var n := ceili(absf(lift) / RISE - 0.01)
	if n == 0:
		return [0, long, 0.0]
	return [n if STAIRS_AT + n * RUN + 1.9 <= long else -1, STAIRS_AT, lift / n]


## How high the floor lies `d` m into that hall.
static func level(long: float, lift: float, d: float) -> float:
	var s := stairs(long, lift)
	return 0.0 if d < float(s[1]) or int(s[0]) <= 0 else float(s[2]) * mini(floori((d - float(s[1])) / RUN) + 1, int(s[0]))


## The hall from a back room at x, z out to the back wall of the building, `long` m further. In the room's own meters, the
## same for rooms made by hand. In the hills the alley lies up to a storey over or under the street: then there are stairs.
## The box with the phone and alarm wires hangs outside, to the right of the door.
static func passage(x: float, z: float, long: float, seed_: int, lift: float = 0.0) -> Dictionary:
	var out := {"boxes": [], "solids": [], "lamps": [], "lights": []}
	var box := func(mat: String, size: Vector3, at: Vector3, c: Array, shine: float = 0.0, solid: bool = false) -> void:
		var mid := [x + at.x, at.y, z - at.z]
		out.boxes.append([mat, [size.x, size.y, size.z], mid, c, shine])
		if solid:
			out.solids.append([[size.x, size.y, size.z], mid])
	var half := PASS * 0.5
	var wide := PASS + WALL * 2.0
	var s := stairs(long, lift)
	var first := float(s[1])
	var rise := float(s[2])
	var last := first + int(s[0]) * RUN
	# In stretches with a ceiling each: [from, to, lowest floor, highest floor].
	var parts: Array = [[0.0, first, 0.0, 0.0]]
	var k_ := 0
	while k_ < int(s[0]):
		var to := mini(k_ + 4, int(s[0]))
		var y0 := rise * (k_ + 1)
		var y1 := rise * to
		parts.append([first + k_ * RUN, first + to * RUN, minf(y0, y1), maxf(y0, y1)])
		k_ = to
	if int(s[0]) > 0:
		parts.append([last, long, lift, lift])
	var wall: Array = [[0.42, 0.44, 0.40], [0.50, 0.46, 0.36], [0.36, 0.40, 0.44], [0.48, 0.42, 0.40]][absi(seed_) % 4]
	var dado := [float(wall[0]) * 0.4, float(wall[1]) * 0.42, float(wall[2]) * 0.4]
	var side := 1.0 if (seed_ / 4) % 2 == 0 else -1.0
	for i in parts.size():
		var p: Array = parts[i]
		var len_ := float(p[1]) - float(p[0])
		var mid := (float(p[0]) + float(p[1])) * 0.5
		var low := float(p[2])
		var over := float(p[3]) + PASS_H
		# The ceiling reaches up to the next one, the walls down to the floor before.
		var top := over
		for q: int in [i - 1, i + 1]:
			if q >= 0 and q < parts.size():
				top = maxf(top, float(parts[q][3]) + PASS_H)
				low = minf(low, float(parts[q][2]))
		var steps := len_ < 4.5 * RUN and i > 0 and i < parts.size() - 1
		if not steps:
			box.call("concrete", Vector3(wide, 0.3, len_), Vector3(0, float(p[2]) - 0.145, mid), [0.62, 0.61, 0.58], 0.0, true)
		box.call("inner", Vector3(wide, top - over + WALL, len_), Vector3(0, (over + top + WALL) * 0.5, mid), [0.5, 0.49, 0.46], 0.0, true)
		for k: float in [-1.0, 1.0]:
			box.call("inner", Vector3(WALL, top - low, len_), Vector3((half + 0.06) * k, (top + low) * 0.5, mid), wall, Walls.pick("passage", seed_), true)
			if not steps:
				box.call("paint", Vector3(0.012, 0.9, len_ - 0.05), Vector3((half - 0.004) * k, float(p[2]) + 0.55, mid), dado)
		# Pipes under the ceiling, and up the wall where it jumps.
		box.call("paint", Vector3(0.09, 0.09, len_), Vector3(-side * (half - 0.14), over - 0.12, mid), [0.3, 0.12, 0.08])
		box.call("paint", Vector3(0.05, 0.05, len_), Vector3(-side * (half - 0.27), over - 0.1, mid), [0.35, 0.33, 0.3])
		if i > 0:
			var was := float(parts[i - 1][3]) + PASS_H
			if absf(was - over) > 0.05:
				var at_ := float(p[0]) + (-0.06 if was > over else 0.06)
				box.call("paint", Vector3(0.09, absf(was - over), 0.09), Vector3(-side * (half - 0.14), (was + over) * 0.5 - 0.12, at_), [0.3, 0.12, 0.08])
				box.call("paint", Vector3(0.05, absf(was - over), 0.05), Vector3(-side * (half - 0.27), (was + over) * 0.5 - 0.1, at_), [0.35, 0.33, 0.3])
		for j in floori(len_ / 2.4):
			box.call("paint", Vector3(0.42, 0.03, 0.05), Vector3(-side * (half - 0.2), over - 0.05, float(p[0]) + 1.2 + j * 2.4), [0.16, 0.16, 0.16])
	for i in int(s[0]):
		var y := rise * (i + 1)
		var under := minf(y, y - rise) - 0.3
		var zs := first + (i + 0.5) * RUN
		box.call("concrete", Vector3(PASS, y - under, RUN), Vector3(0, (y + under) * 0.5, zs), [0.56, 0.55, 0.52], 0.0, true)
		box.call("paint", Vector3(PASS - 0.02, 0.012, 0.05), Vector3(0, y + 0.002, zs + (RUN * 0.5 - 0.03) * (-1.0 if rise > 0.0 else 1.0)), [0.5, 0.36, 0.03])
	# A meter, an extinguisher, a mop and what nobody has thrown out yet, all along one side.
	box.call("paint", Vector3(0.12, 0.6, 0.4), Vector3(-side * (half - 0.06), 1.45, 1.3), [0.24, 0.27, 0.26])
	box.call("paint", Vector3(0.03, 0.14, 0.14), Vector3(-side * (half - 0.13), 1.55, 1.3), [0.55, 0.55, 0.5])
	box.call("paint", Vector3(0.14, 0.46, 0.14), Vector3(side * (half - 0.09), 1.0, 0.8), [0.42, 0.03, 0.02])
	box.call("paint", Vector3(0.05, 0.1, 0.06), Vector3(side * (half - 0.09), 1.27, 0.8), [0.03, 0.03, 0.03])
	var at := 2.0 if int(s[0]) == 0 else last + 0.9
	var n := absi(seed_) / 8
	while at < long - 2.2:
		match n % 5:
			0:                         # flattened cartons against the wall
				box.call("paint", Vector3(0.14, 0.9, 0.9), Vector3(side * (half - 0.1), lift + 0.46, at), [0.36, 0.24, 0.13])
				box.call("paint", Vector3(0.06, 0.7, 1.1), Vector3(side * (half - 0.21), lift + 0.36, at + 0.15), [0.42, 0.29, 0.17])
			1:                         # crates of empties
				for k in 2 + n % 2:
					box.call("paint", Vector3(0.34, 0.27, 0.46), Vector3(side * (half - 0.19), lift + 0.145 + 0.28 * k, at), [[0.05, 0.12, 0.3], [0.32, 0.05, 0.03], [0.4, 0.3, 0.05]][(n + k) % 3], 0.0, true)
			2:                         # a bucket and a mop
				box.call("paint", Vector3(0.3, 0.32, 0.34), Vector3(side * (half - 0.18), lift + 0.17, at), [0.55, 0.42, 0.04])
				box.call("planks", Vector3(0.03, 1.4, 0.03), Vector3(side * (half - 0.08), lift + 0.9, at + 0.05), [0.8, 0.65, 0.45])
			3:                         # a board with keys and shifts
				box.call("planks", Vector3(0.03, 0.5, 0.8), Vector3(side * (half - 0.02), lift + 1.5, at), [0.9, 0.7, 0.5])
				for k in 3:
					box.call("paint", Vector3(0.012, 0.2, 0.15), Vector3(side * (half - 0.04), lift + 1.5 + 0.05 * (k % 2), at - 0.24 + 0.24 * k), [0.6, 0.59, 0.53])
			4:
				box.call("paint", Vector3(0.3, 0.1, 0.3), Vector3(side * (half - 0.2), lift + 0.055, at), [0.05, 0.05, 0.05])
		n = n / 5 + 3 + n % 7
		at += 2.7
	box.call("glow", Vector3(0.34, 0.14, 0.04), Vector3(0, lift + 2.36, long - 0.05), [0.9, 0.06, 0.03], 1.8)
	var lit: Array = [long * 0.25, long * 0.75]
	if int(s[0]) > 0:
		lit = [first * 0.6, (last + long) * 0.5]
		if int(s[0]) > 8:
			lit.append(first + (floori(int(s[0]) / 8.0) * 4 + 2) * RUN)
	for zl: float in lit:
		var over := 0.0
		for p: Array in parts:
			if zl >= float(p[0]) and zl <= float(p[1]):
				over = float(p[3]) + PASS_H
		out.lamps.append(["glow", [0.18, 0.05, 1.0], [x, over - 0.03, z - zl], [0.95, 1.0, 0.86], 2.4])
		out.lights.append([x, over - 0.5, z - zl])
	var wires := Vector3(-1.15, lift + 1.35, long + 0.09)
	box.call("paint", Vector3(0.36, 0.52, 0.16), wires, [0.2, 0.22, 0.2])
	box.call("paint", Vector3(0.05, 1.5, 0.05), wires + Vector3(0.08, 1.0, -0.02), [0.13, 0.13, 0.13])
	box.call("paint", Vector3(0.05, 1.1, 0.05), wires + Vector3(-0.08, -0.8, -0.02), [0.13, 0.13, 0.13])
	box.call("paint", Vector3(0.12, 0.06, 0.01), wires + Vector3(0, 0.14, 0.085), [0.5, 0.42, 0.05])
	return out


## Where that box is, seen from the hall's row.back: [x, y, z, the way it looks].
static func wires(back: Array) -> Array:
	return [float(back[0]) - 1.15, float(back[3]) + 1.35, float(back[2]) - 0.17, PI]


func _wall(size: Vector3, at: Vector3) -> void:
	if _slant != null:
		_slant.wall(size, at)
		return
	if size.x > 0.01 and size.y > 0.01 and size.z > 0.01:
		_box("inner", size, at, _paper[0], _paper[1], true)


## A wall from side to side at z, from u0 to u1, with openings: [middle, wide, kind of door or ""].
func _across(z: float, u0: float, u1: float, gaps: Array) -> void:
	var u := u0
	for g: Array in gaps:
		var a := float(g[0]) - float(g[1]) * 0.5
		var b := a + float(g[1])
		_wall(Vector3(a - u, _h, WALL), Vector3((u + a) * 0.5, _h * 0.5, z))
		_wall(Vector3(b - a, _h - 2.12, WALL), Vector3((a + b) * 0.5, _h * 0.5 + 1.06, z))
		if String(g[2]) != "":
			_out.doors.append([g[2], snappedf(a if _m > 0.0 else -b, 0.001) + 0.01, z, 0.0])
		u = b
	_wall(Vector3(u1 - u, _h, WALL), Vector3((u + u1) * 0.5, _h * 0.5, z))


## The same from the front to the back at u, z0 > z1.
func _along(u: float, z0: float, z1: float, gaps: Array) -> void:
	var z := z0
	for g: Array in gaps:
		var a := float(g[0]) + float(g[1]) * 0.5
		var b := a - float(g[1])
		_wall(Vector3(WALL, _h, z - a), Vector3(u, _h * 0.5, (z + a) * 0.5))
		_wall(Vector3(WALL, _h - 2.12, a - b), Vector3(u, _h * 0.5 + 1.06, (a + b) * 0.5))
		if String(g[2]) != "":
			_out.doors.append([g[2], snappedf(u * _m, 0.001), a - 0.01, PI * 0.5])
		z = b
	_wall(Vector3(WALL, _h, z - z1), Vector3(u, _h * 0.5, (z + z1) * 0.5))


static func _size(piece: String) -> Vector3:
	var s: Array = _pieces[piece].size
	return Vector3(s[0], s[1], s[2])


## A piece with the middle of its foot at (u, z). faces: "f" the street, "b" the back, "r" and "l" along u.
func _put(piece: String, u: float, z: float, faces: String) -> void:
	var row: Dictionary = _pieces[piece]
	if row.has("twice"):               # two of them, back to back
		var off := _size(row.twice).z * 0.5
		var side := faces == "r" or faces == "l"
		_put(row.twice, u + (off if side else 0.0), z + (0.0 if side else off), "r" if side else "f")
		_put(row.twice, u - (off if side else 0.0), z - (0.0 if side else off), "l" if side else "b")
		return
	if _slant != null:                 # it would stick through the roof
		var big := _size(piece)
		if not _slant.room_for(Vector3(big.z, big.y, big.x) if faces in ["l", "r"] else big, u, z):
			return
	_told.append([piece, u, z, faces])
	if row.has("smash") and _out.kind != "home" and _out.cases.size() >= CASES:
		return                         # rather room to walk than one with nothing in it
	if row.has("drum") and _out.kind == "laundry" and _out.drums.size() >= DRUMS:
		return
	var turn: float = {"f": 0.0, "r": PI * 0.5, "b": PI, "l": -PI * 0.5}[faces]
	var b := Basis(Vector3.UP, turn)
	var goods: Array = _kits.goods[row.get("goods", "mixed")]
	var swap := faces == "r" or faces == "l"
	var first := (_out.boxes as Array).size()
	for x: Array in row.boxes:
		var size := Vector3(x[1][0], x[1][1], x[1][2])
		var at := b * Vector3(x[2][0], x[2][1], x[2][2])
		if swap:
			size = Vector3(size.z, size.y, size.x)
		_box(x[0], size, Vector3(u + at.x, at.y, z + at.z), _color(x[3], goods), float(x[4]) if x.size() > 4 else 0.0)
	var looks: Dictionary = row
	if row.has("drum") and _out.kind == "laundry":      # its wash is seen turning: src/view/washers_view.gd
		looks = {"model": {"of": "furniture/washer_open"}}
	var dice := hash([_look, piece, snappedf(u, 0.1), snappedf(z, 0.1)])
	if (looks.get("model", {}) as Dictionary).get("same", false):      # one kind in the whole shop
		dice = hash([_out.kind, _w, _d])
	var model := Kit.piece(piece, looks, dice, Vector3(u * _m, 0.0, z), turn * (_m if swap else 1.0))
	if not model.is_empty():           # drawn as a model, and its boxes (they have a sixth entry) only where there are none
		for k in range(first, (_out.boxes as Array).size()):
			(_out.boxes[k] as Array).append(true)
		_out.models.append(model)
	for more: Dictionary in row.get("with", []):
		var part := Kit.piece(piece, {"model": more}, dice + 1, Vector3(u * _m, _h if more.get("up", false) else 0.0, z), turn * (_m if swap else 1.0))
		if not part.is_empty():
			_out.models.append(part)
	if row.has("pendant") and _kit.get("dim", false):
		_pendant(row.pendant, u, z, b, swap)
	var s := _size(piece)
	if s.y > 0.3:
		var tall := 0.56 if row.has("sleep") and not row.has("stand") else float(row.get("table", s.y))          # what one lies on, not the board behind it
		var only: Array = row.get("solid", [s.x, 0.0])         # how wide it is, where it isn't all of it
		var mid := b * Vector3(float(only[1]), 0.0, 0.0)
		_out.solids.append([[s.z if swap else float(only[0]), tall, float(only[0]) if swap else s.z], [snappedf((u + mid.x) * _m, 0.001), tall * 0.5, z + mid.z]])
	if piece == "buffet":
		var d := b * Vector3(0.0, 0.0, s.z * 0.5 + 0.42)
		var by := [snappedf((u + d.x) * _m, 0.01), snappedf(z + d.z, 0.01)]
		_out.buffet = {"at": by, "face": _face({"l": "r", "r": "l", "f": "b", "b": "f"}[faces]), "way": [[by[0], -0.9]], "top": [snappedf(u * _m, 0.01), 1.0, snappedf(z, 0.01)]}
		var free := Basis(Vector3.UP, turn * (_m if swap else 1.0)) * Vector3(0.27, 0.0, 0.16)      # where a tray fits: src/economy/supper.gd
		_out.buffet.tray = [snappedf(u * _m + free.x, 0.001), 0.91, snappedf(z + free.z, 0.001)]
	if row.has("drum") and _out.kind == "laundry":      # the door of a machine: src/economy/washers.gd
		var d := b * Vector3(0.0, float(row.drum[0]), float(row.drum[1]))
		_out.drums.append([snappedf((u + d.x) * _m, 0.01), snappedf(d.y, 0.01), snappedf(z + d.z, 0.01), snappedf(turn * (_m if swap else 1.0), 0.001)])
	if row.has("smash") and _out.kind != "home":      # its glass: how wide, tall, deep, and how high up
		var g: Array = row.smash
		_out.cases.append([snappedf(u * _m, 0.01), float(g[3]), snappedf(z, 0.01), snappedf(turn * (_m if swap else 1.0), 0.001), float(g[0]), float(g[1]), float(g[2])])
	elif _out.kind != "home" and (row.has("goods") or row.has("shelf")) and s.y > 0.8:
		for k: float in ([1.0, -1.0] if piece in ["gondola", "table_goods", "bookcase_low", "record_bin", "rail"] else [1.0]):
			var at := b * Vector3(0.0, minf(s.y * 0.72, 1.25), (s.z * 0.5) * k)
			var out := b * Vector3(0.0, 0.0, (s.z * 0.5 + 0.5) * k)
			_out.shelves.append([snappedf((u + at.x) * _m, 0.01), snappedf(at.y, 0.01), snappedf(z + at.z, 0.01), (u + out.x) * _m, z + out.z])
	for l: Array in row.get("loot", []):
		var at := b * Vector3(l[0], l[1], l[2])
		_out.loot.append([snappedf((u + at.x) * _m, 0.01), l[1], snappedf(z + at.z, 0.01), l[3]] + ([snappedf(turn * (_m if swap else 1.0), 0.001)] if l[3] in ["safe", "stash"] else []))
	for k: String in ["sit", "sleep"] if _out.kind == "home" else (["sleep"] if _out.kind in ["hospital", "jail", "hotel"] else []):
		if row.has(k):
			var at := b * Vector3(row[k][0], 0.0, row[k][1])
			var way: Array = []
			for p: Array in _way:
				way.append([snappedf(float(p[0]) * _m, 0.01), snappedf(float(p[1]), 0.01)] if p.size() < 3 else [snappedf(float(p[0]) * _m, 0.01), snappedf(float(p[2]), 0.01), snappedf(float(p[1]), 0.01)])
			_out["browse" if k == "sit" else "beds"].append({"at": [snappedf((u + at.x) * _m, 0.01), snappedf(z + at.z, 0.01)], "face": _face(faces), "way": way})
			if row.has("stand"):
				var up := b * Vector3(row.stand[0], 0.0, row.stand[1])
				_out.beds[-1].up = [snappedf((u + up.x) * _m, 0.01), snappedf(z + up.z, 0.01)]
			if row.has("door"):            # where its hinge is, and the other side of it
				for x: float in [float(row.door[0]), float(row.door[0]) - float(row.door[2])]:
					var e := b * Vector3(x, 0.0, float(row.door[1]))
					(_out.beds[-1].get_or_add("door", []) as Array).append([snappedf((u + e.x) * _m, 0.001), snappedf(z + e.z, 0.001)])
	_look = hash([_look, piece, snappedf(u, 0.1), snappedf(z, 0.1)])


## Which way someone looks, as Body.yaw on top of the room's.
func _face(to: String) -> float:
	return {"b": 0.0, "f": PI, "l": PI * 0.5 * _m, "r": -PI * 0.5 * _m}[to]


## Pieces in a line against a wall. from .. to: where along it. at: where the wall is. Nothing goes into `keep` [a, b].
func _line(list: Array, from: float, to: float, at: float, faces: String, keep: Array = []) -> void:
	var u := minf(from, to)
	var end := maxf(from, to)
	for piece: String in list:
		var s := _size(piece)
		var long := s.z if piece == "booth" else s.x
		var out := s.x if piece == "booth" else s.z
		for k: Array in keep:
			if u < float(k[1]) and u + long > float(k[0]):
				u = float(k[1])
		if u + long > end + 0.001:
			continue
		var mid := u + long * 0.5
		match faces:
			"f": _put(piece, mid, at + out * 0.5 + 0.02, "f")
			"b": _put(piece, mid, at - out * 0.5 - 0.02, "b")
			"r": _put(piece, at + out * 0.5 + 0.02, mid, "f" if piece == "booth" else "r")
			"l": _put(piece, at - out * 0.5 - 0.02, mid, "f" if piece == "booth" else "l")
		u += long + 0.06


func _pick(from: Array) -> String:
	return from[_r.randi() % from.size()]


## Enough to fill a wall, with every one of `once` among them.
func _mix(from: Array, once: Array, long: float, same: float = 0.55) -> Array:
	var out: Array = []
	var first := _pick(from)
	var l := 0.0
	while l < long + 1.0:
		var p := first if _r.randf() < same else _pick(from)
		out.append(p)
		l += _size(p).x
	for p: String in once:
		if _r.randf() < 0.6:
			out.insert(_r.randi() % (out.size() + 1), p)
	return out


## Lamps in rows, and the light they give. Never more than four of those: a mesh takes eight in all.
func _lamps(u0: float, u1: float, z0: float, z1: float, most: int) -> void:
	if _slant != null and not _slant.full:
		_slant.lamp(u0, u1, z0, z1)
		return
	var nx := 2 if u1 - u0 > 6.5 and most > 1 else 1
	var nz := 2 if z0 - z1 > 6.5 and most >= nx * 2 else 1
	for i in nx:
		for j in nz:
			var u := lerpf(u0, u1, (i + 0.5) / nx)
			var z := lerpf(z0, z1, (j + 0.5) / nz)
			_out.lights.append([snappedf(u * _m, 0.01), snappedf(_h * 0.66, 0.01), snappedf(z, 0.01)])
	# What one sees of them: more than give light, and models (their boxes have two entries more: which look, how it is turned).
	var row := _light if Lights.fits(_light, u1 - u0, z0 - z1) else Lights.dome()
	for p: Array in Lights.rows(row, u0, u1, z0, z1, _m):
		_out.lamps.append(_out.boxes.size())
		_box("glow", Vector3(float(row.size[1 if p[2] else 0]), 0.05, float(row.size[0 if p[2] else 1])), Vector3(p[0], _h, p[1]), row.tone, 3.0)
		(_out.boxes[-1] as Array).append_array([int(row.look), PI * 0.5 if p[2] else 0.0])
	if not _out.has("tone"):
		_out.tone = row.tone


# ---------------------------------------------------------------------------------------------------------------- shops
## u: from the wall behind the counter over to the other side; the door is nearer to that one.
func _shop() -> void:
	var left := -_w * 0.5 + WALL
	var right := _w * 0.5 - WALL
	var store := STORE if _d >= 8.5 else 0.0
	var back := -(_d - WALL - store)
	var behind := String(_kit.behind)
	var bd := _size(behind).z
	var counter := String(_kit.counter)
	var cs := _size(counter)
	if _w < bd + LANE + cs.z + AISLE + 1.0:                    # a hole in the wall: nothing behind the counter
		behind = ""
		bd = 0.0
	var lane := left + bd + LANE * 0.5
	var cu := left + bd + LANE + cs.z * 0.5
	var long := cs.x
	_put(counter, cu, -FRONT - cs.x * 0.5, "r")
	if -FRONT - cs.x * 2.0 - 0.9 > back and _r.randf() < 0.6 and cs.x < 3.0:
		_put(counter, cu, -FRONT - cs.x * 1.5, "r")
		long = cs.x * 2.0
	if behind != "":
		_line(_mix([behind], [], long), -FRONT - long, -FRONT, left, "r")
	var mid := -FRONT - cs.x * 0.5
	_out.clerk = {"at": [snappedf(lane * _m, 0.01), mid], "face": _face("r"), "way": [[snappedf(lane * _m, 0.01), -0.9]]}
	if _kit.has("till"):
		var top := cs.y
		_box("paint", Vector3(0.42, 0.16, 0.44), Vector3(cu, top + 0.08, mid), _kits.colors.dark)
		_box("paint", Vector3(0.08, 0.26, 0.34), Vector3(cu + 0.05, top + 0.27, mid), _kits.colors.dark)
		_box("glow", Vector3(0.02, 0.12, 0.24), Vector3(cu, top + 0.31, mid), [0.2, 0.9, 0.4], 1.6)
		_out.register = [snappedf(cu * _m, 0.01), top + 0.08, mid]
		_out.bag = [snappedf((cu + 0.1) * _m, 0.01), top + 0.03, mid - 0.6]
		_out.gun = "harbor_9"
		_out.till = {"most": _kit.till[0], "least": _kit.till[1], "hour": _kit.till[2]}
	# The far wall, and the one at the back.
	var things: Array = _kit.wall
	var same: float = _kit.get("same", 0.55)      # how often the next thing along a wall is the first one again
	var far := _mix(things, _kit.more, _d, same)
	_inn_ = bool(_kit.get("inn", false)) and _climb > 0.0 and store > 0.0
	if _inn_:                          # breakfast: src/economy/breakfast.gd
		far.push_front("buffet")
	var fd := 0.0
	for p: String in far:
		fd = maxf(fd, _size(p).x if p == "booth" else _size(p).z)
	if cu + cs.z * 0.5 + AISLE + fd > right:                   # no room for both
		var thin: Array = far.filter(func(p: String) -> bool: return p != "booth" and cu + cs.z * 0.5 + AISLE + _size(p).z <= right)
		far = thin
		fd = 0.0
		for p: String in far:
			fd = maxf(fd, _size(p).z)
	_line(far, back + 0.05, -FRONT, right, "l")
	var bend := 0.0
	_aisle = cu + cs.z * 0.5 + 0.75
	var first := lane + LEAF * 0.5 + 0.45 if not _inn_ else _aisle + ARCH * 0.5 + 0.1
	var past := back < -FRONT - long - AISLE - 0.9
	if not past:                       # the counter goes on nearly to the back wall: only beside it
		first = maxf(first, cu + cs.z * 0.5 + AISLE)
	var rear: Array = _mix(things, [], right - fd - first, same).filter(func(p: String) -> bool: return p != "booth")
	if past or right - fd - first > 1.4:
		for p: String in rear:
			bend = maxf(bend, _size(p).z)
		_line(rear, first, right - fd - 0.05, back, "f")
	_islands(cu + cs.z * 0.5 + AISLE, right - fd - AISLE, back + bend + AISLE)
	# Where customers stand: before the far wall, and in the gaps.
	var u := right - fd - 0.62
	var z := -FRONT - 0.7
	while z > back + bend + 0.6 and _out.browse.size() < 7:
		_out.browse.append({"at": [snappedf(u * _m, 0.01), z], "face": _face("r"), "way": [[snappedf(u * _m, 0.01), -0.9]]})
		z -= 2.3
	u = cu + cs.z * 0.5 + 0.55
	_out.browse.append({"at": [snappedf(u * _m, 0.01), mid], "face": _face("l"), "way": [[snappedf(u * _m, 0.01), -0.9]]})
	_lamps(left, right, 0.0, back, 3)
	_out.back_at = back
	_out.lane = lane
	if store > 0.0:
		_out.store = store
	_out.panel = [snappedf((lane + LEAF * 0.5 + 0.22) * _m, 0.01), 1.45, back + 0.03, 0.0]
	if store > 0.0:
		var ways: Array = [[lane, LEAF, "staff_door"]]
		if _inn_:
			ways.append([_aisle, ARCH, ""])
		_across(back - WALL * 0.5, left, right, ways)
		if _m < 0.0:                   # hung on the side of the wall, or it stands in the way to the stairs when it is open
			_out.doors[-1] = ["staff_door", snappedf(-(lane - LEAF * 0.5), 0.001) - 0.01, back - WALL * 0.5, PI]
		var end := right
		if _inn_ and (not _out.has("back") or float(_out.back[0]) * _m > lane + LANE + 0.8):      # the safe and the staff on one side of a wall, the stairs on the other
			end = lane + LANE
			_along(end, back - WALL, -_d + WALL, [])
			_out.staffed = snappedf(end * _m, 0.01)
			end -= WALL * 0.5
		var stuff: Array = ["safe"] if _kit.has("till") else ["file_cabinet"]
		stuff.append_array(_mix(["cartons", "shelf_wall", "crates", "file_cabinet"], ["workbench", "washer"], _w))
		var keep: Array = []
		if _out.has("back"):
			var u_ := float(_out.back[0]) * _m
			keep = [[u_ - 0.72, u_ + 0.72]]
			if left + _size(stuff[0]).x + 0.05 > u_ - 0.72:       # that one has to fit in
				_line([stuff.pop_front()], u_ + 0.75, right, -_d + WALL, "f")
				keep[0][1] = u_ + 0.8 + 0.9
		if _climb > 0.0 or _below > 0.0:
			keep.append(_steps(right, keep))
		if not _rear.is_empty():
			keep.append([float(_rear[3]) - 0.9, float(_rear[3]) + 0.9])
		keep.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		_line(stuff, left + (0.0 if _r.randf() < 0.5 or not keep.is_empty() else 1.2), end, -_d + WALL, "f", keep)
		_lamps(left, right, back, -_d, 1)
	elif _kit.has("till"):             # under the counter
		_out.loot.append([snappedf(lane * _m, 0.01), 0.5, mid + 0.4, "safe"])
	if _out.boxes.size() > 0:
		_box("paint", Vector3(0.2, 0.28, 0.05), Vector3(lane + LEAF * 0.5 + 0.22, 1.45, back + 0.03), _kits.colors.white)


## Shelves, racks and tables between the aisles, long side to them.
func _islands(u0: float, u1: float, z1: float) -> void:
	var list: Array = _kit.rows
	if list.is_empty() or u1 - u0 < 0.3:
		return
	var u := u0
	var cols: Array = []
	var deep := 0.0
	var lead: Array = _kit.lead if _kit.get("lead") is Array else ([[_kit.lead]] if _kit.has("lead") else [])
	while cols.size() < int(_kit.get("cols", 99)):
		var p := "" if cols.size() < lead.size() else _pick(list)
		if p == "":                    # the widest of those
			for q: String in lead[cols.size()]:
				p = q if p == "" or _size(q).z > _size(p).z else p
		if cols.is_empty() and _inn_:
			p = "breakfast_table"
		var s := _span(p)
		if u + s.z > u1:
			p = ""
			for q: String in list:
				if u + _span(q).z <= u1:
					p = q
			if p == "":
				break
			s = _span(p)
		cols.append([p, u, s])
		if cols.size() == 1 and not lead.is_empty() and u + s.z + AISLE + _widest(list) > u1:       # no room to wait in: what one comes for goes first
			for q: String in list:
				if u + _span(q).z <= u1:
					cols[0] = [q, u, _span(q)]
					s = _span(q)
					lead = []
					break
		u += s.z + AISLE
		deep = s.z
	if cols.is_empty():
		return
	var spare := (u1 - (float(cols[-1][1]) + deep)) / cols.size()
	for k in cols.size():
		var p: String = cols[k][0]
		var s: Vector3 = cols[k][2]
		var at: float = float(cols[k][1]) + spare * (k + 0.5) + s.z * 0.5
		var seats := p in ["table_small", "breakfast_table", "desk"]
		var step := s.x + (1.7 if seats else (0.9 if p == "pool_table" else float(_kit.get("gap", 0.04))))
		var z := -FRONT - 0.35 - (0.5 if seats else 0.0)
		if k < lead.size() and (lead[k] as Array).size() > 1:      # where one waits: benches that look at each other
			for q: String in lead[k]:
				var long := _size(q).x
				if z - long < z1:
					continue
				_put(q, at, z - long * 0.5, "r" if k % 2 == 0 else "l")
				z -= long + 0.12
			z = z1
		while z - s.x > z1:
			_put(p, at, z - s.x * 0.5, "r")
			if seats:
				_seats(p, at, z - s.x * 0.5)
				if p == "breakfast_table":
					_laid(at, z - s.x * 0.5)
			elif _kit.has("between") and p in _kit.between[1] and z - step - s.x > z1:      # a screen between one patient and the next
				_put(_kit.between[0], at, z - (s.x + step) * 0.5, "f")
			elif p == "card_table":
				_seats(p, at, z - s.x * 0.5)
				_players(at, z - s.x * 0.5, s.z * 0.5 + 0.2)
			z -= step
		if k > 0:
			var gap := at - s.z * 0.5 - AISLE * 0.5 - spare * 0.5
			if -FRONT - 1.8 > z1 and _out.browse.size() < 10 and p != "desk" and cols[k - 1][0] != "desk":
				_out.browse.append({"at": [snappedf(gap * _m, 0.01), -FRONT - 1.4], "face": _face("r" if _r.randf() < 0.5 else "l"), "way": [[snappedf(gap * _m, 0.01), -0.9]]})


func _widest(list: Array) -> float:
	return list.reduce(func(m: float, p: String) -> float: return maxf(m, _span(p).z), 0.0)


## Room for a piece in the middle of a shop, with the chairs that stand to both sides of it.
func _span(p: String) -> Vector3:
	return _size(p) + (Vector3(0, 0, float(ROUND[p][0]) + float(ROUND[p][1])) if p == "card_table" else Vector3.ZERO)


## The four chairs of a card table: [u, z, faces]. src/economy/cards.gd has the same order.
func chairs_of(u: float, z: float) -> Array:
	var s := _size("card_table")
	var out: Array = []
	for side: float in [-1.0, 1.0]:
		for k: float in [-0.34, 0.34]:
			out.append([u + side * (s.z * 0.5 + 0.24), z + s.x * k, "r" if side < 0.0 else "l"])
	return out


## A card table in the shop itself, and how one gets to each chair. aisle: m from its middle to where one walks past it.
func _players(u: float, z: float, aisle: float) -> void:
	if _out.tables.size() >= TABLES:
		return
	var sits: Array = []
	for c: Array in chairs_of(u, z):
		var past := snappedf((u + signf(float(c[0]) - u) * aisle) * _m, 0.01)
		sits.append({"at": [snappedf(float(c[0]) * _m, 0.01), snappedf(float(c[1]), 0.01)], "face": _face(c[2]), "way": [[past, -0.9], [past, snappedf(float(c[1]), 0.01)]]})
	_out.tables.append({"at": [snappedf(u * _m, 0.01), snappedf(z, 0.01)], "sits": sits})


## Laid for two, and how those who have breakfast there get to their chairs.
func _laid(u: float, z: float) -> void:
	var s := _size("breakfast_table")
	var past := snappedf((u - s.z * 0.5 - 0.42) * _m, 0.01)
	for k: float in [1.0, -1.0]:
		var at := snappedf(z + k * (s.x * 0.5 + 0.26), 0.01)
		(_out.get_or_add("meals", []) as Array).append({"at": [snappedf(u * _m, 0.01), at], "face": _face("b" if k > 0.0 else "f"), "way": [[past, -0.9], [past, at]]})


## The chairs that belong to a table standing with its long side to the aisle.
func _seats(p: String, u: float, z: float) -> void:
	var s := _size(p)
	var chair := "stool" if _out.kind == "bar" else "chair"
	match p:
		"table_small", "breakfast_table":
			_put(chair, u, z + s.x * 0.5 + 0.24, "b")
			_put(chair, u, z - s.x * 0.5 - 0.24, "f")
		"desk":
			_put(chair, u + s.z * 0.5 + 0.2, z, "l")
		"meeting", "card_table":
			for side: float in [-1.0, 1.0]:
				for k: float in [-0.34, 0.34]:
					_put(chair, u + side * (s.z * 0.5 + 0.22), z + s.x * k, "r" if side < 0.0 else "l")


# ------------------------------------------------------------------------- upstairs, downstairs and behind the back room
## Straight stairs along the back wall of the back room, up, down or both: then those that go up have the others under them.
## Returns [from, to] of that wall where nothing else can stand.
func _steps(right: float, keep: Array) -> Array:
	var up := _flight(_climb) if _climb > 0.0 else 0.0
	var down := _flight(_below) if _below > 0.0 else 0.0
	var run := maxf(up, down)
	var back := -_d + WALL
	var front := back + FLIGHT
	var s0 := right - FOOT - run
	if not keep.is_empty() and float(keep[0][0]) > 0.0:        # the back door is on that side
		s0 = float(keep[0][0]) - 0.05 - FOOT - run
	var s1 := s0 + run
	_halls = {"s0": s0, "s1": s1}
	if up > 0.0:
		_flight_from(s0, s1, 0.0, _climb, down == 0.0)
		_halls.hole = [s0, s1, front, back]
		if down == 0.0:
			var rise := _climb / ceilf(_climb / 0.19)
			_box("inner", Vector3(0.04, _climb - rise, FLIGHT), Vector3(s1 + 0.02, (_climb - rise) * 0.5, back + FLIGHT * 0.5), _paper[0], _paper[1], true)
	if down > 0.0:
		var a := s1 if up > 0.0 else s0                        # where one steps down
		var b := a - down if up > 0.0 else a + down
		_flight_from(a, b, 0.0, -_below, true)
		_halls.down = [a, b]
		var to := signf(b - a)
		_halls.under = [minf(a, b), maxf(a, b), front, back]   # the steps themselves
		b += to * HEAD
		down += HEAD
		var hole := [minf(a, b), maxf(a, b), front, back]
		_halls.shaft = hole
		_slabs(hole, func(size: Vector3, at: Vector3) -> void:
			_ground(Vector3(size.x, 0.3, size.z), at + Vector3.DOWN * 0.145), [-_w * 0.5, _w * 0.5, 0.0, -_d])
		_box("inner", Vector3(down, 0.5, 0.02), Vector3((a + b) * 0.5, -0.24, back + 0.01), _paper[0], _paper[1])
		var n := ceili(down / 1.2)
		for k in n:
			_rail(Vector3(float(hole[0]) + (k + 0.5) * down / n, 0.0, front + 0.03), down / n, true, true)
		if up > 0.0:                                           # under the steps that go up
			var high := minf(0.98, _climb / ceilf(_climb / 0.19) * floorf((b - s0) / TREAD) - 0.28)
			if high > 0.15:
				_box("inner", Vector3(0.05, high, FLIGHT), Vector3(b - 0.03, high * 0.5, back + FLIGHT * 0.5), _paper[0], _paper[1], true)
		else:
			_rail(Vector3(b + 0.03, 0.0, back + FLIGHT * 0.5), FLIGHT, false, true)
	return [s0 - FOOT, s1 + (0.05 if down == 0.0 else (0.6 if up == 0.0 else FOOT))]


## Steps from u = a at height y0 to b at y1, full: down to the ground, or only as thick as a step.
func _flight_from(a: float, b: float, y0: float, y1: float, full: bool) -> void:
	var n := ceili(absf(y1 - y0) / 0.19)
	var rise := (y1 - y0) / n
	var to := signf(b - a)
	var back := -_d + WALL
	var z := back + FLIGHT * 0.5
	var iron: Array = _kits.colors.dark
	for i in n - 1:
		var u := a + to * (i + 0.5) * TREAD
		var y := y0 + rise * (i + 1)
		var under := minf(y0, y1) if full else y - absf(rise) - 0.05
		_box("inner", Vector3(TREAD, y - 0.04 - under, FLIGHT), Vector3(u, (y - 0.04 + under) * 0.5, z), _paper[0], _paper[1])
		_box("planks", Vector3(TREAD + 0.02, 0.04, FLIGHT + 0.03), Vector3(u - to * signf(rise) * 0.01, y - 0.02, z + 0.015), [0.62, 0.5, 0.38])
		_box("paint", Vector3(0.035, 0.012, FLIGHT - 0.02), Vector3(u - to * signf(rise) * (TREAD * 0.5 - 0.01), y + 0.002, z), [0.5, 0.36, 0.03] if i == 0 or i == n - 2 else iron)
		_out.solids.append([[TREAD, y - under, FLIGHT], [snappedf(u * _m, 0.001), (y + under) * 0.5, z]])
		_rail(Vector3(u, y, back + FLIGHT - 0.03), TREAD, true, i % 4 == 1)


## What is left of a floor r = [u0, u1, z0, z1] around a hole in it, as slab.call(size, middle).
func _slabs(hole: Array, slab: Callable, r: Array) -> void:
	for q: Array in [[r[0], r[1], r[2], hole[2]], [r[0], r[1], hole[3], r[3]], [r[0], hole[0], hole[2], hole[3]], [hole[1], r[1], hole[2], hole[3]]]:
		var size := Vector3(float(q[1]) - float(q[0]), 0.0, float(q[2]) - float(q[3]))
		if size.x > 0.02 and size.z > 0.02:
			slab.call(size, Vector3((float(q[0]) + float(q[1])) * 0.5, 0.0, (float(q[2]) + float(q[3])) * 0.5))


## A bit of iron rail `long` m along u, or along z.
func _rail(at: Vector3, long: float, along_u: bool, post: bool) -> void:
	var iron: Array = _kits.colors.dark
	var bar := Vector3(long, 0.045, 0.045) if along_u else Vector3(0.045, 0.045, long)
	_box("paint", bar, at + Vector3.UP * 0.96, iron)
	_box("paint", bar * Vector3(1, 0.6, 1), at + Vector3.UP * 0.5, iron)
	if post:
		_box("paint", Vector3(0.04, 0.96, 0.04), at + Vector3.UP * 0.48, iron)
	_out.solids.append([[bar.x, 0.98, bar.z], [snappedf(at.x * _m, 0.001), at.y + 0.49, at.z]])


## From the front door through the shop into the back room, up to that u in the middle of what is free of it.
func _to_store(low: Dictionary, door: float, u: float) -> Array:
	var back := float(low.back_at)
	if _inn_:                          # in a hotel past the desk and through the arch
		return [[door, -0.9], [_aisle, -0.9], [_aisle, back + 0.6], [_aisle, _walk(low)], [u, _walk(low)]]
	return [[door, -0.9], [low.lane, -0.9], [low.lane, back + 0.6], [low.lane, back - WALL - 0.75], [u, _walk(low)]]


## The middle of the passage between the stairs and the shop.
func _walk(low: Dictionary) -> float:
	return (float(low.back_at) - WALL - _d + WALL + FLIGHT + 0.03) * 0.5


## The floors upstairs, each with a passage over the back room and the rest cut up one way or another. Which rooms: `over` and
## `high` in data/interiors/kits.json, what stands in them: `rooms`. The next flight of stairs starts over the first step of this one.
func _over(seed_: int, use: String, door: float, many: int) -> void:
	var low := _out
	var left := -_w * 0.5 + WALL
	var right := _w * 0.5 - WALL
	var back := float(low.back_at)
	var s0: float = _halls.s0
	var rail := -_d + WALL + FLIGHT + 0.03
	var walk := _walk(low)
	var stair := -_d + WALL + FLIGHT * 0.5
	var way := _to_store(low, door, s0 - 0.5)
	var lift := 0.0
	var high := _climb
	var s1: float = _halls.s1
	var below_ := _paper
	for k in many:
		way += [[s0 - 0.5, stair, lift], [s0, stair, lift], [s1, stair, lift + high], [s1 + 0.5, stair, lift + high], [s1 + 0.5, walk, lift + high]]
		lift += high
		high = SLAB + UP_H
		var name_ := "up" if k == 0 else "up%d" % (k + 1)
		var last := k == many - 1
		var hole := [s0, s1, _halls.hole[2], _halls.hole[3]]
		_halls.hole = hole
		if not _inn_:
			_paper = [below_[0], Walls.pick("over", seed_ + k)]
			_lid = Walls.above("over", seed_ + k)
		_light = Lights.pick("over" if not _inn_ else "hotel", _lid, UP_H, seed_)
		_open_floor(last)
		var posts := ceili((s1 - s0) / 1.2)
		for i in posts:
			_rail(Vector3(s0 + (i + 0.5) * (s1 - s0) / posts, 0.0, rail), (s1 - s0) / posts, true, true)
		var free := s0 - 0.35              # that far along the back wall things may stand
		if last:
			_rail(Vector3(s0 - 0.03, 0.0, rail - FLIGHT * 0.5), FLIGHT, false, true)
		else:
			s1 = s0 + _flight(high)
			_flight_from(s0, s1, 0.0, high, false)
			free = s0 - FOOT - 0.1
			way.append([s0 - 0.5, walk, lift])
		var up_way := way if last else way.slice(0, -1)
		if _inn_:
			_inn(seed_ + 1 + k * 10, low, [left, right, -IN - WALL, back], up_way, walk, rail, {"name": name_, "lift": lift, "hole": hole, "free": free, "no": 201 + k * 100})
			continue
		var suite := Suite.new(self, _kits)
		suite.low = "z0"
		_across(back - WALL * 0.5, left, right, suite.cut([left, right, -IN - WALL, back], "z1", _pick(["row", "row", "split", "hall", "open"])))
		_line(_mix(_kits.rooms.passage.walls, [], free + 0.35 - left, 0.1), left + 0.02, free, -_d + WALL, "f")
		_lamps((left + right) * 0.5 - 1.2, (left + right) * 0.5 + 1.2, back - WALL, rail, 1)
		_settle(suite, name_, low, (_kits.over if k == 0 else _kits.high)[use], use, seed_ + 1 + k * 10, lift, hole, up_way)
		low.over.append(_seen(suite.cells))
	_paper = below_


## The same floor of a hotel: guest rooms behind a corridor. `row.inn` has them from left to right: {no, at: [x0, x1, z0, z1],
## door: its number in row.doors, bed: in row.beds, bath: [x, z], y: m up}.
func _inn(seed_: int, low: Dictionary, r: Array, way: Array, walk: float, rail: float, here: Dictionary) -> void:
	_out.soft = true
	var inn := Inn.new(self, int(here.no))
	_across(float(r[3]) - WALL * 0.5, r[0], r[1], inn.cut(r, way, walk, here.lift))
	_out.loot = (_out.loot as Array).filter(func(l: Array) -> bool: return l[3] in ["closet", "jewels", "suitcase"])
	_line(_mix(_kits.rooms.hotel_hall.walls, [], float(here.free) + 0.35 - float(r[0]), 0.0), float(r[0]) + 0.02, here.free, -_d + WALL, "f")
	_r.randi_range(1, 3)               # as it always was: the dice after it stay the same
	var carpet: Array = inn.carpet()
	var mid := (float(r[0]) + float(r[1])) * 0.5
	var long := float(r[1]) - float(r[0]) - 0.4
	_box("inner", Vector3(long, 0.008, 1.0), Vector3(mid, 0.004, walk), carpet, 4.0 + FLOORS.find("woven"))
	for k: float in [-1.0, 1.0]:       # its hem
		_box("inner", Vector3(long, 0.009, 0.07), Vector3(mid, 0.0045, walk + k * 0.52), carpet.map(func(c: float) -> float: return c * 0.45), 4.0 + FLOORS.find("carpet"))
	_lamps((float(r[0]) + float(r[1])) * 0.5 - 1.2, (float(r[0]) + float(r[1])) * 0.5 + 1.2, float(r[3]) - WALL, rail, 1)
	var beds: int = low.beds.size()
	_close(here.name, low, seed_, here.lift, here.hole)
	(_out.get_or_add("ways", {}) as Dictionary)[here.name] = way.map(func(p: Array) -> Array: return [snappedf(float(p[0]) * _m, 0.01), snappedf(float(p[2]), 0.01) if p.size() > 2 else 0.0, snappedf(float(p[1]), 0.01)])
	inn.rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.no < b.no)
	var seen: Array = []
	for q: Dictionary in inn.rooms:
		var x0 := minf(float(q.u[0]) * _m, float(q.u[1]) * _m)
		var x1 := maxf(float(q.u[0]) * _m, float(q.u[1]) * _m)
		var leaf := -1
		for k in (low.doors as Array).size():
			var d: Array = low.doors[k]
			if d[0] == "guest_door" and absf(float(d[4]) - float(here.lift)) < 0.1 and float(d[1]) > x0 and float(d[1]) < x1:
				leaf = k
		(low.get_or_add("inn", []) as Array).append({"no": q.no, "y": snappedf(here.lift, 0.01), "at": [snappedf(x0, 0.01), snappedf(x1, 0.01), q.z[0], q.z[1]], "door": leaf, "bed": beds + int(q.bed), "bath": [snappedf(float(q.bath[0]) * _m, 0.01), snappedf(float(q.bath[1]), 0.01)]})
		seen.append([q.looks, snappedf(x1 + WALL * 0.5, 0.01)])
	low.over.append(seen)


## What the windows show of that: the rooms along the front from left to right, [picture (data/interiors/window_rooms.json), where it ends].
## A corridor that runs up to a window belongs to the rooms beside it.
func _seen(cells: Array) -> Array:
	var front := cells.filter(func(c: Dictionary) -> bool: return c.name != "corridor" and float(c.r[2]) > -IN - WALL - 0.05)
	var spans := front.map(func(c: Dictionary) -> Array:
		var a := float(c.r[0]) * _m
		var b := float(c.r[1]) * _m
		return [minf(a, b), maxf(a, b), String((_kits.rooms[c.name] as Dictionary).get("seen", c.name))])
	spans.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var out: Array = []
	for k in spans.size():
		var to: float = spans[k][1]
		if k < spans.size() - 1:
			to = (to + float(spans[k + 1][0])) * 0.5
		out.append([spans[k][2], snappedf(to, 0.01)])
	return out


## The basement: concrete, low, no windows. The passage by the stairs is as wide as the dice say, and it seldom lies under all of the shop.
func _under(seed_: int, use: String, door: float, low: Dictionary, from: float) -> void:
	_out = low
	var paper := _paper
	var a: float = _halls.down[0]
	var b: float = _halls.down[1]
	var hole: Array = _halls.shaft
	var right := _w * 0.5 - WALL
	var left := -right + _r.randf_range(0.0, 0.45) * maxf(minf(float(hole[0]) - FOOT - 0.1, right - 7.5) + right, 0.0)
	for l: Dictionary in _links:       # that one ends at the outer wall
		if float(l.x) * _m < 0.0:
			left = -right
	var back := -_d + WALL
	var most := minf(-from - WALL - 0.02, -IN - WALL)          # no closer to the street than that
	var pass_ := back + FLIGHT + _r.randf_range(1.35, clampf(most - 4.4 - back - FLIGHT, 1.36, 2.3))
	for l: Dictionary in _links:
		pass_ = maxf(pass_, float(l.z) + LEAF * 0.5 + 0.12 + WALL)
	var front := maxf(most - _r.randf() * 4.0, minf(pass_ + 4.4, most))
	if not _drain.is_empty():
		front = most
	_new_floor(DOWN_H, [left - WALL, right + WALL, front + WALL, -_d])
	_paper = [_pick_of([[0.36, 0.35, 0.33], [0.44, 0.42, 0.38], [0.3, 0.33, 0.34], [0.46, 0.4, 0.33]]), float(_r.randi() % 2 * 2)]
	_paper[1] = Walls.pick("below", seed_)
	var mid := Vector3((left + right) * 0.5, 0.0, (front - _d) * 0.5)
	var size := Vector3(right - left + WALL * 2.0, _h, front + _d + WALL)
	_box("concrete", Vector3(size.x, 0.3, size.z), mid + Vector3.DOWN * 0.145, [0.5, 0.49, 0.47], 0.0, true)
	_slabs(hole, func(s: Vector3, at: Vector3) -> void:
		_box("inner", Vector3(s.x, WALL, s.z), at + Vector3.UP * (_h + 0.06), [0.42, 0.41, 0.39], Walls.above("below", seed_), true), [left - WALL, right + WALL, front + WALL, -_d])
	for k: float in [left - WALL * 0.5, right + WALL * 0.5]:
		var ways_ := _links.filter(func(l: Dictionary) -> bool: return (float(l.x) * _m > 0.0) == (k > mid.x))
		_along(k, front + WALL, -_d, ways_.map(func(l: Dictionary) -> Array: return [float(l.z), LEAF, "cellar_door" if l.door else ""]))
		for l: Dictionary in ways_:
			_tunnel(l)
	_wall(Vector3(size.x, _h, WALL), Vector3(mid.x, _h * 0.5, -_d + WALL * 0.5))
	var to := signf(b - a)
	var stair := back + FLIGHT * 0.5
	var walk := (pass_ - WALL + back + FLIGHT) * 0.5
	var way := _to_store(low, door, _halls.s0 - 0.5)
	if to < 0.0:                       # round the stairs that go up
		way.append([a + 0.5, _walk(low)])
	way += [[a - to * 0.5, stair], [a, stair, 0.0], [b, stair, -_below], [b + to * 0.5, stair, -_below], [b + to * 0.5, walk, -_below]]
	_light = Lights.pick("below", Walls.above("below", seed_), _h, seed_)
	var suite := Suite.new(self, _kits)
	_across(pass_ - WALL * 0.5, left, right, suite.cut([left, right, front, pass_], "z1", _pick(["row", "split", "split", "hall", "open", "open"])))
	var out_ := _to_drain(suite, front)
	_across(front + WALL * 0.5, left - WALL, right + WALL, [[out_, LEAF, ""]] if out_ != INF else [])
	if out_ != INF:
		_culvert(out_, front)
		low.drain = {"x": snappedf(out_ * _m, 0.001), "z": snappedf(front, 0.001)}
	var long := float(hole[0]) - (FOOT + 0.1 if to < 0.0 else 0.1) - left
	_line(_mix(_kits.rooms.passage_low.walls, [], long, 0.1), left + 0.02, left + long, back, "f")
	_lamps((left + right) * 0.5 - 1.2, (left + right) * 0.5 + 1.2, pass_ - WALL, back + FLIGHT, 1)
	_pipes(left, right, pass_, front)
	_settle(suite, "down", low, _kits.below[use], use, seed_ + 2, -_below, _halls.under, way)
	low.more[-1].hole = [minf(float(hole[0]) * _m, float(hole[1]) * _m), maxf(float(hole[0]) * _m, float(hole[1]) * _m), hole[2], hole[3]]
	_paper = paper


## This shop's half of the way to the basement next door, up to the middle between the houses: old concrete, a pipe, a caged lamp.
func _tunnel(l: Dictionary) -> void:
	var half: float = l.half
	var to := signf(float(l.x) * _m)
	var u := to * (_w + half) * 0.5
	var z: float = l.z
	var grey: Array = [0.4, 0.39, 0.36]
	_box("concrete", Vector3(half, 0.3, TUNNEL_W), Vector3(u, -0.145, z), [0.42, 0.41, 0.38], 0.0, true)
	_box("concrete", Vector3(half, 0.06, TUNNEL_W + WALL * 2.0), Vector3(u, TUNNEL_H + 0.03, z), grey, 0.0, true)
	for k: float in [-1.0, 1.0]:
		_box("concrete", Vector3(half, TUNNEL_H, WALL), Vector3(u, TUNNEL_H * 0.5, z + k * (TUNNEL_W + WALL) * 0.5), grey, 0.0, true)
	_box("paint", Vector3(half, 0.07, 0.07), Vector3(u, TUNNEL_H - 0.09, z + TUNNEL_W * 0.5 - 0.08), [0.3, 0.12, 0.08])
	if half > 0.7 and l.door:          # the one light there is burns where the door is
		_out.lamps.append(_out.boxes.size())
		_box("glow", Vector3(0.12, 0.09, 0.2), Vector3(to * (_w * 0.5 + half - 0.12), TUNNEL_H - 0.06, z), [1.0, 0.7, 0.38], 1.8)
		_box("paint", Vector3(0.02, 0.14, 0.24), Vector3(to * (_w * 0.5 + half - 0.12), TUNNEL_H - 0.06, z), [0.04, 0.04, 0.04])


## Which of the rooms along the front of a basement has the way to the drain, and where in it: u. INF = there is none.
func _to_drain(suite: Suite, front: float) -> float:
	var best := INF
	var wide := 0.0
	var its: Dictionary = {}
	for c: Dictionary in suite.cells if not _drain.is_empty() else []:
		if absf(float(c.r[2]) - front) > 0.02:
			continue
		for f: Array in _drain.free:
			var a := maxf(float(c.r[0]) + LEAF * 0.5 + 0.12, minf(float(f[0]) * _m, float(f[1]) * _m))
			var b := minf(float(c.r[1]) - LEAF * 0.5 - 0.12, maxf(float(f[0]) * _m, float(f[1]) * _m))
			if b - a > wide:
				wide = b - a
				best = (a + b) * 0.5
				its = c
	if best != INF:
		best = snappedf(best, 0.01)
		(its.doors as Array).append(["z0", best, LEAF])
	return best


## From the front wall of the basement under the sidewalk to the wall of the drain: old concrete, a few steps down, two lamps in cages, a
## steel door at the end.
func _culvert(u: float, front: float) -> void:
	var from := front + WALL
	var far: float = _drain.far
	var down := maxf(float(_drain.low) - _below, 0.0)
	var n := ceili(down / 0.17)
	var grey: Array = [0.4, 0.39, 0.36]
	var foot := far - 1.7               # there one is as low as the drain
	var head := foot - n * TREAD
	for f: Array in [[from, head, 0.0], [foot, far, -down]]:
		_box("concrete", Vector3(TUNNEL_W, 0.3, float(f[1]) - float(f[0])), Vector3(u, float(f[2]) - 0.15 + (0.005 if f[2] == 0.0 else 0.02), (float(f[0]) + float(f[1])) * 0.5), [0.42, 0.41, 0.38], 0.0, true)
	for k in n:
		var y := -down * float(k + 1) / n
		_box("concrete", Vector3(TUNNEL_W, 0.34, TREAD), Vector3(u, y - 0.17 + 0.02, head + (k + 0.5) * TREAD), [0.45, 0.44, 0.4], 0.0, true)
		_box("paint", Vector3(TUNNEL_W, 0.012, 0.05), Vector3(u, y + down / n + 0.012, head + k * TREAD - 0.03), [0.42, 0.33, 0.05])
	_box("concrete", Vector3(TUNNEL_W + WALL * 2.0, 0.06, far - from), Vector3(u, CULVERT_H + 0.03, (from + far) * 0.5), grey, 0.0, true)
	var high := CULVERT_H + down + 0.3
	for k: float in [-1.0, 1.0]:
		_box("concrete", Vector3(WALL, high, far - from), Vector3(u + k * (TUNNEL_W + WALL) * 0.5, CULVERT_H - high * 0.5, (from + far) * 0.5), grey, 0.0, true)
		var side := (TUNNEL_W - LEAF) * 0.5
		_box("concrete", Vector3(side, CULVERT_H + down, WALL), Vector3(u + k * (LEAF + side) * 0.5, (CULVERT_H - down) * 0.5, far - WALL * 0.5), grey, 0.0, true)
	if CULVERT_H + down > 2.13:
		_box("concrete", Vector3(LEAF, CULVERT_H + down - 2.12, WALL), Vector3(u, (CULVERT_H - down + 2.12) * 0.5, far - WALL * 0.5), grey, 0.0, true)
	_out.doors.append(["cellar_door", snappedf(u * _m - LEAF * 0.5, 0.001) + 0.01, far - WALL * 0.5, 0.0, snappedf(-down, 0.001)])
	_box("paint", Vector3(0.09, 0.09, far - from - 0.1), Vector3(u + TUNNEL_W * 0.5 - 0.1, CULVERT_H - 0.1, (from + far) * 0.5), [0.3, 0.12, 0.08])
	_box("paint", Vector3(0.05, 0.05, far - from - 0.1), Vector3(u + TUNNEL_W * 0.5 - 0.08, CULVERT_H - 0.24, (from + far) * 0.5), [0.36, 0.35, 0.32])
	for z: float in [from + 1.2, foot + 0.3]:
		_out.lamps.append(_out.boxes.size())
		_box("glow", Vector3(0.1, 0.16, 0.1), Vector3(u - TUNNEL_W * 0.5 + 0.08, CULVERT_H - 0.4, z), [1.0, 0.72, 0.42], 1.8)
		for y: float in [-0.1, 0.0, 0.1]:
			_box("paint", Vector3(0.14, 0.012, 0.14), Vector3(u - TUNNEL_W * 0.5 + 0.08, CULVERT_H - 0.4 + y, z), [0.04, 0.04, 0.04])
	_out.lights.append([snappedf(u * _m, 0.01), CULVERT_H - 0.45, snappedf((head + foot) * 0.5, 0.01)])


func _pick_of(list: Array) -> Array:
	return list[_r.randi() % list.size()]


## What a building needs to run hangs under the ceiling of its basement.
func _pipes(left: float, right: float, back: float, front: float) -> void:
	for k in 3:
		var z := back - WALL - 0.12 - 0.17 * k
		var c: Array = [[0.3, 0.12, 0.08], [0.33, 0.32, 0.3], [0.32, 0.18, 0.08]][k]
		_box("paint", Vector3(right - left, 0.09 - 0.02 * k, 0.09 - 0.02 * k), Vector3((left + right) * 0.5, _h - 0.1, z), c)
	var u := left + _r.randf_range(0.2, 0.8) * (right - left)
	_box("paint", Vector3(0.13, 0.13, front - back), Vector3(u, _h - 0.09, (front + back) * 0.5), [0.36, 0.35, 0.32])


## Rooms behind the back room, on the same floor, beside the hall to the back door.
func _behind(seed_: int, use: String, door: float, low: Dictionary) -> void:
	_out = low
	var u0: float = _rear[0]
	var u1: float = _rear[1]
	var z0 := -_d
	var z1 := -_d - float(_rear[2]) + WALL
	var at: float = _rear[3]
	var paper := _paper
	_paper = [_paper[0], Walls.pick("rear", seed_)]
	_lid = Walls.above("rear", seed_)
	_light = Lights.pick("rear", _lid, _h, seed_)
	_new_floor(_h, [u0 - WALL, u1 + WALL, z0, z1 - WALL])
	var mid := Vector3((u0 + u1) * 0.5, 0.0, (z0 + z1 - WALL) * 0.5)
	var size := Vector3(u1 - u0 + WALL * 2.0, _h, z0 - z1 + WALL)
	_ground(Vector3(size.x, 0.3, size.z), mid + Vector3.DOWN * 0.145)
	_box("inner", Vector3(size.x, WALL, size.z), mid + Vector3.UP * (_h + 0.06), [0.7, 0.69, 0.65], _lid, true)
	for k: float in [u0 - WALL * 0.5, u1 + WALL * 0.5]:
		_wall(Vector3(WALL, _h, size.z), Vector3(k, _h * 0.5, mid.z))
	_wall(Vector3(size.x, _h, WALL), Vector3(mid.x, _h * 0.5, z1 - WALL * 0.5))
	var suite := Suite.new(self, _kits)
	suite.cut([u0, u1, z0, z1], "z0", _pick(["lobby", "split", "split", "hall", "open"]), at)
	_settle(suite, "rear", low, _kits.rear[use], use, seed_ + 3, 0.0, [], _to_store(low, door, at) + [[at, -_d + 0.5, 0.0], [at, z0 - 0.45, 0.0]])
	_paper = paper


## Furnishes it, finds the ways to its desks and puts it with the rest.
func _settle(suite: Suite, name_: String, low: Dictionary, names: Array, use: String, seed_: int, lift: float, hole: Array, way: Array) -> void:
	suite.name_them(names)
	var bare := suite._marks()
	suite.furnish()
	var at: Array = _out.at
	var all_of: Array = [minf(float(at[0]) * _m, float(at[1]) * _m), maxf(float(at[0]) * _m, float(at[1]) * _m), at[2], at[3]]
	suite.refurnish(all_of, Vector2(way[-1][0], way[-1][1]), bare)
	var had := (_out.solids as Array).size()
	if not hole.is_empty():
		_out.solids.append(_over_hole(hole))
	_out.zones = suite.zones(name_)
	var lost := suite.ways(all_of, Vector2(way[-1][0], way[-1][1]))
	(_out.solids as Array).resize(had)
	if lost > 0:
		push_warning("%d rooms nobody gets to: %s of a %s, %s" % [lost, name_, low.kind, seed_])
	var to: Array = way.map(func(p: Array) -> Array: return [snappedf(float(p[0]) * _m, 0.01), snappedf(float(p[2]), 0.01) if p.size() > 2 else 0.0, snappedf(float(p[1]), 0.01)])
	var place := func(s: Array) -> Dictionary:
		var all: Array = to.map(func(p: Array) -> Array: return p if float(p[1]) != 0.0 or float(p[2]) < -_d else [p[0], p[2]])
		for p: Vector2 in s[3]:
			all.append([snappedf(p.x, 0.01), lift, snappedf(p.y, 0.01)])
		return {"at": [snappedf(float(s[0]) * _m, 0.01), snappedf(float(s[1]), 0.01)], "face": _face(s[2]), "way": all}
	_out.staff.append_array(suite.seats.map(place))
	if not suite.post.is_empty() and not low.has("watch"):       # who minds the money, and where they look down the stairs now and then
		var post: Dictionary = place.call([0.0, 0.0, "b", suite.post[3]])
		post.at = [snappedf(suite.post[0], 0.01), snappedf(lift, 0.001), snappedf(suite.post[1], 0.01)]
		post.face = snappedf(suite.post[2], 0.001)
		post.head = to.size() - 1
		low.watch = post
	for g: Array in suite.games:
		_out.tables.append({"at": [snappedf(float(g[0]) * _m, 0.01), snappedf(float(g[1]), 0.01)], "sits": (g[2] as Array).map(place)})
	_out.browse.clear()                    # customers stay at the front
	if use != "bar":                       # no price tags on these walls
		_out.kind = "offices"
	_close(name_, low, seed_, lift, hole)
	(_out.get_or_add("ways", {}) as Dictionary)[name_] = to
	_out.more[-1].rooms = suite.cells.map(func(c: Dictionary) -> Array:      # [what it is, [x0, x1, front, back]]
		return [c.name, [snappedf(minf(float(c.r[0]) * _m, float(c.r[1]) * _m), 0.01), snappedf(maxf(float(c.r[0]) * _m, float(c.r[1]) * _m), 0.01), snappedf(c.r[2], 0.01), snappedf(c.r[3], 0.01)]])


# ---------------------------------------------------------------------------------------------------------------- homes
func _home(door: float) -> void:
	var left := -_w * 0.5 + WALL
	var right := _w * 0.5 - WALL
	var a := clampf(_d * _r.randf_range(0.34, 0.42), 3.5, 5.2 if _climb == 0.0 else minf(5.2, _d - WALL * 2.0 - WELL))
	if _d - a < 3.0:                                           # one room and a corner to cook
		a = _d
	_way = [[door, -1.0]]
	_living(left, right, -a + (WALL if a == _d else 0.0), door, a == _d)
	_box("paint", Vector3(0.2, 0.28, 0.05), Vector3(clampf(door + 0.85, left + 0.2, right - 0.2), 1.45, -0.06), _kits.colors.white)
	_out.panel = [snappedf(clampf(door + 0.85, left + 0.2, right - 0.2) * _m, 0.01), 1.45, -0.06, PI]
	if a == _d:
		return
	var back := -_d + WALL
	var room := right - left
	var hall := left + HALL * 0.5                              # its middle
	var two := room - HALL >= 5.0
	if two:
		hall = left + _r.randf_range(2.45, room - HALL - 2.45) + HALL * 0.5
	elif _r.randf() < 0.5:
		hall = right - HALL * 0.5
	var well := 1.0 if _climb > 0.0 and _r.randf() < 0.5 else -1.0
	if _climb > 0.0:                   # next to the stairs, which take no more than they need
		var rest := room - HALL - STAIRS_W - WALL * 2.0
		if rest > 6.5:                 # too wide for the other side alone: a room of its own past the stairs, its door in the living room
			var wide := rest * 0.5 - WALL
			_halls.extra = [left, left + wide, -1.0] if well < 0.0 else [right - wide, right, 1.0]
			if well < 0.0:
				left += wide + WALL
			else:
				right -= wide + WALL
		hall = (left if well < 0.0 else right) - well * (STAIRS_W + WALL + HALL * 0.5)
	_front_wall(hall, a, -_w * 0.5 + WALL, _w * 0.5 - WALL)
	_inner_wall(door, hall, a, -_w * 0.5 + WALL, _w * 0.5 - WALL)
	_runners(hall, -a, back)
	var kinds: Array = ["bed", "bath", "kitchen", "bed"]
	if _r.randf() < 0.5:
		kinds = ["kitchen", "bed", "bed", "bath"]
	_halls.merge({"door": door, "a": a, "left": left, "right": right, "back": back, "hall": hall, "two": two, "kinds": kinds, "well": well})
	_extra([[door, -1.0]])
	_rooms(hall, a, left, right, back, two, kinds, [[door, -1.0], [hall, -a + 0.6]])
	if _out.lights.size() < 5:
		_lamps(hall - 0.6, hall + 0.6, -a, back, 1)


## Between the living room and the rest, with the way into the hall and into the room past the stairs.
func _front_wall(hall: float, a: float, left: float, right: float) -> void:
	var gaps: Array = [[hall, HALL, ""]]
	if _halls.has("extra"):
		var x: Array = _halls.extra
		gaps.append([_extra_door(x), LEAF, "room_door"])
		if float(gaps[1][0]) < hall:
			gaps.reverse()
	_across(-a - WALL * 0.5, left, right, gaps)


## Where to keep out of the way on the wall between the living room and the rest: the way through it, both ends of the room.
func _inner_wall(door: float, hall: float, a: float, left: float, right: float) -> void:
	var r := RandomNumberGenerator.new()               # dice of its own, or every home there is would change
	r.seed = hash([_look, snappedf(hall, 0.01), snappedf(a, 0.01), "wall"])
	var keep: Array = [[hall - HALL * 0.5 - 0.3, hall + HALL * 0.5 + 0.3]]
	if _halls.has("extra"):
		var u := _extra_door(_halls.extra)
		keep.append([u - LEAF * 0.5 - 0.3, u + LEAF * 0.5 + 0.3])
	var sofa := 1.0 if door > (left + right) * 0.5 else -1.0         # which side of the room has it, as in _living
	var tight := a * 0.5 - 0.15 - _size("sofa").x * 0.5 < 1.35       # no room between its end and this wall
	var ends := [left + (1.75 if sofa > 0.0 and tight else 0.1), right - (1.75 if sofa < 0.0 and tight else 0.1)]
	ends[0] += 1.35 if sofa < 0.0 else 0.0              # one has to get at what stands in the other corner
	ends[1] -= 1.35 if sofa > 0.0 else 0.0
	keep.append([left - 1.0, ends[0]])
	keep.append([ends[1], right + 1.0])
	keep.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var warm := false
	for i in keep.size() - 1:
		var from := float(keep[i][1])
		var free := float(keep[i + 1][0]) - from
		if free < 0.6:
			continue
		var list: Array = []
		var long := 0.0
		var pool: Array = ["bookcase", "dresser", "bookcase_low", "dish_shelf", "stereo", "plant", "lamp_floor", "piano", "guitars", "fish_tank", "record_bin"]
		if free > 2.0 and not warm and r.randf() < 0.55:
			warm = true
			list.append("fireplace")
			long = _size("fireplace").x
		var most := 3 if free > 4.5 else 2
		for k in 9:
			var p: String = pool[r.randi() % pool.size()]
			if list.size() < most and p not in list and long + _size(p).x + 0.35 < free * 0.92:
				list.insert(r.randi() % (list.size() + 1), p)
				long += _size(p).x
		var gap := (free - long) / (list.size() + 1)
		var u := from
		for p: String in list:
			var s := _size(p)
			u += gap + s.x * 0.5
			_put(p, u, -a + s.z * 0.5 + 0.02, "f")
			if p == "fireplace":       # its chimney, up through the ceiling, and a picture on it
				_box("inner", Vector3(1.3, _h - 1.2, 0.28), Vector3(u, (_h + 1.2) * 0.5, -a + 0.14), _paper[0], _paper[1], true)
				if _h > 2.5:
					_put("over_mantel", u, -a + 0.306, "f")
			u += s.x * 0.5


## Long thin rugs, one after the other.
func _runners(hall: float, z0: float, z1: float) -> void:
	var n := clampi(int((z0 - z1 - 0.3) / 2.9), 1, 3)
	for i in n:
		_put("rug_hall", hall, lerpf(z0 - 0.1, z1, (i + 0.5) / n), "r")


func _extra_door(x: Array) -> float:
	return float(x[1]) - 0.64 if float(x[2]) < 0.0 else float(x[0]) + 0.64


## The room past the stairs. way: to the living room of that floor.
func _extra(way: Array) -> void:
	if not _halls.has("extra"):
		return
	var x: Array = _halls.extra
	var a: float = _halls.a
	var u := _extra_door(x)
	var y: Array = [(way[-1] as Array)[2]] if (way[-1] as Array).size() > 2 else []
	_along(float(x[1]) + WALL * 0.5 if float(x[2]) < 0.0 else float(x[0]) - WALL * 0.5, -a - WALL, _halls.back, [])
	_way = way + [[u, -a + 0.6] + y, [u, -a - 0.8] + y]
	_bed(x[0], x[1], -a - WALL, _halls.back, x[2])


## Both sides of the hall. way: how one gets to where it begins.
func _rooms(hall: float, a: float, left: float, right: float, back: float, two: bool, kinds: Array, way: Array) -> void:
	for side: float in [-1.0, 1.0]:
		var u := hall + side * HALL * 0.5
		var w := (u - left if side < 0.0 else right - u) - WALL
		if w < 2.2:
			continue
		var mine: Array = (kinds.slice(0, 2) if side < 0.0 else kinds.slice(2, 4)) if two else ["kitchen", "bath", "bed"]
		var z0 := -a - WALL
		var free := z0 - back
		if two and free < 5.6:
			mine = ["kitchen" if "kitchen" in mine else "bed"]
		elif not two and free < 7.6:
			mine = ["kitchen", "bed"] if free >= 5.6 else ["bed"]
		if _climb > 0.0:
			if side == float(_halls.well):
				mine = ["stairs"] + (["bed"] if free >= WELL + WALL + 3.0 else (["bath"] if free >= WELL + WALL + 2.2 else []))
			else:
				mine = ["kitchen", "bath", "bed"] if free >= 8.2 else (["kitchen", "bed"] if free >= 5.87 else ["bed"])
		var need := {"kitchen": 2.75, "bath": 2.2, "bed": 3.0, "stairs": WELL}
		var sum := 0.0
		for k: String in mine:
			sum += float(need[k])
		var more := (free - WALL * (mine.size() - 1) - sum) / mine.size()
		var gaps: Array = []
		var z := z0
		for i in mine.size():
			var k: String = mine[i]
			var z1 := z - float(need[k]) - more if i < mine.size() - 1 else back
			gaps.append([z - 0.72, {"kitchen": 1.2, "stairs": 1.1}.get(k, LEAF), "room_door" if k not in ["kitchen", "stairs"] else ""])
			var u0 := u - WALL - w if side < 0.0 else u + WALL
			var y: Array = [(way[-1] as Array)[2]] if (way[-1] as Array).size() > 2 else []
			_way = way + [[hall, z - 0.72] + y, [u + side * 0.8, z - 0.72] + y]
			call(&"_" + k, u0, u0 + w, z, z1, side)
			if i < mine.size() - 1:
				_across(z1 - WALL * 0.5, u0, u0 + w, [])
			z = z1 - WALL
		_along(u + side * WALL * 0.5, -a - WALL, back, gaps)


## Two flights with a landing: up along the outer wall, back along the hall. On the upper floor: what is left of it, and a rail.
func _stairs(u0: float, u1: float, z0: float, z1: float, side: float) -> void:
	var far := u0 if side < 0.0 else u1
	var lane := (u1 - u0) * 0.5
	var ze := z0 - ENTRY
	var white: Array = [0.62, 0.6, 0.55]
	if _halls.has("hole") and _tops > 1:      # and up to the next one, right over the first stairs
		_flights(u0, u1, ze, z1, far, side, SLAB + UP_H)
		return
	if _halls.has("hole"):             # we are upstairs
		_box("paint", Vector3(lane + 0.03, 0.95, 0.06), Vector3(far - side * lane * 0.5, 0.475, ze - 0.03), white, 0.0, true)
		return
	var each := ceili(_climb / 0.19 / 2.0)              # steps in each flight, the landing and the floor counted
	var rise := _climb / (each * 2)
	var zl := ze - (each - 1) * TREAD
	var half := each * rise
	var a := far - side * lane * 0.5   # the middle of the first flight,
	var b := far - side * lane * 1.5   #   and of the second
	var mid := far - side * lane
	for i in each - 1:
		var y := rise * (i + 1)
		var z := ze - (i + 0.5) * TREAD
		_box("planks", Vector3(lane, y, TREAD), Vector3(a, y * 0.5, z), [0.72, 0.6, 0.46], 0.0, true)
		_box("paint", Vector3(lane - 0.02, 0.012, 0.035), Vector3(a, y + 0.002, z + TREAD * 0.5 - 0.02), [0.2, 0.13, 0.08])
		var y2 := half + rise * (i + 1)
		var z2 := zl + (i + 0.5) * TREAD
		_box("planks", Vector3(lane, rise + 0.16, TREAD), Vector3(b, y2 - (rise + 0.16) * 0.5, z2), [0.72, 0.6, 0.46], 0.0, true)
		_box("paint", Vector3(lane - 0.02, 0.012, 0.035), Vector3(b, y2 + 0.002, z2 - TREAD * 0.5 + 0.02), [0.2, 0.13, 0.08])
		_box("paint", Vector3(0.06, 1.15, TREAD), Vector3(mid, y2 + 0.325, z2), white, 0.0, true)
	_box("planks", Vector3(u1 - u0, 0.2, zl - z1), Vector3((u0 + u1) * 0.5, half - 0.1, (zl + z1) * 0.5), [0.72, 0.6, 0.46], 0.0, true)
	_halls.hole = [u0, u1, ze, z1]
	var y := _climb
	_halls.way = [[_halls.hall, z0 - 0.72], [a, z0 - 0.72], [a, ze + 0.05, 0.0], [a, zl, half], [a, zl - 0.45, half], [b, zl - 0.45, half], [b, zl, half], [b, ze, y], [b, z0 - 0.72, y], [_halls.hall, z0 - 0.72, y]]
	_out.lamps.append(_out.boxes.size())
	_box("glow", Vector3(0.05, 0.22, 0.22), Vector3(far - side * 0.03, half + 1.9, zl - 0.45), [1.0, 0.72, 0.42], 2.4)
	_out.lights.append([snappedf((far - side * 0.5) * _m, 0.01), half + 1.8, snappedf(zl - 0.4, 0.01)])


## The second pair of flights: its steps hang over the ones below, with a rail between the two.
func _flights(u0: float, u1: float, ze: float, z1: float, far: float, side: float, up: float) -> void:
	var lane := (u1 - u0) * 0.5
	var white: Array = [0.62, 0.6, 0.55]
	var wood: Array = [0.72, 0.6, 0.46]
	var each := ceili(up / 0.19 / 2.0)
	var rise := up / (each * 2)
	var zl := ze - (each - 1) * TREAD
	var half := each * rise
	var a := far - side * lane * 0.5
	var b := far - side * lane * 1.5
	var mid := far - side * lane
	for i in each - 1:
		for k in 2:
			var y := rise * (i + 1) + (half if k == 1 else 0.0)
			var z := ze - (i + 0.5) * TREAD if k == 0 else zl + (i + 0.5) * TREAD
			_box("planks", Vector3(lane, rise + 0.16, TREAD), Vector3(a if k == 0 else b, y - (rise + 0.16) * 0.5, z), wood, 0.0, true)
			_box("paint", Vector3(lane - 0.02, 0.012, 0.035), Vector3(a if k == 0 else b, y + 0.002, z + (0.5 - k) * (TREAD - 0.04)), [0.2, 0.13, 0.08])
			_box("paint", Vector3(0.06, 1.15, TREAD), Vector3(mid - side * (0.03 - 0.06 * k), y + 0.325, z), white, 0.0, true)
	_box("planks", Vector3(u1 - u0, 0.2, zl - z1), Vector3((u0 + u1) * 0.5, half - 0.1, (zl + z1) * 0.5), wood, 0.0, true)
	var z0 := ze + ENTRY
	_halls.next = [[_halls.hall, z0 - 0.72, 0.0], [a, z0 - 0.72, 0.0], [a, ze + 0.05, 0.0], [a, zl, half], [a, zl - 0.45, half], [b, zl - 0.45, half], [b, zl, half], [b, ze, up], [b, z0 - 0.72, up], [_halls.hall, z0 - 0.72, up]]


## The rooms under the roof, or a third floor. only: right over the first one.
func _loft(of: Dictionary, only: bool) -> void:
	var low := _out
	var h := _halls
	var way: Array = [[h.door, -1.0], [h.hall, -float(h.a) + 0.6]] + (h.way as Array)
	if not only:
		(low.get_or_add("ways", {}) as Dictionary).up = way.map(func(p: Array) -> Array: return [snappedf(float(p[0]) * _m, 0.01), snappedf(float(p[2]), 0.01) if p.size() > 2 else 0.0, snappedf(float(p[1]), 0.01)])
		way += (h.next as Array).map(func(p: Array) -> Array: return [p[0], p[1], float(p[2]) + _climb])
	var lift := _climb + (0.0 if only else SLAB + UP_H)
	Loft.new(of.loft, lift, self).build("up" if only else "up2", low, int(of.seed) + 40, way)
	low.kind = "home"
	if only:                           # nobody lives up there, it belongs to those below
		low.erase("climb")


## The floor above: its own living room over the first one, the same hall, the same walls to either side.
func _upstairs(seed_: int) -> void:
	var low := _out
	var h := _halls
	_open_floor(_tops < 2)
	var a := float(h.a)
	var way: Array = [[h.door, -1.0], [h.hall, -a + 0.6]] + (h.way as Array)
	_way = way + [[h.hall, -a + 0.6, _climb]]
	var out_l := -_w * 0.5 + WALL
	_living(out_l, -out_l, -a, h.hall, false)
	_front_wall(h.hall, a, out_l, -out_l)
	_inner_wall(h.hall, h.hall, a, out_l, -out_l)
	_extra(way + [[h.hall, -a + 0.6, _climb]])
	_runners(h.hall, -a, h.back)
	_rooms(h.hall, a, h.left, h.right, h.back, h.two, h.kinds, way)
	if _out.lights.size() < 6:
		_lamps(float(h.hall) - 0.6, float(h.hall) + 0.6, -a, h.back, 1)
	_close_floor(low, seed_)


## From here on everything goes into a new _out, as if it lay at 0. r = [u0, u1, z0, z1] of it.
func _new_floor(h: float, r: Array) -> void:
	_h = h
	_out = {"kind": _out.kind, "colors": _out.colors, "size": [_w, h, _d], "at": [minf(float(r[0]) * _m, float(r[1]) * _m), maxf(float(r[0]) * _m, float(r[1]) * _m), r[2], r[3]]}
	for k: String in ["boxes", "solids", "doors", "lights", "browse", "loot", "beds", "staff", "lamps", "shelves", "cases", "drums", "tables", "models"]:
		_out[k] = []


## Floor, ceiling, outer walls and windows of an upper floor. The last one: else the ceiling is the floor of the next, which has a hole in it.
func _open_floor(last: bool = true) -> void:
	var hole: Array = _halls.hole
	_new_floor(UP_H, [-_w * 0.5, _w * 0.5, 0.0, -_d])
	for r: Array in [[-_w * 0.5, _w * 0.5, 0.0, hole[2]], [-_w * 0.5, _w * 0.5, hole[3], -_d], [-_w * 0.5, hole[0], hole[2], hole[3]], [hole[1], _w * 0.5, hole[2], hole[3]]]:
		var size := Vector3(float(r[1]) - float(r[0]), 0.0, float(r[2]) - float(r[3]))
		if size.x < 0.02 or size.z < 0.02:
			continue
		var at := Vector3((float(r[0]) + float(r[1])) * 0.5, 0.0, (float(r[2]) + float(r[3])) * 0.5)
		_box("inner", Vector3(size.x, WALL, size.z), at + Vector3.UP * (WALL * 0.5 - SLAB), [0.7, 0.69, 0.65], _lid, true)
		_ground(Vector3(size.x, SLAB - WALL, size.z), at + Vector3.DOWN * (SLAB - WALL) * 0.5)
	if last:
		_box("inner", Vector3(_w, WALL, _d), Vector3(0, _h + 0.06, -_d * 0.5), [0.7, 0.69, 0.65], _lid, true)
	for k: float in [-1.0, 1.0]:
		_wall(Vector3(WALL, _h, _d), Vector3((_w * 0.5 - 0.06) * k, _h * 0.5, -_d * 0.5))
		_wall(Vector3(_w, _h, WALL), Vector3(0, _h * 0.5, -IN - WALL * 0.5 if k > 0.0 else -_d + 0.06))
	var n := maxi(floori((_w - 1.2) / 2.3), 1)
	var cloth: Array = _pal[_r.randi_range(1, 3)]
	_halls.windows = []
	for k in n:                        # windows to the street, the curtains drawn, in a shop the blinds down
		var u := -_w * 0.5 + (_w) * (k + 0.5) / n
		(_halls.windows as Array).append(u)
		if not _out.kind in ["home", "hotel"]:
			_box("glow", Vector3(1.4, 1.5, 0.02), Vector3(u, 1.45, -IN - WALL - 0.012), [0.62, 0.66, 0.7], 0.35)
			for j in 9:
				_box("paint", Vector3(1.44, 0.13, 0.03), Vector3(u, 0.8 + 0.165 * j, -IN - WALL - 0.045), [0.5, 0.48, 0.42])
			_box("paint", Vector3(1.5, 0.07, 0.07), Vector3(u, 2.22, -IN - WALL - 0.05), [0.42, 0.4, 0.36])
			continue
		_box("paint", Vector3(1.5, 0.05, 0.1), Vector3(u, 2.25, -IN - 0.18), [0.2, 0.15, 0.1])
		for j in 5:
			_box("paint", Vector3(0.27, 1.55, 0.05 + 0.03 * (j % 2)), Vector3(u - 0.54 + 0.27 * j, 1.45, -IN - 0.16 - 0.01 * (j % 2)), [float(cloth[0]) * (0.9 + 0.1 * (j % 2)), float(cloth[1]) * (0.9 + 0.1 * (j % 2)), float(cloth[2]) * (0.9 + 0.1 * (j % 2))])


func _close_floor(low: Dictionary, seed_: int) -> void:
	_close("up", low, seed_ + 1, _climb, _halls.hole)


## It becomes a part of `low`, `lift` m over it. hole: where the stairs go through, [] = nowhere.
func _close(name_: String, low: Dictionary, seed_: int, lift: float, hole: Array) -> void:
	# Nothing to be put down where there is no floor, or hung up before a window.
	var had := (_out.solids as Array).size()
	if name_.begins_with("up"):
		for u: float in _halls.windows:
			_out.solids.append([[1.6, 1.7, 0.3], [u * _m, 1.45, -IN - WALL - 0.1]])
	if name_ == "down":
		for l: Dictionary in _links:
			_out.solids.append([[1.6, 2.2, 1.5], [float(l.x) * _w * 0.5, 1.1, l.z]])
		if low.has("drain"):
			_out.solids.append([[1.5, 2.2, 1.6], [low.drain.x, 1.1, low.drain.z]])
	if not hole.is_empty():
		_out.solids.append(_over_hole(hole))
	Decor.add(_out, seed_, _color, _kits.goods[_kit.get("shelf_goods", "mixed")])
	(_out.solids as Array).resize(had)
	_bulbs()
	_fewer(_out.lights)
	var up := _out
	_out = low
	var at: Array = up.at
	var part := {"name": name_, "boxes": up.boxes, "lights": up.lights, "tone": up.get("tone", _out.get("tone", Lights.dome().tone)), "at": [at[0], at[1], lift, lift + float(up.size[1]), at[2], at[3]]}
	if not hole.is_empty():
		part.hole = [minf(float(hole[0]) * _m, float(hole[1]) * _m), maxf(float(hole[0]) * _m, float(hole[1]) * _m), hole[2], hole[3]]
	_out.more.append(part)
	if name_.begins_with("up"):
		if name_ == "up":
			_out.climb = lift
		_out.top = lift + UP_H
	elif name_ == "down":
		_out.below = -lift
	for k: String in ["boxes", "solids", "lamps"]:
		for b: Array in up[k]:
			var i := 1 if k == "solids" else 2
			b[i] = [b[i][0], float(b[i][1]) + lift, b[i][2]]        # a new one: a box and its solid share theirs
	var art: Array = (_out.loot + up.loot).filter(func(l: Array) -> bool: return l[3] == "stash")      # one a house
	up.loot = (up.loot as Array).filter(func(l: Array) -> bool: return l[3] != "stash" or l == art[0])
	for k: String in ["lights", "loot"]:
		for b: Array in up[k]:
			b[1] = snappedf(float(b[1]) + lift, 0.001)
	for m: Array in up.models:
		m[2] = [m[2][0], float(m[2][1]) + lift, m[2][2]]
	part.models = up.models
	for d: Array in up.doors:
		if d.size() > 4:               # down some steps from that floor
			d[4] = snappedf(float(d[4]) + lift, 0.001)
		else:
			d.append(lift)
	var spots: Array = up.browse + up.beds + up.staff + up.tables
	for t: Dictionary in up.tables:
		spots.append_array(t.sits)
	for b: Dictionary in spots:
		b.at = [b.at[0], lift, b.at[1]]
		b.floor = int(signf(lift))
	for k: String in ["solids", "lamps", "loot", "doors", "browse", "beds", "staff", "tables"]:
		(_out[k] as Array).append_array(up[k])
	(_out.tables as Array).resize(mini(_out.tables.size(), TABLES))


## No more lights than a mesh takes: the two closest to each other become one in the middle.
func _fewer(lights: Array) -> void:
	while lights.size() > EIGHT:
		var best := [INF, 0, 1]
		for i in lights.size():
			for k in range(i + 1, lights.size()):
				var d := Vector2(float(lights[i][0]) - float(lights[k][0]), float(lights[i][2]) - float(lights[k][2])).length()
				if d < float(best[0]):
					best = [d, i, k]
		var a: Array = lights[best[1]]
		var b: Array = lights[best[2]]
		lights[best[1]] = [snappedf((float(a[0]) + float(b[0])) * 0.5, 0.01), maxf(a[1], b[1]), snappedf((float(a[2]) + float(b[2])) * 0.5, 0.01)]
		lights.remove_at(best[2])


func _over_hole(hole: Array) -> Array:
	return [[float(hole[1]) - float(hole[0]), 1.0, float(hole[2]) - float(hole[3])], [(float(hole[0]) + float(hole[1])) * 0.5 * _m, 0.5, (float(hole[2]) + float(hole[3])) * 0.5]]


func _living(left: float, right: float, back: float, door: float, cooks: bool) -> void:
	# The sofa stands at the far wall from the door, whatever else there is along the others.
	var side := -1.0 if door > (left + right) * 0.5 else 1.0
	var wall := left if side < 0.0 else right
	var faces := "r" if side < 0.0 else "l"
	var z := back * 0.5 - 0.15
	if not cooks:                      # one has to get past its end into the hall
		z = maxf(z, back + _size("sofa").x * 0.5 + 0.95)
	_put("sofa", wall - side * 0.45, z, faces)
	if (right - left) > 4.6:
		_put("coffee_table", wall - side * 1.45, z, faces)
	_put("rug_big", wall - side * 1.62, z, faces)
	if -back > 4.4:
		_put(_pick(["plant", "lamp_floor"]), wall - side * 0.35, z + 1.3, faces)
	# The other side, clear of the door.
	var things: Array = [_pick(["tv", "tv", "stereo"]), _pick(["bookcase", "dresser", "bookcase_low", "fish_tank", "piano", "dish_shelf"]), "armchair", _pick(["plant", "lamp_floor", "stereo", "guitars", "cat_tree", "bike_in", "coats"])]
	if cooks:
		things = ["kitchen", "fridge", "tv"]
	_line(things, back + 0.1, -FRONT, right if side < 0.0 else left, "l" if side < 0.0 else "r")
	if cooks:
		_line(["bed_single", "wardrobe"], left + 0.9 if side < 0.0 else left + 1.3, right - 1.3 if side < 0.0 else right - 0.9, back, "f")
	_lamps(left, right, 0.0, back, 1)


## A room off the hall: u0 < u1, z0 > z1, side = -1 when the hall is to its right. Its door is at its front end.
func _bed(u0: float, u1: float, z0: float, z1: float, side: float) -> void:
	var piece := "bed" if u1 - u0 > 2.5 else "bed_single"
	var b := _size(piece)
	var far := u0 if side < 0.0 else u1
	_put(piece, far - side * (b.x * 0.5 + 0.03), z1 + b.z * 0.5 + 0.02, "f")
	_put("nightstand", far - side * (b.x + 0.32), z1 + 0.24, "f")
	if z0 - z1 > b.z + 0.7 and u1 - u0 > 2.4:
		_put("rug_bed", far - side * 1.2, z1 + b.z + 0.05, "f")
	# Along the front wall, away from the door.
	var list: Array = [_pick(["dresser", "wardrobe"])]
	if u1 - u0 > 3.9:
		list.append(_pick(["bookcase_low", "chair", "stereo", "plant", "coats", "magazines"]))
	var from := u0 + 0.03 if side < 0.0 else u0 + 1.0
	var to := u1 - 1.0 if side < 0.0 else u1 - 0.03
	if side > 0.0:
		var long := 0.0
		for p: String in list:
			long += _size(p).x + 0.06
		from = maxf(from, to - long)
	if z0 - z1 - b.z > 0.62 + 0.75:
		_line(list, from, to, z0, "b")
	if _r.randf() < 0.6:
		_lamps(u0, u1, z0, z1, 1)


## Tiles as high as a hand reaches, all the way round. door: where in the wall to the hall it is, NAN = at the front end.
func _bath(u0: float, u1: float, z0: float, z1: float, side: float, door: float = NAN) -> void:
	var far := u0 if side < 0.0 else u1
	var near := u1 if side < 0.0 else u0
	if is_nan(door):
		door = z0 - 0.72
	var dice := absi(hash([_r.seed, snappedf(u0, 0.1), snappedf(z0, 0.1), "bath"]))      # its own: the furniture stays where it is
	var style := Walls.pick("bath", dice)
	_tile_floor(u0, u1, z0, z1, BATH_FLOORS[(dice >> 4) % BATH_FLOORS.size()])
	_box("inner", Vector3(0.02, TILED, z0 - z1), Vector3(far - side * 0.01, TILED * 0.5, (z0 + z1) * 0.5), TILE, style)
	for z: float in [z1 + 0.01, z0 - 0.01]:
		_box("inner", Vector3(u1 - u0, TILED, 0.02), Vector3((u0 + u1) * 0.5, TILED * 0.5, z), TILE, style)
	var best: Array = [0.0, 0.0]       # the longer piece of wall beside the door
	for r: Array in [[z0, door + LEAF * 0.5 + 0.06], [door - LEAF * 0.5 - 0.06, z1]]:
		var long: float = float(r[0]) - float(r[1])
		if long < 0.06:
			continue
		_box("inner", Vector3(0.02, TILED, long), Vector3(near + side * 0.01, TILED * 0.5, (float(r[0]) + float(r[1])) * 0.5), TILE, style)
		if long > float(best[0]) - float(best[1]):
			best = r
	# What src/interiors/decor.gd hangs up in here, and where: [middle, half as long as it is, turn], not over the tub.
	var dry := z1 + 0.85
	var wet := {"at": [minf(u0 * _m, u1 * _m), maxf(u0 * _m, u1 * _m), z0, z1], "faces": [
		[Vector3((far - side * 0.02) * _m, 0, (z0 + dry) * 0.5), (z0 - dry) * 0.5, atan2(-side * _m, 0.0)],
		[Vector3((u0 + u1) * 0.5 * _m, 0, z0 - 0.02), (u1 - u0) * 0.5, PI],
		[Vector3((near + side * 0.02) * _m, 0, (float(best[0]) + float(best[1])) * 0.5), (float(best[0]) - float(best[1])) * 0.5, atan2(side * _m, 0.0)]]}
	(_out.get_or_add("wet", []) as Array).append(wet)
	_put("bath", far - side * 0.86, z1 + 0.4, "f")
	_put("shower_rail", far - side * 0.86, z1 + 0.4, "f")
	_put("bath_mat", far - side * (0.7 + 0.03 * ((dice >> 7) % 8)), z1 + 1.09, "f")
	_put("toilet", far - side * 0.26, z0 - 0.36, "b")
	if u1 - u0 > 2.3:
		_put("basin", far - side * 0.85, z0 - 0.23, "b")
	_lamps(u0, u1, z0, z1, 1)


## A thin floor of its own over that of the house. of: [one of FLOORS, color].
func _tile_floor(u0: float, u1: float, z0: float, z1: float, of: Array) -> void:
	_box("inner", Vector3(u1 - u0, 0.006, z0 - z1), Vector3((u0 + u1) * 0.5, 0.003, (z0 + z1) * 0.5), of[1], 4.0 + FLOORS.find(of[0]))


func _kitchen(u0: float, u1: float, z0: float, z1: float, side: float) -> void:
	var far := u0 if side < 0.0 else u1
	_tile_floor(u0, u1, z0, z1, KITCHEN_FLOORS[absi(hash([_r.seed, snappedf(z0, 0.1), "kitchen"])) % KITCHEN_FLOORS.size()])
	_line(["kitchen", "fridge"] if z0 - z1 >= 3.2 else ["kitchen"], z1 + 0.03, z0, far, "r" if side < 0.0 else "l")
	if z0 - z1 < 3.2 and u1 - u0 > 2.6:
		_put("fridge", far - side * 1.05, z1 + 0.37, "f")
	if u1 - u0 > 3.3 and z0 - z1 > 3.4:
		var at := far - side * (0.65 + 1.0 + 0.4)
		_put("table_small", at, z1 + 1.1, "f")
		_put("chair", at, z1 + 0.45, "f")
	_lamps(u0, u1, z0, z1, 1)
