extends Node
## Walks through every room of a baked map from its front door and lists the loot, beds, desks and places to stand nobody can get to. Four at once
## take about two minutes for the city:
##   for k in 0 1 2 3; do godot --headless --path . res://tools/walk_rooms.tscn -- halloway $k 4 & done; wait

const Plan := preload("res://src/interiors/plan.gd")
const Footing := preload("res://src/interiors/footing.gd")
const REACH := 1.35                # m, as in src/interiors/burglary.gd


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var map := a[0] if a.size() > 0 else "halloway"
	var from := int(a[1]) if a.size() > 1 else 0
	var step := int(a[2]) if a.size() > 2 else 1
	var rooms: Array = JSON.parse_string(FileAccess.get_file_as_string("res://baked/%s/places.json" % map)).rooms
	var n := 0
	var bad := 0
	for i in range(from, rooms.size(), step):
		var r: Dictionary = rooms[i]
		if (r.get("of", {}) as Dictionary).is_empty():
			continue
		n += 1
		var out := missed(r.of)
		if not out.is_empty():
			bad += 1
			print("%s %s %s: %s" % [r.id, r.of.use, r.of.name, out])
	print("%d rooms, %d with something out of reach" % [n, bad])
	get_tree().quit(int(bad > 0))


## What in there is out of reach: [[what, where, m from the closest place one gets to], ...].
static func missed(of: Dictionary) -> Array:
	var row := Plan.make(of)
	var f := Footing.make(row.solids, Vector3(float(of.door), 0.0, -0.75)) as Footing
	if f.size == 0:
		return [["the front door", Vector3.ZERO, INF]]
	var out: Array = []
	for l: Array in row.loot:          # it lies on something: any floor up to a reach below it
		var near := INF
		for h: float in [0.0, 0.5, 1.0, 1.5, 1.9]:
			var a := f.nearest(Vector3(l[0], float(l[1]) - h, l[2]))
			if a.y < float(l[1]) + 0.2 and a.y > float(l[1]) - 2.3:
				near = minf(near, Vector2(a.x - float(l[0]), a.z - float(l[2])).length())
		if near > REACH:
			out.append([l[3], Vector3(l[0], l[1], l[2]).snappedf(0.01), snappedf(near, 0.01)])
	for k: String in ["beds", "staff", "browse"]:
		for b: Dictionary in row.get(k, []):
			var at: Array = b.at
			var way: Array = b.get("way", [])
			var y: float = float(at[1]) if at.size() > 2 else (float(way[-1][1]) if not way.is_empty() and (way[-1] as Array).size() > 2 else 0.0)
			var a := f.nearest(Vector3(at[0], y, at[-1]))
			var d := Vector2(a.x - float(at[0]), a.z - float(at[-1])).length()
			if d > (1.7 if k == "beds" or String(of.use) == "apartments" else REACH) or absf(a.y - y) > 0.5:
				out.append([k, Vector3(at[0], y, at[-1]).snappedf(0.01), snappedf(d, 0.01)])
	return out
