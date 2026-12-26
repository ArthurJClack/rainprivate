extends RefCounted
## What traffic brings along: trailers, a car on a flat one, bikes and things tied down in open beds. Host only; everybody
## else hears of it as of anything towed or tied down. Numbers in data/traffic/hauls.json.
##
## On rails a trailer is a link of kind RAIL (src/vehicles/towing/towing.gd): it follows the hitch and has no physics. When
## its truck comes off the rails it is a trailer like any other, on the ball, and one can take it. What nobody has made
## theirs is gone once nobody is near.

const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Ids := preload("res://src/core/ids.gd")
const TABLE := "res://data/traffic/hauls.json"
const CAR_KG := 1500.0             # what one on a trailer counts as
const SAID := 30                   # ticks between two words on one that is far off

static var _table: Dictionary = {}

var town                           # src/traffic/town.gd
var cars: Cars
var mine: Dictionary = {}          # what came along with traffic and is nobody's yet: id -> Row
var _sweep := 0.0


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


## Things for all of the beds there are: the last ones in the list of props.gd.
static func pool() -> Array:
	var out: Array = []
	var many: Dictionary = table().pool
	for kind: String in many:
		for k in int(many[kind]):
			out.append([kind, 0.0, -400.0, 0.0, 0.0])
	return out


func setup(p_town: Node) -> void:
	town = p_town
	cars = town.cars


## Somebody sets out: do they bring something?
func pack(r: Cars.Row, t: Traffic.Trip) -> void:
	var row: Dictionary = (table().cars as Dictionary).get(r.model, {})
	if row.is_empty() or t.duty != 0:
		return
	var rng: RandomNumberGenerator = town.traffic.rng
	if rng.randf() < float(row.get("trailer", 0.0)) and trailers() < int(table().busy):
		hitch(r, t, _pick(table().trailers, rng))
	var x := rng.randf()
	if x < float(row.get("bike", 0.0)):
		var bikes := Array(Models.bikes()).filter(func(m: String) -> bool: return int(Models.row(m).parked) > 0 and _fits(m, r.model))
		if not bikes.is_empty():
			carry(r, bikes[rng.randi() % bikes.size()])
	elif x < float(row.get("bike", 0.0)) + float(row.get("load", 0.0)):
		fill(r)


func trailers() -> int:
	return mine.values().filter(func(r: Cars.Row) -> bool: return Models.trailer(r.model)).size()


static func _pick(from: Dictionary, rng: RandomNumberGenerator) -> String:
	var sum := 0.0
	for k: String in from:
		sum += float(from[k])
	var x := rng.randf() * sum
	for k: String in from:
		x -= float(from[k])
		if x <= 0.0:
			return k
	return from.keys()[0]


## Puts that trailer behind it, with something on it if it is one that shows what it carries. Null: it can't pull that.
func hitch(r: Cars.Row, t: Traffic.Trip, model: String) -> Cars.Row:
	var rng: RandomNumberGenerator = town.traffic.rng
	var rated := Pull.rating(r.model, String(Models.row(r.model)["class"]))
	var shape: Dictionary = Models.row(model).shape
	var kg := float(Models.row(model).trailer.mass)
	if kg > rated:
		return null
	var b := _bring(model, r)
	var l := Towing.Link.new()
	l.kind = Towing.RAIL
	l.by = r.id
	l.what = b.id
	cars.towing.link(l)
	cars.towing.follow(l, r, b, 0.0)
	t.trail = trail_of(r.model, model)
	if shape.has("flat") and kg + CAR_KG < rated and rng.randf() < float(table().car):
		var on := (table().cars_on as Array).filter(func(m: String) -> bool: return _fits(m, model))
		carry(b, on[rng.randi() % on.size()])
	elif shape.has("cradle"):
		var on := (table().boats_on as Array).filter(func(m: String) -> bool: return kg + float(Models.row(m).boat.gross) < rated)
		if not on.is_empty() and rng.randf() < float(table().boat):
			carry(b, on[rng.randi() % on.size()])
	elif shape.has("bed"):
		fill(b)
	return b


