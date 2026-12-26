extends RefCounted
## What sticks to buildings after a few wet decades: downpipes, meters, window coolers, ducts, flower boxes, posters, tags, cables
## and washing across the alleys, litter and weeds along the walls. All of it is drawn only, nothing here stops anyone.
## The words come from data/scenes.json.

const Merge := preload("res://src/bake/cell_merge.gd")
const Rng := preload("res://src/core/rng.gd")
const Signs := preload("res://src/bake/sign_kit.gd")
const Scenes := preload("res://src/bake/scenes.gd")
const C := Merge.Class
const PIPE := Color(0.10, 0.105, 0.10)
const STEEL := Color(0.24, 0.25, 0.25)
const PAPER := [Color(0.72, 0.69, 0.58), Color(0.75, 0.52, 0.10), Color(0.62, 0.20, 0.16), Color(0.22, 0.42, 0.52), Color(0.66, 0.66, 0.64), Color(0.30, 0.52, 0.30), Color(0.72, 0.40, 0.48)]
const SPRAY := [Color(0.72, 0.72, 0.70), Color(0.02, 0.02, 0.025), Color(0.55, 0.05, 0.05), Color(0.05, 0.22, 0.50), Color(0.55, 0.42, 0.03), Color(0.10, 0.42, 0.20), Color(0.45, 0.10, 0.42), Color(0.02, 0.38, 0.42)]
const HANDS := ["bungee", "bowlby", "righteous", "oleo", "ops"]
const WASHING := [Color(0.60, 0.60, 0.58), Color(0.12, 0.18, 0.34), Color(0.45, 0.09, 0.09), Color(0.06, 0.06, 0.07), Color(0.50, 0.42, 0.16), Color(0.22, 0.36, 0.28)]
const LITTER := [Color(0.55, 0.54, 0.48), Color(0.50, 0.14, 0.10), Color(0.32, 0.25, 0.14), Color(0.62, 0.62, 0.60), Color(0.12, 0.26, 0.36), Color(0.22, 0.15, 0.05), Color(0.30, 0.19, 0.04)]
const GREEN := [Color(0.05, 0.11, 0.025), Color(0.09, 0.14, 0.03), Color(0.14, 0.13, 0.04)]
const FLOWERS := [Color(0.62, 0.08, 0.10), Color(0.66, 0.45, 0.05), Color(0.45, 0.14, 0.45), Color(0.70, 0.66, 0.60)]
const ACROSS := 15.0               # m between two backs that share cables

var b: RefCounted                  # src/bake/buildings.gd
var scenes: Scenes
var m: Merge
var n: Vector3
var right: Vector3
var turn: Basis
var _shapes: Dictionary = {}       # name -> what a cell needs to draw many of them (Merge.copy)
var _walls: Dictionary = {}        # 20 m square -> tags and posters already there
var _backs: Dictionary = {}        # 16 m square -> [[middle of the back wall, half, low, high, n, use], ...]


func _init(buildings: RefCounted, placed: Scenes) -> void:
	b = buildings
	scenes = placed


func _face(at: Vector3, facing: Vector3) -> Vector3:
	b._at(at)
	m = b._m
	n = facing
	right = Vector3.UP.cross(n)
	turn = Basis(right, Vector3.UP, n)
	return at - (b._o as Vector3)


func _box(size: Vector3, at: Vector3, c: Color, cls: int = C.PROPS) -> void:
	m.box(&"glow", cls, size, Transform3D(turn, at), c)


## One more of something that looks the same everywhere: `make` builds it once, round zero, its front to +z.
func _again(key: StringName, at: Vector3, make: Callable) -> void:
	if not _shapes.has(key):
		var real := m
		var was := turn
		m = Merge.new()
		turn = Basis.IDENTITY
		var parts: Array = []
		make.call()
		for part: Dictionary in m.commit():
			parts.append_array(part.surfaces)
		m = real
		turn = was
		_shapes[key] = parts
	m.copy(key, C.PROPS, _shapes[key], Transform3D(turn, at))


func run(lots: Array) -> void:
	for lot: Dictionary in lots:
		var r := RandomNumberGenerator.new()
		r.seed = Rng.mix(int(lot.p.seed), "grime")
		_lot(lot, r)
	var r2 := RandomNumberGenerator.new()
	r2.seed = 4117
	for k: Vector2i in _backs:
		for a: Array in _backs[k]:
			_across(a, k, r2)


