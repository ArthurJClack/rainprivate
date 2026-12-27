extends Node
## The police on the street: the cars and officers of every agency (src/police/agencies.gd has what each knows and tells the
## others). Host only, apart from what a player is told about themselves (heat, being searched for, cuffs).
## docs/systems/police.md.
##
##   call     a witness got through (crime_reported), an alarm went off, or an officer saw it. It waits at the dispatcher
##   unit     a patrol car that is always somewhere: on its beat with the traffic, on its way with lights on, chasing off the
##            rails, or standing at the curb while its two officers are out
##   case     what they know (src/police/book.gd). Who did it is never looked up: officers go by what they can see

const Life := preload("res://src/vehicles/life/life.gd")
const Book := preload("res://src/police/book.gd")
const Agencies := preload("res://src/police/agencies.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Officer := preload("res://src/police/officer.gd")
const Chaser := preload("res://src/police/chaser.gd")
const Town := preload("res://src/traffic/town.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Driver := preload("res://src/traffic/driver.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Combat := preload("res://src/combat/combat.gd")
const Minds := preload("res://src/pop/minds.gd")
const Residents := preload("res://src/pop/residents.gd")
const Senses := preload("res://src/pop/senses.gd")
const Memory := preload("res://src/pop/memory.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const LINES := "res://data/police/lines.json"
const NEAR := 140.0                # m from a player within which officers get out; further off they only sit there
const WATCH := 6                   # ticks between two looks of the same pair of eyes
const FAR := 75.0                  # m from everyone where nobody misses a body
const LET_GO := 15                 # steps without a hand on them before cuffs count for nothing
const JAIL := 5.0                  # s between the cuffs and the station's door: BUSTED, then dark (src/ui/busted.gd)
const Clothes := preload("res://src/clothing/clothes.gd")
const Radio := preload("res://src/police/radio.gd")
const Stops := preload("res://src/police/stops.gd")
const Pursuit := preload("res://src/police/pursuit.gd")
const Flotilla := preload("res://src/police/flotilla.gd")
const Drains := preload("res://src/police/drains.gd")
const Indoors := preload("res://src/police/indoors.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Kit := preload("res://src/combat/kit.gd")
const AtWindow := preload("res://src/police/window.gd")
const Case := Book.Case
const Force := Agencies.Force
const READS := 24.0                # m at which an officer can read a plate

enum S { BEAT, RESPOND, CHASE, STOP, OUT, BACK, LOST, PULL, POST, HOLD }

signal told()                      # any machine: `me` changed
signal heard(who: String, text: String)      # any machine: over the radio, for our own ears
signal lost_one(id: int, at: Vector3, force: Force)      # host: an officer is dead
signal searched(id: int, guns: Array, level: int)      # host: what was on somebody they have just arrested
signal freed(id: int)              # host: out of the station
signal noted(what: String, sum: int)      # any machine: something happened to our own player: arrested, out (of the station), down, lost

class Unit:
	var id := 0                    # the car
	var row: Cars.Row = null
	var crew: Array[Officer] = []
	var state := S.BEAT
	var case: Case = null
	var beat := 0
	var t := 0.0                   # s in this state
	var to := Vector3.INF
	var ask := 0.0                 # s until it thinks about its way again
	var chaser: Chaser = null
	var there := false             # its trip came to an end
	var sat := false               # stopped, but nobody is near enough to get out for
	var still := 0.0               # s it hasn't got any further on its way
	var sent := 0.0                # when it was called, s
	var stop: RefCounted = null    # who they are pulling over: src/police/stops.gd
	var eyes := 0                  # person in sight from the car
	var nr := 1                    # of its agency's cars
	var force: Force = null        # whose it is
	var off := false               # its shift is over
	var hold: Dictionary = {}      # where it was sent up the road, and what for: src/police/pursuit.gd
	var helm: RefCounted = null    # who steers it, when it is a boat: src/vehicles/boat/skipper.gd
	var post: Dictionary = {}      # the curb it watches the road from, for one that doesn't drive about

## What our own player knows about it, on every machine.
var me := {"heat": 0, "seen": false, "x": 0.0, "z": 0.0, "r": 0.0, "cuff": 0.0, "left": 0.0}
var agencies := Agencies.new()
var forces: Array[Force]:          # the city's first
	get: return agencies.forces
var agency: Dictionary:            # the city's row
	get: return agencies.forces[0].row
var book: Book:                    # and what the city knows
	get: return agencies.forces[0].book
var town: Town
var cars: Cars
var players: Players
var combat: Combat
var minds: Minds
var residents: Residents
var social: Node = null            # src/pop/social.gd: small things a word settles, and guns that show
var intent: Node = null            # src/combat/intent.gd: what being shot at does to officers
var cash: Node = null              # src/economy/cash.gd: what they had on them
var identity: Node = null         # src/identity/identity.gd: who they think somebody is
var life: Node = null              # src/vehicles/life/life.gd
var loads: Node = null             # what is in people's cars: src/smuggling/loads.gd
var units: Array[Unit] = []
var camps: Node = null             # src/world/stands.gd: who lives down there
var sewers: Sewers = null
var vault: Node = null             # src/crime/store_security.gd: whose shop it is
var skylights: Node = null         # src/crime/skylights.gd: roof windows they look out of
var hideouts: Node = null          # src/crime/hideouts.gd: wardrobes and dumpsters they look into
var rooms: Indoors = null          # host: how they get about in buildings
var stops := Stops.new()
var pursuit := Pursuit.new()
var flotilla := Flotilla.new()
var radio := Radio.new()
var knows: Array = []              # on every machine: what each agency has on us, [[its short name, heat, [[words, does it still fit], ...], for what, what helps], ...]
var window: Array = []             # on every machine: what we can answer the officer at our window, [[words' keys], $ of a bribe], or []
var mates: Dictionary = {}         # on every machine: peer -> the worst heat of everyone else in the crew who has any
var _told: Dictionary = {}         # host: peer -> what they were told of that
var _told_mates: Dictionary = {}
var dice: RandomNumberGenerator
var stats := {"response": -1.0, "sent": 0}      # for tests
var _heat: Dictionary = {}         # person id -> the most any agency has on them, 0 .. 6
var _heats: Dictionary = {}        # person id -> [the same for each agency]
var _saw: Dictionary = {}          # person id -> when an officer last had them in sight, s
var _calm: Dictionary = {}         # person id -> s they have stood still with empty hands
var _cuff: Dictionary = {}         # person id -> s
var _held: Dictionary = {}         # person id -> the step an officer last had a hand on them
var _step := 0                     # of the officers on foot: ticks can come in bunches between two of them
var _jail: Dictionary = {}         # person id -> s until the station
var _out_of: Dictionary = {}       # person id -> number of the agency that has them
var _fallen: Array = []            # [id, body, s]: officers who won't get up
var _lines: Dictionary = {}
var workwear: Node = null          # src/crime/workwear.gd: clothes they take somebody for staff in
var _said: Dictionary = {}         # "id what" -> tick it may be said again
var _next := 0


func setup(p_town: Town, p_residents: Residents, p_minds: Minds, p_combat: Combat) -> void:
	town = p_town
	residents = p_residents
	minds = p_minds
	combat = p_combat
	cars = town.cars
	players = town.players


static func now() -> float:
	return Clock.tick_count * Clock.DT


func _ready() -> void:
	process_physics_priority = -10
	pursuit.police = self
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Agencies.TABLE))
	agencies.setup(table, Game.map, Game.state.police if Net.is_host() else {}, town.graph)
	for i in residents.walks.doors.size():
		for f in forces:
			if String(residents.walks.doors[i].id) == String(f.row.get("door", "")):
				f.door = residents.walks.before(i, 1.6)
				f.door_yaw = float(residents.walks.doors[i].yaw)
	Net.quick.on(&"wanted", _wanted)
	Net.calls.on(&"heat", func(_from: int, h: int) -> void:
		me.heat = h
		told.emit())
	Net.calls.on(&"knows", func(_from: int, x: Array) -> void:
		knows = x
		told.emit())
	Net.calls.on(&"mates_heat", func(_from: int, x: Dictionary) -> void:
		mates = x
		told.emit())
	Net.calls.on(&"radio", func(_from: int, x: Array) -> void: heard.emit(String(x[0]), String(x[1])))
	Net.calls.on(&"police_note", func(_from: int, x: Array) -> void: noted.emit(String(x[0]), int(x[1])))
	Net.calls.on(&"window", func(_from: int, x: Array) -> void: window = x if x.size() == 2 and not (x[0] as Array).is_empty() else [])
	Net.calls.on(&"window_say", func(from: int, x: Variant) -> void:
		if Net.is_host() and x is String:
			stops.say(from, x), true)
	Net.calls.on(&"strips", func(_from: int, x: Dictionary) -> void: pursuit.strips = x.duplicate())
	Net.quick.on(&"air", pursuit.see_air)
	Net.quick.on(&"hound", pursuit.see_dog)
	if not Net.is_host():
		return
	_lines = JSON.parse_string(FileAccess.get_file_as_string(LINES))
	for k: String in AtWindow.rows().lines:
		_lines["window_" + k] = AtWindow.rows().lines[k]
	stops.police = self
	radio.police = self
	dice = Game.state.rng.stream("police")
	agencies.police = self
	for f in forces:
		f.home = _lane_near(f.door, false) if f.door != Vector3.INF else []
	Events.crime_reported.connect(_reported)
	minds.done.connect(_done)
	combat.hit.connect(_hit)
	cars.hurt.connect(_rammed)
	cars.tugged.connect(_tugged)
	town.traffic.arrived.connect(func(t: RefCounted) -> void:
		for u in units:
			if u.row != null and u.row.trip == t:
				u.there = true)
	players.entered.connect(func(peer: int) -> void:
		if not pursuit.strips.is_empty():
			Net.calls.send(&"strips", pursuit.strips, peer))
	players.left.connect(func(peer: int) -> void:
		_told.erase(peer)
		_told_mates.erase(peer)
		_gone(Players.id_of(peer)))
	for f in forces:
		for i in int(f.row.units):
			var u := Unit.new()
			u.force = f
			u.nr = i + 1
			u.beat = i % (f.row.beats as Array).size()
			units.append(u)
			if f.afloat():
				u.state = S.LOST
				u.off = true           # it leaves as soon as there is water
				continue
			for n in 60:               # already out there when the world starts
				if _off_shift(u):
					break
				var p: Ways.Piece = _on_beat(u)
				if p != null and _man(u, town.send_out(String(f.row.car), p, p.length * 0.5, 60.0, int(f.row.color))):
					break
			if u.row == null:
				u.state = S.LOST
		if f.row.has("post"):
			var u := Unit.new()
			u.force = f
			u.nr = int(f.row.units) + 1
			u.post = _curb(Vector3(float(f.row.post[0]), 0.0, float(f.row.post[1])))
			units.append(u)
			if u.post.is_empty():
				u.state = S.LOST
			else:
				_man_post(u)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for f in forces:
		f.beats.clear()
		f.home.clear()
	agencies.police = null
	stops.police = null
	radio.police = null
	pursuit.leave()
	flotilla.leave()
	Net.quick.off(&"wanted")
	Net.quick.off(&"air")
	Net.quick.off(&"hound")
	Net.calls.off(&"window")
	Net.calls.off(&"window_say")
	Net.calls.off(&"strips")
	Net.calls.off(&"heat")
	Net.calls.off(&"police_note")
	Net.calls.off(&"knows")
	Net.calls.off(&"radio")
	Net.calls.off(&"mates_heat")
	if Net.is_host():
		for u in units:
			for o in u.crew:
				_take_away(o)
				o.police = null
				o.unit = null
			u.crew.clear()
			if u.helm != null:
				u.helm.others = Callable()
				u.helm.prey = null
				u.helm = null
				if u.row != null:
					u.row.pilot = null
			u.row = null
			u.case = null
			u.force = null             # which has the calls, which have the cases, which have the units
		for f: Array in _fallen:
			players.strays.erase(int(f[0]))
			(f[1] as Node).queue_free()


# ------------------------------------------------------------------------------------------------------------ what comes in
func _reported(crime: Dictionary) -> void:
	var f := agencies.whose(Vector3(float(crime.x), float(crime.get("y", 0.0)), float(crime.z)))
	_take(f.book.report(crime, now()), dice.randf_range(float(f.row.dispatch[0]), float(f.row.dispatch[1])))


## Something that calls for itself: a store's button, a bank's sensor. They know where, not who.
func alarm(what: String, at: Vector3) -> void:
	var f := agencies.whose(at)
	_take(f.book.report({"what": what, "x": at.x, "y": at.y, "z": at.z, "desc": {}, "car": {}}, now()), float(f.row.dispatch[0]))


## Somebody found a dead person and called. Nothing new when they are looking into it already.
func come_across(at: Vector3) -> void:
	for c in cases():
		if c.at.distance_to(at) < 90.0 or c.last.distance_to(at) < 60.0:
			return
	alarm("body", at)


## Every open case of every agency.
func cases() -> Array[Case]:
	var out: Array[Case] = []
	for f in forces:
		out.append_array(f.book.cases)
	return out


## Nobody knows anything, nobody is on the way: for tests and the debug keys.
func amnesty() -> void:
	for c in cases():
		_end(c, false)
	for f in forces:
		f.book.files.clear()
		f.calls.clear()
		f.lost.clear()
	agencies.quiet()


## In the queue at its agency's dispatcher, the gravest first.
func _take(c: Case, wait: float) -> void:
	var list := forces[c.force].calls
	if not c.units.is_empty() or list.any(func(q: Array) -> bool: return q[0] == c):
		return
	list.append([c, wait])
	list.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Case).level > (b[0] as Case).level)


