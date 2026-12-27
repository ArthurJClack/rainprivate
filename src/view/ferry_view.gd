extends Node3D
## The car ferries (src/world/ferry.gd) as one sees and hears them: hull, car deck, the cabin upstairs with whoever sits in it, the
## spans that hang on the piers, the bars, the horn, the wash, and a board at each landing with the minutes. Child of the
## floating origin.

const Boats := preload("res://src/world/boats.gd")
const Ferry := preload("res://src/world/ferry.gd")
const BoatsView := preload("res://src/view/boats_view.gd")
const Origin := preload("res://src/world/origin.gd")
const Mats := preload("res://src/view/materials.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Person := preload("res://src/view/person.gd")
const Crowd := preload("res://src/view/crowd.gd")
const Body := preload("res://src/actors/body.gd")
const Sounds := preload("res://src/view/drawbridge_view.gd")
const Sea := preload("res://src/world/sea.gd")
const SeaView := preload("res://src/view/sea_view.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 2600.0                # m
const NEAR := 110.0                # m where one can tell who is in there
const INSIDE := 420.0              # m where what is indoors is drawn
const WHITE := Color(0.62, 0.63, 0.60)
const GREEN := Color(0.045, 0.17, 0.135)
const GOLD := Color(0.60, 0.44, 0.07)
const DARK := Color(0.07, 0.08, 0.08)
const FLOOR := Color(0.15, 0.17, 0.17)
const RED := Color(0.17, 0.045, 0.03)

class Look:
	var boat: Boats.Boat
	var hull: Node3D
	var small: Node3D              # what one only sees from close by
	var bars: Array[Node3D] = []
	var lamps: Array[Light3D] = []
	var engine: AudioStreamPlayer3D
	var horn: AudioStreamPlayer3D
	var blew := false
	var party := 0                 # who is upstairs
	var leg := -1

class Post:
	var at: Ferry.Landing
	var line: Ferry
	var end := 0
	var span: Node3D
	var arm: Node3D
	var board: Node3D
	var labels: Array[Label3D] = []
	var lights: Array = []         # [red, green]
	var bell: AudioStreamPlayer3D
	var motor: AudioStreamPlayer3D
	var was := 0.0

var world: Origin
var boats: Boats
var sea: SeaView
var weather: Node
var _looks: Array[Look] = []
var _posts: Array[Post] = []
var _inside := Crowd.new()
var _trail := ImmediateMesh.new()
var _foam := StandardMaterial3D.new()
var _eye := Vector3.ZERO           # world
var _slow := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_inside)
	world.shifted.connect(func(by: Vector3) -> void:
		position = Vector3.ZERO        # everything in here is placed every frame
		_inside.shift(by))
	var hum := Sounds._hum()
	var horn := Sounds._horn()
	for b in Boats.fleet:
		if b.line == null:
			continue
		var l := Look.new()
		l.boat = b
		l.hull = _hull()
		l.small = _small(b.name)
		l.hull.add_child(l.small)
		l.lamps = _lamps(l.hull)
		add_child(l.hull)
		for i in 2:
			var bar := _bar()
			add_child(bar)
			l.bars.append(bar)
		l.engine = _player(hum, 16.0, 420.0)
		l.horn = _player(horn, 70.0, 2600.0)
		l.horn.pitch_scale = 0.92 + 0.07 * b.nth
		_looks.append(l)
	for f in Boats.lines:
		for i in 2:
			_posts.append(_post(f, i))
	_foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foam.vertex_color_use_as_albedo = true
	_foam.albedo_texture = BoatsView._bubbles()
	_foam.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_foam.roughness = 1.0
	_foam.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := MeshInstance3D.new()
	n.mesh = _trail
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 400.0
	add_child(n)


func _player(s: AudioStream, size: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = size
	p.max_distance = far
	p.bus = &"City" if AudioServer.get_bus_index(&"City") >= 0 else &"Master"
	add_child(p)
	return p


# -------------------------------------------------------------------------------------------------------- what it is made of
static func _box(m: Merge, mat: StringName, size: Vector3, at: Vector3, color: Color, turn: Basis = Basis(), info: Vector2 = Vector2.ZERO) -> void:
	m.box(mat, 0, size, Transform3D(turn, at), color, info)


## Posts, three bars and a wooden cap, from a to b.
static func _rail(m: Merge, a: Vector3, b: Vector3, gap: float = 1.7) -> void:
	var way := b - a
	var turn := Basis.looking_at(way.normalized()) if absf(way.normalized().y) < 0.99 else Basis()
	var mid := (a + b) * 0.5
	for y: float in [0.3, 0.58, 0.84]:
		_box(m, &"paint", Vector3(0.045, 0.045, way.length()), mid + Vector3.UP * y, WHITE * 0.9, turn)
	_box(m, &"planks", Vector3(0.12, 0.05, way.length()), mid + Vector3.UP * 1.08, Color(1.1, 0.8, 0.5), turn)
	var n := maxi(roundi(way.length() / gap), 1)
	for i in n + 1:
		_box(m, &"paint", Vector3(0.06, 1.06, 0.06), a.lerp(b, i / float(n)) + Vector3.UP * 0.53, WHITE * 0.9, Basis(Vector3.UP, atan2(way.x, way.z)))


static func _hull() -> Node3D:
	var t := Ferry.row()
	var m := Merge.new()
	var x := float(t.half[0])
	var z := float(t.half[1])
	var y := float(t.deck)
	var end := float(t.end)
	var body := z - float(t.taper)
	var clear := float(t.clear)
	var up := y + float(t.upper)
	var part := Ferry.PART
	# The shell, in bands: red under the water, green, a stripe of gold, white up to the deck. Its ends are cut back below.
	var ribs: Array = [[-z, end, 2.6], [-body - 3.0, lerpf(end, x, 0.62), 1.0], [-body, x, 0.0], [body, x, 0.0], [body + 3.0, lerpf(end, x, 0.62), -1.0], [z, end, -2.6]]
	var bands: Array = [[-2.4, -0.1, 0.72, 0.9, RED, 1.0], [-0.1, 1.55, 0.9, 1.0, GREEN, 0.35], [1.55, 1.72, 1.0, 1.0, GOLD, 0.05], [1.72, y, 1.0, 1.0, WHITE, 0.0]]
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for i in 5:
		var a: Array = ribs[i]
		var b: Array = ribs[i + 1]
		for s: float in [-1.0, 1.0]:
			for n in bands.size():
				var d: Array = bands[n]
				var top: float = bands[n + 1][5] if n + 1 < bands.size() else 0.0
				var p: Array[Vector3] = [Vector3(s * float(a[1]) * float(d[2]), d[0], float(a[0]) + float(a[2]) * float(d[5])), Vector3(s * float(a[1]) * float(d[3]), d[1], float(a[0]) + float(a[2]) * top),
					Vector3(s * float(b[1]) * float(d[3]), d[1], float(b[0]) + float(b[2]) * top), Vector3(s * float(b[1]) * float(d[2]), d[0], float(b[0]) + float(b[2]) * float(d[5]))]
				if s > 0.0:
					p.reverse()
				m.quad(&"paint", 0, p, none, d[4])
		m.quad(&"concrete", 0, [Vector3(-float(a[1]), y, a[0]), Vector3(float(a[1]), y, a[0]), Vector3(float(b[1]), y, b[0]), Vector3(-float(b[1]), y, b[0])] as Array[Vector3],
			[Vector2(-float(a[1]), float(a[0])), Vector2(float(a[1]), float(a[0])), Vector2(float(b[1]), float(b[0])), Vector2(-float(b[1]), float(b[0]))] as Array[Vector2], FLOOR)
	for e: float in [-1.0, 1.0]:
		for n in bands.size():
			var d: Array = bands[n]
			var top: float = bands[n + 1][5] if n + 1 < bands.size() else 0.0
			var q: Array[Vector3] = [Vector3(end * float(d[2]), d[0], e * (z - 2.6 * float(d[5]))), Vector3(end * float(d[3]), d[1], e * (z - 2.6 * top)),
				Vector3(-end * float(d[3]), d[1], e * (z - 2.6 * top)), Vector3(-end * float(d[2]), d[0], e * (z - 2.6 * float(d[5])))]
			if e > 0.0:
				q.reverse()
			m.quad(&"paint", 0, q, none, d[4])
		_box(m, &"paint", Vector3(end * 2.0 - 0.3, 0.02, 0.9), Vector3(0, y + 0.012, e * (z - 0.5)), GOLD)      # where the span comes to lie
	for s: float in [-1.0, 1.0]:           # what it rubs along the piles with
		_box(m, &"paint", Vector3(0.22, 0.3, body * 2.0), Vector3(s * (x + 0.08), 1.2, 0), DARK)
	for lane: float in [-1.75, 1.75]:      # rows
		for n in 12:
			_box(m, &"paint", Vector3(0.1, 0.012, 2.2), Vector3(lane, y + 0.008, -22.0 + n * 4.0), Color(0.62, 0.62, 0.58))
	# The two sides that hold up the deck above, each with openings one can look out of.
	for s: float in [-1.0, 1.0]:
		var wide := x - clear
		_box(m, &"facade", Vector3(wide, 1.2, part * 2.0), Vector3(s * (x + clear) * 0.5, y + 0.6, 0), WHITE, Basis(), Vector2(3.0, 4.0))
		_box(m, &"facade", Vector3(wide, 1.25, part * 2.0), Vector3(s * (x + clear) * 0.5, up - 0.92, 0), WHITE, Basis(), Vector2(3.0, 4.0))
		_box(m, &"paint", Vector3(wide - 0.5, float(t.upper), part * 2.0 - 0.4), Vector3(s * (x + clear) * 0.5, y + float(t.upper) * 0.5, 0), DARK * 1.5)
		for n in 9:
			_box(m, &"facade", Vector3(wide, float(t.upper) - 0.3, 0.75), Vector3(s * (x + clear) * 0.5, y + float(t.upper) * 0.5 - 0.15, lerpf(-part + 0.38, part - 0.38, n / 8.0)), WHITE, Basis(), Vector2(3.0, 4.0))
		_box(m, &"paint", Vector3(0.03, 0.22, part * 2.0), Vector3(s * (x + 0.012), up - 0.62, 0), GREEN)
		_box(m, &"paint", Vector3(0.02, 0.5, part * 2.0 - 1.0), Vector3(s * (clear - 0.012), y + 0.32, 0), GOLD)      # so nobody scrapes along it
	_box(m, &"paint", Vector3(x * 2.0 + 0.12, 0.3, part * 2.0 + 0.1), Vector3(0, up - 0.15, 0), Color(0.36, 0.40, 0.39))
	for n in 6:                            # beams and lamps under it
		_box(m, &"paint", Vector3(clear * 2.0, 0.32, 0.22), Vector3(0, up - 0.45, -part + 2.0 + n * 4.8), WHITE * 0.8)
	for lane: float in [-1.75, 1.75]:
		for n in 6:
			_box(m, &"glow", Vector3(0.2, 0.05, 1.3), Vector3(lane, up - 0.34, -part + 4.4 + n * 3.9), Color(0.85, 0.95, 0.9), Basis(), Vector2(2.2, 0))
	_cabin(m, up)
	var top := up + Ferry.CABIN.y + 0.16
	for e: float in [-1.0, 1.0]:
		_house(m, top, e)
	# Two funnels side by side, a mast with a lamp.
	for s: float in [-1.0, 1.0]:
		_box(m, &"paint", Vector3(1.0, 2.9, 1.9), Vector3(s * 3.4, top + 1.45, 0), GREEN)
		_box(m, &"paint", Vector3(1.04, 0.45, 1.94), Vector3(s * 3.4, top + 2.3, 0), GOLD)
		_box(m, &"paint", Vector3(0.7, 0.4, 1.4), Vector3(s * 3.4, top + 3.0, 0), DARK)
	_box(m, &"paint", Vector3(0.16, 6.2, 0.16), Vector3(0, top + 3.1, 0), WHITE * 0.8)
	_box(m, &"paint", Vector3(2.4, 0.1, 0.12), Vector3(0, top + 4.6, 0), WHITE * 0.8)
	_box(m, &"paint", Vector3(1.9, 0.16, 0.2), Vector3(0, top + 5.2, 0), WHITE)      # the radar
	_box(m, &"glow", Vector3(0.24, 0.26, 0.24), Vector3(0, top + 6.3, 0), Color(1.0, 0.95, 0.8), Basis(), Vector2(5.0, 0.0))
	var out: Node3D = Sounds._node(m)
	out.add_child(_glass(up, top))
	return out


## The walls upstairs, windows all round, and the roof.
static func _cabin(m: Merge, y: float) -> void:
	var c := Ferry.CABIN
	var hole := Ferry.DOOR
	for s: float in [-1.0, 1.0]:
		var x := s * (c.x * 0.5 - 0.05)
		_box(m, &"paint", Vector3(0.1, 0.95, c.z), Vector3(x, y + 0.47, 0), WHITE)
		_box(m, &"paint", Vector3(0.1, 0.55, c.z), Vector3(x, y + c.y - 0.27, 0), WHITE)
		_box(m, &"paint", Vector3(0.03, 0.14, c.z), Vector3(s * (c.x * 0.5 + 0.01), y + 0.86, 0), GREEN)
		for i in 11:
			_box(m, &"paint", Vector3(0.12, c.y, 0.16), Vector3(x, y + c.y * 0.5, lerpf(-c.z * 0.5 + 0.08, c.z * 0.5 - 0.08, i / 10.0)), WHITE)
		var z := s * (c.z * 0.5 - 0.05)
		for k: float in [-1.0, 1.0]:
			var w := c.x * 0.5 - hole
			var at := k * (hole + w * 0.5)
			_box(m, &"paint", Vector3(w, 0.95, 0.1), Vector3(at, y + 0.47, z), WHITE)
			_box(m, &"paint", Vector3(w, 0.55, 0.1), Vector3(at, y + c.y - 0.27, z), WHITE)
			for i in 3:
				_box(m, &"paint", Vector3(0.14, c.y, 0.12), Vector3(k * lerpf(hole + 0.07, c.x * 0.5 - 0.07, i * 0.5), y + c.y * 0.5, z), WHITE)
		_box(m, &"paint", Vector3(hole * 2.0, 0.45, 0.1), Vector3(0, y + c.y - 0.22, z), WHITE)
		_box(m, &"glow", Vector3(0.22, 0.04, c.z - 2.4), Vector3(s * 2.2, y + c.y - 0.03, 0), Color(1.0, 0.86, 0.6), Basis(), Vector2(1.7, 0.0))
	_box(m, &"paint", Vector3(c.x + 0.8, 0.16, c.z + 1.0), Vector3(0, y + c.y + 0.08, 0), WHITE * 0.85)


## A wheelhouse, seen from both ends.
static func _house(m: Merge, y: float, e: float) -> void:
	var z := e * 5.6
	for s: float in [-1.0, 1.0]:
		_box(m, &"paint", Vector3(0.1, 1.05, 3.0), Vector3(s * 1.75, y + 0.52, z), WHITE)
		_box(m, &"paint", Vector3(3.6, 1.05, 0.1), Vector3(0, y + 0.52, z + s * 1.45), WHITE)
		for q: float in [-1.0, 0.0, 1.0]:
			_box(m, &"paint", Vector3(0.12, 1.1, 0.12), Vector3(s * 1.74, y + 1.6, z + q * 1.44), WHITE)
			_box(m, &"paint", Vector3(0.1, 1.1, 0.1), Vector3(q * 0.85, y + 1.6, z + s * 1.45), WHITE)
	_box(m, &"paint", Vector3(2.6, 0.95, 0.5), Vector3(0, y + 0.47, z + e * 1.0), DARK)
	_box(m, &"glow", Vector3(1.6, 0.02, 0.3), Vector3(0, y + 0.96, z + e * 1.0), Color(0.25, 0.7, 0.5), Basis(), Vector2(0.7, 0))
	_box(m, &"paint", Vector3(4.1, 0.16, 3.6), Vector3(0, y + 2.2, z), GREEN)
	for s: float in [-1.0, 1.0]:           # which way it goes: red to the left, green to the right, for each of the two bows
		_box(m, &"glow", Vector3(0.16, 0.2, 0.26), Vector3(s * 1.95, y + 1.9, z), Color(0.02, 1.0, 0.18) if s * e < 0.0 else Color(1.0, 0.03, 0.02), Basis(), Vector2(1.9, 0.0))


## All the glass, in one piece.
static func _glass(y: float, top: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Ferry.CABIN
	for r: Array in [[c.x * 0.5 - 0.05, c.z * 0.5 - 0.05, 0.0, y + 0.95, y + c.y - 0.55], [1.75, 1.45, 5.6, top + 1.05, top + 2.12], [1.75, 1.45, -5.6, top + 1.05, top + 2.12]]:
		var x: float = r[0]
		var z: float = r[1]
		var o: float = r[2]
		var round_: Array[Vector2] = [Vector2(-x, -z), Vector2(x, -z), Vector2(x, z), Vector2(-x, z)]
		for i in 4:
			var a := round_[i]
			var b := round_[(i + 1) % 4]
			var parts: Array = [[a, b]]
			if o == 0.0 and i % 2 == 0:    # not over the doors
				var d := signf(b.x - a.x) * Ferry.DOOR
				parts = [[a, Vector2(-d, a.y)], [Vector2(d, a.y), b]]
			st.set_normal(Vector3(a.x + b.x, 0, a.y + b.y).normalized())
			for q: Array in parts:
				var u: Vector2 = q[0]
				var v: Vector2 = q[1]
				for p: Vector3 in [Vector3(u.x, r[3], u.y + o), Vector3(v.x, r[4], v.y + o), Vector3(u.x, r[4], u.y + o), Vector3(u.x, r[3], u.y + o), Vector3(v.x, r[3], v.y + o), Vector3(v.x, r[4], v.y + o)]:
					st.add_vertex(p)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.10, 0.16, 0.17, 0.30)
	m.roughness = 0.08
	m.metallic_specular = 0.8
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = m
	return n


## Rails, stairs, benches, the counter with the coffee, life rings, rafts, her name: gone from further off.
static func _small(name_: String) -> Node3D:
	var t := Ferry.row()
	var m := Merge.new()
	var x := float(t.half[0])
	var z := float(t.half[1])
	var y := float(t.deck)
	var up := y + float(t.upper)
	var body := z - float(t.taper)
	var part := Ferry.PART
	var c := Ferry.CABIN
	var sx := Ferry.stair_x()
	for s: float in [-1.0, 1.0]:
		_rail(m, Vector3(s * (x - 0.1), up, -part), Vector3(s * (x - 0.1), up, part))
		for e: float in [-1.0, 1.0]:
			_rail(m, Vector3(s * (x - 0.1), y, e * part), Vector3(s * (x - 0.1), y, e * body))
			_rail(m, Vector3(s * (x - 0.1), y, e * body), Vector3(s * (float(t.end) - 0.1), y, e * (z - 0.4)))
			_box(m, &"paint", Vector3(0.34, 0.5, 0.34), Vector3(s * (float(t.end) + 0.3), y + 0.25, e * (z - 4.4)), DARK)      # what it is tied to
	for e: float in [-1.0, 1.0]:
		_rail(m, Vector3(-e * (x - 0.1), up, e * (part - 0.06)), Vector3(e * (sx - Ferry.STAIR_WIDE * 0.5), up, e * (part - 0.06)))
		const STEPS := 26
		var rise := float(t.upper)
		for i in STEPS:
			var k := (i + 0.5) / STEPS
			_box(m, &"paint", Vector3(Ferry.STAIR_WIDE, 0.05, Ferry.STAIR / STEPS + 0.05), Vector3(e * sx, y + k * rise + 0.03, e * (part + Ferry.STAIR * (1.0 - k))), FLOOR * 1.2)
			_box(m, &"paint", Vector3(Ferry.STAIR_WIDE, 0.012, 0.05), Vector3(e * sx, y + k * rise + 0.062, e * (part + Ferry.STAIR * (1.0 - k) + Ferry.STAIR / STEPS * 0.5)), GOLD)
		var a := Vector3(0, y, e * (part + Ferry.STAIR))
		var b := Vector3(0, up, e * part)
		for q: float in [-1.0, 1.0]:
			var at := Vector3(e * (sx + q * (Ferry.STAIR_WIDE * 0.5 + 0.03)), 0, 0)
			_box(m, &"paint", Vector3(0.07, 0.3, a.distance_to(b)), at + (a + b) * 0.5 - Vector3.UP * 0.1, GREEN, Basis.looking_at((b - a).normalized()))
			if q < 0.0:
				_rail(m, at + a, at + b, 1.4)
		# On the deck above, outside: a bench that looks ahead, rafts in their drums.
		_box(m, &"planks", Vector3(4.6, 0.07, 0.5), Vector3(-e * 1.4, up + 0.46, e * (c.z * 0.5 + 1.0)), Color(1.2, 0.95, 0.65))
		_box(m, &"planks", Vector3(4.6, 0.4, 0.06), Vector3(-e * 1.4, up + 0.78, e * (c.z * 0.5 + 0.72)), Color(1.2, 0.95, 0.65))
		for q: float in [-3.4, -1.4, 0.6]:
			_box(m, &"paint", Vector3(0.08, 0.44, 0.42), Vector3(e * q, up + 0.22, e * (c.z * 0.5 + 1.0)), DARK)
		for q in 3:
			var at := Vector3(-e * (x - 0.75), up + 0.5, e * (part - 3.0 - q * 1.7))
			_box(m, &"paint", Vector3(0.8, 0.75, 1.3), at, Color(0.75, 0.75, 0.72))
			_box(m, &"paint", Vector3(0.84, 0.09, 1.34), at, DARK)
		for s: float in [-1.0, 1.0]:       # life rings on the cabin
			var ring := Vector3(s * (c.x * 0.5 + 0.06), up + 0.5, e * 5.2)
			BoatsView._disc(m, ring, 0.1, 0.36, Color(0.62, 0.16, 0.05))
			BoatsView._disc(m, ring + Vector3(s * 0.012, 0, 0), 0.09, 0.21, WHITE * 0.75)
			_box(m, &"paint", Vector3(0.1, 0.5, 0.36), Vector3(s * (float(t.clear) - 0.05), y + 1.55, e * 9.0), Color(0.55, 0.05, 0.04))      # a hose behind a red door
	# Indoors: benches back to back with the windows, tables, a counter.
	_box(m, &"concrete", Vector3(c.x - 0.2, 0.02, c.z - 0.2), Vector3(0, up + 0.012, 0), Color(0.52, 0.58, 0.56))
	_tables(m, up)
	for s: float in [-1.0, 1.0]:
		var at := s * (c.x * 0.5 - 0.5)
		_box(m, &"paint", Vector3(0.56, 0.1, c.z - 5.0), Vector3(at, up + 0.42, 0), Color(0.05, 0.2, 0.17))
		_box(m, &"paint", Vector3(0.12, 0.5, c.z - 5.0), Vector3(s * (c.x * 0.5 - 0.17), up + 0.7, 0), Color(0.05, 0.2, 0.17))
		_box(m, &"paint", Vector3(0.44, 0.36, c.z - 5.2), Vector3(at, up + 0.19, 0), WHITE * 0.6)
	_box(m, &"planks", Vector3(1.9, 1.0, 2.6), Vector3(0, up + 0.5, 0), Color(0.75, 0.55, 0.35))
	_box(m, &"paint", Vector3(2.0, 0.07, 2.7), Vector3(0, up + 1.05, 0), Color(0.3, 0.31, 0.3))
	for q: float in [-0.7, 0.1]:           # two urns, a stack of cups, a register
		_box(m, &"paint", Vector3(0.3, 0.52, 0.3), Vector3(-0.3, up + 1.34, q), Color(0.5, 0.5, 0.5))
		_box(m, &"paint", Vector3(0.06, 0.06, 0.12), Vector3(-0.3, up + 1.2, q + 0.2), DARK)
	for q in 3:
		_box(m, &"paint", Vector3(0.09, 0.18 + 0.05 * q, 0.09), Vector3(0.35, up + 1.17 + 0.025 * q, -0.9 + q * 0.16), WHITE)
	_box(m, &"paint", Vector3(0.36, 0.26, 0.34), Vector3(0.3, up + 1.2, 0.75), DARK)
	for s: float in [-1.0, 1.0]:           # the board on the roof that her line's name stands on
		_box(m, &"paint", Vector3(0.07, 0.98, 10.8), Vector3(s * (c.x * 0.5 + 0.38), up + c.y + 0.66, 0), GREEN)
		_box(m, &"paint", Vector3(0.09, 0.07, 10.8), Vector3(s * (c.x * 0.5 + 0.38), up + c.y + 1.15, 0), GOLD)
	var out: Node3D = Sounds._node(m)
	for s: float in [-1.0, 1.0]:
		for place: Array in [[Vector3(s * (x + 0.02), 0.72, s * 12.0), 0.0085], [Vector3(s * (float(Ferry.CABIN.x) * 0.5 + 0.45), up + Ferry.CABIN.y + 0.62, 0.0), 0.0085]]:
			var l := Label3D.new()
			l.text = name_.to_upper() if float(place[0].y) < 2.0 else "CASCARA STATE FERRIES"
			l.font_size = 96
			l.outline_size = 0
			l.pixel_size = place[1]
			l.modulate = Color(0.95, 0.93, 0.85)
			l.shaded = true
			l.position = place[0]
			l.rotation.y = s * PI * 0.5
			out.add_child(l)
	return out


## Four tables with a bench on both sides, what somebody left on them, a machine with cans by each door, the timetable on the wall.
static func _tables(m: Merge, y: float) -> void:
	const SEAT := Color(0.05, 0.2, 0.17)
	const LEFT: Array[Color] = [Color(0.62, 0.60, 0.55), Color(0.10, 0.20, 0.34), Color(0.45, 0.10, 0.06), Color(0.50, 0.42, 0.12)]
	for i in Ferry.TABLES.size():
		var at := Ferry.TABLES[i] + Vector3.UP * y
		_box(m, &"planks", Vector3(1.3, 0.05, 0.7), at + Vector3(0, 0.74, 0), Color(1.1, 0.85, 0.55))
		_box(m, &"paint", Vector3(1.32, 0.03, 0.72), at + Vector3(0, 0.71, 0), DARK)
		_box(m, &"paint", Vector3(0.12, 0.7, 0.4), at + Vector3(0, 0.35, 0), DARK)
		for s: float in [-1.0, 1.0]:
			_box(m, &"paint", Vector3(1.3, 0.09, 0.42), at + Vector3(0, 0.42, s * 0.78), SEAT)
			_box(m, &"paint", Vector3(1.3, 0.5, 0.07), at + Vector3(0, 0.72, s * 1.0), SEAT, Basis(Vector3.RIGHT, s * 0.12))
			_box(m, &"paint", Vector3(1.1, 0.38, 0.3), at + Vector3(0, 0.19, s * 0.78), WHITE * 0.6)
		_box(m, &"paint", Vector3(0.3, 0.012, 0.22), at + Vector3(-0.3 + 0.17 * i, 0.772, 0.1), LEFT[i], Basis(Vector3.UP, 0.4 * i - 0.5))
		_box(m, &"paint", Vector3(0.075, 0.11, 0.075), at + Vector3(0.42 - 0.2 * i, 0.82, -0.14), WHITE)
	for e: float in [-1.0, 1.0]:
		var z := e * (Ferry.CABIN.z * 0.5 - 0.5)
		_box(m, &"paint", Ferry.MACHINE, Vector3(e * 2.3, y + Ferry.MACHINE.y * 0.5, z), Color(0.42, 0.05, 0.04))
		_box(m, &"glow", Vector3(0.62, 1.05, 0.02), Vector3(e * 2.2, y + 1.22, z - e * (Ferry.MACHINE.z * 0.5 + 0.005)), Color(0.72, 0.85, 0.95), Basis(), Vector2(0.9, 0.0))
		for row in 4:
			for n in 5:
				_box(m, &"paint", Vector3(0.07, 0.13, 0.03), Vector3(e * 2.2 - 0.24 + n * 0.12, y + 0.84 + row * 0.25, z - e * (Ferry.MACHINE.z * 0.5 + 0.02)), LEFT[(row * 3 + n / 2) % 4])
		_box(m, &"paint", Vector3(0.5, 0.14, 0.02), Vector3(e * 2.2, y + 0.42, z - e * (Ferry.MACHINE.z * 0.5 + 0.005)), DARK)
		# The timetable and a chart of the lake, in frames beside the other wing of the door.
		var wall := e * (Ferry.CABIN.z * 0.5 - 0.12)
		for n in 2:
			var x := -e * (1.7 + n * 1.0)
			_box(m, &"paint", Vector3(0.74, 0.62, 0.03), Vector3(x, y + 0.6, wall), DARK)
			_box(m, &"paint", Vector3(0.66, 0.54, 0.03), Vector3(x, y + 0.6, wall - e * 0.008), WHITE if n == 0 else Color(0.18, 0.32, 0.38))
			for line in 5:
				_box(m, &"paint", Vector3(0.5 - 0.06 * (line % 3), 0.025, 0.03), Vector3(x, y + 0.78 - line * 0.09, wall - e * 0.012), DARK if n == 0 else Color(0.35, 0.42, 0.24))


static func _lamps(hull: Node3D) -> Array[Light3D]:
	var t := Ferry.row()
	var y := float(t.deck)
	var up := y + float(t.upper)
	var out: Array[Light3D] = []
	for z: float in [-8.0, 8.0]:
		var o := OmniLight3D.new()
		o.position = Vector3(0, up - 0.8, z)
		o.omni_range = 13.0
		o.light_color = Color(0.86, 0.95, 0.9)
		out.append(o)
	for z: float in [-4.5, 4.5]:
		var o := OmniLight3D.new()
		o.position = Vector3(0, up + 2.2, z)
		o.omni_range = 8.0
		o.light_color = Color(1.0, 0.82, 0.55)
		out.append(o)
	for e: float in [-1.0, 1.0]:
		var o := SpotLight3D.new()
		o.position = Vector3(0, up + Ferry.CABIN.y + 1.9, e * 8.6)
		o.rotation = Vector3(-0.75, PI if e > 0.0 else 0.0, 0)
		o.spot_range = 26.0
		o.spot_angle = 52.0
		o.light_color = Color(1.0, 0.9, 0.72)
		out.append(o)
	for o in out:
		o.shadow_enabled = false
		o.visible = false
		hull.add_child(o)
	return out


## Across an end of the deck: a gate of bars, red and white.
static func _bar() -> Node3D:
	var m := Merge.new()
	var w := float(Ferry.row().end) * 2.0 - 0.4
	for y: float in [0.3, 0.62]:
		_box(m, &"paint", Vector3(w, 0.05, 0.05), Vector3(0, y, 0), WHITE * 0.9)
	var n := 12
	for i in n:
		_box(m, &"paint", Vector3(w / n, 0.14, 0.08), Vector3(-w * 0.5 + (i + 0.5) * w / n, 0.95, 0), Color(0.55, 0.05, 0.04) if i % 2 == 0 else Color(0.66, 0.65, 0.61))
		_box(m, &"paint", Vector3(0.05, 0.75, 0.05), Vector3(-w * 0.5 + (i + 0.5) * w / n, 0.58, 0), WHITE * 0.9)
	return Sounds._node(m)


## What stands and hangs at a landing.
func _post(f: Ferry, end: int) -> Post:
	var p := Post.new()
	p.line = f
	p.end = end
	p.at = f.ends[end]
	var long := float(Ferry.row().span[0])
	var w := float(Ferry.row().span[1])
	var m := Merge.new()
	m.quad(&"road", 0, [Vector3(-w * 0.5, 0, 0), Vector3(-w * 0.5, 0, -long), Vector3(w * 0.5, 0, -long), Vector3(w * 0.5, 0, 0)] as Array[Vector3],
		[Vector2(-w * 0.5, 0), Vector2(-w * 0.5, long), Vector2(w * 0.5, long), Vector2(w * 0.5, 0)] as Array[Vector2], Color.WHITE, Vector2(w * 0.5, 0.0))
	for i in 12:                           # steel strips a tire holds on to, closer together toward the boat
		_box(m, &"paint", Vector3(w - 0.4, 0.018, 0.07), Vector3(0, 0.006, -long + 0.5 + i * 0.5), Color(0.30, 0.31, 0.31))
	for k: float in [-1.0, 1.0]:
		_box(m, &"paint", Vector3(0.35, 1.0, long - 0.8), Vector3(k * (w * 0.5 - 0.6), -0.52, -long * 0.5), GREEN)
		_box(m, &"paint", Vector3(0.14, 0.2, long), Vector3(k * w * 0.5, -0.1, -long * 0.5), GREEN)
		_rail(m, Vector3(k * (w * 0.5 - 0.07), 0, -0.1), Vector3(k * (w * 0.5 - 0.07), 0, -long + 1.2), 2.0)
		for i in 2:                        # the cables, up to the towers
			_box(m, &"paint", Vector3(0.06, 9.0, 0.06), Vector3(k * (w * 0.5 + 0.35), 4.2, -21.4 + i * 0.5), DARK)
		_box(m, &"paint", Vector3(1.0, 0.24, 0.9), Vector3(k * (w * 0.5 + 0.2), -0.3, -21.2), GREEN)
	for i in 6:
		_box(m, &"paint", Vector3(w - 1.0, 0.35, 0.2), Vector3(0, -0.6, -2.0 - i * 4.0), GREEN * 0.8)
	p.span = Sounds._node(m)
	add_child(p.span)
	var bar := Merge.new()
	for i in 10:
		_box(bar, &"paint", Vector3(w / 10.0, 0.16, 0.08), Vector3(-w * 0.5 + (i + 0.5) * w / 10.0, 0, 0), Color(0.55, 0.05, 0.04) if i % 2 == 0 else Color(0.66, 0.65, 0.61))
	p.arm = Sounds._node(bar)
	add_child(p.arm)
	# A post beside the line with a red and a green light, and the board.
	var b := Merge.new()
	for s: float in [-0.7, 0.7]:           # beside the picture on it, not across
		_box(b, &"paint", Vector3(0.1, 4.2, 0.1), Vector3(s * 1.36, 2.1, 0), DARK)
	_box(b, &"paint", Vector3(1.9, 1.7, 0.12), Vector3(0, 3.5, 0), Color(0.02, 0.12, 0.3))
	for s: float in [-1.0, 1.0]:
		var z := s * 0.066
		for part: Array in [[1.3, 0.16, 3.42], [1.0, 0.1, 3.31], [0.74, 0.2, 3.62], [0.3, 0.16, 3.82]]:      # a ferry
			_box(b, &"glow", Vector3(part[0], part[1], 0.01), Vector3(0, part[2], z), WHITE, Basis(), Vector2(0.8, 0))
		_box(b, &"glow", Vector3(1.6, 0.04, 0.01), Vector3(0, 3.18, z), Color(0.3, 0.55, 0.75), Basis(), Vector2(0.8, 0))
	_box(b, &"paint", Vector3(0.5, 0.95, 0.3), Vector3(1.42, 3.6, 0), DARK)
	_box(b, &"paint", Vector3(0.4, 0.08, 0.1), Vector3(1.05, 3.6, 0), DARK)
	p.board = Sounds._node(b)
	for i in 2:
		var g := Merge.new()
		var c := Color(1.0, 0.04, 0.02) if i == 0 else Color(0.05, 1.0, 0.3)
		for s: float in [-1.0, 1.0]:
			_box(g, &"glow", Vector3(0.28, 0.28, 0.02), Vector3(1.42, 3.82 - i * 0.42, s * 0.155), c, Basis(), Vector2(3.0, 0))
		var n: Node3D = Sounds._node(g)
		p.board.add_child(n)
		p.lights.append(n)
	for s: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.font_size = 80
		l.outline_size = 0
		l.pixel_size = 0.0042
		l.modulate = Color(1.0, 0.8, 0.35)
		l.position = Vector3(0, 2.92, s * 0.07)
		l.rotation.y = 0.0 if s > 0.0 else PI
		l.visibility_range_end = 90.0
		p.board.add_child(l)
		p.labels.append(l)
	add_child(p.board)
	p.bell = _player(Sounds._bell(), 8.0, 220.0)
	p.motor = _player(Sounds._hum(), 9.0, 240.0)
	return p


# ------------------------------------------------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	var t0 := Cost.begin()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_eye = Vector3(cam.global_position.x + world.offset_x, cam.global_position.y, cam.global_position.z + world.offset_z)
	for l in _looks:
		_sail(l, delta)
	_trails()
	_inside.begin(delta, cam)
	for l in _looks:
		_fill(l)
	_inside.finish()
	_slow -= delta
	var tell := _slow <= 0.0
	if tell:
		_slow = 0.5
	for p in _posts:
		_land(p, tell)
	Cost.end(&"boats", t0)


func _sail(l: Look, delta: float) -> void:
	var b := l.boat
	var away := _eye.distance_to(b.xf.origin)
	l.hull.visible = away < FAR
	var xf := b.hull.get_global_transform_interpolated()
	l.hull.transform = xf
	l.small.visible = away < INSIDE
	for i in 2:
		l.bars[i].visible = away < 500.0
		l.bars[i].transform = b.ramps[i].get_global_transform_interpolated()
	for i in l.lamps.size():
		var on := maxf(Mats.night_now, 0.3 if i < 2 else 0.0)      # it is dark between the cars by day too
		l.lamps[i].visible = away < 260.0 and on > 0.05
		l.lamps[i].light_energy = [2.6, 2.6, 1.8, 1.8, 7.0, 7.0][i] * on * (1.0 - smoothstep(190.0, 260.0, away))
	var v := b.vel.length()
	l.engine.position = xf.origin + Vector3.UP * 2.0
	l.horn.position = xf * Vector3(0, 13, 0)
	if (away < 420.0) != l.engine.playing:
		l.engine.playing = away < 420.0
	l.engine.pitch_scale = lerpf(l.engine.pitch_scale, 0.34 + 0.035 * v, 1.0 - exp(-1.2 * delta))
	l.engine.volume_db = lerpf(l.engine.volume_db, -7.0 + minf(v, 9.0) * 0.9, 1.0 - exp(-1.2 * delta))
	var c := Boats.course(b.k, boats.clock)
	var goes := float(c.wait) < 6.0 and float(c.s) == 0.0
	if goes and not l.blew and away < 2600.0:
		l.horn.play()
	l.blew = goes
	if v > 0.4 and away < 420.0:
		var d := b.vel / v
		var side := Vector3(-d.z, 0, d.x)
		var k := clampf(v / 9.0, 0.0, 1.0)
		sea.stir(b.xf.origin - d * (b.half.y + 1.0), 6.0, k)
		for s: float in [-1.0, 1.0]:
			sea.stir(b.xf.origin + d * (b.half.y - 3.0) + side * s * 6.4, 3.4, 0.8 * k)
	if l.leg < 0 or int(c.leg) != l.leg and away > NEAR:
		l.leg = int(c.leg)
		l.party = hash([b.k, l.leg, int(Clock.game_s / 3600.0)])


func _land(p: Post, tell: bool) -> void:
	var l := p.at
	var away := _eye.distance_to(l.hinge)
	p.span.visible = away < 1200.0
	p.span.transform = l.span.get_global_transform_interpolated()
	p.arm.visible = away < 400.0
	p.arm.transform = l.arm.get_global_transform_interpolated()
	p.board.visible = away < 500.0
	var at := l.hinge - l.out * 26.0 + l.right() * 5.2 + Vector3.UP * 0.15
	p.board.transform = Transform3D(Basis.looking_at(l.out), world.from_world(at.x, at.y, at.z))
	p.bell.position = p.arm.position + Vector3.UP * 2.0
	p.motor.position = p.span.position + l.out * 18.0
	var moves := absf(l.down - p.was) > 0.00001
	if moves != p.motor.playing and away < 260.0:
		p.motor.playing = moves
	var d := p.line.due(p.end, boats.clock)
	var open := p.line.boards(p.end, boats.clock)
	(p.lights[0] as Node3D).visible = not open
	(p.lights[1] as Node3D).visible = open
	if l.down < p.was and p.was >= 0.999 and away < 260.0:
		p.bell.play()
	p.was = l.down
	if tell:
		var text := "%d MIN" % ceili(float(d[0]) / 60.0) if float(d[0]) > 60.0 else "%d" % (ceili(float(d[0]) / 5.0) * 5)
		for n in p.labels:
			if n.text != text:
				n.text = text


## The wash of the screws, and a wave from each side of the bow.
func _trails() -> void:
	_trail.clear_surfaces()
	for l in _looks:
		var b := l.boat
		if _eye.distance_to(b.xf.origin) > 900.0 or b.vel.length() < 0.6 and float(Boats.course(b.k, boats.clock - 300.0).v) < 0.6:
			continue
		var at: Array = []
		for i in 33:
			var ago := i * i * 0.026
			var p := Boats.pose(b.k, boats.clock - ago * Clock.TICK_HZ)
			var v: Vector3 = p[1]
			if v.length() < 0.3:
				break
			at.append([(p[0] as Transform3D).origin, v.normalized(), clampf(v.length() / 9.0, 0.0, 1.0), ago, float(Boats.course(b.k, boats.clock - ago * Clock.TICK_HZ).s)])
		if at.size() < 3:
			continue
		for way: Array in [[-25.0, 0.0, 0.0, 3.8, 0.3, 0.95], [24.0, 5.0, 0.7, 0.8, 0.2, 0.7], [24.0, -5.0, -0.7, 0.8, 0.2, 0.7]]:
			_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _foam)
			for x: Array in at:
				var d: Vector3 = x[1]
				var side := Vector3(-d.z, 0, d.x)
				var ago: float = x[3]
				var mid := (x[0] as Vector3) + d * float(way[0]) + side * (float(way[1]) + float(way[2]) * minf(ago, 18.0))
				var half := float(way[3]) + float(way[4]) * ago
				var strong := float(way[5]) * float(x[2]) * smoothstep(26.0, 3.0, ago)
				for k: float in [-1.0, 1.0]:
					var q := mid + side * half * k
					_trail.surface_set_normal(Vector3.UP)
					_trail.surface_set_color(Color(0.8, 0.86, 0.86, strong))
					_trail.surface_set_uv(Vector2(k * half * 0.12 + float(way[1]), float(x[4]) * 0.09))
					_trail.surface_add_vertex(world.from_world(q.x, Sea.height(q.x, q.z) + 0.06, q.z))
			_trail.surface_end()


## Who steers, who sells the coffee, who sits by the windows, who leans on the rail outside when it doesn't rain.
func _fill(l: Look) -> void:
	var b := l.boat
	if _eye.distance_to(b.xf.origin) > NEAR:
		return
	var t := Ferry.row()
	var xf := b.hull.get_global_transform_interpolated()
	var yaw := b.flat.basis.get_euler().y
	var up := float(t.deck) + float(t.upper)
	var first := 1 + b.k * 1000
	var e := -1.0 if int(Boats.course(b.k, boats.clock).leg) == 0 else 1.0
	_show(first, xf * Vector3(0.4, up + Ferry.CABIN.y + 0.16, e * 5.4), yaw + (0.0 if e < 0.0 else PI), Body.Mode.GROUND)
	_show(first + 1, xf * Vector3(1.3, up, 0.2), yaw + PI * 0.5, Body.Mode.GROUND)
	var r := RandomNumberGenerator.new()
	r.seed = l.party
	var full := r.randf_range(0.15, 0.7)
	for i in 18:
		var there := r.randf() < full
		var who := 2 + r.randi() % 990
		var off := r.randf_range(-0.12, 0.12)
		var does: int = [0, 0, 8, 0][r.randi() % 4]
		if not there:
			continue
		var s := -1.0 if i < 9 else 1.0
		_show(first + who, xf * Vector3(s * (Ferry.CABIN.x * 0.5 - 0.62), up, -5.4 + (i % 9) * 1.35 + off), yaw + s * PI * 0.5, Body.Mode.REST, does)
	for i in Ferry.TABLES.size() * 4:      # at the tables, across from each other
		var there := r.randf() < full * 0.8
		var who := 2 + r.randi() % 990
		var does: int = [0, 8, 0][r.randi() % 3]
		var side := -1.0 if i % 2 == 0 else 1.0
		if there:
			var at := Ferry.TABLES[i / 4] + Vector3(-0.32 if i % 4 < 2 else 0.32, up, side * 0.76)
			_show(first + who, xf * at, yaw + (0.0 if side > 0.0 else PI), Body.Mode.REST, does)
	for i in 5:
		var there := r.randf() < full * 0.8
		var who := 2 + r.randi() % 990
		var z := r.randf_range(-12.0, 12.0)
		var s := -1.0 if r.randf() < 0.5 else 1.0
		if there and float(weather.values.rain) < 0.1:
			_show(first + who, xf * Vector3(s * (float(t.half[0]) - 0.55), up, z), yaw - s * PI * 0.5, Body.Mode.GROUND)


func _show(id: int, at: Vector3, yaw: float, mode: int, gesture: int = 0) -> void:
	_inside.show_one(id, {"at": at, "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": Vector3.ZERO, "mode": mode, "stance": 0, "aiming": false,
		"high": false, "stun": false, "gesture": gesture, "way": 1.0, "under": false, "gun": "", "raised": false, "loading": false, "carry": false, "lean": false}, BoatsView._wears)
