extends Node3D
## The doors in the bars of the jail (src/pop/jail.gd): shut as a rule. When the host says that one opens it swings out, stays
## open for a moment and falls shut again, and one hears both. The rest of a cell is part of the room (`cell` in pieces.json).

const Origin := preload("res://src/world/origin.gd")
const Jail := preload("res://src/pop/jail.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Cost := preload("res://src/core/cost.gd")
const HIGH := 1.98
const WIDE := 0.78
const FAR := 45.0                  # m
const OPEN := 1.75                 # rad
const SWING := 0.55                # s
const STAYS := 3.2                 # s

var world: Origin
var jail: Jail
var doors: Array[Node3D] = []      # one a cell, while somebody is near
var _going: Dictionary = {}        # cell -> s since it opened
var _mesh: ArrayMesh
var _voices: Array[AudioStreamPlayer3D] = []
var _clank: AudioStreamWAV
var _slam: AudioStreamWAV


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mesh = _door()
	_clank = Locks._wav(0.5, func(t: float, d: RandomNumberGenerator) -> float:
		return _ring(t, 520.0, 13.0) * 0.4 + (d.randf() - 0.5) * exp(-t * 120.0) * 0.7 + (_ring(t - 0.11, 390.0, 16.0) * 0.5 if t > 0.11 else 0.0))
	_slam = Locks._wav(1.2, func(t: float, d: RandomNumberGenerator) -> float:
		return _ring(t, 143.0, 4.5) * 0.65 + _ring(t, 311.0, 8.0) * 0.3 + (d.randf() - 0.5) * exp(-t * 45.0) * 0.8)
	for i in 2:
		var v := AudioStreamPlayer3D.new()
		v.bus = &"SFX"
		v.unit_size = 5.0
		v.max_distance = FAR
		add_child(v)
		_voices.append(v)
	jail.opened.connect(_opened)
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_hang())


## A bar somebody hit: overtones that don't fit.
static func _ring(t: float, hz: float, dies: float) -> float:
	var out := 0.0
	var k := 1.0
	for x: float in [1.0, 2.76, 5.4, 8.93]:
		out += sin(t * TAU * hz * x) * exp(-t * dies * (0.6 + 0.4 * x)) * k
		k *= 0.55
	return out * 0.55


## Its hinge is at 0, the bars go along +x.
func _door() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	var add := func(size: Vector3, at: Vector3, color: Color) -> void:
		box.size = size
		var a := box.get_mesh_arrays()
		for i: int in a[Mesh.ARRAY_INDEX]:
			s.set_color(color)
			s.set_normal(a[Mesh.ARRAY_NORMAL][i])
			s.add_vertex((a[Mesh.ARRAY_VERTEX][i] as Vector3) + at)
	var iron := Color(0.10, 0.11, 0.12)
	for x: float in [0.035, WIDE - 0.035]:
		add.call(Vector3(0.05, HIGH - 0.04, 0.05), Vector3(x, HIGH * 0.5 + 0.02, 0), iron)
	for y: float in [0.06, 1.12, HIGH - 0.03]:
		add.call(Vector3(WIDE - 0.07, 0.055, 0.04), Vector3(WIDE * 0.5, y, 0), iron)
	for i in range(1, 6):
		add.call(Vector3(0.028, HIGH - 0.08, 0.028), Vector3(WIDE * i / 6.0, HIGH * 0.5, 0), iron)
	add.call(Vector3(0.16, 0.24, 0.09), Vector3(WIDE - 0.09, 1.08, 0), Color(0.42, 0.43, 0.41))
	for z: float in [0.047, -0.047]:
		add.call(Vector3(0.03, 0.07, 0.006), Vector3(WIDE - 0.09, 1.08, z), Color(0.03, 0.03, 0.03))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.5
	s.set_material(m)
	return s.commit()


func _opened(k: int) -> void:
	if k >= doors.size():
		return
	_going[k] = 0.0
	_sound(0, _clank, k)


func _sound(i: int, what: AudioStreamWAV, k: int) -> void:
	_voices[i].position = doors[k].position + Vector3.UP
	_voices[i].stream = what
	_voices[i].play()


## All of them where they belong, shut or not.
func _hang() -> void:
	var beds: Array = jail.place.room.row.get("beds", []) if jail.place != null else []
	for k in doors.size():
		var a := jail.place.room.spot(beds[k].door[0])
		var b := jail.place.room.spot(beds[k].door[1])
		var out := jail.place.room.spot(beds[k].up)
		var along := (b - a).normalized()
		var side := along.cross(Vector3.UP)
		var turn := signf(side.dot(a - out))              # away from whoever is in there
		var t := float(_going.get(k, INF))
		var how := smoothstep(0.0, SWING, t) * (1.0 - smoothstep(STAYS, STAYS + SWING * 0.6, t)) if is_finite(t) else 0.0
		var to := along * cos(how * OPEN) + side * turn * sin(how * OPEN)
		doors[k].transform = Transform3D(Basis(to, Vector3.UP, to.cross(Vector3.UP)), world.from_world(a.x, a.y, a.z))


func _process(delta: float) -> void:
	if jail.place == null:
		return
	var t0 := Cost.begin()
	var r := jail.place.room
	var mine := jail.players.mine()
	var near := mine != null and r.ready and r.off(mine.at()) < FAR
	if not near and not doors.is_empty():
		for d in doors:
			d.queue_free()
		doors.clear()
		_going.clear()
	elif near and doors.is_empty():
		for _i in (r.row.get("beds", []) as Array).size():
			var d: Node3D = Kit.node("furniture", "cell_door", 0, {}, false, Vector2(7, 18), FAR) if Kit.count("furniture", "cell_door") > 0 else MeshInstance3D.new()
			if d is MeshInstance3D:
				(d as MeshInstance3D).mesh = _mesh
			add_child(d)
			doors.append(d)
		_hang()
	if not _going.is_empty():
		for k: int in _going.keys():
			var was := float(_going[k])
			_going[k] = was + delta
			if was < STAYS + SWING * 0.6 and was + delta >= STAYS + SWING * 0.6:
				_sound(1, _slam, k)
			elif was > STAYS + 1.0:
				_going.erase(k)
		_hang()
	Cost.end(&"jail_view", t0)
