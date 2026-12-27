extends Node3D
## Draws the storm drains of src/world/sewers.gd: brick vaults in pieces of 40 m around somebody who is down there, a few real lamps,
## water, names of the streets overhead on the walls, rats, drips. From the street one sees only the covers.

const Origin := preload("res://src/world/origin.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Outfall := preload("res://src/world/outfall.gd")
const Sea := preload("res://src/world/sea.gd")
const Docks := preload("res://src/world/docks.gd")
const SeaView := preload("res://src/view/sea_view.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Players := preload("res://src/actors/players.gd")
const Lamplight := preload("res://src/view/lamplight.gd")
const Body := preload("res://src/actors/body.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Weather := preload("res://src/world/weather.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const STONE := preload("res://src/render/sewer.gdshader")
const WATER := preload("res://src/render/sewer_water.gdshader")
const P := Merge.Class.ALWAYS
const SHOWN := 78.0                # m along the tunnel
const SHAFT := 0.45                # m half a shaft is long
const NICHE := 0.76                # m half the niche round a door to a basement is wide
const NICHE_IN := 0.88             # m from the middle the vault ends there
const SHAFT_IN := 0.68             # m from the middle its inner wall stands
const BENDS := 9                   # quads around the vault
const MOST := 5                    # real lamps
const COVER_R := 0.37
const BRICK := Color(0.36, 0.235, 0.18)
const STONE_C := Color(0.36, 0.35, 0.32)
const IRON := Color(0.12, 0.12, 0.125)
const RATS := 5

class Rat:
	var node: Node3D
	var z := 0.0
	var side := 1.0
	var to := 0.0                  # where it is going, along the tunnel
	var rest := 0.0
	var fast := 0.0

var world: Origin
var sewers: Sewers
var players: Players
var outfall: Outfall
var under := 0.0                   # 0 up in the street .. 1 down there: the sky dims with it (play.gd)
var _mat := ShaderMaterial.new()
var _wet := ShaderMaterial.new()
var _fall := ShaderMaterial.new()   # the same where it drops into the sea
var _glow := StandardMaterial3D.new()
var _dead := StandardMaterial3D.new()
var _day := StandardMaterial3D.new()
var _shown: Dictionary = {}        # Vector2i(row, piece) -> Node3D
var _jobs: Dictionary = {}         # the same -> [task, box]
var _covers: Dictionary = {}       # Vector2i(row, lid) -> {node, lid, dark, open}
var _lamps: Array[OmniLight3D] = []
var _beam: SpotLight3D
var _rats: Array[Rat] = []
var _run: AudioStreamPlayer3D
var _drip: AudioStreamPlayer3D
var _clang: AudioStreamPlayer3D
var _wait := 0.0
var _look := 0.0
var _row := -1                     # the one we are in, or whose opening we look into from the water
var _in := false
var _falls: Dictionary = {}        # row -> {fall, drops, lamp}
var _floats: Array = []            # [Outfall.Float, deck view, gangway view]


func _ready() -> void:
	_mat.shader = STONE
	_wet.shader = WATER
	_fall.shader = WATER
	for m: StandardMaterial3D in [_glow, _dead, _day]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color(1.0, 0.78, 0.46)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.7, 0.36)
	_glow.emission_energy_multiplier = 2.2
	_dead.albedo_color = Color(0.05, 0.05, 0.05)
	for i in MOST:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.84, 0.62)
		l.omni_range = 13.0
		l.omni_attenuation = 1.1
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lamps.append(l)
	_beam = SpotLight3D.new()
	_beam.rotation.x = -PI * 0.5
	_beam.spot_range = 5.5
	_beam.spot_angle = 13.0
	_beam.visible = false
	add_child(_beam)
	_run = _speaker(_stream(), 2.0, 40.0)
	_drip = _speaker(Locks._wav(0.22, func(t: float, _d: RandomNumberGenerator) -> float:
		return sin(TAU * (900.0 * t + 1500.0 * t * t * 3.0)) * exp(-t * 34.0) * 0.5 + (sin(TAU * 2300.0 * (t - 0.07)) * exp(-(t - 0.07) * 60.0) * 0.25 if t > 0.07 else 0.0)), 2.0, 30.0)
	_clang = _speaker(Locks._wav(0.9, func(t: float, d: RandomNumberGenerator) -> float:
		var ring := sin(t * TAU * 311.0) * 0.4 + sin(t * TAU * 742.0) * 0.3 + sin(t * TAU * 1263.0) * 0.2
		return (d.randf() - 0.5) * 0.7 * exp(-t * 14.0) * (0.4 + 0.6 * sin(t * 90.0) ** 2) + (ring * exp(-(t - 0.3) * 9.0) if t > 0.3 else 0.0)), 4.0, 45.0)
	for f in outfall.list if outfall != null else []:
		_floats.append(_float_of(f))
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_stand_falls()
		for k: Vector2i in _shown:
			_stand(k)
		for k: Vector2i in _covers:
			_put_cover(k))


func _exit_tree() -> void:
	for k: Vector2i in _jobs:
		WorkerThreadPool.wait_for_task_completion(int(_jobs[k][0]))
	_jobs.clear()


