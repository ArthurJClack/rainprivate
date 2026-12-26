extends "res://tools/tests/test_base.gd"
## The kinds of houses: rows that can be built, a town where they all stand and neighbors differ, and nothing over the edge of its lot.

const City := preload("res://src/bake/city.gd")
const Buildings := preload("res://src/bake/buildings.gd")
const Homes := preload("res://src/bake/homes.gd")
const Roofs := preload("res://src/bake/roofs.gd")
const Plan := preload("res://src/interiors/plan.gd")


func _ready() -> void:
	Buildings._load()
	_rows()
	var s := City.make("halloway")
	var homes: Array = s.parcels.filter(func(p: Dictionary) -> bool: return p.has("home"))
	var kinds := {}
	var looks := {}
	var same := 0
	var beside := 0
	var out: Array = []
	var into: Array = []
	var shut: Array = []
	var garages := 0
	var up := 0
	for i in homes.size():
		var p: Dictionary = homes[i]
		var h: Dictionary = p.home
		kinds[h.kind] = int(kinds.get(h.kind, 0)) + 1
		looks[[h.kind, h.style.colors[0], h.porch, h.rail, h.side, h.cross, h.dormers, h.garage]] = true
		if i > 0 and homes[i - 1].z1 == p.z0 and homes[i - 1].x0 == p.x0:
			beside += 1
			same += int(homes[i - 1].home.kind == h.kind)
		var r := RandomNumberGenerator.new()
		r.seed = int(p.seed)
		var body := Buildings._body(p, r)
		var mid := (float(p.z0) + float(p.z1)) * 0.5 + float(p.get("shift", 0.0))
		if mid - float(body.w) < float(p.z0) + 0.9 or mid + float(body.w) > float(p.z1) - 0.9 or float(body.back) + float(body.deep) > float(p.x1) - float(p.x0):
			out.append(p.id)
		if p.has("garage"):
			garages += 1
			var g: Dictionary = p.garage
			if float(g.z) - float(g.half) < float(p.z0) or float(g.z) + float(g.half) > float(p.z1):
				out.append(p.id + " garage")
			if absf(float(g.z) - mid) < float(g.half) + float(body.w) - 0.05:
				into.append(p.id)
		if p.coarse:
			continue
		var rooms := Buildings._behind(p, body)
		if rooms.is_empty():
			shut.append(p.id)
		elif Plan.climb({"use": p.use, "w": rooms.w, "deep": rooms.deep, "h": rooms.h, "top": rooms.get("top", 0.0)}) > 0.0:
			up += 1
		var door := float(h.door) * float(body.w)
		var porch := Homes.porch(h, body.w, door)
		check(door - 0.58 > float(porch[1]) and door + 0.58 < float(porch[2]) and absf(door) < float(body.w) - 1.1, "the door of %s opens onto its porch" % p.id)
	check(homes.size() > 1000 and kinds.size() == Homes.rows().size(), "%d houses of %d kinds, all of them somewhere (%s)" % [homes.size(), kinds.size(), kinds])
	check(looks.size() > homes.size() * 0.7, "%d of them look like no other" % looks.size())
	check(same < beside * 0.06, "%d of %d neighbors are the same kind" % [same, beside])
	check(out.is_empty(), "nothing stands over the edge of its lot (%s)" % ", ".join(out.slice(0, 5)))
	check(garages > 150 and into.is_empty(), "%d garages, none in the house beside it (%s)" % [garages, ", ".join(into.slice(0, 5))])
	check(shut.size() < 3 and up > 300, "one can walk into them all but slivers (%s), %d have rooms upstairs" % [", ".join(shut.slice(0, 5)), up])
	note("%d kinds, %d looks, %d garages, %d with stairs" % [kinds.size(), looks.size(), garages, up])
	done("HOMES")


func _rows() -> void:
	for k: String in Homes.rows():
		var row: Dictionary = Homes.rows()[k]
		check(Buildings.WALL.has(row.wall) and Buildings.WALL.has(row.get("lower", "brick")) and Buildings._layouts.has(row.windows), "%s has walls and windows that exist" % k)
		check(row.form in ["front", "side", "hip", "barn", "shed", "flat"] and (row.form == "flat") == (float(row.pitch[1]) == 0.0), "%s has a roof that can be built" % k)
		check((row.roofs as Array).all(func(q: String) -> bool: return Roofs.KINDS.has(q) and (Roofs.KINDS.find(q) >= 4) == (row.form != "flat")), "and one made of what suits it")
		check((row.porch as Dictionary).keys().all(func(q: String) -> bool: return q in ["hood", "full", "half", "portico", "slab"]) and (row.rail as Dictionary).keys().all(func(q: String) -> bool: return q in ["none", "bars", "balusters", "knee"])
				and (row.posts as Dictionary).keys().all(func(q: String) -> bool: return q in ["square", "pier", "round"]), "and a porch that can be built")
		check(row.has("lower") == row.has("lowers") and not (row.colors as Array).is_empty(), "and colors")
