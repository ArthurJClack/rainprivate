extends "res://tools/tests/test_base.gd"
## What is behind the front doors (src/interiors): 500 addresses of the city get rooms where everything can be reached, and no
## two shops next to each other look the same; then for real, on the waterfront: floors, doors, people at home, picking a
## lock, the alarm, a drawer, the pawn shop, waking somebody, and a guest who sees it too. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const WalkRooms := preload("res://tools/walk_rooms.gd")
const Trades := preload("res://src/core/trades.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Burglary := preload("res://src/interiors/burglary.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Doors := preload("res://src/doors/doors.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/interiors.json"
const S := 0.1
const M := Residents.M
const A := Burglary.A

var play: Node
var inside: Interiors
var burg: Burglary
var folk: Residents
var doors: Doors
var me: Body
var cmd := Cmd.new()
var notes: Array = []
var lines: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	inside = play.interiors
	burg = play.burglary
	folk = play.residents
	doors = play.doors
	me = play.players.mine()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	var parts := OS.get_cmdline_user_args().slice(1)
	if parts.is_empty() or parts.has("plans"):
		_plans()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.doors, Game.state.burgled]:
		d.clear()
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	burg.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	play.minds.said.connect(func(_id: int, text: String, _s: float) -> void: lines.append(text))
	for p: Array in [["floors", _floors], ["shop", _shop], ["home", _home], ["pick", _pick], ["alarm", _alarm], ["wakes", _wakes], ["looks", _looks], ["upstairs", _upstairs], ["over", _over_shop], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	note("interiors %.3f ms a frame now, %.3f at most; burglary %.3f, %.3f; doors %.3f, %.3f" % [Cost.avg(&"interiors"), Cost.peak(&"interiors"), Cost.avg(&"burglary"), Cost.peak(&"burglary"), Cost.avg(&"doors"), Cost.peak(&"doors")])
	Game.to_menu()
	await get_tree().process_frame
	done("INTERIORS")


# ---------------------------------------------------------------------------------------------------------------- the plans
func _plans() -> void:
	var tall := 0
	var more := {}                     # what shops have besides the room at the front -> how many
	var bright := 0
	var cuts := {}                     # and how those floors are cut up
	Plan.prepare()
	if not Baker.up_to_date("halloway"):
		check(Baker.new().run("halloway") == OK, "the city bakes")
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("halloway") + "/places.json"))
	var rooms: Array = (places.rooms as Array).filter(func(r: Dictionary) -> bool: return r.kind == "plan")
	check(rooms.size() > 2150, "every front door leads somewhere (%d of %d)" % [rooms.size(), (places.doors as Array).size()])
	var bad: Array = []
	var kinds: Dictionary = {}
	var slow := 0.0
	var n := 0
	# Every shop, bar, cafe and office, and every fourth of the others.
	for i in rooms.size():
		if not Plan.has_more(rooms[i].of.use) and i % 4 != 0:
			continue
		var of: Dictionary = rooms[i].of
		var t := Time.get_ticks_usec()
		var row := Plan.make(of)
		slow = maxf(slow, (Time.get_ticks_usec() - t) / 1000.0)
		kinds[row.kind] = int(kinds.get(row.kind, 0)) + 1
		n += 1
		var m := misses(row, of)
		var has := []
		for part: Dictionary in row.more:
			has.append(part.name)
			bright = maxi(bright, (part.lights as Array).size())
			m.append_array(misses(row, of, part).map(func(x: String) -> String: return part.name + ": " + x))
			if part.name != "rear" and row.kind != "home":
				m.append_array(_stairs_to(row, row.ways[part.name]))
			if row.kind != "home":
				cuts[[part.name, row.doors.filter(func(d: Array) -> bool: return _in_part(d[2], float(d[4]) if d.size() > 4 else 0.0, d[1], part) and d.size() > 4).map(func(d: Array) -> Array: return [snappedf(d[1], 0.5), snappedf(d[2], 0.5), d[3]])]] = true
		if row.kind == "home":
			tall += has.size()
		else:
			var key := " + ".join(has)
			more[key] = int(more.get(key, 0)) + 1
		if row.kind == "home" and row.has("climb") and (not (row.beds as Array).any(func(h: Dictionary) -> bool: return h.has("floor")) or (row.beds as Array).all(func(h: Dictionary) -> bool: return h.has("floor"))):
			m.append("no bed on every floor")
		if not m.is_empty():
			bad.append([rooms[i].id, row.kind, m])
			note("%s %s %s" % [rooms[i].id, row.kind, m])
	note("%s, %.1f ms at most, %d homes with an upstairs" % [kinds, slow, tall])
	check(tall > 0 and int(more.get("up", 0)) > 80 and int(more.get("down", 0)) > 80 and int(more.get("rear", 0)) > 80 and more.size() >= 5, "shops have a floor upstairs, a basement, rooms in the back, or two of them: %s" % more)
	var third := 0
	for key: String in more:
		third += int(more[key]) if key.contains("up2") else 0
	check(third > 20, "%d go up to a third floor" % third)
	check(bright <= 8, "%d lamps in one of those at most, a mesh takes 8" % bright)
	check(cuts.size() > 400, "cut up in %d ways" % cuts.size())
	# And on foot from the front door, in squares that lie differently: some of all, and those that once were shut (tools/walk_rooms.gd does all).
	var shut: Array = []
	for i in rooms.size():
		if i % 45 == 0 or rooms[i].id in ["2_1_w_2", "2_2_w_2", "hollow_hill_2_4_w_7"]:
			var out := WalkRooms.missed(rooms[i].of)
			if not out.is_empty():
				shut.append([rooms[i].id, out])
	check(shut.is_empty(), "nobody has to climb over a sofa %s" % [shut.slice(0, 4)])
	check(n >= 500 and bad.is_empty(), "%d addresses, everything in them can be reached %s" % [n, bad.slice(0, 4)])
	var many := 0
	var hung := 0
	for r: Dictionary in rooms:
		if String(r.of.use) == "bar":
			var row := Plan.make(r.of)
			many = maxi(many, (row.lights as Array).size())
			hung += int((row.lights as Array).any(func(l: Array) -> bool: return l.size() > 3))
	check(hung > 0 and many <= 8, "lamps hang over the tables of %d bars, %d lights in one room at most" % [hung, many])
	var a := Plan.make(rooms[7].of)
	check(a == Plan.make(rooms[7].of), "the same door, the same rooms")
	# Next to each other: the same side of a street, not 40 m apart.
	var shops: Array = rooms.filter(func(r: Dictionary) -> bool: return r.of.use != "apartments")
	var same := 0
	var pairs := 0
	var looks: Dictionary = {}
	for r: Dictionary in shops:
		looks[r.id] = Plan.make(r.of).look
	for i in shops.size():
		for k in range(i + 1, shops.size()):
			if absf(float(shops[i].x) - float(shops[k].x)) < 12.0 and absf(float(shops[i].z) - float(shops[k].z)) < 40.0:
				pairs += 1
				same += int(looks[shops[i].id] == looks[shops[k].id])
	check(pairs > 200 and same == 0, "no two shops side by side are alike (%d of %d)" % [same, pairs])


