extends RefCounted
## Pulling somebody over: a patrol car that has nothing better to do comes up behind with its lights on, the driver stops or
## doesn't, an officer walks up to the window, looks, sniffs, and maybe wants to see the trunk. Host only; police.gd owns
## the cars and the officers and asks this while a unit is in its state PULL.

const Dossier := preload("res://src/police/dossier.gd")
const Life := preload("res://src/vehicles/life/life.gd")
const Streets := preload("res://src/roads/streets.gd")
const Officer := preload("res://src/police/officer.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Senses := preload("res://src/pop/senses.gd")
const Minds := preload("res://src/pop/minds.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Aliases := preload("res://src/identity/aliases.gd")
const AtWindow := preload("res://src/police/window.gd")
const Graph := preload("res://src/roads/graph.gd")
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
	var win: AtWindow = null         # what is said, once somebody stands there
	var said := ""                 # the last line of it
	var told := []                 # what the driver was last asked

var police: Node
var stops := 0                     # for tests
var spared: Dictionary = {}        # peers nobody stops: src/story/intro.gd
var mood := -1.0                   # for tests: every officer's, 0 .. 1
var ends: Dictionary = {}          # for tests: how a stop ended -> how often
var _red: Dictionary = {}          # peer -> [node, edge, tick]: at a red light just now
var _fast: Dictionary = {}         # peer -> s over the limit in front of an officer
var _flags: Dictionary = {}        # car -> s, police.now(), until which they look out for it: no plate, says a reader
var _rest: Dictionary = {}         # person -> s, police.now(), when they may be stopped again


## A unit on its beat has a driver in sight: is anything wrong with them?
func look(u: RefCounted, peer: int, b: Body, d: float) -> void:
	if spared.has(peer) or b.mode != Body.Mode.RIDE or b.spot != 0 or b.way_t < 1.0 or d > 42.0 or police.now() < float(_rest.get(Players.id_of(peer), 0.0)):
		return
	var r: Cars.Row = police.cars.rows.get(b.ride)
	if r == null or Models.row(r.model).shape.has("police") or Models.boat(r.model):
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
	elif d < police.READS + 6.0 and not u.force.book.on_file({}, {}, police.plate(r.id)).is_empty():
		why = "plate"
	elif v > 2.0 and d < 26.0 and Dossier.bare.has(r.id) and police.dice.randf() < (0.8 if flagged(r.id) else 0.25):
		why = "no_plate"
	elif d < 20.0 and Life.bloody(r) and police.dice.randf() < 0.2:
		why = "blood"
	elif d < 20.0 and Clothes.soil_of(Players.id_of(peer), Clothes.DYE) >= Clothes.SHOWS and police.dice.randf() < 0.25:
		why = "dye"
	elif v > 2.0 and d < 22.0 and not Dossier.bare.has(r.id) and not Life.legible(r) and not Models.pedal(r.model) and police.dice.randf() < 0.05:
		why = "dirty_plate"
	elif v > 2.0 and d < 26.0 and police.dice.randf() < float(Life.Table.tint(int(r.life.get("t", 0))).stop):
		why = "tint"
	elif _ran_red(peer, r):
		why = "red_light"
	elif police.dice.randf() < 0.06 and _like(u.force, Senses.made_out(Minds.worn(Players.id_of(peer)), 0.5)):
		why = "look"
	elif police.identity != null and police.identity.strange.has(peer) and police.dice.randf() < 0.12:
		why = "mask"
	elif v > 4.0 and r.shape != null and r.shape.lamps & 3 != 0 and police.dice.randf() < (0.3 if police.minds.weather != null and police.minds.weather.gloomy else 0.04):
		why = "lamp"
	if why != "":
		begin(u, peer, r, why)


## Every officer around keeps an eye out for that car until then.
func flag(car: int, until: float) -> void:
	_flags[car] = maxf(float(_flags.get(car, 0.0)), until)
	if _flags.size() > 40:
		for id: int in _flags.keys():
			if not flagged(id):
				_flags.erase(id)


func flagged(car: int) -> bool:
	return police.now() < float(_flags.get(car, -1.0))


## Over the line while it was red, and not after a stop.
func _ran_red(peer: int, r: Cars.Row) -> bool:
	var g: RefCounted = police.town.graph
	var t: float = police.now()
	var v := Vector2(r.vel.x, r.vel.z).length()
	var was: Array = _red.get(peer, [])
	if not was.is_empty():
		var there: Vector3 = g.nodes[int(was[0])].pos
		if Vector2(r.at.x - there.x, r.at.z - there.z).length() < 7.5:
			_red.erase(peer)
			return v > 5.0 and t - float(was[2]) < 4.0 and g.light(int(was[0]), int(was[1]), t) == Graph.Light.RED
	var on := Streets.nearest(g, r.at)
	if on.is_empty() or v < 1.0:
		return false
	var e: Dictionary = g.edges[int(on.edge)]
	var n: int = int(e.b) if r.vel.dot(g.heading(int(on.edge), int(e.b))) < 0.0 else int(e.a)
	var to: Vector3 = g.nodes[n].pos
	var d := Vector2(r.at.x - to.x, r.at.z - to.z).length()
	if d > 9.0 and d < 24.0:
		if g.light(n, int(on.edge), t) == Graph.Light.RED:
			_red[peer] = [n, int(on.edge), t]
		else:
			_red.erase(peer)
	return false


## Two things of a description that is out on the radio, and nothing that speaks against it.
func _like(f: RefCounted, says: Dictionary) -> bool:
	for c: RefCounted in f.book.cases:
		if c.level < 2:
			continue
		var same := 0
		for k: String in ["top", "pants", "hat", "hair", "bag"]:
			if c.desc.has(k) and says.has(k) and String(c.desc[k]) != "":
				same += 1 if c.desc[k] == says[k] else -5
		if same >= 2:
			return true
	return false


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
		_ask(u.stop, [])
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
				_open(u, s, r)
		Phase.ASK:
			_face(o, at)
			s.win.pass_time(dt)
			_goes_on(u, s, o, b, r)
		Phase.SEARCH:
			if not s.looks:
				if _at(o, r.xf() * Loads.behind(r.model)) or s.t > 12.0:
					s.looks = true
					s.t = 0.0
			else:
				_face(o, at)
				if police.loads != null:
					police.loads.open_lid(r.id, 0.8)
				if s.t > 3.5:
					s.win.loaded = _holds(r.id) or Life.hides(r)
					s.win.searched()
					_goes_on(u, s, o, b, r)


## An officer bends down to the window.
func _open(u: RefCounted, s: Stop, r: Cars.Row) -> void:
	var book: RefCounted = u.force.book
	var tag: String = police.plate(r.id)
	var x := {"why": s.why, "smell": notices(r), "loaded": _holds(r.id), "open": Loads.in_the_open(r.model), "corrupt": float(u.force.row.stops.get("corrupt", 0.0)),
		"search": float(u.force.row.stops.search), "dog": police.pursuit.has(u.force, "dog"), "mood": mood}
	# Papers have a name on them, and the plate is run while they wait.
	var f: Dictionary = book.on_file(Senses.made_out(Minds.worn(Players.id_of(s.peer)), 1.0), {}, tag)
	x.wanted = not f.is_empty()
	for c: RefCounted in book.cases:
		x.hot = bool(x.get("hot", false)) or c.what in ["car_theft", "carjacking"] and c.plates.has(tag)
	for g: Dictionary in book.files:
		if (g.plates as Array).has(tag) and (g.crimes as Array).any(func(c: Dictionary) -> bool: return c.what in ["car_theft", "carjacking"]):
			x.hot = true
	var alias := Aliases.used(Wallet.key_of(s.peer))
	x.papers = Aliases.passes(alias)
	x.priors = 0 if not alias.is_empty() else int(book.file_of(Senses.made_out(Minds.worn(Players.id_of(s.peer)), 1.0), {}).get("priors", 0))
	x.loaded = bool(x.loaded) or Life.hides(r)
	s.win = AtWindow.new()
	s.win.begin(x, police.dice)


## What the driver answers, from wherever they sit.
func say(peer: int, what: String) -> void:
	for u: RefCounted in police.units:
		if u.stop != null and u.stop.peer == peer and u.stop.phase == Phase.ASK and u.stop.win.options(Wallet.has(peer)).has(what):
			u.stop.win.answer(what)


## Says what there is to say, asks what there is to ask, and does what was decided.
func _goes_on(u: RefCounted, s: Stop, o: Officer, b: Body, r: Cars.Row) -> void:
	var w := s.win
	if w.said != s.said:
		s.said = w.said
		police._say([null, o], "window_" + w.said)
	# Not in the middle of a sentence.
	_ask(s, [w.options(Wallet.has(s.peer)), w.bribe] if s.phase == Phase.ASK and w.t > 1.2 and w.end == "" else [])
	if w.step == AtWindow.Step.SEARCH and s.phase == Phase.ASK:
		_to(s, Phase.SEARCH)
		o.goal = Vector3.INF
	if w.end == "":
		return
	ends[w.end] = int(ends.get(w.end, 0)) + 1
	match w.end:
		"warning":
			_free(u, s, 0, "warning")
		"ticket":
			_free(u, s, int(u.force.row.stops.ticket.get(s.why, 0)), "ticket")
		"paid":
			_free(u, s, w.bribe, "paid")
		"arrest":
			var f: Dictionary = u.force.book.on_file(Senses.made_out(Minds.worn(Players.id_of(s.peer)), 1.0), {}, police.plate(r.id))
			var what: String = w.crime
			if s.phase == Phase.SEARCH:
				what = seize(r.id)
				for p: int in r.riders.values():
					police._note(Players.id_of(p), "seized", 0)
			elif not f.is_empty() and what != "false_papers":
				what = String(u.force.book.reopen(f, r.at, police.now()).what)
			_case(u, s, b, r, what if what != "" else "evading")


func _ask(s: Stop, what: Array) -> void:
	if s.told != what:
		s.told = what
		Net.calls.send(&"window", what, s.peer)


func _free(u: RefCounted, s: Stop, sum: int, note: String) -> void:
	if s.why == "catch" and note != "paid" and police.flotilla.fishing != null:
		police.flotilla.fishing.take(s.peer)
	sum = mini(sum, Wallet.has(s.peer))
	if sum > 0:
		Wallet.change(s.peer, -sum, &"bribe" if note == "paid" else &"ticket")
	police._note(Players.id_of(s.peer), note, sum)
	over(u)
	police._go(u, police.S.BACK)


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
	var most := _smells(r)
	for o in _behind(r.id):
		most = maxf(most, _smells(o))
	return most


## What it pulls, and what stands on that: boats and trailers with somebody's cases in them.
func _behind(car: int) -> Array:
	var out: Array = []
	var r: Cars.Row = police.cars.rows.get(car)
	for n in Cars.Towing.MOST:
		if r == null:
			break
		if police.cars.rows.has(r.decked):
			out.append(police.cars.rows[r.decked])
		r = police.cars.rows.get(r.tows)
		if r != null:
			out.append(r)
	return out


func _smells(r: Cars.Row) -> float:
	if police.loads == null or not police.loads.manifest.has(r.id) and not police.loads.bodies.has(r.id):
		return 0.0
	if Loads.in_the_open(r.model):
		return 1.0
	var clean := 1.0 if not police.loads.bodies.has(r.id) else 0.6
	for x: Array in police.loads.manifest.get(r.id, []):
		clean *= 1.0 - (float(x[3]) if x.size() > 3 else float(Loads.rows[x[0]].smell))
	return 1.0 - clean


## Is there anything in it they would take?
func _holds(car: int) -> bool:
	return _has(car) or _behind(car).any(func(o: Cars.Row) -> bool: return _has(o.id))


func _has(car: int) -> bool:
	if police.loads == null:
		return false
	return police.loads.bodies.has(car) or not police.loads.aboard(car).is_empty() or police.loads.bags_in(car).any(func(l: Loads.Load) -> bool: return not Loads.Bags.worst(l.rec.stacks).is_empty())


## Everything in that car is evidence from now on. What it was for, or "" if there was nothing.
func seize(car: int) -> String:
	var what := ""
	for o: Cars.Row in _behind(car):
		if _has(o.id):
			what = _seize(o.id)
	var own := _seize(car)
	return own if own != "" else what


func _seize(car: int) -> String:
	var worst := 0
	var what := ""
	var r: Cars.Row = police.cars.rows.get(car)
	if r != null and r.life.has("rack"):      # the guns in the trunk go too
		r.life.erase("rack")
		police.cars._keep(r)
	if police.loads == null:
		return what
	if police.loads.bodies.has(car):   # nothing else in there matters after that
		worst = 99
		what = "killing"
		police.loads.evidence.call(car)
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
