extends "res://tools/tests/test_base.gd"
## The people of the waterfront without anyone looking: where they can walk, who they are, and a week of their lives, run as
## fast as it goes. Then the same with a player standing in the street: who is worked out how closely, and what it costs.

const Baker := preload("res://src/bake/baker.gd")
const Graph := preload("res://src/roads/graph.gd")
const Walks := preload("res://src/pop/walks.gd")
const Folk := preload("res://src/pop/folk.gd")
const Days := preload("res://src/pop/days.gd")
const Residents := preload("res://src/pop/residents.gd")
const Strays := preload("res://src/pop/strays.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const M := Residents.M

var walks: Walks
var blocks: Array


func _ready() -> void:
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("waterfront") + "/places.json"))
	blocks = Walks.blocks_of(d)
	var t0 := Time.get_ticks_usec()
	walks = Walks.new(Graph.from_data(d.roads), d.doors, d.seats, blocks)
	note("made in %d ms" % ((Time.get_ticks_usec() - t0) / 1000))
	_ways()
	_who()
	if OS.get_cmdline_user_args().has("ways"):
		done("POP")
		return
	if not OS.get_cmdline_user_args().has("near"):
		_week()
	_near()
	done("POP")


func _ways() -> void:
	var spots := 0
	var bad := 0
	for a in walks.at.size():
		for b: int in walks._star.get_point_connections(a):
			if b < a or walks.crossing(a, b) != null:
				continue
			var m := walks.at[a].distance_to(walks.at[b])
			for k in ceili(m / 0.4):
				var p := walks.at[a].lerp(walks.at[b], k * 0.4 / m)
				spots += 1
				for o: Array in blocks:
					if absf(float(o[0]) - p.x) < 1.0 and Vector2(float(o[0]) - p.x, float(o[1]) - p.z).length() < float(o[2]) + 0.2:
						bad += 1
						break
	check(spots > 50000 and bad < spots / 5000, "sidewalks lead round what stands on them (%d of %d spots don't)" % [bad, spots])
	var from := walks.nearest(walks.door(150))
	var lost := range(walks.doors.size()).filter(func(i: int) -> bool: return walks.door_at[i] < 0 or walks.route(from, walks.door_at[i]).is_empty())
	check(lost.size() <= 3, "a way to every front door (all but %d)" % lost.size())      # the sea ends of three piers
	check(range(walks.seats.size()).all(func(i: int) -> bool: return walks.seat_at[i] < 0 or not walks.route(from, walks.seat_at[i]).is_empty()), "and every bench")
	var lit := 0
	var bold := 0
	for l: Walks.Link in walks.cross.values():
		if not (walks.graph.nodes[l.node].signal as Dictionary).is_empty():
			lit += 1
			for t in 40:
				if walks.walk_sign(l, t, 7.0) and range(8).any(func(s: int) -> bool: return walks.graph.light(l.node, l.edge, t + s) != Graph.Light.RED):
					bold += 1
			check(range(80).any(func(t: int) -> bool: return walks.walk_sign(l, t, 7.0)), "every light lets people across") if lit < 4 else null
	check(lit > 20 and bold == 0, "nobody is sent into a green light (%d crossings with lights)" % lit)


func _who() -> void:
	var a := Folk.new(walks, 7)
	var b := Folk.new(walks, 7)
	var c := Folk.new(walks, 8)
	check(a.locals == 300 and range(a.all.size()).all(func(i: int) -> bool: return a.all[i].name == b.all[i].name and a.all[i].home == b.all[i].home and a.all[i].work == b.all[i].work), "the same seed makes the same 300")
	check(range(300).filter(func(i: int) -> bool: return a.all[i].name == c.all[i].name).size() < 10, "another seed others")
	check(a.all.all(func(o: Folk.One) -> bool: return o.home >= 0 and o.name != "" and Folk.slot_of(o.id) == o.slot), "everyone has a name, a home and a number")
	var working := a.all.filter(func(o: Folk.One) -> bool: return o.work >= 0)
	check(working.size() > 200 and a.staff.size() > 180, "%d of them work, at %d places" % [working.size(), a.staff.size()])
	var was := a.all[5].name
	var id := a.all[5].id
	var o := a.replace(5)
	check(o.name != was and o.id != id and o.work == b.all[5].work and Folk.turn_of(o.id) == 1 and Folk.new(walks, 7, {5: 1}).all[5].name == o.name, "someone new takes over a job and a home")


func _people(name_: String) -> Residents:
	Game.open_world(name_, 7)
	Game.state.people.clear()
	var players := Players.new()
	var cars := Cars.new()
	var strays := Strays.new()
	var r := Residents.new()
	r.setup(players, cars, strays, walks)
	add_child(r)
	return r