## Is that spot in that part of a place? {} = the room at the front.
static func _in_part(z: float, y: float, x: float, part: Dictionary) -> bool:
	var at: Array = part.at
	return x > float(at[0]) - 0.01 and x < float(at[1]) + 0.01 and y > float(at[2]) - 0.3 and y < float(at[3]) and z < float(at[4]) + 0.01 and z > float(at[5]) - 0.01


## 1 = something is there that one can't walk through, given how wide one is. at: [x0, x1, y0, y1, z0, z1], else the room at the front.
static func grid(row: Dictionary, grow: float, at: Array = []) -> Array:
	if at.is_empty():
		at = [float(row.size[0]) * -0.5, float(row.size[0]) * 0.5, 0.0, 3.0, 0.0, -float(row.size[2])]
	var nx := int((float(at[1]) - float(at[0])) / S)
	var nz := int((float(at[4]) - float(at[5])) / S)
	var g := PackedByteArray()
	g.resize(nx * nz)
	for s: Array in row.solids:
		var a: Array = s[0]; var c: Array = s[1]
		if float(c[1]) - float(at[2]) + float(a[1]) * 0.5 < 0.3 or float(c[1]) - float(at[2]) - float(a[1]) * 0.5 > 1.8:
			continue
		var x0 := float(c[0]) - float(a[0]) * 0.5 - grow - float(at[0])
		var x1 := float(c[0]) + float(a[0]) * 0.5 + grow - float(at[0])
		var z0 := float(at[4]) - float(c[2]) - float(a[2]) * 0.5 - grow
		var z1 := float(at[4]) - float(c[2]) + float(a[2]) * 0.5 + grow
		for j in range(maxi(ceili(z0 / S - 0.5), 0), mini(floori(z1 / S - 0.5), nz - 1) + 1):
			for i in range(maxi(ceili(x0 / S - 0.5), 0), mini(floori(x1 / S - 0.5), nx - 1) + 1):
				g[j * nx + i] = 1
	return [g, nx, nz]


## What in there nobody gets to: in the room at the front, or in one of row.more.
static func misses(row: Dictionary, of: Dictionary, part: Dictionary = {}) -> Array:
	var at: Array = part.get("at", [float(row.size[0]) * -0.5, float(row.size[0]) * 0.5, 0.0, float(row.size[1]), 0.0, -float(row.size[2])])
	var up := float(at[2])
	var gg := grid(row, 0.3, at)
	var g: PackedByteArray = gg[0]; var nx: int = gg[1]; var nz: int = gg[2]
	var cell := func(p: Array) -> Vector2i: return Vector2i(clampi(int((float(p[0]) - float(at[0])) / S), 0, nx - 1), clampi(int((float(at[4]) - float(p[-1])) / S), 0, nz - 1))
	var mine := func(p: Array) -> bool:
		var y := float(p[1]) if p.size() > 2 else 0.0
		return absf(y - up) < 0.05 and (p.size() > 2 or part.is_empty()) and _in_part(p[-1], y, p[0], {"at": at})
	var st: Vector2i = cell.call([of.door, -0.45])
	var holes: Array = [part.hole] if String(part.get("name", "")).begins_with("up") else ((row.more as Array).filter(func(m: Dictionary) -> bool: return m.name == "down").map(func(m: Dictionary) -> Array: return m.hole) if part.is_empty() else [])
	for hole: Array in holes:          # no floor over the stairs
		for j in nz:
			for i in nx:
				var x := float(at[0]) + (i + 0.5) * S
				var z := float(at[4]) - (j + 0.5) * S
				if x > float(hole[0]) and x < float(hole[1]) and z < float(hole[2]) and z > float(hole[3]):
					g[j * nx + i] = 1
	if not part.is_empty():
		st = cell.call((row.ways[part.name] if row.has("ways") else (row.browse as Array).filter(func(b: Dictionary) -> bool: return b.has("floor"))[0].way)[-1])
	if g[st.y * nx + st.x] == 1:
		return ["door blocked"]
	var todo := [st]
	g[st.y * nx + st.x] = 2
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
			var q := c + d
			if q.x < 0 or q.y < 0 or q.x >= nx or q.y >= nz or g[q.y * nx + q.x] != 0:
				continue
			g[q.y * nx + q.x] = 2
			todo.append(q)
	var near := func(p: Array, rr: float) -> bool:
		var c: Vector2i = cell.call(p)
		var k := int(rr / S)
		for j in range(maxi(c.y - k, 0), mini(c.y + k, nz - 1) + 1):
			for i in range(maxi(c.x - k, 0), mini(c.x + k, nx - 1) + 1):
				if g[j * nx + i] == 2 and Vector2(i - c.x, j - c.y).length() * S <= rr:
					return true
		return false
	var miss := []
	if part.is_empty() and row.has("clerk") and not near.call(row.clerk.at, 0.1):
		miss.append("clerk")
	for b: Dictionary in row.browse:
		if mine.call(b.at) and not near.call(b.at, 0.1 if row.kind != "home" else 1.6):
			miss.append("browse %s" % [b.at])
	for l: Array in row.loot:
		if _in_part(l[2], l[1], l[0], {"at": at}) and not near.call([l[0], l[2]], 1.0):
			miss.append("loot " + l[3])
	for h: Dictionary in (row.beds as Array) + (row.staff as Array):
		if mine.call(h.at) and not near.call(h.at, 1.6 if h in row.beds else 0.8):
			miss.append("bed or desk")
		for w: Array in h.way:
			if mine.call(w) and not near.call(w, 0.15):
				miss.append("way %s" % [w])
	for w: Array in (row.get("ways", {}) as Dictionary).get(part.get("name", ""), []):
		if mine.call(w) and not near.call(w, 0.15):
			miss.append("way in %s" % [w])
	if part.is_empty() and not near.call([row.panel[0], row.panel[2]], 0.8):
		miss.append("panel")
	for d: Array in row.doors:
		if (d.size() > 4) == part.is_empty() or d.size() > 4 and not _in_part(d[2], d[4], d[1], part):
			continue
		var a := Vector2(d[1], d[2]) + Vector2(cos(float(d[3])), -sin(float(d[3]))) * 0.57
		var n := Vector2(-sin(float(d[3])), cos(float(d[3]))) * 0.45
		if a.y - n.y > float(at[5]) and not near.call([a.x - n.x, a.y - n.y], 0.15) or not near.call([a.x + n.x, a.y + n.y], 0.15):
			miss.append("door")
	return miss


