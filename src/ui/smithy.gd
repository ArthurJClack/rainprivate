extends Control
## The gunsmith: the gun itself in the middle, and under it one symbol for each place something goes. Left and right pick
## the place, up and down the part, and it is on the gun at once. What sits on a rail slides: Q and E, or drag it. Hold
## the right mouse button to look through the sights. Away from a bench only sliding and setting the distance is left.
## No words but the ones beside buttons. src/combat/smith.gd has the last word on what fits.

const Kit := preload("res://src/combat/kit.gd")
const Guns := preload("res://src/combat/guns.gd")
const GunMesh := preload("res://src/view/gun_mesh.gd")
const GunRig := preload("res://src/view/gun_rig.gd")
const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Marks := preload("res://src/ui/gun_marks.gd")
const Controls := preload("res://src/view/controls.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Cost := preload("res://src/core/cost.gd")
const KITS := ["", "close", "far", "quiet"]
const TILE := 74.0
const SPOT := 46.0                 # between two places on the bar
const SAY_AFTER := 0.25            # s without a change until the host hears of it
const BOARDS := [[0.0, 25.0], [-3.4, 50.0], [4.6, 100.0], [-1.6, 10.0]]      # what one can aim at through the sights: x, m away

signal wanted(slot: int, gun: String, kit: PackedByteArray)      # this is what it should be
signal clicked(what: String)

var gun := ""
var slot := 0
var kit := PackedByteArray()
var bench := false                 # may parts be changed here?
var spots: Array = []              # which places there are: Kit.SLOTS, "front", "zero"
var at := 0
var shut_at := -9
var peek := 0.0                    # 0 beside the gun .. 1 behind the sights
var _view := SubViewport.new()
var _cam := Camera3D.new()
var _rig: GunRig = null
var _picture := TextureRect.new()
var _turn := Vector2(0.16, 0.10)
var _near := 1.0
var _drag := ""                    # "turn", "slide"
var _wait := -1.0
var _thumbs: Dictionary = {}       # part -> SubViewport
var _held := {}                    # -1 or 1 while a slide key is down: s until the next step


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_view.add_child(_cam)
	_cam.near = 0.08
	_cam.far = 400.0
	_light(_view, true)
	_picture.texture = _view.get_texture()
	_picture.show_behind_parent = true
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)
	_build_far()


