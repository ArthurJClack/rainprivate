extends Node3D
## The one world, with nobody at the keyboard. Same district as the game's (src/world/district.gd), no picture and no sound.
##   godot --headless --path . res://scenes/server.tscn -- [--world <folder>]
##   Rainshadow-game.exe --headless -- --server [--world <folder>]
##
## Players come and go, the world doesn't: src/server/journal.gd keeps it, roll.gd knows who is who, console.gd takes orders.
## Ends with code 75 when it wants to be started again (tools/server/). docs/systems/server.md

const Origin := preload("res://src/world/origin.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const District := preload("res://src/world/district.gd")
const Weather := preload("res://src/world/weather.gd")
const Sea := preload("res://src/world/sea.gd")
const Intro := preload("res://src/story/intro.gd")
const Safehouse := preload("res://src/home/safehouse.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wounds := preload("res://src/combat/wounds.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Config := preload("res://src/server/config.gd")
const Console := preload("res://src/server/console.gd")
const Journal := preload("res://src/server/journal.gd")
const Roll := preload("res://src/server/roll.gd")
const FLAG := "--server"
const AGAIN := 75                  # the exit code that asks to be started again
const NOTICE := [600, 300, 60, 30, 10]       # s before a restart
const RESTART := "RESTART"         # what players are told when the line goes: their game comes back by itself
const WET := 1.2                   # m under water: no place to wake up

var dir := "user://server"
var cfg: Config
var journal: Journal
var roll := Roll.new()
var console := Console.new()
var d := District.new()
var world: Origin
var weather := Weather.new()
var up := false                    # players can come in
var ends_in := -1.0                # s until the restart, below 0: none planned
var said: Array[String] = []       # the last lines of the log, for the console
var frames: PackedFloat32Array = []          # ms, of the last minute
var _why := ""
var _then := AGAIN
var _snap_in := 0.0
var _day := ""                     # the date of the last planned restart
var _new: Dictionary = {}          # peer -> s since they came in: is their spot any good?
var _told := 0
var _t0 := 0


static func wanted() -> bool:
	return OS.get_cmdline_user_args().has(FLAG)


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	AudioServer.set_bus_mute(0, true)
	var args := OS.get_cmdline_user_args()
	if args.find("--world") >= 0 and args.find("--world") + 1 < args.size():
		dir = args[args.find("--world") + 1]
	DirAccess.make_dir_recursive_absolute(dir)
	cfg = Config.new(dir + "/server.cfg")
	var map := String(cfg.of("town"))
	if not Baker.MAPS.has(map):
		_fail("there is no map called %s" % map)
		return
	if not Baker.up_to_date(map):
		say("building the map, this takes a minute")
		if Baker.new().run(map) != OK:
			_fail("the map doesn't build")
			return
	journal = Journal.new(dir + "/world")
	var err := Game.open_server(map, journal)
	for p in journal.problems:
		say(p)
	for line: String in Game.state.save.report:
		say("save: " + line)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		_fail("the world in %s can't be read (%s). Nothing was changed. Put a backup there, or move it away for a new world" % [ProjectSettings.globalize_path(dir), error_string(err)])
		return
	say("a new world" if err != OK else "the world as of day %d, %s" % [Clock.day() + 1, Clock.text()])
	Clock.set_day_minutes(float(cfg.of("day_minutes")))
	roll.most = clampi(int(cfg.of("slots")), 1, 100)
	roll.password = String(cfg.of("password"))
	roll.banned = cfg.of("banned")
	roll.here = func() -> Array: return Net.players.keys()
	Intro.on = true
	var port := int(cfg.of("port"))
	if Net.serve(Game.shared_world(), port, roll.most + 8, _admit) != OK:       # 8 more lines, for those who wait
		_fail(Net.last_error)
		return
	Net.linger = float(cfg.of("linger"))
	journal.start()
	_open()
	console.order = order
	if int(cfg.of("console_port")) > 0 and console.open(int(cfg.of("console_port"))) != OK:
		say("no console: port %d is taken" % int(cfg.of("console_port")))
	_snap_in = float(cfg.of("snapshot_minutes")) * 60.0
	_day = _date()
	up = true
	say("open on port %d after %.1f s, room for %d" % [port, (Time.get_ticks_msec() - _t0) / 1000.0, roll.most])


func _open() -> void:
	add_child(weather)
	Sea.open(Game.map, Baker.dir_of(Game.map))
	world = Origin.new()
	add_child(world)
	d.build(self, world, weather, Baked.new(Baker.dir_of(Game.map)))
	d.players.start_of = _start_of
	d.players.entered.connect(_came)
	Net.lost.connect(_lost)
	Net.player_left.connect(func(n: int) -> void: say("%s is gone, %d here" % [_name(n), Net.players.size()]))
	d.tow.spare = _theirs
	Net.calls.on(&"notice", func(_from: int, _x: String) -> void: pass)
	if d.story != null:
		d.story.placed = func(n: int) -> bool: return (Game.state.characters.get(n, {}) as Dictionary).get("at") is Vector3
		add_child(d.story)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"notice")
	console.close()


func say(line: String) -> void:
	var s := "%s  %s" % [Time.get_datetime_string_from_system(false, true), line]
	print(s)
	said.append(s)
	if said.size() > 60:
		said.pop_front()


func _fail(why: String) -> void:
	say("STOPPED: " + why)
	get_tree().quit(1)


static func _date() -> String:
	return Time.get_date_string_from_system()


static func _name(n: int) -> String:
	return "%s (%d)" % [String((Game.state.characters.get(n, {}) as Dictionary).get("name", "?")), n]


# ------------------------------------------------------------------------------------------------------------ in and out
func _admit(hello: Dictionary) -> Dictionary:
	if not up or ends_in >= 0.0 and ends_in < 15.0:
		return {"refuse": RESTART}
	# Whoever is still standing about after their line broke: write them down before they come in again.
	var x := roll.admit(hello, Time.get_ticks_msec())
	if x.has("refuse"):
		return x
	if d.players.bodies.has(int(x.n)):
		_park(int(x.n))
	x.merge(_start_of(int(x.n)))
	return x


func _start_of(n: int) -> Dictionary:
	var c: Dictionary = Game.state.characters.get(n, {})
	if c.get("at") is Vector3:
		return {"x": c.at.x, "y": c.at.y, "z": c.at.z, "yaw": float(c.get("yaw", 0.0))}
	return d.players.spawns[0]


func _came(n: int) -> void:
	var c: Dictionary = Game.state.characters.get(n, {})
	var b: Body = d.players.bodies[n]
	say("%s came in, %d here" % [_name(n), Net.players.size()])
	if not c.get("at") is Vector3:
		return
	_new[n] = 0.0
	b.stamina = float(c.get("stamina", 1.0))
	b.arms.carried = (c.arms as Array).duplicate(true)
	b.arms.cur = 0
	var w: Wounds = d.combat.wounds.get(Players.id_of(n))
	if w != null:
		w.health = clampf(float(c.health), 1.0, Wounds.FULL)
		w.worst = clampf(float(c.worst), w.health, Wounds.FULL)


## Their line is gone. The body stands there a while: nobody gets out of a chase by pulling the plug.
func _lost(n: int) -> void:
	var b: Body = d.players.bodies.get(n)
	if b == null:
		return
	if d.police != null and d.police.heat_of(n) > 0:
		Net.players[n].until = float(Net.players[n].until) + Net.linger * 5.0
	var r: Cars.Row = d.cars.rows.get(b.ride) if b.mode == Body.Mode.RIDE else null
	if r != null and int(r.riders.get(0, 0)) == n and r.car != null:
		r.far = false                      # nobody's foot is on it any more
		r.car.driven = false
	say("%s lost the line" % _name(n))


## Writes down where they are and what they have on them.
func _park(n: int) -> void:
	var b: Body = d.players.bodies.get(n)
	var c: Dictionary = Game.state.characters.get(n, {})
	if b == null or c.is_empty():
		return
	var at := b.at()
	if b.mode == Body.Mode.RIDE and d.cars.rows.has(b.ride):
		c.car = b.ride
		at = (d.cars.place(b.ride, b.spot, 0.0).at as Vector3) + Vector3.UP * 0.05       # beside it
	if b.aboard != 0:
		at = d.boats.ashore(at)
	c.at = at
	c.yaw = b.yaw
	c.stamina = b.stamina
	c.arms = b.arms.carried.duplicate(true)
	c.seen = int(Time.get_unix_time_from_system())
	var w: Wounds = d.combat.wounds.get(Players.id_of(n))
	c.health = w.health if w != null else Wounds.FULL
	c.worst = w.worst if w != null else Wounds.FULL
	if b.health <= 0.0 or w != null and w.down():      # they wake up at home, like anybody who went down
		var s: Dictionary = d.players.spawns[0]
		c.at = Vector3(float(s.x), float(s.y) + 0.1, float(s.z))
		c.health = Wounds.FULL
		c.worst = Wounds.FULL


## Is that a place to stand, now that there is ground? Home if not.
func _look_round(dt: float) -> void:
	for n: int in _new.keys():
		var b: Body = d.players.bodies.get(n)
		if b == null:
			_new.erase(n)
			continue
		_new[n] = float(_new[n]) + dt
		if not d.players._stands(b) and float(_new[n]) < 20.0:
			continue
		_new.erase(n)
		var at := b.at()
		if b.mode == Body.Mode.GROUND and not b._fits(at, 0.3, 1.7) or at.y < Sea.level - WET or at.y < -60.0:
			var s: Dictionary = d.players.spawns[0]
			b.rise()
			b.velocity = Vector3.ZERO
			b.put(Vector3(float(s.x), float(s.y) + 0.1, float(s.z)))
			say("%s couldn't stand where they were, sent home" % _name(n))


## The car somebody came in stays where they left it, for as long as they are away.
func _theirs(car: int) -> bool:
	for c: Dictionary in Game.state.characters.values():
		if int(c.get("car", 0)) == car:
			return true
	return false


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(dt: float) -> void:
	var t0 := Cost.begin()
	var now := Clock.tick_count
	for n: int in d.players.bodies:
		if (now + n) % Clock.TICK_HZ == 0:
			_park(n)
	# Moving cars have to be in the save's hands too: all of them once a second, a few at a time.
	var near := d.cars.near_
	for i in near.size():
		if (now + i) % Clock.TICK_HZ == 0:
			d.cars._keep(near[i])
	_look_round(dt)
	journal.step(now)
	Cost.end(&"server", t0)


func _process(delta: float) -> void:
	if not up:
		return
	console.poll()
	frames.append(delta * 1000.0)
	if frames.size() > 3600:
		frames = frames.slice(1800)
	while _told < journal.problems.size():
		say(journal.problems[_told])
		_told += 1
	_snap_in -= delta
	if _snap_in <= 0.0:
		_snap_in = float(cfg.of("snapshot_minutes")) * 60.0
		journal.snapshot()
	_plan()
	if ends_in >= 0.0:
		var was := ends_in
		ends_in -= delta
		for s: int in NOTICE:
			if was > s and ends_in <= s:
				announce("%s IN %s" % [_why, "%d MINUTES" % (s / 60) if s > 60 else "ONE MINUTE" if s == 60 else "%d SECONDS" % s])
		if ends_in < 0.0:
			finish()


## The daily one.
func _plan() -> void:
	var at := String(cfg.of("restart"))
	if at == "" or ends_in >= 0.0 or _day == _date():
		return
	var t := Time.get_time_dict_from_system()
	var p := at.split(":")
	var left := (int(p[0]) * 60 + (int(p[1]) if p.size() > 1 else 0)) * 60 - (int(t.hour) * 60 + int(t.minute)) * 60 - int(t.second)
	if left <= 600 and left > 0:
		restart_in(left, "THE WORLD RESTARTS")
	elif left <= 0:
		_day = _date()


func announce(text: String) -> void:
	say("said: " + text)
	Net.calls.send(&"notice", text)


## code 0: and stays down.
func restart_in(s: float, why: String, code: int = AGAIN) -> void:
	ends_in = s + 0.01
	_why = why
	_then = code
	_day = _date()


## Everybody is written down where they stand, told, and the world is on disk before this ends.
func finish() -> void:
	up = false
	ends_in = -1.0
	say("going down with %d players" % Net.players.size())
	for n: int in d.players.bodies:
		_park(n)
	for n: int in Net.players.keys():
		Net.kick(n, RESTART if _then == AGAIN else "the server was shut down")
	for r: Cars.Row in d.cars.near_:
		d.cars._keep(r)
	journal.round_now()
	journal.snapshot()
	journal.close()
	for p in journal.problems.slice(_told):
		say(p)
	_back_up()
	await get_tree().create_timer(1.5).timeout
	say("down")
	console.close()
	Game.state.scratch = true
	Net.leave()
	get_tree().quit(_then)


func _back_up() -> void:
	var to := String(cfg.of("backup_to"))
	if to == "":
		return
	var into := "%s/%s" % [to, Time.get_datetime_string_from_system().replace(":", "-")]
	if DirAccess.make_dir_recursive_absolute(into) != OK:
		say("no backup: %s can't be written" % to)
		return
	var from := dir + "/world"
	var n: int = Journal.numbers(from, "snap").max()
	var err := DirAccess.copy_absolute("%s/world.%d.snap" % [from, n], "%s/world.%d.snap" % [into, n])
	DirAccess.copy_absolute(cfg.path, into + "/server.cfg")
	say("backup in %s" % into if err == OK else "the backup failed (%s)" % error_string(err))
	var old := Array(DirAccess.get_directories_at(to)).filter(func(x: String) -> bool: return x.length() == 19 and x[10] == "T")
	old.sort()
	while old.size() > maxi(int(cfg.of("backups")), 1):
		var gone := "%s/%s" % [to, old.pop_front()]
		for f in DirAccess.get_files_at(gone):
			if f.begins_with("world.") or f == "server.cfg":
				DirAccess.remove_absolute(gone + "/" + f)
		DirAccess.remove_absolute(gone)


# --------------------------------------------------------------------------------------------------------------- the console
const ORDERS := "who | stats | log | say <text> | kick <n> | ban <n> | unban <name> | send <n> home | send <n> to <m> | save | restart [minutes] | stop [minutes] | cancel"

func order(w: PackedStringArray) -> String:
	var n := int(w[1]) if w.size() > 1 and w[1].is_valid_int() else 0
	match w[0].to_lower():
		"who":
			var out := PackedStringArray(["%d of %d" % [Net.players.size(), roll.most]])
			for p: int in Net.players:
				var b: Body = d.players.bodies.get(p)
				out.append("%d  %s  %s  %s  %.0f KBIT/S  account %s" % [p, _name(p), "away" if not Net.is_ready(p) else "here", str((b.at() as Vector3).round()) if b != null else "-", Net.meter.kbit(p), Game.state.characters[p].account])
			return "\n".join(out)
		"stats": return stats()
		"log": return "\n".join(said)
		"say":
			announce(" ".join(w.slice(1)).to_upper().left(120))
			return "said"
		"kick", "ban":
			if not Net.players.has(n):
				return "nobody has that number, see: who"
			if w[0].to_lower() == "ban":
				roll.banned.append(Game.state.characters[n].account)
				cfg.values.banned = roll.banned
				cfg.save()
			say("%s: %s" % [w[0], _name(n)])
			Net.kick(n, "you were sent away")
			return "done"
		"unban":
			var who := " ".join(w.slice(1))
			var known := roll.banned.has(who)
			roll.banned.erase(who)
			cfg.values.banned = roll.banned
			cfg.save()
			return "done" if known else "that isn't on the list: %s" % [roll.banned]
		"send":
			var b: Body = d.players.bodies.get(n)
			if b == null or w.size() < 3:
				return "send <number> home, or: send <number> to <number>"
			var s: Dictionary = d.players.spawns[0]
			var to := Vector3(float(s.x), float(s.y) + 0.1, float(s.z))
			if w[2] == "to":
				var o: Body = d.players.bodies.get(int(w[3]) if w.size() > 3 else 0)
				if o == null:
					return "nobody has that number"
				to = d.players._beside(o, b)
			if b.mode == Body.Mode.RIDE:
				b._step_down()
			b.rise()
			b.velocity = Vector3.ZERO
			b.put(to)
			return "done"
		"save":
			journal.snapshot()
			return "writing"
		"restart", "stop":
			restart_in(maxf(float(w[1]) * 60.0 if w.size() > 1 else 0.0, 0.0), "THE WORLD RESTARTS" if w[0] == "restart" else "THE WORLD CLOSES", AGAIN if w[0] == "restart" else 0)
			return "in %.0f s" % ends_in
		"cancel":
			ends_in = -1.0
			return "never mind"
	return ORDERS


func stats() -> String:
	var f := Array(frames.duplicate())
	f.sort()
	var out := PackedStringArray(["%s, up %.1f h, build %s, %s" % [cfg.of("name"), (Time.get_ticks_msec() - _t0) / 3_600_000.0, ProjectSettings.get_setting("application/config/build", 0), Clock.text()],
		"players %d, people out %d, cars %d (%d close to someone)" % [Net.players.size(), d.residents.out.size() if d.residents != null else 0, d.cars.rows.size(), d.cars.near_.size()],
		"frame p50 %.1f p99 %.1f ms, busy %.1f ms, %d ticks dropped, %.0f MB" % [f[f.size() / 2] if not f.is_empty() else 0.0, f[f.size() * 99 / 100] if not f.is_empty() else 0.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Clock.dropped, OS.get_static_memory_usage() / 1048576.0],
		"journal %d rounds, %d frames on disk, %d snapshots, longest step %.1f ms" % [journal.rounds, journal.written, journal.snaps, journal.peak_us / 1000.0]])
	return "\n".join(out)
