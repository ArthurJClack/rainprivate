extends RefCounted
## What all of the HUD shares: how big it is drawn (the picture's height times hud/size), its colors, its letters, and how
## things come and go.

const INK := Color(0.96, 0.97, 0.95)
const LOW := Color(1.0, 0.40, 0.27)
const GO := Color(1.0, 0.76, 0.34)
const BLUE := Color(0.42, 0.62, 1.0)
const DARK := Color(0.02, 0.03, 0.03, 0.55)
const LEAST := 0.8
const MOST := 1.6
const STAYS := 5.0                 # s something stays after it changed
const FADE := 0.25                 # s to come or go
const EDGE := 30.0                 # from the edge of the picture
const FONT := preload("res://assets/fonts/BarlowSemiCondensed-SemiBold.ttf")
const SMALL := ["a", "an", "the", "at", "in", "on", "of", "to", "and", "for", "with", "or", "from"]


## Pixels per unit of a 720 line picture, at the text size the player chose.
static func k(c: Control) -> float:
	return c.size.y / 720.0 * clampf(float(Settings.value("hud/size")), LEAST, MOST)


static func wide(t: String, h: float) -> float:
	return FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h)).x


## at: where the line stands on, at its left end; side -1: `at` is the left end, 0 the middle, 1 the right end.
static func write(c: CanvasItem, t: String, at: Vector2, h: float, col: Color, side := -1) -> void:
	if t == "" or col.a <= 0.004:
		return
	var p := at - Vector2(wide(t, h) * (side + 1) * 0.5, 0.0)
	c.draw_string_outline(FONT, p + Vector2(0, h * 0.05), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h), maxi(int(h * 0.22), 2), Color(0, 0, 0, 0.45 * col.a))
	c.draw_string(FONT, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h), col)


## The game's texts are capitals. On a button: Every Word Like This; from five words on, only the first.
static func words(t: String) -> String:
	if t != t.to_upper():
		return t
	var list := t.to_lower().split(" ", false)
	for i in list.size():
		if i == 0 or list.size() < 5 and not list[i] in SMALL:
			var w := list[i]
			var at := 0
			while at < w.length() - 1 and not w[at].to_upper() != w[at]:
				at += 1
			list[i] = w.substr(0, at) + w[at].to_upper() + w.substr(at + 1) if at == 0 or not w[0].is_valid_int() else w
	for i in range(2, list.size()):    # 1st and Juniper: streets keep their capital
		if list[i - 1] == "and" and list[i - 2][0].is_valid_int():
			list[i] = list[i].capitalize()
	return " ".join(list).replace(" i ", " I ").replace(" id", " ID").replace("Gps", "GPS").replace("Hud", "HUD")


## One step toward being there or not.
static func fade(now: float, on: bool, delta: float) -> float:
	return move_toward(now, 1.0 if on else 0.0, delta / FADE)
