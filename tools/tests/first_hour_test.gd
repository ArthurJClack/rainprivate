extends "res://tools/tests/slice_test.gd"
## The first hour (src/story/intro.gd), played by a bot from the ferry to the three messages, five times over: with nothing
## skipped, shot in the middle of the chase, caught by the truck, arrested with the bag, and with the game closed halfway.
## Then the hints (src/ui/hints.gd), the pause menu, and a friend who joins. `-- only <part ...>` runs just those.

const Intro := preload("res://src/story/intro.gd")
const Cast := preload("res://src/story/cast.gd")
const Hints := preload("res://src/ui/hints.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Pause := preload("res://src/ui/pause.gd")
const PAL := "user://tests/first_hour.json"

var story: Intro
var said: Array = []
var told: Array = []
var again: Array = []
var full := true                   # walk every meter and hear every line


func _go() -> void:
	_start()
	DirAccess.remove_absolute(PAL)
	Intro.on = true
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	await _open(true)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["whole", _whole], ["shot", _shot], ["caught", _caught], ["arrested", _arrested], ["closed", _closed], ["skip", _skip], ["hints", _hints], ["pause", _pause], ["pal", _pal]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			full = p[0] == "whole"
			await (p[1] as Callable).call()
	note("story %.3f ms a frame now, %.3f at most" % [Cost.avg(&"story"), Cost.peak(&"story")])
	for g: Intro.Group in story.groups.duplicate():      # or whoever joins the next test's world begins on the ferry
		story._end(g)
	Game.to_menu()
	await get_tree().process_frame
	done("FIRST_HOUR")


## In the game's own time: with --fixed-fps this runs as fast as the machine can.
func _until(ok: Callable, s: float) -> void:
	var t0 := Engine.get_physics_frames()
	while not bool(ok.call()) and Engine.get_physics_frames() - t0 < s * 60.0:
		await get_tree().process_frame


func _open(empty: bool) -> void:
	Game.to_play("waterfront")
	if empty:
		for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.smuggling, Game.state.stores, Game.state.lockers, Game.state.props, Game.state.doors, Game.state.story]:
			d.clear()
		for kind: int in [Ids.Kind.LOAD, Ids.Kind.CAR]:
			for id: int in Game.state.entities.of_kind(kind).duplicate():
				Game.state.entities.remove(id)
		Clock.game_s = (floorf(Clock.game_s / Days.DAY / 7.0) + 1.0) * 7.0 * Days.DAY + Days.DAY + 10.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	story = play.story
	cmd = Cmd.new()
	story.line.connect(func(id: int, who: String, text: String, _s: float) -> void: said.append([id, who, text]))
	story.noted.connect(func(t: String) -> void: again.append(t))
	Events.story_step.connect(func(_g: int, id: String) -> void: told.append(id))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.5)


func _new() -> void:
	_clear()
	for g: Intro.Group in story.groups.duplicate():
		story._end(g)
	story._finished().clear()
	story.messages.clear()
	said.clear()
	told.clear()
	again.clear()
	story._arrive(1)
	await _until(func() -> bool: return play.players._stands(me) and me.mode == Body.Mode.GROUND, 20.0)
	await _wait(0.3)


func _at() -> String:
	return String(story.me.get("step", ""))


func _till(id: String, s: float) -> bool:
	await _until(func() -> bool: return _at() == id, s)
	if _at() != id:
		check(false, "gets to '%s' (still at '%s' after %.0f s, we are at %s)" % [id, _at(), s, me.at().round()])
	return _at() == id


## Hears them out, or not.
func _listen(next: String) -> bool:
	if full:
		return await _till(next, 75.0)
	var from := _at()
	for n in 60:
		if _at() != from:
			break
		var best := 0
		for id: int in story.folk.all:
			if best == 0 or story.folk.near(id, me.at()) < story.folk.near(best, me.at()):
				best = id
		if best != 0 and story.folk.near(best, me.at()) > 3.6:
			var at: Vector3 = story.folk.all[best].at
			me.put(at + (me.at() - at).normalized() * 2.2 + Vector3.UP * 0.1)
			await _wait(0.2)
		if best != 0:
			story.ask(best, -1)
		await _wait(0.2)
	return await _till(next, 20.0)


