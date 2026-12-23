extends Node
## Bakes maps from the command line: godot --headless --path . res://tools/bake.tscn -- skerrow

const Baker := preload("res://src/bake/baker.gd")


func _ready() -> void:
	var want: Array = Array(OS.get_cmdline_user_args())
	if want.is_empty():
		want = Baker.MAPS.keys()
	var bad := 0
	for map: String in want:
		var t := Time.get_ticks_msec()
		var err := Baker.new().run(map)
		var m := Baker.manifest(map)
		print("%s: %s in %.1f s, %d files, key %s" % [map, error_string(err), (Time.get_ticks_msec() - t) / 1000.0, (m.get("files", []) as Array).size(), m.get("key", "")])
		bad += int(err != OK or not Baker.up_to_date(map))
	get_tree().quit(bad)
