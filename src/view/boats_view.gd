extends Node3D
## The water taxis (src/world/boats.gd) as one sees and hears them: the hulls and their ramps, who sits in the cabin and who
## steers, the engine, the horn before they leave, the wake, and the boards at the docks that say when the next one comes.
## Child of the floating origin.

const Boats := preload("res://src/world/boats.gd")
const Origin := preload("res://src/world/origin.gd")
const Mats := preload("res://src/view/materials.gd")
const SoftBox := preload("res://src/view/soft_box.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Person := preload("res://src/view/person.gd")
const Crowd := preload("res://src/view/crowd.gd")
const Body := preload("res://src/actors/body.gd")
const Sounds := preload("res://src/view/drawbridge_view.gd")
const Sea := preload("res://src/world/sea.gd")
const SeaView := preload("res://src/view/sea_view.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 1400.0                # m
const NEAR := 90.0                 # m where one can tell who is in there
const QUAY := 3.74
const SEATS := 6                   # on each side
const WHITE := Color(0.62, 0.62, 0.57)
const HULL := Color(0.03, 0.12, 0.16)
const BAND := Color(0.62, 0.26, 0.03)
const DARK := Color(0.07, 0.08, 0.08)

class Look:
	var boat: Boats.Boat
	var hull: Node3D
	var ramps: Array[Node3D] = []
	var lamps: Array[Light3D] = []
	var engine: AudioStreamPlayer3D
	var horn: AudioStreamPlayer3D
	var blew := false
	var party := 0                 # who is in it: changes while nobody looks
	var chosen := -1               # the leg that was for

var world: Origin
var boats: Boats
var sea: SeaView
var _looks: Array[Look] = []
var _inside := Crowd.new()         # not among the others: they are only a picture
var _trail := ImmediateMesh.new()
var _foam := StandardMaterial3D.new()
var _boards: Array = []            # [z of the dock, node, labels]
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
	for b in Boats.taxis():
		var l := Look.new()
		l.boat = b
		l.hull = _hull(b.k)
		_name(l.hull, b.name)
		l.lamps = _lamps(l.hull)
		add_child(l.hull)
		for i in 2:
			var r := _ramp()
			add_child(r)
			l.ramps.append(r)
		l.engine = _player(hum, 9.0, 260.0)
		l.horn = _player(horn, 45.0, 1500.0)
		l.horn.pitch_scale = 1.5 + 0.18 * b.k
		_looks.append(l)
	for z: float in Boats.row.stops if not _looks.is_empty() else []:
		_board(z)
	_foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foam.vertex_color_use_as_albedo = true
	_foam.albedo_texture = _bubbles()
	_foam.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_foam.roughness = 1.0
	_foam.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := MeshInstance3D.new()
	n.mesh = _trail
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 200.0
	add_child(n)


## White with holes in it, the same on all four sides.
static func _bubbles() -> ImageTexture:
	var f := FastNoiseLite.new()
	f.seed = 7
	f.frequency = 0.055
	f.fractal_octaves = 4
	var noise := f.get_seamless_image(128, 128)
	noise.convert(Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			noise.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.42, 0.72, noise.get_pixel(x, y).r)))
	noise.generate_mipmaps()
	return ImageTexture.create_from_image(noise)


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


static func _disc(m: Merge, at: Vector3, thick: float, r: float, c: Color) -> void:
	m.add(&"paint", 0, SoftBox.arrays(Vector3(thick, r * 2.0, r * 2.0), c, 0.0, ["x", r]), Transform3D(Basis(), at))


## The light in the cabin and the ones over both decks, once it gets dark.
static func _lamps(hull: Node3D) -> Array[Light3D]:
	var out: Array[Light3D] = []
	for z: float in [-2.6, 2.6]:
		var o := OmniLight3D.new()
		o.position = Vector3(0, Boats.DECK + 2.1, z)
		o.omni_range = 6.0
		o.light_color = Color(1.0, 0.82, 0.55)
		out.append(o)
	for e: float in [-1.0, 1.0]:
		var o := SpotLight3D.new()
		o.position = Vector3(0, Boats.DECK + Boats.CABIN.y + 0.5, e * 5.0)
		o.rotation = Vector3(-0.95, PI if e > 0.0 else 0.0, 0)
		o.spot_range = 12.0
		o.spot_angle = 58.0
		o.light_color = Color(1.0, 0.9, 0.72)
		out.append(o)
	for o in out:
		o.shadow_enabled = false
		o.visible = false
		hull.add_child(o)
	return out


