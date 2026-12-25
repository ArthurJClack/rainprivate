extends Node
## Money you can lose, and money you have to move: pockets that only hold so much, what is taken by the police and what lies where
## somebody died, cash machines with a limit, a camera and a memory, marked bills and hot goods, and the fence who takes them.
## Rows: data/economy/cash.json. What is in a pocket is src/economy/wallet.gd, in the bank bank.gd, in a crew's account crew.gd.
## docs/systems/cash.md
##
## The host decides everything. Where the machines are follows from the map, so everybody has the same ones.

const Wallet := preload("res://src/economy/wallet.gd")
const Bank := preload("res://src/economy/bank.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Origin := preload("res://src/world/origin.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Book := preload("res://src/police/book.gd")
const Police := preload("res://src/police/police.gd")
const Streets := preload("res://src/roads/streets.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/economy/cash.json"
const HOUR := 3600.0
const DAY := 86400.0
const CELL := 32.0
const SOLID := 40.0                # m from a player at which a machine is something to walk into
const SIZE := Vector3(0.62, 1.55, 0.5)
const TAKE := 1.3                  # m to money on the ground
const MONEY := 1000000             # what lies about, for Body: that + its number in persist.gd
const TRUCK := 1999999             # and from there on what src/economy/rounds.gd says
const KEPT := 24                   # uses of an account that the bank remembers

signal noted(text: String)         # our own player
signal used(n: int)                # everywhere: somebody is at that machine

class Atm:
	var n := 0
	var at := Vector3.ZERO         # the middle of its foot, against the wall
	var yaw := 0.0                 # its screen looks that way
	var branch := false            # of the bank itself: no fee
	var place := ""
	var spent := 0                 # host: what was taken since it was filled
	var filled := 0.0              # game s
	var body: StaticBody3D = null

static var _table: Dictionary = {}

var washers: Node = null           # src/economy/washers.gd
var players: Players
var world: Origin
var inside: Array = []             # Array[Rooms.Room]
var combat: Node = null
var police: Node = null
var cameras: Node = null
var burglary: Node = null
var residents: Node = null
var loads: Node = null
var left: Node = null              # src/core/persist.gd
var rounds: Node = null            # the truck that fills them: src/economy/rounds.gd
var graph: RefCounted = null       # the streets, for their names
var all: Array[Atm] = []
var board: Dictionary = {}         # {title, list: [[id, text], ...]} of the machine our own player stands at
var busy: Dictionary = {}          # number of a machine -> true, everywhere: somebody is at it
var pulled := 0                    # for tests
var _grid: Dictionary = {}
var _at: Dictionary = {}           # host: peer -> [Atm, page]
var _due: Array = []               # host: [police time, Callable]
var _fell: Dictionary = {}         # host: peer -> true, they are down
var _solid: Array[Atm] = []
var _dice: RandomNumberGenerator


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


static func _chance(id: String, what: String) -> float:
	return float(absi(hash(id + what)) % 10007) / 10007.0


## Has a number on it that somebody may be looking for?
static func hot(name: String) -> bool:
	return (table().hot as Array).any(func(w: String) -> bool: return name.contains(w))


func setup(p_players: Players, p_world: Origin, p_inside: Array, walls: Array) -> void:
	players = p_players
	world = p_world
	inside = p_inside
	var row: Dictionary = table().atm
	var near_: Dictionary = {}         # what stands there, by cell
	for b: Array in walls:
		(near_.get_or_add(_cell(Vector3(float(b[0]), 0, float(b[1]))), []) as Array).append(b)
	for r: Rooms.Room in inside:
		if r.of.is_empty() or String(r.of.use) == "apartments":
			continue
		var branch: bool = r.of.use == "offices" and Bank.is_branch(String(r.of.get("name", "")))
		if not branch and _chance(r.id, "atm") >= float((row.at as Dictionary).get(r.of.use, 0.0)):
			continue
		var x := _beside(r, near_)
		if is_nan(x):
			continue
		var a := Atm.new()
		a.n = all.size()
		a.at = r.spot([x, SIZE.z * 0.5 + 0.06])
		a.yaw = r.yaw
		a.branch = branch
		a.place = String(r.of.get("name", ""))
		all.append(a)
		(_grid.get_or_add(_cell(a.at), []) as Array).append(a)


## Beside the door, best where there is wall behind it, and clear of what stands on the sidewalk. NAN: nowhere.
func _beside(r: Rooms.Room, stands: Dictionary) -> float:
	var best := NAN
	var least := INF
	var walls: Array = []
	var c := _cell(r.at)
	for k in 9:
		walls.append_array(stands.get(c + Vector2i(k % 3 - 1, k / 3 - 1), []))
	for k: float in [1.45, -1.45, 1.9, -1.9, 2.5, -2.5, 3.2, -3.2]:
		var x := float(r.of.door) + k
		if absf(x) > float(r.of.w) * 0.5 - 0.4:
			continue
		var worse := absf(k) * 0.3
		for p: float in r.panes:
			worse += maxf(1.1 - absf(p - x), 0.0)
		var at := r.spot([x, 0.5])
		if walls.any(func(b: Array) -> bool: return absf(float(b[0]) - at.x) < 1.6 and absf(float(b[1]) - at.z) < 1.6 and Vector2(float(b[0]) - at.x, float(b[1]) - at.z).length() < float(b[2]) + 0.65):
			continue
		if worse < least:
			least = worse
			best = x
	return best


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i((Vector2(p.x, p.z) / CELL).floor())


func _ready() -> void:
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).purse = self)
	for b: Body in players.bodies.values():
		b.purse = self
	Net.calls.on(&"atm", func(_from: int, x: Dictionary) -> void: board = x)
	Net.calls.on(&"atm_busy", _told_busy)
	Net.calls.on(&"atm_do", _asked, true)
	Net.calls.on(&"cash_note", func(_from: int, t: String) -> void: noted.emit(t))
	Clock.tick.connect(_tick)
	if not Net.is_host() or Game.state == null:
		return
	_dice = Game.state.rng.stream("cash")
	Events.money_changed.connect(_changed)
	players.left.connect(func(peer: int) -> void: _leave(peer))
	Net.player_ready.connect(func(peer: int) -> void:
		for n: int in busy:
			Net.calls.send(&"atm_busy", [n, true], peer))
	if left != null:
		left.found.connect(_found)
	if loads != null:
		loads.bags.full.connect(func(peer: int) -> void: note(peer, "POCKETS FULL. $%d IS ALL THEY HOLD" % Wallet.pocket()))
		loads.bags.marked.connect(func(peer: int, sum: int) -> void:
			burglary._swag(peer).append(["MARKED BILLS", sum])
			burglary._tell_swag(peer)
			note(peer, "$%d THE BANK HAS THE NUMBERS OF. ONLY A FENCE TAKES THEM" % sum))
		loads.bags.stained.connect(func(peer: int, sum: int) -> void:
			burglary._swag(peer).append(["STAINED BILLS", sum])
			burglary._tell_swag(peer)
			note(peer, "$%d, ALL RED. ONLY A FENCE TAKES THEM" % sum))