func _done_with(r: Residents) -> void:
	var list := [r.strays, r.cars, r.players]
	r.players._probe.free()            # Players was never in the tree
	r.free()
	for n: Node in list:
		n.free()


## Seven days. Nobody watches, so everyone is as cheap as can be.
func _week() -> void:
	Clock.reset()
	Clock.set_day_minutes(48.0)
	var r := _people("pop_test")
	var t0 := Time.get_ticks_usec()
	var asleep := 0
	var nights := 0
	var early := 0
	var due := 0
	var kept := 0
	var idle: Array = []
	var night := [0, 0]
	var never := range(walks.doors.size()).filter(func(i: int) -> bool: return r.folk.all_night(String(walks.doors[i].brand), "cafe") and r.folk.staff.has(i))
	var busiest := 0
	var met := 0
	var home: Dictionary = {}          # slot -> hours at home since eight
	var short: Array = []
	var hour := -1
	var steps := 7 * 48 * 60 * Clock.TICK_HZ
	for n in steps:
		Clock._step()
		if n % 450 == 0:
			busiest = maxi(busiest, r.out.size())
		if Clock.hour() == hour or n < 3000:
			continue
		hour = Clock.hour()
		for l in r.lives:
			home[l.one.slot] = int(home.get(l.one.slot, 0)) + int(l.mode == M.IN and l.plan[l.k].act == Days.Act.HOME and l.plan[l.k].place == l.one.home)
		if hour == 8 and Clock.day() > 0:
			nights += 1
			for slot: int in home:
				asleep += int(home[slot] >= 6)
				if home[slot] < 6 and short.size() < 6: short.append([r.lives[slot].one.title, r.lives[slot].one.shift, home[slot]])
			home.clear()
		if hour in [1, 2, 3, 4] and Clock.day() > 0:
			night[0] += never.size()
			night[1] += never.filter(func(i: int) -> bool: return r.open.has(i)).size()
		for l in r.lives:
			met += int(l.mode == M.OUT and l.plan[l.k].act == Days.Act.MEET and l.plan[l.k].with >= 0 and r.lives[l.plan[l.k].with].mode == M.OUT)
		for door: int in r.folk.staff:     # an hour after opening, and until an hour before the end
			var w: Vector2 = r.folk.hours[door]
			var h := float(hour)
			var one := r.folk.all[int(r.folk.staff[door][0])]
			if not bool(one.job.leave) and h > w.x + 0.8 and h < w.y - 1.0 and (one.job.days as Array).has(float(Clock.weekday())):
				due += 1
				kept += int(r.open.has(door))
				if not r.open.has(door) and idle.size() < 5:
					idle.append("%s %02d %s" % [walks.doors[door].name, hour, M.keys()[r.lives[one.slot].mode]])
			early += int(r.open.has(door) and w.y <= 24.0 and (h < w.x - 1.0 or h > w.y + 1.0))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	note("a week in %.1f s, %.4f ms a tick; at most %d out at once; %d meetings" % [ms / 1000.0, ms / steps, busiest, met])
	check(nights >= 6 and asleep > nights * 300 * 0.97, "they sleep at home (%.1f of 300 have six hours a night, %s)" % [float(asleep) / nights, short])
	check(kept > due * 0.985, "shops open on time and stay open (%d of %d, %s)" % [kept, due, idle])
	check(early < due * 0.01, "and not when they shouldn't (%d)" % early)
	note("%s never close: open in %d of %d small hours" % [never.map(func(i: int) -> String: return String(walks.doors[i].name)), night[1], night[0]])
	check(night[1] > night[0] * 0.8, "somewhere there is coffee at four")
	check(busiest > 70 and busiest < 240, "the streets fill up by day")
	check(met > 20, "friends meet")
	check(r.lives.all(func(l: Residents.Life) -> bool: return l.mode == M.GONE or maxf(l.plan[l.k].until, r._leaves(l)) > Clock.game_s - 7200.0), "nobody is stuck in the past")
	# Loaded again, everybody is where they were.
	var was: Array = r.lives.map(func(l: Residents.Life) -> Array: return [l.mode, l.at])
	_done_with(r)
	r = Residents.new()
	r.setup(Players.new(), Cars.new(), Strays.new(), walks)
	add_child(r)
	var same := 0
	for i in 300:
		same += int((r.lives[i].at as Vector3).distance_to(was[i][1]) < 60.0)
	check(same > 255, "after loading %d of 300 are where they were" % same)
	_done_with(r)


