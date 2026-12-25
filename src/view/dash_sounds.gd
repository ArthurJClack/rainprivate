extends Node
## What a dash can be heard doing: the relay of the turn signals, and a chime when a lamp comes on that one should look at.
## Made here, a little different for every model. src/view/play.gd tells it every frame.

const Readings := preload("res://src/ui/dash/readings.gd")
const Models := preload("res://src/vehicles/models.gd")
const RATE := 22050
const LOOK_AT := ["fuel", "charge", "oil", "temp", "battery", "engine", "flat", "gearbox", "trunk"]
const QUIET := 6.0                 # s between two chimes

var clicks := 0                    # for tests
var chimes := 0
var _relay := AudioStreamPlayer.new()
var _chime := AudioStreamPlayer.new()
var _made: Dictionary = {}         # model -> [tick, tock, chime]
var _was: Dictionary = {}
var _blinks := false
var _car := 0
var _wait := 0.0


func _ready() -> void:
	for p: AudioStreamPlayer in [_relay, _chime]:
		p.bus = &"SFX"
		add_child(p)
	_relay.volume_db = -17.0
	_chime.volume_db = -16.0


## id: the car we drive, 0 for none.
func tell(delta: float, id: int, model: String, reads: Readings) -> void:
	_wait = maxf(_wait - delta, 0.0)
	if id == 0 or Models.pedal(model):
		_car = 0
		return
	if not _made.has(model):
		var by := 0.88 + (absi(hash(model)) % 100) * 0.0025
		_made[model] = [_tap(2350.0 * by), _tap(1720.0 * by), _ding(740.0 * by if absi(hash(model)) % 2 == 0 else 1120.0 * by)]
	var set_: Array = _made[model]
	var lamps := reads.lamps
	var blinks := lamps.has("left") or lamps.has("right")
	if _car != id:                     # what was lit already says nothing
		_car = id
		_blinks = blinks
		_was = lamps.duplicate()
		_wait = 3.0
		return
	if blinks != _blinks:
		_blinks = blinks
		_relay.stream = set_[0 if blinks else 1]
		_relay.play()
		clicks += 1
	if _wait <= 0.0 and reads.on and LOOK_AT.any(func(l: String) -> bool: return lamps.has(l) and not _was.has(l)):
		_chime.stream = set_[2]
		_chime.play()
		chimes += 1
		_wait = QUIET
	if _wait <= 0.0 or _wait == QUIET:
		_was = lamps.duplicate()


static func _wav(s: float, f: Callable) -> AudioStreamWAV:
	var n := roundi(RATE * s)
	var x := PackedByteArray()
	x.resize(n * 2)
	for i in n:
		var v: float = f.call(float(i) / RATE)
		x.encode_s16(i * 2, roundi(clampf(v, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = x
	return w


static func _tap(hz: float) -> AudioStreamWAV:
	return _wav(0.03, func(t: float) -> float: return (sin(TAU * hz * t) * 0.6 + sin(TAU * hz * 2.76 * t) * 0.35) * exp(-t * 260.0))


static func _ding(hz: float) -> AudioStreamWAV:
	return _wav(0.7, func(t: float) -> float: return (sin(TAU * hz * t) * 0.6 + sin(TAU * hz * 2.0 * t) * 0.22 + sin(TAU * hz * 3.01 * t) * 0.1) * minf(t * 400.0, 1.0) * exp(-t * 6.0))
