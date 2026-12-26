extends RefCounted
## Cars on boats: the deck of every boat close by that has one (`deck` in data/boats.json). docs/systems/skiffs.md
##
## Nothing to press. Lying there with land in front of it, a boat lets its ramp down, and one drives on. What stands still on
## the deck is lashed down: a DECK link of src/vehicles/towing/towing.gd, so the save and the network know it already. Somebody
## at the helm closes the ramp. With the ramp down again, whoever gets into the car can drive it off.
##
## Every machine works out the ramp and the weight for itself; only the host lashes and lets go.

const Models := preload("res://src/vehicles/models.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Sea := preload("res://src/world/sea.gd")
const Body := preload("res://src/actors/body.gd")
const PATH := "res://data/water/landings.json"
const LEAST := -0.62                 # rad the ramp reaches down
const MOST := 0.34                   #   and up
const WADE := 0.75                   # m of water over the end of it that a car still gets through
const TURN := 0.55                   # rad/s it goes down or up
const SETTLE := 0.6                  # s a car stands still before it is lashed
const WEIGH := 2600.0                # kg/s the boat feels it come on
const EVERY := 10                    # steps between two looks at the ground
const NONE := -1000.0

static var _landings: Dictionary = {}

signal moved(boat: Object, down: bool)      # its ramp starts to

var cars                             # src/vehicles/cars.gd
var _want: Dictionary = {}           # boat -> rad its ramp should be at
var _stood: Dictionary = {}          # car -> s it has stood still on a deck
var _step := 0


static func has(model: String) -> bool:
	return Models.boat(model) and Models.row(model).boat.has("deck")


## What lies run ashore on that map: data/water/landings.json.
static func landings(map: String) -> Array:
	if _landings.is_empty():
		_landings = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _landings.get(map, [])


## m from there to its hull, beside or behind the helm: whoever is in the water, or on a dock.
static func off(r: Object, at: Vector3) -> float:
	var s: Dictionary = Models.row(r.model).shape
	var p: Vector3 = r.xf().affine_inverse() * at
	var x := maxf(absf(p.x) - float(s.width) * 0.5, 0.0)
	var z := maxf(maxf(float(Models.row(r.model).boat.deck.z[1]) - p.z, p.z - float(s.back)), 0.0)
	return Vector2(x, z).length() + 0.25 if x > 0.0 or p.z > float(s.back) else INF


## Does somebody with their feet there stand on it?
static func holds(r: Object, at: Vector3) -> bool:
	var row: Dictionary = Models.row(r.model)
	var p: Vector3 = r.xf().affine_inverse() * at
	return absf(p.x) < float(row.shape.width) * 0.5 and p.z > float(row.boat.deck.z[0]) - 0.3 and p.z < float(row.shape.back) and p.y > float(row.boat.floor) - float(row.shape.ride) - 0.3


## Whoever wants into a car on a deck: only once the ramp is down.
func lets(car: Object) -> bool:
	var a = cars.rows.get(car.pulled.by) if car.pulled != null else null
	return a != null and a.car is Boat and is_down(a)


func is_down(boat: Object) -> bool:
	var b: Boat = boat.car as Boat
	return b != null and b.tied and boat.riders.is_empty() and _want.get(boat.id, Boat.SHUT) < 1.0 and absf(b.ramp - float(_want[boat.id])) < 0.03


func step(dt: float) -> void:
	_step += 1
	for id: int in cars.boats:
		var r = cars.boats[id]
		var b: Boat = r.car as Boat
		if b == null or b.deck.is_empty():
			continue
		var on := _aboard(r, b)
		_weigh(b, on, dt)
		if (_step + id) % EVERY == 0 or not _want.has(id):
			_feel(r, b)
		var to: float = _want[id]
		if to > b.ramp + 0.3 and _blocked(r, b):      # nobody is lifted off by it
			to = b.ramp
		if absf(to - b.ramp) > 0.001:
			if absf(to - b.ramp) > 0.25 and not bool(b.get_meta(&"swings", false)):
				b.set_meta(&"swings", true)
				moved.emit(r, to < b.ramp)
			b.swing(move_toward(b.ramp, to, dt * TURN * (1.0 if absf(to - b.ramp) > 0.1 else 0.4)))
		else:
			b.set_meta(&"swings", false)
		if Net.is_host():
			_lash(r, b, on, dt)


## Everything on wheels that stands on it: [[car, share of it that is aboard, middle of that in the boat's space], ...].
func _aboard(r: Object, b: Boat) -> Array:
	var out: Array = []
	var into: Transform3D = r.xf().affine_inverse()
	var floor_ := float(b.boat.floor) - float(b.row.shape.ride)
	var z0 := float(b.deck.z[0])
	var z1 := float(b.deck.z[1])
	for o in cars.near_:
		if o == r or o.car == null or o.car is Boat or o.at.distance_squared_to(r.at) > 144.0:
			continue
		var p: Vector3 = into * o.at
		var s: Dictionary = Models.row(o.model).shape
		if absf(p.x) > float(b.deck.half) or p.y < floor_ - 0.2 or p.y > floor_ + 1.8:
			continue
		var turned: float = (Basis(r.q).inverse() * Basis(o.q)).z.z
		var a := p.z + float(s.nose if turned > 0.0 else -s.back)
		var e := p.z + float(s.back if turned > 0.0 else -s.nose)
		var share := (minf(e, z1 + 0.35) - maxf(a, z0)) / maxf(e - a, 0.1)
		if share > 0.02:
			out.append([o, minf(share, 1.0), Vector3(p.x, floor_ + 0.5, (minf(e, z1) + maxf(a, z0)) * 0.5)])
	return out


## The boat settles as a car rolls on, and by the end where it stands.
func _weigh(b: Boat, on: Array, dt: float) -> void:
	var kg := 0.0
	var at := Vector3.ZERO
	for x: Array in on:
		var m: float = x[0].car.mass * float(x[1])
		kg += m
		at += (x[2] as Vector3) * m
	if kg > 0.0:
		at /= kg
		b.deck_at = at if b.deck_kg < 5.0 else b.deck_at.lerp(at, 1.0 - exp(-6.0 * dt))
	b.deck_kg = move_toward(b.deck_kg, kg, WEIGH * dt)


## What lies under its ends, and whether the ramp has something to go down to.
func _feel(r: Object, b: Boat) -> void:
	_want[r.id] = Boat.SHUT
	b.ground = Vector2(NONE, NONE)
	if not b.tied or not b.is_inside_tree():
		return
	var skip: Array[RID] = []
	for o in cars.near_:
		if o.car != null:
			skip.append(o.car.get_rid())
	var s: Dictionary = b.row.shape
	b.ground = Vector2(_under(b, lerpf(float(s.nose), float(s.back), 0.15), skip), _under(b, float(s.back) * 0.95, skip))
	if not r.riders.is_empty() or b.fill > 0.9:
		return
	var h := b.hinge()
	var long := float(b.deck.ramp)
	var least := MOST + 1.0
	for z: float in [0.55, 1.0]:         # half way along and at its end, whichever it touches first
		var y := _under(b, h.z - long * z, skip)
		if y == NONE:
			continue
		var q: Vector3 = r.xf() * Vector3(0, 0, h.z - long * z)
		if z == 1.0 and Sea.height(q.x, q.z) - y > WADE:
			return
		var p: Vector3 = r.xf().affine_inverse() * Vector3(q.x, y, q.z)
		var a := atan2(p.y - h.y, long * z)
		least = a if least > MOST else maxf(least, a)
	if least >= LEAST and least <= MOST:
		_want[r.id] = least + 0.012


## World y of what is under it there; NONE = nothing, or too far down.
func _under(b: Boat, z: float, skip: Array[RID]) -> float:
	var p := b.global_transform * Vector3(0, 0, z)
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.6, p + Vector3.DOWN * 3.2, 1, skip)
	var hit := b.get_world_3d().direct_space_state.intersect_ray(q)
	return NONE if hit.is_empty() else (hit.position as Vector3).y


