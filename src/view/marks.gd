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
var _is: Array = []                # what lies there: [cell, transform, color, shine, blood, open, when, rain by then], [] = nothing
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
	_is.resize(n)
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
	return _put(ring, [cell, Transform3D(lay(n, size, up), at + n * (LIFT + 0.00002 * (i % 100))), c, shine, blood, open, _time, _rained])


func _put(ring: Ring, x: Array) -> int:
	var i: int = _first[ring] + _next[ring]
	_next[ring] = (int(_next[ring]) + 1) % int(SIZES[ring])
	used[ring] += 1
	var blood: bool = x[4]
	multimesh.set_instance_transform(i, x[1])
	multimesh.set_instance_color(i, x[2])
	multimesh.set_instance_custom_data(i, Color(int(x[0]) + (32 if blood else 0) + (64 if blood and x[5] else 0), _clock(x[6]) if blood else 0.0, _clock(x[7]) if blood else 0.0, x[3]))
	_born[i] = x[6] if blood else -1.0
	_is[i] = x
	return i


## The way the shader counts: half seconds, round and round.
static func _clock(t: float) -> float:
	return floorf(fposmod(t, WRAP) * 2.0) * 0.5


# ---------------------------------------------------------------------------------------- for somebody who wasn't there: scars.gd
const ROW := 40                    # bytes for one

## The newest `most` within `reach` of `at` (our coordinates), places from there.
func pack(at: Vector3, reach: float, most: int) -> PackedByteArray:
	var out := PackedByteArray()
	for ring: int in [Ring.HOLES, Ring.BLOOD, Ring.MISC, Ring.PRINTS]:
		for k in int(SIZES[ring]):
			if out.size() >= most * ROW:
				return out
			var x: Variant = _is[int(_first[ring]) + posmod(int(_next[ring]) - 1 - k, int(SIZES[ring]))]
			if x == null or (x[1] as Transform3D).origin.distance_squared_to(at) > reach * reach:
				continue
			var t: Transform3D = x[1]
			var c: Color = x[2]
			var p := out.size()
			out.resize(p + ROW)
			out[p] = ring
			out[p + 1] = x[0]
			out[p + 2] = int(x[4]) + 2 * int(x[5])
			out[p + 3] = clampi(roundi(float(x[3]) * 200.0), 0, 255)
			for j in 3:
				out.encode_float(p + 4 + j * 4, t.origin[j] - at[j])
				out.encode_half(p + 16 + j * 2, t.basis.x[j])
				out.encode_half(p + 22 + j * 2, t.basis.y[j])
			for j in 4:
				out.encode_half(p + 28 + j * 2, c[j])
			out.encode_u16(p + 36, clampi(roundi(_time - float(x[6])), 0, 65535))
			out.encode_half(p + 38, minf(_rained - float(x[7]), 60000.0))
	return out


## And over there. What they saw land themselves lies there already, or something that looks like it. How many were new.
func unpack(b: PackedByteArray, at: Vector3, with_blood: bool) -> int:
	var have := {}
	for x: Variant in _is:
		if x != null:
			have[_spot((x[1] as Transform3D).origin, bool(x[4]))] = true
	var n := 0
	@warning_ignore("integer_division")
	for k in range(b.size() / ROW - 1, -1, -1):        # the newest last, it stays longest
		var p := k * ROW
		var blood := b[p + 2] & 1 != 0
		var old := float(b.decode_u16(p + 36))
		if b[p] >= SIZES.size() or b[p + 1] >= Cell.size() or blood and (not with_blood or old > stays):
			continue
		var v: Array = [Vector3(), Vector3(), Vector3()]
		var c := Color()
		for j in 3:
			v[0][j] = b.decode_float(p + 4 + j * 4)
			v[1][j] = b.decode_half(p + 16 + j * 2)
			v[2][j] = b.decode_half(p + 22 + j * 2)
		for j in 4:
			c[j] = b.decode_half(p + 28 + j * 2)
		var o: Vector3 = v[0]
		var x: Vector3 = v[1]
		var y: Vector3 = v[2]
		if not (o.is_finite() and x.is_finite() and y.is_finite()) or x.length() > 20.0 or y.length() > 20.0 or x.length() < 0.001 or y.length() < 0.001:
			continue
		if have.has(_spot(o + at, blood)):
			continue
		var t := Transform3D(Basis(x, y, x.cross(y).normalized()), o + at)
		_put(b[p] as Ring, [b[p + 1], t, c, b[p + 3] / 200.0, blood, b[p + 2] & 2 != 0, _time - old, _rained - maxf(b.decode_half(p + 38), 0.0)])
		n += 1
	return n


## Marks in the same one are the same: every machine throws its own drops, but about where the others do.
static func _spot(at: Vector3, blood: bool) -> Vector4i:
	var i := Vector3i((at / (0.8 if blood else 0.15)).round())
	return Vector4i(i.x, i.y, i.z, int(blood))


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
	_is[i] = null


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
