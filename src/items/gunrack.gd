extends Node
## Long guns in the trunk of one's own car (src/vehicles/security/theft.gd make_own). E at the trunk with one in the hands
## puts it in, with empty hands it hands back what went in last. What lies there goes with the car: `rack` in Row.life.
## Officers who search the car take it, and so does whoever steals it.

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const MOST := 6
const REACH := 1.5                 # m

var players: Players
var cars: Cars
var loads: Loads
var theft: Node
var life: Node


func _ready() -> void:
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).rack = self)
	for b: Body in players.bodies.values():
		b.rack = self


## Their own car's trunk, if they stand at it and there is something to do: its id, or 0.
func near(b: Body) -> int:
	if b.mode != Body.Mode.GROUND or b.holds != 0 or b.stun > 0.0:
		return 0
	var peer := int(players.bodies.find_key(b)) if players.bodies.find_key(b) != null else 0
	var id := int(theft.own(peer)) if Net.is_host() else (int(theft.my_car) if peer == Net.my_peer() else 0)
	var r: Cars.Row = cars.rows.get(id)
	if r == null or Models.bare(r.model) or r.vel.length() > 0.7 or r.at.distance_squared_to(b.at()) > 25.0:
		return 0
	var n := of(r).size()
	if b.arms.cur == Arms.Slot.FISTS and (n == 0 or loads.near(b) != 0) or b.arms.cur != Arms.Slot.FISTS and (n >= MOST or not b.arms.armed()):
		return 0
	var p := r.xf() * Loads.behind(r.model)
	return id if Vector2(p.x - b.at().x, p.z - b.at().z).length() < REACH and absf(p.y - b.at().y) < 1.2 else 0


static func of(r: Cars.Row) -> Array:
	return r.life.get("rack", [])


func word(b: Body, car: int) -> String:
	if b.arms.cur != Arms.Slot.FISTS:
		return "STOW %s" % String(b.arms.row().name)
	return "TAKE %s" % String(Arms.Guns.row(String(of(cars.rows[car])[-1].gun)).name)


func handle(car: int) -> Vector3:
	return loads.handle(car)


func use(b: Body, car: int) -> void:
	if not Net.is_host() or b.again:
		return
	var r: Cars.Row = cars.rows[car]
	var list := of(r).duplicate(true)
	if b.arms.cur != Arms.Slot.FISTS:
		list.append(b.arms.let_go())
	else:
		var g: Dictionary = list.pop_back()
		var old: Dictionary = b.arms.take(String(g.gun), int(g.mag), int(g.spare), g.get("kit", PackedByteArray()))[1]
		if not old.is_empty():
			list.push_front(old)
	if list.is_empty():
		r.life.erase("rack")
	else:
		r.life.rack = list
	life.tell(r)
	cars._keep(r)
