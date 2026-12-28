extends "res://tools/tests/tempers_test.gd"
## What comes after (src/pop/lifecycle.gd): hospitals, jail, the dead and their friends, newcomers, visitors, a police force
## that is short of people. After -- only: just those parts.

const Lifecycle := preload("res://src/pop/lifecycle.gd")
const Folk := Residents.Folk
const Persist := preload("res://src/core/persist.gd")
const GUEST := "user://tests/lifecycle_guest.json"
const H := Days.H
const DAY := Days.DAY

var life: Lifecycle
var news: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	_start()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = 8.0 * DAY + 12.4 * H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	await _pause(1.0)
	play = get_tree().current_scene
	folk = play.residents
	minds = play.minds
	tempers = play.tempers
	tempers.spats = false
	life = play.lifecycle
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Events.passed_away.connect(func(x: Dictionary) -> void: news.append(x))
	me.put(AT)
	for n: int in play.left.things.keys():
		if play.left.things[n].k == "memorial":
			play.left.drop(n)
	await _until(func() -> bool: return play.players._stands(me), 20.0)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["folk", _folk], ["far", _far], ["ride", _ride], ["jail", _jail], ["grief", _grief], ["refill", _refill], ["visit", _visit], ["cops", _cops], ["guest", _hosts]]:
		if parts.is_empty() or parts.has(p[0]):
			_fresh()
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	note("%s; %.3f ms, %.3f at most" % [life.count, Cost.avg(&"lifecycle"), Cost.peak(&"lifecycle")])
	check(Cost.avg(&"lifecycle") < 0.1, "it costs next to nothing")
	Game.to_menu()
	await get_tree().process_frame
	done("LIFECYCLE")


## Lets everybody have their turn: whoever is due comes, whoever has a step to go takes it.
func _turn() -> void:
	for l in folk.lives:
		folk._check(l)
		if l.mode == M.WALK and l.due == 0:
			folk._advance(l, 3000.0)


func _kill(l: Residents.Life, by: int = 0) -> void:
	life._by[l.one.id] = by
	if l.mode == M.BODY:
		folk.strays.send_off(l.one.id)
	folk._gone_for_good(l)
	folk._off_the_street(l)


## Somebody who is up and about but nowhere near.
func _stranger(skip: Array = [], use: String = "") -> Residents.Life:
	for l in folk.lives:
		if l.one.slot < folk.folk.locals and l.mode != M.GONE and l.mode != M.BODY and l.tier == Residents.Tier.ABSTRACT and not skip.has(l) and folk._away(l.at) > 160.0 \
				and (use == "" or l.one.work >= 0 and String(folk.walks.doors[l.one.work].use) == use):
			return l
	return null


# ------------------------------------------------------------------------------------------------------------- who is who
func _folk() -> void:
	var turns := {5: 1, 9: 3, 40: 2}
	var a := Folk.new(folk.walks, 77, turns)
	var b := Folk.new(folk.walks, 77, turns)
	var same := 0
	for i in a.all.size():
		same += int(a.all[i].name == b.all[i].name and a.all[i].home == b.all[i].home and a.all[i].id == b.all[i].id and a.all[i].kin == b.all[i].kin and str(a.all[i].traits) == str(b.all[i].traits))
	check(same == a.all.size() and a.all.size() > a.locals, "newcomers and visitors are the same on every machine (%d, %d of them visitors)" % [same, a.all.size() - a.locals])
	var ids := {}
	for o in a.all:
		ids[o.id] = true
	check(ids.size() == a.all.size() and a.all.size() < Folk.TURN, "nobody is somebody else")
	var kin := 0
	var named := 0
	for slot in 120:
		var o := a._make(slot, 1)
		kin += int(o.kin)
		named += int(o.kin and o.name.get_slice(" ", 1) == a._make(slot, 0).name.get_slice(" ", 1))
	check(kin > 15 and kin < 50 and named == kin, "some of those who take over are family (%d of 120)" % kin)
	check(a.replace(7).work == b.all[7].work and a.all[7].id != b.all[7].id, "the job stays, the person doesn't")


