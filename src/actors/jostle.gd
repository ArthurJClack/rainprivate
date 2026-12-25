extends Node
## People and things that run into people. Host only: what comes of it is a stagger, a fall or a bruise (combat.gd), and
## those everybody sees anyway.
##
##   charge   somebody runs into somebody: they stumble, or go down if it comes from behind. A jump takes both to the ground
##   bowl     somebody thrown takes others along
##   thing    a trash can, a crate, a cone with some speed on it
##   thump    somebody comes down hard: what stands about there jumps, what is light breaks, a hood has a dent
##   slam     somebody flies into a wall: that hurts, and makes a noise
##   door     somebody gets out of a car right into whoever comes along beside it
##   crowd    people who have bodies don't stand inside each other

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Combat := preload("res://src/combat/combat.gd")
const Targets := preload("res://src/combat/targets.gd")
const Props := preload("res://src/props/props.gd")
const Ballistics := preload("res://src/combat/ballistics.gd")
const Cost := preload("res://src/core/cost.gd")
const NEAR := 0.72                 # m between the middles of two who touch
const APART := 0.46                # m they keep, with bodies
const AGAIN := 50                  # steps until the same two count again
const FREE := 40                   # steps somebody's own throw can't hit them
const PERSON := 75.0               # kg
const DROPS := 24                  # steps from losing their feet until somebody lies there
const DROP := 4.2                  # m/s of a fall from where one stood
const THUMP := 3.6                 # m/s of a landing from which anything notices
const Hull := preload("res://src/vehicles/hull.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const SOFT := ["drywall"]           # cardboard, bags and foam never bruise

signal door_hit(row: RefCounted)   # a car door opened in front of a bike of the traffic
signal barged(id: int, by: int)    # somebody was run into, on their feet still or not

var players: Players
var combat: Combat
var props: Props
var residents: Object = null       # src/pop/residents.gd
var hits: Dictionary = {}          # what came of it, for the debug page and tests: name -> times
var _row: Dictionary = {}
var _met: Dictionary = {}          # Vector2i(hash) -> step from which it counts again
var _step := 0
var _drops: Dictionary = {}        # who is on the way down -> step they get there
var _slam: Dictionary = {}
var _outs: Dictionary = {}         # who is on their way out of a car -> true
var _went: Dictionary = {}         # who is off their feet -> [m/s a step ago, the car they lay on]


func setup(p_players: Players, p_combat: Combat, p_props: Props) -> void:
	players = p_players
	combat = p_combat
	props = p_props
	_row = (JSON.parse_string(FileAccess.get_file_as_string(Combat.REACTIONS)) as Dictionary).bump
	_slam = (JSON.parse_string(FileAccess.get_file_as_string(Combat.REACTIONS)) as Dictionary).slam


func _ready() -> void:
	process_physics_priority = -4      # after everybody and everything has moved


func _physics_process(_dt: float) -> void:
	if not Net.is_host():
		return
	var t0 := Cost.begin()
	_step += 1
	var people := players.everyone()
	for id: int in people:
		var b: Body = people[id]
		var v := b.velocity * Vector3(1, 0, 1)
		var speed := v.length()
		if b.mode == Body.Mode.DOWN:
			if not _went.has(id):
				_drops[id] = _step + DROPS
			_lands(id, b)
			if int(_drops.get(id, _step + 1)) <= _step:
				_drops.erase(id)
				if b.is_on_floor():
					_thump(b.at(), DROP)   # all of somebody comes down, not only their feet
			if speed > 3.6:
				_bowl(id, b, v, people)
			if speed > 1.0 and not players.bodies.values().has(b):
				props.walked_into(b)
		elif b.mode == Body.Mode.RIDE:
			if b.way_high and not _outs.has(id):
				_outs[id] = true
				_door(id, b, people)
			elif not b.way_high:
				_outs.erase(id)
		elif _went.has(id):
			_went.erase(id)
			_drops.erase(id)
		elif speed > float(_row.run) and b.mode in [Body.Mode.GROUND, Body.Mode.AIR]:
			_charge(id, b, v, people)
	for i: int in props.stirring:
		_thing(i, people)
	if _step % 2 == 0 and people.size() > 1:
		_crowd(people)
	if _step % 600 == 0:
		for k: Vector2i in _met.keys():
			if int(_met[k]) < _step:
				_met.erase(k)
		for id: int in _went.keys():
			if not people.has(id):
				_went.erase(id)
				_drops.erase(id)
	Cost.end(&"jostle", t0)


func _count(what: String) -> void:
	hits[what] = int(hits.get(what, 0)) + 1


## Once for the same two, then not for a while.
func _new(a: int, b: int) -> bool:
	var k := Vector2i(hash(a), hash(b))
	if int(_met.get(k, 0)) > _step:
		return false
	_met[k] = _step + AGAIN
	return true


## Everybody within arm's reach of a place, those of the city without a body too: [id, at, m/s, yaw].
func _about(at: Vector3, me: int, people: Dictionary, r: float) -> Array:
	var out: Array = []
	for id: int in people:
		var b: Body = people[id]
		if id != me and not b.mode in [Body.Mode.RIDE, Body.Mode.DOWN, Body.Mode.HANG, Body.Mode.LADDER, Body.Mode.CLIMB]:
			var p := b.at()
			if absf(p.y - at.y) < 1.3 and Vector2(p.x - at.x, p.z - at.z).length() < r:
				out.append([id, p, b.velocity, b.yaw])
	if residents != null:
		for l: Object in residents.call(&"_around", at):
			if not people.has(l.one.id) and l.seat < 0 and l.pose == 0:
				var p: Vector3 = l.at
				if absf(p.y - at.y) < 1.3 and Vector2(p.x - at.x, p.z - at.z).length() < r:
					out.append([l.one.id, p, l.vel, l.yaw])
	return out


func _charge(id: int, b: Body, v: Vector3, people: Dictionary) -> void:
	var at := b.at()
	for o: Array in _about(at, id, people, NEAR):
		var to := ((o[1] as Vector3) - at) * Vector3(1, 0, 1)
		var way := to.normalized() if to.length() > 0.05 else v.normalized()
		var meets := (v - (o[2] as Vector3)).dot(way)
		if meets < float(_row.run) * 0.75 or way.dot(v.normalized()) < 0.45 or not _new(id, o[0]):
			continue
		var facing := Vector3(-sin(float(o[3])), 0, -cos(float(o[3])))
		if b.mode == Body.Mode.AIR and meets > float(_row.tackle):
			combat.knock(o[0], way * meets * 0.65 + Vector3.UP * 0.9, 0.5)
			combat.knock(id, way * -0.8, 0.0)
			_count("tackle")
		elif facing.dot(way) > 0.3 and meets > float(_row.back):
			combat.knock(o[0], way * meets * 0.45 + Vector3.UP * 0.7, 0.2)
			b.velocity *= 0.55
			_count("floored")
		else:
			combat.stagger(o[0], way * minf(meets * 0.55, 3.8), 0.55)
			b.velocity *= 0.5
			_count("shouldered")
		barged.emit(int(o[0]), id)
		return


func _bowl(id: int, b: Body, v: Vector3, people: Dictionary) -> void:
	var at := b.at()
	for o: Array in _about(at, id, people, NEAR + 0.2):
		var to := ((o[1] as Vector3) - at) * Vector3(1, 0, 1)
		var way := to.normalized() if to.length() > 0.05 else v.normalized()
		var meets := (v - (o[2] as Vector3)).dot(way)
		if meets < 3.0 or not _new(id, o[0]):
			continue
		if meets > 5.0:
			combat.knock(o[0], way * meets * 0.5 + Vector3.UP * 1.0, meets / 14.0)
		else:
			combat.stagger(o[0], way * meets * 0.6, 0.6)
		b.velocity -= way * meets * 0.4
		_count("bowled")


## Off their feet: on the ground or on a car, how hard?
func _lands(id: int, b: Body) -> void:
	var was: Array = _went.get(id, [b.velocity, 0])
	var on := Hull.under(Hull.here, b.at()) if props.cars != null else {}
	var r: Object = on.get("row") if on.has("up") else null
	if r != null and int(was[1]) != int(r.id):
		var v := (was[0] as Vector3) - (on.vel as Vector3)
		if v.length() > THUMP:
			var back := (r.xf() as Transform3D).affine_inverse()
			var p := back * (b.at() + Vector3.UP * float(on.up))
			var way := (back.basis * v.normalized() + Vector3.DOWN).normalized()
			props.cars.bodywork.deal(r, Dents.crash(r.model, p, way, clampf(v.length() * 0.45, 2.3, 6.5), 0.45))
			_count("dented")
	elif r == null and b.landed > THUMP:
		_thump(b.at(), b.landed)
	if r == null and _went.has(id) and int(was[1]) == 0 and b.is_on_wall():
		var lost := ((was[0] as Vector3) - b.velocity) * Vector3(1, 0, 1)
		var n := b.get_wall_normal() * Vector3(1, 0, 1)
		var hard := -lost.dot(n.normalized()) - float(_slam.from)
		if hard > 0.0 and n.length() > 0.7 and _new(id, 1):
			combat.strike(id, Targets.Zone.CHEST, b.at() + Vector3.UP * 0.9, hard * float(_slam.cost) + 2.0, 0)
			_count("slammed")
	_went[id] = [b.velocity, int(r.id) if r != null else 0]


## The door of a car swings open, and there is somebody beside it, or a bicycle on its way past.
func _door(id: int, b: Body, people: Dictionary) -> void:
	var r: Object = props.cars.rows.get(b.ride) if props.cars != null else null
	if r == null or props.cars.Models.bare(r.model):
		return
	var s: Dictionary = props.cars.Models.seats(r.model)[b.spot]
	var xf: Transform3D = r.xf()
	var at := xf * (s.out as Vector3)
	var out := (xf.basis.x * float(s.side)) * Vector3(1, 0, 1)
	for o: Array in _about(at, id, people, 0.75):
		if _new(id, o[0]):
			combat.stagger(o[0], out.normalized() * 2.8, 0.5)
			barged.emit(int(o[0]), id)
			_count("doored")
	for q: Object in props.cars.near_.duplicate():
		if q != r and bool(q.npc) and props.cars.Models.bike(q.model) and (q.vel as Vector3).length() > 2.0 and (q.at as Vector3).distance_to(at) < 1.7:
			door_hit.emit(q)
			_count("doored")


## v: m/s they came down with.
func _thump(at: Vector3, v: float) -> void:
	for i: int in props.about(at, 2.0):
		var l: Props.Live = props.live.get(i)
		if l == null or l.holder != 0 or props._bolted(l):
			continue
		var p := props.place(i).origin
		var to := (p - at) * Vector3(1, 0, 1)
		var far := maxf(to.length() - l.half, 0.0)
		if far > 1.1 or absf(p.y - at.y) > 0.8:
			continue
		var k := 1.0 - far / 1.1
		if far < 0.35 and float(l.row.break) > 0.0 and 0.5 * PERSON * v * v * 0.3 > float(l.row.break):
			props.smash(i, to.normalized() * v * 0.3)
		else:
			props.shove(i, (to.normalized() * 0.7 + Vector3.UP * 0.6) * minf(v * 0.4, 3.0) * k * minf(l.body.mass, 40.0))
		_count("thumped")


func _thing(i: int, people: Dictionary) -> void:
	var l: Props.Live = props.live.get(i)
	if l == null or l.holder != 0:
		return
	var v := l.body.linear_velocity
	if v.length() < 3.5 or l.body.mass < 1.5:
		return
	var at := props.place(i) * Vector3(0, l.mid, 0)
	var by: Array = props.let_by.get(i, [])
	var whose := Players.id_of(int(by[0])) if by.size() > 1 and props.since(int(by[1])) < 300 else 0
	for o: Array in _about(at - Vector3.UP * 0.9, 0, people, l.half + 0.34):
		var id: int = o[0]
		if id == whose and props.since(int(by[1])) < FREE:
			continue
		var to := ((o[1] as Vector3) - at) * Vector3(1, 0, 1)
		var way := (v * Vector3(1, 0, 1)).normalized() * 0.6 + to.normalized() * 0.4
		way = way.normalized()
		var meets := (v - (o[2] as Vector3)).dot(way)
		if meets < 3.0 or not _new(-i - 1, id):
			continue
		var m := l.body.mass
		var dv := meets * m / (m + PERSON) * 1.25
		var high := at.y - (o[1] as Vector3).y
		var zone := Targets.Zone.HEAD if high > 1.5 else (Targets.Zone.CHEST if high > 1.05 else (Targets.Zone.BELLY if high > 0.75 else Targets.Zone.LEG_L))
		var harm := 0.0 if SOFT.has(String(l.row.of)) else clampf((0.5 * m * meets * meets - float(_row.from)) * float(_row.harm) * (1.5 if zone == Targets.Zone.HEAD else 1.0), 0.0, float(_row.most))
		if harm >= 1.0:
			combat.strike(id, zone, at, harm, whose if whose != id else 0)
		if dv > float(_row.thing[1]) or high < 0.6 and dv > float(_row.thing[1]) * 0.6:
			combat.knock(id, way * dv + Vector3.UP * 0.9, clampf(dv / 7.0, 0.1, 1.0))
		elif dv > float(_row.thing[0]):
			combat.stagger(id, way * (0.9 + dv), 0.35 + dv * 0.12)
		else:
			continue
		l.body.apply_central_impulse(-way * meets * m * 0.7)
		l.quiet = 2
		_count("thing")
		if whose != 0 and whose != id:
			barged.emit(id, whose)


## Whoever nobody plays gives way, a little each step.
func _crowd(people: Dictionary) -> void:
	var on: Array = people.keys().filter(func(id: int) -> bool: return (people[id] as Body).mode in [Body.Mode.GROUND, Body.Mode.REEL])
	for i in on.size():
		var a: Body = people[on[i]]
		for k in range(i + 1, on.size()):
			var b: Body = people[on[k]]
			var d := (b.position - a.position) * Vector3(1, 0, 1)
			var far := d.length()
			if far >= APART or absf(b.position.y - a.position.y) > 1.0:
				continue
			d = d / far if far > 0.02 else Vector3.RIGHT
			var by := minf((APART - far) * 0.35, 0.05)
			if Players.is_city(on[k]):
				b.move_and_collide(d * by)
			if Players.is_city(on[i]):
				a.move_and_collide(-d * by)
