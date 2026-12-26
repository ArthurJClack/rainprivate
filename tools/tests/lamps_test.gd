extends "res://tools/tests/props_test.gd"
## Street lamps: their sensors, sodium and LED, the ones that are worn out, shooting one out, what people see under it. Then the
## roofs of the baked city: everything on them stands on one, and the sums the shader reads.

const Lamps := preload("res://src/world/lamps.gd")
const Weather := preload("res://src/world/weather.gd")
const Minds := preload("res://src/pop/minds.gd")
const Signals := preload("res://src/view/signals.gd")
const Graph := preload("res://src/roads/graph.gd")
const Roofs := preload("res://src/bake/roofs.gd")
const Baker := preload("res://src/bake/baker.gd")
const Rooftops := preload("res://src/view/rooftops_view.gd")


func _go() -> void:
	Props.prepare()
	_sensors()
	_worn()
	await _shot_out()
	_counts()
	_roofs()
	done("LAMPS")


func _sensors() -> void:
	var led := Lamps.Lamp.new()
	led.hue = Lamps.COOL
	check(Lamps.level(led, 0.8, false, 0.0) == 0.0 and Lamps.level(led, 0.2, false, 0.0) == 1.0, "off by day, on at night, at once")
	check(Lamps.level(led, 0.4, true, 0.0) == 1.0 and Lamps.level(led, 0.4, false, 0.0) == 0.0, "in the morning it takes more light to turn one off than it took to turn it on")
	var hot := Lamps.Lamp.new()
	hot.sodium = true
	hot.hue = Lamps.SODIUM
	var early := Lamps.level(hot, 0.295, false, 0.0)
	check(early > 0.05 and early < 0.4 and Lamps.level(hot, 0.2, false, 0.0) == 1.0, "a sodium lamp warms up (%.2f at first)" % early)
	check(Lamps.color(hot, 0.1).b > Lamps.color(hot, 1.0).b, "pink before it is orange")
	# One evening over 1,500 of them.
	var all: Array = []
	for k in 1500:
		all.append(Lamps.made(k, Vector3((k % 50) * 90.0, 0, (k / 50) * 120.0)))
	var on := func(bright: float) -> int: return all.filter(func(l: Lamps.Lamp) -> bool: return Lamps.level(l, bright, false, 0.0) > 0.0).size()
	var many: Array = [on.call(1.0), on.call(0.33), on.call(0.30), on.call(0.27), on.call(0.1)]
	check(many[0] > 0 and many[0] < 60 and many[1] < many[2] and many[2] < many[3] and many[4] > 1420, "they come on one by one (%s of 1500)" % [many])
	var sodium := all.filter(func(l: Lamps.Lamp) -> bool: return l.sodium).size()
	check(sodium > 300 and sodium < 900, "some of town still has sodium lamps (%d)" % sodium)
	var a := Lamps.made(3, Vector3(12.3, 4, 99.1))
	var b := Lamps.made(3, Vector3(12.3, 4, 99.1))
	check(a.hue == b.hue and a.on_at == b.on_at and a.fault == b.fault, "the same lamp on every machine")


func _worn() -> void:
	var l := Lamps.Lamp.new()
	l.sodium = true
	l.fault = Lamps.Fault.CYCLES
	l.salt = 0.3
	var dark := 0
	var turns := 0
	var was := 1.0
	for s in 600:
		var k := Lamps.level(l, 0.0, false, float(s))
		dark += int(k == 0.0)
		turns += int(k == 0.0 and was > 0.0)
		was = k
	check(turns >= 8 and turns <= 16 and dark > 100 and dark < 300, "a worn out one goes out and starts over (%d times in ten minutes, dark for %d s)" % [turns, dark])
	l.fault = Lamps.Fault.STAYS_ON
	check(Lamps.level(l, 1.0, false, 0.0) == 1.0, "one with a broken sensor burns at noon")
	l.fault = Lamps.Fault.DEAD
	check(Lamps.level(l, 0.0, false, 0.0) == 0.0, "a dead one never does")


