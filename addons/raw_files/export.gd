@tool
extends EditorExportPlugin

const DIR := "res://baked/materials/"


func _get_name() -> String:
	return "raw_files"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	if not FileAccess.file_exists(DIR + "key"):
		push_error("no packed textures to export: run res://tools/bake.tscn first")
		return
	for f: String in DirAccess.get_files_at(DIR):
		if f == "key" or f.get_extension() == "set":
			add_file(DIR + f, FileAccess.get_file_as_bytes(DIR + f), false)
	for d: String in DirAccess.get_directories_at("res://assets"):      # models are read as they are: src/render/kit_models.gd
		for f: String in DirAccess.get_files_at("res://assets/" + d):
			if f.ends_with(".glb.gz"):
				var at := "res://assets/%s/%s" % [d, f]
				add_file(at, FileAccess.get_file_as_bytes(at), false)