# --------------------------------------------------------------------------------------------------------------- the hospital
func _far() -> void:
	var l := _stranger()
	var id := l.one.id
	minds.memory.add(l.one.slot, {"what": "assault", "who": "somebody", "desc": {"face": 3}, "car": {}, "by_ear": false, "x": l.at.x, "z": l.at.z, "at": Clock.game_s, "sure": 1.0})
	life._hurt[id] = {"least": 40.0, "zones": {"leg_r": 30.0, "chest": 12.0}}
	life._calmed(l)
	check(l.mode == M.GONE and l.away == "hospital" and l.back - Clock.game_s > 1.0 * DAY and l.back - Clock.game_s < 3.0 * DAY, "badly hurt where nobody sees it: in the hospital for %.1f days" % ((l.back - Clock.game_s) / DAY))
	check(not Game.people.has(id) and not life.hiring.has(l.one.work), "their job waits for them")
	var t := Clock.game_s
	Clock.game_s = l.back - 100.0
	folk._check(l)
	check(l.mode == M.GONE, "not before they are well")
	Clock.game_s = l.back + 100.0
	folk._check(l)
	await get_tree().process_frame
	check(l.mode != M.GONE and l.one.id == id and l.one.turn == 0, "then the same person is back")
	check(int(life.marks.get(id, 0)) == Lifecycle.Mark.LIMP_R and l.fit < 0.8, "with a limp on the leg that was hit")
	check(minds.memory.of(l.one.slot).any(func(r: Dictionary) -> bool: return r.what == "assault") and String(minds.memory.own(l.one.slot, Clock.game_s).get("what", "")) == "hospital", "and all their memories")
	var said := ""
	for n in 30:
		var s := minds.talk.small_talk(l.one, -1, {}, Clock.game_s, minds.memory.own(l.one.slot, Clock.game_s))
		if s in minds.talk._table.own_hospital:
			said = s
	check(said != "", "they talk about it: %s" % said)
	Clock.game_s += 4.6 * DAY
	life._heal()
	await get_tree().process_frame
	check(not life.marks.has(id) and is_equal_approx(l.fit, 1.0), "some days later it has healed")
	Clock.game_s = t


## An ambulance comes for somebody in the street.
func _ride() -> void:
	play.town.set_busy(0.3)
	var l := _stage(30, AT + Vector3(2.0, 0, -5.0), PI, {"brave": 0.2, "calm": 0.8})
	var id := l.one.id
	play.combat._land(Players.id_of(1), id, 0, l.at + Vector3.UP * 1.2, 30.0, true, false)
	play.combat._land(Players.id_of(1), id, 5, l.at + Vector3.UP * 0.5, 14.0, true, false)
	check(l.mode == M.BODY, "somebody is shot")
	# Over it, right here: what strays.gd says once they have run far enough.
	await _pause(0.5)
	(play.players.strays[id] as Body).put(AT + Vector3(3.0, 0, -6.0))
	folk.strays.send_off(id)
	check(life.patients.has(l) and l.gesture == Residents.HURT and l.held > 0.0, "they go down on one knee")
	await _pause(1.5)
	check(life.patients.has(l) and l.gesture == Residents.HURT and int(Game.people.extra(id)[3]) >> 4 == Body.Stance.CROUCH, "and stay there")
	lines.clear()
	minds.said_to.emit(1, l, "greet")
	await _pause(0.2)
	check(_last(id) in minds.talk._table.hurt, "asking for help (%s)" % _last(id))
	var job: RefCounted = life.patients[l].job
	await _until(func() -> bool: return life.patients.has(l) and life.patients[l].job != null and life.patients[l].job.state >= 1, 40.0)
	job = life.patients[l].job if life.patients.has(l) else null
	check(job != null and job.truck != null and job.truck.model == "lifeline" and job.truck.windows & 96 == 96, "an ambulance is on its way, siren on")
	var ran := [false]                 # nothing red holds it up
	await _until(func() -> bool:
		play.police._clean(Players.id_of(1))      # we did shoot somebody: a cell is far from here
		if job != null and job.truck != null and job.truck.trip != null:
			ran[0] = ran[0] or job.truck.trip.siren
		return job == null or job.state == 2, 100.0)
	check(ran[0] and job.truck.trip != null and not job.truck.trip.siren, "it hurries, and is done with that once it is there")
	check(job != null and job.state == 2 and job.worker != null, "it stops, somebody gets out")
	await _until(func() -> bool: return not life.patients.has(l) or life.patients[l].goes != null, 40.0)
	check(life.patients.has(l) and life.patients[l].goes != null and l.mode == M.BODY, "and walks them to it")
	await _until(func() -> bool: return l.mode == M.GONE, 30.0)
	check(l.away == "hospital" and life.count.rides > 0 and not play.players.strays.has(id), "they are in the back (%s)" % l.away)
	await _until(func() -> bool: return not play.town.works.jobs.has(job), 30.0)
	check(not play.town.works.jobs.has(job) and job.truck.trip != null and job.truck.npc, "and off it goes")
	play.town.set_busy(1.0)


# -------------------------------------------------------------------------------------------------------------------- jail
func _jail() -> void:
	var l := _stage(31, AT + Vector3(0, 0, -4.0), PI, {"brave": 0.9, "calm": 0.5})
	tempers.rung.emit(l, "swing", 1)
	check(life.offences.has(l), "a swing is something to be arrested for")
	var u: RefCounted = null
	for x: RefCounted in play.police.units:
		if u == null and x.row != null and not x.crew.is_empty():
			u = x
	var o: RefCounted = u.crew[0]
	var b := Body.new()
	b.world = play.world
	b.spots = play.players.spots
	play.world.add_child(b)
	b.put(l.at + Vector3(5, 0, 0))
	o.body = b
	await _until(func() -> bool: return life.offences.has(l) and life.offences[l].hold >= 0.0, 4.0)
	check(l.gesture == Residents.HANDS, "an officer who sees them has their hands up")
	await _until(func() -> bool: return l.mode == M.GONE, 12.0)
	o.body = null
	b.queue_free()
	check(l.away == "jail" and l.back > Clock.game_s + 0.5 * DAY, "and takes them away for %.1f days" % ((l.back - Clock.game_s) / DAY))
	var id := l.one.id
	var t := Clock.game_s
	Clock.game_s = l.back + 10.0
	folk._check(l)
	check(l.one.id == id and l.mode != M.GONE and String(minds.memory.own(l.one.slot, Clock.game_s).get("what", "")) == "jail", "they come back the same, and older")
	Clock.game_s = t
	# Nobody saw it: sometimes there is a knock on the door later.
	var caught := 0
	var before := int(life.count.jail)
	var some: Array = []
	for n in 14:
		var x := _stranger(some)
		some.append(x)
		life.offend(x, "weapon")
	Clock.game_s += 4.0 * H
	for x: Residents.Life in some:
		if life.offences.has(x):
			life._offence(life.offences[x], 0.5)
		caught += int(x.away == "jail")
	check(caught > 2 and caught < 13 and caught == int(life.count.jail) - before and life.offences.is_empty(), "nobody saw it: %d of 14 are fetched later" % caught)
	Clock.game_s = t


# ------------------------------------------------------------------------------------------------------------------- the dead
func _grief() -> void:
	Clock.game_s = (floorf(Clock.game_s / DAY) + 1.0) * DAY + 12.0 * H
	_turn()
	news.clear()
	# Whoever has the most friends among those behind a counter.
	var l: Residents.Life = null
	for x in folk.lives:
		if x.one.slot < folk.folk.locals and x.mode != M.GONE and x.one.work >= 0 and String(folk.walks.doors[x.one.work].use) in ["shop", "cafe", "bar"] and folk._away(folk.walks.door(x.one.work)) > 200.0 \
				and (l == null or x.one.knows.size() > l.one.knows.size()):
			l = x
	var friends: Array = l.one.knows.filter(func(k: int) -> bool: return folk.lives[k].mode != M.GONE)      # whoever is in town
	var place := folk.walks.door(l.one.work) + Vector3(4, 0, 2)
	l.at = place
	var witness := folk.lives[int(friends[0])]
	minds.memory.add(witness.one.slot, {"what": "killing", "who": "p1", "desc": {"top": "red", "face": 4, "build": "average"}, "car": {}, "by_ear": false, "x": place.x, "z": place.z, "at": Clock.game_s, "sure": 0.9, "case": 991})
	var name_ := l.one.name
	var shop := l.one.work
	_kill(l, Players.id_of(1))
	await _pause(0.3)
	var lost := friends.filter(func(k: int) -> bool: return minds.memory.of(k).any(func(r: Dictionary) -> bool: return r.what == "loss" and r.name == name_.get_slice(" ", 0)))
	check(friends.size() > 1 and lost.size() == friends.size(), "all %d friends know" % friends.size())
	var told := friends.filter(func(k: int) -> bool: return minds.memory.of(k).any(func(r: Dictionary) -> bool: return r.what == "killing" and int(r.get("case", 0)) == 991))
	check(told.size() == friends.size() and minds.memory.of(int(friends[1])).all(func(r: Dictionary) -> bool: return r.what != "killing" or r.who == "" and not r.desc.has("face")), "and what the one who saw it told them, no face in it")
	check(life.hiring.has(shop), "there is a sign for help at the shop")
	play.shop_signs._wait = 0.0
	play.shop_signs.update(0.1, folk.walks.door(shop))
	check(play.shop_signs.wants(shop), "in the door")
	check(news.any(func(x: Dictionary) -> bool: return x.kind == "gone" and x.name == name_), "people hear about it")
	# The next morning.
	Clock.game_s = (floorf(Clock.game_s / DAY) + 1.0) * DAY + 9.0 * H
	_turn()
	life._graves(9.0)
	var there: Array = play.left.near(place, 60.0, "memorial")
	check(there.size() == 1 and (play.left.things[there[0]].names as Array) == [name_], "candles where it happened")
	if there.is_empty():
		return
	var at: Vector3 = play.left.things[there[0]].at
	check(at.distance_to(place) < 25.0 and folk.walks.off(at) < 8.0, "by a wall close by (%.0f m)" % at.distance_to(place))
	var six := float(life.row.grief.vigil)
	Clock.game_s = Clock.day() * DAY + (six - 0.8) * H
	_turn()
	Clock.game_s = Clock.day() * DAY + (six - 0.3) * H
	_turn()
	life._graves(six - 0.3)
	var coming := friends.filter(func(k: int) -> bool: return folk.lives[k].plan.any(func(s: Days.Step) -> bool: return s.act == Days.Act.VIGIL))
	check(int(life.count.vigils) > 0 and not coming.is_empty(), "%d of them meet there in the evening" % coming.size())
	var stood := 0
	for n in 60:
		Clock.game_s += 60.0
		await get_tree().process_frame
		var now := 0
		for k: int in coming:
			var f := folk.lives[k]
			folk._check(f)
			if f.mode == M.WALK and f.due == 0:
				folk._advance(f, 60.0 / Residents._rate() * f.one.pace)
			now += int(f.mode == M.OUT and f.gesture == Residents.MOURN and f.at.distance_to(at) < 4.0)
		stood = maxi(stood, now)
	check(stood > 0, "%d stand there with their hands folded" % stood)
	Clock.game_s = Clock.day() * DAY + (six + 0.8) * H
	life._graves(six + 0.8)
	check(int(play.left.things[there[0]].lit) > int(life.row.grief.candles) and Game.state.people.graves.is_empty(), "each has left a candle")
	Clock.game_s = Clock.day() * DAY + (six + 2.5) * H
	for n in 4:
		_turn()
		await _pause(0.1)
	check(coming.all(func(k: int) -> bool: return folk.lives[k].gesture != Residents.MOURN), "and they go home")
	# Somebody new behind the counter.
	Clock.game_s = l.back + 20.0
	news.clear()
	folk._check(l)
	await _pause(0.2)
	check(l.mode != M.GONE and l.one.name != name_ and l.one.work == shop and not life.hiring.has(shop), "days later somebody else has the job")
	check(news.any(func(x: Dictionary) -> bool: return x.kind == "filled"), "and the place is open again")
	check(minds.memory.of(l.one.slot).is_empty(), "who knows nobody")


