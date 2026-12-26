extends RefCounted
## Signs of businesses, for any name: how each looks is a row in data/signs.json. Called by src/bake/buildings.gd for every front
## with a brand; the same brand always gets the same style, so a chain can be told from down the street.

const Merge := preload("res://src/bake/cell_merge.gd")
const Rng := preload("res://src/core/rng.gd")
const Trades := preload("res://src/core/trades.gd")
const C := Merge.Class
const TABLE := "res://data/signs.json"
const LETTERS := "res://data/sign_letters.json"
const UPRIGHT := {"face": "archivo"}
const SMALL := {"face": "bebas", "track": 0.05}
const IRON := Color(0.045, 0.048, 0.05)
const OWN := 0.15                  # UV2.y of a baked sign that makes room for a finer one of the same (painted.gdshader)
const MODEL := 0.35                # the same, for a model of assets/signs, which is drawn from further away
const ROUND := 6                   # sides of a glass tube, up close
const STEEL := Color(0.22, 0.23, 0.24)

static var _d: Dictionary = {}
static var _faces: Dictionary = {}
static var _bulb_parts: Dictionary = {}

var m: Merge
var n: Vector3
var right: Vector3
var turn: Basis
var gives_way := 0.0               # OWN, MODEL or 0: what is baked here hides when one gets near
var fine := false                  # everything one sees from the sidewalk: round tubes, bolts, moldings. src/view/brand_signs.gd
var _up_high := false
var _full := 0.0                   # m, the last one over a door


static func table() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _d


## Both files read once, before the first sign: the bake runs on several threads.
static func load_all() -> void:
	table()
	if _faces.is_empty():
		_faces = JSON.parse_string(FileAccess.get_file_as_string(LETTERS))


static func style_of(id: String, b: Dictionary, use: String) -> String:
	var styles: Dictionary = table().styles
	if styles.has(b.get("sign", "")):
		return b.sign
	var sum := 0.0
	for s: String in styles:
		sum += float((styles[s].use as Dictionary).get(use, 0.0))
	if sum <= 0.0:
		return "painted"
	var x := float(Rng.mix(77, id) & 0xffff) / 65536.0 * sum
	for s: String in styles:
		x -= float((styles[s].use as Dictionary).get(use, 0.0))
		if x < 0.0:
			return s
	return "painted"


static func icon_of(b: Dictionary, use: String) -> String:
	if b.has("icon"):
		return b.icon
	var by: Dictionary = table().icon_for
	var says := Trades.words(String(b.text))
	for word: String in by:
		if word != "_use" and says.contains(word):
			return by[word]
	return (by._use as Dictionary).get(use, "")


func _init(merger: Merge, facing: Vector3) -> void:
	m = merger
	n = facing
	right = Vector3.UP.cross(n)
	turn = Basis(right, Vector3.UP, n)


## Everything a business hangs out. at = the middle of its front on the ground, w = half its width, gh = height of the street
## floor, h = of the whole front. Returns where its name can be read, from the middle of the front on the ground, for whoever wants
## to put another one there (src/view/own_signs.gd): {board: m wide, blade: [x, foot, tall, arrow], roof: [foot, wide, size, z],
## out: [x, foot] of whatever sticks out}.
func hang(at: Vector3, w: float, gh: float, h: float, ground: String, id: String, b: Dictionary, use: String, seed_v: int, flat_roof: bool) -> Dictionary:
	var hung := {}
	var from := _sizes()
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(seed_v, id)
	var name_ := style_of(id, b, use)
	var s: Dictionary = table().styles[name_]
	var text := said(String(b.text), s)
	var color := Color(String(b.color)).srgb_to_linear()
	var icon := icon_of(b, use)
	var boards: Array = table().boards
	var board: Array = (boards[(Rng.mix(5, id) & 0xffff) % boards.size()] as Array).map(func(x: String) -> Color: return Color(x).srgb_to_linear())
	var y := gh - 0.72 if ground in ["shop", "lobby"] else minf(gh + 0.55, h - 1.3)
	if ground != "stoop":
		var most := clampf((gh - 3.15) * 0.5, 0.45, 0.85) if ground != "dock" else 0.95
		var room := w * 2.0 - 1.2
		var size := clampf(room / maxf(_long(text, s) + 1.3, 1.0), 0.2, most)
		_front(String(s.draw), s, at + Vector3.UP * y, text, size, room, color, board, icon, use, r)
		hung.board = snappedf(_full, 0.01)
	# Something that sticks out over the sidewalk.
	var bright: bool = s.draw in ["script", "marquee", "channel", "box"]
	var side := right * (w - 0.7) * (1.0 if r.randf() < 0.5 else -1.0)
	if h > gh + 2.4 and (bright or r.randf() < 0.6) and use != "offices" and use != "warehouse":
		var tall := clampf(text.length() * 0.5 + 0.7, 1.9, minf(h - gh - 0.6, 7.0))
		hung.out = [snappedf(side.dot(right), 0.01), snappedf(gh + 0.35, 0.01)]
		var kind := r.randi() % 5 if text.length() <= 14 else 3 + r.randi() % 2
		if kind < 3:
			hung.blade = [snappedf(side.dot(right), 0.01), snappedf(gh + 0.35, 0.01), snappedf(tall, 0.01), int(kind == 2)]
		match kind:
			0, 1: _blade(at + side + Vector3.UP * (gh + 0.35), tall, String(b.text), color, icon, String(s.draw) == "box")
			2: _arrow(at + side + Vector3.UP * (gh + 0.35), tall, String(b.text), color, icon, signf(side.dot(right)))
			_: _badge(at + side + Vector3.UP * (gh + 1.15), board, color, icon, bright, r.randf_range(0.42, 0.6))
	elif ground == "shop" and icon != "" and r.randf() < 0.5:
		hung.out = [snappedf(side.dot(right), 0.01), snappedf(minf(gh + 0.1, h - 0.3), 0.01)]
		_badge(at + side + Vector3.UP * minf(gh + 0.1, h - 0.3), board, color, icon, bright, 0.38)
	if gives_way > 0.0:
		_mark(from, at)
	if fine:                           # the letters on the roof stay as they are
		return hung
	# And on the roof, to be seen from the highway.
	_up_high = true
	if flat_roof and (use in ["hotel", "warehouse"] and r.randf() < 0.45 or use in ["shop", "bar", "cafe"] and h < 8.0 and r.randf() < 0.16):
		var size := clampf((w * 2.0 - 1.0) / maxf(_long(text, s), 1.0), 0.5, 1.7)
		_on_roof(at + Vector3.UP * (h + 0.9) - n * 0.9, text, s, size, color, use != "warehouse")
		hung.roof = [snappedf(h + 0.9, 0.01), snappedf(_long(text, s) * size, 0.01), snappedf(size, 0.01), -0.9]
	return hung


