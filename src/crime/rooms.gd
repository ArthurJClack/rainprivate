extends RefCounted
## The rooms one can walk into: where they are (places.json `rooms`, written by src/bake/buildings.gd) and what is where in
## them: data/interiors.json for the few made by hand; for all others (kind "plan") src/interiors/plan.gd works it out once
## somebody is near, and until then `ready` is false and `row` only knows the size.

const Loft := preload("res://src/interiors/loft.gd")
const Walks := preload("res://src/pop/walks.gd")
const Doors := preload("res://src/doors/doors.gd")
const Plan := preload("res://src/interiors/plan.gd")
const TABLE := "res://data/interiors.json"

class Room:
	var id := ""
	var kind := ""
	var ready := true
	var of: Dictionary = {}        # what plan.gd needs
	var _loft: RefCounted = null
	var leaf := -1                 # the front door, its number in src/doors/doors.gd
	var panes: Array = []          # where the windows are, x
	var sill := 0.0
	var row: Dictionary
	var at := Vector3.ZERO         # the middle of its front, at the floor
	var yaw := 0.0                 # the street is that way
	var door := -1                 # its number in places.json `doors`
	var rear := -1                 # the back door,
	var back: Array = []           #   and the hall to it: [x, from z, to z, how far up its door is]
	var beat := ""
	var camera: Dictionary = {}    # of a shop that has one: plan.gd
	var doors: Array[int] = []     # the leaves, their numbers in src/doors/doors.gd

	## From the room's own meters to the world: [x, y, z], or [x, z] for a spot on the floor.
	func spot(p: Array) -> Vector3:
		return at + Basis(Vector3.UP, yaw) * (Vector3(p[0], p[1], p[2]) if p.size() > 2 else Vector3(p[0], floor_at(float(p[1])), p[1]))

	## The hall to the back door may have stairs in it.
	func floor_at(z: float) -> float:
		return 0.0 if back.is_empty() or z > float(back[1]) else Plan.level(float(back[1]) - float(back[2]), float(back[3]), float(back[1]) - z)

	## And back: from the world to its own meters.
	func spot_of(p: Vector3) -> Vector3:
		return Basis(Vector3.UP, -yaw) * (p - at)

	func yaw_of(place: Dictionary) -> float:
		return yaw + float(place.face)

	## The way under the pavement to the basement next door somebody stands in, up to the middle of it: its row in of.links. {} = none.
	func mouth(p: Vector3) -> Dictionary:
		if of.has("links"):
			var l := spot_of(p)
			for k: Dictionary in of.links:
				var past := l.x * float(k.x) - float(row.size[0]) * 0.5
				if past > -0.05 and past <= float(k.half) and absf(l.z - float(k.z)) < Plan.TUNNEL_W * 0.5 and l.y < -0.4 and l.y > -1.0 - float(of.below):
					return k
		return {}

	## The passage from the basement to the door in the storm drain.
	func culvert(p: Vector3) -> bool:
		if not row.has("drain"):
			return false
		var l := spot_of(p)
		return l.z > float(row.drain.z) and l.z < float(of.drain.far) and absf(l.x - float(row.drain.x)) < Plan.TUNNEL_W * 0.5 and l.y < -0.4 and l.y > -0.6 - float(of.drain.low)

	func holds(p: Vector3) -> bool:
		var l := Basis(Vector3.UP, -yaw) * (p - at)
		if l.z >= 0.0 or l.y < -1.0 - float(of.get("below", 0.0)):
			return culvert(p)
		if l.y < -0.4 and absf(l.x) >= float(row.size[0]) * 0.5 and of.has("links"):
			return not mouth(p).is_empty()
		var rear: Array = of.get("rear", [])
		if not rear.is_empty() and l.z <= -float(row.size[2]) and l.z > -float(row.size[2]) - float(rear[2]) and l.x > float(rear[0]) and l.x < float(rear[1]):
			return l.y > -1.0 and l.y < float(row.size[1])
		if not back.is_empty() and l.z <= float(back[1]) and l.z > float(back[2]) and absf(l.x - float(back[0])) < Plan.PASS * 0.5 + 0.1:
			var y := l.y - floor_at(l.z)
			return y > -1.0 and y < Plan.PASS_H
		if over_roof(l):
			return false
		return absf(l.x) < float(row.size[0]) * 0.5 and l.z < 0.0 and l.z > -float(row.size[2]) and l.y > -1.0 - float(of.get("below", 0.0)) and l.y < float(row.get("top", row.size[1]))

	## Out on the roof over an attic, in the room's own meters?
	func over_roof(l: Vector3) -> bool:
		if not of.has("loft") or of.loft.form == "full" or not row.has("more") or (row.more as Array).is_empty():
			return false
		var lift := float(row.more[-1].at[2])
		if l.y < lift + 0.2:
			return false
		if _loft == null:
			_loft = Loft.new(of.loft, lift)
		return l.y > lift + float(_loft.high(_loft._in(l.x, l.z))) + 0.1

	## m from its front door or its back door, whichever is closer.
	func off(p: Vector3) -> float:
		var d := at.distance_to(p)
		return d if back.is_empty() else minf(d, spot([float(back[0]), float(back[2])]).distance_to(p))

	## In the back room, or further along the hall from the back door: where one stands who came that way.
	func in_back(p: Vector3) -> bool:
		return holds(p) and spot_of(p).z < float(row.get("back_at", -99.0)) - 0.25

	## The back room of a shop, what is behind it, or all there is upstairs and downstairs: no place for customers.
	func behind(p: Vector3) -> bool:
		if row.has("inn") and p.y > at.y - 1.0:           # guests go up past the desk, only the safe is behind a wall
			var wall := float(row.get("staffed", 0.0))
			return wall != 0.0 and holds(p) and p.y - at.y < float(row.size[1]) - 0.3 and spot_of(p).z < float(row.back_at) - 0.25 and spot_of(p).x * signf(wall) > absf(wall)
		if of.get("use", "") != "apartments" and (p.y - at.y > float(row.size[1]) - 0.3 or p.y - at.y < -1.0):
			return holds(p)
		return holds(p) and (Basis(Vector3.UP, -yaw) * (p - at)).z < float(row.get("back_at", -99.0)) - 0.25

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
		r.row = (rows[p.kind] as Dictionary).duplicate()
		r.at = Vector3(float(p.x), float(p.y), float(p.z))
		r.yaw = float(p.yaw)
		r.door = int(ids.get(String(p.door), -1))
		_behind(r, p)
		if not r.back.is_empty():
			r.row.lights = (r.row.lights as Array) + (Plan.passage(r.back[0], r.back[1], float(r.back[1]) - float(r.back[2]), 0, float(r.back[3])).lights as Array)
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
	_behind(r, p)
	r.beat = String(r.of.get("beat", ""))
	r.camera = p.get("camera", {})
	r.row = blank(r)
	return r


static func _behind(r: Room, p: Dictionary) -> void:
	if p.has("back"):
		var d := float(r.of.deep) if not r.of.is_empty() else float(r.row.size[2])
		r.back = [float(p.back[0]), -d, -d - float(p.back[1]), float(p.back[2])]
		r.rear = int(p.rear)


## What is known of a room before anybody has looked into it.
static func blank(r: Room) -> Dictionary:
	var out := {"size": [float(r.of.w), float(r.of.h), float(r.of.deep)], "browse": []}
	var up := Plan.climb(r.of)
	if up > 0.0:
		out.top = up + Plan.UP_H + (Plan.SLAB + Plan.UP_H if Plan.floors(r.of) > 1 else 0.0)
	return out


static func kit(r: Room) -> Dictionary:
	return Plan.kit(Plan.kind_of(String(r.of.use), String(r.of.name))) if not r.of.is_empty() else {}
