extends Control
## Over the counter of a gun store: everything as pictures with a price. Up and down pick what kind of thing (guns, rounds for
## what we carry, carriers, a plate for the chest, for the back, for the sides), left and right which one, E buys it.
## A plate goes straight into the carrier and the old one is taken in payment. No words but the ones beside keys.
## src/crime/gun_store.gd has the last word.

const GunStore := preload("res://src/crime/gun_store.gd")
const Plates := preload("res://src/combat/plates.gd")
const Guns := preload("res://src/combat/guns.gd")
const Arms := preload("res://src/combat/arms.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const GunMesh := preload("res://src/view/gun_mesh.gd")
const Smithy := preload("res://src/ui/smithy.gd")
const Marks := preload("res://src/ui/gun_marks.gd")
const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Controls := preload("res://src/view/controls.gd")
const Cost := preload("res://src/core/cost.gd")
const Players := preload("res://src/actors/players.gd")
enum { GUNS, ROUNDS, CARRIER, FRONT, BACK, SIDES }
const ROWS := ["gun", "load", "vest", "plate_front", "plate_back", "plate_side"]
const TILE := Vector2(126, 74)
const SHORT := 0.5                 # s the price stays red

signal wanted(what: String, x: Variant)
signal clicked(what: String)

var arms: Arms = null
var money := 0
var row := 0
var picks := [0, 0, 0, 0, 0, 0]
var shut_at := -9
var _no := 0.0
var _thumbs: Dictionary = {}
var _drawn := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open(p_arms: Arms) -> void:
	arms = p_arms
	visible = true
	row = GUNS
	queue_redraw()
	clicked.emit("draw")


func shut() -> void:
	if not visible:
		return
	visible = false
	shut_at = Engine.get_process_frames()
	for id: String in _thumbs:
		(_thumbs[id] as SubViewport).queue_free()
	_thumbs.clear()


func done(what: String) -> void:
	if visible:
		clicked.emit({"gun": "rack", "rounds": "mag_in", "carrier": "draw", "plate": "mag_in"}.get(what, "draw"))


func no() -> void:
	_no = SHORT
	if visible:
		clicked.emit("dry")


static func _me() -> int:
	return Players.id_of(Net.my_peer())


## [[id or place, price, can it be bought], ...] of a row.
func goods(r: int) -> Array:
	var t := Plates.table
	var out: Array = []
	match r:
		GUNS:
			for id: String in t.guns:
				out.append([id, int(t.guns[id]) if arms.has(id) == 0 else 0, arms.has(id) == 0])
		ROUNDS:
			for i in Arms.SLOTS:
				if Guns.row(String((arms.carried[i] as Dictionary).get("gun", ""))).get("caliber") != null:
					var b := GunStore.box(arms, i)
					out.append([i, int(b[0]), int(b[1]) > 0])
		CARRIER:
			for c: String in t.sold.colors:
				out.append([c, int(Outfit.pieces[t.sold.piece].price), true])
		_:
			var set_ := GunStore.set_of(_me())
			var full: Array = [r - FRONT] if r != SIDES else [Plates.LEFT, Plates.RIGHT]
			for id: String in t.plates:
				var cost := 0
				var same := true
				for f: int in full:
					cost += Plates.price(set_, f, id)
					same = same and set_[f * 2] == int(t.plates[id].n) and set_[f * 2 + 1] == 100
				out.append([id, 0 if same else cost, not same and GunStore.carries(_me())])
	return out


func buy() -> void:
	var g := goods(row)
	if g.is_empty():
		return
	var x: Array = g[picks[row]]
	if row >= FRONT and not GunStore.carries(_me()):
		row = CARRIER                  # nothing to put it in
		no()
	elif not x[2] or int(x[1]) > money:
		no()
	elif row >= FRONT:
		wanted.emit("plate", [x[0], [row - FRONT] if row != SIDES else [Plates.LEFT, Plates.RIGHT]])
	else:
		wanted.emit(["gun", "rounds", "carrier"][row], x[0])
	queue_redraw()


func _move(by: int, down: int) -> void:
	if down != 0:
		for i in ROWS.size():
			row = posmod(row + down, ROWS.size())
			if not goods(row).is_empty():
				break
	var n := goods(row).size()
	picks[row] = posmod(int(picks[row]) + by, n) if n > 0 else 0
	clicked.emit("tick")
	queue_redraw()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"p_outer"):
		shut()
	elif e.is_action_pressed(&"ui_down", true) or e.is_action_pressed(&"p_back"):
		_move(0, 1)
	elif e.is_action_pressed(&"ui_up", true) or e.is_action_pressed(&"p_forward"):
		_move(0, -1)
	elif e.is_action_pressed(&"ui_right", true) or e.is_action_pressed(&"p_right"):
		_move(1, 0)
	elif e.is_action_pressed(&"ui_left", true) or e.is_action_pressed(&"p_left"):
		_move(-1, 0)
	elif e.is_action_pressed(&"ui_accept") or e.is_action_pressed(&"p_use"):
		buy()
	elif e is InputEventMouseMotion:
		_point((e as InputEventMouseMotion).position, false)
	elif e is InputEventMouseButton and e.is_pressed():
		match (e as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: _point((e as InputEventMouseButton).position, true)
			MOUSE_BUTTON_WHEEL_DOWN: _move(1, 0)
			MOUSE_BUTTON_WHEEL_UP: _move(-1, 0)
	else:
		return
	get_viewport().set_input_as_handled()


func _point(p: Vector2, press: bool) -> void:
	var k := size.y / 720.0
	if press:
		for r in ROWS.size():
			if _mark_box(r, k).has_point(p) and not goods(r).is_empty():
				row = r
				_move(0, 0)
				return
	for i in goods(row).size():
		if _tile_box(i, k).has_point(p):
			if i != picks[row]:
				picks[row] = i
				queue_redraw()
			if press:
				buy()


func _process(delta: float) -> void:
	if not visible:
		return
	_no = maxf(_no - delta, 0.0)
	var now := hash([row, picks, money, _no > 0.0, GunStore.set_of(_me()), GunStore.carries(_me()), arms.carried, size, Controls.pad])
	if now != _drawn:
		_drawn = now
		queue_redraw()


# ------------------------------------------------------------------------------------------------------------- drawing
func _mark_box(r: int, k: float) -> Rect2:
	return Rect2(36.0 * k, size.y - (366.0 - r * 46.0) * k, 44.0 * k, 44.0 * k)


func _tile_box(i: int, k: float) -> Rect2:
	return Rect2((104.0 + i * (TILE.x + 8.0)) * k, size.y - 232.0 * k, TILE.x * k, TILE.y * k)


func _draw() -> void:
	if arms == null:
		return
	var t0 := Cost.begin()
	var k := size.y / 720.0
	draw_rect(Rect2(0, size.y - 392.0 * k, 92.0 * k, 392.0 * k), Color(0.01, 0.015, 0.017, 0.72))
	draw_rect(Rect2(92.0 * k, size.y - 252.0 * k, size.x - 92.0 * k, 252.0 * k), Color(0.01, 0.015, 0.017, 0.72))
	for r in ROWS.size():
		var box := _mark_box(r, k)
		var on := r == row
		if on:
			draw_rect(Rect2(box.position.x - 8.0 * k, box.position.y + 6.0 * k, 3.0 * k, box.size.y - 12.0 * k), Look.GO)
		Marks.draw(self, ROWS[r], box.grow(-8.0 * k), Color(Look.GO if on else Look.INK, 1.0 if on else 0.25 if goods(r).is_empty() or r >= FRONT and not GunStore.carries(_me()) else 0.7))
	var g := goods(row)
	picks[row] = clampi(int(picks[row]), 0, maxi(g.size() - 1, 0))
	for i in g.size():
		_tile(g[i], _tile_box(i, k), i == picks[row], k)
	if not g.is_empty():
		_numbers(g[picks[row]][0], k)
	_carrier(Vector2(size.x - 190.0 * k, size.y - 128.0 * k), k)
	var cash := "$%d" % money
	VFont.draw(self, Vector2(size.x - 36.0 * k - VFont.width(cash, 20.0 * k), 40.0 * k), cash, 20.0 * k, Look.LOW if _no > 0.0 else Look.INK, 2.2 * k)
	var x := 104.0 * k
	for key: Array in ([[["W", "S"], ""], [["A", "D"], ""], [["E"], "BUY"], [["O"], "DONE"]] if not Controls.pad else [[["UP", "DOWN"], ""], [["<", ">"], ""], [["X"], "BUY"], [["B"], "DONE"]]):
		for c: String in key[0]:
			var w := maxf(18.0 * k, VFont.width(c, 9.0 * k) + 10.0 * k)
			draw_rect(Rect2(x, size.y - 40.0 * k, w, 18.0 * k), Look.INK)
			VFont.draw(self, Vector2(x + (w - VFont.width(c, 9.0 * k)) * 0.5, size.y - 35.2 * k), c, 9.0 * k, Color(0.05, 0.07, 0.08), 1.5 * k)
			x += w + 4.0 * k
		VFont.draw(self, Vector2(x + 4.0 * k, size.y - 36.0 * k), key[1], 10.0 * k, Color(Look.INK, 0.9), 1.3 * k)
		x += VFont.width(key[1], 10.0 * k) + 24.0 * k
	Cost.end(&"gun_counter", t0)


func _tile(x: Array, box: Rect2, on: bool, k: float) -> void:
	draw_rect(box, Color(0.10, 0.115, 0.12) if on else Color(0.05, 0.06, 0.065, 0.8))
	var a := 1.0 if on else 0.65
	match row:
		GUNS:
			draw_texture_rect(_thumb(x[0], box.size).get_texture(), box, false, Color(1, 1, 1, a))
			if not x[2]:
				Marks.draw(self, "check", Rect2(box.end - Vector2(24, 24) * k, Vector2(18, 18) * k), Look.GO)
		ROUNDS:
			var c: Dictionary = arms.carried[x[0]]
			draw_texture_rect(_thumb(c.gun, box.size).get_texture(), box, false, Color(1, 1, 1, a * 0.55))
			var n := "+%d" % int(GunStore.box(arms, x[0])[1])
			VFont.draw(self, box.position + Vector2(8, 9) * k, n if x[2] else str(int(c.spare)), 15.0 * k, Color(Look.INK, a), 1.8 * k)
		CARRIER:
			_vest(box.get_center(), box.size.y * 0.8, Outfit.colors[x[0]][1], a)
			if GunStore.carries(_me()) and PackedByteArray(GunStore.piece(x[0])).slice(0, 2) == GunStore.Clothes.wear(_me()).slice(Outfit.ARMOR * 3, Outfit.ARMOR * 3 + 2):
				Marks.draw(self, "check", Rect2(box.end - Vector2(24, 24) * k, Vector2(18, 18) * k), Look.GO)
		_:
			plate(self, box.get_center(), box.size.y * (0.84 if row != SIDES else 0.6), Plates.table.plates[x[0]], 100, a, row == SIDES)
	if on:
		draw_rect(box, Look.GO, false, 1.8 * k)
	if int(x[1]) != 0:
		var far := int(x[1]) > money
		var t := "$%d" % int(x[1]) if int(x[1]) > 0 else "+$%d" % -int(x[1])
		VFont.draw(self, Vector2(box.get_center().x - VFont.width(t, 12.0 * k) * 0.5, box.end.y + 8.0 * k), t, 12.0 * k, Look.LOW if far else Color(Look.INK, a), 1.5 * k)


## What it is worth having for: longer is better.
func _numbers(id: Variant, k: float) -> void:
	var rows: Array = []
	if row >= FRONT:
		var p: Dictionary = Plates.table.plates[id]
		rows = [["shield", float(p.holds) / 17000.0], ["last", sqrt(float(p.takes) / 30000.0)], ["weight", 1.0 - float(p.kg) / 4.4]]
	elif row == GUNS:
		var g := Guns.row(id)
		rows = [["speed", float(g.v0) / 950.0], ["mag", sqrt(float(g.mag) / 60.0)], ["weight", 1.0 - float(g.weight) / 6.5]]
	var x := 104.0 * k
	for r: Array in rows:
		Marks.draw(self, r[0], Rect2(x, size.y - 92.0 * k, 22.0 * k, 22.0 * k), Color(Look.INK, 0.85))
		var bar := Rect2(x + 32.0 * k, size.y - 84.0 * k, 96.0 * k, 5.0 * k)
		draw_rect(bar, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(r[1]), 0.04, 1.0), bar.size.y)), Look.INK)
		x += 160.0 * k


