extends Node3D
## Street races on the street (src/races/races.gd): the line painted across the road where one starts, two flares and an arrow at the
## next gate and dimmer ones at the one after it, and the beeps before it turns green. Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Races := preload("res://src/races/races.gd")
const Course := preload("res://src/races/course.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 260.0                 # m from which the line on the road is there
const TALL := 7.0                  # m of light over a flare
const DEEP := 1.6                  # m of road the squares take up
const SQUARE := 0.4

class Pair:                        # a gate
	var node: Node3D
	var sides: Array[Node3D] = []
	var arrows: Array[Node3D] = []
	var light: StandardMaterial3D
	var core: StandardMaterial3D
	var n := -1

var world: Origin
var races: Races
var _lines: Dictionary = {}        # "id start" or "id end" -> MeshInstance3D
var _pairs: Array[Pair] = []
var _due := 0.0
var _time := 0.0
var _beep := AudioStreamPlayer.new()
var _said := 9
var _gate := -1
static var _sounds: Dictionary = {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_forget())
	if _sounds.is_empty():
		_sounds = {"wait": Locks._wav(0.16, _tone.bind(620.0, 9.0)), "go": Locks._wav(0.55, _tone.bind(1240.0, 4.0)), "gate": Locks._wav(0.12, _tone.bind(1660.0, 26.0)), "end": Locks._wav(0.8, func(t: float, d: RandomNumberGenerator) -> float: return _tone(t, d, 830.0, 5.0) + (_tone(t - 0.14, d, 1245.0, 4.0) if t > 0.14 else 0.0))}
	_beep.bus = &"SFX"
	_beep.volume_db = -9.0
	add_child(_beep)
	for k in 2:
		_pairs.append(_make_pair(k))


static func _tone(t: float, _d: RandomNumberGenerator, hz: float, fades: float) -> float:
	return 0.4 * (sin(t * TAU * hz) + 0.25 * sin(t * TAU * hz * 2.0)) * exp(-t * fades) * minf(t * 400.0, 1.0)


## The origin moved: everything is put down again.
func _forget() -> void:
	for x: MeshInstance3D in _lines.values():
		x.queue_free()
	_lines.clear()
	for p in _pairs:
		p.n = -1


func update(delta: float, eye: Vector3) -> void:
	var t0 := Cost.begin()
	_time += delta
	_due -= delta
	if _due <= 0.0:
		_due = 0.4
		_paint(eye)
	_sound()
	var c := races.course()
	for k in 2:
		var p := _pairs[k]
		var n := int(races.run.gate) + k if c != null else -1
		if c == null or n >= c.count():
			p.node.visible = false
			p.n = -1
			continue
		if p.n != n:
			p.n = n
			_put(p, c, n)
		p.node.visible = true
		var glow := (0.8 + 0.2 * sin(_time * 23.0) * sin(_time * 7.3)) * (1.0 if k == 0 else 0.35)
		p.light.albedo_color.a = 0.6 * glow
		p.core.emission_energy_multiplier = 3.0 * glow
		for a in p.arrows:
			a.position.y = 2.7 + (0.12 * sin(_time * 5.0) if k == 0 else 0.0)
	Cost.end(&"races_view", t0)


func _sound() -> void:
	var s := races.until()
	if s < Races.LIGHTS + 0.02:
		var n := ceili(maxf(s, 0.0))
		if n != _said and n > 0:
			_say("wait")
		_said = n
	elif _said < 9:
		if races.racing():
			_say("go")
		_said = 9
	var gate := int(races.run.gate) if races.racing() else -1
	if gate > _gate and _gate >= 0:
		_say("gate")
	elif gate < 0 and _gate >= 0 and not races.done.is_empty() and int(races.done[1]) > 0:
		_say("end")
	_gate = gate


func _say(what: String) -> void:
	_beep.stream = _sounds[what]
	_beep.play()


func _local(p: Vector3) -> Vector3:
	return world.from_world(p.x, p.y, p.z)


## The road under that point, or the point.
func _ground(p: Vector3) -> Vector3:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.5, p - Vector3.UP * 2.5, 1))
	return h.position if not h.is_empty() else p


# -------------------------------------------------------------------------------------------------------------- the lines
func _paint(eye: Vector3) -> void:
	var want: Dictionary = {}
	for id: String in races.meets:
		var c: Course = (races.meets[id] as Races.Meet).course
		want[id + " start"] = [c, Course.GRID]
		if not c.loop and races.racing() and races.run.id == id:
			want[id + " end"] = [c, c.gates[-1].s]
	for key: String in want:
		var c: Course = want[key][0]
		var at := _local(c.at(float(want[key][1])))
		if at.distance_to(eye) < FAR and not _lines.has(key):
			if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.5, at - Vector3.UP * 2.5, 1)).is_empty():
				continue               # the street isn't there yet
			_lines[key] = _squares(c, float(want[key][1]))
	for key: String in _lines.keys():
		if not want.has(key) or _local((want[key][0] as Course).at(float(want[key][1]))).distance_to(eye) > FAR + 30.0:
			(_lines[key] as MeshInstance3D).queue_free()
			_lines.erase(key)