static func _hull(k: int) -> Node3D:
	var m := Merge.new()
	var deck := Boats.DECK
	var x := Boats.HALF.x
	var ribs: Array = [[-11.0, 2.15], [-7.9, x], [7.9, x], [11.0, 2.15]]      # z, half its width
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for i in 3:
		var a: Array = ribs[i]
		var b: Array = ribs[i + 1]
		for s: float in [-1.0, 1.0]:
			for band: Array in [[-0.9, 0.16, 0.72, 0.93, Color(0.17, 0.045, 0.03)], [0.16, 0.74, 0.93, 1.0, HULL], [0.74, deck, 1.0, 1.0, BAND]]:
				var p: Array[Vector3] = [Vector3(s * float(a[1]) * float(band[2]), band[0], a[0]), Vector3(s * float(a[1]) * float(band[3]), band[1], a[0]),
					Vector3(s * float(b[1]) * float(band[3]), band[1], b[0]), Vector3(s * float(b[1]) * float(band[2]), band[0], b[0])]
				if s > 0.0:
					p.reverse()
				m.quad(&"paint", 0, p, none, band[4])
		m.quad(&"planks", 0, [Vector3(-float(a[1]), deck, a[0]), Vector3(float(a[1]), deck, a[0]), Vector3(float(b[1]), deck, b[0]), Vector3(-float(b[1]), deck, b[0])] as Array[Vector3],
			[Vector2(-3, float(a[0])), Vector2(3, float(a[0])), Vector2(3, float(b[0])), Vector2(-3, float(b[0]))] as Array[Vector2], Color(0.8, 0.8, 0.78))
	for e: float in [-1.0, 1.0]:
		for band: Array in [[-0.9, 0.16, 0.72, 0.93, Color(0.17, 0.045, 0.03)], [0.16, 0.74, 0.93, 1.0, HULL], [0.74, deck, 1.0, 1.0, BAND]]:
			var q: Array[Vector3] = [Vector3(2.15 * float(band[2]), band[0], e * 11.0), Vector3(2.15 * float(band[3]), band[1], e * 11.0),
				Vector3(-2.15 * float(band[3]), band[1], e * 11.0), Vector3(-2.15 * float(band[2]), band[0], e * 11.0)]
			if e > 0.0:
				q.reverse()
			m.quad(&"paint", 0, q, none, band[4])
		for i in 5:                    # tires for the dock
			_box(m, &"paint", Vector3(0.2, 0.62, 0.62), Vector3(e * (x + 0.08), 0.62, -7.0 + i * 3.5 + (0.0 if i != 2 else 1.7)), DARK)
		# Rails: posts, two bars and a cap, open in the middle where the ramp is.
		for s: float in [-1.0, 1.0]:
			var long := 8.0 - Boats.DOOR
			_rail(m, Vector3(s * (x - 0.08), deck, e * Boats.DOOR), Vector3(s * (x - 0.08), deck, e * (Boats.DOOR + long)), 5)
			_rail(m, Vector3(s * (x - 0.08), deck, e * 8.0), Vector3(s * 2.12, deck, e * 10.9), 2)
			_box(m, &"glow", Vector3(0.12, 0.16, 0.2), Vector3(s * 1.36, deck + 3.9, e * 1.1), Color(0.02, 1.0, 0.18) if s * e > 0.0 else Color(1.0, 0.03, 0.02), Basis(), Vector2(1.7, 0.0))
		_rail(m, Vector3(-2.12, deck, e * 10.9), Vector3(2.12, deck, e * 10.9), 4)
		_box(m, &"planks", Vector3(3.0, 0.07, 0.5), Vector3(0, deck + 0.44, e * 4.92), Color(1.2, 0.95, 0.65))      # a bench against the cabin
		for s: float in [-1.2, 0.0, 1.2]:
			_box(m, &"paint", Vector3(0.08, 0.42, 0.42), Vector3(s, deck + 0.21, e * 4.92), DARK)
		_box(m, &"paint", Vector3(0.9, 0.5, 0.5), Vector3(e * 1.5, deck + 0.25, e * 9.9), Color(0.5, 0.13, 0.03))      # life vests
		_box(m, &"paint", Vector3(0.24, 0.42, 0.24), Vector3(-e * 1.5, deck + 0.21, e * 10.3), DARK)                  # what it is tied to
	_cabin(m)
	# On the roof: rafts, the wheelhouse, a mast with a lamp and the little flag of the line.
	var top := deck + Boats.CABIN.y + 0.14
	for e: float in [-1.0, 1.0]:
		for s: float in [-0.9, 0.9]:
			_box(m, &"paint", Vector3(0.66, 0.6, 1.1), Vector3(s, top + 0.34, e * 3.2), Color(0.75, 0.75, 0.72))
			_box(m, &"paint", Vector3(0.7, 0.08, 1.14), Vector3(s, top + 0.34, e * 3.2), DARK)
	_house(m, top)
	_box(m, &"paint", Vector3(0.1, 2.4, 0.1), Vector3(0, top + 3.0, 0.9), WHITE * 0.8)
	_box(m, &"paint", Vector3(1.2, 0.08, 0.16), Vector3(0, top + 3.0, 0.9), WHITE * 0.8)
	_box(m, &"glow", Vector3(0.18, 0.2, 0.18), Vector3(0, top + 4.25, 0.9), Color(1.0, 0.95, 0.8), Basis(), Vector2(5.0, 0.0))
	_box(m, &"paint", Vector3(0.02, 0.42, 0.7), Vector3(0, top + 3.7, 1.3), BAND if k == 0 else Color(0.1, 0.35, 0.3))
	var out: Node3D = Sounds._node(m)
	out.add_child(_panes(top))
	return out


