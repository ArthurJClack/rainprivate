extends Node3D
## What shooting looks and sounds like: flashes, bullets in the air, bits that fly, casings, guns on the ground, and the range
## on Pier 42. What a hit leaves behind is src/view/impacts.gd. Listens to src/combat/combat.gd and never writes back. Child of the floating origin.

const Combat := preload("res://src/combat/combat.gd")
const Ballistics := preload("res://src/combat/ballistics.gd")
const Guns := preload("res://src/combat/guns.gd")
const People := preload("res://src/view/people.gd")
const Person := preload("res://src/view/person.gd")
const GunMesh := preload("res://src/view/gun_mesh.gd")
const Sound := preload("res://src/view/gun_sound.gd")
const Smith := preload("res://src/combat/smith.gd")
const Origin := preload("res://src/world/origin.gd")
const Cost := preload("res://src/core/cost.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Impacts := preload("res://src/view/impacts.gd")
const DUMMIES := 160.0              # m from which those on the range are worth the while
const BITS := 640
const LIGHTS := 3
const FLASH := 0.045               # s

var world: Origin
var combat: Combat
var people: People
var sound: Sound
var impacts: Impacts
var _bits := MultiMesh.new()
var _clouds: MultiMesh              # those of them that grow: dust and smoke, blended
var _b: Array = []                 # {p, v, size, grow, life, age, color, glow, fall, seed, floor, blood}; a ring
var _b_next := 0
var _streaks := ImmediateMesh.new()
var _quick: Array = []             # [from, to, color, width, s left]: what was over within the frame
var _offs: Dictionary = {}         # shooter -> from where bullets start to where the muzzle is
var _lights: Array[OmniLight3D] = []
var _l_next := 0
var _wisp := 0.0                   # s to the next breath of smoke
var _flashes: Array = []           # [person or null, place, direction, size, s left]
var _on_ground: Dictionary = {}    # drop number -> node
var _dummies: Dictionary = {}      # id -> Person
var _from: Dictionary = {}         # who -> where they last shot from, world
var _up: Dictionary = {}           # dummy -> 0..1 through getting up
var _states: Dictionary = {}       # person id -> [loading before], for the sounds of hands
var _dice := RandomNumberGenerator.new()      # looks only


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Guns.prepare()
	sound = Sound.new()
	sound.world = world
	add_child(sound)
	_bits = _many(BITS, "res://src/render/bits.gdshader", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_clouds = _many(BITS, "res://src/render/cloud.gdshader", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	for i in BITS:
		_b.append({})
	var s := MeshInstance3D.new()
	s.mesh = _streaks
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.extra_cull_margin = 16384.0
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/streak.gdshader")
	s.material_override = m
	add_child(s)
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.38)
		l.omni_range = 9.0
		l.visible = false
		add_child(l)
		_lights.append(l)
	impacts = Impacts.new()
	impacts.guns = self
	add_child(impacts)
	combat.shot.connect(_shot)
	combat.swung.connect(_swung)
	combat.heaved.connect(_heaved)
	combat.struck.connect(_struck)
	combat.hit.connect(_hit)
	combat.back.connect(func(id: int) -> void:
		if _dummies.has(id):
			_up[id] = 0.0)
	world.shifted.connect(func(by: Vector3) -> void:
		for p: Person in _dummies.values():
			p.shift(by))
	combat.passed.connect(func(at: Vector3, _speed: float) -> void: sound.say("whip", at, -2.0, 3.0))
	_build_range()


func _many(n: int, shader: String, shadow: int) -> MultiMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = n
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
	node.extra_cull_margin = 16384.0
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	node.material_override = m
	add_child(node)
	return mm


func _local(p: Vector3) -> Vector3:
	return world.from_world(p.x, p.y, p.z) - position


# ------------------------------------------------------------------------------------------------------------ events
func _shot(id: int, gun: String, from: Vector3, rays: PackedVector3Array, mine: bool) -> void:
	var p: Person = people.shown.get(id)
	var start := _local(from) + rays[0] * 0.5
	if p != null:
		p.kick(gun)
		var m := p.muzzle()
		if m != Vector3.INF:
			start = m - position
	_from[id] = from
	_offs[id] = start - _local(from)
	var g := Guns.row(gun, Smith.kit_of(id, gun) if p == null or p.gun != gun else p.gun_kit)
	sound.shot(gun, from, mine, g)
	var flash := float(g.get("flash", 1.0))
	var size := (0.10 + float(g.voice[3]) * 0.16) * sqrt(flash)
	_flashes.append([p, start, rays[0], size, FLASH])
	var l := _lights[_l_next]
	_l_next = (_l_next + 1) % LIGHTS
	l.position = start + rays[0] * 0.3
	l.light_energy = (2.5 + 3.0 * float(g.voice[3])) * flash
	l.visible = true
	for i in 2 + int(float(g.voice[3]) * 4.0):
		_bit(start + rays[0] * 0.1 * i, rays[0] * _dice.randf_range(0.6, 2.6) + _any() * 0.3, 0.07, 0.5, _dice.randf_range(0.3, 0.8), Color(0.35, 0.34, 0.33, 0.35), 0.0, -0.5)
	if String(g.mode) in ["semi", "auto"]:
		var right := rays[0].cross(Vector3.UP).normalized()
		var brass := Color(0.45, 0.28, 0.08, 1.0) if String(g.caliber) != "12ga" else Color(0.3, 0.02, 0.02, 1.0)
		var out := start - rays[0] * 0.3
		var floor_ := -INF
		if p != null and p.rig != null and p.rig.visible:      # ours: out of its own port, onto the ground
			out = p.rig.global_transform * p.rig.port() - global_position
			right = p.rig.global_basis.x.normalized()
			var g_ := impacts._ground(out)
			floor_ = (g_.position as Vector3).y if not g_.is_empty() else -INF
		_bit(out, right * _dice.randf_range(1.6, 2.6) + Vector3.UP * _dice.randf_range(1.2, 2.2), 0.022, 0.0, 0.9 if floor_ == -INF else 6.0, brass, 0.15, 1.0, floor_)


func _swung(id: int, gun: String) -> void:
	var p: Person = people.shown.get(id)
	if p != null:
		if gun == "kick":
			p.boot()
		else:
			p.swing()
		var w := world.to_world(p.position)
		sound.say("swing", Vector3(w[0], w[1] + 1.3, w[2]), -4.0, 3.0)


func _heaved(id: int) -> void:
	var p: Person = people.shown.get(id)
	if p != null:
		p.heave()
		var w := world.to_world(p.position)
		sound.say("swing", Vector3(w[0], w[1] + 1.2, w[2]), -2.0, 3.0, 0.8)


func _struck(at: Vector3, normal: Vector3, material: String, what: String, bullet: Ballistics.Bullet) -> void:
	var p := _local(at)
	var row: Dictionary = Ballistics.materials[material]
	var d: Array = row.dust
	var dust := Color(float(d[0]), float(d[1]), float(d[2])).srgb_to_linear()
	if bullet != null:
		if bullet.age <= 1.5 / 60.0 and what != "out":
			var off: Vector3 = _offs.get(bullet.shooter, Vector3.ZERO)
			_quick.append([_local(at) - bullet.vel.normalized() * bullet.vel.length() * bullet.age + off if bullet.skips == 0 else p, p, 0.05])
		if bullet.pellet % 3 == 0:
			if what == "skip":
				sound.say("skip", at, -4.0, 5.0)
			if what != "out":
				sound.say(String(row.sound), at, -2.0, 7.0)
	else:
		sound.say("blow" if material == "flesh" else String(row.sound), at, 0.0, 4.0)
	dust.a = 0.75
	if material == "flesh" and bullet != null:
		_jerk(p, bullet.vel)
	impacts.struck(p, normal, material, what, bullet, dust)


## A bullet in somebody who lies there. p: ours.
func _jerk(at: Vector3, vel: Vector3) -> void:
	var here := position + at
	for who: Person in people.shown.values() + _dummies.values():
		if who.doll != null and who.position.distance_squared_to(here) < 2.6:
			who.doll.poke(here, vel.normalized() * 3.4 + Vector3.UP * 0.8)


func _hit(id: int, zone: int, at: Vector3, by: int, took: float, health: float, _sure: bool) -> void:
	var p: Person = people.shown.get(id, _dummies.get(id))
	if p == null:
		return
	var way: Vector3 = p.position - _local(_from[by]) if _from.has(by) and by != id else Vector3.ZERO
	var fighter: Person = people.shown.get(by)
	var foot := fighter != null and by != id and fighter.boots()
	if foot:                           # from the ground up, into whatever part of them is nearest
		way = p.position - fighter.position
	var side := fighter.from_the_side() if fighter != null and by != id else 0.0
	if side != 0.0:                    # a fist: the way it came round, and all of it in the head
		way = way.rotated(Vector3.UP, side * 1.2)
		if health > 0.0 and health < float(p.react.fists.cold):
			p.cold = 2.8
	p.flinch(way, clampf(took / (40.0 if side == 0.0 else 22.0), 0.3 if side == 0.0 else 0.12, 1.8), zone, health == 0.0, side * clampf(took / 22.0, 0.1, 1.3))
	if foot and p.doll != null:
		var from := fighter.global_position + Vector3.UP * 0.2
		var near := 0
		for i in p.doll.p.size():
			if p.doll.p[i].distance_squared_to(from) < p.doll.p[near].distance_squared_to(from):
				near = i
		p.doll.poke(p.doll.p[near], way.normalized() * 3.6 + Vector3.UP * 1.3, 0.5)
	if by == id:
		var u := world.to_world(p.position)
		sound.say("blow", Vector3(u[0], u[1], u[2]), 0.0, 4.0, 0.8)
	if health == 0.0:
		var w := world.to_world(p.position)
		sound.say("blow", Vector3(w[0], w[1], w[2]), 0.0, 4.0, 0.7)


func _any() -> Vector3:
	return Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-1, 1), _dice.randf_range(-1, 1))