## The stairs of a shop: every step there, none higher than one can walk, nothing standing on them.
static func _stairs_to(row: Dictionary, way: Array) -> Array:
	var bad: Array = []
	for k in way.size() - 1:
		if absf(float(way[k][1]) - float(way[k + 1][1])) > 0.5:
			bad += _flight(row, way[k], way[k + 1])
	return bad


static func _flight(row: Dictionary, a: Array, b: Array) -> Array:
	var foot: Array = a if float(a[1]) < float(b[1]) else b
	var top: Array = b if foot == a else a
	var y := float(foot[1])
	var n := ceili(absf(float(top[0]) - float(foot[0])) / 0.05)
	for i in n + 6:
		var x := lerpf(float(foot[0]), float(top[0]), float(i) / n)
		var high := float(foot[1]) - 1.0
		for s: Array in row.solids:
			if absf(float(s[1][0]) - x) <= float(s[0][0]) * 0.5 + 0.03 and absf(float(s[1][2]) - float(foot[2])) <= float(s[0][2]) * 0.5:
				var under := float(s[1][1]) - float(s[0][1]) * 0.5
				if under < y + 0.5:
					high = maxf(high, float(s[1][1]) + float(s[0][1]) * 0.5)
				elif under < y + 1.95:
					return ["something over the stairs at %.2f" % x]
		if high > y + 0.21 or high < y - 0.01:
			return ["a step from %.2f to %.2f" % [y, high]]
		y = high
	return [] if absf(y - float(top[1])) < 0.02 else ["stairs that end at %.2f" % y]


# ------------------------------------------------------------------------------------------------------------------ for real
func _kind(use: String, name_: String = "") -> Array[Rooms.Room]:
	return inside.all.filter(func(r: Rooms.Room) -> bool: return r.of.use == use and (name_ == "" or Trades.words(String(r.of.name)).contains(name_)))


func _to(r: Rooms.Room, x: float, z: float) -> void:
	me.put(r.spot([x, 0.15, z]))
	await _until(func() -> bool: return r.ready and Streamer.running() and play.players._stands(me), 12.0)
	await _wait(0.5)


func _face(at: Vector3) -> void:
	var to := at - me.at()
	cmd.yaw = atan2(-to.x, -to.z)
	cmd.aim_yaw = cmd.yaw
	await _wait(0.4)


func _use(s: float = 0.1) -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(s)
	cmd.buttons = 0
	await _wait(0.1)


## Nobody at home there, or just that one, at step `act`.
func _live(r: Rooms.Room, act: int) -> Residents.Life:
	for l in folk.lives:
		if not l.plan.is_empty() and l.plan[l.k].place == r.door:
			_send(l, -1, Days.Act.HOME)
	if act < 0:
		return null
	var one := folk.lives[5]
	one.one.unit = 0
	_send(one, r.door, act)
	return one


func _send(l: Residents.Life, door: int, act: int) -> void:
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	l.pose = 0
	l.fled = false                     # not still running from us in the part before
	l.scared = 0.0
	var s := Days.Step.new()
	s.act = act
	s.place = door if door >= 0 else l.one.home if l.one.home != l.plan[l.k].place else folk.lives[9].one.home
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	var then := Days.Step.new()
	then.act = Days.Act.HOME
	then.place = l.one.home
	then.at = s.until
	then.until = s.until + Days.DAY
	l.plan = [s, then] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)


func _hour(h: float) -> void:
	Clock.game_s = floorf(Clock.game_s / Days.DAY) * Days.DAY + h * Days.H