func _sizes() -> Dictionary:
	var out := {}
	for cls: int in [C.PROPS, C.BUILDINGS]:
		for mat: StringName in [&"paint", &"glow"]:
			out[[mat, cls]] = (m.slot(mat, cls).v as PackedVector3Array).size()
	return out


## What was added since then learns where the middle of its sign is (UV: m from each corner to there), to hide all at once.
func _mark(from: Dictionary, at: Vector3) -> void:
	for key: Array in from:
		var s := m.slot(key[0], key[1])
		var v: PackedVector3Array = s.v
		var u: PackedVector2Array = s.u
		var w: PackedVector2Array = s.w
		for i in range(int(from[key]), v.size()):
			u[i] = Vector2(at.x - v[i].x, at.z - v[i].z)
			w[i].y = gives_way
		s.u = u
		s.w = w


# --------------------------------------------------------------------------------------------------------- over the door
func _front(draw: String, s: Dictionary, at: Vector3, text: String, size: float, room: float, color: Color, board: Array, icon: String, use: String, r: RandomNumberGenerator) -> void:
	var name_ := letters(text, size, s)
	var wide := _long(text, s) * size
	var stroke := 0.06 * size
	var pic := size * 1.25 if icon != "" and wide + size * 2.6 < room else 0.0      # room for a picture in front of the name
	var full := wide + size * 1.1 + (pic + size * 0.4 if pic > 0.0 else 0.0)
	_full = full
	var mid := at + right * (full * 0.5 - size * 0.55 - wide * 0.5)      # of the name
	var pic_at := at - right * (full * 0.5 - size * 0.55 - pic * 0.5)
	match draw:
		"channel":
			_box(Vector3(full, size * 0.16, 0.1), at + n * 0.18, STEEL, C.BUILDINGS)
			_solid(name_, mid + n * 0.24, 0.13, color, 1.7)
			if fine:
				_rim(name_, mid + n * 0.372, 0.011 + size * 0.008, color.lerp(Color(0.02, 0.02, 0.02), 0.8))
				_raceway(at, full, size)
			if pic > 0.0:
				_solid_lines(picture(icon, pic), pic_at + n * 0.24, stroke, 0.13, color.lerp(Color.WHITE, 0.5), 1.7)
		"halo":
			outline(name_, mid + n * 0.17, 0.09 * size, color.lerp(Color(1.0, 0.9, 0.75), 0.6) * 0.8, 0.9)
			_solid(name_, mid + n * 0.24, 0.05, STEEL * 1.3, 0.0)
			if fine:
				_rim(name_, mid + n * 0.29, 0.006, STEEL * 2.4)
				_pins(name_, mid + n * 0.12, 0.12, 0.011)
		"stencil":
			fill(name_, mid + n * 0.28, color.lerp(Color(0.6, 0.58, 0.5), 0.3) * 0.8, 0.0)
			if fine:                       # somebody made a frame of planks for it once
				var o := Vector2(full * 0.5 + 0.05, size * 0.95)
				for e: float in [-1.0, 1.0]:
					_box(Vector3(o.x * 2.0 + 0.1, 0.07, 0.05), at + n * 0.27 + Vector3.UP * e * o.y, STEEL * 0.55)
					_box(Vector3(0.07, o.y * 2.0, 0.05), at + n * 0.27 + right * e * o.x, STEEL * 0.55)
					for q: float in [-1.0, 1.0]:
						_bolt(at + n * 0.3 + right * e * o.x + Vector3.UP * q * o.y, 0.016)
				for e: float in [-0.3, 0.3]:
					_gooseneck(at + right * e * full + n * 0.25 + Vector3.UP * o.y, 0.6)
			if pic > 0.0:
				tubes(picture(icon, pic), pic_at + n * 0.28, stroke, color * 0.7, 0.0)
		"script":
			_box(Vector3(full, size * 1.8, 0.1), at + n * 0.25, IRON * 0.7, C.BUILDINGS)
			_frame(at + n * 0.31, full - 0.1, size * 1.8 - 0.1, 0.025, color.lerp(Color(0.2, 0.7, 1.0), 0.65) if color.r > color.b else Color(1.0, 0.25, 0.3), 2.2)
			if s.get("open", false):
				outline(name_, mid + n * 0.33, 0.022 * size, color, 3.4)
			else:                          # bright inside, its color at the edge
				outline(name_, mid + n * 0.33, 0.018 * size, color, 2.6)
				fill(name_, mid + n * 0.335, color.lerp(Color.WHITE, 0.25), 3.2)
			if fine:
				_screws(at + n * 0.3, full - 0.24, size * 1.8 - 0.24)
				_transformer(at - Vector3.UP * size * 0.9 + right * (full * 0.5 - 0.45), at + n * 0.3 + right * (full * 0.5 - 0.3) - Vector3.UP * size * 0.7)
				_brackets(at + Vector3.UP * size * 0.9, full)
				if not s.get("open", false):
					_pins(name_, mid + n * 0.3, 0.022, 0.008)
			if s.get("line", false):
				tubes(_swash(wide, size), mid + n * 0.33, stroke, color.lerp(Color(1.0, 0.95, 0.85), 0.6), 2.6)
			if pic > 0.0:
				tubes(picture(icon, pic), pic_at + n * 0.33, stroke, Color(1.0, 0.45, 0.2) if color.b > color.r else Color(0.25, 0.8, 1.0), 3.0)
		"painted":
			var high := size * 2.05
			var ground: Color = Color(0.17, 0.095, 0.05) if s.get("wood", false) else board[0]
			if s.get("wood", false):
				for k in 3:
					_box(Vector3(full + (0.12 if k == 1 else 0.0), high / 3.0 - 0.015, 0.09), at + n * 0.25 + Vector3.UP * (k - 1) * high / 3.0, ground * (0.8 + 0.2 * k), C.BUILDINGS)
			else:
				_box(Vector3(full, high, 0.09), at + n * 0.25, ground, C.BUILDINGS)
				_glow(Vector3(full - 0.06, high - 0.06, 0.01), at + n * 0.297, ground, 0.6)
				_frame(at + n * 0.31, full - 0.16, high - 0.14, 0.022, board[2], 0.4)
			var up := Vector3.UP * size * (0.18 if not s.get("wood", false) else 0.0)
			var shade := float(s.get("shadow", 0.0)) * size / 0.6
			fill(name_, mid + n * 0.31 + up + (right - Vector3.UP) * shade, ground * 0.25, 0.0)
			fill(name_, mid + n * 0.32 + up, board[1] if not s.get("wood", false) else Color(0.75, 0.62, 0.36), 0.9)
			if not s.get("wood", false):
				var tags: Array = (table().taglines as Dictionary).get(use, [])
				var small := size * 0.3
				var tag: String = tags[r.randi() % tags.size()] if not tags.is_empty() else ""
				var trade := Trades.untold(text)
				if trade != "":
					tag = trade
				if gives_way > 0.0:        # too small to read from there
					tag = ""
				if tag != "":
					var x := _gap(name_, _long(tag, SMALL) * small * 0.5, size * (-0.86 + small / size * 0.5 + 0.06), wide * 0.5)
					if not is_nan(x):
						fill(letters(tag, small, SMALL), mid + right * x + n * 0.32 - Vector3.UP * size * 0.68, board[2], 0.5)
			if pic > 0.0:
				tubes(picture(icon, pic), pic_at + n * 0.32, stroke * 0.8, board[2], 0.55)
			if fine:
				_relief(name_, mid + n * 0.32 + up, 0.016, board[1] if not s.get("wood", false) else Color(0.75, 0.62, 0.36))
				_screws(at + n * 0.3, full - 0.2 if s.get("wood", false) else full - 0.28, high - 0.26)
				_brackets(at - Vector3.UP * (high * 0.5 + 0.02), full)
				if not s.get("wood", false):
					_corners(at + n * 0.312, full - 0.2, high - 0.18, size * 0.16, board[2])
				else:
					_grain(at + n * 0.296, full, high, ground, r)
			for k in maxi(int(full / 2.2), 2):      # goosenecks
				var x := (k + 0.5) / maxi(int(full / 2.2), 2) * full - full * 0.5
				if fine:
					_gooseneck(at + right * x + n * 0.24 + Vector3.UP * high * 0.5, 0.52)
					continue
				_box(Vector3(0.03, 0.03, 0.55), at + right * x + n * 0.5 + Vector3.UP * (high * 0.5 + 0.22), IRON)
				_box(Vector3(0.2, 0.1, 0.2), at + right * x + n * 0.76 + Vector3.UP * (high * 0.5 + 0.17), IRON * 1.5)
				_glow(Vector3(0.13, 0.03, 0.13), at + right * x + n * 0.76 + Vector3.UP * (high * 0.5 + 0.11), Color(1.0, 0.82, 0.55), 4.0)
		"box":
			var high := size * 1.7
			_box(Vector3(full + 0.12, high + 0.12, 0.24), at + n * 0.24, STEEL, C.BUILDINGS)
			var pale := Color(0.86, 0.84, 0.76)
			var inked: bool = r.randf() < 0.5      # colored letters on white, or the other way round
			var ink := Color(color.r * 0.5, color.g * 0.35, color.b * 0.4)
			if ink.get_luminance() > 0.3:
				ink = ink * 0.45
			_glow(Vector3(full, high, 0.02), at + n * 0.37, pale if inked else ink, 1.0, C.BUILDINGS)
			fill(name_, mid + n * 0.39, ink if inked else pale, 0.35 if inked else 1.5)
			for k: float in [-1.0, 1.0]:
				_glow(Vector3(full, high * 0.07, 0.01), at + n * 0.385 + Vector3.UP * k * high * 0.4, ink if inked else color, 0.8)
			if fine:
				_cabinet(at, full, high)
				_relief(name_, mid + n * 0.39, 0.008, ink if inked else pale, 0.35 if inked else 1.5)
			if pic > 0.0:
				_disc(pic_at + n * 0.384, pic * 0.62, ink if inked else pale, 0.8)
				tubes(picture(icon, pic * 0.8), pic_at + n * 0.392, stroke * 0.7, pale if inked else ink, 1.2)
		"marquee":
			var high := size * 2.0
			_box(Vector3(full + 0.2, high + 0.1, 0.26), at + n * 0.25, board[0], C.BUILDINGS)
			fill(name_, mid + n * 0.40, color, 2.6)
			fill(name_, mid + n * 0.39 + (right - Vector3.UP) * stroke * 0.7, Color(0.02, 0.02, 0.02), 0.0)
			if pic > 0.0:
				tubes(picture(icon, pic), pic_at + n * 0.40, stroke * 0.8, board[2], 2.0)
			_bulbs(at + n * 0.40, full + 0.06, high - 0.04)
			if fine:
				_rim(name_, mid + n * 0.402, 0.008 + size * 0.008, color.lerp(Color.WHITE, 0.45), 2.0)
				for e: float in [0.10, 0.16]:
					_frame(at + n * 0.385, full + 0.06 - e * 2.0, high - 0.04 - e * 2.0, 0.012, board[2], 0.5)
				_cabinet(at, full + 0.1, high - 0.02)
		"arch":
			_arch(at, text, size, s, minf(wide + size * 1.6, room), color, board, icon)


