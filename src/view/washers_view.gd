extends Node3D
## The doors of the machines in a laundry (src/economy/washers.gd), what goes round behind the ones that run, the lamp over
## them, the hum of the nearest one and the bell when a load is done.

const Kit := preload("res://src/render/kit_models.gd")
const Origin := preload("res://src/world/origin.gd")
const Washers := preload("res://src/economy/washers.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const RADIUS := 0.16               # m, of the glass
const FAR := 26.0
const CLOTH := [Color(0.7, 0.7, 0.66), Color(0.12, 0.2, 0.42), Color(0.4, 0.07, 0.08), Color(0.08, 0.08, 0.09), Color(0.55, 0.45, 0.25), Color(0.1, 0.32, 0.22)]

class Machine:
	var node: Node3D               # where its door is
	var turns: Node3D = null       # what goes round
	var lamp: MeshInstance3D = null
	var kind := -1                 # what is in there, as looks

var world: Origin
var washers: Washers
var _shops: Dictionary = {}        # Place -> {node, all: [Machine, ...]}
var _ring := TorusMesh.new()
var _pane := CylinderMesh.new()
var _hole := CylinderMesh.new()
var _cloth := StandardMaterial3D.new()
var _dot := BoxMesh.new()
var _mats: Dictionary = {}
var _hum: AudioStreamPlayer3D
var _bell: AudioStreamPlayer3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ring.inner_radius = RADIUS - 0.012
	_ring.outer_radius = RADIUS + 0.03
	_ring.rings = 14
	_ring.ring_segments = 5
	_ring.material = _mat(Color(0.62, 0.64, 0.66), 0.0, 1.0)
	_pane.top_radius = RADIUS
	_pane.bottom_radius = RADIUS
	_pane.height = 0.006
	_pane.radial_segments = 14
	_pane.rings = 0
	_hole.top_radius = RADIUS + 0.01
	_hole.bottom_radius = RADIUS + 0.01
	_hole.height = 0.004
	_hole.radial_segments = 14
	_hole.rings = 0
	_hole.material = _mat(Color(0.02, 0.02, 0.025))
	_cloth.vertex_color_use_as_albedo = true
	_cloth.roughness = 0.9
	_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dot.size = Vector3(0.05, 0.02, 0.01)
	_hum = _speaker(Locks._wav(1.0, func(t: float, d: RandomNumberGenerator) -> float: return sin(t * TAU * 56.0) * 0.3 + sin(t * TAU * 112.0) * 0.12 + sin(t * TAU * 2.0) * sin(t * TAU * 88.0) * 0.2 + d.randf_range(-0.05, 0.05)), 1.2, 14.0)
	(_hum.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	(_hum.stream as AudioStreamWAV).loop_end = int(Locks.RATE)
	_bell = _speaker(Locks._wav(0.9, func(t: float, _d: RandomNumberGenerator) -> float: return (sin(t * TAU * 1320.0) + 0.5 * sin(t * TAU * 1984.0)) * 0.3 * exp(-fmod(t, 0.3) * 14.0)), 2.0, 22.0)
	washers.rang.connect(func(at: Vector3) -> void:
		_bell.position = world.from_world(at.x, at.y, at.z)
		_bell.play())
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for p: Vault.Place in _shops:
			_stand(p))


func _speaker(of: AudioStream, unit: float, far: float) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.stream = of
	s.bus = &"SFX"
	s.unit_size = unit
	s.max_distance = far
	add_child(s)
	return s


func _mat(c: Color, glow: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var key := [c, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = metal * 0.6
		m.roughness = 0.35 if metal > 0.0 else 0.85
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]


func _part(to: Node3D, mesh: Mesh, at: Vector3, m: Material, turn := Basis()) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.visibility_range_end = FAR
	i.transform = Transform3D(turn, at)
	to.add_child(i)
	return i


func _stand(p: Vault.Place) -> void:
	(_shops[p].node as Node3D).transform = Transform3D(Basis(Vector3.UP, p.room.yaw), world.from_world(p.room.at.x, p.room.at.y, p.room.at.z))


## All the doors of one shop.
func _open(p: Vault.Place) -> void:
	var node := Node3D.new()
	add_child(node)
	var all: Array = []
	var rings := MultiMesh.new()
	rings.transform_format = MultiMesh.TRANSFORM_3D
	rings.mesh = _ring
	rings.instance_count = Washers.of(p).size()
	var up := Basis(Vector3.RIGHT, PI * 0.5)
	for d: Array in Washers.of(p):
		var m := Machine.new()
		m.node = Node3D.new()
		m.node.transform = Transform3D(Basis(Vector3.UP, float(d[3])), Vector3(d[0], d[1], d[2]))
		node.add_child(m.node)
		rings.set_instance_transform(all.size(), m.node.transform * Transform3D(up, Vector3(0, 0, 0.012)))
		all.append(m)
	var holes := MultiMesh.new()
	holes.transform_format = MultiMesh.TRANSFORM_3D
	holes.mesh = _hole
	holes.instance_count = all.size()
	for i in all.size():
		holes.set_instance_transform(i, rings.get_instance_transform(i) * Transform3D(Basis(), Vector3(0, -0.008, 0)))
	for x: MultiMesh in [rings, holes] if Kit.count("furniture", "washer_open") == 0 else []:      # the model has its own
		var many := MultiMeshInstance3D.new()
		many.multimesh = x
		many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		many.visibility_range_end = FAR + 12.0
		node.add_child(many)
	_shops[p] = {"node": node, "all": all}
	_stand(p)


## What is behind that glass, as one number: -1 nothing, else what it is, how red, and whether it is done.
func _looks(p: Vault.Place, k: int) -> int:
	var d: Washers.Drum = washers.drums.get(p.i * 64 + k)
	if d != null:
		return 100 + d.what * 2 + int(d.t <= 0.0) + roundi(d.how * 9.0) * 10
	return absi(hash([p.id, k, int(Clock.game_s / 3600.0)])) % 90 if washers.busy(p, k) else -1


func _fill(m: Machine, kind: int) -> void:
	if m.turns != null:
		m.turns.queue_free()
		m.turns = null
	var was := m.kind
	m.kind = kind
	if m.lamp != null:
		m.lamp.queue_free()
		m.lamp = null
	if kind < 0:
		return
	m.lamp = _part(m.node, _dot, Vector3(0.24, 0.365, 0.012), _mat(Color(0.1, 0.9, 0.2), 2.0) if kind >= 100 and kind % 2 == 1 else _mat(Color(1.0, 0.35, 0.05), 1.6))
	m.turns = Node3D.new()
	m.turns.position.z = 0.008
	m.node.add_child(m.turns)
	var dice := RandomNumberGenerator.new()
	dice.seed = kind + was
	var red := float((kind - 100) / 10) / 9.0 if kind >= 100 else 0.0
	var bills := kind >= 100 and (kind % 10) / 2 == Washers.Load.BILLS
	var rags := SurfaceTool.new()
	rags.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (11 if bills else 6):
		var a := i * TAU / (11.0 if bills else 6.0) + dice.randf_range(-0.3, 0.3)
		var c: Color = CLOTH[dice.randi() % CLOTH.size()] if kind < 100 else (Color(0.3, 0.38, 0.27) if bills else Color(0.2, 0.22, 0.26))
		c = c.lerp(Color(0.5, 0.02, 0.08), red * dice.randf_range(0.2, 0.7) * (0.35 if kind % 2 == 1 and bills else 1.0))
		var r := dice.randf_range(0.04, RADIUS - 0.055)
		var size := Vector2(0.036, 0.018) if bills else Vector2(dice.randf_range(0.045, 0.075), dice.randf_range(0.028, 0.05))
		var at := Vector3(cos(a) * r, sin(a) * r, dice.randf_range(0.0, 0.006))
		var turn := Basis(Vector3.BACK, dice.randf() * TAU)
		for v: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			rags.set_color(c * dice.randf_range(0.8, 1.1))
			rags.set_normal(Vector3.BACK)
			rags.add_vertex(at + turn * Vector3(v.x * size.x, v.y * size.y, 0.0))
	_part(m.turns, rags.commit(), Vector3.ZERO, _cloth)
	var water := Color(0.55, 0.72, 0.8, 0.16).lerp(Color(0.55, 0.01, 0.07, 0.6), 0.0 if kind % 2 == 1 and kind >= 100 else red)
	var pane := _part(m.turns, _pane, Vector3(0, 0, 0.012), _mat(water), Basis(Vector3.RIGHT, PI * 0.5))
	pane.sorting_offset = 0.1


func _process(delta: float) -> void:
	var t0 := Cost.begin()
	var hears: Vector3 = washers.vault.players.mine().at() if washers.vault.players.mine() != null else Vector3.ZERO
	var best := INF
	for i in washers.vault.holdup.active:
		var p := washers.vault.all[i]
		if Washers.of(p).is_empty():
			continue
		if not _shops.has(p):
			_open(p)
			continue
		if p.room.off(hears) > FAR:
			continue
		var all: Array = _shops[p].all
		for k in all.size():
			var m: Machine = all[k]
			var kind := _looks(p, k)
			if kind != m.kind:
				_fill(m, kind)
			if kind >= 0 and (kind < 100 or kind % 2 == 0):
				# To and fro, with a rest in between, each in its own time.
				var s := fmod(Clock.play_s + k * 3.7, 14.0)
				var pace := smoothstep(0.0, 1.2, s) * smoothstep(6.4, 5.4, s) - smoothstep(7.0, 8.2, s) * smoothstep(13.4, 12.4, s)
				m.turns.rotate_z(pace * delta * 5.2)
				var at := Washers.where(p, k)
				var off := at.distance_squared_to(hears)
				if off < best:
					best = off
					_hum.position = world.from_world(at.x, at.y, at.z)
	if best < 200.0 and not _hum.playing:
		_hum.play()
	elif best >= 200.0 and _hum.playing:
		_hum.stop()
	for p: Vault.Place in _shops.keys():
		if not washers.vault.holdup.active.has(p.i):
			(_shops[p].node as Node).queue_free()
			_shops.erase(p)
	Cost.end(&"washers_view", t0)