func _thumb(id: String, s: Vector2) -> SubViewport:
	if _thumbs.has(id):
		return _thumbs[id]
	var v := SubViewport.new()
	v.own_world_3d = true
	v.size = Vector2i(s * 1.5)
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	Smithy._light(v, false)
	var env := (v.get_child(0) as WorldEnvironment).environment
	env.tonemap_exposure = 3.2
	env.background_color = Color(0.03, 0.035, 0.04)
	var m := MeshInstance3D.new()
	m.mesh = GunMesh.of(id, PackedByteArray(), true)
	v.add_child(m)
	var box := m.mesh.get_aabb()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var b := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -0.1)
	cam.size = maxf(box.size.y, box.size.z / (s.x / s.y)) * 1.15
	cam.near = 0.01
	cam.transform = Transform3D(b, box.get_center() + b.z * 2.0)
	v.add_child(cam)
	add_child(v)
	_thumbs[id] = v
	return v


func _vest(mid: Vector2, h: float, c: Color, a: float) -> void:
	var u := h / 28.0
	var o := mid - Vector2(14, 14) * u
	c = c.lightened(0.18)
	c.a = a
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2(5, 1), Vector2(9, 1), Vector2(10, 6), Vector2(18, 6), Vector2(19, 1), Vector2(23, 1), Vector2(24, 11), Vector2(26, 14), Vector2(25, 26), Vector2(3, 26), Vector2(2, 14), Vector2(4, 11)]:
		pts.append(o + p * u)
	draw_colored_polygon(pts, c)
	var dark := Color(c.darkened(0.45), a)
	for i in 3:
		draw_rect(Rect2(o + Vector2(5.5 + i * 6.0, 17) * u, Vector2(5, 7) * u), dark)
	draw_line(o + Vector2(7, 9) * u, o + Vector2(21, 9) * u, dark, 1.2 * u)
	draw_line(o + Vector2(7, 12) * u, o + Vector2(21, 12) * u, dark, 1.2 * u)


