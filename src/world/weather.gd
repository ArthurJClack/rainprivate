extends Node
## The weather, how wet the ground is, and where the sun stands. The host decides what comes next and says so once a second;
## everybody else follows. Rows: data/weather.json. No drawing here: src/view/sky.gd, src/view/rain.gd. docs/systems/weather.md
##
## Others read it from here. What wheels stand on goes through the static numbers in src/world/underfoot.gd, eyes and ears
## through those in src/pop/senses.gd, shaders through global uniforms.

const Underfoot := preload("res://src/world/underfoot.gd")
const Sea := preload("res://src/world/sea.gd")
const Senses := preload("res://src/pop/senses.gd")
const Cost := preload("res://src/core/cost.gd")
const PATH := "res://data/weather.json"
const NUMBERS := ["cloud", "rain", "fog", "wind", "sight", "din", "cold"]
const TURNS := 0.45 * 3600.0       # game s from one kind of weather into the next
const SOAK := 420.0                # game s until a downpour has soaked a dry street
const FILL := 3000.0               # game s until it has filled the puddles
const DRY := 3.0 * 3600.0          # game s to dry off on a mild day; sun and wind are quicker
const DRAIN := 9.0 * 3600.0        # and the puddles
const MELTS := 40.0                # m the snow line climbs back in a game hour
const FALLS := 500.0               # m it comes down in one while it snows
const EVERY := Clock.TICK_HZ
const LAT := deg_to_rad(47.5)
const LEAN := deg_to_rad(4.0)      # the sun's height over the equator: early autumn, every day
const NOON := 13.0                 # h, by the clock
const DUSK := 0.32                 # daylight under which it counts as night
const BYTES := 24

static var _rows: Dictionary = {}

var kind := "overcast"             # what it is, or is turning into
var values: Dictionary = {}        # NUMBERS right now, on every machine
var wet := 0.45                    # 0 dry .. 1 soaked
var pools := 0.8                   # 0 none .. 1 all of them full
var snow_line := 800.0             # m above the sea: white from there on up
var from_deg := 215.0              # where the wind comes from
var ends := 0.0                    # game s left of this kind
var hold_hour := -1.0              # pictures and tests: the sun stands still at this hour
var still := false                 # nothing changes by itself
var daylight := 1.0                # 0 night .. 1 day, whatever the clouds do
var bright := 1.0                  # the same with clouds and fog in front of it: what a light sensor sees
var dark := false                  # night, for lamps and eyes
var gloomy := false                # drivers have their lights on
var sun := Vector3.UP              # towards it, world
var kept: Dictionary               # Game.state.weather
var _was: Dictionary = {}          # NUMBERS as this kind began
var _t := 1.0                      # 0 .. 1 how far it has turned
var _goal: Dictionary = {}         # client: what the host said last
var _news := false


static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_rows.erase("_schema")
	return _rows


func _init() -> void:
	values = _numbers(kind)
	_was = values.duplicate()


func _ready() -> void:
	still = OS.get_environment("RAINSHADOW_STILL") == "1"
	if still:
		hold_hour = NOON
	Net.quick.on(&"weather", _told)
	if Net.is_host():
		kept = Game.state.weather
		if kept.has("kind") and rows().has(kept.kind) and not still:
			restore(kept)
		else:
			ends = _lasts(kind)
		Net.player_ready.connect(_welcome)
	Clock.tick.connect(_tick)
	_apply()


func _exit_tree() -> void:
	Net.quick.off(&"weather")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	Underfoot.wetness = 0.45
	Underfoot.pools = 0.8
	Underfoot.snow_line = 800.0
	Senses.clear_air()


static func _numbers(id: String) -> Dictionary:
	var out := {}
	for n: String in NUMBERS:
		out[n] = float(rows()[id][n])
	return out


func _rng() -> RandomNumberGenerator:
	return Game.state.rng.stream("weather")


func _lasts(id: String) -> float:
	var h: Array = rows()[id].hours
	return _rng().randf_range(float(h[0]), float(h[1])) * 3600.0


