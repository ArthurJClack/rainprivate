extends RefCounted
## The shared materials baked meshes ask for by name.

const Textures := preload("res://src/render/texture_sets.gd")
## Which texture set each one reads, and the ones that are just one layer of the road set.
const WEARS := {"ground": "ground", "verge": "roads", "road": "roads", "facade": "walls", "concrete": "roads", "planks": "roads"}
const PLAIN := {"concrete": "pavement", "planks": "planks"}

const SHADERS := {
	"ground": "res://src/render/ground.gdshader", "verge": "res://src/render/verge.gdshader", "road": "res://src/render/road.gdshader",
	"facade": "res://src/render/facade.gdshader", "foliage": "res://src/render/foliage.gdshader", "water": "res://src/render/water.gdshader"}

static var _made: Dictionary = {}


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
		m.set_shader_parameter("wet_response", float(row.wet))
		made[n] = m
	for n: String in WEARS:
		Textures.wear(made[n], String(WEARS[n]))
	Textures.start()
	_made = made


static func named(n: String) -> Material:
	return _made.get(n)
