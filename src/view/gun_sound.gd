extends Node3D
## Every sound a gun makes, computed at start-up: no recordings yet, so nothing to license. A shot is a crack, a body and
## a thump from the gun's `voice` in data/guns.json, then what the surroundings make of it: open water, a street that
## throws it back, a roof overhead. Far shots arrive late, at the speed of sound. Child of the floating origin.

const Guns := preload("res://src/combat/guns.gd")
const Origin := preload("res://src/world/origin.gd")
const RATE := 22050
const SOUND := 343.0               # m/s
const VOICES := 28

var world: Origin
var _made: Dictionary = {}         # name -> AudioStreamWAV
var _out: Dictionary = {}          # name -> bytes, from the worker
var _task := -1
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _late: Array = []              # [due s, name, world position, volume dB, pitch, reach]
var _near := AudioStreamPlayer.new()
var _time := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Guns.prepare()
	for i in VOICES:
		var v := AudioStreamPlayer3D.new()
		v.bus = &"SFX"
		v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		v.attenuation_filter_cutoff_hz = 2600.0
		v.attenuation_filter_db = -26.0
		add_child(v)
		_voices.append(v)
	_near.bus = &"SFX"
	_near.max_polyphony = 6
	add_child(_near)
	var guns: Dictionary = Guns.rows
	var out := _out
	_task = WorkerThreadPool.add_task(func() -> void: compose(guns, out), false, "gun sounds")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func ready_() -> bool:
	return not _made.is_empty()


func _process(delta: float) -> void:
	_time += delta
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for n: String in _out:
			var w := AudioStreamWAV.new()
			w.format = AudioStreamWAV.FORMAT_16_BITS
			w.mix_rate = RATE
			w.data = _out[n]
			_made[n] = w
		_out.clear()
	for i in range(_late.size() - 1, -1, -1):
		if float(_late[i][0]) <= _time:
			var l: Array = _late[i]
			_late.remove_at(i)
			_play(l[1], l[2], l[3], l[4], l[5])


## at: world. reach: m at which it is still loud. Waits for the sound to get here.
func say(name: String, at: Vector3, db: float = 0.0, reach: float = 6.0, pitch: float = 1.0) -> void:
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(world.from_world(at.x, at.y, at.z)) if cam != null else 0.0
	var spread := pitch * (1.0 + (float(hash(_time + _next) & 255) / 255.0 - 0.5) * 0.05)
	if d < 12.0:
		_play(name, at, db, spread, reach)
	elif _late.size() < 80:
		_late.append([_time + d / SOUND, name, at, db, spread, reach])


## Not in the world: the player's own hands, the hit marker.
func tick(name: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if _made.has(name):
		_near.stream = _made[name]
		_near.volume_db = db
		_near.pitch_scale = pitch
		_near.play()


func _play(name: String, at: Vector3, db: float, pitch: float, reach: float) -> void:
	if not _made.has(name):
		return
	var v := _voices[_next]
	_next = (_next + 1) % VOICES
	v.stream = _made[name]
	v.position = world.from_world(at.x, at.y, at.z) - position
	v.volume_db = db
	v.unit_size = reach
	v.max_db = 3.0
	v.pitch_scale = pitch
	v.play()


## The gun itself, and the place around it.
## g: with what is on it. Behind a suppressor it is another sound, not only a quieter one.
func shot(gun: String, at: Vector3, mine: bool, g: Dictionary) -> void:
	var loud := float(g.loud)
	if bool(g.get("can", false)):
		say("hush", at, -5.0 if mine else -3.0, loud * 0.05, clampf(1.25 - loud / 1400.0, 0.7, 1.2))
		say("rack", at, -14.0, 3.0, 1.3)
		say("tail_" + place(at), at, -22.0 + loud / 200.0, loud * 0.05)
		return
	say("shot_" + gun, at, -3.0 if mine else 0.0, loud * 0.035)
	say("tail_" + place(at), at, -9.0 + loud / 200.0, loud * 0.05)


## What is around: "room" under a roof, "street" between walls, else "open".
func place(at: Vector3) -> String:
	var from := world.from_world(at.x, at.y + 0.2, at.z)
	var space := get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 12.0, 1)).is_empty():
		return "room"
	var walls := 0
	for i in 8:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 38.0, 1)).is_empty():
			walls += 1
	return "street" if walls >= 3 else "open"