func _speaker(of: AudioStream, unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = of
	p.bus = &"SFX"
	p.unit_size = unit
	p.max_distance = far
	add_child(p)
	return p


## Water that runs: noise with the highs taken off, in a loop whose ends meet.
static func _stream() -> AudioStreamWAV:
	var s := 2.4
	var low := [0.0, 0.0]
	var w := Locks._wav(s, func(t: float, d: RandomNumberGenerator) -> float:
		var n := d.randf() * 2.0 - 1.0
		low[0] = lerpf(low[0], n, 0.16)
		low[1] = lerpf(low[1], low[0], 0.5)
		return (float(low[0]) * 0.5 + float(low[1]) * (0.5 + 0.3 * sin(t * TAU * 5.0 / s) * sin(t * TAU * 13.0 / s))) * minf(1.0, minf(t, s - t) * 30.0 + 0.6))
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(s * Locks.RATE)
	return w


func update(delta: float, w: Weather, cam: Camera3D) -> void:
	var eye := cam.global_position + Vector3(world.offset_x, 0.0, world.offset_z)
	_row = sewers.at(eye)
	if _row < 0:                       # on the way in from a basement
		_row = sewers.beside(eye)
	if _row < 0:                       # in the shaft
		var l := sewers.lid(eye, 0.75)
		if not l.is_empty() and eye.y < float(sewers.list[l[0]].street) + 0.05 and eye.y > float(sewers.list[l[0]].y):
			_row = int(l[0])
	_in = _row >= 0
	under = 1.0 if _in else 0.0
	if not _in:
		_row = _before(eye)
	elif sewers.list[_row].has("mouth"):      # daylight reaches a few meters in
		under = snappedf(smoothstep(1.0, 26.0, float(sewers.list[_row].mouth.z) - eye.z), 0.02)
	for f: Array in _floats:
		(f[1] as Node3D).transform = (f[0] as Outfall.Float).deck.get_global_transform_interpolated()
		(f[2] as Node3D).transform = (f[0] as Outfall.Float).gangway.get_global_transform_interpolated()
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		_pieces(eye)
		_near_covers(eye)
		_shine(eye, w)
		_near_falls(eye, w)
	_finish()
	_open(delta)
	if _row < 0:
		_run.stop()
		_rats_away()
		return
	var r: Dictionary = sewers.list[_row]
	var deep := Sewers.depth()
	var wild := smoothstep(0.08, Sewers.LOW, deep)
	_mat.set_shader_parameter("water", deep - Sewers.LOW)
	for m: ShaderMaterial in [_wet, _fall]:
		m.set_shader_parameter("fast", lerpf(0.35, 1.7, wild) * (2.2 if m == _fall else 1.0))
		m.set_shader_parameter("murk", wild)
	_fall.set_shader_parameter("sea", Sea.level - 0.04)
	for k: Vector2i in _shown:
		(_shown[k].get_meta(&"water") as Node3D).position.y = deep - Sewers.LOW
	_run.position = world.from_world(float(r.x), float(r.y) - 0.2, clampf(eye.z, Sewers.z0(r), Sewers.z1(r)))
	_run.volume_db = lerpf(-17.0, -4.0, wild)
	if r.has("mouth") and float(r.mouth.z) - eye.z < 25.0:      # where it falls into the sea one hears it best
		_run.position = world.from_world(float(r.x), lerpf(Sea.level, float(r.y), 0.3), float(r.mouth.z) + Outfall.OUT)
		_run.volume_db = lerpf(-9.0, 3.0, wild)
	_run.pitch_scale = lerpf(1.25, 0.8, wild)
	if not _run.playing:
		_run.play()
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(0.4, 2.6)
		_drip.position = world.from_world(float(r.x) + randf_range(-1.4, 1.4), float(r.y), clampf(eye.z + randf_range(-12.0, 12.0), Sewers.z0(r), Sewers.z1(r)))
		_drip.pitch_scale = randf_range(0.7, 1.5)
		_drip.volume_db = randf_range(-16.0, -6.0)
		_drip.play()
	_scurry(delta, r, eye)


# ------------------------------------------------------------------------------------------------- the opening at the shore
## The row whose opening somebody out there can see into.
func _before(eye: Vector3) -> int:
	for i in sewers.list.size():
		var r: Dictionary = sewers.list[i]
		if r.has("mouth") and eye.z > float(r.mouth.z) - 0.5 and Vector2(eye.x - float(r.x), eye.z - float(r.mouth.z)).length() < 70.0:
			return i
	return -1


func _float_of(f: Outfall.Float) -> Array:
	var deck := Node3D.new()
	var s := Vector3(Outfall.FLOAT.size.x, Outfall.DEEP, Outfall.FLOAT.size.y)
	var mid := Vector3(0, -Outfall.DEEP * 0.5, 0)
	SeaView._box(deck, "planks", Vector3(s.x, 0.09, s.z), mid + Vector3.UP * (s.y * 0.5 - 0.045), Color(1.0, 0.9, 0.78))
	SeaView._box(deck, "concrete", s - Vector3(0.12, 0.1, 0.12), mid - Vector3.UP * 0.05, Color(0.5, 0.5, 0.47))
	SeaView._edge(deck, s, mid, [[s, mid]])
	var way := Node3D.new()
	var many := maxi(roundi(Outfall.GANGWAY / 1.55), 1)
	for i in many:
		var part := Kit.node("fishing", "gangway", 1 if i == 1 else 0, {}, true, Vector2(12, 34), 170.0)
		part.position.x = (i + 0.5) * Outfall.GANGWAY / many
		part.scale = Vector3(Outfall.GANGWAY / many / 1.55, 1.0, 1.3 / 1.5)
		way.add_child(part)
	var foot := Kit.node("fishing", "gangway_foot", 0, {}, true, Vector2(8, 20), 60.0)
	foot.position.x = Outfall.GANGWAY
	foot.scale.z = 1.3 / 1.5
	way.add_child(foot)
	world.add_child(deck)
	world.add_child(way)
	return [f, deck, way]


## What runs out: over the edge in a bow, further out the more there is, and a lamp over the opening after dark.
func _near_falls(eye: Vector3, w: Weather) -> void:
	for i in sewers.list.size():
		var r: Dictionary = sewers.list[i]
		if not r.has("mouth"):
			continue
		var close := Vector2(eye.x - float(r.x), eye.z - float(r.mouth.z)).length() < 110.0
		if close and not _falls.has(i):
			var fall := MeshInstance3D.new()
			fall.mesh = _bow()
			fall.material_override = _fall
			fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var drops := CPUParticles3D.new()
			drops.amount = 70
			drops.lifetime = 0.55
			drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			drops.direction = Vector3.UP
			drops.spread = 38.0
			drops.initial_velocity_min = 0.7
			drops.initial_velocity_max = 2.4
			drops.scale_amount_min = 0.4
			drops.local_coords = true
			var ball := QuadMesh.new()
			ball.size = Vector2(0.11, 0.11)
			var foam := StandardMaterial3D.new()
			foam.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			foam.albedo_color = Color(0.62, 0.64, 0.6, 0.75)
			foam.albedo_texture = _dot()
			foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			foam.roughness = 0.5
			ball.material = foam
			drops.mesh = ball
			drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ring := MeshInstance3D.new()      # and the foam that swims around it
			ring.mesh = PlaneMesh.new()
			(ring.mesh as PlaneMesh).size = Vector2(2.6, 2.6)
			var white := foam.duplicate() as StandardMaterial3D
			white.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
			white.albedo_color = Color(0.55, 0.58, 0.55, 0.6)
			ring.material_override = white
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			drops.add_child(ring)
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.76, 0.46)
			lamp.omni_range = 11.0
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 70.0
			lamp.distance_fade_length = 30.0
			var glass := MeshInstance3D.new()
			glass.mesh = BoxMesh.new()
			(glass.mesh as BoxMesh).size = Vector3(0.24, 0.13, 0.12)
			glass.material_override = _dead
			for n: Node3D in [fall, drops, lamp, glass]:
				add_child(n)
			_falls[i] = {"fall": fall, "drops": drops, "lamp": lamp, "glass": glass}
			_stand_falls()
		elif not close and _falls.has(i):
			for n: Node3D in (_falls[i] as Dictionary).values():
				n.queue_free()
			_falls.erase(i)
		if not _falls.has(i):
			continue
		var f: Dictionary = _falls[i]
		var deep := Sewers.depth()
		var wild := smoothstep(0.08, Sewers.LOW, deep)
		var lip := float(r.y) - Sewers.LOW
		(f.fall as Node3D).scale = Vector3(lerpf(0.55, 1.0, wild), 1.0, lerpf(0.5, 2.1, wild))
		(f.fall as Node3D).position.y = lip + deep * 0.8
		var drops: CPUParticles3D = f.drops
		drops.position.y = Sea.level + 0.05
		drops.position.z = world.from_world(0, 0, float(r.mouth.z) + Outfall.OUT + 0.12).z + sqrt(maxf(lip - Sea.level, 0.0) * 2.0 / 9.8) * lerpf(0.5, 2.1, wild)
		drops.emission_box_extents = Vector3(lerpf(0.3, 0.62, wild), 0.02, lerpf(0.1, 0.3, wild))
		drops.scale_amount_max = lerpf(0.7, 1.8, wild)
		var on := smoothstep(0.35, 0.2, w.bright)
		(f.lamp as OmniLight3D).light_energy = 1.7 * on
		(f.lamp as OmniLight3D).visible = on > 0.0
		(f.glass as MeshInstance3D).material_override = _glow if on > 0.0 else _dead


