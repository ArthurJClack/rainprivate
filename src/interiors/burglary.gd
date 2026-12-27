extends Node
## Going where nobody asked you in: picking a front door, alarms and their panels, the people and dogs inside, neighbors, and
## what there is to take. docs/systems/interiors.md. The rooms are interiors.gd's, doors doors.gd's, windows props.gd's.
##
##   closed place, somebody inside -> the panel counts down -> siren, and the police hear of it
##   noise (steps, a kicked door, glass, a drawer) -> sleepers wake -> whoever sees you shouts, runs and calls, or shoots
##
## The host decides everything. Clients know the state of a place (`_states`) and how far along they are themselves (`me`).

const Interiors := preload("res://src/interiors/interiors.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Minds := preload("res://src/pop/minds.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Props := preload("res://src/props/props.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const LOOT := "res://data/interiors/loot.json"
const EVERY := 6                   # ticks
const DT := EVERY / 30.0
const REACH := 1.35
const PANEL := 500                 # what near() says for it
const COUNTER := 600               # of a pawn shop, or of a fence
const Cash := preload("res://src/economy/cash.gd")
const COUNT := 24.0                # s the panel gives
const COUNT_BACK := 40.0           #   and from the back door of a shop, which is a longer way
const DISARM := 5.0
const RING := 80.0                 # s
const FORGETS := 3.0 * 86400.0     # game s until a place has got over it
const POCKETS := 8                 # things one can carry like that,
const WITH_BAG := 24               #   or with a bag
const UP := 4.0                    # seconds awake until those with the nerve come and look,
const NERVE := 0.5                 #   which are those braver than this
const PHONES := 9.0                # seconds awake with somebody about before they pick up the phone
const PAWN := 0.45                 # of what it is worth
const BITE := 7.0

enum A { NONE, READY, COUNTS, RINGS, OFF, SILENT }      # the last one: nobody in there hears it

signal noted(text: String)                      # our own player
signal rang(r: Rooms.Room)                      # every machine: its siren went off
signal woof(r: Rooms.Room)                      # every machine: its dog

class State:
	var room: Rooms.Room
	var taken := 0                 # bits
	var alarm := A.NONE
	var t := 0.0                   # s left of COUNTS or RINGS
	var dog := Vector3.INF         # where it is, INF: none, or gone
	var bites := 0.0
	var at := 0.0                  # game time of the last thing that happened
	var by := 0                    # peer who broke in
	var heard := 0.0               # by the neighbors
	var called := false
	var wakes: Dictionary = {}     # Life -> what they have heard so far
	var seen: Dictionary = {}      # Life -> true: they know
	var looked: Dictionary = {}    # Life -> true: they have been up once
	var said: Array = []

static var table: Dictionary = {}

var inside: Interiors
var minds: Minds
var washers: Node = null           # src/economy/washers.gd
var residents: Residents
var players: Players
var holdup: Holdup
var props: Props
var police: Node = null
var inn: Node = null               # src/economy/inn.gd: whose room is whose in a hotel
var vault: Node = null             # src/crime/store_security.gd: what shops have
var me := {"doing": "", "part": 0.0}
var cash: Node = null              # src/economy/cash.gd: who else buys
var mine: Array = []               # what our own player has taken: [[name, worth], ...]
var number: Dictionary = {}        # Room -> its number in inside.all
var _states: Dictionary = {}       # number -> State
var _work: Dictionary = {}         # peer -> [room number, thing, s, where they stood]
var _guests: Dictionary = {}       # peer -> [room number, game time they were last welcome]
var _kept: Dictionary = {}         # part of the save: room id -> [taken, alarm, game time]
var _dice: RandomNumberGenerator


static func prepare() -> void:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(LOOT))
		table.erase("_schema")


func setup(p_inside: Interiors, p_minds: Minds, p_holdup: Holdup, p_props: Props) -> void:
	prepare()
	inside = p_inside
	minds = p_minds
	holdup = p_holdup
	props = p_props
	residents = minds.residents
	players = residents.players
	for i in inside.all.size():
		number[inside.all[i]] = i


