extends RefCounted
## The shared materials baked meshes ask for by name. Procedural for now; the texture sets arrive with 0.11.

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
	var c := StandardMaterial3D.new()
	c.albedo_color = Color(0.25, 0.247, 0.238)
	c.roughness = 0.9
	made["concrete"] = c
	var w := StandardMaterial3D.new()
	w.albedo_color = Color(0.31, 0.27, 0.22)
	w.roughness = 0.9
	made["planks"] = w
	_made = made


static func named(n: String) -> Material:
	return _made.get(n)
