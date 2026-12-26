extends RefCounted
## Keys, mouse and pad to a body's commands. The actions come from data/controls.json. Crouch: tap to go down and up,
## hold it for prone. Sprint while crouched is a crouch-run; jump always stands you up.

const Cmd := preload("res://src/actors/cmd.gd")
const PATH := "res://data/controls.json"
const HOLD := 0.38                 # s of crouch that means prone
const GESTURES := ["", "wave", "point", "thumbs_up", "shrug"]
const PHONE_HAS := ["fire", "aim", "next", "last"]
const PHONE_PAD := ["wave", "point", "thumbs_up", "shrug", "say_1", "say_2", "say_3", "say_4", "sling", "mask", "focus", "lights", "signal_left", "signal_right", "hazards", "gear_up", "engine", "jump", "crouch"]
const DPAD := ["sling", "mask", "focus"]      # on a pad these share it with what one says, and with the lights of a car
const CHOOSES := ["phone", "lights", "signal_left", "signal_right", "hop"]      # these too, while there is something to pick with it
const LAYER := JOY_BUTTON_LEFT_SHOULDER       # held, the other buttons mean something else: `with` in data/controls.json
const PHONE_KEYS := {"throttle": KEY_UP, "brake": KEY_DOWN, "steer_left": KEY_LEFT, "steer_right": KEY_RIGHT}
const READS := 5                   # gestures nobody presses a button for: src/actors/body.gd
const CALLS := 6
const PAD_SPEED := 2.9             # rad/s at full stick

static var pad := false           # the last thing touched was a controller
static var phone := false          # it is in our hand: the wheel, the mouse buttons, the arrows and the d-pad are its own
static var dpad_taken := false
static var choosing := false      # the d-pad picks from a list on screen, or what to say to someone
static var where := "foot"        # which row of `with` counts now: foot, aim, car, seat, or "" for none
static var _with: Dictionary = {}  # where -> {pad button: action}
static var _plain: Dictionary = {} # action -> its own pad button
static var _taken: Dictionary = {} # pad button that is down -> what it is until it is let go, "" = nothing any more
static var _was_away := false
static var _names: PackedStringArray = []
static var changed := 0             # times a key was moved: whoever keeps their names looks again

var yaw := 0.0
var pitch := 0.0
var stance := 0
var first_person := false
var shoulder := 1.0
var slot := 0                      # the gun wanted in hand: Arms.Slot
var _nod := 0                      # a gesture that goes with what we said
var _nod_t := 0.0                  # s of it left
var offering := false               # to someone, who can be offered a job: that button gets us into no car
var talking := false                # to someone: 1 to 5 and the d-pad are what to say
static var away := false           # a menu is open: nothing we press means anything out there
var calling := false               # the phone is at our ear
var cannon := false                # at the wheel of a fire engine: FIRE is the one on its roof
var passenger := false             # not at the wheel: a hand free for a gun
var aiming := false                # a gun, on foot
var riding := false                # in a car: only looking around, and getting out
var mapping := false               # the big map is open: the mouse and the right stick move its cross, hands do nothing
var cross := Vector2.ZERO          # px it moved since last asked
var wheel := false                 # held open
var masking := false               # the mask button is held: the same wheel, for what is over our face
var _mask_for := 0.0
var wheel_at := Vector2.ZERO       # where the pointer is on it, length up to 1
var target := Vector3.INF          # world: what the crosshair is on
var barrel := Callable()           # () -> where our bullets start, world
var help := Vector3.ZERO           # from src/view/assist.gd: yaw and pitch to add, and how much to slow the stick
var use_loads := false             # the use button on a pad has nothing to use here
var _push := Vector2.ZERO          # recoil still to come, radians
var _owe := Vector2.ZERO           # and to be given back
var _quiet := 9.0                  # s since the last shot
var _down := 0.0
var _gone_prone := false


static func prepare() -> void:
	if not _names.is_empty():
		return
	_bind()


## After a key was moved.
static func again() -> void:
	_bind()
	changed += 1


