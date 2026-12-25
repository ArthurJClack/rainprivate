extends Control
## What the buttons do right now, bottom right: a word or two and the button, nothing else. A small dot marks the thing out
## there it is about. The short words come from data/ui.json (symbols.gd). The buttons are those of whatever was touched
## last: keys, or the pad that is plugged in, PlayStation or Xbox. A frame round a button = hold it down; it fills while
## you do. Those one learns (getting out of a car) stop showing after a few times; holding the wheel button brings them back.

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Symbols := preload("res://src/ui/symbols.gd")
const Controls := preload("res://src/view/controls.gd")
const Cost := preload("res://src/core/cost.gd")
const DARK := Color(0.07, 0.08, 0.085)
const HOLD := 0.45                 # s a hold takes to count
const ROW := 33.0
const CAP := 23.0
const TEXT := 19.0
const DIGITS := "0123456789.,%"
const PATH := "user://prompts.cfg"
## Pad buttons: number -> what is on them, [Xbox, PlayStation]
const PAD := {0: ["A", "cross"], 1: ["B", "circle"], 2: ["X", "square"], 3: ["Y", "triangle"], 4: ["VIEW", "SHARE"], 6: ["MENU", "OPTIONS"], 7: ["LS", "L3"], 8: ["RS", "R3"], 9: ["LB", "L1"], 10: ["RB", "R1"], 11: ["up", "up"], 12: ["down", "down"], 13: ["left", "left"], 14: ["right", "right"]}
const AXES := {4: ["LT", "L2"], 5: ["RT", "R2"]}
const KEYS := {"SPACE": "SPACE", "ESCAPE": "ESC", "UP": "up", "DOWN": "down", "LEFT": "left", "RIGHT": "right"}
const ROUND := ["A", "B", "X", "Y", "cross", "circle", "square", "triangle"]
const ARROWS := {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}

static var _of := 0                    # Controls.changed then
static var _sony := false              # a PlayStation pad
static var _caps: Dictionary = {}      # act -> [key cap, pad cap], from the input map

var clear := Rect2()                   # px: what is down there already (the car's dash)
var help: Array = []                   # [[act, label], ...] for the first time one does something: hints.gd
var learned: Dictionary = {}           # text -> times its button was pressed while it was up
var _seen: Dictionary = {}             # act + label -> {show 0..1, at, act, label, icon, cap, hold, fill, n}
var _held: Dictionary = {}             # act -> s
var _file := ConfigFile.new()
var _keeps := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.joy_connection_changed.connect(func(_d: int, _on: bool) -> void: _whose())
	_whose()
	_keeps = not Settings.is_test_run()
	if _keeps and _file.load(PATH) == OK:
		for t: String in _file.get_section_keys("learned") if _file.has_section("learned") else PackedStringArray():
			learned[t] = int(_file.get_value("learned", t, 0))


func _whose() -> void:
	_sony = false
	for j in Input.get_connected_joypads():
		var n := Input.get_joy_name(j).to_lower()
		_sony = _sony or n.contains("ps") or n.contains("dual") or n.contains("sony") or n.contains("wireless controller")


## What is on the button for an action: a word, or the name of a shape.
static func cap(act: String, pad: bool, sony: bool = false) -> String:
	if _of != Controls.changed:
		_of = Controls.changed
		_caps.clear()
	if not _caps.has(act):
		var key := ""
		var joy: Array = ["", ""]
		for e: InputEvent in InputMap.action_get_events(StringName("p_" + act)):
			if e is InputEventKey and key == "":
				key = OS.get_keycode_string((e as InputEventKey).physical_keycode).to_upper()
				key = String(KEYS.get(key, key))
			elif e is InputEventMouseButton and key == "":
				key = {1: "LMB", 2: "RMB", 3: "MMB"}.get((e as InputEventMouseButton).button_index, "MOUSE")
			elif e is InputEventJoypadButton and joy[0] == "":
				joy = PAD.get((e as InputEventJoypadButton).button_index, ["", ""])
			elif e is InputEventJoypadMotion and joy[0] == "":
				joy = AXES.get((e as InputEventJoypadMotion).axis, ["", ""])
		_caps[act] = [key, joy[0], joy[1]]
	var c: Array = _caps[act]
	if not pad:
		return String(c[0])
	var b := Controls.button_of(act)
	if int(b[0]) < 0:
		return String(c[2 if sony else 1])
	var on_it := String((PAD.get(b[0], ["", ""]) as Array)[1 if sony else 0])
	if Controls.layered():
		return on_it if b[1] or Controls.with_of(int(b[0])) == "" else ""      # that button is something else now
	return String(PAD[Controls.LAYER][1 if sony else 0]) + "+" + on_it if b[1] and on_it != "" else on_it