static func _light(to: Node, big: bool) -> void:
	var w := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.055, 0.065, 0.07) if big else Color(0.10, 0.115, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.74, 0.86)
	e.ambient_light_energy = 1.7
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.7
	w.environment = e
	to.add_child(w)
	for l: Array in [[Vector3(-48, 35, 0), 3.4, Color(1.0, 0.93, 0.82)], [Vector3(-15, 200, 0), 2.6, Color(0.7, 0.85, 1.0)]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		to.add_child(d)


## Boards at known distances, for looking through the sights.
func _build_far() -> void:
	var floor_ := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(60, 300)
	floor_.mesh = p
	floor_.position = Vector3(0, -1.5, -160)
	floor_.material_override = _flat(Color(0.20, 0.21, 0.21))
	_view.add_child(floor_)
	for b: Array in BOARDS:
		for part: Array in [[Vector3(0.55, 0.75, 0.03), Vector3(0, 0, 0), Color(0.62, 0.52, 0.38)], [Vector3(0.24, 0.24, 0.032), Vector3(0, 0.08, 0), Color(0.85, 0.85, 0.8)], [Vector3(0.08, 0.08, 0.034), Vector3(0, 0.08, 0), Color(0.75, 0.12, 0.06)], [Vector3(0.06, 1.1, 0.03), Vector3(0, -0.9, -0.02), Color(0.2, 0.15, 0.1)]]:
			var m := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = part[0]
			m.mesh = box
			m.position = Vector3(float(b[0]), 0.0, -float(b[1])) + (part[1] as Vector3)
			m.material_override = _flat(part[2])
			_view.add_child(m)


static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


# ------------------------------------------------------------------------------------------------------------- in and out
func open(p_slot: int, p_gun: String, p_kit: PackedByteArray, p_bench: bool) -> void:
	slot = p_slot
	gun = p_gun
	bench = p_bench
	kit = p_kit.duplicate() if not p_kit.is_empty() else Kit.blank()
	visible = true
	at = 0
	peek = 0.0
	_drag = ""
	_wait = -1.0
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_again()
	clicked.emit("draw")


func shut() -> void:
	if not visible:
		return
	_say()
	visible = false
	shut_at = Engine.get_process_frames()
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _rig != null:
		_rig.queue_free()
		_rig = null
	for id: String in _thumbs:
		if _thumbs[id] != null:
			(_thumbs[id] as SubViewport).queue_free()
	_thumbs.clear()


func _say() -> void:
	if _wait >= 0.0:
		_wait = -1.0
		wanted.emit(slot, gun, kit)


func _change(k: PackedByteArray, sound: String) -> void:
	if k == kit:
		return
	kit = k
	_wait = SAY_AFTER
	clicked.emit(sound)
	_again()


func _again() -> void:
	var was := String(spots[at]) if at < spots.size() else ""
	spots = places()
	at = maxi(spots.find(was), 0)
	var zoomed := _rig.magnify if _rig != null else 0
	if _rig != null:
		_rig.free()
	_rig = GunRig.new(gun, kit)
	_rig.turn(zoomed)
	_view.add_child(_rig)
	queue_redraw()


## What can be changed on this gun, here.
func places() -> Array:
	var out: Array = []
	for s: String in Kit.SLOTS:
		if (bench and Kit.choices(gun, s).size() > 1) or (s in Kit.MOVES and Kit.notches(gun, kit, s) > 0):
			out.append(s)
		if s == "sight" and Kit.notches(gun, kit, "front") > 0:
			out.append("front")
	out.append("zero")
	return out


func _what() -> String:
	return String(spots[at])


func _slides() -> bool:
	return _what() in Kit.MOVES and Kit.notches(gun, kit, _what()) > 0


# ------------------------------------------------------------------------------------------------------------- hands
func _go(by: int) -> void:
	at = posmod(at + by, spots.size())
	clicked.emit("tick")
	queue_redraw()


func _other(by: int) -> void:
	if _what() == "zero":
		var n := Kit.zeros.find(Kit.zero(gun, kit, float(Guns._base[gun].zero)))
		n = clampi((n if n >= 0 else 0) - by, 0, Kit.zeros.size() - 1)
		var k := kit.duplicate()
		k[Kit.ZERO] = n + 1
		_change(k, "tick")
	elif _what() != "front" and bench:
		var c := Kit.choices(gun, _what())
		_change(Kit.with(gun, kit, _what(), c[posmod(c.find(Kit.part_in(gun, kit, _what())) + by, c.size())]), "mag_in")


func _slide(by: int) -> void:
	if _slides():
		_change(Kit.slid(gun, kit, _what(), Kit.notch(gun, kit, _what()) + by), "tick")


func _whole(which: String) -> void:
	if bench:
		var k := Kit.named(gun, which)
		k[Kit.ZERO] = kit[Kit.ZERO]
		_change(k, "rack")


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"p_smith"):
		shut()
	elif e.is_action_pressed(&"ui_right", true) or e.is_action_pressed(&"p_right"):
		_go(1)
	elif e.is_action_pressed(&"ui_left", true) or e.is_action_pressed(&"p_left"):
		_go(-1)
	elif e.is_action_pressed(&"ui_down", true) or e.is_action_pressed(&"p_back"):
		_other(1)
	elif e.is_action_pressed(&"ui_up", true) or e.is_action_pressed(&"p_forward"):
		_other(-1)
	elif e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).physical_keycode >= KEY_1 and (e as InputEventKey).physical_keycode < KEY_1 + KITS.size():
		var which: String = KITS[(e as InputEventKey).physical_keycode - KEY_1]
		if which == "" or (Kit.guns[gun].kits as Dictionary).has(which):
			_whole(which)
	elif e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		if _drag == "turn":
			_turn = Vector2(wrapf(_turn.x + m.relative.x * 0.006, -PI, PI), clampf(_turn.y + m.relative.y * 0.005, -1.2, 1.4))
		elif _drag == "slide":
			_put(m.position)
	elif e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			_drag = ""
			if b.pressed:
				_press(b.position)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel(1)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(-1)
	else:
		return
	get_viewport().set_input_as_handled()