func _exit_tree() -> void:
	for n: StringName in [&"atm", &"atm_busy", &"atm_do", &"cash_note"]:
		Net.calls.off(n)
	Clock.tick.disconnect(_tick)
	if Events.money_changed.is_connected(_changed):
		Events.money_changed.disconnect(_changed)


func note(peer: int, text: String) -> void:
	Net.calls.send(&"cash_note", text, peer)


# ------------------------------------------------------------------------------------------------- what Body asks and does
## 0: nothing. A machine is its number + 1, money on the ground MONEY + its number.
func near(b: Body) -> int:
	if b.mode != Body.Mode.GROUND or b.stun > 0.0 or b.health <= 0.0 or b.holds != 0:
		return 0
	var at := b.at()
	var look := Vector3(-sin(b.look_yaw), 0, -cos(b.look_yaw))
	if left != null:
		for n: int in left.near(at, TAKE, "money"):
			if absf((left.things[n].at as Vector3).y - at.y) < 1.2:
				return MONEY + n
	var c := _cell(at)
	for x in range(c.x - 1, c.x + 2):
		for y in range(c.y - 1, c.y + 2):
			for a: Atm in _grid.get(Vector2i(x, y), []):
				var to := (a.at - at) * Vector3(1, 0, 1)
				if to.length() < float(table().atm.reach) and absf(a.at.y - at.y) < 1.0 and to.normalized().dot(look) > 0.4 and (at - a.at).dot(Vector3(sin(a.yaw), 0, cos(a.yaw))) > 0.1:
					return a.n + 1
	return int(rounds.near(b)) if rounds != null else 0