## fall: share of gravity. Things that start above zero size and grow are dust; the rest are hard bits. floor_: how high the ground
## is, where a bit bounces and stays; blood: 1 a drop that leaves a mark there, 2 under the open sky. wait: s until it is there.
func _bit(p: Vector3, v: Vector3, size: float, grow: float, life: float, c: Color, glow: float, fall: float, floor_: float = -INF, blood: int = 0, wait: float = 0.0) -> void:
	_b[_b_next] = {"p": p, "v": v, "size": size, "grow": grow, "life": life, "age": -wait, "c": c, "glow": glow, "fall": fall, "seed": _dice.randf(), "floor": floor_, "blood": blood}
	_b_next = (_b_next + 1) % BITS


# ------------------------------------------------------------------------------------------------------- every frame
func update(delta: float) -> void:
	var t0 := Cost.begin()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_streaks.clear_surfaces()
	_draw_light(delta, cam)
	var face := cam.global_basis
	var eye := cam.global_position - global_position
	var hard := 0
	var soft: Array = []               # [how far off, transform, color, what the shader is told]
	for i in BITS:
		var b: Dictionary = _b[i]
		if b.is_empty():
			continue
		b.age = float(b.age) + delta
		if float(b.age) >= float(b.life):
			_b[i] = {}
			continue
		if float(b.age) < 0.0:
			continue
		var v: Vector3 = b.v
		v.y -= 9.8 * float(b.fall) * delta
		if float(b.grow) > 0.0:
			v *= exp(-4.0 * delta)
		b.v = v
		b.p = (b.p as Vector3) + v * delta
		if (b.p as Vector3).y < float(b.floor):
			b.p.y = float(b.floor) + 0.004
			if int(b.blood) != 0:
				impacts.landed(b.p, v, float(b.size), int(b.blood) == 2)
				b.age = b.life
			elif v.y < -0.8:
				b.v = Vector3(v.x * 0.5, v.y * -0.28, v.z * 0.5)
			else:
				b.v = Vector3.ZERO
				b.fall = 0.0
		var k := float(b.age) / float(b.life)
		var size := float(b.size) + float(b.grow) * sqrt(k)
		var xf := Transform3D(face.scaled(Vector3.ONE * size), b.p)
		var c: Color = b.c
		var told := Color(float(b.glow), float(b.seed), k, 0)
		if float(b.grow) > 0.0:
			c.a *= (1.0 - k) * minf(0.35 + k * 9.0, 1.0)
			soft.append([eye.distance_squared_to(b.p), xf, c, told])
			continue
		c.a *= 1.0 - k * k
		_bits.set_instance_transform(hard, xf)
		_bits.set_instance_color(hard, c)
		_bits.set_instance_custom_data(hard, told)
		hard += 1
	_bits.visible_instance_count = hard
	soft.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in soft.size():
		_clouds.set_instance_transform(i, soft[i][1])
		_clouds.set_instance_color(i, soft[i][2])
		_clouds.set_instance_custom_data(i, soft[i][3])
	_clouds.visible_instance_count = soft.size()
	for l in _lights:
		if l.visible:
			l.light_energy *= exp(-delta * 38.0)
			l.visible = l.light_energy > 0.1
	impacts.update(delta)
	_smoke(delta)
	_ground_guns()
	_pose_dummies(delta)
	_listen_to_hands()
	Cost.end(&"gun_view", t0)


