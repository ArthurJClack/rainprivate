extends MultiMeshInstance3D
## What hangs between the wooden poles ("powerpole" in data/props.json): the poles are props that crack and fall, the wires
## follow from where their tops are, on every machine for itself. Close together they sag, too far apart they part and hang
## down from both sides, sparking for a while. The street lamps round a pole that is down have no power.
## Child of the floating origin.

const Props := preload("res://src/props/props.gd")
const Origin := preload("res://src/world/origin.gd")
const Things := preload("res://src/view/things.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Materials := preload("res://src/view/materials.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Cost := preload("res://src/core/cost.gd")
const HANGS := [[-1.0, 9.1, 0.7], [-0.4, 9.1, 0.75], [0.4, 9.1, 0.72], [1.0, 9.1, 0.7], [0.0, 6.6, 0.95]]      # m: aside, up, how deep it hangs
const PARTS := 6                   # straight pieces a wire
const EACH := 30                   # and a span
const SPANS := 72                  # drawn at once
const REACH := 440.0               # m
const GIVES := 1.6                 # m a wire is pulled longer before it parts
const LIVE := 22.0                 # s until somebody at the power company sees it
const OUT := 62.0                  # m round a pole that is down
const STUMPS := 24
const COLOR := Color(0.012, 0.012, 0.013)

class Span:
	var a := 0                     # props
	var b := 0
	var mid := Vector2.ZERO        # world
	var long := 36.0               # m between them, as built
	var slot := -1
	var parted := 0                # a bit for every wire
	var known := false             # looked at before: what happens from now on makes sparks
	var sparks := 0.0              # s left
	var low := INF                 # m, the lowest any of its wires is, local
	var ends := PackedVector3Array()      # of parted wires, local

var world: Origin
var props: Props
var things: Things
var guns: GunView
var spans: Array[Span] = []
var _by: Dictionary = {}           # pole -> its spans
var _near: Array[Span] = []
var _from := Vector2.INF           # where the near ones were picked
var _turn := 0
var _down: Dictionary = {}         # poles that are
var _stumps := MultiMesh.new()     # what stays in the ground
var _dice := RandomNumberGenerator.new()      # looks only


static func is_pole(kind: String) -> bool:
	return kind.begins_with("powerpole")


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var last := -1
	for i in props.list.size():
		var p: Array = props.list[i]
		if not is_pole(p[0]):
			continue
		if last >= 0 and int(p[5]) == 1:
			var s := Span.new()
			s.a = last
			s.b = i
			var u := props.home[last].origin
			var v := props.home[i].origin
			s.mid = Vector2(u.x + v.x, u.z + v.z) * 0.5
			s.long = u.distance_to(v)
			spans.append(s)
			for k: int in [last, i]:
				(_by.get_or_add(k, []) as Array).append(s)
		last = i
	var box := BoxMesh.new()
	box.size = Vector3(0.022, 0.022, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = SPANS * EACH
	mm.visible_instance_count = 0
	for n in mm.instance_count:
		mm.set_instance_color(n, COLOR)
	multimesh = mm
	material_override = Materials.named("paint")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-9000, -100, -9000), Vector3(18000, 600, 18000))
	world.shifted.connect(func(_by_: Vector3) -> void:
		position = Vector3.ZERO
		_from = Vector2.INF
		_lights())
	_stumps.transform_format = MultiMesh.TRANSFORM_3D
	_stumps.mesh = _stump()
	_stumps.instance_count = STUMPS
	_stumps.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _stumps
	node.material_override = Materials.named("paint")
	node.custom_aabb = custom_aabb
	add_child(node)
	for i: int in _by:
		if _is_down(i):
			_down[i] = true
	_lights()


## Off its bolts, or so far over that it might as well be.
func _is_down(i: int) -> bool:
	return props.flags(i) & Props.F.LOOSE != 0 or props.lean(i) > 0.75