## Letters round the top of a curve, on a board that follows them.
func _arch(at: Vector3, text: String, size: float, s: Dictionary, wide: float, color: Color, board: Array, icon: String) -> void:
	var round_ := wide * 1.05          # radius
	var open := wide / round_
	var c := at - Vector3.UP * (round_ - size * 0.25)
	var steps := 14
	for layer: Array in [[0.95, 0.25, board[0], 0.3], [0.80, 0.285, board[2], 0.6], [0.74, 0.29, board[0], 0.35]]:
		var half := size * float(layer[0])
		for k in steps:
			var a0 := (float(k) / steps - 0.5) * open * (1.0 + float(layer[0]) * 0.04)
			var a1 := (float(k + 1) / steps - 0.5) * open * (1.0 + float(layer[0]) * 0.04)
			_quad([_on(a0, round_ - half), _on(a0, round_ + half), _on(a1, round_ + half), _on(a1, round_ - half)], c + n * float(layer[1]), layer[2], float(layer[3]), C.BUILDINGS)
			if float(layer[1]) < 0.26:       # its thickness, above and below
				for e: float in [round_ + half, round_ - half]:
					var p := c + _at2(_on(a0, e))
					var q := c + _at2(_on(a1, e))
					var o: Array[Vector3] = [p, p + n * 0.25, q + n * 0.25, q]
					if e > round_:
						o.reverse()
					_flat(o, board[0] * 0.5, 0.0, C.PROPS)
	var bent := letters(text, size, s)
	var v: PackedVector2Array = bent.v
	for k in v.size():                 # upright lines point at the middle of the circle
		v[k] = _on(v[k].x / round_, round_ + v[k].y)
	bent.v = v
	fill(bent, c + n * 0.30, board[1], 1.1)
	if fine:
		_relief(bent, c + n * 0.30, 0.02, board[1], 1.1)
		for e: float in [-0.87, 0.87]:
			var line := PackedVector2Array()
			for k in 25:
				line.append(_on((k / 24.0 - 0.5) * open * 1.02, round_ + size * e))
			tubes([line], c + n * 0.30, 0.02, board[2], 0.6)
		for k in 7:
			_bolt(c + n * 0.255 + _at2(_on((k / 6.0 - 0.5) * open * 1.0, round_ + size * 0.905)), 0.013)
	if icon != "":
		_disc(at + n * 0.27 - Vector3.UP * size * 1.35, size * 0.8, board[0], 0.3)
		_disc(at + n * 0.275 - Vector3.UP * size * 1.35, size * 0.72, board[2], 0.4)
		tubes(picture(icon, size), at + n * 0.29 - Vector3.UP * size * 1.35, size * 0.05, board[0], 0.0)