static func _rail(m: Merge, a: Vector3, b: Vector3, posts: int) -> void:
	var way := b - a
	var turn := Basis(Vector3.UP, atan2(way.x, way.z))
	var mid := (a + b) * 0.5
	for y: float in [0.38, 0.7]:
		_box(m, &"paint", Vector3(0.045, 0.045, way.length()), mid + Vector3.UP * y, WHITE * 0.9, turn)
	_box(m, &"planks", Vector3(0.13, 0.05, way.length()), mid + Vector3.UP * 1.04, Color(1.1, 0.8, 0.5), turn)
	for i in posts + 1:
		_box(m, &"paint", Vector3(0.06, 1.02, 0.06), a.lerp(b, i / float(posts)) + Vector3.UP * 0.51, WHITE * 0.9, turn)


## Walls with windows all round, two long benches to sit on and lamps under the ceiling.
static func _cabin(m: Merge) -> void:
	var c := Boats.CABIN
	var y := Boats.DECK
	for s: float in [-1.0, 1.0]:
		_box(m, &"paint", Vector3(0.1, 0.9, c.z), Vector3(s * (c.x * 0.5 - 0.05), y + 0.45, 0), WHITE)
		_box(m, &"paint", Vector3(0.1, 0.5, c.z), Vector3(s * (c.x * 0.5 - 0.05), y + 2.15, 0), WHITE)
		_box(m, &"paint", Vector3(0.02, 0.12, c.z), Vector3(s * (c.x * 0.5 + 0.01), y + 0.8, 0), BAND)
		for i in 7:
			_box(m, &"paint", Vector3(0.11, 1.0, 0.13), Vector3(s * (c.x * 0.5 - 0.05), y + 1.4, -c.z * 0.5 + 0.06 + i * (c.z - 0.12) / 6.0), WHITE)
		_box(m, &"paint", Vector3(c.x, 0.9, 0.1), Vector3(0, y + 0.45, s * (c.z * 0.5 - 0.05)), WHITE)
		_box(m, &"paint", Vector3(c.x, 0.5, 0.1), Vector3(0, y + 2.15, s * (c.z * 0.5 - 0.05)), WHITE)
		for q: float in [-0.55, 0.55]:
			_box(m, &"paint", Vector3(0.12, 1.0, 0.11), Vector3(q, y + 1.4, s * (c.z * 0.5 - 0.05)), WHITE)
		_box(m, &"paint", Vector3(0.96, 1.95, 0.03), Vector3(0, y + 0.98, s * (c.z * 0.5 + 0.005)), HULL * 1.6)      # the door
		_box(m, &"paint", Vector3(0.05, 0.18, 0.06), Vector3(0.36, y + 0.98, s * (c.z * 0.5 + 0.04)), WHITE)
		_box(m, &"paint", Vector3(0.5, 0.08, c.z - 0.6), Vector3(s * 1.55, y + 0.44, 0), Color(0.05, 0.16, 0.2))
		_box(m, &"paint", Vector3(0.4, 0.4, c.z - 0.7), Vector3(s * 1.6, y + 0.2, 0), WHITE * 0.6)
		_box(m, &"glow", Vector3(0.16, 0.04, c.z - 1.6), Vector3(s * 0.9, y + 2.36, 0), Color(1.0, 0.86, 0.6), Basis(), Vector2(1.6, 0.0))
		var ring := Vector3(s * (c.x * 0.5 + 0.06), y + 0.42, s * 2.6)
		_disc(m, ring, 0.10, 0.32, Color(0.62, 0.16, 0.05))
		_disc(m, ring + Vector3(s * 0.012, 0, 0), 0.09, 0.19, WHITE * 0.75)
		for a: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
			_box(m, &"paint", Vector3(0.115, 0.1, 0.1), ring + a * 0.25, WHITE)
	_box(m, &"paint", Vector3(c.x + 0.7, 0.14, c.z + 0.9), Vector3(0, y + c.y + 0.07, 0), WHITE * 0.85)
	_box(m, &"concrete", Vector3(c.x - 0.2, 0.02, c.z - 0.2), Vector3(0, y + 0.02, 0), Color(0.4, 0.42, 0.45))