## Somebody did something: did one of ours see it? Heard it, at least?
func _done(what: String, by: int, at: Vector3, case: int, loud: float) -> void:
	if float(Memory.deed(what).grave) < 1.0:
		return
	var b := _body(by)
	if b == null or Officer.is_one(minds.victim):      # one of their own: _hit() has that
		return
	var heard: Unit = null
	for e: Array in _eyes():
		var d := (e[2] as Vector3).distance_to(b.at())
		if d < 65.0 and _sees(e, b, true) > 0.12:
			var c := _witness((e[0] as Unit).force, what, by, b, at, case, _sees(e, b, true))
			_assign(e[0], c)
			_say(e, "stop")
			return
		if d < loud * 0.7:
			heard = e[0]
	if heard != null:
		var c := heard.force.book.report({"what": what, "x": at.x, "y": at.y, "z": at.z, "case": case, "desc": {}, "car": {}}, now())
		_assign(heard, c)


## An officer saw it: what it takes for a case, and who.
func _witness(f: Force, what: String, id: int, b: Body, at: Vector3, case: int, how: float, victim: int = 0) -> Case:
	var x := {"what": what, "x": at.x, "y": at.y, "z": at.z, "case": case, "desc": Senses.made_out(Minds.worn(id), maxf(how, 0.3)), "car": _car_of(b)}
	if victim != 0:
		x.victim = victim
	var c := f.book.report(x, now())
	_spot(c, id, b)
	return c


func _hit(id: int, _zone: int, at: Vector3, by: int, amount: float, health: float, sure: bool) -> void:
	if not sure:
		return
	if Minds.is_player(id):
		if health <= 0.0:
			if int(_heat.get(id, 0)) > 0:
				_note(id, "down", 0)
			_gone(id)
		return
	if not Officer.is_one(id) or not Minds.is_player(by) or amount <= 0.0 and health > 0.0:
		return
	var b := _body(by)
	for e: Array in _eyes():
		if b != null and _sees(e, b, true) > 0.05:
			_assign(e[0], _witness((e[0] as Unit).force, "officer", by, b, at, 0, 0.6, id))
			return
	var c := agencies.whose(at).book.report({"what": "officer", "x": at.x, "y": at.y, "z": at.z, "desc": {}, "car": {}, "victim": id}, now())
	_take(c, 5.0)


## A car on rails got hit. If it is one of ours and that wasn't gentle, whoever did it has a problem.
func _rammed(r: Cars.Row) -> void:
	var u := _unit_of(r)
	if u == null:
		return
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.mode == Body.Mode.RIDE and b.spot == 0 and cars.rows.has(b.ride):
			var o: Cars.Row = cars.rows[b.ride]
			if o.at.distance_to(r.at) < 8.0 and maxf(o.fastest, o.vel.length()) > 7.0:
				_assign(u, _witness(u.force, "hit_and_run", Players.id_of(peer), b, r.at, 0, 0.8))
				return


## Somebody pulls at the door of one of ours: they are out before they can be pulled out.
func _tugged(r: Cars.Row) -> void:
	var u := _unit_of(r)
	if u == null:
		return
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.mode == Body.Mode.RIDE and b.ride == r.id:
			var c := _witness(u.force, "carjacking", Players.id_of(peer), b, r.at, 0, 0.95)
			if u.force.afloat():       # out they go, and somebody else comes for it
				_take(c, 3.0)
				return
			_assign(u, c)
			_get_out(u)
			return


func _unit_of(r: Cars.Row) -> Unit:
	for u in units:
		if u.row == r and r != null:
			return u
	return null


func _body(id: int) -> Body:
	return players.bodies.get(Players.peer_of(id)) if Minds.is_player(id) else null


func _car_of(b: Body) -> Dictionary:
	if b.mode != Body.Mode.RIDE or not cars.rows.has(b.ride):
		return {}
	var r: Cars.Row = cars.rows[b.ride]
	return {"model": r.model, "color": r.color}


## What it says on a car, for good: three letters and three digits from its number.
static func plate(car: int) -> String:
	return Dossier.plate(car)


func plate_of(b: Body) -> String:
	return plate(b.ride) if b.mode == Body.Mode.RIDE and cars.rows.has(b.ride) and Life.legible(cars.rows[b.ride]) else ""


# ----------------------------------------------------------------------------------------------------------------- looking
## Everyone who can see something: [unit, officer or null, eye, yaw].
func _eyes() -> Array:
	var out: Array = []
	for u in units:
		if u.row == null:
			continue
		if u.row.npc:
			var yaw := atan2(u.row.xf().basis.z.x, u.row.xf().basis.z.z)
			if u.state == S.POST:              # a speed trap: they look at whoever comes, from either side
				var least := Senses.FAR
				for b: Body in players.bodies.values():
					var to := b.at() - u.row.at
					if to.length() < least:
						least = to.length()
						yaw = atan2(-to.x, -to.z)
			out.append([u, null, u.row.at + Vector3.UP * 0.85, yaw])
		for o in u.crew:
			if o.body != null and not o.dead and o.body.mode != Body.Mode.DOWN:
				out.append([u, o, o.eye(), o.body.look_yaw])
	return out


