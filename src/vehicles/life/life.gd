extends Node
## What cars need and what sticks to them: fuel and gas stations, chargers, flat tires, dead batteries, plates that come off,
## tint, dirt and blood, a glovebox. Numbers in data/vehicles/car_life.json, where the stations are in places.json `service`
## (src/bake/service.gd). docs/systems/carlife.md
##
## The host keeps it with the car (Cars.Row.life, saved with it) and tells everybody what can be seen of it. Fuel and air are
## in the car itself: whoever drives it has them (Car.fuel_l, Wheel.psi_cold) and gives them back on getting out.
##
## Hands on a car are a Body's: `offer` says what there is to do where somebody stands, on every machine the same, and `done`
## is called when they held on long enough. Things one buys are answers to a `board`, a list the host checks again.

const Table := preload("res://src/vehicles/life/table.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Gear := preload("res://src/vehicles/security/gear.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Bags := preload("res://src/items/bags.gd")
const Sea := preload("res://src/world/sea.gd")
const Berths := preload("res://src/vehicles/boat/berths.gd")
const EVERY := 6                   # ticks
const SITE := 45.0                 # m round a station within which it is looked at
const DESK := 1.7                  # m to a counter
const HELP := 22.0                 # s until somebody from roadside help comes by
const WATCHES := 38.0              # m from which an officer sees a plate turn away
const GONE := -1                   # in life.p: no plate on it
const DIRT := ["dirt", "mud", "grass", "gravel", "sand", "forest_floor", "leaves"]

enum Do { WHEEL, WHEEL1, WHEEL2, WHEEL3, JUMP, PLATE, SIPHON, POUR }

signal noted(text: String)         # our own player
signal changed(row: Cars.Row)      # everywhere: what can be seen of it is different
signal glass_lies(at: Vector3)     # everywhere

var cars: Cars
var players: Players
var loads: Node = null             # src/smuggling/loads.gd
var minds: Node = null
var theft: Node = null
var police: Node = null
var weather: Node = null
var impound: Node = null           # src/vehicles/life/impound.gd
var town: Node = null
var sites: Array = []
var hoses: Dictionary = {}         # host: peer -> {site, pump, car, l, on, at}
var cables: Dictionary = {}        # everywhere: car -> [site, post, $ so far, peer]
var glass: Array = []              # everywhere: [Vector3, s it still lies there]
var board: Dictionary = {}         # our own: {title, list: [[key, text], ...]}
var pocket: Dictionary = {}        # our own: {plate, boosters}
var pumping: Dictionary = {}       # our own: {l, sum, on, site, pump}
var inside := ""                   # our own: which stash is open
var _shown: Dictionary = {}        # host: car -> what everybody was told
var _early: Dictionary = {}        # guest: car we haven't got yet -> its life
var _known: Dictionary = {}        # car -> the Car we have looked over already
var _sent: Dictionary = {}         # host: peer -> board
var _open: Dictionary = {}         # host: peer -> stash
var _helps: Dictionary = {}        # host: peer -> [car, s]
var _offers: Dictionary = {}       # body -> [frame, offer]
var _warned: Dictionary = {}       # our own: car -> how low we said it is
var _grime: Dictionary = {}        # car -> dirt it picked up under our wheels since we last said so
var _cut: Dictionary = {}          # "glass car" -> true: that one had its chance
var _flips: Dictionary = {}        # host: car -> play s from which its plates can be turned again
var _state: Dictionary = {}        # part of the save: {pockets: {}, owed: {}}, by Wallet.key_of


func setup(p_cars: Cars, p_players: Players) -> void:
	cars = p_cars
	players = p_players
	sites = (players.spots.data.get("service", []) as Array).duplicate()
	for p: Dictionary in Berths.pumps(players.spots.data.get("docks", [])):      # and the ones for boats, at the docks
		p.y = Sea.level + float(p.high)
		sites.append({"kind": "dock", "brand": "FUEL DOCK", "x0": float(p.x) - 1.0, "x1": float(p.x) + 1.0, "z0": float(p.z) - 1.0, "z1": float(p.z) + 1.0, "pumps": [p]})


func _ready() -> void:
	Net.calls.on(&"life", func(_from: int, x: Array) -> void: _know(int(x[0]), x[1]))
	Net.calls.on(&"life_fill", func(_from: int, x: Array) -> void: _pour_in(int(x[0]), float(x[1])))
	Net.calls.on(&"life_cable", func(_from: int, x: Dictionary) -> void: cables = x)
	Net.calls.on(&"life_board", func(_from: int, x: Dictionary) -> void: board = x)
	Net.calls.on(&"life_pump", func(_from: int, x: Dictionary) -> void: pumping = x)
	Net.calls.on(&"life_mine", func(_from: int, x: Dictionary) -> void: pocket = x)
	Net.calls.on(&"life_note", func(_from: int, x: String) -> void: noted.emit(x))
	Net.calls.on(&"life_glass", func(_from: int, x: Vector3) -> void:
		glass.append([x, float(Table.of("tires").glass[0])])
		glass_lies.emit(x))
	Net.calls.on(&"life_ask", _asked, true)
	Net.calls.on(&"life_grime", _dirtied, true)
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).care = self)
	for b: Body in players.bodies.values():
		b.care = self
	cars.appeared.connect(_look_over)
	Clock.tick.connect(_tick)
	if not Net.is_host() or Game.state == null:
		return
	_state = Game.state.people.get_or_add("carlife", {})
	for k: String in ["pockets", "owed"]:
		_state.get_or_add(k, {})
	_plug_some_in()
	players.entered.connect(_welcome)
	Net.player_ready.connect(_welcome)
	players.left.connect(func(peer: int) -> void:
		for d: Dictionary in [hoses, _sent, _open, _helps]:
			d.erase(peer))
	cars.bodywork.bent.connect(_crashed)
	cars.ran_over.connect(func(_who: int, push: Vector3, by: int) -> void:
		var r := cars.of(by)
		if r != null and push.length() > 3.0:
			_life(r).b = minf(float(_life(r).get("b", 0.0)) + 0.45, 1.0)
			tell(r))
	for r: Cars.Row in cars.rows.values():
		if not r.life.is_empty():
			tell(r)
	for peer: int in players.bodies:
		_welcome(peer)


func _exit_tree() -> void:
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	for n: StringName in [&"life", &"life_fill", &"life_cable", &"life_board", &"life_pump", &"life_mine", &"life_note", &"life_glass", &"life_ask", &"life_grime"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	Dossier.bare.clear()


## A new world: somebody else's car at every third charger.
func _plug_some_in() -> void:
	if _state.has("evs"):
		return
	_state.evs = 1
	var dice := Game.state.rng.stream("carlife")
	for s: Dictionary in sites:
		for p: Dictionary in s.get("posts", []):
			var at := _vec(p.car)
			if dice.randf() < 0.34 and cars.rows.values().all(func(r: Cars.Row) -> bool: return r.at.distance_squared_to(at) > 9.0):
				var r := cars.add("lumen", dice.randi() % 16, at, float(p.car.yaw))
				r.whose = true
				cars._keep(r)
				cars.parked.emit(r)


# ------------------------------------------------------------------------------------------------------ what a car is like
## Host: what is kept with it, to write in.
func _life(r: Cars.Row) -> Dictionary:
	return r.life


## What everybody can see of it.
static func _seen(r: Cars.Row) -> Dictionary:
	var out := {}
	for k: String in ["t", "p", "f", "d", "nospare", "held", "h", "seal", "r"]:
		if r.life.has(k) and typeof(r.life[k]) == TYPE_INT and int(r.life[k]) != 0:
			out[k] = r.life[k]
	if int(r.life.get("p", 0)) == 0 and r.theft.has("vin"):
		out.p = int(r.theft.vin)
	if r.life.has("rack"):             # what the trunk says on a client: src/items/gunrack.gd
		out.rack = (r.life.rack as Array).map(func(g: Dictionary) -> Dictionary: return {"gun": g.gun})
	for k: String in ["m", "b"]:
		if float(r.life.get(k, 0.0)) > 0.04:
			out[k] = snappedf(float(r.life[k]), 0.1)
	return out


## Host: to everybody, if there is anything new.
func tell(r: Cars.Row) -> void:
	_apply(r)
	var now := _seen(r)
	if _shown.get(r.id, {}) == now:
		return
	_shown[r.id] = now
	changed.emit(r)
	for peer: int in players.bodies:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"life", [r.id, now], peer)