func handle(x: int) -> Vector3:
	if x >= TRUCK:
		return rounds.handle(x)
	return (left.things[x - MONEY].at as Vector3) + Vector3.UP * 0.1 if x >= MONEY else all[x - 1].at + Vector3.UP * 1.15


func word(b: Body, x: int) -> String:
	if x >= TRUCK:
		return rounds.word(b, x)
	if x >= MONEY:
		var t: Dictionary = left.things.get(x - MONEY, {})
		return "TAKE $%d" % int(t.get("sum", 0)) if int(t.get("sum", 0)) > 0 else "TAKE WHAT LIES THERE"
	return "IN USE" if busy.has(x - 1) and board.is_empty() else ("CASH MACHINE" if board.is_empty() else "")


func use(b: Body, x: int) -> void:
	if not Net.is_host() or b.again or not players.bodies.values().has(b):
		return
	if x >= TRUCK:
		rounds.use(b, x)
		return
	var peer := int(players.bodies.find_key(b))
	if x >= MONEY:
		_pick_up(peer, x - MONEY)
	elif _at.has(peer):
		_leave(peer)
	elif not busy.has(x - 1):
		_open(peer, all[x - 1])


# ------------------------------------------------------------------------------------------------------------- the machines
func _open(peer: int, a: Atm) -> void:
	_at[peer] = [a, "home"]
	Net.calls.send(&"atm_busy", [a.n, true])
	_show(peer)
	_watched(peer, a, "Card read", 0)


func _leave(peer: int) -> void:
	if not _at.has(peer):
		return
	var a: Atm = _at[peer][0]
	_at.erase(peer)
	Net.calls.send(&"atm_busy", [a.n, false])
	if players.bodies.has(peer):
		Net.calls.send(&"atm", {}, peer)


func _told_busy(_from: int, x: Array) -> void:
	if bool(x[1]):
		busy[int(x[0])] = true
	else:
		busy.erase(int(x[0]))
	used.emit(int(x[0]))


## What is left in it.
func holds(a: Atm) -> int:
	if Clock.game_s - a.filled > float(table().atm.refill) * HOUR:
		a.filled = Clock.game_s
		a.spent = 0
	return int(table().atm.holds) - a.spent


## What this account can still take out, and put in, at machines today.
func may_take(peer: int) -> int:
	return int(table().atm.out_day) - int(Bank.account(peer).get("atm_out", 0))


func may_put(peer: int) -> int:
	return int(table().atm.in_day) - int(Bank.account(peer).get("atm_in", 0))


func _show(peer: int) -> void:
	var a: Atm = _at[peer][0]
	var row: Dictionary = table().atm
	var sum := Bank.has(peer)
	var list: Array = []
	var title := "CEDAR FEDERAL: $%d" % sum
	match String(_at[peer][1]):
		"home":
			list = [["out", "TAKE MONEY OUT"], ["in", "PUT MONEY IN"], ["x", "TAKE THE CARD BACK"]]
			if not a.branch:
				title += ", $%d FEE" % int(row.fee)
		"out":
			title += ", $%d MORE TODAY" % maxi(may_take(peer), 0)
			for s: float in row.sums:
				list.append(["out %d" % int(s), "$%d" % int(s)])
			list.append(["home", "BACK"])
		"in":
			title = "ON YOU: $%d. IT TAKES $%d MORE TODAY" % [Wallet.has(peer), maxi(may_put(peer), 0)]
			for s: float in row.puts:
				list.append(["in %d" % int(s), "$%d" % int(s)])
			list.append(["in all", "ALL OF IT"])
			list.append(["home", "BACK"])
	Net.calls.send(&"atm", {"title": title, "list": list}, peer)


func ask(what: String) -> void:
	Net.calls.send(&"atm_do", what)