func _floors() -> void:
	var bad: Array = []
	var n := 0
	for i in range(0, inside.all.size(), 21):
		var r := inside.all[i]
		var w: float = r.row.size[0]
		var d: float = r.row.size[2]
		await _to(r, float(r.of.door), 1.2)
		if not r.ready:
			bad.append([r.id, "never came"])
			continue
		n += 1
		var hits: Array = []
		for x: float in [-0.42, 0.0, 0.42]:
			for z: float in [-0.1, -0.5, -0.95]:
				var at := r.spot([x * w, 0.0, z * d])
				var hit: Dictionary = play.combat._wall(at + Vector3.UP * 0.25, at + Vector3.DOWN * 1.0)
				var hole := (r.row.more as Array).any(func(m: Dictionary) -> bool: return m.name == "down" and x * w > float(m.hole[0]) - 0.1 and x * w < float(m.hole[1]) + 0.1 and z * d < float(m.hole[2]) + 0.1)
				if not hole and (hit.is_empty() or absf((hit.at as Vector3).y - at.y) > 0.03 and not _is_ours(r, at, (hit.at as Vector3).y - at.y)):
					hits.append([x, z, (hit.at as Vector3).y - at.y if not hit.is_empty() else INF])
				# Anything of the ground that sticks out of the floor would stop a ray from above first.
				hit = play.combat._wall(at + Vector3.UP * (float(r.row.size[1]) - 0.1), at + Vector3.UP * 0.05)
				if not hit.is_empty() and not _is_ours(r, at, (hit.at as Vector3).y - at.y):
					hits.append([x, z, "in the way"])
		if not hits.is_empty():
			bad.append([r.id, hits.slice(0, 2)])
	check(n >= 14 and bad.is_empty(), "%d rooms stand on their floors %s" % [n, bad.slice(0, 4)])
	# The ground has made way for what is under and behind them, and there is a floor everywhere.
	n = 0
	bad.clear()
	for k: String in ["below", "rear"]:
		var with_ := inside.all.filter(func(r: Rooms.Room) -> bool: return r.of.has(k))
		for i in range(0, with_.size(), maxi(with_.size() / 8, 1)):
			var r: Rooms.Room = with_[i]
			await _to(r, float(r.of.door), 1.2)
			for part: Dictionary in r.row.get("more", []):
				if String(part.name).begins_with("up"):      # it has the stairs in it
					continue
				n += 1
				for x: float in [0.04, 0.35, 0.65, 0.96]:
					for z: float in [0.04, 0.35, 0.65, 0.96]:
						var at := r.spot([lerpf(part.at[0], part.at[1], x), part.at[2], lerpf(part.at[4], part.at[5], z)])
						var hit: Dictionary = play.combat._wall(at + Vector3.UP * (float(part.at[3]) - float(part.at[2]) - 0.1), at + Vector3.DOWN)
						if hit.is_empty() or absf((hit.at as Vector3).y - at.y) > 0.03 and not _is_ours(r, at, (hit.at as Vector3).y - r.at.y):
							bad.append([r.id, part.name, x, z, (hit.at as Vector3).y - at.y if not hit.is_empty() else INF])
	check(n >= 14 and bad.is_empty(), "%d basements and back rooms, and nothing of the ground in them %s" % [n, bad.slice(0, 6)])
	check(inside.live.size() < 45, "only those close by are there (%d of %d)" % [inside.live.size(), inside.all.size()])


## Is one of the room's own things there?
func _is_ours(r: Rooms.Room, at: Vector3, y: float) -> bool:
	var l := Basis(Vector3.UP, -r.yaw) * (at - r.at)
	for s: Array in r.row.solids:
		if absf(l.x - float(s[1][0])) <= float(s[0][0]) * 0.5 + 0.05 and absf(l.z - float(s[1][2])) <= float(s[0][2]) * 0.5 + 0.05 and y <= float(s[1][1]) + float(s[0][1]) * 0.5 + 0.05:
			return true
	for i in r.doors:                  # or a leaf
		if doors.list[i].at.distance_to(at) < 1.3:
			return true
	return false


func _shop() -> void:
	_hour(13.0)
	var r := _kind("shop", "BOOKS")[0]
	await _to(r, float(r.of.door), 3.0)
	var l := _live(r, Days.Act.WORK)
	await _until(func() -> bool: return not doors.locked(r.leaf), 3.0)
	check(l.mode == M.OUT and r.holds(l.at) and inside.is_open(r) and not doors.locked(r.leaf), "somebody is behind the counter, so it is open")
	await _face(r.spot([float(r.of.door), 0.0, -4.0]))
	cmd.move = Vector2(0, 1)
	await _until(func() -> bool: return r.holds(me.at()) and me.at().distance_to(r.at) > 1.0, 5.0)
	await _wait(0.4)
	cmd.move = Vector2.ZERO
	check(r.holds(me.at()) and inside.at(me.at()) == r, "we walk in off the street")
	var i := int(play.holdup.active.filter(func(k: int) -> bool: return play.holdup.stores[k].room == r)[0])
	await _until(func() -> bool: return play.holdup.stores[i].clerk == l, 3.0)
	check(play.holdup.stores[i].clerk == l and play.holdup.till(i) > 0, "it has a till that can be robbed ($%d)" % play.holdup.till(i))
	check(burg.near(me) == 0 and not burg.trespasses(1, r), "nobody minds us in there")
	_live(r, -1)
	folk._news[r.door] = Clock.tick_count - Residents.CLOSES      # nobody for a while
	await _until(func() -> bool: return doors.locked(r.leaf), 5.0)
	check(doors.locked(r.leaf) and doors.from_inside(r.leaf, me.at()), "they go home and lock up; we can still get out")


func _home() -> void:
	_hour(19.0)
	var r := _kind("apartments")[3]
	await _to(r, float(r.of.door), 1.5)
	var l := _live(r, Days.Act.HOME)
	check(l.mode == M.OUT and l.pose == 1 and r.holds(l.at), "in the evening they sit at home")
	await _until(func() -> bool: return doors.locked(r.leaf), 5.0)      # behind whoever just left
	check(doors.locked(r.leaf) and doors.word(r.leaf, me.at()) == "KICK IN", "behind a locked door")
	_hour(2.0)
	l = _live(r, Days.Act.HOME)
	check(l.pose == 2 and r.holds(l.at), "at night they sleep")
	# Out of the door and in again, with their own key.
	_hour(9.0)
	l = _live(r, Days.Act.HOME)
	var opened := [0]
	var hear := func(i: int, how: String, _at: Vector3) -> void:
		if i == r.leaf and how == "open":
			opened[0] += 1
	doors.went.connect(hear)
	var s := Days.Step.new()
	s.act = Days.Act.FRONT
	s.place = r.door
	s.until = Clock.game_s + Days.DAY
	l.plan = [l.plan[0], s] as Array[Days.Step]
	l.k = 1
	folk._set_out(l, l.plan[0])
	await _until(func() -> bool: return l.mode == M.OUT and not r.holds(l.at), 25.0)
	check(opened[0] > 0 and not r.holds(l.at), "they come out through the door (%d)" % opened[0])
	doors.went.disconnect(hear)
	var far := _kind("apartments").filter(func(q: Rooms.Room) -> bool: return q.at.distance_to(r.at) > 150.0)[0] as Rooms.Room
	_live(r, Days.Act.HOME)
	await _to(far, float(far.of.door), 1.5)
	check(not r.ready and folk.lives[5].mode == M.IN and folk.lives[5].nook.is_empty(), "far away there is only a door, and they are behind it")


