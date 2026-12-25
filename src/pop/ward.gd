extends Node
## The hospitals one can walk into: whoever lifecycle.gd sent away to one lies in a bed there until they are well, next to a
## few who are only ill. Somebody who put one of them there and shows their face is known again. The desk patches people up
## for money, day and night, and tells the police about bullets. Players who go down wake up outside, with a bill.
## docs/systems/lifecycle.md
##
## Numbers: data/pop/ward.json. The room is a kit like any shop (`hospital` in data/interiors/kits.json), its beds are `row.beds`.
## Saved in Game.state.people.ward: slot -> {door, by: whose doing (a player's key), paid}.

const Residents := preload("res://src/pop/residents.gd")
const Lifecycle := preload("res://src/pop/lifecycle.gd")
const Minds := preload("res://src/pop/minds.gd")
const Memory := preload("res://src/pop/memory.gd")
const Senses := preload("res://src/pop/senses.gd")
const Days := preload("res://src/pop/days.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Police := preload("res://src/police/police.gd")
const Combat := preload("res://src/combat/combat.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Bank := preload("res://src/economy/bank.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const TABLE := "res://data/pop/ward.json"
const KIND := "hospital"
const DESK := 40                   # what near() says for the desk. A hospital has no glass cases and no washing machines
const EVERY := 10                  # ticks

signal noted(text: String)         # our own screen

static var _t: Dictionary = {}

var residents: Residents
var lifecycle: Lifecycle
var minds: Minds
var police: Police
var combat: Combat
var players: Players
var vault: Vault
var places: Array[Vault.Place] = []
var beds: Dictionary = {}          # Life -> [place, bed], those who are to be seen
var count := {"patched": 0, "told": 0, "known": 0, "woke": 0}      # for tests
var _save: Dictionary = {}
var _calls: Dictionary = {}        # Life -> [s until they press the button, peer]
var _shot: Dictionary = {}         # peer -> tick a bullet last hit them
var _tells: Array = []             # [s, place]
var _dice: RandomNumberGenerator


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func _ready() -> void:
	vault.ward = self
	for p in vault.all:
		if p.kind == KIND and p.room.door >= 0:
			places.append(p)
	Net.calls.on(&"ward_note", func(_from: int, x: String) -> void: noted.emit(x))
	if not Net.is_host() or Game.state == null:
		return
	_save = Game.state.people.get_or_add("ward", {})
	_dice = Game.state.rng.stream("ward")
	lifecycle.taken.connect(_taken)
	residents.returned.connect(func(l: Life, _why: String) -> void: _forget(l))
	minds.said_to.connect(_said_to)
	combat.hit.connect(_hit)
	if not places.is_empty():
		combat.wakes = _wakes
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"ward_note")
	vault.ward = null
	combat.wakes = Callable()
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func note(peer: int, text: String) -> void:
	Net.calls.send(&"ward_note", text, peer)


## The hospital closest to there, null = this map has none.
func closest(at: Vector3) -> Vault.Place:
	var best: Vault.Place = null
	for p in places:
		if best == null or p.room.at.distance_squared_to(at) < best.room.at.distance_squared_to(at):
			best = p
	return best


# -------------------------------------------------------------------------------------------------------------- who lies there
func _taken(l: Life, by: int) -> void:
	var p := closest(l.at)
	if p != null:
		_save[l.one.slot] = {"door": p.room.door, "by": Minds.who(by) if by != 0 else "", "paid": false}


func _forget(l: Life) -> void:
	_save.erase(l.one.slot)
	_out_of(l)


func _out_of(l: Life) -> void:
	_calls.erase(l)
	if beds.erase(l):
		minds.busy.erase(l)


## Host: everybody who belongs into a bed there and isn't in one, as many as there are beds.
func _fill(p: Vault.Place) -> void:
	var door := p.room.door
	var size: int = (p.room.row.get("beds", []) as Array).size()
	if size == 0 or not residents.rooms.has(door):
		return
	var here := 0
	for slot: int in _save:
		here += int(int(_save[slot].door) == door)
	var tries := 0
	while here < mini(int(table().ill), size) and tries < 200:      # nobody was here to see them come
		tries += 1
		var l := residents.anybody(_dice)
		if l.mode != M.IN or l.post >= 0 or l.away != "" or l.plan.is_empty() or l.plan[l.k].act != Days.Act.HOME or l.one.home == door or residents._away(l.at) < Residents.UNSEEN:
			continue
		var stay: Array = table().stay
		residents.send_away(l, "hospital", (Clock.day() + _dice.randi_range(int(stay[0]), int(stay[1]))) * Days.DAY + (9.0 + 3.0 * _dice.randf()) * Days.H)
		_save[l.one.slot] = {"door": door, "by": "", "paid": false}
		here += 1
	var free := range(size)
	for l: Life in beds:
		if beds[l][0] == p:
			free.erase(int(beds[l][1]))
	for slot: int in _save.keys():
		var l := residents.lives[slot]
		if l.away != "hospital":
			_save.erase(slot)              # up and about, or dead
			continue
		if free.is_empty() or int(_save[slot].door) != door or beds.has(l) or l.mode != M.GONE or Clock.game_s >= l.back:
			continue
		# The first beds are the ones by the door.
		var k: int = free[absi(hash(slot)) % free.size()]
		residents.lay(l, door, k)
		if l.mode == M.OUT:
			free.erase(k)
			beds[l] = [p, k]
			minds.busy[l] = true


func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 4:
		return
	var t0 := Cost.begin()
	var dt := EVERY * Clock.DT
	for l: Life in beds.keys():
		if l.away == "" or l.mode != M.OUT:        # got up, or nobody is near any more
			_out_of(l)
	for p in places:
		if Clock.tick_count % (EVERY * 6) == 4 and p.room.ready and residents.rooms.has(p.room.door):
			_fill(p)
	if not beds.is_empty():
		_look()
	for l: Life in _calls.keys():
		var c: Array = _calls[l]
		c[0] = float(c[0]) - dt
		if float(c[0]) <= 0.0:
			_calls.erase(l)
			_press(l, int(c[1]))
	for k in range(_tells.size() - 1, -1, -1):
		_tells[k][0] = float(_tells[k][0]) - dt
		if float(_tells[k][0]) <= 0.0:
			count.told += 1
			if police != null:
				police.alarm("bullet", (_tells[k][1] as Vault.Place).room.at)
			_tells.remove_at(k)
	Cost.end(&"ward", t0)


# ------------------------------------------------------------------------------------------------------------------ known again
func _by(l: Life, peer: int) -> bool:
	var key := String((_save.get(l.one.slot, {}) as Dictionary).get("by", ""))
	return key != "" and key == Wallet.key_of(peer)


## Can they tell who that is?
func _knows(l: Life, b: Body, peer: int) -> float:
	var how := minds.sees(l, b, true)
	return how if how >= float(table().knows.sure) and Senses.made_out(Minds.worn(Players.id_of(peer)), how).has("face") else 0.0


func _look() -> void:
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.health <= 0.0:
			continue
		for l: Life in beds:
			if _calls.has(l) or bool(_save.get(l.one.slot, {}).get("paid", true)) or not _by(l, peer) or l.at.distance_to(b.at()) > float(table().knows.near) or _knows(l, b, peer) <= 0.0:
				continue
			minds.say(l, minds.talk.line(l.one.slot, "ward_you"))
			count.known += 1
			_calls[l] = [float(table().knows.call), peer]


## The button by the bed. They have all day to describe who it was, if they are still in there.
func _press(l: Life, peer: int) -> void:
	var b: Body = players.bodies.get(peer)
	if b == null or not beds.has(l):
		return
	_save[l.one.slot].paid = true          # once is enough
	var rec := minds.deed_seen("assault", l, peer, maxf(_knows(l, b, peer), 0.6))
	if rec.is_empty():
		return
	var crime := rec.duplicate(true)
	crime.merge({"by": Players.id_of(peer), "witness": l.one.id, "y": b.at().y}, true)
	minds.say(l, minds.talk.line(l.one.slot, "ward_call"))
	Events.post(&"crime_reported", [crime])


func _said_to(peer: int, l: Life, what: String) -> void:
	if not beds.has(l):
		return
	var b: Body = players.bodies[peer]
	var slot := l.one.slot
	var mine := _by(l, peer) and _knows(l, b, peer) > 0.0
	match what:
		"bribe":
			if not mine:
				minds.say(l, minds.talk.line(slot, "ward_gift"))
				return
			var name_ := Minds.who(Players.id_of(peer))
			var had := Wallet.has(peer)
			minds._bribe(l, b, peer, name_, minds.memory.about(slot, name_, Clock.game_s))
			if Wallet.has(peer) < had:
				_calls.erase(l)
				_save[slot].paid = true
		"threaten":
			if float(l.one.traits.brave) > 0.66:
				minds.say(l, minds.talk.line(slot, "threat_brave"))
				_calls[l] = [0.5, peer]
			else:
				minds.say(l, minds.talk.line(slot, "ward_quiet"))
				_calls.erase(l)
				if mine:
					_save[slot].paid = true
				minds.deed_seen("threat", l, peer, 0.9)
		_:
			var hurt := String((_save.get(slot, {}) as Dictionary).get("by", "")) != ""
			minds.say(l, minds.talk.line(slot, "ward_you" if mine else ("ward_hurt" if hurt else "ward")))


# -------------------------------------------------------------------------------------------------------------------- the desk
func _hit(id: int, _zone: int, _at: Vector3, by: int, took: float, _health: float, sure: bool) -> void:
	var peer := Players.peer_of(id)
	if not sure or peer <= 0 or by == id or by == 0 or took < 1.0:
		return
	var b := combat._body(by)
	if b != null and b.arms.armed():
		_shot[peer] = Clock.tick_count


static func price(b: Body) -> int:
	return int(table().care.base) + ceili((100.0 - b.health) * float(table().care.each) / 5.0) * 5


## DESK when somebody is there to ask and there is something to patch up, else 0.
func near(b: Body, p: Vault.Place) -> int:
	if p.kind != KIND or b.health <= 0.0 or 100.0 - b.health < float(table().care.least) or not p.room.row.has("register"):
		return 0
	return DESK if Holdup._off(where(p), b) < float(table().care.reach) and vault.staffed(p) else 0


func where(p: Vault.Place) -> Vector3:
	return p.room.spot(p.room.row.register)


func word(b: Body, _p: Vault.Place) -> String:
	return "GET PATCHED UP, $%d" % price(b)


## Host.
func use(peer: int, b: Body, p: Vault.Place) -> void:
	if near(b, p) == 0:
		return
	var sum := price(b)
	if Wallet.has(peer) >= sum:
		Wallet.pay(peer, sum, &"hospital")
	elif not Bank.pay(peer, sum, "Mercy Point Hospital"):
		note(peer, "THAT'S $%d. YOU HAVE LESS" % sum)
		return
	count.patched += 1
	combat.nurse(Players.id_of(peer))
	note(peer, "PATCHED UP FOR $%d" % sum)
	var nurse: Life = null
	for l: Life in residents.close.values():
		if not l.nook.is_empty() and int(l.nook[0]) == p.room.door and int(l.nook[1]) == -1:
			nurse = l
	var tells := INF
	if _shot.has(peer) and Clock.tick_count - int(_shot[peer]) < int(table().tells.keeps) * Clock.TICK_HZ:
		tells = float(table().tells.gun)
	if police != null and int(police.heat_of(peer)) > 0 and Senses.made_out(Minds.worn(Players.id_of(peer)), 1.0).has("face"):
		tells = minf(tells, float(table().tells.wanted))
	if nurse != null:
		minds.say(nurse, minds.talk.line(nurse.one.slot, "nurse_gun" if _shot.has(peer) and tells < INF else "nurse"))
	_shot.erase(peer)
	if tells < INF:
		_tells.append([tells, p])


# --------------------------------------------------------------------------------------------------------- waking up out there
## combat.gd asks where somebody who went down is on their feet again. {} = where it always was.
func _wakes(id: int, at: Vector3) -> Dictionary:
	var p := closest(at)
	var peer := Players.peer_of(id)
	if p == null or peer <= 0:
		return {}
	count.woke += 1
	_shot.erase(peer)
	var row: Dictionary = table().bill
	var sum := mini(clampi(int(Bank.has(peer) * float(row.share)), int(row.least), int(row.most)), Bank.has(peer))
	if sum > 0:
		Bank.change(peer, -sum, "Mercy Point Hospital")
		note(peer, "HOSPITAL BILL: $%d" % sum)
	var out := residents.walks.before(p.room.door, 1.4)
	return {"x": out.x, "y": out.y, "z": out.z, "yaw": wrapf(float(residents.walks.doors[p.room.door].yaw) + PI, -PI, PI)}
