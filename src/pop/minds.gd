extends Node
## What the residents notice, remember, say and do about it. The host works it out; everyone else sees where they look, what
## they do with their hands and what they say.
##
## Whatever players do that others mind goes through `deed()`: everyone near who sees it gets a record (src/pop/memory.gd) of
## what they could make out from there, whoever only hears it knows no more than that. Each witness is a `crime_seen` event,
## each one who gets through on the phone a `crime_reported`. A witness who is held at gunpoint, scared off or paid doesn't call.

const Bags := preload("res://src/items/bags.gd")
const Residents := preload("res://src/pop/residents.gd")
const Weather := preload("res://src/world/weather.gd")
const Senses := preload("res://src/pop/senses.gd")
const Memory := preload("res://src/pop/memory.gd")
const Talk := preload("res://src/pop/talk.gd")
const Days := preload("res://src/pop/days.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Players := preload("res://src/actors/players.gd")
const Strays := preload("res://src/pop/strays.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Combat := preload("res://src/combat/combat.gd")
const Doors := preload("res://src/doors/doors.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const M := Residents.M
const CarLife := preload("res://src/vehicles/life/life.gd")
const Life := Residents.Life
const TALK_FAR := 3.6              # m a player can be off to be heard
const RAYS := 6                    # looks past walls in a tick
const AIM_FAR := 22.0              # m at which someone minds a gun pointed at them
const CALLERS := 2                 # who call the police about one thing
const SAYS := ["greet", "chat", "way", "insult", "threaten", "bribe", "pet", "job"]      # what a player can say, and the dog they pet
const LISTED := 6                  # that many of them are in the list on screen
const PETS := 4.0                  # s

signal said(id: int, text: String, s: float)      # on every machine
var offers := Callable()           # (peer, Life, how much they like them) -> what they say to a job: src/economy/firms.gd
signal said_to(peer: int, l: Life, what: String)      # host: a player said something to them
signal petted(id: int, who: int)      # on every machine: a player has a hand on their dog
signal done(what: String, by: int, at: Vector3, case: int, loud: float)      # host: somebody did something, seen or not

signal carried(l: Life, peer: int, kind: String, how: float)      # host: somebody noticed a player's gun: hip, back, hand

## A witness who hasn't looked yet.
class Glance:
	var l: Life
	var t := 0.0                   # s until they have turned round
	var what := ""
	var by := 0                    # person id
	var at := Vector3.ZERO         # where it happened
	var case := 0
	var loud := false              # they turned because of the noise

class Call:
	var l: Life
	var crime: Dictionary
	var wait := 0.0                # s until they dare
	var on := 0.0                  # s they have been on the phone, 0 = not yet

var counting: Node = null          # src/crime/counting.gd
var board: Node = null             # src/crime/board.gd
var residents: Residents
var players: Players
var combat: Combat
var cars: Cars
var doors: Doors = null
var memory: Memory
var strange := Callable()          # peer -> do they hide their face where nobody does: src/identity/identity.gd
var judge := Callable()            # (what, whom, by, zone) -> what others make of it: src/pop/social.gd
var talk: Talk
var weather: Weather = null         # null: a clear day
var money := Wallet.START          # on every machine: what our own player has on them
var busy: Dictionary = {}          # Life -> true: somebody else decides what they do (src/crime/holdup.gd)
var lamps: Dictionary = {}         # Vector2i cell of 32 m -> [Vector3(x, z, number in props)]
var sewers: Node = null            # src/world/sewers.gd: how dark it is down there
var shines := Callable()           # number -> 0 .. 1, how bright that one is now: src/world/lamps.gd
var victim := 0                    # person id: while `done` is told of someone hurt, who that was
var _glances: Array[Glance] = []
var _calls: Array[Call] = []
var _callers: Dictionary = {}      # case -> how many have called or will
var _case := 0
var _recent: Dictionary = {}       # "what by" -> [case, tick]: shots in a row are one case
var _mood: Dictionary = {}         # Life -> {what: tick it may be said again}
var _aimed: Dictionary = {}        # Life -> [tick, peer] last had a gun pointed at them
var _met: Dictionary = {}          # slot -> times they have been talked to since
var _way: Dictionary = {}          # peer -> how often they asked: every time another place
var _round := 0
var _rays := 0


func setup(p_residents: Residents, p_combat: Combat, p_doors: Doors, props: Array) -> void:
	residents = p_residents
	players = residents.players
	cars = residents.cars
	combat = p_combat
	doors = p_doors
	for i in props.size():
		var p: Array = props[i]
		if String(p[0]) == "lamp":
			var at := Vector2(float(p[1]), float(p[3]))
			var c := Vector2i((at / 32.0).floor())
			(lamps.get_or_add(c, []) as Array).append(Vector3(at.x, at.y, i))


func _ready() -> void:
	Net.calls.on(&"say", _on_say, true)
	Net.calls.on(&"line", func(_from: int, x: Array) -> void: said.emit(int(x[0]), String(x[1]), float(x[2])))
	Net.calls.on(&"petted", func(_from: int, x: Array) -> void: petted.emit(int(x[0]), int(x[1])))
	Net.calls.on(&"cash", func(_from: int, x: int) -> void: money = x)
	if not Net.is_host():
		return
	money = Wallet.has(Net.my_peer())
	memory = Memory.new(Game.state.people.get_or_add("minds", {}))
	talk = Talk.new(residents.folk)
	Net.player_ready.connect(_welcome)
	Events.shot_fired.connect(_shot)
	Events.car_taken.connect(_car_taken)
	combat.hit.connect(_hurt)
	if doors != null:
		doors.went.connect(_door)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"say", &"line", &"cash", &"petted"]:
		Net.calls.off(n)


func _welcome(peer: int) -> void:
	if peer != Net.my_peer():
		Net.calls.send(&"cash", Wallet.has(peer), peer)


# --------------------------------------------------------------------------------------------------------- who is who here
static func is_player(id: int) -> bool:
	return Ids.kind_of(id) == Ids.Kind.PERSON and not Players.is_city(id)


static func who(id: int) -> String:
	return Wallet.key_of(Players.peer_of(id)) if is_player(id) else ""


## What a player looks like, as words. Out of a car window that is less: made_out() gets less detail for them.
static func worn(id: int) -> Dictionary:
	var says := Clothes.says(id)
	if Bags.carries.has(id):
		says.bag = Bags.carries[id]
	return says


func _where(l: Life) -> Vector3:
	if l.mode == M.BODY:
		var b: Body = players.strays.get(l.one.id)
		if b != null:
			return b.at()
	return l.at


func _light(at: Vector3) -> float:
	var below: float = sewers.light(at) if sewers != null else -1.0
	if below >= 0.0:
		return below
	var day := weather.daylight if weather != null else 1.0
	if day > 0.98:
		return 1.0
	var near: Array = []
	var c := Vector2i((Vector2(at.x, at.z) / 32.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for l: Vector3 in lamps.get(c + Vector2i(x, y), []):
				if Vector2(l.x - at.x, l.y - at.z).length() < Senses.LAMP and (not shines.is_valid() or float(shines.call(int(l.z))) > 0.3):
					near.append(Vector2(l.x, l.y))
	return maxf(Senses.lit(at, near), day)


## How well someone sees a player right now, walls included. turned: they know where to look.
func sees(l: Life, b: Body, turned: bool = false) -> float:
	if b.hidden():
		return 0.0
	var eye := _where(l) + Vector3.UP * (1.62 if l.seat < 0 else 1.2)
	var at := b.at() + Vector3.UP * (1.3 if b.stance == Body.Stance.STAND else 0.6)
	var small: float = [1.0, 0.8, 0.55][b.stance]
	var how := Senses.detail(eye, at, _light(at), Senses.air, small)
	if not turned:
		how *= Senses.in_view(eye, l.look, at)
	if b.mode == Body.Mode.RIDE:
		how *= 0.55
	if how < 0.03:
		return 0.0
	_rays += 1
	var skip: Array[RID] = []          # what they sit in isn't in the way
	var r: Cars.Row = cars.rows.get(b.ride) if b.mode == Body.Mode.RIDE else null
	if r != null:
		how *= 0.35 + 0.65 * CarLife.through(r)
	if r != null and r.car != null:
		skip.append(r.car.get_rid())
	return how if combat._wall(eye, at, skip).is_empty() else 0.0


## No more than so often, by the same person.
func _may(l: Life, what: String, s: float) -> bool:
	var m: Dictionary = _mood.get_or_add(l, {})
	if Clock.tick_count < int(m.get(what, 0)):
		return false
	m[what] = Clock.tick_count + int(s * Clock.TICK_HZ)
	return true


func say(l: Life, text: String) -> void:
	Net.calls.send(&"line", [l.one.id, text, 1.6 + text.length() * 0.055])


# ------------------------------------------------------------------------------------------------------------- what happens
func _shot(s: Dictionary) -> void:
	var by := int(s.by)
	var at := Vector3(s.x, s.y, s.z)
	if not is_player(by) or _at_the_range(at):
		return
	deed("shots", by, at, float(s.loud) * 0.35)


## Pier 42: nobody minds shots there.
func _at_the_range(at: Vector3) -> bool:
	if combat.range_ == null:
		return false
	for id: int in combat.range_.dummies:
		if (combat.range_.dummies[id].at as Vector3).distance_to(at) < 60.0:
			return true
	return false


func _car_taken(car: int, by: int, _from: int) -> void:
	var r: Cars.Row = cars.rows.get(car)
	if r != null and is_player(by):
		deed("carjacking", by, r.at)


func _hurt(id: int, zone: int, at: Vector3, by: int, amount: float, health: float, sure: bool) -> void:
	if not sure or id == by or not is_player(by) or Ids.kind_of(id) != Ids.Kind.PERSON or combat.range_ != null and combat.range_.dummies.has(id):
		return
	var b: Body = players.bodies.get(Players.peer_of(by))
	victim = id
	if health <= 0.0:
		deed(_called("killing", id, by, zone), by, at)
	elif amount > 0.0:
		deed("hit_and_run" if b != null and b.mode == Body.Mode.RIDE and not b.arms.armed() else _called("assault", id, by, zone), by, at)
	victim = 0


func _called(what: String, id: int, by: int, zone: int) -> String:
	return String(judge.call(what, id, by, zone)) if judge.is_valid() else what


func _door(_i: int, how: String, at: Vector3) -> void:
	if how != "burst":
		return
	for peer: int in players.bodies:
		if (players.bodies[peer] as Body).at().distance_to(at) < 3.0:
			deed("break_in", Players.id_of(peer), at)
			return


## Something others mind, done by a player at a spot. Whoever hears it turns round; who doesn't must be looking already.
func deed(what: String, by: int, at: Vector3, loud: float = -1.0) -> void:
	var row := Memory.deed(what)
	if loud < 0.0:
		loud = float(row.loud)
	var key := "%s %d" % [what, by]
	var last: Array = _recent.get(key, [0, -100000])
	if Clock.tick_count - int(last[1]) > 20 * Clock.TICK_HZ:
		_case += 1
		last[0] = _case
	last[1] = Clock.tick_count
	_recent[key] = last
	done.emit(what, by, at, int(last[0]), loud)
	for l: Life in residents.close.values():
		var d := _where(l).distance_to(at)
		var heard := Senses.hears(d, loud, false)
		if d > maxf(loud, Senses.FAR) or _glances.size() > 240:
			continue
		var g := Glance.new()
		g.l = l
		g.t = 0.25 + d * 0.004 + 0.3 * float(l.one.traits.calm) if heard else 0.0
		g.what = what
		g.by = by
		g.at = at
		g.case = last[0]
		g.loud = heard
		_glances.append(g)
	if float(row.scare) > 0.0:
		residents.scare(at, float(row.scare))


## They have turned round: what is there to see?
func _look(g: Glance) -> void:
	var l := g.l
	if not residents.out.has(l.one.id) or l.one.id == g.by:
		return
	var b: Body = players.bodies.get(Players.peer_of(g.by))
	var how := 0.0
	if b != null:
		if g.loud and l.mode != M.BODY:
			l.gaze = b.at()
			l.gaze_t = maxf(l.gaze_t, 2.0)
		how = sees(l, b, g.loud)
	var near := _where(l).distance_to(g.at)
	if how <= 0.0 and not (g.loud and Senses.hears(near, Memory.deed(g.what).loud, true) and g.what in ["shots", "killing", "carjacking", "hit_and_run", "explosion"]):
		return
	var rec := {"what": g.what, "who": "", "desc": Senses.made_out(worn(g.by), how), "car": {}, "by_ear": how <= 0.0, "x": g.at.x, "z": g.at.z, "at": Clock.game_s, "sure": maxf(how, 0.08), "case": g.case}
	if (rec.desc as Dictionary).has("face"):
		rec.who = who(g.by)
	if how > 0.0 and b.mode == Body.Mode.RIDE and cars.rows.has(b.ride):
		var r: Cars.Row = cars.rows[b.ride]
		rec.car = {"model": r.model, "color": r.color}
	var new := memory.about(l.one.slot, String(rec.who), Clock.game_s).size()
	rec = memory.add(l.one.slot, rec)
	var crime := rec.duplicate(true)
	crime.merge({"by": g.by if how > 0.0 else 0, "witness": l.one.id, "y": g.at.y}, true)
	Events.post(&"crime_seen", [crime])
	if float(Memory.deed(g.what).grave) >= 2.0:
		_think_of_calling(l, crime, new)


# --------------------------------------------------------------------------------------------------------------- the police
func _think_of_calling(l: Life, crime: Dictionary, _known: int) -> void:
	var case := int(crime.case)
	if Residents.heavy(l):             # not from up there
		return
	if int(_callers.get(case, 0)) >= CALLERS or _calls.any(func(c: Call) -> bool: return c.l == l):
		return
	if l.post >= 0 and String(crime.what) == "robbery":
		pass                           # their own till: of course they call
	elif float(l.one.traits.honest) * 0.7 + float(l.one.traits.brave) * 0.3 < (0.42 if not bool(crime.by_ear) else 0.55):
		return
	_callers[case] = int(_callers.get(case, 0)) + 1
	var c := Call.new()
	c.l = l
	c.crime = crime
	c.wait = 2.5 + 4.0 * (1.0 - float(l.one.traits.brave))
	_calls.append(c)


## Someone calls about their own thing, whatever kind of person they are.
func call_in(l: Life, crime: Dictionary) -> void:
	if _calls.any(func(c: Call) -> bool: return c.l == l):
		return
	var c := Call.new()
	c.l = l
	c.crime = crime
	c.wait = 1.5
	_calls.append(c)


func _phone(c: Call, dt: float) -> bool:
	var l := c.l
	if not residents.out.has(l.one.id):        # indoors there is a phone too, unless they are dead
		c.on += dt
		if l.mode == M.GONE:
			return false
		return not _through(c, 9.0)
	if busy.has(l) or l.mode == M.BODY or l.scared > 0.0 or l.nerve >= 0.0 or l.gesture == Residents.HANDS:
		c.on = 0.0                     # not now
		c.wait = maxf(c.wait, 2.0)
		return true
	c.wait -= dt
	if c.wait > 0.0:
		return true
	if c.on == 0.0:
		var from := Vector3(float(c.crime.x), l.at.y, float(c.crime.z))
		if not residents.halt(l, 8.5, l.at * 2.0 - from):
			c.wait = 1.0
			return true
		l.gesture = Residents.PHONE
		say(l, talk.line(l.one.slot, "call"))
	c.on += dt
	if l.gesture != Residents.PHONE:
		return false                   # somebody made them stop
	return not _through(c, 8.0)


func _through(c: Call, s: float) -> bool:
	if c.on < s:
		return false
	Events.post(&"crime_reported", [c.crime])
	if residents.out.has(c.l.one.id):
		residents.let_go(c.l)
		say(c.l, talk.line(c.l.one.slot, "call_end"))
	return true


## Whoever is on the phone, or about to be, thinks better of it.
func hush(l: Life) -> bool:
	for i in _calls.size():
		if _calls[i].l == l:
			_callers[int(_calls[i].crime.case)] = int(_callers.get(int(_calls[i].crime.case), 1)) - 1
			_calls.remove_at(i)
			return true
	return false


func calling(l: Life) -> bool:
	return _calls.any(func(c: Call) -> bool: return c.l == l and c.on > 0.0)


# -------------------------------------------------------------------------------------------------------------- every tick
func _tick(dt: float) -> void:
	if Game.state == null:
		return
	var t0 := Cost.begin()
	_rays = 0
	var i := 0
	while i < _glances.size():
		var g := _glances[i]
		g.t -= dt
		if g.t <= 0.0 and _rays < RAYS:
			_glances[i] = _glances[-1]
			_glances.pop_back()
			_look(g)
		else:
			i += 1
	for k in range(_calls.size() - 1, -1, -1):
		if not _phone(_calls[k], dt):
			_calls.remove_at(k)
	# Whoever is close looks at the players five times a second.
	var real: Array = residents._real
	if not real.is_empty():
		for k in mini(ceili(real.size() / 6.0), real.size()):
			_round = (_round + 1) % real.size()
			_notice(real[_round])
	for l: Life in _aimed.keys():
		if Clock.tick_count - int(_aimed[l][0]) > 24:
			_aimed.erase(l)
			if l.gesture == Residents.HANDS and not busy.has(l):       # it points somewhere else: run
				var b: Body = players.bodies.get(int(_mood[l].get("by", 0)))
				l.gesture = 0
				l.held = 0.0
				l.fright = b.at() if b != null else l.at
				residents._flee(l)
	if Clock.tick_count % 900 == 0:
		for slot: int in memory.store.keys():
			memory.tidy(slot, Clock.game_s)
	Cost.end(&"minds", t0)


## Everything a resident has to say about the players around them, without anything having happened.
func _notice(l: Life) -> void:
	if busy.has(l) or l.mode == M.BODY or l.scared > 0.0 or l.nerve >= 0.0:
		return
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		var to := l.at - b.at()
		var d := to.length()
		if d > AIM_FAR or b.health <= 0.0 or b.mode == Body.Mode.RIDE:
			continue
		var gun := b.arms.armed() and not _at_the_range(b.at())
		if gun and (b.aiming or b.arms.raised > 0.0):
			var dir := b.aim_dir()
			var c := l.at + Vector3.UP * 1.2 - b.barrel()
			var along := c.dot(dir)
			if along > 0.0 and (c - dir * along).length() < 0.6 + along * 0.02 and (d < 3.0 or sees(l, b) > 0.05):
				_at_gunpoint(l, b, peer)
				return
		if l.gesture == Residents.HANDS or b.hidden() or d > 16.0 or _rays >= RAYS:
			continue
		var how := Senses.detail(l.at, b.at(), _light(b.at()), Senses.air) * Senses.in_view(l.at, l.look, b.at())
		if how < 0.3:
			continue
		if (Residents.guards(l) or Residents.heavy(l)) and int((l.nook + [-1])[0]) >= 0:
			continue                   # on duty: src/crime/store_security.gd
		var kind := "" if _at_the_range(b.at()) else _shows(b)
		if kind == "hip":
			if d < 6.0 and _may(l, "hip", 60.0) and sees(l, b) > 0.0:
				carried.emit(l, peer, kind, how)
		elif kind != "" and _may(l, "gun", 25.0):
			if sees(l, b) > 0.0:
				deed_seen("gun_out" if kind == "pistol" else "long_gun", l, peer, how)
				if kind != "pistol":
					carried.emit(l, peer, kind, how)
				l.gaze = b.at()
				l.gaze_t = 3.0
				if float(l.one.traits.brave) < 0.3 and d < 9.0 and int((l.nook + [0, 0])[1]) == -1:
					say(l, talk.line(l.one.slot, "gun"))        # behind a counter there is nowhere to run: src/crime/holdup.gd goes on from here
				elif float(l.one.traits.brave) < 0.3 and d < 9.0:
					say(l, talk.line(l.one.slot, "gun"))
					l.fright = b.at()
					residents._flee(l)
					return
				if float(l.one.traits.social) > 0.45 and kind == "pistol":
					say(l, talk.line(l.one.slot, "gun"))
		elif Clothes.soil_of(Players.id_of(peer), Clothes.DYE) >= Clothes.SHOWS and _may(l, "dye", 60.0) and sees(l, b) > 0.0:
			l.gaze = b.at()                # everybody has seen that on the news
			l.gaze_t = 5.0
			say(l, talk.line(l.one.slot, "dyed"))
			var rec := deed_seen("dyed", l, peer, how)
			if float(l.one.traits.honest) > 0.6 and not rec.is_empty() and _may(l, "dye_call", 600.0):
				var crime := rec.duplicate(true)
				crime.merge({"by": Players.id_of(peer), "witness": l.one.id, "y": b.at().y}, true)
				call_in(l, crime)
		elif d < 10.0 and strange.is_valid() and bool(strange.call(peer)) and _may(l, "mask", 45.0) and sees(l, b) > 0.0:
			l.gaze = b.at()
			l.gaze_t = 3.5
			if float(l.one.traits.social) > 0.4:
				say(l, talk.line(l.one.slot, "masked"))
		elif d < 12.0 and _may(l, "face%d" % peer, 2.0):
			_know(l, b, peer, how)


## What anyone can see on somebody: a pistol in the hand, a long one in the hand or on the back, or a grip at the belt.
static func _shows(b: Body) -> String:
	if b.arms.armed():
		return "pistol" if b.arms.one_handed(b.arms.cur) else "hand"
	return "back" if b.back != "" else ("hip" if b.hip else "")


## One person's own business: no crowd turns round for it.
func deed_seen(what: String, l: Life, peer: int, how: float) -> Dictionary:
	var id := Players.id_of(peer)
	var at := (players.bodies[peer] as Body).at()
	var rec := {"what": what, "who": "", "desc": Senses.made_out(worn(id), how), "car": {}, "by_ear": false, "x": at.x, "z": at.z, "at": Clock.game_s, "sure": how, "case": 0}
	if (rec.desc as Dictionary).has("face"):
		rec.who = who(id)
	return memory.add(l.one.slot, rec)


## Have we met?
func _know(l: Life, b: Body, peer: int, how: float) -> void:
	if memory.of(l.one.slot).is_empty():
		return
	var now := Clock.game_s
	var says := Senses.made_out(worn(Players.id_of(peer)), how)
	var rec := memory.recognizes(l.one.slot, says, now)
	if not rec.is_empty() and now - float(rec.at) < 2700.0:
		return                         # that was just now, they are busy with it
	if not rec.is_empty() and board != null and board.deals(l, rec):
		return
	if not rec.is_empty() and int(rec.get("hops", 0)) > 0:      # only from what somebody told them
		if _may(l, "heard", 90.0) and sees(l, b) > 0.0:
			say(l, talk.line(l.one.slot, "heard_of"))
			l.gaze = b.at()
			l.gaze_t = 4.0
			if float(l.one.traits.brave) < 0.35:
				l.fright = b.at()
				residents._flee(l)
		return
	if not rec.is_empty() and float(Memory.deed(String(rec.what)).grave) >= 2.0:
		if _may(l, "know", 60.0) and sees(l, b) > 0.0:
			say(l, talk.line(l.one.slot, "know_you"))
			l.fright = b.at()
			if float(l.one.traits.brave) < 0.8:
				residents._flee(l)
			else:
				residents.halt(l, 3.0, b.at())
			var crime := rec.duplicate(true)
			crime.merge({"by": Players.id_of(peer), "witness": l.one.id, "x": b.at().x, "y": b.at().y, "z": b.at().z, "case": -int(rec.get("case", 0)) - 1, "again": true}, true)
			_think_of_calling(l, crime, 1)
		return
	if says.has("face") and memory.opinion(l.one.slot, who(Players.id_of(peer)), now) > 0.3 and float(l.one.traits.social) > 0.4 and _may(l, "wave", 90.0) and sees(l, b) > 0.0:
		say(l, talk.line(l.one.slot, "wave"))
		if residents.halt(l, 1.6, b.at()):
			l.gesture = 1


func _at_gunpoint(l: Life, b: Body, peer: int) -> void:
	var first := not _aimed.has(l)
	_aimed[l] = [Clock.tick_count, peer]
	(_mood.get_or_add(l, {}) as Dictionary)["by"] = peer
	var d := l.at.distance_to(b.at())
	var nerve := float(l.one.traits.brave)
	if first:
		if _may(l, "case", 20.0):
			deed("threat", Players.id_of(peer), b.at())
		if hush(l):
			say(l, talk.line(l.one.slot, "call_dropped"))
		elif nerve > 0.86:
			if _may(l, "defy", 12.0):
				say(l, talk.line(l.one.slot, "hands_brave"))
		elif d < 12.0:
			say(l, talk.line(l.one.slot, "hands"))
	if nerve > 0.86:
		residents.halt(l, 1.0, b.at())
	elif d < 12.0:
		if residents.halt(l, 1.0, b.at()):
			l.gesture = Residents.HANDS
	elif first:
		l.fright = b.at()
		l.nerve = 0.3


# ------------------------------------------------------------------------------------------------------------- conversation
## Any machine: our own player says something to someone.
func speak(id: int, what: String) -> void:
	Net.calls.send(&"say", [id, SAYS.find(what)])


## $ it takes to make them forget the worst they know about someone.
func price(l: Life, name_: String) -> int:
	var worst := 0.0
	for r: Dictionary in memory.about(l.one.slot, name_, Clock.game_s):
		worst = maxf(worst, float(Memory.deed(String(r.what)).grave))
	return 20 if worst < 1.0 else int(20.0 + 25.0 * worst + 30.0 * float(l.one.traits.greedy))


func _on_say(peer: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 2 or not x[0] is int or not x[1] is int or int(x[1]) < 0 or int(x[1]) >= SAYS.size():
		return
	var l: Life = residents.out.get(int(x[0]))
	var b: Body = players.bodies.get(peer)
	if l == null or b == null or l.mode == M.BODY or b.health <= 0.0 or b.mode in [Body.Mode.DOWN, Body.Mode.RIDE] or l.at.distance_to(b.at()) > TALK_FAR or not _may(l, "talk", 0.6):
		return
	var what: String = SAYS[int(x[1])]
	var slot := l.one.slot
	said_to.emit(peer, l, what)
	if busy.has(l):
		return
	var now := Clock.game_s
	var name_ := who(Players.id_of(peer))
	var like := memory.opinion(slot, name_, now)
	var about := memory.about(slot, name_, now)
	if l.scared > 0.0 or l.gesture == Residents.HANDS and what != "bribe":
		say(l, talk.line(slot, "scared"))
		return
	var on_phone := calling(l)
	if on_phone and what in ["threaten", "bribe"]:
		pass
	elif on_phone:
		return
	var brave := float(l.one.traits.brave)
	var t := ""
	var mark := ""
	match what:
		"greet":
			if like < -0.35:
				t = talk.line(slot, "cold")
			elif like > 0.35:
				t = talk.line(slot, "friend")
			elif about.any(func(r: Dictionary) -> bool: return r.what in ["met", "chat"]):
				t = talk.line(slot, "again")
			elif float(l.one.traits.social) < 0.28:
				t = talk.line(slot, "curt")
			else:
				t = talk.hello(slot, fposmod(now, Days.DAY) / Days.H)
			mark = "met"
		"chat":
			_met[slot] = int(_met.get(slot, 0)) + 1
			if like < -0.35:
				t = talk.line(slot, "cold")
			elif int(_met[slot]) % (3 + int(4.0 * float(l.one.traits.social))) == 0:
				t = talk.line(slot, "chat_enough")
				residents.let_go(l)
				say(l, t)
				return
			else:
				t = talk.small_talk(l.one, _near_place(l), _gossip(l, name_), now, memory.own(slot, now), like)
				mark = "chat"
		"way":
			var door := _ask(peer, l.at)
			t = talk.line(slot, "way_no") if like < -0.35 else (talk.line(slot, "way_none") if door < 0 else talk.way(slot, l.at, door))
		"pet":
			if not residents.with_dog(l):
				return
			if like < -0.35:
				t = talk.line(slot, "pet_no")
			else:
				t = talk.line(slot, "pet_dog", {"pet": l.one.mind.called}) if _may(l, "pet_said", 8.0) else ""
				if _may(l, "pet", 150.0):
					mark = "pet"
				petted.emit(l.one.id, Players.id_of(peer))
				Net.calls.send(&"petted", [l.one.id, Players.id_of(peer)])
		"job":
			t = offers.call(peer, l, like) if offers.is_valid() else ""
		"insult":
			t = talk.line(slot, "insult_back" if brave > 0.55 else "insult_hurt")
			mark = "insult"
		"threaten":
			hush(l)
			mark = "threat"
			if brave > 0.66:
				t = talk.line(slot, "threat_brave")
			else:
				t = talk.line(slot, "threat_scared")
				deed_seen(mark, l, peer, 0.95)
				say(l, t)
				l.fright = b.at()
				l.nerve = 0.9
				return
		"bribe":
			_bribe(l, b, peer, name_, about)
			return
	if mark != "":
		deed_seen(mark, l, peer, 0.95)
	if t != "":
		say(l, t)
	if residents.halt(l, 7.0 if what != "insult" or brave > 0.55 else 1.6, b.at()) and what != "insult":
		l.gesture = Residents.TALK


func _bribe(l: Life, b: Body, peer: int, name_: String, about: Array) -> void:
	if counting != null and counting.bribed(l, peer):
		return
	var slot := l.one.slot
	var bad := about.filter(func(r: Dictionary) -> bool: return float(Memory.deed(String(r.what)).grave) >= 1.0)
	var cost := price(l, name_)
	if Wallet.has(peer) < cost:
		say(l, talk.line(slot, "broke"))
		return
	var worst := 0.0
	for r: Dictionary in bad:
		worst = maxf(worst, float(Memory.deed(String(r.what)).grave))
	if worst > 0.0 and float(l.one.traits.honest) + worst * 0.09 > 0.62 + float(l.one.traits.greedy) * 0.4:
		say(l, talk.line(slot, "bribe_no"))
		residents.halt(l, 3.0, b.at())
		return
	Wallet.pay(peer, cost, &"bribe")
	l.one.cash += cost
	hush(l)
	for r: Dictionary in bad:
		memory.of(slot).erase(r)
	deed_seen("favor", l, peer, 0.95)
	residents.let_go(l)
	residents.halt(l, 3.0, b.at())
	say(l, talk.line(slot, "bribe_take" if worst > 0.0 else "bribe_gift"))


## The worst thing they know about somebody who isn't the one asking.
func _gossip(l: Life, asking: String) -> Dictionary:
	var best := {}
	for r: Dictionary in memory.of(l.one.slot):
		if float(Memory.deed(String(r.what)).grave) >= 2.0 and (r.who == "" or r.who != asking) and Memory.left(r, Clock.game_s) > 0.05:
			if best.is_empty() or Memory._weight(r, Clock.game_s) > Memory._weight(best, Clock.game_s):
				best = r
	return best if not best.is_empty() and _may(l, "gossip", 40.0) else {}


func _near_place(l: Life) -> int:
	return _closest(l.at, ["cafe", "bar"], false)


## The next kind of place each time they ask, if one is open.
func _ask(peer: int, from: Vector3) -> int:
	for k in 3:
		_way[peer] = int(_way.get(peer, -1)) + 1
		var door := _closest(from, [["cafe", "bar", "shop"][int(_way[peer]) % 3]], true)
		if door >= 0:
			return door
	return -1


func _closest(from: Vector3, uses: Array, is_open: bool) -> int:
	var best := -1
	var least := INF
	for i: int in residents.walks.doors.size():
		if String(residents.walks.doors[i].use) in uses and (not is_open or residents.open.has(i)):
			var d := residents.walks.door(i).distance_to(from)
			if d < least and d > 6.0:
				least = d
				best = i
	return best
