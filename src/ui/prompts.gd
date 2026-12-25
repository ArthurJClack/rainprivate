extends Control
## What the buttons do right now, drawn at the thing itself: a keycap and a word on the door, the bench, the gun on the
## table, several at once when there is a choice. What has no place in the world (the car around us, getting up) stands
## on the right. The caps follow whatever was touched last: keys, or the pad that is plugged in, PlayStation or Xbox.
## A bar under the cap = hold it down; it fills while you do. Everything fades out once it has been read or isn't needed.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Controls := preload("res://src/view/controls.gd")
const Cost := preload("res://src/core/cost.gd")
const INK := Color(0.95, 0.96, 0.93)
const DARK := Color(0.03, 0.05, 0.055, 0.72)
const GO := Color(1.0, 0.72, 0.28)
const HOLD := 0.45                 # s a hold takes to count
const ROW := 26.0
## Pad buttons: number -> what is on them, [Xbox, PlayStation]
const PAD := {0: ["A", "cross"], 1: ["B", "circle"], 2: ["X", "square"], 3: ["Y", "triangle"], 4: ["VIEW", "SHARE"], 6: ["MENU", "OPTIONS"], 7: ["LS", "L3"], 8: ["RS", "R3"], 9: ["LB", "L1"], 10: ["RB", "R1"], 11: ["up", "up"], 12: ["down", "down"], 13: ["left", "left"], 14: ["right", "right"]}
const AXES := {4: ["LT", "L2"], 5: ["RT", "R2"]}
const KEYS := {"SPACE": "SPACE", "ESCAPE": "ESC", "UP": "up", "DOWN": "down", "LEFT": "left", "RIGHT": "right"}

static var _of := 0                    # Controls.changed then
static var _caps: Dictionary = {}      # act -> [key cap, pad cap], from the input map
var _items: Array = []                 # {act, text, hold, at (screen) or INF}
var _seen: Dictionary = {}             # act + text -> {show 0..1, at, last}
var _held: Dictionary = {}             # act -> s
var _sony := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.joy_connection_changed.connect(func(_d: int, _on: bool) -> void: _whose())
	_whose()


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
	var on_pad: String = c[2 if sony else 1]
	return on_pad if pad else String(c[0])


## Every frame. items: {act, text, hold, at: where on screen in px, or INF for the list on the right}.
func tell(delta: float, items: Array) -> void:
	var before := _seen.duplicate(true)
	_items = items
	var now := {}
	for i: Dictionary in items:
		if i.act != "" and cap(i.act, Controls.pad, _sony) == "":
			continue                   # no button for it on this controller
		var id := String(i.act) + String(i.text)
		var s: Dictionary = _seen.get(id, {"show": 0.0, "at": i.at})
		s.show = move_toward(float(s.show), 1.0, delta / 0.12)
		s.at = i.at
		s.item = i
		s.cap = cap(i.act, Controls.pad, _sony) if i.act != "" else ""
		s.fill = 0.0
		if i.has("fill"):
			s.fill = snappedf(float(i.fill), 0.02)
		elif i.act == "":
			pass
		elif Controls.held(i.act):
			_held[i.act] = float(_held.get(i.act, 0.0)) + delta
			s.fill = snappedf(clampf(float(_held[i.act]) / HOLD, 0.0, 1.0), 0.05) if bool(i.hold) else 1.0
		else:
			_held.erase(i.act)
		now[id] = s
	for id: String in _seen:
		if not now.has(id) and float(_seen[id].show) > 0.0:
			_seen[id].show = move_toward(float(_seen[id].show), 0.0, delta / 0.12)
			_seen[id].fill = 0.0
			now[id] = _seen[id]
	_seen = now
	if _seen.hash() != before.hash():
		queue_redraw()


func _draw() -> void:
	if _seen.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	# The ones at a thing stack up under each other there; the rest go down the right edge.
	var groups: Dictionary = {}
	for id: String in _seen:
		var s: Dictionary = _seen[id]
		var at: Vector2 = s.at
		var g := "edge" if at == Vector2.INF else str(at.snapped(Vector2(6, 6)))
		groups.get_or_add(g, []).append(s)
	for g: String in groups:
		var list: Array = groups[g]
		if g == "edge":
			var y := size.y * 0.62 - list.size() * ROW * k * 0.5
			for s: Dictionary in list:
				_row(s, Vector2(size.x - 30 * k, y), k, true)
				y += ROW * k
			continue
		var at: Vector2 = list[0].at
		var wide := 0.0
		for s: Dictionary in list:
			wide = maxf(wide, _wide(s, k))
		at.x = clampf(at.x + 16 * k, 20 * k, size.x - wide - 20 * k)
		at.y = clampf(at.y - list.size() * ROW * k * 0.5, 40 * k, size.y - 150 * k)
		draw_circle(Vector2(at.x - 10 * k, at.y + list.size() * ROW * k * 0.5), 2.2 * k, Color(INK, float(list[0].show)))
		for s: Dictionary in list:
			_row(s, at, k, false)
			at.y += ROW * k
	Cost.end(&"prompts", t0)


