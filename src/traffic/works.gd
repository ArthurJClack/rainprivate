extends Node
## What happens in the street besides driving. Host only; everybody else sees cars and people like any other.
##
##   out of the car   somebody gets out, does something and gets back in: two drivers after a crash, one who had enough of
##                    you, whoever works for the city
##   jobs             a wreck is winched onto a flatbed, a sign is put up again, lights are mended, an ambulance comes for
##                    somebody (src/pop/lifecycle.gd), and as long as the lights are out an officer stands in a big crossing and waves people through
##   the curb         some of the traffic parks and walks off, and somebody else comes out of a door and drives away
##
## Numbers: data/traffic/controls.json. Where nobody is near to see it, the result is there and no truck ever drove.

const Traffic := preload("res://src/traffic/traffic.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Signs := preload("res://src/traffic/control.gd")
const Habits := preload("res://src/traffic/habits.gd")
const Driver := preload("res://src/traffic/driver.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Strays := preload("res://src/pop/strays.gd")
const Officer := preload("res://src/police/officer.gd")
const Props := preload("res://src/props/props.gd")
const Cells := preload("res://src/world/cells.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const Out := Ways.Graph.Out
const LINES := "res://data/traffic/lines.json"
const DT := 1.0 / 60.0
const TALK := 6                    # gestures: src/view/person.gd
const PHONE := 8
const HANDS := 10
const POINT := 2
const SQUARE := 32.0               # m, of the lists of what is where
const SEEN := 110.0                # m from a player where people really get out
const WINCH := 1.3                 # m/s
const TRUCKS := {"tow": "hookline", "fix": "cityworks", "cop": "patrol", "medic": "lifeline", "cash": "bulwark", "fire": "hosewright"}

## Somebody who left their car.
class Person:
	var id := 0
	var row: Cars.Row = null       # their car, null: they are on foot anyway
	var body: Body
	var steps: Array = []          # [what, ...]: go (where, how near), do (gesture, s, look at), own (Callable), say (kind), run (Callable), wait (Callable, gesture, look at), foe (peer, s), in, gone
	var t := 0.0                   # s at this step
	var stuck := 0.0
	var was := Vector3.INF
	var turn := 0.0                # s they still walk round something
	var side := 1.0
	var hit := 0.6
	var stray: Strays.Stray = null
	var done := Callable()         # (back in the car: bool)
	var tough := false             # a shot doesn't make them drop everything: src/economy/rounds.gd
	var robbed := Callable()       # (peer): somebody sits in their car
	var over := false

class Job:
	var kind := ""                 # tow, fix, cop, medic, cash, fire
	# cash: src/economy/rounds.gd, fire: src/world/hoses.gd
	var plan := Callable()         # -> steps, once the truck stands there
	var ended := Callable()        # (back in the truck: bool)
	# medic: src/pop/lifecycle.gd has the patient
	var alive := true
	var still := Callable()        # is somebody still lying there?
	var board := Callable()        # they are ready for them. Without anybody to see it: they are gone
	var aboard := Callable()       # are they in the back?
	var at := Vector3.ZERO
	var wreck: Cars.Row = null
	var prop := -1
	var node := -1
	var wait := 0.0                # s until somebody is sent
	var truck: Cars.Row = null
	var worker: Person = null
	var state := 0                 # 0 waits, 1 is on the way, 2 at work, 3 the wreck is on the hook, 4 done
	var t := 0.0
	var from := Transform3D()

var town: Node                         # src/traffic/town.gd
var traffic: Traffic
var control: Signs
var cars: Cars
var players: Players
var props: Props = null
var strays: Strays = null
var residents: Node = null
var combat: Node = null
var people: Array[Person] = []
var jobs: Array[Job] = []
var carried: Dictionary = {}           # car on a flatbed -> [the truck, where on it]
var balance := 0                       # cars that parked less those that left
var parks := 0                         # for tests
var leaves := 0
var mended := 0
var cleared := 0
var rages := 0
var _lines: Dictionary = {}
var _lanes: Dictionary = {}            # Vector2i of SQUARE -> [[piece, m along it, where]]
var _bays: Dictionary = {}             # the same: places at the curb
var _bays_of: Dictionary = {}          # piece -> [[m along it, side]]
var _doors: Dictionary = {}            # and doors
var _into: Dictionary = {}             # lane -> the turns that end in it
var _met: Array = []                   # [car, car, s]: they just crashed
var _spoke: Dictionary = {}            # car -> true: its driver got out once already
var _leave := 12.0
var _dice: RandomNumberGenerator


func setup(p_town: Node, p_props: Props, p_strays: Strays) -> void:
	town = p_town
	cars = town.cars
	players = town.players
	props = p_props
	strays = p_strays


func _ready() -> void:
	process_physics_priority = -8      # after the traffic, before the cars
	_lines = JSON.parse_string(FileAccess.get_file_as_string(LINES))
	if not Net.is_host():
		return
	traffic = town.traffic
	control = town.control
	_dice = Game.state.rng.stream("works")
	for p: Ways.Piece in traffic.ways.lanes:
		var s := 4.0
		while s < p.length:
			var at: Vector3 = p.at(s)[0]
			_put(_lanes, at, [p, s, at])
			s += 9.0
		for n in p.next:
			(_into.get_or_add(n.to, []) as Array).append(n)
	for p: Dictionary in players.spots.data.get("parking", []):
		_put(_bays, Vector3(float(p.x), float(p.y), float(p.z)), p)
	for p: Dictionary in players.spots.data.get("doors", []):
		_put(_doors, Vector3(float(p.x), float(p.y), float(p.z)), p)
	traffic.spots = _spot
	traffic.halted.connect(_halted)
	traffic.crashed.connect(_crashed)
	traffic.raged.connect(_raged)
	_find_stops()
	players.fired.connect(_shot)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	if traffic != null:
		traffic.halted.disconnect(_halted)
		traffic.crashed.disconnect(_crashed)
		traffic.raged.disconnect(_raged)
		traffic.spots = Callable()
	for p in people:
		p.done = Callable()
		p.steps.clear()
	people.clear()
	jobs.clear()
	_lanes.clear()
	_into.clear()
	_bays_of.clear()


static func _put(grid: Dictionary, at: Vector3, what: Variant) -> void:
	(grid.get_or_add(Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE)), []) as Array).append(what)


static func _near(grid: Dictionary, at: Vector3, r: float) -> Array:
	var out: Array = []
	for x in range(floori((at.x - r) / SQUARE), floori((at.x + r) / SQUARE) + 1):
		for z in range(floori((at.z - r) / SQUARE), floori((at.z + r) / SQUARE) + 1):
			out.append_array(grid.get(Vector2i(x, z), []))
	return out


func _off(at: Vector3) -> float:
	return traffic._off(at)


# ----------------------------------------------------------------------------------------------------- out of the car
## The driver gets out and does `steps`, one after the other. null: nobody is near enough to see it, or there is no room.
func step_out(r: Cars.Row, steps: Array, done: Callable = Callable(), id: int = 0) -> Person:
	if _off(r.at) > SEEN * 0.6 or people.size() > 14 or Models.bare(r.model) or Basis(r.q).y.y < 0.6:
		return null
	var seat: Dictionary = Models.seats(r.model)[0]
	var at := r.xf() * (seat.out as Vector3) + Vector3.UP * 0.1
	var p := _person(id if id != 0 else Strays.id_of(r.id), at, r.q.get_euler().y + PI * 0.5, steps)
	if p == null:
		return null
	p.row = r
	p.done = done
	r.npc = false
	return p


func _person(id: int, at: Vector3, yaw: float, steps: Array) -> Person:
	var p := Person.new()
	p.id = id
	p.steps = steps
	p.stray = strays.step_out(id, at, yaw, _mind.bind(p), _fires.bind(p))
	if p.stray == null:
		return null
	p.body = p.stray.body
	people.append(p)
	return p


## The one in the middle of a crossing.
func waves(b: Body) -> bool:
	for j in jobs:
		if j.kind == "cop" and j.worker != null and j.worker.body == b:
			return true
	return false


func _fires(b: Body, p: Person) -> void:
	combat.fire(p.id, b, b.shot)


func say(p: Person, kind: String) -> void:
	var list: Array = _lines[kind]
	var text := String(list[_dice.randi() % list.size()])
	Net.calls.send(&"line", [p.id, text, 1.6 + text.length() * 0.055])


## One physics step of somebody on foot. null: from here on they are like anyone who has lost their car.
func _mind(b: Body, p: Person) -> Cmd:
	if p.over:
		return null
	var c := Cmd.new()
	c.yaw = b.look_yaw
	c.aim_yaw = c.yaw
	p.stray.pose = 0
	if p.steps.is_empty():
		_end(p, false)
		return null
	var s: Array = p.steps[0]
	p.t += DT
	match String(s[0]):
		"go":
			if _walk(c, b, p, s[1], float(s[2]) if s.size() > 2 else 0.5) or p.t > 16.0:
				_next(p)
		"do":
			_face(c, b, s[3])
			c.stance = int(s[4]) if s.size() > 4 else 0
			p.stray.pose = int(s[1])
			if p.t > float(s[2]):
				_next(p)
		"say":
			say(p, s[1])
			_next(p)
		"run":
			(s[1] as Callable).call()
			_next(p)
		"wait":
			_face(c, b, s[3])
			p.stray.pose = int(s[2])
			if bool((s[1] as Callable).call()) or p.t > 200.0:
				_next(p)
		"own":                         # somebody else's idea: (Cmd, Body, Person) -> done
			if bool((s[1] as Callable).call(c, b, p)):
				_next(p)
		"foe":
			if _bother(c, b, p, int(s[1]), float(s[2])):
				_next(p)
		"in":
			var r := p.row
			if r == null or not cars.rows.has(r.id):
				_end(p, false)
				return null
			if _walk(c, b, p, r.xf() * (Models.seats(r.model)[0].out as Vector3), 0.7) or p.t > 14.0 and b.at().distance_to(r.at) < 5.0:
				_end(p, true)
			elif p.t > 25.0:
				_end(p, false)
				return null
		"gone":
			_end(p, true)
	return c


func _next(p: Person) -> void:
	p.steps.pop_front()
	p.t = 0.0
	p.stuck = 0.0
	p.was = Vector3.INF
	p.turn = 0.0


## back: they are in their car again, or through a door. Otherwise they stay in the street.
func _end(p: Person, back: bool) -> void:
	if p.over:
		return
	p.over = true
	people.erase(p)
	if back:
		if p.row != null and cars.rows.has(p.row.id):
			p.row.npc = true
		strays.send_off.call_deferred(p.id)
	if p.done.is_valid():
		var f := p.done
		p.done = Callable()
		f.call(back)


func _face(c: Cmd, b: Body, at: Vector3) -> void:
	var to := at - b.at()
	if Vector2(to.x, to.z).length() > 0.2:
		c.yaw = atan2(-to.x, -to.z)
		c.aim_yaw = c.yaw
		if absf(angle_difference(b.yaw, c.yaw)) > 0.5:       # turns their feet as well
			c.move = Vector2(0, 0.12)
			c.buttons = Cmd.B.WALK


## Somebody who isn't one of ours walks there with our legs: `p` keeps how they get on. True: they are there.
func lead(c: Cmd, b: Body, p: Person, to: Vector3, near: float) -> bool:
	p.t += DT
	return _walk(c, b, p, to, near)


## Toward it, round what stands there. True: they are there.
func _walk(c: Cmd, b: Body, p: Person, to: Vector3, near: float) -> bool:
	var d := (to - b.at()) * Vector3(1, 0, 1)
	if d.length() < near:
		return true
	p.stuck += DT
	if p.stuck > 0.7:
		if p.was != Vector3.INF and p.was.distance_to(b.at()) < 0.35 and p.turn <= 0.0:
			p.side = -p.side
			p.turn = 1.1 + 0.4 * fmod(p.t, 2.0)
		p.was = b.at()
		p.stuck = 0.0
	p.turn -= DT
	var yaw := atan2(-d.x, -d.z) + (1.35 * p.side if p.turn > 0.0 else 0.0)
	c.yaw = yaw
	c.aim_yaw = yaw
	c.move = Vector2(0, 1)
	c.buttons = Cmd.B.WALK if d.length() < 6.0 else 0
	return false


## Up to whoever got in their way: words through the window, fists for somebody on foot. True: that will do.
func _bother(c: Cmd, b: Body, p: Person, peer: int, long: float) -> bool:
	var o: Body = players.bodies.get(peer)
	if o == null or p.t > long or o.mode == Body.Mode.DOWN and p.t > 1.0:
		return true
	var to := o.at() - b.at()
	var rides := o.mode == Body.Mode.RIDE
	if o.at().distance_to(b.at()) > 22.0 or o.arms.armed() or rides and o.velocity.length() > 5.0:
		return true
	p.hit -= DT
	if _walk(c, b, p, o.at(), 1.5 if rides else 1.05):
		var aim := o.at() + Vector3.UP * 1.25 - b.barrel()
		c.aim_yaw = atan2(-aim.x, -aim.z)
		c.aim_pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
		c.yaw = c.aim_yaw
		c.pitch = c.aim_pitch
		if p.hit <= 0.0:
			p.hit = _dice.randf_range(0.8, 1.4) if not rides else 1.8
			if not rides:
				c.hands |= Cmd.H.FIRE
		elif rides:
			p.stray.pose = POINT if p.hit > 0.8 else TALK
	elif absf(to.y) > 2.0:
		return true
	return false


## Shots: everybody drops what they are doing.
func _shot(peer: int, _s: Variant, _seen: float) -> void:
	if not players.bodies.has(peer):
		return
	var at: Vector3 = (players.bodies[peer] as Body).at()
	for p: Person in people.duplicate():
		if p.body.at().distance_to(at) < 45.0 and not p.tough:
			_end(p, false)


# ------------------------------------------------------------------------------------------------------- a few times a second
func _tick(dt: float) -> void:
	if not is_inside_tree() or Game.state == null:
		return
	var t0 := Cost.begin()
	_haul(dt)
	for p: Person in people.duplicate():
		if p.over:
			continue
		if not players.strays.has(p.id):       # everybody left, or somebody else needed the place
			_end(p, true)
		elif p.body.mode in [Body.Mode.DOWN, Body.Mode.RISE] or p.body.stun >= Body.OUT:
			_end(p, false)
		else:
			if p.row != null and not p.over and cars.rows.has(p.row.id) and int(p.row.riders.get(0, 0)) != 0:
				Events.post(&"car_taken", [p.row.id, Players.id_of(int(p.row.riders[0])), p.id])
				say(p, "theft")
				if p.row.trip != null:
					town.release(p.row)
				if p.robbed.is_valid():
					p.robbed.call(int(p.row.riders[0]))
					continue
				p.row = null
				p.steps = [["do", PHONE, 7.0, p.body.at() + Basis(Vector3.UP, p.body.yaw) * Vector3.FORWARD * 3.0]]
				p.t = 0.0
	if Clock.tick_count % 15 == 0:
		_look(15.0 * dt)
		for j: Job in jobs.duplicate():
			_job(j, 15.0 * dt)
		for m: Array in _met.duplicate():
			_meet(m, 15.0 * dt)
	_leave -= dt
	if _leave <= 0.0:
		_leave = _dice.randf_range(8.0, 20.0)
		if balance > -6:
			_drive_off()
	Cost.end(&"works", t0)


## What needs doing?
func _look(_dt: float) -> void:
	var r := Habits.rules()
	var spots := PackedVector3Array()
	for w: Cars.Row in town.wrecks:
		if w.vel.length_squared() > 0.25:
			continue
		spots.append(w.at)
		if w.keep or w.riders.has(0) or w.pilot != null and not (w.pilot is Driver and (w.pilot as Driver).gave_up) or w.npc and w.pilot == null:
			continue
		if carried.has(w.id) or _person_of(w) != null and not _spoke.has(w.id) or jobs.any(func(j: Job) -> bool: return j.wreck == w):
			continue
		var j := _new("tow", w.at, float(r.tow))
		j.wreck = w
		_get_clear(w)
	traffic.wrecks = spots
	for i: int in control.fallen():
		if not jobs.any(func(j: Job) -> bool: return j.prop == i):
			var j := _new("fix", props.home[i].origin, float(r.crew))
			j.prop = i
			if control.posts.has(i):
				j.node = int(control.posts[i][0])
	var g: Ways.Graph = traffic.ways.graph
	var busy := float(Ways.table().hours[Clock.hour() % 24])
	for n: int in g.out:
		if int(g.out[n]) == Out.DARK and not jobs.any(func(j: Job) -> bool: return j.kind == "fix" and j.node == n):
			var j := _new("fix", (g.nodes[n].pos as Vector3) if not control.by_node.has(n) else props.home[int(control.by_node[n][0])].origin, float(r.crew))
			j.node = n
		if not (g.nodes[n].signal as Dictionary).is_empty() and (int(g.nodes[n].signal.big) < 0 or busy >= float(r.cop_busy)) and _off(g.nodes[n].pos) < float(r.cop_far) and not jobs.any(func(j: Job) -> bool: return j.kind == "cop" and j.node == n):
			var j := _new("cop", g.nodes[n].pos, float(r.cop))
			j.node = n


func _new(kind: String, at: Vector3, wait: float) -> Job:
	var j := Job.new()
	j.kind = kind
	j.at = at
	j.wait = wait * _dice.randf_range(0.8, 1.2)
	jobs.append(j)
	return j


func _person_of(r: Cars.Row) -> Person:
	for p in people:
		if p.row == r:
			return p
	return null


## Past the nose of a car to its other side.
static func _round(r: Cars.Row, side: float) -> Array:
	var z := float(Models.row(r.model).shape.nose) - 1.1
	return [["go", r.xf() * Vector3(-1.6, 0, z), 0.6], ["go", r.xf() * Vector3(side, 0, z), 0.8]]


## Whoever drove that wreck waits beside it, on the phone.
func _get_clear(w: Cars.Row) -> void:
	if not w.npc or w.pilot == null:
		return
	var side := Basis(w.q).x * 3.2         # toward the sidewalk
	var spot := w.at + side
	var steps: Array = _round(w, 3.2) + [["go", spot, 0.8], ["do", PHONE, 9.0, w.at], ["wait", func() -> bool: return not cars.rows.has(w.id) or carried.has(w.id), TALK, w.at], ["do", PHONE, 5.0, spot + side]]
	if step_out(w, steps) != null:
		w.pilot = null
		_spoke[w.id] = true


# ------------------------------------------------------------------------------------------------------------------- jobs
func _drop(j: Job) -> void:
	jobs.erase(j)
	if j.truck != null and cars.rows.has(j.truck.id):
		j.truck.keep = false
		j.truck.windows &= ~Cars.BEACON
		if j.truck.trip != null and j.worker == null:
			traffic.rushes(j.truck.trip, false)
			traffic.send(j.truck.trip, 0, PackedInt32Array())
			if (j.truck.trip as Traffic.Trip).rest > 0.0:
				(j.truck.trip as Traffic.Trip).rest = 0.1
			elif not (j.truck.trip as Traffic.Trip).errand.is_empty():
				(j.truck.trip as Traffic.Trip).errand = {}
				(j.truck.trip as Traffic.Trip).aside = 0.0


## An ambulance for somebody. The three callables: see Job.
func call_medic(at: Vector3, wait: float, alive: bool, still: Callable, board: Callable, aboard: Callable) -> Job:
	var j := _new("medic", at, wait)
	j.alive = alive
	j.still = still
	j.board = board
	j.aboard = aboard
	return j


## An armored truck for a cash machine. plan, ended: see Job. board: what it leaves there when nobody sees it.
func call_cash(at: Vector3, still: Callable, board: Callable, plan: Callable, ended: Callable) -> Job:
	var j := _new("cash", at, 0.0)
	j.still = still
	j.board = board
	j.plan = plan
	j.ended = ended
	return j


## A fire engine. The same callables.
func call_fire(at: Vector3, wait: float, still: Callable, board: Callable, plan: Callable, ended: Callable) -> Job:
	var j := call_cash(at, still, board, plan, ended)
	j.kind = "fire"
	j.wait = wait
	return j


## Is it still there to be done?
func _due(j: Job) -> bool:
	match j.kind:
		"cash", "fire":
			return bool(j.still.call())
		"medic":
			return bool(j.still.call())
		"tow":
			return cars.rows.has(j.wreck.id) and not j.wreck.riders.has(0) and (town.wrecks.has(j.wreck) or carried.has(j.wreck.id))
		"fix":
			return j.prop >= 0 and control.down(j.prop) or j.node >= 0 and int(traffic.ways.graph.out.get(j.node, 0)) in [Out.DARK, Out.COP] and int(control.said().get(j.node, 0)) != 0
		"cop":
			return traffic.ways.graph.out.has(j.node)
	return false


## The work itself.
func _do(j: Job) -> void:
	match j.kind:
		"medic", "cash", "fire":
			j.board.call(null)
		"tow":
			if not carried.has(j.wreck.id):
				town.wrecks.erase(j.wreck)
				cars.remove(j.wreck.id)
			cleared += 1
		"fix":
			if j.prop >= 0:
				props.put_back(j.prop)
			if j.node >= 0 and not (control.by_node.get(j.node, []) as Array).any(func(i: int) -> bool: return control.down(i)):
				town.lights(j.node, Out.WORKS)
			mended += 1
			control.look()


func _job(j: Job, dt: float) -> void:
	var r := Habits.rules()
	j.t += dt
	if j.state < 3 and not _due(j) and j.worker == null:
		_drop(j)
		return
	match j.state:
		0:
			j.wait -= dt
			if j.wait > 0.0 or jobs.any(func(o: Job) -> bool: return o != j and o.kind == j.kind and o.state in [1, 2, 3]):
				return
			if _off(j.at) > float(r.work_far):      # nobody sees whether it took a truck
				if j.kind != "cop":
					_do(j)
				_drop(j)
			elif _send(j):
				j.state = 1
				j.t = 0.0
			else:
				j.wait = 9.0
				if j.kind != "cop" and _off(j.at) > 60.0:
					_do(j)
					_drop(j)
		1:
			var t: Traffic.Trip = j.truck.trip if cars.rows.has(j.truck.id) else null
			if t == null or j.t > 100.0 or t.errand.is_empty():
				j.wait = 20.0                  # stolen, stuck or in a crash itself: they send another
				j.state = 0
				var was := j.truck
				j.truck = null
				if was != null and cars.rows.has(was.id):
					was.keep = false
					if was.trip != null:
						traffic.rushes(was.trip, false)
						traffic.send(was.trip, 0, PackedInt32Array())
						(was.trip as Traffic.Trip).errand = {}
						(was.trip as Traffic.Trip).aside = 0.0
			elif t.rest > 0.0:
				_begin(j)
		2:
			if j.worker == null or j.worker.over:
				_drop(j)
		3:
			pass                               # _haul()


## The truck stands: out with whoever drives it.
func _begin(j: Job) -> void:
	var r := Habits.rules()
	var t: Traffic.Trip = j.truck.trip
	j.state = 2
	j.t = 0.0
	t.rest = 400.0
	traffic.rushes(t, false)
	if j.kind == "fire":               # the lights stay on
		j.truck.windows = j.truck.windows & ~Cars.BEACON | 64
	elif not j.kind in ["cop", "cash"]:
		j.truck.windows = j.truck.windows & ~Cars.BEACON | 64
	var finish := func(back: bool) -> void:
		j.worker = null
		if not back:                       # shot at, run down or robbed of their truck: it stays where it is
			if cars.rows.has(j.truck.id) and j.truck.trip != null:
				town.release(j.truck)
				if not town.wrecks.has(j.truck):
					town.wrecks.append(j.truck)
			if j.kind == "cop" and int(control.said().get(j.node, 0)) == Out.COP:
				town.lights(j.node, Out.DARK)
		_drop(j)
		if j.ended.is_valid():
			var f := j.ended
			j.ended = Callable()
			f.call(back)
	var steps: Array = []
	var id := 0
	match j.kind:
		"cash", "fire":
			steps = j.plan.call(j)
		"tow":
			var side := Basis(j.wreck.q).x * 2.2
			if (j.truck.at - (j.wreck.at + side)).dot(Basis(j.truck.q).x) < (j.truck.at - (j.wreck.at - side)).dot(Basis(j.truck.q).x):
				side = -side
			steps = [["go", j.wreck.at + side, 0.9], ["say", "tow"], ["do", HANDS, float(r.tow_for), j.wreck.at], ["run", func() -> void: _hook(j)],
				["wait", func() -> bool: return j.state != 3, POINT, j.wreck.at], ["say", "done"], ["in"]]
		"fix":
			steps = [["go", j.at, 1.0], ["say", "fix"], ["do", HANDS, float(r.crew_for), j.at], ["run", func() -> void:
				if _due(j):
					_do(j)], ["say", "done"], ["do", TALK, 1.5, j.at], ["in"]]
		"medic":
			var by := j.at + ((j.truck.at - j.at) * Vector3(1, 0, 1)).normalized() * 0.75
			steps = [["go", by, 0.55], ["say", "medic"], ["do", HANDS, 5.0, j.at, 1], ["say", "medic_go"], ["run", func() -> void: j.board.call(j.truck)],
				["wait", j.aboard, TALK, j.at], ["in"]] if j.alive else [["go", by, 0.55], ["do", HANDS, 3.5, j.at, 1], ["say", "medic_dead"], ["do", HANDS, 3.0, j.at, 1],
				["run", func() -> void: j.board.call(j.truck)], ["in"]]
		"cop":
			var spot := _island(j.node)
			id = Officer.id_of(j.truck.id, 0)
			steps = [["go", spot, 0.6], ["say", "cop"], ["run", func() -> void: town.lights(j.node, Out.COP)]]
			for k in 40:                       # one way, then the other
				steps.append(["wait", _flips(j.node), POINT if k % 2 == 0 else TALK, spot + Vector3([4.0, 0.0, -4.0, 0.0][k % 4], 0, [0.0, 4.0, 0.0, -4.0][k % 4])])
			steps.append(["in"])
	j.worker = step_out(j.truck, steps, finish, id)
	if j.worker == null:
		if j.kind != "cop":
			_do(j)
		_drop(j)
	elif j.kind == "cash":
		j.worker.tough = true


## Until the officer lets the other side go, or isn't needed any more.
func _flips(n: int) -> Callable:
	var g: Ways.Graph = traffic.ways.graph
	var each := float(Habits.rules().cop_green)
	return func() -> bool:
		if int(g.out.get(n, 0)) != Out.COP:
			return true
		return fposmod(town.now(), each) < 0.1


## Where in the crossing somebody can stand without a car driving through them.
func _island(n: int) -> Vector3:
	var mid: Vector3 = traffic.ways.graph.nodes[n].pos
	var best := mid
	var most := -1.0
	for x in range(-4, 5):
		for z in range(-4, 5):
			var at := mid + Vector3(x, 0, z)
			var free := INF
			for p: Ways.Piece in traffic.ways.at_node.get(n, []):
				for q in p.pts:
					free = minf(free, Vector2(q.x - at.x, q.z - at.z).length())
			free = minf(free, 2.2) - 0.04 * Vector2(x, z).length()
			if free > most:
				most = free
				best = at
	return best


# ------------------------------------------------------------------------------------------------------- how the truck comes
## Sends one there, from round a corner. False: no way to come, or no room to stop.
func _send(j: Job) -> bool:
	var stop := _stop_at(j)
	if stop.is_empty():
		return false
	var to: Ways.Piece = stop[0]
	# Backward from there until nobody sees it start.
	var seen := {to: true}
	var from: Array = [[to, PackedInt32Array([to.lane]), float(stop[1])]]
	var tries := 0
	while not from.is_empty() and tries < 400:
		tries += 1
		var e: Array = from.pop_front()
		var p: Ways.Piece = e[0]
		var s := p.length * 0.4 if p != to else float(stop[1]) - 70.0
		if s > 6.0 and p.length - s > 16.0 and float(e[2]) > 90.0 and _off(p.at(s)[0]) > 135.0:
			var r: Cars.Row = town.send_out(TRUCKS[j.kind], p, s, 120.0, -1 if j.kind != "cop" else 0)
			if r != null:
				var t: Traffic.Trip = r.trip
				traffic.send(t, 0, e[1])
				traffic.order(t, j.kind, to, stop[1], stop[2], 400.0)
				r.keep = true
				if j.kind in ["medic", "fire"]:
					r.windows |= Cars.BEACON
					traffic.rushes(t, true)
				j.truck = r
				return true
		if float(e[2]) > 1100.0:
			continue
		for n: Ways.Piece in _into.get(p, []):
			if not seen.has(n.from) and n.from.other != p:
				seen[n.from] = true
				from.append([n.from, PackedInt32Array([n.from.lane]) + (e[1] as PackedInt32Array), float(e[2]) + n.from.length])
	return false


## [lane, m along it, m left of it]
func _stop_at(j: Job) -> Array:
	var best: Array = []
	var least := INF
	if j.kind == "cop":                    # just past the crossing
		for p: Ways.Piece in traffic.ways.lanes:
			if not _into.has(p) or p.length < 60.0 or (_into[p][0] as Ways.Piece).node != j.node or p.right != null:
				continue
			var d := _off(p.at(18.0)[0]) + 40.0 * float(p.across <= 0.0)
			if d < least:
				least = d
				best = [p, 18.0, -0.7]
		return best
	for e: Array in _near(_lanes, j.at, 30.0):
		var p: Ways.Piece = e[0]
		var s: float = e[1]
		if s < 9.0 or s > p.length - 12.0 or p.right != null or absf((e[2] as Vector3).y - j.at.y) > 2.5:
			continue
		var on := p.at(s)
		var to: Vector3 = (j.at - (on[0] as Vector3)) * Vector3(1, 0, 1)
		var along := to.dot(on[1])
		var aside := absf(to.x * (on[1] as Vector3).z - to.z * (on[1] as Vector3).x)
		var bad := aside
		if j.kind == "fire":               # not into it
			if absf(along) < 11.0 or absf(along) > 24.0:
				continue
			bad = aside + absf(absf(along) - 13.0)
		elif j.kind == "tow":                # the wreck behind it, with room to pull
			if along > -10.5 or along < -26.0:
				continue
			bad = aside * 1.6 + absf(along + 17.0)
		else:
			bad = aside + absf(along)
		if bad < least:
			least = bad
			best = [p, s, -0.4 if j.kind != "tow" else 0.0]
	return best


# --------------------------------------------------------------------------------------------------------------- the winch
func _hook(j: Job) -> void:
	if not cars.rows.has(j.wreck.id) or j.wreck.riders.has(0) or j.truck.trip == null:
		j.state = 2
		return
	town.wrecks.erase(j.wreck)
	j.wreck.pilot = null
	j.wreck.npc = false
	j.wreck.trip = j.truck.trip            # on rails from now on, the truck's
	j.wreck.signals = 0
	j.from = Transform3D(Basis(j.wreck.q), j.wreck.at)
	j.state = 3
	j.t = 0.0
	carried[j.wreck.id] = [j.truck, null]
	if j.wreck.tows != 0:              # its trailer stays behind
		cars.towing.cut(j.wreck.tows)


## Where it stands on the deck, in the truck's space.
func _on_deck(truck: Cars.Row, w: Cars.Row) -> Transform3D:
	var s: Dictionary = Models.row(truck.model).shape
	var own: Dictionary = Models.row(w.model).shape
	return Transform3D(Basis(), Vector3(0, float(s.flat) - float(s.ride) + float(own.ride), (float(s.bed[0]) + float(s.bed[1])) * 0.5 + 0.15 - (float(own.nose) + float(own.back)) * 0.5))


func _haul(dt: float) -> void:
	for j in jobs:
		if j.state != 3:
			continue
		if not cars.rows.has(j.wreck.id) or not cars.rows.has(j.truck.id) or j.truck.trip == null:
			j.state = 2
			continue
		j.t += dt
		var w := j.wreck
		var rig := j.truck.xf()
		var deck := _on_deck(j.truck, w)
		var s: Dictionary = Models.row(j.truck.model).shape
		var half := (float(Models.row(w.model).shape.back) - float(Models.row(w.model).shape.nose)) * 0.5
		var foot := rig * Transform3D(Basis(), Vector3(0, float(Models.row(w.model).shape.ride) - float(s.ride), float(s.back) + half + 0.5))
		var first := maxf(foot.origin.distance_to(j.from.origin), 0.1)
		var then := maxf(foot.origin.distance_to((rig * deck).origin), 0.1)
		var m := j.t * WINCH
		var at: Transform3D
		if m < first:
			var k := m / first
			at = Transform3D(Basis(j.from.basis.get_rotation_quaternion().slerp(_same_way(j.from.basis, foot.basis), smoothstep(0.0, 1.0, k))), j.from.origin.lerp(foot.origin, k))
		else:
			var k := minf((m - first) / then, 1.0)
			at = foot.interpolate_with(rig * deck, k)
			at.basis = Basis(_same_way(j.from.basis, foot.basis)) * Basis(Vector3.RIGHT, 0.14 * sin(k * PI) * (1.0 if foot.basis.z.dot(j.from.basis.z) > 0.0 else -1.0))
		_move(w, at, Vector3.ZERO)
		if m > first + then:
			carried[w.id] = [j.truck, rig.affine_inverse() * at]
			_do(j)
			j.state = 2
	for id: int in carried.keys():
		var truck: Cars.Row = carried[id][0]
		if not cars.rows.has(id):
			carried.erase(id)
		elif not cars.rows.has(truck.id):
			carried.erase(id)
			cars.remove(id)                # off the map with it
		elif truck.trip == null:
			let_go(cars.rows[id])
		elif carried[id][1] != null:
			_move(cars.rows[id], truck.xf() * (carried[id][1] as Transform3D), truck.vel)


## Nose or tail first, whichever way it lay.
static func _same_way(from: Basis, to: Basis) -> Quaternion:
	return (to if from.z.dot(to.z) > 0.0 else to * Basis(Vector3.UP, PI)).get_rotation_quaternion()


func _move(r: Cars.Row, at: Transform3D, vel: Vector3) -> void:
	r.at = at.origin
	r.q = at.basis.get_rotation_quaternion()
	r.vel = vel
	r.spin = Vector3.ZERO
	r.moved = 0.0
	if Clock.tick_count % 2 == 0:
		r.look = Cars.look(r)
		Game.cars.set_motion(r.id, r.at.x, r.at.y, r.at.z, vel, r.look, 5.0)


## Off the truck: somebody hit it, or drove off with it.
func let_go(r: Cars.Row) -> void:
	carried.erase(r.id)
	r.trip = null
	r.moved = 99.0
	if not town.wrecks.has(r):
		town.wrecks.append(r)


# ------------------------------------------------------------------------------------------------------ crashes and tempers
func _crashed(a: Traffic.Trip, b: Traffic.Trip) -> void:
	var ra: Cars.Row = cars.rows.get(a.id)
	var rb: Cars.Row = cars.rows.get(b.id)
	if ra == null or rb == null or ra.car == null or rb.car == null:       # too far off for metal
		return
	town.derail(ra)
	town.derail(rb)
	_met.append([ra, rb, 0.0])


## Both stand: out they get, and look at it together.
func _meet(m: Array, dt: float) -> void:
	var a: Cars.Row = m[0]
	var b: Cars.Row = m[1]
	m[2] = float(m[2]) + dt
	if not cars.rows.has(a.id) or not cars.rows.has(b.id) or float(m[2]) > 9.0 or not a.npc or not b.npc:
		_met.erase(m)
		return
	if float(m[2]) < 1.6 or a.vel.length() > 0.5 or b.vel.length() > 0.5:
		return
	_met.erase(m)
	var mid := (a.at + b.at) * 0.5
	var long := _dice.randf_range(float(Habits.rules().trade[0]), float(Habits.rules().trade[1]))
	var first := true
	for r: Cars.Row in [a, b]:
		if r.pilot == null or Models.bare(r.model):
			continue
		var out := (r.xf() * (Models.seats(r.model)[0].out as Vector3) - mid) * Vector3(1, 0, 1)
		var spot := mid + out.normalized() * maxf(out.length() * 0.6, 2.4)
		var steps: Array = [["go", spot, 0.8], ["say", "crash" if first else "answer"], ["do", TALK if first else POINT, long * 0.4, mid], ["do", PHONE if first else TALK, long * 0.6, mid], ["in"]]
		if not first:
			steps.push_front(["do", 0, 1.8, mid])
		_pause(r, steps)
		first = false


## Out for a moment with the engine off. Whoever is quicker than them has a car with the key in it.
func _pause(r: Cars.Row, steps: Array) -> Person:
	var p := step_out(r, steps, func(back: bool) -> void:
		if back and cars.rows.has(r.id) and r.trip == null and not r.riders.has(0):
			town.set_off(r))
	if p == null:
		return null
	_spoke[r.id] = true
	r.pilot = null
	r.signals = Cars.F.LEFT | Cars.F.RIGHT
	if r.car != null:
		r.car.driven = false
		r.car.park()
	if not town.wrecks.has(r):
		town.wrecks.append(r)
	return p


## You ran into them. They would like to see what you did.
func bumped(r: Cars.Row) -> void:
	if _spoke.has(r.id) or not r.npc or r.pilot == null or _dice.randf() > 0.6:
		return
	var who := 0
	var least := 14.0
	for peer: int in players.bodies:
		var d := (players.bodies[peer] as Body).at().distance_to(r.at)
		if d < least:
			least = d
			who = peer
	if who == 0:
		return
	_spoke[r.id] = true
	Clock.after(2.2, func() -> void:
		if is_inside_tree() and cars.rows.has(r.id) and r.npc and r.pilot != null and r.trip == null and r.vel.length() < 0.6 and players.bodies.has(who):
			var at := (players.bodies[who] as Body).at()
			var face := r.at + (at - r.at).normalized() * 1.0
			var hard := _dice.randf() < 0.3
			_pause(r, [["say", "look"], ["go", r.at + (at - r.at).normalized() * 2.9, 0.7], ["do", POINT, 2.5, r.at], ["foe", who, 7.0] if hard else ["do", TALK, 3.5, face], ["say", "enough"], ["in"]]))


## Behind you for too long.
func _raged(t: Traffic.Trip, at: int) -> void:
	var r: Cars.Row = cars.rows.get(t.id)
	if r == null or Models.bare(r.model) or r.keep or _spoke.has(r.id) or bool(Models.row(r.model).has("works")):
		return
	var who := 0
	var least := 12.0
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		var d := b.at().distance_to(r.at) - (4.0 if at != 0 and b.ride == at else 0.0)
		if d < least and not b.arms.armed():
			least = d
			who = peer
	if who == 0:
		return
	var rides := (players.bodies[who] as Body).mode == Body.Mode.RIDE
	town.release(r)
	r.npc = true
	if _pause(r, [["say", "car" if rides else "rage"], ["foe", who, 11.0 if rides else 16.0], ["say", "enough"], ["in"]]) == null:
		town.set_off(r)
	else:
		rages += 1


# --------------------------------------------------------------------------------------------------------------- the curb
## The places along a lane: [m along it, m left of its line], those behind one another first to last.
func _places(p: Ways.Piece) -> Array:
	if _bays_of.has(p):
		return _bays_of[p]
	var out: Array = []
	if p.right == null:
		var s := 14.0
		var known := {}
		while s < p.length:
			for b: Dictionary in _near(_bays, p.at(s)[0], 14.0):
				if known.has(b):
					continue
				var at := Vector3(float(b.x), float(b.y), float(b.z))
				var m := Driver._nearest(p, at)
				var on := p.at(m)
				var off: Vector3 = at - (on[0] as Vector3)
				var dir: Vector3 = on[1]
				var side := off.x * dir.z - off.z * dir.x
				if side < -1.4 and side > -4.2 and absf(off.dot(dir)) < 0.6 and absf(Vector3(-sin(float(b.yaw)), 0, -cos(float(b.yaw))).dot(dir)) > 0.95:
					known[b] = true
					out.append([m, side])
			s += 20.0
		out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_bays_of[p] = out
	return out


func _empty(at: Vector3, r: float) -> bool:
	for o: Cars.Row in cars.rows.values():
		if o.trip == null and absf(o.at.x - at.x) < r and absf(o.at.z - at.z) < r:
			return false
	return true


static func _bay(p: Ways.Piece, e: Array) -> Vector3:
	var on := p.at(float(e[0]))
	var dir: Vector3 = on[1]
	return (on[0] as Vector3) + Vector3(dir.z, 0, -dir.x) * float(e[1])


## A free place ahead with a free one behind it to swing in through. Vector2(m along, side), x < 0: none.
func _spot(t: Traffic.Trip, p: Ways.Piece) -> Vector2:
	if balance > 6 or Models.bare(t.model) or Models.row(t.model).has("works") or bool((Models.row(t.model).shape as Dictionary).get("police", false)):
		return Vector2(-1, 0)
	var list := _places(p)
	if list.size() < 3:
		return Vector2(-1, 0)
	for n in 3:
		var k := _dice.randi_range(1, list.size() - 1)
		if float(list[k][0]) < t.s + 32.0 or float(list[k][0]) - float(list[k - 1][0]) > 9.0:
			continue
		if _empty(_bay(p, list[k]), 5.0) and _empty(_bay(p, list[k - 1]), 5.5):
			return Vector2(float(list[k][0]), float(list[k][1]))
	return Vector2(-1, 0)


func _halted(t: Traffic.Trip) -> void:
	var r: Cars.Row = cars.rows.get(t.id)
	if r == null:
		return
	if t.errand.kind == "park":
		_park.call_deferred(r)


## From now on it is one of those that stand about.
func _park(r: Cars.Row) -> void:
	if not cars.rows.has(r.id) or r.trip == null:
		return
	town.release(r)
	r.signals = 0
	r.pilot = null
	parks += 1
	balance += 1
	var door := _door_near(r.at)
	var done := func(_back: bool) -> void:
		r.npc = false
	if step_out(r, [["do", 0, 0.5, r.at], ["go", door, 0.9], ["gone"]] if door != Vector3.INF else [["do", PHONE, 4.0, r.at]], done) == null:
		r.npc = false
	Game.state.entities.add(r.id, Cells.at(r.at.x, r.at.z))
	r.whose = true
	if r.car != null:
		r.car.driven = false
		r.car.park()
	cars._keep(r)
	cars.parked.emit(r)
	r.look = Cars.look(r)
	Game.cars.set_motion(r.id, r.at.x, r.at.y, r.at.z, Vector3.ZERO, r.look, 6.0)


func _door_near(at: Vector3) -> Vector3:
	var best := Vector3.INF
	var least := 42.0
	for d: Dictionary in _near(_doors, at, 42.0):
		var p := Vector3(float(d.x), float(d.y), float(d.z))
		var far := p.distance_to(at)
		if far < least and absf(p.y - at.y) < 2.0:
			least = far
			best = p + Vector3(sin(float(d.yaw)), 0, cos(float(d.yaw))) * 0.9
	return best


## Somebody comes out of a door, gets into one of the cars at the curb and is off.
func _drive_off() -> void:
	var near: Array = []
	for r: Cars.Row in cars.near_:
		if r.trip != null or r.keep or r.npc or r.pilot != null or not r.riders.is_empty() or r.used >= 0.0 or r.owner >= 0 or r.whose or Models.bare(r.model) or r.theft.has("mine") \
				or r.car == null or r.shape != null or r.vel.length_squared() > 0.01 or r.sec & Cars.Lock.ALARM or _off(r.at) > 90.0:
			continue
		near.append(r)
	if near.is_empty() or strays == null:
		return
	var r: Cars.Row = near[_dice.randi() % near.size()]
	var way := _way_out(r)
	var door := _door_near(r.at)
	if way.is_empty() or door == Vector3.INF or _off(door) > SEEN * 0.6:
		return
	r.keep = true
	r.npc = false
	var p := _person(Strays.id_of(r.id), door + Vector3.UP * 0.1, 0.0, [["in"]])
	if p == null:
		r.keep = false
		return
	p.row = r
	p.done = func(back: bool) -> void:
		r.keep = false
		if back and cars.rows.has(r.id) and not r.riders.has(0):
			_pull_out(r, 0)


## [lane, m along it, m left of its line] if the way out is clear.
func _way_out(r: Cars.Row) -> Array:
	for e: Array in _near(_lanes, r.at, 12.0):
		var p: Ways.Piece = e[0]
		if absf(float(e[1]) - Driver._nearest(p, r.at)) > 9.0 or p.length - float(e[1]) < 26.0 or p.right != null:
			continue
		for b: Array in _places(p):
			if _bay(p, b).distance_to(r.at) < 1.6:
				var on := p.at(float(b[0]))
				if (Basis(r.q) * Vector3.FORWARD).dot(on[1]) < 0.95:
					return []                  # it stands the wrong way round
				var ahead := (on[0] as Vector3) + (on[1] as Vector3) * 6.6 + (_bay(p, b) - (on[0] as Vector3))
				return [p, float(b[0]), float(b[1])] if _empty(ahead, 3.2) else []
	return []


## In they sit and wait for a gap.
func _pull_out(r: Cars.Row, tries: int) -> void:
	if not is_inside_tree() or not cars.rows.has(r.id) or r.trip != null or r.riders.has(0):
		return
	var way := _way_out(r)
	r.npc = true
	r.signals = Cars.F.LEFT
	if way.is_empty() or tries > 24:
		r.npc = false
		r.signals = 0
		return
	if not town.back_on(r, way[0], way[1]):
		Clock.after(1.0, _pull_out.bind(r, tries + 1))
		return
	var t: Traffic.Trip = r.trip
	t.v = 0.0
	t.side = way[2]
	t.aside = 0.0
	t.blink = -1
	r.sec = 0
	Game.state.entities.remove(r.id)
	leaves += 1
	balance -= 1


# ----------------------------------------------------------------------------------------------------------------- the bus
## Which lane each shelter belongs to, and how far over the bus goes to get to the curb: src/actors/spots.gd keeps that free.
func _find_stops() -> void:
	var bays: Array = players.spots.data.get("bays", [])
	for i in props.list.size() if props != null else 0:
		if String(props.list[i][0]) != "shelter":
			continue
		var at := props.home[i].origin
		var best: Array = []
		var least := 9.0
		for e: Array in _near(_lanes, at, 16.0):
			var p: Ways.Piece = e[0]
			var s := Driver._nearest(p, at)
			var on := p.at(s)
			var off: Vector3 = at - (on[0] as Vector3)
			var dir: Vector3 = on[1]
			var side := off.x * dir.z - off.z * dir.x
			if side < -1.5 and side > -least and p.right == null and absf(off.dot(dir)) < 1.0 and absf(off.y) < 2.0:
				least = -side
				best = [p, s]
		if not best.is_empty() and float(best[1]) > 16.0 and (best[0] as Ways.Piece).length - float(best[1]) > 14.0:
			(traffic.bus_stops.get_or_add(best[0], []) as Array).append(float(best[1]))
			var on: Array = (best[0] as Ways.Piece).at(float(best[1]))
			for b: Dictionary in bays:
				var off := Vector3(float(b.x), 0, float(b.z)) - (on[0] as Vector3) * Vector3(1, 0, 1)
				var side := off.x * (on[1] as Vector3).z - off.z * (on[1] as Vector3).x
				if absf(off.dot(on[1])) < 12.0 and side < -1.6 and side > -4.5:
					traffic.bus_bays[[best[0], float(best[1])]] = side + 0.25      # wider than a car
					break
