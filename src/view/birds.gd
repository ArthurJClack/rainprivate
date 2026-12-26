extends Node3D
## Pigeons on the sidewalk, gulls by the water, crows: they walk about and peck, and are off when somebody comes too close,
## a car does, or a gun goes off. Then they come down somewhere else, on the ground or up on a roof. Only looks and sounds,
## every machine has its own. Child of the floating origin. data/world/birds.json

const EVERYWHERE := AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)      # for MultiMeshes: or the engine works out their box anew each time one moves
const Origin := preload("res://src/world/origin.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Weather := preload("res://src/world/weather.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const PATH := "res://data/world/birds.json"
const FLOCKS := 4
const MOST := 14                   # of a kind of bird in one flock, at most
const NEAR := 16.0                 # m from the camera they come down, at least and at most
const FAR := 62.0
const GONE := 115.0                # m, and then they are forgotten
const LOOK := 0.1                  # s between two looks around

class Bird:
	var at := Vector3.ZERO         # local
	var yaw := 0.0
	var air := false
	var wait := 0.0                # s until it is off
	var from := Vector3.ZERO
	var over := Vector3.ZERO       # what the way there bends toward
	var to := Vector3.ZERO
	var t := 0.0                   # 0 .. 1 of the way
	var long := 1.0                # s it takes
	var beat := 0.0
	var open := 0.0
	var bow := 0.0                 # how far down its beak is
	var next := 0.0                # s until it does something else
	var walk := Vector3.ZERO       # where it is walking to; ZERO: nowhere
	var big := 1.0

class Flock:
	var kind := ""
	var home := Vector3.ZERO       # local, where they are or are going
	var birds: Array[Bird] = []
	var says := 4.0
	var leaves := false            # off for good

var world: Origin
var cars: Cars = null
var people: Dictionary = {}        # person id -> Node3D, those drawn
var flocks: Array[Flock] = []
var flushed := 0                   # so far, for tests
var _rows: Dictionary = {}
var _many: Dictionary = {}         # kind -> MultiMesh
var _was: Dictionary = {}          # person id -> where they were at the last look
var _look := 0.0
var _new := 0.0
var _begun := false
var _r := RandomNumberGenerator.new()
var _said: Dictionary = {}         # what -> AudioStreamWAV
var _voices: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(_shift)
	_rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for kind: String in _rows:
		if kind.begins_with("_"):
			continue
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = _mesh(_rows[kind])
		m.custom_aabb = EVERYWHERE
		m.instance_count = MOST * FLOCKS
		m.visible_instance_count = 0
		for k in m.instance_count:
			m.set_instance_color(k, Color.WHITE)
		var i := MultiMeshInstance3D.new()
		i.multimesh = m
		i.custom_aabb = AABB(Vector3(-200, -100, -200), Vector3(400, 250, 400))
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(i)
		_many[kind] = m
	_said.clap = Locks._wav(0.9, func(t: float, d: RandomNumberGenerator) -> float: return d.randf_range(-1.0, 1.0) * pow(maxf(sin(t * TAU * 8.5), 0.0), 5.0) * 0.5 * (1.0 - t / 0.9))
	_said.coo = Locks._wav(1.1, func(t: float, _d: RandomNumberGenerator) -> float:
		var f := 330.0 + 45.0 * sin(t * 9.0)
		return sin(t * TAU * f + 2.0 * sin(t * TAU * 24.0)) * 0.22 * smoothstep(0.0, 0.12, t) * smoothstep(1.1, 0.8, t) * (0.6 + 0.4 * sin(t * 13.0)))
	_said.gull = Locks._wav(0.5, func(t: float, d: RandomNumberGenerator) -> float:
		var f := 1150.0 + 420.0 * sin(minf(t / 0.5, 1.0) * PI)
		return (sin(t * TAU * f) * 0.3 + sin(t * TAU * f * 2.0) * 0.14 + d.randf_range(-0.04, 0.04)) * smoothstep(0.0, 0.04, t) * smoothstep(0.5, 0.35, t))
	_said.crow = Locks._wav(0.32, func(t: float, d: RandomNumberGenerator) -> float:
		return (fposmod(t * 540.0, 1.0) - 0.5) * (0.5 + d.randf() * 0.4) * smoothstep(0.0, 0.03, t) * smoothstep(0.32, 0.22, t))
	_said.heron = Locks._wav(0.6, func(t: float, d: RandomNumberGenerator) -> float:
		return (fposmod(t * 210.0, 1.0) - 0.5) * (0.35 + d.randf() * 0.6) * smoothstep(0.0, 0.04, t) * smoothstep(0.6, 0.35, t))
	for k in 4:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"
		p.unit_size = 5.0
		p.max_distance = 70.0
		add_child(p)
		_voices.append(p)


func _shift(by: Vector3) -> void:
	position = Vector3.ZERO
	for f in flocks:
		f.home += by
		for b in f.birds:
			b.at += by
			b.from += by
			b.over += by
			b.to += by
			if b.walk != Vector3.ZERO:
				b.walk += by
	for id: int in _was:
		_was[id] += by


## eye: local. coast: 0 .. 1, how near the water is.
func update(delta: float, eye: Vector3, w: Weather, coast: float) -> void:
	var t0 := Cost.begin()
	var hour := w.hour()
	var fair := float(w.values.rain) < 0.45
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		_around(hour, fair)
	_new -= delta
	if _new <= 0.0:
		_new = 0.15 if not _begun else _r.randf_range(2.0, 6.0)
		if flocks.size() < FLOCKS and fair:
			_come(eye, hour, coast)
		elif flocks.size() >= FLOCKS:
			_begun = true
	for f: Flock in flocks.duplicate():
		if f.birds.is_empty() or f.birds[0].at.distance_to(eye) > GONE:
			flocks.erase(f)
	var n: Dictionary = {}
	for f in flocks:
		var row: Dictionary = _rows[f.kind]
		var m: MultiMesh = _many[f.kind]
		for b in f.birds:
			if b.air:
				_fly(b, row, delta)
			else:
				_stand(f, b, row, delta)
			var i: int = n.get(f.kind, 0)
			n[f.kind] = i + 1
			var ahead := Basis(Vector3.UP, b.yaw)
			if b.air:                                       # nose along the way it goes
				var way := _way(b)
				ahead = ahead * Basis(Vector3.RIGHT, clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.7, 0.9))
			m.set_instance_transform(i, Transform3D(ahead.scaled(Vector3.ONE * b.big), b.at))
			m.set_instance_custom_data(i, Color(b.beat, b.open, b.bow, 0.16 + 0.75 * _hard(b)))
		f.says -= delta
		if f.says <= 0.0:
			f.says = _r.randf_range(5.0, 16.0)
			_say({"pigeon": "coo", "gull": "gull", "crow": "crow"}.get(f.kind, "coo"), f.birds[0].at, -9.0 if f.kind == "pigeon" else -4.0)
	for kind: String in _many:
		(_many[kind] as MultiMesh).visible_instance_count = n.get(kind, 0)
	Cost.end(&"birds", t0)