func _step_to(to: Vector3) -> void:
	if full:
		await _walk(to, 1.2, 60.0)
	else:
		me.put(to + Vector3.UP * 0.15)
		await _until(func() -> bool: return play.players._stands(me), 15.0)
		await _wait(0.3)


func _ikes() -> Cars.Row:
	return play.cars.rows.get(int(story.me.get("car", 0)))


## From the ferry to the wheel of Ike's car.
func _ashore() -> bool:
	check(_at() == "deck" and me.at().distance_to(Vector3(-481, 3.8, 136.5)) < 3.0, "we wake up on the ferry (%s)" % me.at().round())
	check(me.is_on_floor() and absf(me.at().y - 3.74) < 0.12, "on a deck that holds us (%.2f)" % me.at().y)
	cmd.buttons = Cmd.B.SPRINT
	await _step_to(Vector3(-460.5, 3.74, 134.0))
	cmd.buttons = 0
	if not await _till("found", 5.0):
		return false
	await _until(func() -> bool: return story.folk.all.size() == 3 and story.folk.all.values().all(func(a: Cast.Actor) -> bool: return a.body != null), 5.0)
	check(story.folk.all.size() == 3, "an inspector, Wren and a deckhand stand round the car")
	if not await _listen("ashore"):
		return false
	cmd.buttons = Cmd.B.SPRINT
	if full:
		for p: Vector3 in [Vector3(-446, 3.74, 131.5), Vector3(-424, 3.74, 138), Vector3(-262, 3.74, 140), Vector3(-240, 3.74, 134)]:
			check(await _walk(p, 1.5, 45.0), "on foot to %s" % p.round())
	await _step_to(Vector3(-221.5, 3.74, 120.6))
	cmd.buttons = 0
	if not await _till("ike", 5.0) or not await _listen("wheel"):
		return false
	await _until(func() -> bool: return _ikes() != null and _ikes().car != null and _ikes().mate, 20.0)
	var r := _ikes()
	check(r != null and r.mate and not play.cars.vacant(r.id, 1), "Ike sits in the passenger seat, and that one is taken")
	check(r != null and not r.car.manual(), "an automatic, for the first one")
	await _sit(r)
	return await _till("repo", 3.0)


## Away from the truck: down Front Street and round some blocks.
func _escape() -> bool:
	var r := _ikes()
	# It waits for whoever drives past its place.
	await _until(func() -> bool: return story._row(story.groups[0], "repo") != null, 10.0)
	var t: Cars.Row = story._row(story.groups[0], "repo")
	check(t != null and t.npc, "the repo truck is up the street")
	var most := [0.0, INF]
	var look := func(_dt: float) -> void:
		if Clock.tick_count % 10 == 0:              # the bot can't overtake: whoever drives in front of it is gone
			for o: Cars.Row in play.cars.rows.values():
				var to := (o.at - r.at) * Vector3(1, 0, 1)
				if o.trip != null and to.length() < 45.0 and o.riders.is_empty() and to.normalized().dot(-Basis(r.q).z) > 0.8:
					play.cars.remove(o.id)
		if is_instance_valid(t) and _at() == "repo":
			most[0] = maxf(most[0], t.vel.length())
			most[1] = minf(most[1], t.at.distance_to(r.at))
	Clock.tick.connect(look)
	var way := _streets(r.at, [Vector3(-212, 0, 380), Vector3(-212, 0, 530), Vector3(-67, 0, 440), Vector3(-67, 0, 100), Vector3(-67, 0, -100), Vector3(50, 0, -300), Vector3(50, 0, 0), Vector3(-67, 0, -100), Vector3(-67, 0, 200)])
	_clear_road(way, 60)
	await _drive(r, way, 24.0, 150.0, func() -> bool: return _at() != "repo")
	Clock.tick.disconnect(look)
	note("the truck did %.0f m/s at most and got as close as %.0f m" % most)
	check(float(most[0]) > 8.0, "it does come after us")
	return await _till("room", 1.0)


