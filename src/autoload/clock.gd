extends Node
## Game time and the fixed 30 Hz sim tick. Host-owned: snapshot() goes into saves and the join message.
## Each tick: time moves on, Events are delivered, then `tick` fires. At most MAX_TICKS a frame; a longer stall
## drops the debt instead of spiraling.

const Replay := preload("res://src/core/replay.gd")
const TICK_HZ := 30
const DT := 1.0 / TICK_HZ
const MAX_TICKS := 3
const DAY_S := 86400.0
const DAY_NAMES := ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
const START_S := 8.0 * 3600.0      # a new world opens on Monday at 08:00

signal tick(dt: float)
signal hour_changed(hour: int)
signal day_changed(day: int)

var tick_count := 0
var game_s := START_S              # game seconds since Monday 00:00 of the first week
var play_s := 0.0                  # real seconds this world has been played
var paused := false
var rate := 1.0                    # a client runs a touch fast or slow to stay on the host's tick (net/clock_sync.gd)
var ticking := false               # inside a tick: what is sent now comes from the rules
var dropped := 0                   # ticks skipped after stalls (shown on the F3 overlay)
var _owed := 0.0
var _due: Array = []                # [tick, what]: after()
var _game_per_tick := 1.0


func _ready() -> void:
	process_priority = -100        # before everything that reads the tick
	Settings.changed.connect(func(_key: String) -> void: use_own_day())
	use_own_day()


## Day length from this player's settings, unless a host decides it.
func use_own_day() -> void:
	if not Net.is_host():
		return                         # the day is as long as the host says
	set_day_minutes(float(Settings.value("game/day_minutes")))


func set_day_minutes(real_minutes: float) -> void:
	_game_per_tick = DAY_S / (maxf(real_minutes, 0.1) * 60.0 * TICK_HZ)


## Slow-mo. Engine.time_scale already scales the frame delta, so ticks, physics and animation slow together.
func set_time_scale(k: float) -> void:
	Engine.time_scale = clampf(k, 0.05, 10.0)


func _process(delta: float) -> void:
	advance(delta)


## s the picture is past the last tick.
func ahead() -> float:
	return clampf(_owed, 0.0, DT)


## Runs the ticks that `delta` seconds owe. Returns how many ran.
func advance(delta: float) -> int:
	if paused:
		return 0
	if Replay.now != null and not Replay.now.live:
		return 0
	if Replay.playing():
		var ran := 0
		while true:
			var f: Array = Replay.now.frame(0, _owed)
			if f.is_empty():
				return ran
			_owed = f[1]
			for i in int(f[0]):
				_step()
			ran += int(f[0])
	_owed += delta * rate
	var n := 0
	while _owed >= DT - 1e-9 and n < MAX_TICKS:
		_owed -= DT
		n += 1
		_step()
	if Replay.now != null and not Replay.playing():
		Replay.now.frame(n, _owed)
	if _owed >= DT:
		dropped += int(_owed / DT)
		_owed = fmod(_owed, DT)
	return n


func _step() -> void:
	var h0 := hour()
	var d0 := day()
	tick_count += 1
	play_s += DT
	game_s += _game_per_tick
	ticking = true
	Events.flush()
	if not _due.is_empty():
		_ring()
	if hour() != h0 or day() != d0:
		hour_changed.emit(hour())
	if day() != d0:
		day_changed.emit(day())
	tick.emit(DT)
	ticking = false


## How far the view is between the last two ticks, 0..1.
func alpha() -> float:
	return clampf(_owed / DT, 0.0, 1.0)


func day() -> int:
	return int(game_s / DAY_S)


func weekday() -> int:
	return day() % 7


func hour() -> int:
	return int(fmod(game_s, DAY_S) / 3600.0)


func minute() -> int:
	return int(fmod(game_s, 3600.0) / 60.0)


func text() -> String:
	return "%s %02d:%02d" % [DAY_NAMES[weekday()], hour(), minute()]


## Calls `what` that many seconds from now. For the rules, instead of a timer of the scene tree: that one goes by how long
## the pictures took, which no replay can know.
func after(s: float, what: Callable) -> void:
	_due.append([tick_count + maxi(ceili(s * TICK_HZ), 1), what])


func _ring() -> void:
	for d: Array in _due.duplicate():
		if int(d[0]) <= tick_count:
			_due.erase(d)
			if (d[1] as Callable).is_valid():
				(d[1] as Callable).call()


## Skips to another tick without running the ones between: only for a client that is far off the host.
func jump(ticks: int) -> void:
	tick_count += ticks
	game_s += _game_per_tick * ticks


func reset() -> void:
	rate = 1.0
	use_own_day()
	_due.clear()
	restore({"tick": 0, "game_s": START_S, "play_s": 0.0})


func snapshot() -> Dictionary:
	return {"tick": tick_count, "game_s": game_s, "play_s": play_s, "per_tick": _game_per_tick}


func restore(d: Dictionary) -> void:
	tick_count = int(d.tick)
	game_s = float(d.game_s)
	play_s = float(d.play_s)
	if not Net.is_host():
		_game_per_tick = float(d.per_tick)
	_owed = 0.0
	dropped = 0
