extends "res://tools/tests/hatches_test.gd"
## Officers inside buildings (src/police/indoors.gd), on the waterfront: they follow whoever they saw go into a shop, up to the top floor
## and down into the basement, kick in a locked door, watch the back, look through a place after a call and leave again, and come
## through the steel door of a storm drain, both ways. And what people in there do (src/police/bystanders.gd): point after us, lie for us,
## open the door, or take their time. `-- only <part ...>`.

const Outfit := preload("res://src/clothing/outfit.gd")
const Police := preload("res://src/police/police.gd")
const Footing := preload("res://src/interiors/footing.gd")
const Players := preload("res://src/actors/players.gd")


func _title() -> String:
	return "INDOORS"


func _cheap() -> void:
	note("police %.3f ms a frame now, %.3f at most; officers %.3f, %.3f" % [Cost.avg(&"police"), Cost.peak(&"police"), Cost.avg(&"officers"), Cost.peak(&"officers")])


func _map() -> String:
	return "waterfront"


func _parts() -> Array:
	super._parts()
	return [["floors", _floors], ["up", _up], ["down", _down], ["kick", _kick], ["call", _call], ["drain", _drain], ["basement", _basement], ["points", _points], ["lies", _lies], ["answers", _answers], ["stalls", _stalls], ["dressed", _dressed]]


# ------------------------------------------------------------------------------------------------------------------- help
## Two officers beside their car in front of that place, nobody else on duty. They saw us, or (what) had a call from there.
func _patrol(r: Rooms.Room, what: String = "", off: Vector3 = Vector3(9.0, 0.3, 7.0)) -> Police.Unit:
	var police: Police = play.police
	for x: Police.Unit in police.units:
		if x.force.n != 0:
			continue
		for n in (80 if x.row == null else 0):
			var p: Object = police._on_beat(x)
			if p != null and p.length > 30.0 and (p.at(p.length * 0.5)[0] as Vector3).distance_to(me.at()) > 130.0 and police._man(x, play.town.send_out("patrol", p, p.length * 0.5, 100.0)):
				break
		if x.row == null:
			continue
		play.town.release(x.row)
		x.row.at = r.spot([float(r.of.door) + off.x, off.y, off.z])
		x.row.vel = Vector3.ZERO
		x.row.q = Quaternion(Vector3.UP, r.yaw + PI * 0.5)
		if x.row.car != null:
			x.row.car.queue_free()
			x.row.car = null
		var c: Object
		if what == "":
			c = police._witness(x.force, "robbery", Players.id_of(1), me, me.at(), 0, 1.0)
		else:
			police.alarm(what, r.at)
			c = x.force.book.cases[-1]
			x.force.calls.clear()
		police._assign(x, c)
		police._get_out(x)
		police._doors(x)
		return x
	return null


func _dismiss(u: Police.Unit) -> void:
	for c: Object in play.police.cases():
		play.police._end(c, false)
	for o in u.crew:
		play.police._take_away(o)
	if u.row != null:
		play.police._lose(u)
	play.police._jail.clear()


func _trace(u: Police.Unit, r: Rooms.Room) -> String:
	var out := "us %s; %s den %s %d looked" % [r.spot_of(me.at()).snappedf(0.1), Police.S.keys()[u.state], u.case.den if u.case != null else "-", u.case.looked.size() if u.case != null else 0]
	for o in u.crew:
		if o.body != null:
			out += "; %d %s at %s to %s sees %d v %.1f knock %.1f" % [o.seat, "in" if o.room != null else "out", r.spot_of(o.body.at()).snappedf(0.1), r.spot_of(o.goal).snappedf(0.1) if o.goal != Vector3.INF else "-", o.sees, o.body.velocity.length(), o.knock]
			for k in o.body.get_slide_collision_count():
				var x: KinematicCollision3D = o.body.get_slide_collision(k)
				if x.get_normal().y < 0.5:
					var w: PackedFloat64Array = play.players.world.to_world(x.get_position())
					var q := r.spot_of(Vector3(w[0], w[1], w[2]))
					out += " <%s %s %s>" % [(x.get_collider() as Node).get_path().get_concatenated_names().right(30), (x.get_collider() as Node).get_meta(&"material", ""), q.snappedf(0.1)]
	return out


