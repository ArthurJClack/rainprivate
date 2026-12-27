extends "res://tools/tests/indoors_test.gd"
## Roof windows of attics (src/crime/skylights.gd): every attic of the city gets one that can be stood under, one climbs out and stands on
## the roof, walks up there and back in, the outside of a shut one has to be smashed and wakes the house, officers look out, and a
## friend sees the same. `-- only <part ...>`: all out in slopes looks guest.

const Skylights := preload("res://src/crime/skylights.gd")
const Loft := preload("res://src/interiors/loft.gd")

var skies: Skylights


func _title() -> String:
	return "ROOF"


func _parts() -> Array:
	super._parts()
	skies = play.skylights
	return [["all", _all_of_them], ["out", _out_and_in], ["smash", _smash], ["looks", _looks_out], ["chase", _up_after_us], ["neighbors", _neighbors], ["guest", _guest_sees]]


# ------------------------------------------------------------------------------------------------------------------- help
func _press(b: int, crouch: bool = false) -> void:
	await _until(func() -> bool: return play.players._stands(me), 8.0)
	cmd.stance = Body.Stance.CROUCH if crouch else Body.Stance.STAND
	await _wait(0.2)
	cmd.buttons = b
	await _wait(0.1)
	cmd.buttons = 0
	await _wait(0.1)


## A house of that shape with a window in its roof, the room there and its row known.
func _house_with(form: String, skip: int = 0) -> Rooms.Room:
	for r: Rooms.Room in play.interiors.all:
		if r.of.is_empty() or not r.of.has("loft") or r.of.loft.form != form or play.burglary._has_dog(r):
			continue
		if Skylights.of_room(r.of, Plan.make(r.of)).is_empty():
			continue
		if skip > 0:
			skip -= 1
			continue
		me.put(r.spot([float(r.of.door), 0.1, 1.5]))
		await _until(func() -> bool: return skies.rows.has(r), 8.0)
		return r if skies.rows.has(r) else null
	return null


# ------------------------------------------------------------------------------------------------------------------ parts
func _all_of_them() -> void:
	var rooms: Array = JSON.parse_string(FileAccess.get_file_as_string("res://baked/halloway/places.json")).rooms
	var n := 0
	var with := 0
	var forms := {}
	var bad: Array = []
	var slow := 0
	var k := 0
	for q: Dictionary in rooms:
		var of: Dictionary = q.get("of", {})
		if not of.has("loft") or of.loft.form == "full":
			continue
		k += 1
		if k % 3 != 0:                 # every third, or this takes minutes
			continue
		n += 1
		var row := Plan.make(of)
		var t := Time.get_ticks_usec()
		var x := Skylights.of_room(of, row)
		slow = maxi(slow, Time.get_ticks_usec() - t)
		if x.is_empty():
			if OS.get_cmdline_user_args().has("why") and n < 60:
				var l := Loft.new(of.loft, float(row.more[-1].at[2]))
				note("%s: %s w %s d %s ridge %.2f d155 %.2f d202 %.2f bend %.2f rooms %s" % [q.id, of.loft, of.w, of.deep, l.high(l._span()), l.inward(1.55), l.inward(2.02), float(of.loft.w) * 0.34, row.more[-1].rooms])
			forms["none " + String(of.loft.form)] = int(forms.get("none " + String(of.loft.form), 0)) + 1
			continue
		with += 1
		forms[of.loft.form] = int(forms.get(of.loft.form, 0)) + 1
		var f := Footing.make(row.solids, Vector3(float(of.door), 0.0, -0.75)) as Footing
		if f.nearest(x.in).distance_to(x.in) > 0.5:
			bad.append("%s: nobody gets under it, %.2f m" % [q.id, f.nearest(x.in).distance_to(x.in)])
	note("%s, %.1f ms at most" % [forms, slow / 1000.0])
	check(with > n * 0.8, "%d of %d attics have one" % [with, n])
	check(bad.is_empty(), "one gets under every one of them: %d %s" % [bad.size(), bad.slice(0, 4)])


