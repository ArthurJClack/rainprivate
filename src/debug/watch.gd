extends Logger
## Every script error and engine error since it was added with OS.add_logger(), the same ones counted together.
## Engine calls come from any thread.

var count := 0
var _seen: Dictionary = {}         # text -> times
var _lock := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
	if type == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	count += 1
	var text := "%s (%s:%d in %s)" % [rationale if rationale != "" else code, file, line, function]
	_seen[text] = int(_seen.get(text, 0)) + 1
	_lock.unlock()


func list() -> Array:
	_lock.lock()
	var out: Array = []
	for t: String in _seen:
		out.append("%d x %s" % [_seen[t], t])
	_lock.unlock()
	return out
