extends Node3D
## Footsteps: whoever is near and walks is heard, on what they walk on, wet or dry, creeping or running. src/view/person.gd
## says when a foot came down. All computed at start-up, no recordings. Child of the floating origin. docs/systems/player.md

const Person := preload("res://src/view/person.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const Cost := preload("res://src/core/cost.gd")
const RATE := 22050
const VOICES := 18
const EACH := 5                    # that many of every kind, so that no two in a row are the same
const FAR := 24.0                  # m, past that nobody hears a shoe
const MOST := 5                    # rays a frame for other people
## heel, sole and grit of a step: [thud Hz, thud, knock Hz, knock, scuff Hz, scuff, crumbs a second, s]
const KINDS := {
	"stone": [92.0, 0.75, 410.0, 0.30, 2600.0, 0.55, 40.0, 0.20], "grit": [80.0, 0.45, 260.0, 0.05, 4300.0, 0.65, 900.0, 0.26], "soft": [64.0, 0.85, 150.0, 0.05, 900.0, 0.55, 160.0, 0.24],
	"wood": [118.0, 0.90, 236.0, 0.60, 1300.0, 0.28, 10.0, 0.24], "metal": [105.0, 0.55, 760.0, 0.50, 3200.0, 0.30, 10.0, 0.34], "snow": [70.0, 0.35, 200.0, 0.0, 2300.0, 0.75, 2600.0, 0.30],
	"splash": [70.0, 0.25, 330.0, 0.05, 3000.0, 0.60, 300.0, 0.34], "wet": [60.0, 0.0, 200.0, 0.0, 5200.0, 0.50, 120.0, 0.16]}

var world: Node3D
var crowd: Dictionary              # id -> Person: src/view/people.gd `shown`
var me := 0                        # whose shoes are our own
var room := Callable()             # (world position) -> what the floor in there is, "" outside: src/interiors/interiors.gd
var last := ""                     # what we trod on last
var heard := 0                     # steps so far, everybody's
var _made: Dictionary = {}
var _out: Dictionary = {}
var _task := -1
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _which := 0
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ray.collision_mask = 1
	for i in VOICES:
		var v := AudioStreamPlayer3D.new()
		v.bus = &"Steps"
		v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		v.max_distance = FAR * 1.4
		v.attenuation_filter_cutoff_hz = 3200.0
		v.attenuation_filter_db = -20.0
		add_child(v)
		_voices.append(v)
	var out := _out
	_task = WorkerThreadPool.add_task(func() -> void: compose(out), false, "footsteps")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func ready_() -> bool:
	return not _made.is_empty()


func update(ear: Vector3) -> void:
	var t0 := Cost.begin()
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
	var left := MOST
	for id: int in crowd:
		var p: Person = crowd[id]
		if p.trod == 0:
			continue
		var feet := p.trod
		var fell := p.fell
		p.trod = 0
		p.fell = 0.0
		var d := p.global_position.distance_to(ear)
		if d > FAR or id != me and left <= 0:
			continue
		if id != me:
			left -= 1
		_step(p, feet, fell, id == me)
	Cost.end(&"steps", t0)


func _step(p: Person, feet: int, fell: float, own: bool) -> void:
	var side := -0.1 if feet == 1 else (0.1 if feet == 2 else 0.0)
	var at := p.to_global(Vector3(side, 0.0, 0.0))
	_ray.from = at + Vector3.UP * 0.5
	_ray.to = at + Vector3.DOWN * 0.45
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return
	var on := Underfoot.surface(hit.collider, hit.shape, hit.face_index, hit.position)
	var kind := kind_of(on)
	if on == "concrete" and room.is_valid():
		var w: PackedFloat64Array = world.to_world(at)
		var in_ := String(room.call(Vector3(w[0], w[1], w[2])))
		kind = in_ if in_ != "" else kind
	var wet := Underfoot.wetness > 0.4 and on.begins_with("tarmac") and Underfoot.pool(at.x, at.z) > 0.003
	if own:
		last = "splash" if wet else kind
	heard += 1
	var pace := p.pace()
	# A creeping shoe is set down, a running one is thrown.
	var db := lerpf(-21.0, -5.0, smoothstep(0.6, 6.5, pace)) - 9.0 * p.crouched() + (0.0 if own else 1.5)
	if fell > 0.0:
		db = clampf(-12.0 + fell * 1.7, -9.0, 3.0)
	var pitch := (1.06 - 0.12 * p.tall) * (0.9 if fell > 0.0 else 1.0) + 0.05
	_play(kind, at, db, pitch)
	if wet:
		_play("splash", at, db + 1.0, pitch)
	elif Underfoot.wetness > 0.55 and kind == "stone" and on.begins_with("tarmac"):
		_play("wet", at, db - 5.0, pitch)


static func kind_of(on: String) -> String:
	if on == "planks":
		return "wood"
	if on == "metal":
		return "metal"
	if on.begins_with("snow"):
		return "snow"
	match String(Surfaces.get_def(on).sound):
		"gravel": return "grit"
		"soft": return "soft"
	return "stone"


func _play(kind: String, at: Vector3, db: float, pitch: float) -> void:
	_which = (_which + 1 + (hash(at.x) & 1)) % EACH
	var name_ := "%s%d" % [kind, _which]
	if not _made.has(name_):
		return
	var v := _voices[_next]
	_next = (_next + 1) % VOICES
	v.stream = _made[name_]
	v.global_position = at
	v.volume_db = db
	v.unit_size = 3.0
	v.max_db = 3.0
	v.pitch_scale = pitch * (0.95 + 0.1 * float(hash(at.z) & 255) / 255.0)
	v.play()


# ------------------------------------------------------------------------------------------------------ making them
## Worker thread. The heel lands, the sole rolls down after it and what lies under it crunches.
static func compose(out: Dictionary) -> void:
	for kind: String in KINDS:
		for i in EACH:
			out["%s%d" % [kind, i]] = _one(KINDS[kind], hash(kind) + i * 7919)


static func _one(row: Array, s: int) -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var n := int(float(row[7]) * RATE * r.randf_range(0.9, 1.1))
	var x := PackedFloat32Array()
	x.resize(n)
	var rolls := r.randf_range(0.055, 0.085)   # s from the heel to the ball of the foot
	var thud := float(row[0]) * r.randf_range(0.9, 1.1)
	var knock := float(row[2]) * r.randf_range(0.88, 1.12)
	var k := 1.0 - exp(-TAU * float(row[4]) * r.randf_range(0.85, 1.15) / RATE)
	var chance := float(row[6]) / RATE
	var a := 0.0
	var b := 0.0
	var crumb := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t - rolls
		var w := r.randf_range(-1.0, 1.0)
		a += (w - a) * k
		b += (a - b) * 0.05
		var v := sin(TAU * thud * t * (1.0 + 0.5 * exp(-t * 70.0))) * float(row[1]) * exp(-t * 48.0)
		v += (sin(TAU * knock * t) + 0.4 * sin(TAU * knock * 2.37 * t)) * float(row[3]) * exp(-t * 62.0) * 0.6
		var grit := exp(-t * 85.0) * 0.8
		if u > 0.0:
			v += sin(TAU * thud * 1.35 * u) * float(row[1]) * 0.42 * exp(-u * 60.0)
			grit += exp(-u * 34.0) * 0.55
		if r.randf() < chance:
			crumb = r.randf_range(0.3, 1.0) * exp(-absf(t - rolls * 0.8) * 11.0)
		crumb *= 0.955
		v += (a - b) * float(row[5]) * (grit + crumb * 1.1)
		x[i] = tanh(v * 1.5) * minf(t * 1600.0, 1.0) * minf(float(n - i) / 400.0, 1.0)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(x[i], -1.0, 1.0) * 24000.0))
	return bytes
