extends Control
## The phone in the corner: it comes up when it is taken out, and takes the keys that belong to it. While it is away, what comes
## in lies there as a card for a moment. The glass is a picture of its own (`glass()`), which the phone in our character's hand
## shows as well. src/phone/shell.gd, docs/systems/phone.md
##
## Arrows or the wheel go through it, the left button or Enter presses, the right one or Backspace goes back, the phone's own
## key puts it away. Walking, driving and looking around go on as always.

const Shell := preload("res://src/phone/shell.gd")
const Phone := preload("res://src/phone/phone.gd")
const Screen := preload("res://src/ui/phone_screen.gd")
const Look := preload("res://src/ui/look.gd")
const Controls := preload("res://src/view/controls.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Cost := preload("res://src/core/cost.gd")
const RIM := 8.0                   # of the case around the glass
const RATE := 22050

signal opened(on: bool)

var shell := Shell.new()
var screen := Screen.new()
var aside := 0.0                   # units from the right edge that belong to somebody else: the car's dials
var _view := SubViewport.new()
var _up := 0.0                     # 0 away .. 1 in hand
var _dirty := true
var _since := 0.0
var _sound := AudioStreamPlayer.new()
var _made: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.transparent_bg = false
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.gui_disable_input = true
	add_child(_view)
	_view.add_child(screen)
	screen.shell = shell
	_sound.bus = &"SFX"
	add_child(_sound)
	_made = {"buzz": _buzz(), "tap": _tap()}
	shell.moved.connect(func() -> void: _dirty = true)


func setup(phone: Phone) -> void:
	shell.setup(phone)
	phone.buzzed.connect(func(_a: String, _b: String, _c: String, _d: Array) -> void: _play("buzz", -11.0))


func glass() -> Texture2D:
	return _view.get_texture()


func on() -> bool:
	return shell.on


func calling() -> bool:
	return shell.on and shell.app == "burnr" and not shell.stack.is_empty() and String(shell.stack[-1][0]) == "call"


func writing() -> bool:
	return not shell.typing.is_empty()


func take() -> void:
	shell.take()
	Controls.arrows(false)
	_play("tap", -14.0)
	opened.emit(true)


func put_away() -> void:
	if shell.on:
		shell.put_away()
		Controls.arrows(true)
		opened.emit(false)


func _exit_tree() -> void:
	Controls.arrows(true)


## Every frame. at: ours on the map; marks and way: src/view/lookout.gd.
func tell(delta: float, at: Vector2, marks: Array, way: PackedVector2Array) -> void:
	shell.step(delta)
	_up = move_toward(_up, 1.0 if shell.on else 0.0, delta * 5.0)
	_since += delta
	if _up <= 0.0:
		if _dirty:
			_dirty = false
			queue_redraw()
		return
	var k := roundf(Look.k(self) * 100.0) / 100.0
	if screen.k != k or screen.size.x < 10.0:
		screen.k = k
		_view.size = Vector2i((Vector2(Screen.WIDE, Screen.TALL) * k).round())
		screen.size = _view.size
		_dirty = true
	if _since > 1.0 and shell.on:      # distances, the time, who is open
		_since = 0.0
		if shell.typing.is_empty():
			shell.refresh()
	screen.center = at
	screen.marks = marks
	screen.way = way
	if screen.step(delta) or _dirty:
		_dirty = false
		screen.queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func _draw() -> void:
	var k := Look.k(self)
	if _up > 0.0:
		var glass_ := Vector2(_view.size)
		var case := glass_ + Vector2(RIM, RIM) * 2.0 * k
		var u := smoothstep(0.0, 1.0, _up)
		var at := Vector2(size.x - (22.0 + aside) * k - case.x, size.y - (case.y + 18.0 * k) * u).round()
		_plate(Rect2(at, case), Color(0.025, 0.03, 0.035), 16.0 * k)
		draw_texture(_view.get_texture(), at + Vector2(RIM, RIM) * k)
		return
	var n := shell.fresh()
	if n.is_empty() or bool(n.seen):
		return
	var f := ThemeDB.fallback_font
	var wide := 262.0 * k
	var px := roundi(12.0 * k)
	var h := f.get_multiline_string_size(String(n.text), HORIZONTAL_ALIGNMENT_LEFT, wide - 26.0 * k, px, 4).y
	var at := Vector2(size.x - wide - 24.0 * k, 128.0 * k)
	_plate(Rect2(at, Vector2(wide, 38.0 * k + h)), Color(0.055, 0.065, 0.075, 0.92), 10.0 * k)
	draw_circle(at + Vector2(16, 16) * k, 4.5 * k, Color(String(Phone.table()[n.app].color)))
	draw_string(f, at + Vector2(27, 20) * k, String(n.title), HORIZONTAL_ALIGNMENT_LEFT, wide - 70.0 * k, px, Color.WHITE)
	draw_string(f, at + Vector2(0, 20) * k, Prompts.cap("phone", Controls.pad), HORIZONTAL_ALIGNMENT_RIGHT, wide - 13.0 * k, px, Look.GO)
	draw_multiline_string(f, at + Vector2(13, 38) * k, String(n.text), HORIZONTAL_ALIGNMENT_LEFT, wide - 26.0 * k, px, 4, Color(0.86, 0.88, 0.9))


func _plate(r: Rect2, col: Color, round_: float) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(roundi(round_))
	s.border_color = Color(0.32, 0.35, 0.38)
	s.set_border_width_all(maxi(roundi(Look.k(self) * 1.2), 1))
	draw_style_box(s, r)


# -------------------------------------------------------------------------------------------------------------------- keys
func _input(e: InputEvent) -> void:
	if not shell.on:
		return
	if e is InputEventKey:
		_key(e)
	elif e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if not b.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
		if b.pressed:
			match b.button_index:
				MOUSE_BUTTON_LEFT: _press()
				MOUSE_BUTTON_RIGHT: _back()
				MOUSE_BUTTON_WHEEL_UP: _move(0, -1) if shell.app != "" else _move(-1, 0)
				MOUSE_BUTTON_WHEEL_DOWN: _move(0, 1) if shell.app != "" else _move(1, 0)
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and (e as InputEventJoypadButton).pressed:
		var writing := not shell.typing.is_empty()
		match (e as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_UP when writing: shell.roll(1)
			JOY_BUTTON_DPAD_DOWN when writing: shell.roll(-1)
			JOY_BUTTON_DPAD_RIGHT when writing: shell.letter("e" if String(shell.typing.text) != "" else "E")
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_X when writing: shell.rub_out()
			JOY_BUTTON_Y when writing: shell.letter(" ")
			JOY_BUTTON_DPAD_UP: _move(0, -1)
			JOY_BUTTON_DPAD_DOWN: _move(0, 1)
			JOY_BUTTON_DPAD_LEFT: _move(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: _move(1, 0)
			JOY_BUTTON_A: _press()
			JOY_BUTTON_B: _back()
			_: return
		get_viewport().set_input_as_handled()


func _key(e: InputEventKey) -> void:
	var writing := not shell.typing.is_empty()
	if not e.pressed:
		return
	match e.keycode if e.keycode != KEY_NONE else e.physical_keycode:
		KEY_UP: _move(0, -1)
		KEY_DOWN: _move(0, 1)
		KEY_LEFT: _move(-1, 0)
		KEY_RIGHT: _move(1, 0)
		KEY_ENTER, KEY_KP_ENTER: _press()
		KEY_BACKSPACE:
			if writing:
				shell.rub_out()
			else:
				_back()
		KEY_ESCAPE:
			if writing:
				shell.back()
			else:
				put_away()
		_:
			if not writing:
				return
			if e.unicode >= 32:
				shell.letter(char(e.unicode))
	get_viewport().set_input_as_handled()


func _move(x: int, y: int) -> void:
	shell.move(x, y)
	_play("tap", -22.0)


func _press() -> void:
	shell.choose()
	_play("tap", -15.0)


func _back() -> void:
	if not shell.back():
		put_away()


# ------------------------------------------------------------------------------------------------------------------- sound
func _play(what: String, db: float) -> void:
	_sound.stream = _made[what]
	_sound.volume_db = db
	_sound.play()


static func _wave(x: PackedFloat32Array) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(x.size() * 2)
	for i in x.size():
		b.encode_s16(i * 2, clampi(roundi(x[i] * 32000.0), -32767, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	return w


## Two short shakes on a table.
static func _buzz() -> AudioStreamWAV:
	var x := PackedFloat32Array()
	x.resize(roundi(RATE * 0.46))
	for i in x.size():
		var t := float(i) / RATE
		var u := t if t < 0.2 else t - 0.24
		var on := smoothstep(0.0, 0.02, u) * (1.0 - smoothstep(0.15, 0.19, u)) if u >= 0.0 else 0.0
		x[i] = on * (0.5 * sin(TAU * 158.0 * t) + 0.28 * sin(TAU * 316.0 * t + 0.6) + 0.14 * sin(TAU * 791.0 * t))
	return _wave(x)


static func _tap() -> AudioStreamWAV:
	var x := PackedFloat32Array()
	x.resize(roundi(RATE * 0.03))
	for i in x.size():
		var t := float(i) / RATE
		x[i] = 0.8 * exp(-t * 260.0) * sin(TAU * 1500.0 * t)
	return _wave(x)
