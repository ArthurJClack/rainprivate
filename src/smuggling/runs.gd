extends Node
## Smuggling jobs: a skipper on the pier who has cases, a buyer somewhere uphill with a van to put them in, and the money.
## Data: data/smuggling.json. The host decides everything; a player is sent the offers, and the job they are part of.
##
## The skipper and the buyers are bodies like any other (players.strays) while a player is around: they can be shot, and then
## there is no work for a while, or nobody who pays.

const Loads := preload("res://src/smuggling/loads.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Ids := preload("res://src/core/ids.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Town := preload("res://src/traffic/town.gd")
const Bank := preload("res://src/economy/bank.gd")
const Cash := preload("res://src/economy/cash.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/smuggling.json"
const FIRST := 0x2000000           # person numbers from here to twice that; the first is the skipper
const AROUND := 120.0              # m from a player within which they have a body
const HIDDEN := 85.0               # m from everyone where a van may come and go
const NEAR := 2.8                  # m to talk
const DT := 1.0 / 60.0

signal told()                      # any machine: `job` or `offers` changed
signal settled(peers: Array)       # host: the buyer paid them
signal noted(what: String, sum: int)      # any machine: done, short, over

class Contact:
	var id := 0
	var at := Vector3.ZERO
	var yaw := 0.0
	var body: Body = null
	var run: Dictionary = {}       # {}: the skipper
	var said: Array = []
	var leaves := false            # to their van
	var quiet := 0.0               # s until they say the next thing

static var table: Dictionary = {}

var players: Players
var cars: Cars
var town: Town
var loads: Loads
var police: Node = null            # src/police/police.gd, or null
var job: Dictionary = {}           # our own: {goods, n, pay, drop, x, y, z, done, due, aboard, state}
var offers: Array = []             # [[goods, n, $ in all, drop], ...]
var by_role := false               # how our crew splits
var runs: Array = []               # host: {id, goods, n, pay, drop, taker, hands, done, due, van, spot, role}
var contacts: Dictionary = {}      # host: person id -> Contact
var dice: RandomNumberGenerator
var _state: Dictionary = {}
var _sent: Dictionary = {}         # peer -> what they were told last
var _spots: Array = []


static func is_one(id: int) -> bool:
	var n := Ids.number_of(id)
	return Ids.kind_of(id) == Ids.Kind.PERSON and n >= FIRST and n < FIRST * 2


static func id_of(run: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (FIRST + run % FIRST)


static func prepare() -> void:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


func setup(p_town: Town, p_loads: Loads, parking: Array) -> void:
	prepare()
	town = p_town
	cars = town.cars
	players = town.players
	loads = p_loads
	_spots = parking


func _ready() -> void:
	process_physics_priority = -10
	Net.calls.on(&"job", func(_from: int, x: Array) -> void:
		job = x[0]
		offers = x[1]
		by_role = bool(x[2])
		loads.closed.clear()
		for car: int in x[3]:
			loads.closed[car] = true
		told.emit())
	Net.calls.on(&"job_note", func(_from: int, x: Array) -> void: noted.emit(String(x[0]), int(x[1])))
	Net.calls.on(&"job_do", _asked, true)
	if not Net.is_host() or Game.state == null:
		return
	dice = Game.state.rng.stream("smuggling")
	_state = Game.state.smuggling
	runs = _state.get_or_add("runs", [])
	var p: Dictionary = table.pickup
	if Clock.game_s >= float(_state.get("skipper", 0.0)):
		_contact(0, Vector3(p.x, p.y, p.z), float(p.yaw), {})
	for r: Dictionary in runs:
		_man(r)
	loads.stowed.connect(_stowed)
	loads.taken.connect(_taken)
	loads.lost.connect(_lost)
	Clock.tick.connect(_tick)
	_restock(true)


func _exit_tree() -> void:
	Net.calls.off(&"job")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	Net.calls.off(&"job_note")
	Net.calls.off(&"job_do")
	for c: Contact in contacts.values():
		_away(c)
	contacts.clear()


# --------------------------------------------------------------------------------------------------------------- the people
func _contact(run: int, at: Vector3, yaw: float, r: Dictionary) -> Contact:
	var c := Contact.new()
	c.id = id_of(run)
	c.at = at
	c.yaw = yaw
	c.run = r
	contacts[c.id] = c
	return c


func _off(at: Vector3) -> float:
	var d := INF
	for b: Body in players.bodies.values():
		d = minf(d, b.at().distance_to(at))
	return d


func _come(c: Contact) -> void:
	var b := Body.new()
	b.world = players.world
	b.spots = players.spots
	players.world.add_child(b)
	b.put(c.at + Vector3.UP * 0.15)
	b.yaw = c.yaw
	b.look_yaw = c.yaw
	c.body = b
	players.strays[c.id] = b
	_tell(c)


func _away(c: Contact) -> void:
	if c.body == null:
		return
	players.strays.erase(c.id)
	Game.people.drop(c.id)
	c.body.queue_free()
	c.body = null
	c.said = []


func _tell(c: Contact) -> void:
	var at := c.body.at()
	var x := Players.looks(c.body)
	if Game.people.has(c.id) and c.said.size() == 2 and c.said[1] == x and (c.said[0] as Vector3).distance_to(at) < 0.03 and Game.people.velocity(c.id).length() < 0.05:
		return
	c.said = [at, x]
	Game.people.set_motion(c.id, at.x, at.y, at.z, c.body.velocity if c.body.velocity.length() > 0.15 else Vector3.ZERO, x, 10.0)


func say(c: Contact, what: String, wait: float = 2.5) -> void:
	if c == null or c.body == null or c.quiet > 0.0 and wait > 0.0:
		return
	c.quiet = wait
	var list: Array = table.lines[what]
	var text := String(list[randi() % list.size()])
	Net.calls.send(&"line", [c.id, text, 1.6 + text.length() * 0.055])


func alive(c: Contact) -> bool:
	return c != null and (c.body == null or c.body.stun < Body.OUT)


func skipper() -> Contact:
	return contacts.get(id_of(0))


func _physics_process(_delta: float) -> void:
	if contacts.is_empty():
		return
	var t0 := Cost.begin()
	for c: Contact in contacts.values():
		if c.body == null:
			continue
		var at := c.body.at()
		if players.solids != null and not players.solids.want(at.x, at.z):
			continue
		var cmd := Cmd.new()
		cmd.yaw = c.yaw
		if c.body.stun < Body.OUT and c.body.mode == Body.Mode.GROUND:
			if c.leaves:
				var r: Cars.Row = cars.rows.get(int(c.run.get("van", 0)))
				if r != null:
					var to := (r.xf() * (Models.seats(r.model)[0].out as Vector3) - at) * Vector3(1, 0, 1)
					# Round the back of it, not through it.
					var side := (r.xf().affine_inverse() * at).x
					if side > -float(Models.row(r.model).shape.width) * 0.5 - 0.25:
						var corner := r.xf() * (Loads.behind(r.model) + Vector3(-float(Models.row(r.model).shape.width) * 0.5 - 0.6 if absf(side) < 1.6 else 0.0, 0, 0.3))
						to = (corner - at) * Vector3(1, 0, 1)
					cmd.yaw = atan2(-to.x, -to.z)
					cmd.move = Vector2(0, 1)
					cmd.buttons = Cmd.B.WALK
			else:
				var least := 9.0
				for b: Body in players.bodies.values():
					var to := (b.at() - at) * Vector3(1, 0, 1)
					if to.length() < least and to.length() > 0.3:
						least = to.length()
						cmd.yaw = atan2(-to.x, -to.z)
				var home := (c.at - at) * Vector3(1, 0, 1)
				if home.length() > 1.2:
					cmd.yaw = atan2(-home.x, -home.z)
					cmd.move = Vector2(0, 1)
					cmd.buttons = Cmd.B.WALK
		elif c.body.stun >= Body.OUT and c.body.is_on_floor() and c.body.velocity.length() < 0.05:
			continue
		c.body.step(cmd)
	Cost.end(&"smuggling", t0)


# ----------------------------------------------------------------------------------------------------------------- the pier
## New cases, when nobody looks.
func _restock(first: bool = false) -> void:
	var p: Dictionary = table.pickup
	var at := Vector3(p.x, p.y, p.z)
	if not first and _off(at) < AROUND:
		return
	if Clock.game_s < float(_state.get("skipper", 0.0)):
		return
	var c := skipper()
	if not alive(c) or c == null:
		if c != null:
			_away(c)
		_contact(0, at, float(p.yaw), {})
	var stacks: Array = p.stock
	var k := 0
	for g: String in Loads.rows:
		var have := 0
		for l: Loads.Load in loads.all.values():
			have += int(l.goods == g and bool(l.rec.stock))
		var want := int(Loads.rows[g].stock)
		if have > 0 and have < want:
			for l: Loads.Load in loads.all.values().filter(func(o: Loads.Load) -> bool: return o.goods == g and bool(o.rec.stock)):
				loads.destroy(l, "tidied")
			have = 0
		var high := float(loads.props.rows[Loads.rows[g].case].box[0][1]) + 0.01
		for n in want:
			var s: Array = stacks[(k + n / 2) % stacks.size()]
			if have == 0:
				var l := loads.make(g, Vector3(float(s[0]), float(p.y) + 0.01 + (n % 2) * high, float(s[1])), PI * 0.5 + dice.randf_range(-0.08, 0.08))
				if l != null:
					l.rec.stock = true
		k += ceili(want / 2.0)
	_offer()


## What there is to do, new every time.
func _offer() -> void:
	var list: Array = []
	var p: Dictionary = table.pickup
	var free := range((table.drops as Array).size())
	for r: Dictionary in runs:
		free.erase(int(r.drop))
	for g: String in Loads.rows:
		var have := 0
		for l: Loads.Load in loads.all.values():
			have += int(l.goods == g and bool(l.rec.stock))
		var row: Dictionary = Loads.rows[g]
		if have < int(row.job[0]) or free.is_empty():
			continue
		var n := mini(dice.randi_range(int(row.job[0]), int(row.job[1])), have)
		var drop: int = free[dice.randi() % free.size()]
		var d: Dictionary = table.drops[drop]
		var km := Vector2(float(d.x) - float(p.x), float(d.z) - float(p.z)).length() / 1000.0
		list.append([g, n, roundi(float(row.pay) * n * (1.0 + km * float(table.per_km)) / 5.0) * 5, drop])
	_state["offers"] = list


## This one on top of the list, and a skipper to ask, for a first job: src/story/intro.gd. Asked again and again.
func offer_first(o: Array) -> void:
	_state["skipper"] = minf(float(_state.get("skipper", 0.0)), Clock.game_s + 300.0)
	var list: Array = _state.get("offers", [])
	if skipper() == null or skipper().leaves or not list.is_empty() and list[0][0] == o[0] and int(list[0][1]) == int(o[1]):
		return
	var have := 0
	for l: Loads.Load in loads.all.values():
		have += int(l.goods == o[0] and bool(l.rec.stock))
	if have < int(o[1]):
		return
	var drop := int(o[3])
	while runs.any(func(r: Dictionary) -> bool: return int(r.drop) == drop) and drop < (table.drops as Array).size() - 1:
		drop += 1
	_state["offers"] = [[o[0], int(o[1]), int(o[2]), drop]] + list


# --------------------------------------------------------------------------------------------------------------- the van
## A free curb near there that nobody can see right now.
func _curb(d: Dictionary) -> Dictionary:
	var best := {}
	var least := float(table.within)
	for s: Dictionary in _spots:
		var away := Vector2(float(s.x) - float(d.x), float(s.z) - float(d.z)).length()
		if away >= least:
			continue
		var at := Vector3(s.x, s.y, s.z)
		if _off(at) < HIDDEN or cars.rows.values().any(func(r: Cars.Row) -> bool: return r.at.distance_squared_to(at) < 36.0):
			continue
		least = away
		best = s
	return best


func _man(r: Dictionary) -> void:
	var row: Cars.Row = cars.rows.get(int(r.van))
	if row == null:
		return
	row.keep = true
	var half := float(Models.row(row.model).shape.width) * 0.5
	var at := row.xf() * Vector3(half + 0.95, -float(Models.row(row.model).shape.ride) + 0.14, float(Models.row(row.model).shape.back) - 0.3)
	_contact(int(r.id), at, Basis(row.q).get_euler().y + PI * 0.5, r)


func _send_van(r: Dictionary) -> void:
	var s := _curb(table.drops[int(r.drop)])
	if s.is_empty():
		return
	var row := cars.add(String(table.van[0]), int(table.van[1]), Vector3(float(s.x), float(s.y) + 0.02, float(s.z)), float(s.yaw))
	r.van = row.id
	_man(r)


# ------------------------------------------------------------------------------------------------------------ what we ask
## What there is to pick from in front of one of them, on every machine: [text, ...].
func options(id: int) -> Array:
	var out: Array = []
	if id == id_of(0):
		if not job.is_empty():
			return ["GIVE UP THE JOB"]
		for o: Array in offers:
			var down := stake(int(o[2]))
			out.append("%d %s TO %s, $%d%s" % [int(o[1]), String(Loads.rows[o[0]].name), String(table.drops[int(o[3])].name), int(o[2]), ", $%d DOWN" % down if down > 0 else ""])
		if Net.players.size() > 1 and not offers.is_empty():
			out.append("CREW SPLIT: %s" % ("WHOEVER TAKES IT GETS MORE" if by_role else "EVEN"))
	elif not job.is_empty() and int(job.done) > 0:
		out.append("THAT'S ALL I'VE GOT ($%d)" % int(job.due))
	return out


## What the skipper wants to see first for a job that pays that much. It comes back with the pay.
static func stake(pay: int) -> int:
	var row: Dictionary = Cash.table().stake
	return roundi(pay * float(row.share) / float(row.round)) * int(row.round) if pay >= int(row.from) else 0


func ask(id: int, i: int) -> void:
	Net.calls.send(&"job_do", [id, i])


func _asked(peer: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 2 or not x[0] is int or not x[1] is int or not players.bodies.has(peer):
		return
	var c: Contact = contacts.get(x[0])
	var b: Body = players.bodies[peer]
	if c == null or c.body == null or not alive(c) or b.at().distance_to(c.body.at()) > NEAR + 1.0 or b.health <= 0.0:
		return
	var i := int(x[1])
	var key := Wallet.key_of(peer)
	var mine := _of(key)
	c.quiet = 0.0
	if c.run.is_empty():
		var list: Array = _state.get("offers", [])
		if i < 0:
			say(c, "busy" if not mine.is_empty() else ("hello" if not list.is_empty() else "none"))
		elif not mine.is_empty():
			if i == 0:
				_drop(mine, "over")
		elif i < list.size():
			var down := stake(int(list[i][2]))
			if down > 0 and not Wallet.pay(peer, down, &"stake"):
				say(c, "broke")
				_note(peer, "broke", down)
				return
			_take(peer, list[i])
			_of(key)["stake"] = down
			say(c, "take")
		elif i == list.size():
			(_state.get_or_add("role", {}) as Dictionary)[key] = not bool((_state.get_or_add("role", {}) as Dictionary).get(key, false))
	elif i < 0:
		say(c, "buyer")
	elif c.run == mine and int(mine.done) > 0:
		_settle(c, peer)


func _of(key: String) -> Dictionary:
	for r: Dictionary in runs:
		if (r.hands as Dictionary).has(key):
			return r
	return {}


func _take(peer: int, o: Array) -> void:
	var key := Wallet.key_of(peer)
	var id := int(_state.get("next", 1))
	_state["next"] = id + 1
	var r := {"id": id, "goods": o[0], "n": int(o[1]), "pay": int(o[2]), "drop": int(o[3]), "taker": key, "hands": {key: 0}, "done": 0, "due": 0.0, "van": 0, "role": bool((_state.get_or_add("role", {}) as Dictionary).get(key, false))}
	runs.append(r)
	var left := int(o[1])
	var stock: Array = loads.all.values().filter(func(l: Loads.Load) -> bool: return l.goods == o[0] and bool(l.rec.stock))
	stock.sort_custom(func(a: Loads.Load, b: Loads.Load) -> bool: return loads.place(a).y > loads.place(b).y)      # the top ones first
	for l: Loads.Load in stock:
		if left > 0:
			left -= 1
			l.rec.stock = false
			l.rec.run = id
			l.rec.made = Clock.game_s
	_offer()
	_send_van(r)


# --------------------------------------------------------------------------------------------------------- cases on the move
func _taken(l: Loads.Load, peer: int) -> void:
	if not Loads.rows.has(l.goods):
		return                         # a bag
	var key := Wallet.key_of(peer)
	l.rec.by = key
	if bool(l.rec.stock):              # one of theirs still stands there: any of the same will do
		var mine := _of(key)
		for o: Loads.Load in loads.all.values():
			if not mine.is_empty() and o.goods == l.goods and int(o.rec.run) == int(mine.id) and int(o.rec.car) == 0 and String(o.rec.by) == "":
				o.rec.stock = true
				o.rec.run = 0
				l.rec.stock = false
				l.rec.run = mine.id
				l.rec.made = Clock.game_s
				return
	if bool(l.rec.stock):              # nobody gave them that
		l.rec.stock = false
		l.rec.made = Clock.game_s
		say(skipper(), "theft", 0.0)
		_offer()
		return
	for r: Dictionary in runs:
		if int(r.id) == int(l.rec.run) and _of(key).is_empty():
			r.hands[key] = 0           # one of the crew from now on


## In the buyer's van it counts.
func _stowed(l: Loads.Load, car: int, peer: int) -> void:
	if not Loads.rows.has(l.goods):
		return
	for r: Dictionary in runs:
		if int(r.van) != car:
			continue
		var c: Contact = contacts.get(id_of(int(r.id)))
		if not alive(c):
			return
		var key := Wallet.key_of(peer)
		if not (r.hands as Dictionary).has(key) and _of(key).is_empty():
			r.hands[key] = 0
		if r.hands.has(key):
			r.hands[key] = int(r.hands[key]) + 1
		var q := Loads.quality(l)
		var ours := int(l.rec.run) == int(r.id)
		r.due = float(r.due) + (float(r.pay) / int(r.n) if ours else float(Loads.rows[l.goods].pay) * float(table.stray)) * q
		if ours:
			r.done = int(r.done) + 1
		say(c, "off" if Loads.fresh(l) < 0.7 else ("rough" if q < 0.75 else "one"), 0.8)
		if int(r.done) >= int(r.n):
			_settle(c, peer)
		return


func _lost(l: Loads.Load, _why: String) -> void:
	for r: Dictionary in runs.duplicate():
		if int(r.id) == int(l.rec.run) and int(r.done) == 0 and not loads.all.values().any(func(o: Loads.Load) -> bool: return int(o.rec.run) == int(r.id)):
			_drop(r, "over")           # nothing left to bring


func _settle(c: Contact, peer: int) -> void:
	var r := c.run
	if police != null and int(police.heat_of(peer)) > 0:
		say(c, "heat", 0.0)
		return
	var sum := roundi(float(r.due))
	var here: Array = []               # who gets something
	for p: int in players.bodies:
		if (r.hands as Dictionary).has(Wallet.key_of(p)):
			here.append(p)
	var parts := share(sum, here, r)
	if int(r.get("stake", 0)) > 0:         # to whoever put it down
		var by := here.filter(func(p: int) -> bool: return Wallet.key_of(p) == String(r.taker))
		if by.is_empty():
			Bank.book(String(r.taker), int(r.stake), "Your stake back")
		else:
			parts[by[0]] = int(parts[by[0]]) + int(r.stake)
	for p: int in parts:
		var part: int = parts[p]
		Wallet.change(p, part, &"smuggling")
		_note(p, "paid", part)
	settled.emit(here)
	say(c, "paid" if int(r.done) >= int(r.n) else "short", 0.0)
	runs.erase(r)
	c.leaves = true


## The crew's rule: even, or more for whoever took the job.
static func share(sum: int, who: Array, r: Dictionary) -> Dictionary:
	var out := {}
	var lead := 0
	for p: int in who:
		if bool(r.role) and who.size() > 1 and Wallet.key_of(p) == String(r.taker):
			lead = roundi(sum * float(table.lead))
			out[p] = lead
	for i in who.size():
		out[who[i]] = int(out.get(who[i], 0)) + (sum - lead) / who.size() + int(i < (sum - lead) % who.size())
	return out


func _note(peer: int, what: String, sum: int) -> void:
	Net.calls.send(&"job_note", [what, sum], peer)


## Given up, or nothing left of it.
func _drop(r: Dictionary, why: String) -> void:
	runs.erase(r)
	for p: int in players.bodies:
		if (r.hands as Dictionary).has(Wallet.key_of(p)):
			_note(p, why, int(r.get("stake", 0)) if Wallet.key_of(p) == String(r.taker) else 0)
	var c: Contact = contacts.get(id_of(int(r.id)))
	if c != null:
		c.leaves = true


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(_dt: float) -> void:
	var t0 := Cost.begin()
	for c: Contact in contacts.values():
		c.quiet -= Clock.DT
		if c.body != null and Clock.tick_count % 2 == 0:
			_tell(c)
	if Clock.tick_count % 15 == 3:
		for c: Contact in contacts.values():
			_mind(c)
		for r: Dictionary in runs.duplicate():
			_check(r)
		_riders()
		for peer: int in players.bodies:
			_inform(peer)
	if Clock.tick_count % 300 == 11:
		_restock()
	Cost.end(&"smuggling", t0)


func _mind(c: Contact) -> void:
	var d := _off(c.body.at() if c.body != null else c.at)
	if c.body == null:
		if d < AROUND and alive(c) and not c.leaves:
			_come(c)
		elif c.leaves:
			_gone(c)
		return
	if not alive(c):
		if c.run.is_empty():
			_state["skipper"] = maxf(float(_state.get("skipper", 0.0)), Clock.game_s + float(table.pickup.restock) * 3600.0) if not c.leaves else float(_state["skipper"])
			_state["offers"] = []
			c.leaves = true
		elif runs.has(c.run):
			_drop(c.run, "dead")
		if d > AROUND:
			_away(c)
			if not c.run.is_empty():
				_gone(c)
		return
	if c.leaves:
		var r: Cars.Row = cars.rows.get(int(c.run.get("van", 0)))
		if r == null:
			if d > AROUND * 0.6:
				_gone(c)
			return
		if (r.xf() * (Models.seats(r.model)[0].out as Vector3)).distance_to(c.body.at()) < 1.3 and cars.vacant(r.id, 0) and r.vel.length() < 0.5:
			_away(c)
			contacts.erase(c.id)
			for l in loads.aboard(r.id):
				loads.destroy(l, "sold")
			r.npc = true
			r.keep = false
			town.set_off(r)
		elif d > AROUND:
			_gone(c)
		return
	if d > AROUND + 25.0:
		_away(c)
	elif d < 5.0 and c.quiet < -25.0:
		say(c, "buyer" if not c.run.is_empty() else ("hello" if not (_state.get("offers", []) as Array).is_empty() else "none"))


## A buyer nobody sees any more, and the van with them.
func _gone(c: Contact) -> void:
	var van := int(c.run.get("van", 0))
	var r: Cars.Row = cars.rows.get(van)
	if r != null:
		if _off(r.at) < HIDDEN:
			return
		if r.riders.is_empty():
			for l in loads.aboard(van):
				loads.destroy(l, "sold")
			cars.remove(van)
	_away(c)
	contacts.erase(c.id)


func _check(r: Dictionary) -> void:
	if int(r.van) == 0:
		_send_van(r)
		return
	var row: Cars.Row = cars.rows.get(int(r.van))
	var c: Contact = contacts.get(id_of(int(r.id)))
	if row == null or c != null and row.at.distance_to(c.at) > 25.0:
		if c != null:
			c.leaves = true
			c.run = c.run.duplicate()
			if row != null:
				row.keep = false
			c.run.van = 0
		_drop(r, "van")


## Whoever sits in a car with cases of a job in it is part of it.
func _riders() -> void:
	for r: Dictionary in runs:
		for l: Loads.Load in loads.all.values():
			if int(l.rec.run) != int(r.id) or int(l.rec.car) == 0 or int(l.rec.car) == int(r.van):
				continue
			var row: Cars.Row = cars.rows.get(int(l.rec.car))
			if row != null:
				for p: int in row.riders.values():
					var key := Wallet.key_of(p)
					if _of(key).is_empty():
						r.hands[key] = 0


func _inform(peer: int) -> void:
	if not Net.is_ready(peer) and peer != Net.my_peer():
		return
	var key := Wallet.key_of(peer)
	var r := _of(key)
	var out := {}
	if not r.is_empty():
		var aboard := 0
		var left := 0
		var worst := 1.0
		for l: Loads.Load in loads.all.values():
			if int(l.rec.run) == int(r.id) and int(l.rec.car) != int(r.van):
				left += 1
				aboard += int(int(l.rec.car) != 0)
				worst = minf(worst, Loads.quality(l))
		var p: Dictionary = table.pickup
		var c: Contact = contacts.get(id_of(int(r.id)))
		var at := c.at if c != null else Vector3(float(table.drops[int(r.drop)].x), 20.0, float(table.drops[int(r.drop)].z))
		out = {"goods": r.goods, "n": r.n, "pay": r.pay, "drop": r.drop, "x": at.x, "y": at.y, "z": at.z, "done": r.done, "due": roundi(float(r.due)), "aboard": aboard, "left": left, "state": snappedf(worst, 0.05),
			"px": p.x, "py": p.y, "pz": p.z}
	var vans: Array = []
	for o: Dictionary in runs:
		if int(o.van) != 0:
			vans.append(int(o.van))
	var now := [out, _state.get("offers", []), bool((_state.get_or_add("role", {}) as Dictionary).get(key, false)), vans]
	if _sent.get(peer) != now:
		_sent[peer] = now.duplicate(true)
		Net.calls.send(&"job", now, peer)
