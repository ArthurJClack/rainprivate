extends "res://tools/tests/test_base.gd"
## What shops are called and what hangs over their doors: names nobody has twice, chains with branches, every name understood by
## all that reads signs, and signs that hide when a finer one takes over.

const Baker := preload("res://src/bake/baker.gd")
const Trades := preload("res://src/core/trades.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Windows := preload("res://src/render/window_rooms.gd")
const Signs := preload("res://src/bake/sign_kit.gd")
const BrandSigns := preload("res://src/view/brand_signs.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Bank := preload("res://src/economy/bank.gd")

var brands: Dictionary
var called: Dictionary


func _ready() -> void:
	brands = JSON.parse_string(FileAccess.get_file_as_string("res://data/brands.json"))
	called = JSON.parse_string(FileAccess.get_file_as_string("res://data/trade_names.json"))
	called.erase("_schema")
	Plan.prepare()
	Signs.load_all()
	_rows()
	for map: String in ["waterfront", "halloway"]:
		if not Baker.up_to_date(map):
			check(Baker.new().run(map) == OK, "%s bakes" % map)
		_map(map)
	_drawn()
	done("NAMES")


func _rows() -> void:
	var seen: Dictionary = {}
	var bad: Array = []
	var lost: Array = []
	var plain: Dictionary = (Signs._faces as Dictionary).archivo
	for id: String in brands:
		if not id.begins_with("_"):
			seen[brands[id].text] = true
	for use: String in called:
		for trade: String in called[use]:
			if not (brands._made_up.kinds[use] as Array).has(trade):
				bad.append([use, trade])
			for n: String in called[use][trade]:
				if seen.has(n) or n.length() > 23 or Array(n.split("")).any(func(c: String) -> bool: return not plain.has(c)):
					bad.append(n)
				seen[n] = true
				if Plan.kind_of(use, n) != Plan.kind_of(use, "X " + trade) or Windows.program(use, n, false) != Windows.program(use, "X " + trade, false) \
						or Signs.icon_of({"text": n}, use) != Signs.icon_of({"text": "X " + trade}, use):
					lost.append(n)
	check(bad.is_empty() and seen.size() > 900, "%d names, no two alike, short enough, all letters there are %s" % [seen.size(), bad])
	check(lost.is_empty(), "whatever a shop is called, it is furnished as what it is %s" % [lost])
	bad = []
	for id: String in brands:
		if not id.begins_with("_") and brands[id].has("chain"):
			if not (brands._made_up.kinds as Dictionary).values().any(func(k: Array) -> bool: return k.has(brands[id].chain.trade)) or Kit.count("signs", id) < 2:
				bad.append(id)
	check(bad.is_empty(), "every chain has a trade and a sign of its own %s" % [bad])
	check(Trades.words("DEAD WAX") == "RECORDS" and Trades.untold("DEAD WAX") == "RECORDS" and Trades.untold("SKIP'S RECORDS") == "" and Trades.words("SALT & IRON") == "SALT & IRON", "a name is told apart from its trade")
	check(Trades.both("DEAD WAX").contains("RECORDS") and Bank.is_branch("LOGGERS TRUST") and not Bank.is_branch("THE GRANARY"), "one finds it by what it sells, and the bank knows its own")


func _map(map: String) -> void:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of(map) + "/places.json"))
	var at: Dictionary = {}            # name -> [where]
	var one_off: Array = []
	var close: Array = []
	for s: Dictionary in places.signs:
		(at.get_or_add(String(s.b.text), []) as Array).append(Vector2(float(s.x), float(s.z)))
		if not brands.has(s.brand) and not Trades._of.has(String(s.b.text)):
			one_off.append(s.b.text)
	check(one_off.is_empty(), "%s: %d signs, and the lists of names were long enough %s" % [map, (places.signs as Array).size(), one_off])
	var chains := 0
	var twice: Array = []
	for id: String in brands:
		if id.begins_with("_") or not at.has(brands[id].text):
			continue
		var n := (at[brands[id].text] as Array).size()
		if brands[id].has("chain"):
			chains += int(n >= 3)
		elif brands[id].has("one") and n > 1:
			twice.append(id)
	for use: String in called:
		for trade: String in called[use]:
			for n: String in called[use][trade]:
				if at.has(n) and (at[n] as Array).size() > 1:
					twice.append(n)
	check(twice.is_empty(), "%s: whoever isn't a chain has one shop %s" % [map, twice])
	if map == "halloway":
		check(chains >= 18, "%d chains with three shops or more" % chains)
	for d: Dictionary in places.doors:
		if String(d.name) != "" and not at.has(String(d.name)):
			close.append(d.name)
	check(close.is_empty(), "%s: every door has the name that is on its sign %s" % [map, close.slice(0, 5)])


## The finer signs: made without a hitch, none too heavy, nothing out of place.
func _drawn() -> void:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("waterfront") + "/places.json"))
	var own: Array = (places.signs as Array).filter(func(s: Dictionary) -> bool: return Kit.count("signs", s.brand) == 0)
	var most := 0
	var sum := 0
	var astray: Array = []
	for s: Dictionary in own:
		var out: Array = []
		BrandSigns._make(s, out)
		var v: PackedVector3Array = out[0][Mesh.ARRAY_VERTEX]
		var n := (out[0][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		most = maxi(most, n)
		sum += n
		for p in v:
			if not p.is_finite() or absf(p.x) > float(s.w) + 1.5 or p.y < 1.8 or p.z < -0.2 or p.z > 2.2:
				astray.append([s.b.text, p])
				break
	check(not own.is_empty() and astray.is_empty(), "%d fine signs stay on their fronts %s" % [own.size(), astray.slice(0, 4)])
	check(most < 45000 and sum / maxi(own.size(), 1) < 16000, "%d triangles each, %d at most" % [sum / maxi(own.size(), 1), most])