func _lot(lot: Dictionary, r: RandomNumberGenerator) -> void:
	var out: Vector3 = lot.n
	var front: Vector3 = lot.front
	var w := float(lot.w)
	var deep := float(lot.deep)
	var h := float(lot.h)
	var house: bool = lot.house
	var side := Vector3.UP.cross(out)
	var back := front - out * deep
	var low := scenes.ground(back.x - out.x * 0.5, back.z - out.z * 0.5)
	_windows(lot, front, out, true, r)
	_windows(lot, back, -out, false, r)
	_ground_line(front, out, w, r, 1.0)
	if not is_nan(low):
		_ground_line(Vector3(back.x, low, back.z), -out, w, r, 2.0)
		_rear(lot, Vector3(back.x, low, back.z), -out, h + front.y - low, house, r)
		if not house and float(lot.yard) < 8.0:
			var k := Vector2i(floori(back.x / 16.0), floori(back.z / 16.0))
			if not _backs.has(k):
				_backs[k] = []
			(_backs[k] as Array).append([back, w, low, front.y + h, -out, lot.p.use])
	for e in 2:                        # the open sides: blank brick for whoever has paint
		if not lot.seen[e]:
			continue
		var d := side * (1.0 if (side.z > 0.0) == (e == 1) else -1.0)
		var at := front - out * deep * 0.5 + d * w
		var y := scenes.ground(at.x + d.x * 0.5, at.z + d.z * 0.5)
		if is_nan(y) or house:
			continue
		_pipe(Vector3(front.x, y, front.z) + d * w - out * 0.5, d, front.y + h - y, r)
		_paint_on(Vector3(at.x, y, at.z), d, deep * 0.5, r, 0.4, _between(lot, deep * 0.5, y))
	if lot.ground in ["shop", "dock"] and r.randf() < 0.45:      # flyers on the pier beside the window
		var at := _face(front + side * (w - 0.21) * (1.0 if r.randf() < 0.5 else -1.0), out)
		for k in r.randi_range(1, 4):
			var kind := r.randi() % 3
			_again(StringName("flyer_%d" % kind), at + n * (0.012 + k * 0.004) + Vector3.UP * (1.0 + k * 0.27) + right * r.randf_range(-0.05, 0.05), func() -> void: _flyer(kind))


func _flyer(kind: int) -> void:
	var size: Vector3 = [Vector3(0.21, 0.29, 0.004), Vector3(0.25, 0.34, 0.004), Vector3(0.26, 0.2, 0.004)][kind]
	var c: Color = PAPER[[0, 1, 6][kind]]
	_box(size, Vector3.ZERO, c)
	_box(Vector3(size.x * 0.75, 0.05, 0.004), Vector3(0, size.y * 0.28, 0.003), c * 0.15)
	for line in 3:
		_box(Vector3(size.x * (0.75 - 0.13 * ((line + kind) % 3)), 0.012, 0.004), Vector3(0, size.y * (0.02 - line * 0.13), 0.003), c * 0.25)


## A downpipe with its collars and a kick at the foot.
func _pipe(foot: Vector3, facing: Vector3, tall: float, _r: RandomNumberGenerator) -> void:
	var at := _face(foot, facing)
	_box(Vector3(0.1, tall - 0.3, 0.09), at + n * 0.09 + Vector3.UP * (tall * 0.5 + 0.12), PIPE, C.BUILDINGS)
	_box(Vector3(0.1, 0.09, 0.24), at + n * 0.17 + Vector3.UP * 0.25, PIPE)
	_box(Vector3(0.24, 0.2, 0.18), at + n * 0.1 + Vector3.UP * (tall - 0.15), PIPE)
	var y := 1.6
	while y < tall - 1.0:
		_box(Vector3(0.18, 0.05, 0.13), at + n * 0.08 + Vector3.UP * y, PIPE * 1.6)
		y += 5.6


