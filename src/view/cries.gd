extends Node3D
## What a hurt body says without words: the air knocked out of somebody, a cry, a yell all the way down from a roof, moaning
## on the ground, the breath behind a punch. Everybody in the voice they have (src/pop/generator.gd voice()). Every screen
## works it out from what it sees there, so nothing is sent. Computed at start-up, no recordings. Child of the floating
## origin. docs/systems/tumble.md

const Person := preload("res://src/view/person.gd")
const Ragdoll := preload("res://src/view/ragdoll.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Cost := preload("res://src/core/cost.gd")
const RATE := 22050
const VOICES := 12
const TAKES := 2                   # that many of every kind and throat
const FAR := 55.0                  # m, past that only a yell is heard
const DEEP := 0.85                 # voice pitch the low throat is made at,
const HIGH := 1.17                 #   and the high one
const DROPS := 6.0                 # m/s down from which somebody yells
const MOANS := 3                   # that many at once are enough
## s, pitch at the start, in the middle and at the end (times the voice), vowel at the start and the end, how rough, how much
## breath, s it takes to come in, share of it that dies away
const KINDS := {
	"oof": [0.24, 1.25, 0.95, 0.65, "u", "u", 0.35, 0.75, 0.008, 0.75], "ah": [0.36, 1.5, 1.7, 1.05, "a", "e", 0.45, 0.35, 0.010, 0.55], "cry": [0.95, 1.7, 2.3, 1.25, "a", "a", 0.75, 0.30, 0.025, 0.45],
	"yell": [2.4, 1.9, 2.6, 2.3, "a", "o", 0.55, 0.22, 0.05, 0.10], "moan": [1.25, 0.95, 1.10, 0.80, "m", "u", 0.20, 0.40, 0.22, 0.55], "groan": [0.75, 1.05, 0.90, 0.65, "o", "m", 0.55, 0.60, 0.03, 0.70],
	"huh": [0.17, 1.15, 1.10, 0.90, "e", "u", 0.20, 0.95, 0.006, 0.70]}
## Hz of the first three resonances in a low throat
const VOWELS := {"a": [730.0, 1150.0, 2450.0], "e": [560.0, 1500.0, 2450.0], "o": [510.0, 880.0, 2400.0], "u": [380.0, 900.0, 2250.0], "m": [260.0, 1000.0, 2200.0]}
const LOUD := {"oof": -7.0, "ah": -3.0, "cry": 1.0, "yell": 3.0, "moan": -12.0, "groan": -7.0, "huh": -13.0}

class Throat:
	var rate := 1.0                # how fast their takes run
	var high := false
	var quiet := 0.0               # s until they say anything again
	var moan := 3.0                # s until the next one
	var down := 0.0                # m/s they fell with a frame ago
	var yells := false
	var fell := false
	var player: AudioStreamPlayer3D = null
	var seen := 0

var world: Node3D
var crowd: Dictionary              # id -> Person: src/view/people.gd `shown`
var me := 0
var on_fire := Callable()          # () -> Array of ids
var heard: Dictionary = {}         # kind -> how often, for tests
var _throats: Dictionary = {}
var _made: Dictionary = {}
var _out: Dictionary = {}
var _task := -1
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _n := 0
var _r := RandomNumberGenerator.new()      # only for the ear, so not from the state


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_r.randomize()
	for i in VOICES:
		var v := AudioStreamPlayer3D.new()
		v.bus = &"SFX"
		v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		v.attenuation_filter_cutoff_hz = 3400.0
		v.attenuation_filter_db = -20.0
		add_child(v)
		_voices.append(v)
	var out := _out
	_task = WorkerThreadPool.add_task(func() -> void: compose(out), false, "cries")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func ready_() -> bool:
	return not _made.is_empty()


## src/combat/combat.gd `hit`. Their own machine guesses first and is told later: the second one falls into the pause.
func hit(id: int, zone: int, _at: Vector3, _by: int, took: float, health: float, _sure: bool) -> void:
	if not crowd.has(id) or took <= 1.0:
		return
	if health == 0.0:
		_say(id, "oof" if zone == 0 or _r.randf() < 0.5 else "groan", true)
	elif took >= 26.0:
		_say(id, "cry")
	elif took >= 9.0:
		_say(id, "ah")
	else:
		_say(id, "oof")


## The breath behind a blow.
func effort(id: int) -> void:
	if crowd.has(id) and _r.randf() < 0.6:
		_say(id, "huh")


func update(delta: float, ear: Vector3) -> void:
	var t0 := Cost.begin()
	_ready_yet()
	_n += 1
	var burns: Array = on_fire.call() if on_fire.is_valid() else []
	var moaning := 0
	for id: int in crowd:
		var p: Person = crowd[id]
		var far := p.global_position.distance_to(ear)
		if far > FAR * 2.0:
			continue
		var doll := p.doll
		if doll == null and not p.hurts() and not _throats.has(id) and not burns.has(id):
			continue
		var t := _of(id)
		t.seen = _n
		t.quiet -= delta
		if t.player != null and is_instance_valid(t.player):
			t.player.position = p.global_position - global_position + Vector3.UP * (1.5 if doll == null else 0.4)
		var alive := doll == null or doll.alive
		var down := 0.0
		if doll != null:
			down = maxf(-doll.speed_of(Ragdoll.P.HIPS).y, 0.0)
		elif not p.on_foot():
			down = p.falls()
		if alive and down > DROPS and not t.yells:
			t.yells = true
			t.quiet = 0.0
			_say(id, "yell")
		elif t.down > 3.5 and down < t.down * 0.4:              # and there is the ground
			if t.yells and t.player != null:
				t.player.stop()
			t.yells = false
			t.quiet = 0.0
			if alive:
				_say(id, "groan" if t.down > 5.0 else "oof")
		t.down = down
		if doll != null and not t.fell and alive:
			_say(id, "oof")
		t.fell = doll != null
		if burns.has(id) and alive and t.quiet <= 0.0:
			_say(id, "cry")
		if alive and p.hurts() and far < 22.0 and p.cold <= 0.0:
			t.moan -= delta
			if t.moan <= 0.0 and moaning < MOANS:
				t.moan = _r.randf_range(3.5, 8.0) if doll != null else _r.randf_range(8.0, 18.0)
				moaning += 1
				_say(id, "moan" if _r.randf() < 0.75 else "groan")
	if _n % 120 == 0:
		for id: int in _throats.keys():
			if (_throats[id] as Throat).seen < _n - 600:
				_throats.erase(id)
	Cost.end(&"cries", t0)


func _of(id: int) -> Throat:
	if not _throats.has(id):
		var t := Throat.new()
		var v := Outfit.Gen.voice(Outfit.number_of(id))
		var pitch := float(v.pitch)
		t.high = pitch > 1.0
		t.rate = pitch / (HIGH if t.high else DEEP)
		t.moan = _r.randf_range(1.5, 4.0)
		_throats[id] = t
	return _throats[id]


func _say(id: int, kind: String, last: bool = false) -> void:
	var t := _of(id)
	t.seen = _n
	if t.quiet > 0.0 and not last:
		return
	t.quiet = float((KINDS[kind] as Array)[0]) + (0.12 if kind != "huh" else 0.0)
	heard[kind] = int(heard.get(kind, 0)) + 1
	var name_ := "%s_%d_%d" % [kind, int(t.high), _r.randi() % TAKES]
	if not _made.has(name_):
		return
	if t.player != null and t.player.playing:
		t.player.stop()                # one mouth
	var v := _voices[_next]
	_next = (_next + 1) % VOICES
	for o: Throat in _throats.values():
		if o.player == v:
			o.player = null
	t.player = v
	var p: Person = crowd[id]
	v.stream = _made[name_]
	v.position = p.global_position - global_position + Vector3.UP * (1.5 if p.doll == null else 0.4)
	v.volume_db = float(LOUD[kind]) - (5.0 if id == me else 0.0)
	v.unit_size = 7.0
	v.max_distance = FAR * (3.0 if kind == "yell" else 1.0)
	v.pitch_scale = t.rate * _r.randf_range(0.96, 1.04)
	v.play()


func _ready_yet() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	for n: String in _out:
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = RATE
		w.data = _out[n]
		_made[n] = w
	_out.clear()


# ------------------------------------------------------------------------------------------------------ making them
## Worker thread: name -> 16-bit mono samples.
static func compose(out: Dictionary) -> void:
	for kind: String in KINDS:
		for high in 2:
			for take in TAKES:
				out["%s_%d_%d" % [kind, high, take]] = _voice(KINDS[kind], high == 1, hash([kind, high, take]))


## Folds in the throat open and shut, breath goes past them, and mouth and throat ring with both.
static func _voice(k: Array, high: bool, s: int) -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var seconds := float(k[0]) * r.randf_range(0.88, 1.15)
	var n := int(seconds * RATE)
	var hz := (212.0 if high else 122.0) * r.randf_range(0.95, 1.06)
	var from: Array = VOWELS[k[4]]
	var to: Array = VOWELS[k[5]]
	var rough := float(k[6])
	var breath := float(k[7])
	var comes := float(k[8])
	var dies := float(k[9])
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	var turn := 0
	var weak := 1.0
	var bent := 1.0
	var was := 0.0
	var air := 0.0
	var last := 0.0
	var a1 := PackedFloat32Array([0, 0, 0])
	var a2 := PackedFloat32Array([0, 0, 0])
	var c1 := PackedFloat32Array([0, 0, 0])
	var c2 := PackedFloat32Array([0, 0, 0])
	var gain := PackedFloat32Array([0, 0, 0])
	var wide := [90.0, 120.0, 190.0]
	var part := [1.0, 0.62, 0.30]
	for i in n:
		var t := float(i) / RATE
		var u := float(i) / n
		if i % 64 == 0:
			for j in 3:
				var f := lerpf(from[j], to[j], smoothstep(0.1, 0.9, u)) * (1.16 if high else 1.0)
				var q := exp(-PI * float(wide[j]) / RATE)
				c1[j] = 2.0 * q * cos(TAU * f / RATE)
				c2[j] = -q * q
				gain[j] = (1.0 - q) * float(part[j]) * 2.0
		var tune := lerpf(k[1], k[2], smoothstep(0.0, 0.35, u)) if u < 0.35 else lerpf(k[2], k[3], smoothstep(0.35, 1.0, u))
		phase += hz * tune * bent * (1.0 + 0.018 * sin(TAU * 5.6 * t)) / RATE
		if phase >= 1.0:
			phase -= 1.0
			turn += 1
			bent = 1.0 + r.randf_range(-0.03, 0.03) * (0.4 + rough * 2.0)
			weak = 1.0 - rough * (0.45 if turn % 2 == 0 else 0.0) - r.randf() * rough * 0.3
		var open := 0.0
		if phase < 0.6:
			var o := phase / 0.6
			open = o * o * (3.0 - 2.0 * o) if o < 0.7 else 0.784 * (1.0 - (o - 0.7) / 0.3)
		var folds := (open - was) * 9.0 * weak
		was = open
		air += (r.randf_range(-1.0, 1.0) - air) * 0.6
		var e := smoothstep(0.0, comes, t) * (1.0 - smoothstep(1.0 - dies, 1.0, u))
		var goes := folds * (1.0 - 0.55 * breath) + air * breath * (0.10 + 0.22 * open + 0.25 * smoothstep(1.0 - dies, 1.0, u))
		var y := 0.0
		for j in 3:
			var v := goes * gain[j] + c1[j] * a1[j] + c2[j] * a2[j]
			a2[j] = a1[j]
			a1[j] = v
			y += v if j != 1 else -v
		var bright := y - 0.72 * last      # out of the mouth the high parts carry further
		last = y
		x[i] = tanh(bright * 4.0) * e
	return _pack(x)


static func _pack(x: PackedFloat32Array) -> PackedByteArray:
	var top := 0.001
	for v in x:
		top = maxf(top, absf(v))
	var b := PackedByteArray()
	b.resize(x.size() * 2)
	for i in x.size():
		b.encode_s16(i * 2, int(x[i] / top * 27000.0 * minf(float(x.size() - i) / 200.0, 1.0)))
	return b