func _wheel(by: int) -> void:
	if peek > 0.5:
		if _rig.turn(by):
			clicked.emit("tick")
	else:
		_near = clampf(_near - by * 0.08, 0.45, 1.3)


func _press(p: Vector2) -> void:
	var k := _k()
	for i in spots.size():
		if _spot_box(i, k).has_point(p):
			_go(i - at)
			return
	var c := _tiles()
	for i in c.size():
		if _tile_box(i, c.size(), k).has_point(p):
			_change(Kit.with(gun, kit, _what(), c[i]), "mag_in")
			return
	for i in KITS.size():
		if _kit_box(i, k).has_point(p):
			_whole(KITS[i])
			return
	if _slides() and peek < 0.1:
		var a := _on_rail(0)
		var b := _on_rail(Kit.notches(gun, kit, _what()))
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 22.0 * k:
			_drag = "slide"
			_put(p)
			return
	_drag = "turn"


## Drags what is picked along its rail to under the pointer.
func _put(p: Vector2) -> void:
	var n := Kit.notches(gun, kit, _what())
	var a := _on_rail(0)
	var way := _on_rail(n) - a
	if way.length() > 1.0:
		_slide(clampi(roundi((p - a).dot(way) / way.length_squared() * n), 0, n) - Kit.notch(gun, kit, _what()))


func _process(delta: float) -> void:
	if not visible:
		return
	if _wait >= 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_wait = 0.0
			_say()
	for d: int in [-1, 1]:
		var down := Input.is_physical_key_pressed(KEY_Q if d < 0 else KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER if d < 0 else JOY_BUTTON_RIGHT_SHOULDER)
		if not down:
			_held.erase(d)
		elif not _held.has(d):
			_held[d] = 0.32
			_slide(d)
		else:
			_held[d] -= delta
			if _held[d] <= 0.0:
				_held[d] = 0.07
				_slide(d)
	_turn.x = wrapf(_turn.x + Input.get_axis(&"p_look_left", &"p_look_right") * 2.4 * delta, -PI, PI)
	var through := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.get_action_strength(&"p_aim") > 0.5
	peek = move_toward(peek, 1.0 if through else 0.0, delta / 0.28)
	_place_camera()
	queue_redraw()


func _place_camera() -> void:
	var sz := Vector2i(size)
	if _view.size != sz and sz.x > 8:
		_view.size = sz
	var g := _rig.g
	var tail := float(g.muzzle[2])
	var long := String(g.slot) == "long"
	var back := 0.36 if long else 0.06
	var mid := Vector3(0, 0.03 if long else 0.02, (tail + back) * 0.5)
	var wide := (back - tail) * 0.5 + 0.05
	var r := Basis(Vector3.UP, PI * 0.5 + _turn.x) * Basis(Vector3.RIGHT, -_turn.y)
	var far := maxf(wide / tan(deg_to_rad(15.0)) / (size.x / maxf(size.y, 1.0) * 0.6), 0.13 / tan(deg_to_rad(15.0)) / 0.62) * _near
	var side := Transform3D(r, mid + r.z * far - r.y * far * 0.035)
	var s := smoothstep(0.0, 1.0, peek)
	var behind := Transform3D(Basis(), Vector3(0, float(g.sight.y), float(g.sight.eye)))
	_cam.transform = side if s == 0.0 else Transform3D(Basis(side.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, s)), side.origin.lerp(behind.origin, s))
	_cam.fov = lerpf(30.0, 72.0 * lerpf(1.0, float(g.zoom), 1.0), s)
	_rig.look(peek)
	_rig.settle()


# ------------------------------------------------------------------------------------------------------------- drawing
func _k() -> float:
	return size.y / 720.0


func _spot_box(i: int, k: float) -> Rect2:
	var w := spots.size() * SPOT * k
	return Rect2(size.x * 0.5 - w * 0.5 + i * SPOT * k, size.y - 104.0 * k, SPOT * k, 40.0 * k)