## A home without a dog, with or without an alarm.
func _house(alarm: bool, k: int = 0) -> Rooms.Room:
	return _kind("apartments").filter(func(r: Rooms.Room) -> bool: return Burglary._has_alarm(r, burg.wealth(r)) == alarm and not Burglary._has_dog(r))[k]


func _pick() -> void:
	_hour(2.0)
	notes.clear()
	var r := _house(false)
	await _to(r, float(r.of.door), 0.75)
	_live(r, -1)
	await _face(doors.handle(r.leaf))
	check(me.choices().any(func(c: Dictionary) -> bool: return String(c.text).contains("PICK")), "one can pick it (%s)" % me.prompt())
	var heard: Array = []
	var hear := func(i: int, how: String, _at: Vector3) -> void:
		if i == r.leaf:
			heard.append(how)
	doors.went.connect(hear)
	await _use(5.4)
	await _wait(0.4)
	check(heard.has("pick") and not heard.has("kick") and not heard.has("burst") and not doors.locked(r.leaf), "held down, it opens without a noise %s" % [heard])
	doors.went.disconnect(hear)
	await _wait(1.5)
	check(not doors.locked(r.leaf), "and stays open")
	# Something to take.
	var i := 0
	var alone := 0.0                   # the one with the most room round it, or the hand goes to its neighbor
	for k in (r.row.loot as Array).size():
		if r.row.loot[k][3] in ["drawer", "jewels", "closet"] and float(r.row.loot[k][1]) < 2.0:
			var gap := 9.0
			for o in (r.row.loot as Array).size():
				if o != k and float(r.row.loot[o][1]) < 2.0:
					gap = minf(gap, Vector2(float(r.row.loot[o][0]) - float(r.row.loot[k][0]), float(r.row.loot[o][2]) - float(r.row.loot[k][2])).length())
			if gap > alone:
				alone = gap
				i = k
	var at := r.spot([r.row.loot[i][0], 0.0, r.row.loot[i][2]])
	var spot := _beside(r, at)
	me.put(spot)
	await _wait(0.4)
	await _face(at)
	check(me.prompt().begins_with("SEARCH"), "there is a %s: \"%s\"" % [r.row.loot[i][3], me.prompt()])
	var had := Wallet.has(1) + burg.mine.size()
	await _use()
	await _wait(0.8)
	check(String(burg.me.doing) == "SEARCHING", "it takes a moment")
	await _until(func() -> bool: return not notes.is_empty(), 6.0)
	check(not notes.is_empty() and burg.state(r).taken & (1 << i) != 0, "we have been through it: %s" % [notes])
	check(notes.has("NOTHING IN THERE") or Wallet.has(1) + burg.mine.size() > had, "and got what was in there")
	await _wait(0.3)
	check(burg.near(me) != 1 + 1000 * int(burg.number[r]) + i, "once")
	# Sold.
	burg._swag(1).append(["PEARLS", 200])
	burg._tell_swag(1)
	_hour(13.0)
	var pawns := inside.all.filter(func(q: Rooms.Room) -> bool: return Plan.kind_of(q.of.use, q.of.name) == "pawn")
	check(not pawns.is_empty(), "there is a pawn shop")
	pawns.sort_custom(func(a: Rooms.Room, b: Rooms.Room) -> bool: return Burglary.Cash.is_fence(a) and not Burglary.Cash.is_fence(b))      # one that takes everything
	var p: Rooms.Room = pawns[0]
	check(Burglary.Cash.is_fence(p), "one of them has a fence in the back")
	var owed := 0
	for t: Array in burg.mine:
		owed += Burglary.offer(p, t, 0)
	await _to(p, float(p.of.door), -0.9)
	_live(p, Days.Act.WORK)
	var reg := p.spot([p.row.register[0], 0.0, p.row.register[2]])
	me.put(_beside(p, reg, 1.1))
	await _wait(1.0)
	await _face(reg)
	var money := Wallet.has(1)
	check(me.prompt().begins_with("SELL"), "which buys: \"%s\"" % me.prompt())
	await _use()
	await _wait(0.4)
	check(Wallet.has(1) == money + owed and burg.mine.is_empty(), "for $%d" % owed)


## Somewhere to stand by a thing, on the side one can get to.
func _beside(r: Rooms.Room, at: Vector3, far: float = 0.8) -> Vector3:
	var gg := grid(r.row, 0.36)
	var best := at
	for a in 16:
		for d: float in [far, far + 0.2]:
			var p := at + Basis(Vector3.UP, a * TAU / 16.0) * Vector3(0, 0, d)
			var l := Basis(Vector3.UP, -r.yaw) * (p - r.at)
			var c := Vector2i(int((l.x + float(r.row.size[0]) * 0.5) / S), int(-l.z / S))
			if c.x >= 0 and c.y >= 0 and c.x < int(gg[1]) and c.y < int(gg[2]) and gg[0][c.y * int(gg[1]) + c.x] == 0 and (r.row.get("clerk", {}) as Dictionary).is_empty():
				return p + Vector3.UP * 0.1
			elif r.row.has("clerk") and c.x >= 0 and c.y >= 0 and c.x < int(gg[1]) and c.y < int(gg[2]) and gg[0][c.y * int(gg[1]) + c.x] == 0:
				var k := r.spot(r.row.clerk.at)
				if best == at or p.distance_to(k) > best.distance_to(k):
					best = p
	return best + Vector3.UP * 0.1


