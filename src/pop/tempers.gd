extends Node
## Tempers. Somebody who is bumped into, called names or hit gets angry, and how far that goes is up to who they are: a glare,
## a shout, a shove, a swing, and those who carry may go for the gun. Walking off cools it, so does a kind word.
##
## Whoever sees a crime may do more than run or call: the brave who carry draw on them, the brave who don't run after them,
## and some take their phone out and film it, which makes a far better witness. Two hotheads fall out without any player too.
## And people talk: what one saw their friends know a day later, only less exactly.
##
## Host only. Numbers in data/pop/tempers.json. A fight is a body from src/pop/strays.gd that is led from here.

const Minds := preload("res://src/pop/minds.gd")
const Memory := preload("res://src/pop/memory.gd")
const Senses := preload("res://src/pop/senses.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/pop/tempers.json"
const Life := Residents.Life
const M := Residents.M
const DT := 1.0 / 60.0
const EVERY := 6                   # ticks between two looks at everybody who is angry
const TOUCH := 0.72                # m between two people who bump into each other

enum How { NONE, FISTS, GUN, CHASE }

## Somebody who is angry with somebody.
class Row:
	var l: Life
	var foe := 0                   # person id
	var anger := 0.0
	var rung := -1                 # the last one they climbed
	var next := 0.0                # s until the next
	var how := How.NONE            # what they are doing about it in the flesh

## Somebody who holds a phone up.
class Film:
	var l: Life
	var crime: Dictionary = {}
	var left := 0.0
	var on := 0.0
	var sharp := false

signal rung(l: Life, id: String, foe: int)      # they went that far
signal filmed(l: Life, crime: Dictionary)       # they have it on video

var minds: Minds
var residents: Residents
var players: Players
var rows: Dictionary = {}          # Life -> Row
var films: Dictionary = {}         # Life -> Film
var throwing := 1.0                # how often they throw each other about, times the usual
var used: Dictionary = {}          # what happened, how often; for the debug page and the tests
var row: Dictionary = {}
var spats := true
var _dice: RandomNumberGenerator
var _touched: Dictionary = {}      # Life -> tick they may be bumped again
var _chosen: Dictionary = {}       # Life -> case they have made up their mind about
var _turn := 0                     # whose turn it is to talk


func setup(p_minds: Minds) -> void:
	minds = p_minds
	residents = minds.residents
	players = minds.players
	row = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


func _ready() -> void:
	if not Net.is_host():
		return
	_dice = Game.state.rng.stream("tempers")
	residents.panic = row.panic
	residents.dice = _dice
	residents.dodged.connect(func(l: Life, _by: int) -> void:
		if float(l.one.traits.brave) > 0.4:
			minds.say(l, minds.talk.line(l.one.slot, "dodge")))
	minds.said_to.connect(_said_to)
	minds.combat.hit.connect(_hurt)
	Events.crime_seen.connect(_seen)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
		Events.crime_seen.disconnect(_seen)
	rows.clear()
	films.clear()


func _use(what: String) -> void:
	used[what] = int(used.get(what, 0)) + 1


# ---------------------------------------------------------------------------------------------------------- who and where
## [where they are, their body or null], or [] when they aren't about.
func _find(id: int) -> Array:
	if Players.is_city(id):
		var s: Body = players.strays.get(id)
		if s != null:
			return [s.at(), s]
		var l: Life = residents.close.get(id)
		return [l.at, null] if l != null else []
	var b: Body = players.bodies.get(Players.peer_of(id))
	return [b.at(), b] if b != null and b.health > 0.0 else []


static func temper(l: Life) -> float:
	return 0.45 + 1.15 * (1.0 - float(l.one.traits.calm))


## The furthest somebody goes, as a rung.
func most(l: Life) -> int:
	var n := -1
	var ladder: Array = row.ladder
	for i in ladder.size():
		if float(l.one.traits.brave) >= float(ladder[i].nerve) and (String(ladder[i].id) != "weapon" or l.one.gun != ""):
			n = i
	return n


# ----------------------------------------------------------------------------------------------------------------- anger
func provoke(l: Life, by: int, what: String, times: float = 1.0) -> void:
	if by == l.one.id or l.mode == M.GONE or l.mode == M.IN or minds.busy.has(l):
		return
	var r: Row = rows.get(l)
	if r == null:
		r = Row.new()
		r.l = l
		r.foe = by
		r.next = 0.25
		rows[l] = r
	elif r.foe != by and r.anger > 0.5:
		return                         # one at a time
	r.foe = by
	r.anger = minf(r.anger + float(row.anger[what]) * temper(l) * times, 1.6)
	_use(what)


func _said_to(peer: int, l: Life, what: String) -> void:
	var id := Players.id_of(peer)
	match what:
		"insult": provoke(l, id, "insult")
		"threaten":
			if float(l.one.traits.brave) > 0.6:
				provoke(l, id, "threat")
		"greet", "bribe":
			var r: Row = rows.get(l)
			if r != null and r.foe == id and r.how == How.NONE:
				r.anger -= float(row.sorry) * (0.5 + float(l.one.traits.calm))
				_use("sorry")


## Hit with fists they may hit back; shot at, only somebody very brave with a gun of their own does.
func _hurt(id: int, _zone: int, _at: Vector3, by: int, amount: float, health: float, sure: bool) -> void:
	if not sure or by == 0 or by == id or health <= 0.0 or amount <= 0.0 or not Players.is_city(id) or not residents.out.has(id):
		return
	var l: Life = residents.out[id]
	var foe := _find(by)
	if foe.is_empty() or minds.busy.has(l):
		return
	var r: Row = rows.get(l)
	if r != null and r.how != How.NONE:
		return
	var b: Body = foe[1]
	var brave := float(l.one.traits.brave)
	if b != null and b.mode == Body.Mode.RIDE:
		return
	if b != null and b.arms.armed():
		if l.one.gun != "" and brave > float(row.ladder[4].nerve):
			provoke(l, by, "hit")
			_fight(l, by, How.GUN)
	elif brave > float(row.ladder[3].nerve):
		provoke(l, by, "hit")
		_fight(l, by, How.FISTS)
	_friends(l, by)


## Run into, or hit with something: as good as a blow, but nobody goes for a gun over it.
func barged(id: int, by: int) -> void:
	var foe := _find(by)
	if foe.is_empty() or foe[1] == null or (foe[1] as Body).arms.armed() or Players.is_city(by):
		return
	_hurt(id, 0, foe[0], by, 1.0, 100.0, true)


## Whoever is there with them doesn't just watch.
func _friends(l: Life, by: int) -> void:
	for k: int in l.one.knows + ([l.one.partner] if l.one.partner >= 0 else []):
		var f: Life = residents.lives[k]
		if residents.close.has(f.one.id) and f.mode != M.BODY and f.at.distance_to(_where(l)) < 9.0 and float(f.one.traits.brave) > 0.5 and not rows.has(f):
			provoke(f, by, "hit")
			_use("friend")


func _where(l: Life) -> Vector3:
	return minds._where(l)


# ------------------------------------------------------------------------------------------------------------- every tick
func _tick(dt: float) -> void:
	if Game.state == null:
		return
	var t0 := Cost.begin()
	_bumps()
	if Clock.tick_count % EVERY == 0:
		for l: Life in rows.keys():
			_climb(rows[l], dt * EVERY)
		for l: Life in films.keys():
			_roll(films[l], dt * EVERY)
		if spats and _dice.randf() < dt * EVERY / float(row.spat.every):
			_fall_out()
	_gossip()
	if Clock.tick_count % 900 == 0:
		_touched.clear()
		_chosen.clear()
	Cost.end(&"tempers", t0)


## Players who walk into people.
func _bumps() -> void:
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.mode != Body.Mode.GROUND or b.health <= 0.0:
			continue
		var v := Vector2(b.velocity.x, b.velocity.z)
		if v.length_squared() < 1.2:
			continue
		for l: Life in residents._around(b.at()):
			var to := Vector2(l.at.x - b.at().x, l.at.z - b.at().z)
			if to.length_squared() < TOUCH * TOUCH and absf(l.at.y - b.at().y) < 1.2 and to.dot(v) > 0.0 and l.seat < 0 and l.pose == 0 and Clock.tick_count >= int(_touched.get(l, 0)):
				_touched[l] = Clock.tick_count + 45
				var hard := v.length() > 4.6
				provoke(l, Players.id_of(peer), "barge" if hard else "bump")
				if l.held <= 0.0 and l.scared <= 0.0:
					l.aside = clampf(l.aside + 0.35 * signf(l.vel.cross(Vector3.UP).dot(Vector3(v.x, 0, v.y)) + 0.01), -1.0, 1.0)
				minds.deed_seen("bump", l, peer, 0.9)


## One rung at a time, as long as it makes them angrier than they are scared.
func _climb(r: Row, dt: float) -> void:
	var l := r.l
	if l.mode == M.GONE or l.mode == M.IN or not residents.out.has(l.one.id):
		rows.erase(l)
		return
	if r.how != How.NONE:              # busy with it, unless somebody stopped them for good
		var w: RefCounted = minds.combat.wounds.get(l.one.id)
		if l.mode != M.BODY or w != null and w.down() or not residents.strays.led(l.one.id):
			_enough(r)
		return
	var foe := _find(r.foe)
	if foe.is_empty() or l.mode == M.BODY or l.scared > 0.0 or l.gesture == Residents.HANDS:
		rows.erase(l)
		return
	var d := l.at.distance_to(foe[0])
	r.anger -= dt * float(row.away if d > 9.0 else row.cool)
	r.next -= dt
	if r.anger <= 0.05:
		rows.erase(l)
		residents.let_go(l)
		return
	if r.next > 0.0:
		return
	var ladder: Array = row.ladder
	var top := most(l)
	var want := -1
	for i in ladder.size():
		if r.anger >= float(ladder[i].from) and d <= float(ladder[i].far):
			want = i
	if want < 0:
		return
	if want > top:                     # they would, if they dared
		if r.rung >= top and r.anger > float(ladder[mini(top + 1, 4)].from) + 0.15 and top >= 0 and top < 2:
			minds.say(l, minds.talk.line(l.one.slot, "backs_off"))
			rows.erase(l)
			l.fright = foe[0]
			l.held = 0.0
			residents._flee(l)
			return
		want = top
	var n := mini(want, r.rung + 1)
	if n == 2 and d > float(ladder[2].far) and want > 2:
		n = 3                          # not within reach: straight at them
	if n < 0:
		return
	r.rung = maxi(r.rung, n)
	r.next = float(ladder[n].s) * (1.0 if n > 0 else 1.0 - 0.6 * r.anger)
	_do(r, String(ladder[n].id), foe)


func _do(r: Row, id: String, foe: Array) -> void:
	var l := r.l
	var at: Vector3 = foe[0]
	rung.emit(l, id, r.foe)
	_use(id)
	match id:
		"glare":
			residents.halt(l, 2.2, at)
		"shout":
			residents.halt(l, 2.6, at)
			l.gesture = Residents.FISTS if r.anger > 0.6 and float(l.one.traits.brave) > 0.5 else Residents.POINT
			minds.say(l, minds.talk.line(l.one.slot, "shout"))
		"shove":
			residents.halt(l, 1.8, at)
			l.gesture = Residents.SHOVE
			minds.say(l, minds.talk.line(l.one.slot, "shove"))
			shove(r.foe, (at - l.at) * Vector3(1, 0, 1))
		"swing":
			minds.say(l, minds.talk.line(l.one.slot, "swing"))
			_fight(l, r.foe, How.FISTS)
		"weapon":
			minds.say(l, minds.talk.line(l.one.slot, "draws"))
			_fight(l, r.foe, How.GUN)


## Two steps back for whoever it is.
func shove(id: int, way: Vector3) -> void:
	way = way.normalized()
	var o := _find(id)
	if o.is_empty():
		return
	var b: Body = o[1]
	if b == null:                      # a resident: they take it, and mind
		var l: Life = residents.close[id]
		l.aside = clampf(l.aside + 0.5, -1.0, 1.0)
		return
	if b.mode == Body.Mode.GROUND:
		minds.combat.stagger(id, way * 3.4, 0.45)


# ----------------------------------------------------------------------------------------------------------- in the flesh
func fighting() -> int:
	var n := 0
	for r: Row in rows.values():
		n += int(r.how != How.NONE)
	return n


## They go for somebody. false: too many are at it already.
func _fight(l: Life, foe: int, how: How) -> bool:
	if fighting() >= int(row.fight.most):
		return false
	var r: Row = rows.get(l)
	if r == null:
		r = Row.new()
		r.l = l
		r.foe = foe
		r.anger = 1.0
		rows[l] = r
	var b := residents.flesh(l.one.id, l.at)
	if b == null:
		rows.erase(l)
		return false
	minds.hush(l)
	films.erase(l)
	r.how = how
	r.foe = foe
	_use(["", "fists", "guns", "chases"][how])
	var slot := 0
	if how == How.GUN:
		b.arms.take(l.one.gun, 15, 15)
		slot = b.arms.has(l.one.gun)
	minds.combat.softer[l.one.id] = float(row.fight.soft)
	residents.steady[l] = Clock.tick_count + 60 * Clock.TICK_HZ
	var t := {"on": 0.0, "hit": 0.4, "stuck": 0.0, "was": b.at(), "warned": how != How.GUN, "slot": slot}
	var mind := func(me: Body) -> Cmd: return _lead(r, me, t)
	var fires := func(me: Body) -> void: minds.combat.fire(l.one.id, me, me.shot)
	return residents.strays.lead(l.one.id, mind, fires)


## Whatever they are up to, that was it. cool: they have calmed down, instead of running.
func stop(l: Life, cool: bool) -> void:
	for s in residents.strays.list:
		if s.id == l.one.id:
			s.lead = Callable()
			s.cool = cool
			if not s.body.arms.armed() or cool:
				s.body.arms.cur = 0
	residents.steady.erase(l)
	rows.erase(l)


## After somebody who runs off with something. false: they can't, or too many are at it already.
func chase(l: Life, foe: int) -> bool:
	return _fight(l, foe, How.CHASE)


func _enough(r: Row, line_: String = "") -> Cmd:
	r.how = How.NONE
	rows.erase(r.l)
	residents.steady.erase(r.l)
	if line_ != "":
		minds.say(r.l, minds.talk.line(r.l.one.slot, line_))
	return null


## One physics step of a fight, a chase, or holding somebody at gunpoint. null: it is over.
func _lead(r: Row, me: Body, t: Dictionary) -> Cmd:
	var l := r.l
	var brave := float(l.one.traits.brave)
	var foe := _find(r.foe)
	t.on = float(t.on) + DT
	t.hit = float(t.hit) - DT
	var most_s := float(row.crime.chase["for"] if r.how == How.CHASE else row.fight["for"])
	var quits: Array = row.fight.quits
	if foe.is_empty():
		return _enough(r)
	if float(t.on) > most_s:
		return _enough(r, "gives_up")
	var health := me.health
	if minds.combat.wounds.has(l.one.id):
		health = minds.combat.wounds[l.one.id].health
	if health < lerpf(float(quits[0]), float(quits[1]), brave):
		return _enough(r, "scared")
	var o: Body = foe[1]
	var at: Vector3 = foe[0]
	var to := (at - me.at()) * Vector3(1, 0, 1)
	var d := to.length()
	var down := o != null and o.mode == Body.Mode.DOWN
	if d > float(row.fight.far) * (1.6 if r.how != How.FISTS else 1.0) or o != null and o.mode == Body.Mode.RIDE and r.how != How.GUN:
		return _enough(r, "gives_up")
	if down and r.how != How.GUN and float(t.on) > 0.6 and not _on_them(r, t, o, brave):
		return _enough(r, "won")
	if o != null and not Players.is_city(r.foe) and o.arms.armed() and r.how != How.GUN and brave < 0.9:
		return _enough(r, "gun")
	var c := Cmd.new()
	var aim := at + Vector3.UP * (1.25 if not down else 0.3) - me.barrel()
	c.aim_yaw = atan2(-aim.x, -aim.z)
	c.aim_pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
	c.yaw = c.aim_yaw
	c.pitch = c.aim_pitch
	if r.how == How.GUN:
		return _at_gunpoint(r, me, o, d, c, t)
	# Up to them, and swing. Somebody who is chased is brought down from behind.
	var reach := float(row.fight.reach)
	if d > reach:
		c.move = Vector2(0, 1)
		if d > 2.2:
			c.buttons |= Cmd.B.SPRINT
	elif d < reach * 0.6:
		c.move = Vector2(0, -0.5)
	elif o != null:
		c.move = Vector2(0.45 * sin(float(t.on) * 1.7 + l.one.slot), 0.0)
	if r.how == How.CHASE and d < 1.35:
		_use("tackles")
		minds.combat.knock(r.foe, to.normalized() * 2.6 + Vector3.UP * 0.5, 0.35)
		r.how = How.FISTS
		t.on = 0.0
		t.hit = 1.2
	elif d < reach + 0.35 and float(t.hit) <= 0.0:
		t.hit = _dice.randf_range(0.65, 1.25) - 0.2 * brave
		t.cover = _dice.randf() < 0.15 + 0.5 * float(l.one.traits.calm)
		if down:
			t.boots = int(t.get("boots", 1)) - 1
			t.hit = 0.85
			_use("kicks")
			c.hands |= Cmd.H.FIRE
		elif d < 1.1 and o != null and o.mode == Body.Mode.GROUND and not o.guards() and throwing > 0.0 and _dice.randf() < (0.05 + 0.12 * brave) * throwing:
			minds.combat.heave(l.one.id, r.foe, to.normalized())
			t.hit = 1.6
			_use("throws")
		else:
			c.hands |= Cmd.H.FIRE
	elif d < reach + 0.6 and bool(t.get("cover", false)) and float(t.hit) > 0.25:
		c.buttons |= Cmd.B.AIM         # fists up between two blows: the cooler ones think of that
	# Something in the way for too long: not worth it.
	if d > 2.0:
		t.stuck = float(t.stuck) + DT
		if float(t.stuck) > 1.6:
			if (t.was as Vector3).distance_to(me.at()) < 0.8:
				return _enough(r, "gives_up")
			t.was = me.at()
			t.stuck = 0.0
	return c


## The worst of them don't stop when somebody is down: a kick or three, never to the death.
func _on_them(r: Row, t: Dictionary, o: Body, brave: float) -> bool:
	if float(r.l.one.traits.calm) > 0.3 or brave < 0.4 or r.how == How.GUN:
		return false
	if not t.has("boots"):
		t.boots = _dice.randi_range(1, 3)
	var id := r.foe
	var w: RefCounted = minds.combat.wounds.get(id)
	return int(t.boots) > 0 and float(t.on) < 9.0 and o.health > 0.0 and (w == null or float(w.health) > 32.0)


## A word first. They shoot at somebody who has a gun out, and let everybody else walk.
func _at_gunpoint(r: Row, me: Body, o: Body, d: float, c: Cmd, t: Dictionary) -> Cmd:
	c.slot = int(t.slot)
	c.buttons = Cmd.B.AIM
	var wobble := 0.05 - 0.02 * float(r.l.one.traits.calm)
	c.aim_yaw += sin(float(t.on) * 2.3 + r.l.one.slot) * wobble
	c.aim_pitch += sin(float(t.on) * 3.1) * wobble * 0.6
	if o == null:
		return _enough(r)
	var danger := o.arms.armed() and (o.aiming or o.arms.raised > 0.0)
	if danger:
		t.danger = float(t.on)
	if not bool(t.warned):
		t.warned = true
		minds.say(r.l, minds.talk.line(r.l.one.slot, "drop_it"))
	var warn := float(row.crime.armed.warn)
	var mad := r.anger >= float(row.ladder[4].from)
	if float(t.on) > warn and (float(t.on) - float(t.get("danger", -99.0)) < 0.9 or mad and float(t.on) < warn + 3.0 and d < 12.0) and float(t.hit) <= 0.0 and me.arms.ads > 0.6 and d < 40.0:
		t.hit = _dice.randf_range(0.5, 1.1)
		c.hands |= Cmd.H.FIRE
		_use("shots")
	if float(t.on) > warn + 6.0 and float(t.on) - float(t.get("danger", -99.0)) > 6.0:
		return _enough(r, "lets_go")
	return c


# --------------------------------------------------------------------------------------------------- those who see a crime
func _seen(crime: Dictionary) -> void:
	var l: Life = residents.out.get(int(crime.get("witness", 0)))
	var by := int(crime.get("by", 0))
	if l == null or by == 0 or not Minds.is_player(by) or l.mode == M.BODY or l.mode == M.IN or l.pose == 2 or minds.busy.has(l) or not String(crime.what) in row.crime.what \
			or l.gesture == Residents.HANDS or int(_chosen.get(l, 0)) == int(crime.case) + 1 or rows.has(l):
		return
	var foe := _find(by)
	if foe.is_empty() or l.tier == Residents.Tier.ABSTRACT:
		return
	_chosen[l] = int(crime.case) + 1
	var b: Body = foe[1]
	var d := l.at.distance_to(foe[0])
	var brave := float(l.one.traits.brave)
	var honest := float(l.one.traits.honest)
	var c: Dictionary = row.crime
	if l.one.gun != "" and brave > float(c.armed.brave) and honest > 0.35 and d < float(c.armed.near) and b.mode != Body.Mode.RIDE and String(crime.what) != "threat":
		_use("defend")
		_fight(l, by, How.GUN)
	elif not b.arms.armed() and brave > float(c.chase.brave) and honest > 0.4 and d < float(c.chase.near) and String(crime.what) in c.chase.what and b.mode != Body.Mode.RIDE:
		minds.say(l, minds.talk.line(l.one.slot, "chase"))
		_fight(l, by, How.CHASE)
	elif d > float(c.film.from) and d < float(c.film.to) and float(l.one.traits.social) > float(c.film.social) and float(l.one.traits.calm) > float(c.film.calm) and films.size() < int(c.film.most) and l.nook.is_empty():
		film(l, crime)


func film(l: Life, crime: Dictionary) -> void:
	var f := Film.new()
	f.l = l
	f.crime = crime
	f.left = _dice.randf_range(float(row.crime.film["for"][0]), float(row.crime.film["for"][1]))
	films[l] = f
	residents.steady[l] = Clock.tick_count + int(f.left * Clock.TICK_HZ)
	l.nerve = -1.0
	_use("film")
	if _dice.randf() < 0.5:
		minds.say(l, minds.talk.line(l.one.slot, "films"))


## A few seconds of a steady hand, and it is as if they had stood right there.
func _roll(f: Film, dt: float) -> void:
	var l := f.l
	var foe := _find(int(f.crime.by))
	f.left -= dt
	if f.left <= 0.0 or foe.is_empty() or l.mode == M.BODY or l.mode == M.IN or l.scared > 0.0 or l.gesture == Residents.HANDS or minds.calling(l):
		films.erase(l)
		residents.steady.erase(l)
		if l.gesture == Residents.FILM:
			residents.let_go(l)
		if f.sharp and l.scared <= 0.0 and l.mode != M.BODY:
			var c := f.crime.duplicate(true)
			c.film = true
			filmed.emit(l, c)
			Events.post(&"crime_filmed", [c])
			minds.call_in(l, c)
		return
	var b: Body = foe[1]
	if l.held < 0.6 and not residents.halt(l, 1.2, foe[0]):
		return
	l.gaze = foe[0]
	l.gesture = Residents.FILM
	if b != null and l.at.distance_to(foe[0]) < 6.0 and b.arms.armed():
		l.fright = foe[0]              # too close
		f.left = 0.0
		f.sharp = false
		residents.let_go(l)
		residents._flee(l)
		return
	if f.sharp or minds.sees(l, b, true) <= 0.02:
		return
	f.on += dt
	if f.on >= float(row.crime.film.sharp):
		f.sharp = true
		var rec: Dictionary = f.crime
		var says := Senses.made_out(Minds.worn(int(rec.by)), 1.0 if l.at.distance_to(foe[0]) < 25.0 else 0.75)
		rec.desc = says
		rec.sure = 1.0
		if says.has("face"):
			rec.who = Minds.who(int(rec.by))
		minds.memory.add(l.one.slot, {"what": rec.what, "who": rec.who, "desc": says.duplicate(), "car": rec.car, "by_ear": false, "x": rec.x, "z": rec.z, "at": rec.at, "sure": 1.0, "case": rec.case})


# ----------------------------------------------------------------------------------------------------- among themselves
## Two hotheads who pass each other close to a player.
func _fall_out() -> void:
	var hot: Array = residents._real.filter(func(l: Life) -> bool: return l.mode == M.WALK and l.due == 0 and l.scared <= 0.0 and l.held <= 0.0 and l.nook.is_empty() and float(l.one.traits.calm) < float(row.spat.calm) and not rows.has(l))
	for a: Life in hot:
		for b: Life in hot:
			if a != b and a.at.distance_squared_to(b.at) < 6.0 and not a.one.knows.has(b.one.slot):
				spat(a, b)
				return


func spat(a: Life, b: Life) -> void:
	_use("spats")
	provoke(a, b.one.id, "spat")
	provoke(b, a.one.id, "spat")
	residents.halt(a, 3.0, b.at)
	residents.halt(b, 3.0, a.at)


## Everybody gets a chance to talk now and then; most have nothing worth telling.
func _gossip() -> void:
	var lives: Array = residents.lives
	var n := ceili(lives.size() / (float(row.talk.every) * Clock.TICK_HZ))
	for k in n:
		_turn = (_turn + 1) % lives.size()
		var l: Life = lives[_turn]
		if minds.memory.store.has(l.one.slot):
			tell(l)


## The worst they know, to one of their friends: whoever is with them, or somebody on the phone.
func tell(l: Life, to: Life = null, sure_of_it: bool = false) -> bool:
	if l.mode in [M.GONE, M.BODY] or l.scared > 0.0 or Residents.sleeps(l) and l.mode == M.IN:
		return false
	var worst := {}
	var now := Clock.game_s
	for r: Dictionary in minds.memory.of(l.one.slot):
		if float(Memory.deed(String(r.what)).grave) >= 2.0 and int(r.get("hops", 0)) < int(row.talk.hops) and not bool(r.by_ear) and Memory.left(r, now) > 0.1:
			if worst.is_empty() or Memory._weight(r, now) > Memory._weight(worst, now):
				worst = r
	if worst.is_empty():
		return false
	if to == null:
		var friends: Array = l.one.knows.duplicate()
		if l.one.partner >= 0:
			friends.append(l.one.partner)
		if friends.is_empty():
			return false
		to = residents.lives[int(friends[_dice.randi() % friends.size()])]
	if to.mode in [M.GONE, M.BODY]:
		return false
	var together := _together(l, to)
	if not together and not sure_of_it and (Residents.sleeps(to) or _dice.randf() > float(row.talk.phone)):
		return false
	var case := int(worst.get("case", 0))
	if minds.memory.of(to.one.slot).any(func(r: Dictionary) -> bool: return r.what == worst.what and int(r.get("case", 0)) == case and case != 0):
		return false                   # old news
	var desc := Memory.desc_left(worst, now)
	for k: String in ["face", "eyes", "beard", "hair", "blood", "dye"]:
		desc.erase(k)
	var rec := {"what": worst.what, "who": "", "desc": desc, "car": (worst.car as Dictionary).duplicate(), "by_ear": false, "x": worst.x, "z": worst.z, "at": worst.at,
		"sure": float(worst.sure) * float(row.talk.keeps), "case": case, "hops": int(worst.get("hops", 0)) + 1, "from": l.one.slot}
	minds.memory.add(to.one.slot, rec)
	_use("gossip")
	return true


static func _together(a: Life, b: Life) -> bool:
	if a.mode == M.IN and b.mode == M.IN and not a.plan.is_empty() and not b.plan.is_empty():
		var x: Days.Step = a.plan[a.k]
		var y: Days.Step = b.plan[b.k]
		return x.place == y.place and (x.act != Days.Act.HOME or a.one.unit == b.one.unit or a.one.knows.has(b.one.slot))
	return a.mode != M.IN and b.mode != M.IN and a.at.distance_to(b.at) < 6.0
