extends Node3D
## What one sees and hears of a car's lock before touching it: the red light on the dash, the bar across the wheel, the
## clamp, the camera, the dog. Close by only, built when a car comes near. Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Body := preload("res://src/actors/body.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 28.0
const RATE := 22050

var world: Origin
var fleet: Fleet
var _on: Dictionary = {}           # car -> {sec, node, led, dog, up: how far the dog is up}
var _time := 0.0
var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0
var _pip := 0.0                    # when the sweeper may beep again
var _was := {"mode": 0, "task": 0, "click": false, "scratch": 0.0, "wire": 0.0}
static var _mats: Dictionary = {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO)
	_sounds = {"handle": _wav(0.16, _latch), "scratch": _wav(0.12, _metal), "click": _wav(0.07, _pin), "bark": _wav(0.24, _woof), "spark": _wav(0.05, _zap), "beep": _wav(0.09, _beep), "pip": _wav(0.04, _beep)}
	for i in 6:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"
		p.unit_size = 3.0
		p.max_distance = 70.0
		add_child(p)
		_players.append(p)


func update(delta: float) -> void:
	var t0 := Cost.begin()
	_time += delta
	var me := fleet.players.mine()
	for r: Cars.Row in fleet.cars.near_:
		var want := r.sec & (Lock.BAR | Lock.CLAMP | Lock.CAM | Lock.DOG) != 0 or r.sec & Lock.COLD != 0 and r.sec & Lock.TIER >= 2
		var o: Dictionary = _on.get(r.id, {})
		if not want or me == null or r.at.distance_to(me.at()) > FAR:
			if not o.is_empty():
				(o.node as Node).queue_free()
				_on.erase(r.id)
			continue
		if o.is_empty() or int(o.sec) != r.sec:
			if not o.is_empty():
				(o.node as Node).queue_free()
			o = _build(r)
			_on[r.id] = o
		(o.node as Node3D).transform = fleet.drawn(r.id)
		if o.has("led"):
			(o.led as Node3D).visible = fmod(_time + (r.id & 15) * 0.13, 1.6) < 0.12 or r.sec & Lock.ALARM != 0 and fmod(_time, 0.3) < 0.15
		if o.has("dog"):
			var near := r.at.distance_to(me.at()) < 5.0
			o.up = move_toward(float(o.up), 1.0 if near else 0.0, delta * 3.0)
			(o.dog as Node3D).position.y = float(o.y) + 0.26 * smoothstep(0.0, 1.0, float(o.up)) + (0.02 * sin(_time * 17.0) if near else 0.0)
	for id: int in _on.keys():
		if not fleet.cars.rows.has(id) or (fleet.cars.rows[id] as Cars.Row).car == null:
			(_on[id].node as Node).queue_free()
			_on.erase(id)
	if me != null:
		_hands(delta, me)
	Cost.end(&"locks", t0)


## Our own fingers, close to our ears.
func _hands(delta: float, me: Body) -> void:
	var at := world.from_world(me.at().x, me.at().y + 1.2, me.at().z)
	var clicks := false
	if me.mode == Body.Mode.BREAK:
		if int(_was.mode) != Body.Mode.BREAK and me.task == Body.Task.HANDLE:
			_play("handle", at, -8.0)
		if me.task == Body.Task.SLIM:
			_was.scratch = float(_was.scratch) - delta
			if float(_was.scratch) <= 0.0:
				_was.scratch = randf_range(0.18, 0.45)
				_play("scratch", at, -20.0, randf_range(0.8, 1.3))
			var l := fleet.cars.lock(me.ride, me)
			clicks = not l.is_empty() and me.clicks(l)
			if clicks and not bool(_was.click):
				_play("click", at, -2.0)
	elif me.mode == Body.Mode.RIDE and me.wire > 0.0 and me.beeps_now(fleet.cars.lock(me.ride, me)):
		clicks = true
		if not bool(_was.click):
			_play("beep", at, -4.0)
	elif me.mode == Body.Mode.RIDE and me.wire > float(_was.wire) and int(me.wire * 14.0) != int(float(_was.wire) * 14.0):
		_play("spark" if randf() < 0.5 else "scratch", at, -16.0, randf_range(0.8, 1.4))
	_was.click = clicks
	_was.wire = me.wire
	_was.mode = me.mode


