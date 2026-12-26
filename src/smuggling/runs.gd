extends Node
## Smuggling jobs: suppliers who have cases, the skipper on the pier first, a buyer somewhere with a van to put them in, and the
## money. Data: data/smuggling.json. The host decides everything; a player is sent the offers, and the job they are part of.
##
## Suppliers and buyers are bodies like any other (players.strays) while a player is around: they can be shot, and then there is
## no work for a while, or nobody who pays.
##
## Every run makes a supplier trust whoever did it (`trust`, levels in the data). From the first level on they sell cases one can
## take wherever the price is good (src/smuggling/market.gd), and send one on to the next supplier. Two more kinds of run have no
## supplier behind them, `own` in the row: a sale (goods "", as many of anything as one has) and an order, what a buyer asked for
## after the last run, which pays more for each in a row.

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
const Market := preload("res://src/smuggling/market.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/smuggling.json"
const FIRST := 0x2000000           # person numbers from here to twice that; the first is the skipper
const AROUND := 120.0              # m from a player within which they have a body
const HIDDEN := 85.0               # m from everyone where a van may come and go
const NEAR := 2.8                  # m to talk
const FIRST_ONE := "skipper"       # the supplier everybody knows
const DT := 1.0 / 60.0

signal told()                      # any machine: `job` or `offers` changed
signal settled(peers: Array)       # host: the buyer paid them
signal noted(what: String, sum: int)      # any machine: done, short, over
signal met(peer: int, sid: String)        # host: somebody sent them on to that supplier

class Contact:
	var id := 0
	var at := Vector3.ZERO
	var yaw := 0.0
	var body: Body = null
	var run: Dictionary = {}       # {}: a supplier
	var sid := ""                  # which one
	var said: Array = []
	var leaves := false            # to their van
	var quiet := 0.0               # s until they say the next thing

static var table: Dictionary = {}

var players: Players
var cars: Cars
var town: Town
var loads: Loads
var police: Node = null            # src/police/police.gd, or null
var market := Market.new()
var suppliers: Dictionary = {}     # id -> its row, those on this map
var job: Dictionary = {}           # our own: {goods, n, pay, drop, x, y, z, done, due, aboard, state, own, till}
var offers: Array = []             # the skipper's: [[goods, n, $ in all, drop], ...]
var work: Dictionary = {}          # the other suppliers' we know: id -> the same
var trust: Dictionary = {}         # our own: supplier we know -> runs they count
var shelf: Dictionary = {}         # what they would sell us: id -> [[goods, cases, $], ...]
var order: Dictionary = {}         # our own, until we take it: {goods, n, pay, drop, till, streak}
var page := ""                     # "buy" while we look at that

var by_role := false               # how our crew splits
var runs: Array = []               # host: {id, goods, n, pay, drop, taker, hands, done, due, van, spot, role}
var contacts: Dictionary = {}      # host: person id -> Contact
var dice: RandomNumberGenerator
var _state: Dictionary = {}
var _sent: Dictionary = {}         # peer -> what they were told last
var _told_market: Array = []       # and about prices, all of them
var _told_at := 0.0
var _spots: Array = []


static func is_one(id: int) -> bool:
	var n := Ids.number_of(id)
	return Ids.kind_of(id) == Ids.Kind.PERSON and n >= FIRST and n < FIRST * 2


static func id_of(run: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (FIRST + run % FIRST)


static func prepare() -> void:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		Market.prepare()


func setup(p_town: Town, p_loads: Loads, parking: Array) -> void:
	prepare()
	town = p_town
	cars = town.cars
	players = town.players
	loads = p_loads
	_spots = parking
	suppliers = {FIRST_ONE: table.pickup}
	for sid: String in table.suppliers:
		if here(table.suppliers[sid]):
			suppliers[sid] = table.suppliers[sid]
	for sid: String in suppliers:
		for g: String in suppliers[sid].goods:
			market.from[g] = Vector2(float(suppliers[sid].x), float(suppliers[sid].z))
	for r: String in Market.table.regions:
		var at: Array = (table.drops as Array).filter(func(d: Dictionary) -> bool: return d.in == r and here(d))
		if not at.is_empty():
			var sum := Vector2.ZERO
			for d: Dictionary in at:
				sum += Vector2(float(d.x), float(d.z))
			market.where[r] = sum / at.size()


## Is that row for this map?
static func here(row: Dictionary) -> bool:
	return String(row.get("map", Game.map)) == Game.map


## Whose goods those are, "" on this map: nobody's.
func source(g: String) -> String:
	for sid: String in suppliers:
		if (suppliers[sid].goods as Array).has(g):
			return sid
	return ""


## Any machine: something of theirs costs a good deal less than usual.
func cheap(sid: String) -> bool:
	return (suppliers[sid].goods as Array).any(func(g: String) -> bool: return float(market.costs.get(g, 1.0)) < 0.85)


static func number_of(sid: String) -> int:
	return 0 if sid == FIRST_ONE else FIRST - 1 - (table.suppliers as Dictionary).keys().find(sid)


static func level(points: float) -> int:
	var n := 0
	for i in (table.levels as Array).size():
		if points + 0.001 >= float(table.levels[i]):
			n = i
	return n


func _ready() -> void:
	process_physics_priority = -10
	Net.calls.on(&"job", func(_from: int, x: Array) -> void:
		job = x[0]
		offers = x[1]
		by_role = bool(x[2])
		loads.closed.clear()
		for car: int in x[3]:
			loads.closed[car] = true
		work = x[4]
		trust = x[5]
		shelf = x[6]
		order = x[7]
		told.emit())
	Net.calls.on(&"market", func(_from: int, x: Array) -> void:
		if not Net.is_host():          # it is the host's own table there
			market.unpack(x)
		told.emit())
	Net.calls.on(&"job_note", func(_from: int, x: Array) -> void: noted.emit(String(x[0]), int(x[1])))
	Net.calls.on(&"job_do", _asked, true)
	if not Net.is_host() or Game.state == null:
		return
	dice = Game.state.rng.stream("smuggling")
	_state = Game.state.smuggling
	runs = _state.get_or_add("runs", [])
	market.open(_state.get_or_add("market", {}), dice)
	for sid: String in suppliers:
		if Clock.game_s >= _back(sid):
			_stand(sid)
	for r: Dictionary in runs:
		_man(r)
	loads.stowed.connect(_stowed)
	loads.taken.connect(_taken)
	loads.lost.connect(_lost)
	Clock.tick.connect(_tick)
	Net.player_ready.connect(_welcome)
	_restock(true)


func _exit_tree() -> void:
	Net.calls.off(&"job")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	Net.calls.off(&"market")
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


func _stand(sid: String) -> Contact:
	var p: Dictionary = suppliers[sid]
	var c := _contact(number_of(sid), Vector3(p.x, p.y, p.z), float(p.yaw), {})
	c.sid = sid
	return c


## Host: from when on there is somebody at that supplier's again, game s.
func _back(sid: String) -> float:
	return float(_state.get("skipper", 0.0)) if sid == FIRST_ONE else float((_state.get_or_add("gone", {}) as Dictionary).get(sid, 0.0))


func _leave_until(sid: String, until: float) -> void:
	if sid == FIRST_ONE:
		_state["skipper"] = until
	else:
		(_state.get_or_add("gone", {}) as Dictionary)[sid] = until


## Host: what that supplier has to move.
func _work(sid: String) -> Array:
	return _state.get("offers", []) if sid == FIRST_ONE else (_state.get_or_add("work", {}) as Dictionary).get(sid, [])


func _set_work(sid: String, list: Array) -> void:
	if sid == FIRST_ONE:
		_state["offers"] = list
	else:
		(_state.get_or_add("work", {}) as Dictionary)[sid] = list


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
	Game.people.set_motion(c.id, at.x, at.y, at.z, c.body.speed(), x, 10.0)


func say(c: Contact, what: String, wait: float = 2.5) -> void:
	if c == null or c.body == null or c.quiet > 0.0 and wait > 0.0:
		return
	c.quiet = wait
	var own: Dictionary = (suppliers[c.sid] as Dictionary).get("lines", {}) if c.sid != "" else {}
	var list: Array = own.get(what, table.lines[what])
	var text := String(list[randi() % list.size()])
	Net.calls.send(&"line", [c.id, text, 1.6 + text.length() * 0.055])


func alive(c: Contact) -> bool:
	return c != null and (c.body == null or c.body.stun < Body.OUT)


func skipper() -> Contact:
	return supplier(FIRST_ONE)


func supplier(sid: String) -> Contact:
	return contacts.get(id_of(number_of(sid)))


## Any machine: which supplier that person is, "" for a buyer.
func sid_of(id: int) -> String:
	for sid: String in suppliers:
		if id_of(number_of(sid)) == id:
			return sid
	return ""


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
	for sid: String in suppliers:
		_refill(sid, first)


func _refill(sid: String, first: bool) -> void:
	var p: Dictionary = suppliers[sid]
	var at := Vector3(p.x, p.y, p.z)
	if not first and _off(at) < AROUND:
		return
	if Clock.game_s < _back(sid):
		return
	var c := supplier(sid)
	if not alive(c) or c == null:
		if c != null:
			_away(c)
		_stand(sid)
	var stacks: Array = p.stock
	var busy := {} if first else _leftovers(p)
	var k := 0
	for g: String in p.goods:
		var have := _stock(g).size()
		var want := int(Loads.rows[g].stock)
		if have > 0 and have < want and not busy.has(g):
			for l: Loads.Load in _stock(g):
				loads.destroy(l, "tidied")
			have = 0
		var high := float(loads.props.rows[Loads.rows[g].case].box[0][1]) + 0.01
		for n in want:
			var s: Array = stacks[(k + n / 2) % stacks.size()]
			if have == 0 and not busy.has(g):
				var l := loads.make(g, Vector3(float(s[0]), float(p.y) + 0.01 + (n % 2) * high, float(s[1])), PI * 0.5 + dice.randf_range(-0.08, 0.08))
				if l != null:
					l.rec.stock = true
		k += ceili(want / 2.0)
	_offer(sid)


## Cases that still stand there and are the supplier's.
func _stock(g: String) -> Array:
	return loads.all.values().filter(func(l: Loads.Load) -> bool: return l.goods == g and bool(l.rec.stock))


## What somebody left standing where the new ones go: of a job that is still on it stays, and nothing new comes. The rest goes.
func _leftovers(p: Dictionary) -> Dictionary:
	var busy := {}
	for l: Loads.Load in loads.all.values():
		if not (p.goods as Array).has(l.goods) or bool(l.rec.stock) or int(l.rec.car) != 0 or Loads.hidden(l) or loads._hands.values().has(l.n):
			continue
		if not (p.stock as Array).any(func(s: Array) -> bool: return Vector2(float(s[0]), float(s[1])).distance_to(Vector2(loads.place(l).x, loads.place(l).z)) < 1.2):
			continue
		if runs.any(func(r: Dictionary) -> bool: return int(r.id) == int(l.rec.run)):
			busy[l.goods] = true
		else:
			loads.destroy(l, "tidied")
	return busy


## What there is to do for them, new every time.
func _offer(sid: String = FIRST_ONE) -> void:
	var list: Array = []
	var free := range((table.drops as Array).size()).filter(func(i: int) -> bool: return here(table.drops[i]))
	for r: Dictionary in runs:
		free.erase(int(r.drop))
	for g: String in suppliers[sid].goods:
		var have := _stock(g).size()
		var row: Dictionary = Loads.rows[g]
		if have < int(row.job[0]) or free.is_empty():
			continue
		var n := mini(dice.randi_range(int(row.job[0]), int(row.job[1])), have)
		var drop: int = free[dice.randi() % free.size()]
		list.append([g, n, roundi(market.price(String(table.drops[drop].in), g) * n / 5.0) * 5, drop])
	_set_work(sid, list)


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
	return _choices(id).map(func(x: Array) -> String: return x[0])


## The same with what each of them means to the host.
func _choices(id: int) -> Array:
	var out: Array = []
	var sid := sid_of(id)
	if sid == "":
		if not job.is_empty() and int(job.done) > 0:
			out.append(["THAT'S ALL I'VE GOT ($%d)" % int(job.due), 0])
		return out
	if sid != FIRST_ONE and not trust.has(sid):
		return out                     # nobody sent us
	if page == "buy":
		for x: Array in shelf.get(sid, []):
			out.append(["%d %s FOR $%d" % [int(x[1]), String(Loads.rows[x[0]].name), int(x[2])], ["buy", x[0]]])
		out.append(["BACK", "root"])
		return out
	var up := level(float(trust.get(sid, 0.0)))
	if not job.is_empty():
		out.append(["GIVE UP THE JOB", 0])
	else:
		var list: Array = offers if sid == FIRST_ONE else work.get(sid, [])
		for i in list.size():
			var o: Array = list[i]
			var pay := worth(int(o[2]), up)
			var down := stake(pay) if up < int(table.free) else 0
			out.append(["%d %s TO %s, $%d%s" % [int(o[1]), String(Loads.rows[o[0]].name), String(table.drops[int(o[3])].name), pay, ", $%d DOWN" % down if down > 0 else ""], i])
		if Net.players.size() > 1 and not list.is_empty():
			out.append(["CREW SPLIT: %s" % ("WHOEVER TAKES IT GETS MORE" if by_role else "EVEN"), list.size()])
	if not (shelf.get(sid, []) as Array).is_empty():
		out.append(["BUY SOME FOR MYSELF", "buy"])
	return out


## What a job pays somebody they trust that much.
static func worth(pay: int, up: int) -> int:
	return roundi(pay * (1.0 + float(table.bonus) * up) / 5.0) * 5 if up > 0 else pay


## What the skipper wants to see first for a job that pays that much. It comes back with the pay.
static func stake(pay: int) -> int:
	var row: Dictionary = Cash.table().stake
	return roundi(pay * float(row.share) / float(row.round)) * int(row.round) if pay >= int(row.from) else 0


## i: which of the options, below 0 = hello. True: there is more to say.
func ask(id: int, i: int) -> bool:
	var list := _choices(id)
	var what: Variant = list[i][1] if i >= 0 and i < list.size() else i
	if i < 0:
		page = ""
	if what is String:
		page = what if what == "buy" else ""
		return true
	Net.calls.send(&"job_do", [id, what])
	return what is Array


func _asked(peer: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 2 or not x[0] is int or not players.bodies.has(peer):
		return
	var buys: bool = x[1] is Array and (x[1] as Array).size() == 2 and x[1][0] is String and x[1][0] == "buy" and x[1][1] is String
	if not x[1] is int and not buys:
		return
	var c: Contact = contacts.get(x[0])
	var b: Body = players.bodies[peer]
	if c == null or c.body == null or not alive(c) or b.at().distance_to(c.body.at()) > NEAR + 1.0 or b.health <= 0.0:
		return
	var i := int(x[1]) if not buys else -1
	var key := Wallet.key_of(peer)
	var mine := _of(key)
	c.quiet = 0.0
	if c.run.is_empty() and not knows(key, c.sid):
		say(c, "who")
	elif buys:
		if c.run.is_empty():
			_buy(peer, c, x[1][1])
	elif c.run.is_empty():
		var list := _work(c.sid)
		var up := level_of(key, c.sid)
		if i < 0:
			say(c, "busy" if not mine.is_empty() else ("hello" if not list.is_empty() else "none"))
		elif not mine.is_empty():
			if i == 0:
				_drop(mine, "over")
		elif i < list.size():
			var o: Array = (list[i] as Array).duplicate()
			o[2] = worth(int(o[2]), up)
			var down := stake(int(o[2])) if up < int(table.free) else 0
			if down > 0 and not Wallet.pay(peer, down, &"stake"):
				say(c, "broke")
				_note(peer, "broke", down)
				return
			_take(peer, o)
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
	r.from = source(o[0])
	var left := int(o[1])
	var stock := _stock(o[0])
	stock.sort_custom(func(a: Loads.Load, b: Loads.Load) -> bool: return loads.place(a).y > loads.place(b).y)      # the top ones first
	for l: Loads.Load in stock:
		if left > 0:
			left -= 1
			l.rec.stock = false
			l.rec.run = id
			l.rec.made = Clock.game_s
	_offer(r.from)
	_send_van(r)


# ----------------------------------------------------------------------------------------------------- trust, and runs of one's own
## Host: how many runs that supplier counts for them.
func _trust(key: String) -> Dictionary:
	return (_state.get_or_add("trust", {}) as Dictionary).get_or_add(key, {})


func level_of(key: String, sid: String) -> int:
	return level(float(_trust(key).get(sid, 0.0)))


## Has anybody sent them there?
func knows(key: String, sid: String) -> bool:
	return sid == FIRST_ONE or suppliers.has(sid) and level_of(key, String(suppliers[sid].after)) > 0


func _credit(peer: int, sid: String, by: float) -> void:
	var key := Wallet.key_of(peer)
	if not suppliers.has(sid) or not knows(key, sid):
		return
	var was := level_of(key, sid)
	_trust(key)[sid] = float(_trust(key).get(sid, 0.0)) + by
	if level_of(key, sid) == was:
		return
	_note(peer, "trust", 0)
	if was == 0:
		for next: String in suppliers:
			if String(suppliers[next].get("after", "")) == sid:
				met.emit(peer, next)


## Host: cases they would sell that player, [[goods, cases, $], ...].
func _shelf(key: String, sid: String) -> Array:
	var out: Array = []
	var up := level_of(key, sid)
	if up > 0 and alive(supplier(sid)):
		for g: String in suppliers[sid].goods:
			var n := int(Loads.rows[g].job[0])
			if _stock(g).size() >= n:
				out.append([g, n, market.cost(g, up) * n])
	return out


func _buy(peer: int, c: Contact, g: String) -> void:
	var key := Wallet.key_of(peer)
	var lot := _shelf(key, c.sid).filter(func(x: Array) -> bool: return x[0] == g)
	if lot.is_empty():
		say(c, "empty")
		return
	if not Wallet.pay(peer, int(lot[0][2]), &"goods"):
		say(c, "poor")
		return
	var stock := _stock(g)
	stock.sort_custom(func(a: Loads.Load, b: Loads.Load) -> bool: return loads.place(a).y > loads.place(b).y)
	for l: Loads.Load in stock.slice(0, int(lot[0][1])):
		l.rec.stock = false
		l.rec.by = key
		l.rec.made = Clock.game_s
	say(c, "buy")
	_credit(peer, c.sid, 0.25)
	_offer(c.sid)


## Host: a buyer in that neighborhood who takes whatever they have. False: not now.
func meet(peer: int, region: String) -> bool:
	if not market.where.has(region) or not _of(Wallet.key_of(peer)).is_empty() or not players.bodies.has(peer):
		return false
	var at := (players.bodies[peer] as Body).at()
	var best := -1
	var far := -1.0
	for i in (table.drops as Array).size():
		var d: Dictionary = table.drops[i]
		if d.in != region or not here(d) or runs.any(func(r: Dictionary) -> bool: return int(r.drop) == i):
			continue
		# Not where they stand: nobody drives up while somebody watches.
		var off := minf(Vector2(float(d.x) - at.x, float(d.z) - at.z).length(), 250.0) + dice.randf() * 20.0
		if off > far:
			far = off
			best = i
	if best < 0:
		return false
	_own(peer, {"goods": "", "n": 0, "pay": 0, "drop": best})
	return true


func _own(peer: int, o: Dictionary) -> void:
	var key := Wallet.key_of(peer)
	var id := int(_state.get("next", 1))
	_state["next"] = id + 1
	var r := {"id": id, "taker": key, "hands": {key: 0}, "done": 0, "due": 0.0, "van": 0, "role": false, "own": true}
	r.merge(o)
	runs.append(r)
	_send_van(r)


## Host: they give up whatever they are on. From the phone.
func give_up(peer: int) -> void:
	var r := _of(Wallet.key_of(peer))
	if not r.is_empty() and int(r.done) == 0:
		if float(r.get("till", 0.0)) > 0.0:
			_orders(Wallet.key_of(peer)).streak = 0
		_drop(r, "over")


## Host: {streak, next: game s from which somebody asks again, open: {goods, n, pay, drop, till, streak} or {}}.
func _orders(key: String) -> Dictionary:
	return (_state.get_or_add("orders", {}) as Dictionary).get_or_add(key, {"streak": 0, "next": 0.0, "open": {}})


## Host: a buyer who wants something they can get. last: where the last one stood.
func _want(peer: int, last: int = -1) -> void:
	var key := Wallet.key_of(peer)
	var o := _orders(key)
	var row: Dictionary = Market.table.orders
	var goods: Array = []
	for sid: String in suppliers:
		if knows(key, sid) and level_of(key, sid) > 0:
			goods.append_array(suppliers[sid].goods)
	var drops := range((table.drops as Array).size()).filter(func(i: int) -> bool: return here(table.drops[i]) and (last < 0 or table.drops[i].in != table.drops[last].in))
	for r: Dictionary in runs:
		drops.erase(int(r.drop))
	if goods.is_empty() or drops.is_empty():
		return
	var g: String = goods[dice.randi() % goods.size()]
	var drop: int = drops[dice.randi() % drops.size()]
	var streak := mini(int(o.streak), int(row.most))
	var n := dice.randi_range(int(Loads.rows[g].job[0]), int(Loads.rows[g].job[1]))
	o.open = {"goods": g, "n": n, "drop": drop, "till": Clock.game_s + float(row.hours) * 3600.0, "streak": streak,
		"pay": roundi(market.price(String(table.drops[drop].in), g) * n * (float(row.by) + float(row.streak) * streak) / 5.0) * 5}


## Host: they said yes to it.
func take_order(peer: int) -> bool:
	var key := Wallet.key_of(peer)
	var o: Dictionary = _orders(key).open
	if o.is_empty() or not _of(key).is_empty() or Clock.game_s > float(o.till):
		return false
	if runs.any(func(r: Dictionary) -> bool: return int(r.drop) == int(o.drop)):
		return false                   # somebody else's van stands there just now
	_orders(key).open = {}
	_own(peer, {"goods": o.goods, "n": int(o.n), "pay": int(o.pay), "drop": int(o.drop), "till": float(o.till)})
	return true


## Host: one that ran out makes room, and after a while somebody else asks.
func _ask_around() -> void:
	for peer: int in players.bodies:
		var key := Wallet.key_of(peer)
		var o := _orders(key)
		if not (o.open as Dictionary).is_empty() and Clock.game_s > float(o.open.till):
			o.open = {}
			o.next = Clock.game_s + float(Market.table.orders.again) * 3600.0
		if (o.open as Dictionary).is_empty() and _of(key).is_empty() and Clock.game_s > float(o.next) and level_of(key, FIRST_ONE) > 0:
			_want(peer)


## The cases somebody on a run of their own has with them that count for it.
func _with(r: Dictionary) -> Array:
	return loads.all.values().filter(func(l: Loads.Load) -> bool: return Loads.rows.has(l.goods) and (r.goods == "" or l.goods == r.goods) and not bool(l.rec.stock) \
		and (r.hands as Dictionary).has(String(l.rec.by)) and int(l.rec.car) != int(r.van) and (int(l.rec.car) != 0 or loads._hands.values().has(l.n)))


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
		var sid := source(l.goods)
		if sid != "":
			say(supplier(sid), "theft", 0.0)
			_offer(sid)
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
		var region := String(table.drops[int(r.drop)].in)
		var sale: bool = r.goods == ""
		var ours: bool = int(l.rec.run) == int(r.id) or r.get("own", false) and l.goods == r.goods and int(r.done) < int(r.n) or sale
		var full := float(market.price(region, l.goods)) * (1.0 if sale else float(table.stray))
		if ours and not sale:
			full = float(r.pay) / int(r.n)
			if float(r.get("till", 0.0)) != 0.0 and Clock.game_s > float(r.till):      # below 0: it was too late for the one before
				full *= float(Market.table.orders.late)
				_orders(String(r.taker)).streak = 0
				r.till = -1.0
		r.due = float(r.due) + full * q
		market.sold(region, l.goods)
		if ours:
			r.done = int(r.done) + 1
		say(c, "off" if Loads.fresh(l) < 0.7 else ("rough" if q < 0.75 else "one"), 0.8)
		if int(r.done) >= int(r.n) and not sale:
			_settle(c, peer)
		return


func _lost(l: Loads.Load, why: String) -> void:
	if why == "seized":
		market.seized(l.goods)
	for r: Dictionary in runs.duplicate():
		if int(r.id) == int(l.rec.run) and int(r.done) == 0 and not loads.all.values().any(func(o: Loads.Load) -> bool: return int(o.rec.run) == int(r.id)):
			_drop(r, "over")           # nothing left to bring


func _settle(c: Contact, peer: int) -> void:
	var r := c.run
	if police != null and int(police.heat_of(peer)) > 0:
		say(c, "heat", 0.0)
		return
	var sum := roundi(float(r.due))
	var got: Array = []                # who gets something
	for p: int in players.bodies:
		if (r.hands as Dictionary).has(Wallet.key_of(p)):
			got.append(p)
	var parts := share(sum, got, r)
	if int(r.get("stake", 0)) > 0:         # to whoever put it down
		var by := got.filter(func(p: int) -> bool: return Wallet.key_of(p) == String(r.taker))
		if by.is_empty():
			Bank.book(String(r.taker), int(r.stake), "Your stake back")
		else:
			parts[by[0]] = int(parts[by[0]]) + int(r.stake)
	for p: int in parts:
		var part: int = parts[p]
		Wallet.change(p, part, &"smuggling")
		_note(p, "paid", part)
	var all: bool = int(r.done) >= int(r.n)
	say(c, "paid" if all else "short", 0.0)
	runs.erase(r)
	if float(r.get("till", 0.0)) > 0.0:
		var o := _orders(String(r.taker))
		o.streak = int(o.streak) + 1 if all else 0
	for p: int in got:
		if r.goods != "":
			_credit(p, source(r.goods), (1.0 if all else 0.5) * (0.5 if r.get("own", false) else 1.0))
		var o := _orders(Wallet.key_of(p))
		if (o.open as Dictionary).is_empty() and level_of(Wallet.key_of(p), FIRST_ONE) > 0:
			_want(p, int(r.drop))
	settled.emit(got)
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
	if Clock.tick_count % 60 == 27:
		market.step()
		_ask_around()
		_tell_market()
	Cost.end(&"smuggling", t0)


## Prices go out when they changed, not more often than need be; what is going on goes out at once.
func _tell_market() -> void:
	var x := market.pack()
	var soon: bool = _told_market.is_empty() or _told_market[1] != x[1]
	if x == _told_market or not soon and Clock.play_s - _told_at < float(Market.table.told):
		return
	_told_market = x.duplicate(true)
	_told_at = Clock.play_s
	for peer: int in players.bodies:
		if peer == Net.my_peer() or Net.is_ready(peer):
			Net.calls.send(&"market", x, peer)


func _welcome(peer: int) -> void:
	Net.calls.send(&"market", market.pack(), peer)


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
			if not c.leaves:
				_leave_until(c.sid, maxf(_back(c.sid), Clock.game_s + float(suppliers[c.sid].restock) * 3600.0))
			_set_work(c.sid, [])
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
		say(c, "buyer" if not c.run.is_empty() else ("hello" if not _work(c.sid).is_empty() else "none"))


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
		var pay := int(r.pay)
		var n := int(r.n)
		var from := source(r.goods)
		if r.get("own", false):
			var list := _with(r)
			aboard = list.size()
			for l: Loads.Load in list:
				worst = minf(worst, Loads.quality(l))
				if r.goods == "":
					pay += roundi(market.price(String(table.drops[int(r.drop)].in), l.goods) * Loads.quality(l))
			if r.goods == "":
				n = int(r.done) + aboard
			else:
				aboard = mini(aboard, n - int(r.done))
			left = n - int(r.done)
		else:
			for l: Loads.Load in loads.all.values():
				if int(l.rec.run) == int(r.id) and int(l.rec.car) != int(r.van):
					left += 1
					aboard += int(int(l.rec.car) != 0)
					worst = minf(worst, Loads.quality(l))
		var p: Dictionary = suppliers.get(from, table.pickup)
		var c: Contact = contacts.get(id_of(int(r.id)))
		var at := c.at if c != null else Vector3(float(table.drops[int(r.drop)].x), 20.0, float(table.drops[int(r.drop)].z))
		out = {"goods": r.goods, "n": n, "pay": pay, "drop": r.drop, "x": at.x, "y": at.y, "z": at.z, "done": r.done, "due": roundi(float(r.due)), "aboard": aboard, "left": left, "state": snappedf(worst, 0.05),
			"px": p.x, "py": p.y, "pz": p.z, "own": bool(r.get("own", false)), "till": float(r.get("till", 0.0))}
	var vans: Array = []
	for o: Dictionary in runs:
		if int(o.van) != 0:
			vans.append(int(o.van))
	var work_ := {}
	var trust_ := {}
	var shelf_ := {}
	for sid: String in suppliers:
		if knows(key, sid):
			trust_[sid] = float(_trust(key).get(sid, 0.0))
			shelf_[sid] = _shelf(key, sid)
			if sid != FIRST_ONE:
				work_[sid] = _work(sid)
	var now := [out, _state.get("offers", []), bool((_state.get_or_add("role", {}) as Dictionary).get(key, false)), vans, work_, trust_, shelf_, _orders(key).open]
	if _sent.get(peer) != now:
		_sent[peer] = now.duplicate(true)
		Net.calls.send(&"job", now, peer)