static func _on(a: float, r: float) -> Vector2:
	return Vector2(sin(a) * r, cos(a) * r)


# ------------------------------------------------------------------------------------------------- over the sidewalk
func _blade(foot: Vector3, tall: float, text: String, color: Color, icon: String, lit: bool) -> void:
	var mid := foot + n * 0.72 + Vector3.UP * tall * 0.5
	for y: float in [0.12, 0.88]:
		_box(Vector3(0.06, 0.06, 0.4), foot + n * 0.15 + Vector3.UP * tall * y, IRON)
		if fine:
			_box(Vector3(0.2, 0.22, 0.02), foot + n * 0.02 + Vector3.UP * tall * y, IRON * 1.4)
			for e: float in [-1.0, 1.0]:
				_bolt(foot + n * 0.03 + Vector3.UP * (tall * y + e * 0.075) + right * 0.06 * e, 0.014)
			_pipe([foot + n * 0.03 + Vector3.UP * (tall * y - 0.3), foot + n * 0.27 + Vector3.UP * (tall * y - 0.03)], 0.014, IRON * 1.4, 0.0)
	_box(Vector3(0.2, tall, 0.9), mid, STEEL if lit else IRON, C.BUILDINGS)
	for k: float in [-1.0, 1.0]:
		var f := SignFace.new(self, right * k)
		var on := mid + right * k * 0.11
		f.kit.fine = fine
		if fine:
			f.kit._screws(on, 0.82, tall - 0.08)
			for y in range(1, int(tall / 1.6) + 1):       # where two sheets of metal meet
				f.kit._box(Vector3(0.88, 0.012, 0.012), on + Vector3.UP * (y * tall / (int(tall / 1.6) + 1) - tall * 0.5), STEEL * 0.5)
		if lit:
			f.kit._glow(Vector3(0.8, tall - 0.1, 0.01), on, Color(0.85, 0.83, 0.75), 1.0, C.BUILDINGS)
		else:
			f.kit._frame(on + right * k * 0.01, 0.8, tall - 0.1, 0.02, color.lerp(Color.WHITE, 0.4), 2.4)
		var ink := Color(color.r * 0.3, color.g * 0.18, color.b * 0.25) if lit else color
		var top := tall * 0.5 - 0.12
		if icon != "" and tall > 2.4:
			f.kit.tubes(picture(icon, 0.5), on + right * k * 0.02 + Vector3.UP * (top - 0.32), 0.022, ink, 0.3 if lit else 3.0)
			top -= 0.68
		var step := (top + tall * 0.5 - 0.1) / text.length()
		var size := minf(step * 0.82, 0.5)
		for i in text.length():
			if text[i] == " ":
				continue
			f.kit.fill(letters(text[i], size, UPRIGHT), on + right * k * 0.02 + Vector3.UP * (top - step * (i + 0.5)), ink, 0.3 if lit else 3.0)
			if fine and not lit:
				f.kit.outline(letters(text[i], size, UPRIGHT), on + right * k * 0.035 + Vector3.UP * (top - step * (i + 0.5)), 0.009, ink.lerp(Color.WHITE, 0.35), 3.0)


## A tall sign that ends in an arrow, with bulbs down its edge.
func _arrow(foot: Vector3, tall: float, text: String, color: Color, icon: String, _to: float) -> void:
	_blade(foot, tall, text, color, icon, false)
	var mid := foot + n * 0.72 + Vector3.UP * tall
	for k: float in [-1.0, 1.0]:
		var f := SignFace.new(self, right * k)
		var on := mid + right * k * 0.115
		var cap: Array[Vector3] = [on - f.kit.right * 0.7, on + Vector3.UP * 0.75, on + f.kit.right * 0.7]
		m.tri(&"glow", C.BUILDINGS, cap, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], color * 0.5, Vector2(0.8, 0.0))
		for i in 5:
			var t := i / 4.0
			for e: float in [-1.0, 1.0]:
				_glow(Vector3(0.05, 0.05, 0.05), on + f.kit.right * e * lerpf(0.62, 0.02, t) + Vector3.UP * (0.05 + 0.6 * t), Color(1.0, 0.85, 0.55), 4.5)


