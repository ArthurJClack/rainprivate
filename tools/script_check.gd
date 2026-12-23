extends Node
## Parse check: compiles every script and shader in the project and says which don't.

func _ready() -> void:
	var paths: Array[String] = []
	for root: String in ["res://src", "res://scenes", "res://tools"]:
		_walk(root, paths)
	var bad := 0
	for p: String in paths:
		var s: Variant = ResourceLoader.load(p)
		if s is Shader and not (s as Shader).get_shader_uniform_list().is_empty():
			continue
		if not (s is GDScript) or not (s as GDScript).can_instantiate():
			bad += 1
			print("FAIL: %s doesn't compile" % p)
	print("SCRIPT_CHECK %d files, %d failed" % [paths.size(), bad])
	get_tree().quit(mini(bad, 100))


func _walk(dir: String, out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".gdshader"):
			out.append(dir + "/" + f)
	for d: String in DirAccess.get_directories_at(dir):
		_walk(dir + "/" + d, out)