func _shot_out() -> void:
	await _set_up([["lamp", 0.0, 0.0, -20.0, 0.0, 0.0, 0.0], ["lamp", 40.0, 0.0, -20.0, 0.0, 0.0, 0.0]])
	var w := Weather.new()
	w.turn_plain("clear", 1.0)
	var lamps := Lamps.new()
	lamps.setup(props, null, w)
	for l: Lamps.Lamp in lamps.all.values():
		l.fault = Lamps.Fault.NONE
	add_child(lamps)
	check(lamps.all.size() == 2 and lamps.now(0) == 1.0, "a lamp in the street is lit at one in the morning")
	var minds := Minds.new()
	minds.weather = w
	for i in 2:
		var at := Vector2(float(props.list[i][1]), float(props.list[i][3]))
		(minds.lamps.get_or_add(Vector2i((at / 32.0).floor()), []) as Array).append(Vector3(at.x, at.y, i))
	minds.shines = lamps.now
	var under := minds._light(Vector3(0, 0, -21))
	var from := Vector3(3, 1.5, -2)
	var ray := (lamps.head(0) - from).normalized()
	check(lamps.hit(from, ray) == 0 and lamps.hit(from, (ray + Vector3(0.12, 0, 0)).normalized()) == -1, "a bullet has to be on it")
	lamps._shot(1, "pistol", from, PackedVector3Array([ray]), true)
	check(lamps.now(0) == 0.0 and lamps.now(1) == 1.0 and props.flags(0) & Props.F.LOOSE == 0, "a shot puts it out, the post stays, the next one is still lit")
	var after := minds._light(Vector3(0, 0, -21))
	check(under > 0.6 and after < 0.2, "and people see less there (%.2f, then %.2f)" % [under, after])
	check(props.place(0).origin.distance_to(props.home[0].origin) < 0.01 and int(props.moved[0][2]) == Props.F.DARK, "it is kept with what else is broken")
	check(lamps.hit(from, ray) == -1, "there is nothing left to hit")
	var about := props.players.bodies
	var watcher := Body.new()
	props.players.bodies = {7: watcher}
	watcher.world = props.world
	watcher.put(Vector3(20, 0, 0))
	check(not lamps.mend() and lamps.now(0) == 0.0, "nobody fixes it in front of us")
	props.players.bodies = {}
	check(lamps.mend() and lamps.now(0) == 1.0 and not props.moved.has(0), "the city does by the next morning")
	props.players.bodies = about
	watcher.free()
	w.turn_plain("clear", 12.0)
	check(lamps.now(1) == 0.0, "and at noon all are off")
	minds.free()
	w.free()
	lamps.queue_free()
	await _clear()


## The seconds under the hand run down to 1 and end as the cars get their green.
func _counts() -> void:
	var g: Graph = Graph.from_data(JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("halloway") + "/places.json")).roads)
	var tried := 0
	var good := 0
	for n in g.nodes.size():
		if not g.phased(n) or tried >= 12:
			continue
		tried += 1
		var edge := int((g.nodes[n].signal.groups as Dictionary).keys()[0])
		var last := 0
		var fine := true
		var runs := 0
		for s in 200:
			var left := Signals.shows(g, n, edge, s + 0.01) >> 5
			if last > 1:
				fine = fine and left == last - 1
			elif last == 1:
				fine = fine and left == 0 and g.light(n, edge, s + 0.01) != Graph.Light.RED
				runs += 1
			last = left
		good += int(fine and runs > 0)
	check(tried == 12 and good == tried, "the seconds for people on foot run down to the change (%d of %d crossings)" % [good, tried])


func _roofs() -> void:
	Roofs.prepare()
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("halloway") + "/places.json"))
	var lots: Dictionary = {}
	for p: Dictionary in places.parcels:
		for x in range(floori(float(p.x0) / 64.0), floori(float(p.x1) / 64.0) + 1):
			for z in range(floori(float(p.z0) / 64.0), floori(float(p.z1) / 64.0) + 1):
				(lots.get_or_add(Vector2i(x, z), []) as Array).append(p)
	var kinds: Dictionary = {}
	var off := 0
	for r: Array in places.roofs:
		kinds[r[0]] = int(kinds.get(r[0], 0)) + 1
		var c := Vector2i(floori(float(r[1]) / 64.0), floori(float(r[3]) / 64.0))
		var on := false
		for p: Dictionary in lots.get(c, []):
			on = on or float(r[1]) > float(p.x0) and float(r[1]) < float(p.x1) and float(r[3]) > float(p.z0) and float(r[3]) < float(p.z1) and float(r[2]) > float(p.y) + 2.5
		off += int(not on)
	var missing := Roofs.table.keys().filter(func(k: String) -> bool: return not k.begins_with("_") and not kinds.has(k))
	check((places.roofs as Array).size() > 3000 and off == 0, "%d things on roofs, all of them on one (%d aren't)" % [(places.roofs as Array).size(), off])
	check(missing.is_empty(), "every kind is up there somewhere (%s)" % ", ".join(missing))
	for k: String in Roofs.table:
		if not k.begins_with("_"):
			check(not Rooftops.pieces_of(Roofs.table[k]).is_empty() or Rooftops.Kit.count("roofs", k) > 0, "%s can be drawn" % k)
	var styles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/building_styles.json"))
	for s: String in styles:
		if not s.begins_with("_"):
			check((styles[s].roofs as Array).all(func(k: String) -> bool: return Roofs.KINDS.find(k) >= 0 and (float(styles[s].pitch) > 0.0) == (Roofs.KINDS.find(k) >= 4)), "%s has roofs that suit it" % s)
	check(Roofs.drains(10.0, 5.0) == 0 and Roofs.drains(16.0, 12.0) == 3, "wide roofs drain down the middle, small ones at the back")
