extends "res://tools/tests/tempers_test.gd"
## Talk, threats and guns in public in the real game (src/pop/social.gd, src/combat/intent.gd, src/items/gunrack.gd): four
## things to say to anyone, a fight talked down, who started it, shots that warn and wound, a rifle that gets called in,
## officers who want it put away, and a guest whose words count. `-- only <part ...>` runs just those.

const Social := preload("res://src/pop/social.gd")
const Intent := preload("res://src/combat/intent.gd")
const Police := preload("res://src/police/police.gd")
const Arms := preload("res://src/combat/arms.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Strays := preload("res://src/pop/strays.gd")
const Rack := preload("res://src/items/gunrack.gd")
const Targets := preload("res://src/combat/targets.gd")
const Cars := preload("res://src/vehicles/cars.gd")

var social: Social
var intent: Intent
var police: Police
var said: Array = []               # [id, way, how]
var broke: Array = []
var deeds: Array = []


func _go() -> void:
	_start()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.4 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	folk = play.residents
	minds = play.minds
	tempers = play.tempers
	tempers.spats = false
	social = play.social
	intent = play.intent
	police = play.police
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	minds.done.connect(func(what: String, _by: int, _at: Vector3, _c: int, _l: float) -> void: deeds.append(what))
	Events.crime_reported.connect(func(c: Dictionary) -> void: calls.append(c))
	social.answered.connect(func(id: int, _p: int, way: String, how: String) -> void: said.append([id, way, how]))
	intent.broke.connect(func(id: int, how: String) -> void: broke.append([id, how]))
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["words", _words], ["calm", _calms], ["fight", _bar_fight], ["first", _first], ["warn", _warns], ["limbs", _limbs], ["pin", _pins], ["carry", _carries], ["stop", _stopped], ["trunk", _trunk], ["guest", _guest_says]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			_new()
			await (p[1] as Callable).call()
	note("used %s; intent %s; social %.3f ms, intent %.3f ms" % [social.used, intent.used, Cost.avg(&"social"), Cost.avg(&"intent")])
	check(Cost.avg(&"social") + Cost.avg(&"intent") < 0.1, "it costs next to nothing")
	Game.to_menu()
	await get_tree().process_frame
	done("TALK")


func _new() -> void:
	_fresh()
	police.amnesty()
	for x: Dictionary in [social._soothed, social._asked, social._first, social._drew, social._rude, social._worry, social._free, social._checks, social._strikes, intent.nerves, social._last]:
		x.clear()
	for i in Arms.SLOTS:
		me.arms.carried[i] = {}
	me.arms.cur = 0
	said.clear()
	broke.clear()
	deeds.clear()
	calls.clear()
	cmd.aim_yaw = 0.0


## Says it and returns what came of it.
func _tells(l: Residents.Life, way: String) -> String:
	await _pause(1.0)
	said.clear()
	social.speak(l.one.id, Social.WAYS.find(way))
	await _pause(0.1)
	return String(said[-1][2]) if not said.is_empty() else "nothing"


func _gun(id: String) -> void:
	var at := int(me.arms.take(id)[0])
	cmd.slot = at
	await _until(func() -> bool: return me.arms.cur == at and me.arms.busy <= 0.0, 3.0)


func _aim(at: Vector3) -> void:
	for k in 6:
		var to := at - me.barrel()
		cmd.aim_yaw = atan2(-to.x, -to.z)
		cmd.aim_pitch = atan2(to.y, Vector2(to.x, to.z).length())
		cmd.yaw = cmd.aim_yaw
		cmd.pitch = cmd.aim_pitch
		await get_tree().physics_frame


func _shoot(at: Vector3) -> void:
	cmd.buttons = Cmd.B.AIM
	await _aim(at)
	await _until(func() -> bool: return me.arms.ads > 0.9 and me.arms.cool <= 0.0, 1.5)
	await _aim(at)
	cmd.hands = Cmd.H.FIRE
	await _pause(0.05)
	cmd.hands = 0
	await _pause(0.12)


func _words() -> void:
	var kinds := {
		"greet": [["a friendly one", {"social": 0.8, "calm": 0.6}, ["greets"]]],
		"taunt": [["somebody calm", {"social": 0.4, "calm": 0.9, "brave": 0.5}, ["ignores"]], ["somebody easygoing", {"social": 0.8, "calm": 0.8}, ["laughs"]], ["a hothead", {"calm": 0.15, "brave": 0.7}, ["bites"]], ["somebody shy", {"calm": 0.4, "brave": 0.3}, ["hurt", "walks"]]],
		"provoke": [["somebody calm", {"calm": 0.9, "brave": 0.5}, ["ignores"]], ["a hothead", {"calm": 0.15, "brave": 0.7}, ["takes"]], ["somebody timid", {"calm": 0.4, "brave": 0.2}, ["runs"]]],
		"calm": [["nobody's angry", {"calm": 0.5}, ["fine"]]],
	}
	for way: String in kinds:
		for k: Array in kinds[way]:
			_new()
			var l := _stage(30, AT + Vector3(0, 0, -6.0), PI, k[1])
			var how := await _tells(l, way)
			check(how in k[2], "%s to %s: %s, \"%s\"" % [way, k[0], how, _last(l.one.id)])
			check(_last(Players.id_of(1)) != "", "and we said it out loud")
	_new()
	var far := _stage(30, AT + Vector3(0, 0, -19.0), PI, {})
	check(await _tells(far, "greet") == "nothing", "nobody hears that from 19 m")


func _calms() -> void:
	# The same anger, two kinds of people.
	for who: Array in [["a calm one", 0.75, 3], ["a hothead", 0.1, 9]]:
		_new()
		var l := _stage(31, AT + Vector3(0, 0, -5.0), PI, {"calm": who[1], "brave": 0.5})
		tempers.provoke(l, Players.id_of(1), "taunt")
		(tempers.rows[l] as Tempers.Row).anger = 0.55
		var tries := 0
		var got: Array = []
		while tempers.rows.has(l) and tries < 9 and not got.has("settles"):
			got.append(await _tells(l, "calm"))
			tries += 1
			if tempers.rows.has(l):
				(tempers.rows[l] as Tempers.Row).next = 5.0
			await _pause(0.6)
		note("%s: %s" % [who[0], got])
		if float(who[1]) > 0.5:
			check(got[-1] == "settles" and tries <= int(who[2]), "a calm one takes it")
			check(minds.memory.opinion(l.one.slot, Minds.who(Players.id_of(1)), Clock.game_s) > 0.1, "and thinks better of us")
		else:
			check(got[0] == "worse", "a hothead gets worse at first")


## Two residents at it; we talk one of them down.
func _bar_fight() -> void:
	tempers.throwing = 0.0             # one of them on their back ends it before we do
	var a := _stage(32, AT + Vector3(-0.8, 0, -4.0), PI * 0.5, {"calm": 0.45, "brave": 0.75})
	var b := _stage(33, AT + Vector3(0.8, 0, -4.0), -PI * 0.5, {"calm": 0.5, "brave": 0.75})
	tempers._fight(a, b.one.id, Tempers.How.FISTS)
	tempers._fight(b, a.one.id, Tempers.How.FISTS)
	await _pause(0.6)
	check(tempers.fighting() == 2, "two people fight")
	var got: Array = []
	for n in 6:
		if tempers.fighting() == 0:
			break
		got.append(await _tells(a, "calm"))
		await _pause(0.7)
	check(got.has("settles") and tempers.fighting() == 0, "talked down %s" % [got])
	tempers.throwing = 1.0
	await _pause(1.5)
	check(a.mode != M.GONE and a.scared <= 0.0 and b.scared <= 0.0 and a.mode != M.BODY, "and they walk off, nobody runs (%s %s)" % [M.keys()[a.mode], M.keys()[b.mode]])
	# With a gun pointed at them it doesn't work.
	_new()
	a = _stage(32, AT + Vector3(0, 0, -5.0), PI, {"calm": 0.6, "brave": 0.95})
	tempers.provoke(a, Players.id_of(1), "taunt")
	await _gun("harbor_9")
	tempers.rows.erase(a)
	tempers.provoke(a, Players.id_of(1), "provoke")
	if tempers.rows.has(a):
		(tempers.rows[a] as Tempers.Row).next = 9.0
	cmd.buttons = Cmd.B.AIM
	await _aim(a.at + Vector3(2.5, 1.2, 0))
	check(await _tells(a, "calm") == "gun", "not with a gun in their face: \"%s\"" % _last(a.one.id))


## Who swung first, and who asked for it.
func _first() -> void:
	var id := Players.id_of(1)
	for how: Array in [["they hit first", true, false, "fight"], ["we begged for it", true, true, "brawl"], ["we hit first", false, false, "assault"]]:
		_new()
		var l := _stage(34, AT + Vector3(0, 0, -1.0), PI, {"calm": 0.2, "brave": 0.7})
		if how[2]:
			await _tells(l, "provoke")
		if how[1]:
			play.combat._land(l.one.id, id, Targets.Zone.CHEST, me.at() + Vector3.UP, 5.0, true, false)
		deeds.clear()
		play.combat._land(id, l.one.id, Targets.Zone.CHEST, l.at + Vector3.UP, 8.0, true, false)
		check(deeds.has(how[3]), "%s: %s" % [how[0], deeds])
	# Somebody pulls a gun on us, and loses.
	_new()
	var l := _stage(35, AT + Vector3(0, 0, -6.0), PI, {"calm": 0.1, "brave": 0.95})
	l.one.gun = "harbor_9"
	await _gun("harbor_9")
	tempers.rung.emit(l, "weapon", id)
	play.combat._land(l.one.id, id, Targets.Zone.CHEST, me.at() + Vector3.UP, 5.0, true, false)
	deeds.clear()
	play.combat._land(id, l.one.id, Targets.Zone.HEAD, l.at + Vector3.UP * 1.6, 200.0, true, false)
	check(deeds.has("self_defense") and not deeds.has("killing"), "self-defense: %s" % [deeds])
	check(Police.Book.level_of("self_defense") < Police.Book.level_of("killing") and Police.Book.level_of("wounding") < Police.Book.level_of("killing"), "the police weigh it differently")


func _warns() -> void:
	var l := _stage(36, AT + Vector3(0, 0, -5.0), PI, {"calm": 0.2, "brave": 0.93})
	await _gun("harbor_9")
	tempers._fight(l, Players.id_of(1), Tempers.How.FISTS)
	await _shoot(me.at() + Vector3(-4.0, 9.0, -6.0))
	check(broke.has([l.one.id, "warned"]), "one shot in the air ends it: %s" % [broke])
	await _pause(0.4)
	check(not tempers.rows.has(l) and play.combat.wounds.get(l.one.id) == null or play.combat.wounds[l.one.id].health > 99.0, "without a scratch")


func _limbs() -> void:
	for x: Array in [["leg", Targets.Zone.LEG_R], ["arm", Targets.Zone.ARM_R]]:
		_new()
		var l := _stage(37 + int(x[0] == "arm"), AT + Vector3(0, 0, -7.0), PI, {"calm": 0.2, "brave": 0.8})
		l.one.gun = "harbor_9"
		await _gun("harbor_9")
		tempers._fight(l, Players.id_of(1), Tempers.How.GUN)
		await _pause(0.8)
		var b: Body = play.strays.players.strays[l.one.id]
		check(b.arms.armed(), "they have a gun out")
		var guns: int = play.combat.drops.size()
		deeds.clear()
		play.combat._land(Players.id_of(1), l.one.id, x[1], b.at() + Vector3.UP * 0.5, 16.0, true, false)
		await _pause(0.3)
		check(play.combat.drops.size() == guns + 1 and not b.arms.armed(), "%s: the gun is on the ground" % x[0])
		check(deeds.has("wounding"), "it is a wounding: %s" % [deeds])
		if x[0] == "leg":
			check(b.mode == Body.Mode.DOWN and b.stun > 3.0 and b.stun < 12.0, "and so are they (%.1f s)" % b.stun)
			var s := b.stun
			await _until(func() -> bool: return b.mode != Body.Mode.DOWN, 13.0)
			check(b.mode != Body.Mode.DOWN and s > 0.0 and not play.combat.is_down(l.one.id), "but they get up again")


## Bullets that go by.
func _pins() -> void:
	for x: Array in [["somebody brave", 0.97, ["pinned", "routed"]], ["somebody with less", 0.62, ["gives_up", "routed"]]]:
		_new()
		var l := _stage(39 + int(float(x[1]) < 0.9), AT + Vector3(0, 0, -11.0), PI, {"calm": 0.2, "brave": x[1]})
		l.one.gun = "harbor_9"
		play.combat.softer[l.one.id] = 0.0
		await _gun("harbor_9")
		tempers._fight(l, Players.id_of(1), Tempers.How.GUN)
		play.combat.softer[l.one.id] = 0.0
		await _pause(0.5)
		var b: Body = play.strays.players.strays.get(l.one.id)
		var was: Dictionary = intent.used.duplicate()
		for n in 9:
			if b == null or not is_instance_valid(b) or not intent._in_it().has(l.one.id) or broke.size() > 0:
				break
			await _shoot(b.at() + Vector3(0.75, 1.45, 0))
		var now := (x[2] as Array).filter(func(k: String) -> bool: return int(intent.used.get(k, 0)) > int(was.get(k, 0)))
		check(not now.is_empty(), "%s: %s, %s" % [x[0], now, broke])
		if now.has("gives_up"):
			await _pause(0.3)
			var s: Array = folk.strays.list.filter(func(q: Strays.Stray) -> bool: return q.id == l.one.id)
			check(not s.is_empty() and s[0].body.gesture == Residents.HANDS and not s[0].body.arms.armed(), "hands up, nothing in them")
			check(await _tells(l, "calm") == "hands", "and do as they are told")


## A rifle on the back, in a street full of people.
func _carries() -> void:
	me.arms.take("timberline")
	var w := Outfit.dressed(3)
	Outfit.take_off(w, Outfit.OUTER)
	Clothes.sets[Players.id_of(1)] = w
	await _until(func() -> bool: return me.back != "", 2.0)
	check(me.back == "timberline" and Social.long_shown(me), "it shows")
	me.arms.take("foundry_15")
	await _pause(0.4)
	check(me.back == "timberline" and me.back_two == "foundry_15", "so does the second (%s, %s)" % [me.back, me.back_two])
	check(Players.guns_of(Players.looks(me)) == ["fists", "timberline", "foundry_15", me.hip], "and others are told %s" % [Players.guns_of(Players.looks(me))])
	me.arms.carried[Arms.Slot.LONG_B] = {}
	var n := 0
	for k in 14:
		var turn := TAU * k / 14.0
		var p := AT + Vector3(sin(turn) * 9.0, 0, cos(turn) * 9.0)
		_stage(50 + k, p, atan2(p.x - AT.x, p.z - AT.z), {"brave": 0.45 + 0.02 * k, "honest": 0.8, "calm": 0.6, "social": 0.7})
		n += 1
	check(social.limit_at(AT) < 6.0, "the waterfront puts up with %.1f" % social.limit_at(AT))
	await _until(func() -> bool: return not calls.is_empty(), 25.0)
	check(calls.any(func(c: Dictionary) -> bool: return c.what == "long_gun"), "a crowd of %d: called in (%s, worry %.1f)" % [n, social.used, social.worry_of(1)])
	check(police.cases().any(func(c: Police.Case) -> bool: return c.what == "long_gun" and c.level == 1), "and the police have a small case")
	# Somebody who walks and doesn't like it goes round.
	_new()
	me.arms.take("timberline")
	await _pause(0.3)
	var walks := folk.walks
	var l := folk.lives[70]
	_stage(70, walks.at[walks.nearest(AT + Vector3(12, 0, 0))], PI, {"brave": 0.3})
	l.plan[0].place = walks.nearest(AT + Vector3(-90, 0, 0))
	folk._set_out(l, null, true)
	var before := l.pts.duplicate()
	var went := folk.detour(l, l.at + l.pts[0].direction_to(l.pts[mini(2, l.pts.size() - 1)]) * 6.0)
	check(went and l.pts != before and l.pts[-1].distance_to(before[-1]) < 1.5 and l.scared <= 0.0, "they go round and still get there")
	# Under a long coat nobody knows.
	Outfit.put(w, "duster")
	Clothes.sets[Players.id_of(1)] = w
	await _pause(0.4)
	check(me.back == "", "a duster hides it")
	Clothes.sets.erase(Players.id_of(1))


## A patrol that sees it at heat 0: they pull over, walk up and have a word.
func _stopped() -> void:
	var id := Players.id_of(1)
	Clothes.sets[id] = Outfit.empty()
	var u: Police.Unit = null
	for x in police.units:
		if x.row == null:
			for n in 80:
				var p: Object = police._on_beat(x)
				if p != null and p.length > 60.0 and police._man(x, play.town.send_out("patrol", p, p.length * 0.4, 120.0)):
					break
		if x.row != null and x.row.trip != null and x.post.is_empty():
			u = x
			break
	if u == null:
		check(false, "a patrol is out")
		return
	# On the sidewalk it comes by next.
	var walks := folk.walks
	var ahead := u.row.at + u.row.vel.normalized() * 32.0
	me.put(walks.at[walks.nearest(ahead)] + Vector3.UP * 0.1)
	await _until(func() -> bool: return play.players._stands(me), 20.0)
	me.arms.take("timberline")
	await _until(func() -> bool: return police.heat_of(1) > 0, 40.0)
	check(police.heat_of(1) == 1 and police._case_for(id).what == "long_gun", "a rifle at heat 0 gets a word (heat %d)" % police.heat_of(1))
	await _until(func() -> bool: return police.heat_of(1) == 0, 45.0)
	check(int(social.used.get("checked", 0)) == 1 and not police._jail.has(id) and me.arms.has("timberline") > 0, "they walked up, said \"%s\", and left us the gun %s" % [lines.filter(func(x: Array) -> bool: return Police.Officer.is_one(x[0])).map(func(x: Array) -> String: return x[1]), social.used])
	# From here on with whoever is out of the car.
	var o: Police.Officer = null
	for x in police.units:
		for q in x.crew:
			if q.body != null:
				o = q
	if o == null:
		check(false, "an officer on foot")
		return
	var f: Police.Force = o.unit.force
	o.body.put(me.at() + Vector3(0, 0.1, 3.0))
	social._free.clear()
	var c: Police.Case = police._pick_out(f, id, me, 0.9, 5.0)
	check(c != null and c.what == "long_gun", "again")
	for k in 200:
		if f.book.case_of(id) != null:
			social.check(o, id, me, c, 1.0 / 30.0)
	check(me.arms.has("timberline") == 0 and f.book.case_of(id) == null, "the second time in a day they keep it")
	# Put away in time.
	social._free.clear()
	me.arms.take("timberline")
	me.back = "timberline"
	c = police._pick_out(f, id, me, 0.9, 5.0)
	me.arms.carried[Arms.Slot.LONG_A] = {}
	me.back = ""
	check(c != null and social.put_away(c, id, me, o) and f.book.case_of(id) == null, "out of sight: that was it")
	# Rude, and a calm word.
	var says := func(way: String) -> String:
		said.clear()
		social._last.clear()
		social._said(1, [o.id, Social.WAYS.find(way)])
		return String(said[-1][2]) if not said.is_empty() else "nothing"
	check([says.call("greet"), says.call("taunt"), says.call("taunt"), says.call("taunt")] == ["greets", "warns", "warns", "ticket"], "three rude ones are a ticket %s" % [said])
	c = f.book.case_of(id)
	check(c != null and c.what == "disorder" and c.level == 1, "for making a scene")
	check(says.call("calm") == "lets_go" and f.book.case_of(id) == null, "a calm word gets us off")
	says.call("provoke")
	check(says.call("provoke") == "ticket", "provoking gets there faster")
	check(says.call("calm") == "hands", "but not twice a day: %s" % [said])
	Clothes.sets.erase(id)


func _trunk() -> void:
	var r: Cars.Row = null
	for x: Cars.Row in play.cars.rows.values():
		if x.trip == null and not x.npc and not Cars.Models.bike(x.model) and x.vel.length() < 0.1 and not Cars.Models.row(x.model).shape.has("bed") and absf(x.at.y - 4.0) < 1.5:
			r = x
			break
	if r == null:
		check(false, "a car")
		return
	play.theft.make_own(1, r)
	var p: Vector3 = r.xf() * play.loads.behind(r.model)
	me.put(p + Vector3.UP * 0.1)
	await _until(func() -> bool: return play.players._stands(me), 10.0)
	me.put(p + Vector3.UP * 0.1)
	await _gun("breakwater")
	me.put(r.xf() * play.loads.behind(r.model) + Vector3.UP * 0.05)
	await _pause(0.3)
	var rack: Rack = play.rack
	check(rack.near(me) == r.id, "at the trunk of our own car")
	check(me.prompt() == "STOW BREAKWATER 12", "\"%s\"" % me.prompt())
	rack.use(me, r.id)
	check(Rack.of(r).size() == 1 and me.arms.has("breakwater") == 0, "in it goes")
	cmd.slot = 0
	await _pause(0.3)
	check(me.prompt() == "TAKE BREAKWATER 12", "\"%s\"" % me.prompt())
	rack.use(me, r.id)
	check(Rack.of(r).is_empty() and me.arms.has("breakwater") > 0, "and out again")
	play.theft._state.own.clear()


## A guest's words count the same.
func _guest_says() -> void:
	var l := _stage(41, AT + Vector3(0, 0, -5.0), PI, {"calm": 0.15, "brave": 0.7})
	check(Net.calls._handlers[&"social"][1], "guests may say things too")
	social._said(77, [l.one.id, 1])
	check(said.is_empty(), "but nobody hears one who isn't here")
	for bad: Variant in [null, [], [1], ["a", 1], [l.one.id, 9], [l.one.id, -1], {"a": 1}]:
		social._said(1, bad)
	check(said.is_empty(), "nonsense is ignored")