## data/controls.json, and over it the keys the player moved.
static func _bind() -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	rows.erase("_schema")
	_names.clear()
	_with.clear()
	_plain.clear()
	for b in JOY_BUTTON_SDL_MAX:
		var act := StringName("pad_%d" % b)
		if not InputMap.has_action(act):
			var e := InputEventJoypadButton.new()
			e.device = -1
			e.button_index = b as JoyButton
			InputMap.add_action(act)
			InputMap.action_add_event(act, e)
	for a: String in rows:
		var row: Dictionary = rows[a]
		var action := StringName("p_" + a)
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.2)
		_names.append(a)
		var own := Settings.key(a)
		if own.begins_with("k"):
			_add_key(action, int(own.substr(1)) as Key)
		elif own.begins_with("m"):
			_add_mouse(action, int(own.substr(1)))
		else:
			for k: String in row.get("key", []):
				_add_key(action, OS.find_keycode_from_string(k))
			for m: float in row.get("mouse", []):
				_add_mouse(action, int(m))
		for p: float in row.get("pad", []):
			var e := InputEventJoypadButton.new()
			e.device = -1
			e.button_index = int(p) as JoyButton
			InputMap.action_add_event(action, e)
			_plain[a] = int(p)
		var with: Dictionary = row.get("with", {})
		for w: String in with:
			(_with.get_or_add(w, {}) as Dictionary)[int(with[w])] = a
		if row.has("axis"):
			var e := InputEventJoypadMotion.new()
			e.device = -1
			e.axis = int(row.axis[0]) as JoyAxis
			e.axis_value = float(row.axis[1])
			InputMap.action_add_event(action, e)


static func _add_key(action: StringName, code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	InputMap.action_add_event(action, e)


static func _add_mouse(action: StringName, button: int) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button as MouseButton
	InputMap.action_add_event(action, e)


## What is on it, in words for the options.
static func name_of(a: String) -> String:
	prepare()
	var out: PackedStringArray = []
	for e: InputEvent in InputMap.action_get_events(StringName("p_" + a)):
		if e is InputEventKey:
			out.append(OS.get_keycode_string((e as InputEventKey).physical_keycode).to_upper())
		elif e is InputEventMouseButton:
			out.append(String({1: "LEFT MOUSE", 2: "RIGHT MOUSE", 3: "MIDDLE MOUSE"}.get((e as InputEventMouseButton).button_index, "MOUSE %d" % (e as InputEventMouseButton).button_index)))
	return " OR ".join(out)


## Every input event: which device the prompts talk about.
static func notice(e: InputEvent) -> void:
	if e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() > 4.0):
		pad = false
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.4):
		pad = true
	if e is InputEventJoypadButton:
		var b := int((e as InputEventJoypadButton).button_index)
		if not e.is_pressed():
			_taken.erase(b)
		elif away or where == "map" and b == JOY_BUTTON_B:      # it closes something, and that is all it does
			_taken[b] = ""
		elif layered() and with_of(b) != "" and not (choosing and b >= JOY_BUTTON_DPAD_UP and b <= JOY_BUTTON_DPAD_RIGHT):
			_taken[b] = with_of(b)


static func layered() -> bool:
	return Input.is_action_pressed(StringName("pad_%d" % LAYER))


## What a pad button means together with LB.
static func with_of(b: int) -> String:
	for w: String in [where, "foot"] if where == "aim" else [where]:
		if (_with.get(w, {}) as Dictionary).has(b):
			return _with[w][b]
	return ""


## The pad button of an action, and if it goes with LB: [button, true], [-1, false] where it has none.
static func button_of(a: String) -> Array:
	if _plain.has(a):
		return [_plain[a], false]
	for w: String in [where, "foot", "aim", "car", "seat"]:
		var row: Dictionary = _with.get(w, {})
		if row.find_key(a) != null:
			return [int(row.find_key(a)), true]
	return [-1, false]


## Down, or only just now: with its own button, or with LB and another.
static func _on(a: String, fresh: bool) -> bool:
	for b: int in _taken:
		if _taken[b] == a:
			var act := StringName("pad_%d" % b)
			return Input.is_action_just_pressed(act) if fresh else Input.is_action_pressed(act)
	var name_ := StringName("p_" + a)
	if _plain.has(a) and _taken.has(_plain[a]) and Input.is_action_pressed(StringName("pad_%d" % int(_plain[a]))):
		return false
	return Input.is_action_just_pressed(name_) if fresh else Input.is_action_pressed(name_)


## The arrows belong to the phone while it is out, and to the car again after that.
static func arrows(ours: bool) -> void:
	phone = not ours
	for a: String in PHONE_KEYS:
		var act := StringName("p_" + a)
		if not InputMap.has_action(act):
			return
		if Settings.key(a) != "":       # the player put it somewhere else, the arrows aren't in the way
			continue
		var e := InputEventKey.new()
		e.physical_keycode = PHONE_KEYS[a]
		if not ours:
			InputMap.action_erase_event(act, e)
		elif not InputMap.action_has_event(act, e):
			InputMap.action_add_event(act, e)