static func _house(m: Merge, y: float) -> void:
	for s: float in [-1.0, 1.0]:
		_box(m, &"paint", Vector3(0.09, 0.85, 2.8), Vector3(s * 1.255, y + 0.42, 0), WHITE)
		_box(m, &"paint", Vector3(2.6, 0.85, 0.09), Vector3(0, y + 0.42, s * 1.355), WHITE)
		for q: float in [-1.0, 0.0, 1.0]:
			_box(m, &"paint", Vector3(0.1, 0.9, 0.1), Vector3(s * 1.25, y + 1.3, q * 1.35), WHITE)
		_box(m, &"paint", Vector3(0.8, 0.9, 0.4), Vector3(0, y + 0.45, s * 1.05), DARK)      # a console at each end
	_box(m, &"paint", Vector3(2.9, 0.12, 3.1), Vector3(0, y + 1.82, 0), BAND)


## Glass, in one piece.
static func _panes(top: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Boats.CABIN
	var y := Boats.DECK
	for r: Array in [[c.x * 0.5 - 0.05, c.z * 0.5 - 0.05, y + 0.9, y + 1.9], [1.255, 1.355, top + 0.85, top + 1.76]]:
		var x: float = r[0]
		var z: float = r[1]
		var round_: Array[Vector2] = [Vector2(-x, -z), Vector2(x, -z), Vector2(x, z), Vector2(-x, z)]
		for i in 4:
			var a := round_[i]
			var b := round_[(i + 1) % 4]
			st.set_normal(Vector3(a.x + b.x, 0, a.y + b.y).normalized())
			for v: Vector3 in [Vector3(a.x, r[2], a.y), Vector3(b.x, r[3], b.y), Vector3(a.x, r[3], a.y), Vector3(a.x, r[2], a.y), Vector3(b.x, r[2], b.y), Vector3(b.x, r[3], b.y)]:
				st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.10, 0.16, 0.17, 0.34)
	m.roughness = 0.08
	m.metallic_specular = 0.8
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = m
	return n


## Along +x from its hinge, with slats to hold a shoe.
static func _ramp() -> Node3D:
	var m := Merge.new()
	var wide := Boats.DOOR * 2.0 - 0.04
	_box(m, &"paint", Vector3(Boats.RAMP, 0.07, wide), Vector3(Boats.RAMP * 0.5, -0.045, 0), WHITE * 0.75)
	for i in 6:
		_box(m, &"paint", Vector3(0.04, 0.025, wide - 0.1), Vector3(0.18 + i * 0.28, 0.0, 0), Color(0.62, 0.5, 0.06))
	return Sounds._node(m)


static func _name(hull: Node3D, text: String) -> void:
	for s: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = text.to_upper()
		l.font_size = 64
		l.outline_size = 0
		l.pixel_size = 0.0044
		l.modulate = Color(0.95, 0.93, 0.85)
		l.shaded = true
		l.position = Vector3(s * (Boats.HALF.x + 0.005), 0.45, s * -5.0)
		l.rotation.y = s * PI * 0.5
		l.visibility_range_end = 140.0
		hull.add_child(l)