## Somebody, or a car, on the ramp or right in front of it.
func _blocked(r: Object, b: Boat) -> bool:
	if b.ramp > 1.0:
		return false
	var z0 := float(b.deck.z[0])
	var into: Transform3D = r.xf().affine_inverse()
	for o in cars.near_:
		if o == r or o.at.distance_squared_to(r.at) > 200.0:
			continue
		var p: Vector3 = into * o.at
		var half := (float(Models.row(o.model).shape.back) - float(Models.row(o.model).shape.nose)) * 0.5
		if absf(p.x) < 2.4 and p.z - half < z0 - 0.1 and p.z + half > z0 - float(b.deck.ramp) * 0.5:
			return true
	for body: Body in cars.players.bodies.values():
		var p: Vector3 = into * body.at()
		if body.mode != Body.Mode.RIDE and absf(p.x) < 1.8 and p.z < z0 and p.z > z0 - float(b.deck.ramp) - 0.2 and absf(p.y) < 1.8:
			return true
	return false


## Host: what stands still is lashed down; what somebody wants to drive off is let go.
func _lash(r: Object, b: Boat, on: Array, dt: float) -> void:
	var down := is_down(r)
	if r.decked != 0:
		var o = cars.rows.get(r.decked)
		if o == null:
			return
		if down and not o.riders.is_empty():
			cars.towing.cut(o.id)
		elif b.fill > 0.96 or Basis(r.q).y.y < 0.1:      # it goes down, or over
			cars.towing.cut(o.id, "gone")
		return
	for x: Array in on:
		var o = x[0]
		var still: bool = (o.vel - r.vel).length() < 0.4 or not b.tied
		if float(x[1]) < 0.97 or o.pulled != null or o.tows != 0 or o.trip != null or o.npc or o.pilot != null or not still or down and not o.riders.is_empty() or Models.trailer(o.model):
			_stood.erase(o.id)
			continue
		_stood[o.id] = float(_stood.get(o.id, 0.0)) + dt
		if float(_stood[o.id]) < (SETTLE if b.tied else 0.0):
			continue
		_stood.erase(o.id)
		var l := Towing.Link.new()
		l.what = o.id
		l.kind = Towing.DECK
		l.by = r.id
		l.seat = r.xf().affine_inverse() * o.xf()
		l.foot = l.seat.translated(Vector3.DOWN)
		l.from = l.foot
		l.t = 1.0
		cars.towing.link(l)
		return


