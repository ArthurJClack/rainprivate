extends Node3D
## Light in the rooms one can walk into: real lamps, only while somebody is close to one. What stands in there is baked.

const Origin := preload("res://src/world/origin.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const NEAR := 45.0

var world: Origin
var rooms: Array[Rooms.Room] = []
var _lit: Dictionary = {}          # room id -> its lamps


func _ready() -> void:
	world.shifted.connect(func(_by: Vector3) -> void: position = Vector3.ZERO)


func update(eye: Vector3) -> void:
	for r in rooms:
		var at := world.from_world(r.at.x, r.at.y, r.at.z)
		var on := at.distance_to(eye) < NEAR + (6.0 if _lit.has(r.id) else 0.0)
		if on and not _lit.has(r.id):
			var n := Node3D.new()
			for p: Array in r.row.lights:
				var l := OmniLight3D.new()
				l.position = Vector3(p[0], p[1], p[2])
				l.omni_range = 9.5
				l.omni_attenuation = 1.1
				l.light_energy = 1.3
				l.light_color = Color(1.0, 0.96, 0.88)
				l.light_specular = 0.1
				l.shadow_enabled = false
				n.add_child(l)
			add_child(n)
			_lit[r.id] = n
		elif not on and _lit.has(r.id):
			(_lit[r.id] as Node).queue_free()
			_lit.erase(r.id)
		if on:
			(_lit[r.id] as Node3D).transform = Transform3D(Basis(Vector3.UP, r.yaw), at)
