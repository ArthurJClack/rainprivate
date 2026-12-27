extends Node
## Robbing a store: point a gun at whoever stands at the register. What they do is up to who they are: most give in, some
## freeze, a few fight back. The host works all of it out; everyone else sees hands go up, a bag being filled and the bag.
##
##   aimed at -> SHOCK -> FILL (only while somebody keeps them covered) -> BAG on the counter
##                     -> FROZEN, until it wears off or somebody shouts -> FILL
##                     -> REFUSE: the button, or what lies under the counter
##
## The clerk and the customers are residents (src/pop/residents.gd puts them into the room); what they saw and who they call
## is src/pop/minds.gd's business, like with anything else. The button calls the police without anybody hearing it.
## Rooms and tills: data/interiors.json. Words: data/pop/lines.json.

const Players := preload("res://src/actors/players.gd")
const Senses := preload("res://src/pop/senses.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Minds := preload("res://src/pop/minds.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Doors := preload("res://src/doors/doors.gd")
const Props := preload("res://src/props/props.gd")
const Arms := preload("res://src/combat/arms.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Strays := preload("res://src/pop/strays.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const EVERY := 3                   # ticks between two looks
const DT := EVERY / 30.0
const COVER := 2.6                 # s after which someone who isn't aimed at any more dares something
const FILLING := 6.5               # s it takes them to empty the till
const PRYING := 3.2                # s it takes us
const REACH := 1.5                 # m to the register
const WHATS := 128                 # things to touch in one store: near()
const CALM := 7.0                  # s without a robber until they lower their hands

enum P { QUIET, SHOCK, FROZEN, FILL, BAG, REFUSE }
enum How { COMPLY, FREEZE, RESIST }

signal noted(what: String, sum: int)      # our own player: paid, locked, empty
signal changed(room: int)                 # any machine

class Store:
	var room: Rooms.Room
	var clerk: Life = null
	var phase := P.QUIET
	var t := 0.0                   # s in it
	var long := 0.0                # s FROZEN lasts
	var filled := 0.0              # 0 .. 1
	var by := 0                    # peer who started it
	var aimed := 99.0              # s since a gun pointed at the clerk
	var gone := 0.0                # s since a robber was in there
	var button := false
	var how := How.COMPLY
	var fights := false            # has the gun out
	var guard := 0.0               # s nobody has pointed at the one in uniform,
	var tame := false              #   who has their hands up
	var pry := 0.0
	var pry_by := 0
	var said: Array = []
	# What a client knows:
	var staffed := false
	var empty := false

var residents: Residents
var minds: Minds
var players: Players
var props: Props
var doors: Doors
var police: Node = null
var stores: Array[Store] = []       # the same numbers on every machine
var active: Array[int] = []        # those whose rooms are there
var dice: RandomNumberGenerator
var _state: Dictionary = {}
var vault: Node = null             # src/crime/store_security.gd: safes, wires, shelves, guards
var dye: Node = null               # src/economy/dye.gd: what the clerk may slip into the bag
var loads: Node = null             # src/smuggling/loads.gd: the money leaves in a bag like any other


## How likely someone with such a nature does what: [comply, freeze, resist], adds up to 1.
static func odds(traits: Dictionary) -> Array:
	var brave := float(traits.brave)
	var calm := float(traits.calm)
	var resist := clampf((brave - 0.55) * 1.7 + (0.5 - calm) * 0.25 + (float(traits.greedy) - 0.5) * 0.3, 0.0, 0.85)
	var freeze := (1.0 - resist) * clampf(0.62 - calm * 0.75 - brave * 0.15, 0.04, 0.6)
	return [1.0 - resist - freeze, freeze, resist]


static func react(traits: Dictionary, roll: float) -> How:
	var o := odds(traits)
	if roll < float(o[2]):
		return How.RESIST
	return How.FREEZE if roll < float(o[2]) + float(o[1]) else How.COMPLY


func setup(p_minds: Minds, p_props: Props, p_doors: Doors, rooms: Array[Rooms.Room], p_loads: Node) -> void:
	minds = p_minds
	residents = minds.residents
	players = residents.players
	props = p_props
	doors = p_doors
	loads = p_loads
	var first := rooms.filter(func(r: Rooms.Room) -> bool: return r.ready)      # the ones made by hand
	for r: Rooms.Room in first + rooms.filter(func(q: Rooms.Room) -> bool: return not q.ready):
		if r.row.has("clerk") or Rooms.kit(r).has("till"):
			var s := Store.new()
			s.room = r
			if r.ready:
				active.append(stores.size())
			stores.append(s)


## Its room came or went (src/interiors/interiors.gd).
func streamed(r: Rooms.Room, on: bool) -> void:
	for i in stores.size():
		if stores[i].room == r:
			active.erase(i)
			if on:
				active.append(i)
			elif stores[i].clerk != null:
				minds.busy.erase(stores[i].clerk)
				stores[i].clerk = null
				stores[i].phase = P.QUIET
			return


func _ready() -> void:
	Net.calls.on(&"store", _told)
	Net.calls.on(&"store_note", func(_from: int, x: Array) -> void: noted.emit(String(x[0]), int(x[1])))
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).tills = self)
	for b: Body in players.bodies.values():
		b.tills = self
	if not Net.is_host() or Game.state == null:
		return
	dice = Game.state.rng.stream("holdup")
	_state = Game.state.stores
	if loads != null:
		loads.bags.pocketed.connect(func(peer: int, sum: int, by: String) -> void:
			if by == "store":
				Net.calls.send(&"store_note", ["paid", sum], peer))
	Clock.tick.connect(_tick)
	Net.player_ready.connect(func(peer: int) -> void:
		for i in active:
			Net.calls.send(&"store", _word_of(i), peer))
	minds.said_to.connect(_shouted)
	players.fired.connect(_shot)


