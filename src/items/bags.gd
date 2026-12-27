extends Node
## Bags: data/items/bags.json. Where one is, who has it and which car it lies in is src/smuggling/loads.gd's business, as for
## any case. This is about the rest: what is in them, what they weigh, catching one, throwing one into a car, and the money
## that falls out when somebody shoots one. The host decides; everybody knows the contents. docs/systems/bags.md

const Props := preload("res://src/props/props.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const TABLE := "res://data/items/bags.json"
const ITEMS := "res://data/items/items.json"
const LYING := "res://data/items/lying.json"
const EACH := 24                   # bags of one kind there can be at once
const AT_FEET := 1.35              # m to an open bag
const ARMS := 1.05                 # m at which someone catches one
const FAST := 2.2                  # m/s: slower than that it isn't a throw any more
const LEAST := 60.0                # J a hit needs to tear one
const AIDED := 0.24                # rad off that a throw may be aimed and still gets to somebody
const FLIGHT := 180                # steps after it left a hand that it still counts as thrown

signal pocketed(peer: int, sum: int, by: String)       # host: cash out of a bag into a pocket. by: the bag's `by`
signal marked(peer: int, sum: int)                     # host: the same, bills somebody has the numbers of
signal stained(peer: int, sum: int)                    # host: the same, bills that are red
signal full(peer: int)                                 # host: no more goes into their pockets
signal caught(n: int, peer: int)                       # host
signal torn(at: Vector3, sum: int)                     # everywhere: that much money fell out

static var rows: Dictionary = {}
static var items: Dictionary = {}
static var goods: Dictionary = {}  # data/goods.json, for what comes in cases

var loads: Node
var players: Players
var props: Props
var cars: Cars
var dye: Object = null             # what isn't money: src/economy/dye.gd
var fuel: Object = null            # who pours: src/world/liquids.gd
var first := 0                     # number of our first spare in props.gd
var stacks: Dictionary = {}        # number -> [[item, count, load id], ...], on every machine
var _flying: Dictionary = {}       # host: number -> who threw it


static func prepare() -> void:
	if not rows.is_empty():
		return
	rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	rows.erase("_schema")
	items = JSON.parse_string(FileAccess.get_file_as_string(ITEMS))
	items.erase("_schema")
	goods = JSON.parse_string(FileAccess.get_file_as_string("res://data/goods.json"))
	goods.erase("_schema")


## The rows props.gd keeps for us, after everybody else's.
static func spares() -> Array:
	prepare()
	var out: Array = []
	for b: String in rows:
		for k in EACH:
			out.append([rows[b].case, 0.0, -400.0, 0.0, 0.0])
	return out


func setup(p_loads: Node, p_players: Players, p_props: Props, p_cars: Cars) -> void:
	prepare()
	loads = p_loads
	players = p_players
	props = p_props
	cars = p_cars
	props.lob = lob
	first = props.spares + goods.size() * int(loads.EACH)      # after the cases, before the trays of src/economy/supper.gd


func _ready() -> void:
	Net.calls.on(&"bag", func(_from: int, x: Array) -> void: _know(int(x[0]), x[1]))
	Net.calls.on(&"torn", func(_from: int, x: Array) -> void: torn.emit(Vector3(x[0], x[1], x[2]), int(x[3])))
	if not Net.is_host() or Game.state == null:
		return
	Clock.tick.connect(_tick)
	Net.player_ready.connect(_welcome)
	props.struck.connect(_struck)
	for l: RefCounted in _all():
		_know(l.n, l.rec.stacks)
	if not bool(Game.state.bags.get("laid", false)):
		Game.state.bags["laid"] = true
		var lying: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LYING))
		var here: Variant = lying.get(Game.map, [])
		for x: Array in (lying[here] if here is String else here):
			var l: RefCounted = loads.make(x[0], Vector3(float(x[1]), float(x[2]), float(x[3])), float(x[4]))
			if l != null:
				for s: Array in x[5]:
					put_in(l, s[0], int(s[1]))


func _exit_tree() -> void:
	Net.calls.off(&"bag")
	Net.calls.off(&"torn")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func _all() -> Array:
	return loads.all.values().filter(func(l: RefCounted) -> bool: return rows.has(l.goods))


func _welcome(peer: int) -> void:
	for l: RefCounted in _all():
		if not (l.rec.stacks as Array).is_empty():
			Net.calls.send(&"bag", [l.n, l.rec.stacks], peer)


# ------------------------------------------------------------------------------------------------------- what is in there
static func kg_of(item: String, n: int = 1) -> float:
	return (float(Props.rows[goods[item].case].mass) if goods.has(item) else float(items[item].kg)) * n