## Until something is so, with a look at them every other second.
func _watch(u: Police.Unit, r: Rooms.Room, what: Callable, s: float) -> bool:
	var t0 := Engine.get_physics_frames()
	while Engine.get_physics_frames() - t0 < int(s * 60.0):
		if what.call():
			return true
		if (Engine.get_physics_frames() - t0) % 120 < 6:
			note(_trace(u, r))
		for k in 6:
			await get_tree().physics_frame
	return false


func _in(u: Police.Unit, r: Rooms.Room, seat: int = -1) -> bool:
	return u.crew.any(func(o: Object) -> bool: return o.body != null and (seat < 0 or o.seat == seat) and r.holds(o.body.at()))


func _place(what: Callable) -> Vault.Place:
	for p: Vault.Place in vault.all:
		if not p.room.of.is_empty() and what.call(p.room):
			return p
	return null


## Up or down there, away from the stairs: the place worth a look that is furthest from the front door on that floor.
func _far(r: Rooms.Room, up: bool) -> Vector3:
	var map: Footing = play.police.rooms._map(r)
	var best := Vector3.ZERO
	for p in map.spots:
		if (p.y > 1.5) == up and (p.y < -1.5) == not up and Vector2(p.x, p.z).length() > Vector2(best.x, best.z).length():
			best = p
	return r.spot([best.x, best.y + 0.05, best.z])


func _known_floor(r: Rooms.Room) -> void:
	await _until(func() -> bool: return play.police.rooms._map(r) != null, 8.0)


# ------------------------------------------------------------------------------------------------------------------ parts
## One finds a way through any of them: to the back door, the neighbors, the drain, and every floor.
func _floors() -> void:
	var list: Array = play.interiors.all
	var bad: Array = []
	var many := 0
	var most := 0.0
	for i in range(0, list.size(), maxi(list.size() / 60, 1)):
		var r: Rooms.Room = list[i]
		var row := Plan.make(r.of)
		var from := Vector3(float(r.of.door), 0.0, -0.75)
		var t0 := Time.get_ticks_usec()
		var map := Footing.make(row.solids, from) as Footing
		most = maxf(most, (Time.get_ticks_usec() - t0) / 1000.0)
		many += 1
		var to: Array = []
		if row.has("back"):
			to.append(["back door", Vector3(float(row.back[0]), float(row.back[3]), float(row.back[2]) + 0.8)])
		if row.has("drain"):
			to.append(["drain", Vector3(float(row.drain.x), -float(r.of.drain.low), float(r.of.drain.far) - 0.8)])
		for l: Dictionary in r.of.get("links", []):
			to.append(["next door", Vector3(signf(float(l.x)) * (float(row.size[0]) * 0.5 + float(l.half) - 0.3), -Plan.DOWN, float(l.z))])
		for q: Array in to:
			var w := map.way(from, q[1])
			if w.is_empty() or w[-1].distance_to(q[1]) > 0.6:
				bad.append([r.id, q[0]])
		for h: float in ([Plan.climb(r.of)] if Plan.climb(r.of) > 0.0 else []) + ([-float(r.of.below)] if r.of.has("below") else []):
			if not Array(map.spots).any(func(p: Vector3) -> bool: return absf(p.y - h) < 0.3):
				bad.append([r.id, "floor at %.1f" % h])
	check(many > 40 and bad.is_empty(), "a way to every door and floor in %d of them, %.0f ms at most %s" % [many, most, bad.slice(0, 5)])


## Seen going into a shop, then up the stairs and out of sight.
func _up() -> void:
	await _chased(_place(func(r: Rooms.Room) -> bool: return Plan.climb(r.of) > 0.0 and not r.back.is_empty()), true)


func _down() -> void:
	await _chased(_place(func(r: Rooms.Room) -> bool: return r.of.has("below") and r.back.is_empty() or r.of.has("below") and not r.of.has("links")), false)


