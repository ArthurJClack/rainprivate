extends "res://tools/tests/test_base.gd"
## Several agencies that don't share notes (src/police/agencies.gd): whose ground is whose, what a neighbor hears when a
## chase goes over the line and how long that takes, who turns back, what the crime center puts together. Then in play: a
## deputy who only has it from the radio, the cells of the county, and who still knows us afterwards.

const Baker := preload("res://src/bake/baker.gd")
const Save := preload("res://src/core/save.gd")
const Agencies := preload("res://src/police/agencies.gd")
const Book := preload("res://src/police/book.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Police := preload("res://src/police/police.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Minds := preload("res://src/pop/minds.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const CITY := Vector3(50, 13, 0)
const BRIDGE := Vector3(2600, 5, 8)
const VALLEY := Vector3(3782, 7.6, 330)
const CAR := {"model": "plover", "color": 2}

var play: Node
var police: Police
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	if not Baker.up_to_date("halloway"):
		check(Baker.new().run("halloway") == OK, "the city bakes")
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path("halloway"), i))
	Game.to_play("halloway")
	Clock.game_s = 8.0 * Days.DAY + 12.4 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	await _wait(1.0)
	play = get_tree().current_scene
	police = play.police
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	_turf()
	_line()
	_center()
	_shifts()
	_old_save()
	Clock.tick.disconnect(play.tempers._tick)      # nobody who is bumped into knocks us out while we wait
	await _deputy()
	Game.to_menu()
	await get_tree().process_frame
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path("halloway"), i))
	done("AGENCIES")


## A set of its own, that nobody in the street hears about.
func _some() -> Agencies:
	var a := Agencies.new()
	a.setup(JSON.parse_string(FileAccess.get_file_as_string(Agencies.TABLE)), "halloway", {}, play.town.graph)
	return a


func _named(a: Agencies, key: String) -> Agencies.Force:
	return a.forces.filter(func(f: Agencies.Force) -> bool: return f.key == key)[0]


func _crime(what: String, at: Vector3, desc: Dictionary, car: Dictionary = {}, plates: Array = []) -> Dictionary:
	return {"what": what, "x": at.x, "y": at.y, "z": at.z, "desc": desc, "car": car, "plates": plates}


func _turf() -> void:
	var a := _some()
	check(a.forces.size() == 4 and a.forces[0].key == "phpb" and a.forces[3].afloat(), "city police, sheriff, State Patrol, Coastal Patrol")
	check(a.whose(CITY).key == "phpb", "downtown is the city's (%s)" % a.whose(CITY).key)
	check(a.whose(BRIDGE).key == "csp", "Route 22 is the state's (%s)" % a.whose(BRIDGE).key)
	check(a.whose(VALLEY).key == "hcso", "Greenvale is the county's (%s)" % a.whose(VALLEY).key)
	check(a.whose(Vector3(60, 3.8, 1700)).key == "phpb", "the port is looked after by the city (%s)" % a.whose(Vector3(60, 3.8, 1700)).key)
	for f in police.forces:
		if f.afloat():
			continue
		check(f.door != Vector3.INF and not f.home.is_empty(), "%s has a station (%s)" % [f.row.short, f.door.round()])
		if f.door != Vector3.INF:
			check(f.key == "csp" or police.agencies.whose(f.door) == f, "on its own ground")
	for f in police.forces:
		var mine := police.units.filter(func(u: Police.Unit) -> bool: return u.force == f)
		var out := mine.filter(func(u: Police.Unit) -> bool: return u.row != null)
		var stray := out.filter(func(u: Police.Unit) -> bool: return u.row.color != int(f.row.color))
		check(out.size() >= mine.size() - 1 and mine.size() >= (4 if not f.afloat() else 2) and stray.is_empty(), "%s: %d of %d cars are out, in its own colors" % [f.row.short, out.size(), mine.size()])