## A round board with a picture, hung from an iron arm.
func _badge(at: Vector3, board: Array, color: Color, icon: String, lit: bool, r: float) -> void:
	if icon == "":
		return
	var mid := at + n * (r + 0.3)
	_box(Vector3(0.04, 0.05, r * 2.0 + 0.35), at + n * (r + 0.17) + Vector3.UP * (r + 0.16), IRON)
	_box(Vector3(0.04, 0.4, 0.05), at + n * 0.04 + Vector3.UP * (r + 0.05), IRON)
	if fine:                               # a scroll under the arm, and a ball at its end
		var curl: Array[Vector3] = []
		for i in 15:
			var a := i * 0.5
			curl.append(at + n * (0.2 + cos(a) * (0.13 - i * 0.0075)) + Vector3.UP * (r + 0.0 + sin(a) * (0.13 - i * 0.0075)))
		_pipe(curl, 0.009, IRON * 1.4, 0.0)
		_ball(at + n * (r * 2.0 + 0.36) + Vector3.UP * (r + 0.16), 0.035, IRON * 1.6, 0.0)
	for e: float in [-0.5, 0.5]:
		_box(Vector3(0.015, 0.17, 0.015), mid + n * e * r + Vector3.UP * (r + 0.05), IRON)
	for k: float in [-1.0, 1.0]:
		var f := SignFace.new(self, right * k)
		f.kit.fine = fine
		if fine:                           # its edge, and an iron ring round it
			var edge := PackedVector2Array()
			for i in 25:
				edge.append(Vector2.from_angle(i * TAU / 24.0) * r)
			f.kit.tubes([edge], mid + right * k * 0.02, 0.022, IRON * 1.6, 0.0)
		f.kit._disc(mid + right * k * 0.035, r, board[2] if not lit else IRON, 0.35 if not lit else 0.0, C.BUILDINGS)
		f.kit._disc(mid + right * k * 0.04, r * 0.88, board[0] if not lit else IRON * 0.6, 0.35 if not lit else 0.0)
		f.kit.tubes(picture(icon, r * 1.15), mid + right * k * 0.05, 0.02 + r * 0.015, board[1] if not lit else color, 0.5 if not lit else 3.0)
		if lit:
			var ring := PackedVector2Array()
			for i in 17:
				ring.append(Vector2.from_angle(i * TAU / 16.0) * r * 0.93)
			f.kit.tubes([ring], mid + right * k * 0.045, 0.018, color.lerp(Color.WHITE, 0.4), 2.4)


func _on_roof(at: Vector3, text: String, s: Dictionary, size: float, color: Color, lit: bool) -> void:
	var wide := _long(text, s) * size
	var y := 0.7
	for z: float in [0.0, -0.9]:
		_box(Vector3(wide + 0.4, 0.09, 0.09), at + n * z + Vector3.UP * (0.1 if z < 0.0 else y), STEEL * 0.6, C.BUILDINGS)
	_box(Vector3(wide + 0.4, 0.06, 0.06), at + Vector3.UP * (y + size + 0.05), STEEL * 0.6, C.BUILDINGS)
	var posts := maxi(int(wide / 2.2), 2)
	for k in posts + 1:
		var x := (float(k) / posts - 0.5) * wide
		_box(Vector3(0.08, y + size + 1.0, 0.08), at + right * x + Vector3.UP * (y + size - 0.9) * 0.5, STEEL * 0.6, C.BUILDINGS)
		var lean := Vector3(0, y + size, 0.9)
		m.box(&"paint", C.PROPS, Vector3(0.05, lean.length(), 0.05), Transform3D(turn * Basis(Vector3.RIGHT, atan2(lean.z, lean.y)), at + right * x - n * 0.45 + Vector3.UP * (y + size) * 0.5), STEEL * 0.6)
	var on := at + Vector3.UP * (y + size * 0.55) + n * 0.12
	_solid(letters(text, size, s), on, 0.1, color if lit else color.lerp(Color(0.6, 0.6, 0.55), 0.4), 2.2 if lit else 0.35)


# ----------------------------------------------------------------------------------------------------------- letters
static func said(text: String, s: Dictionary) -> String:
	if not s.get("lower", false):
		return text
	var out := PackedStringArray()
	for word in text.split(" "):
		out.append(word.left(1) + word.substr(1).to_lower())
	return " ".join(out)


## Width of a text of height 1.
static func _long(text: String, s: Dictionary) -> float:
	var face: Dictionary = _faces[s.face]
	var x := 0.0
	for ch in text:
		x += float((face.get(ch, face[" "]) as Array)[0]) + float(s.get("track", 0.0))
	return x - float(s.get("track", 0.0))


## {v: points round the middle of the text (x to the right, y up), i: triangles, loops: points in each outline}.
static func letters(text: String, size: float, s: Dictionary) -> Dictionary:
	var face: Dictionary = _faces[s.face]
	var v := PackedVector2Array()
	var idx := PackedInt32Array()
	var loops := PackedInt32Array()
	var x := -_long(text, s) * 0.5
	var slant := float(s.get("slant", 0.0))
	for ch in text:
		var g: Array = face.get(ch, face[" "])
		var from := v.size()
		var p: Array = g[1]
		for k in range(0, p.size(), 2):
			var y := float(p[k + 1]) - 0.5
			v.append(Vector2(x + float(p[k]) + y * slant, y) * size)
		for k: float in g[2]:
			idx.append(from + int(k))
		for k: float in g[3]:
			loops.append(int(k))
		x += float(g[0]) + float(s.get("track", 0.0))
	return {"v": v, "i": idx, "loops": loops}


## Where a line of small letters, 2 * half long, fits under a name without running into its g, p and y: m from the middle, the closest
## place to it there is, NAN if there is none. top: how high the small letters reach.
static func _gap(name_: Dictionary, half: float, top: float, most: float) -> float:
	var deep: Array[float] = []
	for p: Vector2 in name_.v:
		if p.y < top:
			deep.append(p.x)
	var x := 0.0
	while x <= maxf(most - half, 0.0):
		for side: float in [1.0, -1.0]:
			if deep.all(func(at: float) -> bool: return absf(at - x * side) > half + 0.04):
				return x * side
		x += 0.08
	return NAN


## A picture size m high and wide, in the same lines.
static func picture(icon: String, size: float) -> Array:
	var out: Array = []
	for l in String((table().icons as Dictionary).get(icon, "")).split("|", false):
		var o := PackedVector2Array()
		for p in l.split(" ", false):
			o.append(Vector2(int(p[0]) - 4.5, 4.5 - int(p[1])) * size / 9.0)
		out.append(rounded(o, 1))
	return out


