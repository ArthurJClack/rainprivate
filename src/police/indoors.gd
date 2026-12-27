extends RefCounted
## Officers inside buildings. Whoever was seen going in is followed, through the front door or the back one, up the stairs, down into the
## basement and through the steel doors to the neighbors and the storm drains; a locked door is kicked in. Where a call came from a
## place, they go in and look through it: one takes the front, the other watches the back door. A suspect who gets out of their sight can still
## leave. The host only. Which way a floor goes: src/interiors/footing.gd. docs/systems/police.md

const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Book := preload("res://src/police/book.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Footing := preload("res://src/interiors/footing.gd")
const Doors := preload("res://src/doors/doors.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Bystanders := preload("res://src/police/bystanders.gd")
const DT := 1.0 / 60.0
const LEAVE_OUT := ["safehouse", "jail", "hospital"]      # one's own, and those with rules of their own
const AFTER := 20                  # ticks until the way through a room is known
const NEAR_DOOR := 2.6             # m from a door at which somebody running for it is taken to go in
const KNOCK := 1.6                 # s between a word at a locked door and the first kick
const KICKS := 0.95                # s from one kick to the next
const AGAIN := 0.5                 # s until they think again about how to get there
const WAITS := 3.2                 # m from the back door, where the second one stands

var police: Node
var inside: Interiors
var people: Bystanders            # who lives or works in there
var by_id: Dictionary = {}         # id -> Room, all they go into
var _doors: Array[Rooms.Room] = [] # those made by hand
var _maps: Dictionary = {}         # Room -> Footing
var _jobs: Dictionary = {}         # Room -> [task, box, tick it is due]


func setup(p_police: Node, p_inside: Interiors) -> void:
	police = p_police
	inside = p_inside
	for list: Array in [inside.all, inside.handmade]:
		for r: Rooms.Room in list:
			if not LEAVE_OUT.has(r.kind if r.of.is_empty() else String(r.of.use)):
				by_id[r.id] = r
				if r.of.is_empty():
					_doors.append(r)
	inside.went.connect(_went)
	people = Bystanders.new(self)
	police.tree_exiting.connect(func() -> void:
		for r: Rooms.Room in _jobs:
			WorkerThreadPool.wait_for_task_completion(int(_jobs[r][0]))
		_jobs.clear())


## Nobody is near enough for the room to be there any more: whoever of them is in it stands outside again.
func _went(r: Rooms.Room) -> void:
	_maps.erase(r)
	if not by_id.has(r.id):
		return
	for u: Object in police.units:
		for o: Object in u.crew:
			if o.body != null and (o.room == r or r.holds((o.body as Body).at())):
				(o.body as Body).put(_front(r).out)
				_forget(o)


func _forget(o: Object) -> void:
	o.room = null
	o.goal_room = null
	o.steps = PackedVector3Array()
	o.steps_to = Vector3.INF


func room_at(p: Vector3) -> Rooms.Room:
	var r := inside.at(p)
	if r != null:
		return r if by_id.has(r.id) else null
	for h in _doors:
		if absf(h.at.x - p.x) < 60.0 and absf(h.at.z - p.z) < 60.0 and h.holds(p):
			return h
	return null


# ------------------------------------------------------------------------------------------------------------- the floors
## How one walks in there. null: not known yet, but on its way.
func _map(r: Rooms.Room) -> Footing:
	if _maps.has(r):
		return _maps[r]
	if not r.ready or not r.of.is_empty() and not inside.live.has(r):
		return null
	if not _jobs.has(r):
		var box := {}
		var solids: Array = r.row.get("solids", [])
		if solids.is_empty():
			solids = (r.row.get("boxes", []) as Array).map(func(b: Array) -> Array: return [b[1], b[2]])
		var from: Vector3 = r.spot_of(_front(r).in)
		_jobs[r] = [WorkerThreadPool.add_task(func() -> void: box.map = Footing.make(solids, from), false, "footing"), box, Clock.tick_count + AFTER]
	elif Clock.tick_count >= int(_jobs[r][2]):         # counted in ticks, or replays split
		WorkerThreadPool.wait_for_task_completion(int(_jobs[r][0]))
		_maps[r] = _jobs[r][1].map
		_jobs.erase(r)
		return _maps[r]
	return null


# -------------------------------------------------------------------------------------------------------------- ways in
func _front(r: Rooms.Room) -> Dictionary:
	var x := float(r.of.door) if not r.of.is_empty() else float(r.row.front.door[0])
	return {"in": r.spot([x, 0.0, -0.75]), "out": r.spot([x, 0.0, 1.1]), "kind": "front"}


func _rear(r: Rooms.Room) -> Dictionary:
	if r.back.is_empty():
		return {}
	var x := float(r.back[0])
	return {"in": r.spot([x, float(r.back[3]), float(r.back[2]) + 0.8]), "out": r.spot([x, float(r.back[3]), float(r.back[2]) - 1.1]), "kind": "rear"}


## Into the storm drain, and which one. {} = it has no such door.
func _hatch(r: Rooms.Room) -> Dictionary:
	if not r.of.has("drain") or not r.row.has("drain") or police.sewers == null:
		return {}
	var x := float(r.row.drain.x)
	var y := -float(r.of.drain.low)
	var g := {"in": r.spot([x, y, float(r.of.drain.far) - 0.8]), "out": r.spot([x, y, float(r.of.drain.far) + 0.7]), "kind": "drain"}
	g.drain = (police.sewers as Sewers).at(g.out)
	return g


## Through the tunnel into that room next door.
func _tunnel(r: Rooms.Room, to: Rooms.Room) -> Dictionary:
	for l: Dictionary in r.of.get("links", []):
		if String(l.to) == to.id:
			var x := float(r.row.size[0]) * 0.5 + float(l.half)
			var side := signf(float(l.x))
			return {"in": r.spot([side * (x - 0.75), -Plan.DOWN, float(l.z)]), "out": r.spot([side * (x + 0.75), -Plan.DOWN, float(l.z)]), "kind": "tunnel"}
	return {}


## The number of its leaf, -1 = none.
func _leaf(g: Dictionary) -> int:
	return inside.doors.near(((g.in as Vector3) + (g.out as Vector3)) * 0.5, Vector3.ZERO, 1.3)


func _shut(g: Dictionary, from: Vector3) -> bool:
	var i := _leaf(g)
	return i >= 0 and inside.doors.locked(i) and not inside.doors.from_inside(i, from)


## The front door or the back one: which is less trouble from there.
func _street_door(r: Rooms.Room, near: Vector3, coming: bool) -> Dictionary:
	var best := {}
	var least := INF
	for g: Dictionary in [_front(r), _rear(r)]:
		if g.is_empty():
			continue
		var d := (g.out as Vector3).distance_to(near) * (1.0 if g.kind == "front" else 1.35) + (30.0 if coming and _shut(g, g.out) else 0.0)
		if d < least:
			least = d
			best = g
	return best


# ------------------------------------------------------------------------------------------------------ what they know
## A suspect is in sight: in a building, or on the way into one?
func noticed(c: Book.Case, b: Body) -> void:
	var was := c.den
	c.den = ""
	if b.mode != Body.Mode.RIDE and b.mode != Body.Mode.LADDER:
		var p := b.at()
		var r := room_at(p)
		if r == null and Vector2(b.velocity.x, b.velocity.z).length() > 1.0:
			var on := (b.velocity * Vector3(1, 0, 1)).normalized()
			for n: Rooms.Room in inside.near(p, NEAR_DOOR + 1.5) + _doors:
				for g: Dictionary in [_front(n), _rear(n)]:
					if not g.is_empty() and by_id.has(n.id) and p.distance_to(g.out) < NEAR_DOOR and on.dot(((g.in as Vector3) - p).normalized()) > 0.75:
						r = n
		if r != null:
			c.den = r.id
	if c.den != "":
		c.den_sure = true
	c.hint = Vector3.INF
	if c.den != was or c.den != "":
		c.looked.clear()


## A call from a place: it happened in there.
func called(c: Book.Case) -> void:
	if c.den_asked:
		return
	c.den_asked = true
	if c.den != "" or c.seen >= 0.0:
		return
	var r := room_at(c.at)
	if r == null:
		for n: Rooms.Room in inside.near(c.at, 1.5) + _doors:
			if by_id.has(n.id) and n.at.distance_to(c.at) < 0.5:
				r = n
	if r != null:
		c.den = r.id
		c.den_sure = c.what in ["break_in", "burglary", "robbery"]


# ------------------------------------------------------------------------------------------------------ getting there
## Is there a building where they stand or where they want to go? Then this moves them, and says so.
func lead(o: Object, c: Cmd, at: Vector3, to: Vector3, fast: bool) -> bool:
	if police.skylights != null and police.skylights.lead(o, c, at, to, fast):
		return true
	var b: Body = o.body
	if (int(police._step) + int(o.seat) * 5) % 10 == 0 or to.distance_squared_to(o.room_for) > 1.0:
		o.room_for = to
		o.room = room_at(at)
		o.goal_room = room_at(to)
	var a: Rooms.Room = o.room
	var z: Rooms.Room = o.goal_room
	b.gates = null                     # out in the street they leave doors alone
	if a == null and z == null or b.mode != Body.Mode.GROUND and b.mode != Body.Mode.AIR:
		return false
	if a == z:
		var sill := a.spot_of(at)      # off the threshold first, or they rub along the frame of the door
		var enter: Dictionary = _front(a)
		if sill.z > -1.0 and absf(sill.x - a.spot_of(enter.in).x) < 0.9 and to.distance_to(at) > 1.0:
			b.gates = inside.doors
			if not _at_door(o, c, at, ((enter.in as Vector3) - (enter.out as Vector3)).normalized()):
				var past := (enter.in as Vector3) + ((enter.in as Vector3) - (enter.out as Vector3)).normalized() * 0.8
				_straight(o, c, at, past, false)
				_unstick(o, c, at, past, false)
			return true
		_walk(o, c, a, at, to, fast)
		return true
	var s: Sewers = police.sewers
	var g := {}
	if a != null:
		var h := _hatch(a)
		if not h.is_empty() and s.at(to) == int(h.drain) and int(h.drain) >= 0:
			g = h
		elif z != null:
			g = _tunnel(a, z)
		if g.is_empty():
			g = _street_door(a, to, false)
	else:
		var under := s.at(at) if s != null else -1
		if under >= 0:
			g = _hatch(z)
			if g.is_empty() or int(g.drain) != under:
				return false               # up a manhole first
		else:
			g = _street_door(z, at, true)
	var from: Vector3 = g.in if a != null else g.out
	var on: Vector3 = g.out if a != null else g.in
	var line := (on - from) * Vector3(1, 0, 1)
	var past := ((at - from) * Vector3(1, 0, 1)).dot(line.normalized())
	var off := ((at - from) * Vector3(1, 0, 1) - line.normalized() * past).length()
	if off < 0.55 and past > -0.45 and past < line.length() + 0.6 and absf(at.y - from.y) < 1.3:
		b.gates = inside.doors
		if not _at_door(o, c, at, line.normalized()):
			_straight(o, c, at, on + line.normalized() * 0.4, false)
			_unstick(o, c, at, on, fast)
	elif a != null:
		_walk(o, c, a, at, from, fast)
	elif s != null and s.at(at) >= 0:
		o._steer(c, at, from, fast)
	else:
		_up_to(o, c, z, g, at, fast)
	return true


## Over the street to a door: from the sidewalk right in front of it, or one ends up at somebody's fence. A gate is pushed open.
func _up_to(o: Object, c: Cmd, r: Rooms.Room, g: Dictionary, at: Vector3, fast: bool) -> void:
	var to: Vector3 = g.out
	var walks: RefCounted = police.residents.walks
	if g.kind == "front" and r.door >= 0:
		var curb: Vector3 = walks.at[walks.door_at[r.door]]
		var on := Geometry3D.get_closest_point_to_segment(at, curb, to)
		if Vector2(on.x - at.x, on.z - at.z).length() > 1.0 and Vector2(at.x - to.x, at.z - to.z).length() > 2.0:
			to = curb
	var d := Vector2(at.x - to.x, at.z - to.z).length()
	if d > 14.0:
		o._go_along(c, at, to, fast)
		return
	(o.body as Body).gates = inside.doors
	var i := inside.doors.near(at, (to - at).normalized(), 1.0)
	if i >= 0 and not inside.doors.fronts.has(i) and not inside.doors.inner.has(i) and _at_door(o, c, at, (to - at).normalized()):
		return
	if d < 2.5:
		_straight(o, c, at, to, false)
		_unstick(o, c, at, to, false)
	else:
		o._steer(c, at, to, fast)


## Round the furniture, from room to room and up and down the stairs.
func _walk(o: Object, c: Cmd, r: Rooms.Room, at: Vector3, to: Vector3, fast: bool) -> void:
	var b: Body = o.body
	b.gates = inside.doors
	var map := _map(r)
	if map == null:                    # a moment
		return
	if map.size == 0:
		o._steer(c, at, to, fast)
		return
	o.steps_t -= DT
	if o.steps_t <= 0.0 or to.distance_squared_to(o.steps_to) > 0.5:
		o.steps_t = AGAIN
		o.steps_to = to
		o.steps = map.way(r.spot_of(at), r.spot_of(to))
		o.step_i = 0
	var me := r.spot_of(at)
	var n: int = o.steps.size()
	if n == 0:
		o._steer(c, at, to, fast)
		return
	for i in range(o.step_i, mini(o.step_i + 6, n)):   # as far along it as they are
		var d: Vector3 = o.steps[i] - me
		if Vector2(d.x, d.z).length() < 0.38 and absf(d.y) < 0.7:
			o.step_i = i
	var next: Vector3 = o.steps[mini(o.step_i + 2, n - 1)]
	var goal := r.spot([next.x, next.y, next.z])
	var way := (goal - at) * Vector3(1, 0, 1)
	if o.step_i >= n - 2 and way.length() < 0.35:
		return
	if _at_door(o, c, at, way.normalized()):
		return
	# Only at a run where it goes on straight for a while.
	var far: Vector3 = o.steps[mini(o.step_i + 14, n - 1)] - me
	var run: bool = fast and n - o.step_i > 14 and Vector2(far.x, far.z).normalized().dot(Vector2((next - me).x, (next - me).z).normalized()) > 0.95 and absf(far.y) < 0.3
	_straight(o, c, at, goal, run)
	if not fast and c.buttons & Cmd.B.SPRINT == 0:
		c.move *= 0.62 if o.unit.case == null or o.unit.case.level < 2 else 0.85
	_unstick(o, c, at, goal, fast)


func _straight(o: Object, c: Cmd, at: Vector3, to: Vector3, run: bool) -> void:
	var way := (to - at) * Vector3(1, 0, 1)
	if way.length() < 0.05:
		return
	c.yaw = lerp_angle((o.body as Body).look_yaw, atan2(-way.x, -way.z), 0.3)
	c.aim_yaw = c.yaw
	var dir := way.normalized()
	c.move = Vector2(dir.dot(Vector3(cos(c.yaw), 0.0, -sin(c.yaw))), dir.dot(Vector3(-sin(c.yaw), 0.0, -cos(c.yaw)))) * 0.95
	if run:
		c.buttons |= Cmd.B.SPRINT


## Somebody or something stands in the way: round it the way they do in the street.
func _unstick(o: Object, c: Cmd, at: Vector3, to: Vector3, fast: bool) -> void:
	o.stuck = o.stuck + DT if (o.body as Body).velocity.length() < 0.5 else maxf(o.stuck - DT * 2.0, 0.0)
	if o.stuck > 0.7:
		o.around = 0.8
		o.stuck = 0.0
		if _shut_away(at, to):
			o.around = 0.0
	if o.around > 0.0:
		o.around -= DT
		c.move = Vector2.ZERO
		o._steer(c, at, to, fast)


## Behind a door that stands open, with furniture on the other side: out of the way with it. True: it swings shut.
func _shut_away(at: Vector3, to: Vector3) -> bool:
	var i := inside.doors.near(at, Vector3.ZERO, 0.62)
	if i < 0 or absf(inside.doors.list[i].goal) < 0.3 or inside.doors.locked(i):
		return false
	var hinge := inside.doors.list[i].at
	var tip := hinge + (inside.doors.handle(i) - hinge) * Vector3(1.15, 0, 1.15)
	var on := at + ((to - at) * Vector3(1, 0, 1)).normalized() * 1.2
	if Geometry2D.segment_intersects_segment(Vector2(at.x, at.z), Vector2(on.x, on.z), Vector2(hinge.x, hinge.z), Vector2(tip.x, tip.z)) == null:
		return false
	inside.doors.use(i, at)
	return true


## A locked door ahead: a word, then the boot. True: that is what they are busy with.
func _at_door(o: Object, c: Cmd, at: Vector3, dir: Vector3) -> bool:
	var i := inside.doors.near(at, dir, 1.0)
	if i < 0 or not inside.doors.locked(i) or inside.doors.from_inside(i, at):
		o.knock = maxf(o.knock - DT, 0.0)
		return false
	var b: Body = o.body
	var to := (inside.doors.handle(i) - at) * Vector3(1, 0, 1)
	c.yaw = atan2(-to.x, -to.z)
	c.aim_yaw = c.yaw
	c.move = Vector2.ZERO
	b.yaw = lerp_angle(b.yaw, c.yaw, 0.2)      # who stands still doesn't turn on their own, and a kick goes where one faces
	if o.knock == 0.0 and not inside.doors.inner.has(i):
		police._say([null, o], "open_up")
		people.knock(i)
	if people.coming(i):               # steps in there
		o.knock = minf(o.knock + DT, KNOCK * 0.5)
		return true
	o.knock += DT
	o.kick -= DT
	var u: Object = o.unit
	var may: bool = u.case == null or u.case.den_sure or inside.doors.inner.has(i)
	if o.knock > (KNOCK if not inside.doors.inner.has(i) else 0.3) and may and o.kick <= 0.0 and b.strike <= 0.0:
		o.kick = KICKS
		b.strike = Body.KICK_FOR
	elif not may and o.knock > 6.0:    # nobody answers, and nothing says that anything is wrong
		_done(u.case)
		o.knock = 0.0
		o.goal = Vector3.INF
		o.wait = 0.5
	return true


# --------------------------------------------------------------------------------------------------- looking through it
## Where to look next, INF = not in a building. first: the one who goes in; the other keeps an eye on the back door.
func search(o: Object, c: Book.Case, at: Vector3, first: bool) -> Vector3:
	called(c)
	var r: Rooms.Room = by_id.get(c.den)
	if r == null:
		_through_a_hatch(c, at)
		r = by_id.get(c.den)
		if r == null:
			return Vector3.INF
	if not r.ready or not r.of.is_empty() and not inside.live.has(r):
		c.den = ""
		return Vector3.INF
	var rear := _rear(r)
	if not first and not rear.is_empty() and room_at(at) != r:
		o.face = rear.in
		return rear.out + ((rear.out as Vector3) - (rear.in as Vector3)).normalized() * WAITS * 0.5
	var map := _map(r)
	if map == null or map.size == 0:
		return _front(r).in
	var loud := _hears(c, r, at)
	if loud != Vector3.INF:
		return loud
	if c.hint != Vector3.INF:          # somebody pointed there
		var told := c.hint
		c.hint = Vector3.INF
		return told
	if first:
		var who := people.ask(o, c, r, at, map)
		if who != Vector3.INF:
			return who
	if police.hideouts != null and room_at(at) == r:       # a wardrobe on the way
		var peek: Vector3 = police.hideouts.next(o, c, at, police.dice)
		if peek != Vector3.INF:
			return peek
	if police.skylights != null and room_at(at) == r:
		var up: Vector3 = police.skylights.next(o, c, r, at)
		if up != Vector3.INF:
			return up
	# Where they were last seen, then the closest place nobody has looked from. Another floor is far.
	var here := r.spot_of(at) if room_at(at) == r else r.spot_of(_front(r).in)
	if c.den_sure and c.seen >= 0.0 and not c.looked.has(-1) and r.holds(c.last):
		c.looked[-1] = true
		return c.last
	var left: Array = range(map.spots.size()).filter(func(i: int) -> bool: return not c.looked.has(i))
	left.sort_custom(func(i: int, k: int) -> bool: return _apart(map.spots[i], here) < _apart(map.spots[k], here))
	var best := -1
	var least := INF
	for i: int in left.slice(0, 4):    # behind a wall can be a long way
		var w := map.way(here, map.spots[i])
		var long := 0.0
		for k in range(1, w.size()):
			long += w[k].distance_to(w[k - 1])
		if long < least:
			least = long
			best = i
	if best >= 0:
		c.looked[best] = true
		return r.spot([map.spots[best].x, map.spots[best].y, map.spots[best].z])
	_on(c, r, at)
	return Vector3.INF


static func _apart(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) + absf(a.y - b.y) * 6.0


## Steps overhead, or in the next room: whoever runs in there is heard, whoever keeps still or goes slowly isn't.
func _hears(c: Book.Case, r: Rooms.Room, at: Vector3) -> Vector3:
	for id: int in c.suspects:
		var b: Body = police._body(id)
		if b == null or b.mode != Body.Mode.GROUND or b.health <= 0.0 or not r.holds(b.at()):
			continue
		var v := Vector2(b.velocity.x, b.velocity.z).length()
		var far := 24.0 if v > Body.JOG + 0.5 else (14.0 if v > Body.WALK + 0.6 else 0.0)
		if b.at().distance_to(at) < far:
			c.looked.clear()
			return b.at()
	return Vector3.INF


## Not in here. What is behind the steel doors?
func _on(c: Book.Case, r: Rooms.Room, _at: Vector3) -> void:
	var been: Array = c.dens
	been.append(r.id)
	for l: Dictionary in r.of.get("links", []):
		if by_id.has(l.to) and not been.has(l.to) and inside.live.has(by_id[l.to]):
			c.den = l.to
			c.looked.clear()
			return
	_done(c)
	var h := _hatch(r)
	if not h.is_empty() and not been.has("drain %d" % int(h.drain)):
		been.append("drain %d" % int(h.drain))
		c.last = h.out
		c.vel = Vector3.ZERO


## Nobody there, says somebody they believe.
func leave(c: Book.Case) -> void:
	_done(c)


func _done(c: Book.Case) -> void:
	var r: Rooms.Room = by_id.get(c.den)
	c.den = ""
	c.den_sure = false
	if r != null:
		c.last = _front(r).out
		c.vel = Vector3.ZERO


## In a storm drain, beside a steel door that isn't as it should be: they went that way.
func _through_a_hatch(c: Book.Case, at: Vector3) -> void:
	var s: Sewers = police.sewers
	var i := s.at(at) if s != null else -1
	if i < 0:
		return
	for d: Dictionary in s.list[i].get("doors", []):
		var r: Rooms.Room = by_id.get(String(d.id))
		if r == null or absf(float(d.z) - at.z) > 16.0 or not inside.live.has(r) or c.dens.has(r.id):
			continue
		var n := _leaf(_hatch(r))
		if n >= 0 and (absf(inside.doors.list[n].goal) > 0.3 or inside.doors.list[n].flags & Doors.F.BURST != 0):
			c.den = r.id
			c.den_sure = true
			c.looked.clear()
			return


## Is it dark where they are? Then the lamp under the barrel is on.
func dark(o: Object) -> bool:
	return o.room != null and not (o.room as Rooms.Room).of.is_empty() and ((o.body as Body).at().y < (o.room as Rooms.Room).at.y - 1.0 or not inside.lit(o.room))