func _stand_falls() -> void:
	for i: int in _falls:
		var r: Dictionary = sewers.list[i]
		var f: Dictionary = _falls[i]
		var z := float(r.mouth.z)
		(f.fall as Node3D).position = world.from_world(float(r.x), float(r.y) - Sewers.LOW, z + Outfall.OUT + 0.1)
		(f.drops as Node3D).position = world.from_world(float(r.x), Sea.level, z + Outfall.OUT + 1.0)
		(f.lamp as Node3D).position = world.from_world(float(r.x), float(r.y) + Sewers.HIGH + 0.62, z + 0.55)
		(f.glass as Node3D).position = world.from_world(float(r.x), float(r.y) + Sewers.HIGH + 0.62, z + 0.1)


## A soft round spot.
static func _dot() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.gradient = Gradient.new()
	t.gradient.set_color(0, Color(1, 1, 1, 1))
	t.gradient.set_color(1, Color(1, 1, 1, 0))
	return t


## Water that leaves an edge at 1 m/s and falls 7 m: it runs along +z, UV like the water in the tunnel.
static func _bow() -> ArrayMesh:
	var m := Merge.new()
	const N := 16
	var along := 0.0
	var a := Vector3.ZERO
	for i in N:
		var t := sqrt(14.0 / 9.8) * (i + 1) / N
		var b := Vector3(0, -4.9 * t * t, t)
		var on := along + a.distance_to(b) * 0.35      # it stretches as it falls
		var x := Sewers.GUTTER
		m.quad(&"water", P, [a + Vector3(-x, 0, 0), a + Vector3(x, 0, 0), b + Vector3(x, 0, 0), b + Vector3(-x, 0, 0)],
			[Vector2(-x, along), Vector2(x, along), Vector2(x, on), Vector2(-x, on)], Color.WHITE)
		a = b
		along = on
	return _mesh_of(m)


# ---------------------------------------------------------------------------------------------------------------- covers
func _near_covers(eye: Vector3) -> void:
	for i in sewers.list.size():
		var r: Dictionary = sewers.list[i]
		for k in (r.lids as Array).size():
			var key := Vector2i(i, k)
			var close := Sewers.hole(r, k).distance_squared_to(eye) < 75.0 * 75.0 and not _in or Sewers.hole(r, k).distance_squared_to(eye) < 100.0 and _in
			if close and not _covers.has(key):
				var n := Node3D.new()
				var lid := MeshInstance3D.new()
				lid.mesh = _disc(COVER_R, 0.03)
				lid.material_override = _mat
				var rim := MeshInstance3D.new()
				rim.mesh = _ring()
				rim.material_override = _mat
				var dark := MeshInstance3D.new()
				dark.mesh = _disc(COVER_R + 0.01, 0.0)
				dark.material_override = _dead
				for x: MeshInstance3D in [dark, rim, lid]:
					x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					n.add_child(x)
				add_child(n)
				_covers[key] = {"node": n, "lid": lid, "dark": dark, "open": 0.0}
				_put_cover(key)
			elif not close and _covers.has(key):
				(_covers[key].node as Node).queue_free()
				_covers.erase(key)


func _put_cover(k: Vector2i) -> void:
	var p := Sewers.hole(sewers.list[k.x], k.y)
	(_covers[k].node as Node3D).position = world.from_world(p.x, p.y, p.z)


static func _disc(r: float, high: float) -> ArrayMesh:
	var m := Merge.new()
	var n := 24
	for i in n:
		var a := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n)) * r
		var b := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n)) * r
		var up := Vector3.UP * (0.014 + high * 0.2)
		m.tri(&"iron", P, [up, a + up, b + up], [Vector2.ZERO, Vector2(a.x, a.z), Vector2(b.x, b.z)], IRON * 1.5, Vector2(5.0, 9.0))
		if high > 0.0:
			m.quad(&"iron", P, [a + up, a + up + Vector3.DOWN * high, b + up + Vector3.DOWN * high, b + up], [Vector2(0.35, 0), Vector2(0.35, 0), Vector2(0.35, 0), Vector2(0.35, 0)], IRON, Vector2(3.0, 9.0))
	return _mesh_of(m)


static func _ring() -> ArrayMesh:
	var m := Merge.new()
	var n := 24
	for i in n:
		var a := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var b := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		var up := Vector3.UP * 0.012
		m.quad(&"iron", P, [a * COVER_R + up, a * (COVER_R + 0.07) + up, b * (COVER_R + 0.07) + up, b * COVER_R + up], [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.1), Vector2(0, 0.1)], IRON * 1.2, Vector2(3.0, 9.0))
	return _mesh_of(m)


static func _mesh_of(m: Merge) -> ArrayMesh:
	var out := ArrayMesh.new()
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
	return out


## It lies beside its hole while somebody is on the way through.
func _open(delta: float) -> void:
	for k: Vector2i in _covers:
		var c: Dictionary = _covers[k]
		var p := Sewers.hole(sewers.list[k.x], k.y)
		var used := false
		for b: Body in players.bodies.values():
			used = used or (b.mode == Body.Mode.LADDER or b.way_t < 1.0) and _through(b.at(), p)
		for id: int in Game.people.ids() if not used else []:       # an officer after somebody
			var x := Game.people.extra(id)
			used = used or x.size() == Players.LOOKS and x[3] & 15 == Body.Mode.LADDER and _through(_where(id), p)
		var was: float = c.open
		c.open = move_toward(was, 1.0 if used else 0.0, delta * (3.5 if used else 1.8))
		if was == 0.0 and used or was == 1.0 and not used:
			_clang.position = world.from_world(p.x, p.y, p.z)
			_clang.pitch_scale = 1.1 if used else 0.9
			_clang.play()
		var away := -float(sewers.list[k.x].lids[k.y][1])
		(c.lid as Node3D).position = Vector3(away * 0.78 * smoothstep(0.0, 1.0, float(c.open)), 0.03 * smoothstep(0.0, 0.2, float(c.open)), 0)
		(c.lid as Node3D).rotation.y = float(c.open) * 0.6
		(c.dark as Node3D).visible = float(c.open) > 0.0


static func _where(id: int) -> Vector3:
	var p := Game.people.position(id, Clock.tick_count)
	return Vector3(p[0], p[1], p[2]) if p.size() >= 3 else Vector3.INF


static func _through(at: Vector3, hole: Vector3) -> bool:
	return absf(at.x - hole.x) < 1.6 and absf(at.z - hole.z) < 1.2 and at.y > hole.y - 2.4


# ---------------------------------------------------------------------------------------------------------------- pieces
func _pieces(eye: Vector3) -> void:
	var want: Dictionary = {}
	if _row >= 0:
		var r: Dictionary = sewers.list[_row]
		var a := Sewers.z0(r)
		for k in range(maxi(floori((eye.z - SHOWN - a) / Sewers.PIECE), 0), mini(floori((eye.z + SHOWN - a) / Sewers.PIECE), floori((Sewers.z1(r) - a) / Sewers.PIECE)) + 1):
			want[Vector2i(_row, k)] = true
	for k: Vector2i in want:
		if not _shown.has(k) and not _jobs.has(k):
			var box := {}
			var row: Dictionary = sewers.list[k.x]
			_jobs[k] = [WorkerThreadPool.add_task(func() -> void: box.parts = make(row, k.y), false, "sewer"), box]
	for k: Vector2i in _shown.keys():
		if not want.has(k):
			(_shown[k] as Node).queue_free()
			_shown.erase(k)


