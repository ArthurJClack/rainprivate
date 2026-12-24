extends RefCounted
## Pulling somebody over: a patrol car that has nothing better to do comes up behind with its lights on, the driver stops or
## doesn't, an officer walks up to the window, looks, sniffs, and maybe wants to see the trunk. Host only; police.gd owns
## the cars and the officers and asks this while a unit is in its state PULL.

const Streets := preload("res://src/roads/streets.gd")
const Officer := preload("res://src/police/officer.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Senses := preload("res://src/pop/senses.gd")
const Minds := preload("res://src/pop/minds.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const REST := 240.0                # s until the same driver may be stopped again
const GIVE := 13.0                 # s someone has to slow down

enum Phase { FOLLOW, WALK, ASK, SEARCH }

class Stop:
	var peer := 0
	var car := 0
	var why := ""
	var phase := Phase.FOLLOW
	var t := 0.0                   # s in this phase
	var still := 0.0               # s they have stood
	var trail := PackedVector3Array()
	var ask := 0.0
	var looks := false             # the lid is up

var police: Node
var stops := 0                     # for tests
var spared: Dictionary = {}        # peers nobody stops: src/story/intro.gd
var _fast: Dictionary = {}         # peer -> s over the limit in front of an officer
var _rest: Dictionary = {}         # person -> s, police.now(), when they may be stopped again


## A unit on its beat has a driver in sight: is anything wrong with them?
func look(u: RefCounted, peer: int, b: Body, d: float) -> void:
	if spared.has(peer) or b.mode != Body.Mode.RIDE or b.spot != 0 or b.way_t < 1.0 or d > 42.0 or police.now() < float(_rest.get(Players.id_of(peer), 0.0)):
		return
	var r: Cars.Row = police.cars.rows.get(b.ride)
	if r == null or Models.row(r.model).shape.has("police"):
		return
	for other: RefCounted in police.units:
		if other.stop != null and other.stop.car == r.id:
			return                     # somebody else has them already
	var a: Dictionary = u.force.row.stops
	var v := r.vel.length()
	_fast[peer] = float(_fast.get(peer, 0.0)) + 0.2 if v > float(a.speed) and v > _allowed(r) else 0.0
	var why := ""
	if float(_fast[peer]) > 0.7:
		why = "speeding"
	elif police.minds.weather != null and police.minds.weather.dark and v > 4.0 and r.look.size() > 16 and r.look[16] & 3 == 0:
		why = "lights"
	elif police.loads != null and Loads.in_the_open(r.model) and police.loads.manifest.has(r.id) and police.dice.randf() < float(a.curious):
		why = "cargo"
	if why != "":
		begin(u, peer, r, why)


func begin(u: RefCounted, peer: int, r: Cars.Row, why: String) -> void:
	var s := Stop.new()
	s.peer = peer
	s.car = r.id
	s.why = why
	u.stop = s
	stops += 1
	_fast.erase(peer)
	police._go(u, police.S.PULL)
	for p: int in r.riders.values():
		police._note(Players.id_of(p), "pull", 0)


func over(u: RefCounted) -> void:
	if u.stop != null:
		_rest[Players.id_of(u.stop.peer)] = police.now() + REST
	u.stop = null


func run(u: RefCounted, dt: float) -> void:
	var s: Stop = u.stop
	var b: Body = police.players.bodies.get(s.peer) if s != null else null
	var r: Cars.Row = police.cars.rows.get(s.car) if s != null else null
	if b == null or r == null or b.health <= 0.0:
		over(u)
		police._go(u, police.S.BACK)
		return
	s.t += dt
	var v := r.vel.length()
	var at := r.at
	var d: float = at.distance_to(u.row.at)
	var out := b.mode != Body.Mode.RIDE or b.ride != r.id
	if s.phase == Phase.FOLLOW:
		_follow(u, s, r, d, v, dt)
		if u.stop == null:
			return
		if d > 80.0 or s.t > GIVE and v > 7.0 or v > float(u.force.row.stops.flee) or out and b.at().distance_to(at) > 8.0:
			_ran(u, s, b, r)
		return
	if v > 3.5 or out and b.at().distance_to(at) > 10.0:
		_ran(u, s, b, r)
		return
	var o: Officer = _lead(u)
	if o == null:
		return
	match s.phase:
		Phase.WALK:
			var seat: Dictionary = Models.seats(r.model)[0]
			if _at(o, r.xf() * ((seat.out as Vector3) + Vector3(float(seat.side) * 0.1, 0, -0.15))) or s.t > 16.0:
				_to(s, Phase.ASK)
				_face(o, at)
				police._say([null, o], "license")
		Phase.ASK:
			_face(o, at)
			if s.t > 4.5:
				_decide(u, s, o, b, r)
		Phase.SEARCH:
			if not s.looks:
				if _at(o, r.xf() * Loads.behind(r.model)) or s.t > 12.0:
					s.looks = true
					s.t = 0.0
					police._say([null, o], "open")
			else:
				_face(o, at)
				police.loads.open_lid(r.id, 0.8)
				if s.t > 3.5:
					_found(u, s, o, b, r)


func _to(s: Stop, p: Phase) -> void:
	s.phase = p
	s.t = 0.0


## Whoever does the talking.
func _lead(u: RefCounted) -> Officer:
	for o: Officer in u.crew:
		if o.body != null and not o.dead:
			return o
	return null


## On the way there; true once they are.
func _at(o: Officer, to: Vector3) -> bool:
	if o.goal == Vector3.INF or o.goal.distance_to(to) > 0.5:
		o.goal = to
		o.job = Officer.Job.GO
		o.wait = 0.0
	return ((to - o.body.at()) * Vector3(1, 0, 1)).length() < 1.15


func _face(o: Officer, to: Vector3) -> void:
	var d := to - o.body.at()
	o.goal = Vector3.INF
	o.job = Officer.Job.STAND
	o.body.look_yaw = atan2(-d.x, -d.z)


func _follow(u: RefCounted, s: Stop, r: Cars.Row, d: float, v: float, dt: float) -> void:
	if s.trail.is_empty() or s.trail[-1].distance_to(r.at) > 2.5:
		s.trail.append(r.at)
	s.still = s.still + dt if v < 0.8 else 0.0
	var x: RefCounted = police._chaser(u)
	x.lead = Vector3.INF
	x.halt = d < 9.5 + maxf(u.row.vel.length() - v, 0.0) * 1.3
	s.ask -= dt
	if s.ask <= 0.0 and x._back <= 0.0:
		s.ask = 0.4
		x.follow(s.trail, u.row.at)
	if s.still > 1.0 and d < 26.0 and u.row.vel.length() < 0.6:
		_to(s, Phase.WALK)
		police.town.release(u.row)
		police.town.wrecks.erase(u.row)
		u.row.pilot = null
		if u.row.car != null:
			u.row.car.park()
			u.row.car.driven = false
		u.row.windows = u.row.windows & ~Cars.BEACON | 64
		police._doors(u)


# ------------------------------------------------------------------------------------------------------ at the window
## 0 .. 1: how likely an officer beside this car notices what is in there.
func notices(r: Cars.Row) -> float:
	if police.loads == null or not police.loads.manifest.has(r.id):
		return 0.0
	if Loads.in_the_open(r.model):
		return 1.0
	var clean := 1.0
	for x: Array in police.loads.manifest[r.id]:
		clean *= 1.0 - (float(x[3]) if x.size() > 3 else float(Loads.rows[x[0]].smell))
	return 1.0 - clean


func _decide(u: RefCounted, s: Stop, o: Officer, b: Body, r: Cars.Row) -> void:
	var id := Players.id_of(s.peer)
	# Somebody they have been looking for?
	var f: Dictionary = u.force.book.on_file(Senses.made_out(Minds.worn(id), 1.0), {}, police.plate(r.id))
	if not f.is_empty():
		var c: RefCounted = u.force.book.reopen(f, r.at, police.now())
		_case(u, s, b, r, c.what)
		return
	var random := float(u.force.row.stops.search)
	if police.dice.randf() < maxf(notices(r), random):
		police._say([null, o], "smell" if notices(r) > random else "look")
		_to(s, Phase.SEARCH)
		o.goal = Vector3.INF
		return
	_ticket(u, s, o)


func _ticket(u: RefCounted, s: Stop, o: Officer) -> void:
	var sum := mini(int(u.force.row.stops.ticket.get(s.why, 0)), Wallet.has(s.peer))
	if sum > 0:
		Wallet.change(s.peer, -sum, &"ticket")
	police._note(Players.id_of(s.peer), "ticket", sum)
	police._say([null, o], "go")
	over(u)
	police._go(u, police.S.BACK)


func _found(u: RefCounted, s: Stop, o: Officer, b: Body, r: Cars.Row) -> void:
	var what: String = seize(r.id)
	if what == "":
		_ticket(u, s, o)
		return
	police._say([null, o], "found")
	for p: int in r.riders.values():
		police._note(Players.id_of(p), "seized", 0)
	_case(u, s, b, r, what)


## Everything in that car is evidence from now on. What it was for, or "" if there was nothing.
func seize(car: int) -> String:
	var worst := 0
	var what := ""
	if police.loads == null:
		return what
	for l: Loads.Load in police.loads.aboard(car):
		var row: Dictionary = Loads.rows[l.goods]
		if int(row.level) > worst:
			worst = int(row.level)
			what = String(row.deed)
		Events.post(&"load_seized", [l.id, 0])
		police.loads.destroy(l, "seized")
	for l: Loads.Load in police.loads.bags_in(car):          # a bag with nothing wrong in it is just a bag
		var bad: Dictionary = Loads.Bags.worst(l.rec.stacks)
		if not bad.is_empty():
			if int(bad.level) > worst:
				worst = int(bad.level)
				what = String(bad.deed)
			Events.post(&"load_seized", [l.id, 0])
			police.loads.destroy(l, "seized")
	return what


func _case(u: RefCounted, s: Stop, b: Body, r: Cars.Row, what: String) -> void:
	var id := Players.id_of(s.peer)
	var c: RefCounted = u.force.book.report({"what": what, "x": r.at.x, "y": r.at.y, "z": r.at.z, "desc": Senses.made_out(Minds.worn(id), 0.9), "car": {"model": r.model, "color": r.color}, "plates": [police.plate(r.id)]}, police.now())
	c.here = police.now()
	over(u)
	police._spot(c, id, b)
	police._assign(u, c)
	if u.crew.any(func(o: Officer) -> bool: return o.body != null):
		police._go(u, police.S.OUT)
	else:
		police._go(u, police.S.CHASE)


## Off they go.
func _ran(u: RefCounted, s: Stop, b: Body, r: Cars.Row) -> void:
	var id := Players.id_of(s.peer)
	police._note(id, "ran", 0)
	var o := _lead(u)
	if o != null:
		police._say([null, o], "stop")
	var out := b.mode != Body.Mode.RIDE
	_case(u, s, b, r, "evading")
	if o != null and not out:
		police._go(u, police.S.BACK)       # back in the car and after them


## m/s nobody minds on the road a car is on: a quarter over its limit, which on the interstate is a lot more than in town.
func _allowed(r: Cars.Row) -> float:
	var g: RefCounted = police.town.traffic.ways.graph
	var on := Streets.nearest(g, r.at)
	return float(g.edges[int(on.edge)].speed) * 1.25 if not on.is_empty() and absf((on.at as Vector3).y - r.at.y) < 4.0 else 0.0
