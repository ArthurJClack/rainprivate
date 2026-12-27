extends RefCounted
## Storm drains under the long avenues, worked out from the streets of a map: whatever runs straight north to south at one
## height for a few blocks may have one. Writes places.json `sewers`, a ladder under every manhole, and lowers the ground.
## What is down there: src/world/sewers.gd. docs/systems/sewers.md

const MapSource := preload("res://src/bake/map_source.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Outfall := preload("res://src/bake/outfall_bake.gd")
const Rng := preload("res://src/core/rng.gd")
const LONG := 240.0                # m, at least
const HIGH := 5.6                  # m the street lies over the sea, at least: the tide stays out
const PAVED := 9.4                 # m from the middle of the street to where the paving ends: the pit under it is this wide
const SHARE := 45                  # of 100 that could have one
const CLEAR := 24.0                # m from a crossing to a manhole


static func lay(src: MapSource) -> void:
	var rows: Array = []
	for r: Dictionary in _runs(src):
		var floor_: float = r.y - Sewers.DEEP
		var mouth := Outfall.find(src, r, snappedf(floor_, 0.01), float(r.stops[-1].z) + Sewers.STUB)      # one that reaches the sea is always there
		if mouth.is_empty() and posmod(Rng.mix(int(absf(float(r.x)) * 10.0) + int(absf(float(r.stops[0].z))), "sewer"), 100) >= SHARE:
			continue
		var z0: float = r.stops[0].z
		var z1: float = r.stops[-1].z
		src.holes.append([Rect2(float(r.x) - Sewers.HALF, z0 - Sewers.STUB, Sewers.HALF * 2.0, z1 - z0 + Sewers.STUB * 2.0), floor_ - 0.5, true])
		var lids: Array = []
		for k in (r.stops as Array).size():
			var z: float = r.stops[k].z
			src.holes.append([Rect2(float(r.x) - Sewers.ARM, z - Sewers.STUB, Sewers.ARM * 2.0, Sewers.STUB * 2.0), floor_ - 0.5, true])
			if k == 0:
				continue
			var from: float = r.stops[k - 1].z
			if z - from < CLEAR * 2.0 + 4.0:
				continue
			# One in each block, on one side of the middle of the street or the other.
			var dice := posmod(Rng.mix(int(absf(from) * 10.0) + k, "lid"), 1000)
			var side := 1.0 if dice % 2 == 0 else -1.0
			var at := snappedf(lerpf(from + CLEAR, z - CLEAR, float(dice) / 1000.0), 0.01)
			lids.append([at, side])
			src.ladders.append({"x": snappedf(float(r.x) + side * Sewers.HALF, 0.01), "y": snappedf(floor_, 0.01), "z": at, "top": r.y, "yaw": -PI * 0.5 * side, "lid": true})
		if lids.is_empty():
			continue
		rows.append({"name": r.name, "x": r.x, "y": snappedf(floor_, 0.01), "street": r.y, "stops": r.stops.map(func(s: Dictionary) -> Array: return [s.z, s.name]), "lids": lids, "doors": []})
		if not mouth.is_empty():
			var row: Dictionary = rows[-1]
			row.mouth = mouth
			src.holes.append([Rect2(float(r.x) - Sewers.HALF, z1, Sewers.HALF * 2.0, float(mouth.z) - z1), floor_ - 0.5, true])
			Outfall.build(src, row, z1 + Sewers.STUB)
	src.places.sewers = rows


## Streets along z that stay at one x and one height: [{name, x, y, stops: [{z, name of the street that crosses}, ...]}, ...].
static func _runs(src: MapSource) -> Array:
	var by: Dictionary = {}
	for e: Dictionary in src.graph.edges:
		if e.deck != "" or e.get("oneway", false) or float(e.width) * 0.5 + float(e.get("walk", 0.0)) < PAVED or e.has("span"):
			continue
		var p: PackedVector3Array = e.points
		var level := true
		for q in p:
			level = level and absf(q.x - p[0].x) < 0.05 and absf(q.y - p[0].y) < 0.05
		if not level or p[0].y < HIGH:
			continue
		var key := "%.1f %.2f" % [p[0].x, p[0].y]
		(by.get_or_add(key, []) as Array).append(e)
	var out: Array = []
	for key: String in by:
		var list: Array = by[key]
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return minf(a.points[0].z, a.points[-1].z) < minf(b.points[0].z, b.points[-1].z))
		var run: Dictionary = {}
		for e: Dictionary in list:
			var a := minf(e.points[0].z, e.points[-1].z)
			var b := maxf(e.points[0].z, e.points[-1].z)
			if run.is_empty() or absf(float(run.stops[-1].z) - a) > 0.1:
				_keep(run, out)
				run = {"name": e.get("name", ""), "x": snappedf(e.points[0].x, 0.01), "y": snappedf(e.points[0].y, 0.01), "stops": [_stop(src, e, a)]}
			run.stops.append(_stop(src, e, b))
		_keep(run, out)
	return out


static func _keep(run: Dictionary, out: Array) -> void:
	if run.is_empty():
		return
	run.stops = (run.stops as Array).filter(func(s: Dictionary) -> bool: return s.name != "" or s == run.stops[0] or s == run.stops[-1])
	# No chamber under a corner: the paving there bends, and what is left beside it is ground, which the pit would take away.
	while (run.stops as Array).size() > 1 and run.stops[-1].ways < 3:
		(run.stops as Array).pop_back()
	while (run.stops as Array).size() > 1 and run.stops[0].ways < 3:
		(run.stops as Array).pop_front()
	if float(run.stops[-1].z) - float(run.stops[0].z) >= LONG:
		out.append(run)


## The node at that end, and the street that crosses there.
static func _stop(src: MapSource, e: Dictionary, z: float) -> Dictionary:
	var name_ := ""
	var ways := 0
	for n: int in [e.a, e.b]:
		if absf(src.graph.nodes[n].pos.z - z) < 0.1:
			ways = src.graph.nodes[n].edges.size()
			for i: int in src.graph.nodes[n].edges:
				var o: Dictionary = src.graph.edges[i]
				if String(o.get("name", "")) != String(e.get("name", "")) and String(o.get("name", "")) != "":
					name_ = o.name
	return {"z": snappedf(z, 0.01), "name": name_, "ways": ways}