func _tile_box(i: int, n: int, k: float) -> Rect2:
	var w := minf(TILE, 900.0 / maxf(n, 1.0))
	return Rect2(size.x * 0.5 - n * w * 0.5 * k + i * w * k + 3.0 * k, size.y - 166.0 * k, (w - 6.0) * k, 48.0 * k)


func _kit_box(i: int, k: float) -> Rect2:
	return Rect2(40.0 * k, (250.0 + i * 46.0) * k, 78.0 * k, 38.0 * k)


func _tiles() -> Array:
	return Kit.choices(gun, _what()) if bench and not _what() in ["front", "zero"] else []


## Where a groove of the rail is on screen.
func _on_rail(n: int) -> Vector2:
	var r := Kit.reach(gun, kit, _what())
	var s := Kit.slot(gun, "sight" if _what() == "front" else _what())
	var up := 0.0 if _what() == "under" else 0.004
	return _cam.unproject_position(Vector3(float(s.get("x", 0.0)), float(s.at[0]) + up, r.x - n * Kit.NOTCH)) * size / Vector2(_view.size)


func _draw() -> void:
	if not visible or _rig == null:
		return
	var t0 := Cost.begin()
	var k := _k()
	var fade := 1.0 - smoothstep(0.0, 0.5, peek)
	if fade > 0.02:
		draw_rect(Rect2(0, size.y - 178.0 * k, size.x, 178.0 * k), Color(0.01, 0.015, 0.017, 0.55 * fade))
		_draw_spots(k, fade)
		_draw_tiles(k, fade)
		_draw_numbers(k, fade)
		if bench:
			for i in KITS.size():
				if KITS[i] != "" and not (Kit.guns[gun].kits as Dictionary).has(KITS[i]):
					continue
				var r := _kit_box(i, k)
				var on := _same(Kit.named(gun, KITS[i]))
				draw_rect(r, Color(Look.DARK, 0.5 * fade))
				_cap(str(i + 1), r.position + Vector2(8, 10) * k, k, fade)
				Marks.draw(self, "kit_" + (KITS[i] if KITS[i] != "" else "own"), Rect2(r.position + Vector2(38, 5) * k, Vector2(28, 28) * k), Color(Look.GO if on else Look.INK, fade))
		if _slides():
			_draw_rail(k, fade)
	_draw_keys(k, fade)
	Cost.end(&"smithy", t0)


func _same(b: PackedByteArray) -> bool:
	for i in Kit.SLOTS.size():
		if b[i] != kit[i]:
			return false
	return true


func _draw_spots(k: float, a: float) -> void:
	for i in spots.size():
		var r := _spot_box(i, k)
		var hot := i == at
		if hot:
			draw_rect(Rect2(r.position.x + 5.0 * k, r.end.y + 1.0 * k, r.size.x - 10.0 * k, 2.5 * k), Color(Look.GO, a))
		var own := i >= spots.size() or String(spots[i]) in ["front", "zero"] or kit[Kit.SLOTS.find(spots[i])] == 0
		Marks.draw(self, spots[i], Rect2(r.position + Vector2(9, 6) * k, Vector2(28, 28) * k), Color(Look.GO if hot else Look.INK, a * (1.0 if hot else 0.5 if own else 0.85)))
	if _what() == "zero":
		var t := "%d M" % int(Kit.zero(gun, kit, float(Guns._base[gun].zero)))
		var h := 26.0 * k
		VFont.draw(self, Vector2(size.x * 0.5 - VFont.width(t, h) * 0.5, size.y - 152.0 * k), t, h, Color(Look.INK, a), 2.6 * k)


func _draw_tiles(k: float, a: float) -> void:
	var c := _tiles()
	var now := Kit.part_in(gun, kit, _what()) if not c.is_empty() else ""
	for i in c.size():
		var r := _tile_box(i, c.size(), k)
		var on := String(c[i]) == now
		draw_rect(r, Color(0.10, 0.115, 0.12, a) if on else Color(0.05, 0.06, 0.065, 0.8 * a))
		var p: Dictionary = Kit.parts[c[i]]
		var in_ := r.grow(-4.0 * k)
		if _what() in ["load", "trigger"]:
			Marks.part(self, String(c[i]), p, in_, Color(Look.INK, a * (1.0 if on else 0.65)))
		elif _thumb(c[i]) != null:
			draw_texture_rect((_thumbs[c[i]] as SubViewport).get_texture(), r, false, Color(1, 1, 1, a * (1.0 if on else 0.6)))
		else:
			Marks.draw(self, "none" if String(c[i]) == "none" else "kit_own", Rect2(in_.get_center() - Vector2(12, 12) * k, Vector2(24, 24) * k), Color(Look.INK, 0.5 * a))
		if on:
			draw_rect(r, Color(Look.GO, a), false, 1.8 * k)


