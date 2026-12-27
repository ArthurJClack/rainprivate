extends Node
## Where the generated sounds are heard from. A Voice is a spot on something that moves; every frame its stream is told
## the way to it from the ears, how far, and what is in between: it arrives late by the distance (which is what doppler
## is) and duller. Rays feel out the walls around the ears; each comes back as an echo, and how closed in it is makes the
## reverb. The streams are SbrSynthStream, the echoes SbrReflections, both in native/src/synth.h.

const Cost := preload("res://src/core/cost.gd")
const ABI := 13
enum Kind { ENGINE, TIRE, WIND, TURBO, GEAR, HITS, CHASSIS }
const FIRST := 16                  # where a kind's own parameters start
const BUS := &"Street"
const FAR := 300.0                 # m past which a voice stops being worked out
const TAPS := 12
const RANGE := 60.0
const AWAY := 340.0                # m/s

class Voice:
	var stream: AudioStream
	var player: AudioStreamPlayer
	var host: Node3D               # it rides on this
	var at := Vector3.ZERO         # in the host's space
	var gain := 0.0                # its owner sets this every frame
	var ref := 3.0                 # m within which it is at full level
	var cabin_hz := 1500.0         # what gets through to someone sitting in the host
	var cabin_gain := 0.8
	var cabin_width := 0.6
	var width := 0.0
	var delay := true
	var axis := Vector3.ZERO       # the way it points, host space; off that line it is duller. Zero = all round
	var beam_hz := 2000.0
	var beam_cut := 0.4
	var quiet := 0.0
	var p := PackedFloat32Array([0, 0, 0, 0, 0, 22000, 3, 0, 0, 0, 0, 0])

	func put(values: PackedFloat32Array, from: int = FIRST) -> void:
		stream.call(&"set_params", from, values)

	func trigger(type: int, a: float, b: float = 1.0) -> void:
		if not player.playing and player.is_inside_tree():
			player.play()
			quiet = 0.0
		stream.call(&"trigger", type, a, b)

var inside: Node3D = null          # the car the ears are in, null outside or with the camera behind it
var open := 0.0                    # how open that car is, 0 .. 1
var list: Array[Voice] = []
var headphones := false
var _refl: AudioEffect
var _reverb: AudioEffectReverb
var _dirs: PackedVector3Array
var _hit := PackedFloat32Array()
var _ray := 0
var _closed := 0.0
var _roof := 0.0
var _behind: Dictionary = {}       # host -> 0 in sight .. 1 behind something
var _turn := 0


static func works() -> bool:
	return ClassDB.class_exists(&"SbrSynthStream") and ClassDB.class_exists(&"SbrReflections") and int(ClassDB.instantiate(&"SbrSynthStream").call(&"abi")) == ABI


## The game closes: no voice and no echo may be left when the engine lets go of the library (Game.quit).
static func hush(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group(BUS):
		n.set_process(false)
		for v: Voice in n.list:
			v.player.stop()
	var i := AudioServer.get_bus_index(BUS)
	while i >= 0 and AudioServer.get_bus_effect_count(i) > 0:
		AudioServer.remove_bus_effect(i, 0)


func _ready() -> void:
	add_to_group(BUS)
	process_priority = 100         # after everything has moved
	for i in 8:
		_dirs.append(Vector3(0, 0.06, -1).rotated(Vector3.UP, TAU * i / 8.0 + 0.3).normalized())
	_dirs.append(Vector3.UP)
	_hit.resize(_dirs.size())
	_hit.fill(INF)
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, &"SFX")
		AudioServer.add_bus_effect(i, ClassDB.instantiate(&"SbrReflections"))
		var r := AudioEffectReverb.new()
		r.dry = 1.0
		r.wet = 0.0
		r.hipass = 0.15
		AudioServer.add_bus_effect(i, r)
		var top := AudioEffectHardLimiter.new()
		top.ceiling_db = -1.0
		AudioServer.add_bus_effect(i, top)
	_refl = AudioServer.get_bus_effect(i, 0)
	_reverb = AudioServer.get_bus_effect(i, 1)


func add(kind: Kind, host: Node3D, at: Vector3, ref: float, cabin_hz: float, cabin_gain: float, cabin_width: float = 0.6) -> Voice:
	var v := Voice.new()
	v.stream = ClassDB.instantiate(&"SbrSynthStream")
	v.stream.call(&"set_kind", kind)
	v.host = host
	v.at = at
	v.ref = ref
	v.cabin_hz = cabin_hz
	v.cabin_gain = cabin_gain
	v.cabin_width = cabin_width
	v.player = AudioStreamPlayer.new()
	v.player.stream = v.stream
	v.player.bus = BUS
	add_child(v.player)
	list.append(v)
	return v


func remove(v: Voice) -> void:
	v.player.queue_free()
	list.erase(v)