func _exit_tree() -> void:
	Net.calls.off(&"store")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	Net.calls.off(&"store_note")


# ------------------------------------------------------------------------------------------------------------- the money
## What is in the till by now.
func till(i: int) -> int:
	var s := stores[i]
	var row: Dictionary = s.room.row.till
	var kept: Dictionary = _state.get_or_add(s.room.id, {"sum": float(row.most) * 0.6, "at": Clock.game_s})
	var h := (Clock.game_s - float(kept.at)) / 3600.0
	return int(minf(float(kept.sum) + maxf(h, 0.0) * float(row.hour), float(row.most)))


func _emptied(i: int) -> int:
	var sum := maxi(till(i), int(stores[i].room.row.till.least) if stores[i].phase != P.QUIET and not stores[i].empty else 0)
	_state[stores[i].room.id] = {"sum": 0.0, "at": Clock.game_s}
	stores[i].empty = true
	return sum


# -------------------------------------------------------------------------------------------------------------- the tick
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 0 or stores.is_empty():
		return
	var t0 := Cost.begin()
	for i in active:
		_run(i)
	Cost.end(&"holdup", t0)


func _run(i: int) -> void:
	var s := stores[i]
	var near := false
	for b: Body in players.bodies.values():
		near = near or b.at().distance_squared_to(s.room.at) < 1600.0
	if s.phase == P.QUIET and not near:
		return
	_doors(s)
	_find_clerk(s)
	var c := s.clerk
	s.t += DT
	s.aimed += DT
	s.gone += DT
	var robber := 0
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.health <= 0.0 or b.mode != Body.Mode.GROUND and b.mode != Body.Mode.COVER or b.at().distance_to(s.room.at) > 24.0:
			continue
		var inside := s.room.holds(b.at())
		if c != null and _points_at(b, c.at) and (inside or minds.sees(c, b) > 0.05):
			s.aimed = 0.0
			robber = peer
		if inside and (peer == s.by or b.arms.armed()):
			s.gone = 0.0
	if s.phase == P.QUIET:
		s.empty = till(i) < 20
		if robber != 0:
			_start(i, robber)
	elif c == null:
		_over(s)                           # ran, or was shot
	else:
		_go_on(i)
	_pry(i)
	_say(i)