## Home with Ike, the shouting match, the bed.
func _to_room() -> bool:
	var r := _ikes()
	if me.mode != Body.Mode.RIDE:
		await _sit(r)
	play.cars.put(r, Vector3(-204.6, 3.7, 160.0), Quaternion(Vector3.UP, 0.0))
	r.car.linear_velocity = Vector3.ZERO
	await _wait(0.6)
	if not await _till("shout", 8.0):
		return false
	check(not r.mate, "Ike gets out")
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 5.0)
	var room: Object = play.home.room
	me.put(room.spot([1.6, 0.1, 2.6]))
	await _until(func() -> bool: return play.players._stands(me), 15.0)
	check(await _walk(room.spot([1.6, -1.4]), 0.4), "in through the door")
	if not await _listen("bed"):
		return false
	return await _rest()


func _rest() -> bool:
	var room: Object = play.home.room
	var bed: Vector3 = room.spot(room.row.bed)
	me.put(bed + (room.spot([0, -5.0]) - bed).normalized() * 1.2 * Vector3(1, 0, 1) + Vector3.UP * 0.1)
	me.put(Vector3(me.at().x, room.at.y + 0.1, me.at().z))
	await _wait(0.3)
	await _face(bed)
	check(me.prompt() == "REST AND SAVE", "the bed (%s)" % me.prompt())
	await _press(Cmd.B.USE)
	if not await _till("ask", 3.0):
		return false
	me.put(room.spot([1.6, 0.1, -1.4]))
	await _wait(0.3)
	return await _listen("stash")


func _bag() -> bool:
	var room: Object = play.home.room
	me.put(Vector3(-226, 3.9, -118))
	# The car from the part that played it all may still be parked there, and its trunk comes before a bag on the ground.
	for id: int in play.cars.rows.keys():
		if (play.cars.rows[id] as Cars.Row).at.distance_to(me.at()) < 15.0:
			note("in the way: %s" % (play.cars.rows[id] as Cars.Row).model)
			play.cars.remove(id)
	await _until(func() -> bool: return play.players._stands(me), 15.0)
	await _wait(1.0)
	var l: Loads.Load = loads.all.get(int(story.groups[0].rec.bag))
	check(l != null and loads.place(l).distance_to(Vector3(-228, 3.9, -121)) < 1.0, "Ike's duffel lies on the promenade")
	if l == null:
		return false
	var at := loads.place(l)
	await _walk(at + Vector3(0, 0, 0.9), 0.25)
	await _face(at)
	await _press(Cmd.B.USE)
	check(me.holds == l.n + 1, "we pick it up")
	await _wait(0.4)
	check(Vector3(story.me.at[0], 0, story.me.at[2]).distance_to(room.at * Vector3(1, 0, 1)) < 4.0, "and the mark goes to the room")
	me.put(room.spot([1.6, 0.1, 2.6]))
	await _until(func() -> bool: return play.players._stands(me), 15.0)
	var had := Wallet.has(1)
	await _walk(room.spot([1.6, -1.4]), 0.4)
	var ok := await _till("short", 5.0)
	check(Wallet.has(1) == had + 100, "a hundred for the trouble")
	if me.holds != 0:
		await _press(Cmd.B.USE)
	return ok


## The run itself, by hand, in Ike's car.
func _short() -> bool:
	runs._restock(true)
	var r := _ikes()
	play.cars.put(r, PIER, Quaternion(Vector3.UP, -PI * 0.5))
	me.put(PIER + Vector3(-3, 0.2, 5))
	await _until(func() -> bool: return play.players._stands(me) and r.car != null and runs.skipper() != null and runs.skipper().body != null and not runs.offers.is_empty() and int(runs.offers[0][1]) == 2, 20.0)
	check(not runs.offers.is_empty() and int(runs.offers[0][1]) == 2 and int(runs.offers[0][2]) == 260, "two cases to somewhere close, on top of the skipper's list (%s)" % str(runs.offers))
	await _walk(runs.skipper().body.at() + Vector3(1.4, 0, 0), 0.4)
	runs.ask(Runs.id_of(0), 0)
	await _until(func() -> bool: return not runs.job.is_empty(), 3.0)
	note("the first run starts after %.0f s" % ((Clock.tick_count - _t0) * Clock.DT))
	for i in 2:
		check(await _load(r), "case %d in the trunk" % (i + 1))
	await _until(func() -> bool: return not runs.runs.is_empty() and int(runs.runs[0].van) != 0, 10.0)
	if runs.runs.is_empty() or int(runs.runs[0].van) == 0:
		check(false, "a buyer waits")
		return false
	var van: Cars.Row = play.cars.rows[int(runs.runs[0].van)]
	play.cars.put(r, van.at + Basis(van.q) * Vector3(0, 0.2, 14.0), van.q)
	for i in 2:
		me.put(r.xf() * (Loads.behind(r.model) + Vector3(0, 0.1, 0.25)))
		await _until(func() -> bool: return play.players._stands(me) and r.car != null, 15.0)
		await _wait(0.5)
		await _face(r.at)
		await _until(func() -> bool: return loads.near(me) == r.id, 8.0)      # the car has to stand still first
		if loads.near(me) != r.id:
			note("the trunk: %.2f m/s, mode %d, holds %d, %s aboard, %.2f m" % [r.vel.length(), me.mode, me.holds, loads.manifest.get(r.id), me.at().distance_to(r.xf() * Loads.behind(r.model))])
		await _press(Cmd.B.USE)
		me.put(van.xf() * (Loads.behind(van.model) + Vector3(0, 0.1, 0.25)))
		await _wait(0.5)
		await _face(van.at)
		await _press(Cmd.B.USE)
	return await _till("side", 5.0)