func _finish() -> void:
	for k: Vector2i in _jobs.keys():
		if not WorkerThreadPool.is_task_completed(int(_jobs[k][0])):
			continue
		WorkerThreadPool.wait_for_task_completion(int(_jobs[k][0]))
		var parts: Array = _jobs[k][1].parts
		_jobs.erase(k)
		var n := Node3D.new()
		var mesh := ArrayMesh.new()
		var water := ArrayMesh.new()
		for part: Dictionary in parts:
			for s: Array in part.surfaces:
				var to := water if s[0] == &"water" else mesh
				to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
				to.surface_set_material(to.get_surface_count() - 1, {&"stone": _mat, &"water": _wet, &"glow": _glow, &"dead": _dead, &"day": _day}[s[0]])
		for m: ArrayMesh in [mesh, water]:
			var i := MeshInstance3D.new()
			i.layers = Lamplight.DEEP
			i.mesh = m
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(i)
			if m == water:
				n.set_meta(&"water", i)
		_names(n, sewers.list[k.x], k.y)
		add_child(n)
		_shown[k] = n
		_stand(k)


func _stand(k: Vector2i) -> void:
	var r: Dictionary = sewers.list[k.x]
	(_shown[k] as Node3D).position = world.from_world(float(r.x), float(r.y), Sewers.z0(r) + k.y * Sewers.PIECE)


## Stenciled on the walls of a chamber: what lies over it. At a ladder: up.
static func _names(n: Node3D, r: Dictionary, piece: int) -> void:
	var a := Sewers.z0(r) + piece * Sewers.PIECE
	if r.has("mouth") and float(r.mouth.z) - a <= Sewers.PIECE:      # beside the opening, for whoever comes by boat
		_word(n, String(r.name).to_upper(), Vector3(-3.3, 1.75, float(r.mouth.z) - a + 0.02), 0.0, 90)
	for s: Array in r.stops:
		var z := float(s[0]) - a
		if z < 0.0 or z >= Sewers.PIECE or s[1] == "":
			continue
		for end: float in [-1.0, 1.0]:
			for side: float in [-1.0, 1.0]:
				_word(n, String(s[1]).to_upper() if side > 0.0 else String(r.name).to_upper(), Vector3(side * 2.45, 1.55, z + end * (Sewers.STUB - 0.02)), 0.0 if end < 0.0 else PI, 56)
	for l: Array in r.lids:
		var z := float(l[0]) - a
		if z >= 0.0 and z < Sewers.PIECE:
			for k: float in [-1.0, 1.0]:
				_word(n, "\u2191", Vector3(float(l[1]) * (Sewers.HALF - 0.012), 1.15, z + k * 0.62), -PI * 0.5 * float(l[1]), 130)


## The lamp over a chamber, in the world: every one of them works, they are how one finds the next.
static func ceiling(r: Dictionary, k: int) -> Vector3:
	return Vector3(float(r.x), float(r.y) + Sewers.HIGH - 0.12, float(r.stops[k][0]))


static func _word(n: Node3D, text: String, at: Vector3, yaw: float, size: int) -> void:
	var w := Label3D.new()
	w.text = text
	w.font_size = size
	w.pixel_size = 0.0032
	w.outline_size = 0
	w.modulate = Color(0.8, 0.72, 0.42, 0.85)
	w.shaded = true
	w.width = 900.0
	w.autowrap_mode = TextServer.AUTOWRAP_WORD
	w.position = at
	w.rotation.y = yaw
	w.visibility_range_end = 24.0
	n.add_child(w)


## One piece of a tunnel, from its own beginning, as parts of cell_merge.gd.
static func make(r: Dictionary, piece: int) -> Array:
	var m := Merge.new()
	var a := Sewers.z0(r) + piece * Sewers.PIECE
	var end := minf(a + Sewers.PIECE, Sewers.z1(r) - (0.58 if r.has("mouth") else 0.0))      # the wall at the shore is baked
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(float(r.x) * 10.0), piece, "sewer"])
	# Cut where a chamber or a shaft begins or ends, and every 4 m for the lamps.
	var cuts: Array = [a, end]
	for s: Array in r.stops:
		cuts.append_array([float(s[0]) - Sewers.STUB, float(s[0]) + Sewers.STUB])
	for l: Array in r.lids:
		cuts.append_array([float(l[0]) - SHAFT, float(l[0]) + SHAFT])
	for d: Dictionary in r.get("doors", []):
		cuts.append_array([float(d.z) - NICHE, float(d.z) + NICHE])
	for i in int(Sewers.PIECE / 4.0):
		cuts.append(a + 4.0 * (i + 1))
	cuts = cuts.filter(func(z: float) -> bool: return z >= a - 0.001 and z <= end + 0.001)
	cuts.sort()
	for i in cuts.size() - 1:
		var z0: float = cuts[i]
		var z1: float = cuts[i + 1]
		if z1 - z0 < 0.002:
			continue
		var z := (z0 + z1) * 0.5
		var stop: Array = r.stops[Sewers.stop(r, z)]
		if absf(float(stop[0]) - z) < Sewers.STUB:
			_chamber_part(m, r, z0 - a, z1 - a, a)
			continue
		var hole := 0.0
		for l: Array in r.lids:
			if absf(float(l[0]) - z) < SHAFT:
				hole = float(l[1])
		var door := 0.0
		for d: Dictionary in r.get("doors", []):
			if absf(float(d.z) - z) < NICHE:
				door = float(d.side)
		_tunnel_part(m, z0 - a, z1 - a, a, hole, door)
	for s: Array in r.stops:
		_chamber(m, r, s, a, end, dice)
	for l: Array in r.lids:
		if float(l[0]) >= a and float(l[0]) < end:
			_shaft(m, l, a)
	for d: Dictionary in r.get("doors", []):
		if float(d.z) >= a and float(d.z) < end:
			_niche(m, float(d.side), float(d.z) - a)
	_pipes(m, r, a, end, dice)
	var first := ceili((a - Sewers.z0(r)) / Sewers.LAMPS)
	for k in range(first, floori((end - 0.01 - Sewers.z0(r)) / Sewers.LAMPS) + 1):
		var at := Sewers.lamp(r, k)
		_lamp(m, Vector3(at.x - float(r.x), at.y - float(r.y), at.z - a), Sewers.burns(r, k))
	if r.has("mouth") and end < a + Sewers.PIECE:
		end = float(r.mouth.z) + Outfall.OUT + 0.1
	m.quad(&"water", P, [Vector3(-Sewers.GUTTER, 0, 0), Vector3(Sewers.GUTTER, 0, 0), Vector3(Sewers.GUTTER, 0, end - a), Vector3(-Sewers.GUTTER, 0, end - a)],
		[Vector2(-Sewers.GUTTER, a), Vector2(Sewers.GUTTER, a), Vector2(Sewers.GUTTER, end), Vector2(-Sewers.GUTTER, end)], Color.WHITE)
	return m.commit()


## A strip along the tunnel: `pts` around it, [x, y] each, seen from inside.
static func _strip(m: Merge, pts: Array, z0: float, z1: float, a: float, kind: float, c: Color, along: float = 0.0) -> void:
	var u := along
	for i in pts.size() - 1:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var v := u + p.distance_to(q)
		m.quad(&"stone", P, [Vector3(p.x, p.y, z0), Vector3(p.x, p.y, z1), Vector3(q.x, q.y, z1), Vector3(q.x, q.y, z0)], [Vector2(u, z0 + a), Vector2(u, z1 + a), Vector2(v, z1 + a), Vector2(v, z0 + a)], c, Vector2(kind, (p.y + q.y) * 0.5))
		u = v