func _ready() -> void:
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).spoils = self)
	for b: Body in players.bodies.values():
		b.spoils = self
	Net.calls.on(&"burg", _told)
	Net.calls.on(&"burg_me", func(_from: int, x: Array) -> void: me = {"doing": String(x[0]), "part": float(x[1])})
	Net.calls.on(&"burg_note", func(_from: int, t: String) -> void: noted.emit(t))
	if not Net.is_host() or Game.state == null:
		return
	_dice = Game.state.rng.stream("burglary")
	_kept = Game.state.burgled
	inside.came.connect(_came)
	residents.looked.connect(_checks)
	inside.went.connect(func(r: Rooms.Room) -> void:
		var n := int(number[r])
		if _states.has(n):
			_keep(_states[n])
			_states.erase(n))
	for r: Rooms.Room in inside.live:
		_came(r)
	inside.doors.went.connect(_door)
	props.broke.connect(_broke)
	if police != null:
		police.freed.connect(func(id: int) -> void: lose(Players.peer_of(id)))
	players.fired.connect(_shot)
	Net.player_ready.connect(func(peer: int) -> void:
		_tell_swag(peer)
		for n: int in _states:
			Net.calls.send(&"burg", _word_of(_states[n]), peer))
	_tell_swag(Net.my_peer())
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"burg", &"burg_me", &"burg_note"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# --------------------------------------------------------------------------------------------------------- what a place is like
## 0 .. 1, always the same for a place and a question.
static func _share(r: Rooms.Room, what: String) -> float:
	return float(hash([what, r.id]) % 1000) / 1000.0


## How well off whoever lives there is: 1 = like most.
func wealth(r: Rooms.Room) -> float:
	if String(r.of.use) != "apartments":
		return 1.0
	var pay := 0.0
	for l in residents.lives:
		if l.one.home == r.door and l.one.unit == 0:
			pay = maxf(pay, float(l.one.pay))
	return clampf((pay if pay > 0.0 else 350.0 + 900.0 * _share(r, "pay")) / 750.0, 0.4, 3.0)


static func _has_alarm(r: Rooms.Room, rich: float) -> bool:
	if String(r.of.use) == "apartments":
		return _share(r, "alarm") < 0.12 + 0.2 * rich
	return _share(r, "alarm") < 0.6


static func _has_dog(r: Rooms.Room) -> bool:
	return String(r.of.use) == "apartments" and _share(r, "dog") < 0.16


func is_store(r: Rooms.Room) -> bool:
	return vault != null and vault.of_room.has(r)


func state(r: Rooms.Room) -> State:
	return _states.get(number.get(r, -1))


func _came(r: Rooms.Room) -> void:
	var s := State.new()
	s.room = r
	s.alarm = A.READY if (vault.alarmed(r) if is_store(r) else _has_alarm(r, wealth(r))) else A.NONE
	s.dog = r.spot([0.0, 0.0, -1.9]) if _has_dog(r) else Vector3.INF
	var was: Array = _kept.get(r.id, [])
	if not was.is_empty() and Clock.game_s - float(was[2]) < FORGETS:
		s.taken = int(was[0])
		s.alarm = int(was[1]) as A
		s.at = float(was[2])
	_states[int(number[r])] = s
	_say(s)


func _keep(s: State) -> void:
	if s.at > 0.0 and Clock.game_s - s.at < FORGETS:
		_kept[s.room.id] = [s.taken, A.OFF if s.alarm in [A.COUNTS, A.RINGS, A.SILENT] else s.alarm, s.at]
	else:
		_kept.erase(s.room.id)


# ---------------------------------------------------------------------------------------------------------------- the tick
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 2:
		return
	var t0 := Cost.begin()
	var here: Dictionary = {}          # number -> [peers]
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		var r := inside.at(b.at()) if b.health > 0.0 else null
		if r != null:
			(here.get_or_add(int(number[r]), []) as Array).append(peer)
			if inside.is_open(r):
				_guests[peer] = [int(number[r]), Clock.tick_count]
	for n: int in _states:
		_run(_states[n], here.get(n, []))
	for peer: int in _work.keys():
		_go_on(peer)
	Cost.end(&"burglary", t0)


## The shop is theirs, or whoever it belongs to is in there with them.
func _asked_in(peer: int, r: Rooms.Room) -> bool:
	if not is_store(r) or vault == null or not vault.of_room.has(r):
		return false
	for other: int in players.bodies:
		var b: Body = players.bodies[other]
		if vault.owned(b, vault.of_room[r]) and (other == peer or r.holds(b.at())):
			return true
	return false


## Nobody has asked them in, or that was a while ago.
func trespasses(peer: int, r: Rooms.Room) -> bool:
	return inn != null and inn.intrudes(peer, r) or _uninvited(peer, r)