## 0 .. 1, walls included. sure: they know where to look.
func _sees(e: Array, b: Body, sure: bool) -> float:
	if b.hidden():
		return 0.0
	var eye: Vector3 = e[2]
	var at := b.at() + Vector3.UP * (1.3 if b.stance == Body.Stance.STAND else 0.6)
	if b.mode == Body.Mode.RIDE:
		at = b.at() + Vector3.UP * 0.95
	elif b.mode == Body.Mode.SWIM:         # a head over the water
		at = b.at() + Vector3.UP * 1.6
	var hole := Drains.shows(eye, b)
	if hole != Vector3.INF:
		at = hole
	var light := minds._light(at)
	var o: Officer = e[1]
	if o != null and o.body.arms.lit and eye.distance_to(at) < 24.0:
		light = maxf(light, 0.8 * Senses.in_view(eye, float(e[3]), at))      # the lamp under their gun
	var how := Senses.detail(eye, at, light, Senses.air, float([1.0, 0.8, 0.55][b.stance]))
	if not sure:
		how *= Senses.in_view(eye, float(e[3]), at)
	if how < 0.04:
		return 0.0
	var skip: Array[RID] = []
	for r: Cars.Row in [(e[0] as Unit).row if e[1] == null else null, cars.rows.get(b.ride) if b.mode == Body.Mode.RIDE else null]:
		if r != null and r.car != null:
			skip.append(r.car.get_rid())
	return how if combat._wall(eye, at, skip).is_empty() else 0.0


func _watch() -> void:
	var list := _eyes()
	for k in list.size():
		var e: Array = list[k]
		if (Clock.tick_count + k) % WATCH != 0:
			continue
		var o: Officer = e[1]
		var u: Unit = e[0]
		var got := 0
		var least := INF
		for peer: int in players.bodies:
			var b: Body = players.bodies[peer]
			var id := Players.id_of(peer)
			var d := b.at().distance_to(e[2])
			var wet: bool = u.force.afloat() and Flotilla.sails(b, cars)
			if d > (Senses.FAR if not wet else Flotilla.RADAR) or b.health <= 0.0 or _jail.has(id):
				continue
			var c := u.force.book.case_of(id)
			var how := _sees(e, b, c != null and d < 45.0)
			if wet and how < 0.05:
				how = flotilla.radar(e, b)
			if how <= 0.0:
				continue
			if c != null and o != null and workwear != null and workwear.fools(o, c, id, b, how, WATCH * Clock.DT):
				continue
			if c == null:
				c = _pick_out(u.force, id, b, how, d)
				if c != null:
					_say(e, "gun_away" if c.what == "long_gun" and c.level == 1 else ("stop" if c.level < 3 else "gun"))
			if c == null:
				if u.force.afloat():
					if u.state == S.BEAT:
						flotilla.look(u, peer, b, d)
				elif o == null and u.state in [S.BEAT, S.POST]:
					stops.look(u, peer, b, d)
				continue
			_spot(c, id, b, how, d)
			if social != null and social.put_away(c, id, b, o):
				continue
			_assign(u, c)
			if d < least:
				least = d
				got = id
		if o != null:
			o.seen_for = o.seen_for + WATCH * Clock.DT if got != 0 and got == o.sees else 0.0
			o.sees = got
		else:
			u.eyes = got


## Someone they aren't after: should they be?
func _pick_out(f: Force, id: int, b: Body, how: float, d: float) -> Case:
	var says := Senses.made_out(Minds.worn(id), how)
	var car := _car_of(b)
	var tag := plate_of(b) if d < READS else ""
	var t := now()
	var gun := b.arms.armed() and (b.aiming or b.arms.raised > 0.0) and not minds._at_the_range(b.at()) and b.mode != Body.Mode.RIDE
	for c in f.book.cases:
		if f.book.recognized(c, says, car, b.at(), t, tag) or gun and c.desc.is_empty() and b.at().distance_to(c.at) < 45.0 and t - c.opened < 150.0:
			f.book.learn(c, {"desc": says, "car": car})
			return c
	if gun and d < 30.0:
		return _witness(f, "gun_out", id, b, b.at(), 0, how)
	if social != null and how > 0.12 and social.minded(id, b, d):
		return _witness(f, "long_gun", id, b, b.at(), 0, how)
	if identity != null:
		identity.seen(f, says)
	var old := f.book.on_file(says, car, tag)
	if not old.is_empty() and int(old.warrant) == 1 and b.mode == Body.Mode.RIDE:
		return null                    # a little thing: that is said through the window
	return f.book.reopen(old, b.at(), t) if not old.is_empty() else null


## In sight right now. Whoever is in the same car is in it with them.
func _spot(c: Case, id: int, b: Body, how: float = 0.0, d: float = INF) -> void:
	var t := now()
	var vel: Vector3 = (cars.rows[b.ride] as Cars.Row).vel if b.mode == Body.Mode.RIDE and cars.rows.has(b.ride) else b.velocity
	var bk := forces[c.force].book
	bk.sighted(c, id, b.at(), vel, t)
	if sewers != null:
		Drains.noticed(sewers, c, b)
	if rooms != null:
		rooms.noticed(c, b)
	_saw[id] = t
	var car := _car_of(b)
	if how > 0.0:                      # the longer they look the more they know, and what was changed is known again
		var says := Senses.made_out(Minds.worn(id), how)
		for k: String in says:
			c.desc[k] = says[k]
	if not car.is_empty():
		c.car = car
		var tag := plate_of(b)
		if d < READS and tag != "" and not c.plates.has(tag):
			c.plates.append(tag)
		for peer: int in players.bodies:
			var o: Body = players.bodies[peer]
			if o != b and o.mode == Body.Mode.RIDE and o.ride == b.ride:
				c.suspects[Players.id_of(peer)] = true
				_saw[Players.id_of(peer)] = t


# ------------------------------------------------------------------------------------------------------- what officers ask
## Whoever this officer goes for: a suspect of theirs that one of them had in sight a moment ago.
func target_of(o: Officer) -> Dictionary:
	var u: Unit = o.unit
	if u.case == null or u.state != S.OUT and not (o.posted() and o.job == Officer.Job.STAND):
		return {}
	var best := {}
	var least := 70.0
	var t := now()
	for id: int in u.case.suspects:
		var b := _body(id)
		if b == null or b.health <= 0.0 or _jail.has(id) or t - float(_saw.get(id, -99.0)) > 3.5 or Drains.stays_up(o, u.crew[0], b):
			continue
		var d := b.at().distance_to(o.body.at()) - (4.0 if o.sees == id else 0.0)
		if d < least:
			least = d
			var armed := b.arms.armed()
			var gives_up := float(_calm.get(id, 0.0)) > 0.8 or b.mode == Body.Mode.DOWN
			var shoot := not gives_up and (u.case.level >= 3 or armed and (b.aiming or b.arms.raised > 0.0))
			best = {"id": id, "body": b, "level": u.case.level, "armed": armed, "shoot": shoot}
	return best


func row_of(o: Officer) -> Dictionary:
	return (o.unit as Unit).force.row


func on_edge(o: Officer) -> bool:
	var u: Unit = o.unit
	return u.case != null and u.case.level >= 2


## Where to run after someone out of sight: along the way they were seen to take.
func trail_end(o: Officer, t: Dictionary) -> Vector3:
	var c: Case = (o.unit as Unit).case
	if o.room != null or c.den != "":      # in there they know how to get to where they saw them last
		return Drains.last(sewers, c)
	var trail: PackedVector3Array = c.trails.get(int(t.id), PackedVector3Array())
	var at := o.body.at()
	var best := -1
	var least := 9.0
	for i in range(maxi(trail.size() - 40, 0), trail.size()):
		var d := trail[i].distance_to(at)
		if d <= least:
			least = d
			best = i
	return trail[mini(best + 2, trail.size() - 1)] if best >= 0 and best < trail.size() - 1 else Drains.last(sewers, c)


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var w := residents.walks
	var out := PackedVector3Array()
	for i in w.route(w.nearest(from), w.nearest(to)):
		out.append(w.at[i])
	out.append(to)
	# Not back to where the sidewalk's next point happens to be behind us.
	while out.size() > 2 and from.distance_to(out[1]) < out[0].distance_to(out[1]):
		out.remove_at(0)
	return out


## Nobody else on the way to them?
func line_free(o: Officer, from: Vector3, dir: Vector3, b: Body) -> bool:
	var t := combat.targets.trace(from, from + dir * (b.at().distance_to(from) + 6.0), Clock.tick_count, {o.id: true})
	return t.is_empty() or Minds.is_player(int(t.id)) and _body(int(t.id)) == b


func hold(o: Officer, t: Dictionary, dt: float) -> void:
	var b: Body = t.body
	var id := int(t.id)
	if int(_held.get(id, -1)) == _step or b.mode != Body.Mode.DOWN and Vector2(b.velocity.x, b.velocity.z).length() > 1.4:
		return
	_held[id] = _step
	var case: Case = (o.unit as Unit).case
	if social != null and case != null and Minds.is_player(id) and social.small(case):
		social.check(o, id, b, case, dt * 0.5)
		return
	if not _cuff.has(id):
		_say([null, o], "cuff")
	_cuff[id] = float(_cuff.get(id, 0.0)) + dt * 0.5
	if float(_cuff[id]) >= float(row_of(o).cuff):
		_arrest(id, b, (o.unit as Unit).force)