func _over(how: String) -> void:
	match how:
		"no":
			me.put(play.home.room.spot([3.4, 0.1, 4.0]))
			await _until(func() -> bool: return play.players._stands(me) and story.folk.all.has(Cast.id_of(int(story.groups[0].rec.id), Intro.role("wren"))), 15.0)
			await _wait(1.0)
			var wren := Cast.id_of(int(story.groups[0].rec.id), Intro.role("wren"))
			check(story.options(wren).size() == 1, "Wren takes no for an answer")
			for n in 30:
				if _at() != "side":
					break
				story.ask(wren, 0)
				await _wait(0.3)
		"rob":
			loads.bags.pocketed.emit(1, 120, "store")
		"run":
			runs.settled.emit([1])
	await _until(func() -> bool: return story.me.is_empty(), 5.0)
	check(story.me.is_empty() and story.groups.is_empty(), "and the city is ours")
	check(story.messages.size() == 3, "three messages on the phone (%d)" % story.messages.size())
	check(story._finished().has(Wallet.key_of(1)), "it won't start again")
	await _wait(0.3)
	check(story.folk.all.is_empty(), "everybody went their way")


## Once at length, in the full traffic.
func _whole() -> void:
	full = true
	_t0 = Clock.tick_count
	await _new()
	if not await _ashore():
		return
	var s := (Clock.tick_count - _t0) * Clock.DT
	check(s < 360.0, "driving after %.0f s" % s)
	if not await _escape() or not await _to_room() or not await _bag() or not await _short():
		return
	check((Clock.tick_count - _t0) * Clock.DT < 1800.0, "and the first run is done")
	await _over("no")
	var all := 0
	for st: Dictionary in Intro.table.steps:
		all += (st.lines as Array).size()
	check(said.size() >= all - 6, "we heard %d of %d lines" % [said.size(), all])
	full = false


func _shot() -> void:
	full = false
	await _new()
	if not await _ashore():
		return
	var r := _ikes()
	r.car.linear_velocity = Vector3.ZERO
	play.combat._land(0, Players.id_of(1), 0, me.at() + Vector3.UP, 500.0, true, false)
	await _until(func() -> bool: return play.combat.is_down(Players.id_of(1)), 2.0)
	await _until(func() -> bool: return play.hud.busted.on(), 1.0)
	check(play.hud.busted.on(), "LIGHTS OUT")
	check(play.combat.is_down(Players.id_of(1)), "shot at the wheel")
	if not await _till("wheel", 20.0):
		return
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND and play.players._stands(me), 10.0)
	check(me.at().distance_to(Vector3(-221.5, 3.8, 121)) < 4.0, "back beside the car, not at the start (%s)" % me.at().round())
	await _until(func() -> bool: return _ikes() != null and _ikes().car != null, 5.0)
	check(_ikes() != null and _ikes().id != r.id, "and it is as new")
	await _sit(_ikes())
	if await _till("repo", 3.0) and await _escape() and await _to_room():
		_jump("side")
		await _over("rob")