## A barrel that has worked hard smokes for a while after it stops.
func _smoke(delta: float) -> void:
	var own := people.own()
	if own == null or own.rig == null or not own.rig.visible or own.rig.heat < 0.3 or own.rig.rested() < 0.12:
		return
	_wisp -= delta
	if _wisp > 0.0:
		return
	_wisp = 0.05
	var hot: float = smoothstep(0.3, 0.9, own.rig.heat)
	var at := own.rig.global_transform * own.rig.mouth() - global_position
	_bit(at, Vector3.UP * 0.22 + _any() * 0.05, 0.012, 0.10, _dice.randf_range(0.7, 1.3), Color(0.42, 0.42, 0.43, 0.22 * hot), 0.0, -0.05)


## Bullets in the air as streaks, and flashes as three crossed blades.
func _draw_light(delta: float, cam: Camera3D) -> void:
	var quads: Array = []              # [from, to, width, color]
	for f: Combat.Flight in combat.flying:
		var speed := f.b.vel.length()
		var gone := speed * f.b.age
		var dir := f.b.vel / maxf(speed, 1.0)
		var off: Vector3 = _offs.get(f.b.shooter, Vector3.ZERO)
		if f.b.skips > 0:
			off = Vector3.ZERO
		var tip := _local(f.b.at)
		var tail := minf(gone, speed * 0.011)
		quads.append([tip - dir * tail + off * exp(-(gone - tail) / 12.0), tip + off * exp(-gone / 12.0), 0.028, Color(1.0, 0.72, 0.36, 0.5 if f.b.pellet == 0 else 0.25)])
	for i in range(_quick.size() - 1, -1, -1):
		var q: Array = _quick[i]
		quads.append([q[0], q[1], 0.022, Color(1.0, 0.75, 0.4, 0.35 * float(q[2]) / 0.05)])
		q[2] = float(q[2]) - delta
		if float(q[2]) <= 0.0:
			_quick.remove_at(i)
	for i in range(_flashes.size() - 1, -1, -1):
		var f: Array = _flashes[i]
		if is_instance_valid(f[0]) and f[0] != null:
			var m: Vector3 = (f[0] as Person).muzzle()
			if m != Vector3.INF:
				f[1] = m - position
		var dir: Vector3 = f[2]
		var size := float(f[3])
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir)
		var a := float(f[4]) / FLASH
		quads.append([f[1], (f[1] as Vector3) + dir * size * 2.6, size * 0.9, Color(1.0, 0.62, 0.25, 1.4 * a)])
		for d: Vector3 in [side + up * 0.4, -side + up * 0.4, up - side * 0.2]:
			quads.append([(f[1] as Vector3) + (d * 0.75 + dir * 0.6) * size * 1.3, f[1], size * 0.45, Color(1.0, 0.55, 0.2, a)])
		f[4] = float(f[4]) - delta
		if float(f[4]) <= 0.0:
			_flashes.remove_at(i)
	if quads.is_empty():
		return
	var eye := cam.global_position - position
	_streaks.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in quads:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		var d := b - a
		if d.length() < 0.01:
			d = Vector3.UP * 0.01
		var side := d.cross((a + b) * 0.5 - eye)
		side = side.normalized() * (maxf(float(q[2]), 0.0016 * eye.distance_to(b)) * 0.5) if side.length() > 0.0001 else Vector3.RIGHT * 0.01
		_streaks.surface_set_color(q[3])
		for v: Array in [[a - side * 0.4, 0.0], [b - side, 0.0], [b + side, 1.0], [a - side * 0.4, 0.0], [b + side, 1.0], [a + side * 0.4, 1.0]]:
			_streaks.surface_set_uv(Vector2(v[1], 0.5))
			_streaks.surface_add_vertex(v[0])
	_streaks.surface_end()