static func _points_at(b: Body, at: Vector3) -> bool:
	if not b.arms.armed() or not (b.aiming or b.arms.raised > 0.0):
		return false
	var dir := b.aim_dir()
	var to := at + Vector3.UP * 1.2 - b.barrel()
	var along := to.dot(dir)
	return along > 0.0 and along < 16.0 and (to - dir * along).length() < 0.6 + along * 0.02


## Residents have no bodies to push a door with.
func _doors(s: Store) -> void:
	if doors == null or s.room.kind == "plan":      # interiors.gd does those
		return
	for l: Life in residents.out.values():
		if l.mode == M.WALK and l.tier == Residents.Tier.REAL and l.at.distance_squared_to(s.room.at) < 100.0:
			for n in s.room.doors:
				var d: Doors.Door = doors.list[n]
				if d.goal == 0.0 and (d.at + Basis(Vector3.UP, d.yaw).x * 0.58).distance_squared_to(l.at) < 1.7:
					doors.use(n, l.at)


func _find_clerk(s: Store) -> void:
	var c := s.clerk
	if c != null and s.fights and (not players.strays.has(c.one.id) or (players.strays[c.one.id] as Body).stun >= Body.OUT):
		s.fights = false
		s.clerk = null
		c = null
	if c != null and (c.mode != M.OUT or c.nook.is_empty() or int(c.nook[0]) != s.room.door or int(c.nook[1]) != -1):
		if not s.fights or c.mode != M.BODY:
			minds.busy.erase(c)
			s.clerk = null
	if s.clerk == null:
		for l: Life in residents.out.values():
			if l.mode == M.OUT and not l.nook.is_empty() and int(l.nook[0]) == s.room.door and int(l.nook[1]) == -1:
				s.clerk = l


# --------------------------------------------------------------------------------------------------------------- a robbery
func _start(i: int, peer: int) -> void:
	var s := stores[i]
	s.by = peer
	s.t = 0.0
	s.filled = 0.0
	s.button = false
	s.fights = false
	s.gone = 0.0
	s.phase = P.SHOCK
	s.how = react(s.clerk.one.traits, dice.randf())
	minds.busy[s.clerk] = true
	s.clerk.nerve = -1.0               # was about to run: not any more
	minds.hush(s.clerk)
	residents.halt(s.clerk, 2.0, (players.bodies[peer] as Body).at())
	minds.deed("robbery", Players.id_of(peer), (players.bodies[peer] as Body).at())
	_customers(s, true)
	Events.post(&"shop_robbed", [s.room.id, peer, 0])


## Somebody helps themselves to what stands in the shop, in front of everybody (src/crime/cases.gd): the clerk needs no gun
## in the face for that, and the one in uniform isn't covered either.
func raid(i: int, peer: int) -> void:
	var s := stores[i]
	if not players.bodies.has(peer):
		return
	if s.phase == P.QUIET and s.clerk != null:
		_start(i, peer)
		return
	s.gone = 0.0
	if s.clerk == null:
		minds.deed("robbery", Players.id_of(peer), (players.bodies[peer] as Body).at())


func _to(s: Store, p: P) -> void:
	s.phase = p
	s.t = 0.0