func _caught() -> void:
	await _new()
	if not await _ashore():
		return
	me.velocity = Vector3.ZERO
	var t0 := Clock.tick_count
	await _until(func() -> bool: return told.count("wheel") == 2, 60.0)
	check(told.count("wheel") == 2 and again.size() == 1, "standing still, the truck takes the car after %.0f s (%s)" % [(Clock.tick_count - t0) * Clock.DT, again])
	await _wait(1.0)
	check(me.mode == Body.Mode.GROUND and me.at().distance_to(Vector3(-221.5, 3.8, 121)) < 4.0, "and we stand on the promenade again (%s)" % me.at().round())
	await _until(func() -> bool: return _ikes() != null and _ikes().car != null, 5.0)
	await _sit(_ikes())
	if await _till("repo", 3.0):
		check(await _escape(), "the second time works")


func _arrested() -> void:
	await _new()
	_jump("stash")
	await _wait(0.5)
	me.put(Vector3(-226, 3.9, -118))
	await _until(func() -> bool: return play.players._stands(me), 15.0)
	await _wait(1.0)
	var l: Loads.Load = loads.all.get(int(story.groups[0].rec.bag))
	if l == null:
		check(false, "there is a bag")
		return
	await _walk(loads.place(l) + Vector3(0, 0, 0.9), 0.25)
	await _face(loads.place(l))
	await _press(Cmd.B.USE)
	var had := l.id
	check(me.slung == l.n + 1 or loads.held(1) == l, "we have it (%s, %s)" % [me.at().round(), loads.place(l).round()])
	police._arrest(Players.id_of(1), me, police.forces[0])
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND and me.at().distance_to(play.home.room.at) < 12.0, 20.0)
	check(me.at().distance_to(play.home.room.at) < 12.0, "out of the station and back at the room")
	check(_at() == "stash" and not loads.all.has(had), "they kept the bag (%s, %s)" % [_at(), loads.all.has(had)])
	await _wait(0.5)
	check(await _bag(), "but there is another one where it was")
	runs.settled.emit([1])
	await _till("side", 3.0)
	await _over("run")


func _closed() -> void:
	await _new()
	_jump("stash")
	await _wait(0.5)
	Game.to_menu()
	await _until(func() -> bool: return _scene() != "Play" and _scene() != "", 8.0)
	await _open(false)
	await _wait(0.5)
	check(_at() == "stash", "the next day we are where we left off (%s)" % _at())
	check(me.at().distance_to(play.home.room.at) < 12.0, "in front of the room")
	check(await _bag(), "and it goes on from there")
	runs._state["skipper"] = Clock.game_s + 20.0 * 3600.0
	await _wait(0.5)
	check(float(runs._state.skipper) < Clock.game_s + 600.0, "a dead skipper doesn't end the story")
	runs._state["skipper"] = 0.0
	runs.settled.emit([1])
	await _till("side", 3.0)
	await _over("run")


func _jump(id: String) -> void:
	story._to(story.groups[0], id)


func _skip() -> void:
	await _new()
	var id: int = story.folk.all.keys()[0] if not story.folk.all.is_empty() else 0
	await _until(func() -> bool: return story.folk.all.has(id) and story.folk.all[id].body != null, 3.0)
	if story.folk.all.has(id):
		play.combat._land(0, id, 0, me.at(), 500.0, true, false)
		await _until(func() -> bool: return play.combat.is_down(id), 2.0)
		var fell: bool = play.combat.is_down(id)
		await _until(func() -> bool: return not play.combat.is_down(id), 14.0)
		check(fell and not play.combat.is_down(id), "nobody can shoot the story dead")
	story.skip()
	await _until(func() -> bool: return story.me.is_empty(), 3.0)
	check(story.me.is_empty() and play.home.room.holds(me.at() + Vector3.UP * 0.5), "skipped, straight to the room")
	check(story.messages.size() == 3, "with the messages")


