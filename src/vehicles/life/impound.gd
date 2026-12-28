extends Node
## Where a car may not be left, the ticket, the truck, and the lot it ends up in. Only cars a player drove; host only.
## Out again: pay at the booth (a car with papers in one's own name), or go in and get it.

const Life := preload("res://src/vehicles/life/life.gd")
const Table := preload("res://src/vehicles/life/table.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Doors := preload("res://src/doors/doors.gd")
const Props := preload("res://src/props/props.gd")
const Streets := preload("res://src/roads/streets.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const SPOT := 3.4                  # m round a painted spot that count as in it
const CURB := 2.4                  # m of road along the curb
const WALK := 2.8

var life: Life
var cars: Cars
var doors: Doors
var props: Props
var home := Vector3.INF            # nobody tows from the safehouse
var towed := 0                     # for tests
var _spots: Dictionary = {}        # Vector2i of 16 m -> [Vector2]
var _round: Array = []
var _turn := 0


func setup(p_life: Life, p_doors: Doors, p_props: Props) -> void:
	life = p_life
	life.impound = self
	cars = life.cars
	doors = p_doors
	props = p_props


func _ready() -> void:
	if not Net.is_host():
		return
	for p: Dictionary in life.players.spots.data.get("parking", []):
		var at := Vector2(float(p.x), float(p.z))
		_spots.get_or_add(Vector2i((at / 16.0).floor()), []).append(at)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	life = null
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func _tick(_dt: float) -> void:
	var t0 := Cost.begin()
	var k := posmod(Clock.tick_count - 9, 30)      # a thirtieth of them a tick: once a second for each
	if k == 0:
		_turn += 1                     # once a round: counted by the car, some would never have their turn
		_round = cars.rows.values()
	for n in range(k * _round.size() / 30, (k + 1) * _round.size() / 30):
		var r: Cars.Row = _round[n]
		if cars.rows.get(r.id) != r:
			continue
		if r.life.has("bill"):
			_watch(r)
		elif r.used >= 0.0 and r.trip == null and not r.npc and r.pilot == null:
			look(r)
	Cost.end(&"impound", t0)


## Whoever drove it last, by the name on their money: their car as far as a ticket goes.
func look(r: Cars.Row) -> void:
	if not r.riders.is_empty():
		var peer := int(r.riders.get(0, 0))
		if peer > 0 and life.players.bodies.has(peer):
			r.life.by = Wallet.key_of(peer)
		r.life.erase("wrong")
		return
	if r.vel.length() > 0.3 or r.keep and not r.theft.has("mine") or Models.pedal(r.model):
		return
	var p: Dictionary = Table.of("parking")
	if not r.life.has("wrong"):
		if (_turn + r.id) % 3 != 0:
			return
		var why := wrong(r)
		if why != "":
			r.life.wrong = [why, Clock.game_s, 0]
		return
	var w: Array = r.life.wrong
	var since := Clock.game_s - float(w[1])
	if int(w[2]) == 0 and since > float(p.grace):
		if wrong(r) != w[0]:
			r.life.erase("wrong")
			return
		w[2] = 1
		_ticket(r, String(w[0]))
	elif since > float(p.tow) and alone(r.at) > float(p.alone):
		if wrong(r) == "":
			r.life.erase("wrong")
		else:
			tow(r, String(w[0]))


func alone(at: Vector3) -> float:
	var least := INF
	for b: Body in life.players.bodies.values():
		least = minf(least, b.at().distance_to(at))
	return least


## What is wrong with where it stands: "" or a key of parking.words.
func wrong(r: Cars.Row) -> String:
	if home != Vector3.INF and r.at.distance_to(home) < 40.0:
		return ""
	for s: Dictionary in life.sites:
		if r.at.x > float(s.x0) and r.at.x < float(s.x1) and r.at.z > float(s.z0) and r.at.z < float(s.z1):
			for q: Dictionary in s.get("pumps", []):
				if Vector2(r.at.x - float(q.x), r.at.z - float(q.z)).length() < 4.0:
					return "pump"
			return ""
	var p: Dictionary = Table.of("parking")
	for i: int in props.about(r.at, float(p.hydrant)):
		if String(props.list[i][0]) == "hydrant" and not props.broken(i):
			return "hydrant"
	var here := Vector2(r.at.x, r.at.z)
	var c := Vector2i((here / 16.0).floor())
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for q: Vector2 in _spots.get(c + Vector2i(dx, dz), []):
				if q.distance_to(here) < SPOT:
					return ""
	var g: RefCounted = life.town.graph if life.town != null else null
	if g == null:
		return ""
	var on := Streets.nearest(g, r.at)
	if on.is_empty() or absf((on.at as Vector3).y - r.at.y) > 3.0:
		return ""
	var e: Dictionary = g.edges[int(on.edge)]
	var half := float(e.width) * 0.5
	var off := Vector2((on.at as Vector3).x - r.at.x, (on.at as Vector3).z - r.at.z).length()
	if off < half - CURB:
		return "lane"
	if off > half + WALK:
		return ""
	if off > half + 0.3:
		return "walk"
	for n: int in [int(e.a), int(e.b)]:
		if (g.nodes[n].edges as Array).size() > 2 and Vector2(g.nodes[n].pos.x - r.at.x, g.nodes[n].pos.z - r.at.z).length() < float(p.node) + half:
			return "corner"
	return ""


## Tells whoever drove it, if they are around.
func _say(r: Cars.Row, text: String) -> void:
	for peer: int in life.players.bodies:
		if Wallet.key_of(peer) == String(r.life.get("by", "")):
			life.note(peer, text)


func _ticket(r: Cars.Row, why: String) -> void:
	var fine := int(Table.of("parking").fine)
	var words := String(Table.of("parking").words[why])
	var name_ := String(Models.row(r.model).name).to_upper()
	if r.theft.has("mine"):            # the letter goes to an address
		for peer: int in life.players.bodies:
			if Wallet.key_of(peer) == String(r.theft.mine):
				Wallet.change(peer, -mini(fine, Wallet.has(peer)), &"fine")
		_say(r, "PARKING TICKET FOR YOUR %s, $%d: %s" % [name_, fine, words])
	else:
		_say(r, "THE %s GOT A PARKING TICKET: %s" % [name_, words])


# ------------------------------------------------------------------------------------------------------------- the lot
func lots() -> Array:
	return life.sites.filter(func(s: Dictionary) -> bool: return s.kind == "impound")


func _taken(q: Dictionary) -> bool:
	for r: Cars.Row in cars.rows.values():
		if Vector2(r.at.x - float(q.x), r.at.z - float(q.z)).length() < 2.6:
			return true
	return false


## The truck came by. false: there is no lot for it.
func tow(r: Cars.Row, why: String) -> bool:
	var best := {}
	var least := INF
	for s: Dictionary in lots():
		var d := Vector2(r.at.x - float(s.out.x), r.at.z - float(s.out.z)).length()
		if d < least:
			least = d
			best = s
	if best.is_empty():
		return false
	var spot := {}
	for turn in 2:
		for q: Dictionary in best.cars:
			if not _taken(q):
				spot = q
				break
		if not spot.is_empty():
			break
		if not _make_room(best):
			return false
	if spot.is_empty():
		return false
	r.life.erase("wrong")
	r.life.held = 1
	r.life.bill = [Clock.game_s, best.id]
	r.keep = true
	r.used = Clock.game_s
	r.life.sec = r.sec
	r.sec = r.sec | Lock.LOCKED | Lock.COLD
	cars.put(r, Vector3(float(spot.x), float(spot.y) + float(Models.row(r.model).shape.ride) + 0.05, float(spot.z)), Quaternion(Vector3.UP, float(spot.yaw)))
	cars._keep(r)
	life.tell(r)
	towed += 1
	_say(r, "THE %s WAS TOWED: %s. IT'S AT %s, %s" % [String(Models.row(r.model).name).to_upper(), Table.of("parking").words.get(why, why), best.brand, _where(r, best)])
	Events.post(&"car_towed", [r.id, why])
	return true


func _where(r: Cars.Row, s: Dictionary) -> String:
	for b: int in life.players.bodies:
		if Wallet.key_of(b) == String(r.life.get("by", "")):
			return Life._way((life.players.bodies[b] as Body).at(), Vector3(float(s.out.x), 0, float(s.out.z)))
	return ""


## The one that has stood there longest and nobody can come for is sold off.
func _make_room(s: Dictionary) -> bool:
	var old: Cars.Row = null
	for r: Cars.Row in cars.rows.values():
		if r.life.has("bill") and r.life.bill[1] == s.id and not r.theft.has("mine") and r.riders.is_empty() and (old == null or float(r.life.bill[0]) < float(old.life.bill[0])):
			old = r
	if old == null:
		return false
	cars.remove(old.id)
	return true


func fee(r: Cars.Row) -> int:
	var i: Dictionary = Table.of("impound")
	return int(i.fee) + int(i.day) * mini(int((Clock.game_s - float(r.life.bill[0])) / 86400.0), int(i.keeps))


func _site(id: String) -> Dictionary:
	for s: Dictionary in life.sites:
		if s.id == id:
			return s
	return {}


## One that stands in the lot, until it is through the gate.
func _watch(r: Cars.Row) -> void:
	var s := _site(String(r.life.bill[1]))
	if s.is_empty() or r.at.x < float(s.x0) - 1.0 or r.at.x > float(s.x1) + 1.0 or r.at.z < float(s.z0) - 1.0 or r.at.z > float(s.z1) + 1.0:
		var paid: bool = r.life.has("paid")
		for k: String in ["held", "bill", "paid", "sec"]:
			r.life.erase(k)
		r.keep = r.theft.has("mine")
		r.used = Clock.game_s
		var peer := int(r.riders.get(0, 0))
		if not paid and peer > 0:
			if life.minds != null:
				life.minds.deed("impound_break", Players.id_of(peer), r.at)
			life.report("impound_break", r.at, r, 8.0)
			life.note(peer, "THAT'S NOT HOW ONE GETS A CAR BACK. THEY'RE CALLING IT IN")
		cars._keep(r)
		life.tell(r)
	elif not r.theft.has("mine") and r.riders.is_empty() and Clock.game_s - float(r.life.bill[0]) > float(Table.of("impound").keeps) * 86400.0 and alone(r.at) > 90.0:
		cars.remove(r.id)              # auctioned


## At the booth of site i.
func offers(peer: int, i: int) -> Dictionary:
	var s: Dictionary = life.sites[i]
	var out: Array = []
	var others := 0
	for r: Cars.Row in cars.rows.values():
		if not r.life.has("bill") or r.life.bill[1] != s.id or r.life.has("paid"):
			continue
		if String(r.theft.get("mine", "")) == Wallet.key_of(peer):
			out.append(["get%d" % r.id, "GET THE %s BACK, $%d" % [String(Models.row(r.model).name).to_upper(), fee(r)]])
		elif String(r.life.get("by", "")) == Wallet.key_of(peer):
			others += 1
	if out.is_empty():
		out.append(["", "NO PAPERS, NO CAR" if others > 0 else "NOTHING OF YOURS IN HERE"])
	return {"title": s.brand, "list": out.slice(0, 5)}


func pay(peer: int, id: int) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if r == null or not r.life.has("bill") or String(r.theft.get("mine", "")) != Wallet.key_of(peer) or not life._pays(peer, fee(r)):
		return
	r.life.paid = 1
	r.sec = int(r.life.get("sec", 0)) & ~Lock.LOCKED
	cars._keep(r)
	var g := gate(_site(String(r.life.bill[1])))
	if g >= 0:
		doors.turn_key(g, false)
		doors.let(g, _vec(_site(String(r.life.bill[1])).out))
	life.note(peer, "IT'S IN THERE. THE GATE'S OPEN")


func gate(s: Dictionary) -> int:
	for i in doors.list.size():
		var d := doors.list[i]
		if d.row == Doors.rows["yard_gate"] and d.at.distance_to(_vec(s.gate)) < 5.0:
			return i
	return -1


static func _vec(d: Dictionary) -> Vector3:
	return Vector3(float(d.x), float(d.y), float(d.z))
