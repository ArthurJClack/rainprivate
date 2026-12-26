extends "res://tools/tests/car_life_test.gd"
## The car radio (docs/systems/radio.md): the stations and their songs, everybody on the same second, the dial, what leaks out
## of other cars, and the news.

const Plan := preload("res://src/interiors/plan.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const CarRadio := preload("res://src/view/car_radio.gd")


func _begin() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	_stations()
	_news()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path("waterfront"), i))
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _up(), 10.0)
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	sec = play.security
	life = play.life
	me = play.players.mine()
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	_clear()
	await _dial()
	await _street()
	await _shelves()
	note("car radio %.3f ms a frame, %.3f at most" % [Cost.avg(&"car_radio"), Cost.peak(&"car_radio")])
	check(Cost.avg(&"car_radio") < 0.15, "it costs next to nothing")
	Game.to_menu()
	await get_tree().process_frame
	done("RADIO")


## Whoever stands in a shop with a radio hears it, and nobody across the street does.
func _shelves() -> void:
	var rooms: Array = play.interiors.all.filter(func(r: Rooms.Room) -> bool: return Plan.make(r.of).has("radio"))
	note("%d of %d rooms have a radio" % [rooms.size(), play.interiors.all.size()])
	check(rooms.size() > 0, "there are radios on shelves")
	if rooms.is_empty():
		return
	var it: Rooms.Room = rooms[0]
	me.put(it.at + Basis(Vector3.UP, it.yaw) * Vector3(0, 0.1, 1.2))
	await _until(func() -> bool: return play.interiors.live.has(it), 20.0)
	play.residents.open[it.door] = true
	Clock.game_s = floorf(Clock.game_s / Days.DAY) * Days.DAY + 19.0 * Days.H
	await _until(func() -> bool: return play.car_radio.shop != null, 5.0)
	check(play.car_radio.shop != null and CarRadio.plays(play.car_radio.shop) != CarRadio.OFF, "one of them plays (%s, %s, in there %s, lit %s, %.1f m)" % [it.row.get("kind", ""), it.of.use, play.interiors.live.has(it), play.interiors.lit(it), (it.spot(it.row.get("radio", [0, 0, 0])) as Vector3).distance_to(me.at())])
	me.put(it.at + Basis(Vector3.UP, it.yaw) * Vector3(0, 0.1, 60.0))
	await _until(func() -> bool: return play.car_radio.shop != it, 5.0)
	check(play.car_radio.shop != it, "but not down the street")


func _stations() -> void:
	var seen: Dictionary = {}
	for s: Dictionary in CarRadio.stations():
		check(not seen.has(s.id), "%s is there once" % s.id)
		seen[s.id] = true
		check(bool(s.get("news", false)) or (s.lines as Array).size() >= 3, "%s has something to say" % s.name)
		for x: Array in s.songs:
			var a: AudioStream = load(CarRadio.SONGS % x[0])
			check(a != null and absf(a.get_length() - float(x[1])) < 0.2, "%s is as long as the table says (%.1f)" % [x[0], a.get_length() if a != null else 0.0])
	var likes: Dictionary = CarRadio.table().likes
	for m: String in likes:
		check(Models.ids().has(m), "%s is a car" % m)
		for l: String in likes[m]:
			check(seen.has(l), "%s: there is a station %s" % [m, l])
	var shelf: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/interiors/decor.json")).wall.radio_shelf
	for k: String in shelf.kinds:
		check(not (CarRadio.table().rooms.get(k, []) as Array).is_empty() and (CarRadio.table().rooms[k] as Array).all(func(s: String) -> bool: return seen.has(s)), "the radio in a %s has a station" % k)
	check(not CarRadio.has("patrol") and CarRadio.has("wren") and not CarRadio.has(Models.bikes()[0]), "patrol cars and bikes have none")
	# The program goes on without a hole, and every song comes round.
	for i in CarRadio.stations().size():
		var songs: Dictionary = {}
		var last := CarRadio.program(i, 0.0)
		var whole := true
		for t in range(1, 500):
			var p := CarRadio.program(i, float(t))
			songs[p.song] = true
			whole = whole and (absf(float(p.at) - float(last.at) - 1.0) < 0.01 if p.round == last.round else p.round == int(last.round) + 1 and float(p.at) <= 1.0)
			last = p
		check(whole and songs.size() == (CarRadio.stations()[i].songs as Array).size(), "%s plays on" % CarRadio.stations()[i].name)


