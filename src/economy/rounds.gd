extends Node
## The armored truck that goes round the cash machines, and everything that can go wrong with that. It stops at a machine, the
## guard takes a bag out of the back and fills it up (src/traffic/works.gd leads them), and off it goes. What is in the back is
## three sacks of src/items/bags.gd behind a door that has to be drilled, blown or opened with the guard's keys.
## Numbers: data/economy/rounds.json. docs/systems/rounds.md
##
## The host decides everything. `Row.life.seal` of a truck is a Seal, which everybody is told; `state` is what is being done to
## one, on every machine too.

const Cash := preload("res://src/economy/cash.gd")
const Works := preload("res://src/traffic/works.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Police := preload("res://src/police/police.gd")
const Book := preload("res://src/police/book.gd")
const Residents := preload("res://src/pop/residents.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/economy/rounds.json"
const MODEL := "bulwark"
const HOUR := 3600.0
const DT := 1.0 / 60.0
const KEYS := 1999999              # what `near` says about the guard's keys, and
const BACK := 2000000              # that + a car's number about its rear doors
var dye: Node = null               # src/economy/dye.gd: packs between the bills
const PARTS := ["cash", "works", "loads", "police", "liquids", "players", "cars", "life", "combat", "burglary", "theft", "minds", "town"]

enum Do { NOTHING, DRILL, FUSE, LOCK }
enum Seal { NONE, SHUT, OPEN, BLOWN }

signal opened(car: int, blown: bool)       # everywhere

## Whoever drives it, for as long as they are out.
class Guard:
	var job: Works.Job
	var p: Works.Person
	var id := 0
	var body: Body
	var foe := 0                   # peer they have trouble with
	var since := 0.0               # s of trouble
	var hot := false               # shots were fired, or it is about the truck
	var gave := false              # hands up
	var held := 0.0                # s with their hands up
	var carries := 0               # $ in hand
	var said := 0                  # tick
	var burst := 0
	var pause := 0.0
	var pull := false
	var off := Vector2.ZERO
	var brave := 0.5

## What somebody does to the back of one.
class Work:
	var kind := Do.NOTHING
	var t := 0.0                   # 0 .. 1 for a drill, else s left
	var by := 0                    # peer
	var jam := false
	var bites := 0.0

static var _table: Dictionary = {}

var cash: Cash
var works: Works
var loads: Node = null
var police: Node = null
var liquids: Node = null
var players: Players
var cars: Cars
var life: Node = null
var combat: Node = null
var burglary: Node = null
var theft: Node = null
var minds: Node = null
var town: Node = null
var job: Works.Job = null          # host: the round that is under way
var guard: Guard = null            # host: from getting out until they are gone
var work: Dictionary = {}          # host: car -> Work
var state: Dictionary = {}         # everywhere: car -> [Do, part done 0 .. 100 or s, stuck]
var keys_at := Vector3.INF         # everywhere: somebody lies or stands there who can't keep their keys
var count := {"rounds": 0, "filled": 0, "robbed": 0, "gave": 0, "shots": 0}      # for tests
var _have: Dictionary = {}         # host: peer -> true, they have the keys
var _keyed := false                # everywhere: our own player has them
var _wait := 60.0
var _trace: Dictionary = {}        # host: car -> [police time it ends, next look]
var _dice: RandomNumberGenerator
var _at: Cash.Atm = null


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


static func _chance(id: int, what: String) -> float:
	return float(absi(hash("%d%s" % [id, what])) % 10007) / 10007.0


func _ready() -> void:
	cash.rounds = self
	Net.calls.on(&"van", _told)
	Net.calls.on(&"van_keys", func(_from: int, on: bool) -> void: _keyed = on)
	Net.calls.on(&"van_open", func(_from: int, x: Array) -> void: opened.emit(int(x[0]), bool(x[1])))
	Net.calls.on(&"van_do", _asked, true)
	if not Net.is_host() or Game.state == null:
		return
	_dice = Game.state.rng.stream("rounds")
	Clock.tick.connect(_tick)
	players.fired.connect(_fired)
	combat.hit.connect(_hit)
	Events.car_taken.connect(_taken)
	Net.player_ready.connect(func(peer: int) -> void: _tell(peer))


func _exit_tree() -> void:
	cash.rounds = null
	for n: StringName in [&"van", &"van_keys", &"van_open", &"van_do"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
		Events.car_taken.disconnect(_taken)
	job = null
	guard = null


func _book() -> Dictionary:
	return Game.state.stores.get_or_add("rounds", {"rest": 0.0})


# ------------------------------------------------------------------------------------------------- what Body asks, everywhere
static func sealed(r: Cars.Row) -> bool:
	return r != null and int(r.life.get("seal", 0)) == Seal.SHUT


static func rear(r: Cars.Row) -> Vector3:
	var s: Dictionary = Models.row(r.model).shape
	return r.xf() * Vector3(0, -float(s.ride), float(s.back) + 0.75)


## Where a drill sits: between the rear doors.
static func door(r: Cars.Row) -> Vector3:
	var s: Dictionary = Models.row(r.model).shape
	return r.xf() * Vector3(0, float(s.tail) - float(s.ride) - 0.1, float(s.back) + 0.06)


## Asked by cash.gd when nothing else is there. 0: nothing.
func near(b: Body) -> int:
	var at := b.at()
	if keys_at != Vector3.INF and not _keys(b) and keys_at.distance_to(at) < float(table().reach) + 0.35:
		return KEYS
	for r: Cars.Row in cars.near_:
		if not sealed(r) or r.vel.length() > 0.7 or r.npc or r.at.distance_squared_to(at) > 36.0:
			continue
		var p := rear(r)
		if absf(p.y - at.y) < 1.3 and Vector2(p.x - at.x, p.z - at.z).length() < float(table().reach):
			return BACK + Ids.number_of(r.id)
	return 0


func handle(x: int) -> Vector3:
	if x == KEYS:
		return keys_at + Vector3.UP * 0.5
	var r := _row(x)
	return door(r) if r != null else Vector3.ZERO


func word(b: Body, x: int) -> String:
	if x == KEYS:
		return "TAKE THE GUARD'S KEYS"
	var r := _row(x)
	if r == null:
		return ""
	var now: Array = state.get(r.id, [])
	if not now.is_empty():
		match int(now[0]):
			Do.DRILL: return "FREE THE DRILL" if bool(now[2]) else "DRILLING %d%%" % int(now[1])
			Do.LOCK: return "TIME LOCK: %d:%02d" % [int(now[1]) / 60, int(now[1]) % 60]
			Do.FUSE: return ""
	if _keys(b):
		return "UNLOCK THE TRUCK"
	if _drill(b, burglary.mine if burglary != null else []):
		return "PUT THE DRILL ON IT"
	return "SET THE CHARGE" if b.gear & Lock.Gear.CHARGE else "THE BACK IS LOCKED"


func use(b: Body, x: int) -> void:
	var peer := int(players.bodies.find_key(b))
	if x == KEYS:
		if keys_at != Vector3.INF and not _have.has(peer):
			_have[peer] = true
			keys_at = Vector3.INF
			Net.calls.send(&"van_keys", true, peer)
			_tell()
			minds.deed("armored", Players.id_of(peer), b.at())
		return
	var r := _row(x)
	if r == null or not sealed(r):
		return
	var w: Work = work.get(r.id)
	if w != null:
		if w.kind == Do.DRILL and w.jam:
			w.jam = false
			w.bites = _between(table().jams)
			_tell()
	elif _have.has(peer):
		_begin(peer, r, Do.LOCK)
	elif _drill(b, burglary._swag(peer) if burglary != null else []):
		_begin(peer, r, Do.DRILL)
	elif b.gear & Lock.Gear.CHARGE:
		_begin(peer, r, Do.FUSE)


## The other way in, for whoever has a drill and a charge: [[what, text]], like the ones at a safe.
func more() -> Array:
	var b := players.mine()
	var x := near(b) if b != null and b.mode == Body.Mode.GROUND and b.holds == 0 and b.stun <= 0.0 else 0
	if x < BACK or b.gear & Lock.Gear.CHARGE == 0 or state.has(_row(x).id) or not _keys(b) and not _drill(b, burglary.mine if burglary != null else []):
		return []
	return [["charge", "SET THE CHARGE"]]


func ask(what: String) -> void:
	Net.calls.send(&"van_do", what, 1)


func _asked(peer: int, x: Variant) -> void:
	var b: Body = players.bodies.get(peer)
	if not x is String or x != "charge" or b == null or b.health <= 0.0 or b.gear & Lock.Gear.CHARGE == 0:
		return
	var at := near(b)
	if at >= BACK and not work.has(_row(at).id):
		_begin(peer, _row(at), Do.FUSE)


func _row(x: int) -> Cars.Row:
	return cars.rows.get((Ids.Kind.CAR << Ids.SHIFT) | (x - BACK)) if x >= BACK else null


func _keys(b: Body) -> bool:
	return _have.has(players.bodies.find_key(b)) if Net.is_host() else _keyed


static func _drill(b: Body, swag: Array) -> bool:
	return Vault._has_drill(b, swag)


func _between(a: Array) -> float:
	return _dice.randf_range(float(a[0]), float(a[1]))


# ------------------------------------------------------------------------------------------------------------ into the back
func _begin(peer: int, r: Cars.Row, kind: Do) -> void:
	var w := Work.new()
	w.kind = kind
	w.by = peer
	match kind:
		Do.DRILL:
			w.bites = _between(table().jams)
		Do.FUSE:
			theft.spend(peer, "charge")
			w.t = float(table().fuse)
			_note(r.at, "THE FUSE IS LIT. GET AWAY FROM IT")
		Do.LOCK:
			w.t = float(table().lock)
	work[r.id] = w
	if kind != Do.LOCK:
		_trouble(peer, true)
	minds.deed("armored", Players.id_of(peer), players.bodies[peer].at())
	_tell()


func _work(dt: float) -> void:
	for id: int in work.keys():
		var w: Work = work[id]
		var r: Cars.Row = cars.rows.get(id)
		if r == null or not sealed(r):
			work.erase(id)
			_tell()
			continue
		match w.kind:
			Do.DRILL:
				if r.vel.length() > 1.5:       # it falls off, and it is theirs again
					work.erase(id)
					_tell()
					continue
				if not w.jam:
					w.bites -= dt
					w.t += dt / float(table().drill)
					if w.bites <= 0.0 and w.t < 0.93:
						w.jam = true
						_note(r.at, "THE DRILL IS STUCK")
						_tell()
					elif fmod(w.t * float(table().drill), 6.0) < dt and players.bodies.has(w.by):
						minds.deed("armored", Players.id_of(w.by), r.at, float(table().loud))
				if w.t >= 1.0:
					_open(r, w.by, false)
			Do.FUSE:
				w.t -= dt
				if w.t <= 0.0:
					_open(r, w.by, true)
			Do.LOCK:
				w.t -= dt
				if w.t <= 0.0:
					_open(r, w.by, false)
	if Clock.tick_count % 15 == 0 and not work.is_empty():
		_tell()


## It is open: from here on it is cargo like any other.
func _open(r: Cars.Row, by: int, blown: bool) -> void:
	work.erase(r.id)
	r.life["seal"] = Seal.BLOWN if blown else Seal.OPEN
	r.sec &= ~Lock.LOCKED
	if r.trip != null:
		town.release(r)
	_have.clear()
	Net.calls.send(&"van_keys", false)
	count.robbed += 1
	_book().rest = Clock.game_s + float(table().rest) * HOUR
	if blown:
		var part := _between(table().burns)
		for l: RefCounted in loads.bags_in(r.id):
			for s: Array in l.rec.stacks:
				s[1] = maxi(int(int(s[1]) * part), 1)
			loads.bags.weigh(l)
		liquids.blast(rear(r) + Vector3.UP * 0.9, float(table().blast), Players.id_of(by))
	else:
		loads.open_lid(r.id, 4.0)
	life.tell(r)
	_trace.erase(r.id)                 # what sends its place hangs on the lock
	Events.post(&"van_robbed", [r.id, Players.id_of(by), blown])
	Net.calls.send(&"van_open", [r.id, blown])
	_tell()


func _note(at: Vector3, text: String) -> void:
	for peer: int in players.bodies:
		if (players.bodies[peer] as Body).at().distance_to(at) < 25.0:
			cash.note(peer, text)


## Everything there is to know, small as it is, whenever it changes.
func _tell(peer: int = 0) -> void:
	var list: Array = []
	for id: int in work:
		var w: Work = work[id]
		list.append([id, w.kind, floori(w.t * 100.0) if w.kind == Do.DRILL else ceili(w.t), w.jam])
	var x := [list, [] if keys_at == Vector3.INF else [keys_at.x, keys_at.y, keys_at.z]]
	if peer != 0:
		Net.calls.send(&"van", x, peer)
	else:
		Net.calls.send(&"van", x)


func _told(_from: int, x: Array) -> void:
	state.clear()
	for w: Array in x[0]:
		state[int(w[0])] = [int(w[1]), int(w[2]), bool(w[3])]
	keys_at = Vector3(x[1][0], x[1][1], x[1][2]) if not (x[1] as Array).is_empty() else Vector3.INF


# --------------------------------------------------------------------------------------------------------------- the rounds
func _tick(dt: float) -> void:
	if not is_inside_tree() or Game.state == null:
		return
	var t0 := Cost.begin()
	_work(dt)
	if job != null:
		_watch(dt)
	else:
		_wait -= dt
		if _wait <= 0.0:
			_wait = _between(table().every)
			var h := Clock.hour()
			if h >= int(table().hours[0]) and h < int(table().hours[1]) and Clock.game_s > float(_book().rest):
				go(_pick())
	if guard != null:
		_mind_them(dt)
	for id: int in _trace.keys():
		_follow(id)
	Cost.end(&"rounds", t0)


## A machine that could do with some, near enough to somebody that they may come across it.
func _pick() -> Cash.Atm:
	var some: Array[Cash.Atm] = []
	for a in cash.all:
		if cash.busy.has(a.n):
			continue
		var d := works._off(a.at)
		if d > float(table().near) and d < float(table().far):
			some.append(a)
	return some[_dice.randi() % some.size()] if not some.is_empty() else null


## One comes to that machine.
func go(a: Cash.Atm) -> bool:
	if a == null or job != null:
		return false
	_at = a
	count.rounds += 1
	job = works.call_cash(a.at, func() -> bool: return not cash.busy.has(a.n), func(_t: Variant) -> void: _fill(a), _steps, _over)
	return true


func _fill(a: Cash.Atm) -> void:
	a.filled = Clock.game_s
	a.spent = 0
	count.filled += 1


func _watch(_dt: float) -> void:
	if job.truck != null and cars.rows.has(job.truck.id):
		if not job.truck.life.has("seal"):
			_stock(job.truck)
	if guard == null and job.worker != null and not job.worker.over:
		guard = Guard.new()
		guard.job = job
		guard.p = job.worker
		guard.id = job.worker.id
		guard.body = job.worker.body
		guard.brave = _chance(guard.id + int(Clock.game_s), "brave")
		guard.p.robbed = _robbed
		guard.body.arms.take(String(table().guard.gun), -1, int(table().guard.spare))
		guard.body.arms.cur = 0
	if not works.jobs.has(job):
		job = null


## What every one of them has in the back when it sets out.
func _stock(r: Cars.Row) -> void:
	r.life["seal"] = Seal.SHUT
	for k in int(table().sacks):
		var l: RefCounted = loads.make("sack", r.at + Vector3.UP, 0.0)
		if l == null:
			break
		l.rec.by = "armored"
		var sum := int(_between(table().each) / 20.0) * 20
		var hot := int(sum * float(Cash.table().marked) / 20.0) * 20
		loads.bags.put_in(l, "cash", sum - hot)
		loads.bags.put_in(l, "marked", hot)
		if dye != null:
			dye.truck(l, r.id)
		loads.put_in(l, r.id)
	loads._lids.erase(r.id)
	life.tell(r)


func _steps(j: Works.Job) -> Array:
	var r := j.truck
	var a := _at
	var out := Vector3(sin(a.yaw), 0, cos(a.yaw))
	var front := a.at + out * 0.85
	var s: Dictionary = Models.row(r.model).shape
	var side := r.xf() * Vector3(-float(s.width) * 0.5 - 0.7, 0, float(s.back) + 0.5)
	return [["say", "cash"], ["go", side, 0.7], ["go", rear(r), 0.45], ["run", func() -> void: loads.open_lid(r.id, float(table().work[0]))],
		["do", Works.HANDS, float(table().work[0]), r.at], ["run", func() -> void: _carry(int(table().carries))],
		["go", front, 0.4], ["do", Works.HANDS, float(table().work[1]), a.at], ["run", func() -> void:
			_carry(0)
			_fill(a)], ["say", "cash_done"], ["go", side, 0.9], ["in"]]


func _carry(sum: int) -> void:
	if guard != null:
		guard.carries = sum


## They are in their truck again, or won't be.
func _over(back: bool) -> void:
	if back:
		guard = null
	elif guard != null:
		_drop_bag()
		if cars.rows.has(guard.job.truck.id):
			guard.job.truck.keep = true        # it is looked into first, then somebody tows it
			var r := guard.job.truck
			get_tree().create_timer(float(table().trace) * 2.0).timeout.connect(func() -> void: r.keep = false)


## What they were carrying lies where they let go of it.
func _drop_bag() -> void:
	if guard == null or guard.carries <= 0:
		return
	var l: RefCounted = loads.make("sack", guard.body.at() + guard.body.forward() * 0.5 + Vector3.UP * 0.6, guard.body.yaw)
	if l != null:
		l.rec.by = "armored"
		loads.bags.put_in(l, "cash", guard.carries)
	guard.carries = 0


# --------------------------------------------------------------------------------------------------------------- the guard
func _mind_them(dt: float) -> void:
	var g := guard
	if not is_instance_valid(g.body) or not players.strays.has(g.id):
		if keys_at != Vector3.INF:
			keys_at = Vector3.INF
			_tell()
		guard = null
		return
	var free := g.gave or g.body.mode == Body.Mode.DOWN or g.body.stun >= Body.OUT
	var was := keys_at
	keys_at = g.body.at() if free and _have.is_empty() else Vector3.INF
	if (was == Vector3.INF) != (keys_at == Vector3.INF) or keys_at != Vector3.INF and was.distance_to(keys_at) > 0.3:
		_tell()
	if g.p.over or free:
		return
	if g.foe == 0 and Clock.tick_count % 3 == 0:
		for peer: int in players.bodies:
			var b: Body = players.bodies[peer]
			var d := b.at().distance_to(g.body.at())
			if d > 20.0 or b.health <= 0.0 or b.mode == Body.Mode.DOWN:
				continue
			if _covered(g, b) and _clear(g, b):
				_trouble(peer, false)
				return
			if d < 3.2 and g.p.row != null and Clock.tick_count > g.said and (b.arms.armed() or b.at().distance_to(rear(g.p.row)) < 1.6):
				g.said = Clock.tick_count + 9 * Clock.TICK_HZ
				works.say(g.p, "cash_near")
	elif g.foe != 0:
		g.since += dt


func _covered(g: Guard, b: Body) -> bool:
	if not b.arms.armed() or not (b.aiming or b.arms.raised > 0.0):
		return false
	return (g.body.at() + Vector3.UP - b.barrel()).normalized().dot(b.aim_dir()) > 0.96


func _clear(g: Guard, b: Body) -> bool:
	return combat._wall(g.body.at() + Vector3.UP * 1.5, b.at() + Vector3.UP * 1.3).is_empty()


## Somebody means it. hot: no more words.
func _trouble(peer: int, hot: bool) -> void:
	var g := guard
	if g == null or g.gave or g.p.over or not players.bodies.has(peer) or g.body.mode == Body.Mode.DOWN:
		return
	g.hot = g.hot or hot
	if g.foe != 0:
		return
	g.foe = peer
	g.since = 0.0
	police.alarm("armored", g.body.at())       # a button on their belt
	minds.deed("armored", Players.id_of(peer), players.bodies[peer].at())
	var on := 0
	for b: Body in players.bodies.values():
		on += int(_covered(g, b))
	var close: bool = players.bodies[peer].at().distance_to(g.body.at()) < float(table().guard.close)
	if on > 0 and close and not hot and g.brave < float(table().guard.gives) + float(table().guard.two) * (on - 1):
		_give_up(g)
		return
	works.say(g.p, "cash_stop")
	_drop_bag()
	_first(g, _fight)


## That before anything else they had in mind.
func _first(g: Guard, what: Callable) -> void:
	g.p.steps.push_front(["own", what])
	g.p.t = 0.0


func _give_up(g: Guard) -> void:
	g.gave = true
	g.held = 0.0
	count.gave += 1
	works.say(g.p, "cash_gives")
	_drop_bag()
	if g.body.arms.has(String(table().guard.gun)) > 0:
		g.body.arms.cur = g.body.arms.has(String(table().guard.gun))
		combat._give(g.body, {}, g.body.arms.let_go())
	g.p.steps = [["own", _stand]]
	g.p.t = 0.0


## Hands up, for as long as anybody is there who could mind.
func _stand(c: Cmd, b: Body, p: Works.Person) -> bool:
	var g := guard
	if g == null:
		return true
	g.held += DT
	p.stray.pose = Residents.HANDS
	var foe: Body = players.bodies.get(g.foe)
	if foe != null:
		works._face(c, b, foe.at())
	return g.held > float(table().guard.stays) or g.held > 6.0 and (foe == null or foe.at().distance_to(b.at()) > 30.0)


func _fight(c: Cmd, me: Body, _p: Works.Person) -> bool:
	var g := guard
	if g == null:
		return true
	var row: Dictionary = table().guard
	var b: Body = players.bodies.get(g.foe)
	var d := b.at().distance_to(me.at()) if b != null else INF
	if b == null or b.health <= 0.0 or d > float(row.far) or g.since > 90.0 or not g.hot and g.since > 6.0 and not b.arms.armed():
		g.foe = 0
		g.hot = false
		me.arms.cur = 0
		return true
	if combat.wounds.has(g.id) and float(combat.wounds[g.id].health) < float(row.hurt) and g.brave < 0.8:
		_give_up(g)
		return false
	c.slot = me.arms.has(String(row.gun))
	c.buttons = Cmd.B.AIM
	var from := me.barrel()
	var to := b.at() + Vector3.UP * (1.15 if b.stance == Body.Stance.STAND else 0.6) + b.velocity * (d / 330.0) - from
	var wide := lerpf(float(row.aim[0]), float(row.aim[1]), clampf(g.since / 8.0, 0.0, 1.0))
	c.aim_yaw = atan2(-to.x, -to.z) + deg_to_rad(g.off.x * wide)
	c.aim_pitch = atan2(to.y, Vector2(to.x, to.z).length()) + deg_to_rad(g.off.y * wide * 0.6)
	c.yaw = c.aim_yaw
	c.pitch = c.aim_pitch
	g.hot = g.hot or g.since > float(row.warn) and _covered(g, b)
	if not g.hot or g.since < 0.5:
		return false
	if d < 7.0:                        # not that close, and never standing still
		c.move = Vector2(0, -0.7)
	else:
		c.move = Vector2(0.7 if (Clock.tick_count / 50) % 2 == 0 else -0.7, 0.0)
	if me.arms.loading > 0.0 or b.mode == Body.Mode.DOWN:
		return false
	if int((me.arms.carried[me.arms.cur] as Dictionary).get("mag", 0)) == 0:
		c.hands |= Cmd.H.RELOAD
		return false
	g.pause -= DT
	if g.pause <= 0.0:
		g.burst = _dice.randi_range(int(row.burst[0]), int(row.burst[1]))
		g.pause = _between(row.pause) + g.burst * 0.25
	g.pull = not g.pull and g.burst > 0 and me.arms.cool <= 0.0 and me.arms.ads > 0.6 and _clear(g, b)
	if g.pull:
		g.off = Vector2(_dice.randfn(0.0, 0.6), _dice.randfn(0.0, 0.6))
		g.burst -= 1
		count.shots += 1
		c.hands |= Cmd.H.FIRE
	return false


func _fired(peer: int, _s: Variant, _seen: float) -> void:
	if guard != null and players.bodies.has(peer) and (players.bodies[peer] as Body).at().distance_to(guard.body.at()) < 22.0:
		_trouble(peer, true)


func _hit(id: int, _zone: int, _at_: Vector3, by: int, _took: float, _health: float, sure: bool) -> void:
	if sure and guard != null and id == guard.id and Players.peer_of(by) > 0:
		_trouble(Players.peer_of(by), true)


# ------------------------------------------------------------------------------------------------------- somebody drives off
## works.gd: a player sits in the guard's seat.
func _robbed(peer: int) -> void:
	var g := guard
	if g == null:
		return
	g.p.row = null                     # no way back into it
	g.p.steps = [["do", Works.PHONE, 7.0, g.body.at() + g.body.forward() * 3.0]]
	g.p.t = 0.0
	_trouble(peer, true)


func _taken(car: int, by: int, _from: int) -> void:
	var r: Cars.Row = cars.rows.get(car)
	if not sealed(r) or _trace.has(car):
		return
	police.alarm("armored", r.at)
	if Players.peer_of(by) > 0:
		cash.note(Players.peer_of(by), "THE TRUCK TELLS THE POLICE WHERE IT IS UNTIL THE BACK IS OPEN")
	_trace[car] = [Police.now() + float(table().trace), Police.now() + float(table().step)]


## The box under its floor says where it is, until somebody gets it open or its battery is done.
func _follow(id: int) -> void:
	var r: Cars.Row = cars.rows.get(id)
	var t: Array = _trace[id]
	if r == null or not sealed(r) or Police.now() > float(t[0]):
		_trace.erase(id)
		return
	if Police.now() < float(t[1]):
		return
	t[1] = Police.now() + float(table().step)
	var mine: Book.Case = null
	for case: Book.Case in police.cases():
		if case.what == "armored" and case.state != Book.State.CLOSED:
			mine = case
	if mine == null:
		police.alarm("armored", r.at)
	elif mine.state != Book.State.CHASE:
		mine.last = r.at
		mine.vel = r.vel