## Corners cut off, over and over: what a glass tube can be bent into.
static func rounded(p: PackedVector2Array, times: int) -> PackedVector2Array:
	for t in times:
		if p.size() < 3:
			return p
		var loop := p[0].distance_to(p[p.size() - 1]) < 0.0001
		var o := PackedVector2Array()
		if not loop:
			o.append(p[0])
		for k in p.size() - 1:
			if loop or k > 0:
				o.append(p[k].lerp(p[k + 1], 0.25))
			if loop or k < p.size() - 2:
				o.append(p[k].lerp(p[k + 1], 0.75))
		o.append(o[0] if loop else p[p.size() - 1])
		p = o
	return p


static func _swash(wide: float, size: float) -> Array:
	var o := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		o.append(Vector2((t - 0.5) * wide * 0.9, -size * (0.68 - 0.09 * sin(t * PI * 1.5))))
	return [o]


# ---------------------------------------------------------------------------------------------------------- building
func _at2(p: Vector2) -> Vector3:
	return right * p.x + Vector3.UP * p.y


func _box(size: Vector3, at: Vector3, c: Color, cls: int = C.PROPS) -> void:
	m.box(&"paint" if cls == C.PROPS else &"glow", cls, size, Transform3D(turn, at), c)


func _glow(size: Vector3, at: Vector3, c: Color, power: float, cls: int = C.PROPS) -> void:
	m.box(&"glow", cls, size, Transform3D(turn, at), c, Vector2(power, 0.0))


func _flat(p: Array[Vector3], c: Color, power: float, cls: int) -> void:
	m.quad(&"glow", cls, p, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], c, Vector2(power, 0.0))


func _quad(p: Array, at: Vector3, c: Color, power: float, cls: int) -> void:
	var o: Array[Vector3] = []
	for q: Vector2 in p:
		o.append(at + _at2(q))
	_flat(o, c, power, cls)


## Lines with a width, seen from the front.
func tubes(lines: Array, at: Vector3, half: float, c: Color, power: float, cls: int = C.BUILDINGS) -> void:
	if fine:
		for l: PackedVector2Array in lines:
			var p: Array[Vector3] = []
			for q in l:
				p.append(at + _at2(q))
			_pipe(p, half, c, power)
		return
	for l: PackedVector2Array in lines:
		for k in l.size() - 1:
			var d := (l[k + 1] - l[k]).normalized() * half
			var s := Vector2(-d.y, d.x)
			_quad([l[k] - d - s, l[k] - d + s, l[k + 1] + d + s, l[k + 1] + d - s], at, c, power, cls)


func fill(t: Dictionary, at: Vector3, c: Color, power: float, cls: int = C.BUILDINGS) -> void:
	var s := m.slot(&"glow", cls)
	var from := (s.v as PackedVector3Array).size()
	for p: Vector2 in t.v:
		s.v.append(at + _at2(p))
		s.n.append(n)
		s.c.append(c)
		s.u.append(Vector2.ZERO)
		s.w.append(Vector2(power, 0.0))
	for k: int in t.i:
		s.i.append(from + k)


## The edge of the letters as a tube.
func outline(t: Dictionary, at: Vector3, half: float, c: Color, power: float) -> void:
	var from := 0
	for count: int in t.loops:
		var l := (t.v as PackedVector2Array).slice(from, from + count)
		l.append(l[0])
		tubes([l], at, half, c, power)
		from += count


## Letters cut from sheet metal: a face with sides.
func _solid(t: Dictionary, at: Vector3, deep: float, c: Color, power: float) -> void:
	fill(t, at + n * deep, c, power)
	if gives_way > 0.0 and not _up_high:   # from where that is seen, nobody sees its sides
		return
	var dark := Color(c.r * 0.18 + 0.01, c.g * 0.18 + 0.01, c.b * 0.18 + 0.01)
	var v: PackedVector2Array = t.v
	var from := 0
	for count: int in t.loops:
		for k in count:
			var p := at + _at2(v[from + k])
			var q := at + _at2(v[from + (k + 1) % count])
			_flat([p, p + n * deep, q + n * deep, q] as Array[Vector3], dark, 0.0, C.PROPS)
		from += count


## The same for a picture.
func _solid_lines(lines: Array, at: Vector3, half: float, deep: float, c: Color, power: float) -> void:
	tubes(lines, at + n * deep, half, c, power)
	if gives_way > 0.0:
		return
	var dark := Color(c.r * 0.18 + 0.01, c.g * 0.18 + 0.01, c.b * 0.18 + 0.01)
	for l: PackedVector2Array in lines:
		for k in l.size() - 1:
			var d := (l[k + 1] - l[k]).normalized() * half
			var s := Vector2(-d.y, d.x)
			var o := [l[k] - d - s, l[k] - d + s, l[k + 1] + d + s, l[k + 1] + d - s]
			for i in [0, 2]:
				var p := at + _at2(o[i + 1])
				var q := at + _at2(o[(i + 2) % 4])
				_flat([p, q, q + n * deep, p + n * deep] as Array[Vector3], dark, 0.0, C.PROPS)
				p = at + _at2(o[i])
				q = at + _at2(o[i + 1])
				_flat([p, q, q + n * deep, p + n * deep] as Array[Vector3], dark, 0.0, C.PROPS)


func _frame(at: Vector3, wide: float, high: float, half: float, c: Color, power: float) -> void:
	var x := wide * 0.5
	var y := high * 0.5
	tubes([PackedVector2Array([Vector2(-x, -y), Vector2(-x, y), Vector2(x, y), Vector2(x, -y), Vector2(-x, -y)])], at, half, c, power)


func _disc(at: Vector3, r: float, c: Color, power: float, cls: int = C.BUILDINGS) -> void:
	for k in 8:
		var a := k * PI / 8.0
		var b := (k + 1) * PI / 8.0
		_quad([Vector2(-cos(a), -sin(a)) * r, Vector2(-cos(a), sin(a)) * r, Vector2(-cos(b), sin(b)) * r, Vector2(-cos(b), -sin(b)) * r], at, c, power, cls)


func _bulbs(at: Vector3, wide: float, high: float) -> void:
	var nx := maxi(int(wide / 0.24), 2)
	var ny := maxi(int(high / 0.24), 2)
	for k in nx + 1:
		for e: float in [-0.5, 0.5]:
			_bulb(at + right * (float(k) / nx - 0.5) * wide + Vector3.UP * e * high, k % 2 == 0)
	for k in range(1, ny):
		for e: float in [-0.5, 0.5]:
			_bulb(at + right * e * wide + Vector3.UP * (float(k) / ny - 0.5) * high, k % 2 == 0)