func _rear(lot: Dictionary, base: Vector3, facing: Vector3, tall: float, house: bool, r: RandomNumberGenerator) -> void:
	var w := float(lot.w)
	var side := Vector3.UP.cross(facing)
	_pipe(base + side * (w - 0.3), facing, tall, r)
	# meters, a riser and a cable box
	for tries in 3:
		var foot := base + side * r.randf_range(-w + 1.0, w - 1.6)
		if not scenes._free(foot.x, foot.z, 0.5):
			continue
		var at := _face(foot, facing)
		var many := 1 if house else r.randi_range(1, 4)
		for k in many:
			var x := at + right * k * 0.42
			_again(&"gas_meter", x, func() -> void:
				_box(Vector3(0.26, 0.3, 0.2), Vector3(0, 0.95, 0.16), STEEL * 1.3)
				_box(Vector3(0.12, 0.1, 0.02), Vector3(0, 0.99, 0.27), Color(0.5, 0.5, 0.45))
				_box(Vector3(0.05, 0.8, 0.05), Vector3(0, 0.4, 0.14), STEEL))
		_box(Vector3(many * 0.42 + 0.1, 0.05, 0.05), at + right * (many - 1) * 0.21 + n * 0.14 + Vector3.UP * 1.2, STEEL)
		_box(Vector3(0.055, minf(tall - 0.4, 9.0), 0.055), at - right * 0.35 + n * 0.05 + Vector3.UP * minf(tall - 0.4, 9.0) * 0.5, STEEL * 0.8)
		_box(Vector3(0.34, 0.46, 0.14), at - right * 0.35 + n * 0.08 + Vector3.UP * 1.55, STEEL * 0.9)
		break
	if lot.p.use in ["cafe", "bar", "hotel"] and tall < 32.0:      # the kitchen's duct, all the way up
		var x := (w - 1.3) * (-1.0 if r.randf() < 0.8 else 0.4)
		var at := _face(base + side * x, facing)
		_box(Vector3(0.55, tall - 2.4, 0.5), at + n * 0.28 + Vector3.UP * (2.7 + (tall - 2.4) * 0.5), STEEL * 1.4, C.BUILDINGS)
		_box(Vector3(0.8, 0.8, 0.7), at + n * 0.36 + Vector3.UP * 2.8, STEEL * 1.1)
		var y := 4.0
		while y < tall:
			_box(Vector3(0.62, 0.06, 0.57), at + n * 0.28 + Vector3.UP * y, STEEL)
			y += 2.0
	if not house:
		_paint_on(base, facing, w, r, 0.55, _between(lot, w, base.y))


## Where there is wall at arm's reach on a side that stands on `y`: [how many windows in a row, m of wall between two of them].
## [0, ...]: blank, the windows begin higher up.
func _between(lot: Dictionary, w: float, y: float) -> Array:
	var l: Array = b._layouts[b._styles[lot.p.style].windows]
	var sill := float((lot.front as Vector3).y) + float(lot.gh) - y + float(lot.fh) * 0.5 - float(l[3])
	if sill > 2.6:
		return [0, 0.0]
	var count := maxi(roundi(w * 2.0 / float(l[0])), 1)
	return [count, w * 2.0 / count - float(l[2]) * 2.0 - 0.45]


## Tags and posters at arm's reach on a blank wall, or between its windows.
func _paint_on(base: Vector3, facing: Vector3, w: float, r: RandomNumberGenerator, chance: float, between: Array) -> void:
	var room := 2.6
	if int(between[0]) > 0:
		room = minf(float(between[1]), room)
		if room < 0.7 or int(between[0]) < 2:
			return
	var side := Vector3.UP.cross(facing)
	for k in maxi(int(w * 2.0 / 8.0), 1):
		if r.randf() > chance:
			continue
		var spot := base + side * r.randf_range(-w + 1.4, w - 1.4) if w > 1.6 else base
		if int(between[0]) > 0:
			spot = base + side * (float(r.randi_range(1, int(between[0]) - 1)) / int(between[0]) * 2.0 - 1.0) * w
		var sq := Vector2i(floori(spot.x / 20.0), floori(spot.z / 20.0))
		if not scenes._free(spot.x, spot.z, 0.2) or int(_walls.get(sq, 0)) >= 5:
			continue
		_walls[sq] = int(_walls.get(sq, 0)) + 1
		scenes._take(spot.x, spot.z, 0.9)
		var at := _face(spot, facing)
		if r.randf() < 0.55:
			_tag(at, r, room)
		else:
			_posters(at, r, room)