func _asked(peer: int, x: Variant) -> void:
	if not x is String or not _at.has(peer) or not Net.is_host():
		return
	var what: PackedStringArray = (x as String).split(" ")
	if what[0] == "x":
		_leave(peer)
		return
	if what.size() == 1 and what[0] in ["home", "out", "in"]:
		_at[peer][1] = what[0]
	elif what[0] == "out" and (table().atm.sums as Array).has(float(what[1].to_int())):
		note(peer, _take(peer, _at[peer][0], what[1].to_int()))
	elif what[0] == "in":
		var sum := mini(Wallet.has(peer), maxi(may_put(peer), 0)) if what[1] == "all" else what[1].to_int()
		if sum >= 0:
			note(peer, _put(peer, _at[peer][0], sum))
	_show(peer)


func _take(peer: int, a: Atm, sum: int) -> String:
	var fee := 0 if a.branch else int(table().atm.fee)
	if sum > may_take(peer):
		return "THAT IS OVER YOUR LIMIT FOR TODAY"
	if sum > holds(a):
		return "THE MACHINE IS OUT OF CASH"
	if Bank.has(peer) < sum + fee:
		return "NOT ENOUGH IN THE ACCOUNT"
	var acc := Bank.account(peer)
	acc["atm_out"] = int(acc.get("atm_out", 0)) + sum
	a.spent += sum
	Bank.change(peer, -sum - fee, "Cash machine, %s" % where(a))
	Wallet.change(peer, sum, &"atm")
	_watched(peer, a, "out", sum)
	return "$%d OUT" % sum


func _put(peer: int, a: Atm, sum: int) -> String:
	if sum <= 0:
		return "NOTHING TO PUT IN" if Wallet.has(peer) <= 0 else "IT DOESN'T TAKE ANY MORE TODAY"
	if sum > may_put(peer):
		return "IT DOESN'T TAKE THAT MUCH IN A DAY"
	if Wallet.has(peer) < sum:
		return "YOU DON'T HAVE THAT ON YOU"
	var acc := Bank.account(peer)
	acc["atm_in"] = int(acc.get("atm_in", 0)) + sum
	var says := Bank.counter(peer, sum, "Cash machine, %s" % where(a))
	a.spent -= sum
	_watched(peer, a, "in", sum)
	return "$%d IN%s" % [sum, "" if says == "" else ". A LOT OF CASH TODAY: THE BANK WRITES THAT DOWN"]


func street(at: Vector3) -> String:
	return Streets.place(graph, at) if graph != null else ""


func where(a: Atm) -> String:
	return street(a.at) if graph != null else a.place


# ------------------------------------------------------------------------------------------------- its camera, and who asks
## Every use is a picture and a line in the bank's books: when, where, how much and what they had on.
func _watched(peer: int, a: Atm, what: String, sum: int) -> void:
	var id := Players.id_of(peer)
	var acc := Bank.account(peer)
	var list: Array = acc.get_or_add("uses", [])
	var x := {"t": Clock.game_s, "x": a.at.x, "y": a.at.y, "z": a.at.z, "what": what, "sum": sum, "desc": Clothes.says(id)}
	if not list.is_empty() and sum != 0 and int(list[0].sum) == 0 and Clock.game_s - float(list[0].t) < HOUR:
		list.pop_front()               # the one from putting the card in
	list.push_front(x)
	list.resize(mini(list.size(), KEPT))
	if police == null or sum != 0:
		return
	# A card somebody watches.
	for case: Book.Case in police.cases():
		if case.level < int(table().pull.level) or not knows(case, id) or not case.asked.has(&"bank"):
			continue
		var r: Array = table().pull.used
		_due.append([Police.now() + _dice.randf_range(float(r[0]), float(r[1])), func() -> void: _card(case, x)])


## Do they know who that is? A face, or a name on a file, is enough for a bank.
func knows(case: Book.Case, id: int) -> bool:
	return (case.suspects as Dictionary).has(id) and ((case.desc as Dictionary).has("face") or police.identity != null and police.identity.known(police.forces[case.force], id))


func _card(case: Book.Case, x: Dictionary) -> void:
	if case.state == Book.State.CHASE or case.state == Book.State.CLOSED:
		return
	police.forces[case.force].book.learn(case, {"desc": x.desc, "car": {}, "plates": []})
	case.last = Vector3(float(x.x), float(x.y), float(x.z))
	case.vel = Vector3.ZERO
	police.radio._say(case, "", "radio_card")
	if case.units.is_empty():
		police._take(case, 1.0)


