extends RefCounted
## The rooms one can walk into: where they are (places.json `rooms`, written by src/bake/buildings.gd) and what is where in
## them (data/interiors.json).

const Walks := preload("res://src/pop/walks.gd")
const Doors := preload("res://src/doors/doors.gd")
const TABLE := "res://data/interiors.json"

class Room:
	var id := ""
	var kind := ""
	var row: Dictionary
	var at := Vector3.ZERO         # the middle of its front, at the floor
	var yaw := 0.0                 # the street is that way
	var door := -1                 # its number in places.json `doors`
	var doors: Array[int] = []     # the leaves, their numbers in src/doors/doors.gd

	## From the room's own meters to the world.
	func spot(p: Array) -> Vector3:
		return at + Basis(Vector3.UP, yaw) * (Vector3(p[0], p[1], p[2]) if p.size() > 2 else Vector3(p[0], 0.0, p[1]))

	func yaw_of(place: Dictionary) -> float:
		return yaw + float(place.face)

	func holds(p: Vector3) -> bool:
		var l := Basis(Vector3.UP, -yaw) * (p - at)
		return absf(l.x) < float(row.size[0]) * 0.5 and l.z < 0.0 and l.z > -float(row.size[2]) and l.y > -1.0 and l.y < float(row.size[1])

static var rows: Dictionary = {}


static func prepare() -> void:
	if rows.is_empty():
		rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		rows.erase("_schema")


static func of(places: Dictionary, leaves: Doors) -> Array[Room]:
	prepare()
	var out: Array[Room] = []
	for p: Dictionary in places.get("rooms", []):
		if not rows.has(p.kind):
			continue
		var r := Room.new()
		r.id = p.id
		r.kind = p.kind
		r.row = rows[p.kind]
		r.at = Vector3(float(p.x), float(p.y), float(p.z))
		r.yaw = float(p.yaw)
		for i in (places.doors as Array).size():
			if String(places.doors[i].id) == String(p.door):
				r.door = i
		if leaves != null:
			for i in leaves.list.size():
				if leaves.list[i].at.distance_to(r.at) < 20.0 and r.holds(leaves.list[i].at + Basis(Vector3.UP, r.yaw).z * -0.1):
					r.doors.append(i)
		out.append(r)
	return out
