extends RefCounted
## What walls and ceilings indoors wear: data/interiors/walls.json. A style is a number, the UV2.x of the material `inner`.

const Textures := preload("res://src/render/texture_sets.gd")
const TABLE := "res://data/interiors/walls.json"
const FULL := ["wainscot", "beads"] # as tall as the wall's lower part
const MOST := 40                   # as in src/render/inner.gdshader

static var _table: Dictionary = {}
static var _number: Dictionary = {} # style -> its number


## Before any worker asks, on the main thread.
static func prepare() -> void:
	if not _table.is_empty():
		return
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	for id: String in t.styles:
		_number[id] = float(_number.size())
	_table = t


static func table() -> Dictionary:
	prepare()
	return _table


static func number(style: String) -> float:
	prepare()
	return _number.get(style, 0.0)


## The walls of that kind of place, or upstairs ("over"), in the basement ("below"), behind it ("rear", "passage").
static func pick(kind: String, seed_: int) -> float:
	return _one(table().walls, kind, hash([seed_, kind, "walls"]))


static func above(kind: String, seed_: int) -> float:
	return _one(table().ceilings, kind, hash([seed_, kind, "over"]))


static func _one(of: Dictionary, kind: String, dice: int) -> float:
	var list: Array = of.get(kind, of._any)
	return number(list[dice % list.size()])


## UV2 of a box of `inner` in the meters of its room, whose floor is at `ground`. A wall says where its middle is and how big it
## is, or the skirting and the molding wouldn't know where to go: x = style + a tenth of the m its middle is up,
## y = cm of half its height + a hundredth of the m of half its length. baked: the mesh is turned and moved, so the pattern
## goes by the box and not by the place (y < 0).
static func info(size: Vector3, at: Vector3, style: float, ground: float = 0.0, baked: bool = false) -> Vector2:
	var sign_ := -1.0 if baked else 1.0
	if size.y < 0.05 or minf(size.x, size.z) > 0.3:
		return Vector2(floorf(style), 0.005 * sign_)
	var mid := clampf(at.y - ground, 0.0, 9.9)
	return Vector2(floorf(style) + mid * 0.1, (roundf(size.y * 50.0) + clampf(maxf(size.x, size.z) * 0.005, 0.0, 0.99)) * sign_)


## Hands the styles to the shader: five numbers of four each.
static func dress(m: ShaderMaterial) -> void:
	var out := PackedVector4Array()
	out.resize(MOST * 5)
	var k := 0
	for id: String in table().styles:
		var s: Dictionary = _table.styles[id]
		var cap: Array = s.get("cap", [0, 0, 0, 0])
		var base: Array = s.get("base", [0.62, 0.61, 0.57, 0.0])
		var trim: Array = cap if s.has("cap") else s.get("trim", base)
		out[k] = Vector4(_layer(s.up), _layer(s.low) if s.has("low") else -1.0, float(s.get("high", 0.0)), float(s.get("gloss", 0.85)))
		out[k + 1] = _tint(s, "up_tint", float(s.get("span", 1.0)))
		out[k + 2] = _tint(s, "low_tint", float(s.high) if s.get("low", "") in FULL else float(s.get("span", 1.0)))
		out[k + 3] = Vector4(trim[0], trim[1], trim[2], base[3])
		out[k + 4] = Vector4(float(s.get("low_gloss", s.get("gloss", 0.6))), float(cap[3]), float(s.get("crown", 0.0)), 0.0)
		k += 5
	m.set_shader_parameter("looks", out)


static func _layer(id: String) -> float:
	return float(Textures.rows()["i_" + id].layer)


static func _tint(s: Dictionary, what: String, span: float) -> Vector4:
	var c: Array = s.get(what, [-1.0, -1.0, -1.0])
	return Vector4(c[0], c[1], c[2], span)