func _know(id: int, x: Dictionary) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if r == null:
		_early[id] = x
		return
	r.life = x
	_apply(r)
	changed.emit(r)


static func _apply(r: Cars.Row) -> void:
	var p := int(r.life.get("p", 0))
	if p == GONE or int(r.life.get("h", 0)) != 0:       # off, or turned away
		Dossier.bare[r.id] = true
	else:
		Dossier.bare.erase(r.id)
		if p != 0:
			Dossier.other[r.id] = p
		elif r.theft.has("vin"):
			Dossier.other[r.id] = int(r.theft.vin)
		else:
			Dossier.other.erase(r.id)


func _welcome(peer: int) -> void:
	if not players.bodies.has(peer):
		return
	if peer != Net.my_peer():
		if not Net.is_ready(peer):
			return
		for id: int in _shown:
			if cars.rows.has(id) and not (_shown[id] as Dictionary).is_empty():
				Net.calls.send(&"life", [id, _shown[id]], peer)
		Net.calls.send(&"life_cable", cables, peer)
	_tell_mine(peer)


## A car comes to life close by. The first time, what it was parked with.
func _look_over(r: Cars.Row) -> void:
	if _early.has(r.id):
		_know(r.id, _early[r.id])
		_early.erase(r.id)
	if not Net.is_host() or r.car == null or r.life.has("old"):
		return
	r.life.old = 1
	if r.kept.is_empty() and not bool(r.keep) and not Models.pedal(r.model):
		var share: Array = Table.of("fuel").new
		r.car.fuel_l = r.car.fuel_tank * lerpf(float(share[0]), float(share[1]), Table.chance(r.id, "fuel"))
	if not Models.bare(r.model):
		if Table.chance(r.id, "spare") > float(Table.of("tires").spare):
			r.life.nospare = 1
		if r.trip == null and r.owner >= 0 and r.used < 0.0 and Table.chance(r.id, "battery") < float(Table.of("battery").old) and not Table.electric(r.model):
			r.car.damage.battery = 0.02
	if Table.chance(r.id, "tint") < 0.1 and not Models.bare(r.model) and not Models.row(r.model).shape.has("police"):
		r.life.t = 1 + int(Table.chance(r.id, "how dark") * 1.7)
	tell(r)


## 0 .. 1 of what somebody sees of whoever sits in there.
static func through(r: Cars.Row) -> float:
	if r == null or Models.bare(r.model):
		return 1.0
	return float(Table.tint(int(r.life.get("t", 0))).light) if r.windows & 1 == 0 else 1.0


## Can the plate be read?
static func legible(r: Cars.Row) -> bool:
	return r != null and not Dossier.bare.has(r.id) and float(r.life.get("m", 0.0)) < float(Table.of("plates").dirt)


static func bloody(r: Cars.Row) -> bool:
	return float(r.life.get("b", 0.0)) > float(Table.of("wash").shows)


## Is something in there that shouldn't be? For an officer who searches it.
static func hides(r: Cars.Row) -> bool:
	return int((r.life.get("glove", {}) as Dictionary).get("plate", 0)) != 0


static func share(r: Cars.Row) -> float:
	return clampf(r.car.fuel_l / maxf(r.car.fuel_tank, 1.0), 0.0, 1.0) if r.car != null else clampf(float(r.kept.get("fuel", 32.0)) / 50.0, 0.0, 1.0)


# ------------------------------------------------------------------------------------------------- what hands find to do
## Where somebody stands: {do (Do or -1), key, car, text, at, s (0: at a press)} or {}. The same on every machine.
func offer(b: Body) -> Dictionary:
	var had: Array = _offers.get(b, [])
	var now := Engine.get_physics_frames()
	if not had.is_empty() and int(had[0]) == now and (had[1] as Vector3) == b.at():
		return had[2]
	var out := _find(b)
	_offers[b] = [now, b.at(), out]
	if _offers.size() > 40:
		_offers.clear()
	return out


func _find(b: Body) -> Dictionary:
	if b.mode != Body.Mode.GROUND or b.stun > 0.0 or b.aiming:
		return {}
	var at := b.at()
	var can: Variant = _can(b)
	if b.holds != 0 and can == null:
		return {}
	if b.holds == 0:
		var s := _at_site(at)
		if not s.is_empty():
			return s
	var low := b.stance == Body.Stance.CROUCH
	var best := [1.05, {}]             # a lambda can only write into what it was given
	for r: Cars.Row in cars.near_:
		if r.at.distance_squared_to(at) > 22.0 or r.trip != null or r.npc or r.vel.length() > 0.4 or r.car == null:
			continue
		var bike := Models.open(r.model)
		if Models.trailer(r.model):
			continue
		if Basis(r.q).y.y < 0.6 and not bike:
			continue
		var xf := r.xf()
		var out := b.at()
		var try := func(what: int, p: Vector3, text: String, s: float) -> void:
			var q := xf * p
			var d := Vector2(q.x - out.x, q.z - out.z).length()
			if d < float(best[0]) and absf(q.y - out.y) < 1.7:
				best[0] = d
				best[1] = {"do": what, "car": r.id, "text": text, "at": q, "s": s}
		if can != null:
			if not Models.pedal(r.model) and not Table.electric(r.model):
				if int(can.gas) > 0 and not low:
					try.call(Do.POUR, Table.filler(r.model), "POUR IT IN THE TANK", 2.5)
				elif low and float(can.gas) * 0.25 < float(Table.of("siphon").can) - 1.0 and not r.riders.has(0):
					try.call(Do.SIPHON, Table.filler(r.model), "SIPHON THE TANK", float(Table.of("siphon").s))
			continue
		var flats := int(r.life.get("f", 0))
		if flats != 0:
			for i in 4:
				if flats >> i & 1:
					var w: Node3D = r.car.wheels[i]
					var ok := bike or int(r.life.get("nospare", 0)) == 0
					try.call(Do.WHEEL + i, Vector3(w.position.x * 1.15, 0.0, w.position.z), ("PATCH THE TIRE" if bike else "PUT THE SPARE ON") if ok else "FLAT, AND NO SPARE", float(Table.of("tires").change) if ok else 0.0)
		if int(r.life.get("d", 0)) != 0:
			var from := _helper(r)
			var own := int(_pocket_of(b).get("boosters", 0)) > 0
			try.call(Do.JUMP, Table.nose(r.model), "JUMP IT FROM THE %s" % String(Models.row(from.model).name).to_upper() if from != null else ("JUMP IT WITH THE BOOSTER" if own else "DEAD BATTERY: BRING ANOTHER CAR UP CLOSE"), float(Table.of("battery").jump) if from != null or own else 0.0)
		if low and not Models.pedal(r.model) and not Models.row(r.model).shape.has("police"):
			var mine := int(_pocket_of(b).get("plate", 0))
			var bare := int(r.life.get("p", 0)) == GONE
			var away := int(r.life.get("h", 0)) != 0 and not bare
			if mine != 0 or not bare:
				try.call(Do.PLATE, Table.tail(r.model), "TURN THE PLATE BACK" if away else "PUT THE PLATE ON" if bare else ("SWAP THE PLATES" if mine != 0 else "TAKE THE PLATE"), float(Table.of("plates").s))
	return best[1] if not (best[1] as Dictionary).is_empty() else cars.towing.offer(b)


