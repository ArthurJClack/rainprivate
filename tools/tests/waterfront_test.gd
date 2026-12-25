extends "res://tools/tests/test_base.gd"
## The whole district, solid: every cell stands, every sidewalk can be walked from end to end by someone 1.8 m tall, and
## a car fits down every lane without a wall or a step in it. Then the places the game will look for.

const Baker := preload("res://src/bake/baker.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Cells := preload("res://src/world/cells.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const Spots := preload("res://src/actors/spots.gd")
const EVERY := 2.0                 # m between looks

var _space: PhysicsDirectSpaceState3D
var map := "waterfront"
var reach := Rect2(-1000, -1000, 2000, 2000)     # where the lanes get looked at


func _ready() -> void:
	if not Baker.up_to_date(map):
		check(Baker.new().run(map) == OK, "the waterfront bakes")
	var dir := Baker.dir_of(map)
	var source := Baked.new(dir)
	var world := Node3D.new()
	add_child(world)
	var cells := 0
	for f: String in Baker.manifest(map).files:
		if not f.begins_with("full_"):
			continue
		var c := f.trim_suffix(".cell").split("_")
		var at := Vector2i(int(c[1]), int(c[2]))
		var n := source.place(source.build_solid(at), Baked.FULL)
		n.position = Vector3(at.x * Cells.SIZE, 0, at.y * Cells.SIZE)
		world.add_child(n)
		cells += 1
	check(cells > 100, "%d cells stand" % cells)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_space = world.get_world_3d().direct_space_state
	var src: MapSource = Baker.source_of(map)
	_sidewalks(src)
	_lanes(src)
	_places(dir)
	_more(src)
	done("WATERFRONT" if map == "waterfront" else "CITY")


func _more(_src: MapSource) -> void:
	pass


func _ground(p: Vector3, up: float = 1.6, down: float = 3.0) -> float:
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * up, p + Vector3.DOWN * down))
	return (hit.position as Vector3).y if not hit.is_empty() else -INF


func _free(shape: Shape3D, at: Vector3, yaw: float = 0.0) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	return _space.intersect_shape(q, 1).is_empty()


## A sidewalk is fine at a spot if there is some way past within its width, reached without a step over 42 cm.
func _sidewalks(src: MapSource) -> void:
	var man := CapsuleShape3D.new()
	man.radius = 0.3
	man.height = 1.75
	var looks := 0
	var bad: Array = []
	for i in src.graph.edges.size():
		var e: Dictionary = src.graph.edges[i]
		var walk := float(e.get("walk", 0.0))
		if walk <= 0.0:
			continue
		var pts: PackedVector3Array = e.points
		for side: float in [-1.0, 1.0]:
			var last := -INF
			var run := 0.0
			for k in pts.size() - 1:
				var a := pts[k]
				var b := pts[k + 1]
				var d := (b - a).normalized()
				var right := d.cross(Vector3.UP).normalized()
				var s := 0.013         # never on a seam between two triangles: a ray can slip through one, a foot can't
				while s < a.distance_to(b):
					run += EVERY
					var mid := a + d * s
					s += EVERY
					if run < 14.0 or float(e.length) - run < 14.0 or _opens(e, mid):
						continue       # crossings are the lanes' business
					looks += 1
					var ok := false
					for x: float in [0.5, 0.35, 0.65, 0.2, 0.8]:
						var p := mid + right * side * (float(e.width) * 0.5 + walk * x)
						var y := _ground(p)
						if y > -100.0 and (last == -INF or absf(y - last) < 0.6) and _free(man, Vector3(p.x, y + 0.2 + 0.88, p.z)):
							last = y
							ok = true
							break
					if not ok:
						bad.append("%s %.0f,%.0f" % [e.name, mid.x, mid.z])
	check(looks > 3000 and bad.is_empty(), "every sidewalk is clear (%d of %d looks blocked: %s)" % [bad.size(), looks, ", ".join(bad.slice(0, 8))])