## How hard it works: everything on the way up, next to nothing on the way down, and a few beats before it lands.
func _hard(b: Bird) -> float:
	if not b.air:
		return 0.0
	return maxf(1.0 - smoothstep(0.35, 0.65, b.t), smoothstep(0.9, 0.96, b.t))


func _way(b: Bird) -> Vector3:
	var t := minf(b.t, 0.995)
	return (b.over - b.from) * (2.0 * (1.0 - t)) + (b.to - b.over) * (2.0 * t)


func _fly(b: Bird, row: Dictionary, delta: float) -> void:
	b.t += delta / b.long
	b.beat = fmod(b.beat + delta * TAU * float(row.beats), TAU)
	b.open = move_toward(b.open, 1.0, delta * 7.0)
	b.bow = move_toward(b.bow, 0.0, delta * 6.0)
	if b.t >= 1.0:
		b.air = false
		b.at = b.to
		b.next = _r.randf_range(0.6, 2.0)
		b.walk = Vector3.ZERO
		return
	b.at = b.from.lerp(b.over, b.t).lerp(b.over.lerp(b.to, b.t), b.t)
	var way := _way(b)
	b.yaw = lerp_angle(b.yaw, atan2(-way.x, -way.z), 1.0 - exp(-9.0 * delta))


func _stand(f: Flock, b: Bird, row: Dictionary, delta: float) -> void:
	b.open = move_toward(b.open, 0.0, delta * 4.0)
	if b.wait > 0.0:                                        # it has seen it
		b.wait -= delta
		if b.wait <= 0.0:
			_off(b, row)
		return
	b.next -= delta
	if b.walk != Vector3.ZERO:
		var to := (b.walk - b.at) * Vector3(1, 0, 1)
		var yaw := atan2(-to.x, -to.z)
		b.yaw = lerp_angle(b.yaw, yaw, 1.0 - exp(-10.0 * delta))
		var v := float(row.step) * 1.7
		if to.length() < v * delta + 0.01:
			b.at = b.walk
			b.walk = Vector3.ZERO
		else:
			b.at += (b.walk - b.at).normalized() * v * delta
		b.beat += delta
		b.bow = 0.1 + 0.1 * sin(b.beat * 17.0)              # the nod they walk with
		return
	if b.next > 0.0:
		var pecks := fmod(b.next, 1.6) < 0.5
		b.bow = move_toward(b.bow, -0.95 if pecks else 0.05, delta * 8.0)
		return
	b.next = _r.randf_range(0.8, 4.5)
	if _r.randf() < 0.6:
		var a := _r.randf() * TAU
		var to := b.at + Vector3(cos(a), 0, sin(a)) * _r.randf_range(0.3, 1.1)
		if to.distance_to(f.home) > 3.0:
			to = b.at.lerp(f.home, 0.3)
		_walk(b, to)


