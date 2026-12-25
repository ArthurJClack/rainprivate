extends Node
## One bot, one seed, so many minutes of the game, recorded. What went wrong goes into a report next to the replay.
##   godot --headless --fixed-fps 60 --path . res://tools/bots/run.tscn -- <seed> <minutes> <file without ending> [goal,goal] [host|join]
## host: others can come in, so it keeps to real time. join: comes into the world of the one that hosts on this machine
## and port, walks and drives there, and records nothing.
## tools/bots.py runs many of these. Everything starts from a new world.

const Replay := preload("res://src/core/replay.gd")
const Watch := preload("res://src/debug/watch.gd")
const Cost := preload("res://src/core/cost.gd")
const Bot := preload("res://tools/bots/bot.gd")
const Ids := preload("res://src/core/ids.gd")
const Days := preload("res://src/pop/days.gd")
const MAP := "halloway"
const Save := preload("res://src/core/save.gd")
const Police := preload("res://src/police/police.gd")

var over_budget := 0
var frames := 0
var _t0 := 0


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	var number := int(args[0]) if args.size() > 0 else 1
	var minutes := float(args[1]) if args.size() > 1 else 3.0
	var out := args[2] if args.size() > 2 else "user://tests/bots/%d" % number
	var how := args[4] if args.size() > 4 else ""
	var watch := Watch.new()
	OS.add_logger(watch)
	if how == "join":
		await _visit(number, minutes, out, watch)
		return
	Replay.strict = true
	Game.arms = [["harbor_9", 10, 30]]
	# A world of its own, so nothing another run left lies about.
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path(MAP), i))
	Game.record_to = out + ".replay"
	Game.hour = 9.0 + number % 11
	Game.to_play(MAP)
	Game.record_to = ""
	while Replay.now == null or not Replay.now.live:
		await get_tree().process_frame
	var play := get_tree().current_scene
	var guests := [0]
	if how == "host":
		if Game.host() != OK:
			push_error("bots: can't host: " + Net.last_error)
		Net.player_ready.connect(func(_p: int) -> void: guests[0] += 1)
		_t0 = Time.get_ticks_usec()
	var most := [0]
	var arrests := [0]
	play.police.noted.connect(func(what: String, _sum: int) -> void: arrests[0] += int(what == "arrested"))
	Clock.tick.connect(func(_dt: float) -> void: most[0] = maxi(most[0], play.police.heat_of(1)))
	var bot := Bot.new()
	bot.setup(play, number)
	if args.size() > 3:
		bot.goals = Array(args[3].split(","))
	add_child(bot)
	bot.goal_done.connect(func(g: String, how: String, s: float) -> void: print("  %4.0f s  %s: %s (%.0f s)" % [bot._t / 60.0, g, how, s]))
	bot.run()
	while bot._t < minutes * 3600.0:
		await get_tree().process_frame
		frames += 1
		if how == "host":
			OS.delay_usec(maxi(_t0 + int(bot._t * 1e6 / 60.0) - Time.get_ticks_usec(), 0))
		over_budget += int(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) > 0.0166)
	await bot.stop()
	var costs := {}
	for s: StringName in Cost.systems():
		costs[s] = snappedf(Cost.avg(s), 0.001)
	var bad := bot.log.filter(func(l: Array) -> bool: return not String(l[2]).begins_with("ok"))
	var report := {"seed": number, "minutes": minutes, "goals": bot.log, "failed": bad.size(), "stuck": bot.stuck, "errors": watch.list(), "heat": most[0], "arrests": arrests[0], "guests": guests[0],
		"slow": snappedf(float(over_budget) / maxi(frames, 1), 0.0001), "ms": costs, "at": str(play.players.mine().at().round()), "goal": bot.goal}
	Game.to_menu()
	await get_tree().process_frame
	var f := FileAccess.open(out + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "\t"))
	f.close()
	print("BOT %d: %d goals, %d failed, stuck %d times, %d errors, heat %d" % [number, report.goals.size(), bad.size(), bot.stuck.size(), watch.count, most[0]])
	for s: Variant in bot.stuck + watch.list():
		print("    ", s)
	OS.remove_logger(watch)
	get_tree().quit(int(watch.count > 0))


func _visit(number: int, minutes: float, out: String, watch: Watch) -> void:
	Engine.max_fps = 60
	var t0 := Time.get_ticks_msec()
	while Net.player_count() < 2 and Time.get_ticks_msec() - t0 < 240000:     # until the host has its city up
		Net.join("127.0.0.1")
		for i in 120:
			await get_tree().process_frame
			if Game.state != null:
				break
	while (get_tree().current_scene == null or get_tree().current_scene.name != "Play" or not Net.clock.synced) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	var play := get_tree().current_scene
	var bot: Bot = null
	if play != null and play.name == "Play":
		bot = Bot.new()
		bot.setup(play, number)
		bot.goals = ["walk", "drive"]
		add_child(bot)
		bot.run()
		while bot._t < minutes * 3600.0 and Net.player_count() > 1 and is_instance_valid(play):
			await get_tree().process_frame
		await bot.stop()
	var f := FileAccess.open(out + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"in": bot != null, "goals": bot.log if bot != null else [], "stuck": bot.stuck if bot != null else [], "errors": watch.list(), "s": bot._t / 60.0 if bot != null else 0.0}))
	f.close()
	OS.remove_logger(watch)
	get_tree().quit(int(watch.count > 0 or bot == null))
