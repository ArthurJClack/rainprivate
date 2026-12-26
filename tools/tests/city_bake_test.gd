extends "res://tools/tests/waterfront_test.gd"
## The whole city: what the waterfront's test looks at, everywhere, and then the bake itself. Two bakes come out the same
## to the byte, a change in one neighborhood writes only the cells around it, no cell is over its budget, and from every
## lane you can drive to every other one and back.

const Graph := preload("res://src/roads/graph.gd")
const SPARE := "user://tests/city_bake"
const CELL_KB := 900               # a full cell on disk (the fullest has 843, downtown: signs, posters and tags are outlines)
const TILE_KB := 800               # a far tile
const KM2_MB := 8.9                # all of a map, by the km2 it covers (8.6 with porches, bays, dormers and garages on the houses, 8.3 with round corners and ramps on the sidewalks, 8.2 with trim, gutters and chimneys on the houses, 7.6 with light under the lamps on walls, 7.3 with leaves on the trees and clutter on the blocks)


func _ready() -> void:
	map = "halloway"
	reach = Rect2(-1000, -3554, 6085, 6088)      # up to the mouths of the tunnels
	super()


func _more(src: MapSource) -> void:
	_joined(src.graph)
	_sizes()
	var dir := ProjectSettings.globalize_path(SPARE)
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	var baker := Baker.new()
	var fresh: MapSource = Baker.source_of(map)
	check(baker.bake(fresh, dir, "test") == OK, "it bakes a second time, from nothing")
	if map == "halloway":                  # only a few have a ramp of the freeway behind them
		var lawns: Array = fresh.parcels.filter(func(p: Dictionary) -> bool: return bool(p.get("lawn", false)))
		var bare := lawns.filter(func(p: Dictionary) -> bool: return bool(p.get("through", false))).size()
		check(lawns.size() > 200 and bare < lawns.size() / 20.0, "back yards have something in them (%d of %d don't)" % [bare, lawns.size()])
	var one := _sums(Baker.dir_of(map))
	var two := _sums(dir)
	var other := two.keys().filter(func(f: String) -> bool: return one.get(f, "") != two[f])
	check(one.size() == two.size() and other.is_empty(), "%d files come out the same (%d don't: %s)" % [two.size(), other.size(), ", ".join(other.slice(0, 5))])
	# One house in Greenvale gets another floor.
	var again: MapSource = Baker.source_of(map)
	var at := Vector2.ZERO
	for p: Dictionary in again.parcels:
		if float(p.x0) > 3700.0 and p.use != "parking":
			p.floors = int(p.floors) + 2
			at = Vector2(float(p.x0), float(p.z0))
			break
	check(baker.bake(again, dir, "test") == OK and at != Vector2.ZERO, "and after a change")
	var three := _sums(dir)
	var far := 0
	var near := 0
	for f: String in three:
		if two.get(f, "") == three[f] or not f.ends_with(".cell"):
			continue
		var c := f.trim_suffix(".cell").split("_")
		var size: float = Cells.SIZE * (Cells.PER_TILE if c[0] == "far" else 1)
		var mid := (Vector2(float(c[1]), float(c[2])) + Vector2(0.5, 0.5)) * size
		if mid.distance_to(at) < size * 1.6:
			near += 1
		else:
			far += 1
	check(near > 0 and near < 12 and far == 0, "only what is around it changed (%d files, %d elsewhere)" % [near, far])
	check(baker.kept >= three.size() - near - 3, "and only that was written (%d of %d left alone)" % [baker.kept, three.size()])
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)


func _sums(dir: String) -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(dir):
		if not f in ["manifest.json", "made_of.bin"]:
			out[f] = FileAccess.get_md5(dir + "/" + f)
	return out


## Every lane of the city proper to every other. What leads out of the state ends in a tunnel, so that doesn't count.
func _joined(g: Graph) -> void:
	var back: Dictionary = {}
	for l in g.lanes.size():
		for n: Variant in g.lanes[l].next:
			(back.get_or_add(_to(n), []) as Array).append(l)
	var start := -1
	for l in g.lanes.size():
		if String(g.edges[int(g.lanes[l].edge)].name) == "1st Avenue":
			start = l
			break
	var out := _walk(start, func(l: int) -> Array: return (g.lanes[l].next as Array).map(_to))
	var into := _walk(start, func(l: int) -> Array: return back.get(l, []))
	var lost: Dictionary = {}
	var ends := 0
	for l in g.lanes.size():
		var there := out.has(l)
		var home := into.has(l)
		if there and home:
			continue
		if there or home:              # a way in or a way out: only where the map ends
			ends += 1
			var p: Vector3 = g.lane_point(l, float(g.edges[int(g.lanes[l].edge)].length) if there else 0.0)[0]
			if absf(p.z) > 1400.0 or p.x > 4900.0:
				continue
		lost["%s %s" % [g.edges[int(g.lanes[l].edge)].name, "" if there or home else "(no way at all)"]] = true
	check(lost.is_empty(), "all %d lanes hang together, %d of them lead out of the map (lost: %s)" % [g.lanes.size(), ends, ", ".join(lost.keys().slice(0, 8))])


static func _to(n: Variant) -> int:
	return int(n)


func _walk(from: int, next: Callable) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		for n: int in next.call(todo.pop_back()):
			if not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen


func _sizes() -> void:
	var dir := Baker.dir_of(map)
	var over: Array = []
	var total := 0
	var tiles := 0
	for f in DirAccess.get_files_at(dir):
		var bytes := FileAccess.open(dir + "/" + f, FileAccess.READ).get_length()
		total += bytes
		tiles += int(f.begins_with("far_"))
		if f.ends_with(".cell") and bytes > (TILE_KB if f.begins_with("far_") else CELL_KB) * 1024:
			over.append("%s %d KB" % [f, bytes / 1024])
	var km2 := tiles * pow(Cells.SIZE * Cells.PER_TILE / 1000.0, 2.0)
	check(over.is_empty(), "no cell is over its budget (%s)" % ", ".join(over.slice(0, 5)))
	check(total / 1.0e6 / km2 < KM2_MB, "%.0f MB for %.0f km2, %.1f MB each" % [total / 1.0e6, km2, total / 1.0e6 / km2])