# ------------------------------------------------------------------------------------------------------ making them
## Worker thread. Fills `out` with 16-bit mono samples.
static func compose(guns: Dictionary, out: Dictionary) -> void:
	for id: String in guns:
		var g: Dictionary = guns[id]
		if g.has("voice"):
			out["shot_" + id] = _shot(g.voice, hash(id))
	out["tail_open"] = _tail(1.7, 2.6, 420.0, [], 1)
	out["tail_street"] = _tail(1.3, 3.6, 900.0, [0.075, 0.13, 0.21, 0.34], 2)
	out["tail_room"] = _tail(0.6, 8.0, 1700.0, [0.012, 0.021, 0.034, 0.05], 3)
	# name: [s, noise 0..1, noise low-pass Hz, noise decay, [[tone Hz, loud, decay], ...]]
	const REST := {
		"stone": [0.16, 0.9, 3800.0, 46.0, [[310.0, 0.3, 60.0]]], "dirt": [0.2, 0.9, 700.0, 28.0, [[90.0, 0.5, 30.0]]], "wood": [0.18, 0.6, 1800.0, 50.0, [[240.0, 0.7, 34.0], [410.0, 0.3, 50.0]]],
		"glass": [0.4, 0.7, 9000.0, 24.0, [[3150.0, 0.25, 18.0], [4720.0, 0.2, 14.0], [6240.0, 0.15, 20.0]]], "metal": [0.4, 0.5, 5000.0, 60.0, [[840.0, 0.35, 16.0], [1910.0, 0.3, 14.0], [3130.0, 0.15, 20.0]]],
		"gong": [1.2, 0.5, 5000.0, 80.0, [[523.0, 0.4, 3.6], [1310.0, 0.35, 5.0], [2470.0, 0.2, 8.0]]], "flesh": [0.14, 0.8, 900.0, 38.0, [[130.0, 0.6, 40.0]]], "water": [0.35, 0.8, 1600.0, 13.0, [[180.0, 0.3, 24.0]]],
		"skip": [0.5, 0.15, 6000.0, 20.0, [[-2600.0, 0.5, 6.0]]], "whip": [0.09, 1.0, 9000.0, 70.0, [[1900.0, 0.2, 60.0]]], "swing": [0.22, 0.5, 900.0, 12.0, []], "blow": [0.16, 0.8, 1100.0, 40.0, [[110.0, 0.8, 34.0]]],
		"boom": [2.4, 0.95, 420.0, 2.6, [[46.0, 0.9, 3.4], [31.0, 0.7, 2.6]]], "whoosh": [0.7, 0.9, 900.0, 5.0, [[70.0, 0.4, 6.0]]], "fire": [0.5, 0.9, 1500.0, 7.0, [[95.0, 0.25, 9.0]]],
		"hush": [0.24, 0.95, 1500.0, 26.0, [[120.0, 0.55, 30.0], [64.0, 0.4, 22.0]]], "dry": [0.05, 0.5, 7000.0, 160.0, [[2100.0, 0.4, 130.0]]], "mag_out": [0.12, 0.5, 4200.0, 70.0, [[620.0, 0.35, 60.0]]], "mag_in": [0.12, 0.7, 5200.0, 60.0, [[430.0, 0.5, 50.0], [1700.0, 0.2, 80.0]]],
		"rack": [0.2, 0.6, 6500.0, 34.0, [[880.0, 0.25, 50.0], [2300.0, 0.15, 60.0]]], "draw": [0.18, 0.4, 2200.0, 24.0, []], "case": [0.18, 0.05, 9000.0, 60.0, [[5200.0, 0.3, 26.0], [7300.0, 0.2, 30.0]]],
		"spark": [0.22, 0.9, 7000.0, 22.0, [[120.0, 0.6, 14.0], [240.0, 0.4, 16.0], [360.0, 0.3, 20.0]]],
		"mark": [0.05, 0.3, 8000.0, 150.0, [[1500.0, 0.5, 80.0]]], "mark_down": [0.16, 0.2, 6000.0, 60.0, [[620.0, 0.6, 26.0], [930.0, 0.3, 30.0]]]}
	for n: String in REST:
		out[n] = _plain(REST[n], hash(n))


