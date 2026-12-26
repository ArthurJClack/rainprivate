extends Node
## Smuggled goods: data/goods.json. A load is one case, an entity of the world with its goods, its condition and where it
## is: on the ground or in somebody's hands (then it is one of src/props/props.gd's spares and moves like any crate), or in a
## car. The host decides who got it; everyone knows what lies in which car, because it weighs that car down.
## Bags (data/items/bags.json) are loads too, with something in them: what is special about those is in src/items/bags.gd.

const Props := preload("res://src/props/props.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Ids := preload("res://src/core/ids.gd")
const Cells := preload("res://src/world/cells.gd")
const Bags := preload("res://src/items/bags.gd")
const Overboard := preload("res://src/smuggling/overboard.gd")
const Persist := preload("res://src/core/persist.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/goods.json"
const EACH := 16                   # cases of one kind there can be at once
const REACH := 1.45                # m to the spot behind a car
const BODY := [250.0, 76.0]        # liters, kg
const COUNTER := 1                 # what near() says for the counter of a shop of one's own: src/economy/firms.gd
const OPEN_FOR := 2.2              # s a lid stays up after the last hand was in there

var counters: Node = null          # src/economy/firms.gd: who sells a case under the counter
signal stowed(l: Load, car: int, peer: int)            # host
signal taken(l: Load, peer: int)                       # host: picked up, from the ground or out of a car
signal lost(l: Load, why: String)                      # host: it is no more
signal thrown_in(l: Load, car: int)                    # host: a bag flew into it
signal shifted(car: int)                               # any machine: what lies in that car changed

class Load:
	var id := 0
	var n := 0                     # its number in props.gd
	var goods := ""
	var rec: Dictionary            # what is saved: goods, n, cond 0 .. 1, run, stock, car, made (game s), by

static var rows: Dictionary = {}

var players: Players
var props: Props
var cars: Cars
var bags: Bags = null
var left: Persist = null
var overboard := Overboard.new()
var all: Dictionary = {}           # host: id -> Load
var manifest: Dictionary = {}      # car -> [[goods, cond], ...], on every machine
var bodies: Dictionary = {}        # car -> how many dead lie in there, on every machine: src/actors/haul.gd, and
var evidence := Callable()         #   host: (car) those are the police's now
var _by_n: Dictionary = {}         # host: number -> Load
var _hands: Dictionary = {}        # host: peer -> number they carry
var _lids: Dictionary = {}         # host: car -> s it stays open
var _gone: Array = []              # host: [number, s until the pieces are swept up]


static func prepare() -> void:
	if rows.is_empty():
		rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		rows.erase("_schema")


## The rows props.gd keeps for us: they stand nowhere until something is there.
static func spares() -> Array:
	prepare()
	var out: Array = []
	for g: String in rows:
		for k in EACH:
			out.append([rows[g].case, 0.0, -400.0, 0.0, 0.0])
	return out


## Host, before anything reads the state: a world from before there was another kind of goods has its cases and bags under other
## numbers. Everything gets one of its own kind's again; what there is no room for is gone. first: the first spare.
static func renumber(state: RefCounted, first: int) -> void:
	prepare()
	Bags.prepare()
	var moved: Dictionary = state.props.get("moved", {})
	var used := {}
	var late: Array = []
	for id: int in state.entities.of_kind(Ids.Kind.LOAD):
		var l: Dictionary = state.entities.section(id, &"load")
		var from := _first_of(String(l.get("goods", "")), first)
		var n := int(l.get("n", -1))
		if from < 0:
			continue
		if n >= from and n < from + (Bags.EACH if Bags.rows.has(l.goods) else EACH) and not used.has(n):
			used[n] = true
		else:
			late.append([l, from, n])
	if late.is_empty():
		return
	var kept := {}
	for x: Array in late:
		if moved.has(x[2]):
			kept[x[2]] = moved[x[2]]
			if not used.has(x[2]):
				moved.erase(x[2])
	for x: Array in late:
		var l: Dictionary = x[0]
		for n in range(int(x[1]), int(x[1]) + (Bags.EACH if Bags.rows.has(l.goods) else EACH)):
			if not used.has(n):
				used[n] = true
				moved.erase(n)
				if kept.has(x[2]):
					moved[n] = kept[x[2]]
				l["n"] = n
				break


static func _first_of(what: String, first: int) -> int:
	if rows.has(what):
		return first + rows.keys().find(what) * EACH
	return first + rows.size() * EACH + Bags.rows.keys().find(what) * Bags.EACH if Bags.rows.has(what) else -1


## Goods or a bag: its row.
static func row_of(what: String) -> Dictionary:
	return rows[what] if rows.has(what) else Bags.rows[what]


func setup(p_players: Players, p_props: Props, p_cars: Cars) -> void:
	prepare()
	bags = Bags.new()
	bags.setup(self, p_players, p_props, p_cars)
	players = p_players
	props = p_props
	cars = p_cars


func _ready() -> void:
	add_child(bags)
	overboard.loads = self
	add_child(overboard)
	props.ties.room = _room_to
	cars.towing.full = func(car: int) -> bool: return props.ties.any(car) or manifest.has(car) and in_the_open((cars.rows[car] as Cars.Row).model)
	props.ties.changed.connect(func(car: int) -> void: _weigh(cars.rows.get(car)))
	Net.calls.on(&"cargo", func(_from: int, x: Array) -> void:
		_load_up(int(x[0]), x[1]))
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).boots = self)
	for b: Body in players.bodies.values():
		b.boots = self
	Clock.tick.connect(_tick)
	if not Net.is_host():
		return
	Net.player_ready.connect(_welcome)
	props.knocked.connect(func(i: int, strong: float, _at: Vector3) -> void:
		if _by_n.has(i):
			_shake(_by_n[i], strong - 4.0))
	props.broke.connect(func(i: int, _at: Vector3, _v: Vector3) -> void:
		if _by_n.has(i):
			destroy(_by_n[i], "broken"))
	cars.hit.connect(func(r: Cars.Row, dv: float, _at: Vector3) -> void:
		for l in aboard(r.id):
			_shake(l, dv - 4.0)
		if dv > 4.0 and manifest.has(r.id):
			_say(r.id))
	if Game.state == null:
		return
	for id: int in Game.state.entities.of_kind(Ids.Kind.LOAD):
		var l := Load.new()
		l.id = id
		l.rec = Game.state.entities.section(id, &"load")
		l.goods = String(l.rec.get("goods", ""))
		l.n = int(l.rec.get("n", -1))
		var fine := (rows.has(l.goods) or Bags.rows.has(l.goods)) and l.n >= props.spares and l.n < props.pool and not _by_n.has(l.n)
		if not fine or (not cars.rows.has(int(l.rec.car)) if int(l.rec.car) != 0 else not hidden(l) and (not props.moved.has(l.n) or props.broken(l.n))):
			Game.state.entities.remove(id)
			continue
		all[id] = l
		_by_n[l.n] = l
	for i: int in props.moved.keys():
		if i >= props.spares and _goods(i + 1) != "" and (not _by_n.has(i) or int((_by_n[i] as Load).rec.car) != 0):
			props.take_away(i)
	for l: Load in all.values():
		if int(l.rec.car) != 0:
			manifest[int(l.rec.car)] = _list(int(l.rec.car))


