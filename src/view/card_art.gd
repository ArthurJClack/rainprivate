extends RefCounted
## What a playing card looks like, for the hand on screen (src/ui/cards_hud.gd) and, all 52 on one picture, for those on the
## tables (src/view/cards_view.gd). A card is a number as in src/economy/poker.gd.

const Poker := preload("res://src/economy/poker.gd")
const FONT := preload("res://assets/fonts/BarlowSemiCondensed-SemiBold.ttf")
const PAPER := Color(0.86, 0.84, 0.78)
const RED := Color(0.6, 0.03, 0.03)
const BLACK := Color(0.07, 0.07, 0.09)
const BACK := Color(0.09, 0.2, 0.27)
const LINES := Color(0.62, 0.55, 0.36)
const TALL := 1.42                 # times as tall as wide


## c < 0: its back. r: where, dim: how dark (folded, not ours to play).
static func face(on: CanvasItem, r: Rect2, c: int, dim: float = 0.0, a: float = 1.0) -> void:
	var w := r.size.x
	var shade := func(x: Color) -> Color: return Color(x.darkened(dim), a)
	_plate(on, r, w * 0.09, shade.call(PAPER))
	if c < 0:
		var in_ := r.grow(-w * 0.07)
		_plate(on, in_, w * 0.05, shade.call(BACK))
		var n := 5
		for k in range(1, n * 2):      # a lattice, clipped to the plate
			var x := in_.size.x * k / n
			var slope := in_.size.y / in_.size.x
			for turned: bool in [false, true]:
				var p := Vector2(maxf(x - in_.size.x, 0.0), minf(x, in_.size.x) * slope)
				var q := Vector2(minf(x, in_.size.x), maxf(x - in_.size.x, 0.0) * slope)
				if turned:
					p.x = in_.size.x - p.x
					q.x = in_.size.x - q.x
				on.draw_line(in_.position + p, in_.position + q, shade.call(Color(LINES, 1.0).darkened(0.25)), maxf(w * 0.018, 1.0), true)
		return
	var ink: Color = shade.call(RED if c & 1 == 1 else BLACK)
	var rank: String = Poker.RANKS[c >> 2]
	var h := w * 0.54
	var wide := FONT.get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h)).x
	on.draw_string(FONT, r.position + Vector2(w * 0.24 - wide * 0.5, w * 0.45), rank, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h), ink)
	suit(on, c & 3, r.position + Vector2(w * 0.24, w * 0.66), w * 0.14, ink)
	suit(on, c & 3, r.position + Vector2(w * 0.62, r.size.y * 0.66), w * 0.31, ink)


## s: 0 spades, 1 hearts, 2 clubs, 3 diamonds. r: half its height.
static func suit(on: CanvasItem, s: int, at: Vector2, r: float, ink: Color) -> void:
	match s:
		3: on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.76, 0), at + Vector2(0, r), at + Vector2(-r * 0.76, 0)]), ink)
		2:
			for p: Vector2 in [Vector2(0, -0.5), Vector2(-0.46, 0.2), Vector2(0.46, 0.2)]:
				on.draw_circle(at + p * r, r * 0.46, ink, true, -1.0, true)
			_stem(on, at, r, ink)
		_:
			var up := 1.0 if s == 1 else -1.0      # a spade is a heart upside down, on a stem
			var pts := PackedVector2Array()
			for k in 25:
				var t := TAU * k / 25.0
				pts.append(at + Vector2(pow(sin(t), 3.0) * 0.95, -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) / 16.0 * up * 0.95 - (0.1 if s == 0 else 0.0)) * r)
			on.draw_colored_polygon(pts, ink)
			if s == 0:
				_stem(on, at, r, ink)


static func _stem(on: CanvasItem, at: Vector2, r: float, ink: Color) -> void:
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.07, 0.1) * r, at + Vector2(0.07, 0.1) * r, at + Vector2(0.36, 0.98) * r, at + Vector2(-0.36, 0.98) * r]), ink)


static func _plate(on: CanvasItem, r: Rect2, round_: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for k in 4:
		var mid := r.position + Vector2(round_ if k in [0, 3] else r.size.x - round_, round_ if k < 2 else r.size.y - round_)
		for i in 5:
			pts.append(mid + Vector2.from_angle(PI + PI * 0.5 * (k + i / 4.0)) * round_)
	on.draw_colored_polygon(pts, c)