static func _ours(a: String) -> bool:
	return not away and not (pad and dpad_taken and a in DPAD) and not (pad and choosing and (a in DPAD or a in CHOOSES)) and not (phone and (a in PHONE_HAS or pad and a in PHONE_PAD))


func nod(gesture: int) -> void:
	_nod = gesture
	_nod_t = 1.1 if gesture != 0 else 0.0


static func held(a: String) -> bool:
	return _ours(a) and _on(a, false)


static func hit(a: String) -> bool:
	return _ours(a) and _on(a, true)


## The first key of an action, for prompts.
static func key_of(a: String) -> String:
	for e: InputEvent in InputMap.action_get_events(StringName("p_" + a)):
		if e is InputEventKey:
			return OS.get_keycode_string((e as InputEventKey).physical_keycode).to_upper()
	return ""


func mouse(by: Vector2, zoom: float) -> void:
	if away:
		return
	if mapping:
		cross += by
		return
	if wheel or masking:
		wheel_at = (wheel_at + by * 0.012).limit_length(1.0)
		return
	zoom *= float(Settings.value("aim/mouse")) * (float(Settings.value("aim/scoped")) if held("aim") and not riding else 1.0)
	if bool(Settings.value("aim/invert")):
		by.y = -by.y
	yaw = wrapf(yaw - by.x * 0.0022 * zoom, -PI, PI)
	_owe.y = maxf(_owe.y - maxf(by.y, 0.0) * 0.0022 * zoom, 0.0)     # pulled down by hand: nothing left to give back
	pitch = clampf(pitch - by.y * 0.0022 * zoom, -1.45, 1.4)


## Every frame.
func update(delta: float) -> void:
	for b in JOY_BUTTON_SDL_MAX:       # menus keep what is pressed in them to themselves, so notice() doesn't hear of it
		if not Input.is_action_pressed(StringName("pad_%d" % b)):
			_taken.erase(b)
		elif _was_away and not _taken.has(b):
			_taken[b] = ""
	_was_away = away
	var stick := Input.get_vector(&"p_look_left", &"p_look_right", &"p_look_up", &"p_look_down", 0.12)
	if away:
		stick = Vector2.ZERO
	stick *= stick.length()            # finer in the middle
	if mapping:
		cross += stick * 700.0 * delta
		stick = Vector2.ZERO
	where = "map" if mapping else ("" if phone else (("seat" if passenger else "car") if riding else ("aim" if aiming else "foot")))
	wheel = held("wheel") and not riding and not mapping and not phone and not held("social")
	dpad_taken = talking or riding
	if held("mask") and not mapping and not phone:
		if _mask_for == 0.0:
			wheel_at = Vector2.ZERO
		_mask_for += delta
		masking = _mask_for > 0.22
	if (wheel or masking) and stick.length() > 0.3:
		wheel_at = stick.normalized()
	if wheel or masking:
		stick = Vector2.ZERO
	stick *= 1.0 - help.z
	if stick != Vector2.ZERO:
		yaw = wrapf(yaw + help.x, -PI, PI)
		pitch = clampf(pitch + help.y, -1.45, 1.4)
	_recoil(delta)
	stick *= float(Settings.value("aim/pad"))
	if bool(Settings.value("aim/pad_invert")):
		stick.y = -stick.y
	yaw = wrapf(yaw - stick.x * PAD_SPEED * delta, -PI, PI)
	pitch = clampf(pitch - stick.y * PAD_SPEED * 0.7 * delta, -1.45, 1.4)
	if hit("view"):
		first_person = not first_person
	if riding:
		stance = 0
		return
	if hit("shoulder"):
		shoulder = -shoulder
	if hit("prone"):
		stance = 0 if stance == 2 else 2
	if held("crouch"):
		_down += delta
		if _down > HOLD and not _gone_prone:
			_gone_prone = true
			stance = 2
	elif _down > 0.0:
		if not _gone_prone:
			stance = 1 if stance == 0 else 0
		_down = 0.0
		_gone_prone = false


## right and up, degrees.
func kick(by: Vector2) -> void:
	_push += Vector2(deg_to_rad(by.x), deg_to_rad(by.y))
	_quiet = 0.0