## An Xbox letter as it is on the pad in hand.
static func shape(c: String) -> String:
	for b: int in PAD:
		if PAD[b][0] == c:
			return PAD[b][1 if _sony else 0]
	return c


## Every frame. items: {act, text, hold, at: where on screen in px, or INF}.
func tell(delta: float, items: Array) -> void:
	var before := _seen.duplicate(true)
	var now := {}
	var all: Array = []
	var taken := {}
	for i: Dictionary in items:
		taken[i.act] = true
	for h: Array in help:
		if not taken.has(h[0]):
			all.append({"act": h[0], "text": h[1], "hold": false, "at": Vector2.INF, "said": true})
	all.append_array(items)
	for i: Dictionary in all:
		var act := String(i.act)
		var c := cap(act, Controls.pad, _sony) if act != "" else ""
		if act != "" and c == "":
			continue                   # no button for it on this controller
		var text := String(i.text)
		if act != "" and _knows(text, act):
			continue
		var says: Array = [text, ""] if i.has("said") else Symbols.prompt(text)
		# A price or a count that changes is still the same prompt: it stays up instead of fading in again.
		var id := act + " " + String(says[0]).lstrip(DIGITS).rstrip(DIGITS) + String(says[1])
		var s: Dictionary = _seen.get(id, {"show": 0.0})
		s.show = Look.fade(s.show, true, delta)
		s.at = i.at
		s.act = act
		s.label = Look.words(says[0])
		s.icon = says[1]
		s.cap = c
		s.hold = bool(i.hold)
		s.n = now.size()
		s.fill = 0.0
		if i.has("fill"):
			s.fill = snappedf(float(i.fill), 0.02)
		elif act == "":
			pass
		elif Controls.held(act):
			_held[act] = float(_held.get(act, 0.0)) + delta
			s.fill = snappedf(clampf(float(_held[act]) / HOLD, 0.0, 1.0), 0.05) if s.hold else 1.0
		else:
			_held.erase(act)
		var part := Symbols.share(text)
		if part >= 0.0:
			s.fill = part
			s.hold = true
		if act != "" and float(s.show) > 0.5 and Controls.hit(act):
			_learn(text)
		now[id] = s
	var rows := now.size()
	for id: String in _seen:
		if not now.has(id) and float(_seen[id].show) > 0.0 and int(_seen[id].n) >= rows:      # its row is free: it fades
			_seen[id].show = Look.fade(_seen[id].show, false, delta)
			_seen[id].fill = 0.0
			now[id] = _seen[id]
	_seen = now
	if _seen.hash() != before.hash():
		queue_redraw()


## What is up: [[act, label, icon], ...]
func shown() -> Array:
	return _seen.values().map(func(s: Dictionary) -> Array: return [s.act, s.label, s.icon])


func _knows(text: String, act: String) -> bool:
	Symbols.prepare()
	var most := int(Symbols.table.learned.get(text, 0))
	return most > 0 and int(learned.get(text, 0)) >= most and (act == "wheel" or not Controls.held("wheel"))


func _learn(text: String) -> void:
	if not (Symbols.table.learned as Dictionary).has(text) or _knows(text, "wheel"):
		return
	learned[text] = int(learned.get(text, 0)) + 1
	if _keeps:
		_file.set_value("learned", text, learned[text])
		_file.save(PATH)