func _chased(p: Vault.Place, up: bool) -> void:
	check(p != null, "a place with %s" % ("a floor upstairs" if up else "a basement"))
	if p == null:
		return
	var r := p.room
	await _before([p], 13.0)
	await _known_floor(r)
	play.doors.turn_key(r.leaf, false)
	me.put(r.spot([float(r.of.door), 0.1, -1.6]))
	await _wait(0.3)
	var u := _patrol(r)
	if u == null:
		check(false, "a patrol")
		return
	await _wait(0.2)
	check(u.case != null and u.case.den == r.id, "they know which door it was: %s" % (u.case.den if u.case != null else "no case"))
	me.put(_far(r, up))
	play.police._saw.clear()
	check(await _watch(u, r, func() -> bool: return _in(u, r, 0), 20.0), "one comes in after us")
	var hit := [false]
	var flat := absf(me.at().y - r.at.y) > 1.5
	check(flat, "we are %.1f m off the street" % (me.at().y - r.at.y))
	if not r.back.is_empty():
		var back: Dictionary = play.police.rooms._rear(r)
		check(await _watch(u, r, func() -> bool: return u.crew[1].body != null and u.crew[1].body.at().distance_to(back.out) < 4.0 or u.crew[0].sees != 0, 45.0), "the other one is at the back door")
	if not up:                         # steps are heard
		cmd.buttons = Cmd.B.SPRINT
		cmd.move = Vector2(0, 1)
	var t0 := Engine.get_physics_frames()
	check(await _watch(u, r, func() -> bool:
		if not up:
			cmd.yaw += 0.25
			cmd.aim_yaw = cmd.yaw
		return u.crew.any(func(o: Object) -> bool: return o.sees != 0 and o.body != null and absf(o.body.at().y - me.at().y) < 1.2) or not play.police._jail.is_empty(), 110.0), "and finds us %s" % ("upstairs" if up else "in the basement"))
	note("after %.0f s" % ((Engine.get_physics_frames() - t0) / 60.0))
	cmd = Cmd.new()
	check(await _watch(u, r, func() -> bool: return not play.police._jail.is_empty() or play.combat.wounds[Players.id_of(1)].down(), 25.0), "that is the end of it")
	_dismiss(u)
	await _wait(9.0)
	(play.combat.wounds[Players.id_of(1)] as Object).mend()


## Into a home, and the lock falls shut behind us.
func _kick() -> void:
	var r: Rooms.Room = null
	for n: Rooms.Room in play.interiors.all:
		if String(n.of.use) == "apartments" and n.at.distance_to(Vector3(-70, 5, 70)) < 260.0:
			r = n
			break
	me.put(r.spot([float(r.of.door), 0.1, 2.0]))
	await _until(func() -> bool: return r.ready and Streamer.running() and play.players._stands(me), 14.0)
	await _known_floor(r)
	play.police.amnesty()
	_nobody(r)
	play.doors.turn_key(r.leaf, true)
	var u := _patrol(r)
	me.put(r.spot([float(r.of.door), 0.1, -2.2]))
	await _wait(0.3)
	u.case.den = r.id
	u.case.den_sure = true
	var said := lines.size()
	check(play.doors.locked(r.leaf), "the door is locked")
	check(await _watch(u, r, func() -> bool: return play.doors.list[r.leaf].flags & 2 != 0, 25.0), "they kick it in")
	check(lines.slice(said).any(func(t: String) -> bool: return t.begins_with("Police!")), "after a word")
	check(await _watch(u, r, func() -> bool: return _in(u, r), 8.0), "and are in")
	_dismiss(u)
	await _wait(0.5)


## A call about a break-in, and nobody there any more.
func _call() -> void:
	var p := _place(func(r: Rooms.Room) -> bool: return not r.back.is_empty() and r.of.has("rear") or not r.back.is_empty() and Plan.climb(r.of) > 0.0)
	var r := p.room
	await _before([p], 3.0)
	await _known_floor(r)
	me.put(r.spot([float(r.of.door), 0.2, 24.0]))
	var u := _patrol(r, "break_in")
	check(await _watch(u, r, func() -> bool: return _in(u, r, 0), 30.0), "they go in to look")
	var c: Object = u.case
	var n: int = (play.police.rooms._map(r) as Footing).spots.size()
	check(await _watch(u, r, func() -> bool: return c.looked.size() >= mini(n, 6) or c.den == "", 60.0), "from room to room: %d of %d places" % [c.looked.size(), n])
	check(await _watch(u, r, func() -> bool: return u.state != Police.S.OUT, 100.0), "then they have seen enough")
	check(await _watch(u, r, func() -> bool: return not _in(u, r), 40.0), "and come out again")
	_dismiss(u)
	await _wait(0.5)