## Down on their knees for it?
func low(what: int) -> bool:
	return what in [Do.WHEEL, Do.WHEEL1, Do.WHEEL2, Do.WHEEL3, Do.PLATE, Do.SIPHON]


## The same job, while hands are on it: {text, at, s} or {} when there is nothing left to do or it drove off.
func at_work(b: Body, what: int, id: int) -> Dictionary:
	var r: Cars.Row = cars.rows.get(id)
	if r == null or r.car == null or r.vel.length() > 0.6:
		return {}
	if what >= Cars.Towing.Do.HITCH:
		return cars.towing.at_work(b, what, id)
	var p := Vector3.ZERO
	var s := 0.0
	var text := ""
	match what:
		Do.WHEEL, Do.WHEEL1, Do.WHEEL2, Do.WHEEL3:
			if int(r.life.get("f", 0)) >> what & 1 == 0:
				return {}
			p = r.car.wheels[what].position
			s = float(Table.of("tires").change)
			text = "PATCHING IT" if Models.bare(r.model) else "CHANGING THE WHEEL"
		Do.JUMP:
			p = Table.nose(r.model)
			s = float(Table.of("battery").jump)
			text = "JUMPING IT"
		Do.PLATE:
			p = Table.tail(r.model)
			s = float(Table.of("plates").s)
			text = "WORKING ON THE SCREWS"
		Do.SIPHON, Do.POUR:
			if b.holds == 0:
				return {}
			p = Table.filler(r.model)
			s = float(Table.of("siphon").s) if what == Do.SIPHON else 2.5
			text = "SIPHONING" if what == Do.SIPHON else "POURING"
		_:
			return {}
	var at := r.xf() * p
	return {"text": text, "at": at, "s": s} if Vector2(at.x - b.at().x, at.z - b.at().z).length() < 1.9 else {}


## At a pump, a charger. Desks are boards.
func _at_site(at: Vector3) -> Dictionary:
	for i in sites.size():
		var s: Dictionary = sites[i]
		if at.x < float(s.x0) - 2.0 or at.x > float(s.x1) + 2.0 or at.z < float(s.z0) - 2.0 or at.z > float(s.z1) + 2.0:
			continue
		if s.kind == "gas" or s.kind == "dock":
			for k in (s.pumps as Array).size():
				var p := _vec(s.pumps[k])
				if Vector2(p.x - at.x, p.z - at.z).length() > 1.15:
					continue
				var out := {"do": -1, "key": "pump %d %d" % [i, k], "car": 0, "at": p + Vector3.UP * 1.15 + Basis(Vector3.UP, float(s.pumps[k].yaw)) * Vector3(0, 0, -0.5), "s": 0.0}
				var mine := pumping if not pumping.is_empty() else {}
				if not mine.is_empty() and bool(mine.on):
					out.text = "STOP AT $%.2f" % float(mine.sum)
				elif not mine.is_empty():
					out.text = "PAY $%d" % ceili(float(mine.sum))
				else:
					var r := thirsty(p, s.kind == "dock")
					if r == null:
						continue
					out.car = r.id
					out.text = "FILL UP THE %s" % String(Models.row(r.model).name).to_upper()
				return out
		elif s.kind == "charge":
			for k in (s.posts as Array).size():
				var p := _vec(s.posts[k])
				if Vector2(p.x - at.x, p.z - at.z).length() > 1.1:
					continue
				var out := {"do": -1, "key": "plug %d %d" % [i, k], "car": 0, "at": _vec(s.posts[k].screen) + Vector3.UP * 1.3, "s": 0.0}
				if broken(i, k):
					out.text = "OUT OF ORDER"
					out.key = ""
					return out
				var on := plugged(i, k)
				if on != 0:
					out.text = "UNPLUG AT %d%%, $%.2f" % [roundi(share(cars.rows[on]) * 100.0) if cars.rows.has(on) else 0, float(cables[on][2])]
					out.car = on
					return out
				var r := _stands(_vec(s.posts[k].car))
				if r == null:
					continue
				if not r.model in Models.rows or not Models.row(r.model).has("electric"):
					out.text = "THAT ONE RUNS ON GAS"
					out.key = ""
				else:
					out.text = "PLUG IT IN, $%.2f A KWH" % float(Table.of("fuel").power)
					out.car = r.id
				return out
	return {}


static func _vec(d: Dictionary) -> Vector3:
	return Vector3(float(d.x), float(d.y), float(d.z))


## The car the hose reaches.
func thirsty(p: Vector3, afloat: bool = false) -> Cars.Row:
	var best: Cars.Row = null
	var least := float(Table.of("fuel").dock if afloat else Table.of("fuel").near)
	for r: Cars.Row in cars.near_:
		if r.trip != null or r.npc or r.vel.length() > 0.4 or Models.pedal(r.model) or Table.electric(r.model) or Models.boat(r.model) != afloat:
			continue
		if afloat and (float(Models.row(r.model).boat.hp) <= 0.0 or r.car != null and r.car.fuel_l > r.car.fuel_tank - 0.5):
			continue                   # the hose is long: the next one, if this one is full
		var d := r.at.distance_to(p)
		if d < least:
			least = d
			best = r
	return best


func _stands(p: Vector3) -> Cars.Row:
	for r: Cars.Row in cars.near_:
		if r.trip == null and Vector2(r.at.x - p.x, r.at.z - p.z).length() < 2.0 and r.vel.length() < 0.4 and not Models.bare(r.model):
			return r
	return null


## Chargers are out of order for some hours, then others are.
func broken(site: int, post: int) -> bool:
	var c: Dictionary = Table.of("charge")
	return Table.chance(site * 64 + post + int(Clock.game_s / 3600.0 / float(c.hours)) * 4096, "broken") < float(c.broken)


func plugged(site: int, post: int) -> int:
	for id: int in cables:
		if int(cables[id][0]) == site and int(cables[id][1]) == post:
			return id
	return 0


## Another car with its engine on, near enough for cables.
func _helper(r: Cars.Row) -> Cars.Row:
	for o: Cars.Row in cars.near_:
		if o != r and o.trip == null and not Models.bare(o.model) and o.look.size() > 16 and o.look[16] & Cars.F.RUNNING and o.at.distance_to(r.at) < float(Table.of("battery").near) and o.vel.length() < 0.5:
			return o
	return null


## The jerrycan in their hands: {bag, gas (quarter liters)} or null.
func _can(b: Body) -> Variant:
	if b.holds == 0 or loads == null or loads.bags.kind_of(b.holds - 1) != "jerrycan":
		return null
	return {"n": b.holds - 1, "gas": Bags.count(loads.bags.stacks.get(b.holds - 1, []), "gas")}


