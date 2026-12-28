extends RefCounted
## The shared materials baked meshes ask for by name.

const Windows := preload("res://src/render/window_rooms.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Walls := preload("res://src/interiors/walls.gd")
## Which texture set each one reads, and the ones that are just one layer of the road set.
const WEARS := {"ground": "ground", "verge": "roads", "road": "roads", "facade": "walls", "roof": "walls", "concrete": "roads", "tarmac": "roads", "planks": "roads", "stripe": "roads", "walk": "roads", "inner": "inside"}
const LIT := ["facade", "road", "paint", "pool", "backdrop"]          # shaders that know about night
const MIRRORS := ["road", "stripe", "walk", "concrete", "tarmac", "planks"]          # ground that shows the lamps when it is wet
const LOOKS_IN := ["facade", "paint", "backdrop"]        # rooms behind their glass
const PLAIN := {"concrete": "pavement", "tarmac": "asphalt_old", "planks": "planks"}

const SHADERS := {
	"ground": "res://src/render/ground.gdshader", "verge": "res://src/render/verge.gdshader", "road": "res://src/render/road.gdshader",
	"facade": "res://src/render/facade.gdshader", "roof": "res://src/render/roof.gdshader", "foliage": "res://src/render/foliage.gdshader", "water": "res://src/render/water.gdshader",
	"pool": "res://src/render/light_pool.gdshader", "paint": "res://src/render/painted.gdshader", "inner": "res://src/render/inner.gdshader", "backdrop": "res://src/render/backdrop.gdshader", "stripe": "res://src/render/road.gdshader",
	"walk": "res://src/render/walk.gdshader"}

static var night_now := 0.0           # 0 day .. 1 night: how much the lamps are on
static var _made: Dictionary = {}
static var _rain: ShaderMaterial = null      # falling rain, which shows the light of the same lamps


## Main thread, before any worker asks.
static func prepare() -> void:
	if not _made.is_empty():
		return
	var made: Dictionary = {}
	for n: String in SHADERS:
		var m := ShaderMaterial.new()
		m.shader = load(String(SHADERS[n]))
		made[n] = m
	for n: String in PLAIN:
		var m := ShaderMaterial.new()
		m.shader = load("res://src/render/plain.gdshader")
		var row: Dictionary = Textures.rows()[PLAIN[n]]
		m.set_shader_parameter("layer", float(row.layer))
		m.set_shader_parameter("laid", n == "planks")
		m.set_shader_parameter("wet_response", float(row.wet))
		made[n] = m
	for n: String in WEARS:
		Textures.wear(made[n], String(WEARS[n]))
	for n: String in LOOKS_IN:
		Windows.wear(made[n])
	(made["foliage"] as ShaderMaterial).set_shader_parameter("leaves", _with_mipmaps("res://assets/effects/leaves.png"))
	Walls.dress(made["inner"])
	made["glow"] = made["paint"]       # drawn the same; only the baker cares that nothing bumps into it
	Textures.start()
	_made = made


## Pictures come in without them.
static func _with_mipmaps(path: String) -> Texture2D:
	var img := (load(path) as Texture2D).get_image()
	if img == null:
		return null                    # without a screen there is none
	img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func named(n: String) -> Material:
	return _made.get(n)


## 0 = day, 1 = night: lit windows, signs and lamps.
static func set_night(k: float) -> void:
	night_now = k
	for n: String in LIT:
		(_made[n] as ShaderMaterial).set_shader_parameter("night", k)
	Kit.set_night(k)


## h of the day: who has a light on behind their window.
static func set_hour(h: float) -> void:
	(_made["facade"] as ShaderMaterial).set_shader_parameter("hour", h)


static func lights(rain: ShaderMaterial) -> void:
	_rain = rain


## The street lamps wet ground shows (src/render/lamp_mirror.gdshaderinc). at: xyz as drawn, w = how bright.
## moving: cars and traffic lights, which have a list of their own.
static func set_lamps(at: PackedVector4Array, colors: PackedVector3Array, n: int, moving: bool = false) -> void:
	var wants: Array = MIRRORS.map(func(m: String) -> ShaderMaterial: return _made[m])
	if _rain != null:
		wants.append(_rain)
	for mat: ShaderMaterial in wants:
		if n > 0:
			mat.set_shader_parameter("movers" if moving else "lamps", at)
			mat.set_shader_parameter("mover_colors" if moving else "lamp_colors", colors)
		mat.set_shader_parameter("movers_lit" if moving else "lamps_lit", n)