# ------------------------------------------------------------------------------------------------------------ what comes
## Host: other weather from now on. at_once: without turning into it first.
func turn(id: String, at_once: bool = false) -> void:
	_was = values.duplicate()
	kind = id
	ends = _lasts(id) + (0.0 if at_once else TURNS)
	from_deg = fposmod(from_deg + _rng().randf_range(-35.0, 35.0), 360.0)
	_t = 0.0
	if at_once:
		_t = 1.0
		values = _numbers(id)
		var rain: float = values.rain
		wet = clampf(rain * 1.7, 0.0, 1.0) if rain > 0.0 else wet
		pools = smoothstep(0.1, 0.9, rain) if rain > 0.0 else pools
		if float(values.cold) < 200.0:
			snow_line = values.cold
	_apply()
	_news = true


## Without a world: that weather at that hour, for src/view/sky.gd.
func turn_plain(id: String, h: float) -> void:
	kind = id
	values = _numbers(id)
	hold_hour = h
	_shine()


func _next() -> String:
	var after: Dictionary = rows()[kind].next
	var all := 0.0
	for id: String in after:
		all += float(after[id])
	var pick := _rng().randf() * all
	for id: String in after:
		pick -= float(after[id])
		if pick <= 0.0:
			return id
	return after.keys()[-1]


## Host: `gs` game seconds go by.
func step(gs: float) -> void:
	if still:
		return
	ends -= gs
	if ends <= 0.0:
		turn(_next())
	if _t < 1.0:
		_t = minf(_t + gs / TURNS, 1.0)
		var to := _numbers(kind)
		var k := smoothstep(0.0, 1.0, _t)
		for n: String in NUMBERS:
			values[n] = lerpf(_was[n], to[n], k)
	soak(gs)


## Streets get wet fast and dry slowly, puddles lag behind both.
func soak(gs: float) -> void:
	var rain: float = values.rain
	var full := clampf(rain * 2.4, 0.0, 1.0)       # drizzle never soaks it through
	if rain > 0.02 and wet < full:
		wet = minf(wet + gs * maxf(rain, 0.15) / SOAK, full)
	elif rain < 0.02 or wet > full:
		var air := (0.35 + 1.1 * (1.0 - float(values.cloud)) * daylight + float(values.wind) * 0.05) * (1.0 - 0.8 * float(values.fog))
		wet = maxf(wet - gs * air / DRY, full if rain > 0.02 else 0.0)
	var deep := smoothstep(0.1, 0.8, rain)
	if pools < deep:
		pools = minf(pools + gs * rain / FILL, deep)
	else:
		pools = maxf(pools - gs * (0.5 + 1.2 * (1.0 - wet)) / DRAIN, deep)
	if float(values.cold) < snow_line and rain > 0.1:
		snow_line = maxf(snow_line - gs / 3600.0 * FALLS, values.cold)
	else:
		snow_line = minf(snow_line + gs / 3600.0 * MELTS, values.cold)


## Where the sun stands at that hour: x east, y up, z south.
static func sun_at(hour: float) -> Vector3:
	var turn_ := (hour - NOON) / 24.0 * TAU
	return Vector3(-cos(LEAN) * sin(turn_),
		sin(LAT) * sin(LEAN) + cos(LAT) * cos(LEAN) * cos(turn_),
		-(cos(LAT) * sin(LEAN) - sin(LAT) * cos(LEAN) * cos(turn_)))


func hour() -> float:
	return hold_hour if hold_hour >= 0.0 else fmod(Clock.game_s, Clock.DAY_S) / 3600.0


## Pictures and tests: the sun stands still there, under 0 it goes by the clock again.
func hold(h: float) -> void:
	hold_hour = h
	_apply()


## What the HUD calls it. y: m above the sea of whoever reads it.
func word(y: float) -> String:
	var r: Dictionary = rows()[kind]
	return String(r.say_up) if r.has("say_up") and y > float(values.cold) else String(r.say)