func _pocket_of(b: Body) -> Dictionary:
	if Net.is_host():
		return pocket_of(_peer(b))
	return pocket if b == players.mine() else {}


func pocket_of(peer: int) -> Dictionary:
	return (_state.pockets as Dictionary).get_or_add(Wallet.key_of(peer), {}) if _state.has("pockets") and peer != 0 else {}


func _peer(b: Body) -> int:
	return int(players.bodies.find_key(b)) if players.bodies.values().has(b) else 0


# ------------------------------------------------------------------------------------------------------- what hands did
## A press, on every machine; only the host does something.
func press(b: Body, o: Dictionary) -> void:
	if not Net.is_host() or b.again or String(o.get("key", "")) == "":
		return
	var peer := _peer(b)
	var x := String(o.key).split(" ")
	if x[0] == "pump":
		_pump(peer, int(x[1]), int(x[2]), int(o.car))
	else:
		_plug(peer, int(x[1]), int(x[2]), int(o.car))


## Held on to the end.
func done(b: Body, what: int, id: int) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if not Net.is_host() or b.again or r == null:
		return
	var peer := _peer(b)
	var who := Players.id_of(peer)
	var others := peer != 0 and not _theirs(peer, r)
	if what >= Cars.Towing.Do.HITCH:
		if cars.towing.done(b, what, id) and others and (r.owner >= 0 or r.whose) and minds != null:
			minds.deed("tampering", who, b.at())
		return
	match what:
		Do.WHEEL, Do.WHEEL1, Do.WHEEL2, Do.WHEEL3:
			if not Models.bare(r.model):
				if int(r.life.get("nospare", 0)) != 0:
					return
				r.life.nospare = 1
			_mend(r, what)
			note(peer, "GOOD AS NEW")
		Do.JUMP:
			if _helper(r) == null:
				var p := pocket_of(peer)
				if int(p.get("boosters", 0)) <= 0:
					return
				p.boosters = int(p.boosters) - 1
				_tell_mine(peer)
			_charge_up(r)
			note(peer, "THERE'S LIFE IN IT. LET IT RUN A WHILE")
		Do.PLATE:
			_swap(peer, r)
			if others and minds != null:
				minds.deed("tampering", who, b.at())
		Do.SIPHON:
			var bag: RefCounted = loads.number(b.holds - 1)
			if bag == null:
				return
			var has_ := fuel_of(r)
			var room: int = Bags.room_for("jerrycan", bag.rec.stacks, "gas")
			var n := mini(room, floori(minf(has_, 5.0) * 4.0))
			if n <= 0:
				note(peer, "DRY")
				return
			loads.bags.put_in(bag, "gas", n)
			fill(r, -n * 0.25)
			if others and minds != null:
				minds.deed("tampering", who, b.at())
			note(peer, "%s OUT OF IT" % Table.amount(n * 0.25))
		Do.POUR:
			var bag: RefCounted = loads.number(b.holds - 1)
			if bag == null:
				return
			var list: Array = bag.rec.stacks
			var had: int = Bags.count(list, "gas")
			var n := mini(had, 24)
			for s: Array in list:
				if s[0] == "gas":
					s[1] = int(s[1]) - n
			for k in range(list.size() - 1, -1, -1):
				if int(list[k][1]) <= 0:
					list.remove_at(k)
			loads.bags.weigh(bag)
			fill(r, n * 0.25)
			note(peer, "%s IN" % Table.amount(n * 0.25))
	cars._keep(r)


func _theirs(peer: int, r: Cars.Row) -> bool:
	return String(r.theft.get("mine", "")) == Wallet.key_of(peer) or (players.bodies[peer] as Body).keys.has(r.id) or r.used >= 0.0 and r.owner < 0


## The plate on it goes into the pocket, what was in the pocket on it.
func _swap(peer: int, r: Cars.Row) -> void:
	if int(r.life.get("h", 0)) != 0:
		r.life.erase("h")
		if int(r.life.get("p", 0)) != GONE:
			tell(r)
			return
	var p := pocket_of(peer)
	var had := int(p.get("plate", 0))
	var was := int(r.life.get("p", 0))
	var first := int(r.theft.get("vin", r.id)) & 0xffffff
	var off := 0 if was == GONE else (was if was != 0 else first)
	if had == 0 and off == 0:
		return
	r.life.p = had if had != 0 else GONE
	if had == first:                   # its own again
		r.life.erase("p")
	p.plate = off
	if off != 0 and r.owner >= 0 and not r.life.has("missed"):      # somebody will want that back
		var h: Array = Table.of("plates").missed
		r.life.missed = [Clock.game_s + lerpf(float(h[0]), float(h[1]), Table.chance(r.id, "missed")) * 3600.0, off]
	tell(r)
	_tell_mine(peer)
	note(peer, ("IT IS %s NOW" % Dossier.plate(r.id)) if had != 0 else "%s, IN YOUR JACKET" % Dossier.plate_of(off))
	Events.post(&"plate_changed", [r.id, peer])


## Host: air in it again.
func _mend(r: Cars.Row, wheel: int) -> void:
	if r.car != null and not r.far:
		var w := r.car.wheels[wheel]
		w.fix_damage()
		w.psi_cold = maxf(w.psi_cold, 28.0)
		w.update_pressure()
		r.car.wake()
	r.life.f = int(r.life.get("f", 0)) & ~(1 << wheel)
	tell(r)


func _charge_up(r: Cars.Row) -> void:
	if r.car != null and not r.far:
		r.car.damage.battery = maxf(r.car.damage.battery, 0.5)
		r.car.damage._broken_told.erase("battery")
		r.car.drivetrain.no_start = false
	elif r.kept.has("damage"):
		r.kept.damage.battery = 0.5
	r.life.d = 0
	tell(r)


## Host. Liters into (or out of) a tank, wherever its driver sits.
func fill(r: Cars.Row, liters: float) -> void:
	if r.far:
		Net.calls.send(&"life_fill", [r.id, liters], int(r.riders.get(0, 0)))
	else:
		_pour_in(r.id, liters)


func _pour_in(id: int, liters: float) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if r == null:
		return
	if r.car != null:
		r.car.fuel_l = clampf(r.car.fuel_l + liters, 0.0, r.car.fuel_tank)
		r.car.drivetrain.fuel_out = r.car.fuel_l <= 0.0
		_warned.erase(id)
	elif r.kept.has("fuel"):
		r.kept.fuel = maxf(float(r.kept.fuel) + liters, 0.0)


static func fuel_of(r: Cars.Row) -> float:
	return r.car.fuel_l if r.car != null else float(r.kept.get("fuel", 32.0))


func note(peer: int, text: String) -> void:
	if peer != 0:
		Net.calls.send(&"life_note", text, peer)


func _tell_mine(peer: int) -> void:
	Net.calls.send(&"life_mine", pocket_of(peer).duplicate(), peer)


# ------------------------------------------------------------------------------------------------------- gas and electricity
func _pump(peer: int, site: int, k: int, id: int) -> void:
	var h: Dictionary = hoses.get(peer, {})
	if not h.is_empty():
		if bool(h.on):
			h.on = false
		else:
			_settle(peer)
			return
	elif id != 0:
		hoses[peer] = {"site": site, "pump": k, "car": id, "l": 0.0, "on": true, "at": (cars.rows[id] as Cars.Row).at}
	_tell_pump(peer)