## One of ours has had enough of somebody.
func catch_at(o: Officer, what: String, id: int, b: Body) -> void:
	var u: Unit = o.unit
	_assign(u, _witness(u.force, what, id, b, b.at(), 0, 1.0))


func tackle(o: Officer, t: Dictionary) -> void:
	var to: Vector3 = ((t.body as Body).at() - o.body.at()) * Vector3(1, 0, 1)
	combat.knock(int(t.id), to.normalized() * 2.4 + Vector3.UP * 0.8, 0.35)


## Beside the car somebody sits in: the door is open, and out they come.
func at_door(o: Officer, t: Dictionary, dt: float) -> void:
	var b: Body = t.body
	var id := int(t.id)
	if b.velocity.length() > 1.5 or int(_held.get(id, -1)) == _step:
		return
	_held[id] = _step
	if not _cuff.has(id):
		_say([null, o], "out")
	_cuff[id] = float(_cuff.get(id, 0.0)) + dt * 0.5
	if float(_cuff[id]) > 1.4:
		_cuff[id] = 0.05
		var push := (o.body.at() - b.at()) * Vector3(1, 0, 1)
		b.fall(push.normalized() * 1.6 + Vector3.UP * 0.6, 1.6)


func _arrest(id: int, b: Body, f: Force) -> void:
	var sum := 0
	var peer := Players.peer_of(id)
	var c := f.book.case_of(id)
	if identity != null:
		identity.caught(id)
	var before := f.book.forget(Minds.worn(id), Clock.game_s) - 1
	if c != null:
		sum = mini(int(f.book.by_level("fine", c.level) * (1.0 + 0.5 * mini(before, 4))), Wallet.has(peer))
	if sum > 0:
		Wallet.change(peer, -sum, &"fine")
	if cash != null:                       # the rest is evidence
		sum += int(cash.busted(peer))
	searched.emit(id, b.arms.carried.slice(1).filter(func(g: Dictionary) -> bool: return not g.is_empty()).duplicate(true), c.level if c != null else 0)
	for i in range(1, b.arms.carried.size()):
		b.arms.carried[i] = {}
	b.arms.cur = 0
	if loads != null:                      # what they had on them, and in the car they came in
		var bag: RefCounted = loads.number(b.slung - 1) if b.slung != 0 else null
		b.slung = 0
		if bag != null:
			loads.destroy(bag, "seized")
		var l: RefCounted = loads.held(peer)
		if l != null:
			Events.post(&"load_seized", [l.id, 0])
			loads.destroy(l, "seized")
		for r: Cars.Row in cars.near_:
			if c != null and loads.manifest.has(r.id) and r.at.distance_to(b.at()) < 30.0 and c.car == {"model": r.model, "color": r.color}:
				stops.seize(r.id)
	if combat.wounds.has(id):
		var w: Combat.Wounds = combat.wounds[id]
		w.mend()
		w.safe = true
	b.fall(Vector3.ZERO, JAIL + 1.0)
	_jail[id] = JAIL
	_out_of[id] = f.n
	_note(id, "arrested", sum)
	_clean(id)


## Caught is caught: no agency wants anything from them any more, not for what it has on file either.
func _clean(id: int) -> void:
	_gone(id)
	var looks := Minds.worn(id).duplicate()
	looks.face = int(Clothes.look(id).says.face)      # a mask comes off in there
	for c in cases():
		if c.suspects.is_empty() and Book.fits(c.desc, c.car, looks, {}) >= Book.FIT:
			c.why = "caught"
			_end(c, false)
	for f in forces:
		f.book.absolve(looks)
	_tell_heat()


## Out of every case: caught, down, or left the game.
func _gone(id: int) -> void:
	_cuff.erase(id)
	for c in cases():
		if c.suspects.erase(id) and c.suspects.is_empty():
			c.why = "caught"
			_end(c, false)
	_tell_heat()


func _note(id: int, what: String, sum: int) -> void:
	Net.calls.send(&"police_note", [what, sum], Players.peer_of(id))


func _say(e: Array, what: String) -> void:
	var o: Officer = e[1]
	if o != null and o.body == null and (o.unit as Unit) != null and (o.unit as Unit).force.afloat():
		flotilla.hail(o.unit, what)
		return
	if o == null or o.body == null:
		return
	var key := "%d %s" % [o.id, what]
	if Clock.tick_count < int(_said.get(key, 0)):
		return
	_said[key] = Clock.tick_count + 9 * Clock.TICK_HZ
	var list: Array = _lines[what]
	var text := String(list[randi() % list.size()])
	Net.calls.send(&"line", [o.id, text, 1.4 + text.length() * 0.05])


# ------------------------------------------------------------------------------------------------------------- every tick
func _tick(dt: float) -> void:
	if not is_inside_tree():           # the world closed during this very tick
		return
	if Game.state == null or players.world == null:
		return
	var t0 := Cost.begin()
	var t := now()
	_watch()
	if rooms != null:
		rooms.people.step()
	for id: int in _cuff.keys():
		if _step - int(_held.get(id, -99)) > LET_GO:
			_cuff[id] = float(_cuff[id]) - dt * 1.5
			if float(_cuff[id]) <= 0.0:
				_cuff.erase(id)
				_held.erase(id)
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		var id := Players.id_of(peer)
		var quiet := not b.arms.armed() and Vector2(b.velocity.x, b.velocity.z).length() < 0.4 and b.mode == Body.Mode.GROUND
		if quiet:
			_calm[id] = float(_calm.get(id, 0.0)) + dt
		elif b.mode == Body.Mode.RIDE and b.velocity.length() < 0.5 and not b.aiming:
			_calm[id] = float(_calm.get(id, 0.0)) + dt * 0.4      # hands on the wheel: it takes a moment longer to believe
		elif b.arms.armed() or not b.mode in [Body.Mode.DOWN, Body.Mode.RISE]:      # on the ground is no reason to start shooting again
			_calm[id] = 0.0
	for id: int in _jail.keys():
		_jail[id] = float(_jail[id]) - dt
		if float(_jail[id]) <= 0.0:
			_jail.erase(id)
			_let_out(id)
	for f in forces:
		for q: Array in f.calls.duplicate():      # sending one takes it off the list
			var c: Case = q[0]
			q[1] = float(q[1]) - dt
			if c.state == Book.State.CLOSED or float(q[1]) <= 0.0 and _send(c, int(f.book.by_level("cars", c.level))):
				f.calls.erase(q)
	var where := {}
	for peer: int in players.bodies:
		where[Players.id_of(peer)] = (players.bodies[peer] as Body).at()
	if Clock.tick_count % 8 == 0:
		agencies.step(t, Clock.game_s)
	for c in cases():
		var bk := forces[c.force].book
		# A second car for something that grew, more when it goes on.
		if not c.units.is_empty() and Clock.tick_count % 60 == 0:
			_send(c, int(bk.by_level("more" if c.state == Book.State.CHASE and t - c.here > 10.0 and c.here >= 0.0 else "cars", c.level)))
		if bk.step(c, t, where):
			if c.why == "lost":
				for id: int in c.suspects:
					_note(id, "lost", 0)
			_end(c, true)
	for u in units:
		_unit(u, dt)
	pursuit.tick(dt)
	for k in range(_fallen.size() - 1, -1, -1):
		var f: Array = _fallen[k]
		f[2] = float(f[2]) + dt
		if float(f[2]) > 60.0 and _off((f[1] as Body).at()) > FAR:
			_fallen.remove_at(k)
			players.strays.erase(int(f[0]))
			Game.people.drop(int(f[0]))
			(f[1] as Node).queue_free()
	if Clock.tick_count % 5 == 0:
		_tell_heat()
	if Clock.tick_count % Radio.EVERY == 0:
		radio.tick()
		_tell_mates()
		for peer: int in players.bodies:
			_tell_knows(peer)
	if Clock.tick_count % 15 == 0:
		for peer: int in players.bodies:
			Net.quick.send(&"wanted", _about(peer), peer)
	if Clock.tick_count % 1800 == 0:
		for f in forces:
			f.book.tidy(Clock.game_s)
	if Clock.tick_count % 2 == 0:
		for u in units:
			for o in u.crew:
				if o.body != null:
					_tell(o.id, o.body, o.said)
		for f: Array in _fallen:
			_tell(int(f[0]), f[1], f[3])
	Cost.end(&"police", t0)


func _tell_heat() -> void:
	for peer: int in players.bodies:
		var id := Players.id_of(peer)
		var b: Body = players.bodies[peer]
		var looks := Minds.worn(id)
		var car := _car_of(b)
		var tag := plate_of(b)
		var was: Array = _heats.get_or_add(id, [])
		was.resize(forces.size())
		var most := 0
		for f in forces:
			var h := f.book.heat(id, looks, car, tag)
			most = maxi(most, h)
			if h != (int(was[f.n]) if was[f.n] != null else 0):
				Events.post(&"heat_changed", [peer, f.n, h])
			was[f.n] = h
		if most != int(_heat.get(id, 0)):
			_heat[id] = most
			Net.calls.send(&"heat", most, peer)