## A small picture of a part; null where it has no shape of its own.
func _thumb(id: String) -> SubViewport:
	if _thumbs.has(id):
		return _thumbs[id]
	var p: Dictionary = Kit.parts[id]
	var boxes: Array = (p.get("parts", []) as Array).map(func(b: Array) -> Array: return ["", Vector3.ZERO, b])
	if boxes.is_empty():
		_thumbs[id] = null
		return null
	var v := SubViewport.new()
	v.own_world_3d = true
	v.size = Vector2i(Vector2(TILE - 6.0, 48.0) * _k() * 1.5)
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	_light(v, false)
	(v.get_child(0) as WorldEnvironment).environment.tonemap_exposure = 4.0
	(v.get_child(0) as WorldEnvironment).environment.background_color = Color(0.03, 0.035, 0.04)
	var m := MeshInstance3D.new()
	m.mesh = GunMesh._sew(boxes, GunMesh.SIDES)
	v.add_child(m)
	var box := m.mesh.get_aabb()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var b := Basis(Vector3.UP, PI * 0.5 + 0.38) * Basis(Vector3.RIGHT, -0.22)
	var aspect := float(v.size.x) / v.size.y
	cam.size = maxf(maxf(box.size.y, box.size.z / aspect * 0.95), 0.03) * 1.25
	cam.near = 0.01
	cam.transform = Transform3D(b, box.get_center() + b.z * 2.0)
	v.add_child(cam)
	add_child(v)
	_thumbs[id] = v
	return v


## The grooves, and where in them it sits.
func _draw_rail(k: float, a: float) -> void:
	var n := Kit.notches(gun, kit, _what())
	var here := Kit.notch(gun, kit, _what())
	for i in n + 1:
		var p := _on_rail(i)
		var on := i == here
		draw_line(p - Vector2(0, 5.0 if on else 3.0) * k, p + Vector2(0, 5.0 if on else 3.0) * k, Color(Look.GO if on else Look.INK, a * (1.0 if on else 0.45)), (3.0 if on else 1.4) * k)
	var h := _on_rail(here)
	for s: float in [-1.0, 1.0]:
		var to := (_on_rail(n) - _on_rail(0)).normalized() * s
		if (s < 0.0 and here > 0) or (s > 0.0 and here < n):
			var tip := h + to * 17.0 * k
			var wing := to.orthogonal() * 4.5 * k
			draw_colored_polygon(PackedVector2Array([tip, tip - to * 6.0 * k + wing, tip - to * 6.0 * k - wing]), Color(Look.GO, a))


## Longer is better, always; the thin mark is the gun as it came.
func _draw_numbers(k: float, a: float) -> void:
	var g := _rig.g
	var own := Guns.row(gun)
	var x := size.x - 232.0 * k
	var y := 214.0 * k
	for row: Array in _numbers(g, own):
		Marks.draw(self, row[0], Rect2(x, y, 24.0 * k, 24.0 * k), Color(Look.INK, a * 0.85))
		var bar := Rect2(x + 36.0 * k, y + 9.5 * k, 104.0 * k, 5.0 * k)
		draw_rect(bar, Color(1, 1, 1, 0.12 * a))
		var now := clampf(float(row[2]), 0.03, 1.0)
		var was := clampf(float(row[3]), 0.03, 1.0)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(now, was), bar.size.y)), Color(Look.INK, a))
		if absf(now - was) > 0.004:
			draw_rect(Rect2(bar.position.x + bar.size.x * minf(now, was), bar.position.y, bar.size.x * absf(now - was), bar.size.y), Color(Look.GO, a) if now > was else Color(Look.LOW, 0.55 * a))
		draw_rect(Rect2(bar.position.x + bar.size.x * was - 0.7 * k, bar.position.y - 3.0 * k, 1.4 * k, bar.size.y + 6.0 * k), Color(Look.INK, 0.8 * a))
		VFont.draw(self, Vector2(bar.end.x + 12.0 * k, y + 6.0 * k), row[1], 11.0 * k, Color(Look.INK, a), 1.4 * k)
		y += 34.0 * k