func _sum(peer: int) -> float:
	return Table.dollars(float(hoses[peer].l)) * (float(Table.of("fuel").marina) if sites[int(hoses[peer].site)].kind == "dock" else 1.0) if hoses.has(peer) else 0.0


## Host: pays for what is on the pump. false: that was too much for them.
func _settle(peer: int) -> bool:
	var sum := ceili(_sum(peer))
	if not Wallet.pay(peer, sum, &"gas"):
		note(peer, "THAT'S $%d. YOU HAVE $%d" % [sum, Wallet.has(peer)])
		return false
	if sum > 0:
		note(peer, "PAID $%d" % sum)
	hoses.erase(peer)
	_tell_pump(peer)
	return true


func _tell_pump(peer: int) -> void:
	var h: Dictionary = hoses.get(peer, {})
	Net.calls.send(&"life_pump", {"l": h.l, "sum": _sum(peer), "on": h.on, "site": h.site, "pump": h.pump, "car": h.car} if not h.is_empty() else {}, peer)


func _run_pumps(dt: float) -> void:
	for peer: int in hoses.keys():
		var h: Dictionary = hoses[peer]
		var r: Cars.Row = cars.rows.get(int(h.car))
		var b: Body = players.bodies[peer]
		var p := _vec(sites[int(h.site)].pumps[int(h.pump)])
		var left := r == null or r.at.distance_to(h.at) > 1.2
		if bool(h.on):
			if left or r.riders.has(0) or b.at().distance_to(p) > 9.0:
				h.on = false
			else:
				var more := minf(float(Table.of("fuel").pump) * dt, (r.car.fuel_tank - r.car.fuel_l) if r.car != null else 0.0)
				h.l = float(h.l) + more
				fill(r, more)
				if more <= 0.001:
					h.on = false       # it clicks off by itself
			_tell_pump(peer)
		elif float(h.l) < 0.05:
			hoses.erase(peer)
			_tell_pump(peer)
		elif b.at().distance_to(p) > 34.0 or left and b.at().distance_to(p) > 16.0 and b.mode == Body.Mode.RIDE:
			_ran_off(peer, h, r)


## Off without paying. Whoever sits in the booth wrote down what could be read.
func _ran_off(peer: int, h: Dictionary, r: Cars.Row) -> void:
	var sum := _sum(peer)
	hoses.erase(peer)
	_tell_pump(peer)
	if sum < float(Table.of("fuel").runs):
		return
	var s: Dictionary = sites[int(h.site)]
	var at := _vec(s.pumps[int(h.pump)])
	note(peer, "YOU NEVER PAID THAT $%d" % ceili(sum))
	if minds != null:
		minds.deed("gas_theft", Players.id_of(peer), at)
	report("gas_theft", at, r, 6.0)


## Host: somebody rings the police about a car.
func report(what: String, at: Vector3, r: Cars.Row, after: float) -> void:
	if r == null:
		return
	var crime := {"what": what, "who": "", "desc": {}, "car": {"model": r.model, "color": r.color}, "plates": [Dossier.plate(r.id)] if legible(r) else [], "by_ear": false,
		"x": at.x, "y": at.y, "z": at.z, "at": Clock.game_s, "sure": 0.7, "case": 0, "witness": 0, "by": 0}
	get_tree().create_timer(after).timeout.connect(func() -> void:
		if is_inside_tree():
			Events.post(&"crime_reported", [crime]))


func _plug(peer: int, site: int, k: int, id: int) -> void:
	var on := plugged(site, k)
	if on != 0:
		_unplug(on)
	elif id != 0 and not cables.has(id):
		cables[id] = [site, k, 0.0, peer]
		Net.calls.send(&"life_cable", cables)


## It is paid by what went in, to the dollar.
func _unplug(id: int) -> void:
	var c: Array = cables[id]
	cables.erase(id)
	Net.calls.send(&"life_cable", cables)
	var peer := int(c[3])
	if players.bodies.has(peer):
		var sum := mini(ceili(float(c[2])), Wallet.has(peer))
		if sum > 0:
			Wallet.pay(peer, sum, &"power")
		note(peer, "CHARGED TO %d%%, $%d" % [roundi(share(cars.rows[id]) * 100.0) if cars.rows.has(id) else 0, sum])


func _run_cables(dt: float) -> void:
	if cables.is_empty():
		return
	var c: Dictionary = Table.of("charge")
	for id: int in cables.keys():
		var r: Cars.Row = cars.rows.get(id)
		var x: Array = cables[id]
		var post: Dictionary = sites[int(x[0])].posts[int(x[1])]
		if r == null or Vector2(r.at.x - float(post.car.x), r.at.z - float(post.car.z)).length() > 2.6 or not players.bodies.has(int(x[3])):
			_unplug(id)
			continue
		var had := share(r)
		var tank: float = r.car.fuel_tank if r.car != null else 60.0
		var rate := float(c.rate) * (1.0 if had < float(c.slow) else maxf((1.0 - had) / (1.0 - float(c.slow)), 0.12))
		var more := minf(rate * tank * dt, tank * (1.0 - had))
		if more < 0.001 or float(x[2]) >= Wallet.has(int(x[3])):
			_unplug(id)
			continue
		fill(r, more)
		x[2] = float(x[2]) + Table.dollars(more, true)
	if Clock.tick_count % 30 < EVERY:
		Net.calls.send(&"life_cable", cables)


# --------------------------------------------------------------------------------------------------- a list to pick from
## Host: what there is to buy or do where they are: {title, list}
func _offers_to(peer: int) -> Dictionary:
	var b: Body = players.bodies[peer]
	if b.health <= 0.0:
		return {}
	var at := b.at()
	if b.mode == Body.Mode.RIDE and b.way_t >= 1.0 and not b.way_high:
		var r: Cars.Row = cars.rows.get(b.ride)
		if r == null:
			return {}
		if _open.has(peer) and b.spot < 2 and not Models.bare(r.model):
			return _inside(peer, r)
		var s := bay_of(r)
		return _wash_list(r) if not s.is_empty() and r.vel.length() < 1.5 and b.spot == 0 and not r.life.has("washing") else {}
	_open.erase(peer)
	if b.mode != Body.Mode.GROUND or b.holds != 0:
		return {}
	for i in sites.size():
		var s: Dictionary = sites[i]
		if not s.has("desk") or _vec(s.desk).distance_squared_to(at) > DESK * DESK:
			continue
		match String(s.kind):
			"gas":
				var out: Array = []
				if hoses.has(peer) and float(hoses[peer].l) > 0.05:
					out.append(["pay", "PAY FOR THE GAS, $%d" % ceili(_sum(peer))])
				var full := roundi(Table.dollars(float(Table.of("siphon").can)) + 14.0)
				out.append(["can", "A FULL JERRYCAN, $%d" % full])
				var r := _parked_by(peer, s)
				if r != null and int(r.life.get("nospare", 0)) != 0:
					out.append(["spare", "A SPARE FOR THE %s, $%d" % [String(Models.row(r.model).name).to_upper(), int(Table.of("tires").new)]])
				out.append(["booster", "A JUMP BOOSTER, $%d" % int(Table.of("battery").pack)])
				return {"title": s.brand, "list": out}
			"wash":
				return {"title": s.brand, "list": [["", "DRIVE INTO THE TUNNEL AND PICK FROM THERE"]]}
			"impound":
				return impound.offers(peer, i) if impound != null else {}
	return {}