## From a basement into the storm drain with them behind us.
func _drain() -> void:
	var q: Array = all[0]
	var r: Rooms.Room = q[0].room
	await _before(q, 13.0)
	await _known_floor(r)
	play.doors.turn_key(r.leaf, false)
	var u := _patrol(r)
	me.put(_spot(q, float(q[2].long) + 1.0))
	await _wait(0.4)
	u.case.den = r.id
	u.case.den_sure = true
	u.case.last = me.at()
	u.case.seen = Police.now()
	check(await _watch(u, r, func() -> bool: return _in(u, r, 0) and u.crew[0].body.at().y < r.at.y - 1.5, 45.0), "one is down in the basement")
	var way: Dictionary = play.police.rooms._hatch(r)
	me.put(way.out + Vector3(0, 0.05, 9.0))
	u.case.den = ""
	u.case.last = me.at()
	check(await _watch(u, r, func() -> bool: return play.sewers.at(u.crew[0].body.at()) == int(way.drain) if u.crew[0].body != null else true, 30.0), "and comes through the steel door into the drain")
	_dismiss(u)
	await _wait(9.0)
	(play.combat.wounds[Players.id_of(1)] as Object).mend()


## And the other way: down there with them, and into a basement.
func _basement() -> void:
	var q: Array = all[0]
	var r: Rooms.Room = q[0].room
	await _before(q, 13.0)
	await _known_floor(r)
	var u := _patrol(r)
	var way: Dictionary = play.police.rooms._hatch(r)
	me.put(way.out + Vector3(0, 0.05, 6.0))
	await _wait(0.4)
	u.crew[0].body.put(way.out + Vector3(0, 0.05, -8.0))
	u.crew[0].body.mode = Body.Mode.GROUND
	me.put(_spot(q, float(q[2].long) + 1.2))
	u.case.den = r.id
	u.case.den_sure = true
	u.case.last = me.at()
	u.case.hole = []
	check(await _watch(u, r, func() -> bool: return _in(u, r, 0), 30.0), "from the drain through the door into the basement")
	_dismiss(u)
	await _wait(1.0)


# ------------------------------------------------------------------------------------------------------- people in there
func _nobody(r: Rooms.Room) -> void:
	for l in folk.lives:
		if l.away == "" and not l.plan.is_empty() and l.plan[l.k].place == r.door:
			_send(l, -1, Days.Act.HOME)


func _says(what: String, from: int) -> bool:
	var list: Array = play.minds.talk._table[what]
	return lines.slice(from).any(func(t: String) -> bool: return list.any(func(k: String) -> bool: return t.to_lower().contains(k.trim_suffix(".").trim_suffix("!").to_lower().right(12))))


## Somebody at the counter of a shop with a back door and a basement. We run past them, down, and stay there.
func _past(friend: bool) -> Array:
	var p := _place(func(r: Rooms.Room) -> bool: return r.of.has("below") and not r.back.is_empty())
	if p == null:
		p = _place(func(r: Rooms.Room) -> bool: return not r.back.is_empty() and Plan.climb(r.of) > 0.0)
	var r := p.room
	await _before([p], 13.0)
	await _known_floor(r)
	var l := _staff(p, true, 7 if friend else 5)
	l.one.traits.brave = 0.4
	l.one.traits.honest = 0.4
	play.minds.memory.forget(l.one.slot)
	if friend:
		for k in 2:
			play.minds.deed_seen("favor", l, 1, 0.95)
			play.minds.memory.of(l.one.slot)[-1].at -= 60.0
	play.doors.turn_key(r.leaf, false)
	me.put(r.spot([float(r.of.door), 0.1, -1.6]))
	await _wait(0.3)
	var u := _patrol(r)
	await _wait(0.5)
	me.put(_far(r, not r.of.has("below")))
	# As if we had run there on foot.
	(play.police.rooms.people.knows.get_or_add(l, {}) as Dictionary)[Players.id_of(1)] = [me.at(), Clock.tick_count]
	play.police._saw.clear()
	return [r, l, u]