## The sweeper in our pocket, 0 .. 1.
func sweep(close: float) -> void:
	if _time < _pip:
		return
	_pip = _time + lerpf(1.1, 0.16, close)
	var me := fleet.players.mine()
	if me != null:
		_play("pip", world.from_world(me.at().x, me.at().y + 1.0, me.at().z), -10.0, 1.0 + close * 0.4)


func bark(r: Cars.Row) -> void:
	_play("bark", fleet.drawn(r.id).origin + Vector3.UP * 0.4, 0.0, 0.85 + 0.3 * Lock.grain(r.id, 7))


func _play(what: String, at: Vector3, db: float, pitch: float = 1.0) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _sounds[what]
	p.position = at
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# ------------------------------------------------------------------------------------------------------------- what is there
func _build(r: Cars.Row) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var o := {"sec": r.sec, "node": n, "up": float((_on.get(r.id, {}) as Dictionary).get("up", 0.0))}
	var s: Dictionary = Models.row(r.model).shape
	var ride := float(s.ride)
	if s.has("bike"):                  # a lamp by the dials, a lock through the front disc
		if r.sec & Lock.COLD and r.sec & Lock.TIER >= 2 and r.sec & Lock.TIER != Lock.CABLE:
			o.led = _box(n, Vector3(0.016, 0.016, 0.016), Vector3(-0.05, float(s.bars[1]) - ride - 0.02, float(s.bars[0]) - 0.05), Color(1.0, 0.05, 0.03), 5.0)
		var hub: Dictionary = Models.spec(r.model).front
		if r.sec & Lock.CLAMP:
			var on := Vector3(-0.075, float(hub.radius) - ride - 0.09, float(hub.position[2]) + 0.09)
			_box(n, Vector3(0.07, 0.055, 0.085), on, Color(0.55, 0.36, 0.02))
			_box(n, Vector3(0.05, 0.02, 0.03), on + Vector3(-0.015, 0.035, 0), Color(0.05, 0.05, 0.05))
		if r.sec & Lock.TIER == Lock.CABLE:
			var ring := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = 0.115
			t.outer_radius = 0.133
			t.rings = 14
			t.ring_segments = 5
			ring.mesh = t
			ring.material_override = _box(n, Vector3(0.035, 0.06, 0.03), Vector3(0.12, float(hub.radius) - ride - 0.02, float(hub.position[2]) + 0.12), Color(0.04, 0.04, 0.045)).material_override
			ring.position = Vector3(0, float(hub.radius) - ride + 0.02, float(hub.position[2]) + float(hub.radius) * 0.72)
			ring.rotation = Vector3(0, 0, 0.12)
			n.add_child(ring)
		return o
	var cowl := Vector3(0, float(s.cowl[1]) - ride, float(s.cowl[0]))
	if r.sec & Lock.COLD and r.sec & Lock.TIER >= 2:
		o.led = _box(n, Vector3(0.022, 0.022, 0.022), cowl + Vector3(-0.28, 0.03, 0.22), Color(1.0, 0.05, 0.03), 5.0)
	if r.sec & Lock.CAM:
		_box(n, Vector3(0.07, 0.045, 0.05), Vector3(0.09, float(s.height) - ride - 0.13, float(s.roof[0]) + 0.02), Color(0.02, 0.02, 0.02))
		_box(n, Vector3(0.012, 0.012, 0.01), Vector3(0.07, float(s.height) - ride - 0.13, float(s.roof[0]) - 0.01), Color(0.1, 0.4, 1.0), 3.0)
	if r.sec & Lock.BAR:
		var rim := Models.rim(r.model)
		var b := _box(n, Vector3(0.62, 0.045, 0.045), (rim[0] as Vector3) + Vector3(0.1, 0.02, -0.02), Color(0.75, 0.08, 0.05))
		b.rotation = Vector3(-float(rim[1]), 0, 0.35)
	if r.sec & Lock.CLAMP:
		var ax: Dictionary = Models.spec(r.model).front
		var w := Node3D.new()
		w.position = Vector3(-float(s.width) * 0.5 - 0.03, float(ax.radius) - ride, float(ax.position[2]))
		n.add_child(w)
		var yellow := Color(0.50, 0.33, 0.02)
		_box(w, Vector3(0.05, 0.27, 0.27), Vector3.ZERO, yellow).rotation.x = PI * 0.25
		_box(w, Vector3(0.06, 0.07, float(ax.radius) * 2.0), Vector3(0, -0.12, 0), yellow)
		_box(w, Vector3(0.20, 0.09, 0.06), Vector3(0.08, -0.10, float(ax.radius) * 1.0), yellow)
		_box(w, Vector3(0.20, 0.09, 0.06), Vector3(0.08, -0.10, -float(ax.radius) * 1.0), yellow)
	if r.sec & Lock.DOG:
		var d := Node3D.new()
		var fur: Color = [Color(0.10, 0.07, 0.05), Color(0.22, 0.13, 0.06), Color(0.05, 0.05, 0.055)][r.id % 3]
		o.y = float(s.belt) - ride - 0.38
		d.position = Vector3(-0.32, o.y, (float(s.doors[-1]) + float(s.doors[-2])) * 0.5)
		n.add_child(d)
		_box(d, Vector3(0.22, 0.34, 0.26), Vector3(0, 0, 0.1), fur)
		_box(d, Vector3(0.17, 0.17, 0.20), Vector3(-0.04, 0.26, 0.02), fur)
		_box(d, Vector3(0.09, 0.08, 0.12), Vector3(-0.17, 0.22, 0.0), fur * 0.7)
		for k: float in [-0.06, 0.06]:
			_box(d, Vector3(0.04, 0.10, 0.03), Vector3(-0.02, 0.38, k), fur * 0.8)
		o.dog = d
	return o


