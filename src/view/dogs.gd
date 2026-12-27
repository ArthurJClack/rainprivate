extends Node3D
## Dogs out with whoever they live with: at their side on a leash, and gone home on their own when something happens.
## In between they sniff at the ground, sit down, look about and look up at whoever holds the leash.
## They bark at runners, at a gun in somebody's hand and at each other, each as much as it is that sort of dog, and come over
## to be petted. Nothing but looks: the host only says who has one along (a bit of src/pop/residents.gd looks()) and who pets
## it. Which dog it is comes from the number of the person, like everything else about them. Child of the floating origin;
## src/view/people.gd moves it along.

const DogMesh := preload("res://src/view/dog_mesh.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const FURS := [Color(0.16, 0.095, 0.045), Color(0.03, 0.028, 0.026), Color(0.42, 0.33, 0.21), Color(0.45, 0.43, 0.40), Color(0.24, 0.12, 0.05), Color(0.12, 0.12, 0.125)]
const RUNS := 6.5                  # m/s, when it bolts
const MINDS := 9.0                 # m to what it barks at
const HURRY := 4.3                 # m/s from which somebody runs
const RATE := 22050

enum Mood { NONE, SNIFF, SIT, LOOK, UP }

class Dog:
	var node: Node3D
	var legs: Array[Node3D] = []
	var at := Vector3.ZERO         # local to this node, which is where the floating origin is
	var yaw := 0.0
	var step := 0.0
	var size := 1.0
	var seen := 0
	var loose := 0.0               # s since it ran
	var way := Vector3.ZERO
	var leash: MeshInstance3D
	var wild := 0.5                # 0 sleeps through anything .. 1 barks at the wind
	var cross := 0.0               # s it goes on barking
	var bark := 0.0                # s until the next one
	var hop := 0.0                 # 1 .. 0 after each
	var bored := 0.0               # s it has had enough of another dog
	var head: Node3D
	var tail: Node3D
	var tongue: Node3D
	var stance := Vector2(0.46, 0.47)   # how high its hips are, how far apart front and back
	var turn := Vector2.ZERO       # the head: up, left
	var sit := 0.0                 # 0 .. 1
	var warm := 0.0                # 0 .. 1, pants above a half
	var wag := 0.0

var all: Dictionary = {}           # person id -> Dog
var folk: Dictionary = {}          # person id -> [local position, m/s, a gun in hand]: who else is about, a frame old
var barked := 0                    # so far, for tests
var _petted: Dictionary = {}       # whose dog -> [who pets it, s left]
var _voices: Array[AudioStreamPlayer3D] = []
var _bark: AudioStreamWAV = null
var _task := -1
var _out: Array = []
var _n := 0
var _time := 0.0
var _r := RandomNumberGenerator.new()      # only for eye and ear, so not from the state
static var _rope: StandardMaterial3D = null


func _ready() -> void:
	_r.randomize()
	for i in 3:
		var v := AudioStreamPlayer3D.new()
		v.bus = &"SFX"
		v.unit_size = 9.0
		v.max_distance = 140.0
		add_child(v)
		_voices.append(v)
	var out := _out
	_task = WorkerThreadPool.add_task(func() -> void: out.append(_compose()), false, "a bark")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func begin() -> void:
	_n += 1


## Somebody, seen this frame.
func note(id: int, at: Vector3, speed: float, armed: bool) -> void:
	folk[id] = [at, speed, armed]


## who: a player's person, with a hand on the dog of owner.
func pet(owner_: int, who: int, s: float) -> void:
	_petted[owner_] = [who, s]


## Does this one have a hand on a dog?
func pets(who: int) -> bool:
	for p: Array in _petted.values():
		if p[0] == who:
			return true
	return false


## What it barks at, or INF: a gun or a runner close by, then another dog.
func _what(id: int, d: Dog) -> Vector3:
	var out := Vector3.INF
	var least := MINDS * (0.4 + 0.6 * d.wild)
	for o: int in folk:
		var f: Array = folk[o]
		var there: Vector3 = f[0]
		if o == id or absf(there.y - d.at.y) > 2.5 or not (bool(f[2]) or float(f[1]) > HURRY):
			continue
		var gap := there.distance_to(d.at)
		if gap < least:
			least = gap
			out = there
	if out == Vector3.INF and d.bored <= 0.0:
		for o: int in all:
			if o != id and (all[o] as Dog).seen >= _n - 1 and (all[o] as Dog).at.distance_to(d.at) < 1.5 + 4.0 * d.wild:
				return (all[o] as Dog).at
	return out


## at: where they stand, local. hand: the left one, or INF when nobody drew it.
func show_one(id: int, at: Vector3, yaw: float, vel: Vector3, hand: Vector3, delta: float) -> void:
	var d: Dog = all.get(id)
	if d == null:
		if not _read(id):              # its models: some other thread is at it
			return
		d = _make(id)
		d.at = at + Basis(Vector3.UP, yaw) * Vector3(-0.6, 0, -0.2)
		d.yaw = yaw
		all[id] = d
	d.seen = _n
	d.loose = 0.0
	var side := Basis(Vector3.UP, yaw)
	var speed := vel.length()
	# At heel while they walk; when they stand, it looks around within reach of the leash.
	var nose := fposmod(_time * 0.11 + id * 0.37, 1.0)
	var to := at + (side * Vector3(-0.55, 0, -0.45 - 0.25 * sin(_time * 0.6 + id)) if speed > 0.3 else side * Vector3(-0.35 - 0.6 * absf(sin(nose * TAU)), 0, -0.75 * cos(nose * TAU)))
	var gap := (to - d.at) * Vector3(1, 0, 1)
	var face := Vector3.INF
	var hand_on: Array = _petted.get(id, [])
	d.bored = maxf(d.bored - delta, 0.0)
	if not hand_on.is_empty() and folk.has(hand_on[0]):
		face = folk[hand_on[0]][0]
		gap = (face + ((d.at - face) * Vector3(1, 0, 1)).normalized() * (0.42 + 0.42 * d.size) - d.at) * Vector3(1, 0, 1)
		d.cross = 0.0
	else:
		var foe := _what(id, d)
		if foe != Vector3.INF and d.wild > 0.22:
			d.cross = 0.8 + 2.2 * d.wild
			face = foe
			gap = (at + ((foe - at) * Vector3(1, 0, 1)).normalized() * 1.15 - d.at) * Vector3(1, 0, 1)
	var mood := _mood(id) if speed < 0.3 and face == Vector3.INF else Mood.NONE
	if mood == Mood.SIT and gap.length() < 1.6 or d.sit > 0.4 and speed < 0.3 and face == Vector3.INF:
		gap = Vector3.ZERO             # up again before it goes anywhere
	d.sit = move_toward(d.sit, float(mood == Mood.SIT), delta * 2.6)
	var go := gap * minf(delta * 3.5, 1.0) + vel * delta * 0.55 * float(speed > 0.3)
	if gap.length() < 0.12 and speed < 0.3:
		go = Vector3.ZERO
	_step(d, go, at.y, delta)
	if face != Vector3.INF:
		d.yaw = lerp_angle(d.yaw, atan2(d.at.x - face.x, d.at.z - face.z), 1.0 - exp(-9.0 * delta))
	_speak(d, delta, not hand_on.is_empty())
	_pose(d, id, mood, at, not hand_on.is_empty(), delta)
	d.leash.visible = hand != Vector3.INF
	if d.leash.visible:
		var neck := to_local(d.head.to_global(Vector3(0, 0.09, -0.08)))
		_string(d.leash, hand, neck)


## The rest: whoever is gone from sight takes the dog along, whoever got into something lets go of it.
func finish(delta: float, there: Callable) -> void:
	_time += delta
	for o: int in _petted.keys():
		_petted[o][1] = float(_petted[o][1]) - delta
		if float(_petted[o][1]) <= 0.0:
			_petted.erase(o)
	folk.clear()
	for id: int in all.keys():
		var d: Dog = all[id]
		if d.seen == _n:
			continue
		if d.loose == 0.0 and not there.call(id):
			d.loose = 99.0
		d.loose += delta
		d.leash.visible = false
		if d.way == Vector3.ZERO:
			d.way = Vector3.FORWARD.rotated(Vector3.UP, d.yaw)
		if d.loose > 4.0:
			d.node.queue_free()
			all.erase(id)
			continue
		d.sit = 0.0
		_step(d, d.way * RUNS * delta, d.at.y, delta)
		d.tail.rotation = Vector3(1.1, 0, 0)       # tucked in
		d.head.rotation = Vector3(-0.35, 0, 0)


## What it is up to while nobody goes anywhere: something else every few seconds, each dog in its own time.
func _mood(id: int) -> Mood:
	var h := hash(Vector2i(id, int(_time / 5.5 + fposmod(id * 0.37, 1.0)))) % 100
	return Mood.SNIFF if h < 38 else Mood.SIT if h < 68 else Mood.LOOK if h < 84 else Mood.UP


## Head, tail, tongue, and sitting: the back goes down, the front legs stay straight, the hind ones fold up under it.
func _pose(d: Dog, id: int, mood: Mood, owner_at: Vector3, happy: bool, delta: float) -> void:
	var s := smoothstep(0.0, 1.0, d.sit)
	var lean := asin(clampf(0.70 * d.stance.x / d.stance.y, 0.0, 0.8)) * s
	if s > 0.0:
		var drop := d.stance.x - (d.stance.x * cos(lean) + d.stance.y * 0.457 * sin(lean))
		d.node.rotation.x += lean
		d.node.position.y += drop * d.size
		for k in 4:                    # behind, the thigh lies forward and the shin comes back under it
			DogMesh.bend(d.legs[k], d.legs[k].rotation.x - lean if k < 2 else 1.38 * s - lean, 0.0 if k < 2 else -2.55 * s)
	var look := Vector2(0.0, 0.10 * sin(_time * 0.9 + id))
	var quick := 5.0
	if happy:
		look = Vector2(0.28 + 0.06 * sin(_time * 5.0), 0.25 * sin(_time * 1.7))
	elif d.cross > 0.0:
		look = Vector2(0.10 + 0.35 * d.hop, 0.0)
		quick = 20.0
	else:
		match mood:
			Mood.SNIFF: look = Vector2(-1.25 + 0.07 * sin(_time * 13.0), 0.45 * sin(_time * 1.3 + id))
			Mood.LOOK, Mood.SIT: look = Vector2(0.05, 0.85 * sin(_time * 0.55 + id) * absf(sin(_time * 0.8 + id * 2.0)))
			Mood.UP:                   # what now?
				var there := Basis(Vector3.UP, -d.yaw) * (owner_at - d.at)
				look = Vector2(0.45, clampf(atan2(-there.x, -there.z), -1.1, 1.1))
	d.turn = d.turn.lerp(look, 1.0 - exp(-quick * delta))
	d.head.rotation = Vector3(d.turn.x - lean * 0.75, d.turn.y, 0.0)
	var amp := 0.75 if happy else 0.12 if d.cross > 0.0 else 0.5 if mood == Mood.UP else 0.10 if mood == Mood.SNIFF or mood == Mood.SIT else 0.26
	d.wag += delta * (19.0 if happy or d.cross > 0.0 else 12.0 if mood == Mood.UP else 7.0)
	d.tail.rotation = d.tail.rotation.lerp(Vector3(-0.35 if happy or d.cross > 0.0 else 0.5 * s, 0, 0), 1.0 - exp(-6.0 * delta))
	d.tail.rotation.y = sin(d.wag) * amp
	d.warm = clampf(d.warm + delta * (0.5 if happy else 0.04 if mood == Mood.NONE else -0.03), 0.0, 1.0)
	d.tongue.visible = d.warm > 0.5 and d.cross <= 0.0 and mood != Mood.SNIFF
	if d.tongue.visible:
		d.tongue.rotation.x = 0.10 * sin(_time * 17.0)


## Barks while it is cross, and the whole back end wags when somebody is nice to it.
func _speak(d: Dog, delta: float, happy: bool) -> void:
	d.hop = maxf(d.hop - delta * 5.0, 0.0)
	if happy:
		d.node.rotation += Vector3(-0.05, 0.16 * sin(_time * 21.0), 0.05 * sin(_time * 21.0))
		return
	if d.cross <= 0.0:
		return
	d.cross -= delta
	d.bark -= delta
	if d.bark <= 0.0:
		d.bark = _r.randf_range(0.3, 0.55) if _r.randf() < 0.65 else _r.randf_range(0.8, 1.7)
		d.hop = 1.0
		if d.bored <= 0.0 and _r.randf() < 0.12:
			d.bored = 25.0             # that other dog has been told
		_say(d)
	d.node.position.y += 0.05 * d.hop * d.size
	d.node.rotation.x += 0.10 * d.hop


func _say(d: Dog) -> void:
	barked += 1
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_bark = AudioStreamWAV.new()
		_bark.format = AudioStreamWAV.FORMAT_16_BITS
		_bark.mix_rate = RATE
		_bark.data = _out[0]
	for v in _voices:
		if not v.playing:
			v.stream = _bark
			v.position = d.at + Vector3.UP * 0.6 * d.size
			v.pitch_scale = lerpf(1.75, 0.8, (d.size - 0.5) * 2.0) * _r.randf_range(0.94, 1.06)
			v.volume_db = lerpf(-7.0, 1.0, (d.size - 0.5) * 2.0)
			v.play()
			return


## One bark: a throat that opens and shuts, up and down again in a fifth of a second.
static func _compose() -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var n := int(0.24 * RATE)
	var out := PackedByteArray()
	out.resize(n * 2)
	var phase := 0.0
	var a := 0.0
	var b := 0.0
	for i in n:
		var u := float(i) / n
		phase += (330.0 + 260.0 * sin(minf(u * 1.5, 1.0) * PI) * (1.0 - 0.3 * u) + 40.0 * r.randf_range(-1.0, 1.0)) / RATE
		var w := r.randf_range(-1.0, 1.0)
		a += (w - a) * 0.45
		b += (a - b) * 0.12
		var v := 0.0
		for k in 6:
			v += sin(phase * TAU * (k + 1)) * [0.7, 1.0, 0.8, 0.45, 0.25, 0.15][k]
		var open := smoothstep(0.0, 0.06, u) * pow(1.0 - u, 1.6)
		out.encode_s16(i * 2, int(clampf((v * 0.30 + (a - b) * 0.75) * open, -1.0, 1.0) * 26000.0))
	return out


func shift(by: Vector3) -> void:
	for d: Dog in all.values():
		d.at += by


func _step(d: Dog, go: Vector3, y: float, delta: float) -> void:
	var speed := go.length() / maxf(delta, 0.001)
	d.at += go
	d.at.y = lerpf(d.at.y, y, 1.0 - exp(-10.0 * delta))
	if speed > 0.25:
		d.yaw = lerp_angle(d.yaw, atan2(-go.x, -go.z), 1.0 - exp(-7.0 * delta))
	d.step += speed * delta / (0.62 * d.size) * TAU
	var trot := smoothstep(0.2, 1.4, speed)
	var run := smoothstep(3.5, 5.5, speed)
	d.node.position = d.at + Vector3.UP * (0.02 * trot + 0.09 * run) * absf(sin(d.step * 0.5))
	d.node.rotation = Vector3(sin(d.step) * 0.11 * run, d.yaw, 0.02 * trot * sin(d.step))
	for k in 4:                        # a trot goes crosswise, a gallop in pairs
		var p := lerpf(0.0 if k == 0 or k == 3 else PI, 0.0 if k < 2 else 2.6, run)
		var lift := maxf(cos(d.step + p), 0.0) * trot
		DogMesh.bend(d.legs[k], sin(d.step + p) * lerpf(0.42, 0.95, run) * trot, lift * (-1.1 if k < 2 else 0.7))


## Which one is theirs: [kind, size, fur, the other color, what its coat and collar come from].
static func _which(id: int) -> Array:
	var r := Outfit.Gen.dice("dog", Outfit.number_of(id))
	var kind: Dictionary = DogMesh.KINDS[r.randi() % DogMesh.KINDS.size()]
	var size := r.randf_range(float(kind.size[0]), float(kind.size[1]))
	var fur: Color = FURS[r.randi() % FURS.size()]
	var other: Color = FURS[(FURS.find(fur) + 1 + r.randi() % (FURS.size() - 1)) % FURS.size()]
	return [kind, size, fur, other, r.randi() & 0xffff]


static func _read(id: int) -> bool:
	var w := _which(id)
	return DogMesh.read(w[0], w[4])


func _make(id: int) -> Dog:
	var d := Dog.new()
	var w := _which(id)
	var kind: Dictionary = w[0]
	d.size = w[1]
	d.wild = Outfit.Gen.dice("bark", Outfit.number_of(id)).randf()
	d.node = DogMesh.build(kind, w[2], w[3], false, d.legs, w[4])
	d.head = d.node.get_node(^"Head")
	d.tail = d.node.get_node(^"Tail")
	d.tongue = d.head.get_node(^"Tongue")
	d.stance = DogMesh.stance(kind)
	d.node.scale = Vector3.ONE * d.size
	add_child(d.node)
	d.leash = MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.006
	m.bottom_radius = 0.006
	m.height = 1.0
	m.radial_segments = 4
	m.rings = 0
	d.leash.mesh = m
	if _rope == null:
		_rope = StandardMaterial3D.new()
		_rope.albedo_color = Color(0.35, 0.05, 0.04)
	d.leash.material_override = _rope
	d.leash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(d.leash)
	d.node.tree_exiting.connect(d.leash.queue_free)
	return d


func _string(n: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var along := b - a
	var l := maxf(along.length(), 0.01)
	var y := along / l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(x, y * l, x.cross(y)), (a + b) * 0.5)
