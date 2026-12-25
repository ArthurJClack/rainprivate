extends "res://tools/tests/test_base.gd"
## The dashes and the GPS (docs/systems/dash.md): every car and bike has a design that fits it, every one draws in every state,
## and the turns of a way come out right and in time. Needs no world and hosts nothing.

const Models := preload("res://src/vehicles/models.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Dash := preload("res://src/ui/dash/dash.gd")
const Face := preload("res://src/ui/dash/face.gd")
const Trinkets := preload("res://src/ui/dash/trinkets.gd")
const DashSounds := preload("res://src/view/dash_sounds.gd")
const Icons := preload("res://src/ui/dash/icons.gd")
const Paint := preload("res://src/ui/dash/paint.gd")
const Guide := preload("res://src/roads/guide.gd")
const Graph := preload("res://src/roads/graph.gd")
const Streets := preload("res://src/roads/streets.gd")
const Minimap := preload("res://src/ui/minimap.gd")
const Voice := preload("res://src/view/gps_voice.gd")
const Baker := preload("res://src/bake/baker.gd")
const MOST := Vector2(440, 150)
const SHOWS := ["speed", "revs", "fuel", "temp", "oil", "volts", "boost", "power", "air", "odo", "trip", "clock", "gear", "range", "pct"]
const DEVICE := Vector2(232, 190)


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	_designs()
	await _draws()
	_devices()
	_things()
	_sounds()
	await _map()
	_turns()
	_words()
	done("DASH")


func _designs() -> void:
	var rows := Face.rows()
	var all: Array = Array(Models.ids()) + Array(Models.bikes()) + Array(Models.boats())
	for id: String in all:
		check(rows.has(id), "%s has a dash of its own" % id)
	var seen: Dictionary = {}
	for id: String in rows:
		var d: Dictionary = rows[id]
		check(all.has(id), "%s is a car or a bike" % id)
		check((Guide.table().devices as Dictionary).has(d.gps) or d.gps == "none", "%s has a GPS there is (%s)" % [id, d.gps])
		check(float(d.size[0]) <= MOST.x and float(d.size[1]) <= MOST.y, "%s is not bigger than the screen has room for (%s)" % [id, d.size])
		var key := JSON.stringify(d.parts)
		check(not seen.has(key), "%s looks like no other (%s)" % [id, seen.get(key, "")])
		seen[key] = id
		var face := Face.new()
		var spec: Dictionary = Models.spec(id)
		var red := minf(float(spec.drive.redline), float(spec.drive.rev_limit)) if spec.has("drive") else 0.0
		for p: Dictionary in d.parts:
			check(face.has_method("_" + String(p.k)), "%s: %s is a part" % [id, p.k])
			if p.has("of"):
				check(p.of in SHOWS, "%s: %s is something it knows" % [id, p.of])
			if p.get("of", "") == "revs" and p.get("max") is float and red > 0.0:
				check(float(p.max) >= red, "%s: the revs go to %d and the red starts at %d" % [id, p.max, red])
			if p.k == "lamps":
				for l: String in p.list:
					check(l in Icons.NAMES, "%s: lamp %s has a picture" % [id, l])
					check(face.LAMP.has(l), "%s: lamp %s has a color" % [id, l])
			var at := Vector2(float(p.at[0]), float(p.at[1])) if p.has("at") and p.at[0] is float else Vector2.ZERO
			check(Rect2(-4, -4, float(d.size[0]) + 8, float(d.size[1]) + 60).has_point(at), "%s: %s is on it" % [id, p.k])
		var says: Array = (d.parts as Array).filter(func(p: Dictionary) -> bool: return p.get("of", "") == "speed")
		check(not says.is_empty() or Models.pedal(id), "%s says how fast it is" % id)
		face.free()


func _draws() -> void:
	var dash := Dash.new()
	add_child(dash)
	var worst := 0.0
	for id: String in Face.rows():
		dash.model = id
		for state in 4:
			dash.reads.on = state != 0
			dash.reads.red = 6400.0
			dash.reads.lamps = {}
			if state == 2:
				for l: String in Icons.NAMES:
					dash.reads.lamps[l] = true
			var x := state / 3.0
			dash._needles = {"speed": x * 190.0, "revs": x * 9000.0, "fuel": x, "temp": x, "oil": x, "volts": x, "boost": x * 20.0 - 4.0, "power": x * 2.0 - 1.0, "air": x, "odo": x * 999999.0, "trip": x * 1200.0, "clock": x * 86400.0,
				"gear": ["P", "R", "3", "D"][state], "cog": state - 1, "range": x * 300.0, "pct": x * 100.0}
			var t0 := Time.get_ticks_usec()
			dash.show_as([0.75, 1.0, 1.6, 1.0][state], Color(0.5, 0.1, 0.1), state > 1, state == 3, state % 3, 7, 5)
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
	check(dash.size.x > 20.0, "it has a size")
	check(dash.glass() != null, "and a picture for the cockpit")
	dash.show_as(1.0, Color.RED, true, true, 0, 7, 5)
	await get_tree().process_frame
	check(dash._glass.size.x > 100, "with something on it")
	dash.glass_off()
	check(dash._glass == null, "that goes when nobody looks")
	note("a dash and a frame take %.1f ms at worst" % worst)
	dash.queue_free()


func _devices() -> void:
	var t := Guide.table()
	for id: String in t.devices:
		var d: Dictionary = t.devices[id]
		check(float(d.size[0]) <= DEVICE.x and float(d.size[1]) <= DEVICE.y, "%s fits (%s)" % [id, d.size])
		check(Rect2(0, 0, d.size[0], d.size[1]).encloses(Rect2(d.screen[0], d.screen[1], d.screen[2], d.screen[3])), "%s has its screen in its case" % id)
		for when: String in ["day", "night"]:
			for c: String in d[when]:
				check(Color.html_is_valid(String(d[when][c])), "%s %s: %s is a color" % [id, when, c])
			var way := Color(String(d[when].way))
			check(_apart(way, Color(String(d[when].land))) > 0.25 and _apart(way, Color(String(d[when].road))) > 0.2, "%s %s: the way stands out" % [id, when])
			check(_apart(Color(String(d[when].bar)), Color(String(d[when].get("barink", d[when].ink)))) > 0.5, "%s %s: its figures can be read" % [id, when])
		check((d.tone as Array).size() == 2, "%s has two notes" % id)
		check(Voice._two(float(d.tone[0]), float(d.tone[1])).data.size() > 1000, "that sound")
	for q: Array in t.quick:
		check(q[0] in Icons.NAMES and q[1] in ["home", "gas", "garage", "off"], "%s is a place" % q[1])


## What stands on a dash: the same for the same car, on its edge, and it goes the way it is thrown.
func _things() -> void:
	var some := 0
	var seen: Dictionary = {}
	for id in 400:
		var of := Trinkets.of(id, "marquess")
		some += int(not of.is_empty())
		check(of == Trinkets.of(id, "marquess") and of.size() <= Trinkets.MOST and not of.has("donuts"), "car %d has its own %s" % [id, of])
		for t: String in of:
			seen[t] = true
	check(some > 200 and some < 340, "most cars have something (%d of 400)" % some)
	check(seen.size() >= 10, "of all kinds (%d)" % seen.size())
	for t: String in Trinkets.rows():
		var row: Dictionary = Trinkets.rows()[t]
		check(row.moves in ["nods", "leans", "slides"] and (row.moves == "nods") == row.has("head"), "%s moves in a way there is" % t)
		for m: String in row.get("cars", []):
			check(Face.rows().has(m), "%s is for a car there is (%s)" % [t, m])
	for id: String in Models.ids():
		var d: Dictionary = Face.rows()[id]
		var y := Trinkets.top(d, float(d.size[0]) * 0.2)
		check(y >= -2.0 and y < float(d.size[1]) * 0.7, "%s has an edge to stand on (%.0f)" % [id, y])
	var t := Trinkets.new()
	add_child(t)
	var one := 0
	while Trinkets.of(one, "marquess") != ["duck"]:
		one += 1
	t.dress(one, "marquess", Face.rows().marquess)
	var v := Vector3(0, 0, -10)
	for i in 60:
		t.feel(1.0 / 60.0, v, Quaternion())
	check(t.things.size() == 1 and t.things[0].x == 0.0, "straight on it stays where it is")
	for i in 60:
		v.x -= 8.0 / 60.0
		t.feel(1.0 / 60.0, v, Quaternion())
	check(t.things[0].x > 3.0, "in a left turn it slides to the right (%.1f)" % t.things[0].x)
	t.feel(1.0 / 60.0, Vector3.ZERO, Quaternion())
	check(t.things[0].vy > 10.0, "and a crash throws it up")
	for i in 240:
		t.feel(1.0 / 60.0, Vector3.ZERO, Quaternion())
	check(t.things[0].y == 0.0 and t._still > 0.3 and absf(t.things[0].x) <= 26.0, "until it lies still again")
	t.queue_free()


func _sounds() -> void:
	var s := DashSounds.new()
	add_child(s)
	var reads := Dash.Readings.new()
	reads.on = true
	reads.lamps = {"battery": true}
	for i in 40:
		s.tell(0.1, 5, "marquess", reads)
	check(s.clicks == 0 and s.chimes == 0, "what was lit when we got in is no news")
	for i in 6:
		reads.lamps = {"battery": true, "left": true} if i % 2 == 0 else {"battery": true}
		s.tell(0.3, 5, "marquess", reads)
	check(s.clicks == 6 and s.chimes == 0, "a signal ticks, on and off (%d)" % s.clicks)
	reads.lamps["fuel"] = true
	for i in 100:
		s.tell(0.1, 5, "marquess", reads)
	check(s.chimes == 1, "a new lamp chimes once (%d)" % s.chimes)
	s.tell(0.1, 0, "", reads)
	s.queue_free()


static func _apart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _map() -> void:
	var m := Minimap.new()
	add_child(m)
	await get_tree().process_frame
	m.tell(1.0, Vector2.ZERO, 0.0, -1.0)
	check(m.rect() == Rect2(), "on foot with nowhere to go it is away")
	m.needed = true
	m.tell(1.0, Vector2.ZERO, 0.0, -1.0)
	check(m.rect().has_area(), "with somewhere to go it is there")
	m.needed = false
	for i in 8:
		m.tell(1.0, Vector2.ZERO, 0.0, -1.0)
	check(m.rect() == Rect2(), "and goes by itself")
	m.device = "nav"
	m.tell(1.0, Vector2.ZERO, 0.0, 12.0)
	check(m.rect().has_area() and not m.sheet.hues.is_empty(), "at the wheel it is the car's")
	var day: Dictionary = m.sheet.hues
	m.night = true
	m.tell(1.0, Vector2.ZERO, 0.0, 12.0)
	check(m.sheet.hues != day, "with other colors at night")
	m.device = ""
	for i in 8:
		m.tell(1.0, Vector2.ZERO, 0.0, 12.0)
	check(m.rect() == Rect2(), "an old truck has none")
	m.pick(1)
	check(m.picking() and m.picked == 1, "the button shows the places")
	m.queue_free()


func _turns() -> void:
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var g: Graph = Graph.from_data((JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("waterfront") + "/places.json")) as Dictionary).roads)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var ways := 0
	var bad: Array = []
	var ramps := 0
	for i in 40:
		var a := Vector3(r.randf_range(-200, 380), 0, r.randf_range(-400, 400))
		var b := Vector3(r.randf_range(-200, 380), 0, r.randf_range(-400, 400))
		a.y = float(Streets.nearest(g, a).at.y)
		b.y = float(Streets.nearest(g, b).at.y)
		var way := Streets.way(g, a, b)
		if way.size() < 2 or Graph.length_of(way) < 150.0:
			continue
		ways += 1
		var guide := Guide.new()
		guide.aim(b)
		guide.start(g, way, Streets._spot(way, 9.0) - way[0], false)
		var total := Graph.length_of(way)
		var said: Array = []
		var s := 0.0
		var step := 0.25
		while s <= total:
			var h := Streets._spot(way, minf(s + 2.0, total)) - Streets._spot(way, maxf(s - 2.0, 0.0))
			var line := guide.update(total - s, Streets._spot(way, s), h, 13.0)
			if line != "":
				said.append(line)
			s += step
		ramps += guide.steps.filter(func(x: Dictionary) -> bool: return x.kind in ["ramp", "exit"]).size()
		var corners := guide.steps.size() - 1
		if said.is_empty() or not String(said[-1]).begins_with("You have arrived"):
			bad.append("no end: %s" % [said])
		if said.filter(func(x: String) -> bool: return x.begins_with("You have arrived")).size() != 1:
			bad.append("not once: %s" % [said])
		if said.size() < corners or said.size() > corners * 2 + 1:
			bad.append("%d corners, %s" % [corners, said])
		for x: String in said:
			if x.contains("{") or x.contains("  ") or not x.ends_with("."):
				bad.append(x)
	check(bad.is_empty() and ways > 20, "every turn of %d ways is said, once or twice, and the end once (%s)" % [ways, bad.slice(0, 3)])
	note("%d ramps and exits on the way" % ramps)
	# The wrong way round, and another way to the same place.
	var way := Streets.way(g, Vector3(-67, 5, -60), Vector3(48, 4, 100))
	var along := (Streets._spot(way, 9.0) - way[0]).normalized()
	var guide := Guide.new()
	guide.start(g, way, -along, false)
	check(guide.back and guide.next(500.0).kind == "back", "it starts behind us")
	check(guide.update(500.0, way[0], -along, 0.0).begins_with("Turn around"), "so it says to turn")
	check(guide.update(500.0, way[0], -along, 0.0) == "", "once")
	guide.update(500.0, way[0], along, 5.0)
	check(not guide.back, "until we did")
	guide.start(g, way, along, true)
	check(guide.update(Graph.length_of(way), way[0], along, 10.0) == "Rerouting.", "off the way: a new one")
	guide.start(g, PackedVector3Array(), Vector3.ZERO, false)
	check(guide.next(0.0).is_empty() and guide.update(0.0, Vector3.ZERO, Vector3.ZERO, 0.0) == "", "nowhere to go, nothing to say")
	check(Guide.limit(g, Vector3(-70, 5, 70)) > 5.0 and Guide.limit(g, Vector3(-3000, 0, 0)) == 0.0, "the street has a limit, the sea none")


func _words() -> void:
	check(Guide.spoken(30.0) == "100 feet" and Guide.spoken(240.0) == "800 feet" and Guide.spoken(800.0) == "half a mile" and Guide.spoken(4830.0) == "3 miles", "distances as one says them")
	check(Guide.written(61.0) == "200 FT" and Guide.written(1609.0) == "1.0 MI", "and writes them")
	check(Guide.sign_of(11.176) == 25 and Guide.sign_of(13.4) == 30, "signs in fives")
	for q: String in ["FT", "MI"]:
		check(Paint.wide(q, 10.0) > 5.0, "there are letters for %s" % q)