## Drawn once and repeated: some signs have a hundred.
func _bulb(at: Vector3, bright: bool) -> void:
	if fine:                           # in its socket
		_ball(at + n * 0.03, 0.03, Color(1.0, 0.82, 0.5), 4.5 if bright else 2.6)
		_box(Vector3(0.045, 0.045, 0.02), at, STEEL * 1.4)
		return
	var key := StringName("%s_%d" % ["bulb" if bright else "bulb_dim", roundi(gives_way * 100.0)])
	if not _bulb_parts.has(key):
		var one := Merge.new()
		one.box(&"glow", C.PROPS, Vector3(0.055, 0.055, 0.05), Transform3D.IDENTITY, Color(1.0, 0.82, 0.5), Vector2(4.5 if bright else 2.6, 0.0))
		var glow := one.slot(&"glow", C.PROPS)
		var u: PackedVector2Array = glow.u
		var w: PackedVector2Array = glow.w
		u.fill(Vector2.ZERO)           # each hides by itself, a few m sooner or later than its sign
		for i in w.size():
			w[i].y = gives_way
		glow.u = u
		glow.w = w
		_bulb_parts[key] = one.commit()[0].surfaces
	m.copy(key, C.PROPS, _bulb_parts[key], Transform3D(turn, at))


# --------------------------------------------------------------------------------------------------- only from up close
## A round rod through these points, most of them in the plane of the sign; one that ends where it began is a ring.
func _pipe(p: Array[Vector3], half: float, c: Color, power: float) -> void:
	var q: Array[Vector3] = []
	for x in p:
		if q.is_empty() or q[-1].distance_squared_to(x) > 0.000001:
			q.append(x)
	if q.size() < 2:
		return
	var ring := q.size() > 3 and q[0].distance_to(q[-1]) < 0.002
	if ring:
		q.pop_back()
	var s := m.slot(&"glow", C.PROPS)
	var from := (s.v as PackedVector3Array).size()
	var many := q.size()
	for k in many:
		var a := q[posmod(k - 1, many)] if ring or k > 0 else q[k]
		var b := q[(k + 1) % many] if ring or k < many - 1 else q[k]
		var d := ((q[k] - a).normalized() + (b - q[k]).normalized()).normalized()
		if d == Vector3.ZERO:
			d = (b - q[k]).normalized() if b != q[k] else right
		var side := d.cross(n if absf(d.dot(n)) < 0.95 else right).normalized()
		var up := side.cross(d)
		var into := (q[k] - a).normalized()
		var wide := half / clampf(sqrt(maxf((1.0 + into.dot((b - q[k]).normalized())) * 0.5, 0.0)), 0.5, 1.0) if a != q[k] and b != q[k] else half
		for i in ROUND:
			var out := side * cos(i * TAU / ROUND) + up * sin(i * TAU / ROUND)
			s.v.append(q[k] + side * cos(i * TAU / ROUND) * wide + up * sin(i * TAU / ROUND) * half)
			s.n.append(out)
			s.c.append(c)
			s.u.append(Vector2.ZERO)
			s.w.append(Vector2(power, 0.0))
	for k in many if ring else many - 1:
		var a := from + k * ROUND
		var b := from + ((k + 1) % many) * ROUND
		for i in ROUND:
			var j := (i + 1) % ROUND
			s.i.append_array([a + i, a + j, b + j, a + i, b + j, b + i])


func _ball(at: Vector3, r: float, c: Color, power: float) -> void:
	var s := m.slot(&"glow", C.PROPS)
	var from := (s.v as PackedVector3Array).size()
	var dirs := [Vector3.UP, right, n, -right, -n, Vector3.DOWN, (right + n).normalized(), (n - right).normalized(), (-right - n).normalized(), (right - n).normalized()]
	for d: Vector3 in dirs:
		s.v.append(at + d * r)
		s.n.append(d)
		s.c.append(c)
		s.u.append(Vector2.ZERO)
		s.w.append(Vector2(power, 0.0))
	var belt := [1, 6, 2, 7, 3, 8, 4, 9]
	for k in 8:
		var a: int = belt[k]
		var b: int = belt[(k + 1) % 8]
		s.i.append_array([from, from + b, from + a, from + 5, from + a, from + b])


## A bolt head, six sided.
func _bolt(at: Vector3, r: float, c: Color = STEEL) -> void:
	for k in 6:
		var a := _at2(Vector2.from_angle(k * TAU / 6.0) * r)
		var b := _at2(Vector2.from_angle((k + 1) * TAU / 6.0) * r)
		_flat([at + n * r * 0.7, at + n * r * 0.7 + b, at + n * r * 0.7 + a, at + n * r * 0.7] as Array[Vector3], c * 1.7, 0.0, C.PROPS)
		_flat([at + a, at + a + n * r * 0.7, at + b + n * r * 0.7, at + b] as Array[Vector3], c, 0.0, C.PROPS)


func _screws(at: Vector3, wide: float, high: float) -> void:
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			_bolt(at + right * x * wide + Vector3.UP * y * high, 0.012)


## The edge round the face of each letter.
func _rim(t: Dictionary, at: Vector3, half: float, c: Color, power: float = 0.0) -> void:
	outline(t, at, half, c, power)


## Letters that stand a little off their board.
func _relief(t: Dictionary, at: Vector3, deep: float, c: Color, power: float = 0.9) -> void:
	fill(t, at + n * deep, c, power, C.PROPS)
	var from := 0
	for count: int in t.loops:
		for k in count:
			var p := at + _at2(t.v[from + k])
			var q := at + _at2(t.v[from + (k + 1) % count])
			_flat([p, p + n * deep, q + n * deep, q] as Array[Vector3], c * 0.45, power * 0.4, C.PROPS)
		from += count


## What holds each letter: two pins from the wall, or the glass posts of a neon tube.
func _pins(t: Dictionary, at: Vector3, long: float, half: float) -> void:
	var from := 0
	for count: int in t.loops:
		if count > 6:
			for k: int in [0, count / 2]:
				var p := at + _at2(t.v[from + k])
				_pipe([p, p + n * long], half, STEEL * 0.8, 0.0)
		from += count