func _exit_tree() -> void:
	Net.calls.off(&"cargo")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func _welcome(peer: int) -> void:
	for car: int in manifest:
		Net.calls.send(&"cargo", [car, manifest[car]], peer)


# ------------------------------------------------------------------------------------------------------------- one load
## A new case somewhere. null: there are too many of them already.
func make(goods: String, at: Vector3, yaw: float) -> Load:
	var bag := Bags.rows.has(goods)
	if left != null and all.values().filter(func(l: Load) -> bool: return l.goods == goods).size() >= (Bags.EACH if bag else EACH):
		_make_room(goods)
	var first := bags.first + Bags.rows.keys().find(goods) * Bags.EACH if bag else props.spares + rows.keys().find(goods) * EACH
	for n in range(first, first + (Bags.EACH if bag else EACH)):
		if _by_n.has(n) or _gone.any(func(g: Array) -> bool: return g[0] == n):
			continue
		var l := Load.new()
		l.id = Game.state.ids.mint(Ids.Kind.LOAD)
		l.n = n
		l.goods = goods
		Game.state.entities.add(l.id, Cells.at(at.x, at.z))
		l.rec = Game.state.entities.section(l.id, &"load")
		l.rec.merge({"goods": goods, "n": n, "cond": 1.0, "run": 0, "stock": false, "car": 0, "made": Clock.game_s, "by": ""}, true)
		if bag:
			l.rec.stacks = []
			bags.weigh(l)
		all[l.id] = l
		_by_n[n] = l
		props.lay(n, at, yaw)
		return l
	return null