static func _box(to: Node3D, size: Vector3, at: Vector3, c: Color, glow: float = 0.0) -> MeshInstance3D:
	var key := "%s%s" % [c, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.6
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow
		_mats[key] = m
	var b := BoxMesh.new()
	b.size = size
	var n := MeshInstance3D.new()
	n.mesh = b
	n.material_override = _mats[key]
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	to.add_child(n)
	return n


# ----------------------------------------------------------------------------------------------------------------- the sounds
static func _wav(s: float, f: Callable) -> AudioStreamWAV:
	var n := int(s * RATE)
	var b := PackedByteArray()
	b.resize(n * 2)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i in n:
		b.encode_s16(i * 2, clampi(int(float(f.call(float(i) / RATE, dice)) * 30000.0), -32767, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	return w


static func _latch(t: float, d: RandomNumberGenerator) -> float:
	var x := (d.randf() - 0.5) * exp(-t * 90.0) + 0.5 * sin(t * 1900.0) * exp(-t * 60.0)
	var u := t - 0.075
	return x + ((d.randf() - 0.5) * 0.9 * exp(-u * 70.0) + 0.6 * sin(u * 1250.0) * exp(-u * 45.0) if u > 0.0 else 0.0)


static func _metal(t: float, d: RandomNumberGenerator) -> float:
	return (d.randf() - 0.5) * sin(t / 0.12 * PI) * (0.5 + 0.5 * sin(t * 26000.0)) + 0.15 * sin(t * 21000.0) * exp(-t * 30.0)


static func _pin(t: float, d: RandomNumberGenerator) -> float:
	return sin(t * 13000.0) * exp(-t * 130.0) * 0.8 + sin(t * 3100.0) * exp(-t * 70.0) * 0.5 + (d.randf() - 0.5) * exp(-t * 400.0)


static func _beep(t: float, _d: RandomNumberGenerator) -> float:
	return (sin(t * 2350.0 * TAU) * 0.5 + signf(sin(t * 2350.0 * TAU)) * 0.12) * smoothstep(0.0, 0.004, t)


static func _zap(t: float, d: RandomNumberGenerator) -> float:
	return (d.randf() - 0.5) * (1.0 if sin(t * 900.0) > 0.2 else 0.1) * exp(-t * 50.0)


static func _woof(t: float, d: RandomNumberGenerator) -> float:
	var f := lerpf(560.0, 230.0, clampf(t / 0.2, 0.0, 1.0))
	var a := smoothstep(0.0, 0.015, t) * exp(-t * 13.0)
	var ph := fposmod(t * f, 1.0)
	return a * ((2.0 * ph - 1.0) * 0.55 + sin(t * f * TAU * 2.0) * 0.3 + (d.randf() - 0.5) * 0.45)