func _news() -> void:
	check(CarRadio.hour(16.0 * 3600.0 + 620.0) == "ten past four" and CarRadio.hour(23.8 * 3600.0) == "a quarter to twelve" and CarRadio.hour(0.0) == "twelve o'clock", "it tells the time")
	var all: Dictionary = {}
	for n in 40:
		for w: String in (load("res://src/world/weather.gd") as GDScript).rows():
			var t := CarRadio.item(n, {"weather": w})
			check(t != "" and not t.contains("{"), "item %d in %s: %s" % [n, w, t]) if t == "" or t.contains("{") else null
			all[t] = true
	check(all.size() >= 14, "%d different things in the news" % all.size())
	check(CarRadio.item(2, {"bridge": true}).contains("drawbridge"), "an open drawbridge is news")


func _tap() -> void:
	Input.action_press(&"p_radio")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(&"p_radio")
	await get_tree().process_frame


func _dial() -> void:
	var r := _park("wren", AT + Vector3(4, 0, 0), 0.0)
	await _until(func() -> bool: return r.car != null, 5.0)
	await _get_in(r)
	r.car.drivetrain.running = true
	var radio: CarRadio = play.car_radio
	var first := CarRadio.on(r)
	check(await _until_on(radio, first), "the radio is on, on what the owner likes: %d" % radio.station)
	check(await _soon(func() -> bool: return radio._own.playing, 5.0), "there is music")
	var p := CarRadio.program(first, Clock.play_s)
	check(radio.song == p.song, "the song the station plays")
	check(absf(radio._own.get_playback_position() - float(p.at)) < 1.6, "at the second it is at: %.1f, %.1f" % [radio._own.get_playback_position(), p.at])
	await _tap()
	var second := CarRadio.on(r)
	check(second != first and await _until_on(radio, second), "the next one on the dial")
	check(play.hud.notices.lately.any(func(t: String) -> bool: return t.begins_with("RADIO")), "its name shows")
	for i in CarRadio.stations().size() + 2:
		if CarRadio.on(r) == CarRadio.OFF:
			break
		await _tap()
	check(CarRadio.on(r) == CarRadio.OFF and int(r.life.r) == -1, "past the last one it is off")
	check(await _soon(func() -> bool: return not radio._own.playing, 3.0), "and quiet")
	await _tap()
	check(CarRadio.on(r) == 0, "and then the first again")
	check(int(play.life._shown.get(r.id, {}).get("r", 0)) == 1, "everybody in the car hears of it")
	_clear()
	await _wait(0.5)
	check(radio.station == CarRadio.OFF, "outside we don't sit in it any more")


func _street() -> void:
	var radio: CarRadio = play.car_radio
	var r := _park("vandal", AT + Vector3(6, 0, 3), 0.0)
	await _until(func() -> bool: return r.car != null, 5.0)
	await _wait(0.5)
	check(not radio.leaking.has(r.id), "nobody in it, no music")
	r.npc = true
	r.windows |= 1
	check(await _soon(func() -> bool: return radio.leaking.has(r.id) and (radio.leaking[r.id] as AudioStreamPlayer3D).playing, 5.0), "somebody with a window down: the street hears it")
	r.npc = false
	check(await _soon(func() -> bool: return not radio.leaking.has(r.id), 3.0), "gone with them")
	play.cars.remove(r.id)


func _until_on(radio: CarRadio, i: int) -> bool:
	return await _soon(func() -> bool: return radio.station == i, 3.0)


func _soon(ok: Callable, s: float) -> bool:
	await _until(ok, s)
	return bool(ok.call())
