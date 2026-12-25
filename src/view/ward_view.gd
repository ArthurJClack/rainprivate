extends Node3D
## What makes a bed in a hospital (src/pop/ward.gd) look slept in: a blanket over whoever lies in it, and the beep of the
## nearest one's monitor. Every machine sees for itself who lies where, so nobody has to be told.

const Origin := preload("res://src/world/origin.gd")
const Ward := preload("res://src/pop/ward.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Person := preload("res://src/view/person.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const EVERY := 0.4                 # s between two looks at who is there
const FAR := 40.0                  # m
const ACROSS := 0.8                # m from the middle of a bed: still in it
const WIDE := 0.9
const LONG := 1.34

var world: Origin
var ward: Ward
var shown := 0                     # blankets, for tests
var _wards: Dictionary = {}        # Place -> MultiMeshInstance3D
var _cover: ArrayMesh
var _beep: AudioStreamPlayer3D
var _wait := 0.0
var _next := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cover = _blanket()
	_beep = AudioStreamPlayer3D.new()
	_beep.stream = Locks._wav(0.12, func(t: float, _d: RandomNumberGenerator) -> float: return sin(t * TAU * 988.0) * 0.16 * minf(t * 200.0, 1.0) * clampf((0.1 - t) * 60.0, 0.0, 1.0))
	_beep.bus = &"SFX"
	_beep.unit_size = 1.1
	_beep.max_distance = 11.0
	add_child(_beep)
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for p: Vault.Place in _wards:
			_stand(p))


## Pulled up to the chest, over a body: high in the middle, down at the sides, with the feet under it. Head at -z.
func _blanket() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 10
	var nz := 14
	var at := func(i: int, j: int) -> Vector3:
		var x := float(i) / nx * 2.0 - 1.0
		var z := float(j) / nz
		var body := (1.0 - smoothstep(0.5 - 0.15 * z, 0.93, absf(x))) * (0.35 - 0.05 * smoothstep(0.2, 0.7, z) + 0.15 * exp(-pow((z - 0.76) * 7.0, 2.0)))
		var fold := 0.012 * sin(x * 7.0 + z * 9.0) + 0.008 * sin(z * 31.0 + x * 3.0)
		return Vector3(x * WIDE * 0.5 * (1.0 + 0.06 * absf(x)), body + fold - 0.13 * smoothstep(0.82, 1.0, absf(x)), z * LONG)
	for j in nz:
		for i in nx:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				s.set_color(Color(0.66, 0.68, 0.68) if j == 0 else Color(0.26, 0.4, 0.5))      # the sheet, turned over
				s.set_smooth_group(0)
				s.add_vertex(at.call(i + c.x, j + c.y))
	s.index()
	s.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.set_material(m)
	return s.commit()


func _stand(p: Vault.Place) -> void:
	(_wards[p] as Node3D).transform = Transform3D(Basis(Vector3.UP, p.room.yaw), world.from_world(p.room.at.x, p.room.at.y, p.room.at.z))


## Which of its beds somebody lies in.
func _taken(p: Vault.Place) -> Array:
	var list: Array = p.room.row.get("beds", [])
	var spots: Array = list.map(func(b: Dictionary) -> Vector3: return p.room.spot(b.at))
	var out := {}
	for id: int in Game.people.ids():
		var x := Game.people.extra(id)
		if x.size() != Players.LOOKS or x[3] & 15 != Body.Mode.DOWN or x[5] & 15 != Person.MORE:
			continue
		var q := Game.people.position(id, Clock.tick_count)
		var at := Vector3(q[0], q[1], q[2])
		if at.y < p.room.at.y + 0.35 or not p.room.holds(at):
			continue                       # on the floor
		for k in spots.size():
			if Vector2(at.x - spots[k].x, at.z - spots[k].z).length() < ACROSS:
				out[k] = true
	return out.keys()


func _process(delta: float) -> void:
	_wait -= delta
	_next -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var t0 := Cost.begin()
	var mine := ward.players.mine()
	var least := INF
	shown = 0
	for p in ward.places:
		var near := mine != null and p.room.ready and p.room.off(mine.at()) < FAR
		if not near:
			if _wards.has(p):
				_wards[p].queue_free()
				_wards.erase(p)
			continue
		if not _wards.has(p):
			var many := MultiMeshInstance3D.new()
			many.multimesh = MultiMesh.new()
			many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			many.multimesh.mesh = _cover
			many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(many)
			_wards[p] = many
			_stand(p)
		var beds := _taken(p)
		var mm: MultiMesh = (_wards[p] as MultiMeshInstance3D).multimesh
		if mm.instance_count != beds.size():
			mm.instance_count = beds.size()
		shown += beds.size()
		for i in beds.size():
			var b: Dictionary = p.room.row.beds[beds[i]]
			var turn := Basis(Vector3.UP, float(b.face))       # whoever lies there looks that way, feet first
			var at := Vector3(float(b.at[0]), 0.6, float(b.at[1]))
			mm.set_instance_transform(i, Transform3D(turn * Basis(Vector3.UP, PI), at + turn * Vector3(0, 0, LONG * 0.5 - 0.42)))
			var d := p.room.spot(b.at).distance_to(mine.at())
			if d < least:
				least = d
				var w := p.room.spot(b.at) + Vector3.UP
				_beep.position = world.from_world(w.x, w.y, w.z)
	if least < 10.0 and _next <= 0.0:
		_next = 1.15
		_beep.play()
	Cost.end(&"ward_view", t0)