## White squares, worn, following the road.
func _squares(c: Course, s: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := c.dir(s)
	var side := d.cross(Vector3.UP)
	var mid := _local(c.at(s))
	var half := races.half_at(c, s) - 0.35
	var wear := RandomNumberGenerator.new()
	wear.seed = hash(c.id)
	var n := int(half * 2.0 / SQUARE)
	for i in n:
		for j in int(DEEP / SQUARE):
			if (i + j) % 2 != 0:
				continue
			var a := mid + side * (-half + i * SQUARE) + d * (j * SQUARE)
			var at: Array = []
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				at.append(_ground(a + (side * q.x + d * q.y) * SQUARE) + Vector3.UP * 0.014)
			st.set_color(Color(0.86, 0.86, 0.82, wear.randf_range(0.5, 0.86)))
			st.set_normal(Vector3.UP)
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(at[k])
	var x := MeshInstance3D.new()
	x.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.75
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	x.material_override = m
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(x)
	return x


# -------------------------------------------------------------------------------------------------------------- the gates
func _make_pair(k: int) -> Pair:
	var p := Pair.new()
	p.node = Node3D.new()
	p.node.visible = false
	add_child(p.node)
	p.light = StandardMaterial3D.new()
	p.light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	p.light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.light.cull_mode = BaseMaterial3D.CULL_DISABLED
	p.light.vertex_color_use_as_albedo = true
	p.light.albedo_color = Look.GO if k == 0 else Look.INK
	p.light.disable_fog = true
	p.core = StandardMaterial3D.new()
	p.core.albedo_color = Color(1.0, 0.5, 0.2)
	p.core.emission_enabled = true
	p.core.emission = Color(1.0, 0.42, 0.14)
	var beam := _beam()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.035
	stick.bottom_radius = 0.035
	stick.height = 0.34
	stick.radial_segments = 8
	var arrow := _arrow()
	for i in 2:
		var one := Node3D.new()
		p.node.add_child(one)
		var a := MeshInstance3D.new()
		a.mesh = stick
		a.material_override = p.core
		a.position.y = 0.17
		one.add_child(a)
		var b := MeshInstance3D.new()
		b.mesh = beam
		b.material_override = p.light
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.add_child(b)
		var way := MeshInstance3D.new()
		way.mesh = arrow
		way.material_override = p.light
		way.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		way.top_level = false
		one.add_child(way)
		p.sides.append(one)
		p.arrows.append(way)
	return p


## Two sheets of light that cross, bright at the bottom.
static func _beam() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		for half: float in [-1.0, 1.0]:
			var out := turn * half * 0.38
			for v: Array in [[Vector3.ZERO, 0.9], [out, 0.0], [out + Vector3.UP * TALL, 0.0], [Vector3.ZERO, 0.9], [out + Vector3.UP * TALL, 0.0], [Vector3.UP * TALL, 0.0]]:
				st.set_color(Color(1, 1, 1, v[1]))
				st.add_vertex(v[0])
	return st.commit()


## Three chevrons that point along -Z, standing up.
static func _arrow() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var z := 0.7 - k * 0.62
		var a := Color(1, 1, 1, 0.5 + 0.25 * k)
		for up: float in [1.0, -1.0]:
			var p := [Vector3(0, 0, z - 0.5), Vector3(0, up * 0.6, z), Vector3(0, up * 0.6, z + 0.3), Vector3(0, 0, z - 0.2)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(a)
				st.add_vertex(p[i])
	return st.commit()


func _put(p: Pair, c: Course, n: int) -> void:
	var x := c.gate(n)
	var last := n == c.count() - 1
	var side := x.dir.cross(Vector3.UP)
	var half := races.half_at(c, x.s) + 0.2
	p.light.albedo_color = Color(Look.INK if last or p == _pairs[1] else Look.GO, 0.6)
	for i in 2:
		p.sides[i].position = _ground(_local(x.at + side * half * (1.0 if i == 1 else -1.0)))
		var to := x.next if not last else x.dir
		p.arrows[i].basis = Basis.looking_at(to)
		p.arrows[i].visible = absf(x.dir.signed_angle_to(to, Vector3.UP)) > 0.3
