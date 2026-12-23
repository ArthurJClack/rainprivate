extends "res://tools/tests/test_base.gd"
## The keys do what the prompts say: real key events through data/controls.json, on foot and at the wheel.

const Controls := preload("res://src/view/controls.gd")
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
	done("KEYS")


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame
