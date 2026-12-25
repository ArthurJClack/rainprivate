extends Node
## What comes after: somebody is hurt and goes to the hospital, is arrested and goes to jail, and is here again some days
## later, the same person with the same memories. Somebody dies and stays dead: their friends grieve and meet where it
## happened, the shop has a sign up for help, and days later a newcomer has the flat and the job, who knows nobody.
## The streets never empty: the fewer live in a neighborhood the sooner the next ones come, and people from out of town
## fill in until then. A visitor a player has had anything to do with stays for good.
##
## Numbers: data/pop/lifecycle.json. The host decides; everyone hears who limps and which doors have a sign up. Who a
## newcomer is follows from the world's seed, the slot and the turn (src/pop/folk.gd), so nobody has to be told.
##
## In the save, `people`: gone (slot -> when that place is taken again), away (slot -> hospital, jail), died (slot -> when),
## stayed (visitors who live here now), marks (slot -> [bits, until]), graves (the memorials whose vigil is still to come).

const Residents := preload("res://src/pop/residents.gd")
const Folk := preload("res://src/pop/folk.gd")
const Days := preload("res://src/pop/days.gd")
const Memory := preload("res://src/pop/memory.gd")
const Minds := preload("res://src/pop/minds.gd")
const Tempers := preload("res://src/pop/tempers.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Works := preload("res://src/traffic/works.gd")
const Persist := preload("res://src/core/persist.gd")
const Police := preload("res://src/police/police.gd")
const Targets := preload("res://src/combat/targets.gd")
const Rng := preload("res://src/core/rng.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const EVERY := 15                  # ticks
const HOUR := 3600.0
enum Mark { LIMP_L = 1, LIMP_R = 2, CAST_L = 4, CAST_R = 8, HEAD = 16 }

## Somebody who needs a doctor and is still out there.
class Patient:
	var l: Life
	var t := 0.0
	var job: Works.Job = null
	var sent := false              # an ambulance has been called
	var goes: Works.Person = null  # on the way into it

## Somebody the police want for something they did.
class Offence:
	var l: Life
	var what := ""
	var at := 0.0                  # game time
	var hold := -1.0               # s since an officer has them

signal taken(l: Life, by: int)          # host: to the hospital, and whose doing that was (0 = nobody we know of)
signal locked(l: Life, what: String)      # host: arrested, and for that
signal changed                         # any machine: marks or signs

var residents: Residents
var minds: Minds
var tempers: Tempers
var police: Police
var works: Works
var left: Persist
var row: Dictionary
var marks: Dictionary = {}         # person id -> Mark bits, on every machine
var hiring: Dictionary = {}        # door -> true: a sign for help is up, on every machine
var patients: Dictionary = {}      # Life -> Patient
var offences: Dictionary = {}      # Life -> Offence
var count := {"hospital": 0, "jail": 0, "died": 0, "moved": 0, "stayed": 0, "vigils": 0, "rides": 0}      # for tests
var _hurt: Dictionary = {}         # person id -> {least, zones: {name: health lost}}
var _by: Dictionary = {}           # person id -> who hit them last
var _save: Dictionary
var _rolled := -1                  # the day the visitors changed last
var _about := 0                    # visitors here right now, as counted last
var _missing := 0                  # people of ours who aren't
var _bodies: Dictionary = {}       # number of a dead person in persist.gd -> true: somebody is on the way
var _dice: RandomNumberGenerator


func setup(p_minds: Minds, p_tempers: Tempers, p_police: Police, p_left: Persist) -> void:
	minds = p_minds
	residents = minds.residents
	tempers = p_tempers
	police = p_police
	left = p_left


func _ready() -> void:
	row = Folk.life()
	Net.calls.on(&"lives", _told)
	if not Net.is_host():
		return
	works = residents.town.works
	_save = Game.state.people
	_dice = Game.state.rng.stream("lifecycle")
	for k: String in ["gone", "away", "died", "stayed", "marks"]:
		_save.get_or_add(k, {})
	_save.get_or_add("graves", [])
	residents.wanted = _wanted
	residents.died.connect(_died)
	residents.calmed.connect(_calmed)
	residents.returned.connect(_returned)
	residents.moved_in.connect(_moved_in)
	minds.combat.hit.connect(_hit)
	minds.said_to.connect(func(_peer: int, l: Life, _what: String) -> void:
		stay(l)
		if patients.has(l):
			minds.say(l, minds.talk.line(l.one.slot, "hurt")))
	tempers.rung.connect(func(l: Life, id: String, _foe: int) -> void: offend(l, id))
	Events.pocket_picked.connect(_picked)
	left.found.connect(_found)
	police.lost_one.connect(_officer)
	Net.player_ready.connect(_welcome)
	Clock.tick.connect(_tick)
	for slot: int in _save.marks:
		_mark(residents.lives[slot], int(_save.marks[slot][0]))
	_count()
	_signs()


func _exit_tree() -> void:
	Net.calls.off(&"lives")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
		Events.pocket_picked.disconnect(_picked)
		Net.player_ready.disconnect(_welcome)
	residents.wanted = Callable()
	for p: Patient in patients.values():
		p.job = null
		p.goes = null
	patients.clear()


# ------------------------------------------------------------------------------------------------------------ who is hurt
func _hit(id: int, zone: int, _at: Vector3, by: int, took: float, health: float, sure: bool) -> void:
	if not sure or not residents.out.has(id):
		return
	var l: Life = residents.out[id]
	if by != id:
		_by[id] = by
	if Minds.is_player(by):
		stay(l)
	elif health <= 0.0 and residents.out.has(by) and by != id:
		offend(residents.out[by], "killing")
	var h: Dictionary = _hurt.get_or_add(id, {"least": 100.0, "zones": {}})
	h.least = minf(float(h.least), health)
	var z: String = Targets.ZONES[zone]
	h.zones[z] = float(h.zones.get(z, 0.0)) + took


## They can stand again. Whether that is enough is another matter.
func _calmed(l: Life) -> void:
	var h: Dictionary = _hurt.get(l.one.id, {})
	if h.is_empty() or float(h.least) >= float(row.hurt.below):
		return
	if patients.has(l):
		return
	if l.tier == Residents.Tier.ABSTRACT or residents._away(l.at) > float(row.hurt.sees):
		hospital(l)
	else:
		var p := Patient.new()
		p.l = l
		patients[l] = p
		_hold(p)


## Something is wrong with them without anybody's doing: as soon as nobody leads them they wait for an ambulance.
func sick(l: Life) -> void:
	_hurt[l.one.id] = {"least": 30.0, "zones": {"chest": 70.0}}


## Down on one knee until somebody comes.
func _hold(p: Patient) -> void:
	var l := p.l
	if l.mode == M.BODY or l.mode == M.GONE:
		return
	l.held = 3.0
	l.gesture = Residents.HURT
	l.vel = Vector3.ZERO
	l.scared = 0.0
	l.nerve = -1.0
	residents.steady[l] = Clock.tick_count + 60
	minds.busy[l] = true


func _patient(p: Patient, dt: float) -> void:
	var l := p.l
	p.t += dt
	if l.mode == M.GONE:
		_let_go(p)
		return
	if p.goes != null:                 # on the way to the back of it
		if p.t > 22.0 or not works.players.strays.has(l.one.id):
			hospital(l)
		return
	if l.mode == M.BODY:               # hurt again
		return
	if l.tier == Residents.Tier.ABSTRACT or residents._away(l.at) > float(row.hurt.sees) * 1.4:
		hospital(l)
		return
	if p.t < float(row.hurt.patience) or p.job != null and works.jobs.has(p.job) and p.job.state == 2:
		_hold(p)
	elif minds.busy.has(l):            # nobody comes: home, somehow, and on from there once nobody looks
		minds.busy.erase(l)
		residents.let_go(l)
		l.fit = float(row.hurt.limp)
	if not p.sent and p.t > 1.0 or p.sent and p.job != null and not works.jobs.has(p.job):
		p.sent = true
		var at := l.at
		p.job = works.call_medic(at, float(row.hurt.call), true, func() -> bool: return patients.get(l) == p and l.mode != M.GONE and l.at.distance_to(at) < 6.0,
			_board.bind(p), func() -> bool: return patients.get(l) != p)


## The ambulance is ready for them. truck null: nobody was there to see how they got into it.
func _board(truck: Cars.Row, p: Patient) -> void:
	var l := p.l
	if patients.get(l) != p:
		return
	var b: Body = residents.flesh(l.one.id, l.at) if truck != null else null
	if b == null:
		hospital(l)
		return
	count.rides += 1
	p.t = 0.0
	p.goes = Works.Person.new()
	var back := truck.xf() * Vector3(0.0, 0.0, float(Models.row(truck.model).shape.back) + 0.5)
	residents.strays.lead(l.one.id, func(me: Body) -> Cmd:
		var c := Cmd.new()
		c.yaw = me.look_yaw
		if patients.get(l) == p and works.lead(c, me, p.goes, back, 0.9):
			hospital.call_deferred(l)
		c.aim_yaw = c.yaw
		c.buttons = Cmd.B.WALK
		return c, Callable())


func _let_go(p: Patient) -> void:
	patients.erase(p.l)
	minds.busy.erase(p.l)
	p.goes = null
	p.job = null


## Away for as long as it takes, and with something to show for it afterwards.
func hospital(l: Life) -> void:
	if patients.has(l):
		_let_go(patients[l])
	if l.mode == M.GONE:
		return
	var h: Dictionary = _hurt.get(l.one.id, {"least": 40.0, "zones": {}})
	_hurt.erase(l.one.id)
	minds.combat.wounds.erase(l.one.id)
	var days := 1.0
	for d: Array in row.hurt.days:
		if float(h.least) <= float(d[0]):
			days = float(d[1])
			break
	var worst := ""
	for z: String in h.zones:
		if worst == "" or float(h.zones[z]) > float(h.zones[worst]):
			worst = z
	var bits: int = {"leg_l": Mark.LIMP_L, "leg_r": Mark.LIMP_R, "arm_l": Mark.CAST_L, "arm_r": Mark.CAST_R, "head": Mark.HEAD, "chest": Mark.CAST_L if l.one.slot % 2 == 0 else Mark.CAST_R}.get(worst,
		Mark.LIMP_L if l.one.slot % 2 == 0 else Mark.LIMP_R)
	var until := (Clock.day() + days) * Days.DAY + (float(row.hurt.ends) + l.one.late) * HOUR
	until = maxf(until, Clock.game_s + 0.5 * Days.DAY)
	_save.marks[l.one.slot] = [bits, until + float(row.hurt.marks) * Days.DAY]
	count.hospital += 1
	residents.send_away(l, "hospital", until)
	offences.erase(l)
	taken.emit(l, int(_by.get(l.one.id, 0)))


func _returned(l: Life, why: String) -> void:
	if why == "riding":                # only sat in somebody's car: src/encounters/encounters.gd
		return
	_remember(l, why)
	if _save.marks.has(l.one.slot):
		_mark(l, int(_save.marks[l.one.slot][0]))
		_send({l.one.id: marks[l.one.id]}, {})


func _mark(l: Life, bits: int) -> void:
	marks[l.one.id] = bits
	l.fit = float(row.hurt.limp) if bits & (Mark.LIMP_L | Mark.LIMP_R) else 1.0


## Something about themselves that is on their mind for some days.
func _remember(l: Life, what: String, more: Dictionary = {}) -> void:
	var rec := {"what": what, "who": "", "desc": {}, "car": {}, "by_ear": false, "x": l.at.x, "z": l.at.z, "at": Clock.game_s, "sure": 1.0}
	rec.merge(more)
	minds.memory.add(l.one.slot, rec)


# ------------------------------------------------------------------------------------------------------------ who is caught
## Something people get arrested for. Self-defense isn't.
func offend(l: Life, what: String) -> void:
	if not (row.jail.days as Dictionary).has(what):
		return
	var o: Offence = offences.get(l)
	if o == null:
		o = Offence.new()
		o.l = l
		o.at = Clock.game_s
		offences[l] = o
		if what != "swing":
			police.alarm("threat" if what == "weapon" else "killing", minds._where(l))
	if o.what == "" or float(row.jail.days[what]) > float(row.jail.days[o.what]):
		o.what = what


func _offence(o: Offence, dt: float) -> void:
	var l := o.l
	if l.mode == M.GONE:
		offences.erase(l)
		return
	if o.hold >= 0.0:
		o.hold += dt
		if l.mode == M.BODY:           # that got out of hand
			o.hold = -1.0
			minds.busy.erase(l)
		elif o.hold > 6.0:
			minds.busy.erase(l)
			jail(l)
		else:
			residents.steady[l] = Clock.tick_count + 60
			l.held = 3.0
			l.gesture = Residents.HANDS
		return
	if l.mode == M.BODY or patients.has(l):
		return
	if l.tier == Residents.Tier.REAL:
		for u: Police.Unit in police.units:
			for a: Police.Officer in u.crew:
				if a.body != null and not a.dead and a.body.stun <= 0.0 and a.body.at().distance_to(l.at) < float(row.jail.near) and residents.halt(l, 3.0, a.body.at()):
					o.hold = 0.0
					minds.busy[l] = true
					l.gesture = Residents.HANDS
					police._say([null, a], "cuff")
					return
	if Clock.game_s - o.at > float(row.jail.after) * HOUR and residents._away(l.at) > Residents.UNSEEN:
		offences.erase(l)
		if _dice.randf() < float(row.jail.caught):       # a knock on the door
			offences[l] = o
			jail(l)


func jail(l: Life) -> void:
	var o: Offence = offences.get(l)
	offences.erase(l)
	var days := float(row.jail.days[o.what]) if o != null else 1.0
	count.jail += 1
	locked.emit(l, o.what if o != null else "swing")
	residents.send_away(l, "jail", (Clock.day() + days) * Days.DAY + 10.0 * HOUR if days > 1.0 else Clock.game_s + Days.DAY)


# ------------------------------------------------------------------------------------------------------------- who is dead
func _died(l: Life) -> void:
	var o := l.one
	count.died += 1
	if patients.has(l):
		_let_go(patients[l])
	offences.erase(l)
	_hurt.erase(o.id)
	_save.marks.erase(o.slot)
	marks.erase(o.id)
	l.fit = 1.0
	_save.died[o.slot] = Clock.game_s
	var by := int(_by.get(o.id, 0))
	_by.erase(o.id)
	if o.slot >= residents.folk.locals:
		_save.stayed.erase(o.slot)     # whoever comes to town next is somebody else
	else:
		_refill(o.home)
	_mourn(l, by)
	_count()
	_signs()


## Which neighborhood a home is in.
func district(door: int) -> Vector2i:
	var at := residents.walks.door(door) / float(row.dead.square)
	return Vector2i(floori(at.x), floori(at.z))


## When the places of the dead of a neighborhood are taken again: the first ones the next morning as long as it is too
## empty, the others after a few days and never all at once.
func _refill(home: int) -> void:
	var where := district(home)
	var here := 0
	var dead: Array = []
	for k in residents.folk.locals:
		var l := residents.lives[k]
		if district(l.one.home) != where:
			continue
		here += 1
		if _save.gone.has(k) and not _save.away.has(k):
			dead.append([float(_save.died.get(k, Clock.game_s)), k])
	dead.sort()
	var short := ceili(here * float(row.dead.floor)) - (here - dead.size())
	var rate := maxi(int(here * float(row.dead.rate)), 1)
	for i in dead.size():
		var l := residents.lives[int(dead[i][1])]
		var day := floorf(float(dead[i][0]) / Days.DAY)
		if i < short:
			residents.comes(l, minf(l.back, (day + 1.0) * Days.DAY + (5.0 + fposmod(i * 0.618, 1.0)) * HOUR))
		else:
			residents.comes(l, (day + float(row.dead.back) + (i - maxi(short, 0)) / rate) * Days.DAY + 5.0 * HOUR)


func _moved_in(l: Life) -> void:
	count.moved += 1
	l.fit = 1.0
	_save.died.erase(l.one.slot)
	_count()
	if l.one.slot < residents.folk.locals and l.one.work >= 0:
		_signs()
		if String(residents.walks.doors[l.one.work].use) in ["shop", "cafe", "bar"] and not hiring.has(l.one.work):
			var at := residents.walks.door(l.one.work)
			Events.post(&"passed_away", [{"kind": "filled", "name": String(residents.walks.doors[l.one.work].name), "title": "", "x": at.x, "z": at.z}])


## Doors where somebody who worked there is dead.
func _signs() -> void:
	var want := {}
	for k: int in _save.gone:
		if k < residents.folk.locals and not _save.away.has(k) and residents.lives[k].one.work >= 0:
			want[residents.lives[k].one.work] = true
	var news := {}
	for d: int in want:
		if not hiring.has(d):
			news[d] = true
	for d: int in hiring:
		if not want.has(d):
			news[d] = false
	if not news.is_empty():
		_send({}, news)


# ----------------------------------------------------------------------------------------------------------------- grief
## Everybody who knew them: they won't forget it soon, and if one of them saw who did it, that isn't kept to themselves.
func _mourn(l: Life, by: int) -> void:
	var o := l.one
	var at := minds._where(l)
	var friends: Array = o.knows.duplicate()
	if o.partner >= 0 and not friends.has(o.partner):
		friends.append(o.partner)
	friends = friends.filter(func(k: int) -> bool: return residents.lives[k].mode != M.GONE)
	var saw := {}
	for k: int in minds.memory.store:
		for r: Dictionary in minds.memory.store[k]:
			if r.what == "killing" and Clock.game_s - float(r.at) < 900.0 and Vector2(float(r.x) - at.x, float(r.z) - at.z).length() < 12.0 and not bool(r.by_ear) \
					and (saw.is_empty() or float(r.sure) > float(saw.sure)):
				saw = r
	for k: int in friends:
		_remember(residents.lives[k], "loss", {"name": o.name.get_slice(" ", 0), "x": at.x, "z": at.z})
		if not saw.is_empty() and not minds.memory.of(k).any(func(r: Dictionary) -> bool: return r.what == "killing" and int(r.get("case", 0)) == int(saw.get("case", 0))):
			var told := saw.duplicate(true)
			told.hops = int(saw.get("hops", 0)) + 1
			told.from = int(friends[0]) if int(friends[0]) != k else k
			told.who = ""
			told.sure = float(saw.sure) * 0.8
			(told.desc as Dictionary).erase("face")
			minds.memory.add(k, told)
	var f: Dictionary = row.fame
	var fame := float(f.friend) * friends.size() + (float(f.work) if o.work >= 0 and String(residents.walks.doors[o.work].use) in ["shop", "cafe", "bar"] else 0.0) + float(f.by_hand) * float(by != 0)
	_grave(at, o.name, o.id, friends, fame, o.title)


func _officer(id: int, at: Vector3, force: RefCounted) -> void:
	var names := residents.folk
	var name_ := "Officer %s" % names._make(Rng.mix(names.world_seed, "officer %d" % id) % names.locals, 0).name.get_slice(" ", 1)
	_grave(at, name_, id, [], float(row.fame.officer), String(force.row.get("name", "police")))


## A place for candles the next morning, and friends around it in the evening.
func _grave(at: Vector3, name_: String, id: int, friends: Array, fame: float, title: String) -> void:
	if fame >= float(row.fame.least):
		Events.post(&"passed_away", [{"kind": "gone" if not name_.begins_with("Officer ") else "gone_officer", "name": name_, "title": title, "x": at.x, "z": at.z}])
	for g: Dictionary in _save.graves:     # several at once share one
		if (g.at as Vector3).distance_to(at) < 25.0 and int(g.day) == Clock.day() + 1 and int(g.n) == 0:
			(g.names as Array).append(name_)
			for k: int in friends:
				if not k in g.friends:
					(g.friends as Array).append(k)
			return
	(_save.graves as Array).append({"at": at, "names": [name_], "id": id, "friends": friends, "day": Clock.day() + 1, "n": 0, "fame": fame, "met": false})


## By the nearest wall, out of the way. [where, yaw]
func _wall(at: Vector3) -> Array:
	var best := -1
	var least := 45.0
	for i in residents.walks.doors.size():
		var d := residents.walks.door(i).distance_to(at)
		if d < least and residents.walks.door_at[i] >= 0:
			least = d
			best = i
	if best >= 0:
		var yaw := float(residents.walks.doors[best].yaw)
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		var side := 1.0 if (at - residents.walks.door(best)).dot(right) >= 0.0 else -1.0
		return [residents.walks.before(best, 0.24) + right * side * 2.3, yaw]
	var p := residents.walks.at[residents.walks.nearest(at)]
	return [p, 0.0]


## One of them at a time.
func _graves(hour: float) -> void:
	for g: Dictionary in (_save.graves as Array).duplicate():
		var day := Clock.day()
		if int(g.n) == 0 and (day > int(g.day) or day == int(g.day) and hour > 8.0):
			var w := _wall(g.at)
			if left.seen(w[0], 30.0) and day == int(g.day) and hour < float(row.grief.vigil) - 0.6:
				continue               # not in front of somebody
			g.n = left.put("memorial", w[0], float(w[1]), {"names": g.names, "id": g.id, "lit": int(row.grief.candles)})
			if float(g.fame) >= float(row.fame.least) and (g.friends as Array).size() > 1:
				Events.post(&"passed_away", [{"kind": "vigil", "name": g.names[0], "title": "", "x": w[0].x, "z": w[0].z}])
			return
		if int(g.n) == 0 or bool(g.met) and hour < float(row.grief.vigil) + 0.7:
			continue
		if day > int(g.day) or bool(g.met):
			(_save.graves as Array).erase(g)
			if bool(g.met) and left.things.has(int(g.n)):      # they have all brought one
				left.change(int(g.n), {"lit": mini(int(row.grief.candles) + (g.friends as Array).size(), 9)})
			continue
		if hour > float(row.grief.vigil) - 0.4:
			g.met = true
			_vigil(g)
			return


## They come from wherever they are, those who can.
func _vigil(g: Dictionary) -> void:
	var t: Dictionary = left.things.get(int(g.n), {})
	if t.is_empty():
		return
	count.vigils += 1
	var at: Vector3 = t.at
	var out := Basis(Vector3.UP, float(t.yaw)) * Vector3.BACK
	var side := Basis(Vector3.UP, float(t.yaw)) * Vector3.RIGHT
	var point := residents.walks.nearest(at)
	var until := Clock.day() * Days.DAY + (float(row.grief.vigil) + float(row.grief.long)) * HOUR
	var n := 0
	for k: int in g.friends:
		var l := residents.lives[k]
		if n >= int(row.grief.most) or l.mode == M.GONE or patients.has(l) or minds.busy.has(l):
			continue
		var a := (n - 2) * 0.55 + 0.27 * float(n / 5)
		var r := 1.5 + 0.7 * float(n / 5)
		if residents.summon(l, point, at + out * cos(a) * r + side * sin(a) * r, at, until + 240.0 * n):
			n += 1


## Somebody came across a body. Once the police know, it is fetched.
func _found(n: int) -> void:
	var t: Dictionary = left.things.get(n, {})
	if t.is_empty() or t.k != "body" or _bodies.has(n):
		return
	_bodies[n] = true
	works.call_medic(t.at, float(row.hurt.call) * 4.0, false, func() -> bool: return left.things.has(n) and not left.things[n].has("trunk"), func(_truck: Variant) -> void:
		_bodies.erase(n)
		if left.things.has(n) and not left.things[n].has("trunk"):
			count.rides += 1
			left.drop(n, "fetched"), Callable())


# --------------------------------------------------------------------------------------------------------------- visitors
## Does this one come to town today? As many as on any day, and one more for everybody of ours who isn't here.
func _wanted(_l: Life) -> bool:
	if _about >= ceili(residents.folk.locals * float(row.visitors.base)) + _missing:
		return false
	_about += 1
	return true


func _count() -> void:
	_about = 0
	_missing = 0
	for l in residents.lives:
		if l.mode == M.GONE:
			_missing += int(l.one.slot < residents.folk.locals)
		elif residents.folk.visits(l.one.slot):
			_about += 1


## A player has had something to do with them: from now on they live here, and they will know them again.
func stay(l: Life) -> void:
	var folk := residents.folk
	if l.mode == M.GONE or not folk.visits(l.one.slot):
		return
	if folk.stayed.size() >= int((folk.all.size() - folk.locals) * float(row.visitors.stay)):
		for slot: int in folk.stayed.keys():          # somebody who never got to know anyone moves on
			var o := residents.lives[slot]
			if o.mode in [M.IN, M.WALK] and o.tier == Residents.Tier.ABSTRACT and minds.memory.of(slot).is_empty():
				folk.stayed.erase(slot)
				residents.leaves(o, Clock.game_s + Days.DAY)
				break
	var was := l.one.home
	folk.settle(l.one)
	for k in range(l.k + 1, l.plan.size()):
		if l.plan[k].act == Days.Act.HOME and l.plan[k].place == was:
			l.plan[k].place = l.one.home
	l.tomorrow = []
	l.asked = -1
	count.stayed += 1


func _picked(_by_: int, from: int, _what: String) -> void:
	if residents.out.has(from):
		stay(residents.out[from])


## Every morning before it gets light: those who were here yesterday are on their way, others come.
func _roll(hour: float) -> void:
	var day := Clock.day()
	if hour < 3.5 or _rolled == day:
		return
	var all := true
	for k in range(residents.folk.locals, residents.lives.size()):
		var l := residents.lives[k]
		if not residents.folk.visits(k) or l.mode == M.GONE or l.one.turn == 1 + day % 1900:
			continue
		if l.mode == M.BODY or residents.close.has(l.one.id):
			all = all and hour > 9.0       # later, then
			continue
		minds.memory.forget(k)
		residents.leaves(l, day * Days.DAY + (5.0 + 5.0 * fposmod(k * 0.618 + day * 0.31, 1.0)) * HOUR)
	if all:
		_rolled = day
	_count()


# ------------------------------------------------------------------------------------------------------------- every so often
func _tick(_dt: float) -> void:
	if Game.state == null or Clock.tick_count % EVERY != 0:
		return
	var t0 := Cost.begin()
	var dt := EVERY * Clock.DT
	for p: Patient in patients.values():
		_patient(p, dt)
	for o: Offence in offences.values():
		_offence(o, dt)
	if Clock.tick_count % (EVERY * 6) == 0:
		var hour := fposmod(Clock.game_s, Days.DAY) / HOUR
		_roll(hour)
		_graves(hour)
		_heal()
	Cost.end(&"lifecycle", t0)


func _heal() -> void:
	for d: Dictionary in [_hurt, _by]:     # a graze, long ago
		for id: int in d.keys():
			if not residents.out.has(id):
				d.erase(id)
	var news := {}
	for slot: int in _save.marks.keys():
		if Clock.game_s > float(_save.marks[slot][1]):
			_save.marks.erase(slot)
			var l := residents.lives[slot]
			l.fit = 1.0
			news[l.one.id] = 0
	if not news.is_empty():
		_send(news, {})


# ----------------------------------------------------------------------------------------------------------- the network
func _send(who: Dictionary, doors: Dictionary) -> void:
	Net.calls.send(&"lives", [who, doors])


func _welcome(peer: int) -> void:
	if peer != Net.my_peer():
		Net.calls.send(&"lives", [marks, hiring], peer)


func _told(_from: int, x: Array) -> void:
	for id: int in x[0]:
		if int(x[0][id]) == 0:
			marks.erase(id)
		else:
			marks[id] = int(x[0][id])
	for d: int in x[1]:
		if bool(x[1][d]):
			hiring[d] = true
		else:
			hiring.erase(d)
	changed.emit()