## A chase from downtown over the floating bridge to the valley.
func _line() -> void:
	var a := _some()
	var city := _named(a, "phpb")
	var state := _named(a, "csp")
	var county := _named(a, "hcso")
	var says: Dictionary = Outfit.of(Outfit.number_of(Players.id_of(1))).says.duplicate()
	var c := city.book.report(_crime("robbery", CITY, says, CAR, ["KRD 417"]), 0.0)
	c.here = 1.0
	var t := 1.0
	var over := -1.0
	var heard := -1.0
	var left := -1.0
	var second := -1.0
	var valley := -1.0
	var x := 1500.0
	while t < 200.0 and second < 0.0:
		t += 0.25
		x += 40.0 * 0.25
		var at := Vector3(x, 5, 8) if x < 3560.0 else VALLEY
		if over < 0.0 and a.whose(at) == state:
			over = t
		if valley < 0.0 and at == VALLEY:
			valley = t
		for f: Agencies.Force in a.forces:
			for o: Book.Case in f.book.cases:
				if f != county:
					f.book.sighted(o, 5, at, Vector3(40, 0, 0), t)
		a.step(t, 0.0)
		if heard < 0.0 and not state.book.cases.is_empty():
			heard = t
		if left < 0.0 and city.book.cases.is_empty():
			left = t
		if not county.book.cases.is_empty():
			second = t
	check(heard > over + 6.0 and heard < over + 20.0, "the State Patrol hears of it %.0f s after the line" % (heard - over))
	var s: Book.Case = state.book.cases[0] if not state.book.cases.is_empty() else null
	check(s != null and not s.desc.has("face") and not s.desc.has("pants") and s.desc.get("top") == says.top and s.car == CAR and s.plates == ["KRD 417"] and s.from == "PHPB",
		"what went over the radio, no more: %s" % [s.desc if s != null else {}])
	check(left > over and c.why == "left" and int(city.book.files[0].warrant) == 2, "the city turns back %.0f s after the line, and keeps the file" % (left - over))
	check(second > valley and second < valley + 13.0, "%.0f s after the bridge the county knows (%s)" % [second - valley, county.book.cases[0].desc if second > 0.0 else {}])
	check(state.book.cases.has(s), "the State Patrol stays on it wherever they go")
	if second > 0.0:
		check(not county.book.cases[0].desc.has("face"), "and a face is still only the city's to know")
	# Another jacket and another car: to the county that is somebody else.
	var other := says.duplicate()
	other.top = "paisley"
	other.erase("face")
	check(county.book.heat(9, other, {}) == 0 and city.book.on_file(says, {}).size() > 0, "a new jacket and no car, and the county looks past us; the city wouldn't")


func _center() -> void:
	var says: Dictionary = Outfit.of(Outfit.number_of(Players.id_of(1))).says.duplicate()
	var a := _some()
	var city := _named(a, "phpb")
	var county := _named(a, "hcso")
	var c := city.book.report(_crime("killing", CITY, says, CAR), 0.0)
	c.level = 4
	var there := says.duplicate()
	there.erase("face")
	var o := county.book.report(_crime("killing", VALLEY, there, CAR), 0.0)
	a.step(1.0, 0.0)
	a.step(60.0, 0.0)
	check(not o.desc.has("face"), "one of them at heat 4 isn't enough")
	o.level = 4
	a.step(61.0, 0.0)
	a.step(90.0, 0.0)
	check(not o.desc.has("face"), "two are, but it takes a while")
	a.step(61.0 + Agencies.PUT_TOGETHER + 1.0, 0.0)
	check(o.desc.get("face") == says.face, "then the crime center has put the files together: the county knows the face")
	check(_named(a, "csp").book.on_file(says, {}).size() > 0, "and the State Patrol has it on file")
	# Two different people stay two.
	var b := _some()
	var x := _named(b, "phpb").book.report(_crime("killing", CITY, says), 0.0)
	var y := _named(b, "hcso").book.report(_crime("killing", VALLEY, Outfit.of(77).says), 0.0)
	x.level = 4
	y.level = 4
	b.step(1.0, 0.0)
	b.step(100.0, 0.0)
	check(y.desc.face != says.face and x.center == INF, "two strangers aren't taken for one")
	# An officer hurt: everyone hears.
	var d := _some()
	_named(d, "phpb").book.report(_crime("officer", CITY, says), 0.0)
	d.step(1.0, 0.0)
	d.step(50.0, 0.0)
	check(int(_named(d, "hcso").book.on_file(says, {}).get("warrant", 0)) == 4, "an officer hurt in the city is a warrant in the county")