## What they came in: the closest car at the station that a player drove last.
func _parked_by(peer: int, s: Dictionary) -> Cars.Row:
	var best: Cars.Row = null
	var least := 40.0
	for r: Cars.Row in cars.near_:
		if r.used < 0.0 or r.trip != null or Models.bare(r.model) or r.at.x < float(s.x0) - 14.0 or r.at.x > float(s.x1) + 14.0 or r.at.z < float(s.z0) - 5.0 or r.at.z > float(s.z1) + 5.0:
			continue
		var d := r.at.distance_to((players.bodies[peer] as Body).at())
		if d < least:
			least = d
			best = r
	return best


## The tunnel it stands in, or {}.
func bay_of(r: Cars.Row) -> Dictionary:
	for s: Dictionary in sites:
		if s.kind == "wash" and Vector2(r.at.x - float(s.bay.x), r.at.z - float(s.bay.z)).length() < float(s.long) * 0.45:
			return s
	return {}


func _wash_list(r: Cars.Row) -> Dictionary:
	var out: Array = [["wash", "WASH IT, $%d" % int(Table.of("wash").price)]]
	if not Models.bare(r.model):
		for i in (Table.of("tint") as Array).size():
			if i != int(r.life.get("t", 0)):
				out.append(["tint%d" % i, "%s, $%d" % [Table.tint(i).name, int(Table.tint(i).price)]])
	return {"title": "CAR WASH", "list": out}


## What can be put where, and what lies there: the glovebox, and what sticks behind the visor.
func _inside(peer: int, r: Cars.Row) -> Dictionary:
	var where := String(_open[peer])
	var row: Dictionary = Table.of("stash")[where]
	var has_: Dictionary = r.life.get(where, {})
	var b: Body = players.bodies[peer]
	var out: Array = []
	if int(has_.get("cash", 0)) > 0:
		out.append(["cash_out", "TAKE THE $%d" % int(has_.cash)])
	var sum := mini(mini(Wallet.has(peer), int(row.cash) - int(has_.get("cash", 0))), 200 if where == "glove" else 100)
	if sum > 0:
		out.append(["cash_in", "PUT $%d IN" % sum])
	if where == "glove":
		if has_.has("gun"):
			out.append(["gun_out", "TAKE THE %s" % String(Body.Arms.Guns.row(String(has_.gun.gun)).name)])
		elif _small_gun(b) > 0:
			out.append(["gun_in", "PUT THE %s IN" % String(Body.Arms.Guns.row(String(b.arms.carried[_small_gun(b)].gun)).name)])
		if int(has_.get("plate", 0)) != 0:
			out.append(["plate_out", "TAKE THE PLATE %s" % Dossier.plate_of(int(has_.plate))])
		elif int(pocket_of(peer).get("plate", 0)) != 0:
			out.append(["plate_in", "HIDE THE PLATE IN THERE"])
	out.append(["shut", "SHUT IT" if where == "visor" else "SHUT IT, LOOK BEHIND THE VISOR"])
	return {"title": String(row.name) + ("" if not has_.is_empty() else ": EMPTY"), "list": out.slice(0, 5)}


static func _small_gun(b: Body) -> int:
	for i in range(1, b.arms.carried.size()):
		if b.arms.one_handed(i):
			return i
	return 0


func ask(what: String) -> void:
	Net.calls.send(&"life_ask", what)


func _asked(peer: int, x: Variant) -> void:
	if not Net.is_host() or not x is String or not players.bodies.has(peer):
		return
	var what := String(x)
	var b: Body = players.bodies[peer]
	var r: Cars.Row = cars.rows.get(b.ride) if b.mode == Body.Mode.RIDE else null
	if what == "stash":
		if r != null and b.spot < 2 and not Models.bare(r.model):
			if _open.has(peer):
				_open.erase(peer)
			else:
				_open[peer] = "glove"
				_find_in(r)
		_show(peer)
		return
	if what == "help":
		_help(peer, r)
		return
	if what == "flip":
		_flip(peer, b, r)
		return
	if what.begins_with("radio"):      # whoever sits in it may turn the dial
		if r != null:
			r.life.r = clampi(int(what.trim_prefix("radio")), -1, 64)
			tell(r)
			cars._keep(r)
		return
	var list: Array = _offers_to(peer).get("list", [])
	if not list.any(func(o: Array) -> bool: return o[0] == what):
		return
	match what:
		"pay": _settle(peer)
		"can":
			var sum := roundi(Table.dollars(float(Table.of("siphon").can)) + 14.0)
			var l: RefCounted = loads.make("jerrycan", b.at() + b.forward() * 0.7 + Vector3.UP * 0.05, b.yaw) if Wallet.has(peer) >= sum and loads != null else null
			if l != null and Wallet.pay(peer, sum, &"gas"):
				loads.bags.put_in(l, "gas", int(float(Table.of("siphon").can) * 4.0))
			else:
				note(peer, "THAT'S $%d" % sum)
		"spare":
			var car := _parked_by(peer, _site_at(b.at()))
			if car != null and _pays(peer, int(Table.of("tires").new)):
				car.life.erase("nospare")
				tell(car)
				note(peer, "IT'S IN THE TRUNK")
		"booster":
			if _pays(peer, int(Table.of("battery").pack)):
				var p := pocket_of(peer)
				p.boosters = int(p.get("boosters", 0)) + int(Table.of("battery").uses)
				_tell_mine(peer)
				note(peer, "GOOD FOR %d STARTS" % int(p.boosters))
		"wash":
			if r != null and _pays(peer, int(Table.of("wash").price)):
				r.life.washing = Clock.play_s + float(Table.of("wash").s)
				note(peer, "SIT TIGHT")
		"cash_out", "cash_in", "gun_out", "gun_in", "plate_out", "plate_in", "shut":
			if r != null:
				_stash(peer, b, r, what)
		_:
			if what.begins_with("tint") and r != null and _pays(peer, int(Table.tint(int(what.trim_prefix("tint"))).price)):
				r.life.t = int(what.trim_prefix("tint"))
				tell(r)
				note(peer, "%s, ALL ROUND" % Table.tint(int(r.life.t)).name)
			elif impound != null and what.begins_with("get"):
				impound.pay(peer, int(what.trim_prefix("get")))
	if r != null:
		cars._keep(r)
	_show(peer)


## From the driver's seat: the plates turn away, or back. An officer who sees that has seen enough.
func _flip(peer: int, b: Body, r: Cars.Row) -> void:
	if r == null or b.spot != 0 or b.way_t < 1.0 or b.gear & Gear.FLIPPER == 0 or not flips(r) or Clock.play_s < float(_flips.get(r.id, 0.0)):
		return
	_flips[r.id] = Clock.play_s + float(Gear.row("flipper").s)
	if int(r.life.get("h", 0)) != 0:
		r.life.erase("h")
	else:
		r.life.h = 1
	tell(r)
	cars._keep(r)
	if police != null and int(r.life.get("h", 0)) != 0:
		for u: RefCounted in police.units:
			if u.row != null and u.row.at.distance_to(r.at) < WATCHES and (police.combat._wall(u.row.at + Vector3.UP * 1.2, r.at + Vector3.UP * 0.6, [r.car.get_rid()] if r.car != null else []) as Dictionary).is_empty():
				police.stops.flag(r.id, police.now() + 120.0)
				break
	Events.post(&"plate_changed", [r.id, peer])