## Around the vault from the right wall to the left one: [x, y].
static func _vault() -> Array:
	var out: Array = []
	for i in BENDS * 2 + 1:
		var t := PI * i / (BENDS * 2)
		out.append(Vector2(cos(t) * Sewers.HALF, Sewers.SPRING + sin(t) * (Sewers.HIGH - Sewers.SPRING)))
	return out


static func _tunnel_part(m: Merge, z0: float, z1: float, a: float, hole: float, door: float = 0.0) -> void:
	_floor(m, z0, z1, a)
	for side: float in [1.0, -1.0]:
		if side == door:
			continue
		# In three rows, so that the line of old high water has somewhere to be.
		_strip(m, [Vector2(side * Sewers.HALF, 0.0), Vector2(side * Sewers.HALF, 0.4), Vector2(side * Sewers.HALF, 0.9), Vector2(side * Sewers.HALF, Sewers.SPRING)], z0, z1, a, 0.0, BRICK)
	var arch := _vault()
	var u := Sewers.SPRING             # m from the floor, up one side and down the other: the bricks and the streaks go on from the walls
	for i in arch.size() - 1:
		var p: Vector2 = arch[i]
		var q: Vector2 = arch[i + 1]
		if hole != 0.0 and (p.x + q.x) * 0.5 * hole > SHAFT_IN or door != 0.0 and (p.x + q.x) * 0.5 * door > NICHE_IN:
			u += p.distance_to(q)
			continue
		if i < BENDS:
			_strip(m, [p, q], z0, z1, a, 0.0, BRICK, u)
			u += p.distance_to(q)
		else:
			_strip(m, [q, p], z0, z1, a, 0.0, BRICK, u - p.distance_to(q))
			u -= p.distance_to(q)


## Around a door into somebody's basement: the wall goes straight up there and the vault stops short of it, or nobody could stand before it.
static func _niche(m: Merge, side: float, z: float) -> void:
	var x := side * Sewers.HALF
	var arch := _vault()
	var top := 0.0
	var x0 := Sewers.HALF
	for i in arch.size() - 1:
		if (arch[i].x + arch[i + 1].x) * 0.5 * side > NICHE_IN:
			for p: Vector2 in [arch[i], arch[i + 1]]:
				top = maxf(top, p.y)
				x0 = minf(x0, absf(p.x))
	var c := STONE_C * 0.9
	var info := Vector2(1.0, 1.5)
	for i in arch.size() - 1:          # the cheeks
		if (arch[i].x + arch[i + 1].x) * 0.5 * side > NICHE_IN:
			for k: float in [-NICHE, NICHE]:
				m.quad(&"stone", P, [Vector3(arch[i].x, arch[i].y, z + k), Vector3(arch[i + 1].x, arch[i + 1].y, z + k), Vector3(arch[i + 1].x, top, z + k), Vector3(arch[i].x, top, z + k)],
					[Vector2(arch[i].y, arch[i].x), Vector2(arch[i + 1].y, arch[i + 1].x), Vector2(top, arch[i + 1].x), Vector2(top, arch[i].x)], c, info)
	m.box(&"stone", P, Vector3(Sewers.HALF - x0, 0.02, NICHE * 2.0), Transform3D(Basis(), Vector3(side * (Sewers.HALF + x0) * 0.5, top + 0.01, z)), c, info)
	var half := Sewers.GAP * 0.5
	for k: float in [-1.0, 1.0]:
		m.box(&"stone", P, Vector3(0.05, top, NICHE - half), Transform3D(Basis(), Vector3(x + side * 0.02, top * 0.5, z + k * (NICHE + half) * 0.5)), c, info)
		_iron(m, Vector3(0.05, Sewers.LINTEL, 0.06), Vector3(x - side * 0.01, Sewers.LINTEL * 0.5, z + k * (half + 0.03)), IRON)
	m.box(&"stone", P, Vector3(0.05, top - Sewers.LINTEL, half * 2.0), Transform3D(Basis(), Vector3(x + side * 0.02, (top + Sewers.LINTEL) * 0.5, z)), c, info)
	m.box(&"stone", P, Vector3(0.22, 0.03, half * 2.0), Transform3D(Basis(), Vector3(x + side * 0.1, 0.012, z)), c, info)
	m.box(&"glow", P, Vector3(0.05, 0.05, 0.16), Transform3D(Basis(), Vector3(x - side * 0.03, 1.92, z + half + 0.09)), Color.WHITE)
	_iron(m, Vector3(0.09, 0.02, 0.2), Vector3(x - side * 0.03, 1.96, z + half + 0.09), IRON)


static func _floor(m: Merge, z0: float, z1: float, a: float) -> void:
	for side: float in [1.0, -1.0]:
		_strip(m, [Vector2(side * Sewers.GUTTER, -Sewers.LOW), Vector2(side * Sewers.GUTTER, 0.0), Vector2(side * Sewers.HALF, 0.02)], z0, z1, a, 1.0, STONE_C)
	_strip(m, [Vector2(-Sewers.GUTTER, -Sewers.LOW), Vector2(0, -Sewers.LOW - 0.03), Vector2(Sewers.GUTTER, -Sewers.LOW)], z0, z1, a, 2.0, STONE_C * 0.6)


static func _chamber_part(m: Merge, _r: Dictionary, z0: float, z1: float, a: float) -> void:
	_floor(m, z0, z1, a)
	for side: float in [1.0, -1.0]:
		_strip(m, [Vector2(side * Sewers.HALF, 0.02), Vector2(side * Sewers.ARM, 0.05)], z0, z1, a, 1.0, STONE_C)
		_strip(m, [Vector2(side * Sewers.ARM, 0.0), Vector2(side * Sewers.ARM, Sewers.HIGH)], z0, z1, a, 1.0, STONE_C * 0.15)
	_strip(m, [Vector2(-Sewers.ARM, Sewers.HIGH - 0.01), Vector2(-Sewers.HALF, Sewers.HIGH - 0.01), Vector2(Sewers.HALF, Sewers.HIGH - 0.01), Vector2(Sewers.ARM, Sewers.HIGH - 0.01)], z0, z1, a, 1.0, STONE_C * 0.8)


## A wall across, around the mouth of the tunnel or shut.
static func _across(m: Merge, z: float, shut: bool) -> void:
	var w := func(x0: float, x1: float, y0: float, y1: float, y2: float, kind: float, c: Color) -> void:      # y1 at x0, y2 at x1: the top of a mouth is round
		m.quad(&"stone", P, [Vector3(x0, y0, z), Vector3(x1, y1, z), Vector3(x1, y2, z), Vector3(x0, y2, z)], [Vector2(y0, x0), Vector2(y1, x1), Vector2(y2, x1), Vector2(y2, x0)], c, Vector2(kind, (y0 + y2) * 0.5))
	for side: float in [1.0, -1.0]:
		w.call(side * Sewers.HALF, side * Sewers.ARM, 0.0, 0.0, 0.45, 1.0, STONE_C)
		w.call(side * Sewers.HALF, side * Sewers.ARM, 0.45, 0.45, Sewers.HIGH, 1.0, STONE_C)
	if shut:
		w.call(-Sewers.HALF, Sewers.HALF, -Sewers.LOW, -Sewers.LOW, 0.45, 0.0, BRICK)
		w.call(-Sewers.HALF, Sewers.HALF, 0.45, 0.45, Sewers.HIGH, 0.0, BRICK)
		return
	var arch := _vault()
	for i in arch.size() - 1:
		w.call(arch[i].x, arch[i + 1].x, arch[i].y, arch[i + 1].y, Sewers.HIGH, 1.0, STONE_C)