## Three in ten of a neighborhood in one night, and two weeks.
func _refill() -> void:
	var where := life.district(folk.lives[3].one.home)
	var them: Array = folk.lives.filter(func(l: Residents.Life) -> bool: return l.one.slot < folk.folk.locals and life.district(l.one.home) == where)
	Clock.game_s = (floorf(Clock.game_s / DAY) + 1.0) * DAY + 2.0 * H
	_turn()
	var here := func() -> int: return them.filter(func(l: Residents.Life) -> bool: return l.mode != M.GONE).size()
	var full: int = them.size()
	var gone: Array = []
	for l: Residents.Life in them:
		if gone.size() < int(full * 0.3) and l.mode != M.GONE:
			gone.append(l)
	var out := life._about
	for l: Residents.Life in gone:
		_kill(l, Players.id_of(1))
	note("%d live here, %d are killed" % [full, gone.size()])
	var days: Array = [here.call()]
	var first := Clock.game_s
	var visitors := 0
	for d in 14:
		for h in 4:
			Clock.game_s = (floorf(first / DAY) + d + 0.27 + h * 0.25) * DAY
			_turn()
			life._roll(fposmod(Clock.game_s, DAY) / H)
			_turn()
			visitors = maxi(visitors, life._about)
			await get_tree().process_frame
		days.append(here.call())
	note("by day: %s; visitors %d before, %d at most" % [days, out, visitors])
	check(int(days[2]) >= int(full * 0.84), "by the second morning the neighborhood isn't empty (%d of %d)" % [days[2], full])
	check(int(days[2]) < full and int(days[4]) < full, "but they don't all come at once")
	check(int(days[14]) >= full - 1, "after two weeks everything is as it was (%d of %d)" % [days[14], full])
	check(visitors > out, "until then more people are visiting")
	check(gone.all(func(l: Residents.Life) -> bool: return l.one.turn > 0 and minds.memory.of(l.one.slot).all(func(r: Dictionary) -> bool: return r.who == "" or float(r.at) > first)), "no newcomer knows us")


# ---------------------------------------------------------------------------------------------------------------- visitors
func _visit() -> void:
	Clock.game_s = (floorf(Clock.game_s / DAY) + 1.0) * DAY + 12.0 * H
	life._rolled = -1
	life._roll(12.0)
	for n in 2:
		_turn()
	life._count()
	var v: Array = folk.lives.filter(func(l: Residents.Life) -> bool: return l.one.slot >= folk.folk.locals and l.mode != M.GONE)
	check(v.size() >= 10 and v.size() <= folk.lives.size() - folk.folk.locals, "%d people are visiting" % v.size())
	check(v.all(func(l: Residents.Life) -> bool: return l.one.work < 0 and l.one.home >= 0), "they don't work here")
	var l: Residents.Life = v[0]
	var others: Array = v.filter(func(x: Residents.Life) -> bool: return x != l).map(func(x: Residents.Life) -> Array: return [x, x.one.id])
	var id := l.one.id
	minds.memory.add(l.one.slot, {"what": "chat", "who": "p1", "desc": {}, "car": {}, "by_ear": false, "x": 0.0, "z": 0.0, "at": Clock.game_s, "sure": 1.0})
	minds.said_to.emit(1, l, "chat")
	check(not folk.folk.visits(l.one.slot) and l.one.title == "new in town" and l.one.id == id, "one we talk to stays for good")
	me.put(AT)
	for d in 2:
		for h: float in [1.0, 2.0, 3.0, 4.0]:
			Clock.game_s = (floorf(Clock.game_s / DAY) + float(h == 1.0)) * DAY + h * H
			_turn()
		life._roll(4.0)
		Clock.game_s += 8.0 * H
		_turn()
		_turn()
	check(l.one.id == id and l.mode != M.GONE and minds.memory.of(l.one.slot).any(func(r: Dictionary) -> bool: return r.who == "p1"), "two days later they are still here and know us")
	others = others.filter(func(x: Array) -> bool: return not folk.close.has(x[1]))      # nobody disappears before our eyes
	check(others.size() > 3 and others.all(func(x: Array) -> bool: return x[0].mode == M.GONE or x[0].one.id != x[1]), "the %d others we don't see have moved on" % others.size())
	var again := Folk.new(folk.walks, Game.state.rng.world_seed, Game.state.people.get("turns", {}), Game.state.people.stayed)
	check(again.all[l.one.slot].id == id and again.all[l.one.slot].name == l.one.name and again.all[l.one.slot].home == l.one.home, "and after loading the world")
	var most := 0
	for x in folk.lives:
		if x.one.slot >= folk.folk.locals and x.mode != M.GONE:
			life.stay(x)
		most = maxi(most, folk.folk.stayed.size())
	check(most <= folk.lives.size() - folk.folk.locals, "there is only so much room (%d)" % most)