func _tag(at: Vector3, r: RandomNumberGenerator, room: float) -> void:
	var words: Array = Scenes.table().tags
	var kit := Signs.new(m, n)
	var big := r.randf() < 0.4
	var text: String = words[r.randi() % words.size()]
	var hand: String = ("bungee" if r.randf() < 0.5 else "bowlby") if big else HANDS[r.randi() % HANDS.size()]
	var s := {"face": hand, "slant": r.randf_range(-0.1, 0.35), "track": -0.02}
	var size := r.randf_range(0.7, 1.1) if big else r.randf_range(0.28, 0.5)
	var long_ := Signs._long(text, s) * size
	size *= minf(1.0, room / long_)
	var c: Color = SPRAY[r.randi() % SPRAY.size()]
	var mid := at + n * 0.02 + Vector3.UP * (r.randf_range(1.0, 1.6) if big else r.randf_range(1.1, 1.9))
	var t := Signs.letters(text, size, s)
	if big:                            # filled letters with a fat edge
		var edge: Color = SPRAY[(SPRAY.find(c) + r.randi_range(1, 6)) % SPRAY.size()]
		kit.fill(t, mid + n * 0.004 + (right * 0.05 - Vector3.UP * 0.05) * size, edge, 0.0, C.PROPS)
	kit.fill(t, mid + n * 0.008, c, 0.0, C.PROPS)
	for k in r.randi_range(1, 4):      # runs of paint
		var tall := r.randf_range(0.1, 0.45)
		_box(Vector3(0.012, tall, 0.004), mid + right * r.randf_range(-0.4, 0.4) * minf(long_, room) - Vector3.UP * (size * 0.4 + tall * 0.5), c)


func _posters(at: Vector3, r: RandomNumberGenerator, room: float) -> void:
	var all: Array = Scenes.table().posters
	var kit := Signs.new(m, n)
	var kind: Array = all[r.randi() % all.size()]
	var c: Color = PAPER[r.randi() % PAPER.size()]
	var many := mini(r.randi_range(1, 2), int(room / 0.7))
	for k in many:
		if r.randf() < 0.3:            # another one pasted next to it
			kind = all[r.randi() % all.size()]
			c = PAPER[r.randi() % PAPER.size()]
		var mid := at + right * ((k - (many - 1) * 0.5) * 0.72 + r.randf_range(-0.04, 0.04)) + Vector3.UP * (1.55 + r.randf_range(-0.12, 0.12)) + n * 0.012
		var ink := c * 0.12 if c.get_luminance() > 0.2 else Color(0.75, 0.72, 0.62)
		_box(Vector3(0.62, 0.92, 0.006), mid, c)
		_line(kit, String(kind[0]), mid + n * 0.008 + Vector3.UP * 0.31, 0.2, 0.55, "archivo", ink)
		_line(kit, String(kind[1]), mid + n * 0.008 - Vector3.UP * 0.36, 0.1, 0.55, "bebas", ink)
		kit.tubes(Signs.picture(String(kind[2]), 0.38), mid + n * 0.008 - Vector3.UP * 0.04, 0.018, ink, 0.0, C.PROPS)
		if r.randf() < 0.35:           # a corner torn off
			_box(Vector3(0.2, 0.16, 0.004), mid + n * 0.012 + right * 0.22 * (1.0 if r.randf() < 0.5 else -1.0) - Vector3.UP * r.randf_range(-0.38, 0.4), Color(0.42, 0.40, 0.36))


func _line(kit: RefCounted, text: String, at: Vector3, size: float, room: float, face: String, c: Color) -> void:
	var s := {"face": face}
	kit.fill(Signs.letters(text, minf(size, room / Signs._long(text, s)), s), at, c, 0.0, C.PROPS)


