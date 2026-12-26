extends Node3D
## Draws the sea of src/world/sea.gd round the camera, and what it is like with one's head in it. Child of nothing that
## moves: like the sky it follows the camera. docs/systems/water.md

const Sea := preload("res://src/world/sea.gd")
const SeaSound := preload("res://src/view/sea_sound.gd")
const Rods := preload("res://src/view/rods.gd")
const Docks := preload("res://src/world/docks.gd")
const Mats := preload("res://src/view/materials.gd")
const Cost := preload("res://src/core/cost.gd")
const Body := preload("res://src/actors/body.gd")
const SEA := preload("res://src/render/sea.gdshader")
const DRY := preload("res://src/render/sea_dry.gdshader")      # the same with holes for boats: dear, see there
const WARM := 3                    # frames
const RINGS := 196
const ROUND := 112
const FIRST := 0.4                 # m
const GROWS := 1.0545              # each ring against the one inside: 12 km out at the last
const MIX := &"Master"

var sound := SeaSound.new()
var under := false                 # the camera is
var _water: MeshInstance3D
var _mat := ShaderMaterial.new()
var _lens: MeshInstance3D
var _lens_mat := ShaderMaterial.new()
var _bed: ImageTexture = null
var _seen := 0
var _wakes: Array = []             # [x, z, m, strength], world
var _low: AudioEffectLowPassFilter = null
var _docks: Array = []             # [Dock, deck view, gangway view]


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mat.shader = DRY
	_mat.render_priority = -20         # before glass, rain and smoke
	_water = MeshInstance3D.new()
	_water.mesh = _disc()
	_water.material_override = _mat
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.custom_aabb = AABB(Vector3(-13000, -8, -13000), Vector3(26000, 16, 26000))
	add_child(_water)
	_lens_mat.shader = preload("res://src/render/under_water.gdshader")
	_lens_mat.render_priority = 100
	_lens = MeshInstance3D.new()
	_lens.mesh = QuadMesh.new()
	_lens.material_override = _lens_mat
	_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lens.extra_cull_margin = 16000.0
	_lens.visible = false
	add_child(_lens)
	add_child(sound)


func _ready() -> void:
	_mat.set_shader_parameter("count", Sea.n)
	if not Sea.floor_.is_empty():
		var im := Image.create_from_data(Sea.fw, Sea.fh, false, Image.FORMAT_RF, Sea.floor_.to_byte_array())
		im.convert(Image.FORMAT_RH)
		_bed = ImageTexture.create_from_image(im)
		_mat.set_shader_parameter("bed", _bed)
	_mat.set_shader_parameter("has_bed", 0.0 if _bed == null else 1.0)
	_low = AudioEffectLowPassFilter.new()
	_low.cutoff_hz = 420.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(MIX), _low)
	_muffle(false)


func _exit_tree() -> void:
	var bus := AudioServer.get_bus_index(MIX)
	for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
		if AudioServer.get_bus_effect(bus, i) == _low:
			AudioServer.remove_bus_effect(bus, i)


func _muffle(on: bool) -> void:
	var bus := AudioServer.get_bus_index(MIX)
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) == _low:
			AudioServer.set_bus_effect_enabled(bus, i, on)


## Rings round the camera, finer the nearer: no seams anywhere, and as many triangles on a wave close by as far off.
static func _disc() -> ArrayMesh:
	var at := PackedVector3Array()
	var tris := PackedInt32Array()
	at.append(Vector3.ZERO)
	var r := FIRST
	for i in RINGS:
		for k in ROUND:
			var a := TAU * (k + 0.5 * (i & 1)) / ROUND
			at.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
		r = r * GROWS + 0.06
	for k in ROUND:
		tris.append_array([0, 1 + k, 1 + (k + 1) % ROUND])
	for i in RINGS - 1:
		var a0 := 1 + i * ROUND
		var b0 := a0 + ROUND
		for k in ROUND:
			var n := (k + 1) % ROUND
			if i & 1:
				tris.append_array([a0 + k, b0 + k, b0 + n, a0 + k, b0 + n, a0 + n])
			else:
				tris.append_array([a0 + k, b0 + k, a0 + n, a0 + n, b0 + k, b0 + n])
	var m := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_INDEX] = tris
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## Something moves through the water at a place in the world: a swimmer, a crate, a car.
func stir(at: Vector3, wide: float, strong: float) -> void:
	if _wakes.size() < 12:
		_wakes.append([at.x, at.z, wide, strong])


