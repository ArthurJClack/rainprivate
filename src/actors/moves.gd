extends RefCounted
## What a body does with its hands on a wall, and how it gets through what is too narrow. The same rules as body.gd: same
## state, same world, same command, same result. `b` is a src/actors/body.gd; what has to be remembered lives in it.
##
##   hang       a ledge above arm's reach, caught in a jump, or one we lower ourselves from: walk off an edge crouched
##   run over   what is lower than the chest never stops anyone who runs into it
##   squeeze    a gap narrower than the shoulders is gone through sideways

const Cmd := preload("res://src/actors/cmd.gd")
const DT := 1.0 / 60.0
const HANDS := 2.02                # m from the feet to the edge when hanging
const CATCH := 0.24                # m above and below that at which it can still be caught
const OFF := 0.40                  # m from the wall to the middle of the body
const SHIMMY := 1.0                # m/s
const SHIMMY_FAST := 1.7
const SETTLE := 3.4                # m/s at which a body gets to where it hangs
const RESTED := 0.28               # s of hanging before pushing on pulls up
const DROP := 2.3                  # m; less than this down isn't worth hanging for
const CHEST := 1.25                # m, what is run over without asking
const FAR_DOWN := 1.6              # m down behind it that nobody runs into by accident
const PUSH := 0.16                 # s of walking into it first; at a sprint none
const THIN := 0.19                 # m, half a body sideways
const THIN_V := 1.25


# -------------------------------------------------------------------------------------------------------------- hanging
## The edge a body at p would hold facing `dir`: {edge, n} or {}. n points out of the wall.
static func ledge(b: Object, p: Vector3, dir: Vector3, reach: float = 0.85) -> Dictionary:
	for low: float in [HANDS - 0.45, HANDS - 0.15]:
		var from := p + Vector3.UP * low
		var hit: Dictionary = b._ray(from, from + dir * reach)
		if hit.is_empty():
			continue
		var n: Vector3 = hit.normal
		if absf(n.y) > 0.35:
			continue
		n = Vector3(n.x, 0.0, n.z).normalized()
		if n.dot(dir) > -0.35:
			continue
		var high: Vector3 = (hit.position as Vector3) - n * 0.09
		high.y = p.y + HANDS + CATCH
		var top: Dictionary = b._ray(high, high + Vector3.DOWN * CATCH * 2.0)
		if top.is_empty() or (top.normal as Vector3).y < 0.7:
			continue
		var edge := Vector3((hit.position as Vector3).x, (top.position as Vector3).y, (hit.position as Vector3).z)
		# Room for hands on top, and for the body below.
		if not b._ray(high + Vector3.UP * 0.02 - n * 0.02, high + Vector3.UP * 0.3 - n * 0.02).is_empty():
			continue
		if not b._fits(under(edge, n), 0.26, 1.7):
			continue
		return {"edge": edge, "n": n}
	return {}


## Where the feet are for someone who hangs from there.
static func under(edge: Vector3, n: Vector3) -> Vector3:
	return edge + n * OFF + Vector3.DOWN * HANDS


## In the air, on the way to a wall: takes hold if there is something to hold.
static func catch_ledge(b: Object, dir: Vector3) -> bool:
	var v: Vector3 = b.velocity
	if v.y > 2.2 or v.y < -11.0:
		return false
	var p: Vector3 = b.at()
	var l := ledge(b, p, dir)
	if l.is_empty() or not b._ray(p + Vector3.UP * 0.3, p + Vector3.DOWN * 0.25).is_empty():
		return false
	if b._air < 9.0 and not b._ray(p + Vector3.UP * 0.3, p + Vector3.DOWN * 1.2).is_empty():
		return false                   # no jump, only the next step of a flight of stairs that goes down through a floor
	hold(b, l.edge, l.n, false)
	return true


static func hold(b: Object, edge: Vector3, n: Vector3, crouched: bool) -> void:
	b.mode = b.Mode.HANG
	b._set_stance(b.Stance.STAND)
	b.wall = n
	b.edge = edge
	b.velocity = Vector3.ZERO
	b.way_t = 0.0
	b.way_high = crouched              # how the crouch button stood: changing it lets go
	b._jump = 9.0
	b._away = 0.0


## Crouched and just walked off something high: turns round and hangs from it instead.
static func lower(b: Object, before: Vector3, dir: Vector3) -> bool:
	var p: Vector3 = b.at()
	if dir.length() < 0.5 or not b._ray(p + Vector3.UP * 0.2 + dir * 0.35, p + Vector3.DOWN * DROP + dir * 0.35).is_empty():
		return false
	var from := Vector3(p.x, before.y - 0.12, p.z) + dir * 0.6
	var hit: Dictionary = b._ray(from, from - dir * 1.3)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.35:
		return false
	var n := Vector3((hit.normal as Vector3).x, 0.0, (hit.normal as Vector3).z).normalized()
	var over: Vector3 = (hit.position as Vector3) - n * 0.09
	over.y = before.y + 0.3
	var top: Dictionary = b._ray(over, over + Vector3.DOWN * 0.6)
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return false
	var edge := Vector3((hit.position as Vector3).x, (top.position as Vector3).y, (hit.position as Vector3).z)
	if not b._fits(under(edge, n), 0.26, 1.7):
		return false
	hold(b, edge, n, true)
	return true


