extends "res://tools/tests/interiors_test.gd"
## Attics and third floors of houses (src/interiors/loft.gd). Every one of the city's: one gets up there and into every room of it with
## a straight back, nothing sticks through the roof or hangs over nothing, and what can be taken can be reached. Then one on foot.
## `-- only <part ...>`: all foot.

const Loft := preload("res://src/interiors/loft.gd")
const Footing := preload("res://src/interiors/footing.gd")


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["all", _all_of_them], ["foot", _foot]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	done("LOFT")


static func outside(l: Loft, u: float, z: float) -> float:
	return l.high(l._in(u, z)) + l._thick()


func _all_of_them() -> void:
	Plan.prepare()
	if not Baker.up_to_date("halloway"):
		check(Baker.new().run("halloway") == OK, "the city bakes")
	var rooms: Array = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("halloway") + "/places.json")).rooms
	var homes := 0
	var forms := {}
	var named := {}
	var bad: Array = []
	var slow := 0.0
	var loot := 0
	var stacks := 0
	for r: Dictionary in rooms:
		var of: Dictionary = r.get("of", {})
		if of.is_empty() or of.use != "apartments":
			continue
		homes += 1
		if not of.has("loft"):
			continue
		var key := "%s %d" % [of.loft.form, Plan.floors(of)]
		forms[key] = int(forms.get(key, 0)) + 1
		stacks += int((of.loft as Dictionary).has("stack"))
		var t := Time.get_ticks_usec()
		var row := Plan.make(of)
		slow = maxf(slow, (Time.get_ticks_usec() - t) / 1000.0)
		var part: Dictionary = row.more[-1]
		var lift := float(part.at[2])
		var l := Loft.new(of.loft, lift)
		var m: Array = []
		for b: Array in part.boxes:
			var points: Array = []
			if b[0] == "sheet":
				for p: Array in b[1][1]:
					points.append([p[0], float(p[1]), p[2]])
			else:
				for k: float in [-0.5, 0.5]:
					for j: float in [-0.5, 0.5]:
						points.append([float(b[2][0]) + float(b[1][0]) * k, float(b[2][1]) - lift + float(b[1][1]) * 0.5, float(b[2][2]) + float(b[1][2]) * j])
			for p: Array in points:
				if not l.full and float(p[1]) > 0.0 and float(p[1]) > outside(l, p[0], p[2]) + (0.45 if (of.loft as Dictionary).has("stack") and Vector2(float(p[0]) - float(of.loft.stack[0]), float(p[2]) - float(of.loft.stack[1])).length() < 0.6 else 0.0):
					m.append("%s through the roof at %s, %.2f" % [b[0] if b[0] != "sheet" else b[1][0], p, float(p[1]) - outside(l, p[0], p[2])])
		var f := Footing.make(row.solids, Vector3(float(of.door), 0.0, -0.75)) as Footing
		var way: Array = row.ways[part.name]
		for w: Array in way.slice(-1):
			var a := f.nearest(Vector3(w[0], w[1], w[2]))
			if a.distance_to(Vector3(w[0], w[1], w[2])) > 0.5:
				m.append("no way up: %s, closest %s" % [w, a])
		for c: Array in part.rooms:
			named[c[0]] = int(named.get(c[0], 0)) + 1
			var mid := Vector3((float(c[1][0]) + float(c[1][1])) * 0.5, lift, (float(c[1][2]) + float(c[1][3])) * 0.5)
			var a := f.nearest(mid)
			if absf(a.y - lift) > 0.3 or a.x < float(c[1][0]) or a.x > float(c[1][1]) or a.z > float(c[1][2]) or a.z < float(c[1][3]):
				m.append("nobody gets into the %s" % c[0])
		for x: Array in row.loot:
			if float(x[1]) > lift:
				loot += 1
		if not m.is_empty():
			bad.append(r.id)
			if bad.size() < 12:
				note("%s %s w %s d %s: %s" % [r.id, of.loft, of.w, of.deep, m.slice(0, 3)])
	var n := 0
	for k: String in forms:
		n += int(forms[k])
	note("%s, %d chimneys, %.1f ms at most, %s" % [forms, stacks, slow, named])
	check(n > 150, "%d of %d homes have one" % [n, homes])
	check(bad.is_empty(), "nothing wrong in any (%d of them: %s)" % [bad.size(), bad.slice(0, 6)])
	check(loot > n, "%d things to find up there" % loot)


func _foot() -> void:
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.doors, Game.state.burgled]:
		d.clear()
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	_hour(3.0)
	cmd.stance = Body.Stance.STAND
	for form: String in ["side", "barn", "full"]:
		var with := _kind("apartments").filter(func(q: Rooms.Room) -> bool:
			return q.of.has("loft") and q.of.loft.form == form and not Burglary._has_alarm(q, burg.wealth(q)) and not Burglary._has_dog(q))
		note("%s: %d homes" % [form, with.size()])
		if with.is_empty():
			continue
		var r: Rooms.Room = with[0]
		await _to(r, float(r.of.door), 0.75)
		_live(r, -1)
		doors.picked(r.leaf)
		me.put(r.spot([float(r.of.door), 0.1, -1.0]))
		await _wait(0.5)
		var part: Dictionary = r.row.more[-1]
		var lift := float(part.at[2])
		var f := Footing.make(r.row.solids, Vector3(float(r.of.door), 0.0, -0.75)) as Footing
		var here := Vector3(float(r.of.door), 0.0, -1.0)
		for goal: Array in [["up", (r.row.ways[part.name] as Array)[-1]]] + (part.rooms as Array).map(func(c: Array) -> Array:
				return ["into the " + String(c[0]), [(float(c[1][0]) + float(c[1][1])) * 0.5, lift, (float(c[1][2]) + float(c[1][3])) * 0.5]]) + [["out", [r.of.door, 0.0, -1.0]]]:
			var to := f.nearest(Vector3(goal[1][0], goal[1][1], goal[1][2]))
			var way: Array = Array(f.way(here, to)).map(func(p: Vector3) -> Array: return [p.x, p.y, p.z])
			var lost := ""
			for w: Array in way:
				for tries in 4:                # around what the way doesn't know: a door that stands open
					lost = await _walk(r, [w])
					if lost == "":
						break
					cmd.move = Vector2(1.0 if tries % 2 == 0 else -1.0, -0.3) * 0.6
					await _wait(0.35 * (tries + 1))
					cmd.move = Vector2.ZERO
				if lost != "":
					break
			check(lost == "" and absf(me.at().y - r.at.y - to.y) < 0.35, "%s on foot, %s: %s (%.2f m up, %d steps)" % [goal[0], form, lost, me.at().y - r.at.y, way.size()])
			check(me.stance == Body.Stance.STAND and r.holds(me.at()), "upright and still at home")
			here = to
