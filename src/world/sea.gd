extends RefCounted
## Where the water stands: tide, waves and currents. Nothing here is sent or saved. Everybody works it out from the same
## clock and the same wind (data/water/sea.json), so a boat floats at the same height on every machine.
##
## All static, like underfoot.gd: whoever floats, swims or splashes asks height(). The picture is drawn from the same
## numbers, src/view/sea_view.gd. docs/systems/water.md
##
## A wave is h = high * bump(phase): narrow crests and long flat troughs, straight up and down, so that the height at a
## point is one sum and no search.

const PATH := "res://data/water/sea.json"
const G := 9.81
const MEAN := 0.46576              # what exp(sin - 1) averages to
const SPAN := 0.86466              # and how far it goes up and down
const HOUR := 3600.0
const MOST := 8                    # bands the picture takes
const NONE := -1000.0              # under a map without a floor

static var table: Dictionary = {}
static var still := false          # tests: a flat sea at the mean
static var hold := NAN             # pictures: the tide stays here
static var level := 0.0            # m, without the waves
static var rising := 0.0           # -1 .. 1: how fast, against the fastest it gets
static var wet_line := 0.0         # m: how high it has been lately, waves and all
static var rough := 0.0            # m from trough to crest, out in the open
static var n := 0                  # bands
static var felt := 0
static var time := 0.0             # s, the same everywhere
static var highs := PackedFloat32Array()      # m, by band, right now
static var kx := PackedFloat64Array()         # radians per m
static var kz := PackedFloat64Array()
static var phases := PackedFloat64Array()     # radians, right now, at the world's zero
static var _turns := PackedFloat64Array()     # radians per s
static var _calm: Array = [0.0, 1.0, 1.0, 1.0]
static var _streams: Array = []
static var _stream := Vector2.ZERO
static var _fastest := 1.0
static var floor_ := PackedFloat32Array()     # m, of the ground every CELL m; empty = deep everywhere
static var fx0 := 0.0
static var fz0 := 0.0
static var fw := 0
static var fh := 0
static var fcell := 8.0


static func prepare() -> void:
	if not table.is_empty():
		return
	table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	n = mini((table.bands as Array).size(), MOST)
	felt = mini(int(table.felt), n)
	for a: PackedFloat64Array in [kx, kz, phases, _turns]:
		a.resize(n)
	highs.resize(n)
	for i in n:
		var b: Dictionary = table.bands[i]
		var k := TAU / float(b.long)
		var to := deg_to_rad(float(table.usual) + 180.0 + float(b.turn))
		kx[i] = k * sin(to)
		kz[i] = -k * cos(to)
		_turns[i] = sqrt(G * k)
	_fastest = 0.0
	for t: Array in table.tide:
		_fastest += float(t[0]) * TAU / (float(t[1]) * HOUR)


## A map comes on screen. dir: where it is baked, for the shape of the bottom (sea.bin: {x0, z0, w, h, cell, y}).
static func open(map: String, dir: String) -> void:
	prepare()
	var bed: Dictionary = {}
	if FileAccess.file_exists(dir + "/sea.bin"):
		bed = FileAccess.open(dir + "/sea.bin", FileAccess.READ).get_var()
	var m: Dictionary = (table.maps as Dictionary).get(map, {})
	_calm = m.get("calm", [0.0, 1.0, 1.0, 1.0])
	_streams = m.get("streams", [])
	floor_ = bed.get("y", PackedFloat32Array())
	fx0 = float(bed.get("x0", 0.0))
	fz0 = float(bed.get("z0", 0.0))
	fw = int(bed.get("w", 0))
	fh = int(bed.get("h", 0))
	fcell = float(bed.get("cell", 8.0))
	still = OS.get_environment("RAINSHADOW_STILL") == "1"
	wet_line = -INF
	set_to(Clock.tick_count * Clock.DT, Clock.game_s, 4.0, float(table.usual))


## m the tide stands at.
static func tide(game_s: float) -> float:
	prepare()
	var y := float(table.mean)
	for t: Array in table.tide:
		y += float(t[0]) * cos(TAU * (game_s / HOUR - float(t[2])) / float(t[1]))
	return y


