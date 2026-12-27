extends RefCounted
## What our own maps show, gathered from what this machine knows. Police are on it only while we see them (or hear their
## siren close by) and for a moment after; nothing here asks the host where anybody is. docs/systems/hud.md

const Boats := preload("res://src/world/boats.gd")
const Theft := preload("res://src/vehicles/security/theft.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Officer := preload("res://src/police/officer.gd")
const Police := preload("res://src/police/police.gd")
const Combat := preload("res://src/combat/combat.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Crew := preload("res://src/crew/crew.gd")
const Town := preload("res://src/traffic/town.gd")
const Streets := preload("res://src/roads/streets.gd")
const Guide := preload("res://src/roads/guide.gd")
const JobHud := preload("res://src/ui/job_hud.gd")
const Chart := preload("res://src/ui/chart.gd")
const Look := preload("res://src/ui/look.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 170.0                 # m police are made out from
const HEARD := 130.0               # m to a siren
const KEEP := 1.8                  # s they stay on the map out of sight
const RAYS := 2                    # looks a frame
const ROUND := 0.3                 # s from one round of looking to the next, at least
const OFF := 28.0                  # m from the way before a new one is looked for

var players: Players
var cars: Cars
var combat: Combat
var town: Town = null
var police: Police = null
var runs: Runs = null
var crew: Crew = null
var story: Dictionary = {}         # src/story/intro.gd `me`
var theft: Theft = null
var cab: Array = []                # the one we ordered: src/phone/apps/curbline
var encounters: Node = null        # src/encounters/encounters.gd
var firms: Node = null             # src/economy/firms.gd: shops of our own
var marks: Array = []
var way := PackedVector3Array()
var left := 0.0                    # m along the way
var turns: Array = []              # src/roads/streets.gd turns()
var guide := Guide.new()           # says the turns
var limit := 0.0                   # m/s allowed on the road under us
var cameras: Cameras = null
var life: Node = null              # src/vehicles/life/life.gd: where to get gas, when it runs low
var races: Node = null             # src/races/races.gd
var _raced := ""                   # course and lap the way we have is of
var _style := "fast"
var _styles: Dictionary = {}
var street := ""
var _seen: Dictionary = {}         # id -> s when last seen
var _asks: Array = []              # ids still to look at in this round
var _time := 0.0
var _round := -9.0
var _goal := Vector3.INF           # of the way we have
var _wait := 0.0
var _slow := 0.0


## eye: the camera, world. Returns true when the way changed.
func update(delta: float, me: Body, eye: Vector3) -> bool:
	var t0 := Cost.begin()
	_time += delta
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		street = Streets.street(town.graph, me.at()) if town != null else ""
		limit = Guide.limit(town.graph, me.at()) if town != null and me.mode == Body.Mode.RIDE else 0.0
	_look(eye)
	marks.clear()
	if police != null and int(police.me.heat) > 0 and float(police.me.r) > 0.0:
		marks.append({"kind": "search", "at": Vector2(police.me.x, police.me.z), "r": police.me.r, "color": Look.BLUE})
	var tick := players.view_tick()
	for id: int in _seen:
		if _time - float(_seen[id]) > KEEP:
			continue
		if cars.rows.has(id):
			var r: Cars.Row = cars.rows[id]
			marks.append({"kind": "cop_car", "at": Vector2(r.at.x, r.at.z), "yaw": r.q.get_euler().y, "color": Look.LOW if (r.windows & Cars.BEACON) != 0 and fmod(_time, 0.5) < 0.25 else Look.BLUE})
		elif Game.people.has(id):
			var p := Game.people.position(id, tick)
			marks.append({"kind": "cop", "at": Vector2(p[0], p[2]), "color": Look.BLUE})
	var mine := Net.my_peer()
	if theft != null and theft.my_car != 0:
		var r: Cars.Row = cars.rows.get(theft.my_car)
		if r != null:
			theft.my_at = r.at
		if theft.my_at != Vector3.INF and me.ride != theft.my_car:
			marks.append({"kind": "car", "at": Vector2(theft.my_at.x, theft.my_at.z), "color": Look.INK})
	if life != null:
		for s: Dictionary in life.marks(me):
			marks.append({"kind": "gas", "at": Vector2((float(s.x0) + float(s.x1)) * 0.5, (float(s.z0) + float(s.z1)) * 0.5), "color": Look.LOW})
	if firms != null:
		for i: int in firms.mine:
			var shop: Vector3 = firms.vault.all[i].room.at
			marks.append({"kind": "shop", "at": Vector2(shop.x, shop.z), "color": Look.LOW if int(firms.mine[i].ask) >= 0 else Look.GO})
	if not cab.is_empty() and me.ride != int(cab[0]):
		var c: Cars.Row = cars.rows.get(int(cab[0]))
		var c_at: Vector3 = c.at if c != null else cab[3]
		marks.append({"kind": "cab", "at": Vector2(c_at.x, c_at.z), "color": Color(0.95, 0.73, 0.05)})
	for z: float in Boats.row.stops if not Boats.taxis().is_empty() else []:
		marks.append({"kind": "dock", "at": Vector2(-262.0, z), "color": Look.BLUE})
	for f in Boats.lines:
		for l in f.ends:
			marks.append({"kind": "dock", "at": Vector2(l.hinge.x, l.hinge.z), "color": Look.BLUE})
	for b in Boats.fleet:
		marks.append({"kind": "boat", "at": Vector2(b.xf.origin.x, b.xf.origin.z), "yaw": b.xf.basis.get_euler().y, "color": Look.INK})
	if runs != null:
		for sid: String in runs.trust:     # who has cases for us
			marks.append({"kind": "trade", "at": Vector2(float(runs.suppliers[sid].x), float(runs.suppliers[sid].z)), "color": Look.LOW if bool(runs.cheap(sid)) else Look.INK})
	if runs != null and not runs.job.is_empty():
		var g := JobHud.goal(runs.job)
		marks.append({"kind": "goal", "at": Vector2(g.x, g.z), "color": Look.GO})
	elif story_at() != Vector3.INF:
		var g := story_at()
		marks.append({"kind": "goal", "at": Vector2(g.x, g.z), "color": Look.GO})
	if races != null:
		var c: RefCounted = races.course()
		if c != null:
			for id: int in races.run.cars:
				if cars.rows.has(id):
					marks.append({"kind": "cop", "at": Vector2(cars.rows[id].at.x, cars.rows[id].at.z), "color": Look.LOW})
			var g: Vector3 = c.gate(int(races.run.gate)).at
			marks.append({"kind": "goal", "at": Vector2(g.x, g.z), "color": Look.GO})
		else:
			for id: String in races.meets:
				var line: Vector3 = races.meets[id].course.start()
				marks.append({"kind": "race", "at": Vector2(line.x, line.z), "color": Look.INK if int(races.word.get(id, [0])[0]) != 1 else Look.GO})
	if encounters != null:
		for p: Vector3 in encounters.marks(me.at(), tick):
			marks.append({"kind": "cop", "at": Vector2(p.x, p.z), "color": Look.LOW})
	if crew != null:
		for peer: int in crew.marks:
			var m: Vector3 = crew.marks[peer]
			marks.append({"kind": "pin", "at": Vector2(m.x, m.z), "color": Look.INK if peer == mine else Chart.color_of(peer)})
		for peer: int in crew.far:
			if peer == mine:
				continue
			var a: Array = crew.far[peer]
			var where := Vector2(a[0], a[1])
			var id := Players.id_of(peer)
			if Game.people.has(id):        # near: smoother
				var p := Game.people.position(id, tick)
				where = Vector2(p[0], p[2])
			marks.append({"kind": "mate", "at": where, "yaw": a[2], "color": Look.LOW if police != null and police.mates.has(peer) and fmod(_time, 0.8) < 0.4 else Chart.color_of(peer)})
	var at := me.at()
	var yaw := me.yaw
	if me.mode == Body.Mode.RIDE and cars.rows.has(me.ride):
		yaw = (cars.rows[me.ride] as Cars.Row).q.get_euler().y
	marks.append({"kind": "me", "at": Vector2(at.x, at.z), "yaw": yaw, "color": Look.INK})
	var new := _find_way(delta, me)
	Cost.end(&"lookout", t0)
	return new


## Our own mark first, else the job.
func goal() -> Vector3:
	if crew != null and crew.own() != Vector3.INF:
		return crew.own()
	if runs != null and not runs.job.is_empty():
		return JobHud.goal(runs.job)
	return story_at()


func story_at() -> Vector3:
	var a: Array = story.get("at", [])
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a.size() == 3 and String(story.goal) != "" else Vector3.INF


## In a race the way is the course, as far as the lap goes.
func _find_race(at: Vector3) -> bool:
	var c: RefCounted = races.course()
	var gate := int(races.run.gate)
	var now := "%s %d" % [races.run.id, gate / c.gates.size()]
	var p := Streets.progress(way, at) if way.size() > 1 else Vector2(INF, 0)
	left = p.y
	if now == _raced and p.x < OFF * 2.0:
		return false
	_raced = now
	_goal = Vector3.INF
	way = c.ahead(gate, at)
	turns = []
	guide.start(town.graph, PackedVector3Array(), Vector3.ZERO, false)      # nobody listens to it now
	left = Streets.progress(way, at).y if way.size() > 1 else 0.0
	return true


func _find_way(delta: float, me: Body) -> bool:
	_wait -= delta
	if races != null and races.racing():
		return _find_race(me.at())
	if _raced != "":                   # over: back to where we were going
		_raced = ""
		_wait = 0.0
		way = PackedVector3Array([me.at()])
	var to := goal()
	var at := me.at()
	if to == Vector3.INF or town == null:
		left = 0.0
		if way.is_empty():
			return false
		way = PackedVector3Array()
		turns = []
		_goal = Vector3.INF
		guide.start(town.graph if town != null else null, way, Vector3.ZERO, false)
		return true
	if crew != null and to == crew.own() and Vector2(at.x - to.x, at.z - to.z).length() < 12.0:
		crew.put(Vector3.INF)          # there
	if _wait > 0.0:
		return false
	_wait = 0.4
	var p := Streets.progress(way, at) if way.size() > 1 else Vector2(INF, 0)
	left = p.y
	if to.distance_to(_goal) < 5.0 and p.x < OFF and _style == String(Settings.value("map/route")):
		return false
	_wait = 1.0
	var again := to.distance_to(_goal) < 5.0
	_goal = to
	var r: Cars.Row = cars.rows.get(me.ride) if me.mode == Body.Mode.RIDE else null
	var style := String(Settings.value("map/route"))
	way = Streets.way(town.graph, at, to, -Basis(r.q).z if r != null else Vector3.ZERO, &"car" if style == "fast" else StringName("map_" + style), _profile(style))
	turns = Streets.turns(town.graph, way)
	var going := (r.vel if r.vel.length() > 1.5 else -Basis(r.q).z) * Vector3(1, 0, 1) if r != null else Vector3.ZERO
	guide.aim(to)
	guide.start(town.graph, way, going, again)
	_style = style
	left = Streets.progress(way, at).y if way.size() > 1 else at.distance_to(to)
	return true


## How the map app was told to pick: data/phone/waypoint.json. Streets with a plate reader count for longer where it says so.
func _profile(style: String) -> Dictionary:
	if style == "fast":
		return {}
	if _styles.is_empty():
		_styles = (JSON.parse_string(FileAccess.get_file_as_string("res://data/phone/waypoint.json")) as Dictionary).styles
	var s: Dictionary = _styles.get(style, {})
	if s.is_empty() or float(s.readers) <= 1.0 or cameras == null:
		return s
	if not s.has("edges"):
		s.edges = {}
		for c: Cameras.Cam in cameras.list:
			if c.kind == Cameras.K.READER:
				var n := Streets.nearest(town.graph, c.at)
				if not n.is_empty():
					s.edges[int(n.edge)] = float(s.readers)
	return s


## The next one on the way: [m to it, "LEFT", street], [] = straight on until the end.
func next_turn() -> Array:
	for t: Array in turns:
		if float(t[0]) < left - 4.0:
			return [left - float(t[0]), t[1], t[2]]
	return []


## A few at a time: is there anything between us and them?
func _look(eye: Vector3) -> void:
	if police == null:
		return
	if _asks.is_empty():
		if _time - _round < ROUND:
			return
		_round = _time
		for id: int in Game.people.ids():
			if Officer.is_one(id):
				_asks.append(id)
		for id: int in cars.about:
			if Cars.Models.row((cars.rows[id] as Cars.Row).model).shape.get("police", false):
				_asks.append(id)
		for id: int in _seen.keys():
			if _time - float(_seen[id]) > KEEP * 2.0:
				_seen.erase(id)
	var rays := 0
	while rays < RAYS and not _asks.is_empty():
		var id: int = _asks.pop_back()
		var at := Vector3.INF
		if cars.rows.has(id):
			var r: Cars.Row = cars.rows[id]
			at = r.at + Vector3.UP * 1.6     # over its own roof
			if r.windows & Cars.BEACON == Cars.BEACON and at.distance_to(eye) < HEARD:
				_seen[id] = _time
				continue
		elif Game.people.has(id):
			var p := Game.people.position(id, players.view_tick())
			at = Vector3(p[0], p[1] + 1.5, p[2])
		if at == Vector3.INF or at.distance_to(eye) > FAR:
			continue
		rays += 1
		if combat._wall(eye, at).is_empty():
			_seen[id] = _time