## Is there a plate on it that could be turned?
static func flips(r: Cars.Row) -> bool:
	return int(r.life.get("p", 0)) != GONE and not Models.pedal(r.model) and not Models.row(r.model).shape.has("police")


func _pays(peer: int, sum: int) -> bool:
	if Wallet.pay(peer, sum, &"car"):
		return true
	note(peer, "THAT'S $%d. YOU HAVE $%d" % [sum, Wallet.has(peer)])
	return false


func _site_at(at: Vector3) -> Dictionary:
	for s: Dictionary in sites:
		if at.x > float(s.x0) - 3.0 and at.x < float(s.x1) + 3.0 and at.z > float(s.z0) - 3.0 and at.z < float(s.z1) + 3.0:
			return s
	return {}


## What its owner keeps in there. Once.
func _find_in(r: Cars.Row) -> void:
	if r.life.has("found"):
		return
	r.life.found = 1
	if r.owner < 0 and not r.whose and r.trip == null and r.used < 0.0:
		return
	for where: String in ["glove", "visor"]:
		var roll := Table.chance(r.id, where) * 100.0
		for f: Array in Table.of("stash").finds:
			roll -= float(f[0])
			if roll < 0.0:
				if f[1] == "cash":
					r.life[where] = {"cash": roundi(lerpf(float(f[2]), float(f[3]), Table.chance(r.id, where + "$"))) if where == "glove" else 5 + int(Table.chance(r.id, "v") * 30.0)}
				break


func _stash(peer: int, b: Body, r: Cars.Row, what: String) -> void:
	var where := String(_open.get(peer, "glove"))
	var in_: Dictionary = r.life.get_or_add(where, {})
	var p := pocket_of(peer)
	match what:
		"cash_out":
			Wallet.change(peer, int(in_.cash), &"stash")
			in_.erase("cash")
			if not _theirs(peer, r) and minds != null:
				minds.deed("car_break_in", Players.id_of(peer), b.at())
		"cash_in":
			var sum := mini(mini(Wallet.has(peer), int(Table.of("stash")[where].cash) - int(in_.get("cash", 0))), 200 if where == "glove" else 100)
			if sum > 0 and Wallet.pay(peer, sum, &"stash"):
				in_.cash = int(in_.get("cash", 0)) + sum
		"gun_out":
			var g: Dictionary = in_.gun
			in_.erase("gun")
			var got: Array = b.arms.take(String(g.gun), int(g.mag), int(g.spare), g.get("kit", PackedByteArray()))
			if not (got[1] as Dictionary).is_empty():
				in_.gun = got[1]
		"gun_in":
			var i := _small_gun(b)
			in_.gun = (b.arms.carried[i] as Dictionary).duplicate()
			b.arms.carried[i] = {}
			if b.arms.cur == i:
				b.arms.cur = 0
		"plate_out":
			p.plate = in_.plate
			in_.erase("plate")
			_tell_mine(peer)
		"plate_in":
			in_.plate = p.plate
			p.plate = 0
			_tell_mine(peer)
		"shut":
			if where == "glove":
				_open[peer] = "visor"
			else:
				_open.erase(peer)
	if in_.is_empty():
		r.life.erase(where)


func _show(peer: int) -> void:
	var now := _offers_to(peer)
	if _sent.get(peer, {}) != now:
		_sent[peer] = now
		Net.calls.send(&"life_board", now, peer)


# ------------------------------------------------------------------------------------------------------------ help on the road
## What is wrong with the car we sit in, that somebody could come out for: "" = nothing.
static func trouble(r: Cars.Row) -> String:
	if r == null or r.car == null or Models.pedal(r.model):
		return ""
	if r.car.fuel_l <= 0.01:
		return "fuel"
	if int(r.life.get("d", 0)) != 0 or r.car.damage.battery < 0.04 and not r.car.drivetrain.running and not Table.electric(r.model):
		return "battery"
	return "flat" if int(r.life.get("f", 0)) != 0 and int(r.life.get("nospare", 0)) != 0 else ""


func _help(peer: int, r: Cars.Row) -> void:
	if r == null or _helps.has(peer) or r.vel.length() > 1.0:
		return
	if police != null and int(police.heat_of(peer)) > 0:
		note(peer, "MOSSBACK: NOT WITH THE POLICE ROUND YOU")
	elif Wallet.has(peer) < 60:
		note(peer, "MOSSBACK: IT'S $60 IN ADVANCE")
	else:
		_helps[peer] = [r.id, HELP]
		note(peer, "MOSSBACK TOWING IS ON THE WAY. $60. STAY WITH IT")


func _run_help(dt: float) -> void:
	for peer: int in _helps.keys():
		var h: Array = _helps[peer]
		var r: Cars.Row = cars.rows.get(int(h[0]))
		if r == null or r.at.distance_to((players.bodies[peer] as Body).at()) > 40.0:
			_helps.erase(peer)
			note(peer, "MOSSBACK FOUND NOBODY THERE")
			continue
		h[1] = float(h[1]) - dt
		if float(h[1]) > 0.0 or not Wallet.pay(peer, 60, &"roadside"):
			continue
		_helps.erase(peer)
		fill(r, 9.0)
		_charge_up(r)
		for i in 4:
			if int(r.life.get("f", 0)) >> i & 1:
				_mend(r, i)
		note(peer, "MOSSBACK CAME BY: %s IN THE TANK, AND A LOOK AT THE REST" % Table.amount(9.0))


# ----------------------------------------------------------------------------------------------------------------- a tick
## How much further a tank has to go on a warm day. EVs feel the cold.
func _thirst(r: Cars.Row) -> float:
	if r.pilot != null or r.npc:
		return 1.0
	return float(Table.of("fuel").burns) / (reach_in(degrees(r.at.y)) if Table.electric(r.model) else 1.0)


## Out there, from the height snow falls down to.
func degrees(y: float) -> float:
	return clampf((float(weather.snow_line) - y) * 0.0065 + 2.0 + 7.0 * float(weather.daylight), -15.0, 30.0) if weather != null else 15.0


## The share of an EV's range that the cold leaves.
static func reach_in(deg: float) -> float:
	var list: Array = Table.of("charge").cold
	for i in range(1, list.size()):
		if deg < float(list[i][0]):
			return lerpf(float(list[i - 1][1]), float(list[i][1]), clampf((deg - float(list[i - 1][0])) / (float(list[i][0]) - float(list[i - 1][0])), 0.0, 1.0))
	return 1.0


func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 4:
		return
	var t0 := Cost.begin()
	var dt := EVERY * Clock.DT
	for i in range(glass.size() - 1, -1, -1):
		glass[i][1] = float(glass[i][1]) - dt
		if float(glass[i][1]) <= 0.0:
			glass.remove_at(i)
	for r: Cars.Row in cars.near_:
		if r.car != null and cars.ours(r) and (not r.car.asleep or r.car.driven):
			_wear(r, dt)
	_low(dt)
	for s: Dictionary in sites:        # those go up and down with the tide
		if s.kind == "dock":
			s.pumps[0].y = Sea.level + float(s.pumps[0].high)
	if Net.is_host() and _state.has("pockets"):
		_run_pumps(dt)
		_run_cables(dt)
		_run_help(dt)
		if Clock.tick_count % 30 < EVERY:
			for peer: int in players.bodies:
				if peer == Net.my_peer() or Net.is_ready(peer):
					_show(peer)
			for r: Cars.Row in cars.near_:
				_mind(r, 1.0)
		if Clock.tick_count % 300 < EVERY:
			_missed()
	Cost.end(&"car_life", t0)


