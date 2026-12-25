extends Node
## What a city sounds like when nothing happens: the hum of its streets, and now and then something far off. A horn, gulls,
## crows, a dog in the night, a ship on the sound. All computed at start-up. docs/systems/weather.md

const Origin := preload("res://src/world/origin.gd")
const Weather := preload("res://src/world/weather.gd")
const Sea := preload("res://src/world/sea.gd")
const Cost := preload("res://src/core/cost.gd")
const RATE := 22050
const LOOPS := {"hum": 13.0, "wash": 9.0}
## name -> [s between two of them, m away at least, at most, dB, hours it can be heard from, to (past midnight: to < from), only this near the sea 0..1]
const FAR := {
	"horn": [38.0, 90.0, 220.0, -6.0, 6, 23, 0.0], "horn_long": [150.0, 140.0, 280.0, -7.0, 7, 21, 0.0], "gull": [17.0, 25.0, 80.0, -8.0, 5, 20, 0.12],
	"crow": [55.0, 30.0, 90.0, -9.0, 6, 18, 0.0], "dog": [70.0, 90.0, 200.0, -5.0, 20, 6, 0.0], "ship": [170.0, 500.0, 900.0, 0.0, 0, 24, 0.0],
	"train": [330.0, 600.0, 900.0, -2.0, 21, 7, 0.0], "truck": [80.0, 110.0, 240.0, -6.0, 5, 23, 0.0]}
const UNIT := 60.0                 # m at which a far sound has its written loudness

var world: Origin
var levels := {"hum": 0.0, "wash": 0.0}
var closed := false                # something over our head
var said: Array = []               # names of the last ones, for tests and F3
var _players: Dictionary = {}
var _far: Array[AudioStreamPlayer3D] = []
var _made: Dictionary = {}
var _out: Dictionary = {}
var _task := -1
var _due: Dictionary = {}
var _look := 0.0
var _r := RandomNumberGenerator.new()      # only for the ear, so not from the state


func _ready() -> void:
	_r.randomize()
	for n: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.bus = &"City"
		p.volume_db = -80.0
		add_child(p)
		_players[n] = p
	for i in 4:
		var v := AudioStreamPlayer3D.new()
		v.bus = &"City"
		v.attenuation_filter_cutoff_hz = 1900.0
		v.attenuation_filter_db = -18.0
		v.unit_size = UNIT
		add_child(v)
		_far.append(v)
	for n: String in FAR:
		_due[n] = _r.randf_range(0.1, 1.0) * float(FAR[n][0])
	var out := _out
	_task = WorkerThreadPool.add_task(func() -> void: compose(out), false, "city sounds")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## How much goes on in the streets at that hour, 0 .. 1.
static func bustle(hour: float) -> float:
	return lerpf(0.22, 1.0, smoothstep(4.5, 8.0, hour) * (1.0 - smoothstep(19.0, 25.5, hour if hour > 3.0 else hour + 24.0)))


## eye: local. coast: 0 .. 1, how near the water is. inside: in a car with its windows up.
func update(delta: float, w: Weather, eye: Vector3, coast: float, inside: bool, streets: bool) -> void:
	var t0 := Cost.begin()
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for n: String in _out:
			var s := AudioStreamWAV.new()
			s.format = AudioStreamWAV.FORMAT_16_BITS
			s.mix_rate = RATE
			s.data = _out[n]
			if LOOPS.has(n):
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
				s.loop_end = (_out[n] as PackedByteArray).size() / 2
			_made[n] = s
		for n: String in LOOPS:
			(_players[n] as AudioStreamPlayer).stream = _made[n]
		_out.clear()
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		closed = not inside and _roofed(eye)
	var hour := w.hour()
	var city := bustle(hour) * (1.0 if streets else 0.0)
	var shut := 0.22 if inside else (0.35 if closed else 1.0)
	var rain := float(w.values.rain)
	# Wet streets hiss, fog swallows.
	var want := {"hum": city * shut * (1.0 - 0.25 * float(w.values.fog)), "wash": city * shut * (0.35 + 0.65 * smoothstep(0.3, 0.8, w.wet)) * (1.0 - 0.5 * rain)}
	for n: String in LOOPS:
		levels[n] = move_toward(levels[n], want[n], delta * 0.7)
		var p: AudioStreamPlayer = _players[n]
		if levels[n] > 0.004:
			p.volume_db = linear_to_db(levels[n]) - (15.0 if n == "hum" else 24.0)
			if not p.playing:
				p.play(_r.randf() * float(LOOPS[n]))
		elif p.playing:
			p.stop()
	for n: String in FAR:
		_due[n] = float(_due[n]) - delta
		if float(_due[n]) > 0.0:
			continue
		var row: Array = FAR[n]
		_due[n] = float(row[0]) * _r.randf_range(0.5, 1.6)
		if heard(n, hour, coast) and (streets or n in ["gull", "ship", "crow"]) and rain < 0.5:
			_say(n, eye, shut)
	Cost.end(&"ambience", t0)


