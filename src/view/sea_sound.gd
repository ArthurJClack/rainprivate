extends Node
## The sea to the ear: lapping at the quay, surf when it blows, the deep hum with one's head under. Loops made at start-up
## like the rain's (rain_sound.gd). Louder the nearer the water is.

const Sea := preload("res://src/world/sea.gd")
const RATE := 22050
const LOOPS := {"lap": 13.0, "surf": 17.0, "deep": 7.0}
const RINGS := [3.0, 9.0, 20.0, 40.0]         # m out at which water is looked for

var levels := {"lap": 0.0, "surf": 0.0, "deep": 0.0}
var near := 0.0                    # 1 = at the water, 0 = far from it
var _players: Dictionary = {}
var _out: Dictionary = {}
var _task := -1
var _due := 0.0


func _ready() -> void:
	for n: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		p.volume_db = -80.0
		add_child(p)
		_players[n] = p
	var out := _out
	_task = WorkerThreadPool.add_task(func() -> void: compose(out), false, "sea sounds")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## x, y, z: the camera, in the world.
func update(delta: float, x: float, y: float, z: float, under: bool) -> void:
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
	_due -= delta
	if _due <= 0.0:
		_due = 0.4
		near = nearness(x, y, z)
	var rough := smoothstep(0.15, 1.1, Sea.rough * Sea.open_at(x))
	var want := {"lap": 0.0 if under else near * (0.45 + 0.35 * rough), "surf": 0.0 if under else near * rough, "deep": 1.0 if under else 0.0}
	for n: String in LOOPS:
		levels[n] = move_toward(levels[n], want[n], delta * (4.0 if n == "deep" else 0.8))
		var p: AudioStreamPlayer = _players[n]
		if levels[n] > 0.004:
			p.volume_db = linear_to_db(levels[n]) - 11.0
			if not p.playing:
				p.play()
		elif p.playing:
			p.stop()


static func nearness(x: float, y: float, z: float) -> float:
	var best := 60.0
	for r: float in RINGS:
		for k in 8:
			var a := k * TAU / 8.0
			var g := Sea.ground(x + cos(a) * r, z + sin(a) * r)
			if g > Sea.NONE and g < Sea.level:
				best = r
				break
		if best < 60.0:
			break
	best = Vector2(best, y - Sea.level).length()
	return pow(clampf(1.0 - best / 55.0, 0.0, 1.0), 1.6)


static func compose(out: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for n: String in LOOPS:
		var many := int(float(LOOPS[n]) * RATE)
		var over := RATE / 2
		var x := PackedFloat32Array()
		x.resize(many + over)
		var a := 0.0
		var b := 0.0
		var phase := 0.0
		var glug := 0.0
		var pitch := 300.0
		var slap := 0.0
		for i in many + over:
			var white := r.randf() * 2.0 - 1.0
			var t := float(i) / RATE
			match n:
				"lap":                 # little slaps against stone, and air gulped between them
					if r.randf() < 1.6 / RATE:
						slap = r.randf_range(0.4, 1.0)
						pitch = r.randf_range(180.0, 420.0)
						glug = slap
					slap *= 0.99985
					glug *= 0.9996
					pitch += 0.012
					a += (white - a) * 0.10
					b += (a - b) * 0.018
					phase += TAU * pitch / RATE
					x[i] = (a - b) * (0.25 + 1.3 * slap) + sin(phase) * glug * glug * 0.07
				"surf":                # breakers coming and going, no two alike
					var k := pow(0.5 + 0.5 * sin(t * TAU * 3.0 / 17.0), 3.0) + 0.7 * pow(0.5 + 0.5 * sin(t * TAU * 5.0 / 17.0 + 2.0), 4.0)
					a += (white - a) * (0.06 + 0.22 * k)
					b += (a - b) * 0.012
					x[i] = (a - b) * (0.25 + k)
				"deep":
					a += (white - a) * 0.018
					b += (a - b) * 0.018
					if r.randf() < 2.5 / RATE:
						glug = r.randf_range(0.2, 0.7)
						pitch = r.randf_range(250.0, 500.0)
					glug *= 0.9994
					pitch += 0.03
					phase += TAU * pitch / RATE
					x[i] = b * 3.0 + sin(phase) * glug * 0.05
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