## Coolers, flower boxes and dishes at some of the windows, where the facade shader draws them.
func _windows(lot: Dictionary, wall: Vector3, facing: Vector3, street: bool, r: RandomNumberGenerator) -> void:
	var style: Dictionary = b._styles[lot.p.style]
	var l: Array = b._layouts[style.windows]
	if style.windows in ["curtain", "ribbon"] or not lot.p.use in ["apartments", "hotel", "shop", "bar", "cafe", "offices"]:
		return
	var w := float(lot.w)
	var pitch := float(l[0])
	var count := maxi(roundi(w * 2.0 / pitch), 1)
	var home: bool = lot.p.use in ["apartments", "hotel"]
	for floor_ in mini(int((float(lot.h) - float(lot.gh)) / float(lot.fh) + 0.1), 9):
		for k in count:
			if r.randf() > (0.2 if home else 0.1):
				continue
			var spot := wall + Vector3.UP.cross(facing) * ((k + 0.5) / count * 2.0 - 1.0) * w + Vector3.UP * (float(lot.gh) + (floor_ + 0.5) * float(lot.fh) - float(l[3]))
			var at := _face(spot, facing)
			var what := r.randf()
			if what < 0.55:
				_again(&"window_cooler", at, func() -> void:
					_box(Vector3(0.62, 0.4, 0.42), Vector3(0, 0.24, 0.2), STEEL * 1.9)
					_box(Vector3(0.54, 0.3, 0.02), Vector3(0, 0.24, 0.415), STEEL * 0.7)
					_box(Vector3(0.05, 0.05, 0.4), Vector3(0, -0.02, 0.2), PIPE))
			elif what < 0.85 and home:
				var small := float(l[2]) < 0.8
				_again(&"flower_box_small" if small else &"flower_box", at, func() -> void: _flowers(0.96 if small else 1.44))
			elif not street:
				var on := at + right * (float(l[2]) + 0.3) + Vector3.UP * 0.7
				_box(Vector3(0.05, 0.05, 0.4), on + n * 0.2, PIPE)
				m.box(&"glow", C.PROPS, Vector3(0.6, 0.5, 0.05), Transform3D(turn * Basis(Vector3.RIGHT, -0.5), on + n * 0.42 + Vector3.UP * 0.12), STEEL * 2.4)


func _flowers(long_: float) -> void:
	_box(Vector3(long_, 0.18, 0.22), Vector3(0, 0.02, 0.13), Color(0.16, 0.07, 0.04))
	for i in int(long_ / 0.16 + 0.01):
		var x := (i + 0.5) * 0.16 - long_ * 0.5
		var tall := 0.1 + 0.14 * absf(sin(i * 2.3))
		_box(Vector3(0.13, tall, 0.15), Vector3(x, 0.1 + tall * 0.5, 0.13), GREEN[i % 2] as Color)
		if i % 2 == 0:
			_box(Vector3(0.08, 0.07, 0.09), Vector3(x, 0.13 + tall, 0.15), FLOWERS[i / 2 % FLOWERS.size()] as Color)


func _weed() -> void:
	var tip: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for i in 6:
		var d := Vector3(cos(i * 1.05), 0, sin(i * 1.05))
		var tall := 0.09 + 0.2 * absf(sin(i * 3.7))
		var out := d * 0.03
		var across := Vector3(-d.z, 0, d.x) * 0.025
		for back: float in [1.0, -1.0]:
			m.tri(&"glow", C.PROPS, [out - across * back, out + d * tall * 0.45 + Vector3.UP * tall, out + across * back] as Array[Vector3], tip, GREEN[i % 3] as Color)


## Litter against the wall and weeds in the crack below it.
func _ground_line(base: Vector3, facing: Vector3, w: float, r: RandomNumberGenerator, dirt: float) -> void:
	var side := Vector3.UP.cross(facing)
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for k in int(w * 0.8 * dirt):
		var spot := base + side * r.randf_range(-w, w) + facing * absf(r.randfn(0.0, 0.8 * dirt))
		var y := scenes.ground(spot.x, spot.z)
		if is_nan(y):
			continue
		spot.y = y + 0.012
		var at := _face(spot, facing)
		var a := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * r.randf_range(0.04, 0.14)
		var c := Vector3(-a.z, 0, a.x) * r.randf_range(0.5, 1.0)
		var up := Vector3.UP * r.randf_range(0.0, 0.03)
		var p: Array[Vector3] = [at - a - c, at + a - c + up, at + a + c, at - a + c + up]
		if (p[2] - p[0]).cross(p[1] - p[0]).y < 0.0:
			p.reverse()
		m.quad(&"glow", C.PROPS, p, none, LITTER[r.randi() % LITTER.size()] as Color)
	for k in int(w * 0.5 * dirt):
		var spot := base + side * r.randf_range(-w, w) + facing * 0.05
		if not scenes._free(spot.x, spot.z, -0.6):
			continue
		var y := scenes.ground(spot.x, spot.z)
		if is_nan(y):
			continue
		spot.y = y
		var at := _face(spot, facing)
		turn = turn.rotated(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.6, 1.2))
		_again(&"weed", at, _weed)