## Ours, from the front and from the back, with what is in it.
func _carrier(mid: Vector2, k: float) -> void:
	var id := _me()
	if not GunStore.carries(id):
		return
	var set_ := GunStore.set_of(id)
	set_marks(self, mid, 92.0 * k, set_, 1.0, [row - FRONT] if row in [FRONT, BACK] else [Plates.LEFT, Plates.RIGHT] if row == SIDES else [])


## Four plates the way they are worn: ribs, chest, back, ribs. h = how tall the big ones are.
static func set_marks(c: CanvasItem, mid: Vector2, h: float, set_: PackedByteArray, a: float, hot: Array = []) -> void:
	for i in Plates.FACES:
		var side := i >= Plates.LEFT
		var at := mid + Vector2([-0.46, 0.46, -1.2, 1.2][i], 0.12 if side else 0.0) * h
		var tall := h * (0.62 if side else 1.0)
		if set_[i * 2] != 0:
			plate(c, at, tall, Plates.by_n[int(set_[i * 2])], set_[i * 2 + 1], a, side)
		else:
			var line := _shape(at, tall, side)
			line.append(line[0])
			c.draw_polyline(line, Color(Look.INK, 0.35 * a), h * 0.018, true)
		if hot.has(i):
			var line := _shape(at, tall * 1.1, side)
			line.append(line[0])
			c.draw_polyline(line, Color(Look.GO, a), h * 0.022, true)


