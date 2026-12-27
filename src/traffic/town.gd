extends Node
## Puts the traffic (src/traffic/traffic.gd) on the streets: every trip is a row in src/vehicles/cars.gd like any other car,
## so it is drawn, heard, shared and driven into the same way. Host only; for a client these are cars the host has.
##
##   on rails   the row goes where its trip goes. Near a player it has a car like all others, frozen
##   derailed   something hit it: a real car from then on, with a driver who stops, waits, and tries to get back on the road

const Weather := preload("res://src/world/weather.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Hull := preload("res://src/vehicles/hull.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Models := preload("res://src/vehicles/models.gd")
const Driver := preload("res://src/traffic/driver.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const Signs := preload("res://src/traffic/control.gd")
const Works := preload("res://src/traffic/works.gd")
const Habits := preload("res://src/traffic/habits.gd")
const Hauls := preload("res://src/traffic/hauls.gd")
const Crossing := preload("res://src/traffic/crossing.gd")
const Props := preload("res://src/props/props.gd")
const Strays := preload("res://src/pop/strays.gd")
const NEAR := 60.0                 # m from which they are told a little less exactly
const LEAD := 0.12                 # m off a course may start out on purpose
const FAR := 150.0                 # m from everybody: told loosely
const FAR_LOOSE := 1.0
const BULLET := 150.0              # J that leave a mark on a traffic light
const LOST := 160.0                # m from everyone where a wreck is cleared away
const WRECKS := 12                 # more than that and the oldest go sooner
const SCARE := 45.0                # m a shot is heard by drivers

var cars: Cars
var players: Players
var graph: Ways.Graph
var traffic: Traffic = null        # host only
var _ways: Ways = null
var busy := 1.0                    # times the usual traffic; set_busy()
var night := false                 # lights on
var weather: Weather = null
var wrecks: Array = []             # rows with a Driver, or left behind by one
var props: Props = null            # these three are set before it goes into the tree
var strays: Strays = null
var combat: Node = null
var residents: Node = null         # who drives; src/pop/residents.gd
var control: Signs = null          # signs and lights, on every machine
var works: Works = null
var hauls := Hauls.new()           # host: trailers and what lies in beds
var crossing: Crossing = null      # host, where there is a car ferry
var _sweep := 0.0
var _still: Dictionary = {}        # car -> [where, its circles], for those that stand


func setup(p_cars: Cars, p_players: Players, roads: Dictionary) -> void:
	cars = p_cars
	players = p_players
	graph = Ways.Graph.from_data(roads)


func _ready() -> void:
	process_physics_priority = -9      # just before the cars
	if props != null:
		control = Signs.new()
	Net.calls.on(&"lights", _told_lights)
	if not Net.is_host():
		if control != null:
			control.setup(graph, props)
			Clock.tick.connect(_watch)
		return
	traffic = Traffic.new(Ways.new(graph), Game.state.rng.stream("traffic"))
	if control != null:
		control.setup(graph, props, traffic.ways)
		traffic.control = control
		props.struck.connect(_struck)
		Clock.tick.connect(_watch)
		Net.player_ready.connect(_welcome)
	hauls.setup(self)
	traffic.who = _who
	traffic.keeps = func(t: Traffic.Trip) -> bool:
		var r: Cars.Row = cars.rows.get(t.id)
		return r != null and (r.keep or not r.riders.is_empty())
	traffic.time = now()
	traffic.came.connect(_came)
	traffic.left.connect(_left)
	traffic.honked.connect(func(t: Traffic.Trip) -> void:
		if cars.rows.has(t.id):
			(cars.rows[t.id] as Cars.Row).honk = traffic.rng.randf_range(0.25, 0.7))
	cars.hurt.connect(derail)
	cars.tugged.connect(derail)
	players.fired.connect(func(_peer: int, _s: Variant, _seen: float) -> void: _shot(_peer))
	traffic.want = _wanted()
	if strays != null and props != null:
		works = Works.new()
		works.setup(self, props, strays)
		works.combat = combat
		add_child(works)
	if not Crossing.Boats.lines.is_empty():
		crossing = Crossing.new()
		crossing.setup(self)
	_look()
	traffic.fill()
	Clock.tick.connect(_tick)


## The lanes as something to drive on, on any machine: a guest has no traffic of its own but may ask for the way.
func ways() -> Ways:
	if traffic != null:
		return traffic.ways
	if _ways == null:
		_ways = Ways.new(graph)
	return _ways


func _exit_tree() -> void:
	Net.calls.off(&"lights")
	if Clock.tick.is_connected(_watch):
		Clock.tick.disconnect(_watch)
	if _ways != null:
		_ways.close()
		_ways = null
	if crossing != null:
		crossing.close()
		crossing = null
	if traffic != null:
		Clock.tick.disconnect(_tick)
		traffic.left.disconnect(_left)
		traffic.ways.close()
		traffic.control = null
		traffic.who = Callable()
		traffic = null


## What the traffic lights go by, the same on every machine.
static func now() -> float:
	return Clock.tick_count * Clock.DT


# --------------------------------------------------------------------------------------------------------- signs and lights
func _watch(_dt: float) -> void:
	if Clock.tick_count % 8 == 0 and Game.state != null:
		control.look()


## Host: what a crossing's lights do from now on (Ways.Graph.Out).
func lights(n: int, state: int) -> void:
	Net.calls.send(&"lights", {n: state})


func _told_lights(_from: int, x: Dictionary) -> void:
	if control != null:
		for n: int in x:
			control.say(n, x[n])


func _welcome(peer: int) -> void:
	if peer != Net.my_peer() and not control.said().is_empty():
		Net.calls.send(&"lights", control.said(), peer)


func _struck(i: int, _at: Vector3, energy: float) -> void:
	if energy > BULLET and control.hurt(i):
		lights(int(control.posts[i][0]), Ways.Graph.Out.DARK)


## Somebody from here who could be driving about right now.
func _who() -> Dictionary:
	if residents == null or residents.lives.is_empty():
		return {}
	for n in 12:
		var l: Object = residents.lives[traffic.rng.randi() % residents.lives.size()]
		if l.one.car != "" and l.mode == 0:          # indoors, as far as anybody can tell
			var knows: Array = []
			for door: int in [l.one.home, l.one.work]:
				if door >= 0:
					knows.append(residents.walks.door(door))
			return {"slot": l.one.slot, "age": l.one.age, "traits": l.one.traits, "knows": knows}
	return {}


func _wanted() -> int:
	var t: Dictionary = Ways.table()
	return roundi(float(t.cars) * float(t.hours[Clock.hour() % 24]) * busy)


## More or less traffic from now on. 0 takes what there is off the streets at once.
func set_busy(k: float) -> void:
	busy = k
	if traffic == null:
		return
	traffic.want = _wanted()
	if k <= 0.0:
		for t in traffic.trips.duplicate():
			if t.duty == 0:
				traffic.remove(t)
		if crossing != null:
			crossing.clear()


func _shot(peer: int) -> void:
	if players.bodies.has(peer):
		traffic.scare((players.bodies[peer] as Body).at(), SCARE)


# ------------------------------------------------------------------------------------------------------------- the rows
func _came(t: Traffic.Trip) -> void:
	var r := Cars.Row.new()
	r.id = Game.state.ids.mint(Ids.Kind.CAR)
	t.id = r.id
	r.model = t.model
	r.color = t.color
	r.npc = true
	_dress(r, t)
	cars.take_in(r)
	hauls.pack(r, t)


func _left(t: Traffic.Trip) -> void:
	var r: Cars.Row = cars.rows.get(t.id)
	if r != null and r.trip == t:
		hauls.gone(r)
		cars.remove(t.id)


## A trip's numbers as a car's.
func _dress(r: Cars.Row, t: Traffic.Trip) -> void:
	r.trip = t
	r.at = t.at + Vector3.UP * float(Models.row(t.model).shape.ride)
	r.q = Basis.looking_at(t.dir).get_rotation_quaternion()
	if Models.bike(t.model):
		r.tilt = lerpf(r.tilt, clampf(-atan(t.v * t.v * t.bend / 9.81), -0.7, 0.7), 0.35)
		r.q = r.q * Quaternion(Vector3.FORWARD, r.tilt)
	r.vel = t.dir * t.v
	r.spin = Vector3.UP * t.bend * t.v
	r.signals = [Cars.F.LEFT, 0, Cars.F.RIGHT, Cars.F.LEFT | Cars.F.RIGHT][t.signals + 1]


func _look() -> void:
	var e := PackedVector3Array()
	for b: Body in players.bodies.values():
		e.append(b.at())
	traffic.eyes = e


func _tick(dt: float) -> void:
	if Game.state == null:             # the world is being put away
		return
	var t0 := Cost.begin()
	if Clock.tick_count % 90 == 0:
		traffic.want = _wanted()
	_look()
	_in_the_way()
	if weather != null:                # lights on, and nobody races in a downpour or a fog
		night = weather.gloomy
		traffic.wet = float(weather.values.rain)
		traffic.pace = 1.0 - 0.20 * float(weather.values.rain) - 0.35 * float(weather.values.fog)
	traffic.hour = fposmod(Clock.game_s / 3600.0, 24.0)
	traffic.time = now() - dt
	traffic.step(dt)
	for t in traffic.trips:
		if t.owed == 0.0:              # it moved
			var r: Cars.Row = cars.rows.get(t.id)
			if r != null and r.trip == t:
				_dress(r, t)
				r.moved = 0.0
				_share(r, t)
	if crossing != null:
		crossing.step(dt)
	hauls.step(dt)
	_clear_up(dt)
	Cost.end(&"traffic", t0)


## m to the nearest player, more or less.
func _away(at: Vector3) -> float:
	var least := INF
	for e: Vector3 in traffic.eyes:
		least = minf(least, maxf(absf(e.x - at.x), absf(e.z - at.z)))
	return least


## Tells everyone only what they couldn't work out from the last word: most of the time it goes straight on.
func _share(r: Cars.Row, t: Traffic.Trip) -> void:
	var flags := (r.windows & Cars.BEACON) << 1 | int(t.a < (-0.6 if t.told.is_empty() or int(t.told[5]) & 1 == 0 else -0.25) or t.v < 0.1) | (t.signals + 1) << 10 | int(r.honk > 0.0) << 3 | int(night) << 4 | int(t.v > 0.05) << 5
	for s: int in r.riders:
		if s < 4:
			flags |= int(r.riders[s]) << 6 + s * 8
	var yaw := atan2(-t.dir.x, -t.dir.z)
	var due := t.told.is_empty() or int(t.told[5]) != flags
	if not due:
		var ago := (Clock.tick_count - int(t.told[0])) * Clock.DT
		var loose := 0.1 if t.close else 0.25
		var away := _away(r.at) if not t.close else 0.0
		if away > NEAR:                # a word less for these is one more for those one can see
			loose = FAR_LOOSE if away > FAR else lerpf(0.25, 0.5, (away - NEAR) / (FAR - NEAR))
		var off := ((t.told[1] as Vector3) + (t.told[2] as Vector3) * ago).distance_squared_to(r.at)
		due = off > loose * loose
		due = due or absf(r.tilt - float(t.told[6])) > 0.07
		due = due or absf(angle_difference(float(t.told[3]) + float(t.told[4]) * minf(ago, 0.25), yaw)) > (0.035 if t.close else 0.08)
		# Far off nobody sees a meter, and there are so many of them that the near ones would have to wait for their word.
		if due and off < FAR_LOOSE * FAR_LOOSE and away > FAR:
			due = false
	if due or t.close:
		r.look = cars.trip_look(r, t.a, t.bend, night)
	if due:
		var vel := r.vel if t.v > 0.05 else Vector3.ZERO
		if t.v > 0.05 and absf(t.a) > 0.2:
			# A word is a straight line at one speed. The one it will have in a moment keeps to the truth more than twice as
			# long as the one it has now: first a little ahead of it, then a little behind.
			var ahead := minf(sqrt(2.0 * LEAD / absf(t.a)), 0.9)
			vel = t.dir * maxf(t.v + t.a * ahead, minf(t.v, 0.4))
		t.told = [Clock.tick_count, r.at, vel, yaw, r.spin.y, flags, r.tilt]
		Game.cars.set_motion(r.id, r.at.x, r.at.y, r.at.z, vel, r.look, 5.0)


## People and cars that aren't traffic.
func _in_the_way() -> void:
	traffic.things.clear()
	for b: Body in players.everyone().values():
		if b.mode == Body.Mode.RIDE:
			continue
		if works != null and works.waves(b):       # they know what they are doing, and so does everybody else
			continue
		if b.mode == Body.Mode.DOWN and _rides_on(b):
			continue
		var o := Traffic.Thing.new()
		o.at = b.at()
		o.vel = b.velocity * Vector3(1, 0, 1)
		o.r = 0.35 if b.mode != Body.Mode.DOWN else 0.7
		o.person = true
		o.player = players.bodies.values().has(b)
		traffic.things.append(o)
	if players.crowd != null:          # who is on a crossing
		for m: Array in players.crowd.call(&"crossing"):
			var o := Traffic.Thing.new()
			o.at = m[0]
			o.vel = m[1]
			o.r = 0.35
			o.person = true
			traffic.things.append(o)
	for r: Cars.Row in cars.near_:
		if r.trip != null or r.pulled != null and cars.towing.railed(r):
			continue
		var kept: Array = _still.get(r.id, [])
		if not kept.is_empty() and r.vel.length_squared() < 0.01 and (kept[0] as Vector3).distance_squared_to(r.at) < 0.003:
			if kept[1] != null:
				traffic.things.append_array(kept[1])
			continue
		var s: Dictionary = Models.row(r.model).shape
		var half := float(s.width) * 0.5
		var z := float(s.nose) + half
		var end := float(s.back) - half
		var n := maxi(ceili((end - z) / 1.3), 1)
		var two := Models.bike(r.model)
		var list: Array[Traffic.Thing] = []
		for k in n + 1:                # a row of circles
			var o := Traffic.Thing.new()
			o.id = r.id
			o.at = r.xf() * Vector3(0, -float(s.ride), lerpf(z, end, float(k) / n))
			o.vel = r.vel * Vector3(1, 0, 1)
			o.r = half
			o.bike = two and k == 0
			o.player = r.riders.has(0)
			list.append(o)
		traffic.things.append_array(list)
		# One parked by the curb is in nobody's way.
		if r.vel.length_squared() < 0.01:
			_still[r.id] = [r.at, list if _near_a_lane(list, half) else null]


## On top of one of ours? Its driver will want to know.
func _rides_on(b: Body) -> bool:
	var on := Hull.under(cars.near_, b.at(), 0.3)
	if not on.has("up"):
		return false
	var r: Cars.Row = on.row
	if r.trip != null and b.health > 0.0:
		(r.trip as Traffic.Trip).rider = 0.3
	return true


func _near_a_lane(list: Array[Traffic.Thing], half: float) -> bool:
	for o in list:
		if traffic.ways.near(o.at, half + 1.35):
			return true
	return false


# ----------------------------------------------------------------------------------------------------------- off the rails
## A car of ours that starts out from here, null if somebody would see it appear (within `away` m) or there is no room.
func send_out(model: String, p: Ways.Piece, s: float, away: float, color: int = 0) -> Cars.Row:
	_look()
	var t := traffic._start(p, s, away, model, color)
	return cars.rows.get(t.id) if t != null else null


## Off its rails without a driver of town's own: whoever asked sees to it.
func release(r: Cars.Row) -> void:
	var t: Traffic.Trip = r.trip
	if t != null:
		r.trip = null
		traffic.remove(t)
		Game.cars.set_motion(r.id, r.at.x, r.at.y, r.at.z, Vector3.ZERO, r.look, 6.0)


## Has whoever sits in it find the nearest lane and drive on.
func set_off(r: Cars.Row) -> void:
	var d := Driver.new()
	d.setup(self, r)
	d.wait = 0.2
	r.pilot = d
	if not wrecks.has(r):
		wrecks.append(r)


## Something hit it, or hit it hard enough: from here on it is a car like any other, and whoever drives it is awake.
func derail(r: Cars.Row) -> void:
	var t: Traffic.Trip = r.trip
	if t == null:
		return
	if works != null and works.carried.has(r.id):      # up on a truck: that is what it hit
		var truck: Cars.Row = works.carried[r.id][0]
		works.let_go(r)
		r = truck
	r.trip = null
	traffic.remove(t)
	traffic.scare(r.at, 14.0)
	if Models.bike(r.model) and r.windows & Cars.PRIED == 0:      # nobody stays on one through that
		wrecks.append(r)
		cars.knock_over(r)
		return
	var d := Driver.new()
	d.setup(self, r)
	r.pilot = d
	wrecks.append(r)
	if works != null:
		works.bumped(r)


## A driver found the lane again.
func back_on(r: Cars.Row, p: Ways.Piece, s: float) -> bool:
	if not cars.rows.has(r.id):
		return false
	traffic.came.disconnect(_came)
	var t := traffic.rejoin(p, s, r.model, r.color, r.vel.length())
	traffic.came.connect(_came)
	if t == null:
		return false
	t.id = r.id
	r.pilot = null
	r.trip = t
	r.firm = 0.0
	hauls.again(r, t)
	wrecks.erase(r)
	return true


## Wrecks nobody is near any more.
func _clear_up(dt: float) -> void:
	_sweep -= dt
	if _sweep > 0.0:
		return
	_sweep = 1.0
	for k in range(wrecks.size() - 1, -1, -1):
		var r: Cars.Row = wrecks[k]
		if not cars.rows.has(r.id) or r.riders.has(0):
			wrecks.remove_at(k)            # somebody's now
			continue
		if r.keep:
			continue
		var d := INF
		for e in traffic.eyes:
			d = minf(d, Vector2(e.x - r.at.x, e.z - r.at.z).length())
		if d > (LOST if wrecks.size() <= WRECKS else 60.0):
			wrecks.remove_at(k)
			cars.remove(r.id)