static func liters_of(item: String, n: int = 1) -> float:
	return (float(goods[item].liters) if goods.has(item) else float(items[item].liters)) * n


static func kg_in(list: Array) -> float:
	var sum := 0.0
	for s: Array in list:
		sum += kg_of(s[0], int(s[1]))
	return sum


static func liters_in(list: Array) -> float:
	var sum := 0.0
	for s: Array in list:
		sum += liters_of(s[0], int(s[1]))
	return sum


static func count(list: Array, item: String) -> int:
	var n := 0
	for s: Array in list:
		n += int(s[1]) if s[0] == item else 0
	return n


## How much more of it goes in.
static func room_for(kind: String, list: Array, item: String) -> int:
	var row: Dictionary = rows[kind]
	if row.has("takes") != (item == "gas"):
		return 0
	return maxi(mini(int((float(row.holds) - liters_in(list)) / liters_of(item) + 0.001), int((float(row.most) - kg_in(list)) / kg_of(item) + 0.001)), 0)


## 0 .. 1: what a nose gets of it through the cloth.
static func smell(kind: String, list: Array) -> float:
	var clean := 1.0
	for s: Array in list:
		if goods.has(s[0]):
			clean *= pow(1.0 - float(goods[s[0]].smell), int(s[1]))
	return (1.0 - clean) * (1.0 - float(rows[kind].seal))


## The row of the worst thing in there, {} if the police wouldn't mind any of it.
static func worst(list: Array) -> Dictionary:
	var out := {}
	for s: Array in list:
		if goods.has(s[0]) and (out.is_empty() or int(goods[s[0]].level) > int(out.level)):
			out = goods[s[0]]
	return out


## Host. Puts as much of it in as there is room for; returns how many.
func put_in(bag: RefCounted, item: String, n: int, load_id: int = 0) -> int:
	n = mini(n, room_for(bag.goods, bag.rec.stacks, item))
	if n <= 0:
		return 0
	var list: Array = bag.rec.stacks
	if load_id == 0:
		for s: Array in list:
			if s[0] == item and int(s[2]) == 0:
				s[1] = int(s[1]) + n
				weigh(bag)
				return n
	list.append([item, n, load_id])
	weigh(bag)
	return n


## Host: what is in it changed.
func weigh(bag: RefCounted) -> void:
	_know(bag.n, bag.rec.stacks)
	for peer: int in Net.players:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"bag", [bag.n, bag.rec.stacks], peer)


func _know(n: int, list: Array) -> void:
	stacks[n] = list
	props.load_up(n, kg_in(list))


func kind_of(n: int) -> String:
	var k := n - first
	return String(rows.keys()[k / EACH]) if k >= 0 and k < rows.size() * EACH else ""


# ------------------------------------------------------------------------------------------- what Body asks, everywhere
## What their load leaves of their speed.
func slow(b: Body) -> float:
	var k := 1.0
	for id: int in [b.holds, b.slung]:
		if id == 0:
			continue
		var kind := kind_of(id - 1)
		var kg := props.weight(id)
		k *= 1.0 - float(rows[kind].slow) * kg / 10.0 if kind != "" else clampf(1.05 - kg * 0.018, 0.6, 1.0)
	return clampf(k, 0.35, 1.0)


## The bag a case of this could go into, or -1.
func open_near(b: Body, what: String) -> int:
	var at := b.at()
	var best := -1
	var least := AT_FEET
	for i: int in props.about(at, 1.6):
		var kind := kind_of(i)
		if kind == "" or not props.live.has(i) or (props.live[i] as Props.Live).holder != 0 or room_for(kind, stacks.get(i, []), what) < 1:
			continue
		var p := props.place(i).origin
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < least and absf(p.y - at.y) < 1.3:
			least = d
			best = i
	return best


## The case in their hands goes in.
func fill(b: Body, n: int) -> void:
	var had := b.holds - 1
	b.holds = 0
	b.toss = 0.0
	if b.again:
		return
	if not Net.is_host():
		props.take_away(had)
		return
	var bag: RefCounted = loads.number(n)
	var l: RefCounted = loads.number(had)
	if bag == null or l == null or put_in(bag, l.goods, 1, l.id) == 0:
		return
	l.rec.bag = bag.id
	props.take_away(had)


