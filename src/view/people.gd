extends Node3D
## Draws everyone: our own body from the local simulation, the others 100 ms in the past from what the host shares.
## Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Person := preload("res://src/view/person.gd")
const Cost := preload("res://src/core/cost.gd")
const AHEAD := 0.25                # s a course is followed without news

var world: Origin
var players: Players
var first := {}                    # what else our own body has to know in first person: {first, eye, scoped}
var shown: Dictionary = {}         # person id -> Person
var _names: Dictionary = {}        # person id -> Label3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func own() -> Person:
	return shown.get(Players.id_of(Net.my_peer()))


## After the camera's yaw is known, before it is placed.
func update(delta: float) -> void:
	var t0 := Cost.begin()
	var me := players.mine()
	var my_id := Players.id_of(Net.my_peer())
	var seen: Dictionary = {}
	if me != null:
		seen[my_id] = true
		var look := look_of(me, me.get_global_transform_interpolated().origin + players.slip)
		look.merge(first)
		_person(my_id).pose(delta, look)
	var tick := players.view_tick()
	for id: int in Game.people.ids():
		if id == my_id:
			continue
		seen[id] = true
		_other(id, tick, delta)
	for id: int in shown.keys():
		if not seen.has(id):
			(shown[id] as Person).queue_free()
			shown.erase(id)
			_names.erase(id)
	Cost.end(&"people", t0)


static func look_of(b: Body, at: Vector3) -> Dictionary:
	return {"at": at, "yaw": b.yaw, "look_yaw": b.look_yaw, "pitch": b.look_pitch, "vel": b.velocity, "mode": b.mode, "stance": b.stance, "aiming": b.aiming,
		"high": b.way_high, "stun": b.stun > 0.0, "gesture": b.gesture, "way": b.way_t, "under": b.at().y < Body.FLOAT - 0.35,
		"gun": _shown(b.arms.gun()), "raised": b.arms.raised > 0.0, "loading": b.arms.loading > 0.0,
		"lean": b.mode == Body.Mode.REST and String((b.spots.seats[b.spot] as Dictionary).get("kind", "")) == "lean"}


static func _shown(gun: String) -> String:
	return gun if gun != "fists" else ""


func _other(id: int, tick: float, delta: float) -> void:
	var p := Game.people.position(id, tick)
	var x := Game.people.extra(id)
	if x.size() != Players.LOOKS:
		return
	var to := world.from_world(p[0], p[1], p[2])
	var n := _person(id)
	var at: Vector3 = n.position
	at = to if at.distance_to(to) > 3.0 else at.lerp(to, 1.0 - exp(-22.0 * delta))
	var mode := x[3] & 15
	var spot := x.decode_s16(7)
	var seats: Array = players.spots.seats
	n.pose(delta, {"at": at, "yaw": lerp_angle(n.rotation.y, x[0] / 256.0 * TAU, 1.0 - exp(-16.0 * delta)), "look_yaw": x[1] / 256.0 * TAU, "pitch": x.decode_s8(2) / 80.0,
		"vel": Game.people.velocity(id), "mode": mode, "stance": x[3] >> 4, "aiming": x[4] & 1 == 1, "high": x[4] & 4 != 0, "stun": x[4] & 8 != 0,
		"gesture": x[5], "way": x[6] / 255.0, "under": p[1] < Body.FLOAT - 0.35,
		"gun": _shown(Players.Arms.Guns.id_of(x[10])), "raised": x[4] & 16 != 0, "loading": x[4] & 32 != 0,
		"lean": mode == Body.Mode.REST and spot >= 0 and spot < seats.size() and String((seats[spot] as Dictionary).get("kind", "")) == "lean"})


func _person(id: int) -> Person:
	if shown.has(id):
		return shown[id]
	var n := Person.new()
	add_child(n)
	n.dress(Person.outfit(Players.peer_of(id)))
	shown[id] = n
	if id != Players.id_of(Net.my_peer()):
		var l := Label3D.new()
		l.text = String((Net.players.get(Players.peer_of(id), {}) as Dictionary).get("name", ""))
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 2.05
		l.pixel_size = 0.004
		l.modulate = Color(1, 1, 1, 0.8)
		l.visibility_range_end = 40.0
		n.add_child(l)
		_names[id] = l
	return n