## Hulls it stays out of: three rows a hull of the way into its own space (y from the keel), then half width, bow, stern and
## waterline, then the rail at the bow and aft. src/view/skiffs_view.gd
func hulls(n: int, rows := PackedVector4Array(), sizes := PackedVector4Array(), rails := PackedVector4Array()) -> void:
	if _seen < WARM:                   # both kinds are compiled while the screen is still dark, not at the first dock
		_seen += 1
		return
	var by: Shader = DRY if n > 0 else SEA
	if _mat.shader != by:
		_mat.shader = by
	if n > 0:
		_mat.set_shader_parameter("dry", n)
		_mat.set_shader_parameter("dry_in", rows)
		_mat.set_shader_parameter("dry_size", sizes)
		_mat.set_shader_parameter("dry_rail", rails)


## The docks, from what they are made of.
func show_docks(world: Node3D, docks: Docks) -> void:
	for d: Docks.Dock in docks.list:
		var deck := Node3D.new()
		for x: Array in d.boxes:
			var s: Vector3 = x[0]
			_box(deck, "planks", Vector3(s.x, 0.09, s.z), (x[1] as Vector3) + Vector3.UP * (s.y * 0.5 - 0.045), Color(1.25, 1.1, 0.9))
			_box(deck, "concrete", s - Vector3(0.12, 0.1, 0.12), (x[1] as Vector3) - Vector3.UP * 0.05, Color(0.55, 0.55, 0.52))
		for x: Array in [["dock_pump", d.pump], ["bait_stand", d.stall]]:
			var n := posmod(int(d.mid.x) + int(d.mid.z), Rods.Kit.count("fishing", x[0]))
			var m := Rods.Kit.node("fishing", x[0], n, {}, true, Vector2(9, 24), 120.0)
			m.position = x[1]
			m.rotation.y = PI          # one stands on the side toward -z
			deck.add_child(m)
		for x: Array in d.boxes:
			_edge(deck, x[0], x[1], d.boxes)
		var long := float(d.row.gangway)
		var way := Node3D.new()
		var many := maxi(roundi(long / 1.55), 1)
		for i in many:
			var part := Rods.Kit.node("fishing", "gangway", 1 if i == 1 else 0, {}, true, Vector2(12, 34), 170.0)
			part.position.x = -(i + 0.5) * long / many
			part.scale.x = long / many / 1.55
			way.add_child(part)
		var foot := Rods.Kit.node("fishing", "gangway_foot", 0, {}, true, Vector2(8, 20), 60.0)
		foot.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-long, 0.0, 0.0))
		way.add_child(foot)
		world.add_child(deck)
		world.add_child(way)
		_docks.append([d, deck, way])


