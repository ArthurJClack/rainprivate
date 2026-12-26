extends RefCounted
## How the main menu and the pause menu draw a line and what stands behind it: a switch, a slider, arrows round a choice, or a
## key. `cap` is how tall a capital is, `at` its upper left corner.

const Look := preload("res://src/ui/look.gd")
const Options := preload("res://src/ui/options.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const WIDE := 190.0                # a slider


## The bar behind the line one is on.
static func bar(c: CanvasItem, r: Rect2, k: float) -> void:
	c.draw_rect(r, Color(1, 1, 1, 0.075))
	c.draw_rect(Rect2(r.position, Vector2(3.0 * k, r.size.y)), Look.GO)


static func value(c: CanvasItem, id: String, at: Vector2, cap: float, hot: bool, k: float, asks: bool) -> void:
	var ink := Look.GO if hot else Color(Look.INK, 0.72)
	var mid := at.y + cap * 0.5
	if asks:
		Look.put(c, "Press a key", at, cap, Look.GO)
		return
	if id.begins_with("key:"):
		var key := Options.value_text(id)
		var w := Prompts.cap_wide(key, k * 0.9)
		if key != "":
			Prompts.button(c, key, Rect2(at.x, mid - Prompts.CAP * 0.45 * k, w, Prompts.CAP * 0.9 * k), 1.0 if hot else 0.8, k * 0.9, false, 0.0)
		return
	var share := Options.share(id)
	if share >= 0.0:
		var r := Rect2(at.x, mid - 2.0 * k, WIDE * k, 4.0 * k)
		c.draw_rect(r, Color(1, 1, 1, 0.16))
		c.draw_rect(Rect2(r.position, Vector2(r.size.x * share, r.size.y)), ink)
		c.draw_circle(Vector2(r.position.x + r.size.x * share, mid), (7.0 if hot else 5.5) * k, ink, true, -1.0, true)
		Look.put(c, Options.value_text(id), Vector2(at.x + (WIDE + 18.0) * k, at.y), cap, ink)
	elif Settings.value(id) is bool:
		var on := bool(Settings.value(id))
		var h := 18.0 * k
		var a := Vector2(at.x + h * 0.5, mid)
		var b := a + Vector2(18.0 * k, 0)
		var back := (Look.GO if hot else Color(0.62, 0.64, 0.63)) if on else Color(0.20, 0.21, 0.22)
		c.draw_rect(Rect2(a.x, mid - h * 0.5, b.x - a.x, h), back)
		c.draw_circle(a, h * 0.5, back, true, -1.0, true)
		c.draw_circle(b, h * 0.5, back, true, -1.0, true)
		c.draw_circle(b if on else a, h * 0.5 - 2.5 * k, Color(0.03, 0.04, 0.045) if on else ink, true, -1.0, true)
	else:
		var t := Options.value_text(id)
		if Options.choice(id):
			t = Look.words(t)
		Look.put(c, t, Vector2(at.x + 16.0 * k, at.y), cap, ink)
		if hot and (Options.choice(id) or id == "net/character"):
			_arrow(c, Vector2(at.x + 4.0 * k, mid), -1.0, k, ink)
			_arrow(c, Vector2(at.x + 28.0 * k + Look.wide_of(t, cap), mid), 1.0, k, ink)


static func _arrow(c: CanvasItem, at: Vector2, way: float, k: float, col: Color) -> void:
	c.draw_polyline(PackedVector2Array([at + Vector2(-3.0 * way, -5.0) * k, at + Vector2(2.0 * way, 0) * k, at + Vector2(-3.0 * way, 5.0) * k]), col, 2.0 * k, true)


## A press or a drag at x, for a slider that begins at `from`. True if it was one.
static func slide(id: String, x: float, from: float, k: float) -> bool:
	if Options.share(id) < 0.0 or x < from - 12.0 * k or x > from + (WIDE + 12.0) * k:
		return false
	Options.put_share(id, (x - from) / (WIDE * k))
	return true