## The box behind loose letters: its caps, screws, and the pipe with the wires that goes into the wall.
func _raceway(at: Vector3, full: float, size: float) -> void:
	for e: float in [-1.0, 1.0]:
		_box(Vector3(0.03, size * 0.16 + 0.03, 0.13), at + n * 0.18 + right * e * full * 0.5, STEEL * 0.7)
	for k in maxi(int(full / 1.1), 2):
		_bolt(at + n * 0.23 + right * ((k + 0.5) / maxi(int(full / 1.1), 2) - 0.5) * full + Vector3.UP * size * 0.05, 0.011)
	var end := at + n * 0.14 - right * full * 0.42
	_pipe([end, end - Vector3.UP * size * 0.32, end - Vector3.UP * size * 0.38 - n * 0.05, end - Vector3.UP * size * 0.38 - n * 0.15], 0.018, STEEL * 0.8, 0.0)


## Iron arms between a board and the wall.
func _brackets(at: Vector3, full: float) -> void:
	for k in maxi(int(full / 1.8), 2):
		var x := right * ((k + 0.5) / maxi(int(full / 1.8), 2) - 0.5) * full
		_box(Vector3(0.05, 0.025, 0.28), at + x + n * 0.14, IRON * 1.5)
		_box(Vector3(0.09, 0.14, 0.015), at + x + n * 0.015, IRON * 1.5)
		_bolt(at + x + n * 0.022 + Vector3.UP * 0.045, 0.012)
		_bolt(at + x + n * 0.022 - Vector3.UP * 0.045, 0.012)


## The box that feeds neon, with a cable to the tubes.
func _transformer(at: Vector3, to: Vector3) -> void:
	var box := at + n * 0.14 - Vector3.UP * 0.12
	_box(Vector3(0.34, 0.16, 0.16), box, IRON * 1.6)
	for k in 4:
		_box(Vector3(0.24, 0.008, 0.006), box + n * 0.082 + Vector3.UP * (0.045 - k * 0.03), IRON * 0.5)
	_pipe([box + right * 0.1 + Vector3.UP * 0.08, box + right * 0.1 + Vector3.UP * 0.14 + n * 0.1, to + n * 0.05 - Vector3.UP * 0.06, to], 0.009, Color(0.012, 0.012, 0.013), 0.0)


## A lamp on a bent pipe, its light on the board.
func _gooseneck(foot: Vector3, out: float) -> void:
	_box(Vector3(0.1, 0.05, 0.1), foot + Vector3.UP * 0.02, IRON * 1.4)
	var arm: Array[Vector3] = []
	for k in 9:
		var a := k / 8.0 * PI * 0.8
		arm.append(foot + Vector3.UP * (0.04 + sin(a) * 0.3) + n * (1.0 - cos(a)) * out * 0.53)
	_pipe(arm, 0.013, IRON * 1.4, 0.0)
	var top := arm[-1]
	var down := (Vector3.DOWN * 0.95 - n * 0.32).normalized()
	var side := right
	var across := down.cross(side).normalized()
	for k in 12:                       # the shade, green outside, white inside
		var a0 := side * cos(k * TAU / 12.0) + across * sin(k * TAU / 12.0)
		var a1 := side * cos((k + 1) * TAU / 12.0) + across * sin((k + 1) * TAU / 12.0)
		var p: Array[Vector3] = [top + a0 * 0.025, top + down * 0.09 + a0 * 0.12, top + down * 0.09 + a1 * 0.12, top + a1 * 0.025]
		_flat(p, Color(0.02, 0.05, 0.035), 0.0, C.PROPS)
		p.reverse()
		_flat(p, Color(0.8, 0.7, 0.5), 0.8, C.PROPS)
	_ball(top + down * 0.065, 0.038, Color(1.0, 0.82, 0.55), 4.0)


## Quarter circles in the corners of a painted board, as sign writers do them.
func _corners(at: Vector3, wide: float, high: float, r: float, c: Color) -> void:
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var arc := PackedVector2Array()
			for k in 7:
				var a := k / 6.0 * PI * 0.5
				arc.append(Vector2(x * (wide * 0.5 - 0.02 - cos(a) * r), y * (high * 0.5 - 0.02 - sin(a) * r)))
			tubes([arc], at, 0.007, c, 0.5)


## Cracks and knots of old planks.
func _grain(at: Vector3, wide: float, high: float, c: Color, r: RandomNumberGenerator) -> void:
	var own := RandomNumberGenerator.new()
	own.seed = r.seed + 7
	for k in int(wide * 9.0):
		var long := own.randf_range(0.15, 0.8)
		var x := own.randf_range(-0.5, 0.5) * (wide - long)
		_flat_strip(at + right * x + Vector3.UP * own.randf_range(-0.47, 0.47) * high, long, own.randf_range(0.002, 0.006), c * own.randf_range(0.35, 1.7))


func _flat_strip(at: Vector3, wide: float, high: float, c: Color) -> void:
	_quad([Vector2(-wide, -high) * 0.5, Vector2(-wide, high) * 0.5, Vector2(wide, high) * 0.5, Vector2(wide, -high) * 0.5], at, c, 0.0, C.PROPS)


## The lit box: a frame round its face, seams, vents below and a switch.
func _cabinet(at: Vector3, full: float, high: float) -> void:
	_frame(at + n * 0.38, full + 0.05, high + 0.05, 0.022, STEEL * 1.5, 0.0)
	for k in range(1, int(full / 2.4) + 1):
		_box(Vector3(0.02, high, 0.012), at + n * 0.377 + right * (k * full / (int(full / 2.4) + 1) - full * 0.5), STEEL * 1.2)
	for k in maxi(int(full / 0.8), 2):
		_bolt(at + n * 0.4 + right * ((k + 0.5) / maxi(int(full / 0.8), 2) - 0.5) * full + Vector3.UP * (high * 0.5 + 0.025), 0.01)
		_box(Vector3(0.3, 0.01, 0.03), at + n * 0.24 + right * ((k + 0.5) / maxi(int(full / 0.8), 2) - 0.5) * full - Vector3.UP * (high * 0.5 + 0.063), IRON * 0.4)
	_box(Vector3(0.06, 0.1, 0.05), at + n * 0.2 + right * (full * 0.5 + 0.08) - Vector3.UP * high * 0.2, STEEL * 0.7)
	_brackets(at + Vector3.UP * (high * 0.5 + 0.07), full)


## The same tools turned to one side of a sign that is seen from both.
class SignFace:
	var kit: RefCounted

	func _init(of: RefCounted, facing: Vector3) -> void:
		kit = of.get_script().new(of.m, facing)