## The same without asking about other people's hotel rooms.
func _uninvited(peer: int, r: Rooms.Room) -> bool:
	if inn != null and inn.own(peer, r) >= 0:
		return false
	if inside.is_open(r) or _asked_in(peer, r):
		return false
	var g: Array = _guests.get(peer, [-1, 0])
	return int(g[0]) != int(number[r]) or Clock.tick_count - int(g[1]) > 45 * Clock.TICK_HZ


func _run(s: State, peers: Array) -> void:
	var thieves := peers.filter(func(p: int) -> bool: return trespasses(p, s.room))
	if thieves.is_empty() and s.alarm < A.COUNTS and s.heard <= 0.0:
		if s.dog != Vector3.INF:
			_dog(s, 0)
		return
	if not thieves.is_empty():
		if s.by == 0 or not players.bodies.has(s.by):
			s.by = thieves[0]
		s.at = Clock.game_s
		var bad := thieves.filter(func(p: int) -> bool: return _uninvited(p, s.room))      # not the guests who are only on the wrong side of a door
		if s.alarm == A.READY and not bad.is_empty():
			s.alarm = A.COUNTS
			s.t = COUNT_BACK if is_store(s.room) and s.room.in_back((players.bodies[thieves[0]] as Body).at()) else COUNT
		if is_store(s.room):
			for peer: int in bad:
				vault.filmed(peer, s.room)
	match s.alarm:
		A.COUNTS:
			s.t -= DT
			if s.t <= 0.0:
				s.alarm = A.RINGS if not is_store(s.room) or vault.siren(s.room) else A.SILENT
				s.t = RING
				_siren(s)
		A.RINGS, A.SILENT:
			s.t -= DT
			if s.t <= 0.0:
				s.alarm = A.OFF
	var noise := 0.0
	for peer: int in thieves:
		noise += _steps(players.bodies[peer]) * DT
	if s.alarm == A.RINGS:
		noise += 3.0 * DT
		if is_store(s.room) and not s.called:
			_neighbors(s, 0.4 * DT)
	s.heard = maxf(s.heard - 0.04 * DT, 0.0)
	_people(s, noise, thieves)
	_dog(s, thieves[0] if not thieves.is_empty() else 0)
	_say(s)


## How loud somebody is just by moving: 1 = running.
static func _steps(b: Body) -> float:
	var v := Vector2(b.velocity.x, b.velocity.z).length()
	if v < 0.3 or b.mode != Body.Mode.GROUND:
		return 0.0
	if b.stance != Body.Stance.STAND:
		return 0.03 * b.quiet
	return (0.1 if v < 1.9 else (0.45 if v < 4.6 else 1.0)) * b.quiet


func _siren(s: State) -> void:
	if is_store(s.room) and vault.tripped(s.room):
		if s.alarm == A.RINGS:
			_note(s.by, "THE ALARM IS GOING OFF")
		return                         # whoever watches it takes a moment to call
	s.called = true
	if police != null:
		police.alarm("break_in", s.room.at)
	if players.bodies.has(s.by):
		minds.deed("break_in", Players.id_of(s.by), s.room.at, 45.0)
		_note(s.by, "THE ALARM IS GOING OFF")


