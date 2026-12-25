extends Control
## The small pictures of src/view/feeds.gd down the right side: what the cameras that see us see, and under them the crew's body
## cam, or that one large. Signs instead of words: which kind it is, whether it shows a face, whether it goes to the police.
## And our own plate over the dash, only when there is something about it: a reader ahead, what it made of us, a plate gone.
## docs/systems/cameras.md

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Feeds := preload("res://src/view/feeds.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Life := preload("res://src/vehicles/life/life.gd")
const Police := preload("res://src/police/police.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Cost := preload("res://src/core/cost.gd")
const INK := Look.INK
const RED := Color(1.0, 0.28, 0.2)
const SHOP := Color(1.0, 0.62, 0.16)
const CITY := Color(0.42, 0.70, 1.0)
const READER := Color(0.80, 0.50, 1.0)
const PAPER := Color(0.93, 0.93, 0.88)
const WIDE := 168.0                # units of a picture
const TALL := 126.0
const TOP := 150.0
const EDGE := 26.0
const GAP := 8.0
const CALM := 0.85                 # how large they are while nobody is after us
const STAYS := 3.2                 # s the plate is shown after it changed
const MPH := 2.236936

var feeds: Feeds = null
var calm := true
var watchers := 0                  # of the crew, who look through ours
var mate := ""                     # whose we look through
var aside := 0.0                   # units the column moves to the left, for the phone
var _pics: Array[TextureRect] = []
var _over: Control
var _size := CALM
var _big := 0.0
var _plate: Array = []             # [what it says, how it is, is a reader near, mph for it, are we fast enough, what it made of us]
var _plate_t := 0.0                # s it stays yet
var _was := ""
var _car := 0
var _drawn: Array = []
var _drew := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_paint)
	add_child(_over)


func setup(p_feeds: Feeds) -> void:
	feeds = p_feeds
	for s in feeds.slots:
		var t := TextureRect.new()
		t.texture = s.tex
		t.material = s.mat
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.visible = false
		add_child(t)
		move_child(t, 0)
		_pics.append(t)


## r: the car we sit in at the wheel, or null. next: Cameras.ahead() for it.
func tell(delta: float, r: Cars.Row, next: Dictionary) -> void:
	if feeds == null:
		return
	_tell_plate(delta, r, next)
	_size = move_toward(_size, CALM if calm else 1.0, delta * 1.5)
	_big = move_toward(_big, 1.0 if feeds.big and feeds.slots[0].kind != "" else 0.0, delta * 5.0)
	var k := Look.k(self)
	var y := TOP * k
	for i: int in [1, 2, 0]:
		var s := feeds.slots[i]
		var t := _pics[i]
		t.visible = s.kind != "" and s.shown > 0.0
		if not t.visible:
			continue
		if t.texture != s.tex:
			t.texture = s.tex
		var wide := Vector2(WIDE, TALL) * k * (_size if i != 0 else 1.0)
		var at := Vector2(size.x - EDGE * k - aside * k - wide.x + (1.0 - smoothstep(0.0, 1.0, s.shown)) * 24.0 * k, y)
		if i == 0 and _big > 0.0:
			var all := Vector2(size.y * 0.64 * 4.0 / 3.0, size.y * 0.64)
			at = at.lerp((size - all) * 0.5, smoothstep(0.0, 1.0, _big))
			wide = wide.lerp(all, smoothstep(0.0, 1.0, _big))
		t.position = at.round()
		t.size = wide.round()
		y += (wide.y + GAP * k) * minf(s.shown * 2.0, 1.0) * (1.0 if i != 0 else 1.0 - _big)
	var blink := fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.55
	var now := [feeds.made if _pics.any(func(t: TextureRect) -> bool: return t.visible) else 0, blink if feeds.slots.any(func(s: Feeds.Slot) -> bool: return s.kind != "") else false, watchers, _plate if _plate_t > 0.0 else [], _plate_t < 0.3, size, _big, _pics.map(func(t: TextureRect) -> Variant: return t.position if t.visible else null)]
	if now != _drawn:
		_drawn = now
		_drew += 1
		_over.queue_redraw()


## Nothing of it is there most of the time.
func _tell_plate(delta: float, r: Cars.Row, next: Dictionary) -> void:
	_plate_t = maxf(_plate_t - delta, 0.0)
	if r == null or Cars.Models.pedal(r.model) or Cars.Models.boat(r.model):
		_plate_t = 0.0 if r == null else _plate_t
		_was = ""
		_car = 0
		return
	var how := "ok"
	if int(r.life.get("p", 0)) == Life.GONE:
		how = "none"
	elif int(r.life.get("h", 0)) != 0:
		how = "away"
	elif not Life.legible(r):
		how = "dirty"
	var made := feeds.cameras.read if feeds.cameras != null and feeds.cameras.read_by >= 0 else Cameras.Read.NONE
	var quick := float(next.get("quick", 0.0))
	var state := "%s %d %s" % [how, made, not next.is_empty()]
	if _car != r.id:                   # just got in: only if there is something wrong with it
		_car = r.id
		_was = state
		if how != "ok":
			_plate_t = STAYS
	elif state != _was:
		if not (made == Cameras.Read.NONE and next.is_empty() and _was.begins_with(how + " ")):
			_plate_t = STAYS
		_was = state
	if not next.is_empty():
		_plate_t = maxf(_plate_t, 0.4)
	_plate = [Dossier.plate_of(int(Dossier.other.get(r.id, r.id))), how, not next.is_empty(), ceili(quick * MPH / 5.0) * 5, Vector2(r.vel.x, r.vel.z).length() > quick and not next.is_empty(), made]


# ------------------------------------------------------------------------------------------------------------- drawn over
func _paint() -> void:
	if feeds == null:
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	for i in feeds.slots.size():
		var s := feeds.slots[i]
		if _pics[i].visible:
			_frame(s, Rect2(_pics[i].position, _pics[i].size), k, i == 0)
	if watchers > 0:
		var at := Vector2(size.x - (EDGE + 11.0) * k, (TOP - 17.0) * k)
		_eye(at, 9.0 * k, Look.GO)
		if watchers > 1:
			VFont.draw(_over, at + Vector2(-26.0 * k, -5.0 * k), str(watchers), 10.0 * k, Look.GO, 1.5 * k)
	if _plate_t > 0.0 and not _plate.is_empty():
		_plate_chip(k)
	Cost.end(&"hud", t0)


static func color_of(s: Feeds.Slot) -> Color:
	return {"shop": SHOP, "reader": READER, "mate": Look.GO, "wire": Look.GO, "phone": INK, "air": RED}.get(s.kind, CITY)


func _frame(s: Feeds.Slot, r: Rect2, k: float, ours: bool) -> void:
	var a := s.shown
	var c := Color(color_of(s), a)
	var thin := maxf(1.0, 1.2 * k)
	_over.draw_rect(r.grow(thin), Color(0, 0, 0, 0.55 * a), false, thin * 2.0)
	# A line of its color on the side: which kind, at a glance.
	_over.draw_rect(Rect2(r.position + Vector2(-3.0 * k, 0), Vector2(2.4 * k, r.size.y)), c)
	var u := k * clampf(r.size.x / (WIDE * k), 0.7, 1.5)
	if not s.held and _drawn[1]:
		_over.draw_circle(r.position + Vector2(9, 9) * u, 3.0 * u, Color(RED, a))
	_sign(s.kind, r.position + Vector2(r.size.x - 13.0 * u, 11.0 * u), u, c)
	if s.dead:
		return
	if ours:
		var h := 8.0 * u
		VFont.draw(_over, r.position + Vector2(8.0 * u, r.size.y - 16.0 * u), mate.to_upper().left(16), h, Color(INK, a), 1.3 * u)
		return
	if s.sends:                        # and it is with the police
		_waves(r.position + Vector2(r.size.x - 30.0 * u, 13.0 * u), u, Color(INK, 0.9 * a))
	if s.spot.size.x > 0.0:
		var b := Rect2(r.position + s.spot.position * r.size, s.spot.size * r.size)
		var least := Vector2(12, 16) * u
		if b.size.x < least.x or b.size.y < least.y:
			b = Rect2(b.get_center() - b.size.max(least) * 0.5, b.size.max(least))
		b = b.intersection(r.grow(-3.0 * u))
		if b.size.x > 2.0:
			var known := not s.hidden and s.kind != "reader" or s.kind == "reader" and s.note == Cameras.Read.YES
			_corners(b, Color(RED if known else INK, a), maxf(1.0, 1.4 * u))
	if s.kind == "reader":
		_verdict(s.note, r, u, a)
	elif not s.hidden:
		_head(r.position + Vector2(13.0 * u, r.size.y - 13.0 * u), u, Color(RED, a), false)
	else:
		_head(r.position + Vector2(13.0 * u, r.size.y - 13.0 * u), u, Color(INK, a), true)


func _corners(b: Rect2, c: Color, w: float) -> void:
	var n := minf(b.size.x, b.size.y) * 0.28
	var p := PackedVector2Array()
	for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var at := b.position + b.size * q
		p.append_array([at, at + Vector2(n * (1.0 - 2.0 * q.x), 0), at, at + Vector2(0, n * (1.0 - 2.0 * q.y))])
	_over.draw_multiline(p, c, w)


## What took the picture.
func _sign(kind: String, m: Vector2, u: float, c: Color) -> void:
	match kind:
		"shop", "wall":
			_over.draw_rect(Rect2(m + Vector2(-7, -4) * u, Vector2(11, 7) * u), c)
			_over.draw_colored_polygon(PackedVector2Array([m + Vector2(4, -2) * u, m + Vector2(8, -4) * u, m + Vector2(8, 3) * u, m + Vector2(4, 1) * u]), c)
			_over.draw_line(m + Vector2(-2, 3) * u, m + Vector2(-2, 7) * u, c, 1.8 * u)
		"city":
			_over.draw_rect(Rect2(m + Vector2(-7, -6) * u, Vector2(14, 3) * u), c)
			_over.draw_arc(m + Vector2(0, -2) * u, 5.4 * u, 0.0, PI, 12, c, 2.4 * u)
			_over.draw_circle(m + Vector2(0, 0.4) * u, 1.8 * u, c)
		"reader":
			_over.draw_rect(Rect2(m + Vector2(-8, -5) * u, Vector2(16, 10) * u), c, false, 1.6 * u)
			for q in 3:
				_over.draw_line(m + Vector2(-4 + q * 4, -2) * u, m + Vector2(-4 + q * 4, 2) * u, c, 1.6 * u)
		"air":
			_over.draw_line(m + Vector2(-8, -5) * u, m + Vector2(6, -5) * u, c, 1.6 * u)
			_over.draw_circle(m + Vector2(-1, 0) * u, 3.6 * u, c)
			_over.draw_line(m, m + Vector2(8, -1) * u, c, 1.8 * u)
			_over.draw_line(m + Vector2(8, -4) * u, m + Vector2(8, 2) * u, c, 1.6 * u)
		"phone":
			_over.draw_rect(Rect2(m + Vector2(-4, -7) * u, Vector2(8, 13) * u), c, false, 1.6 * u)
			_over.draw_circle(m + Vector2(0, -3.6) * u, 1.4 * u, c)
		_:
			_eye(m, 7.0 * u, c)


func _eye(m: Vector2, r: float, c: Color) -> void:
	var p := PackedVector2Array()
	for i in 17:
		var x := -1.0 + i / 8.0 if i < 9 else 1.0 - (i - 8) / 8.0
		p.append(m + Vector2(x, (1.0 - x * x) * (-0.62 if i < 9 else 0.62)) * r)
	_over.draw_polyline(p, c, maxf(1.0, r * 0.17))
	_over.draw_circle(m, r * 0.32, c)


## Going out over the air.
func _waves(m: Vector2, u: float, c: Color) -> void:
	_over.draw_circle(m + Vector2(0, 2) * u, 1.5 * u, c)
	for i in 2:
		_over.draw_arc(m + Vector2(0, 2) * u, (4.0 + 3.4 * i) * u, -PI * 0.78, -PI * 0.22, 8, c, 1.4 * u)


## A face they have, or one they don't: crossed out.
func _head(m: Vector2, u: float, c: Color, hidden: bool) -> void:
	_over.draw_circle(m + Vector2(0, -2.5) * u, 3.4 * u, c)
	_over.draw_arc(m + Vector2(0, 7.5) * u, 6.0 * u, -PI * 0.88, -PI * 0.12, 10, c, 2.6 * u)
	if hidden:
		_over.draw_line(m + Vector2(-7, 6) * u, m + Vector2(7, -7) * u, Color(0, 0, 0, c.a * 0.8), 4.0 * u)
		_over.draw_line(m + Vector2(-7, 6) * u, m + Vector2(7, -7) * u, c, 1.7 * u)


## What a reader has: the plate, a smear, or nothing to read.
func _verdict(note: int, r: Rect2, u: float, a: float) -> void:
	var b := Rect2(r.position + Vector2(r.size.x * 0.5 - 28.0 * u, r.size.y - 22.0 * u), Vector2(56, 16) * u)
	match note:
		Cameras.Read.YES:
			_card(b, String(_plate[0]) if not _plate.is_empty() else "", Color(PAPER, a), Color(0.75, 0.08, 0.05, a), u)
		Cameras.Read.FAST:
			for i in 5:
				_over.draw_rect(Rect2(b.position + Vector2(-9.0 + i * 5.0, 2.0 + i % 2) * u, b.size - Vector2(8, 4 + i % 3) * u), Color(PAPER, a * 0.17))
		_:
			_dashes(b, Color(INK, a), u)


func _card(b: Rect2, tag: String, paper: Color, ink: Color, u: float) -> void:
	_over.draw_rect(b, paper)
	_over.draw_rect(b.grow(-1.2 * u), Color(ink, ink.a * 0.55), false, maxf(1.0, 0.9 * u))
	var h := b.size.y * 0.5
	h = minf(h, floorf(h * (b.size.x - 9.0 * u) / maxf(VFont.width(tag, h), 1.0)))
	VFont.draw(_over, (b.get_center() - Vector2(VFont.width(tag, h), h) * 0.5).round(), tag, h, ink, 1.5 * u)


## Where one would be.
func _dashes(b: Rect2, c: Color, u: float) -> void:
	var p := PackedVector2Array()
	for e: Array in [[b.position, Vector2(b.size.x, 0)], [b.position + Vector2(b.size.x, 0), Vector2(0, b.size.y)], [b.end, Vector2(-b.size.x, 0)], [b.position + Vector2(0, b.size.y), Vector2(0, -b.size.y)]]:
		var n := maxi(roundi((e[1] as Vector2).length() / (6.0 * u)), 2)
		for i in n:
			p.append((e[0] as Vector2) + (e[1] as Vector2) * ((i + 0.15) / n))
			p.append((e[0] as Vector2) + (e[1] as Vector2) * ((i + 0.7) / n))
	_over.draw_multiline(p, c, maxf(1.0, 1.4 * u))


## Ours, over the dash.
func _plate_chip(k: float) -> void:
	var a := minf(_plate_t / 0.3, 1.0)
	var u := 1.25 * k
	var b := Rect2(Vector2(size.x * 0.5 - 32.0 * u, size.y - 170.0 * k), Vector2(64, 19) * u)
	var how := String(_plate[1])
	var got := int(_plate[5])
	var ink := Color(0.1, 0.16, 0.3, a)
	if got == Cameras.Read.YES:
		ink = Color(0.8, 0.06, 0.04, a)
		_over.draw_rect(b.grow(3.0 * u), Color(RED, 0.35 * a))
	if how in ["none", "away"]:
		_over.draw_rect(b, Color(0, 0, 0, 0.45 * a))
		_dashes(b, Color(INK, a), u)
	else:
		_card(b, String(_plate[0]), Color(PAPER.lerp(Color(0.30, 0.22, 0.13), 0.75 if how == "dirty" else 0.0), a), ink, u)
		if how == "dirty":
			for i in 7:
				_over.draw_circle(b.position + Vector2(fposmod(i * 23.7, 56.0) + 2.0, fposmod(i * 11.3, 15.0) + 2.0) * u, (1.6 + i % 3) * u, Color(0.2, 0.14, 0.08, 0.8 * a))
	if not bool(_plate[2]):
		return
	# A reader ahead: how fast is too fast for it.
	var m := b.position + Vector2(b.size.x + 15.0 * u, b.size.y * 0.5)
	var good := bool(_plate[4]) or how != "ok"
	var c := Color(Look.GO if good else READER, a)
	_sign("reader", m, u, c)
	if how == "ok":
		VFont.draw(_over, m + Vector2(14.0 * u, -5.5 * u), str(_plate[3]), 11.0 * u, c, 1.7 * u)
		if good:
			_over.draw_line(m + Vector2(-10, 7) * u, m + Vector2(10, -7) * u, c, 1.8 * u)