func _ground_guns() -> void:
	var drops := combat.drops
	for n: int in _on_ground.keys():
		if not drops.has(n):
			(_on_ground[n] as Node).queue_free()
			_on_ground.erase(n)
	for n: int in drops:
		if not _on_ground.has(n):
			var d: Dictionary = drops[n]
			_on_ground[n] = _lay(d.gun, d.at, float(d.yaw), d.get("kit", PackedByteArray()))


## A gun on its side.
func _lay(gun: String, at: Vector3, yaw: float, kit: PackedByteArray = PackedByteArray()) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = GunMesh.of(gun, kit)
	m.position = _local(at + Vector3.UP * 0.03)
	m.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5)
	m.visibility_range_end = 60.0
	add_child(m)
	return m


## Everyone's hands: a reload is heard going out and in.
func _listen_to_hands() -> void:
	for id: int in people.shown:
		var p: Person = people.shown[id]
		var was: Array = _states.get(id, [false, ""])
		if p.loading != bool(was[0]) or p.gun != String(was[1]):
			var w := world.to_world(p.position)
			var at := Vector3(w[0], w[1] + 1.2, w[2])
			if p.gun != String(was[1]):
				sound.say("draw", at, -8.0, 2.0)
			elif p.loading:
				sound.say("mag_out", at, -5.0, 2.5)
			else:
				sound.say("mag_in", at, -3.0, 2.5)
				sound.say("rack", at, -6.0, 2.5)
			_states[id] = [p.loading, p.gun]