# ------------------------------------------------------------------------------------------------------------- every tick
func _tick(_dt: float) -> void:
	var t0 := Cost.begin()
	if Net.is_host():
		if Clock.tick_count % EVERY == 0 or _news:
			step(float(Clock.snapshot().per_tick) * EVERY)
			_keep()
			_news = false
			Net.quick.send(&"weather", pack())
	elif not _goal.is_empty():         # a second between two words: glide
		for n: String in NUMBERS:
			values[n] = lerpf(values[n], _goal[n], 0.06)
		wet = lerpf(wet, _goal.wet, 0.06)
		pools = lerpf(pools, _goal.pools, 0.06)
		snow_line = lerpf(snow_line, _goal.snow_line, 0.06)
	Sea.set_to(Clock.tick_count * Clock.DT, Clock.game_s, float(values.wind), from_deg)
	if Clock.tick_count % 5 == 0:
		_apply()
	Cost.end(&"weather", t0)


## Tells everyone who can't ask.
func _apply() -> void:
	_shine()
	Underfoot.wetness = wet
	Underfoot.pools = pools
	Underfoot.snow_line = snow_line
	Senses.air = clampf(float(values.sight) / Senses.FAR, 0.05, 1.0)
	Senses.din = values.din


func _shine() -> void:
	sun = sun_at(hour())
	daylight = smoothstep(-0.10, 0.10, sun.y)
	bright = daylight * (1.0 - 0.25 * smoothstep(0.35, 1.0, float(values.cloud))) * (1.0 - 0.35 * float(values.fog))
	dark = daylight < DUSK
	gloomy = dark or daylight < 0.75 or float(values.rain) > 0.12 or float(values.fog) > 0.3


func _keep() -> void:
	kept.clear()
	kept.merge(snapshot())


func snapshot() -> Dictionary:
	return {"kind": kind, "ends": ends, "was": _was.duplicate(), "turned": _t, "wet": wet, "pools": pools, "snow_line": snow_line, "from": from_deg}


func restore(d: Dictionary) -> void:
	kind = d.kind
	ends = d.ends
	_t = d.turned
	wet = d.wet
	pools = d.pools
	snow_line = d.snow_line
	from_deg = d.from
	var to := _numbers(kind)
	var k := smoothstep(0.0, 1.0, _t)
	for n: String in NUMBERS:
		_was[n] = float((d.was as Dictionary).get(n, to[n]))
		values[n] = lerpf(_was[n], to[n], k)


# ------------------------------------------------------------------------------------------------------------- on the wire
func pack() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(BYTES)
	b[0] = rows().keys().find(kind)
	b[1] = roundi(from_deg / 360.0 * 256.0) & 255
	var o := 2
	for n: String in NUMBERS:
		b.encode_u16(o, clampi(roundi(float(values[n]) * _fine(n)), 0, 65535))
		o += 2
	b.encode_u16(o, roundi(wet * 60000.0))
	b.encode_u16(o + 2, roundi(pools * 60000.0))
	b.encode_u16(o + 4, clampi(roundi(snow_line * 10.0), 0, 65535))
	b[o + 6] = int(hold_hour >= 0.0)
	b[o + 7] = clampi(roundi(hold_hour * 10.0), 0, 255)
	return b


static func _fine(n: String) -> float:
	return 100.0 if n in ["wind", "sight"] else (10.0 if n == "cold" else 60000.0)


func _welcome(peer: int) -> void:
	if peer != Net.my_peer():
		Net.quick.send(&"weather", pack(), peer)


func _told(_from: int, b: PackedByteArray) -> void:
	if not Net.is_host():
		unpack(b)


func unpack(b: PackedByteArray) -> void:
	if b.size() != BYTES or b[0] >= rows().size():
		return
	var first := _goal.is_empty()
	kind = rows().keys()[b[0]]
	from_deg = b[1] / 256.0 * 360.0
	var o := 2
	for n: String in NUMBERS:
		_goal[n] = b.decode_u16(o) / _fine(n)
		o += 2
	_goal.wet = b.decode_u16(o) / 60000.0
	_goal.pools = b.decode_u16(o + 2) / 60000.0
	_goal.snow_line = b.decode_u16(o + 4) / 10.0
	hold_hour = b[o + 7] / 10.0 if b[o + 6] == 1 else -1.0
	if first:
		for n: String in NUMBERS:
			values[n] = _goal[n]
		wet = _goal.wet
		pools = _goal.pools
		snow_line = _goal.snow_line
	_apply()