## Along it with left and right, round corners too; up with jump or by pushing on; crouch lets go; away and jump leaps off.
static func hang(b: Object, c: Cmd, wish: Vector3, pressed: int) -> void:
	var n: Vector3 = b.wall
	var into := -wish.dot(n)
	if b.way_t >= 0.0:
		b.way_t = minf(b.way_t + DT, 1.0)
	elif into < 0.5:
		b.way_t = 0.0                  # what was held to get round the corner is let go: from here it means up again
	if pressed & Cmd.B.JUMP and into < -0.5:
		b.mode = b.Mode.AIR
		b.velocity = n * 4.0 + Vector3.UP * 3.6
		b.yaw = atan2(-n.x, -n.z)
		b._air = 9.0
		b._jump = 9.0
		return
	if (pressed & Cmd.B.JUMP or (into > 0.6 and b.way_t > RESTED)) and _pull_up(b):
		return
	if (c.stance != 0) != b.way_high:
		b.mode = b.Mode.AIR
		b.velocity = n * 0.6
		b._air = 9.0
		return
	var along := n.cross(Vector3.UP)
	var s := wish.dot(along)
	if absf(s) > 0.3:
		_sidle(b, along * signf(s), (SHIMMY_FAST if c.buttons & Cmd.B.SPRINT else SHIMMY) * absf(s) * DT)
	# The wall it hangs from may go away: a door, a truck.
	var here := ledge(b, under(b.edge, b.wall), -b.wall)
	if here.is_empty():
		b._away += DT
		if b._away > 0.1:
			b.mode = b.Mode.AIR
			b._air = 9.0
			return
	else:
		b._away = 0.0
		b.edge.y = (here.edge as Vector3).y
	var was: Vector3 = b.at()
	var goal := under(b.edge, b.wall)
	var clear := (goal - was).dot(b.wall)
	if clear > 0.04:                   # round an outer corner: past it first, not through it
		goal = was + (b.wall as Vector3) * clear
	var to := was.move_toward(goal, SETTLE * DT)
	b.put(to)
	b.velocity = (to - was) / DT
	b.yaw = lerp_angle(b.yaw, atan2(b.wall.x, b.wall.z), 1.0 - exp(-14.0 * DT))


## One hand's worth to the side.
static func _sidle(b: Object, side: Vector3, by: float) -> void:
	var n: Vector3 = b.wall
	if (b.at() as Vector3).distance_to(under(b.edge, n)) > 0.12:
		return                         # still getting there: round one corner at a time
	var here := under(b.edge, n)
	# A wall in the way: an inner corner, if it has an edge as well.
	var blocked: Dictionary = b._ray(here + Vector3.UP * 1.5, here + Vector3.UP * 1.5 + side * (OFF + by + 0.2))
	if not blocked.is_empty():
		var l := ledge(b, here, side)
		if not l.is_empty() and absf((l.edge as Vector3).y - b.edge.y) < CATCH and (l.n as Vector3).dot(n) < 0.7:
			b.edge = l.edge
			b.wall = l.n
			b.way_t = -1.0
		return
	var next := ledge(b, here + side * (by + 0.16), -n)      # the leading hand needs a hold too
	if not next.is_empty():
		var mine := ledge(b, here + side * by, -n)
		if not mine.is_empty():
			b.edge = mine.edge
			b.wall = mine.n
		return
	# The end of it: round the outer corner.
	var from := here + side * 0.95 - n * (OFF + 0.32)
	var turn := ledge(b, from, -side, 1.2)
	if not turn.is_empty() and absf((turn.edge as Vector3).y - b.edge.y) < CATCH and b._ray(here + Vector3.UP * 1.2, here + Vector3.UP * 1.2 + side * 0.9).is_empty():
		b.edge = turn.edge
		b.wall = turn.n
		b.way_t = -1.0


static func _pull_up(b: Object) -> bool:
	var n: Vector3 = b.wall
	var on: Vector3 = b.edge - n * (b.RADIUS + 0.14) + Vector3.UP * 0.03
	var s := 0
	if not b._room(on, b.Stance.STAND):
		s = 1
		if not b._room(on, b.Stance.CROUCH):
			# A wall and nothing behind it: over, if that isn't into the void.
			on = b.edge - n * (b.RADIUS + 0.55) - Vector3.UP * 0.4
			if not b._room(on, b.Stance.CROUCH):
				return false
	b._go(b.edge + n * 0.16 + Vector3.UP * 0.06, on, 0.75, -n * 1.2, true)
	b._set_stance(s)
	return true


# ------------------------------------------------------------------------------------------------- run over, squeezed by
## Something low ahead of someone who keeps going: over it. `pushed`: s they have been walking into it.
static func run_over(b: Object, dir: Vector3, speed: float, sprint: bool, pushed: float) -> bool:
	if not sprint and pushed < PUSH:
		return false
	return b._over(dir, speed, false, CHEST)


## Is what lies ahead a gap for someone sideways? Returns where to be in it, or INF.
static func gap(b: Object, dir: Vector3) -> Vector3:
	var p: Vector3 = b.at()
	var tall: float = b.HEIGHT[b.stance]
	if b._fits(p + dir * 0.34, b.RADIUS - 0.03, tall):
		return Vector3.INF
	var side := dir.cross(Vector3.UP)
	for off: float in [0.0, 0.08, -0.08, 0.16, -0.16, 0.26, -0.26]:
		var at := p + side * off
		if b._fits(at + dir * 0.34, THIN, tall) and b._fits(at + dir * 0.62, THIN, tall):
			return at
	return Vector3.INF