func _go_on(i: int) -> void:
	var s := stores[i]
	var c := s.clerk
	if s.fights:
		if s.gone > CALM:
			_over(s)
		return
	var b: Body = players.bodies.get(s.by)
	if s.gone < CALM:
		residents.halt(c, 1.0, b.at() if b != null else c.at)
	_customers(s, false)
	var covered := s.aimed < COVER
	c.gesture = Residents.HANDS
	match s.phase:
		P.SHOCK:
			if s.t > 1.1 + 0.6 * (1.0 - float(c.one.traits.calm)):
				match s.how:
					How.COMPLY:
						_to(s, P.FILL)
						minds.say(c, minds.talk.line(c.one.slot, "till_yes"))
					How.FREEZE:
						s.long = 5.0 + 7.0 * (1.0 - float(c.one.traits.calm))
						_to(s, P.FROZEN)
						minds.say(c, minds.talk.line(c.one.slot, "till_freeze"))
					How.RESIST:
						_to(s, P.REFUSE)
						_press(s)
						minds.say(c, minds.talk.line(c.one.slot, "till_no"))
		P.FROZEN:
			if s.t > s.long:
				_to(s, P.FILL)
				minds.say(c, minds.talk.line(c.one.slot, "till_yes"))
		P.FILL:
			if covered:
				c.gesture = Residents.BAGGING
				c.yaw = s.room.yaw_of(s.room.row.clerk)
				s.filled = minf(s.filled + DT / FILLING, 1.0)
				if s.filled >= 1.0:
					_lay_bag(i)
			elif s.aimed > COVER + 1.5 and not s.button and float(c.one.traits.brave) + float(c.one.traits.honest) * 0.5 > 0.7:
				_press(s)              # nobody looks: the foot finds the button
		P.REFUSE:
			c.gesture = 0
			if s.t > 2.2 and covered:
				if s.room.row.has("gun") and float(c.one.traits.brave) > 0.7 and _draw_gun(s):
					return
				if s.t > 5.0:              # it is still pointing at them
					_to(s, P.FILL)
					minds.say(c, minds.talk.line(c.one.slot, "till_yes"))
	if s.gone > CALM:
		_over(s)


## The silent one.
func _press(s: Store) -> void:
	if s.button:
		return
	s.button = true
	if police != null:
		police.alarm("robbery", s.room.at)


func _lay_bag(i: int) -> void:
	var s := stores[i]
	_to(s, P.BAG)
	var l: RefCounted = loads.make("sack", s.room.spot(s.room.row.bag), s.room.yaw + 0.4) if loads != null else null
	if l != null:
		l.rec.by = "store"
		var sum := _emptied(i)
		loads.bags.put_in(l, "cash", sum)
		Events.post(&"shop_robbed", [s.room.id, s.by, sum])
		if vault != null and vault.board != null and players.bodies.has(s.by):
			vault.board.put(vault.all[i], "robbery", s.by, Senses.made_out(Minds.worn(Players.id_of(s.by)), 0.85), sum, not vault.tapes(vault.all[i]).is_empty())
		if dye != null:
			dye.till(l, i)
	minds.say(s.clerk, minds.talk.line(s.clerk.one.slot, "till_done"))


## It is over for them: they lower their hands, and then they call.
func _over(s: Store) -> void:
	if s.clerk != null:
		minds.busy.erase(s.clerk)
		s.clerk.held = 0.0
		residents.let_go(s.clerk)
	s.fights = false
	s.by = 0
	_to(s, P.QUIET)


func _customers(s: Store, first: bool) -> void:
	var b: Body = players.bodies.get(s.by)
	if b == null:
		return
	for l: Life in residents.out.values():
		if l == s.clerk or Residents.heavy(l) or l.nook.is_empty() or int(l.nook[0]) != s.room.door or l.mode != M.OUT or l.pose == 2:
			continue
		if Residents.guards(l):
			if s.gone < CALM and _guard(s, l, b, first):
				continue
		elif first:
			minds.busy[l] = true
			var runs := float(l.one.traits.brave) * 0.6 + float(l.one.traits.calm) * 0.4 < 0.42
			minds.say(l, minds.talk.line(l.one.slot, "hands" if not runs else "gun"))
			if runs and residents.nerve_of(l, b.at()):
				minds.busy.erase(l)
				continue
		if minds.busy.has(l) and s.gone < CALM:
			residents.halt(l, 1.0, b.at())
			l.gesture = Residents.HANDS if not Residents.guards(l) or s.tame else 0
		else:
			minds.busy.erase(l)


## Whoever stands there in a uniform goes for the gun as soon as nobody points one at them. true: they are on it.
func _guard(s: Store, l: Life, b: Body, first: bool) -> bool:
	if first:
		s.tame = false
		s.guard = 0.0
		minds.busy[l] = true
	if _points_at(b, l.at):
		if not s.tame:
			minds.say(l, minds.talk.line(l.one.slot, "hands"))
		s.tame = true
		s.guard = 0.0
		return false
	s.guard += DT
	if s.guard < (2.6 if s.tame else 0.5 + 0.9 * float(l.one.traits.calm)):
		return false
	minds.say(l, minds.talk.line(l.one.slot, "drop_it"))
	return fight(l, s.by, "harbor_9")