func _alarm() -> void:
	_hour(3.0)
	notes.clear()
	var r := _house(true)
	await _to(r, float(r.of.door), 0.75)
	_live(r, -1)
	play.police.amnesty()
	var s := burg.state(r)
	check(s.alarm == A.READY, "a home with an alarm")
	doors.picked(r.leaf)
	me.put(r.spot([float(r.of.door), 0.1, -1.0]))
	await _until(func() -> bool: return s.alarm == A.COUNTS, 2.0)
	check(s.alarm == A.COUNTS and s.t > 15.0, "it counts down once we are in (%.0f s)" % s.t)
	var panel := r.spot([r.row.panel[0], 0.0, r.row.panel[2]])
	me.put(panel + Basis(Vector3.UP, r.yaw) * Vector3(0, 0.1, -0.7))
	await _wait(0.4)
	await _face(panel)
	check(me.prompt() == "SWITCH THE ALARM OFF", "at the panel: \"%s\"" % me.prompt())
	await _use()
	await _until(func() -> bool: return s.alarm == A.OFF, 7.0)
	check(s.alarm == A.OFF and notes.has("THE ALARM IS OFF"), "which we switch off in time")
	check(play.police.cases().is_empty(), "nobody knows")
	r = _house(true, 1)
	await _to(r, float(r.of.door), 0.75)
	_live(r, -1)
	s = burg.state(r)
	doors.picked(r.leaf)
	me.put(r.spot([float(r.of.door), 0.1, -1.0]))
	await _until(func() -> bool: return s.alarm == A.COUNTS, 2.0)
	s.t = 1.0
	await _until(func() -> bool: return s.alarm == A.RINGS, 3.0)
	await _wait(0.5)
	check(s.alarm == A.RINGS and play.police.cases().any(func(c: Object) -> bool: return c.what == "break_in"), "the next one goes off, and the police hear of it")


func _wakes() -> void:
	_hour(3.0)
	lines.clear()
	var r := _house(false, 2)
	await _to(r, float(r.of.door), 0.75)
	play.police.amnesty()
	var l := _live(r, Days.Act.HOME)
	l.one.traits.calm = 0.3
	l.one.traits.brave = 0.4
	l.one.gun = ""
	doors.picked(r.leaf)
	cmd.stance = Body.Stance.CROUCH
	me.put(r.spot([float(r.of.door), 0.1, -1.0]))
	await _wait(3.0)
	check(l.pose == 2, "on tiptoe nobody wakes")
	cmd.stance = Body.Stance.STAND
	doors.strike(r.doors[1] if r.doors.size() > 1 else r.leaf, me.at(), 1.0)
	doors.strike(r.leaf, me.at(), 1.0)
	burg._loud(burg.state(r), 1.2)
	await _until(func() -> bool: return l.pose != 2, 4.0)
	check(l.pose != 2 and not lines.is_empty(), "a door that slams wakes them: %s" % [lines])
	await _until(func() -> bool: return play.police.cases().any(func(c: Object) -> bool: return c.what == "break_in"), 14.0)
	check(play.police.cases().any(func(c: Object) -> bool: return c.what == "break_in"), "awake with somebody about, they call the police from the bedroom")
	me.put(_beside(r, l.at, 1.3))
	await _until(func() -> bool: return burg.state(r).seen.has(l), 6.0)
	check(burg.state(r).seen.has(l), "they see us: %s" % [lines])
	await _until(func() -> bool: return play.police.cases().any(func(c: Object) -> bool: return c.what == "burglary"), 25.0)
	check(play.police.cases().any(func(c: Object) -> bool: return c.what == "burglary"), "and call the police")


## Somebody with nerve gets up, comes to the front door and goes back to bed, or finds the lock open, or us.
func _looks() -> void:
	for open_: bool in [false, true]:
		_hour(3.0)
		lines.clear()
		var r := _house(false, 3 if open_ else 4)
		await _to(r, float(r.of.door), 0.75)
		play.police.amnesty()
		var l := _live(r, Days.Act.HOME)
		l.one.traits.calm = 0.3
		l.one.traits.brave = 0.7
		l.one.gun = ""
		if open_:
			doors.picked(r.leaf)
		cmd.stance = Body.Stance.CROUCH
		var bed := l.at
		var door := r.spot([float(r.of.door), -1.0])
		me.put(r.spot([float(r.of.door), 0.1, -1.0]))
		await _wait(0.5)
		var s: Burglary.State = burg.state(r)
		s.wakes[l] = 9.0
		await _until(func() -> bool: return l.pose == 1, 2.0)
		me.put(r.at + Basis(Vector3.UP, r.yaw) * Vector3(float(r.of.door), 0.3, 6.0))       # outside for now
		s.wakes[l] = 5.0
		check(l.pose == 1, "awake, on the edge of the bed")
		burg._people(s, 0.0, [])                     # nobody in there: nobody gets up
		check(l.prowl == 0, "with nobody about they stay in bed")
		check(folk.prowl(l), "up they get")
		await _until(func() -> bool: return l.prowl == 2, 25.0)
		check(l.prowl == 2 and l.at.distance_to(door) < 0.6 and absf(l.at.y - door.y) < 0.2, "and come to the front door, %.1f m from it" % l.at.distance_to(door))
		var said := str(lines)
		check(play.police.cases().any(func(c: Object) -> bool: return c.what == "break_in") == open_, "%s: %s" % ["the lock is open, they call" if open_ else "the lock is fine", said])
		await _until(func() -> bool: return l.prowl == 0 and l.mode == Residents.M.OUT, 35.0)
		check(l.at.distance_to(bed) < 0.3 and l.pose == 2, "and back to bed, %.1f m from it" % l.at.distance_to(bed))
		# With us in there, by themselves.
		if open_:
			burg._states.erase(int(burg.number[r]))
			burg._came(r)
			s = burg.state(r)
			me.put(r.spot([float(r.of.door), -1.0]) + Vector3.UP * 0.1)
			s.wakes[l] = 9.0
			await _until(func() -> bool: return l.pose != 2, 3.0)
			s.wakes[l] = 4.5
			await _until(func() -> bool: return l.prowl == 1 or s.seen.has(l), 5.0)
			check(l.prowl == 1 or s.seen.has(l), "somebody about: they get up")
			await _until(func() -> bool: return s.seen.has(l), 20.0)
			check(s.seen.has(l), "and run into us: %s" % [lines])
	cmd.stance = Body.Stance.STAND


