extends "res://tools/tests/test_base.gd"
## The weather (docs/systems/weather.md): every kind comes round, streets get wet and dry, puddles lag behind, grip and sight
## match the tables, the sun keeps its hours, a guest has the host's weather, and it survives a save.
## `-- only <part ...>` runs just those: rules sun ground play guest.

const Lamplight := preload("res://src/view/lamplight.gd")
const Baker := preload("res://src/bake/baker.gd")
const Weather := preload("res://src/world/weather.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const Senses := preload("res://src/pop/senses.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Residents := preload("res://src/pop/residents.gd")
const RainSound := preload("res://src/view/rain_sound.gd")
const WorldState := preload("res://src/core/world_state.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/weather.json"
const HOME := Vector3(-79.0, 5.3, 200.0)

var play: Node
var me: Body


func _ready() -> void:
	OS.set_environment("RAINSHADOW_STILL", "0")
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	for p: Array in [["rules", _rules], ["sun", _sun], ["ground", _ground], ["play", _play], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			if play == null and p[0] in ["play", "guest"]:
				await _enter()
			await (p[1] as Callable).call()
			if play == null:
				Game.state = null
	if play != null:
		note("weather %.3f ms a tick, rain %.3f ms a frame" % [Cost.avg(&"weather"), Cost.avg(&"rain")])
		play.weather.kept.clear()
		Game.to_menu()
		await get_tree().process_frame
	done("WEATHER")


# ------------------------------------------------------------------------------------------------------ without a world
func _own() -> Weather:
	Game.state = WorldState.new("weather test", 7)
	var w := Weather.new()
	w.kept = {}
	w.ends = 3600.0
	return w


func _rules() -> void:
	var rows := Weather.rows()
	for id: String in rows:
		var r: Dictionary = rows[id]
		check(float(r.hours[0]) > 0.0 and float(r.hours[1]) >= float(r.hours[0]), "%s has hours" % id)
		for to: String in r.next:
			check(rows.has(to) and to != id, "%s leads on to a kind there is: %s" % [id, to])
	var w := _own()
	var hours: Dictionary = {}
	var short := INF
	var spell := 0.0
	var last := w.kind
	var jump := 0.0
	const DAYS := 60
	for n in DAYS * 24 * 60:
		var before: float = w.values.rain
		w.step(60.0)
		jump = maxf(jump, absf(float(w.values.rain) - before))
		hours[w.kind] = float(hours.get(w.kind, 0.0)) + 1.0 / 60.0
		spell += 1.0 / 60.0
		if w.kind != last:
			short = minf(short, spell)
			spell = 0.0
			last = w.kind
		if w.wet < 0.0 or w.wet > 1.0 or w.pools < 0.0 or w.pools > 1.0:
			check(false, "wetness stays between 0 and 1")
			break
	check(hours.size() == rows.size(), "in %d days every kind has come round (%s)" % [DAYS, ", ".join(hours.keys())])
	check(short > 0.8, "none is over at once (shortest %.1f h)" % short)
	check(jump < 0.12, "nothing starts from one minute to the next (%.3f)" % jump)
	var rain := 0.0
	for id: String in hours:
		if float(rows[id].rain) > 0.0:
			rain += float(hours[id])
	var share := rain / (DAYS * 24.0)
	check(share > 0.35 and share < 0.75, "it rains a lot, not always (%d%% of the time)" % roundi(share * 100.0))
	note(", ".join(hours.keys().map(func(id: String) -> String: return "%s %d%%" % [id, roundi(float(hours[id]) / DAYS / 0.24)])))
	# The same world has the same weather.
	var a := _own()
	var one := PackedStringArray()
	for n in 2000:
		a.step(120.0)
		one.append(a.kind)
	var b := _own()
	var same := true
	for n in 2000:
		b.step(120.0)
		same = same and b.kind == one[n]
	check(same, "one seed, one weather")
	# Saved in the middle of turning, and back.
	a.turn("downpour")
	a.step(500.0)
	var c := Weather.new()
	c.restore(JSON.parse_string(JSON.stringify(a.snapshot())))
	check(c.kind == a.kind and absf(float(c.values.rain) - float(a.values.rain)) < 0.001 and absf(c.wet - a.wet) < 0.001, "a save brings back half a turn")
	# The wire.
	var d := Weather.new()
	a.from_deg = 200.0
	d.unpack(a.pack())
	var off := 0.0
	for n: String in Weather.NUMBERS:
		off = maxf(off, absf(float(d.values[n]) - float(a.values[n])) / maxf(float(a.values[n]), 1.0))
	check(d.kind == a.kind and off < 0.01 and absf(d.wet - a.wet) < 0.001 and absf(d.from_deg - 200.0) < 1.5, "%d bytes carry it" % a.pack().size())
	d.unpack(PackedByteArray([200, 1, 2]))
	check(d.kind == a.kind, "nonsense changes nothing")
	for x: Weather in [w, a, b, c, d]:
		x.free()


func _sun() -> void:
	var t0 := Time.get_ticks_msec()
	var loops: Dictionary = {}
	RainSound.compose(loops)
	var seams := true
	for n: String in loops:
		var b: PackedByteArray = loops[n]
		seams = seams and absi(b.decode_s16(0) - b.decode_s16(b.size() - 2)) < 14000
	check(loops.size() == RainSound.LOOPS.size() and seams, "loops that join up, made in %d ms" % (Time.get_ticks_msec() - t0))
	note("sounds made in %d ms" % (Time.get_ticks_msec() - t0))
	var noon := Weather.sun_at(13.0)
	check(noon.y > 0.6 and noon.z > 0.5 and absf(noon.x) < 0.01, "at noon it stands in the south")
	check(Weather.sun_at(8.0).x > 0.6 and Weather.sun_at(18.0).x < -0.6, "it comes up in the east and goes down in the west")
	check(absf(noon.length() - 1.0) < 0.001, "a direction")
	var w := Weather.new()
	var up := -1.0
	var down := -1.0
	for m in 24 * 60:
		w.hold_hour = m / 60.0
		w._shine()
		if not w.dark and up < 0.0:
			up = m / 60.0
		if w.dark and up >= 0.0 and down < 0.0:
			down = m / 60.0
	check(up > 6.0 and up < 7.5 and down > 18.5 and down < 20.0, "light from %.1f to %.1f" % [up, down])
	w.free()


func _ground() -> void:
	var w := _own()
	w.wet = 0.0
	w.pools = 0.0
	w.turn("downpour", true)
	w.wet = 0.0
	w.pools = 0.0
	w.soak(600.0)
	check(w.wet > 0.9 and w.pools < 0.4, "ten minutes of it soak a street, puddles take longer (%.2f, %.2f)" % [w.wet, w.pools])
	w.soak(3600.0)
	check(w.pools > 0.9, "an hour fills them (%.2f)" % w.pools)
	w.turn("clear", true)
	w.hold(13.0)
	w.soak(3600.0)
	var wet := w.wet
	check(wet > 0.3 and wet < 0.95 and w.pools > 0.7, "an hour of sun dries a part (%.2f, %.2f)" % [wet, w.pools])
	w.soak(3.0 * 3600.0)
	check(w.wet == 0.0 and w.pools > 0.05, "dry roads with puddles on them (%.2f)" % w.pools)
	w.soak(12.0 * 3600.0)
	check(w.pools == 0.0, "then those go too")
	w.turn("drizzle", true)
	w.wet = 0.0
	w.soak(5.0 * 3600.0)
	check(w.wet > 0.3 and w.wet < 0.6, "drizzle only dampens it (%.2f)" % w.wet)
	# Puddles that grow, on the spots the shader puts them.
	var areas: Array[float] = []
	for full: float in [0.0, 0.3, 0.7, 1.0]:
		Underfoot.pools = full
		var n := 0
		for i in 4000:
			n += int(Underfoot.pool(fmod(i * 7.31, 211.0), fmod(i * 3.77, 173.0)) > 0.002)
		areas.append(n / 40.0)
	check(areas[0] == 0.0 and areas[1] < areas[2] and areas[2] < areas[3] and areas[3] < 45.0, "puddles grow: %s %% of a road" % [areas])
	# Sight and hearing by the table.
	for id: String in Weather.rows():
		w.turn(id, true)
		var r: Dictionary = Weather.rows()[id]
		check(absf(Senses.reach(1.0, Senses.air) - float(r.sight)) < 0.5 and absf(Senses.din - float(r.din)) < 0.01, "%s: a person shows at %d m" % [id, int(r.sight)])
	w.turn("windstorm", true)
	check(Senses.hears(40.0, 100.0, false) and not Senses.hears(60.0, 100.0, false), "a storm covers a noise")
	# Snow above its line.
	w.turn("snow", true)
	var hill := StaticBody3D.new()
	hill.set_meta(&"surface", "grass")
	check(Underfoot.surface(hill, 0, 0, Vector3(0, 60, 0)) == "grass" and Underfoot.surface(hill, 0, 0, Vector3(0, 120, 0)) == "snow", "snow from %d m up" % int(w.snow_line))
	check(w.word(5.0) == "COLD RAIN" and w.word(300.0) == "SNOW", "and the word for it goes by where one stands")
	hill.free()
	w.free()
	Underfoot.wetness = 0.45
	Underfoot.pools = 0.8
	Underfoot.snow_line = 800.0
	Senses.clear_air()


# ------------------------------------------------------------------------------------------------------------ in the game
func _enter() -> void:
	Game.to_play("waterfront")
	Game.state.police.clear()
	Game.state.weather.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	play = get_tree().current_scene
	me = play.players.mine()
	me.put(HOME)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.5)


func _play() -> void:
	var w: Weather = play.weather
	# Nobody sits in the rain, and drivers put their lights on.
	w.hold(13.0)
	w.turn("clear", true)
	await _wait(2.0)
	var before := _sitting()
	check(not play.town.night and play.town.traffic.pace == 1.0, "a clear noon: no lights")
	var lit := func() -> int: return play.lamplight.get_children().filter(func(l: SpotLight3D) -> bool: return l.visible and l.light_energy > 0.1).size()
	check(lit.call() == 0, "no street lamp shines at noon")
	w.hold(23.0)
	var home := me.at()
	me.put((play.props.home[play.things.by_id["lamp"].all[0]] as Transform3D) * Vector3(0.6, 0.2, -0.9))
	await _wait(2.0)
	check(lit.call() > 0, "at night they do (%d), on people and cars" % lit.call())
	check(play.people.own()._mesh.layers & Lamplight.LAYER != 0, "that is us")
	me.put(home)
	w.hold(13.0)
	w.turn("downpour", true)
	await _wait(3.0)
	check(play.town.night and play.town.traffic.pace < 0.85, "a downpour: lights on, slower")
	await _until(func() -> bool: return _sitting() == 0, 24.0)       # everyone is looked at once in 10 s; those on their way there turn round
	await _wait(0.1)
	for l: Residents.Life in play.residents.lives:
		if l.mode == Residents.M.OUT and l.plan[l.k].act in [Days.Act.BENCH, Days.Act.RAIL, Days.Act.MEET, Days.Act.STROLL]:
			note("stays: act %d, step %d of %d, held %.1f, leaves in %.0f, wet out %s" % [l.plan[l.k].act, l.k, l.plan.size(), l.held, play.residents._leaves(l) - Clock.game_s, play.residents.wet_out(l, l.plan[l.k].act)])
	check(_sitting() == 0, "whoever sat about has gone (%d did)" % before)
	check(play.rain._drops.visible and play.rain._rings.visible, "it comes down")
	await _until(func() -> bool: return play.rain._heights.count(-1000.0) < 100, 3.0)
	var i := posmod(floori(me.position.z), 32) * 32 + posmod(floori(me.position.x), 32)
	check(absf(play.rain._heights[i] - me.position.y) < 0.6, "and lands on the ground (%.2f, we stand at %.2f)" % [play.rain._heights[i], me.position.y])
	await _until(func() -> bool: return play.rain.sound._task < 0, 10.0)
	await _wait(1.5)
	var heard: Dictionary = play.rain.sound.levels
	check(float(heard.rain) + float(heard.roof) + float(heard.soft) > 0.8, "one hears it (%s)" % [heard])
	# Tires on wet and on dry.
	var grips: Array[float] = []
	var r: Cars.Row = null
	for id: String in ["clear", "downpour"]:
		w.turn(id, true)
		w.wet = 1.0 if id == "downpour" else 0.0
		w.pools = 0.0
		w._apply()
		if r == null:
			r = play.cars.add("marquess", 0, Vector3(-73.0, 5.3, 170.0), 0.0)
		await _until(func() -> bool: return r.car != null, 5.0)
		await _wait(2.0)
		if r != null and r.car != null:
			r.car.wheels[0].prepare_surface(Underfoot.wetness)
			grips.append(float(r.car.wheels[0]._mu))
			note("%s on %s: %.3f" % [id, r.car.wheels[0].surface, grips[-1]])
			if grips.size() == 2:
				var f := float(Surfaces.get_def(r.car.wheels[0].surface).wet_factor)
				check(grips[1] < grips[0] * (f + 0.12) and grips[1] > grips[0] * (f - 0.2), "wet grip as in the table: %.2f of dry, table %.2f" % [grips[1] / grips[0], f])
	check(grips.size() == 2, "a car stood there both times")
	# It drums on that car, and what is under a roof stays dry: shaders read both from the same map.
	me.put(Vector3(-78.0, 5.3, 170.0))
	await _until(func() -> bool: return play.rain._hits.any(func(h: Array) -> bool: return float(h[2]) < 1.0), 8.0)
	var on: Array = play.rain._hits.filter(func(h: Array) -> bool: return float(h[2]) < 1.0)
	check(not on.is_empty() and on.all(func(h: Array) -> bool: return (h[1] as Vector3).y > -0.5), "drops burst on the cars (%d at once)" % on.size())
	var same := true
	for k in 32 * 32:
		same = same and play.rain._cells[k * 2] == play.rain._heights[k]
	check(same, "the map shaders read says the same as ours")
	check(RenderingServer.global_shader_parameter_get_list().has(&"overhead"), "and they all have it")
	# Night comes by the clock.
	w.hold(-1.0)
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 1.0 * Days.H
	await _wait(1.0)
	check(w.dark and play.sky.night and play.minds._light(Vector3(-79, 5, 200)) < 0.95, "one in the morning is dark")
	Clock.game_s += 11.0 * Days.H
	await _wait(1.0)
	check(not w.dark and not play.sky.night, "noon is not")
	# Every kind once, for errors in what draws it.
	for id: String in Weather.rows():
		w.turn(id)
		w.step(2000.0)
		await _wait(0.3)
	check(w.kind == "snow" and float(w.values.rain) > 0.45, "through all of them")


func _sitting() -> int:
	var n := 0
	for l: Residents.Life in play.residents.lives:
		n += int(l.mode == Residents.M.OUT and l.held <= 0.0 and l.plan[l.k].act in [Days.Act.BENCH, Days.Act.RAIL, Days.Act.MEET, Days.Act.STROLL])
	return n


## A second game joins; it has our rain, wetness and sun.
func _guest_sees() -> void:
	check(Game.host() == OK, "the district can be hosted")
	play.weather.turn("downpour", true)
	play.weather.hold(20.5)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/weather_test.tscn", "--", "joins"])
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	await _wait(0.3)
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	check(got is Dictionary, "the guest got in")
	if got is Dictionary:
		check(got.kind == "downpour" and float(got.rain) > 0.95 and got.dark, "with the host's weather and dusk: %s" % [got])
		check(absf(float(got.wet) - play.weather.wet) < 0.05 and absf(float(got.under) - float(got.wet)) < 0.01, "and streets as wet")
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 40.0)
	await _wait(2.5)
	var w: Weather = get_tree().current_scene.weather
	var f := FileAccess.open(OUT + ".part", FileAccess.WRITE)
	f.store_string(JSON.stringify({"kind": w.kind, "rain": w.values.rain, "wet": w.wet, "under": Underfoot.wetness, "dark": w.dark}))
	f.close()
	DirAccess.rename_absolute(OUT + ".part", OUT)
	await _wait(20.0)
	get_tree().quit()


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, most: float) -> void:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
