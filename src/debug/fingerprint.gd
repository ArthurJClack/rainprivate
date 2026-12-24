extends RefCounted
## The world in a handful of numbers, one a system: two runs with equal numbers are in the same state, and where they
## aren't, the name says where to look.

const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")


## `play` is the scene. all = also what is slow to go through.
static func of(all: bool, play: Node) -> Dictionary:
	var out := {"clock": hash([Clock.tick_count, Clock.game_s]), "rng": hash(Game.state.rng.snapshot())}
	var list: Array = []
	for id: int in play.players.bodies:
		list.append(_body(id, play.players.bodies[id]))
	out.players = hash(list)
	list = []
	for id: int in play.players.strays:
		list.append(_body(id, play.players.strays[id]))
	out.people = hash(list)
	list = []
	for r: Cars.Row in play.cars.rows.values():
		list.append([r.id, r.at, r.q, r.vel, r.signals, r.riders.keys()])
	out.cars = hash(list)
	out.cash = hash(Game.state.cash)
	if all:
		var s := Game.state
		out.ids = hash(s.entities.snapshot())
		for part: String in ["props", "doors", "people", "police", "smuggling", "stores", "lockers", "bags", "weather", "story"]:
			out["saved " + part] = hash(s.get(part))
	return out


static func _body(id: int, b: Body) -> Array:
	return [id, b.at(), b.velocity, b.yaw, b.health, b.mode, b.holds]
