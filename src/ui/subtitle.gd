extends RefCounted
## What somebody says, at the bottom in the middle: no box, only letters with a soft edge.

const Look := preload("res://src/ui/look.gd")
const H := 19.0


## y: where it ends at the bottom. Gives back how high it is, px.
static func draw(c: Control, who: String, text: String, y: float, col: Color, k: float) -> float:
	var h := H * k
	var name_ := Look.words(who) + "  "
	var from := Look.wide(name_, h)
	var rows := fold(text, h, minf(c.size.x * 0.52, 640.0 * k), from)
	for i in rows.size():
		var base := y - (rows.size() - 1 - i) * h * 1.25 - h * 0.3
		var w := Look.wide(rows[i], h) + (from if i == 0 else 0.0)
		var x := (c.size.x - w) * 0.5
		if i == 0:
			Look.write(c, name_, Vector2(x, base), h, col)
			x += from
		Look.write(c, rows[i], Vector2(x, base), h, Look.INK)
	return rows.size() * h * 1.25


## first: px the first line has less room for.
static func fold(text: String, h: float, most: float, first := 0.0) -> PackedStringArray:
	var out := PackedStringArray([""])
	for w in text.split(" ", false):
		var line := out[-1]
		var longer := w if line == "" else line + " " + w
		if line != "" and Look.wide(longer, h) > most - (first if out.size() == 1 else 0.0):
			out.append(w)
		else:
			out[-1] = longer
	return out