func _shifts() -> void:
	var f := police.forces[0]
	check(f.on_duty(12, 12.0) == 12 and f.on_duty(12, 3.0) < 9 and f.on_duty(12, 3.0) > 4, "fewer cars at night (%d)" % f.on_duty(12, 3.0))
	var row := f.row
	var x := Agencies.Force.new()
	x.row = row
	for i in int(row.budget) + 1:
		x.lost.append(100.0)
	check(x.wait(200.0) > float(row.crew_back) * 2.0 and x.wait(200.0 + 86400.0) == float(row.crew_back), "when the budget is gone new cars take longer, until the next day")


func _old_save() -> void:
	var save := {"files": [{"what": "killing", "level": 3, "desc": {"face": 5.0, "top": "olive"}, "car": CAR, "x": 1.0, "y": 0.0, "z": 2.0, "at": 50.0}]}
	var a := Agencies.new()
	a.setup(JSON.parse_string(FileAccess.get_file_as_string(Agencies.TABLE)), "halloway", save, play.town.graph)
	check(a.forces[0].book.files.size() == 1 and int(a.forces[0].book.on_file({"face": 5}, {}).get("warrant", 0)) == 3 and a.forces[1].book.files.is_empty(), "what an older save has is the city's")


# --------------------------------------------------------------------------------------------------------------- in play
func _deputy() -> void:
	police.amnesty()
	var id := Players.id_of(1)
	var says := Minds.worn(id)
	var county: Agencies.Force = _named(police.agencies, "hcso")
	me.put(VALLEY)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(1.0)
	Game.state.cash[Wallet.key_of(1)] = 500
	var c := police.book.report(_crime("robbery", CITY, says, {}), Police.now())
	police.book.sighted(c, id, me.at(), Vector3.ZERO, Police.now())
	c.out = me.at()
	police.agencies.hand_over(c, county, Police.now())
	c.told[county.n] = true
	police._end(c, true)
	await _until(func() -> bool: return not police.knows.is_empty(), 5.0)
	check(police.knows.size() == 1 and String(police.knows[0][0]) == "HCSO" and String(police.knows[0][3]).contains("PHPB"), "we are told who and why: %s" % [police.knows])
	var u: Police.Unit = null
	await _until(func() -> bool: return police.units.any(func(x: Police.Unit) -> bool: return x.state == Police.S.OUT and not x.sat), 150.0)
	for x: Police.Unit in police.units:
		if x.state == Police.S.OUT:
			u = x
	check(u != null and u.force == county, "a sheriff's car comes")
	await _until(func() -> bool: return bool(police.me.seen), 40.0)
	check(int(police.me.heat) == 2 and police.forces[0].book.cases.is_empty(), "they see us, heat %d, and it is the county's case alone" % int(police.me.heat))
	check(police.knows.is_empty() or String(police.knows[0][4]) != "", "and what would help: %s" % [police.knows[0][4] if not police.knows.is_empty() else ""])
	await _until(func() -> bool: return me.at().distance_to(county.door) < 5.0, 60.0)
	check(me.at().distance_to(county.door) < 5.0, "caught, and out of the sheriff's door (%.0f m)" % me.at().distance_to(county.door))
	check(Wallet.has(1) == 0, "their price, and the rest of what we had on us as evidence ($%d left)" % Wallet.has(1))
	check(int(county.book.file_of(says, {}).get("priors", 0)) == 1 and county.book.on_file(says, {}).is_empty(), "the county is done with us and remembers it")
	check(police.book.on_file(says, {}).is_empty() and police.book.file_of(says, {}).size() > 0, "and so is the city: a file, but no warrant any more")
	check(police.heat_of(1) == 0, "nobody is after us right now")


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, most: float) -> void:
	var t := 0.0
	while not what.call() and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()