## Under a crossing: concrete, an arm to each side with bars before it, where the drain of the other street comes in.
static func _chamber(m: Merge, r: Dictionary, s: Array, a: float, end: float, dice: RandomNumberGenerator) -> void:
	var z := float(s[0]) - a
	for k: float in [-1.0, 1.0]:
		if z + k * Sewers.STUB >= -0.001 and z + k * Sewers.STUB < end - a + 0.001:
			_across(m, z + k * (Sewers.STUB - 0.004), k < 0.0 and s == r.stops[0] or k > 0.0 and s == r.stops[-1] and not r.has("mouth"))
	if z < 0.0 or z >= end - a:
		return
	for side: float in [-1.0, 1.0]:
		for i in 17:
			_iron(m, Vector3(0.035, Sewers.HIGH, 0.035), Vector3(side * 3.7, Sewers.HIGH * 0.5, z - 1.84 + 0.23 * i), IRON)
		for y: float in [0.3, 1.2, 2.05]:
			_iron(m, Vector3(0.05, 0.06, 3.8), Vector3(side * 3.7, y, z), IRON)
	_lamp(m, Vector3(0.0, Sewers.HIGH - 0.12, z), true)
	var bed := Sewers.camp(r, (r.stops as Array).find(s))
	if bed != 0:
		_camp(m, bed, z, dice)
	# Things that got stuck here.
	for i in dice.randi_range(3, 7):
		var side := 1.0 if dice.randf() < 0.5 else -1.0
		var at := Vector3(side * dice.randf_range(2.9, 3.55), 0.05, z + dice.randf_range(-1.6, 1.6))
		var c: Color = [Color(0.3, 0.29, 0.26), Color(0.07, 0.13, 0.08), Color(0.28, 0.06, 0.04), Color(0.1, 0.13, 0.2), Color(0.2, 0.14, 0.08)][dice.randi() % 5]
		var size: Vector3 = [Vector3(0.07, 0.07, 0.24), Vector3(0.32, 0.05, 0.24), Vector3(0.12, 0.1, 0.12), Vector3(0.6, 0.06, 0.09)][dice.randi() % 4]
		m.box(&"stone", P, size, Transform3D(Basis.from_euler(Vector3(0, dice.randf() * TAU, dice.randf_range(-0.2, 0.2))), at + Vector3.UP * size.y * 0.5), c, Vector2(4.0, 1.0))


## Somebody lives here (src/world/stands.gd): a bed, a crate with a stove and a pot, a bucket to sit on, what they have in a cart, a line with washing.
static func _camp(m: Merge, side: float, z: float, dice: RandomNumberGenerator) -> void:
	var put := func(size: Vector3, at: Vector3, yaw: float, c: Color) -> void:
		m.box(&"stone", P, size, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x * side, at.y + 0.04, z + at.z)), c, Vector2(4.0, 1.0))
	put.call(Vector3(0.85, 0.03, 1.9), Vector3(3.1, 0.015, 0.75), 0.05, Color(0.27, 0.2, 0.12))
	put.call(Vector3(0.72, 0.14, 1.78), Vector3(3.12, 0.1, 0.75), 0.03, Color(0.3, 0.3, 0.27))
	put.call(Vector3(0.76, 0.05, 1.15), Vector3(3.11, 0.18, 0.95), 0.07, [Color(0.05, 0.09, 0.16), Color(0.2, 0.05, 0.05), Color(0.07, 0.12, 0.07)][dice.randi() % 3])
	put.call(Vector3(0.5, 0.11, 0.3), Vector3(3.1, 0.2, 0.08), -0.1, Color(0.34, 0.32, 0.28))
	put.call(Vector3(0.36, 0.3, 0.36), Vector3(3.3, 0.15, -0.65), 0.3, Color(0.22, 0.15, 0.08))
	put.call(Vector3(0.05, 0.12, 0.05), Vector3(3.33, 0.36, -0.7), 0.0, Color(0.5, 0.47, 0.38))
	_drum(m, Vector3(2.62 * side, 0.05, z - 0.55), 0.13, 0.155, 0.36, Color(0.32, 0.13, 0.05))      # the bucket, upside down is how one sits best
	put.call(Vector3(0.42, 0.30, 0.34), Vector3(2.02, 0.15, -1.12), 0.1, Color(0.24, 0.17, 0.09))      # crate, stove, pot
	_drum(m, Vector3(2.02 * side, 0.34, z - 1.12), 0.12, 0.12, 0.05, Color(0.06, 0.07, 0.07))
	_drum(m, Vector3(2.02 * side, 0.41, z - 1.12), 0.115, 0.115, 0.14, Color(0.30, 0.31, 0.32))
	_drum(m, Vector3(2.02 * side, 0.55, z - 1.12), 0.125, 0.10, 0.018, Color(0.22, 0.23, 0.24))
	_drum(m, Vector3(2.02 * side, 0.568, z - 1.12), 0.018, 0.022, 0.025, Color(0.03, 0.03, 0.03))
	for q: float in [-1.0, 1.0]:
		put.call(Vector3(0.05, 0.012, 0.06), Vector3(2.02 + q * 0.13, 0.45, -1.12), 0.0, Color(0.05, 0.05, 0.05))
	var cart := Vector3(3.05, 0.0, -1.5)
	for i in 7:
		put.call(Vector3(0.012, 0.34, 0.012), cart + Vector3(-0.42 + i * 0.14, 0.66, 0.24), 0.0, Color(0.42, 0.43, 0.44))
		put.call(Vector3(0.012, 0.34, 0.012), cart + Vector3(-0.42 + i * 0.14, 0.66, -0.24), 0.0, Color(0.42, 0.43, 0.44))
	for y: float in [0.49, 0.83]:
		for q: float in [-0.24, 0.24]:
			put.call(Vector3(0.86, 0.018, 0.018), cart + Vector3(0, y, q), 0.0, Color(0.42, 0.43, 0.44))
		for q: float in [-0.42, 0.42]:
			put.call(Vector3(0.018, 0.018, 0.5), cart + Vector3(q, y, 0), 0.0, Color(0.42, 0.43, 0.44))
	for q: Vector2 in [Vector2(-0.34, -0.2), Vector2(0.34, -0.2), Vector2(-0.34, 0.2), Vector2(0.34, 0.2)]:
		put.call(Vector3(0.02, 0.4, 0.02), cart + Vector3(q.x, 0.28, q.y), 0.0, Color(0.36, 0.37, 0.38))
		put.call(Vector3(0.1, 0.1, 0.03), cart + Vector3(q.x, 0.05, q.y), 0.0, Color(0.03, 0.03, 0.03))
	put.call(Vector3(0.62, 0.36, 0.4), cart + Vector3(0.05, 0.70, 0), 0.12, Color(0.04, 0.05, 0.05))      # full of bags
	put.call(Vector3(0.34, 0.26, 0.3), cart + Vector3(-0.2, 0.95, 0.04), -0.3, Color(0.10, 0.16, 0.22))
	put.call(Vector3(1.9, 0.008, 0.008), Vector3(2.7, 1.86, 1.72), 0.0, Color(0.5, 0.48, 0.42))      # washing
	for i in 4:
		put.call(Vector3(0.30 - 0.05 * (i % 2), 0.46 - 0.12 * (i % 3), 0.012), Vector3(2.0 + i * 0.44, 1.63 + 0.06 * (i % 3), 1.72), 0.0, [Color(0.30, 0.30, 0.28), Color(0.10, 0.14, 0.22), Color(0.26, 0.07, 0.05), Color(0.16, 0.18, 0.12)][i])
	for i in 4:
		put.call(Vector3(0.066, 0.11, 0.066), Vector3(dice.randf_range(2.3, 3.4), 0.055, dice.randf_range(-1.5, -0.95)), dice.randf(), [Color(0.35, 0.35, 0.36), Color(0.3, 0.05, 0.04), Color(0.06, 0.16, 0.1)][dice.randi() % 3])