## On foot along those points, through the doors on the way. Returns what went wrong.
func _walk(r: Rooms.Room, way: Array) -> String:
	var lost := ""
	for w: Array in way:
		var to := r.spot(w)
		var t := 0.0
		while Vector2(to.x - me.at().x, to.z - me.at().z).length() > 0.3 and t < 9.0:
			var d := to - me.at()
			cmd.yaw = atan2(-d.x, -d.z)
			cmd.aim_yaw = cmd.yaw
			cmd.move = Vector2(0, 0.6)
			await _wait(0.03)
			t += 0.03
			for n: int in play.doors.around(me.at(), 1.2):
				if n != r.leaf and absf(doors.list[n].goal) < 0.3 and absf(doors.list[n].at.y - me.at().y) < 1.0 and doors.list[n].at.distance_to(to) < 1.3:   # not through the wall
					doors.use(n, me.at())
		cmd.move = Vector2.ZERO
		await _until(func() -> bool: return me.mode != Body.Mode.AIR, 1.0)      # off the last step
		if absf(me.at().y - to.y) > 0.55 or t >= 9.0:
			lost = "at %s, wanted %s after %.1f s (mode %d, stance %d, vel %s, against %s)" % [Basis(Vector3.UP, -r.yaw) * (me.at() - r.at), w, t, me.mode, me.stance, me.velocity, _against(r)]
			break
	return lost


## What we stand on and bump into, and where on us: for a walk that got stuck.
func _against(r: Rooms.Room) -> String:
	var said: Array[String] = []
	for k in me.get_slide_collision_count():
		var c := me.get_slide_collision(k)
		var of := c.get_collider() as Node3D
		said.append("%s at %s, facing %s" % [of.get_path() if of != null else NodePath("?"),
				Basis(Vector3.UP, -r.yaw) * (c.get_position() - me.at()), Basis(Vector3.UP, -r.yaw) * c.get_normal()])
	for n: int in doors.around(me.at(), 1.6):
		var d: Doors.Door = doors.list[n]
		if absf(d.at.y - me.at().y) < 1.0:
			said.append("%s %d stands at %.2f, wants %.2f, flags %d, touched %.1f s ago, we on its side %.0f" % [d.kind, n, d.angle, d.goal, d.flags, d.since, Doors._away(d, me.at())])
	return ", ".join(said) if not said.is_empty() else "nothing"


## Over, under and behind an office: from the front door to a desk in there on foot, somebody at that desk, and what they think of us.
func _over_shop() -> void:
	_hour(13.0)
	cmd.stance = Body.Stance.STAND
	var only := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a in ["up", "up2", "down", "rear"])
	for name_: String in ["up", "up2", "down", "rear"] if only.is_empty() else only:
		var r: Rooms.Room = null
		var desk: Dictionary = {}
		var part: Dictionary = {}
		for q in _kind("offices") + _kind("cafe") + _kind("shop"):
			var row := Plan.make(q.of)
			for m: Dictionary in row.more:
				var there := (row.staff as Array).filter(func(b: Dictionary) -> bool: return (b.at as Array).size() > 2 and _in_part(b.at[2], b.at[1], b.at[0], m))
				if m.name == name_ and not there.is_empty() and row.more.size() == (2 if name_ == "up2" else 1):
					r = q
					part = m
					desk = there[0]
			if r != null:
				break
		check(r != null, "there is a desk %s somewhere" % name_)
		if r == null:
			continue
		note("%s: %s, %s" % [name_, r.of.name, r.id])
		var up := float(part.at[2])
		await _to(r, float(r.of.door), 1.0)
		_live(r, -1)
		doors.picked(r.leaf)
		await _to(r, float(r.of.door), -0.9)
		var way: Array = (desk.way as Array).slice(1)
		var lost := await _walk(r, way)
		check(lost == "", "from the front door to a desk %s on foot: %s" % [name_, lost])
		check(r.holds(me.at()) and inside.at(me.at()) == r and r.behind(me.at()), "still in the same place, where customers have no business")
		check(not r.behind(r.spot([float(r.of.door), 0.1, -1.0])) and r.behind(r.spot([way[-1][0], up + 0.1, way[-1][-1]])), "the front is for them")
		way.reverse()
		lost = await _walk(r, way.slice(1))
		check(lost == "", "and back again: " + lost)
		_live(r, -1)                       # whoever really works here has come back from lunch by now
		var two: Array = [folk.lives[60], folk.lives[61]]      # 5 has met us before in here, and runs
		for l: Residents.Life in two:
			l.one.job = {}
			_send(l, r.door, Days.Act.WORK)
		await _until(func() -> bool: return not (two[0].nook as Array).is_empty() and not (two[1].nook as Array).is_empty(), 5.0)
		await _wait(0.6)
		if (two[0].nook as Array).is_empty() or (two[1].nook as Array).is_empty():
			check(false, "both go to work in there: %s, %s" % [two[0].nook, two[1].nook])
			continue
		check(int(two[0].nook[1]) == -1 and int(two[1].nook[1]) >= Residents.DESKS, "the first one takes the counter, the next a desk: %s, %s" % [two[0].nook, two[1].nook])
		var l_: Vector3 = Basis(Vector3.UP, -r.yaw) * (two[1].at - r.at)
		var there_: Array = (r.row.more as Array).filter(func(m: Dictionary) -> bool: return _in_part(l_.z, l_.y, l_.x, m) and absf(l_.y - float(m.at[2])) < 0.15)      # any floor of it
		check(two[1].pose == 1 and there_.size() == 1, "in there, sitting (%s)" % l_)
		two[1].plan[0].until = Clock.game_s
		var front := func() -> bool:
			l_ = Basis(Vector3.UP, -r.yaw) * (two[1].at - r.at)
			return two[1].mode == M.WALK and absf(l_.y) < 0.4 and l_.z > float(r.row.back_at)
		for i in 15:                       # some houses are 22 m wide
			await _until(front, 5.0)
			if front.call():
				break
			note("%s: at %s, mode %d, point %d of %d, %s" % [name_, r.spot_of(two[1].at), two[1].mode, two[1].i, two[1].pts.size(), Array(two[1].pts.slice(two[1].i, two[1].i + 2)).map(func(q: Vector3) -> Vector3: return r.spot_of(q))])
		check(front.call(), "after work they come out to the front (%s)" % l_)
		_live(r, -1)


