extends Control
## Clothes to choose from, with the camera in front of us: what hangs at home, the outfits in the trunk, or what a shop has.
## Whatever is highlighted is tried on at once (`tried`), for our own eyes only; accept puts it on for good or buys it.
## Left and right change the kind of clothes, up and down the piece. Along the bottom: what it is good for and what a
## witness would say. src/clothing/clothes.gd has the last word.

const Masks := preload("res://src/clothing/masks.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Controls := preload("res://src/view/controls.gd")
const Look := preload("res://src/ui/look.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Players := preload("res://src/actors/players.gd")
const Memory := preload("res://src/pop/memory.gd")
const Cost := preload("res://src/core/cost.gd")
const NAMES := ["SHIRTS", "SWEATERS", "JACKETS", "ARMOR", "PANTS", "SHOES", "HATS", "GLASSES", "GLOVES", "EXTRAS", "MASKS", "HELMETS"]
const SAVED := -1                  # the tab with the outfits
const ROW := 26.0
const SHOWN := 11                  # rows at once
const LEFT := 64.0
const WORN := ", ON YOU"

signal tried(wear: PackedByteArray)     # empty: back to what we wear

var clothes: Clothes = null
var money := 0
var place := Clothes.Place.NONE
var title := ""
var tab := 0                       # a slot, or SAVED
var pick := 0
var turn := 0.0                    # radians the camera has gone round us
var shut_at := -9                  # frame: the press that shut it isn't one to open it again
var _stock: Array = []
var _day := -1
var _rows: Array = []              # [what, number, text, dollars, set it makes]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open(p: Clothes.Place, name_: String, stock: Array) -> void:
	place = p
	title = name_
	_stock = stock
	visible = true
	tab = tabs()[0]
	pick = 0
	again()


func shut() -> void:
	visible = false
	shut_at = Engine.get_process_frames()
	tried.emit(PackedByteArray())


## Something about our clothes changed, or our money.
func again() -> void:
	if not visible:
		return
	_rows = rows()
	pick = clampi(pick, 0, maxi(_rows.size() - 1, 0))
	_try()


func tabs() -> Array:
	match place:
		Clothes.Place.TRUNK: return [SAVED]
		Clothes.Place.SHOP:
			return range(Outfit.SLOTS.size()).filter(func(s: int) -> bool: return _stock.any(func(x: Array) -> bool: return Outfit.by_n[x[0][0]].slot == Outfit.SLOTS[s]))
	return [SAVED] + range(Outfit.SLOTS.size()).filter(func(s: int) -> bool:
		return _mine()[s * 3] != 0 or (clothes.mine.closet as Array).any(func(x: Array) -> bool: return Outfit.by_n[int(x[0])].slot == Outfit.SLOTS[s]))


func _mine() -> PackedByteArray:
	return Clothes.sets.get(Players.id_of(Net.my_peer()), Outfit.empty())


func rows() -> Array:
	var out: Array = []
	var now := _mine()
	if tab == SAVED:
		for i in (clothes.mine.saved as Array).size():
			var s := PackedByteArray(clothes.mine.saved[i])
			if s.size() == Outfit.BYTES:
				out.append(["wear", i, "%d  %s" % [i + 1, _short(s)], 0, s])
			elif place == Clothes.Place.HOME:
				out.append(["save", i, "%d  EMPTY: KEEP WHAT YOU HAVE ON" % (i + 1), 0, now])
		if out.is_empty():
			out.append(["", 0, "NO OUTFITS SAVED YET. YOU DO THAT AT HOME", 0, now])
		return out
	if now[tab * 3] != 0:
		out.append(["", 0, Outfit.title([now[tab * 3], now[tab * 3 + 1], now[tab * 3 + 2]]) + WORN, 0, now])
		if place == Clothes.Place.HOME:
			var bare := now.duplicate()
			Outfit.take_off(bare, tab)
			out.append(["strip", tab, "NOTHING", 0, bare])
	var from: Array = _stock if place == Clothes.Place.SHOP else (clothes.mine.closet as Array).map(func(x: Array) -> Array: return [x, 0])
	for i in from.size():
		var x: Array = from[i][0]
		if Outfit.by_n[int(x[0])].slot == Outfit.SLOTS[tab]:
			var w := now.duplicate()
			var no := Outfit.clash(now, x)
			if no == "":
				Outfit.put_raw(w, x)
			if place == Clothes.Place.SHOP:
				out.append(["buy", i, Outfit.title(x), int(from[i][1]), w])
			else:
				out.append(["put" if no == "" else "", i, Outfit.title(x) + ("" if no == "" else "  " + no), 0, w])
	return out


## The most telling pieces of a set.
static func _short(s: PackedByteArray) -> String:
	var out: Array = []
	for i: int in [Outfit.top_of(s), Outfit.LEGS, Outfit.HEAD]:
		if i >= 0 and s[i * 3] != 0:
			out.append(Outfit.title([s[i * 3], s[i * 3 + 1], s[i * 3 + 2]]))
	return ", ".join(out)


func _try() -> void:
	tried.emit(_rows[pick][4] if not _rows.is_empty() else PackedByteArray())
	queue_redraw()


func choose() -> void:
	if _rows.is_empty() or String(_rows[pick][0]) == "":
		return
	clothes.ask(_rows[pick][0], int(_rows[pick][1]))


func _step_tab(by: int) -> void:
	var t := tabs()
	tab = t[posmod(t.find(tab) + by, t.size())]
	pick = 0
	again()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"p_outer"):
		shut()
	elif e.is_action_pressed(&"ui_down", true) or e.is_action_pressed(&"p_back"):
		_move(1)
	elif e.is_action_pressed(&"ui_up", true) or e.is_action_pressed(&"p_forward"):
		_move(-1)
	elif e.is_action_pressed(&"ui_right", true) or e.is_action_pressed(&"p_right"):
		_step_tab(1)
	elif e.is_action_pressed(&"ui_left", true) or e.is_action_pressed(&"p_left"):
		_step_tab(-1)
	elif e.is_action_pressed(&"ui_accept") or e.is_action_pressed(&"p_use"):
		choose()
	elif (e.is_action_pressed(&"p_reload") or e is InputEventJoypadButton and e.is_action_pressed(&"p_enter")) and tab == SAVED and place == Clothes.Place.HOME:
		clothes.ask("save", int(_rows[pick][1]))
	elif e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		if m.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			turn = wrapf(turn - m.relative.x * 0.008, -PI, PI)
		else:
			_point(m.position, false)
	elif e is InputEventMouseButton and e.is_pressed():
		match (e as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: _point((e as InputEventMouseButton).position, true)
			MOUSE_BUTTON_WHEEL_DOWN: _move(1)
			MOUSE_BUTTON_WHEEL_UP: _move(-1)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		turn = wrapf(turn + Input.get_axis(&"p_look_left", &"p_look_right") * 2.4 * delta, -PI, PI)


func _move(by: int) -> void:
	if not _rows.is_empty():
		pick = posmod(pick + by, _rows.size())
		_try()


func _k() -> float:
	return size.y / 720.0


func _first() -> int:
	return clampi(pick - SHOWN / 2, 0, maxi(_rows.size() - SHOWN, 0))


func _point(at: Vector2, press: bool) -> void:
	var k := _k()
	if at.x > 480.0 * k:
		return
	if press and at.y > 134.0 * k and at.y < 168.0 * k:
		_step_tab(1 if at.x > 230.0 * k else -1)
		return
	var i := floori((at.y - 183.0 * k) / (ROW * k)) + _first()
	if i >= _first() and i < mini(_rows.size(), _first() + SHOWN):
		if i != pick:
			pick = i
			_try()
		if press:
			choose()


func _draw() -> void:
	var t0 := Cost.begin()
	var k := _k()
	draw_rect(Rect2(0, 0, 480 * k, size.y), Color(0.015, 0.025, 0.028, 0.78))
	Look.put(self, Look.fit(title, 24.0 * k, 390 * k), Vector2(LEFT * k, 78 * k), 24.0 * k, Look.INK)
	if place == Clothes.Place.SHOP:
		Look.put(self, "$%d on you" % money, Vector2(LEFT * k, 112 * k), 12 * k, Color(Look.INK, 0.7))
	var name_ := "Outfits" if tab == SAVED else Look.words(NAMES[tab])
	var mid := (LEFT + 190.0) * k
	Look.put(self, name_, Vector2(mid - Look.wide_of(name_, 16 * k) * 0.5, 142 * k), 16 * k, Look.GO)
	if tabs().size() > 1:
		for way: float in [-1.0, 1.0]:
			var a := Vector2(mid + way * 172.0 * k, 150 * k)
			draw_polyline(PackedVector2Array([a + Vector2(-3 * way, -7) * k, a + Vector2(4 * way, 0) * k, a + Vector2(-3 * way, 7) * k]), Look.GO, 2.5 * k, true)
	draw_rect(Rect2((LEFT - 12) * k, 168 * k, 404 * k, maxf(k, 1.0)), Color(1, 1, 1, 0.14))
	var from := _first()
	for i in range(from, mini(_rows.size(), from + SHOWN)):
		var r: Array = _rows[i]
		var y := (190.0 + (i - from) * ROW) * k
		var hot := i == pick
		var far := int(r[3]) > money
		var none := String(r[0]) == ""
		if hot:
			draw_rect(Rect2((LEFT - 12) * k, y - 7 * k, 404 * k, ROW * k - 1), Color(1, 1, 1, 0.08))
			draw_rect(Rect2((LEFT - 12) * k, y - 7 * k, 3 * k, ROW * k - 1), Look.GO)
		var right := ""
		var ink := Look.INK
		if int(r[3]) > 0:
			right = "$%d" % int(r[3])
			ink = Look.LOW if far else Look.INK
		var t := String(r[2])
		if t.ends_with(WORN):
			t = t.trim_suffix(WORN)
			right = "On you"
			ink = Color(Look.INK, 0.6)
		var x := LEFT * k
		if tab != SAVED and r[0] != "strip" and (not none or right != ""):      # what color it comes in
			var c := _color(r, tab)
			draw_circle(Vector2(x + 6 * k, y + 5.5 * k), 6.5 * k, Color(1, 1, 1, 0.35), true, -1.0, true)
			draw_circle(Vector2(x + 6 * k, y + 5.5 * k), 5.5 * k, c, true, -1.0, true)
		if tab != SAVED:
			x += 22 * k
		var room := (LEFT + 380) * k - x - (Look.wide_of(right, 12 * k) + 14 * k if right != "" else 0.0)
		Look.put(self, Look.fit(_named(t), 12 * k, room), Vector2(x, y), 12 * k, Look.GO if hot else Color(Look.INK, 0.45 if none and right == "" or far else 1.0))
		if right != "":
			Look.put(self, right, Vector2((LEFT + 380) * k - Look.wide_of(right, 12 * k), y), 12 * k, ink)
	if _rows.size() > SHOWN:
		Look.put(self, "%d of %d" % [pick + 1, _rows.size()], Vector2(LEFT * k, (190.0 + SHOWN * ROW) * k), 10 * k, Color(Look.INK, 0.6))
	if not _rows.is_empty():
		_numbers(_rows[pick][4], k)
	var pad: bool = Controls.pad
	var keys := [["X" if pad else "E", {"": "", "buy": "Buy", "put": "Put On", "strip": "Take Off", "wear": "Wear", "save": "Save"}[_rows[pick][0]]]] if not _rows.is_empty() and _rows[pick][0] != "" else []
	if tab == SAVED and place == Clothes.Place.HOME and not _rows.is_empty() and _rows[pick][0] == "wear":
		keys.append(["Y" if pad else "R", "Replace"])
	keys.append(["B" if pad else Prompts.cap("outer", false), "Done"])
	var x := LEFT * k
	for b: Array in keys:
		var c := Prompts.shape(b[0]) if pad else String(b[0])
		var w := Prompts.cap_wide(c, k)
		Prompts.button(self, c, Rect2(x, size.y - 48 * k, w, Prompts.CAP * k), 1.0, k, false, 0.0)
		Look.write(self, b[1], Vector2(x + w + 8 * k, size.y - 30 * k), 17 * k, Look.INK)
		x += w + Look.wide(b[1], 17 * k) + 28 * k
	Cost.end(&"wardrobe", t0)


## Next to what we have on now.
func _numbers(w: PackedByteArray, k: float) -> void:
	var now := _mine()
	var y := 516.0 * k
	for x: Array in [["Warm", Outfit.warmth(w) / 16.0, Outfit.warmth(now) / 16.0], ["Keeps rain out", Outfit.dry(w), Outfit.dry(now)], ["Hides a gun", Outfit.hides(w) / 110.0, Outfit.hides(now) / 110.0], ["Stops bullets", Outfit.number(w, Outfit.ARMOR, "stops", 0.0), Outfit.number(now, Outfit.ARMOR, "stops", 0.0)]]:
		Look.put(self, x[0], Vector2(LEFT * k, y), 10 * k, Look.INK)
		var a := clampf(x[1], 0.0, 1.0)
		var b := clampf(x[2], 0.0, 1.0)
		var bar := Rect2((LEFT + 160) * k, y + k, 220 * k, 8 * k)
		draw_rect(bar, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(a, b), bar.size.y)), Look.INK)
		if absf(a - b) > 0.005:
			draw_rect(Rect2(bar.position + Vector2(bar.size.x * minf(a, b), 0), Vector2(bar.size.x * absf(a - b), bar.size.y)), Look.GO if a > b else Color(Look.LOW, 0.5))
		y += 19.0 * k
	var id := Players.id_of(Net.my_peer())
	var says: Dictionary = Outfit.look(Outfit.number_of(id), w).says
	Masks.hide(0, says, w)
	says.erase("face")
	y += 6.0 * k
	for l in Look.wrap("A witness says: " + Memory.words(says), 11 * k, 384 * k):
		Look.put(self, l, Vector2(LEFT * k, y), 11 * k, Color(Look.INK, 0.75))
		y += 18.0 * k


## Every Word Like This, however many there are.
static func _named(t: String) -> String:
	return ", ".join(Array(t.split(", ")).map(func(p: String) -> String: return " ".join(Array(p.split(" ", false)).map(func(w: String) -> String: return w.left(1).to_upper() + w.substr(1).to_lower()))))


static func _color(r: Array, slot: int) -> Color:
	var w: PackedByteArray = r[4]
	var c := (Outfit.colors.get(Outfit.color_n.get(w[slot * 3 + 1], ""), [0, Color.GRAY])[1] as Color).linear_to_srgb()
	return Color.from_hsv(c.h, minf(c.s * 1.4, 1.0), minf(c.v * 1.1, 1.0))      # a dot this small needs it