# ------------------------------------------------------------------------------------------------------------- range
func _build_range() -> void:
	var r := combat.range_
	if r == null:
		return
	for b: Dictionary in r.boxes:
		if not (b.model as Array).is_empty():
			_stand(b.model, (b.at as Vector3) - Vector3.UP * (b.size as Vector3).y * 0.5, float(b.yaw))
	for x: Dictionary in r.dress:
		_stand(x.model, x.at, float(x.yaw))
	for z: float in [-3.4, 3.4]:           # under its roof there is light at night
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.86, 0.66)
		l.light_energy = 3.2
		l.omni_range = 7.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		l.distance_fade_length = 12.0
		l.position = _local(r.at + Vector3(0.4, 2.55, z))
		add_child(l)
	for g: Dictionary in r.guns:
		_lay(g.gun, Vector3(float(g.x), r.y + 0.9, float(g.z)), PI * 0.5)
	for id: int in r.dummies:
		var p := Person.new()
		add_child(p)
		var grey := Color(0.32, 0.3, 0.26)
		p.dress({"top": grey, "under": grey, "pants": grey * 0.8, "shoes": grey * 0.6, "skin": Color(0.42, 0.34, 0.24), "hair": Color(0.42, 0.34, 0.24), "hat": "", "hat_color": grey, "bulk": 1.0, "seed": 0})
		p.cover_face(3)
		_dummies[id] = p


func _stand(model: Array, at: Vector3, yaw: float) -> void:
	var n := Kit.node("props", String(model[0]), int(model[1]), {}, true, Vector2(14.0, 45.0), 320.0)
	n.position = _local(at)
	n.rotation.y = yaw
	add_child(n)


func _pose_dummies(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position - global_position if cam != null else Vector3.ZERO
	for id: int in _dummies:
		var d: Dictionary = combat.range_.dummies[id]
		var p: Person = _dummies[id]
		p.visible = eye.distance_squared_to(_local(d.at)) < DUMMIES * DUMMIES
		if not p.visible:
			continue
		var mode := Person.Body.Mode.DOWN if combat.is_down(id) else Person.Body.Mode.GROUND
		if _up.has(id):
			_up[id] = float(_up[id]) + delta / Person.Body.RISE_FOR
			if float(_up[id]) >= 1.0 or combat.is_down(id):
				_up.erase(id)
			else:
				mode = Person.Body.Mode.RISE
		p.pose(delta, {"at": _local(d.at), "yaw": d.yaw, "look_yaw": d.yaw, "pitch": 0.0, "vel": Vector3.ZERO, "mode": mode, "stance": d.shape,
			"aiming": false, "high": false, "stun": false, "gesture": 0, "way": _up.get(id, 0.0)})