func _cap_wide(c: String, k: float) -> float:
	if c == "":                        # only something to read
		return 0.0
	return 20.0 * k if c.length() == 1 or c == c.to_lower() else VFont.width(c, 9 * k) + 11 * k


func _wide(s: Dictionary, k: float) -> float:
	return _cap_wide(s.cap, k) + 9 * k + VFont.width(s.item.text, 11 * k) + 8 * k


## One line: cap, word. right: `at` is its right end.
func _row(s: Dictionary, at: Vector2, k: float, right: bool) -> void:
	var a := smoothstep(0.0, 1.0, float(s.show))
	var c := String(s.cap)
	var cw := _cap_wide(c, k)
	var w := _wide(s, k)
	if right:
		at.x -= w * (2.0 - a) - w * (1.0 - a)
	at = at.round()
	var h := 20.0 * k
	draw_rect(Rect2(at - Vector2(3, 2) * k, Vector2(w + 6 * k, h + 4 * k)), Color(DARK, DARK.a * a * 0.75))
	var down: bool = float(s.fill) > 0.0
	if c != "":
		_cap(c, Rect2(at, Vector2(cw, h)), a, k, down)
	if bool(s.item.hold):
		var y := at.y + h - 1.5 * k
		draw_rect(Rect2(at.x, y, cw, 2.5 * k), Color(0, 0, 0, 0.6 * a))
		draw_rect(Rect2(at.x, y, cw * maxf(float(s.fill), 0.28), 2.5 * k), Color(GO, a))
	VFont.draw(self, at + Vector2(cw + 9 * k, 5 * k), s.item.text, 11 * k, Color(INK, a), maxf(1.0, 1.5 * k))


func _cap(c: String, r: Rect2, a: float, k: float, down: bool) -> void:
	var pad := Controls.pad
	var mid := r.get_center()
	var face := Color(GO if down else INK, a)
	var ink := Color(0.05, 0.07, 0.08, a)
	if pad and r.size.x < 21.0 * k and not c in ["up", "down", "left", "right"]:
		draw_circle(mid, 9.5 * k, face)
		var u := 4.6 * k
		match c:
			"cross":
				draw_line(mid - Vector2(u, u), mid + Vector2(u, u), ink, 2 * k)
				draw_line(mid + Vector2(-u, u), mid + Vector2(u, -u), ink, 2 * k)
			"circle": draw_arc(mid, u, 0, TAU, 20, ink, 2 * k)
			"square": draw_rect(Rect2(mid - Vector2(u, u) * 0.9, Vector2(u, u) * 1.8), ink, false, 2 * k)
			"triangle": draw_polyline([mid + Vector2(0, -u), mid + Vector2(u, u * 0.7), mid + Vector2(-u, u * 0.7), mid + Vector2(0, -u)], ink, 2 * k)
			_: VFont.draw(self, mid - Vector2(3, 4.5) * k, c, 9 * k, ink, 1.8 * k)
		return
	# A key: cut corners and a darker foot.
	var q := 3.0 * k
	var p := func(b: Rect2) -> PackedVector2Array:
		return PackedVector2Array([b.position + Vector2(q, 0), Vector2(b.end.x - q, b.position.y), Vector2(b.end.x, b.position.y + q), b.end - Vector2(0, q), b.end - Vector2(q, 0), Vector2(b.position.x + q, b.end.y), Vector2(b.position.x, b.end.y - q), b.position + Vector2(0, q)])
	draw_colored_polygon(p.call(r), Color(0.45, 0.47, 0.46, a))
	var top := Rect2(r.position + Vector2(0, 2 * k if down else 0.0), r.size - Vector2(0, 3 * k))
	draw_colored_polygon(p.call(top), face)
	mid = top.get_center()
	if c in ["up", "down", "left", "right"]:
		var d: Vector2 = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}[c]
		var o := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([mid + d * 4.5 * k, mid - d * 3 * k + o * 4.5 * k, mid - d * 3 * k - o * 4.5 * k]), ink)
		return
	VFont.draw(self, mid - Vector2(VFont.width(c, 9 * k) * 0.5, 4.5 * k), c, 9 * k, ink, maxf(1.0, 1.5 * k))