## eye: local.
func update(delta: float, eye: Vector3) -> void:
	if spans.is_empty():
		return
	var t0 := Cost.begin()
	var here := Vector2(eye.x + world.offset_x, eye.z + world.offset_z)
	if here.distance_to(_from) > 40.0:
		_pick(here)
	elif not _near.is_empty():         # one after the other, for what others did
		_turn = (_turn + 1) % _near.size()
		_hang(_near[_turn])
	if not _down.is_empty():           # put up again, maybe while nobody was near
		var k: int = _down.keys()[Engine.get_process_frames() % _down.size()]
		if not _is_down(k):
			_down.erase(k)
			_lights()
	for i: int in props.stirring:
		for s: Span in _by.get(i, []):
			if s.slot >= 0:
				_hang(s)
	for s in _near:
		if s.sparks > 0.0:
			_spark(s, delta)
	Cost.end(&"power", t0)


func _pick(here: Vector2) -> void:
	_from = here
	for s in _near:
		s.slot = -1
	_near.assign(spans.filter(func(s: Span) -> bool: return s.mid.distance_squared_to(here) < REACH * REACH))
	if _near.size() > SPANS:
		_near.sort_custom(func(p: Span, q: Span) -> bool: return p.mid.distance_squared_to(here) < q.mid.distance_squared_to(here))
		_near.resize(SPANS)
	for n in _near.size():
		_near[n].slot = n
		_hang(_near[n])
	multimesh.visible_instance_count = _near.size() * EACH


func _local(p: Vector3) -> Vector3:
	return world.from_world(p.x, p.y, p.z)


## Its five wires, from where the poles are now.
func _hang(s: Span) -> void:
	var was := s.parted
	s.parted = 0
	s.ends.clear()
	s.low = INF
	var low_a := props.home[s.a].origin.y
	var low_b := props.home[s.b].origin.y
	for w in HANGS.size():
		var h: Array = HANGS[w]
		var top := Vector3(h[0], h[1], 0.11 if w < 4 else 0.0)
		var a := _local(props.spot(s.a, top).origin)
		var b := _local(props.spot(s.b, top).origin)
		var deep: float = h[2]
		var natural := s.long + deep * deep * 8.0 / (3.0 * s.long)
		var d := a.distance_to(b)
		var at := s.slot * EACH + w * PARTS
		if d > natural + GIVES:
			s.parted |= 1 << w
			var way := ((b - a) * Vector3(1, 0, 1)).normalized()
			_fallen(at, a, way, natural * 0.5, low_a, s)
			_fallen(at + PARTS / 2, b, -way, natural * 0.5, low_b, s)
			continue
		var sag := sqrt(maxf(natural - d, 0.0) * d * 0.375)
		var from := a
		for q in range(1, PARTS + 1):
			var t := q / float(PARTS)
			var to := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
			to.y = maxf(to.y, lerpf(low_a, low_b, t) + 0.03)
			_piece(at + q - 1, from, to)
			from = to
	if s.parted != was and s.known and s.parted & ~was != 0:
		s.sparks = LIVE
		_flash(s)
	s.known = true
	for i: int in [s.a, s.b]:
		if _is_down(i) != _down.has(i):
			if _down.has(i):
				_down.erase(i)
			else:
				_down[i] = true
				_blown(i)
			_lights()


## Half a wire: down from its insulator, and what is left of it along the ground.
func _fallen(at: int, top: Vector3, way: Vector3, long: float, ground: float, s: Span) -> void:
	var high := maxf(top.y - ground - 0.03, 0.0)
	var foot := top + way * minf(high * 0.25, long * 0.3) + Vector3.DOWN * minf(high, long)
	var knee := top.lerp(foot, 0.55) - way * minf(high * 0.06, 0.5)
	var rest := maxf(long - top.distance_to(knee) - knee.distance_to(foot), 0.05)
	var side := Vector3(-way.z, 0, way.x) * (float(posmod(at * 7, 11)) / 11.0 - 0.5) * rest * 0.5
	var end := foot + way * rest * 0.85 + side
	_piece(at, top, knee)
	_piece(at + 1, knee, foot)
	_piece(at + 2, foot, end)
	s.ends.append(end)


func _piece(n: int, a: Vector3, b: Vector3) -> void:
	var s := _near[n / EACH]
	s.low = minf(s.low, minf(a.y, b.y))
	var z := b - a
	var long := maxf(z.length(), 0.001)
	z /= long
	var x := (Vector3.UP if absf(z.y) < 0.98 else Vector3.RIGHT).cross(z).normalized()
	multimesh.set_instance_transform(n, Transform3D(Basis(x, z.cross(x), z * long), (a + b) * 0.5))