# ------------------------------------------------------------------------------------------------------------- who is in there
func _people(s: State, noise: float, thieves: Array) -> void:
	for l: Life in residents.out.values():
		if l.nook.is_empty() or int(l.nook[0]) != s.room.door or l.mode != M.OUT and l.prowl == 0 or minds.busy.has(l) or s.seen.has(l):
			continue
		if inn != null and not inn.hears(l, s.room, thieves):
			continue
		if l.pose == 2:
			s.wakes[l] = float(s.wakes.get(l, 0.0)) + noise
			if float(s.wakes[l]) < 0.7 + 1.1 * float(l.one.traits.calm):
				continue
			l.pose = 1                 # up on the edge of the bed
			l.told = []
			s.wakes[l] = -1.2          # and awake enough to look in a moment
			minds.say(l, minds.talk.line(l.one.slot, "wakes"))
			continue
		if l.prowl != 0:
			_opens(s, l)
		s.wakes[l] = float(s.wakes.get(l, 0.0)) + DT + noise
		if float(s.wakes[l]) < 0.0:
			continue
		for peer: int in thieves:
			var b: Body = players.bodies[peer]
			var close := b.at().distance_to(l.at)
			var how := minds.sees(l, b, close < 1.8 if l.prowl != 0 else close < 3.0 or float(s.wakes[l]) > 2.5)
			if how > 0.12 or close < 1.6:
				if l.prowl == 0 and vault != null and vault.workwear != null and vault.of_room.has(s.room) and vault.workwear.lets(peer, l, vault.of_room[s.room], DT):
					continue
				_finds(s, l, b, peer)
				break
			if l.prowl != 0 or vault != null and vault.workwear != null and vault.of_room.has(s.room) and vault.workwear.expected(peer, vault.of_room[s.room]):
				continue
			if float(s.wakes[l]) > UP and float(l.one.traits.brave) > NERVE and not s.looked.has(l) and String(s.room.of.use) == "apartments":
				s.looked[l] = true
				if residents.prowl(l):
					minds.say(l, minds.talk.line(l.one.slot, "looks"))
					break
			if float(s.wakes[l]) > UP:
				residents.halt(l, 1.0, b.at())       # what was that?
			if float(s.wakes[l]) > PHONES and not s.called:
				s.called = true                      # somebody is in there: quietly, from the bedroom
				minds.say(l, minds.talk.line(l.one.slot, "burglar"))
				if police != null:
					police.alarm("break_in", s.room.at)


## Doors inside, on their way.
func _opens(s: State, l: Life) -> void:
	for i: int in s.room.doors:
		if i != s.room.leaf and absf(inside.doors.list[i].goal) < 0.3 and l.vel != Vector3.ZERO and inside.doors.handle(i).distance_to(l.at + Vector3.UP) < 1.3:
			inside.doors.use(i, l.at)


## At their own front door: a lock somebody has been at says it all. Otherwise it was the wind, and back to bed.
func _checks(l: Life) -> void:
	if police != null and police.rooms != null and police.rooms.people.answers(l):
		return
	for s: State in _states.values():
		if l.nook.is_empty() or int(l.nook[0]) != s.room.door or s.seen.has(l):
			continue
		if inside.doors.locked(s.room.leaf):
			minds.say(l, minds.talk.line(l.one.slot, "looked"))
			s.wakes[l] = -20.0         # and it takes a while before they get up again
			return
		minds.say(l, minds.talk.line(l.one.slot, "lock_gone"))
		if not s.called:
			s.called = true
			if police != null:
				police.alarm("break_in", s.room.at)


## They have seen somebody who has no business there.
func _finds(s: State, l: Life, b: Body, peer: int) -> void:
	s.seen[l] = true
	s.called = true
	var id := Players.id_of(peer)
	minds.say(l, minds.talk.line(l.one.slot, "burglar"))
	minds.deed("burglary", id, b.at())
	var rec := minds.deed_seen("burglary", l, peer, maxf(minds.sees(l, b, true), 0.35))
	if not rec.is_empty():
		var crime := rec.duplicate(true)
		crime.merge({"by": id, "witness": l.one.id, "y": b.at().y}, true)
		minds.call_in(l, crime)
	l.pose = 0
	if l.one.gun != "" and float(l.one.traits.brave) > 0.55 and holdup != null and holdup.fight(l, peer, l.one.gun):
		return
	if float(l.one.traits.brave) < 0.75:
		residents.nerve_of(l, b.at())
	else:
		residents.halt(l, 8.0, b.at())
	_note(peer, "SOMEBODY IS HOME" if String(s.room.of.use) in ["apartments", "hotel"] else "SOMEBODY SAW YOU")


func _dog(s: State, peer: int) -> void:
	if s.dog == Vector3.INF:
		return
	if peer == 0:
		# From outside: whoever comes right up to the door.
		for b: Body in players.bodies.values():
			if b.at().distance_to(inside.doors.handle(s.room.leaf)) < 2.2 and _dice.randf() < 0.12:
				_loud(s, 0.4)
				Net.calls.send(&"burg", [int(number[s.room]), "woof"])
		return
	var b: Body = players.bodies[peer]
	var to := b.at() - s.dog
	to.y = 0.0
	s.bites = maxf(s.bites - DT, 0.0)
	if to.length() < 9.0 and minds.combat._wall(s.dog + Vector3.UP * 0.5, b.at() + Vector3.UP * 0.5).is_empty():
		if to.length() > 0.9:
			s.dog += to.normalized() * minf(4.6 * DT, to.length() - 0.8)
		elif s.bites <= 0.0:
			s.bites = 1.7
			minds.combat.bite(Players.id_of(peer), BITE)
	if _dice.randf() < 0.3:
		_loud(s, 0.35)
		Net.calls.send(&"burg", [int(number[s.room]), "woof"])


