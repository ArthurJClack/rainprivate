extends Node
## `Rainshadow-game.exe -- --check`: walks an exported build into the waterfront and says if it got there. The release
## workflow won't publish a build that doesn't print BUILD_CHECK OK. Does nothing without that argument.

const Native := preload("res://src/vehicles/car/native/native.gd")
const Voices := preload("res://src/view/voices.gd")
const FLAG := "--check"
const MAP := "waterfront"
const FRAMES := 120                # played after the map opens
const LIMIT := 240.0               # seconds, the first map build included

var _left := FRAMES
var _t := 0.0


static func wanted() -> bool:
	return OS.get_cmdline_user_args().has(FLAG)


func _process(delta: float) -> void:
	_t += delta
	var s := get_tree().current_scene
	if s != null and s.scene_file_path == Game.PLAY and Game.state != null and Streamer.running():
		_left -= 1
	if _left <= 0 and Native.raw() == null:
		_end("FAIL: the cars' library isn't in this build", 1)
	elif _left <= 0 and not Voices.works():
		_end("FAIL: the sound library isn't in this build", 1)
	elif _left <= 0:
		_end("OK %s after %.1f s" % [MAP, _t], 0)
	elif _t > LIMIT:
		_end("FAIL: %s never opened" % MAP, 1)


func _end(line: String, code: int) -> void:
	print("BUILD_CHECK " + line)
	set_process(false)
	Game.close_world()
	get_tree().quit(code)