## What the button for it would do: "" with nothing in there.
func inside(id: int) -> String:
	var list: Array = stacks.get(id - 1, []) if kind_of(id - 1) != "" else []
	if list.is_empty():
		return ""
	if dye != null and dye.call(&"shows", id):
		return "PULL OUT THE DYE PACK"
	var s: Array = list[-1]
	if s[0] == "gas":
		return "POUR, %.0f LITERS LEFT" % (int(s[1]) * 0.25) if fuel == null or not fuel.call(&"tips", id) else "STOP POURING"
	if goods.has(s[0]):
		return "TAKE OUT " + String(Props.rows[goods[s[0]].case].name)
	return ("POCKET " if s[0] in ["cash", "marked", "stained"] else "TIP OUT ") + String(items[s[0]].text).replace("#", str(int(s[1])))


## The last thing that went in comes out: money into the pocket, a case into the arms, and the bag to the ground for that.
func take_out(b: Body) -> void:
	if b.again or not Net.is_host():
		return
	var bag: RefCounted = loads.number(b.holds - 1)
	if bag == null or (bag.rec.stacks as Array).is_empty():
		return
	if fuel != null and String(bag.rec.stacks[-1][0]) == "gas":
		fuel.call(&"pour", int(players.bodies.find_key(b)), bag)
		return
	var peer := int(players.bodies.find_key(b))
	if dye != null and dye.call(&"opened", b, peer, bag):
		return
	var s: Array = (bag.rec.stacks as Array).pop_back()
	if s[0] == "cash":                     # as much of it as pockets hold
		var n := mini(int(s[1]), Wallet.room(peer))
		if n < int(s[1]):
			(bag.rec.stacks as Array).append(["cash", int(s[1]) - n, 0])
		s[1] = n
	weigh(bag)
	if s[0] == "marked":
		marked.emit(peer, int(s[1]))
	elif s[0] == "stained":
		stained.emit(peer, int(s[1]))
	elif s[0] == "cash":
		if int(s[1]) > 0:
			Wallet.change(peer, int(s[1]), &"bag")
			pocketed.emit(peer, int(s[1]), String(bag.rec.by))
		else:
			full.emit(peer)
		if bag.goods == "sack" and (bag.rec.stacks as Array).is_empty():      # nobody keeps the paper it came in
			b.holds = 0
			loads.destroy(bag, "empty")
	elif int(s[2]) != 0 and loads.all.has(int(s[2])):
		var l: RefCounted = loads.all[int(s[2])]
		l.rec.bag = 0
		b.holds = 0
		b.toss = 0.0
		props.lay(l.n, b.at() + b.forward() * 0.6 + Vector3.UP * 0.9, b.yaw, b)


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(_dt: float) -> void:
	if Clock.tick_count % 15 == 3:
		for peer: int in players.bodies:
			var b: Body = players.bodies[peer]
			var kind := kind_of(b.slung - 1) if b.slung != 0 else (kind_of(b.holds - 1) if b.holds != 0 else "")
			if kind != "":
				carries[Players.id_of(peer)] = rows[kind].seen
			else:
				carries.erase(Players.id_of(peer))
	for n: int in props.let_by.keys():
		var t: Array = props.let_by[n]
		if props._step - int(t[1]) > FLIGHT or kind_of(n) == "":
			props.let_by.erase(n)
			continue
		var l: Props.Live = props.live.get(n)
		if l == null or l.holder != 0 or l.still or loads.number(n) == null:
			continue
		var v := l.body.linear_velocity
		if v.length() < FAST:
			continue
		_fly(n, l, v, int(t[0]), props._step - int(t[1]))


## id -> what a witness would say they had with them. Host.
static var carries: Dictionary = {}


