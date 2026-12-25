extends Node
## What a shot is for. A bullet in the leg puts somebody on the ground, one in the arm makes them let go of what they hold,
## one past the ear makes them duck, and enough of those make them run or put their hands up. How much it takes is their
## nerve. Works on residents who fight (src/pop/tempers.gd and whoever else leads a body of src/pop/strays.gd) and on
## officers (src/police/officer.gd); players decide for themselves.
##
## Host only. Numbers in data/combat/intent.json.

const Combat := preload("res://src/combat/combat.gd")
const Targets := preload("res://src/combat/targets.gd")
const Residents := preload("res://src/pop/residents.gd")
const Strays := preload("res://src/pop/strays.gd")
const Tempers := preload("res://src/pop/tempers.gd")
const Minds := preload("res://src/pop/minds.gd")
const Officer := preload("res://src/police/officer.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/combat/intent.json"
const DT := 1.0 / 60.0
const FLY := 60.0                  # m a bullet still scares

enum How { FINE, PINNED, ROUTED }

## How somebody holds up.
class Nerve:
	var p := 0.0                   # pressure
	var by := 0                    # who does it to them
	var from := Vector3.ZERO
	var said := 0                  # tick they may say so again

signal wounded(id: int, limb: String)      # leg, arm
signal broke(id: int, how: String)         # routed, gives_up, warned

var combat: Combat
var players: Players
var residents: Residents
var minds: Minds
var tempers: Tempers
var police: Node = null
var row: Dictionary = {}
var nerves: Dictionary = {}        # person id -> Nerve
var used: Dictionary = {}


func setup(p_minds: Minds, p_tempers: Tempers) -> void:
	minds = p_minds
	tempers = p_tempers
	residents = minds.residents
	combat = minds.combat
	players = minds.players
	row = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


func _ready() -> void:
	if not Net.is_host():
		return
	combat.shot.connect(_shot)
	combat.hit.connect(_hit)
	residents.strays.nerve = _think
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
		residents.strays.nerve = Callable()
	nerves.clear()


func _use(what: String) -> void:
	used[what] = int(used.get(what, 0)) + 1


# ------------------------------------------------------------------------------------------------------------------ nerve
func brave_of(id: int) -> float:
	if Officer.is_one(id):
		return float(row.officers)
	var l: Residents.Life = residents.out.get(id)
	return float(l.one.traits.brave) if l != null else 0.5


## 0 .. 1 is steady, from 1 on they are pinned.
func strain(id: int) -> float:
	var n: Nerve = nerves.get(id)
	return n.p / (float(row.nerve.base) + float(row.nerve.brave) * brave_of(id)) if n != null else 0.0


func how(id: int) -> How:
	var x := strain(id)
	return How.ROUTED if x >= float(row.nerve.rout) else (How.PINNED if x >= 1.0 else How.FINE)


func press(id: int, much: float, by: int, from: Vector3) -> void:
	var n: Nerve = nerves.get(id)
	if n == null:
		n = Nerve.new()
		nerves[id] = n
	n.p = minf(n.p + much, float(row.pressure.most))
	n.by = by
	n.from = from


func _tick(dt: float) -> void:
	if nerves.is_empty():
		return
	var t0 := Cost.begin()
	for id: int in nerves.keys():
		var n: Nerve = nerves[id]
		n.p -= float(row.pressure.fades) * dt
		if n.p <= 0.0:
			nerves.erase(id)
	Cost.end(&"intent", t0)


## Everybody who has a body and could shoot or swing: residents and officers.
func _in_it() -> Dictionary:
	var out := {}
	for s: Strays.Stray in residents.strays.list:
		if s.lead.is_valid():
			out[s.id] = s.body
	if police != null:
		for u: RefCounted in police.units:
			for o: Officer in u.crew:
				if o.body != null and not o.dead:
					out[o.id] = o.body
	return out


## A bullet that goes by. It counts for whoever it wasn't fired by or with.
func _shot(id: int, _gun: String, from: Vector3, rays: PackedVector3Array, _mine: bool) -> void:
	var fighters := _in_it()
	var p: Dictionary = row.pressure
	var ours := Officer.is_one(id)
	var way := rays[0]
	var end := FLY
	if not fighters.is_empty():
		var wall := combat._wall(from, from + way * FLY)
		if not wall.is_empty():
			end = from.distance_to(wall.at) + 0.5
	var close := false
	for who: int in fighters:
		if who == id or ours and Officer.is_one(who):
			continue
		var b: Body = fighters[who]
		var head := b.at() + Vector3.UP * 1.3
		var along := clampf((head - from).dot(way), 0.0, end)
		var off := head.distance_to(from + way * along)
		if along > 1.0 and off < float(p.near):
			press(who, float(p.shot) * (1.0 - 0.5 * off / float(p.near)), id, from)
			close = close or off < 0.6
	# Up in the air or into the ground, with people squaring up around: they get the message.
	if close or not Players.peer_of(id) > 0 or Players.is_city(id):
		return
	for l: Residents.Life in tempers.rows.keys():
		var r: Tempers.Row = tempers.rows[l]
		var at := tempers._where(l)
		if at.distance_to(from) > float(p.warn_far) or r.foe != id and r.how != Tempers.How.FISTS:
			continue
		press(l.one.id, float(p.warn), id, from)
		if r.how in [Tempers.How.NONE, Tempers.How.FISTS, Tempers.How.CHASE] and strain(l.one.id) >= float(row.fists.warn):
			_warned(l, from)


## Whoever only had their fists has seen enough.
func _warned(l: Residents.Life, from: Vector3) -> void:
	_use("warned")
	broke.emit(l.one.id, "warned")
	minds.say(l, minds.talk.line(l.one.slot, "warned"))
	tempers.stop(l, false)
	if l.mode != Residents.M.BODY:
		l.fright = from
		l.held = 0.0
		residents._flee(l)


# ----------------------------------------------------------------------------------------------------------------- wounds
func _hit(id: int, zone: int, _at: Vector3, by: int, amount: float, health: float, sure: bool) -> void:
	if not sure or by == 0 or by == id or not (Players.is_city(id) or Officer.is_one(id)):
		return
	var from: Array = tempers._find(by)
	var at: Vector3 = from[0] if not from.is_empty() else Vector3.ZERO
	if health <= 0.0:
		var mine := combat._body(id)
		if mine != null:
			for who: int in _in_it():
				var b := combat._body(who)
				if who != by and Officer.is_one(who) == Officer.is_one(id) and b != null and b.at().distance_to(mine.at()) < float(row.pressure.friend_far):
					press(who, float(row.pressure.friend), by, at)
		nerves.erase(id)
		return
	if amount <= 0.0 or from.is_empty() or from[1] == null or not (from[1] as Body).arms.armed():
		return
	press(id, float(row.pressure.hit), by, at)
	var l: Residents.Life = residents.out.get(id)
	var b := combat._body(id)
	if b == null:
		return
	if zone in [Targets.Zone.LEG_L, Targets.Zone.LEG_R] and amount >= float(row.leg.least):
		var brave := brave_of(id)
		var s := lerpf(float(row.leg.down[1]), float(row.leg.down[0]), brave)
		if b.mode == Body.Mode.DOWN:
			b.stun = maxf(b.stun, s)
		elif b.mode != Body.Mode.RIDE:
			b.fall(Vector3.ZERO, s)
		_use("leg")
		wounded.emit(id, "leg")
		if l != null:
			minds.say(l, minds.talk.line(l.one.slot, "leg"))
			if brave < float(row.leg.brave):
				drop(id)
				tempers.stop(l, false)
	elif zone in [Targets.Zone.ARM_L, Targets.Zone.ARM_R] and amount >= float(row.arm.least):
		var had := drop(id)
		_use("arm")
		wounded.emit(id, "arm")
		if l != null and had:
			minds.say(l, minds.talk.line(l.one.slot, "arm"))


## What is in their hands falls. false: nothing was.
func drop(id: int) -> bool:
	var b := combat._body(id)
	if b == null or not b.arms.armed():
		return false
	combat._give(b, {}, b.arms.let_go())
	return true


# ---------------------------------------------------------------------------------------------------- what they do about it
## strays.gd, every step of somebody who is led: what their own mind wants, and what is left of it under fire.
func _think(s: Strays.Stray, c: Cmd) -> Cmd:
	var x := how(s.id)
	if x == How.FINE:
		return c
	var n: Nerve = nerves[s.id]
	var l: Residents.Life = residents.out.get(s.id)
	var r: Tempers.Row = tempers.rows.get(l) if l != null else null
	if r != null and r.how != Tempers.How.NONE:        # somebody with a job to do only ducks
		if _gives_up(s, n):
			_hands_up(s, l, n)
			return null
		if x == How.ROUTED:
			_use("routed")
			broke.emit(s.id, "routed")
			minds.say(l, minds.talk.line(l.one.slot, "routed"))
			drop(s.id)
			s.from = n.from
			tempers.stop(l, false)
			return null
	if Clock.tick_count >= n.said and l != null:
		n.said = Clock.tick_count + 8 * Clock.TICK_HZ
		_use("pinned")
		minds.say(l, minds.talk.line(l.one.slot, "pinned"))
	return duck(c, s.body, n.from, false)


## Down, no shooting, and out of the line if that is to be had.
static func duck(c: Cmd, b: Body, from: Vector3, back: bool) -> Cmd:
	c.hands = 0
	c.buttons &= ~Cmd.B.AIM
	var away := (b.at() - from) * Vector3(1, 0, 1)
	c.yaw = atan2(away.x, away.z)
	if back:
		c.move = Vector2(0, -1.0)
	else:
		c.stance = Body.Stance.CROUCH
		c.move = Vector2(0.5 if (hash(b.get_instance_id()) + Clock.tick_count / 70) % 2 == 0 else -0.5, -0.25)
	return c


func _gives_up(s: Strays.Stray, n: Nerve) -> bool:
	var g: Dictionary = row.gives_up
	var brave := brave_of(s.id)
	var w: RefCounted = combat.wounds.get(s.id)
	if w != null and float(w.get("health")) < float(g.health) and brave < 0.95:
		return true
	return brave < float(g.brave) and _covered(s.body, n.by, float(g.far))


## Does that one hold a gun on them?
func _covered(b: Body, by: int, far: float) -> bool:
	var o: Array = tempers._find(by)
	if o.is_empty() or o[1] == null:
		return false
	var g: Body = o[1]
	if not g.arms.armed() or not (g.aiming or g.arms.raised > 0.0) or g.at().distance_to(b.at()) > far:
		return false
	var to := b.at() + Vector3.UP - g.barrel()
	return to.normalized().dot(g.aim_dir()) > 0.97


func _hands_up(s: Strays.Stray, l: Residents.Life, n: Nerve) -> void:
	_use("gives_up")
	broke.emit(s.id, "gives_up")
	drop(s.id)
	minds.say(l, minds.talk.line(l.one.slot, "surrenders"))
	var by := n.by
	var t := {"left": float(row.gives_up.s)}
	tempers.stop(l, false)
	residents.steady[l] = Clock.tick_count + 60 * Clock.TICK_HZ
	s.from = n.from
	nerves.erase(s.id)
	s.lead = func(me: Body) -> Cmd:
		t.left = float(row.gives_up.s) if _covered(me, by, 12.0) else float(t.left) - DT
		if float(t.left) <= 0.0:
			residents.steady.erase(l)
			s.pose = 0
			return null
		s.pose = Residents.HANDS
		var c := Cmd.new()
		c.yaw = me.look_yaw
		return c


# --------------------------------------------------------------------------------------------------------------- officers
## Asked by an officer about to shoot. FINE: go on.
func officer(o: Officer) -> How:
	var x := how(o.id)
	if x != How.FINE:
		var n: Nerve = nerves[o.id]
		if Clock.tick_count >= n.said:
			n.said = Clock.tick_count + 10 * Clock.TICK_HZ
			_use("cop_pinned")
			Net.calls.send(&"line", [o.id, minds.talk.line(-1, "cop_pinned"), 2.0])
		return How.ROUTED if strain(o.id) >= float(row.back) else How.PINNED
	return x


func from_of(id: int) -> Vector3:
	return (nerves[id] as Nerve).from if nerves.has(id) else Vector3.ZERO