func _out_and_in() -> void:
	for form: String in ["side", "barn"]:
		var r := await _house_with(form)
		if r == null:
			check(form != "side", "a house of the kind %s here" % form)
			continue
		var x: Dictionary = skies.rows[r]
		for i in 2:
			me.put(x.in)
			await _until(func() -> bool: return play.players._stands(me), 8.0)
			await _wait(0.3)
		check(me.prompt() == "CLIMB OUT" and r.holds(me.at()), "under it, %s: %s" % [form, me.prompt()])
		await _press(Cmd.B.USE)
		await _wait(1.6)
		check(x.open and me.mode == Body.Mode.GROUND and not r.holds(me.at()) and me.at().distance_to(x.out) < 0.7, "out on the roof: %.2f m from there, mode %d, inside %s" % [me.at().distance_to(x.out), me.mode, r.holds(me.at())])
		var here := me.at()
		await _wait(2.0)
		check(me.at().distance_to(here) < 0.1 and me.health > 99.0, "and one doesn't slide off: %.2f m" % me.at().distance_to(here))
		check(play.interiors.at(me.at()) == null, "the game knows that we are outside")
		# Along the ridge and back.
		var along := Basis(Vector3.UP, float(x.yaw)) * Vector3.RIGHT
		for way: float in [1.0, -1.0]:
			cmd.yaw = atan2(-along.x * way, -along.z * way)
			cmd.aim_yaw = cmd.yaw
			cmd.move = Vector2(0, 0.5)
			await _wait(1.0)
			cmd.move = Vector2.ZERO
			await _wait(0.3)
			if way > 0.0:
				check(me.at().distance_to(here) > 0.7 and absf(me.at().y - here.y) < 0.5, "one can walk along it: %.1f m, %.2f m lower" % [me.at().distance_to(here), here.y - me.at().y])
		me.put(x.out)
		await _wait(0.4)
		check(me.prompt() == "CLIMB IN", "beside it: %s" % me.prompt())
		await _press(Cmd.B.USE, true)
		await _wait(1.6)
		check(me.mode == Body.Mode.GROUND and r.holds(me.at()) and absf(me.at().y - x.in.y) < 0.3, "back in: %s, floor %.2f" % [me.at(), x.in.y])
		check(not x.open, "and in a crouch one shuts it")
		cmd.stance = Body.Stance.STAND


func _smash() -> void:
	var r := await _house_with("side", 1)
	var x: Dictionary = skies.rows[r]
	me.put(x.out)
	await _until(func() -> bool: return play.players._stands(me), 8.0)
	await _wait(0.4)
	var heard: float = play.burglary.state(r).heard
	check(me.prompt() == "SMASH THE WINDOW", "shut, from outside: %s" % me.prompt())
	await _press(Cmd.B.USE)
	await _wait(0.3)
	check(x.open and me.mode == Body.Mode.GROUND and play.burglary.state(r).heard > heard + 1.0, "it breaks, and one hears it: %.1f" % (play.burglary.state(r).heard - heard))
	await _press(Cmd.B.USE)
	await _wait(1.6)
	check(r.holds(me.at()), "then one gets in")


## One officer up there, us on the roof.
func _looks_out() -> void:
	var r := await _house_with("side")
	var x: Dictionary = skies.rows[r]
	skies._turn(r, "open")
	me.put(x.out)
	await _until(func() -> bool: return play.players._stands(me), 8.0)
	await _wait(0.4)
	var id := Players.id_of(1)
	var c := Police.Book.Case.new()
	c.suspects[id] = true
	var o := Police.Officer.new()
	var to: Vector3 = skies.next(o, c, r, x.in)
	check(to.distance_to(x.in) < 0.1 and o.sky == r, "it stands open: they look out")
	check(skies.next(o, c, r, x.in) == Vector3.INF, "once")
	c.force = 0
	check(skies.arrived(o, c, x.in) and c.last.distance_to(me.at()) < 1.0 and c.den == "", "and see us, out on the roof: %s" % c.last)
	me.put(r.spot([float(r.of.door), 0.1, 3.0]))
	await _wait(0.4)
	o.sky = r
	check(not skies.arrived(o, c, x.in), "nobody there: they don't")


## Seen going in, up to the attic and out: the first officer comes after us all the way, and gets down again when it is over.
func _up_after_us() -> void:
	var r := await _house_with("side")
	var x: Dictionary = skies.rows[r]
	skies._turn(r, "open")
	play.doors.picked(r.leaf)
	me.put(x.out)
	await _until(func() -> bool: return play.players._stands(me), 8.0)
	await _wait(0.4)
	var u := _patrol(r)
	check(u != null, "two officers in front of the house")
	if u == null:
		return
	var o: Object = u.crew[0]
	u.case.last = me.at()
	u.case.den = ""
	await _until(func() -> bool:
		if o.body == null:
			return true
		u.case.level = 1
		return skies.roof_at(o.body.at()) == r, 75.0)
	check(o.body != null and skies.roof_at(o.body.at()) == r, "the first one gets out onto the roof: %s, %s" % [r.spot_of(o.body.at()).snappedf(0.1) if o.body != null else "-", _trace(u, r)])
	if o.body == null or skies.roof_at(o.body.at()) != r:
		_dismiss(u)
		return
	check(o.body.health > 99.0 and not skies.roof_at(u.crew[1].body.at()) == r, "the other one stays below")
	var lip := r.spot([float(r.row.size[0]) * 0.5 - 0.15, r.spot_of(x.out).y + 0.3, r.spot_of(x.out).z])      # we at the very end of it
	me.put(lip)
	await _wait(3.0)
	check(o.body != null and skies.roof_at(o.body.at()) == r and o.body.at().distance_to(lip) < 2.5, "comes close, but not over the edge: %s, we %s" % [r.spot_of(o.body.at()).snappedf(0.1), r.spot_of(me.at()).snappedf(0.1)])
	me.put(r.spot([float(r.of.door), 0.1, 40.0]))
	for c: Object in play.police.cases():
		play.police._end(c, false)
	await _until(func() -> bool: return o.body == null or skies.roof_at(o.body.at()) == null, 25.0)
	check(o.body == null or r.holds(o.body.at()) or o.body.at().y < float(x.in.y) - 2.0 and o.body.health > 99.0, "back in through the window: %s" % (r.spot_of(o.body.at()).snappedf(0.1) if o.body != null else "gone"))
	_dismiss(u)