static func _pack(x: PackedFloat32Array, loud: float) -> PackedByteArray:
	var top := 0.001
	for v in x:
		top = maxf(top, absf(v))
	var b := PackedByteArray()
	b.resize(x.size() * 2)
	var k := loud / top * 32000.0
	var end := x.size()
	for i in end:
		b.encode_s16(i * 2, int(x[i] * k * minf(float(end - i) / 200.0, 1.0)))
	return b


static func _shot(voice: Array, s: int) -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var seconds := float(voice[0]) / 1000.0
	var deep := float(voice[1])
	var crack := float(voice[2])
	var body := float(voice[3])
	var n := int(seconds * RATE)
	var x := PackedFloat32Array()
	x.resize(n)
	var low := 0.0
	var mid := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / seconds
		var w := r.randf_range(-1.0, 1.0)
		var cut := lerpf(0.55, 0.05, minf(u * 2.5, 1.0))
		mid += (w - mid) * cut
		low += (mid - low) * cut
		phase += deep * (1.0 + 1.6 * exp(-t * 60.0)) / RATE
		var v := (w - mid) * crack * 1.3 * exp(-t * 150.0)
		v += low * body * 3.2 * exp(-u * 6.5)
		v += sin(phase * TAU) * body * 1.1 * exp(-u * 8.0)
		v += (w - mid) * 0.12 * exp(-absf(t - 0.055) * 420.0)      # the action
		x[i] = tanh(v * 2.2) * minf(t * 4000.0, 1.0)
	return _pack(x, 0.95)


static func _tail(seconds: float, decay: float, cut: float, echoes: Array, s: int) -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var n := int(seconds * RATE)
	var x := PackedFloat32Array()
	x.resize(n)
	var k := 1.0 - exp(-TAU * cut / RATE)
	var a := 0.0
	var b := 0.0
	for i in n:
		var t := float(i) / RATE
		var e := exp(-t * decay) * smoothstep(0.0, 0.05, t) * 0.7
		for j in echoes.size():
			var d := t - float(echoes[j])
			if d > 0.0:
				e += exp(-d * 26.0) * pow(0.72, j) * 1.5
		a += (r.randf_range(-1.0, 1.0) - a) * k
		b += (a - b) * k
		x[i] = b * e
	return _pack(x, 0.6)


static func _plain(row: Array, s: int) -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var n := int(float(row[0]) * RATE)
	var x := PackedFloat32Array()
	x.resize(n)
	var k := 1.0 - exp(-TAU * float(row[2]) / RATE)
	var a := 0.0
	for i in n:
		var t := float(i) / RATE
		a += (r.randf_range(-1.0, 1.0) - a) * k
		var v := a * float(row[1]) * exp(-t * float(row[3]))
		for tone: Array in row[4]:
			var hz := float(tone[0])
			# A tone below zero falls as it goes: a bullet that glanced off, turning over.
			v += sin(TAU * (hz * t if hz > 0.0 else -hz * t * (1.0 - 0.45 * t))) * float(tone[1]) * exp(-t * float(tone[2]))
		x[i] = v * minf(t * 3000.0, 1.0)
	return _pack(x, 0.8)