static func heard(n: String, hour: float, coast: float) -> bool:
	var row: Array = FAR[n]
	var from := float(row[4])
	var to := float(row[5])
	return coast >= float(row[6]) and (hour >= from and hour < to if from < to else hour >= from or hour < to)


func _roofed(eye: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(eye, eye + Vector3.UP * 14.0, 1)
	return not world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _say(n: String, eye: Vector3, shut: float) -> void:
	var row: Array = FAR[n]
	for v in _far:
		if v.playing:
			continue
		var d := _r.randf_range(float(row[1]), float(row[2]))
		var a := _r.randf() * TAU
		v.stream = _made[n]
		v.position = eye + Vector3(cos(a) * d, 18.0 if n == "gull" or n == "crow" else 3.0, sin(a) * d)
		v.unit_size = UNIT * maxf(d / 120.0, 0.4)
		v.volume_db = float(row[3]) + linear_to_db(shut)
		v.pitch_scale = _r.randf_range(0.88, 1.12)
		v.play()
		said.append(n)
		if said.size() > 12:
			said.pop_front()
		return


# ------------------------------------------------------------------------------------------------------ making them
static func compose(out: Dictionary) -> void:
	for n: String in LOOPS:
		out[n] = _loop(n)
	out["horn"] = _notes([[0.0, 0.22, 392.0], [0.0, 0.22, 494.0], [0.34, 0.30, 392.0], [0.34, 0.30, 494.0]], 0.9, [1.0, 0.6, 0.45, 0.3, 0.2, 0.12], 0.010, 0.0)
	out["horn_long"] = _notes([[0.0, 1.1, 349.0], [0.0, 1.1, 440.0]], 1.4, [1.0, 0.7, 0.5, 0.35, 0.2, 0.15], 0.015, 0.0)
	out["ship"] = _notes([[0.0, 3.4, 73.0], [0.0, 3.4, 110.5]], 5.5, [1.0, 0.8, 0.55, 0.4, 0.25, 0.18, 0.1], 0.35, 0.02)
	out["train"] = _notes([[0.0, 1.7, 311.0], [0.0, 1.7, 370.0], [0.0, 1.7, 466.0], [2.2, 1.7, 311.0], [2.2, 1.7, 370.0], [2.2, 1.7, 466.0], [4.3, 0.5, 311.0], [4.3, 0.5, 370.0], [4.3, 0.5, 466.0], [5.1, 2.4, 311.0], [5.1, 2.4, 370.0], [5.1, 2.4, 466.0]],
		9.0, [1.0, 0.5, 0.35, 0.2, 0.1], 0.12, 0.05)
	out["gull"] = _calls([[0.0, 0.34], [0.45, 0.24], [0.76, 0.22], [1.05, 0.20], [1.32, 0.18]], 1.7, 1250.0, 0.42, 0.06, 1)
	out["crow"] = _calls([[0.0, 0.26], [0.42, 0.26], [0.84, 0.30]], 1.3, 620.0, 0.22, 0.75, 2)
	out["dog"] = _calls([[0.0, 0.16], [0.34, 0.15], [1.05, 0.17], [1.38, 0.15]], 1.8, 420.0, 0.5, 0.5, 3)
	out["truck"] = _truck()


## The street from a few blocks away. The end of a loop runs into its beginning.
static func _loop(n: String) -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = hash(n)
	var many := int(float(LOOPS[n]) * RATE)
	var over := RATE
	var x := PackedFloat32Array()
	x.resize(many + over)
	var a := 0.0
	var b := 0.0
	var c := 0.0
	var phase := 0.0
	# Cars going by, far off: each a swell of its own.
	var by: Array = []
	for i in 9:
		by.append([r.randf() * float(LOOPS[n]), r.randf_range(0.8, 2.2), r.randf_range(0.3, 1.0)])
	for i in many + over:
		var t := float(i) / RATE
		var w := r.randf_range(-1.0, 1.0)
		var swell := 0.45
		if i % 64 == 0:
			for g: Array in by:
				var d := (t - float(g[0])) / float(g[1])
				swell += exp(-d * d) * float(g[2])
			c = swell
		if n == "hum":
			a += (w - a) * 0.030
			b += (a - b) * 0.030
			phase += (52.0 + 5.0 * sin(t * 0.9)) / RATE
			x[i] = b * 4.0 * c + sin(phase * TAU) * 0.016 + sin(phase * TAU * 2.02) * 0.008
		else:
			a += (w - a) * 0.30
			b += (a - b) * 0.07
			x[i] = (a - b) * c
	var out := PackedFloat32Array()
	out.resize(many)
	for i in many:
		var v := x[i]
		if i < over:
			var k := float(i) / over
			v = v * sqrt(k) + x[many + i] * sqrt(1.0 - k)
		out[i] = v
	return _pack(out, 0.75)


## Horns: [from s, for s, Hz] each with the same overtones.
static func _notes(notes: Array, seconds: float, tones: Array, soft: float, waver: float) -> PackedByteArray:
	var x := PackedFloat32Array()
	x.resize(int(seconds * RATE))
	for note: Array in notes:
		var from := int(float(note[0]) * RATE)
		var n := int(float(note[1]) * RATE)
		var fade := int(maxf(soft, 0.02) * 2.0 * RATE)
		for i in mini(n + fade, x.size() - from):
			var t := float(i) / RATE
			var e := minf(t / soft, 1.0) * clampf(1.0 - float(i - n) / fade, 0.0, 1.0)
			var v := 0.0
			for k in tones.size():
				v += sin(TAU * float(note[2]) * (k + 1) * t + waver * 6.0 * sin(t * 5.0)) * float(tones[k])
			x[from + i] += v * e
	return _pack(_echo(x), 0.7)


## Animals: a tone that rises and falls, more or less hoarse.
static func _calls(when: Array, seconds: float, hz: float, bend: float, hoarse: float, s: int) -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var x := PackedFloat32Array()
	x.resize(int(seconds * RATE))
	for c: Array in when:
		var from := int(float(c[0]) * RATE)
		var n := int(float(c[1]) * RATE)
		var phase := 0.0
		var a := 0.0
		var up := r.randf_range(0.93, 1.07)
		for i in mini(n, x.size() - from):
			var u := float(i) / n
			var f := hz * up * (1.0 + bend * sin(u * PI) - 0.35 * bend * u)
			phase += f * (1.0 + hoarse * 0.25 * r.randf_range(-1.0, 1.0)) / RATE
			a += (r.randf_range(-1.0, 1.0) - a) * 0.35
			var v := 0.0
			for k in 5:
				v += sin(phase * TAU * (k + 1)) / (k + 1.4)
			x[from + i] += (v * (1.0 - hoarse * 0.5) + a * hoarse * (0.6 + 0.4 * sin(phase * TAU))) * pow(sin(u * PI), 0.6)
	return _pack(_echo(x), 0.6)


## A truck lets its air out and pulls away.
static func _truck() -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var x := PackedFloat32Array()
	x.resize(int(4.2 * RATE))
	var a := 0.0
	var b := 0.0
	var phase := 0.0
	for i in x.size():
		var t := float(i) / RATE
		var w := r.randf_range(-1.0, 1.0)
		a += (w - a) * 0.4
		b += (w - b) * 0.03
		var hiss := a * exp(-t * 7.0) * 0.8 * minf(t * 60.0, 1.0)
		var pull := smoothstep(0.7, 1.6, t) * (1.0 - smoothstep(2.6, 4.2, t))
		phase += (38.0 + 34.0 * smoothstep(0.7, 2.6, t)) / RATE
		var saw := fposmod(phase, 1.0) - 0.5
		x[i] = hiss + (saw * 0.7 + b * 2.0) * pull
	return _pack(_echo(x), 0.6)


## Walls all round, a long way off.
static func _echo(x: PackedFloat32Array) -> PackedFloat32Array:
	for back: Array in [[0.11, 0.30], [0.23, 0.22], [0.41, 0.14]]:
		var d := int(float(back[0]) * RATE)
		for i in range(d, x.size()):
			x[i] += x[i - d] * float(back[1])
	return x


static func _pack(x: PackedFloat32Array, loud: float) -> PackedByteArray:
	var top := 0.001
	for v in x:
		top = maxf(top, absf(v))
	var b := PackedByteArray()
	b.resize(x.size() * 2)
	var k := loud / top * 32000.0
	for i in x.size():
		b.encode_s16(i * 2, int(x[i] * k))
	return b