## Someone says something hard to them, or shoots into the ceiling.
func _hurry(s: Store) -> void:
	if s.phase == P.FROZEN and s.t > 0.6:
		s.long = minf(s.long, s.t + 0.6)
	elif s.phase == P.FILL:
		s.filled = minf(s.filled + 0.12, 0.98)


func _shouted(peer: int, l: Life, what: String) -> void:
	for i in active:
		var s := stores[i]
		if s.clerk == l and what == "threaten" and players.bodies.has(peer):
			_hurry(s)


func _shot(peer: int, _s: Variant, _seen: float) -> void:
	var b: Body = players.bodies.get(peer)
	for i in active:
		var s := stores[i]
		if b != null and s.phase != P.QUIET and s.room.holds(b.at()):
			_hurry(s)


# ------------------------------------------------------------------------------------------------------------ under the counter
func _draw_gun(s: Store) -> bool:
	var l := s.clerk
	if not fight(l, s.by, String(s.room.row.gun)):
		return false
	s.fights = true
	minds.say(l, minds.talk.line(l.one.slot, "till_gun"))
	return true


## Somebody indoors shoots at whoever has no business there, until those are gone. false: they can't.
func fight(l: Life, by: int, gun: String) -> bool:
	var b := residents.flesh(l.one.id, l.at)
	if b == null:
		return false
	minds.busy.erase(l)
	b.arms.take(gun, 9, 9)
	var slot := b.arms.has(gun)
	minds.combat.softer[l.one.id] = 0.4
	var t := [0.0, 0.0]                # s it has been out, s until the next shot
	var mind := func(me: Body) -> Cmd:
		var c := Cmd.new()
		c.slot = slot
		var o: Body = players.bodies.get(by)
		if o == null or o.health <= 0.0 or o.at().distance_to(me.at()) > 22.0:
			return null                # enough: they run like anyone
		t[0] = float(t[0]) + 1.0 / 60.0
		t[1] = float(t[1]) - 1.0 / 60.0
		var to := o.at() + Vector3.UP * 1.1 - me.barrel()
		c.buttons = Cmd.B.AIM
		c.aim_yaw = atan2(-to.x, -to.z) + sin(float(t[0]) * 2.3) * 0.05
		c.aim_pitch = atan2(to.y, Vector2(to.x, to.z).length()) + sin(float(t[0]) * 3.1) * 0.03
		c.yaw = c.aim_yaw
		c.pitch = c.aim_pitch
		if float(t[0]) > 1.1 and float(t[1]) <= 0.0 and me.arms.ads > 0.6:
			t[1] = dice.randf_range(0.55, 1.2)
			c.hands |= Cmd.H.FIRE
		return c
	return residents.strays.lead(l.one.id, mind, func(me: Body) -> void: minds.combat.fire(l.one.id, me, me.shot))


# --------------------------------------------------------------------------------------------------- by hand: Body asks here
## 1 + WHATS * store + what: 0 the register, the rest is store_security.gd's `What`. 0 = nothing near.
func near(b: Body) -> int:
	if b.mode != Body.Mode.GROUND or b.stun > 0.0:
		return 0
	if b.holds != 0:                   # hands full: only a door to knock at, src/economy/supper.gd
		if vault == null or vault.inn == null or not vault.inn.supper.brings(b):
			return 0
		for i in active:
			if vault.all[i].kind == vault.inn.KIND and stores[i].room.off(b.at()) < 30.0 and vault.inn.supper.door_by(b, stores[i].room) >= 0:
				return 1 + WHATS * i + int(vault.inn.W.KNOCK)
		return 0
	for i in active:
		var s := stores[i]
		if s.room.off(b.at()) > 30.0:
			continue
		if s.room.row.has("register") and not _staffed(s) and not s.empty and not (vault != null and (vault.owned(b, vault.all[i]) or vault.jail != null and vault.jail.hooks(b, vault.all[i]))) and _off(s.room.spot(s.room.row.register), b) < REACH:
			return 1 + WHATS * i
		var more: int = vault.near(b, vault.all[i]) if vault != null else 0
		if more != 0:
			return 1 + WHATS * i + more
	return 0