## Out of a car on a deck, where there is no room beside its doors: past it, then ahead of it or behind it. As way_out() of cars.gd.
func squeeze(car: Object, seat: int, room: Callable) -> Dictionary:
	for id: int in cars.boats:
		var r = cars.boats[id]
		if r == car or not has(r.model) or r.car == null or not holds(r, car.at):
			continue
		var into: Transform3D = r.xf().affine_inverse()
		var row: Dictionary = Models.row(r.model)
		var y := float(row.boat.floor) - float(row.shape.ride) + 0.1
		var p: Vector3 = into * car.at
		var s: Dictionary = Models.row(car.model).shape
		var long := maxf(-float(s.nose), float(s.back)) + 0.4
		var x := float(row.boat.deck.half) - 0.36
		var side := -1.0 if (into * (car.xf() * Vector3(-1, 0, 0))).x < p.x else 1.0
		if seat % 2 == 1:
			side = -side
		var spots: Array = []
		for k: float in [side, -side]:
			for z: float in [0.0, 0.8, -0.8, 1.8]:
				spots.append(Vector3(k * x, y, p.z + z))
		spots.append(Vector3(p.x, y, p.z + long))
		spots.append(Vector3(p.x, y, p.z - long))
		spots.append(Vector3(1.22, float(row.boat.stand) - float(row.shape.ride) + 0.1, float(row.boat.seats[0][1])))
		for at: Vector3 in spots:
			if at.z > float(row.boat.deck.z[0]) and bool(room.call(r.xf() * at)):
				return {"seat": seat, "at": r.xf() * at}
	return {}
