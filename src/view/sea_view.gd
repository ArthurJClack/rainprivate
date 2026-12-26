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
		_pump(deck, d.pump)
		_stall(deck, d.stall)
		var long := float(d.row.gangway)
		var way := Node3D.new()
		_box(way, "planks", Vector3(long, 0.08, 1.42), Vector3(-long * 0.5, -0.04, 0), Color(1.1, 1.0, 0.85))
		for k: float in [-0.75, 0.75]:
			for y: float in [0.5, 1.0]:
				_box(way, "paint", Vector3(long, 0.05, 0.05), Vector3(-long * 0.5, y, k), Color(0.32, 0.34, 0.34))
			for i in int(long / 1.8) + 1:
				_box(way, "paint", Vector3(0.05, 1.0, 0.05), Vector3(-minf(i * 1.8 + 0.05, long - 0.05), 0.5, k), Color(0.32, 0.34, 0.34))
		world.add_child(deck)
		world.add_child(way)
		_docks.append([d, deck, way])


## A gas pump for boats: a white box with a red top, a screen, the nozzle and a coil of hose, and a fire extinguisher beside it.
func _pump(deck: Node3D, at: Vector3) -> void:
	var red := Color(0.42, 0.035, 0.025)
	var dark := Color(0.03, 0.03, 0.03)
	var s := Docks.PUMP
	_box(deck, "paint", Vector3(s.x, 0.06, s.z), at + Vector3.UP * 0.03, dark)
	_box(deck, "paint", Vector3(s.x - 0.06, 1.12, s.z - 0.08), at + Vector3.UP * 0.62, Color(0.62, 0.64, 0.62))
	_box(deck, "paint", Vector3(s.x, 0.3, s.z), at + Vector3.UP * 1.33, red)
	_box(deck, "paint", Vector3(s.x - 0.14, 0.2, 0.02), at + Vector3(0, 1.33, -s.z * 0.5 - 0.005), Color(0.7, 0.72, 0.7))
	_box(deck, "paint", Vector3(s.x - 0.05, 0.05, 0.01), at + Vector3(0, 0.95, -s.z * 0.5 + 0.036), red)
	_box(deck, "paint", Vector3(0.36, 0.17, 0.02), at + Vector3(-0.02, 1.06, -s.z * 0.5 + 0.035), dark)
	for k in 3:                        # the buttons
		_box(deck, "paint", Vector3(0.07, 0.05, 0.02), at + Vector3(-0.12 + k * 0.1, 0.87, -s.z * 0.5 + 0.03), Color(0.25, 0.27, 0.27))
	_box(deck, "paint", Vector3(0.06, 0.2, 0.09), at + Vector3(s.x * 0.5 + 0.01, 0.98, -0.05), dark)
	_box(deck, "paint", Vector3(0.05, 0.05, 0.2), at + Vector3(s.x * 0.5 + 0.02, 1.08, -0.1), dark)
	for k in 8:                        # the hose, hung up in a ring
		var a := TAU * k / 8.0
		_box(deck, "paint", Vector3(0.05, 0.13, 0.13), at + Vector3(s.x * 0.5 + 0.0, 0.52 + cos(a) * 0.23, sin(a) * 0.17), dark)
	_box(deck, "paint", Vector3(0.15, 0.42, 0.15), at + Vector3(-s.x * 0.5 - 0.14, 0.27, 0.02), red)
	_box(deck, "paint", Vector3(0.07, 0.08, 0.07), at + Vector3(-s.x * 0.5 - 0.14, 0.52, 0.02), dark)


## The bait stand: a counter with a scale, tubs on ice, and rods for sale in a rack behind.
func _stall(deck: Node3D, at: Vector3) -> void:
	var s := Docks.STALL
	var white := Color(0.60, 0.62, 0.60)
	var blue := Color(0.03, 0.12, 0.20)
	var steel := Color(0.36, 0.38, 0.39)
	_box(deck, "paint", Vector3(s.x, 0.05, s.z), at + Vector3.UP * (s.y - 0.025), steel)
	_box(deck, "paint", Vector3(s.x - 0.08, s.y - 0.08, s.z - 0.08), at + Vector3.UP * (s.y * 0.5 - 0.01), blue)
	for k in 5:                        # boards in front
		_box(deck, "paint", Vector3(0.012, s.y - 0.16, 0.012), at + Vector3(-0.56 + k * 0.28, s.y * 0.5, -s.z * 0.5 + 0.036), Color(0.02, 0.07, 0.12))
	_box(deck, "paint", Vector3(0.62, 0.2, 0.36), at + Vector3(0.40, s.y + 0.1, 0.03), white)      # a tub of herring
	_box(deck, "paint", Vector3(0.54, 0.02, 0.28), at + Vector3(0.40, s.y + 0.185, 0.03), Color(0.70, 0.76, 0.78))
	for k in 5:
		_box(deck, "paint", Vector3(0.05, 0.035, 0.21), at + Vector3(0.20 + k * 0.1, s.y + 0.21, 0.02 + 0.02 * (k % 2)), Color(0.20, 0.26, 0.30))
	_box(deck, "paint", Vector3(0.24, 0.07, 0.24), at + Vector3(-0.18, s.y + 0.035, 0.0), Color(0.42, 0.035, 0.025))      # the scale
	_box(deck, "paint", Vector3(0.30, 0.015, 0.28), at + Vector3(-0.18, s.y + 0.09, 0.0), steel)
	_box(deck, "paint", Vector3(0.05, 0.36, 0.05), at + Vector3(-0.18, s.y + 0.2, 0.15), steel)
	_box(deck, "paint", Vector3(0.20, 0.13, 0.04), at + Vector3(-0.18, s.y + 0.38, 0.13), white)
	_box(deck, "paint", Vector3(0.14, 0.06, 0.01), at + Vector3(-0.18, s.y + 0.39, 0.106), Color(0.02, 0.05, 0.03))
	for k in 3:                        # a stack of bait boxes
		_box(deck, "paint", Vector3(0.18, 0.055, 0.14), at + Vector3(-0.56 + 0.01 * k, s.y + 0.03 + k * 0.06, 0.04), [Color(0.55, 0.42, 0.05), Color(0.08, 0.28, 0.14), Color(0.55, 0.42, 0.05)][k])
	for y: float in [0.45, 1.25]:
		_box(deck, "paint", Vector3(s.x * 0.8, 0.05, 0.05), at + Vector3(0.0, y, s.z * 0.5 + 0.03), Color(0.16, 0.10, 0.05))
	for k in 4:
		var rod := MeshInstance3D.new()
		rod.mesh = Rods._pole()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.45
		rod.material_override = m
		rod.position = at + Vector3(-0.45 + k * 0.3, 0.12, s.z * 0.5 + 0.05)
		rod.rotation = Vector3(0.0, 0.4 * k, 0.03 * (k - 1.5))
		rod.visibility_range_end = 60.0
		deck.add_child(rod)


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