func destroy(l: Load, why: String) -> void:
	if not all.has(l.id):
		return
	all.erase(l.id)
	_by_n.erase(l.n)
	for s: Array in l.rec.get("stacks", []):       # what is in it goes with it
		if all.has(int(s[2])):
			destroy(all[int(s[2])], why)
	Game.state.entities.remove(l.id)
	var car := int(l.rec.car)
	if car != 0:
		_say(car)
	elif why == "broken":
		_gone.append([l.n, 3.0])
	else:
		props.take_away(l.n)
	lost.emit(l, why)


func _shake(l: Load, dv: float) -> void:
	if dv > 0.0:
		l.rec.cond = maxf(float(l.rec.cond) - dv * 0.06 * float(row_of(l.goods).get("frail", 0.0)), 0.1)


## 0 .. 1: what the time out of the water has left of it.
static func fresh(l: Load) -> float:
	var h := float(row_of(l.goods).get("fresh", 0.0))
	if h <= 0.0 or bool(l.rec.stock):
		return 1.0
	return clampf(2.0 - (Clock.game_s - float(l.rec.made)) / (h * 3600.0), 0.15, 1.0)


## Part of its full price.
static func quality(l: Load) -> float:
	return float(l.rec.cond) * fresh(l)


## Where it is, world.
func place(l: Load) -> Vector3:
	if int(l.rec.get("bag", 0)) != 0 and all.has(int(l.rec.bag)):
		return place(all[int(l.rec.bag)])
	if int(l.rec.get("hid", 0)) != 0 and left != null and left.things.has(int(l.rec.hid)):
		return left.things[int(l.rec.hid)].at
	var r: Cars.Row = cars.rows.get(int(l.rec.car))
	return r.at if r != null else props.place(l.n).origin


## In a bag, or in a hole somebody dug: nowhere in the street.
static func hidden(l: Load) -> bool:
	return int(l.rec.get("bag", 0)) != 0 or int(l.rec.get("hid", 0)) != 0


## Host: out of the hands into a hiding place, src/items/stashes.gd.
func hide(l: Load, n: int, at: Vector3) -> void:
	props.take_away(l.n)
	l.rec.hid = n
	Game.state.entities.move(l.id, Cells.at(at.x, at.z))


func unhide(l: Load, b: Body) -> void:
	l.rec.hid = 0
	var at := b.at() + b.forward() * 0.6 + Vector3.UP * 0.9
	Game.state.entities.move(l.id, Cells.at(at.x, at.z))
	props.lay(l.n, at, b.yaw, b)


## Somebody had it in their hands, put it down in the open and went away for good: sooner or later it is gone. Whatever still
## lies where the world began with it stays, and so does what belongs to a job.
func _sweep() -> void:
	if left == null:
		return
	for l: Load in all.values():
		if not l.rec.has("till") or int(l.rec.car) != 0 or hidden(l) or int(l.rec.run) != 0 or _hands.values().has(l.n):
			continue
		var at := place(l)
		if float(l.rec.till) > 0.0 and Clock.game_s > float(l.rec.till) and not left.seen(at, float(Persist.rows.bag.sight)):
			destroy(l, "swept")


## All of a kind are out there somewhere: the one that was put down longest ago makes room. Not in front of anybody.
func _make_room(goods: String) -> void:
	var old: Load = null
	for l: Load in all.values():
		if l.goods == goods and l.rec.has("till") and int(l.rec.car) == 0 and not hidden(l) and int(l.rec.run) == 0 and not _hands.values().has(l.n) \
				and (old == null or float(l.rec.till) < float(old.rec.till)) and not left.seen(place(l), float(Persist.rows.bag.sight)):
			old = l
	if old != null:
		destroy(old, "crowded")


func number(n: int) -> Load:
	return _by_n.get(n)


func held(peer: int) -> Load:
	var b: Body = players.bodies.get(peer)
	return _by_n.get(b.holds - 1) if b != null and b.holds != 0 else null


# --------------------------------------------------------------------------------------------------------------- in cars
func aboard(car: int) -> Array[Load]:
	var out: Array[Load] = []
	if manifest.has(car):
		for l: Load in all.values():
			if int(l.rec.car) == car and not Bags.rows.has(l.goods):
				out.append(l)
	return out


## And the bags in there.
func bags_in(car: int) -> Array[Load]:
	var out: Array[Load] = []
	if manifest.has(car):
		for l: Load in all.values():
			if int(l.rec.car) == car and Bags.rows.has(l.goods):
				out.append(l)
	return out


