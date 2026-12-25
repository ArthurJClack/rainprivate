extends MultiMeshInstance3D
## What stays on surfaces: holes, blood, prints, soot, glass. One draw call. Each sort has a ring of its own, where the newest takes the
## place of the oldest, so a long fight wipes no footprints. The pictures: tools/textures/marks.py. How blood dries, runs and
## washes off is worked out in src/render/mark.gdshader from the moment it landed, so what lies there costs nothing.
## Coordinates are those of the parent (src/view/gun_view.gd).

const ATLAS := "res://assets/effects/marks.png"
enum Cell { METAL, TORN, SPALL, SPLINTER, SPLAT, SPLAT_B, SPLAT_C, POOL, SCORCH, SOLE, SMEAR, SHARDS, SOOT_UP, CRACKS, WOUND, CRATER, SPRAY, SPRAY_B, DRIP, DRIP_B, WIPE, TRAIL, MIST, HAND,
	GRIT, WASH, DROP, ROUND }
enum Ring { HOLES, BLOOD, PRINTS, MISC }
const HOLES := {"metal": Cell.METAL, "torn": Cell.TORN, "spall": Cell.SPALL, "splinter": Cell.SPLINTER, "cracks": Cell.CRACKS, "crater": Cell.CRATER}
const SIZES := [260, 480, 240, 110]
const WRAP := 1024.0               # s: what a half float still tells apart to half a second
const LIFT := 0.007                # m

static var _atlas: Texture2D = null

var used := [0, 0, 0, 0]           # how many were ever put down, for tests
var stays := 900.0
var _next := [0, 0, 0, 0]
var _first := [0, 0, 0, 0]
var _born := PackedFloat32Array()  # blood: when, -1 = nothing to wait for
var _look := ShaderMaterial.new()
var _time := 0.0
var _rained := 0.0
var _sweep := 0


func _init() -> void:
	var n := 0
	for i in SIZES.size():
		_first[i] = n
		n += int(SIZES[i])
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = n
	_born.resize(n)
	_born.fill(-1.0)
	for i in n:
		_hide(i)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	_look.shader = preload("res://src/render/mark.gdshader")
	_look.set_shader_parameter("atlas", _picture())
	material_override = _look


static func _picture() -> Texture2D:
	if _atlas == null:
		var img := (load(ATLAS) as Texture2D).get_image()
		if img == null:
			return null                # without a screen there is none
		img.decompress()
		img.generate_mipmaps()
		_atlas = ImageTexture.create_from_image(img)
	return _atlas


## row: data/blood.json.
func tell(row: Dictionary) -> void:
	stays = float(row.stays)
	for k: String in ["shines", "stays", "rain", "runs", "spreads"]:
		_look.set_shader_parameter(k, float(row[k]))
	_look.set_shader_parameter("dries", Vector2(float(row.dries[0]), float(row.dries[1])))
	for k: String in ["dry", "washed"]:
		var c := Color(float(row[k][0]), float(row[k][1]), float(row[k][2])).srgb_to_linear()
		_look.set_shader_parameter(k, Vector3(c.r, c.g, c.b))


## up: where the top of the picture points, along the surface; ZERO = any way round.
func put(ring: Ring, cell: Cell, at: Vector3, n: Vector3, size: Vector2, up: Vector3, c: Color, shine: float = 0.0, blood: bool = false, open: bool = false) -> int:
	var i: int = _first[ring] + _next[ring]
	_next[ring] = (int(_next[ring]) + 1) % int(SIZES[ring])
	used[ring] += 1
	multimesh.set_instance_transform(i, Transform3D(lay(n, size, up), at + n * (LIFT + 0.00002 * (i % 100))))
	multimesh.set_instance_color(i, c)
	multimesh.set_instance_custom_data(i, Color(cell + (32 if blood else 0) + (64 if blood and open else 0), floorf(fmod(_time, WRAP) * 2.0) * 0.5 if blood else 0.0, floorf(fmod(_rained, WRAP) * 2.0) * 0.5 if blood else 0.0, shine))
	_born[i] = _time if blood else -1.0
	return i


## x along it, y up it, z out of it.
static func lay(n: Vector3, size: Vector2, up: Vector3) -> Basis:
	var y := up - n * up.dot(n)
	if y.length_squared() < 0.0001:
		y = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP).normalized().rotated(n, randf() * TAU)
	y = y.normalized()
	return Basis(y.cross(n) * size.x, y * size.y, n)


func _hide(i: int) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 1000.0))
	_born[i] = -1.0


func update(delta: float, rain: float) -> void:
	_time += delta
	_rained += delta * rain
	_look.set_shader_parameter("now", fmod(_time, WRAP))
	_look.set_shader_parameter("rained", fmod(_rained, WRAP))
	# Gone before the clock comes round and it looks fresh again.
	for k in 4:
		_sweep = (_sweep + 1) % _born.size()
		if _born[_sweep] >= 0.0 and _time - _born[_sweep] > stays:
			_hide(_sweep)


func clear_blood() -> void:
	for i in _born.size():
		if _born[i] >= 0.0:
			_hide(i)