# ------------------------------------------------------------------------------------------------------------ hints, menu
func _hints() -> void:
	var h := Hints.new()
	add_child(h)
	h._keeps = false
	h.counts.clear()
	h.known.clear()
	var order: Array = []
	h.shown.connect(func(w: String) -> void: order.append(w))
	for turn in 5:
		for what: String in Hints.hints:
			for n in 200:
				h.watch(0.1, {what: true})
			for n in 20:
				h.watch(0.1, {})
	var bad: Array = []
	for what: String in Hints.hints:
		var n := int(h.counts.get(what, 0))
		if n < 1 or n > 3 or n > int(Hints.hints[what].most) or not Hints.pages.has(String(Hints.hints[what].page)):
			bad.append([what, n])
	check(Hints.hints.size() >= 18 and bad.is_empty(), "%d hints, each shown at least once and at most three times (%s)" % [Hints.hints.size(), bad])
	check(h.met().size() == Hints.pages.size(), "every page belongs to one of them (%d)" % Hints.pages.size())
	h.counts.clear()
	order.clear()
	for n in 600:
		h.watch(0.1, {})
	check(order.is_empty(), "a minute of nothing: no hint")
	h.watch(0.1, {"walk": true, "gun": true, "map": true})
	var first := h.now
	for n in 30:
		h.watch(0.1, {"walk": true, "gun": true, "map": true})
	check(first == "walk" and h.now == "walk" and order.size() == 1, "one at a time")
	var empty: Array = []
	for what: String in Hints.hints:
		for b: Array in Hints.buttons(what):
			if Prompts.cap(String(b[0]), false) == "" or String(b[1]) == "" or String(b[1]).split(" ").size() > 4:
				empty.append([what, b])
		if Hints.spell(String(Hints.hints[what].text)).contains("[]"):
			empty.append([what, "text"])
	check(empty.is_empty(), "every button in them has a name and a word or two (%s)" % str(empty))
	h.queue_free()


func _pause() -> void:
	await _new()
	var p: Pause = play.hud.pause
	p.open()
	await _wait(0.2)
	check(play.Controls.away and p.rows().size() == 7, "Esc opens a menu, with a way to skip the beginning")
	var at := me.at()
	play.players.read_input = play.controls.command
	Input.action_press(&"p_forward")
	await _wait(0.5)
	check(me.at().distance_to(at) < 0.1, "nobody walks off meanwhile")
	p.shut()
	await _wait(0.5)
	Input.action_release(&"p_forward")
	check(me.at().distance_to(at) > 0.4, "until it is shut")
	play.players.read_input = func() -> Cmd: return cmd
	play.hud.hints.counts = {"walk": 1, "wanted": 1}
	p.open()
	p._go("how")
	check(p.rows().size() == 3, "a page for what we have met, and no others")
	p.choose()
	check(p.page == "foot" and p._text().size() >= 3, "it opens")
	p.back()
	p.back()
	p.back()
	check(not p.visible, "and out again")


# ---------------------------------------------------------------------------------------------------------------- a friend
func _pal() -> void:
	await _new()
	_jump("ike")
	await _step_to(Vector3(-221.5, 3.74, 120.6))
	check(Game.host() == OK, "the world is open")
	await _wait(0.3)
	check(_at() in ["ike", "wheel"], "the story knows us still (%s)" % _at())
	_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/first_hour_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2) and Net.is_ready(2), 45.0)
	if not play.players.bodies.has(2):
		OS.kill(_pid)
		check(false, "a friend joins")
		return
	check(story.mates(story.groups[0]).size() == 2, "a friend joins, and is in it with us")
	if _at() == "ike":
		await _listen("wheel")
	await _until(func() -> bool: return _ikes() != null and _ikes().car != null, 5.0)
	await _sit(_ikes())
	await _till("repo", 3.0)
	await _until(func() -> bool: return FileAccess.file_exists(PAL), 30.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAL))
	OS.kill(_pid)
	note("friend: %s" % JSON.stringify(x))
	check(x is Dictionary and (x.steps as Array).has("repo") and int(x.lines) > 0 and bool(x.mate), "same steps, same lines, and they see Ike in the car")


func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	story = play.story
	var x := {"steps": [], "lines": 0, "mate": false}
	story.told.connect(func() -> void: x.steps.append(String(story.me.get("step", ""))))
	story.line.connect(func(_i: int, _w: String, _t: String, _s: float) -> void: x.lines = int(x.lines) + 1)
	x.steps.append(String(story.me.get("step", "")))
	await _until(func() -> bool: return x.steps.has("repo") and _ikes() != null and _ikes().mate and int(x.lines) > 0, 60.0)
	x.mate = _ikes() != null and _ikes().mate
	var f := FileAccess.open(PAL + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	DirAccess.rename_absolute(PAL + ".tmp", PAL)
	await get_tree().create_timer(20.0).timeout
	get_tree().quit()
