extends Node3D
## Other players' cameras, as a glowing lamp with a name. The host shares where everyone is; each machine draws the rest.

const Origin := preload("res://src/world/origin.gd")
const Ids := preload("res://src/core/ids.gd")
const NUMBERS := 0xfffffff0        # ids no real person gets

var world: Origin
var _lamps: Dictionary = {}        # id -> Node3D
var _last: Dictionary = {}         # player -> [x, y, z] at the last tick


static func id_of(peer: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (NUMBERS + peer)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Clock.tick.connect(_tick)
	Net.player_left.connect(_left)


func _exit_tree() -> void:
	if Net.is_host():
		for id: int in Game.flyers.ids():
			Game.flyers.drop(id)


## Host: a course change only when someone isn't where their last one says.
func _tick(_dt: float) -> void:
	if not Net.active or not Net.is_host() or Clock.tick_count % 2 != 0:
		return
	for n: int in Net.players:
		var p: Dictionary = Net.players[n]
		if not Net.is_ready(n) or (p.interest as Net.Interest).ready == false:
			continue
		var at := Vector3(float(p.x), float(p.y), float(p.z))
		var was: Vector3 = _last.get(n, at)
		_last[n] = at
		var id := id_of(n)
		if Game.flyers.has(id):
			var said := Game.flyers.position(id, Clock.tick_count)
			if Vector3(said[0], said[1], said[2]).distance_to(at) < 0.1:
				continue
		var v := (at - was) / (2.0 * Clock.DT)
		Game.flyers.set_motion(id, at.x, at.y, at.z, v if at != was else Vector3.ZERO, PackedByteArray(), 10.0)


func _left(peer: int) -> void:
	_last.erase(peer)
	Game.flyers.drop(id_of(peer))


func _process(_delta: float) -> void:
	var mine := id_of(Net.my_peer())
	var tick := Clock.tick_count + Clock.alpha() - (0.0 if Net.is_host() else Net.clock.view_delay(2.0 * Clock.DT) * Clock.TICK_HZ)
	var seen: Dictionary = {}
	for id: int in Game.flyers.ids():
		if id == mine:
			continue
		seen[id] = true
		if not _lamps.has(id):
			_lamps[id] = _lamp(id)
		var p := Game.flyers.position(id, tick)
		var to := world.from_world(p[0], p[1], p[2])
		var n: Node3D = _lamps[id]
		n.position = to if n.position.distance_to(to) > 30.0 else n.position.lerp(to, 0.35)
	for id: int in _lamps.keys():
		if not seen.has(id):
			(_lamps[id] as Node3D).queue_free()
			_lamps.erase(id)


func _lamp(id: int) -> Node3D:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.6
	s.height = 1.2
	n.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.7, 0.34)
	m.emission_enabled = true
	m.emission = m.albedo_color
	n.material_override = m
	var l := Label3D.new()
	l.text = String((Net.players.get(Ids.number_of(id) - NUMBERS, {}) as Dictionary).get("name", ""))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 1.3
	l.pixel_size = 0.012
	n.add_child(l)
	add_child(n)
	return n