## Every tick, from src/world/weather.gd.
static func set_to(t: float, game_s: float, wind: float, from_deg: float) -> void:
	prepare()
	time = t
	if still:
		level = 0.0
		rising = 0.0
		rough = 0.0
		wet_line = 0.0
		highs.fill(0.0)
		_stream = Vector2.ZERO
		return
	level = tide(game_s) if is_nan(hold) else hold
	rising = (tide(game_s + 60.0) - level) / 60.0 / _fastest if is_nan(hold) else 0.0
	var off := cos(deg_to_rad(from_deg - float(table.usual)))
	rough = 0.0
	for i in n:
		phases[i] = fposmod(-_turns[i] * t + i * 1.7, TAU)
		var b: Dictionary = table.bands[i]
		var up := clampf(wind / float(b.wind), 0.0, 1.35)
		highs[i] = float(b.high) * (float(b.floor) + (1.0 - float(b.floor)) * up * up * (0.65 + 0.35 * off))
		rough += highs[i] * (0.62 if i < felt else 0.0)
	# Dry again some two hours after the water went.
	wet_line = maxf(level + rough * 0.4, wet_line - 0.0004) if wet_line > -100.0 else level + 0.35
	var to := deg_to_rad(float(table.stream[1]))
	_stream = Vector2(sin(to), -cos(to)) * float(table.stream[0]) * rising


## How much of the open sea's waves gets to x.
static func open_at(x: float) -> float:
	return clampf(remap(x, _calm[0], _calm[2], _calm[1], _calm[3]), minf(_calm[1], _calm[3]), maxf(_calm[1], _calm[3]))


## m the ground lies at, seen coarsely. NONE where nobody knows.
static func ground(x: float, z: float) -> float:
	if floor_.is_empty():
		return NONE
	var u := (x - fx0) / fcell
	var v := (z - fz0) / fcell
	var i := int(u)
	var j := int(v)
	if u < 0.0 or v < 0.0 or i >= fw - 1 or j >= fh - 1:
		return NONE
	u -= i
	v -= j
	var k := j * fw + i
	return lerpf(lerpf(floor_[k], floor_[k + 1], u), lerpf(floor_[k + fw], floor_[k + fw + 1], u), v)


## Waves get lower where the ground comes up: 0 on the beach, 1 from 3 m down.
static func shoal(x: float, z: float) -> float:
	return clampf((level - ground(x, z)) / 3.0, 0.0, 1.0)


## m: the top of the water here and now.
static func height(x: float, z: float) -> float:
	if rough < 0.002:
		return level
	var y := highs[0] * exp(sin(kx[0] * x + kz[0] * z + phases[0])) + highs[1] * exp(sin(kx[1] * x + kz[1] * z + phases[1])) \
		+ highs[2] * exp(sin(kx[2] * x + kz[2] * z + phases[2])) + highs[3] * exp(sin(kx[3] * x + kz[3] * z + phases[3]))
	y = (y * 0.36788 - (highs[0] + highs[1] + highs[2] + highs[3]) * MEAN) / SPAN
	return level + y * open_at(x) * shoal(x, z)


## Which way the top of the water leans.
static func normal(x: float, z: float, wide: float = 0.8) -> Vector3:
	var y := height(x, z)
	return Vector3(y - height(x + wide, z), wide, y - height(x, z + wide)).normalized()


## m/s the water moves, x and z.
static func current(x: float, z: float) -> Vector2:
	var v := _stream * open_at(x) * shoal(x, z)
	for s: Array in _streams:
		var a := Vector2(s[0], s[1])
		var b := Vector2(s[2], s[3])
		var p := Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b)
		var k := 1.0 - p.distance_to(Vector2(x, z)) / (float(s[4]) * 0.5)
		if k > 0.0:
			v += (b - a).normalized() * float(s[5]) * k * (rising if int(s[6]) == 1 else 1.0)
	return v


## The same waves, for the picture: [(kx, kz, high, phase at the floating origin), ...].
## ahead = s since the last tick, for a smooth picture.
static func for_shader(offset_x: float, offset_z: float, ahead: float = 0.0) -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(MOST)
	for i in n:
		out[i] = Vector4(kx[i], kz[i], highs[i], fposmod(phases[i] - (_turns[i] * ahead if not still else 0.0) + kx[i] * offset_x + kz[i] * offset_z, TAU))
	return out