# ----------------------------------------------------------------------------------------------------------------- noise
## Something one hears through walls. The people in there wake, and next door somebody may pick up the phone.
func _loud(s: State, how: float) -> void:
	for l: Life in residents.out.values():
		if not l.nook.is_empty() and int(l.nook[0]) == s.room.door and not s.seen.has(l):
			s.wakes[l] = float(s.wakes.get(l, 0.0)) + how
	if how < 0.3:
		return
	s.heard += how
	var night := Clock.hour() >= 22 or Clock.hour() < 6
	if not s.called and _dice.randf() < clampf(s.heard * (0.16 if night else 0.07), 0.0, 0.5):
		s.called = true
		var at := s.room.at
		Clock.after(_dice.randf_range(4.0, 11.0), func() -> void:
			if police != null and is_inside_tree():
				police.alarm("break_in", at))


## Somebody works on a safe in there, `how` a second is as loud as somebody running.
func noise(r: Rooms.Room, how: float) -> void:
	var s := state(r)
	if s == null:
		return
	for l: Life in residents.out.values():
		if not l.nook.is_empty() and int(l.nook[0]) == r.door and not s.seen.has(l):
			s.wakes[l] = float(s.wakes.get(l, 0.0)) + how
	_neighbors(s, how)


## Somebody comes through the roof: as loud as a pane, and a crime where somebody sees it.
func jolt_by(r: Rooms.Room, how: float, at: Vector3) -> void:
	var s := state(r)
	if s != null:
		_loud(s, how)
	for peer: int in players.bodies:
		if (players.bodies[peer] as Body).at().distance_to(at) < 1.0:
			minds.deed("break_in", Players.id_of(peer), at)
			return


## A noise that goes on: sooner or later somebody next door has had enough.
func _neighbors(s: State, how: float) -> void:
	var night := Clock.hour() >= 22 or Clock.hour() < 6
	if not s.called and _dice.randf() < how * (0.03 if night else 0.012):
		s.called = true
		if police != null:
			police.alarm("break_in", s.room.at)


## Glass goes in there: whoever sleeps hears that, and an alarm that is on doesn't wait for a code any more.
func jolt(r: Rooms.Room) -> void:
	var s := state(r)
	if s == null:
		return
	_loud(s, 1.5)
	if s.alarm in [A.READY, A.COUNTS]:
		s.alarm = A.COUNTS
		s.t = minf(s.t, 0.5) if s.t > 0.0 else 0.5


## Its wires are cut: whatever it was about to do, it doesn't.
func silence(r: Rooms.Room) -> void:
	var s := state(r)
	if s != null and s.alarm != A.NONE:
		s.alarm = A.OFF
		s.at = Clock.game_s
		_say(s)


## The shop is open again and somebody has set it.
func rearm(r: Rooms.Room) -> void:
	_kept.erase(r.id)
	var s := state(r)
	if s != null and s.alarm == A.OFF:
		s.alarm = A.READY
		s.called = false
		s.heard = 0.0
		_say(s)


func _near(at: Vector3, far: float) -> State:
	var best: State = null
	var least := far
	for s: State in _states.values():
		var d := s.room.at.distance_to(at) if not s.room.holds(at) else 0.0
		if d < least:
			least = d
			best = s
	return best


func _door(i: int, how: String, at: Vector3) -> void:
	var r: Rooms.Room = inside.doors.fronts.get(i)
	if r == null:
		if how in ["slam", "kick", "burst"] and inside.doors.inner.has(i):
			var in_ := _near(at, 14.0)
			if in_ != null:
				_loud(in_, 0.4)
		return
	var s := state(r)
	if s == null or not how in ["kick", "burst", "slam"]:
		return
	_loud(s, {"kick": 1.1, "burst": 1.8, "slam": 0.3}[how])


func _broke(i: int, at: Vector3, _vel: Vector3) -> void:
	if String(props.list[i][0]) != "pane":
		return
	var s := _near(at, 14.0)
	if s == null or inside.is_open(s.room):
		return
	_loud(s, 1.5)
	for peer: int in players.bodies:
		if (players.bodies[peer] as Body).at().distance_to(at) < 4.0:
			minds.deed("break_in", Players.id_of(peer), at)
			return


