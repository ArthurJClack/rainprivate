extends Node
## Rain in the open, on grass and leaves, on a roof, on the sheet metal over our heads, and wind: five loops made at start-up, no recordings yet.

const RATE := 22050
const LOOPS := {"rain": 3.7, "roof": 4.3, "wind": 11.0, "soft": 4.1, "car": 5.3}

var levels := {"rain": 0.0, "roof": 0.0, "wind": 0.0, "soft": 0.0, "car": 0.0}      # 0 .. 1, as heard
var _players: Dictionary = {}
var _out: Dictionary = {}
var _task := -1


func _ready() -> void:
	for n: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		p.volume_db = -80.0
		add_child(p)
		_players[n] = p
	var out := _out
	_task = WorkerThreadPool.add_task(func() -> void: compose(out), false, "weather sounds")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## roof: something is over our head. inside: in a car, windows and all. soft: 0 .. 1, how much round us is grass and leaves.
func update(delta: float, rain: float, wind: float, roof: bool, inside: bool, soft: float = 0.0) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for n: String in LOOPS:
			var w := AudioStreamWAV.new()
			w.format = AudioStreamWAV.FORMAT_16_BITS
			w.mix_rate = RATE
			w.data = _out[n]
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = (_out[n] as PackedByteArray).size() / 2
			(_players[n] as AudioStreamPlayer).stream = w
		_out.clear()
	var loud := sqrt(clampf(rain, 0.0, 1.0))
	var blow := smoothstep(2.0, 20.0, wind)
	var open := loud * (0.25 if inside else (0.4 if roof else 1.0))
	var give := sqrt(clampf(soft, 0.0, 1.0)) * 0.8
	var want := {"rain": open * (1.0 - give), "soft": open * give, "car": loud if inside else 0.0, "roof": 0.75 * loud if roof and not inside else 0.0,
		"wind": blow * (0.35 if inside else (0.6 if roof else 1.0))}
	for n: String in LOOPS:
		levels[n] = move_toward(levels[n], want[n], delta * 1.2)
		var p: AudioStreamPlayer = _players[n]
		if levels[n] > 0.004:
			p.volume_db = linear_to_db(levels[n]) - (9.0 if n == "wind" else 13.0)
			if not p.playing:
				p.play()
		elif p.playing:
			p.stop()


## On a worker. The end of every loop runs into its beginning.
static func compose(out: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for n: String in LOOPS:
		var many := int(float(LOOPS[n]) * RATE)
		var over := RATE / 3
		var x := PackedFloat32Array()
		x.resize(many + over)
		var a := 0.0
		var b := 0.0
		var c := 0.0
		var ring := 0.0
		var pitch := 0.0
		var phase := 0.0
		for i in many + over:
			var white := r.randf() * 2.0 - 1.0
			match n:
				"rain":                # a hiss with the edge off, and single drops near by
					a += (white - a) * 0.55
					b += (a - b) * 0.09
					if r.randf() < 0.006:
						ring = r.randf_range(0.15, 0.6)
					ring *= 0.985
					x[i] = (a - b) * 0.42 + white * ring * 0.35
				"roof":                # duller, and every drop knocks
					a += (white - a) * 0.13
					b += (a - b) * 0.02
					if r.randf() < 0.012:
						ring = r.randf_range(0.2, 0.8)
						pitch = r.randf_range(240.0, 720.0) / RATE * TAU
					ring *= 0.990
					phase += pitch
					x[i] = (a - b) * 0.8 + sin(phase) * ring * 0.28
				"soft":                # leaves and grass: no edge to it, a patter that never rings
					a += (white - a) * 0.22
					b += (a - b) * 0.05
					if r.randf() < 0.004:
						ring = r.randf_range(0.1, 0.45)
					ring *= 0.965
					x[i] = (a - b) * 0.8 + a * ring * 1.1
				"car":                 # a thin roof: every drop is a tick, the big ones make the sheet hum
					a += (white - a) * 0.30
					b += (a - b) * 0.03
					if r.randf() < 0.016:
						var hard := r.randf()
						ring = 0.15 + 0.85 * hard * hard * hard
						pitch = r.randf_range(420.0, 1500.0) / RATE * TAU
						phase = 0.0
					ring *= 0.982
					c += (ring - c) * 0.004
					phase += pitch
					x[i] = (a - b) * 0.34 + sin(phase) * ring * 0.42 + white * ring * ring * 0.30 + sin(float(i) / RATE * TAU * 138.0) * c * 0.35
				"wind":                # comes and goes, whistles a little as it does
					var t := float(i) / RATE
					var gust := 0.55 + 0.25 * sin(t * TAU / 11.0 * 2.0) + 0.2 * sin(t * TAU / 11.0 * 5.0 + 1.0)
					var k := 0.010 + 0.030 * gust
					a += (white - a) * k
					b += (a - b) * k
					c += (white * 0.02 - c * 0.012 - ring) * 0.055
					ring += c * 0.055
					x[i] = (b * 5.5 + ring * 0.05 * gust) * gust
		var bytes := PackedByteArray()
		bytes.resize(many * 2)
		var peak := 0.001
		for i in many + over:
			peak = maxf(peak, absf(x[i]))
		for i in many:
			var v := x[i]
			if i < over:
				var k := float(i) / over
				v = v * sqrt(k) + x[many + i] * sqrt(1.0 - k)
			bytes.encode_s16(i * 2, int(clampf(v / peak, -1.0, 1.0) * 26000.0))
		out[n] = bytes