func _walk(b: Bird, to: Vector3) -> void:
	var on := _ground(to + Vector3.UP * 0.5, 1.0)
	if on != Vector3.INF and absf(on.y - b.at.y) < 0.12:    # not off the roof
		b.walk = on


func _ground(from: Vector3, deep: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * deep, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() and (hit.normal as Vector3).y > 0.93 else Vector3.INF


## Off it goes, to b.to.
func _off(b: Bird, row: Dictionary) -> void:
	b.air = true
	b.wait = 0.0
	b.t = 0.0
	b.from = b.at
	b.walk = Vector3.ZERO
	var gap := b.to - b.from
	var high := maxf(b.to.y, b.from.y) + _r.randf_range(5.0, 9.0) + gap.length() * 0.12
	b.over = b.from.lerp(b.to, 0.45) + Vector3(_r.randf_range(-3, 3), 0, _r.randf_range(-3, 3))
	b.over.y = high * 2.0 - (b.from.y + b.to.y) * 0.5 if gap.length() > 8.0 else high
	b.long = maxf((b.from.distance_to(b.over) + b.over.distance_to(b.to)) * 0.8 / float(row.v), 0.8)


# --------------------------------------------------------------------------------------------------------- where they go
## A new flock, out of the sky; the first ones are already there.
func _come(eye: Vector3, hour: float, coast: float) -> void:
	var fit: Array = []
	var sum := 0.0
	for kind: String in _many:
		var row: Dictionary = _rows[kind]
		if hour > float(row.hours[0]) and hour < float(row.hours[1]) and coast >= float(row.coast[0]) and coast <= float(row.coast[1]):
			fit.append(kind)
			sum += float(row.odds)
	if fit.is_empty():
		return
	var kind: String = fit[-1]
	var dice := _r.randf() * sum
	for k: String in fit:
		dice -= float(_rows[k].odds)
		if dice < 0.0:
			kind = k
			break
	var row: Dictionary = _rows[kind]
	var home := _spot(eye, _r.randf() * TAU, PI, _r.randf() < float(row.roof))
	if home != Vector3.INF:
		settle(kind, home, _r.randi_range(int(row.flock[0]), int(row.flock[1])), _begun)


## local. flying: they come in from somewhere up there.
func settle(kind: String, home: Vector3, n: int, flying: bool) -> Flock:
	var f := Flock.new()
	f.kind = kind
	f.home = home
	var way := _r.randf() * TAU
	for k in mini(n, MOST):
		var b := Bird.new()
		b.big = _r.randf_range(0.92, 1.08)
		b.yaw = _r.randf() * TAU
		b.beat = _r.randf() * TAU
		b.next = _r.randf_range(0.0, 3.0)
		b.to = _beside(home)
		b.at = b.to
		if flying:
			b.at = home + Vector3(cos(way) * 80.0, 28.0, sin(way) * 80.0) + Vector3(_r.randf_range(-5, 5), _r.randf_range(-2, 2), _r.randf_range(-5, 5))
			_off(b, _rows[kind])
			b.over = b.from.lerp(b.to, 0.6)
			b.over.y = b.from.y
			b.open = 1.0
		f.birds.append(b)
	flocks.append(f)
	return f


func _beside(home: Vector3) -> Vector3:
	for k in 4:
		var a := _r.randf() * TAU
		var on := _ground(home + Vector3(cos(a), 0, sin(a)) * _r.randf_range(0.3, 2.3) + Vector3.UP * 0.6, 1.0)
		if on != Vector3.INF and absf(on.y - home.y) < 0.3:
			return on
	return home


## Somewhere to come down: high = up on something, if there is something there. INF: not found this time.
func _spot(about: Vector3, angle: float, wide: float, high: bool) -> Vector3:
	var best := Vector3.INF
	for k in 6:
		var a := angle + _r.randf_range(-wide, wide)
		var on := _ground(about + Vector3(cos(a), 0, sin(a)) * _r.randf_range(NEAR, FAR) + Vector3.UP * 45.0, 75.0)
		if on == Vector3.INF or world.to_world(on)[1] < 1.2:
			continue
		best = on
		if (on.y > about.y + 3.0) == high:
			return on
	return best if best != Vector3.INF and (high or best.y < about.y + 3.0) else Vector3.INF


# ------------------------------------------------------------------------------------------------------------ what scares them
func _around(hour: float, fair: bool) -> void:
	var walkers: Array = []
	for id: int in people:
		var n: Node3D = people[id]
		if not is_instance_valid(n):
			continue
		var at := n.position
		walkers.append([at, (at.distance_to(_was[id]) / LOOK) if _was.has(id) else 0.0])
		_was[id] = at
	for id: int in _was.keys():
		if not people.has(id):
			_was.erase(id)
	for f in flocks:
		var row: Dictionary = _rows[f.kind]
		if f.leaves:
			continue
		if not fair or hour < float(row.hours[0]) or hour > float(row.hours[1]):
			f.leaves = true
			flush(f, f.home + Vector3(_r.randf_range(-1, 1), 0, _r.randf_range(-1, 1)), true)
			continue
		if f.birds.all(func(b: Bird) -> bool: return b.air or b.wait > 0.0):
			continue
		var shy := float(row.shy)
		for w: Array in walkers:
			var at: Vector3 = w[0]
			if at.distance_to(f.home) > 12.0:
				continue
			var fast: float = w[1]
			for b in f.birds:
				if b.air or b.wait > 0.0:
					continue
				var d := b.at.distance_to(at)
				if d < (shy if fast < 2.4 else shy * 3.0) and fast > 0.3:
					flush(f, at)
					break
				if d < shy * 2.0 and b.walk == Vector3.ZERO and fast > 0.3:      # makes room first
					_walk(b, b.at + ((b.at - at) * Vector3(1, 0, 1)).normalized() * 0.7)
		if cars != null:
			for r: Cars.Row in cars.near_:
				var at := world.from_world(r.at.x, r.at.y, r.at.z)
				var v := r.vel.length()
				if at.distance_to(f.home) < 5.0 + minf(v, 20.0) * 0.45 and v > 1.5 or (r.horn or r.honk > 0.0) and at.distance_to(f.home) < 14.0:
					flush(f, at)
					break


## A noise, world: a shot, a bang.
func scare(at: Vector3, reach: float) -> void:
	var here := world.from_world(at.x, at.y, at.z)
	for f in flocks:
		if f.home.distance_to(here) < reach:
			flush(f, here)


## Up and away from there. for_good: and out of sight.
func flush(f: Flock, from: Vector3, for_good := false) -> void:
	var away := (f.home - from) * Vector3(1, 0, 1)
	var angle := atan2(away.z, away.x)
	var home := _spot(f.home, angle, 0.9, _r.randf() < float(_rows[f.kind].roof) + 0.2) if not for_good else Vector3.INF
	if home == Vector3.INF:
		home = f.home + Vector3(cos(angle), 0, sin(angle)) * 160.0 + Vector3.UP * 35.0
		f.leaves = true
	var first := true
	for b in f.birds:
		if b.air and b.t < 0.7 or b.wait > 0.0:
			continue
		b.to = _beside(home) if not f.leaves else home + Vector3(_r.randf_range(-6, 6), _r.randf_range(-3, 3), _r.randf_range(-6, 6))
		b.wait = 0.01 + clampf(b.at.distance_to(from) * 0.05, 0.0, 0.5) + _r.randf() * 0.14
		if b.air:
			_off(b, _rows[f.kind])
		elif first:
			first = false
			flushed += 1
			_say("clap", b.at, -3.0 if f.kind == "pigeon" else -10.0)
			if f.kind != "pigeon":
				_say(f.kind, b.at, 0.0)
	f.home = home


func _say(what: String, at: Vector3, db: float) -> void:
	for p in _voices:
		if not p.playing:
			p.stream = _said[what]
			p.position = at
			p.volume_db = db
			p.pitch_scale = _r.randf_range(0.9, 1.12)
			p.play()
			return


# ----------------------------------------------------------------------------------------------------------------- the look
## Low and plain: a body, a head with a beak, a tail, two legs and two wings the shader folds and beats.
static func _mesh(row: Dictionary) -> Mesh:
	var l := float(row.long)
	var span := float(row.span)
	var c: Array = (row.colors as Array).map(func(x: String) -> Color: return Color(x).srgb_to_linear())
	var leg := l * 0.22
	var up := leg + l * 0.2                                 # the middle of the body above the ground
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [z, y, half width, half height] from the breast to the rump, tipped a little
	_loft(st, [[-0.27, 0.05, 0.02, 0.03], [-0.2, 0.03, 0.12, 0.13], [-0.05, 0.0, 0.17, 0.17], [0.12, -0.02, 0.13, 0.12], [0.27, -0.02, 0.05, 0.04]], l, up, c[0], c[0])
	_loft(st, [[-0.17, 0.06, 0.075, 0.09], [-0.26, 0.17, 0.065, 0.075], [-0.3, 0.24, 0.075, 0.075], [-0.38, 0.23, 0.04, 0.04]], l, up, c[1], c[1])
	_loft(st, [[-0.37, 0.225, 0.028, 0.026], [-0.5, 0.2, 0.004, 0.004]], l, up, c[4], c[4])
	_loft(st, [[0.18, -0.01, 0.06, 0.02], [0.5, -0.05, 0.1, 0.008]], l, up, c[2], c[3])
	for side: float in [-1.0, 1.0]:
		_leg(st, Vector3(side * 0.07 * l, 0, 0), up - l * 0.12, 0.014 * l, l * 0.11, c[5])
		for k in 3:                                         # the wing, three pieces out
			var a := k / 3.0
			var b := (k + 1) / 3.0
			var wa := l * 0.24 * (1.0 - a * a * 0.45)
			var wb := l * 0.24 * (1.0 - b * b * 0.8)
			var ca: Color = c[2] if k < 2 else c[2].lerp(c[3], 0.5)
			var cb: Color = c[2] if k < 1 else (c[2].lerp(c[3], 0.5) if k < 2 else c[3])
			var y := up + l * 0.1
			for v: Array in [[a, -wa * 0.6, ca], [b, -wb * 0.6, cb], [b, wb, cb], [a, -wa * 0.6, ca], [b, wb, cb], [a, wa, ca]]:
				st.set_color(v[2])
				st.set_uv(Vector2(v[0], side))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(side * float(v[0]) * span, y, v[1]))
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/bird.gdshader")
	m.set_shader_parameter(&"span", span)
	m.set_shader_parameter(&"hip", up - l * 0.05)
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	return mesh