func _shot(peer: int, _s: Variant, _seen: float) -> void:
	var b: Body = players.bodies.get(peer)
	var s := _near(b.at(), 12.0) if b != null else null
	if s != null:
		_loud(s, 4.0)


# --------------------------------------------------------------------------------------------------- by hand: Body asks here
## 1 + 1000 * room + thing. 0 = nothing within reach.
func near(b: Body) -> int:
	if b.mode != Body.Mode.GROUND or b.stun > 0.0 or b.holds != 0 and b.arms_full():
		return 0
	var r := inside.at(b.at())
	if r == null:
		return 0
	var n := int(number[r])
	var s := state(r)
	if s == null:
		return 0
	if r.row.has("panel") and (s.alarm == A.COUNTS or s.alarm == A.RINGS or s.alarm == A.SILENT) and _off(_spot(r, PANEL), b) < REACH:
		return 1 + 1000 * n + PANEL
	if (Rooms.kit(r).get("buys", false) or Cash.is_fence(r) and swag_of(b).any(func(t: Array) -> bool: return Cash.hot(String(t[0])))) and _clerk(r) and _off(_spot(r, COUNTER), b) < 1.7 and not swag_of(b).is_empty():
		return 1 + 1000 * n + COUNTER
	var guest: bool = inn != null and inn.room_at(r, b.at()) >= 0
	if guest and not inn.has_bags(r, b.at()):
		return 0
	var purse: bool = inside.is_open(r) and vault != null and vault.counting != null and vault.counting.money(r) > 0      # the counting room over a bar
	if inside.is_open(r) and not guest and not purse:
		return 0                       # not in front of everybody: shelves are store_security.gd's
	if vault != null and vault.of_room.has(r) and vault.owned(b, vault.of_room[r]):
		return 0
	var best := 0
	var least := REACH
	for i in (r.row.loot as Array).size():
		if (r.row.loot[i][3] == "count" if purse else s.taken & (1 << i) == 0 and r.row.loot[i][3] != "stash"):      # that one is src/crime/strongbox.gd's
			var d := _off(_spot(r, i), b)
			if d < least:
				least = d
				best = 1 + 1000 * n + i
	return best


func _spot(r: Rooms.Room, i: int) -> Vector3:
	if i == PANEL:
		return r.spot([r.row.panel[0], r.row.panel[1], r.row.panel[2]])
	if i == COUNTER:
		return r.spot(r.row.register)
	var l: Array = r.row.loot[i]
	return r.spot([l[0], l[1], l[2]])


static func _off(at: Vector3, b: Body) -> float:
	var to := at - b.at()
	var flat := Vector2(to.x, to.z)
	if to.y > 2.0 or to.y < -0.4:      # not through the floor
		return INF
	return flat.length() if flat.length() < 0.35 or flat.normalized().dot(Vector2(-sin(b.look_yaw), -cos(b.look_yaw))) > 0.35 else INF


func _clerk(r: Rooms.Room) -> bool:
	for i in holdup.active if holdup != null else []:
		if holdup.stores[i].room == r:
			return holdup._staffed(holdup.stores[i]) and holdup.stores[i].phase == Holdup.P.QUIET
	return false


func word(b: Body, x: int) -> String:
	var i := (x - 1) % 1000
	var r: Rooms.Room = inside.all[(x - 1) / 1000]
	if players.mine() == b and String(me.doing) != "":
		return "%s %d%%" % [me.doing, roundi(float(me.part) * 100.0)]
	if i == PANEL:
		if is_store(r):
			return "SWITCH THE ALARM OFF" if int(Rules.row(int(r.of.get("tier", 0))).code) == 0 else ("TYPE THE CODE" if (vault.notes.get(r.id, {}) as Dictionary).has("code") else "TRY A CODE")
		return "SWITCH THE ALARM OFF"
	if i == COUNTER:
		var heat := int(police.heat_of(int(Net.my_peer()))) if police != null and players.mine() == b else 0
		var sum := 0
		var some: Array = []
		for t: Array in swag_of(b):
			var gives := offer(r, t, heat)
			sum += gives
			if gives > 0:
				some.append(t)
		if some.is_empty():
			return "SHOW THEM THE %s" % swag_of(b)[0][0]
		return "SELL %d THINGS FOR $%d" % [some.size(), sum] if some.size() > 1 else "SELL THE %s FOR $%d" % [some[0][0], sum]
	if r.row.loot[i][3] == "count":
		return "TAKE THE MONEY"
	return ("CRACK THE " if r.row.loot[i][3] == "safe" else "SEARCH THE ") + String(table[r.row.loot[i][3]].name)