func _neighbors() -> void:
	var r := await _house_with("side")
	var x: Dictionary = skies.rows[r]
	var got: Array = []
	var hear := func(what: String, _by: int, _at: Vector3, _c: int, _l: float) -> void: got.append(what)
	play.minds.done.connect(hear)
	for hour: float in [13.0, 23.0]:
		_hour(hour)
		me.put(x.out)
		await _until(func() -> bool: return play.players._stands(me), 8.0)
		await _wait(8.5)
		if hour == 13.0:
			check(not got.has("on_roof"), "by day one could be the roofer")
	check(got.count("on_roof") == 1, "at night one isn't: %s" % [got])
	var wear := Outfit.empty()
	for w: Array in [["tee", "white"], ["hi_vis", "hi-vis orange"], ["work_pants", "tan"], ["hard_hat", "yellow"]]:
		Outfit.put(wear, w[0], w[1])
	var had: Array = play.clothes._of(1).wear
	play.clothes._of(1).wear = Array(wear)
	play.clothes._tell(1)
	got.clear()
	_hour(21.0)
	me.put(x.out)
	await _wait(9.0)
	check(not got.has("on_roof"), "in a vest and a hard hat nobody minds at nine in the evening")
	play.clothes._of(1).wear = had
	play.clothes._tell(1)
	play.minds.done.disconnect(hear)


# ------------------------------------------------------------------------------------------------------------------ guest
func _guest_sees() -> void:
	var r := await _house_with("side")
	var x: Dictionary = skies.rows[r]
	if x.open:
		skies._turn(r, "shut")
	check(Game.host() == OK, "the district can be hosted")
	DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/roof_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 40.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	b.put(x.in)
	me.put(r.spot([float(r.of.door), 0.1, -1.0]))
	await _until(func() -> bool: return b.at().y > float(x.over.y) - 0.6 and b.mode == Body.Mode.GROUND, 40.0)
	check(b.at().distance_to(x.out) < 1.0 and x.open, "the friend climbs out, here too: %.2f m" % b.at().distance_to(x.out))
	await _wait(4.0)                   # until they have looked round up there
	# And we get into something to hide in, in front of their eyes.
	var i := -1
	for n: int in play.hideouts._in.get(r, []):
		i = n
	if i >= 0:
		var h: Dictionary = play.hideouts.row(i)
		b.put((h.outs[0] as Vector3) + Vector3.UP * 0.05)
		me.put((h.outs[0] as Vector3) + Vector3.UP * 0.05)
		await _wait(1.0)
		note("the friend at %s, we at %s, under the window is %s" % [b.at(), me.at(), x.in])
		await _wait(2.0)
		note("and then %s, mode %d" % [b.at(), b.mode])
		await _press(Cmd.B.COVER)
		check(me.hidden(), "we hide in a %s" % h.what)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not got is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(got))
	check(got.word == "CLIMB OUT" and bool(got.out) and bool(got.open), "it stood on the roof beside an open window")
	if i >= 0:
		check(bool(got.saw) and bool(got.gone), "saw us, and then nobody")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	skies = play.skylights
	var got := {"word": "", "out": false, "open": false, "saw": false, "gone": false}
	await _until(func() -> bool: return me.prompt() == "CLIMB OUT", 40.0)
	got.word = me.prompt()
	for k in 5:
		cmd.buttons = Cmd.B.USE
		await _wait(0.15)
		cmd.buttons = 0
		await _wait(1.8)
		if skies.rows.keys().any(func(r: Rooms.Room) -> bool: return me.at().distance_to(skies.rows[r].out) < 1.0):
			got.out = true
			break
	await _wait(0.5)
	got.open = skies.rows.values().any(func(x: Dictionary) -> bool: return bool(x.open))
	var id := Players.id_of(1)
	await _until(func() -> bool: return Vector3(Game.people.position(id, Clock.tick_count)[0], 0.0, Game.people.position(id, Clock.tick_count)[2]).distance_to(me.at() * Vector3(1, 0, 1)) < 2.0, 15.0)
	await _until(func() -> bool: return play.people.shown.has(id), 6.0)
	got.saw = play.people.shown.has(id)
	got.where = "%s, we %s" % [Game.people.position(id, Clock.tick_count), me.at()]
	await _until(func() -> bool: return not play.people.shown.has(id) or not (play.people.shown[id] as Node3D).visible, 12.0)
	got.gone = not play.people.shown.has(id) or not (play.people.shown[id] as Node3D).visible
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(got))
	f.close()
	await _wait(20.0)
	get_tree().quit()