static func _shape(mid: Vector2, h: float, side: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in ([Vector2(-0.3, -0.5), Vector2(0.3, -0.5), Vector2(0.38, -0.4), Vector2(0.38, 0.4), Vector2(0.3, 0.5), Vector2(-0.3, 0.5), Vector2(-0.38, 0.4), Vector2(-0.38, -0.4)] if side
			else [Vector2(-0.2, -0.5), Vector2(0.2, -0.5), Vector2(0.4, -0.26), Vector2(0.4, 0.46), Vector2(0.36, 0.5), Vector2(-0.36, 0.5), Vector2(-0.4, 0.46), Vector2(-0.4, -0.26)]):
		out.append(mid + p * h)
	return out


## One plate, with the cracks it has by now.
static func plate(c: CanvasItem, mid: Vector2, h: float, p: Dictionary, have: int, a: float, side: bool = false) -> void:
	var look := Color(float(p.look[0]), float(p.look[1]), float(p.look[2]), a)
	var shape := _shape(mid, h, side)
	c.draw_colored_polygon(shape, look.darkened(0.35))
	c.draw_colored_polygon(_shape(mid - Vector2(0.012, 0.018) * h, h * 0.91, side), look)
	c.draw_line(mid + Vector2(-0.30, -0.18) * h, mid + Vector2(-0.30, 0.38) * h, Color(1, 1, 1, 0.22 * a), h * 0.03, true)
	if have >= 97:
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var ink := Color(0.02, 0.02, 0.02, 0.9 * a)
	for n in clampi(ceili((100 - have) / 18.0), 1, 6):
		var at := mid + Vector2(dice.randf_range(-0.22, 0.22), dice.randf_range(-0.22, 0.36)) * h
		c.draw_circle(at, h * 0.035, ink)
		var from := dice.randf() * TAU
		for arm in 4:
			var pts := PackedVector2Array([at])
			var way := from + arm * TAU / 4.0 + dice.randf_range(-0.4, 0.4)
			for s in 3:
				way += dice.randf_range(-0.6, 0.6)
				var next := pts[-1] + Vector2.from_angle(way) * h * dice.randf_range(0.05, 0.11)
				if not Geometry2D.is_point_in_polygon(next, shape):
					break
				pts.append(next)
			if pts.size() > 1:
				c.draw_polyline(pts, ink, h * 0.013, true)
