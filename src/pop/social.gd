extends Node
## Four things to say to anyone within earshot: GREET, TAUNT, CALM DOWN, PROVOKE. What comes of it is up to who they are and
## what is going on: a calm word ends a bar fight if it is said often enough to somebody who can be reached, and makes a
## hothead worse; a taunt gets a laugh, a tear or a fist. Officers answer too, and write tickets.
##
## It also keeps the score of who started it (`judge`): somebody who was swung at first is a different case from somebody who
## swung, unless they asked for it. And it is where a gun that shows gets people nervous: they cross the street, and after
## enough of them somebody calls (`minds.carried` tells it who noticed). What officers do about small things is `check`.
##
## The choice goes to the host as a reliable call, the host picks the answer. Numbers and words in data/pop/talk.json.

const Minds := preload("res://src/pop/minds.gd")
const Tempers := preload("res://src/pop/tempers.gd")
const Residents := preload("res://src/pop/residents.gd")
const Strays := preload("res://src/pop/strays.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Targets := preload("res://src/combat/targets.gd")
const Police := preload("res://src/police/police.gd")
const Officer := preload("res://src/police/officer.gd")
const Book := preload("res://src/police/book.gd")
const Cast := preload("res://src/story/cast.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Garage := preload("res://src/economy/garage.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/pop/talk.json"
const WAYS := ["greet", "taunt", "calm", "provoke"]
const NAMES := ["GREET", "TAUNT", "CALM", "PROVOKE"]
const LIMBS := [Targets.Zone.ARM_L, Targets.Zone.ARM_R, Targets.Zone.LEG_L, Targets.Zone.LEG_R]
const FORGET := 90.0               # s without a blow after which it is a new fight

signal answered(id: int, peer: int, way: String, how: String)      # host: what came of it

## Somebody who is being talked down.
class Soothed:
	var got := 0.0
	var tick := -10000             # of the last try

## How nervous a player's gun has made the street.
class Worry:
	var sum := 0.0
	var tick := -100000            # when somebody last called about it
	var case := 0

var minds: Minds
var tempers: Tempers
var residents: Residents
var players: Players
var police: Police
var intent: Node = null            # src/combat/intent.gd
var scene := Callable()            # (id, peer, way) -> somebody in the middle of something else answers: src/encounters/encounters.gd
var heroes := Callable()           # (id, deadly) -> what hurting that one counts as, "" = nobody knows better
var names: Array = []              # [[a part of town, x, z], ...]
var row: Dictionary = {}
var used: Dictionary = {}
var _last: Dictionary = {}         # peer -> tick they last said something
var _soothed: Dictionary = {}      # Life -> Soothed
var _asked: Dictionary = {}        # "their id, person id" -> tick those were provoked or taunted by that one
var _first: Dictionary = {}        # "two ids" -> [who struck first, tick of the last blow]
var _drew: Dictionary = {}         # person id -> tick they last held a gun on somebody
var _rude: Dictionary = {}         # peer -> [tick, how close to a ticket 0 .. 1]
var _worry: Dictionary = {}        # peer -> Worry
var _free: Dictionary = {}         # person id -> tick until which officers leave their long gun alone
var _checks: Dictionary = {}       # person id -> s an officer has been at it
var _strikes: Dictionary = {}      # "key what" -> game day they were last let off for it
var _case := 0


func setup(p_minds: Minds, p_tempers: Tempers, p_police: Police, p_names: Array) -> void:
	minds = p_minds
	tempers = p_tempers
	police = p_police
	residents = minds.residents
	players = minds.players
	names = p_names
	row = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


func _ready() -> void:
	Net.calls.on(&"social", _said, true)
	if not Net.is_host():
		return
	minds.judge = judge
	minds.carried.connect(_noticed)
	minds.combat.hit.connect(_blow)
	tempers.rung.connect(func(l: Residents.Life, id: String, _foe: int) -> void:
		if id == "weapon":
			_drew[l.one.id] = Clock.tick_count)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"social")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
		minds.judge = Callable()


func _use(what: String) -> void:
	used[what] = int(used.get(what, 0)) + 1


static func _pair(a: int, b: int) -> String:
	return "%d %d" % [mini(a, b), maxi(a, b)]


static func _s(tick: int) -> float:
	return (Clock.tick_count - tick) / float(Clock.TICK_HZ)


func _line(id: int, what: String, slot: int = -1) -> void:
	var text := minds.talk.line(slot, what)
	Net.calls.send(&"line", [id, text, 1.6 + text.length() * 0.055])


# --------------------------------------------------------------------------------------------------------- what is said
## Any machine: our own player says one of WAYS to somebody.
func speak(id: int, way: int) -> void:
	Net.calls.send(&"social", [id, way])


func _said(peer: int, x: Variant) -> void:
	if not Net.is_host() or not x is Array or (x as Array).size() != 2 or not x[0] is int or not x[1] is int or int(x[1]) < 0 or int(x[1]) >= WAYS.size():
		return
	var id := int(x[0])
	var way: String = WAYS[int(x[1])]
	var b: Body = players.bodies.get(peer)
	if b == null or b.health <= 0.0 or b.mode in [Body.Mode.DOWN, Body.Mode.RIDE] or id == Players.id_of(peer) or Clock.tick_count - int(_last.get(peer, -10000)) < roundi(float(row.every) * Clock.TICK_HZ):
		return
	var at := _where(id)
	if at == Vector3.INF or at.distance_to(b.at()) > float(row.far) + 1.0:
		return
	_last[peer] = Clock.tick_count
	_line(Players.id_of(peer), "me_" + way)
	_use(way)
	if Officer.is_one(id):
		_to_officer(id, peer, b, way)
	elif Cast.is_one(id) or Runs.is_one(id):
		_line(id, "cast")
	elif scene.is_valid() and bool(scene.call(id, peer, way)):
		answered.emit(id, peer, way, "scene")
	elif residents.out.has(id):
		var how := _to_resident(residents.out[id], peer, b, way, at.distance_to(b.at()))
		answered.emit(id, peer, way, how)


## Where somebody is who can be spoken to. INF: nobody.
func _where(id: int) -> Vector3:
	var l: Residents.Life = residents.out.get(id)
	if l != null:
		return minds._where(l) if l.mode != Residents.M.GONE and not minds.combat.is_down(id) else Vector3.INF
	if Officer.is_one(id):
		var o := officer(id)
		return o.body.at() if o != null else Vector3.INF
	var b := minds.combat._body(id) if Players.is_city(id) or players.bodies.has(Players.peer_of(id)) else null
	return b.at() if b != null else Vector3.INF


func officer(id: int) -> Officer:
	for u in police.units:
		for o in u.crew:
			if o.id == id and o.body != null and not o.dead:
				return o
	return null


func _to_resident(l: Residents.Life, peer: int, b: Body, way: String, d: float) -> String:
	var slot := l.one.slot
	var me := Players.id_of(peer)
	var name_ := Minds.who(me)
	var like := minds.memory.opinion(slot, name_, Clock.game_s)
	var calm := float(l.one.traits.calm)
	var brave := float(l.one.traits.brave)
	var r: Tempers.Row = tempers.rows.get(l)
	var fights := r != null and r.how != Tempers.How.NONE
	if way == "calm":
		return _soothe(l, peer, b, r, d, like)
	if minds.busy.has(l) or l.scared > 0.0 and way == "greet":
		return "busy"
	if not fights:
		minds.said_to.emit(peer, l, {"greet": "greet", "taunt": "taunt", "provoke": "provoke"}[way])
	match way:
		"greet":
			if fights:
				return "busy"
			_line(l.one.id, "greet_cold" if like < -0.3 else ("greet_warm" if like > 0.3 else ("greet_shy" if float(l.one.traits.social) < 0.3 else "greet_plain")), slot)
			minds.deed_seen("met", l, peer, 0.8)
			if like > -0.3 and residents.halt(l, 1.5, b.at()):
				l.gesture = 1
			return "greets"
		"taunt":
			_asked[_key(l.one.id, me)] = Clock.tick_count
			if fights or l.gesture == Residents.HANDS:
				if r != null and r.foe == me:
					r.anger = minf(r.anger + 0.2, 1.6)
				return "busy"
			if like > 0.4 or calm > 0.68 and float(l.one.traits.social) > 0.5:
				_line(l.one.id, "taunt_laughs", slot)
				return "laughs"
			minds.deed_seen("insult", l, peer, 0.9)
			if calm > 0.62:
				_line(l.one.id, "taunt_ignores", slot)
				return "ignores"
			if brave < 0.42:
				_line(l.one.id, "taunt_hurt", slot)
				if brave < 0.22 and residents.detour(l, b.at()):
					return "walks"
				return "hurt"
			_line(l.one.id, "taunt_bites", slot)
			tempers.provoke(l, me, "taunt")
			residents.halt(l, 2.5, b.at())
			return "bites"
		"provoke":
			_asked[_key(l.one.id, me)] = Clock.tick_count
			if l.gesture == Residents.HANDS:
				return "busy"
			if fights:
				if r.foe != me and calm < 0.5 and d < 6.0:
					r.foe = me             # leave them, take me
					_line(l.one.id, "provoke_takes", slot)
					return "turns"
				return "busy"
			minds.deed_seen("insult", l, peer, 0.95)
			if calm > 0.6 and brave < 0.8:
				_line(l.one.id, "provoke_ignores", slot)
				return "ignores"
			if brave < 0.4:
				_line(l.one.id, "provoke_scared", slot)
				l.fright = b.at()
				residents._flee(l)
				return "runs"
			_line(l.one.id, "provoke_takes", slot)
			tempers.provoke(l, me, "provoke")
			residents.halt(l, 2.5, b.at())
			return "takes"
	return ""


static func _key(whom: int, by: int) -> String:
	return "%d %d" % [whom, by]


## One calm word. What it takes depends on how far it has gone.
func _soothe(l: Residents.Life, peer: int, b: Body, r: Tempers.Row, d: float, like: float) -> String:
	var slot := l.one.slot
	var me := Players.id_of(peer)
	var c: Dictionary = row.calm
	var calm := float(l.one.traits.calm)
	if l.gesture == Residents.HANDS or _hands_up(l.one.id):       # to somebody we hold up: they do as they are told, and hang up
		_line(l.one.id, "calm_hands", slot)
		minds.hush(l)
		residents.steady[l] = Clock.tick_count + 20 * Clock.TICK_HZ
		return "hands"
	if l.scared > 0.0 or l.gesture == Residents.COWER or l.nerve >= 0.0 and r == null:
		if b.arms.armed():
			return "runs"
		l.scared *= 1.0 - float(c.fear) - 0.4 * calm
		if l.gesture == Residents.COWER:
			residents.let_go(l)
		l.nerve = -1.0
		if l.scared < 3.0:
			l.scared = 0.0
			l.fled = false
			_line(l.one.id, "calm_scared", slot)
			minds.deed_seen("peace", l, peer, 0.9)
			return "breathes"
		return "runs"
	if r == null:
		if b.aiming and b.arms.armed():        # no quarrel, but nobody is fine with that
			_line(l.one.id, "calm_gun", slot)
			return "gun"
		_line(l.one.id, "calm_for_what", slot)
		return "fine"
	var s: Soothed = _soothed.get(l)
	if s == null:
		s = Soothed.new()
		_soothed[l] = s
	var first := s.got == 0.0 and s.tick < 0
	if first and calm < float(c.hot):
		s.tick = Clock.tick_count
		r.anger = minf(r.anger + float(tempers.row.anger.told) * Tempers.temper(l), 1.6)
		_line(l.one.id, "calm_worse", slot)
		return "worse"
	var much := float(c.base) + float(c.trait) * calm + float(c.like) * like
	if b.arms.armed():
		if b.aiming:
			_line(l.one.id, "calm_gun", slot)
			return "gun"
		much -= float(c.gun)
	if minds.strange.is_valid() and bool(minds.strange.call(peer)):
		much -= float(c.masked)
	if started(me, l.one.id) == me:
		much -= float(c.struck)
	if d > float(c.near):
		much *= 0.6
	if _s(s.tick) < float(c.early[0]):
		much *= float(c.early[1])
	s.tick = Clock.tick_count
	s.got += maxf(much, 0.03)
	r.anger = maxf(r.anger - much * 0.5, 0.1)
	var need := float(c.need[["anger", "fists", "gun", "chase"][r.how]])
	if s.got < need:
		_line(l.one.id, "calm_gun" if much < 0.06 and b.arms.armed() else "calm_some", slot)
		return "some"
	_line(l.one.id, "calm_lowers" if r.how == Tempers.How.GUN else "calm_takes", slot)
	var other: Residents.Life = residents.out.get(r.foe)
	_peace(l, peer)
	if other != null and tempers.rows.has(other) and (tempers.rows[other] as Tempers.Row).foe == l.one.id:
		_peace(other, peer)            # it takes two
	return "settles"


func _hands_up(id: int) -> bool:
	return residents.strays.list.any(func(s: Strays.Stray) -> bool: return s.id == id and s.pose == Residents.HANDS)


func _peace(l: Residents.Life, peer: int) -> void:
	_use("settled")
	_soothed.erase(l)
	tempers.stop(l, true)
	minds.hush(l)
	minds.deed_seen("peace", l, peer, 0.95)
	residents.let_go(l)


# ------------------------------------------------------------------------------------------------------------- officers
func _to_officer(id: int, peer: int, b: Body, way: String) -> void:
	var o := officer(id)
	var u: Police.Unit = o.unit
	var me := Players.id_of(peer)
	var c := u.force.book.case_of(me)
	if police.workwear != null and police.workwear.fooled(id, peer):
		c = null                       # they don't know who that is
	var how := ""
	match way:
		"greet":
			_line(id, "officer_greet" if c == null else "officer_no")
			how = "greets"
		"taunt", "provoke":
			var was: Array = _rude.get(peer, [-100000, 0.0])
			var sum := (float(was[1]) if _s(int(was[0])) < float(row.officer.s) else 0.0) + 1.0 / float(row.officer[way])
			_rude[peer] = [Clock.tick_count, sum]
			if c == null and sum > 0.99:
				_rude.erase(peer)
				_case += 1
				police.catch_at(o, "disorder", me, b)
				_line(id, "officer_disorder")
				how = "ticket"
			else:
				_line(id, "officer_" + way)
				how = "warns"
		"calm":
			if c == null:
				_line(id, "officer_calm")
				how = "fine"
			elif b.arms.armed():
				_line(id, "officer_drop")
				how = "drop"
			elif c.level == 1 and c.what in row.officer.soft and _once(me, "let off %d" % u.force.n):
				_line(id, "officer_lets_go")
				c.why = "let off"
				police._end(c, false)
				police._tell_heat()
				_free[me] = Clock.tick_count + int(float(row.carry.grace) * Clock.TICK_HZ)
				how = "lets_go"
			elif Vector2(b.velocity.x, b.velocity.z).length() < 1.0:
				_line(id, "officer_hands")     # they see there is nothing in them: nobody shoots
				police._calm[me] = 1.0
				how = "hands"
			else:
				_line(id, "officer_no")
				how = "no"
	answered.emit(id, peer, way, how)


## The first time in a game day? Then it isn't any more.
func _once(id: int, what: String) -> bool:
	var key := "%s %s" % [Minds.who(id), what]
	if int(_strikes.get(key, -1)) == Clock.day():
		return false
	_strikes[key] = Clock.day()
	return true


# ------------------------------------------------------------------------------------------------------- who started it
func _blow(id: int, _zone: int, _at: Vector3, by: int, amount: float, _health: float, sure: bool) -> void:
	if not sure or by == 0 or by == id or amount <= 0.0:
		return
	var key := _pair(id, by)
	var f: Array = _first.get(key, [by, -100000])
	if _s(int(f[1])) > FORGET:
		f[0] = by
	f[1] = Clock.tick_count
	_first[key] = f
	if Players.is_city(by):
		var b := minds.combat._body(by)
		if b != null and b.arms.armed():
			_drew[by] = Clock.tick_count


## Whichever of the two landed the first blow of what is going on between them, 0 = nothing is.
func started(a: int, b: int) -> int:
	var f: Array = _first.get(_pair(a, b), [0, -100000])
	return int(f[0]) if _s(int(f[1])) < FORGET else 0


## Did `by` talk them into it?
func provoked(whom: int, by: int) -> bool:
	return _s(int(_asked.get(_key(whom, by), -1000000))) < float(row.provoke.taunt_s)


## minds.gd: what those who see it make of somebody getting hurt. what: assault, killing.
func judge(what: String, id: int, by: int, zone: int) -> String:
	var b := minds.combat._body(by)
	var gun := b != null and b.arms.armed()
	var said: String = heroes.call(id, what == "killing" or gun) if heroes.is_valid() else ""
	if said != "":
		return said
	var out := "wounding" if what == "assault" and gun and zone in LIMBS else what
	if not Players.is_city(id) or started(id, by) != id and _s(int(_drew.get(id, -1000000))) > 20.0:
		return out
	var asked := provoked(id, by)
	var armed := _s(int(_drew.get(id, -1000000))) < 30.0
	if what == "killing" or gun:
		return "self_defense" if armed and not asked else out
	return "brawl" if asked else "fight"


# ------------------------------------------------------------------------------------------------------- a gun that shows
static func long_shown(b: Body) -> bool:
	return b.back != "" or b.arms.cur in [Arms.Slot.LONG_A, Arms.Slot.LONG_B]


## Which part of town, by the names on the map.
func part_of_town(at: Vector3) -> String:
	var best := "The Waterfront"
	var least := INF
	for n: Array in names:
		var d := Vector2(at.x - float(n[1]), at.z - float(n[2])).length()
		if d < least:
			least = d
			best = String(n[0])
	return best


## How nervous it takes there until somebody calls.
func limit_at(at: Vector3) -> float:
	var c: Dictionary = row.carry.calls
	return float(c.get(part_of_town(at), c.any))


func worry_of(peer: int) -> float:
	return (_worry[peer] as Worry).sum if _worry.has(peer) else 0.0


## minds.gd: one of them has just seen it. kind: hip, back, hand.
func _noticed(l: Residents.Life, peer: int, kind: String, how: float) -> void:
	var b: Body = players.bodies[peer]
	var w: Worry = _worry.get(peer)
	if w == null:
		w = Worry.new()
		_worry[peer] = w
	var brave := float(l.one.traits.brave)
	w.sum += float(row.carry.worry[kind]) * (1.35 - brave)
	_use("saw_" + kind)
	if kind == "hip":
		if float(l.one.traits.social) > 0.6:
			_line(l.one.id, "hip", l.one.slot)
		return
	if l.scared <= 0.0 and brave < float(row.carry.avoid) and l.at.distance_to(b.at()) < float(row.carry.near) and residents.detour(l, b.at()):
		_use("crossed")
		if float(l.one.traits.social) > 0.5:
			_line(l.one.id, "avoids", l.one.slot)
	elif float(l.one.traits.social) > 0.5:
		_line(l.one.id, "long_gun", l.one.slot)
	if w.sum < limit_at(b.at()) or _s(w.tick) < float(row.carry.again) or float(l.one.traits.honest) < 0.35 or minds.busy.has(l) or police.book.case_of(Players.id_of(peer)) != null:
		return
	if w.case == 0 or _s(w.tick) > float(row.carry.again):
		_case += 1
		w.case = 500000 + _case
	w.tick = Clock.tick_count
	w.sum *= 0.4
	var rec := minds.deed_seen("long_gun", l, peer, how)
	rec.case = w.case
	var crime := rec.duplicate(true)
	crime.merge({"by": Players.id_of(peer), "witness": l.one.id, "y": b.at().y, "case": w.case}, true)
	minds.call_in(l, crime)
	_use("called")


func _tick(dt: float) -> void:
	if Clock.tick_count % 30 != 7 or Game.state == null:
		return
	var t0 := Cost.begin()
	var s := 30.0 * dt
	for l: Residents.Life in _soothed.keys():
		var x: Soothed = _soothed[l]
		x.got = maxf(x.got - float(row.calm.fades) * s, 0.0)
		if _s(x.tick) > 40.0 or not tempers.rows.has(l):
			_soothed.erase(l)
	for peer: int in _worry.keys():
		var w: Worry = _worry[peer]
		w.sum = maxf(w.sum - float(row.carry.forgets) * s, 0.0)
		if w.sum <= 0.0 and _s(w.tick) > float(row.carry.again) or not players.bodies.has(peer):
			_worry.erase(peer)
	if Clock.tick_count % 1800 < 30:
		for d: Dictionary in [_asked, _drew]:
			for k: Variant in d.keys():
				if _s(int(d[k])) > 180.0:
					d.erase(k)
		for k: String in _first.keys():
			if _s(int(_first[k][1])) > 180.0:
				_first.erase(k)
	Cost.end(&"social", t0)


# ------------------------------------------------------------------------------------------- what the police ask of it
## Does an officer who isn't after them want a word about what they carry?
func minded(id: int, b: Body, d: float) -> bool:
	return d < float(row.carry.looks) and b.mode != Body.Mode.RIDE and long_shown(b) and Clock.tick_count >= int(_free.get(id, 0)) and not minds._at_the_range(b.at())


## A case that is over once the gun is out of sight, or that somebody only needs a talking to about.
func small(c: Book.Case) -> bool:
	return c.level == 1 and row.checks.has(c.what)


## In sight of an officer: have they put it away?
func put_away(c: Book.Case, id: int, b: Body, o: Officer) -> bool:
	if c.what != "long_gun" or c.level > 1 or long_shown(b) or b.mode == Body.Mode.RIDE:
		return false
	if o != null:
		_line(o.id, "check_thanks")
	c.why = "put away"
	police._end(c, false)
	police._tell_heat()
	_use("put_away")
	return true


## An officer has somebody in front of them who stands still: a word, a ticket, or the gun is gone. dt: s.
func check(o: Officer, id: int, b: Body, c: Book.Case, dt: float) -> void:
	_checks[id] = float(_checks.get(id, 0.0)) + dt
	if float(_checks[id]) < 2.4:
		return
	_checks.erase(id)
	var f: Police.Force = (o.unit as Police.Unit).force
	var x: Dictionary = row.checks[c.what]
	var peer := Players.peer_of(id)
	var line := String(x.line)
	var again := not _once(id, c.what)
	if bool(x.get("takes", false)) and again:
		line = "check_gun_again"
		for i: int in [Arms.Slot.LONG_A, Arms.Slot.LONG_B]:
			b.arms.carried[i] = {}
			if b.arms.cur == i:
				b.arms.cur = 0
	var fine := mini(int(x.fine) * (2 if again else 1), Wallet.has(peer))
	if fine > 0:
		Wallet.change(peer, -fine, &"fine")
	_line(o.id, line)
	_free[id] = Clock.tick_count + int(float(row.carry.grace) * Clock.TICK_HZ)
	if c.suspects.erase(id) and c.suspects.is_empty():
		c.why = "checked"
		police._end(c, false)
	police._tell_heat()
	_use("checked")
	Events.post(&"police_checked", [peer, f.n, c.what, fine])
