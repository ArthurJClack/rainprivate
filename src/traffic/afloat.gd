extends Node
## Everybody else on the water: people who cross the bay, fish, row a round before breakfast. A handful around whoever is out
## there or looks at it from the quay, none where nobody is. They are rows of src/vehicles/cars.gd like the traffic is, with a
## skipper at the helm, and never in the save. Host only. docs/systems/afloat.md

const Skipper := preload("res://src/vehicles/boat/skipper.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Boats := preload("res://src/world/boats.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Combat := preload("res://src/combat/combat.gd")
const Minds := preload("res://src/pop/minds.gd")
const Senses := preload("res://src/pop/senses.gd")
const Ids := preload("res://src/core/ids.gd")
const Sea := preload("res://src/world/sea.gd")
const Cost := preload("res://src/core/cost.gd")
const PATH := "res://data/water/boaters.json"
const SHORE := 60.0                # x: whoever is further inland sees nothing of them
const HEARS := 130.0               # m to a shot that makes them run
const SINKS := 0.62                # how full it is when they jump
const RUNS := 45.0                 # s
const CLOSE := 9.0                 # m somebody may go by at full speed without a word

class Boater:
	var row: Cars.Row = null
	var helm := Skipper.new()
	var kind: Dictionary = {}
	var pace := 8.0
	var t := 0.0                   # s left where it is now
	var runs := 0.0                # s it still runs away
	var from := Vector3.ZERO
	var end := Vector3.INF         # of a crossing
	var angry := 0.0               # s until they say something again
	var called := false            # the police know

var cars: Cars
var players: Players
var combat: Combat
var minds: Minds
var weather: Node = null           # src/world/weather.gd
var list: Array[Boater] = []
var loose: Array = []              # boats somebody has left: gone once nobody is near
var most := -1                     # tests, pictures: so many, whatever the hour
var table: Dictionary = {}
var dice: RandomNumberGenerator
var _others: Array = []
var _at := -1


func setup(p_cars: Cars, p_players: Players, p_combat: Combat, p_minds: Minds) -> void:
	cars = p_cars
	players = p_players
	combat = p_combat
	minds = p_minds


func _ready() -> void:
	table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not Net.is_host():
		return
	dice = Game.state.rng.stream("afloat")
	combat.shot.connect(_shot)
	cars.hit.connect(_hit)
	cars.dragged.connect(_out)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for b in list:
		b.row.pilot = null
		b.helm.prey = null
		b.helm.others = Callable()
	list.clear()
	loose.clear()


## Everything a skipper has to go round: [at, vel, how big, id].
func others() -> Array:
	if _at == Clock.tick_count:
		return _others
	_at = Clock.tick_count
	_others = []
	for r: Cars.Row in cars.near_:
		if r.car is Boat:
			_others.append([r.at, r.vel, (float(r.car.row.shape.back) - float(r.car.row.shape.nose)) * 0.4, r.id])
	for t: Boats.Boat in Boats.fleet:
		_others.append([t.xf.origin, t.vel, Boats.HALF.y, 0])
	for b: Body in players.bodies.values():
		if b.mode == Body.Mode.SWIM:
			_others.append([b.at(), b.velocity, 0.5, 0])
	return _others


## m to the closest player.
func off(at: Vector3) -> float:
	var d := INF
	for b: Body in players.bodies.values():
		d = minf(d, Vector2(b.at().x - at.x, b.at().z - at.z).length())
	return d


## Is this player on the water, or under way on it?
static func sails(b: Body, p_cars: Cars) -> bool:
	return b.mode == Body.Mode.RIDE and p_cars.rows.has(b.ride) and Models.boat((p_cars.rows[b.ride] as Cars.Row).model)


# ------------------------------------------------------------------------------------------------------------ who is out
func _tick(dt: float) -> void:
	if not is_inside_tree() or Game.state == null or players.world == null:
		return
	var t0 := Cost.begin()
	for k in range(list.size() - 1, -1, -1):
		var b := list[k]
		if not cars.rows.has(b.row.id) or b.row.pilot != b.helm:      # gone, or somebody else's now
			list.remove_at(k)
			continue
		if (Clock.tick_count + k) % 6 == 0:
			_goes(b, dt * 6.0)
	if Clock.tick_count % 45 == 0:
		_come_and_go()
	Cost.end(&"afloat", t0)


func share() -> float:
	var h := fmod(Clock.game_s, 86400.0) / 3600.0
	var out := 1.0
	for s: Array in table.hours:
		if h >= float(s[0]):
			out = float(s[1])
	return out / (1.0 + pow(Sea.rough / float(table.rough), 2.0))


func _come_and_go() -> void:
	for k in range(list.size() - 1, -1, -1):
		if off(list[k].row.at) > float(table.gone):
			var id := list[k].row.id
			list[k].row.pilot = null
			list.remove_at(k)
			cars.remove(id)
	for k in range(loose.size() - 1, -1, -1):
		var r: Cars.Row = loose[k]
		if not cars.rows.has(r.id) or Game.state.entities.has(r.id):      # a player has it
			loose.remove_at(k)
		elif off(r.at) > 260.0 and r.riders.is_empty():
			loose.remove_at(k)
			cars.remove(r.id)
	var eyes: Array = players.bodies.values().filter(func(b: Body) -> bool: return b.at().x < SHORE)
	if eyes.is_empty():
		return
	var n := most if most >= 0 else roundi(float(table.most) * share() * (1.0 + 0.4 * (eyes.size() - 1)))
	if list.size() < n:
		var me: Body = eyes[dice.randi() % eyes.size()]
		var a := dice.randf() * TAU
		var at := me.at() + Vector3(cos(a), 0, sin(a)) * dice.randf_range(float(table.from[0]), float(table.from[1]))
		if Skipper.wet(at.x, at.z) and off(at) >= float(table.from[0]) and not others().any(func(o: Array) -> bool: return (o[0] as Vector3).distance_to(at) < 60.0):
			launch(at)


static func pick(from: Dictionary, d: RandomNumberGenerator) -> String:
	var sum := 0.0
	for k: String in from:
		sum += float(from[k])
	var x := d.randf() * sum
	for k: String in from:
		x -= float(from[k])
		if x <= 0.0:
			return k
	return from.keys()[-1]


## One more, at a place on the water. plan: only that kind.
func launch(at: Vector3, plan: String = "", model: String = "") -> Boater:
	var by := {}
	for i in (table.kinds as Array).size():
		if plan == "" or table.kinds[i].plan == plan:
			by[str(i)] = table.kinds[i].weight
	var b := Boater.new()
	b.kind = table.kinds[int(pick(by, dice))]
	var r := boat(model if model != "" else pick(b.kind.models, dice), at, dice.randf() * TAU, dice.randi())
	r.mate = Models.seats(r.model).size() > 1 and dice.randf() < float(b.kind.mate)
	b.row = r
	b.pace = float(Models.row(r.model).boat.top) * dice.randf_range(float(b.kind.speed[0]), float(b.kind.speed[1]))
	b.helm.id = r.id
	b.helm.others = others
	r.pilot = b.helm
	list.append(b)
	_plan(b)
	var on := b.helm.to - at
	if b.helm.to != Vector3.INF:
		r.q = Quaternion(Vector3.UP, atan2(-on.x, -on.z))
		r.vel = on.normalized() * b.pace * 0.6
	return b


## A boat that isn't in the save, with somebody at the helm.
func boat(model: String, at: Vector3, yaw: float, color: int) -> Cars.Row:
	var r := Cars.Row.new()
	r.id = Game.state.ids.mint(Ids.Kind.CAR)
	r.model = model
	r.color = posmod(color, (Models.row(model).colors as Array).size())
	r.at = Boat.rest(Models.row(model), at)
	r.q = Quaternion(Vector3.UP, yaw)
	r.npc = true
	cars.take_in(r)
	return r


## Where next?
func _plan(b: Boater) -> void:
	var at := b.row.at
	b.helm.speed = b.pace
	b.helm.stay = false
	b.helm.there = false
	b.helm.reach = 16.0
	match String(b.kind.plan):
		"cross":                       # on to the far end, and from there back
			if b.end == Vector3.INF or b.end.distance_to(at) < 60.0:
				var south := dice.randf() < 0.5 if b.end == Vector3.INF else b.end.z < at.z
				b.end = Vector3(dice.randf_range(-860.0, -400.0), 0.0, at.z + (1.0 if south else -1.0) * dice.randf_range(500.0, 1100.0))
			b.helm.to = _toward(at, b.end)
		"fish":
			b.helm.to = _somewhere(at, 70.0, 330.0, -330.0)
			b.t = dice.randf_range(float(b.kind.stay[0]), float(b.kind.stay[1]))
		"row":
			b.helm.to = _somewhere(at, 40.0, 130.0, -330.0)
			b.helm.reach = 10.0
		_:
			b.helm.to = _somewhere(at, 160.0, 420.0, -390.0)
	if b.helm.to == Vector3.INF:
		b.helm.to = at + Vector3(0, 0, 60.0)


## The first half of the way there that is all water.
func _toward(at: Vector3, end: Vector3) -> Vector3:
	for k: float in [1.0, 0.6, 0.3]:
		var p := at.lerp(end, k)
		if Skipper.open_way(at, p):
			return p
	return _somewhere(at, 80.0, 250.0, -330.0)


func _somewhere(at: Vector3, least: float, far: float, east: float) -> Vector3:
	for n in 14:
		var a := dice.randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * dice.randf_range(least, far)
		if p.x < east and Skipper.open_way(at, p):
			return p
	return Vector3.INF


# ------------------------------------------------------------------------------------------------------------- what they do
func _goes(b: Boater, dt: float) -> void:
	var r := b.row
	b.angry -= dt
	var c := r.car as Boat
	if c != null and c.fill > SINKS:
		say(b, "sinking")
		_leave(r)
		return
	var dark: bool = weather != null and weather.dark
	if c != null:
		c.light_mode = 1 if dark else 0
	if b.runs > 0.0:
		b.runs -= dt
		if b.helm.to == Vector3.INF or b.helm.there or (Clock.tick_count / 6) % 20 == 0:
			var away := (r.at - b.from) * Vector3(1, 0, 1)
			away = away.normalized() if away.length() > 1.0 else Vector3.LEFT
			for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
				var p := r.at + away.rotated(Vector3.UP, a) * 160.0
				if Skipper.wet(p.x, p.z):
					b.helm.to = p
					break
		b.helm.there = false
		b.helm.stay = false
		b.helm.speed = 99.0
		if b.runs <= 0.0:
			b.end = Vector3.INF
			_plan(b)
		return
	if b.helm.there:
		if b.kind.has("stay"):
			b.helm.stay = true
			b.t -= dt
			if b.t <= 0.0:
				_plan(b)
		else:
			_plan(b)
	if b.angry <= 0.0:                 # somebody who comes by far too fast, far too close
		for peer: int in players.bodies:
			var o: Body = players.bodies[peer]
			if sails(o, cars) and o.spot == 0 and o.at().distance_to(r.at) < CLOSE + 3.0 and o.velocity.length() > 9.0:
				say(b, "close")


func say(b: Boater, what: String) -> void:
	if b.angry > 0.0 and what != "sinking":
		return
	b.angry = 7.0
	var said: Array = table.says[what]
	var text := String(said[dice.randi() % said.size()])
	Net.calls.send(&"line", [b.row.id, text, 1.6 + text.length() * 0.055])


## Over the side, both of them.
func _leave(r: Cars.Row) -> void:
	cars.bail(r)


## Nobody at the helm any more: src/pop/strays.gd has them in the water.
func _out(r: Cars.Row, _by: int) -> void:
	for b in list:
		if b.row == r:
			r.pilot = null
			r.mate = false
			list.erase(b)
			loose.append(r)
			return


func of(r: Cars.Row) -> Boater:
	for b in list:
		if b.row == r:
			return b
	return null


func scare(b: Boater, from: Vector3) -> void:
	b.from = from
	if b.runs <= 0.0:
		b.helm.to = Vector3.INF
		say(b, "scared")
	b.runs = RUNS


func _shot(id: int, _gun: String, from: Vector3, _rays: PackedVector3Array, _mine: bool) -> void:
	if not Minds.is_player(id) or minds._at_the_range(from):
		return
	for b in list:
		if b.row.at.distance_to(from) < HEARS:
			scare(b, from)
			_calls(b, "shots", id, from)


func blast(at: Vector3, _power: float) -> void:
	for b in list:
		if b.row.at.distance_to(at) < HEARS * 1.6:
			scare(b, at)


## A radio is on every boat but the ones with oars.
func _calls(b: Boater, what: String, id: int, at: Vector3) -> void:
	if b.called or String(Models.row(b.row.model).boat.push) == "oars":
		return
	b.called = true
	var who: Body = players.bodies.get(Players.peer_of(id))
	if who == null:
		return
	var car := {}
	if who.mode == Body.Mode.RIDE and cars.rows.has(who.ride):
		car = {"model": (cars.rows[who.ride] as Cars.Row).model, "color": (cars.rows[who.ride] as Cars.Row).color}
	var how := Senses.detail(b.row.at, who.at(), minds._light(who.at()), Senses.air)
	Events.post(&"crime_reported", [{"what": what, "who": "", "desc": Senses.made_out(Minds.worn(id), how), "car": car, "plates": [], "by_ear": how <= 0.0,
		"x": at.x, "y": at.y, "z": at.z, "at": Clock.game_s, "sure": maxf(how, 0.2), "case": 0, "by": 0, "witness": 0}])


func _hit(r: Cars.Row, dv: float, _p: Vector3) -> void:
	var b := of(r)
	if b == null or dv < 1.2:
		return
	for peer: int in players.bodies:
		var o: Body = players.bodies[peer]
		if sails(o, cars) and o.spot == 0 and o.at().distance_to(r.at) < 11.0:
			say(b, "rammed")
			if dv > 4.0:
				_calls(b, "hit_and_run", Players.id_of(peer), r.at)
				b.from = o.at()
				b.runs = RUNS * 0.5
			return