func used(car: int) -> float:
	var sum := float(BODY[0]) * int(bodies.get(car, 0))
	for x: Array in manifest.get(car, []):
		sum += float(row_of(x[0]).liters)
	return sum


func weight(car: int) -> float:
	var sum := float(BODY[1]) * int(bodies.get(car, 0)) + props.ties.kg(car)
	for x: Array in manifest.get(car, []):
		sum += float(Props.rows[row_of(x[0]).case].mass) + (float(x[2]) if x.size() > 2 else 0.0)
	return sum


## Can anyone who walks past see what is in there?
static func in_the_open(model: String) -> bool:
	return Models.row(model).shape.has("bed")


## The spot to stand at behind a car, and where its cargo's middle is, both in its own space.
static func behind(model: String) -> Vector3:
	var s: Dictionary = Models.row(model).shape
	return Vector3(0, -float(s.ride), float(s.back) + 0.5)


## Where to stand to reach what is in it, in the world: a boat over either side, from the dock.
static func reach_at(r: Cars.Row, at: Vector3) -> Vector3:
	if not Models.boat(r.model):
		return r.xf() * behind(r.model)
	var s: Dictionary = Models.row(r.model).shape
	var p := r.xf().affine_inverse() * at
	return r.xf() * Vector3((1.0 if p.x > 0.0 else -1.0) * (float(s.width) * 0.5 + 0.35), 0.45, clampf(p.z, float(s.bed[0]), float(s.bed[1])))


static func middle_of(model: String) -> Vector3:
	var s: Dictionary = Models.row(model).shape
	if Models.boat(model):
		return Vector3(0, float(Models.row(model).boat.get("stand", Models.row(model).boat.floor)) + 0.2 - float(s.ride), (float(s.bed[0]) + float(s.bed[1])) * 0.5)
	var from := float(s.bed[0]) if s.has("bed") else (float(s.back) - 1.6 if s.has("cargo") else maxf(float(s.deck[0]), float(s.back) - 1.1))
	return Vector3(0, float(s.tail) - float(s.ride) - 0.35, (from + float(s.back)) * 0.5)


func _list(car: int) -> Array:
	var out: Array = []
	for l: Load in all.values():
		if int(l.rec.car) == car:
			out.append([l.goods, snappedf(quality(l), 0.01)] if not Bags.rows.has(l.goods) else [l.goods, 1.0, snappedf(Bags.kg_in(l.rec.stacks), 0.01), snappedf(Bags.smell(l.goods, l.rec.stacks), 0.01)])
	return out


func _load_up(car: int, list: Array) -> void:
	if list.is_empty():
		manifest.erase(car)
	else:
		manifest[car] = list
	_weigh(cars.rows.get(car))
	shifted.emit(car)


func _say(car: int) -> void:
	var list := _list(car)
	_load_up(car, list)
	for peer: int in Net.players:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"cargo", [car, list], peer)


func _weigh(r: Cars.Row) -> void:
	if r != null and r.car != null:
		var kg := weight(r.id)
		if absf(kg - r.car.cargo_kg) > 0.5:
			r.car.wake()               # the springs give
			r.car._mass_t = 0.0
		r.car.cargo_kg = kg
		r.car.cargo_at = middle_of(r.model)


func put_in(l: Load, car: int, peer: int = 0) -> void:
	props.take_away(l.n)
	l.rec.car = car
	Game.state.entities.move(l.id, Cells.at((cars.rows[car] as Cars.Row).at.x, (cars.rows[car] as Cars.Row).at.z))
	_say(car)
	_lids[car] = OPEN_FOR
	stowed.emit(l, car, peer)


func take_out(l: Load, b: Body) -> void:
	var car := int(l.rec.car)
	l.rec.car = 0
	var at := b.at() + b.forward() * 0.6 + Vector3.UP * 0.9
	props.lay(l.n, at, b.yaw, b)
	_say(car)
	_lids[car] = OPEN_FOR


# ------------------------------------------------------------------------------------------- what Body asks, everywhere
var closed: Dictionary = {}        # cars nobody but its owner takes anything out of; host and clients, src/smuggling/runs.gd