## [symbol, what it says, how good it is now 0 .. 1, how good it was]
static func _numbers(g: Dictionary, own: Dictionary) -> Array:
	var kick := func(r: Dictionary) -> float: return 1.0 - sqrt(Vector2(float(r.kick[0]), float(r.kick[1])).length() / 5.5)
	var up := func(r: Dictionary) -> float: return (0.13 + 0.03 * float(r.weight)) * float(r.quick)
	var cone := func(r: Dictionary) -> float: return float(r.aim) + float(r.cal.spread_deg)
	return [
		["recoil", "%.1f" % float(g.kick[0]), kick.call(g), kick.call(own)],
		["steady", "%.1f" % (cone.call(g) * 17.45), 1.0 - sqrt(cone.call(g) / 3.0), 1.0 - sqrt(cone.call(own) / 3.0)],
		["quick", "%d" % roundi(up.call(g) * 1000.0), 1.3 - up.call(g) / 0.32, 1.3 - up.call(own) / 0.32],
		["speed", "%d" % roundi(float(g.v0)), float(g.v0) / 950.0, float(own.v0) / 950.0],
		["loud", "%d" % roundi(float(g.loud)), 1.0 - float(g.loud) / 1500.0, 1.0 - float(own.loud) / 1500.0],
		["weight", "%.1f" % float(g.weight), 1.0 - float(g.weight) / 6.5, 1.0 - float(own.weight) / 6.5],
		["mag", "%d" % int(g.mag), sqrt(float(g.mag) / 60.0), sqrt(float(own.mag) / 60.0)]]


func _cap(t: String, p: Vector2, k: float, a: float) -> float:
	var w := maxf(18.0 * k, VFont.width(t, 9.0 * k) + 10.0 * k)
	draw_rect(Rect2(p, Vector2(w, 18.0 * k)), Color(Look.INK, a))
	VFont.draw(self, p + Vector2((w - VFont.width(t, 9.0 * k)) * 0.5, 4.8 * k), t, 9.0 * k, Color(0.05, 0.07, 0.08, a), 1.5 * k)
	return w


## The only words there are.
func _draw_keys(k: float, a: float) -> void:
	var list: Array = []
	if peek < 0.5:
		list.append([["A", "D"] if not Controls.pad else ["<", ">"], ""])
		if (bench and _what() != "front") or _what() == "zero":
			list.append([["W", "S"] if not Controls.pad else ["UP", "DOWN"], ""])
		if _slides():
			list.append([["Q", "E"] if not Controls.pad else ["LB", "RB"], "Slide"])
		list.append([["RMB"] if not Controls.pad else ["LT"], "Sights"])
		list.append([["T"] if not Controls.pad else ["B"], "Done"])
	elif _rig.scope() and (_rig.g.sight.mags as Array).size() > 1:
		list.append([["WHEEL"], "%dx" % int(_rig.times())])
		a = 1.0
	var w := 0.0
	for pass_ in 2:
		var x := size.x * 0.5 - w * 0.5
		var from := x
		for item: Array in list:
			for c: String in item[0]:
				if pass_ == 1:
					_cap(c, Vector2(x, size.y - 38.0 * k), k, a)
				x += maxf(18.0 * k, VFont.width(c, 9.0 * k) + 10.0 * k) + 4.0 * k
			if item[1] != "":
				if pass_ == 1:
					VFont.draw(self, Vector2(x + 4.0 * k, size.y - 34.0 * k), String(item[1]).to_upper(), 10.0 * k, Color(Look.INK, 0.9 * a), 1.3 * k)
				x += VFont.width(String(item[1]).to_upper(), 10.0 * k) + 4.0 * k
			x += 22.0 * k
		w = x - from - 22.0 * k