## Cases that are bad enough: after a while somebody has a look at the bank's books.
func _pull() -> void:
	var row: Dictionary = table().pull
	for case: Book.Case in police.cases():
		if case.level < int(row.level) or case.asked.has(&"bank") or Police.now() - case.opened < float(row.after):
			continue
		for peer: int in players.bodies:
			var id := Players.id_of(peer)
			if not knows(case, id):
				continue
			case.asked[&"bank"] = true
			var acc := Bank.account(peer)
			var list: Array = (acc.get("uses", []) as Array).filter(func(x: Dictionary) -> bool: return Clock.game_s - float(x.t) < float(row.days) * DAY)
			if list.is_empty() and int(acc.flags) == 0:
				continue
			pulled += 1
			if washers != null:
				washers.frozen(peer)
			if not list.is_empty() and Clock.game_s - float(list[0].t) < float(row.fresh) * HOUR:
				police.forces[case.force].book.learn(case, {"desc": list[0].desc, "car": {}, "plates": []})
			if int(acc.flags) > 0:
				case.flagged = true        # somebody with that much cash: every agency hears of them
			police.radio._say(case, "", "radio_bank")
			Events.post(&"bank_pulled", [id, case.force, list.size(), int(acc.flags)])


# ---------------------------------------------------------------------------------------------- too much, taken, left behind
func _changed(peer: int, kind: StringName, by: int, _why: StringName) -> void:
	if kind == &"cash" and by > 0 and players.bodies.has(peer):
		_spill(peer)


## More than pockets hold goes into the bag on their back, or into a new one.
func _spill(peer: int) -> void:
	var over := Wallet.has(peer) - Wallet.pocket()
	var b: Body = players.bodies[peer]
	if over <= 0 or loads == null or b.health <= 0.0:
		return
	var bag: RefCounted = loads.number(b.slung - 1) if b.slung != 0 else null
	var into := int(loads.bags.put_in(bag, "cash", over)) if bag != null and loads.bags.rows.has(bag.goods) else 0
	if into > 0:
		Wallet.change(peer, -into, &"bag")
		note(peer, "POCKETS FULL. $%d WENT INTO YOUR BAG" % into)
	over -= into
	if over <= 0:
		return
	var l: RefCounted = loads.make("sack", b.at() + b.forward() * 0.5 + Vector3.UP * 0.5, b.yaw)
	if l == null:
		return
	l.rec.by = "overflow"
	into = int(loads.bags.put_in(l, "cash", over))
	Wallet.change(peer, -into, &"bag")
	note(peer, "POCKETS FULL. THE OTHER $%d ARE IN A BAG AT YOUR FEET" % into)


## Caught: what is in their pockets stays with the police. Returns how much that was.
func busted(peer: int) -> int:
	_leave(peer)
	var sum := Wallet.has(peer)
	if sum > 0:
		Wallet.change(peer, -sum, &"seized")
	if burglary != null:
		burglary.lose(peer)
	return sum


## Dead: it lies where they fell, for whoever comes by first.
func fell(peer: int) -> void:
	_leave(peer)
	if left == null or not players.bodies.has(peer):
		return
	var b: Body = players.bodies[peer]
	var sum := Wallet.has(peer)
	var goods: Array = burglary._swag(peer).duplicate(true) if burglary != null else []
	if sum <= 0 and goods.is_empty():
		return
	if b.at().y < b.water() - 0.3:
		Wallet.change(peer, -sum, &"drowned")
		if burglary != null:
			burglary.lose(peer)
		note(peer, "THE WATER TOOK WHAT YOU HAD ON YOU")
		return
	if left.put("money", b.at() + Vector3.UP * 0.02, b.yaw, {"sum": sum, "things": goods.size(), "_goods": goods, "_of": Wallet.key_of(peer)}) == 0:
		return
	if sum > 0:
		Wallet.change(peer, -sum, &"dropped")
	if burglary != null:
		burglary.lose(peer)
	note(peer, "$%d LIE WHERE YOU FELL. FIVE MINUTES, IF NOBODY ELSE IS FASTER" % sum if sum > 0 else "WHAT YOU HAD LIES WHERE YOU FELL")