## On the quay beside the gangway: a boat on a blue board and how long until the next one is here.
func _board(z: float) -> void:
	var m := Merge.new()
	_box(m, &"paint", Vector3(0.12, 3.1, 0.12), Vector3(0, 1.55, 0), DARK)
	_box(m, &"paint", Vector3(0.1, 1.15, 1.0), Vector3(0, 2.6, 0), Color(0.02, 0.12, 0.3))
	for s: float in [-1.0, 1.0]:
		var x := s * 0.055
		_box(m, &"glow", Vector3(0.01, 0.1, 0.62), Vector3(x, 2.66, 0), WHITE, Basis(), Vector2(0.8, 0))
		_box(m, &"glow", Vector3(0.01, 0.07, 0.46), Vector3(x, 2.58, 0), WHITE, Basis(), Vector2(0.8, 0))
		_box(m, &"glow", Vector3(0.01, 0.13, 0.34), Vector3(x, 2.79, 0), WHITE, Basis(), Vector2(0.8, 0))
		_box(m, &"glow", Vector3(0.01, 0.12, 0.09), Vector3(x, 2.92, -0.05), WHITE, Basis(), Vector2(0.8, 0))
		_box(m, &"glow", Vector3(0.01, 0.03, 0.74), Vector3(x, 2.48, 0), Color(0.3, 0.55, 0.75), Basis(), Vector2(0.8, 0))
	var n: Node3D = Sounds._node(m)
	var labels: Array[Label3D] = []
	for s: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.font_size = 72
		l.outline_size = 0
		l.pixel_size = 0.0036
		l.modulate = Color(1.0, 0.8, 0.35)
		l.position = Vector3(s * 0.06, 2.25, 0)
		l.rotation.y = s * PI * 0.5
		l.visibility_range_end = 60.0
		n.add_child(l)
		labels.append(l)
	add_child(n)
	_boards.append([z, n, labels])


# ------------------------------------------------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	var t0 := Cost.begin()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_eye = Vector3(cam.global_position.x + world.offset_x, cam.global_position.y, cam.global_position.z + world.offset_z)
	var near: Look = null              # the water shows eight wakes, no more
	for l in _looks:
		if near == null or _eye.distance_squared_to(l.boat.xf.origin) < _eye.distance_squared_to(near.boat.xf.origin):
			near = l
	for l in _looks:
		var b := l.boat
		var xf := b.hull.get_global_transform_interpolated()
		var away := _eye.distance_to(b.xf.origin)
		var v := b.vel.length()
		l.hull.visible = away < FAR
		l.hull.transform = xf
		for i in l.lamps.size():
			l.lamps[i].visible = away < 160.0 and Mats.night_now > 0.05
			l.lamps[i].light_energy = (7.0 if i < 2 else 9.0) * Mats.night_now * (1.0 - smoothstep(110.0, 160.0, away))
		for i in 2:
			l.ramps[i].visible = away < 400.0
			l.ramps[i].transform = b.ramps[i].get_global_transform_interpolated()
		l.engine.position = xf.origin + Vector3.UP * 0.5
		l.horn.position = xf * Vector3(0, 6, 0)
		if (away < 260.0) != l.engine.playing:
			l.engine.playing = away < 260.0
		l.engine.pitch_scale = lerpf(l.engine.pitch_scale, 0.62 + 0.09 * v, 1.0 - exp(-2.0 * delta))
		l.engine.volume_db = lerpf(l.engine.volume_db, -9.0 + minf(v, 11.0) * 0.8, 1.0 - exp(-2.0 * delta))
		var c := Boats.course(b.k, boats.clock)
		var goes := float(c.wait) < 5.0 and float(c.s) == 0.0
		if goes and not l.blew and away < 1500.0:
			l.horn.play()
		l.blew = goes
		if l == near and away < 320.0 and v > 0.4:
			_wake(b, v)
		_party(l, away, int(c.leg))
	_trails()
	_inside.begin(delta, cam)
	_fill()
	_inside.finish()
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		_tell()
	for x: Array in _boards:
		(x[1] as Node3D).position = world.from_world(-239.55, QUAY, float(x[0]) - 2.4)
	Cost.end(&"boats", t0)


## Water thrown aside at the front, and what the screw leaves behind.
func _wake(b: Boats.Boat, v: float) -> void:
	var d := b.vel / v
	var side := Vector3(-d.z, 0, d.x)
	var o := b.xf.origin
	var k := clampf(v / 9.0, 0.0, 1.0)
	sea.stir(o - d * 11.0, 3.6, 0.9 * k)
	for s: float in [-1.0, 1.0]:
		sea.stir(o + d * 9.0 + side * s * 3.2, 2.6, 0.9 * k)


func _tell() -> void:
	for x: Array in _boards:
		var s := Boats.due(x[0], boats.clock)
		var text := "NOW" if s <= 0.0 else "%d MIN" % ceili(s / 60.0)
		for l: Label3D in x[2]:
			if l.text != text:
				l.text = text