# ----------------------------------------------------------------------------------------------------------------- the police
func _cops() -> void:
	var f: RefCounted = play.police.forces[0]
	f.short.clear()
	var n := int(f.row.units)
	news.clear()
	var u: RefCounted = null
	for x: RefCounted in play.police.units:
		if u == null and x.force == f and x.row != null and x.crew.size() == 2:
			u = x
	check(f.thin(n) == 0, "a full force")
	for o: RefCounted in u.crew:
		o.body = me
		play.police._killed(u, o)
		o.body = null
	await _pause(0.2)
	check(f.thin(n) == mini(1, int(n * 0.5)) and Game.state.police.short[f.key].size() == 2, "two officers killed: a car less (%d of %d)" % [f.thin(n), n])
	check(news.any(func(x: Dictionary) -> bool: return x.kind == "gone_officer") and not Game.state.people.graves.is_empty(), "the city mourns them")
	for k in 20:
		f.short.append(Clock.game_s + DAY)
	check(f.thin(n) <= int(n * 0.5), "never more than half")
	var t := Clock.game_s
	Clock.game_s += 3.1 * DAY
	check(f.thin(n) == 0, "days later somebody has been hired")
	Clock.game_s = t


# ------------------------------------------------------------------------------------------------------------------ a guest
func _hosts() -> void:
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(GUEST)
	var l := _stage(33, AT + Vector3(0, 0, -5.0), PI, {"brave": 0.4, "calm": 0.8})
	l.held = 1000.0
	Game.state.people.marks[l.one.slot] = [Lifecycle.Mark.CAST_L, Clock.game_s + DAY]
	life._mark(l, Lifecycle.Mark.CAST_L)
	var w := _stranger([], "shop")
	_kill(w)
	var n: int = play.left.put("memorial", AT + Vector3(4, 0, -4), 0.0, {"names": ["Test Person"], "id": w.one.id, "lit": 4})
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/lifecycle_test.tscn", "--", "joins"])
	await _until(func() -> bool: return FileAccess.file_exists(GUEST), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(GUEST))
	OS.kill(pid)
	play.left.drop(n)
	check(x is Dictionary, "a guest reports back")
	if x is Dictionary:
		check(int((x.marks as Dictionary).get(str(l.one.id), 0)) == Lifecycle.Mark.CAST_L, "and sees the cast")
		check((x.hiring as Array).has(float(w.one.work)), "the sign in the door")
		check(int(x.graves) >= 1 and int(x.drawn) == int(x.graves), "and the candles")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.join("127.0.0.1")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 20.0)
	play = get_tree().current_scene
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	await _until(func() -> bool: return Net.clock.synced and play.players._stands(me), 30.0)
	await _pause(3.0)
	var marks := {}
	for id: int in play.lifecycle.marks:
		marks[str(id)] = play.lifecycle.marks[id]
	var f := FileAccess.open(GUEST + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"marks": marks, "hiring": play.lifecycle.hiring.keys(), "graves": play.left.things.values().filter(func(t: Dictionary) -> bool: return t.k == "memorial").size(),
		"drawn": play.graves._nodes.size()}))
	f.close()
	DirAccess.rename_absolute(GUEST + ".tmp", GUEST)
	await _pause(20.0)
	get_tree().quit()