func _pick_up(peer: int, n: int) -> void:
	var t: Dictionary = left.things.get(n, {})
	if t.is_empty() or t.k != "money":
		return
	left.drop(n)
	if int(t.sum) > 0:
		Wallet.change(peer, int(t.sum), &"found")
	if burglary != null and not (t.get("_goods", []) as Array).is_empty():
		(burglary._swag(peer) as Array).append_array(t._goods)
		burglary._tell_swag(peer)
	var more := (t.get("_goods", []) as Array).size()
	note(peer, "$%d%s" % [int(t.sum), "" if more == 0 else (" AND THE %s" % t._goods[0][0] if more == 1 else " AND %d THINGS" % more)])


## A resident came across it. The honest ones leave it alone.
func _found(n: int) -> void:
	var t: Dictionary = left.things[n]
	if t.k != "money" or residents == null:
		return
	var row: Dictionary = table().lost
	for l: Object in residents.close.values():
		if (l.at as Vector3).distance_to(t.at) < float(row.near) and float(l.one.traits.honest) < float(row.steals):
			l.one.cash += int(t.sum)       # and there it can be picked from their pocket again
			left.drop(n)
			return


# ------------------------------------------------------------------------------------------------------------- the back room
## Does somebody in the back of that place buy what others don't touch?
static func is_fence(r: Rooms.Room) -> bool:
	if r.of.is_empty() or String(r.of.use) == "apartments":
		return false
	var row: Dictionary = table().fence
	return (row.shops as Array).has(Plan.kind_of(String(r.of.use), String(r.of.get("name", "")))) and _chance(r.id, "fence") < float(row.share)


## The nearest place with one, for whoever got sent away elsewhere.
func fence_near(at: Vector3) -> Rooms.Room:
	var best: Rooms.Room = null
	for r: Rooms.Room in inside:
		if is_fence(r) and (best == null or r.at.distance_squared_to(at) < best.at.distance_squared_to(at)):
			best = r
	return best


## What they give for a thing worth that much, with `heat` on whoever brings it.
static func offer(name: String, worth: int, heat: int) -> int:
	var row: Dictionary = table().fence
	return roundi(worth * maxf(float(row.bills if name.contains("MARKED") else (row.stained if name.contains("STAINED") else row.cut)) - float(row.heat) * heat, float(row.least)))


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(_dt: float) -> void:
	if Clock.tick_count % 6 != 2:
		return
	var t0 := Cost.begin()
	_make_solid()
	if Net.is_host() and Game.state != null:
		for peer: int in _at.keys():
			var b: Body = players.bodies.get(peer)
			var a: Atm = _at[peer][0]
			if b == null or b.health <= 0.0 or b.mode != Body.Mode.GROUND or b.stun > 0.0 or b.at().distance_to(a.at) > float(table().atm.reach) + 0.5:
				_leave(peer)
		for peer: int in players.bodies:
			if combat == null or not combat.is_down(Players.id_of(peer)):
				_fell.erase(peer)
			elif not _fell.has(peer):
				_fell[peer] = true
				fell(peer)
		if police != null:
			for k in range(_due.size() - 1, -1, -1):
				if Police.now() >= float(_due[k][0]):
					(_due[k][1] as Callable).call()
					_due.remove_at(k)
			if Clock.tick_count % 60 == 2:
				_pull()
	Cost.end(&"cash", t0)


func _make_solid() -> void:
	var want: Array[Atm] = []
	for peer: int in players.bodies:
		if not Net.is_host() and peer != Net.my_peer():
			continue
		var at := (players.bodies[peer] as Body).at()
		var c := _cell(at)
		for x in range(c.x - 1, c.x + 2):
			for y in range(c.y - 1, c.y + 2):
				for a: Atm in _grid.get(Vector2i(x, y), []):
					if a.at.distance_squared_to(at) < SOLID * SOLID and not want.has(a):
						want.append(a)
	for a in _solid:
		if not want.has(a):
			a.body.queue_free()
			a.body = null
	for a in want:
		if a.body == null:
			a.body = StaticBody3D.new()
			a.body.collision_mask = 0
			a.body.set_meta(&"material", "sheet_metal")
			var s := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = SIZE
			s.shape = box
			s.position.y = SIZE.y * 0.5
			a.body.add_child(s)
			a.body.transform = Transform3D(Basis(Vector3.UP, a.yaw), world.from_world(a.at.x, a.at.y, a.at.z))
			world.add_child(a.body)
	_solid = want