## Up fast, and part of the way back once the shooting stops.
func _recoil(delta: float) -> void:
	_quiet += delta
	var now := _push * (1.0 - exp(-45.0 * delta))
	_push -= now
	_owe += now * 0.6
	var back := _owe * (1.0 - exp(-7.0 * delta)) if _quiet > 0.09 else Vector2.ZERO
	_owe -= back
	yaw = wrapf(yaw - now.x + back.x, -PI, PI)
	pitch = clampf(pitch + now.y - back.y, -1.45, 1.4)


## The mask button came up again: -2 = not now, -1 = that was a tap (or nothing was picked), else the place on its wheel.
func mask_let_go(places: int) -> int:
	if _mask_for == 0.0 or held("mask"):
		return -2
	var was := masking
	masking = false
	_mask_for = 0.0
	var at := wheel_slot(places) if was else -1
	return at if at >= 0 or not was else -2


## Which place on the wheel the pointer is at, or -1 in the middle. Clockwise from the top.
func wheel_slot(places: int) -> int:
	return posmod(roundi((wheel_at.angle() + PI * 0.5) / TAU * places), places) if wheel_at.length() > 0.35 else -1


## The command for one physics step.
func command() -> Cmd:
	var c := Cmd.new()
	c.move = Input.get_vector(&"p_left", &"p_right", &"p_back", &"p_forward") if not away else Vector2.ZERO
	c.yaw = yaw
	c.pitch = pitch
	if riding:
		c.aim_yaw = yaw
		c.aim_pitch = pitch
		c.slot = slot
		c.buttons = (Cmd.B.ENTER if held("enter") and not offering else 0) | (Cmd.B.FIRST if first_person else 0)
		if passenger and not phone and not wheel and not mapping:      # out of the window
			c.buttons |= Cmd.B.AIM if held("aim") else 0
			c.hands |= (Cmd.H.FIRE if held("fire") else 0) | (Cmd.H.RELOAD if held("reload") else 0)
			_point(c)
		elif cannon and not phone and not wheel and not mapping and held("fire"):
			c.hands |= Cmd.H.FIRE
		c.gesture = _with_phone()
		return c
	for a: Array in [["sprint", Cmd.B.SPRINT], ["jump", Cmd.B.JUMP], ["use", Cmd.B.USE], ["cover", Cmd.B.COVER], ["aim", Cmd.B.AIM], ["enter", Cmd.B.ENTER], ["walk", Cmd.B.WALK]]:
		if held(a[0]) and not (offering and a[0] == "enter"):
			c.buttons |= int(a[1])
	if first_person:
		c.buttons |= Cmd.B.FIRST
	if stance != 0 and hit("jump"):
		stance = 0
	if mapping:
		c.buttons &= Cmd.B.SPRINT | Cmd.B.WALK | Cmd.B.FIRST
	c.stance = stance
	c.slot = slot
	if not wheel and not mapping:
		for a: Array in [["fire", Cmd.H.FIRE], ["reload", Cmd.H.RELOAD], ["drop", Cmd.H.DROP], ["sling", Cmd.H.SLING], ["select", Cmd.H.SELECT], ["lamp", Cmd.H.LIGHT]]:
			if held(a[0]):
				c.hands |= int(a[1])
		if use_loads and not away and Input.is_joy_button_pressed(0, JOY_BUTTON_X) and not _taken.has(JOY_BUTTON_X):
			c.hands |= Cmd.H.RELOAD
	c.aim_yaw = yaw
	c.aim_pitch = pitch
	_point(c)
	for g in range(1, GESTURES.size()):
		if held(GESTURES[g]) and not (pad and (talking or choosing)):
			c.gesture = g
	if _nod_t > 0.0:
		_nod_t -= 1.0 / 60.0
		if c.gesture == 0:
			c.gesture = _nod
	if phone:
		c.buttons &= ~(Cmd.B.SPRINT | Cmd.B.AIM)
		c.slot = 0
		c.hands = 0
		c.gesture = _with_phone()
	return c


## The gun at what the crosshair is on.
func _point(c: Cmd) -> void:
	if target != Vector3.INF and barrel.is_valid():
		var d: Vector3 = target - (barrel.call() as Vector3)
		if d.length() > 1.0:
			c.aim_yaw = atan2(-d.x, -d.z)
			c.aim_pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _with_phone() -> int:
	return 0 if not phone else CALLS if calling else READS