## The machine that does its physics: what it uses, what it drives over, what sticks to it.
func _wear(r: Cars.Row, dt: float) -> void:
	r.car.thirst = _thirst(r)
	var v := r.vel.length()
	if not glass.is_empty() and v > 1.5:
		var t: Array = Table.of("tires").glass
		for g: Array in glass:
			if (g[0] as Vector3).distance_squared_to(r.at) > 16.0:
				continue
			var key := "%s %d" % [g[0], r.id]
			if _cut.has(key):
				continue
			_cut[key] = true
			var i := hash(key) & 3
			if (hash(key + "?") & 0xffff) / 65535.0 < float(t[1]) * 4.0 and r.car.wheels[i].leak <= 0.0:
				r.car.wheels[i].leak = float(Table.of("tires").cuts) * 0.3
	if v > 3.0 and r.trip == null:
		var w: Dictionary = Table.of("wash")
		var dirt := float(w.mud) * v * dt * (1.0 if r.car.surface_under in DIRT else 0.03) * (0.6 + 1.4 * r.car.wetness)
		_grime[r.id] = float(_grime.get(r.id, 0.0)) + dirt
	if float(_grime.get(r.id, 0.0)) > 0.04:
		if Net.is_host():
			_dirtied(Net.my_peer(), [r.id, _grime[r.id]])
		else:
			Net.calls.send(&"life_grime", [r.id, _grime[r.id]])
		_grime.erase(r.id)


func _dirtied(from: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 2 or not Net.is_host():
		return
	var r: Cars.Row = cars.rows.get(x[0])
	if r == null or from != Net.my_peer() and int(r.riders.get(0, 0)) != from:
		return
	r.life.m = clampf(float(r.life.get("m", 0.0)) + clampf(float(x[1]), 0.0, 0.1), 0.0, 1.0)


## Host, once a second, a car near somebody.
func _mind(r: Cars.Row, dt: float) -> void:
	if r.car == null or r.trip != null:
		return
	var life := r.life
	if not r.far:
		var f := 0
		for i in 4:
			var w := r.car.wheels[i]
			if (w.flat or w.leak > 0.0 and w.psi_cold < 14.0) and not (r.shape != null and r.shape.part(cars.Dents.Part.WHEEL0 + i) == cars.Dents.Hang.OFF):
				f |= 1 << i
		if f != int(life.get("f", 0)):
			life.f = f
		var c := r.car
		if not Table.electric(r.model) and not Models.bare(r.model):
			if not c.drivetrain.running and c.light_mode > 0:
				c.damage.battery = maxf(c.damage.battery - float(Table.of("battery").drains) * dt * Clock._game_per_tick * Clock.TICK_HZ / 3600.0, 0.0)
				if c.damage.battery < 0.03:
					c.light_mode = 0
				c.damage._electrics_tick(0.001)
			var d := int(c.damage.battery < 0.05 and not c.drivetrain.running)
			if d != int(life.get("d", 0)):
				life.d = d
	if weather != null and float(weather.values.get("rain", 0.0)) > 0.15:
		var off := float(Table.of("wash").rain) * float(weather.values.rain) * dt * (1.0 + r.vel.length() * 0.05)
		for k: String in ["m", "b"]:
			if float(life.get(k, 0.0)) > 0.0:
				life[k] = maxf(float(life[k]) - off * (0.25 if k == "m" else 0.12), 0.0)
	if life.has("washing"):
		if bay_of(r).is_empty() or r.vel.length() > 2.0:
			life.erase("washing")
		elif Clock.play_s > float(life.washing):
			life.erase("washing")
			life.m = 0.0
			life.b = 0.0
			note(int(r.riders.get(0, 0)), "SPOTLESS")
	tell(r)


## Whoever lost a plate goes out to their car at some point, and rings.
func _missed() -> void:
	for r: Cars.Row in cars.rows.values():
		if not r.life.has("missed") or Clock.game_s < float(r.life.missed[0]):
			continue
		var tag := Dossier.plate_of(int(r.life.missed[1]))
		r.life.erase("missed")
		if Dossier.plate(r.id) != tag and police != null:
			for f: RefCounted in police.forces:
				f.book.put_on_file("tampering", 1, {}, {}, [tag], r.at, Clock.game_s)
		cars._keep(r)


## Crumbs of glass where two cars met.
func _crashed(r: Cars.Row, b: PackedByteArray) -> void:
	if b.size() != cars.Dents.BLOW or b[0] != cars.Dents.Kind.CRASH or cars.Dents.speed_of(b) < 7.0:
		return
	var at := r.at
	if glass.size() > 24 or glass.any(func(g: Array) -> bool: return (g[0] as Vector3).distance_to(at) < 4.0):
		return
	at.y -= float(Models.row(r.model).shape.ride)
	_cut["%s %d" % [at, r.id]] = true
	Net.calls.send(&"life_glass", at)


## Our own car runs low: said early, and where there is some.
func _low(_dt: float) -> void:
	var r := cars.mine()
	if r == null or r.car == null or Models.pedal(r.model):
		return
	var s := share(r)
	var warn := float(Table.of("fuel").warn)
	var step := 3 if s <= 0.001 else (2 if s < warn * 0.33 else (1 if s < warn else 0))
	if step <= int(_warned.get(r.id, 0)):
		return
	_warned[r.id] = step
	var ev := Table.electric(r.model)
	var where := nearest("charge" if ev else "gas", r.at)
	var way := ""
	if not where.is_empty():
		way = ": %s, %s" % [where.brand, _way(r.at, Vector3((float(where.x0) + float(where.x1)) * 0.5, 0, (float(where.z0) + float(where.z1)) * 0.5))]
	noted.emit([("BATTERY'S LOW" if ev else "RUNNING LOW ON GAS") + way, ("ALMOST FLAT" if ev else "ON FUMES") + way, "OUT OF CHARGE" if ev else "OUT OF GAS. A CAN OR ROADSIDE HELP GETS IT GOING"][step - 1])


func nearest(kind: String, at: Vector3) -> Dictionary:
	var best := {}
	var least := INF
	for s: Dictionary in sites:
		if s.kind != kind:
			continue
		var d := Vector2((float(s.x0) + float(s.x1)) * 0.5 - at.x, (float(s.z0) + float(s.z1)) * 0.5 - at.z).length()
		if d < least:
			least = d
			best = s
	return best


static func _way(from: Vector3, to: Vector3) -> String:
	var d := to - from
	var m := Vector2(d.x, d.z).length()
	var side: String = ["EAST", "SOUTHEAST", "SOUTH", "SOUTHWEST", "WEST", "NORTHWEST", "NORTH", "NORTHEAST"][posmod(roundi(atan2(d.z, d.x) / (PI * 0.25)), 8)]
	return "%d FT %s" % [roundi(m * 3.281 / 100.0) * 100, side] if m < 320.0 else "%.1f MI %s" % [m / 1609.0, side]


## For a map: the ones that are any use to us just now.
func marks(me: Body) -> Array:
	var r := cars.mine()
	if r == null or r.car == null or Models.pedal(r.model) or share(r) > 0.3 or me == null:
		return []
	return sites.filter(func(s: Dictionary) -> bool: return s.kind == ("charge" if Table.electric(r.model) else "dock" if Models.boat(r.model) else "gas"))