func _lanes(src: MapSource) -> void:
	var car := BoxShape3D.new()
	car.size = Vector3(1.8, 1.1, 4.0)
	var looks := 0
	var bad: Array = []
	var steps: Array = []
	for l in src.graph.lanes.size():
		var e: Dictionary = src.graph.edges[int(src.graph.lanes[l].edge)]
		if String(e.deck) in ["portal", "tunnel"]:
			continue
		var s := 1.0
		var last := -INF
		while s < float(e.length) - 1.0:
			var at: Array = src.graph.lane_point(l, s)
			var p: Vector3 = at[0]
			s += EVERY
			if not reach.has_point(Vector2(p.x, p.z)) or absf(p.x + 172.0) < 4.0 and absf(absf(p.z) - 1439.0) < 3.0 or _opens(e, p):        # ... and the mouths of the tunnels
				last = -INF
				continue
			looks += 1
			var y := _ground(p, 1.2, 1.5)
			var d: Vector3 = at[1]
			if y < -100.0 or (last > -100.0 and absf(y - last) > 0.12 * EVERY + 0.14):
				steps.append("%s %.0f,%.0f (%.2f after %.2f)" % [e.name, p.x, p.z, y, last])
			elif not _free(car, Vector3(p.x, y + 0.45 + 0.55, p.z), atan2(-d.x, -d.z)):
				bad.append("%s %.0f,%.0f" % [e.name, p.x, p.z])
			last = y
	check(looks > 5000 and steps.is_empty(), "every lane is smooth (%d steps or holes in %d looks: %s)" % [steps.size(), looks, "; ".join(steps.slice(0, 8))])
	check(bad.is_empty(), "nothing stands in a lane (%d: %s)" % [bad.size(), ", ".join(bad.slice(0, 8))])


func _places(dir: String) -> void:
	var spots: Spots = Spots.load_map(dir)
	var man := CapsuleShape3D.new()
	man.radius = 0.3
	man.height = 1.75
	var shut: Array = []
	var ids: Dictionary = {}
	for d: Dictionary in spots.data.doors:
		ids[d.id] = true
		var out := Vector3(float(d.x), float(d.y), float(d.z)) + Vector3(sin(float(d.yaw)), 0, cos(float(d.yaw))) * 0.9
		var y := _ground(out)
		if y < -100.0 or absf(y - float(d.y)) > 0.75 or not _free(man, Vector3(out.x, y + 1.15, out.z)):
			shut.append("%s (%.2f, ground %.2f)" % [d.id, float(d.y), y])
	check((spots.data.doors as Array).size() > 250 and ids.size() == (spots.data.doors as Array).size(), "%d front doors, each with its own id" % ids.size())
	check(shut.is_empty(), "you can stand at every one (%d not: %s)" % [shut.size(), ", ".join(shut.slice(0, 6))])
	var stuck: Array = []
	for l: Dictionary in spots.ladders:
		var into := Vector3(-sin(float(l.yaw)), 0, -cos(float(l.yaw)))
		var foot := Vector3(float(l.x), float(l.y), float(l.z)) - into * 0.42
		var on := Vector3(float(l.x), float(l.top) + 0.95, float(l.z)) + into * 0.95
		var y := foot.y + 1.2
		while y < float(l.top) - 1.0:
			if not _free(man, Vector3(foot.x, y, foot.z)):
				stuck.append("%.0f,%.0f at %.1f" % [float(l.x), float(l.z), y])
				break
			y += 1.0
		if not _free(man, on):
			stuck.append("%.0f,%.0f on top" % [float(l.x), float(l.z)])
	check(spots.ladders.size() > 80 and stuck.is_empty(), "%d ladders can be climbed (%d can't: %s)" % [spots.ladders.size(), stuck.size(), ", ".join(stuck.slice(0, 6))])
	for s: Dictionary in spots.data.spawns:
		var y := _ground(Vector3(float(s.x), float(s.y), float(s.z)))
		check(absf(y - float(s.y)) < 0.3 and _free(man, Vector3(float(s.x), y + 1.1, float(s.z))), "the %s is a place to start" % s.name)


## The part of a bridge that moves isn't baked: src/world/drawbridge.gd, test `bridges`.
static func _opens(e: Dictionary, p: Vector3) -> bool:
	return e.has("span") and Vector2(p.x - float(e.span[0]), p.z - float(e.span[1])).length() < float(e.span[2]) + 0.5