## What lies on the water behind them: where they were over the last seconds is in the timetable. The wash of the screws in
## the middle, and the two waves from the bow, further out the older they are.
func _trails() -> void:
	_trail.clear_surfaces()
	for l in _looks:
		var b := l.boat
		if _eye.distance_to(b.xf.origin) > 420.0 or b.vel.length() < 0.6 and float(Boats.course(b.k, boats.clock - 300.0).v) < 0.6:
			continue
		var at: Array = []             # [middle, ahead, how strong, s ago, m from the dock]
		for i in 31:
			var ago := i * i * 0.0145
			var p := Boats.pose(b.k, boats.clock - ago * Clock.TICK_HZ)
			var v: Vector3 = p[1]
			if v.length() < 0.3:
				break
			var d := v.normalized()
			at.append([(p[0] as Transform3D).origin, d, clampf(v.length() / 9.0, 0.0, 1.0), ago, float(Boats.course(b.k, boats.clock - ago * Clock.TICK_HZ).s)])
		if at.size() < 3:
			continue
		for way: Array in [[-10.0, 0.0, 0.0, 1.7, 0.26, 0.95], [9.5, 2.1, 0.62, 0.55, 0.12, 0.6], [9.5, -2.1, -0.62, 0.55, 0.12, 0.6]]:
			_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _foam)
			for i in at.size():
				var x: Array = at[i]
				var d: Vector3 = x[1]
				var side := Vector3(-d.z, 0, d.x)
				var ago: float = x[3]
				var mid := (x[0] as Vector3) + d * float(way[0]) + side * (float(way[1]) + float(way[2]) * minf(ago, 11.0))
				var half := float(way[3]) + float(way[4]) * ago
				var strong := float(way[5]) * float(x[2]) * smoothstep(13.0, 2.0, ago)
				for k: float in [-1.0, 1.0]:
					var q := mid + side * half * k
					_trail.surface_set_normal(Vector3.UP)
					_trail.surface_set_color(Color(0.8, 0.86, 0.86, strong))
					_trail.surface_set_uv(Vector2(k * half * 0.16 + float(way[1]), float(x[4]) * 0.12))
					_trail.surface_add_vertex(world.from_world(q.x, Sea.height(q.x, q.z) + 0.05, q.z))
			_trail.surface_end()


## Others get on at every dock. Nobody is made to vanish in front of us.
static func _party(l: Look, away: float, leg: int) -> void:
	if l.chosen < 0 or leg != l.chosen and away > NEAR:
		l.chosen = leg
		l.party = hash([l.boat.k, leg, int(Clock.game_s / 3600.0)])


## Who steers, and who sits inside.
func _fill() -> void:
	for l in _looks:
		var b := l.boat
		if _eye.distance_to(b.xf.origin) > NEAR:
			continue
		var xf := l.boat.hull.get_global_transform_interpolated()
		var yaw := b.flat.basis.get_euler().y
		var ahead := atan2(-b.vel.x, -b.vel.z) if b.vel.length() > 0.5 else PI * 0.5      # out again the way it came in
		var first := 1 + b.k * 1000
		_show(first, xf * Vector3(0, Boats.DECK + Boats.CABIN.y + 0.14, 0), ahead, Body.Mode.GROUND)
		var r := RandomNumberGenerator.new()
		r.seed = l.party
		var full := r.randf_range(0.2, 0.75)
		for i in SEATS * 2:
			var there := r.randf() < full
			var who := 1 + r.randi() % 998
			if not there:
				continue
			var s := -1.0 if i < SEATS else 1.0
			var at := Vector3(s * 1.5, Boats.DECK, -3.5 + (i % SEATS) * 1.4 + r.randf_range(-0.15, 0.15))
			_show(first + who, xf * at, yaw + s * PI * 0.5, Body.Mode.REST, [0, 0, 8, 0][r.randi() % 4])


func _show(id: int, at: Vector3, yaw: float, mode: int, gesture: int = 0) -> void:
	_inside.show_one(id, {"at": at, "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": Vector3.ZERO, "mode": mode, "stance": 0, "aiming": false,
		"high": false, "stun": false, "gesture": gesture, "way": 1.0, "under": false, "gun": "", "raised": false, "loading": false, "carry": false, "lean": false}, _wears)


static func _wears(id: int) -> Dictionary:
	return Person.outfit(id * 13 + 5)