## Along the sides of a float: 3 m at a time, not where another float is joined to it.
static func _edge(deck: Node3D, size: Vector3, mid: Vector3, boxes: Array) -> void:
	for side in 4:
		var out := Basis(Vector3.UP, side * PI * 0.5)
		var along := size.x if side % 2 == 0 else size.z
		var off := (size.z if side % 2 == 0 else size.x) * 0.5
		var many := maxi(roundi(along / 3.0), 1)
		if along < 2.5 or (side == 1 and mid.z == 0.0):      # the short end of a finger; where the gangway comes down
			continue
		for i in many:
			var at := mid + Vector3.UP * size.y * 0.5 + out * Vector3((i + 0.5) * along / many - along * 0.5, 0.0, off)
			var joined := false
			for b: Array in boxes:
				var gap := ((at - (b[1] as Vector3)).abs() - (b[0] as Vector3) * 0.5)
				joined = joined or (b[1] != mid and gap.x < along / many * 0.4 * absf(out.x.x) + 0.05 and gap.z < along / many * 0.4 * absf(out.x.z) + 0.05)
			if joined:
				continue
			var n := posmod(hash(Vector3i(at * 10.0)), Rods.Kit.count("fishing", "dock_side"))
			var m := Rods.Kit.node("fishing", "dock_side", n, {}, true, Vector2(9, 28), 150.0)
			m.transform = Transform3D(out * Basis.from_scale(Vector3(along / many / 3.0, 1.0, 1.0)), at)
			deck.add_child(m)


static func _box(into: Node3D, mat: String, size: Vector3, at: Vector3, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in 6:
		var n: Vector3 = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][f]
		var u: Vector3 = [Vector3.RIGHT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT][f]
		var v := n.cross(u)
		var hu := absf(size.dot(u.abs())) * 0.5
		var hv := absf(size.dot(v.abs())) * 0.5
		var c := at + n * absf(size.dot(n.abs())) * 0.5
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			st.set_normal(n)
			st.set_color(color)
			st.set_uv(Vector2(q.y * hv, q.x * hu) if size.x >= size.z else Vector2(q.x * hu, q.y * hv))
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(c + u * q.x * hu + v * q.y * hv)
	st.generate_tangents()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Mats.named(mat)
	into.add_child(m)


## Every frame. cam: local; offset: of the floating origin.
func show_sea(cam: Transform3D, offset_x: float, offset_z: float, daylight: float, delta: float) -> void:
	var t0 := Cost.begin()
	var at := cam.origin
	_water.position = Vector3(at.x, 0.0, at.z)
	_mat.set_shader_parameter("bands", Sea.for_shader(offset_x, offset_z, Clock.ahead()))
	_mat.set_shader_parameter("level", Sea.level)
	_mat.set_shader_parameter("calm", Vector4(float(Sea._calm[0]) - offset_x, Sea._calm[1], float(Sea._calm[2]) - offset_x, Sea._calm[3]))
	if _bed != null:
		_mat.set_shader_parameter("bed_rect", Vector4(Sea.fx0 - offset_x - Sea.fcell * 0.5, Sea.fz0 - offset_z - Sea.fcell * 0.5, 1.0 / (Sea.fw * Sea.fcell), 1.0 / (Sea.fh * Sea.fcell)))
	RenderingServer.global_shader_parameter_set(&"sea", Vector4(Sea.level, Sea.wet_line, Sea.rough, 0.0))
	var w := PackedVector4Array()
	w.resize(12)
	for i in _wakes.size():
		w[i] = Vector4(float(_wakes[i][0]) - offset_x, float(_wakes[i][1]) - offset_z, _wakes[i][2], _wakes[i][3])
	_mat.set_shader_parameter("wakes", w)
	_wakes.clear()
	var top := Sea.height(at.x + offset_x, at.z + offset_z)
	_lens.visible = at.y < top + 0.25
	if _lens.visible:
		_lens.position = at - cam.basis.z
		var n := Sea.normal(at.x + offset_x, at.z + offset_z)
		_lens_mat.set_shader_parameter("top", top)
		_lens_mat.set_shader_parameter("lean", Vector2(-n.x / n.y, -n.z / n.y))
		_lens_mat.set_shader_parameter("light", daylight)
	if under != (at.y < top - 0.05):
		under = not under
		_muffle(under)
	sound.update(delta, at.x + offset_x, at.y, at.z + offset_z, under)
	for d: Array in _docks:
		(d[1] as Node3D).transform = (d[0] as Docks.Dock).deck.get_global_transform_interpolated()
		(d[2] as Node3D).transform = (d[0] as Docks.Dock).gangway.get_global_transform_interpolated()
	Cost.end(&"sea", t0)