## What each agency that is after them goes by, the worst first: the words of its case and which of those still fit what they
## wear and drive now, what it is about, and what would help.
func about(peer: int) -> Array:
	var id := Players.id_of(peer)
	var out: Array = []
	if int(_heat.get(id, 0)) == 0:
		return out
	var b: Body = players.bodies[peer]
	var looks := Minds.worn(id)
	var car := _car_of(b)
	var tag := plate_of(b)
	for f in forces:
		var c := f.book.worst_for(id, looks, car, tag)
		if c == null:
			continue
		var list: Array = []
		for k: String in ["face", "top", "pants", "blood", "dye", "hat", "mask", "bag", "build", "hair", "beard"]:
			if not c.desc.has(k) or k == "build" and c.desc[k] == "average" or k in ["hat", "mask"] and c.desc[k] == "" or k == "beard" and not bool(c.desc[k]):
				continue
			var t: String = {"face": "your face", "top": "%s", "pants": "%s", "blood": "blood on you", "dye": "red dye on you", "hat": "%s", "mask": "%s", "build": "%s", "hair": "%s hair", "beard": "beard", "bag": "%s"}[k]
			var w := Memory.wearing(c.desc).trim_prefix("a ").trim_prefix("an ") if k == "top" else String(c.desc[k]) if k != "face" and k != "beard" else ""
			list.append([t % w if t.contains("%s") else t, looks.get(k) == c.desc[k] and (k != "top" or not c.desc.has("coat") or looks.get("coat") == c.desc.coat), k])
		if not c.car.is_empty():
			list.append([Radio.car_words(c.car), c.car == car, "car"])
		if not c.plates.is_empty():
			list.append(["plate " + String(c.plates[-1]), c.plates.has(tag), "plate"])
		var what := String((_lines.radio_words as Dictionary).get(c.what, c.what.replace("_", " ")))
		out.append([String(f.row.short), c.level, list, what if c.from == "" else "%s, from %s" % [what, c.from], _helps(f, c, id, b, car, tag), c.desc.get("face", 0) == int(Clothes.look(id).says.face)])
	out.sort_custom(func(x: Array, y: Array) -> bool: return int(x[1]) > int(y[1]))
	return out


## One thing that would shake them, the best there is.
func _helps(f: Force, c: Case, id: int, b: Body, car: Dictionary, tag: String) -> String:
	if not c.suspects.has(id):         # they don't know us, we only look like it
		if not car.is_empty() and (c.car == car or c.plates.has(tag)):
			return "get out of that car"
		return "look different" if c.desc.has("face") else "hide your face and lose the jacket"
	if f.book.by_level("past", c.level) < 5000.0 and forces.size() > 1 and c.state == Book.State.CHASE and c.out != Vector3.INF:
		return "%s more and they turn back" % Radio.feet(maxf(f.book.by_level("past", c.level) - c.last.distance_to(c.out), 0.0))
	if now() - float(_saw.get(id, -99.0)) < 2.5:
		return "get out of sight"
	if not car.is_empty() and (c.car == car or c.plates.has(tag)):
		return "leave the car, then the area"
	var d := b.at().distance_to(c.last)
	if d < f.book.by_level("search", c.level):
		return "get away from where they look"
	return "stay out of sight"


func _tell_knows(peer: int) -> void:
	var now := about(peer)
	if now != _told.get(peer, []):
		_told[peer] = now
		Net.calls.send(&"knows", now, peer)


## Everyone hears how the rest of the crew is doing. For now that is everyone in the world (src/crew/crew.gd).
func _tell_mates() -> void:
	if players.bodies.size() < 2 and _told_mates.is_empty():
		return
	for peer: int in players.bodies:
		var x := {}
		for o: int in players.bodies:
			if o != peer and heat_of(o) > 0:
				x[o] = heat_of(o)
		if x != _told_mates.get(peer, {}):
			_told_mates[peer] = x
			Net.calls.send(&"mates_heat", x, peer)


## The case that counts for what they are shown: the worst, and of two alike the one that saw them last.
func _case_for(id: int) -> Case:
	var best: Case = null
	var b := _body(id)
	if b == null:
		return null
	var looks := Minds.worn(id)
	var car := _car_of(b)
	var tag := plate_of(b)
	for f in forces:
		var c := f.book.worst_for(id, looks, car, tag)
		if c != null and (best == null or c.level > best.level or c.level == best.level and c.seen > best.seen):
			best = c
	return best


func heat_of(peer: int) -> int:
	return int(_heat.get(Players.id_of(peer), 0))


