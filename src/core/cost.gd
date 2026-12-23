extends RefCounted
## What each system costs, in ms a frame. Static, so any script can wrap its work:
##   var t := Cost.begin()
##   ...
##   Cost.end(&"traffic", t)
## Main thread only. Game closes the frame; the F3 overlay and the perf gate read avg() and peak().

const WINDOW := 60

static var _frame: Dictionary = {}     # system -> us this frame
static var _hist: Dictionary = {}      # system -> PackedFloat32Array of ms, a ring of WINDOW frames
static var _at := 0


static func begin() -> int:
	return Time.get_ticks_usec()


static func end(system: StringName, t0: int) -> void:
	_frame[system] = int(_frame.get(system, 0)) + Time.get_ticks_usec() - t0


static func frame_end() -> void:
	for s: StringName in _frame:
		if not _hist.has(s):
			var ring := PackedFloat32Array()
			ring.resize(WINDOW)
			_hist[s] = ring
	for s: StringName in _hist:
		var h: PackedFloat32Array = _hist[s]
		h[_at] = float(_frame.get(s, 0)) / 1000.0
		_hist[s] = h
	_frame.clear()
	_at = (_at + 1) % WINDOW


static func systems() -> Array:
	return _hist.keys()


static func avg(system: StringName) -> float:
	var sum := 0.0
	for v: float in _hist.get(system, PackedFloat32Array()) as PackedFloat32Array:
		sum += v
	return sum / WINDOW


## The last closed frame.
static func last(system: StringName) -> float:
	var h: PackedFloat32Array = _hist.get(system, PackedFloat32Array())
	return h[posmod(_at - 1, WINDOW)] if h.size() > 0 else 0.0


static func peak(system: StringName) -> float:
	var top := 0.0
	for v: float in _hist.get(system, PackedFloat32Array()) as PackedFloat32Array:
		top = maxf(top, v)
	return top


static func reset() -> void:
	_frame.clear()
	_hist.clear()
	_at = 0