## m from the bumper of the one to the back of the other.
static func trail_of(car: String, trailer: String) -> float:
	var s: Dictionary = Models.row(trailer).shape
	return Pull.hook(Models.row(car).shape, 1.0).z - float(Models.row(car).shape.back) - float(Models.row(trailer).trailer.coupler[0]) + float(s.back)


static func _fits(what: String, on: String) -> bool:
	var s: Dictionary = Models.row(what).shape
	var bed: Array = Models.row(on).shape.bed
	return float(s.back) - float(s.nose) < float(bed[1]) - float(bed[0]) + float(Pull.table().load.over)


## A car or a bike on that deck or in that bed.
func carry(on: Cars.Row, model: String) -> Cars.Row:
	var b := _bring(model, on)
	var l := Towing.Link.new()
	l.what = b.id
	cars.towing.seat_on(l, on, b)
	cars.towing.link(l)
	return b


## Crates, cones, somebody's kitchen: a set that belongs together, as far as it goes in and there is any left.
func fill(on: Cars.Row) -> void:
	if town.props == null or town.props.pool >= town.props.list.size():
		return
	var rng: RandomNumberGenerator = town.traffic.rng
	var often := {}
	var sets: Array = table().cargo
	for k in sets.size():
		often[str(k)] = float(sets[k].often)
	var n := 0
	for kind: String in sets[int(_pick(often, rng))].things:
		var i := _spare(kind)
		if i < 0:
			continue
		town.props.lay(i, on.at, 0.0)
		if n >= int(table().most) or not town.props.ties.tie(i, on.id):
			town.props.take_away(i)
			continue
		n += 1


func _spare(kind: String) -> int:
	var list: Array = town.props.list
	for i in range(town.props.pool, list.size()):
		if String(list[i][0]) == kind and not town.props.moved.has(i):
			return i
	return -1


func _bring(model: String, by: Cars.Row) -> Cars.Row:
	var b := Cars.Row.new()
	b.id = Game.state.ids.mint(Ids.Kind.CAR)
	b.model = model
	b.color = town.traffic.rng.randi() % (Models.row(model).colors as Array).size()
	b.at = by.at
	b.q = by.q
	b.vel = by.vel
	cars.bring(b)
	mine[b.id] = b
	return b


## The one it belongs to is on its rails again: how long the two are now.
func again(r: Cars.Row, t: Traffic.Trip) -> void:
	var b: Cars.Row = cars.rows.get(r.tows)
	if b != null and b.pulled.kind != Towing.STRAP:
		t.trail = trail_of(r.model, b.model)


## It leaves the map, and everything on it and behind it too.
func gone(r: Cars.Row) -> void:
	for id: int in [r.tows, r.decked]:
		if mine.has(id):
			var b: Cars.Row = mine[id]
			mine.erase(id)
			if cars.rows.has(id):
				gone(b)
				cars.remove(id)


func step(dt: float) -> void:
	for b: Cars.Row in mine.values():
		if b.car == null and (Clock.tick_count + b.id) % SAID == 0 and cars.rows.has(b.id) and b.pulled != null:
			Game.cars.set_motion(b.id, b.at.x, b.at.y, b.at.z, b.vel, Cars.look(b), 5.0)
	_sweep -= dt
	if _sweep > 0.0:
		return
	_sweep = 1.0
	for id: int in mine.keys():
		var b: Cars.Row = mine[id]
		if not cars.rows.has(id) or cars.towing.driver(b) != 0 or b.used >= 0.0:
			mine.erase(id)             # somebody's now
			continue
		var a: Cars.Row = cars.rows.get(b.pulled.by) if b.pulled != null else null
		if a != null and (a.trip != null or a.pilot != null or a.keep or mine.has(a.id) or town.wrecks.has(a)):
			continue
		if a != null and a.used >= 0.0:
			mine.erase(id)
			continue
		if town._away(b.at) > town.LOST:
			mine.erase(id)
			cars.remove(id)