func _draw() -> void:
	if _seen.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var list := _seen.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.n) < int(b.n))
	var dots := {}
	for s: Dictionary in list:
		var at: Vector2 = s.at
		if at != Vector2.INF:
			var g := at.snapped(Vector2(6, 6))
			if not dots.has(g):
				dots[g] = true
				draw_circle(at, 4.4 * k, Color(0, 0, 0, 0.35 * float(s.show)), true, -1.0, true)
				draw_circle(at, 2.7 * k, Color(Look.INK, s.show), true, -1.0, true)
	var right := size.x - Look.EDGE * k
	var y := size.y - Look.EDGE * k
	var wide := 0.0
	for s: Dictionary in list:
		wide = maxf(wide, cap_wide(s.cap, k) + 10.0 * k + Look.wide(s.label, TEXT * k))
	if clear.has_area() and clear.end.x > right - wide - 16.0 * k:
		y = clear.position.y - 12.0 * k
	list.reverse()
	for s: Dictionary in list:             # from the bottom up
		var a := smoothstep(0.0, 1.0, float(s.show))
		_row(s, Vector2(right + (1.0 - a) * 14.0 * k, y - ROW * k * 0.5), smoothstep(0.5, 1.0, a), k)      # not before there is room for it
		y -= ROW * k * a
	Cost.end(&"prompts", t0)


## One line: the word, then the button. at: its right end, in the middle of its height.
func _row(s: Dictionary, at: Vector2, a: float, k: float) -> void:
	var w := cap_wide(s.cap, k)
	if s.cap != "":
		button(self, s.cap, Rect2(at - Vector2(w, CAP * k * 0.5), Vector2(w, CAP * k)), a, k, s.hold, s.fill)
	elif s.icon != "":
		w = CAP * k
		Icons.draw(self, s.icon, at - Vector2(w * 0.5, 0), 11.0 * k, Color(Look.INK, a))
	Look.write(self, s.label, at + Vector2(-w - (10.0 * k if w > 0.0 else 0.0), TEXT * 0.34 * k), TEXT * k, Color(Look.INK, a), 1)


static func cap_wide(c: String, k: float) -> float:
	if c == "":
		return 0.0
	if c.contains("+"):                # two at once
		return cap_wide(c.get_slice("+", 0), k) + 5.0 * k + cap_wide(c.get_slice("+", 1), k)
	if c in ["LMB", "RMB", "MMB", "MOUSE"]:
		return 18.0 * k
	return CAP * k if c.length() == 1 or c == c.to_lower() else maxf(Look.wide(c, 13.0 * k) + 13.0 * k, CAP * k)


