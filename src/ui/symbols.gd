extends RefCounted
## The game's words to what stands on screen for them: data/ui.json. Nothing here draws.

const TABLE := "res://data/ui.json"
const TONES := ["plain", "good", "bad"]

static var table: Dictionary = {}
static var _known: Dictionary = {}      # text -> [label, icon]
static var _number: RegEx = null
static var _dollars: RegEx = null


static func prepare() -> void:
	if not table.is_empty():
		return
	table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	_number = RegEx.create_from_string("\\$?\\d[\\d,.:]*%?")
	_dollars = RegEx.create_from_string("\\$\\d[\\d,.]*")


## A prompt's text to [label, icon].
static func prompt(text: String) -> Array:
	prepare()
	if _known.has(text):
		return _known[text]
	var out: Array = []
	for r: Array in table.prompts:
		if text.match(String(r[0])):
			out = [_label(String(r[1]), String(r[0]), text), String(r[2]) if r.size() > 2 else ""]
			break
	if out.is_empty():
		var t := text
		if t == t.to_upper():
			for stop: String in [". ", ": ", ", ", "  "]:
				t = t.get_slice(stop, 0)
		out = [t, ""]
	if _known.size() > 500:                # some have a percentage in them
		_known.clear()
	_known[text] = out
	return out


## A line the game says to us: {icon, tone, label}, or {} when there is no symbol for it.
static func notice(text: String) -> Dictionary:
	prepare()
	for r: Array in table.notices:
		if text.match(String(r[0])):
			return {"icon": String(r[1]), "tone": String(r[2]), "label": _label(String(r[3]), String(r[0]), text) if r.size() > 3 else "", "big": false}
	return {}


## Something that is reported by a name, with an amount: {icon, tone, label, big, text}.
static func event(what: String, sum: int) -> Dictionary:
	prepare()
	if not (table.events as Dictionary).has(what):
		return {}
	var r: Array = table.events[what]
	var out := {"icon": String(r[0]), "tone": String(r[1]), "label": "", "big": r.size() > 3 and bool(r[3]), "text": String(r[2])}
	if sum > 0:
		out.label = ("$%d" if String(r[1]) != "bad" and what != "bribed" else "-$%d") % sum
		out.text += ", $%d" % sum
	return out


## How far something has come, from the percentage at the end of its text, or -1.
static func share(text: String) -> float:
	if not text.ends_with("%"):
		return -1.0
	var n := text.get_slice(" ", text.get_slice_count(" ") - 1).trim_suffix("%")
	return clampf(float(n) / 100.0, 0.0, 1.0) if n.is_valid_int() else -1.0


static func _label(label: String, pattern: String, text: String) -> String:
	if not label.contains("{"):
		return label
	if label.contains("{$}"):
		var m := _dollars.search(text)
		label = label.replace("{$}", m.get_string().trim_suffix(".").trim_suffix(",") if m != null else "")
	if label.contains("{n}"):
		var m := _number.search(text)
		label = label.replace("{n}", m.get_string().trim_suffix(".").trim_suffix(",") if m != null else "")
	if label.contains("{1}") or label.contains("{2}"):
		var stars := _stars(pattern, text)
		for i in stars.size():
			label = label.replace("{%d}" % (i + 1), _name(stars[i]))
	return label


## Texts are capitals, labels aren't: HANA is Hana. A stretch with a number in it (120 FT NORTH) stays.
static func _name(t: String) -> String:
	for i in t.length():
		if t[i] >= "0" and t[i] <= "9":
			return t
	return " ".join(Array(t.split(" ")).map(func(w: String) -> String: return w.left(1) + w.substr(1).to_lower()))


## What each * of a pattern stood for.
static func _stars(pattern: String, text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var bits := pattern.split("*")
	var at := bits[0].length()
	for i in range(1, bits.size()):
		var to := text.length() if bits[i] == "" else text.find(bits[i], at)
		if to < 0:
			break
		out.append(text.substr(at, to - at))
		at = to + bits[i].length()
	return out