## The low-pass that stands in for that many m of damp air.
static func air(d: float) -> float:
	return 22000.0 if d < 5.0 else clampf(22000.0 * pow(12.0 / (d + 12.0), 0.55), 1200.0, 22000.0)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or list.is_empty():
		return
	var t0 := Cost.begin()
	var head := cam.global_transform.orthonormalized()
	var back := head.affine_inverse()
	for v in list:
		if not is_instance_valid(v.host) or not v.host.is_inside_tree():
			continue
		var xf := v.host.global_transform
		var spot := xf * v.at
		var rel := back * spot
		var d := rel.length()
		var g := v.gain
		var lp := 22000.0
		var wide := v.width
		var p := v.p
		p[10] = 0.0
		p[11] = 0.0
		if v.host == inside:
			lp = lerpf(v.cabin_hz, 12000.0, open)
			g *= lerpf(v.cabin_gain, 1.0, open)
			wide = maxf(wide, v.cabin_width)
		else:
			var hid := float(_behind.get(v.host, 0.0))
			lp = lerpf(22000.0, 900.0, hid)
			g *= 1.0 - 0.5 * hid
			if inside != null:         # through our own windows
				lp = minf(lp, lerpf(1400.0, 12000.0, open))
				g *= lerpf(0.55, 1.0, open)
			lp = minf(lp, air(d))
			if v.axis != Vector3.ZERO and d > 0.5:
				var off := clampf(0.5 - 0.5 * v.axis.dot((xf.affine_inverse() * head.origin - v.at).normalized()), 0.0, 1.0) * clampf((d - 0.5) / 2.5, 0.0, 1.0)
				lp = minf(lp, lerpf(20000.0, v.beam_hz, pow(off, 0.8)))
				g *= 1.0 - v.beam_cut * off
			if d > 2.5 and v.delay:
				# Off the road, a little after the straight way.
				var up := maxf(spot.y - xf.origin.y + 0.4, 0.15)
				var ears := clampf(head.origin.y - xf.origin.y + 0.4, 0.3, 40.0)
				var flat := Vector2(spot.x - head.origin.x, spot.z - head.origin.z).length()
				p[10] = sqrt(flat * flat + (ears + up) * (ears + up)) - sqrt(flat * flat + (ears - up) * (ears - up))
				p[11] = 0.45 * clampf((d - 2.5) / 4.0, 0.0, 1.0)
		if d > FAR or not is_finite(d):
			g = 0.0
		p[0] = g
		p[1] = atan2(rel.x, -rel.z)
		p[2] = asin(clampf(rel.y / maxf(d, 0.01), -1.0, 1.0))
		p[3] = d if is_finite(d) else 0.0
		p[4] = 2.0 if headphones else 1.0
		p[5] = lp
		p[6] = v.ref
		p[7] = wide
		p[8] = 1.0 if v.delay else 0.0
		v.stream.call(&"set_params", 0, p)
		# One with nothing to say is switched off.
		if g > 0.0005:
			v.quiet = 0.0
			if not v.player.playing:
				v.player.play()
		else:
			v.quiet += delta
			if v.quiet > 1.2 and v.player.playing:
				v.player.stop()
	_room(delta, head)
	Cost.end(&"voices", t0)


func _physics_process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or list.is_empty():
		return
	var space := cam.get_world_3d().direct_space_state
	var from := cam.global_position
	_ray = (_ray + 1) % _dirs.size()
	var yaw := Basis(Vector3.UP, cam.global_rotation.y)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + yaw * _dirs[_ray] * RANGE, 1))
	_hit[_ray] = from.distance_to(hit.position) if not hit.is_empty() else INF
	_turn = (_turn + 1) % list.size()
	var h := list[_turn].host
	if is_instance_valid(h) and h.is_inside_tree() and h != inside:
		var to := h.global_position + Vector3.UP * 0.6
		var wall := from.distance_to(to) > 6.0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()
		_behind[h] = lerpf(float(_behind.get(h, 0.0)), 1.0 if wall else 0.0, 0.3)
	if _behind.size() > 64:
		_behind.clear()


func _room(delta: float, head: Transform3D) -> void:
	var yaw := Basis(Vector3.UP, head.basis.get_euler().y)
	var close := 0.0
	var far := 0.0
	var walls := 0
	var k := 0.45 if inside != null else 1.0
	for i in TAPS:
		if i >= _dirs.size() or _hit[i] == INF:
			_refl.call(&"set_tap", i, 0.05 + 0.01 * i, 0.0, 0.0, 4000.0)
			continue
		var d := _hit[i]
		if _dirs[i].y < 0.5:
			close += clampf(1.0 - d / 45.0, 0.0, 1.0) / 8.0
		walls += 1
		far += d
		_refl.call(&"set_tap", i, 2.0 * d / AWAY + 0.002 * (i % 3), 0.75 * 3.5 / (2.0 * d + 3.5) * k, clampf((head.basis.transposed() * (yaw * _dirs[i])).x, -1.0, 1.0) * 0.85, minf(7500.0 / (1.0 + d / 90.0), 2500.0 if inside != null else 22000.0))
	var e := 1.0 - exp(-2.5 * delta)
	_closed = lerpf(_closed, close, e)
	_roof = lerpf(_roof, clampf(1.0 - _hit[8] / 14.0, 0.0, 1.0) if _hit[8] != INF else 0.0, e)
	_reverb.wet = clampf(_closed * 0.18 + _roof * 0.38, 0.0, 0.5) * k
	var mean := far / walls if walls > 0 else 50.0
	_reverb.room_size = clampf(lerpf(0.3, 0.8, mean / 50.0) + _roof * 0.2, 0.2, 0.95)
	_reverb.damping = 0.4 - 0.15 * _roof
	_reverb.predelay_msec = clampf(mean * 3.0, 15.0, 140.0)