## The button itself on any canvas: the big map has a row of them too.
static func button(on: CanvasItem, c: String, r: Rect2, a: float, k: float, hold: bool, fill: float) -> void:
	if c.contains("+"):
		var one := cap_wide(c.get_slice("+", 0), k)
		button(on, c.get_slice("+", 0), Rect2(r.position, Vector2(one, r.size.y)), a, k, false, 0.0)
		button(on, c.get_slice("+", 1), Rect2(r.position + Vector2(one + 5.0 * k, 0), Vector2(r.size.x - one - 5.0 * k, r.size.y)), a, k, hold, fill)
		return
	var down := fill > 0.0
	var mid := r.get_center()
	var face := Color(Look.GO if down and not hold else Look.INK, a)
	var ink := Color(DARK, a)
	var bent := r.size.y * 0.5 if c in ROUND else 5.0 * k
	if c in ["LMB", "RMB", "MMB", "MOUSE"]:
		bent = r.size.x * 0.5
	if down:
		r = r.grow(-1.0 * k)
	var body := _path(r, bent)
	on.draw_colored_polygon(_path(Rect2(r.position + Vector2(0, 1.8 * k), r.size), bent), Color(0, 0, 0, 0.4 * a))
	on.draw_colored_polygon(body, face)
	body.append(body[0])
	on.draw_polyline(body, face, 1.0, true)
	if hold:
		var frame := _path(r.grow(3.6 * k), bent + 3.6 * k)
		frame.append(frame[0])
		on.draw_polyline(frame, Color(Look.INK, 0.35 * a), 2.0 * k, true)
		if down:
			on.draw_polyline(_part(frame, fill), Color(Look.GO, a), 2.6 * k, true)
	var u := 5.0 * k
	if ARROWS.has(c):
		var d: Vector2 = ARROWS[c]
		var o := d.orthogonal()
		on.draw_colored_polygon(PackedVector2Array([mid + d * u, mid - d * u * 0.6 + o * u, mid - d * u * 0.6 - o * u]), ink)
		return
	match c:
		"cross":
			on.draw_line(mid - Vector2(u, u) * 0.9, mid + Vector2(u, u) * 0.9, ink, 2.2 * k, true)
			on.draw_line(mid + Vector2(-u, u) * 0.9, mid + Vector2(u, -u) * 0.9, ink, 2.2 * k, true)
		"circle": on.draw_arc(mid, u, 0, TAU, 24, ink, 2.2 * k, true)
		"square": on.draw_rect(Rect2(mid - Vector2(u, u) * 0.9, Vector2(u, u) * 1.8), ink, false, 2.2 * k)
		"triangle":
			var t := PackedVector2Array([mid + Vector2(0, -u * 1.1), mid + Vector2(u, u * 0.7), mid + Vector2(-u, u * 0.7), mid + Vector2(0, -u * 1.1)])
			on.draw_polyline(t, ink, 2.2 * k, true)
		"LMB", "RMB", "MMB", "MOUSE":
			# A mouse, with the button in question filled in.
			var split := r.position.y + r.size.y * 0.45
			on.draw_line(Vector2(r.position.x + k, split), Vector2(r.end.x - k, split), ink, 1.3 * k)
			on.draw_line(Vector2(mid.x, r.position.y + k), Vector2(mid.x, split), ink, 1.3 * k)
			if c == "MMB":
				on.draw_rect(Rect2(mid.x - 2.0 * k, r.position.y + 4.0 * k, 4.0 * k, 6.0 * k), ink)
			elif c != "MOUSE":
				var side := PackedVector2Array()
				for p in _path(r.grow(-2.0 * k), bent - 2.0 * k):
					if p.y < split - k and (p.x < mid.x - k if c == "LMB" else p.x > mid.x + k):
						side.append(p)
				side.append(Vector2((mid.x - k * 1.4) if c == "LMB" else (r.end.x - 2.0 * k), split - k * 1.4))
				side.append(Vector2((r.position.x + 2.0 * k) if c == "LMB" else (mid.x + k * 1.4), split - k * 1.4))
				var hull := Geometry2D.convex_hull(side)
				hull.remove_at(hull.size() - 1)
				if hull.size() >= 3:
					on.draw_colored_polygon(hull, ink)
		_:
			var h := (15.0 if c.length() == 1 else 13.0) * k
			on.draw_string(Look.FONT, Vector2(mid.x - Look.wide(c, h) * 0.5, mid.y + h * 0.36), c, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h), ink)


## A box with round corners, clockwise from the middle of the top.
static func _path(r: Rect2, bent: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(r.get_center().x, r.position.y)])
	bent = minf(bent, minf(r.size.x, r.size.y) * 0.5 - 0.05)
	for i in 4:
		var c: Vector2 = [Vector2(r.end.x - bent, r.position.y + bent), r.end - Vector2(bent, bent), Vector2(r.position.x + bent, r.end.y - bent), r.position + Vector2(bent, bent)][i]
		for n in 6:
			out.append(c + Vector2.from_angle(-PI * 0.5 + (i + n / 5.0) * PI * 0.5) * bent)
	return out


## The first `share` of a line.
static func _part(line: PackedVector2Array, share: float) -> PackedVector2Array:
	var long := 0.0
	for i in line.size() - 1:
		long += line[i].distance_to(line[i + 1])
	var left := long * clampf(share, 0.02, 1.0)
	var out := PackedVector2Array([line[0]])
	for i in line.size() - 1:
		var d := line[i].distance_to(line[i + 1])
		if d >= left:
			out.append(line[i].lerp(line[i + 1], left / maxf(d, 0.001)))
			break
		out.append(line[i + 1])
		left -= d
	return out
