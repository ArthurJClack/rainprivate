extends RefCounted
## The shape of a post that was driven into: where every point of a straight thing went. A bend is 8 bytes, the same on every
## machine and in the save: which way it leans (in the thing's own space), how far its foot leans and how far everything
## above the bumper does, how high the bumper was, and how far it was twisted. Empty: straight.
##
## The lowest ZONE m curve, everything over it stays as it was made and goes along.

const SIZE := 8
const STEPS := 8
const STEP := 0.18                 # m
const ZONE := STEP * STEPS         # m
const FOOT := 0.30                 # m the foot curves over
const SOFT := 0.17                 # m either side of the bumper
const TURN := 10000.0              # steps a radian
const TWIST := 64.0                # steps a radian

## The middle line, worked out from the bytes: for each STEP where it is and how it is turned.
class Line:
	var at := PackedVector3Array()
	var turn: Array[Basis] = []


## way: along the ground, own space. foot, top: rad, how far it leans that way below and above the bumper.
static func pack(way: float, foot: float, top: float, high: float, twist: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	b.encode_u16(0, roundi(fposmod(way, TAU) / TAU * 65535.0))
	b.encode_s16(2, roundi(clampf(foot, -3.0, 3.0) * TURN))
	b.encode_s16(4, roundi(clampf(top, -3.0, 3.0) * TURN))
	b[6] = clampi(roundi(high * 100.0), 0, 255)
	b.encode_s8(7, clampi(roundi(twist * TWIST), -127, 127))
	return b


static func way(b: PackedByteArray) -> Vector3:
	var a := b.decode_u16(0) / 65535.0 * TAU
	return Vector3(cos(a), 0, sin(a))


static func foot(b: PackedByteArray) -> float:
	return b.decode_s16(2) / TURN if b.size() == SIZE else 0.0


## How far what is up there leans, rad, always positive.
static func lean(b: PackedByteArray) -> float:
	return absf(b.decode_s16(4) / TURN) if b.size() == SIZE else 0.0


static func high(b: PackedByteArray) -> float:
	return b[6] / 100.0


## m the bumper pushed it along the ground <-> how far the foot leans.
static func push_of(foot_: float, high_: float) -> float:
	return tan(minf(foot_, 1.54)) * maxf(high_ - FOOT * 0.5, 0.1)


static func foot_of(push: float, high_: float) -> float:
	return atan2(push, maxf(high_ - FOOT * 0.5, 0.1))


## sway: rad on top of it for whatever is up there, x and z: while it still swings.
static func line(b: PackedByteArray, sway: Vector2 = Vector2.ZERO) -> Line:
	var out := Line.new()
	var straight := b.size() != SIZE
	var dir := Vector3.RIGHT if straight else way(b)
	var axis := Vector3.UP.cross(dir)
	var f := foot(b)
	var t := 0.0 if straight else b.decode_s16(4) / TURN
	var h := 0.5 if straight else high(b)
	var tw := 0.0 if straight else b.decode_s8(7) / TWIST
	var at := Vector3.ZERO
	for n in STEPS + 1:
		var y := n * STEP
		out.at.append(at)
		out.turn.append(_turned(y, h, f, t, tw, axis, sway))
		at += _turned(y + STEP * 0.5, h, f, t, tw, axis, sway).y * STEP
	return out


static func _turned(y: float, h: float, f: float, t: float, tw: float, axis: Vector3, sway: Vector2) -> Basis:
	var a := lerpf(f * smoothstep(0.0, FOOT, y), t, smoothstep(h - SOFT, h + SOFT, y))
	var up := y / ZONE
	var out := Basis(axis, a) * Basis(Vector3.UP, tw * up)
	if sway != Vector2.ZERO:
		out = Basis(Vector3(sway.y, 0, -sway.x).normalized(), sway.length() * up) * out
	return out


## Where the point p of the straight thing is now, and how what is there is turned. Own space.
static func spot(l: Line, p: Vector3) -> Transform3D:
	if p.y <= 0.0:
		return Transform3D(Basis(), p)
	if p.y >= ZONE:
		return Transform3D(l.turn[STEPS], l.at[STEPS] + l.turn[STEPS] * Vector3(p.x, p.y - ZONE, p.z))
	var n := mini(int(p.y / STEP), STEPS - 1)
	var k := p.y / STEP - n
	var turn := l.turn[n].slerp(l.turn[n + 1], k)
	return Transform3D(turn, l.at[n].lerp(l.at[n + 1], k) + turn * Vector3(p.x, 0, p.z))


## Everything over the zone, in one.
static func upper(l: Line) -> Transform3D:
	return Transform3D(l.turn[STEPS], l.at[STEPS] - l.turn[STEPS].y * ZONE)


## A box standing on the ground (size, middle), as pieces that follow the bend: [[size, where], ...].
static func boxes(l: Line, size: Vector3, mid: Vector3) -> Array:
	var out: Array = []
	var low := mid.y - size.y * 0.5
	var top := mid.y + size.y * 0.5
	var cuts := [low]
	for y: float in [STEP * 2.0, STEP * 4.0, ZONE]:
		if y > low + 0.05 and y < top - 0.05:
			cuts.append(y)
	cuts.append(top)
	for n in cuts.size() - 1:
		var a := spot(l, Vector3(mid.x, cuts[n], mid.z))
		var b := spot(l, Vector3(mid.x, cuts[n + 1], mid.z))
		var along := b.origin - a.origin
		var y := along.normalized()
		var x := (b.basis.x - y * b.basis.x.dot(y)).normalized()
		out.append([Vector3(size.x, along.length(), size.z), Transform3D(Basis(x, y, x.cross(y)), (a.origin + b.origin) * 0.5)])
	return out