## Up the stairs on foot and down again, and somebody who lives up there: in bed, awake, at the front door.
func _upstairs() -> void:
	_hour(3.0)
	cmd.stance = Body.Stance.STAND
	var tall := _kind("apartments").filter(func(q: Rooms.Room) -> bool: return Plan.climb(q.of) > 0.0)
	check(not tall.is_empty(), "%d of %d homes go up" % [tall.size(), _kind("apartments").size()])
	if tall.is_empty():
		return
	var r: Rooms.Room = tall.filter(func(q: Rooms.Room) -> bool: return not Burglary._has_alarm(q, burg.wealth(q)) and not Burglary._has_dog(q))[0]
	await _to(r, float(r.of.door), 0.75)
	_live(r, -1)
	doors.picked(r.leaf)
	var beds: Array = r.row.beds.filter(func(b: Dictionary) -> bool: return b.has("floor"))
	me.put(r.spot([float(r.of.door), 0.1, -1.0]))
	await _wait(0.5)
	for back: bool in [false, true]:
		var way: Array = (beds[0].way as Array).duplicate()
		if back:
			way.reverse()
		var lost := await _walk(r, way)
		check(lost == "", "%s the stairs on foot: %s" % ["down" if back else "up", lost])
		check(r.holds(me.at()) and inside.at(me.at()) == r, "still in the same home")
	me.put(r.at + Basis(Vector3.UP, r.yaw) * Vector3(float(r.of.door), 0.3, 5.0))
	await _wait(0.3)
	var l: Residents.Life = folk.lives[5]
	l.one.unit = 1
	_send(l, r.door, Days.Act.HOME)
	await _wait(0.6)
	var up := float(r.row.climb)
	check(not l.nook.is_empty() and l.at.y > r.at.y + up, "who lives upstairs is in bed upstairs: %s" % [l.nook])
	burg.state(r).wakes[l] = 0.0
	l.pose = 1
	check(folk.prowl(l), "they get up")
	await _until(func() -> bool: return l.prowl == 2, 45.0)
	check(l.prowl == 2 and absf(l.at.y - r.at.y) < 0.2, "and come down to the front door (%d, %d, %s)" % [l.prowl, l.mode, l.at - r.at])
	l.one.unit = 0
	_live(r, -1)


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	_hour(3.0)
	play.police.amnesty()
	var k := 2                   # the first two had their alarm go off already
	while Plan.climb(_house(true, k).of) == 0.0:
		k += 1
	var r := _house(true, k)
	await _to(r, float(r.of.door), 1.5)
	_live(r, -1)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/interiors_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	doors.picked(r.leaf)
	b.put(r.spot([float(r.of.door), 0.1, -1.0]))
	await _until(func() -> bool: return burg.state(r) != null and burg.state(r).alarm == A.RINGS, 55.0)
	await _wait(1.0)
	var bed: Dictionary = r.row.beds.filter(func(q: Dictionary) -> bool: return q.has("floor"))[0]
	b.put(r.spot(bed.way[-1]) + Vector3.UP * 0.1)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.look) == int(r.row.look), "the guest stands in the same room")
	check(bool(x.counts) and bool(x.rings), "and hears the same alarm")
	check(bool(x.took) and burg.state(r).taken != 0, "what it takes is gone for everyone")
	check(absf(float(x.up) - float(r.row.climb)) < 0.1 and absf(b.at().y - r.at.y - float(r.row.climb)) < 0.1, "and it has a floor under it upstairs too, %.2f m up" % float(x.up))


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	burg.noted.connect(func(t: String) -> void: notes.append(t))
	var x := {"look": 0, "counts": false, "rings": false, "took": false, "up": 0.0}
	await _until(func() -> bool: return inside.at(me.at()) != null, 30.0)
	await _wait(1.0)
	var r := inside.at(me.at())
	if r != null:
		x.look = r.row.look
		await _until(func() -> bool: return burg.state(r) != null and burg.state(r).alarm == A.COUNTS, 5.0)
		x.counts = burg.state(r) != null and burg.state(r).alarm == A.COUNTS
		x.alarm = [int(burg.state(r).alarm), burg.state(r).t] if burg.state(r) != null else []
		var low: Array = r.row.loot.filter(func(q: Array) -> bool: return float(q[1]) < 2.0)
		var l: Array = low[0]
		for q: Array in low:           # the closest one, on foot
			if r.spot([q[0], 0.0, q[2]]).distance_to(me.at()) < r.spot([l[0], 0.0, l[2]]).distance_to(me.at()):
				l = q
		var at := r.spot([l[0], 0.0, l[2]])
		cmd.move = Vector2(0, 1)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6000 and Vector2(me.at().x - at.x, me.at().z - at.z).length() > 1.0:
			var to := at - me.at()
			cmd.yaw = atan2(-to.x, -to.z)
			cmd.aim_yaw = cmd.yaw
			await get_tree().physics_frame
		cmd.move = Vector2.ZERO
		await _wait(0.4)
		await _use()
		await _until(func() -> bool: return not notes.is_empty(), 7.0)
		x.took = not notes.is_empty()
		x.notes = notes
		await _until(func() -> bool: return burg.state(r).alarm == A.RINGS, 30.0)
		x.rings = burg.state(r).alarm == A.RINGS
		await _until(func() -> bool: return me.at().y > r.at.y + 2.0, 10.0)
		await _wait(2.0)
		x.up = me.at().y - r.at.y
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(15.0).timeout
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