func _points() -> void:
	var x: Array = await _past(false)
	var r: Rooms.Room = x[0]
	var l: Residents.Life = x[1]
	var u: Police.Unit = x[2]
	var from := lines.size()
	var hands := [false]
	check(play.police.rooms.people.side(l, u.case, r) == 0, "whoever stands at the counter owes us nothing")
	check(await _watch(u, r, func() -> bool:
		hands[0] = hands[0] or l.gesture == Residents.HANDS
		return u.case.asked.has("in %d" % l.one.slot), 40.0), "an officer asks them")
	check(hands[0], "their hands went up first")
	check(await _watch(u, r, func() -> bool: return _says("cops_down" if r.of.has("below") else "cops_up", from), 4.0), "they say which way: %s" % [lines.slice(from)])
	check(l.gesture == Residents.POINT and u.case.last.distance_to(me.at()) < 0.5, "and point there")
	check(await _watch(u, r, func() -> bool: return u.crew[0].body == null or absf(u.crew[0].body.at().y - me.at().y) < 1.2, 25.0), "that is where the officer goes")
	_dismiss(u)
	await _wait(9.0)
	(play.combat.wounds[Players.id_of(1)] as Object).mend()
	check(absf(angle_difference(l.yaw, r.yaw_of(folk._nook_of(l)))) < 0.1 or l.held > 0.0 or l.nook.is_empty(), "behind the counter they are back to work")


func _lies() -> void:
	var x: Array = await _past(true)
	var r: Rooms.Room = x[0]
	var l: Residents.Life = x[1]
	var u: Police.Unit = x[2]
	var c: Object = u.case
	var from := lines.size()
	check(play.police.rooms.people.side(l, c, r) == 1, "somebody we did favors")
	check(await _watch(u, r, func() -> bool: return c.asked.has("in %d" % l.one.slot), 40.0), "is asked too")
	check(await _watch(u, r, func() -> bool: return c.den == "", 4.0), "and sends them out of the back door: %s" % [lines.slice(from)])
	check(_says("cops_out", from), "with a straight face")
	check(await _watch(u, r, func() -> bool: return not _in(u, r) or not play.police._jail.is_empty(), 40.0) and play.police._jail.is_empty(), "off they go, and we are still in there")
	_dismiss(u)
	await _wait(0.5)


## A home, the door locked, us in there or not.
func _home(who: int, hour: float) -> Array:
	var r: Rooms.Room = null
	for n: Rooms.Room in play.interiors.all:
		if String(n.of.use) == "apartments" and n.at.distance_to(Vector3(-70, 5, 70)) < 260.0:
			r = n
			break
	_hour(hour)
	me.put(r.spot([float(r.of.door), 0.1, 2.0]))
	await _until(func() -> bool: return r.ready and Streamer.running() and play.players._stands(me), 14.0)
	await _known_floor(r)
	play.police.amnesty()
	_nobody(r)
	var l := folk.lives[who]
	l.one.unit = 0
	l.one.traits.brave = 0.4
	l.one.traits.honest = 0.4
	play.minds.memory.forget(l.one.slot)
	_send(l, r.door, Days.Act.HOME)
	play.doors.list[r.leaf].flags = 0
	play.doors.turn_key(r.leaf, true)
	return [r, l]


func _answers() -> void:
	var x: Array = await _home(5, 19.0)
	var r: Rooms.Room = x[0]
	var l: Residents.Life = x[1]
	check(l.mode == Residents.M.OUT and l.pose == 1, "somebody sits at home")
	var u := _patrol(r)
	me.put(r.spot([float(r.of.door), 0.2, 30.0]))
	play.police._saw.clear()
	u.case.den = r.id
	u.case.den_sure = true
	u.case.last = r.at
	var from := lines.size()
	check(await _watch(u, r, func() -> bool: return l.prowl == 1, 25.0), "at the knock they get up")
	check(await _watch(u, r, func() -> bool: return not play.doors.locked(r.leaf), 13.0) and play.doors.list[r.leaf].flags & 2 == 0, "and open it, nothing broken: %s" % [lines.slice(from)])
	check(await _watch(u, r, func() -> bool: return _in(u, r), 8.0), "the officers come in")
	check(await _watch(u, r, func() -> bool: return l.prowl == 0 and l.pose == 1, 25.0), "and they sit down again: prowl %d, pose %d, mode %d, held %.1f, scared %.1f, at %s" % [l.prowl, l.pose, l.mode, l.held, l.scared, r.spot_of(l.at)])
	_dismiss(u)
	await _wait(0.5)