## The car whose trunk is within reach, or 0: something in the hands and room for it, or empty hands and something in there.
func near(b: Body, reach: float = REACH) -> int:
	if b.mode != Body.Mode.GROUND or b.stun > 0.0:
		return 0
	var goods := _goods(b.holds)
	var street := b.holds != 0 and goods == ""      # a crate, a cone: src/props/ties.gd
	if street and not props.ties.takes(b.holds - 1):
		return 0
	if rows.has(goods):                # a case, and an open bag at their feet
		var bag := bags.open_near(b, goods)
		if bag >= 0:
			return -bag - 1
		if counters != null and counters.call(&"counter", b) != null:
			return COUNTER
	var at := b.at()
	var best := 0
	var least := reach
	for r: Cars.Row in cars.near_:
		if r.at.distance_squared_to(at) > 25.0 or r.trip != null or r.npc or r.vel.length() > 0.7 or Basis(r.q).y.y < 0.5:
			continue
		if b.holds == 0 and (not manifest.has(r.id) and not props.ties.any(r.id) or closed.has(r.id)) or int(r.life.get("seal", 0)) == 1:      # seal: src/economy/rounds.gd
			continue
		if r.sec & Lock.LOCKED and not b.keys.has(r.id) and not in_the_open(r.model):
			continue
		if street and Models.boat(r.model):
			continue
		var p := reach_at(r, at)
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < least and absf(p.y - at.y) < (1.2 if not Models.boat(r.model) else 2.0) and (not street or props.ties.slot(r.id, b.holds - 1) != null):
			least = d
			best = r.id
	return best


func word(b: Body, car: int) -> String:
	if car == COUNTER:
		return "LEAVE IT UNDER THE COUNTER"
	if car < 0:
		return "PUT IN THE " + String(Bags.rows[_goods(-car)].name)
	if b.holds == 0 and props.ties.any(car):
		return "TAKE OUT " + props.called(int((props.ties.of[car] as Array)[-1]) + 1)
	if b.holds != 0 and _goods(b.holds) == "":
		return "PUT IN THE BED"
	if b.holds == 0:
		return "TAKE OUT " + String(Props.rows[row_of((manifest[car] as Array)[-1][0]).case].name)
	var r: Cars.Row = cars.rows[car]
	var part := "THE BOAT" if Models.boat(r.model) else "THE BED" if in_the_open(r.model) else ("THE VAN" if Models.row(r.model).shape.has("cargo") else "THE TRUNK")
	return "PUT IN " + part if fits_in(_goods(b.holds), car) else "NO ROOM IN " + part


func fits_in(goods: String, car: int) -> bool:
	if props.ties.any(car) and _room_to(car, 1) < props.ties.reach(car):
		return false
	return used(car) + float(row_of(goods).liters) <= float(Models.row((cars.rows[car] as Cars.Row).model).get("room", 300))


## How far back from the cab a bed is free: cases stand at its tail. more: with that many on top. The car's space.
func _room_to(car: int, more: int = 0) -> float:
	var r: Cars.Row = cars.rows.get(car)
	var n := (manifest.get(car, []) as Array).size() + more
	if r == null or n == 0 or not in_the_open(r.model):
		return INF
	var bed: Array = Models.row(r.model).shape.bed
	var deep := maxi(int((float(bed[1]) - float(bed[0]) - 0.72) / 0.46) + 1, 1)      # as src/view/cargo_view.gd piles them
	return float(bed[1]) - 0.68 - (mini(ceili(n * 0.5), deep) - 1) * 0.46


func handle(car: int) -> Vector3:
	if car == COUNTER:
		return counters.call(&"till")
	if car < 0:
		return props.middle(-car)
	var r: Cars.Row = cars.rows[car]
	if Models.boat(r.model):
		return r.xf() * (middle_of(r.model) + Vector3(0, 0.3, 0))
	return r.xf() * (middle_of(r.model) * Vector3(1, 1, 0) + Vector3(0, 0.3, float(Models.row(r.model).shape.back)))


## USE at a trunk. The host does it; a client only lets go of what it held, and hears about the rest.
func use(b: Body, car: int) -> void:
	var goods := _goods(b.holds)
	if car == COUNTER:
		if b.again:
			return
		var i := b.holds - 1
		if Net.is_host():
			if _by_n.has(i):
				counters.call(&"leave", b, _by_n[i])
		elif bool(counters.call(&"takes", b)):
			b.holds = 0
			b.toss = 0.0
			props.take_away(i)
		return
	if car < 0:
		bags.fill(b, -car - 1)
		return
	if goods == "" and (b.holds != 0 or props.ties.any(car)):
		if b.again:
			return
		var i := b.holds - 1
		if b.holds == 0:
			if Net.is_host():
				props.ties.untie(car, b)
		elif Net.is_host():
			b.toss = 0.0
			if props.live.has(i):
				(props.live[i] as Props.Live).holder = 0
			props._held.erase(i)
			b.holds = 0
			props.ties.tie(i, car)
		else:
			b.toss = 0.0
			props.take_away(i)
			b.holds = 0
		return
	if goods != "":
		if not fits_in(goods, car):
			return
		var n := b.holds - 1
		b.holds = 0
		b.toss = 0.0
		if not b.again:
			if Net.is_host() and _by_n.has(n):
				put_in(_by_n[n], car, _peer_of(b))
			elif not Net.is_host():
				props.take_away(n)
	elif Net.is_host() and not b.again:
		var list := aboard(car) + bags_in(car)
		if not list.is_empty():
			take_out(list[-1], b)


