extends RefCounted
## Whoever lives or works in a building officers come into. Whoever is up answers the door when they knock, sleepers sit up, hands go
## up when guns are out, and somebody whose door was kicked in says so. Officers ask them: whoever saw or heard where a suspect went
## points there. Whoever likes that suspect, or works for them, sends the officers somewhere else, and whoever is afraid of them
## knows nothing. The host only; src/police/indoors.gd runs it. docs/systems/police.md

const Body := preload("res://src/actors/body.gd")
const Book := preload("res://src/police/book.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Residents := preload("res://src/pop/residents.gd")
const Minds := preload("res://src/pop/minds.gd")
const Memory := preload("res://src/pop/memory.gd")
const Days := preload("res://src/pop/days.gd")
const Players := preload("res://src/actors/players.gd")
const Doors := preload("res://src/doors/doors.gd")
const Life := Residents.Life
const EVERY := 10                  # ticks between two looks at them
const FLOOR := 1.7                 # m up or down that is another floor
const HEARS := 11.0                # m at which steps say where somebody goes
const STEPS := 36                  # ticks after which they no longer know which way it went on
const KNOWS := 45.0                # s until that is no news any more
const CLOSE := 2.9                 # m at which they are asked
const ASKS := 9.0                  # m officers go out of their way for it
const MOST := 2                    # people asked in one building
const SURE := 3.0                  # s after which officers who lost sight of somebody ask
const FRESH := 15.0                # s for which nobody can tell them that nobody came in
const ANSWERS := 12.0              # s they give somebody who is on their way to the door

var indoors: RefCounted            # src/police/indoors.gd
var police: Node
var residents: Residents
var minds: Minds
var knows: Dictionary = {}         # Life -> {person id: [where, tick]}
var opening: Dictionary = {}       # the front door -> [Life, tick, the spot before it]: somebody comes to open it
var _shut: Array = []              # [door, tick]: opened for them, and locked again then


func _init(p_indoors: RefCounted) -> void:
	indoors = p_indoors
	police = indoors.police
	residents = police.residents
	minds = police.minds
	residents.looked.connect(_at_the_door)
	police.tree_exiting.connect(func() -> void: residents.looked.disconnect(_at_the_door))


## Everybody in there who can say something.
func inside(r: Rooms.Room) -> Array[Life]:
	var all: Array[Life] = []
	if r.door < 0:
		return all
	for l: Life in residents.out.values():
		if not l.nook.is_empty() and int(l.nook[0]) == r.door and l.away == "" and l.mode != Residents.M.BODY and l.mode != Residents.M.GONE \
				and l.scared <= 0.0 and l.nerve < 0.0 and not minds.busy.has(l) and r.holds(l.at + Vector3.UP * 0.1):
			all.append(l)
	return all


func step() -> void:
	var tick := Clock.tick_count
	for k in range(_shut.size() - 1, -1, -1):
		if tick >= int(_shut[k][1]):
			indoors.inside.doors.turn_key(int(_shut[k][0]), true)
			_shut.remove_at(k)
	if tick % EVERY != 0:
		return
	for i: int in opening.keys():
		if tick - int(opening[i][1]) > 30 * Clock.TICK_HZ:
			opening.erase(i)
		else:
			_rooms_doors(opening[i][0], i)
	var any := false
	for c: Book.Case in police.cases():
		var r: Rooms.Room = indoors.by_id.get(c.den)
		if r == null:
			continue
		any = true
		var them := inside(r)
		for l in them:
			_learns(l, c, r)
		for u: Object in c.units:
			for o: Object in u.crew:
				if o.body != null and o.room == r:
					for l in them:
						_meets(l, o, c, r)
	if not any and not knows.is_empty() and tick % 900 == 0:
		knows.clear()


# ------------------------------------------------------------------------------------------------------- what they know
## Where a suspect is, from what they see and hear. Steps on the stairs say as much as a look.
func _learns(l: Life, c: Book.Case, r: Rooms.Room) -> void:
	for id: int in c.suspects:
		var b: Body = police._body(id)
		if b == null or b.health <= 0.0 or b.mode == Body.Mode.RIDE:
			continue
		var p := b.at()
		var k: Array = (knows.get(l, {}) as Dictionary).get(id, [])
		var just := not k.is_empty() and Clock.tick_count - int(k[1]) <= STEPS
		var d := p.distance_to(l.at)
		var near := d < HEARS and r.holds(p)
		if not near and not just:
			continue
		var v := Vector2(b.velocity.x, b.velocity.z).length()
		var clear := near and l.pose != 2 and absf(p.y - l.at.y) < FLOOR and minds.sees(l, b, true) > 0.1
		var heard := near and (v > Body.WALK + 0.6 or just and v > 0.4 and b.stance == Body.Stance.STAND and d < HEARS * 0.6)
		if clear or heard:
			(knows.get_or_add(l, {}) as Dictionary)[id] = [p, Clock.tick_count]
		elif just and not near:        # out of the door, or through a tunnel
			knows[l][id] = [p, int(k[1])]


## The newest of it, [] = nothing.
func _news(l: Life, c: Book.Case) -> Array:
	var best := []
	for id: int in knows.get(l, {}):
		var k: Array = knows[l][id]
		if c.suspects.has(id) and Clock.tick_count - int(k[1]) < KNOWS * Clock.TICK_HZ and (best.is_empty() or int(k[1]) > int(best[1])):
			best = [k[0], k[1], id]
	return best


## How they stand to whoever is looked for: 1 = on their side, -1 = afraid of them, 0 = neither.
func side(l: Life, c: Book.Case, r: Rooms.Room) -> int:
	for id: int in c.suspects:
		if not Minds.is_player(id):
			continue
		if works_for(l, id, r):
			return 1
		var name_ := Minds.who(id)
		if name_ == "":
			continue
		if minds.memory.opinion(l.one.slot, name_, Clock.game_s) > 0.12 + 0.4 * float(l.one.traits.honest):
			return 1
		if float(l.one.traits.brave) < 0.6 and minds.memory.about(l.one.slot, name_, Clock.game_s).any(func(x: Dictionary) -> bool: return String(x.what) == "threat"):
			return -1
	return 0


## In a shop that player owns.
func works_for(l: Life, id: int, r: Rooms.Room) -> bool:
	if police.vault == null or police.vault.firms == null or l.post != r.door:
		return false
	for peer: int in police.players.bodies:
		if Players.id_of(peer) == id:
			for p: Object in police.vault.all:
				if p.room == r:
					return police.vault.owned(police.players.bodies[peer], p)
	return false


# ------------------------------------------------------------------------------------------------------ officers come in
func _meets(l: Life, o: Object, c: Book.Case, r: Rooms.Room) -> void:
	var key := "met %d" % l.one.slot
	var at: Vector3 = (o.body as Body).at()
	if c.asked.has(key) or absf(at.y - l.at.y) > FLOOR or at.distance_to(l.at) > (7.0 if l.pose != 2 else 5.0) or l.prowl != 0:
		return
	c.asked[key] = true
	var said: int = c.asked.get("said " + r.id, 0)
	var line := ""
	if l.pose == 2:
		l.pose = 1                     # up on the edge of the bed
		l.told = []
		line = "cops_bed"
	elif c.level >= 2 and float(l.one.traits.brave) < 0.8 and l.mode == Residents.M.OUT and residents.halt(l, 3.2, at):
		l.gesture = Residents.HANDS
		line = "cops_hands"
	else:
		residents.halt(l, 2.0, at)
		line = "cops_in"
	if indoors.inside.doors.list[r.leaf].flags & Doors.F.BURST != 0 and not c.asked.has("door " + r.id) and (_home(l) or l.post == r.door):
		c.asked["door " + r.id] = true
		line = "cops_door"
		_blames(l, c)
	if said < 3:
		c.asked["said " + r.id] = said + 1
		_say(l, line)


static func _home(l: Life) -> bool:
	return not l.plan.is_empty() and l.plan[l.k].act == Days.Act.HOME


## A broken door, because of somebody they saw run in.
func _blames(l: Life, c: Book.Case) -> void:
	var k := _news(l, c)
	if k.is_empty():
		return
	for peer: int in police.players.bodies:
		if Players.id_of(peer) == int(k[2]):
			minds.deed_seen("raid", l, peer, 0.5)


func _say(l: Life, what: String, fill: Dictionary = {}) -> void:
	minds.say(l, minds.talk.line(l.one.slot, what, fill))


# ----------------------------------------------------------------------------------------------------- what they are asked
## Where an officer goes to ask somebody, INF = there is nobody to ask, or no need.
func ask(o: Object, c: Book.Case, r: Rooms.Room, at: Vector3, map: Object) -> Vector3:
	if c.seen >= 0.0 and police.now() - c.seen < SURE or int(c.asked.get("asked " + r.id, 0)) >= MOST or indoors.room_at(at) != r:
		return Vector3.INF
	var best: Life = null
	var least := ASKS
	for l in inside(r):
		var d := l.at.distance_to(at)
		if d < least and absf(l.at.y - at.y) < FLOOR and l.prowl == 0 and l.mode == Residents.M.OUT and not c.asked.has("in %d" % l.one.slot):
			least = d
			best = l
	if best == null:
		return Vector3.INF
	var way: PackedVector3Array = map.way(r.spot_of(at), r.spot_of(best.at)) if least >= CLOSE else PackedVector3Array()
	var k := way.size() - 1            # not right up to their nose
	while k > 0 and way[k].distance_to(r.spot_of(best.at)) < 1.4:
		k -= 1
	# As near as makes them stop (police.gd _out): that has to do.
	if least < CLOSE or k >= 0 and least < CLOSE + 1.6 and way[k].distance_to(r.spot_of(at)) < 1.9:
		c.asked["in %d" % best.one.slot] = true
		c.asked["asked " + r.id] = int(c.asked.get("asked " + r.id, 0)) + 1
		_answers(best, o, c, r, at)
		return at
	if way.is_empty() or way[-1].distance_to(r.spot_of(best.at)) > CLOSE - 0.5:
		c.asked["in %d" % best.one.slot] = true        # behind something
		return ask(o, c, r, at, map)
	return r.spot([way[k].x, way[k].y, way[k].z])


func _answers(l: Life, o: Object, c: Book.Case, r: Rooms.Room, at: Vector3) -> void:
	o.wait = 3.4
	o.face = l.at
	if l.pose == 2:
		l.pose = 1
		l.told = []
	residents.halt(l, 5.0, at)
	l.gesture = Residents.TALK
	police._say([null, o], "ask_inside")
	police._tells(c, l)                # and what they look like, if they know
	var k := _news(l, c)
	var how := side(l, c, r)
	var line := "cops_none"
	var to := Vector3.INF
	var from := c.den
	if k.is_empty() or how < 0:
		if how < 0 and not k.is_empty():
			line = "cops_afraid"
	elif how > 0:
		var x := _lie(l, c, r, k[0])
		line = x[0]
		to = x[1]
	else:
		to = k[0]
		line = _where(l, to, r)
	# It is out after a moment, and then they go by it.
	Clock.after(1.3, func() -> void:
		if l.scared > 0.0 or l.mode != Residents.M.OUT or c.den != from:
			return
		_say(l, line)
		if to == Vector3.INF:
			if line == "cops_lie" and (c.seen < 0.0 or police.now() - c.seen > FRESH):
				c.dens.append(r.id)
				indoors.leave(c)
			return
		residents.halt(l, 3.5, to)
		l.gesture = Residents.POINT
		c.last = to
		c.vel = Vector3.ZERO
		if r.holds(to):
			c.hint = to
			if how > 0:
				_skip(c, r, k[0])
			else:
				c.looked.clear()
		else:
			c.dens.append(r.id)
			c.den = "")


## Up, down, out, or right over there.
func _where(l: Life, to: Vector3, r: Rooms.Room) -> String:
	if not r.holds(to):
		return "cops_out"
	var y := to.y - l.at.y
	return "cops_up" if y > FLOOR else ("cops_down" if y < -FLOOR else "cops_there")


## [what they say, where they point]: out of the back door, or to a floor where nobody is.
func _lie(l: Life, _c: Book.Case, r: Rooms.Room, really: Vector3) -> Array:
	var rear: Dictionary = indoors._rear(r)
	if not rear.is_empty() and really.distance_to(rear.in) > 4.0:
		return ["cops_out", rear.out]
	var map: Object = indoors._map(r)
	if map != null:
		var best := Vector3.INF
		for p: Vector3 in map.spots:
			var w := r.spot([p.x, p.y, p.z])
			if absf(w.y - really.y) > FLOOR and absf(w.y - l.at.y) > FLOOR and (best == Vector3.INF or w.distance_to(really) > best.distance_to(really)):
				best = w
		if best != Vector3.INF:
			return [_where(l, best, r), best]
	return ["cops_lie", Vector3.INF]


## They leave out the floor somebody told them not to bother with.
func _skip(c: Book.Case, r: Rooms.Room, really: Vector3) -> void:
	var map: Object = indoors._map(r)
	if map == null:
		return
	for i: int in map.spots.size():
		var p: Vector3 = map.spots[i]
		if absf(r.spot([p.x, p.y, p.z]).y - really.y) < FLOOR:
			c.looked[i] = true
	c.looked[-1] = true


# --------------------------------------------------------------------------------------------------------- at the door
## A knock at a locked front door: is anybody coming?
func knock(i: int) -> void:
	var r: Rooms.Room = null
	for x: Rooms.Room in indoors.by_id.values():
		if x.leaf == i:
			r = x
			break
	if r == null or opening.has(i):
		return
	var best: Life = null
	for l in inside(r):
		if (_home(l) or l.post == r.door) and l.mode == Residents.M.OUT and l.prowl == 0 and (best == null or l.pose < best.pose):
			best = l
	if best == null:
		return
	for c: Book.Case in police.cases():
		if c.den == r.id and not _news(best, c).is_empty() and side(best, c, r) > 0:
			_say(best, "cops_wait")        # and nothing happens
			return
	if residents.prowl(best, true):
		opening[i] = [best, Clock.tick_count, indoors._front(r).out]
		_say(best, "cops_coming")


func coming(i: int) -> bool:
	if not opening.has(i):
		return false
	var l: Life = opening[i][0]
	return l.prowl == 1 and Clock.tick_count - int(opening[i][1]) < ANSWERS * Clock.TICK_HZ


## Is that why they are up? src/interiors/burglary.gd: then it isn't a noise they look into.
func answers(l: Life) -> bool:
	return opening.values().any(func(x: Array) -> bool: return x[0] == l)


func _at_the_door(l: Life) -> void:
	for i: int in opening.keys():
		if opening[i][0] != l:
			continue
		var doors: Doors = indoors.inside.doors
		if doors.locked(i):
			doors.turn_key(i, false)
			_shut.append([i, Clock.tick_count + 120 * Clock.TICK_HZ])
			doors.use(i, opening[i][2])      # inward, not into their faces
			_say(l, "cops_open")


## Doors between the rooms, on their way there.
func _rooms_doors(l: Life, front: int) -> void:
	if l.prowl == 0:
		return
	var doors: Doors = indoors.inside.doors
	var i := doors.near(l.at, l.vel.normalized() if l.vel != Vector3.ZERO else Vector3.ZERO, 1.3)
	if i >= 0 and i != front and l.vel != Vector3.ZERO and absf(doors.list[i].goal) < 0.3 and not doors.fronts.has(i):
		doors.use(i, l.at)