## Something round that stands there: at = its foot, r0 there and r1 on top.
static func _drum(m: Merge, at: Vector3, r0: float, r1: float, high: float, c: Color) -> void:
	const N := 12
	var info := Vector2(4.0, 1.0)
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	for i in N:
		var a := Vector3(cos(TAU * i / N), 0, sin(TAU * i / N))
		var b := Vector3(cos(TAU * (i + 1) / N), 0, sin(TAU * (i + 1) / N))
		var up := Vector3.UP * high
		m.quad(&"stone", P, [at + a * r0, at + a * r1 + up, at + b * r1 + up, at + b * r0], none, c, info)
		m.quad(&"stone", P, [at + up, at + b * r1 + up, at + a * r1 + up, at + up], none, c * 0.85, info)


static func _iron(m: Merge, size: Vector3, at: Vector3, c: Color) -> void:
	m.box(&"stone", P, size, Transform3D(Basis(), at), c, Vector2(3.0, 9.0))


## Up to the street: brick, rungs, and what comes through the holes of the cover.
static func _shaft(m: Merge, l: Array, a: float) -> void:
	var side := float(l[1])
	var z := float(l[0]) - a
	var x0 := side * SHAFT_IN
	var x1 := side * Sewers.HALF
	var top := Sewers.DEEP - 0.04
	var w := func(p: Vector3, q: Vector3, low_p: float, low_q: float) -> void:
		m.quad(&"stone", P, [Vector3(p.x, low_p, p.z), Vector3(q.x, low_q, q.z), Vector3(q.x, top, q.z), Vector3(p.x, top, p.z)], [Vector2(low_p, p.x + p.z), Vector2(low_q, q.x + q.z), Vector2(top, q.x + q.z), Vector2(top, p.x + p.z)], BRICK, Vector2(0.0, 3.0))
	w.call(Vector3(x1, 0, z - SHAFT), Vector3(x1, 0, z + SHAFT), Sewers.SPRING, Sewers.SPRING)
	w.call(Vector3(x0, 0, z - SHAFT), Vector3(x0, 0, z + SHAFT), 2.12, 2.12)
	for k: float in [-SHAFT, SHAFT]:
		var arch := _vault()
		for i in arch.size() - 1:
			if (arch[i].x + arch[i + 1].x) * 0.5 * side > SHAFT_IN:
				w.call(Vector3(arch[i].x, 0, z + k), Vector3(arch[i + 1].x, 0, z + k), arch[i].y, arch[i + 1].y)
	m.box(&"dead", P, Vector3(Sewers.HALF - SHAFT_IN, 0.02, SHAFT * 2.0), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, top, z)), Color.WHITE)
	for h: Vector2 in [Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2)]:
		m.box(&"day", P, Vector3(0.03, 0.01, 0.03), Transform3D(Basis(), Vector3(side * (Sewers.HALF - 0.45) + h.x, top - 0.014, z + h.y)), Color.WHITE)
	var y := 0.3
	while y < top - 0.2:
		_iron(m, Vector3(0.03, 0.03, 0.42), Vector3(x1 - side * 0.13, y, z), Color(0.34, 0.27, 0.07))
		for k: float in [-0.2, 0.2]:
			_iron(m, Vector3(0.13, 0.03, 0.03), Vector3(x1 - side * 0.065, y, z + k), IRON)
		y += 0.32


## What runs along the walls, and what comes out of them.
static func _pipes(m: Merge, r: Dictionary, a: float, end: float, dice: RandomNumberGenerator) -> void:
	var runs: Array = []               # the stretches between the chambers
	var from := a
	for s: Array in r.stops:
		if float(s[0]) + Sewers.STUB <= a or float(s[0]) - Sewers.STUB >= end:
			continue
		if float(s[0]) - Sewers.STUB > from:
			runs.append([from, float(s[0]) - Sewers.STUB])
		from = float(s[0]) + Sewers.STUB
	if from < end:
		runs.append([from, end])
	var clear := func(z: float, room: float) -> bool:
		for l: Array in r.lids:
			if absf(float(l[0]) - a - z) < room:
				return false
		for d: Dictionary in r.get("doors", []):
			if absf(float(d.z) - a - z) < room + 0.3:
				return false
		return true
	for run: Array in runs:
		var z0 := float(run[0]) - a
		var z1 := float(run[1]) - a
		# Two cables in brackets, up where the vault begins, on the side without ladders; an old gas pipe on the other, in pieces.
		var at := z0
		for d: Dictionary in Sewers.doors_in(r, float(run[0]), float(run[1]), -1.0) + [{"z": z1 + a + NICHE}]:      # around a door they go through the wall
			var to := float(d.z) - a - NICHE
			for k in 2 if to > at else 0:
				_iron(m, Vector3(0.035, 0.035, to - at), Vector3(-1.5 + 0.03 * k, 1.34 - 0.07 * k, (at + to) * 0.5), Color(0.035, 0.035, 0.04))
			at = float(d.z) - a + NICHE
		var z := ceilf(z0 / 3.0) * 3.0
		while z < z1:
			if clear.call(z, 0.7):
				_iron(m, Vector3(0.12, 0.2, 0.04), Vector3(-1.54, 1.3, z), IRON)
			z += 3.0
	for i in dice.randi_range(3, 6):
		var z := dice.randf_range(1.0, end - a - 1.0)
		var side := 1.0 if dice.randf() < 0.5 else -1.0
		if not clear.call(z, 1.3) or not runs.any(func(q: Array) -> bool: return z + a > float(q[0]) + 0.6 and z + a < float(q[1]) - 0.6):
			continue
		var big := dice.randf_range(0.12, 0.24)
		var y := dice.randf_range(0.3, 0.75)
		_mouth(m, Vector3(side * Sewers.HALF, y, z), side, big)
		# What comes out of it stained the wall and the walkway.
		m.box(&"stone", P, Vector3(0.006, y - big * 0.6, big * 1.1), Transform3D(Basis(), Vector3(side * (Sewers.HALF - 0.004), (y - big * 0.6) * 0.5, z)), Color(0.06, 0.055, 0.03), Vector2(2.0, 1.0))
		m.box(&"stone", P, Vector3(Sewers.HALF - Sewers.GUTTER, 0.006, big * 1.6), Transform3D(Basis(), Vector3(side * (Sewers.HALF + Sewers.GUTTER) * 0.5, 0.014, z)), Color(0.05, 0.05, 0.035), Vector2(2.0, 1.0))
	# Roots of the street trees come through the joints.
	for i in dice.randi_range(0, 3):
		var z := dice.randf_range(1.0, end - a - 1.0)
		if not runs.any(func(q: Array) -> bool: return z + a > float(q[0]) + 0.6 and z + a < float(q[1]) - 0.6):
			continue
		var x := dice.randf_range(-0.8, 0.8)
		var top := Sewers.SPRING + sqrt(1.0 - x * x / (Sewers.HALF * Sewers.HALF)) * (Sewers.HIGH - Sewers.SPRING)
		for k in dice.randi_range(4, 9):
			var long := dice.randf_range(0.12, 0.5)
			m.box(&"stone", P, Vector3(0.012, long, 0.012), Transform3D(Basis.from_euler(Vector3(dice.randf_range(-0.3, 0.3), 0, dice.randf_range(-0.3, 0.3))), Vector3(x + dice.randf_range(-0.14, 0.14), top - long * 0.45, z + dice.randf_range(-0.3, 0.3))), Color(0.1, 0.065, 0.035), Vector2(4.0, 1.0))


