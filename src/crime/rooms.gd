extends RefCounted
## The rooms one can walk into: where they are (places.json `rooms`, written by src/bake/buildings.gd) and what is where in
## them: data/interiors.json for the few made by hand; for all others (kind "plan") src/interiors/plan.gd works it out once
## somebody is near, and until then `ready` is false and `row` only knows the size.

const Walks := preload("res://src/pop/walks.gd")
const Doors := preload("res://src/doors/doors.gd")
const Plan := preload("res://src/interiors/plan.gd")
const TABLE := "res://data/interiors.json"

class Room:
	var id := ""
	var kind := ""
	var ready := true
	var of: Dictionary = {}        # what plan.gd needs
	var leaf := -1                 # the front door, its number in src/doors/doors.gd
	var panes: Array = []          # where the windows are, x
	var sill := 0.0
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
	var ids: Dictionary = {}
	for i in (places.get("doors", []) as Array).size():
		ids[String(places.doors[i].id)] = i
	for p: Dictionary in places.get("rooms", []):
		if String(p.kind) == "plan":
			out.append(_planned(p, ids))
			continue
		if not rows.has(p.kind):
			continue
		var r := Room.new()
		r.id = p.id
		r.kind = p.kind
		r.row = rows[p.kind]
		r.at = Vector3(float(p.x), float(p.y), float(p.z))
		r.yaw = float(p.yaw)
		r.door = int(ids.get(String(p.door), -1))
		if leaves != null:
			for i in leaves.list.size():
				if leaves.list[i].at.distance_to(r.at) < 20.0 and r.holds(leaves.list[i].at + Basis(Vector3.UP, r.yaw).z * -0.1):
					r.doors.append(i)
		out.append(r)
	return out


static func _planned(p: Dictionary, ids: Dictionary) -> Room:
	var r := Room.new()
	r.id = p.id
	r.kind = "plan"
	r.ready = false
	r.of = p.of
	r.at = Vector3(float(p.x), float(p.y), float(p.z))
	r.yaw = float(p.yaw)
	r.door = int(ids.get(String(p.door), -1))
	r.leaf = int(p.leaf)
	r.panes = p.panes
	r.sill = float(p.sill)
	r.doors = [r.leaf]
	for k in int(p.inner):
		r.doors.append(int(p.first) + k)
	r.row = blank(r)
	return r


## What is known of a room before anybody has looked into it.
static func blank(r: Room) -> Dictionary:
	return {"size": [float(r.of.w), float(r.of.h), float(r.of.deep)], "browse": []}


static func kit(r: Room) -> Dictionary:
	return Plan.kit(Plan.kind_of(String(r.of.use), String(r.of.name))) if not r.of.is_empty() else {}