# ---------------------------------------------------------------------------------------------------------- when it goes
func _shower(at: Vector3, n: int, hard: float) -> void:
	for k in n:
		var v := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(0.1, 1.3), _dice.randf_range(-1, 1)) * hard * _dice.randf_range(0.4, 1.0)
		guns._bit(at, v, _dice.randf_range(0.02, 0.05), 0.0, _dice.randf_range(0.3, 0.9), Color(0.75, 0.88, 1.0), 9.0, 1.0)


func _world(p: Vector3) -> Vector3:
	return p + Vector3(world.offset_x, 0, world.offset_z)


func _flash(s: Span) -> void:
	for e: Vector3 in s.ends:
		_shower(e + Vector3.UP * 0.1, 9, 4.5)
	if not s.ends.is_empty():
		guns.sound.say("whip", _world(s.ends[0]), 5.0, 26.0, 0.55)


## Now and then one of the ends touches something.
func _spark(s: Span, delta: float) -> void:
	s.sparks -= delta
	if s.ends.is_empty() or _dice.randf() > delta * 2.6:
		return
	var e := s.ends[_dice.randi() % s.ends.size()]
	_shower(e + Vector3.UP * 0.06, _dice.randi_range(5, 14), 3.4)
	guns.sound.say("spark", _world(e), 0.0, 14.0, _dice.randf_range(0.8, 1.3))


## The wood splinters, and a transformer doesn't like it.
func _blown(i: int) -> void:
	if props.flags(i) & Props.F.LOOSE != 0:
		var foot := props.home[i].origin
		for n in 26:
			var off := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(0, 1), _dice.randf_range(-1, 1))
			var tone := _dice.randf_range(0.8, 1.5)
			things._piece(_local(foot) + off * 0.25 + Vector3.UP * 0.4, off * 3.6 + Vector3.UP * 1.5, Vector3(0.03, 0.02, _dice.randf_range(0.08, 0.42)), Color(0.30, 0.21, 0.12) * tone, _local(foot).y)
		guns.sound.say("wood", foot + Vector3.UP, 7.0, 30.0, 0.5)
	if String(props.list[i][0]) == "powerpole_can":
		var at := props.spot(i, Vector3(0, 7.7, 0.42)).origin
		_shower(_local(at), 40, 8.0)
		guns.sound.say("boom", at, 2.0, 40.0, 1.9)


## Which street lamps have no power.
func _lights() -> void:
	var dark := {}
	for i: int in _down:
		for n: int in props.about(props.home[i].origin, OUT):
			if props.rows[props.list[n][0]].has("pool") and props.home[n].origin.distance_to(props.home[i].origin) < OUT:
				dark[n] = true
	things.unplug(dark)
	var n := 0
	for i: int in _down:
		if n < STUMPS and props.flags(i) & Props.F.LOOSE != 0:
			var h := props.home[i]
			_stumps.set_instance_transform(n, Transform3D(h.basis.rotated(Vector3.UP, i * 1.7), _local(h.origin)))
			n += 1
	_stumps.visible_instance_count = n


## The end of the pole that is still in the ground: a ring of splinters, light where the wood is fresh.
static func _stump() -> ArrayMesh:
	var m := Merge.new()
	m.box(&"paint", Merge.Class.PROPS, Vector3(0.3, 0.34, 0.3), Transform3D(Basis(), Vector3(0, 0.17, 0)), Color(0.105, 0.080, 0.060))
	m.box(&"paint", Merge.Class.PROPS, Vector3(0.27, 0.02, 0.27), Transform3D(Basis(), Vector3(0, 0.345, 0)), Color(0.34, 0.24, 0.14))
	for k in 14:
		var a := k * TAU / 14.0
		var r := 0.12 if k % 2 == 0 else 0.07
		var high := 0.08 + 0.26 * absf(sin(k * 2.4))
		var turn := Basis(Vector3(cos(a), 0, sin(a)), 0.16 * sin(k * 5.0)) * Basis(Vector3.UP, -a)
		m.box(&"paint", Merge.Class.PROPS, Vector3(0.035, high, 0.05), Transform3D(turn, Vector3(cos(a) * r, 0.34 + high * 0.45, sin(a) * r)), Color(0.36, 0.26, 0.15) * (0.75 + 0.25 * sin(k * 1.9)))
	var mesh := ArrayMesh.new()
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
	return mesh