static func _off(at: Vector3, b: Body) -> float:
	var to := at - b.at()
	return Vector2(to.x, to.z).length() if to.y > -0.8 and to.y < 1.8 and (to * Vector3(1, 0, 1)).normalized().dot(Vector3(-sin(b.look_yaw), 0, -cos(b.look_yaw))) > 0.1 else INF


func _staffed(s: Store) -> bool:
	return s.clerk != null if Net.is_host() else s.staffed


func word(b: Body, n: int) -> String:
	if (n - 1) % WHATS != 0:
		return vault.word(b, vault.all[(n - 1) / WHATS], (n - 1) % WHATS)
	return "EMPTY THE REGISTER" if stores[(n - 1) / WHATS].pry <= 0.0 else "EMPTYING IT"


func handle(n: int) -> Vector3:
	if (n - 1) % WHATS != 0:
		return vault.handle(vault.all[(n - 1) / WHATS], (n - 1) % WHATS)
	var s := stores[(n - 1) / WHATS]
	return s.room.spot(s.room.row.register)


func use(b: Body, n: int) -> void:
	if (n - 1) % WHATS != 0:
		vault.use(b, vault.all[(n - 1) / WHATS], (n - 1) % WHATS)
		return
	var s := stores[(n - 1) / WHATS]
	if not Net.is_host() or b.again or s.pry > 0.0:
		return
	s.pry = 0.01
	s.pry_by = int(players.bodies.find_key(b)) if players.bodies.values().has(b) else 0
	if s.pry_by != 0:
		minds.deed("robbery", Players.id_of(s.pry_by), b.at())


func _pry(i: int) -> void:
	var s := stores[i]
	if s.pry <= 0.0:
		return
	var b: Body = players.bodies.get(s.pry_by)
	if b == null or b.health <= 0.0 or _staffed(s) or b.at().distance_to(s.room.spot(s.room.row.register)) > REACH + 1.0:
		s.pry = 0.0
		return
	s.pry += DT
	if s.pry >= PRYING:
		s.pry = 0.0
		var sum := till(i)
		_state[s.room.id] = {"sum": 0.0, "at": Clock.game_s}
		s.empty = true
		if vault != null:
			vault.leave(vault.all[i], "till")
		Wallet.change(s.pry_by, sum, &"robbery")
		Events.post(&"shop_robbed", [s.room.id, s.pry_by, sum])
		Net.calls.send(&"store_note", ["paid", sum], s.pry_by)


# ------------------------------------------------------------------------------------------------------------ the network
func _word_of(i: int) -> Array:
	var s := stores[i]
	return [i, s.phase, roundi((s.filled if s.pry <= 0.0 else s.pry / PRYING) * 20.0), s.clerk != null, s.empty, s.pry > 0.0, s.by]


func _say(i: int) -> void:
	var now := _word_of(i)
	if now != stores[i].said:
		stores[i].said = now
		changed.emit(i)
		for peer: int in players.bodies:
			if peer != Net.my_peer() and Net.is_ready(peer):
				Net.calls.send(&"store", now, peer)


func _told(_from: int, x: Array) -> void:
	if Net.is_host() or int(x[0]) >= stores.size():
		return
	var s := stores[int(x[0])]
	s.phase = int(x[1]) as P
	s.filled = float(x[2]) / 20.0
	s.staffed = bool(x[3])
	s.empty = bool(x[4])
	s.pry = float(x[2]) / 20.0 * PRYING if bool(x[5]) else 0.0
	s.by = int(x[6])
	changed.emit(int(x[0]))


## For the screen: the store a player stands in, or null.
func at(p: Vector3) -> Store:
	for i in active:
		if stores[i].room.holds(p):
			return stores[i]
	return null
