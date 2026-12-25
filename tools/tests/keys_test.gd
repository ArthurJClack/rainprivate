extends "res://tools/tests/test_base.gd"
## The keys do what the prompts say: real key events through data/controls.json, on foot and at the wheel.

const Controls := preload("res://src/view/controls.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Drive := preload("res://src/view/drive.gd")


func _ready() -> void:
	Controls.prepare()
	var c := Controls.new()
	for t: Array in [[KEY_W, Vector2(0, 1)], [KEY_S, Vector2(0, -1)], [KEY_A, Vector2(-1, 0)], [KEY_D, Vector2(1, 0)]]:
		await _key(t[0], true)
		check(c.command().move.is_equal_approx(t[1]), "%s walks %s (%s)" % [OS.get_keycode_string(t[0]), t[1], c.command().move])
		await _key(t[0], false)
	check(c.command().move == Vector2.ZERO, "and nothing keeps walking")
	for t: Array in [[KEY_A, -1.0], [KEY_D, 1.0], [KEY_LEFT, -1.0], [KEY_RIGHT, 1.0]]:
		await _key(t[0], true)
		check(is_equal_approx(Input.get_axis(&"p_steer_left", &"p_steer_right"), t[1]), "%s steers" % OS.get_keycode_string(t[0]))
		await _key(t[0], false)
	for t: Array in [[KEY_Z, "signal_left"], [KEY_C, "signal_right"], [KEY_X, "hazards"]]:
		await _key(t[0], true)
		check(Controls.held(t[1]) and c.command().move == Vector2.ZERO, "%s is %s and doesn't walk" % [OS.get_keycode_string(t[0]), t[1]])
		await _key(t[0], false)
	for a: String in Drive.ACTS:
		check(InputMap.has_action(StringName("p_" + a)), "%s has a key" % a)
	await _pad(c)
	done("KEYS")


## A controller: LB makes other buttons of them, and a button stays what it was when it went down.
func _pad(c: Controls) -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Controls.PATH))
	var none: Array = []
	var twice: Array = []
	for a: String in rows:
		if a == "_schema":
			continue
		var r: Dictionary = rows[a]
		if not r.has("pad") and not r.has("axis") and not r.has("with") and not a in ["walk", "prone", "reload", "holster", "slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]:
			none.append(a)             # those five are on a stick, held B, X, and the wheel
		for w: String in r.get("with", {}):
			for o: String in rows:
				if o != a and o != "_schema" and ((rows[o] as Dictionary).get("with", {}) as Dictionary).get(w, -1) == r.with[w]:
					twice.append([w, a, o])
	check(none.is_empty(), "everything can be done with a controller (%s)" % [none])
	check(twice.is_empty(), "and no button means two things at once (%s)" % [twice])
	Controls.pad = true
	c.update(0.016)
	for t: Array in [[0, "jump", "stash"], [1, "crouch", "outer"], [2, "use", "lamp"], [3, "enter", "drop"], [7, "sprint", "select"], [10, "cover", "social"], [14, "focus", "point"]]:
		await _button(t[0], true)
		check(Controls.held(t[1]) and not Controls.held(t[2]), "button %d is %s" % [t[0], t[1]])
		await _button(t[0], false)
		await _button(9, true)
		await _button(t[0], true)
		check(Controls.held(t[2]) and not Controls.held(t[1]), "and with LB it is %s" % t[2])
		await _button(9, false)
		check(Controls.held(t[2]) and not Controls.held(t[1]), "until it is let go, LB or not")
		await _button(t[0], false)
		check(not Controls.held(t[2]) and not Controls.held(t[1]), "and then it is nothing")
	await _button(2, true)
	await _button(9, true)
	check(Controls.held("use") and not Controls.held("lamp"), "what was down before LB stays what it was")
	await _button(2, false)
	check(Prompts.cap("drop", true) == "Y" and Prompts.cap("enter", true) == "", "while LB is down the prompts say what the buttons are now")
	await _button(9, false)
	check(Prompts.cap("drop", true) == "LB+Y" and Prompts.cap("drop", true, true) == "L1+triangle" and Prompts.cap("enter", true) == "Y" and Prompts.cap("drop", false) == "G", "and both buttons when it isn't")
	c.riding = true
	c.update(0.016)
	await _button(9, true)
	await _button(3, true)
	check(Controls.held("stash") and not Controls.held("enter") and not Controls.held("drop"), "at the wheel it is the glovebox")
	await _button(3, false)
	await _button(0, true)
	check(Controls.held("gear_up") and Controls.held("clutch"), "LB is still the clutch, with the gears next to it")
	await _button(0, false)
	await _button(9, false)
	c.riding = false
	c.update(0.016)
	# B that shuts something doesn't make us crouch.
	Controls.away = true
	await _button(1, true)
	Controls.away = false
	check(not Controls.held("crouch"), "the button that shut a menu does nothing else")
	await _button(1, false)
	await _button(1, true)
	check(Controls.held("crouch"), "until the next time")
	await _button(1, false)
	# Talking: LB and RB held, and the d-pad says it.
	await _button(9, true)
	await _button(10, true)
	Controls.choosing = Controls.held("social")
	await _button(12, true)
	check(Controls.held("social") and Controls.held("say_3") and not Controls.held("sling") and not Controls.held("thumbs_up"), "the d-pad picks what to say")
	await _button(12, false)
	await _button(10, false)
	await _button(9, false)
	Controls.choosing = false
	Controls.pad = false


func _button(b: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _input(e: InputEvent) -> void:
	Controls.notice(e)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame
