extends Node
## Fire engines. Something burns, somebody calls, and an engine comes with lights and siren: whoever drives it takes the hose
## and puts it out. The one with the wheel in their hands has a cannon on the roof: hold FIRE. Water puts out fires, burning
## clothes and cars that are about to go, and takes people off their feet. The host decides; everybody hears of a jet ten
## times a second as long as there is one. Numbers: data/world/fire.json. docs/systems/liquids.md

const Works := preload("res://src/traffic/works.gd")
const Liquids := preload("res://src/world/liquids.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Combat := preload("res://src/combat/combat.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/world/fire.json"
const MODEL := "hosewright"
const EVERY := 3                   # ticks between two looks at where the water goes
const FALLS := 9.8

class Jet:
	var from := Vector3.ZERO       # the nozzle, world
	var way := Vector3.FORWARD     # as it leaves, m/s
	var to := Vector3.ZERO         # where it lands
	var cannon := false
	var car := 0                   # where the hose comes from
	var till := 0.0                # s left without news

## A fire somebody is on their way to.
class Fire:
	var at := Vector3.ZERO
	var since := 0.0               # s
	var job: Works.Job = null
	var dry := 0.0                 # s nothing has burnt there
	var spent := 0.0

var liquids: Liquids
var works: Works
var players: Players
var cars: Cars
var combat: Combat
var minds: Node = null
var residents: Node = null
var jets: Dictionary = {}          # person id -> Jet, every machine
var fires: Array[Fire] = []
var tanks: Dictionary = {}         # car -> s of water left on it
var count := {"called": 0, "out": 0, "wet": 0}
var _look := 0
var _angry: Dictionary = {}        # person id -> tick somebody last thought about what they do with it
static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


## The one at the wheel of an engine.
static func is_one(r: Cars.Row) -> bool:
	return r != null and r.model == MODEL


func _ready() -> void:
	Net.quick.on(&"jet", _hear)
	Clock.tick.connect(_tick)
	if Net.is_host():
		liquids.boomed.connect(_boom)


func _exit_tree() -> void:
	Net.quick.off(&"jet")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func _tick(dt: float) -> void:
	if Game.state == null:
		return
	var t0 := Cost.begin()
	for id: int in jets.keys():
		(jets[id] as Jet).till -= dt
		if (jets[id] as Jet).till <= 0.0:
			jets.erase(id)
	if Net.is_host():
		if Clock.tick_count % EVERY == 0:
			_cannons(dt * EVERY)
		_look += 1
		if _look >= Clock.TICK_HZ:
			_look = 0
			_watch()
	Cost.end(&"hoses", t0)


# ------------------------------------------------------------------------------------------------------------ who is called
func _off(at: Vector3) -> float:
	var out := 9999.0
	for b: Body in players.bodies.values():
		out = minf(out, b.at().distance_to(at))
	return out


func _boom(at: Vector3, power: float) -> void:
	if power >= 0.8:
		_burns(at).since += float(table().sees)


func _burns(at: Vector3) -> Fire:
	for f in fires:
		if f.at.distance_to(at) < 26.0:
			return f
	var f := Fire.new()
	f.at = at
	fires.append(f)
	return f


## Once a second: what burns, and does anybody come?
func _watch() -> void:
	var t := table()
	if liquids.flames.size() > 2:
		var keys := liquids.flames.keys()
		for k in 3:
			var c: Vector2i = keys[(Clock.tick_count / 30 * 7 + k * keys.size() / 3) % keys.size()]
			var at := _place(c)
			if _off(at) < float(t.near):
				_burns(at)
	for f: Fire in fires.duplicate():
		f.since += 1.0
		f.dry = 0.0 if _near_fire(f.at, 14.0) != Vector3.INF else f.dry + 1.0
		if f.job == null:
			if f.since > float(t.sees):
				var dice: RandomNumberGenerator = Game.state.rng.stream("hoses")
				f.job = works.call_fire(f.at, dice.randf_range(float(t.wait[0]), float(t.wait[1])), _still.bind(f), _unseen.bind(f), _steps.bind(f), func(_back: bool) -> void: fires.erase(f))
				count.called += 1
			elif f.dry > 6.0:
				fires.erase(f)
		elif not works.jobs.has(f.job):
			fires.erase(f)


func _still(f: Fire) -> bool:
	return f.dry < float(table().keeps)


## Nobody there to see an engine: it was put out.
func _unseen(_truck: Variant, f: Fire) -> void:
	for k in 40:
		if liquids.douse(f.at, 14.0, 1.0) == 0:
			break
	fires.erase(f)


func _place(c: Vector2i) -> Vector3:
	var f: Array = liquids.flames[c]
	return Vector3((c.x + 0.5) * Liquids.Spill.SIDE, (f[0] as Liquids.Spill).high[int(f[1])] / 1000.0, (c.y + 0.5) * Liquids.Spill.SIDE)


## What burns nearest to there, or INF.
func _near_fire(at: Vector3, r: float) -> Vector3:
	var out := Vector3.INF
	var least := r
	for c: Vector2i in liquids.flames:
		var p := _place(c)
		var d := p.distance_to(at)
		if d < least:
			least = d
			out = p
	return out


# ------------------------------------------------------------------------------------------------------------- with the hose
func _steps(j: Works.Job, f: Fire) -> Array:
	var side: Vector3 = Basis(j.truck.q).x * (float(Models.row(j.truck.model).shape.width) * 0.5 + 0.6)
	return [["say", "fire"], ["go", j.truck.at + side, 0.8], ["do", Works.HANDS, 1.6, j.truck.at], ["own", _fight.bind(f, j.truck.id)], ["say", "fire_done"], ["go", j.truck.at + side, 0.9], ["in"]]


## Up to it, but not into it, and water on whatever burns nearest. True: it is out, and has stopped smoking.
func _fight(c: Cmd, b: Body, p: Works.Person, f: Fire, truck: int) -> bool:
	var t := table()
	f.spent += Works.DT
	if f.spent > float(t.long):
		return true
	var at := _near_fire(b.at(), 26.0)
	if at == Vector3.INF:
		f.dry += Works.DT
		if f.dry > float(t.rest):
			return true
		at = f.at
	else:
		f.dry = 0.0
		f.at = at
	var gap := (at - b.at()) * Vector3(1, 0, 1)
	var d := gap.length()
	if d > float(t.stand[1]):
		works._walk(c, b, p, at, float(t.stand[1]) - 0.5)
		c.buttons = 0
	else:
		c.yaw = atan2(-gap.x, -gap.z)
		c.aim_yaw = c.yaw
		c.move = Vector2(0, -1) if d < float(t.stand[0]) else Vector2.ZERO
		c.buttons = Cmd.B.WALK
	p.stray.pose = Works.HANDS
	if d < 15.0 and Engine.get_physics_frames() % (EVERY * 2) == 0:
		var from := b.at() + Vector3.UP * 1.1 + Basis(Vector3.UP, c.yaw) * Vector3(0, 0, -0.55)
		# A little to and fro, as one does.
		var to := at + Vector3(sin(f.spent * 2.3), 0, cos(f.spent * 1.7)) * 0.5
		pour(p.id, from, _throw(from, to, float(t.hose.v)), false, truck)
	return false


## How to point it so that it comes down there: the flat one of the two ways, or as far as it goes.
static func _throw(from: Vector3, to: Vector3, v: float) -> Vector3:
	var flat := (to - from) * Vector3(1, 0, 1)
	var x := maxf(flat.length(), 0.1)
	var y := to.y - from.y
	var under := v * v * v * v - FALLS * (FALLS * x * x + 2.0 * y * v * v)
	var up := atan((v * v - sqrt(under)) / (FALLS * x)) if under > 0.0 else PI * 0.25
	return (flat / x * cos(up) + Vector3.UP * sin(up)) * v


# ------------------------------------------------------------------------------------------------------- the one on the roof
func _cannons(dt: float) -> void:
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.mode != Body.Mode.RIDE:
			continue
		var r: Cars.Row = cars.rows.get(b.ride)
		if not is_one(r) or b.spot != 0:
			continue
		var full := float(table().tank)
		var left: float = tanks.get(r.id, full)
		if not b.sprays or left <= 0.0 or b.health <= 0.0:
			if not b.sprays and left < full:
				tanks[r.id] = minf(left + dt * full / float(table().fill) * (float(table().plug) if _by_plug(r) else 1.0), full)
			continue
		tanks[r.id] = left - dt
		var way := Basis(Vector3.UP, b.look_yaw) * Basis(Vector3.RIGHT, clampf(b.look_pitch + 0.22, -0.5, 1.1)) * Vector3.FORWARD
		var id := Players.id_of(peer)
		pour(id, muzzle(r), way * float(table().cannon.v) + r.vel, true, r.id)


## Stood by a hydrant? Then it drinks from that.
func _by_plug(r: Cars.Row) -> bool:
	if r.vel.length() > 0.5:
		return false
	var far := float(table().hydrant)
	for i: int in liquids.props.about(r.at, far):
		if String(liquids.props.list[i][0]) == "hydrant" and not liquids.props.broken(i) and liquids.props.place(i).origin.distance_to(r.at) < far:
			return true
	return false


## Where the cannon sits, world.
static func muzzle(r: Cars.Row) -> Vector3:
	var s: Dictionary = Models.row(r.model).shape
	return r.xf() * Vector3(0, float(s.height) - float(s.ride) + 0.55, float(s.roof[0]) + 1.5)


# ---------------------------------------------------------------------------------------------------------------- the water
## Host: one tick of water out of there.
func pour(id: int, from: Vector3, way: Vector3, cannon: bool, car: int) -> void:
	var row: Dictionary = table().cannon if cannon else table().hose
	var to := _lands(from, way)
	var reach := float(row.reach)
	count.wet += 1
	count.out += liquids.douse(to, reach, float(row.out))
	if count.wet % 5 == 0:
		liquids.spill("water", to + Vector3.UP * 0.05, int(row.wet) * 5)
	_sweep(id, from, way, to, reach, float(row.push), cannon)
	_apply(id, from, way, to, cannon, car)
	var b := PackedByteArray()
	b.resize(53)
	b.encode_s64(0, id)
	for k in 3:
		b.encode_float(8 + k * 4, from[k])
		b.encode_float(20 + k * 4, way[k])
	b.encode_float(32, to.x)
	b.encode_float(36, to.y)
	b.encode_float(40, to.z)
	b.encode_s64(44, car)
	b.encode_u8(52, int(cannon))
	Net.quick.send(&"jet", b)


func _hear(_from: int, b: PackedByteArray) -> void:
	if b.size() != 53:
		return
	var v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for k in 3:
		for n in 3:
			v[k][n] = b.decode_float(8 + k * 12 + n * 4)
	if v[0].is_finite() and v[1].is_finite() and v[2].is_finite():
		_apply(b.decode_s64(0), v[0], v[1], v[2], b.decode_u8(52) == 1, b.decode_s64(44))


func _apply(id: int, from: Vector3, way: Vector3, to: Vector3, cannon: bool, car: int) -> void:
	var j: Jet = jets.get(id)
	if j == null:
		j = Jet.new()
		jets[id] = j
	j.from = from
	j.way = way
	j.to = to
	j.cannon = cannon
	j.car = car
	j.till = 0.35


func _lands(from: Vector3, way: Vector3) -> Vector3:
	var p := from
	var v := way
	for k in 40:
		var next := p + v * 0.1
		v.y -= FALLS * 0.1
		var hit: Dictionary = combat._wall(p, next)
		if not hit.is_empty():
			return hit.at
		p = next
		if p.y < from.y - 40.0:
			break
	return p


## Whoever stands where it comes down, or in its way before that.
func _sweep(id: int, from: Vector3, way: Vector3, to: Vector3, reach: float, push: float, cannon: bool) -> void:
	var flat := (way * Vector3(1, 0, 1)).normalized()
	var people := players.everyone()
	for o: int in people:
		var b: Body = people[o]
		if o == id or b == null or b.mode == Body.Mode.RIDE:
			continue
		var at := b.at() + Vector3.UP * 0.9
		var on := Geometry3D.get_closest_point_to_segment(at, from, to)
		var there := at.distance_to(to) < reach + 0.5
		if not there and (on.distance_to(at) > 0.8 or on.distance_to(from) < 0.6):
			continue
		liquids.alight.erase(o)
		if not cannon:
			continue                   # they mind where they point it
		combat.stagger(o, flat * push * 0.14, 0.5)
		_mind_it(id, o, to)
	if residents == null:
		return
	for l: RefCounted in residents.close.values():
		if (l.at as Vector3).distance_to(to) < reach + 0.6 and cannon and l.mode != residents.M.BODY:
			residents.scare(to, 9.0)
			_mind_it(id, l.one.id, to)
			break


func _mind_it(id: int, _who: int, at: Vector3) -> void:
	if minds != null and Players.peer_of(id) > 0 and Clock.tick_count - int(_angry.get(id, -999)) > Clock.TICK_HZ * 6:
		_angry[id] = Clock.tick_count
		minds.deed("hosed", id, at)
