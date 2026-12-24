extends Node
## Plays a replay without a picture and says whether it made the same world. Exit code 1: it didn't, or something broke.
##   godot --headless --fixed-fps 60 --path . res://tools/bots/replay.tscn -- <file> [report.json]

const Replay := preload("res://src/core/replay.gd")
const Watch := preload("res://src/debug/watch.gd")


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	var r := Replay.open(args[0]) if not args.is_empty() else null
	if r == null:
		print("REPLAY: can't read %s" % [args])
		get_tree().quit(2)
		return
	var watch := Watch.new()
	OS.add_logger(watch)
	var why := Game.play_back(r)
	if why != "":
		print("REPLAY: ", why)
		get_tree().quit(2)
		return
	while not r.over:
		await get_tree().process_frame
	var out := {"verdict": r.verdict(), "marks": r.marks, "splits": r.splits.slice(0, 20), "pulls": r.pulls, "s": r.step / 60.0, "errors": watch.list(), "saved": Game.state.save.capture({}).sections.keys()}
	print("REPLAY: %s, %.0f s, %d errors" % [out.verdict, out.s, watch.count])
	for e: String in watch.list():
		print("  ", e)
	if args.size() > 1:
		var f := FileAccess.open(args[1] + ".tmp", FileAccess.WRITE)
		f.store_string(JSON.stringify(out))
		f.close()
		DirAccess.rename_absolute(args[1] + ".tmp", args[1])
	var bad := not r.splits.is_empty() and bool(r.head.strict) or watch.count > 0
	Game.to_menu()
	await get_tree().process_frame
	OS.remove_logger(watch)
	get_tree().quit(int(bad))