func _peer_of(b: Body) -> int:
	return int(players.bodies.find_key(b)) if players.bodies.values().has(b) else 0


# Bags, for Body: src/items/bags.gd.
func grip(id: int) -> String:
	return String((Bags.rows.get(_goods(id), {}) as Dictionary).get("grip", ""))


func slow(b: Body) -> float:
	return bags.slow(b)


func open(b: Body) -> void:
	bags.take_out(b)


func inside(id: int) -> String:
	return bags.inside(id)


## What a number in somebody's hands is, "" for anything that isn't ours. Every machine knows: the spares lie in order.
func _goods(holds: int) -> String:
	var k := holds - 1 - bags.first
	if holds != 0 and k >= 0 and k < Bags.rows.size() * Bags.EACH:
		return String(Bags.rows.keys()[k / Bags.EACH])
	k = holds - 1 - props.spares
	return String(rows.keys()[k / EACH]) if holds != 0 and k >= 0 and k < rows.size() * EACH else ""


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(dt: float) -> void:
	if Clock.tick_count % 30 == 0:
		for r: Cars.Row in cars.near_:
			if manifest.has(r.id) or bodies.has(r.id) or props.ties.any(r.id) or r.car.cargo_kg > 0.0:
				_weigh(r)
	if not Net.is_host() or Game.state == null:
		return
	var t0 := Cost.begin()
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		var n := b.holds - 1 if b.holds > props.spares else -1
		var had := int(_hands.get(peer, -1))
		if n < 0 and had >= 0 and b.mode == Body.Mode.RIDE and _by_n.has(had) and Bags.rows.has((_by_n[had] as Load).goods) and cars.rows.has(b.ride) and fits_in((_by_n[had] as Load).goods, b.ride):
			put_in(_by_n[had], b.ride, peer)       # it comes along
		if n != had:
			_hands[peer] = n
			if had >= 0 and _by_n.has(had) and left != null:
				var put_: Load = _by_n[had]
				put_.rec.till = left.till("bag", b.at())
			if _by_n.has(n):
				var l: Load = _by_n[n]
				taken.emit(l, peer)
		if n >= 0 and Clock.tick_count % 6 == 0:
			var car := near(b, REACH if rows.has(_goods(b.holds)) else 4.0)       # a bag can be thrown in
			if car > COUNTER:
				_lids[car] = maxf(float(_lids.get(car, 0.0)), 0.6)
	for car: int in _lids.keys():
		_lids[car] = float(_lids[car]) - dt
		var r: Cars.Row = cars.rows.get(car)
		if r != null:
			r.windows = r.windows | Cars.BOOT if float(_lids[car]) > 0.0 else r.windows & ~Cars.BOOT
		if float(_lids[car]) <= 0.0:
			_lids.erase(car)
	for k in range(_gone.size() - 1, -1, -1):
		_gone[k][1] = float(_gone[k][1]) - dt
		if float(_gone[k][1]) <= 0.0:
			props.take_away(int(_gone[k][0]))
			_gone.remove_at(k)
	if Clock.tick_count % 30 == 7:
		for l: Load in all.values():
			var car := int(l.rec.car)
			if car != 0 and not cars.rows.has(car):
				l.rec.car = 0
				destroy(l, "gone")
				_say(car)                  # friends forget it too
			elif car == 0 and not hidden(l) and props.broken(l.n):
				destroy(l, "broken")       # in the bay
			elif car == 0 and not hidden(l):
				overboard.soak(l)
		if Clock.tick_count % 300 == 7:
			_sweep()
	Cost.end(&"smuggling", t0)


## Someone looks in: the lid is up for a while.
func open_lid(car: int, s: float) -> void:
	_lids[car] = maxf(float(_lids.get(car, 0.0)), s)
