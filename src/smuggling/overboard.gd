extends Node
## Cases over the side of a boat and back in again. They float, they drift with the tide, and the water gets into them
## (`soak` in data/goods.json). Child of loads.gd. Whoever sits in the boat asks, the host does it. docs/systems/smuggling.md

const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Body := preload("res://src/actors/body.gd")
const Sea := preload("res://src/world/sea.gd")
const REACH := 3.4                 # m past the side of the boat, with a boathook
const SLOW := 2.6                  # m/s: any faster and it is gone before anybody has hold of it
const PAUSE := 14                  # ticks between two of them

signal dumped(l: RefCounted, r: Cars.Row, peer: int)       # host
signal splash(at: Vector3)                                 # every machine: something went in there

var loads: Node = null             # loads.gd
var _wait: Dictionary = {}         # host: peer -> tick from which they can again


func _ready() -> void:
	Net.calls.on(&"overboard", func(from: int, _x: Variant) -> void: _throw(from), true)
	Net.calls.on(&"haul_in", func(from: int, n: Variant) -> void: _haul(from, int(n)), true)
	Net.calls.on(&"splashed", func(_from: int, x: Array) -> void: splash.emit(Vector3(float(x[0]), float(x[1]), float(x[2]))))


func _exit_tree() -> void:
	for n: StringName in [&"overboard", &"haul_in", &"splashed"]:
		Net.calls.off(n)


## The boat somebody sits in, or null.
func boat_of(b: Body) -> Cars.Row:
	if b == null or b.mode != Body.Mode.RIDE or b.way_t < 1.0 or b.way_high or b.stun > 0.0 or b.health <= 0.0:
		return null
	var r: Cars.Row = loads.cars.rows.get(b.ride)
	return r if r != null and Models.boat(r.model) else null


## Is there anything in it to throw?
func has(r: Cars.Row) -> bool:
	return r != null and loads.manifest.has(r.id)


## In the water right now? That number in props.gd; its middle counts, for it may lie on its head.
func wet(n: int) -> bool:
	var at: Vector3 = loads.props.middle(n + 1)
	return at.y < Sea.height(at.x, at.z) + 0.32 and at.y > -6.0


## The number of the closest case floating beside that boat, or -1.
func beside(r: Cars.Row) -> int:
	if r == null or r.vel.length() > SLOW:
		return -1
	var s: Dictionary = Models.row(r.model).shape
	var into := r.xf().affine_inverse()
	var best := -1
	var least := REACH
	for i: int in loads.props.about(r.at, 9.0):
		if i < loads.props.spares or loads._goods(i + 1) == "" or loads.props.broken(i):
			continue
		var at: Vector3 = loads.props.place(i).origin
		if not wet(i):
			continue
		var p := into * at
		var d := Vector2(maxf(absf(p.x) - float(s.width) * 0.5, 0.0), maxf(maxf(float(s.nose) - p.z, p.z - float(s.back)), 0.0)).length()
		if d < least:
			least = d
			best = i
	return best


## The words for the button, "" when the boat has no room for it.
func word(r: Cars.Row, i: int) -> String:
	return "HAUL IT IN" if loads.fits_in(loads._goods(i + 1), r.id) else "NO ROOM IN THE BOAT"


# ---------------------------------------------------------------------------------------------------------------- the host
func _asks(peer: int) -> Cars.Row:
	if not Net.is_host() or not loads.players.bodies.has(peer) or Clock.tick_count < int(_wait.get(peer, 0)):
		return null
	return boat_of(loads.players.bodies[peer])


func _throw(peer: int) -> void:
	var r := _asks(peer)
	if r == null:
		return
	var list: Array = loads.aboard(r.id) + loads.bags_in(r.id)
	if list.is_empty():
		return
	var b: Body = loads.players.bodies[peer]
	_wait[peer] = Clock.tick_count + PAUSE
	var l: RefCounted = list[-1]
	var xf := r.xf()
	var s: Dictionary = Models.row(r.model).shape
	var look := Vector3(-sin(b.look_yaw), 0.0, -cos(b.look_yaw))
	var side := 1.0 if look.dot(xf.basis.x) >= 0.0 else -1.0      # over the side we look at
	var at: Vector3 = xf * Vector3(side * (float(s.width) * 0.5 + 0.55), float(s.belt) - float(s.ride) + 0.35, loads.middle_of(r.model).z)
	l.rec.car = 0
	loads.props.lay(l.n, at, b.yaw)
	var live: RefCounted = loads.props._make(l.n) if not loads.props.live.has(l.n) else loads.props.live[l.n]
	live.quiet = 4
	live.body.sleeping = false
	live.body.linear_velocity = r.vel * 0.7 + xf.basis.x * side * 2.4 + Vector3.UP * 0.9
	live.body.angular_velocity = xf.basis.z * side * -2.2
	if loads.left != null:
		l.rec.till = loads.left.till("bag", at)
	loads._say(r.id)
	Net.calls.send(&"splashed", [at.x, Sea.height(at.x, at.z), at.z])
	dumped.emit(l, r, peer)


func _haul(peer: int, n: int) -> void:
	var r := _asks(peer)
	if r == null or beside(r) < 0:
		return
	var l: RefCounted = loads._by_n.get(n)
	if l == null or int(l.rec.car) != 0 or loads.hidden(l) or (loads.place(l) as Vector3).distance_to(r.at) > 9.0 or not loads.fits_in(l.goods, r.id):
		return
	_wait[peer] = Clock.tick_count + PAUSE
	loads.put_in(l, r.id, peer)


## Once a second: what the water does to the ones that lie in it.
func soak(l: RefCounted) -> void:
	var by := float(loads.row_of(l.goods).get("soak", 0.0))
	if by > 0.0 and float(l.rec.cond) > 0.1 and wet(l.n):
		l.rec.cond = maxf(float(l.rec.cond) - by, 0.1)
