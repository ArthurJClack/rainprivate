@tool
extends EditorPlugin
## Exported games can't compress textures, so they ship with baked/materials/, which Godot's own export doesn't know about.

const Export := preload("res://addons/raw_files/export.gd")

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = Export.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