## Rings of six along z.
static func _loft(st: SurfaceTool, rings: Array, l: float, up: float, from: Color, to: Color, x := 0.0, part := 0.0) -> void:
	const N := 6
	for k in rings.size() - 1:
		for i in N:
			var q: Array = []
			for p: Array in [[k, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var r: Array = rings[p[0]]
				var a := TAU * int(p[1]) / N
				var n := Vector3(cos(a), sin(a), 0)
				q.append([Vector3(x + cos(a) * float(r[2]) * l, up + (float(r[1]) + sin(a) * float(r[3])) * l, float(r[0]) * l), n, from.lerp(to, float(p[0]) / (rings.size() - 1))])
			for j: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(q[j][2])
				st.set_uv(Vector2(0, part))
				st.set_normal(q[j][1])
				st.add_vertex(q[j][0])


static func _leg(st: SurfaceTool, at: Vector3, high: float, thick: float, toe: float, c: Color) -> void:
	for tri: Array in [[Vector3(-thick, 0, 0), Vector3(thick, 0, 0), Vector3(thick, high, 0)], [Vector3(-thick, 0, 0), Vector3(thick, high, 0), Vector3(-thick, high, 0)],
			[Vector3(0, 0, -thick), Vector3(0, 0, thick), Vector3(0, high, thick)], [Vector3(-toe * 0.6, 0.004, -toe), Vector3(toe * 0.6, 0.004, -toe), Vector3(0, 0.004, toe * 0.5)]]:
		for v: Vector3 in tri:
			st.set_color(c)
			st.set_uv(Vector2(0, 2))
			st.set_normal(Vector3.UP)
			st.add_vertex(at + v)