## Asleep, a friend of ours, and we hide in there.
func _stalls() -> void:
	var x: Array = await _home(7, 3.0)
	var r: Rooms.Room = x[0]
	var l: Residents.Life = x[1]
	check(l.pose == 2, "somebody sleeps")
	for k in 2:
		play.minds.deed_seen("favor", l, 1, 0.95)
		play.minds.memory.of(l.one.slot)[-1].at -= 60.0
	var u := _patrol(r)
	me.put(r.spot([float(r.of.door), 0.1, -2.2]))
	u.case.den = r.id
	u.case.den_sure = true
	(play.police.rooms.people.knows.get_or_add(l, {}) as Dictionary)[Players.id_of(1)] = [me.at(), Clock.tick_count]
	var from := lines.size()
	check(await _watch(u, r, func() -> bool: return play.doors.list[r.leaf].flags & 2 != 0, 25.0), "nobody opens, so they kick it in")
	check(_says("cops_wait", from), "one is told to wait: %s" % [lines.slice(from)])
	check(await _watch(u, r, func() -> bool: return u.case == null or u.case.asked.has("met %d" % l.one.slot), 15.0) and l.pose != 2, "awake now: %s" % [lines.slice(from)])
	_dismiss(u)
	await _wait(9.0)
	(play.combat.wounds[Players.id_of(1)] as Object).mend()


## Seen in a hoodie, found in a vest and a hard hat.
func _dressed() -> void:
	var p := _place(func(r: Rooms.Room) -> bool: return not r.back.is_empty() and Plan.climb(r.of) > 0.0)
	var r := p.room
	var wear: Node = play.workwear
	await _before([p], 13.0)
	await _known_floor(r)
	_staff(p, false)
	_put_on([["tee", "white"], ["hoodie", "red"], ["jeans", "blue"]])
	me.put(r.spot([float(r.of.door), 0.1, -1.6]))
	await _wait(0.3)
	var u := _patrol(r)
	var id := Players.id_of(1)
	check((u.case.desc as Dictionary).has("top"), "they know what we had on")
	_put_on([["tee", "white"], ["hi_vis", "hi-vis orange"], ["work_pants", "tan"], ["hard_hat", "yellow"]])
	me.put(r.spot([float(r.of.door), 0.1, -4.0]))
	play.police._saw[id] = Clock.tick_count * Clock.DT - 11.0
	u.case.state = 0
	var from := notes.size()
	check(await _watch(u, r, func() -> bool: return notes.slice(from).has("THEY TAKE YOU FOR STAFF"), 60.0), "one comes in and looks at us")
	var o: Object = u.crew[0]
	for x: Object in u.crew:
		if wear.fooled(x.id, 1):
			o = x
	check(wear.fooled(o.id, 1), "and doesn't know who that is")
	await _wait(1.5)
	check(Clock.tick_count * Clock.DT - float(play.police._saw[id]) > 10.0 and not play.police._cuff.has(id) and me.health >= 100.0, "nobody has us in sight")
	var key := "%d 1" % o.id
	(wear.cops[key] as Array)[0] = 0.55
	check(await _watch(u, r, func() -> bool: return wear.cops.has(key) and bool(wear.cops[key][1]), 20.0), "they ask: %s" % [lines.slice(-2)])
	me.put((o.body as Body).at() + Basis(Vector3.UP, o.body.look_yaw) * Vector3(0, 0.05, -1.8))
	await _wait(0.4)
	play.social.speak(o.id, 0)
	await _wait(0.5)
	check(not wear.cops.has(key) or bool(wear.cops[key][2]) and float(wear.cops[key][0]) < 0.45, "a friendly word helps %s" % [wear.cops.get(key)])
	me.arms.take("harbor_9", 9, 9)
	cmd.slot = me.arms.has("harbor_9")
	check(await _watch(u, r, func() -> bool: return Clock.tick_count * Clock.DT - float(play.police._saw[id]) < 1.0, 25.0), "until there is a gun")
	cmd.slot = 0
	_dismiss(u)
	await _wait(0.5)
	(play.combat.wounds[id] as Object).mend()


func _put_on(ids: Array) -> void:
	var w := Outfit.empty()
	for x: Array in ids:
		Outfit.put(w, x[0], x[1])
	play.clothes._of(1).wear = Array(w)
	play.clothes._of(1).off = []
	play.clothes._tell(1)