## 12 bytes: heat and whether they are in sight, cuffs 0 .. 1, how much of the search is left 0 .. 1, radius, x and z of where
## they look.
static func pack(h: int, seen: bool, at: Vector3, r: float, cuff: float, left: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(12)
	b[0] = h | int(seen) << 3
	b[1] = roundi(clampf(cuff, 0.0, 1.0) * 255.0)
	b[2] = roundi(clampf(left, 0.0, 1.0) * 255.0)
	b[3] = clampi(roundi(r / 4.0), 0, 255)
	b.encode_float(4, at.x)
	b.encode_float(8, at.z)
	return b


func _about(peer: int) -> PackedByteArray:
	var id := Players.id_of(peer)
	var h := int(_heat.get(id, 0))
	var c := _case_for(id) if h > 0 else null
	if c == null:
		return pack(h, false, Vector3.ZERO, 0.0, 0.0, 0.0)
	var t := now()
	var f := forces[c.force]
	return pack(h, t - float(_saw.get(id, -99.0)) < 2.5, c.last, f.book.by_level("search", c.level), float(_cuff.get(id, 0.0)) / float(f.row.cuff),
		clampf(1.0 - (t - c.seen) / f.book.by_level("lose", c.level), 0.0, 1.0) if c.seen >= 0.0 else 1.0)


func _wanted(_from: int, b: PackedByteArray) -> void:
	if b.size() == 12:
		me = {"heat": b[0] & 7, "seen": b[0] & 8 != 0, "x": b.decode_float(4), "z": b.decode_float(8), "r": b[3] * 4.0, "cuff": b[1] / 255.0, "left": b[2] / 255.0}
		told.emit()


## The door of the station closes behind them.
func _let_out(id: int) -> void:
	if combat.wounds.has(id):
		(combat.wounds[id] as Combat.Wounds).safe = false
	var b := _body(id)
	if b == null:
		return
	if b.mode == Body.Mode.DOWN or b.mode == Body.Mode.RISE:
		b.rise()
	b.velocity = Vector3.ZERO
	var f := forces[int(_out_of.get(id, 0))]
	if f.door == Vector3.INF:          # no cells of their own: the city lends them one
		f = forces[0]
	_out_of.erase(id)
	b.put((f.door if f.door != Vector3.INF else b.at()) + Vector3.UP * 0.1)
	b.yaw = wrapf(f.door_yaw + PI, -PI, PI)      # with the door behind them
	if combat.wounds.has(id):
		(combat.wounds[id] as Combat.Wounds).mend()
	_clean(id)                         # whoever called it in while they were inside is too late
	_note(id, "out", roundi(rad_to_deg(b.yaw)))      # which way they look then
	freed.emit(id)


## m from the closest player.
func _off(at: Vector3) -> float:
	var d := INF
	for b: Body in players.bodies.values():
		d = minf(d, b.at().distance_to(at))
	return d


# ---------------------------------------------------------------------------------------------------------------- dispatch
## Sends the closest cars that are free until `n` are on it. False: there is none at all.
func _send(c: Case, n: int) -> bool:
	while c.units.size() < n:
		var best: Unit = null
		var least := INF
		for u in units:
			if u.force.n != c.force or not _free(u):
				continue
			var d := _seconds(u, c.last)
			if d < least:
				least = d
				best = u
		if best == null and c.units.is_empty() and c.level >= 2:      # nobody left: whoever else is about
			agencies.ask_for_help(c, now())
		if best == null:
			break
		_assign(best, c)
	return not c.units.is_empty()


func _free(u: Unit) -> bool:
	return u.row != null and u.case == null and u.state in [S.BEAT, S.BACK, S.POST]


## Has an agency a car to spare within so many m?
func free_near(f: Force, at: Vector3, far: float) -> bool:
	return units.any(func(u: Unit) -> bool: return u.force == f and _free(u) and u.row.at.distance_to(at) < far)


## How long a car would take, on the streets.
func _seconds(u: Unit, to: Vector3) -> float:
	if u.row.trip == null:
		return u.row.at.distance_to(to) / 12.0 + 10.0
	var end := _lane_near(to, false)
	var t: Town.Traffic.Trip = u.row.trip
	var from: Ways.Piece = t.piece.to if t.piece.turn else (t.turn.to if t.cleared and t.turn != null else t.piece)      # it is going round that corner now
	if end.is_empty() or from == null:
		return INF
	if end[0] == from and from == t.piece and float(end[1]) < t.s + 4.0:      # just behind it: it has to come back down the other side
		end = _lane_near(to, true, from)
		if end.is_empty():
			return INF
	var sum := 0.0
	for l in _way(from, (end[0] as Ways.Piece).lane):
		var p: Ways.Piece = town.traffic.ways.by_lane.get(l)
		if p != null:
			sum += p.length / (p.speed * 1.5) + 1.5
	return sum if sum > 0.0 else 400.0


func _assign(u: Unit, c: Case) -> void:
	if u.case == c or u.row == null or u.case != null and (u.case.level > c.level or u.case.level == c.level and u.case.state == Book.State.CHASE):
		return
	if u.case != null:
		u.case.units.erase(u)
	u.case = c
	u.sent = now()
	c.units.append(u)
	stats.sent = int(stats.sent) + 1
	var list := u.force.calls
	for k in range(list.size() - 1, -1, -1):
		if list[k][0] == c and c.units.size() >= int(u.force.book.by_level("cars", c.level)):
			list.remove_at(k)
	if u.stop != null and u.case != null and u.case.level > 1:      # something worse than a ticket
		stops.over(u)
		_go(u, S.BACK)
	elif u.state in [S.BEAT, S.POST]:
		_go(u, S.RESPOND)
	elif u.state == S.HOLD:
		pursuit.done(u)
	elif u.state == S.BACK:
		_go(u, S.OUT)


func _end(c: Case, keep: bool) -> void:
	for u: Unit in c.units:
		u.case = null
		if u.state in [S.OUT, S.STOP]:
			_go(u, S.BACK)
		elif u.state == S.HOLD:
			pursuit.done(u)
		elif u.state in [S.RESPOND, S.CHASE]:
			_drive_on(u)
	c.units.clear()
	forces[c.force].book.close(c, keep, Clock.game_s)


func _go(u: Unit, s: S) -> void:
	u.still = 0.0
	u.state = s
	u.t = 0.0
	u.to = Vector3.INF
	u.ask = 0.0
	u.there = false
	if u.row != null:
		var on := 0
		if s in [S.PULL, S.HOLD]:
			on = 96 if s == S.PULL else 64
		elif s in [S.RESPOND, S.CHASE]:
			on = 96 if u.case != null and (u.case.level >= 2 or s == S.CHASE) else 64
		elif s in [S.STOP, S.OUT]:
			on = 64
		u.row.windows = u.row.windows & ~Cars.BEACON | on
	if s == S.BACK:
		for o in u.crew:
			o.job = Officer.Job.BACK
			o.goal = Vector3.INF


# ------------------------------------------------------------------------------------------------------------------ units
func _man(u: Unit, r: Cars.Row) -> bool:
	if r == null:
		return false
	u.row = r
	u.id = r.id
	r.mate = true
	r.keep = true
	u.crew.clear()
	for s in 2:
		var o := Officer.new()
		o.police = self
		o.unit = u
		o.seat = s
		o.id = Officer.id_of(r.id, s)
		u.crew.append(o)
		combat.softer[o.id] = float(u.force.row.harm)
	_go(u, S.BEAT)
	return true


## The nearest parking place.
func _curb(at: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var least := 60.0
	for p: Dictionary in players.spots.data.get("parking", []):
		var d := Vector2(float(p.x) - at.x, float(p.z) - at.z).length()
		if d < least:
			least = d
			best = p
	return best


## A car of another agency, at its curb. Like the traffic it is not in the save.
func _man_post(u: Unit) -> void:
	var at := Vector3(float(u.post.x), float(u.post.y), float(u.post.z))
	for o: Cars.Row in cars.rows.values():     # their place
		if o.at.distance_to(at) < 5.5 and o.trip == null and o.riders.is_empty() and not o.keep:
			cars.remove(o.id)
	var r := Cars.Row.new()
	r.id = Game.state.ids.mint(Officer.Ids.Kind.CAR)
	r.model = String(u.force.row.car)
	r.color = int(u.force.row.color)
	r.at = at + Vector3.UP * float(Models.row(r.model).shape.ride)
	r.q = Quaternion(Vector3.UP, float(u.post.yaw))
	r.npc = true
	cars.take_in(r)
	_man(u, r)
	_go(u, S.POST)


## Off to where it belongs, and once nobody looks, parked there.
func _to_post(u: Unit) -> void:
	var at := Vector3(float(u.post.x), float(u.post.y), float(u.post.z))
	if _off(u.row.at) > 70.0 and _off(at) > 70.0:
		town.release(u.row)
		town.wrecks.erase(u.row)
		u.row.pilot = null
		cars.put(u.row, at + Vector3.UP * float(Models.row(u.row.model).shape.ride), Quaternion(Vector3.UP, float(u.post.yaw)))
		u.row.npc = true
		_go(u, S.POST)
		return
	var t: Town.Traffic.Trip = u.row.trip
	if t == null:
		_off_rails(u)
	elif t.duty != 1 or t.path.is_empty() or t.piece.lane == t.path[-1]:
		if u.t < 4.0 or not _route(u, at, 1):
			town.traffic.send(t, 1, PackedInt32Array())
		t.goal = -1.0


func _on_beat(u: Unit) -> Ways.Piece:
	var beats := u.force.beats
	if not u.post.is_empty() or (u.force.row.beats as Array).is_empty():
		return null
	if not beats.has(u.beat):
		var b: Array = u.force.row.beats[u.beat]
		var g := town.graph
		beats[u.beat] = town.traffic.ways.lanes.filter(func(p: Ways.Piece) -> bool:
			var at: Vector3 = p.at(p.length * 0.5)[0]
			return p.length > 30.0 and not p.ends and u.force.has_turf(String(g.edges[int(g.lanes[p.lane].edge)].juris)) and at.x > float(b[1]) and at.z > float(b[2]) and at.x < float(b[3]) and at.z < float(b[4]))
	var list: Array = beats[u.beat]
	return list[dice.randi() % list.size()] if not list.is_empty() else null


func _lane_near(at: Vector3, _other: bool, but: Ways.Piece = null) -> Array:
	return town.ways().closest(at, but)


func _way(from: Ways.Piece, to: int) -> PackedInt32Array:
	return town.ways().way(from, to)


## The way from where it is on the rails to a spot. False = none.
func _route(u: Unit, to: Vector3, duty: int) -> bool:
	var t: Town.Traffic.Trip = u.row.trip
	var head := PackedInt32Array()
	var from: Ways.Piece = t.piece
	if t.piece.turn:
		from = t.piece.to
	elif t.cleared and t.turn != null:
		head.append(t.piece.lane)
		from = t.turn.to
	var end := _lane_near(to, false)
	if end.is_empty() or from == null:
		return false
	for n in 2:
		var p: Ways.Piece = end[0]
		if p == from and head.is_empty() and not t.piece.turn and float(end[1]) < t.s + 4.0:
			end = _lane_near(to, true, p)       # just behind us: from the other side
			if end.is_empty():
				return false
			continue
		var way := _way(from, p.lane)
		if not way.is_empty():
			head.append_array(way)
			u.to = to
			u.there = false
			town.traffic.send(t, duty, head, float(end[1]))
			return true
		end = _lane_near(to, true, p)
		if end.is_empty():
			return false
	return false


func _unit(u: Unit, dt: float) -> void:
	u.t += dt
	u.ask -= dt
	if u.row != null and not cars.rows.has(u.id):
		_lose(u)
	if u.force.afloat():
		flotilla.run(u, dt)
		return
	if u.state == S.LOST:
		if not u.post.is_empty():
			if u.t > u.force.wait(now()) and _off(Vector3(float(u.post.x), float(u.post.y), float(u.post.z))) > 90.0:
				_man_post(u)
			return
		var h := u.force.home
		if u.ask <= 0.0 and not h.is_empty() and not _off_shift(u) and (u.off or u.t > u.force.wait(now())):
			u.ask = 2.0
			if _man(u, town.send_out(String(u.force.row.car), h[0], float(h[1]), 90.0, int(u.force.row.color))):
				u.off = false
		return
	for o in u.crew:
		if not o.dead and o.body != null and (o.body.stun >= Body.OUT or combat.is_down(o.id)):
			o.dead = true
			_killed(u, o)
			_fallen.append([o.id, o.body, 0.0, o.said])
			o.body = null
	if u.crew.all(func(o: Officer) -> bool: return o.dead):
		_lose(u)
		return
	if not u.row.riders.is_empty() and u.row.riders.has(0) and u.state in [S.OUT, S.BACK, S.STOP, S.PULL, S.HOLD] and u.crew.any(func(o: Officer) -> bool: return o.body != null):
		_robbed(u)
	match u.state:
		S.BEAT:
			if u.ask <= 0.0 and not u.post.is_empty():
				u.ask = 1.0
				_to_post(u)
			elif u.row.trip == null:
				_off_rails(u)
			elif u.ask <= 0.0:
				u.ask = 1.0
				var t: Town.Traffic.Trip = u.row.trip
				if _off_shift(u) and _off(u.row.at) > 180.0:
					_go_home(u)
				elif t.duty != 1 or t.path.is_empty() or t.piece.lane == t.path[-1]:
					var p := _on_beat(u)
					if p == null or not _route(u, p.at(p.length * 0.5)[0], 1):
						town.traffic.send(t, 1, PackedInt32Array())
					t.goal = -1.0
		S.POST:
			if u.row.vel.length() > 1.5:       # something ran into it
				_drive_on(u)
		S.RESPOND: _respond(u)
		S.CHASE: _chase(u, dt)
		S.STOP:
			if u.row.car == null and u.t < 3.0:
				return
			if u.row.vel.length() < 0.6 and u.t > 0.35 or u.t > 6.0:
				_get_out(u)
		S.OUT: _out(u)
		S.PULL: stops.run(u, dt)
		S.HOLD: pursuit.hold(u, dt)
		S.BACK: _back(u)


## More cars out by day than by night.
func _off_shift(u: Unit) -> bool:
	var n := int(u.force.row.units)
	return u.post.is_empty() and u.nr > maxi(u.force.on_duty(n, fmod(Clock.game_s, 86400.0) / 3600.0) - u.force.thin(n), 1)


## One of theirs won't come back: until somebody has been hired there are fewer cars out.
func _killed(u: Unit, o: Officer) -> void:
	u.force.short.append(Clock.game_s + float(Agencies.Folk.life().police.days) * Memory.DAY)
	lost_one.emit(o.id, o.body.at(), u.force)


## The end of a shift. Nobody is around to see it leave.
func _go_home(u: Unit) -> void:
	var id := u.id
	u.row.keep = false
	u.row = null
	u.id = 0
	u.off = true
	cars.remove(id)
	_go(u, S.LOST)


## Hit, or just out of the curb: town's driver sees to it that it gets back on the road.
func _off_rails(u: Unit) -> void:
	if u.row.pilot is Driver and not (u.row.pilot as Driver).gave_up:
		return
	if u.row.pilot is Driver and _off(u.row.at) > FAR:
		cars.remove(u.id)
		_lose(u)
		u.t = float(u.force.row.crew_back) * 0.6
	elif not u.row.pilot is Driver:
		_drive_on(u)


func _respond(u: Unit) -> void:
	var c := u.case
	var who := _nearest_suspect(u)
	if who != null and who.mode == Body.Mode.RIDE and not Flotilla.sails(who, cars):
		var v := who.velocity.length()
		var d := who.at().distance_to(u.row.at)
		if d < 60.0 and (u.eyes != 0 or d < 25.0 or u.row.trip == null) and v > 2.0:
			_go(u, S.CHASE)
			return
	if u.row.trip == null:
		if u.row.at.distance_to(c.last) < 45.0:
			_stop(u)
		else:
			_off_rails(u)
		return
	if u.there or who != null and who.at().distance_to(u.row.at) < 24.0 or who == null and Vector2(u.row.at.x - c.last.x, u.row.at.z - c.last.z).length() < 16.0:
		_stop(u)
		return
	u.still = u.still + Clock.DT if u.row.trip.v < 0.6 else 0.0
	if u.still > 5.0 and u.row.at.distance_to(c.last) < 90.0:      # the street is blocked: on foot from here
		_stop(u)
		return
	if u.still > 9.0:                  # or round it, off the rails
		u.still = 0.0
		town.derail(u.row)
		return
	if u.ask <= 0.0:
		u.ask = 1.5
		if u.to == Vector3.INF or u.to.distance_to(c.last) > 18.0:
			if not _route(u, c.last, 2) and u.t > 20.0:
				_end_for(u)


func _end_for(u: Unit) -> void:
	if u.case != null:
		u.case.units.erase(u)
		u.case = null
	_go(u, S.BEAT)


## A suspect who was in sight a moment ago, the nearest.
func _nearest_suspect(u: Unit) -> Body:
	var best: Body = null
	var least := 90.0
	for id: int in u.case.suspects:
		var b := _body(id)
		if b != null and now() - float(_saw.get(id, -99.0)) < 3.0 and b.at().distance_to(u.row.at) < least:
			least = b.at().distance_to(u.row.at)
			best = b
	return best


func _chaser(u: Unit) -> Chaser:
	town.release(u.row)
	town.wrecks.erase(u.row)
	if u.chaser == null or u.row.pilot != u.chaser:
		u.chaser = Chaser.new()
		u.chaser.setup(cars.world)
		u.chaser.walkers = _on_foot
		u.row.pilot = u.chaser
	return u.chaser


## Where everyone is who could get under a police car.
func _on_foot() -> Array:
	var out: Array = []
	for b: Body in players.everyone().values():
		if b.mode != Body.Mode.RIDE:
			out.append(b.at())
	return out


func _stop(u: Unit) -> void:
	_chaser(u).halt = true
	_go(u, S.STOP)


func _chase(u: Unit, _dt: float) -> void:
	var c := u.case
	if u.row.car == null and u.t > 2.0:    # left so far behind that nobody sees it: back on the rails, and round another way
		_drive_on(u)
		return
	var x := _chaser(u)
	x.halt = false
	var b := _nearest_suspect(u)
	var id := 0
	for s: int in c.suspects:
		if b != null and _body(s) == b:
			id = s
	x.lead = Vector3.INF
	if b != null and Flotilla.sails(b, cars):      # that is as far as a car goes
		_stop(u)
		return
	if b != null:
		var d := b.at().distance_to(u.row.at)
		var v := b.velocity.length()
		if b.mode != Body.Mode.RIDE:
			if d < 32.0:
				_stop(u)
				return
		elif v < 1.0 and d < 20.0 and u.t > 1.5:
			_stop(u)
			return
		if b.mode == Body.Mode.RIDE and now() - float(_saw.get(id, -99.0)) < 1.0 and (u.eyes == id or d < 60.0):      # or the car in front has them, and says so
			x.prey = cars.rows.get(b.ride)
			x.lead = b.at()
			x.lead_v = b.velocity
	if u.ask <= 0.0 and x._back <= 0.0:
		u.ask = 0.4
		var trail: PackedVector3Array = PackedVector3Array()
		for s: int in c.trails:
			if id == 0 or s == id:
				trail = c.trails[s]
		if x.lead == Vector3.INF or x.lead.distance_to(u.row.at) > 24.0:
			x.follow(trail, u.row.at)
	if x.tries >= 4 or b == null and (x.pilot.done or now() - c.seen > 9.0) and u.t > 2.0:
		if u.row.at.distance_to(c.last) < 30.0:
			_stop(u)
		else:
			_drive_on(u)


## Back into the traffic, on the way to wherever they are needed now.
func _drive_on(u: Unit) -> void:
	if u.force.afloat():
		_go(u, S.RESPOND if u.case != null else S.BEAT)
		return
	u.row.npc = true
	u.row.mate = u.crew.size() > 1 and not u.crew[1].dead and not u.crew[0].dead
	_go(u, S.RESPOND if u.case != null else S.BEAT)
	if u.row.trip != null:
		return
	if _off(u.row.at) > 95.0:              # nobody sees it: straight onto the lane
		var on := _lane_near(u.row.at, false)
		if not on.is_empty() and town.back_on(u.row, on[0], float(on[1])):
			return
	town.set_off(u.row)


func _get_out(u: Unit) -> void:
	_go(u, S.OUT)
	town.release(u.row)
	town.wrecks.erase(u.row)
	u.row.pilot = null
	if u.row.car != null:
		u.row.car.park()
		u.row.car.driven = false
	if u.case != null and u.case.here < 0.0:
		u.case.here = now()
		stats.response = u.case.here - u.case.opened
	u.sat = _off(u.row.at) > NEAR
	if not u.sat:
		_doors(u)


## On their feet, each beside their own door.
func _doors(u: Unit) -> void:
	u.sat = false
	u.row.npc = false
	u.row.mate = false
	for o in u.crew:
		if o.dead or o.body != null:
			continue
		var seat: Dictionary = Models.seats(u.row.model)[o.seat]
		var side := Basis(u.row.q) * Vector3(float(seat.side), 0, 0)
		var at := u.row.xf() * (seat.out as Vector3) + side * 0.25 + Vector3.UP * 0.25
		var b := Body.new()
		b.world = players.world
		b.spots = players.spots
		players.world.add_child(b)
		b.put(at)
		b.yaw = atan2(-side.x, -side.z)
		b.look_yaw = b.yaw
		b.arms.take(String(u.force.row.sidearm), -1, 60, Kit.with(String(u.force.row.sidearm), PackedByteArray(), "side", "light"))
		b.drain = sewers
		o.body = b
		o.job = Officer.Job.STAND
		o.goal = Vector3.INF
		o.wait = 0.2
		o.sees = 0
		o.seen_for = 0.0
		players.strays[o.id] = b
		_tell(o.id, b, o.said)


func _out(u: Unit) -> void:
	var c := u.case
	if c == null:
		_go(u, S.BACK)
		return
	if u.sat:                              # nobody around: they look, ask, and leave
		if _off(u.row.at) < NEAR:
			_doors(u)
		elif u.ask <= 0.0:
			u.ask = 4.0
			_ask_around(c, u.row.at)
		return
	# They got into a car and left?
	var b := _nearest_suspect(u)
	if b != null and b.mode == Body.Mode.RIDE and not Flotilla.sails(b, cars) and b.velocity.length() > 5.0 and b.at().distance_to(u.row.at) > 12.0 and u.t > 1.0:
		_go(u, S.BACK)
		return
	if b == null and c.state == Book.State.SEARCH and u.row.at.distance_to(c.last) > 75.0:
		_go(u, S.BACK)                     # that is a drive away
		return
	for o in u.crew:
		if o.body == null or not target_of(o).is_empty():
			continue
		var at := o.body.at()
		if o.job == Officer.Job.ASK and o.goal != Vector3.INF:
			if at.distance_to(o.goal) < 2.4:
				_talk(o, c)
				continue
		var there := o.goal == Vector3.INF or ((o.goal - at) * Vector3(1, 0, 1)).length() < 1.8 and absf(o.goal.y - at.y) < 1.6 and (sewers == null or sewers.at(o.goal) == sewers.at(at))
		var gone_under := not o.below and sewers != null and sewers.at(Drains.last(sewers, c)) >= 0      # that changes things
		if there and o.wait <= 0.0 or o.wait < -16.0 or gone_under:
			_next_thing(o, u, c, at)


func _next_thing(o: Officer, u: Unit, c: Case, at: Vector3) -> void:
	o.wait = dice.randf_range(0.6, 1.8)
	o.face = Vector3.INF
	var first: bool = o.seat == 0 or u.crew[0].dead or u.crew[0].body == null
	if skylights != null and skylights.arrived(o, c, at):
		o.goal = at
		return
	if hideouts != null and hideouts.arrived(o, c, at):
		o.goal = at
		return
	var peek: Vector3 = hideouts.next(o, c, at, dice) if hideouts != null and c.den == "" and o.room == null and not o.below else Vector3.INF      # in a building: rooms.search
	if peek != Vector3.INF:
		o.below = false
		o.job = Officer.Job.FOLLOW
		o.goal = peek
		return
	var in_there := rooms.search(o, c, at, first) if rooms != null and c.hole.is_empty() else Vector3.INF
	if in_there != Vector3.INF:
		o.below = false
		if o.goal != Vector3.INF and o.goal.distance_to(in_there) < 0.5:
			o.wait = 3.0                   # at the back door: they stay
		o.job = Officer.Job.FOLLOW if o.room == null else Officer.Job.GO
		o.goal = in_there
		if dice.randf() < 0.2:
			_say([null, o], "search" if o.room == null else "clear")
		return
	var below := Drains.search(o, c, at, first, u.force.book.by_level("search", c.level), dice)
	o.below = below != Vector3.INF
	if o.below:
		var told := Drains.asks(self, c, at)
		if told != Vector3.INF:        # up there, they say
			o.below = false
			o.job = Officer.Job.FOLLOW
			o.goal = told
			return
		if o.goal != Vector3.INF and o.goal.distance_to(below) < 0.5:
			o.wait = 3.0                   # beside the cover: they stay
		o.job = Officer.Job.FOLLOW
		o.goal = below
		if dice.randf() < 0.3:
			_say([null, o], "search")
		return
	if o.seat == 0 or u.crew[0].dead:
		var l := _someone_who_saw(c, at)
		if l != null:
			o.job = Officer.Job.ASK
			o.goal = l.at + (at - l.at).normalized() * 1.5
			o.wait = 0.0
			return
	if c.state == Book.State.SEARCH and at.distance_to(c.last) > 9.0 and not c.asked.has("%d there" % o.id):
		c.asked["%d there" % o.id] = true
		o.job = Officer.Job.FOLLOW
		o.goal = c.last
		return
	var w := residents.walks
	var r := u.force.book.by_level("search", c.level) * 0.8
	o.job = Officer.Job.GO if c.level == 1 else Officer.Job.FOLLOW
	o.goal = c.last
	for n in 24:
		var p := w.at[dice.randi() % w.at.size()]
		if p.distance_to(c.last) < r and p.distance_to(at) < 55.0 and p.distance_to(at) > 8.0:
			o.goal = p
			break
	if dice.randf() < 0.4:
		_say([null, o], "search")


# -------------------------------------------------------------------------------------------------------------- witnesses
func _someone_who_saw(c: Case, at: Vector3) -> Residents.Life:
	var best: Residents.Life = null
	var least := 40.0
	for l: Residents.Life in residents.close.values():
		if l.mode == Residents.M.BODY or l.scared > 0.0 or c.asked.has(l.one.id) or l.at.distance_to(at) > least:
			continue
		if minds.memory.of(l.one.slot).any(func(r: Dictionary) -> bool: return int(r.get("case", 0)) == c.id and not bool(r.by_ear)):
			least = l.at.distance_to(at)
			best = l
	return best


func _tells(c: Case, l: Residents.Life) -> void:
	c.asked[l.one.id] = true
	for r: Dictionary in minds.memory.of(l.one.slot):
		if int(r.get("case", 0)) == c.id:
			forces[c.force].book.learn(c, {"desc": Memory.desc_left(r, Clock.game_s), "car": r.car})


func _talk(o: Officer, c: Case) -> void:
	var l := _someone_who_saw(c, o.body.at())
	o.goal = Vector3.INF
	o.job = Officer.Job.STAND
	if l == null or l.at.distance_to(o.body.at()) > 4.5:
		o.wait = 0.3
		return
	o.wait = 4.0
	residents.halt(l, 5.0, o.body.at())
	l.gesture = Residents.TALK
	_say([null, o], "ask")
	_tells(c, l)
	minds.say(l, String(_lines.answer[randi() % (_lines.answer as Array).size()]).format({"desc": Memory.words(c.desc)}))


func _ask_around(c: Case, at: Vector3) -> void:
	var l := _someone_who_saw(c, at)
	if l != null:
		_tells(c, l)


# ------------------------------------------------------------------------------------------------------- back in the car
func _back(u: Unit) -> void:
	var all := true
	for o in u.crew:
		if o.dead or o.body == null:
			continue
		var seat: Dictionary = Models.seats(u.row.model)[o.seat]
		var at := u.row.xf() * (seat.out as Vector3)
		var d := ((at - o.body.at()) * Vector3(1, 0, 1)).length()
		if o.goal == Vector3.INF or o.goal.distance_to(at) > 1.0:
			o.goal = at
			o.job = Officer.Job.BACK
			o.wait = 0.0
		if d < 1.35 or u.t > 25.0 and _off(o.body.at()) > 40.0 or u.t > 50.0:
			_take_away(o)
		else:
			all = false
	if not all:
		return
	if u.case != null:
		var b := _nearest_suspect(u)
		if b != null and b.mode == Body.Mode.RIDE and not Flotilla.sails(b, cars):
			u.row.npc = true
			u.row.mate = not u.crew[1].dead and not u.crew[0].dead
			_go(u, S.CHASE)
			return
	_drive_on(u)


func _take_away(o: Officer) -> void:
	if o.body == null:
		return
	players.strays.erase(o.id)
	Game.people.drop(o.id)
	combat.wounds.erase(o.id)
	o.body.queue_free()
	o.body = null
	o.said = []


## Their own car is driven off by somebody.
func _robbed(u: Unit) -> void:
	var peer := int(u.row.riders[0])
	var b: Body = players.bodies.get(peer)
	if b == null or b.way_t < 1.0:
		return
	var car := {"model": u.row.model, "color": u.row.color}
	var c := u.force.book.report({"what": "carjacking", "x": u.row.at.x, "y": u.row.at.y, "z": u.row.at.z, "desc": {}, "car": car}, now())
	c.car = car
	for o in u.crew:
		if o.body != null and _sees([u, o, o.eye(), 0.0], b, true) > 0.0:
			_spot(c, Players.id_of(peer), b)
			u.force.book.learn(c, {"desc": Senses.made_out(Minds.worn(Players.id_of(peer)), 0.6)})
	if u.case != null and u.case != c:
		u.case.units.erase(u)
	u.case = null
	c.units.erase(u)
	_take(c, 1.0)
	u.row.keep = false
	u.row.windows &= ~Cars.BEACON
	_lose(u)


## The car is gone, or everyone in it. The station sends another one in a while.
func _lose(u: Unit) -> void:
	u.force.lost.append(now())
	u.stop = null
	pursuit.gone(u)
	if u.case != null:
		u.case.units.erase(u)
		if u.case.units.is_empty():
			_take(u.case, 6.0)
		u.case = null
	for o in u.crew:
		if o.body != null:                 # they stay where they are until nobody looks
			_fallen.append([o.id, o.body, 0.0, o.said])
			o.body = null
	if u.row != null:
		u.row.keep = false
		u.row.pilot = null if cars.rows.has(u.id) else u.row.pilot
		if cars.rows.has(u.id):
			u.row.npc = false
			u.row.mate = false
			town.release(u.row)
			if not town.wrecks.has(u.row) and not u.force.afloat():
				town.wrecks.append(u.row)      # cleared away with the others
	u.row = null
	u.id = 0
	u.chaser = null
	u.helm = null
	_go(u, S.LOST)


# ---------------------------------------------------------------------------------------------------------------- on foot
func _physics_process(_delta: float) -> void:
	pursuit.bite()
	if not Net.is_host() or units.is_empty():
		return
	var t0 := Cost.begin()
	_step += 1
	for u in units:
		for o in u.crew:
			if o.body == null:
				continue
			var at := o.body.at()
			if players.solids != null and not players.solids.want(at.x, at.z):
				continue
			var c := o.think()
			o.body.step(Officer.Cmd.unpack(c.pack()))
			if o.body.shot != null:
				combat.fire(o.id, o.body, o.body.shot)
	for f: Array in _fallen:
		var b: Body = f[1]
		if not (b.is_on_floor() and b.velocity.length() < 0.05):
			var c := Officer.Cmd.new()
			c.yaw = b.look_yaw
			b.step(c)
	Cost.end(&"officers", t0)


func _tell(id: int, b: Body, said: Array) -> void:
	var at := b.at()
	var x := Players.looks(b)
	if Game.people.has(id) and said.size() == 2 and said[1] == x and (said[0] as Vector3).distance_to(at) < 0.03 and b.velocity.length() < 0.15 and Game.people.velocity(id).length() < 0.05:
		return
	said.resize(2)
	said[0] = at
	said[1] = x
	Game.people.set_motion(id, at.x, at.y, at.z, b.speed(), x, 10.0)