## A throw towards somebody with free hands, an open trunk, a bed or a window that is down gets there: the arc for it, or INF.
func lob(n: int, b: Body, hard: float) -> Vector3:
	if kind_of(n) == "":
		return Vector3.INF
	var from := props.middle(n + 1)
	var to: Array[Vector3] = []
	for peer: int in players.bodies:
		var o: Body = players.bodies[peer]
		if o != b and o.holds == 0 and o.mode == Body.Mode.GROUND:
			to.append(o.at() + Vector3.UP * (o.eye() - 0.55))
	if not Net.is_host():              # other people's bodies are only pictures here
		for id: int in Game.people.ids():
			if not Players.is_city(id) and id != Players.id_of(Net.my_peer()) and Game.people.extra(id).size() == Players.LOOKS and Game.people.extra(id)[3] & 15 == Body.Mode.GROUND:
				var p := Game.people.position(id, players.view_tick())
				to.append(Vector3(p[0], p[1] + 1.1, p[2]))
	for r: Cars.Row in cars.near_:
		if r.at.distance_squared_to(from) > 200.0 or r.trip != null or r.npc:
			continue
		var s: Dictionary = Models.row(r.model).shape
		if s.has("bed") or r.windows & Cars.BOOT != 0:
			to.append(r.xf() * (loads.middle_of(r.model) + Vector3(0, 0.45, 0)))
		for i in Models.seats(r.model).size():
			if r.windows & 1 << i != 0:
				var seat: Dictionary = Models.seats(r.model)[i]
				var p := Vector3(float(seat.side) * float(s.width) * 0.5, (seat.at as Vector3).y + 0.95, (seat.at as Vector3).z)
				if (r.xf().affine_inverse() * from).x * float(seat.side) > float(s.width) * 0.5:
					to.append(r.xf() * p)
	var best := Vector3.INF
	var least := AIDED
	var aim := b.aim_dir() * Vector3(1, 0, 1)
	for p in to:
		var d := (p - from) * Vector3(1, 0, 1)
		if d.length() < 0.8 or d.length() > hard * 1.15 or p.y - from.y > 3.0:
			continue
		var off := aim.angle_to(d)
		if off < least:
			least = off
			var t := d.length() / minf(hard, 3.5 + d.length())
			best = d / t + Vector3.UP * ((p.y - from.y) / t + Props.G * 0.5 * t)
	return best


## In the air: does it end in somebody's arms, or in a car?
func _fly(n: int, _l: Props.Live, v: Vector3, from: int, steps: int) -> void:
	var at := props.middle(n + 1)
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if peer == from and steps < 45 or b.holds != 0 or b.mode != Body.Mode.GROUND or b.stun > 0.0 or b.aiming:
			continue
		var to := b.at() + Vector3.UP * (b.eye() - 0.5) - at
		if to.length() < ARMS and to.dot(v) > 0.0 and b.forward().dot(v.normalized()) < 0.35:
			b.holds = n + 1
			caught.emit(n, peer)
			return
	for r: Cars.Row in cars.near_:
		if r.at.distance_squared_to(at) > 25.0 or r.trip != null or r.npc or r.vel.length() > 3.0 or not loads.fits_in(kind_of(n), r.id):
			continue
		if _goes_in(r, r.xf().affine_inverse() * at, r.xf().basis.inverse() * v):
			loads.put_in(loads.number(n), r.id, from)
			loads.thrown_in.emit(loads.number(n), r.id)
			return


## p, v: in the car's own space. Over an open bed, into a trunk with its lid up, or through a window that is down.
static func _goes_in(r: Cars.Row, p: Vector3, v: Vector3) -> bool:
	var s: Dictionary = Models.row(r.model).shape
	var wide := float(s.width) * 0.5
	var ride := float(s.ride)
	var back := float(s.back)
	if s.has("bed") or r.windows & Cars.BOOT != 0:
		var from := float(s.bed[0]) if s.has("bed") else (back - 1.5 if s.has("cargo") else maxf(float(s.deck[0]), back - 1.2))
		if absf(p.x) < wide + 0.1 and p.z > from - 0.1 and p.z < back + 0.35 and p.y > float(s.tail) - ride - 0.75 and p.y < float(s.tail) - ride + (0.7 if s.has("bed") else 0.95) and (v.y < 0.6 or not s.has("bed")):
			return true
	for i in Models.seats(r.model).size():
		var seat: Dictionary = Models.seats(r.model)[i]
		if r.windows & 1 << i == 0:
			continue
		var side := float(seat.side)
		var sill: Vector3 = seat.at
		if p.x * side > wide - 0.45 and p.x * side < wide + 0.45 and v.x * side < -0.5 and absf(p.z - sill.z) < 0.75 and p.y > sill.y + 0.4 and p.y < sill.y + 1.35:
			return true
	return false


## Shot: money flies about, and what flew is gone.
func _struck(n: int, at: Vector3, energy: float) -> void:
	var bag: RefCounted = loads.number(n)
	if bag == null or not rows.has(bag.goods) or energy < LEAST:
		return
	for s: Array in bag.rec.stacks:
		if s[0] == "cash":
			var gone := mini(maxi(int(int(s[1]) * 0.06), 20), int(s[1]))
			s[1] = int(s[1]) - gone
			if int(s[1]) <= 0:
				(bag.rec.stacks as Array).erase(s)
			weigh(bag)
			for peer: int in Net.players:
				if peer != Net.my_peer() and Net.is_ready(peer):
					Net.calls.send(&"torn", [at.x, at.y, at.z, gone], peer)
			torn.emit(at, gone)
			return