## The end of a pipe in the wall.
static func _mouth(m: Merge, at: Vector3, side: float, r: float) -> void:
	var out := -side * 0.09
	for i in 14:
		var p := Vector3(0, sin(TAU * i / 14.0), cos(TAU * i / 14.0))
		var q := Vector3(0, sin(TAU * (i + 1) / 14.0), cos(TAU * (i + 1) / 14.0))
		var o := Vector3(out, 0, 0)
		var uv: Array[Vector2] = [Vector2(0, i * 0.1), Vector2(0.1, i * 0.1), Vector2(0.1, i * 0.1 + 0.1), Vector2(0, i * 0.1 + 0.1)]
		m.quad(&"stone", P, [at + p * r, at + o + p * r, at + o + q * r, at + q * r], uv, STONE_C, Vector2(1.0, 1.0))
		m.quad(&"stone", P, [at + o + p * r, at + o + p * r * 0.82, at + o + q * r * 0.82, at + o + q * r], uv, STONE_C, Vector2(1.0, 1.0))
		m.tri(&"dead", P, [at + o * 0.4, at + o * 0.4 + p * r * 0.83, at + o * 0.4 + q * r * 0.83], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Color.WHITE)


static func _lamp(m: Merge, at: Vector3, on: bool) -> void:
	m.box(&"glow" if on else &"dead", P, Vector3(0.09, 0.13, 0.09), Transform3D(Basis(), at), Color.WHITE)
	_iron(m, Vector3(0.14, 0.03, 0.14), at + Vector3.UP * 0.08, IRON)
	for k: Vector3 in [Vector3(0.065, 0, 0.065), Vector3(-0.065, 0, 0.065), Vector3(0.065, 0, -0.065), Vector3(-0.065, 0, -0.065)]:
		_iron(m, Vector3(0.012, 0.16, 0.012), at + k, IRON)
	_iron(m, Vector3(0.14, 0.012, 0.14), at + Vector3.DOWN * 0.075, IRON)
	_iron(m, Vector3(0.4, 0.03, 0.03), at + Vector3(signf(at.x) * 0.2, 0.1, 0), IRON)


# ---------------------------------------------------------------------------------------------------------------- light
func _shine(eye: Vector3, w: Weather) -> void:
	for l in _lamps:
		l.visible = false
	_beam.visible = false
	if _row < 0:
		return
	var r: Dictionary = sewers.list[_row]
	var list: Array = []
	var here := roundi((eye.z - 6.0 - Sewers.z0(r)) / Sewers.LAMPS)
	for k in range(here - 6, here + 7):
		var at := Sewers.lamp(r, k)
		if k >= 0 and at.z < Sewers.z1(r) - 0.01 and Sewers.burns(r, k):
			list.append([absf(at.z - eye.z), at])
	for k in (r.stops as Array).size():
		var at := ceiling(r, k)
		if absf(at.z - eye.z) < SHOWN:
			list.append([absf(at.z - eye.z), at])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(list.size(), MOST):
		var at: Vector3 = list[i][1]
		_lamps[i].position = world.from_world(at.x - signf(at.x - float(r.x)) * 0.25, at.y - 0.1, at.z)
		_lamps[i].light_energy = 3.6 * (1.0 - smoothstep(55.0, SHOWN, float(list[i][0])))
		_lamps[i].visible = true
	# Day falls through the holes of the closest cover, and through all of it while it lies open.
	var best := -1
	for k in (r.lids as Array).size():
		if best < 0 or absf(float(r.lids[k][0]) - eye.z) < absf(float(r.lids[best][0]) - eye.z):
			best = k
	var p := Sewers.hole(r, best)
	var bright: float = w.daylight
	_day.albedo_color = Color(0.02, 0.022, 0.03).lerp(Color(0.85, 0.9, 1.0), bright)
	_beam.position = world.from_world(p.x, p.y - 0.15, p.z)
	var open: float = _covers[Vector2i(_row, best)].open if _covers.has(Vector2i(_row, best)) else 0.0
	_beam.light_color = Color(0.8, 0.88, 1.0)
	_beam.light_energy = lerpf(0.15, 1.6 + 5.0 * open, bright)
	_beam.visible = true


# ---------------------------------------------------------------------------------------------------------------- rats
static func _rat() -> Node3D:
	var n := Node3D.new()
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.07, 0.058, 0.05)
	fur.roughness = 0.9
	var pink := StandardMaterial3D.new()
	pink.albedo_color = Color(0.3, 0.17, 0.14)
	for b: Array in [[Vector3(0.075, 0.075, 0.17), Vector3(0, 0.045, 0.01), fur], [Vector3(0.052, 0.05, 0.085), Vector3(0, 0.048, -0.105), fur], [Vector3(0.022, 0.028, 0.012), Vector3(0.02, 0.08, -0.085), pink],
			[Vector3(0.022, 0.028, 0.012), Vector3(-0.02, 0.08, -0.085), pink], [Vector3(0.012, 0.012, 0.18), Vector3(0, 0.024, 0.17), pink]]:
		var i := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 10
		s.rings = 5
		i.mesh = s
		i.scale = b[0]
		i.position = b[1]
		i.material_override = b[2]
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(i)
	return n


func _rats_away() -> void:
	for t in _rats:
		t.node.queue_free()
	_rats.clear()


## They sit about on the walkways and run from whoever comes close, along the wall. Only looks, everybody has their own.
func _scurry(delta: float, r: Dictionary, eye: Vector3) -> void:
	var a := Sewers.z0(r) + 1.0
	var b := Sewers.z1(r) - 1.0
	while _rats.size() < RATS:
		var t := Rat.new()
		t.node = _rat()
		t.side = 1.0 if randf() < 0.5 else -1.0
		t.z = clampf(eye.z + (1.0 if randf() < 0.5 else -1.0) * randf_range(9.0, 34.0), a, b)
		t.to = t.z
		add_child(t.node)
		_rats.append(t)
	for t in _rats:
		var off := t.z - eye.z
		if absf(off) > 45.0:
			t.z = clampf(eye.z - signf(off) * randf_range(18.0, 34.0), a, b)
			t.to = t.z
		elif absf(off) < 5.0 and absf(t.to - eye.z) < 9.0:
			t.to = clampf(eye.z + (signf(off) if off != 0.0 else 1.0) * randf_range(12.0, 26.0), a, b)
			t.fast = randf_range(3.0, 4.6)
		elif t.z == t.to:
			t.rest -= delta
			if t.rest <= 0.0:
				t.rest = randf_range(0.6, 5.0)
				t.to = clampf(t.z + randf_range(-1.6, 1.6), a, b)
				t.fast = randf_range(0.5, 1.1)
		var was := t.z
		t.z = move_toward(t.z, t.to, t.fast * delta)
		var run := t.z != was
		t.node.position = world.from_world(float(r.x) + t.side * (Sewers.HALF - 0.13), float(r.y) + 0.02 + (absf(sin(t.z * 26.0)) * 0.018 if run else 0.0), t.z)
		if run:
			t.node.rotation.y = lerp_angle(t.node.rotation.y, 0.0 if t.to < was else PI, minf(delta * 14.0, 1.0))