func handle(x: int) -> Vector3:
	return _spot(inside.all[(x - 1) / 1000], (x - 1) % 1000)


func use(b: Body, x: int) -> void:
	if not Net.is_host() or b.again:
		return
	var peer := int(players.bodies.find_key(b)) if players.bodies.values().has(b) else 0
	if peer == 0 or _work.has(peer):
		return
	var i := (x - 1) % 1000
	if i == COUNTER:
		_sell(peer, inside.all[(x - 1) / 1000])
		return
	if i < PANEL and _swag(peer).size() >= _room_for(b):
		_note(peer, "YOU CAN'T CARRY ANY MORE" if _room_for(b) == WITH_BAG else "POCKETS FULL. BRING A BAG")
		return
	_work[peer] = [(x - 1) / 1000, i, 0.0, b.at()]


func _go_on(peer: int) -> void:
	var w: Array = _work[peer]
	var b: Body = players.bodies.get(peer)
	var s: State = _states.get(int(w[0]))
	var i := int(w[1])
	if b == null or s == null or b.health <= 0.0 or b.mode != Body.Mode.GROUND or b.at().distance_to(w[3]) > 0.7 or i == PANEL and not s.alarm in [A.COUNTS, A.RINGS, A.SILENT]:
		_stop(peer)
		return
	w[2] = float(w[2]) + DT
	var row: Dictionary = {} if i == PANEL else table[s.room.row.loot[i][3]]
	var pad: Dictionary = vault.panel(peer, s.room) if i == PANEL and is_store(s.room) else {}
	var need := float(pad.get("s", DISARM)) if i == PANEL else float(row.s)
	if i != PANEL:
		for l: Life in residents.out.values():
			if not l.nook.is_empty() and int(l.nook[0]) == s.room.door and l.pose == 2:
				s.wakes[l] = float(s.wakes.get(l, 0.0)) + float(row.loud) * DT
	if float(w[2]) < need:
		Net.calls.send(&"burg_me", [("SWITCHING IT OFF" if String(pad.get("code", "")) == "" else "TYPING") if i == PANEL else ("CRACKING IT" if s.room.row.loot[i][3] == "safe" else "SEARCHING"), float(w[2]) / need], peer)
		return
	_stop(peer)
	if i != PANEL and s.room.row.loot[i][3] == "count" and vault != null and vault.counting != null and inside.is_open(s.room):
		vault.counting.take(peer, s.room)
		if vault.counting.money(s.room) == 0:      # nothing left for later tonight either
			s.taken |= 1 << i
			s.at = Clock.game_s
			_say(s)
		return
	if i == PANEL and not bool(pad.get("ok", true)):
		if s.alarm == A.COUNTS:
			s.t = maxf(s.t - 5.0, 0.5)     # it doesn't like that
		_note(peer, "WRONG CODE")
	elif i == PANEL:
		if not pad.is_empty():
			vault.quiet(s.room)
		s.alarm = A.OFF
		_note(peer, "THE ALARM IS OFF")
	else:
		s.taken |= 1 << i
		s.at = Clock.game_s
		if is_store(s.room):
			vault.leave(vault.of_room[s.room], "search")
		_found(peer, s, row)
		if is_store(s.room) and vault.strong != null:
			vault.strong.searched(peer, vault.of_room[s.room], i)
	_say(s)


func _stop(peer: int) -> void:
	_work.erase(peer)
	Net.calls.send(&"burg_me", ["", 0.0], peer)


func _found(peer: int, s: State, row: Dictionary) -> void:
	var b: Body = players.bodies[peer]
	minds.deed("burglary", Players.id_of(peer), b.at())
	var sum := 0.0
	for f: Array in row.finds:
		sum += float(f[0])
	var roll := _dice.randf() * sum
	for f: Array in row.finds:
		roll -= float(f[0])
		if roll > 0.0:
			continue
		var worth := int(_dice.randf_range(float(f[2]), float(f[3])) * wealth(s.room))
		if String(f[1]) == "":
			_note(peer, "NOTHING IN THERE")
		elif String(f[1]) == "cash":
			Wallet.change(peer, worth, &"burglary")
			_note(peer, "$%d IN CASH" % worth)
		else:
			_swag(peer).append([f[1], worth])
			_tell_swag(peer)
			_note(peer, "%s, WORTH ABOUT $%d" % [f[1], roundi(worth / 10.0) * 10])
		return