## Noon, and someone stands on 1st Avenue.
func _near() -> void:
	Clock.reset()
	Clock.set_day_minutes(48.0)
	Clock.game_s = 12.0 * 3600.0
	var r := _people("pop_test")
	var b := Body.new()
	b.world = Residents.Players.Origin.new()
	add_child(b.world)
	b.world.add_child(b)
	b.put(Vector3(-59, 5.2, 60))
	r.players.bodies[1] = b
	var cost := PackedFloat32Array()
	var tiers := {}
	var wrong := 0
	var cross := 0
	var bold := 0
	var close := 0
	var pairs := 0
	var told := 0
	for n in 30 * 60:
		var t0 := Time.get_ticks_usec()
		Clock._step()
		cost.append((Time.get_ticks_usec() - t0) / 1000.0)
		if n < 60 or n % 6 != 0:
			continue
		for l: Residents.Life in r.out.values():
			var d := Vector2(l.at.x + 59.0, l.at.z - 60.0).length()
			tiers[l.tier] = int(tiers.get(l.tier, 0)) + 1
			wrong += int(l.tier == 0 and d > 95.0 or l.tier == 1 and (d < 74.0 or d > 415.0) or l.tier == 2 and d < 390.0)
			told += int((l.tier != 2) != Game.people.has(l.one.id))
			if l.mode == M.WALK and l.due == 0 and l.over[l.i] != null and l.tier != 2 and l.clear and l.s > 0.0 and l.scared <= 0.0:
				var link: Walks.Link = l.over[l.i]
				if not (walks.graph.nodes[link.node].signal as Dictionary).is_empty():
					cross += 1
					bold += int(walks.graph.light(link.node, link.edge, Residents.Town.now()) == Graph.Light.GREEN)
	note("tiers %s; %.3f ms a tick p95, usually %.3f; %d on crossings" % [tiers, p95(cost), p95(cost) if cost.is_empty() else Array(cost).reduce(func(x: float, y: float) -> float: return x + y) / cost.size(), cross])
	check(int(tiers.get(0, 0)) > 100 and wrong == 0, "how closely someone is worked out goes by how near a player is")
	check(told < 40, "and who is near is shared, nobody else")
	check(cross > 10 and bold == 0, "they wait for the light (%d of %d didn't)" % [bold, cross])
	check(p95(cost) < 0.8 * (2.5 if DisplayServer.get_name() == "headless" else 1.0), "300 people in %.2f ms" % p95(cost))
	# A dozen up the street and a dozen down it, along the same line, with the player standing on it.
	b.put(Vector3(-59.6, 5.2, 75.0))
	var some: Array = r.lives.slice(0, 24)
	for i in 24:
		var l: Residents.Life = some[i]
		r._vanish(l)
		var ends := PackedVector3Array([Vector3(-59.6, 5.14, 60.0 - i * 0.9), Vector3(-59.6, 5.14, 130.0)])
		if i % 2 == 0:
			ends = PackedVector3Array([Vector3(-59.6, 5.14, 90.0 + i * 0.9), Vector3(-59.6, 5.14, 20.0)])
		l.k = l.plan.size() - 1
		r._follow(l, ends, PackedInt64Array(), PackedVector3Array())
	pairs = 0
	close = 0
	var bumped := 0
	for n in 30 * 25:
		Clock._step()
		for i in 24:
			if some[i].mode != M.WALK:
				continue
			bumped += int(Vector2(some[i].at.x + 59.6, some[i].at.z - 75.0).length() < 0.36)
			for j in i:
				if some[j].mode == M.WALK and (i + j) % 2 == 1:
					var m: float = (some[i].at as Vector3).distance_to(some[j].at)
					pairs += int(m < 1.2)
					close += int(m < 0.36)
	note("two crowds: %d of %d too close, %d through the player" % [close, pairs, bumped])
	check(pairs > 60 and close < pairs * 0.12, "two crowds pass through each other's gaps")
	check(bumped < 12, "and round a player")
	r.scare(b.at(), 60.0)
	var from: Dictionary = {}
	for l: Residents.Life in r.out.values():
		if l.nerve >= 0.0:
			from[l] = l.at.distance_to(b.at())
	for n in 30 * 7:
		Clock._step()
	var ran := from.keys().filter(func(l: Residents.Life) -> bool: return l.at.distance_to(b.at()) > float(from[l]) + 10.0).size()
	check(from.size() > 10 and ran > from.size() * 0.85, "a shot sends them running (%d of %d)" % [ran, from.size()])
	r.players.bodies.clear()
	b.world.free()
	_done_with(r)