## Wires, lamps and washing between two backs.
func _across(a: Array, k: Vector2i, r: RandomNumberGenerator) -> void:
	var from: Vector3 = a[0]
	var facing: Vector3 = a[4]
	if facing.x + facing.z < 0.0:      # each pair once
		return
	for i in range(k.x - 1, k.x + 2):
		for j in range(k.y - 1, k.y + 2):
			for o: Array in _backs.get(Vector2i(i, j), []):
				var gap := ((o[0] as Vector3) - from).dot(facing)
				if gap < 2.0 or gap > ACROSS or (o[4] as Vector3).dot(facing) > -0.9:
					continue
				var side := Vector3.UP.cross(facing)
				var off := ((o[0] as Vector3) - from).dot(side)
				var lo := maxf(-float(a[1]), off - float(o[1])) + 0.4
				var hi := minf(float(a[1]), off + float(o[1])) - 0.4
				var roof := minf(float(a[3]), float(o[3])) - 0.5
				var ground := maxf(float(a[2]), float(o[2]))
				if hi - lo < 1.0 or roof < ground + 5.6:
					continue
				var what := r.randf()
				var homes: bool = a[5] == "apartments" or o[5] == "apartments"
				for line in r.randi_range(1, 3):
					var y := minf(ground + r.randf_range(5.4, 9.0), roof)
					var p := from + side * r.randf_range(lo, hi)
					var q := p + facing * gap + side * r.randf_range(-1.5, 1.5)
					p.y = y
					q.y = minf(y + r.randf_range(-0.4, 0.4), roof)
					_wire(p, q, "washing" if homes and what < 0.5 else ("lamps" if what > 0.78 and line == 0 else ""), r)


func _wire(p: Vector3, q: Vector3, hung: String, r: RandomNumberGenerator) -> void:
	var o := (p + q) * 0.5
	var shift := _face(o, Vector3.BACK) - o
	var steps := 8
	var sag := r.randf_range(0.15, 0.5)
	var last := p
	for k in range(1, steps + 1):
		var t := float(k) / steps
		var at := p.lerp(q, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		var d := at - last
		var xf := Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (at + last) * 0.5 + shift)
		turn = xf.basis.scaled_local(Vector3(1, 1, d.length()))
		_again(&"cable", xf.origin, func() -> void: _box(Vector3(0.022, 0.022, 1.0), Vector3.ZERO, Color(0.02, 0.02, 0.022)))
		if hung == "lamps" and k < steps:
			turn = Basis.IDENTITY
			_again(&"cable_lamp", at + shift, func() -> void:
				_box(Vector3(0.05, 0.08, 0.05), Vector3(0, -0.05, 0), Color(0.03, 0.03, 0.03))
				m.box(&"glow", C.PROPS, Vector3(0.09, 0.12, 0.09), Transform3D(Basis.IDENTITY, Vector3(0, -0.14, 0)), Color(1.0, 0.70, 0.36), Vector2(4.0, 0.0)))
		elif hung == "washing" and k > 1 and k < steps and r.randf() < 0.85:
			var c: Color = WASHING[r.randi() % WASHING.size()]
			var wide := minf(r.randf_range(0.4, 0.8), d.length() * 0.9)
			var tall := r.randf_range(0.45, 0.95)
			var hang := xf.origin - Vector3.UP * tall * 0.5
			m.box(&"glow", C.PROPS, Vector3(0.02, tall, wide), Transform3D(Basis.looking_at(Vector3(d.x, 0, d.z).normalized(), Vector3.UP), hang), c)
			if tall < 0.7:             # sleeves
				m.box(&"glow", C.PROPS, Vector3(0.02, 0.18, wide + 0.3), Transform3D(Basis.looking_at(Vector3(d.x, 0, d.z).normalized(), Vector3.UP), hang + Vector3.UP * (tall * 0.5 - 0.1)), c * 0.9)
		last = at
