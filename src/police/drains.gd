extends RefCounted
## Officers and the storm drains (src/world/sewers.gd). Whoever was seen going down a manhole is followed: one climbs after
## them and looks through the tunnel, the other waits at the next cover. Nobody saw it, nobody goes down. Plain functions;
## the officer's own numbers stay in src/police/officer.gd. docs/systems/sewers.md

const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Book := preload("res://src/police/book.gd")
const CLOSE := 0.42                # m from a ladder at which they reach for it
const NEXT := 150.0                # m to the next cover worth waiting at


## A suspect was seen on a ladder: the police know which hole, and whether it was down or up.
static func noticed(s: Sewers, c: Book.Case, b: Body) -> void:
	if b.mode != Body.Mode.LADDER:
		c.hole = []
		return
	var l := s.lid(b.at(), 1.4)
	if not l.is_empty():
		c.hole = [l[0], l[1], b.velocity.y < 0.2]


## What there is to see of somebody in a manhole, from the street: a cover that lies beside its hole. INF = nothing special.
static func shows(eye: Vector3, b: Body) -> Vector3:
	if not climbing(b):
		return Vector3.INF
	var l: Dictionary = b.spots.ladders[b.spot]
	var top := float(l.top)
	return Vector3(b.at().x, top + 0.3, b.at().z) if eye.y > top and b.at().y > top - 3.0 else Vector3.INF


## Where they think the suspect is: behind the hole they went through, or where they were last seen.
static func last(s: Sewers, c: Book.Case) -> Vector3:
	if s == null or c.hole.is_empty():
		return c.last
	var r: Dictionary = s.list[c.hole[0]]
	return Sewers.foot(r, c.hole[1]) if bool(c.hole[2]) else Sewers.hole(r, c.hole[1])


## Is the way there through a manhole? Then this moves them along it and says so.
static func lead(o: RefCounted, c: Cmd, at: Vector3, to: Vector3) -> bool:
	var s: Sewers = o.police.sewers
	if s == null or s.list.is_empty():
		return false
	var b: Body = o.body
	if climbing(b):
		var l: Dictionary = b.spots.ladders[b.spot]
		c.yaw = float(l.yaw)
		c.aim_yaw = c.yaw
		c.move = Vector2(0, -1 if to.y < float(l.top) - 1.6 else 1)
		c.buttons |= Cmd.B.SPRINT
		return true
	var here := s.at(at)
	var there := s.at(to)
	if here == there:
		return false
	var i := here if here >= 0 else there
	var r: Dictionary = s.list[i]
	var k := Sewers.near(r, to.z)
	var goal := Sewers.foot(r, k) if here >= 0 else Sewers.hole(r, k)
	var d := ((goal - at) * Vector3(1, 0, 1)).length()
	if d < CLOSE:
		if (int(o.police._step) / 8) % 2 == 0:
			c.buttons |= Cmd.B.USE
	elif d < 14.0 or here >= 0:
		o._steer(c, at, goal, d > 2.5, 0.95 if d > 1.5 else 0.4)
	else:
		o._go_along(c, at, goal, true)
	return true


static func climbing(b: Body) -> bool:
	return b.mode == Body.Mode.LADDER and b.spots != null and b.spot >= 0 and (b.spots.ladders[b.spot] as Dictionary).has("lid")


## The second of two doesn't climb after the first, but runs to the next cover.
static func stays_up(o: RefCounted, mate: RefCounted, b: Body) -> bool:
	var s: Sewers = o.police.sewers
	return s != null and int(o.seat) > 0 and not bool(mate.dead) and mate.body != null and s.at(b.at()) >= 0 and s.at((o.body as Body).at()) < 0 and not climbing(o.body)


## In the dark, or about to be: the lamp under the barrel.
static func dark(o: RefCounted) -> bool:
	var s: Sewers = o.police.sewers
	return s != null and not s.list.is_empty() and (climbing(o.body) or s.at((o.body as Body).at()) >= 0)


## Where to look next, INF = not down there. first: the one who goes down; the other keeps an eye on the next way out.
static func search(o: RefCounted, c: Book.Case, at: Vector3, first: bool, far: float, dice: RandomNumberGenerator) -> Vector3:
	var s: Sewers = o.police.sewers
	if s == null or s.list.is_empty():
		return Vector3.INF
	var w := last(s, c)
	var i := s.at(w)
	if i < 0:
		return Vector3.INF
	var r: Dictionary = s.list[i]
	if not first:
		var k := _other(r, w.z, signf(c.vel.z) if absf(c.vel.z) > 1.0 else 0.0)
		if k >= 0:
			return Sewers.hole(r, k) + Vector3(-float(r.lids[k][1]) * 2.2, 0, 0)
	if s.at(at) != i:
		return w
	if o.sweep == 0.0:
		o.sweep = signf(c.vel.z) if absf(c.vel.z) > 1.0 else (1.0 if dice.randf() < 0.5 else -1.0)
		if not first:
			o.sweep = -o.sweep
	var z: float = at.z + o.sweep * dice.randf_range(14.0, 26.0)
	var a := maxf(Sewers.z0(r) + 2.5, w.z - far)
	var e := minf(Sewers.z1(r) - 2.5, w.z + far)
	if z < a or z > e:
		o.sweep = -o.sweep
		z = clampf(z, a, e)
	return Vector3(float(r.x) + (1.1 if at.x > float(r.x) else -1.1), float(r.y), z)


## Past a bed down there: they ask whoever lives in it, once. The hole they are sent to, INF = they know nothing.
static func asks(police: Object, c: Book.Case, at: Vector3) -> Vector3:
	if police.camps == null:
		return Vector3.INF
	var i: int = police.sewers.at(at)
	if i < 0 or c.asked.has("bed %d" % i):
		return Vector3.INF
	var x: Array = police.camps.sent_off(at, c.suspects.keys())
	if x.is_empty():
		return Vector3.INF
	c.asked["bed %d" % i] = true
	var to: Vector3 = x[1]
	if to != Vector3.INF:
		c.hole = []
		c.last = to
		c.vel = Vector3.ZERO
	return to


## The next cover up or down the street from there, the way they ran if anybody saw which.
static func _other(r: Dictionary, z: float, way: float) -> int:
	var from := Sewers.near(r, z)
	var best := -1
	var least := NEXT
	for k: int in [from - 1, from + 1]:
		if k < 0 or k >= (r.lids as Array).size() or way != 0.0 and signf(float(r.lids[k][0]) - z) != way:
			continue
		var d := absf(float(r.lids[k][0]) - z)
		if d < least:
			least = d
			best = k
	return best