# --------------------------------------------------------------------------------------------------------------- the goods
func _swag(peer: int) -> Array:
	return (Game.state.people.get_or_add("swag", {}) as Dictionary).get_or_add(Wallet.key_of(peer), [])


func swag_of(b: Body) -> Array:
	if b == players.mine():
		return mine
	return _swag(int(players.bodies.find_key(b))) if Net.is_host() and players.bodies.values().has(b) else []


static func _room_for(b: Body) -> int:
	return WITH_BAG if b.slung != 0 or b.holds != 0 else POCKETS


func _tell_swag(peer: int) -> void:
	Net.calls.send(&"burg", [-1, _swag(peer)], peer)


## Caught, or dead: it is gone.
func lose(peer: int) -> void:
	if not _swag(peer).is_empty():
		_swag(peer).clear()
		_tell_swag(peer)


## What that shop gives for it: 0 = they won't touch it. A thing with a number on it is for whoever has a fence in the back.
static func offer(r: Rooms.Room, t: Array, heat: int) -> int:
	if Cash.hot(String(t[0])):
		return Cash.offer(String(t[0]), int(t[1]), heat) if Cash.is_fence(r) else 0
	return int(int(t[1]) * PAWN)


func _sell(peer: int, r: Rooms.Room) -> void:
	var heat := int(police.heat_of(peer)) if police != null else 0
	var sum := 0
	var keeps: Array = []
	var n := 0
	var later := 0
	var books: bool = washers != null and washers.keeps_books(r)
	for t: Array in _swag(peer):
		if books and String(t[0]).contains("MARKED"):
			later += int(washers.book(peer, r, int(t[1]), heat))
			continue
		var gives := offer(r, t, heat)
		sum += gives
		n += int(gives > 0)
		if gives == 0:
			keeps.append(t)
	_swag(peer).assign(keeps)
	_tell_swag(peer)
	if n > 0:
		Wallet.change(peer, sum, &"pawn")
	var text := "" if n == 0 else ("SOLD FOR $%d" % sum if n == 1 else "SOLD %d FOR $%d" % [n, sum])
	if later > 0:
		washers.note(peer, "$%d COMES THROUGH THEIR BOOKS" % later)
	if not keeps.is_empty():
		var other: Rooms.Room = cash.fence_near(r.at) if cash != null else null
		text += ("" if n == 0 else ". ") + "THEY WON'T TOUCH THE %s" % keeps[0][0] + ("" if other == null else ". ASK AT %s, %s" % [other.of.name, cash.street(other.at)])
	_note(peer, text)


func _note(peer: int, t: String) -> void:
	Net.calls.send(&"burg_note", t, peer)


# ------------------------------------------------------------------------------------------------------------- the network
func _word_of(s: State) -> Array:
	var d := s.dog
	return [int(number[s.room]), s.taken, s.alarm, roundi(s.t), [snappedf(d.x, 0.1), snappedf(d.y, 0.1), snappedf(d.z, 0.1)] if d != Vector3.INF else []]


func _say(s: State) -> void:
	var now := _word_of(s)
	if now == s.said:
		return
	var was: Array = s.said
	s.said = now
	if s.alarm == A.RINGS and (was.is_empty() or int(was[2]) != A.RINGS):
		rang.emit(s.room)
	for peer: int in players.bodies:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"burg", now, peer)


func _told(_from: int, x: Array) -> void:
	if int(x[0]) < 0:
		mine = (x[1] as Array).duplicate(true)
		return
	if int(x[0]) >= inside.all.size():
		return
	var r := inside.all[int(x[0])]
	if x[1] is String:
		woof.emit(r)
		return
	if Net.is_host():
		return
	var s: State = _states.get_or_add(int(x[0]), State.new())
	s.room = r
	if int(x[2]) == A.RINGS and s.alarm != A.RINGS:
		rang.emit(r)
	s.taken = int(x[1])
	s.alarm = int(x[2]) as A
	s.t = float(x[3])
	s.dog = Vector3(x[4][0], x[4][1], x[4][2]) if not (x[4] as Array).is_empty() else Vector3.INF
