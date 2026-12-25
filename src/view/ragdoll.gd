extends RefCounted
## A body that falls: fifteen points held together by bones, stepped 60 times a second. Points rather than rigid bodies
## with joints, because they can't be stretched apart or blow up, and a pose goes in and out of them directly.
##
## It only decides how someone lies. Where they are is the body's business (src/actors/body.gd, the host's word): the
## hips never get further than LEASH from it, so every screen agrees to within that.
## Everything here is in the space physics runs in.

const Reflex := preload("res://src/view/reflex.gd")
const Hull := preload("res://src/vehicles/hull.gd")
const Mesh_ := preload("res://src/view/person_mesh.gd")
const B := Mesh_.B
const DT := 1.0 / 60.0
enum P { HIPS, NECK, HEAD, SH_L, SH_R, EL_L, EL_R, WR_L, WR_R, HP_L, HP_R, KN_L, KN_R, AN_L, AN_R }
const COUNT := 15
const REST: Array[Vector3] = [Vector3(0, 0.95, 0), Vector3(0, 1.49, 0.01), Vector3(0, 1.69, 0), Vector3(-0.185, 1.42, 0), Vector3(0.185, 1.42, 0), Vector3(-0.2, 1.14, 0), Vector3(0.2, 1.14, 0),
	Vector3(-0.205, 0.88, 0), Vector3(0.205, 0.88, 0), Vector3(-0.095, 0.91, 0), Vector3(0.095, 0.91, 0), Vector3(-0.1, 0.49, 0), Vector3(0.1, 0.49, 0), Vector3(-0.1, 0.08, 0), Vector3(0.1, 0.08, 0)]
const THICK := [0.12, 0.10, 0.11, 0.09, 0.09, 0.055, 0.055, 0.045, 0.045, 0.10, 0.10, 0.065, 0.065, 0.06, 0.06]
## What holds: the trunk is braced crosswise, limbs are chains.
const STICKS := [[P.HIPS, P.NECK], [P.NECK, P.HEAD], [P.NECK, P.SH_L], [P.NECK, P.SH_R], [P.SH_L, P.SH_R], [P.HIPS, P.HP_L], [P.HIPS, P.HP_R], [P.HP_L, P.HP_R], [P.SH_L, P.HP_L], [P.SH_R, P.HP_R],
	[P.SH_L, P.HP_R], [P.SH_R, P.HP_L], [P.SH_L, P.EL_L], [P.SH_R, P.EL_R], [P.EL_L, P.WR_L], [P.EL_R, P.WR_R], [P.HP_L, P.KN_L], [P.HP_R, P.KN_R], [P.KN_L, P.AN_L], [P.KN_R, P.AN_R]]
## What may not come closer than this, m: knees and elbows don't fold flat, limbs don't sink into each other.
const APART := [[P.HP_L, P.AN_L, 0.34], [P.HP_R, P.AN_R, 0.34], [P.SH_L, P.WR_L, 0.2], [P.SH_R, P.WR_R, 0.2], [P.KN_L, P.KN_R, 0.14], [P.AN_L, P.AN_R, 0.12], [P.WR_L, P.HIPS, 0.2], [P.WR_R, P.HIPS, 0.2],
	[P.EL_L, P.HIPS, 0.24], [P.EL_R, P.HIPS, 0.24], [P.HEAD, P.SH_L, 0.26], [P.HEAD, P.SH_R, 0.26], [P.KN_L, P.NECK, 0.62], [P.KN_R, P.NECK, 0.62], [P.HEAD, P.HIPS, 0.55]]
const ROUNDS := 5
const FASTEST := 19.0              # m/s any point may go
const LEASH := 0.22
const GIVES := 1.22                # times its length a limb stretches before it lets go of what it hangs on
const TOPPLES := 0.6               # s
const TIPS := 11.0                 # m/s2 it tips them over with
const STILL := 0.035               # m/s
const SLEEP := 0.5                 # s of that
const LONGEST := 6.0               # s until it is left alone whatever it does (draped over an edge it can rock for ever)
const AWAKE_MOST := 24             # falling at once every step; with more, they take turns
const LOOK_EVERY := 3              # steps between looks for the ground under a point

static var hulls: Array = []        # the cars about, as src/vehicles/hull.gd boxes() gives them: src/view/people.gd
static var _long := PackedFloat32Array()
static var _a := PackedInt32Array()
static var _b := PackedInt32Array()

static var _busy := 0               # awake this frame, and the last
static var _busy_last := 0
static var _busy_at := -1

var p := PackedVector3Array()
var asleep := false
var age := 0.0
var alive := false                 # they do something about it: src/view/reflex.gd
var goes := Vector3.ZERO           # which way they were going when they lost their feet, 0 .. 1 how much: that is where the head ends up
var wound := -1                    # the zone that hurts, src/combat/targets.gd
var lying := 0.0                   # s the trunk has been on something
var own := 0.0                     # nobody flails like the next one
var held := Vector3.INF            # somebody has them under the arms: where those hands are
var stir := 0.0                    # s left of moving a little, long after they fell
var stirs := 0                     # what they do about it: src/view/reflex.gd
var _rests := 0.0
var _near: Array = []              # those of the hulls close enough to matter
var _was := PackedVector3Array()
var _wants := PackedVector3Array() # the pose it still tries to hold, in the trunk's space
var _ground := PackedVector3Array()# per point: normal of what is under it, zero = nothing
var _level := PackedFloat32Array() # and where that plane is
var _side := PackedVector3Array()  # per point: normal of what it is about to run into this step
var _sidel := PackedFloat32Array()
var _start := PackedVector3Array()
var _limp := PackedFloat32Array()
var _hold := 0.3                   # s it holds the pose
var _calm := 0.0
var _owed := 0.0
var _n := 0


## points: where everything is now. push: {point: m/s} on top of the common velocity.
func start(points: PackedVector3Array, velocity: Vector3, push: Dictionary, limp: Dictionary, hold: float, space: PhysicsDirectSpaceState3D = null) -> void:
	if _long.is_empty():
		for s: Array in STICKS:
			_a.append(s[0])
			_b.append(s[1])
			_long.append(REST[s[0]].distance_to(REST[s[1]]))
	p = points.duplicate()
	_was.resize(COUNT)
	_ground.resize(COUNT)
	_level.resize(COUNT)
	_wants.resize(COUNT)
	_limp.resize(COUNT)
	_side.resize(COUNT)
	_sidel.resize(COUNT)
	_hold = hold
	goes = (velocity * Vector3(1, 0, 1) / 4.0).limit_length(1.1) if Vector2(velocity.x, velocity.z).length() > 1.0 else Vector3.ZERO
	# A hand that was through a wall while they stood there comes back out.
	if space != null:
		for i in range(1, COUNT):
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p[0], p[i], 1))
			if not hit.is_empty():
				p[i] = (hit.position as Vector3).lerp(p[0], 0.1)
	var t := trunk()
	for i in COUNT:
		_was[i] = p[i] - (velocity + (push.get(i, Vector3.ZERO) as Vector3)) * DT
		_wants[i] = (p[i] - p[P.HIPS]) * t
		_limp[i] = float(limp.arms) if i >= P.EL_L and i <= P.WR_R else (float(limp.legs) if i >= P.KN_L else (float(limp.head) if i == P.HEAD else 0.0))
	age = 0.0
	lying = 0.0
	_calm = 0.0
	asleep = false


## The floating origin moved.
func shift(by: Vector3) -> void:
	for i in COUNT:
		p[i] += by
		_was[i] += by
		_level[i] += _ground[i].dot(by)


## root: the body's feet. Runs as many whole steps as the time takes.
func update(delta: float, space: PhysicsDirectSpaceState3D, root: Vector3) -> void:
	if held != Vector3.INF:
		asleep = false
		_calm = 0.0
		age = clampf(age, 0.5, 2.0)
	_near.clear()
	for h: Array in hulls:
		if (h[0] as Transform3D).origin.distance_squared_to(p[0]) < 36.0:
			_near.append(h)
			if asleep and (h[3] as Vector3).length_squared() > 1.0 and Hull.push_out([h], p[0], 0.5) != p[0]:
				asleep = false
				_calm = 0.0
				age = minf(age, 2.0)
	if asleep and alive:
		_rests += delta
		if _rests > 2.5 + 2.0 * absf(sin(own * 3.0 + stirs)):       # nobody who lives lies quite still
			_rests = 0.0
			stirs += 1
			stir = 1.3
			asleep = false
			_calm = 0.0
			age = 1.2
	if asleep:
		# Still where the body is? A lift, a car or the host may have moved it.
		if Vector2(p[0].x - root.x, p[0].z - root.z).length() > LEASH + 0.1 or absf(root.y - p[0].y) > 1.2:
			asleep = false
			_calm = 0.0
			age = minf(age, 2.0)
		return
	var now := Engine.get_process_frames()
	if now != _busy_at:
		_busy_at = now
		_busy_last = _busy
		_busy = 0
	_busy += 1
	if _busy_last > AWAKE_MOST and (now + get_instance_id()) % ceili(float(_busy_last) / AWAKE_MOST) != 0:
		_owed = minf(_owed + delta, DT * 3.0)
		return
	_owed = minf(_owed + delta, DT * 4.0)
	while _owed >= DT:
		_owed -= DT
		_step(space, root)


func _step(space: PhysicsDirectSpaceState3D, root: Vector3) -> void:
	_n += 1
	age += DT
	var fall := Vector3.DOWN * 15.0 * DT * DT
	var most := FASTEST * DT
	# Whatever still shivers after two seconds is only the solver.
	var keep := 0.992 if age < 2.0 else maxf(0.992 - (age - 2.0) * 0.12, 0.75)
	for i in COUNT:
		var v := ((p[i] - _was[i]) * keep).limit_length(most)
		_was[i] = p[i]
		p[i] += v + fall
		if (_n + i) % LOOK_EVERY == 0:
			_look(space, i)
	if clearance(P.HIPS) < 0.2 or clearance(P.NECK) < 0.2 or not _near.is_empty() and _on_car:
		lying += DT
	elif lying > 0.0 and clearance(P.HIPS) > 0.34:
		lying = 0.0
	if goes != Vector3.ZERO and age < TOPPLES and lying <= 0.0 and _near.is_empty():
		for i: int in [P.HEAD, P.NECK, P.SH_L, P.SH_R]:
			p[i] += goes * TIPS * DT * DT
		p[P.AN_L] += Vector3.UP * TIPS * goes.length() * DT * DT
		p[P.AN_R] += Vector3.UP * TIPS * goes.length() * DT * DT
	stir = maxf(stir - DT, 0.0)
	Reflex.act(self)
	_start = _was.duplicate()
	for i in COUNT:
		_ahead(space, i)
	if held != Vector3.INF:
		var across := trunk().x * Vector3(0.17, 0.0, 0.17)
		p[P.SH_L] += ((held - across - p[P.SH_L]) * 0.35).limit_length(0.07)
		p[P.SH_R] += ((held + across - p[P.SH_R]) * 0.35).limit_length(0.07)
	var power := 1.0 - age / _hold
	if power > 0.0:
		var t := trunk()
		for i in range(P.HEAD, COUNT):
			if _limp[i] > 0.0:
				p[i] = p[i].lerp(p[P.HIPS] + t * _wants[i], _limp[i] * power)
	for r in ROUNDS:
		for k in _long.size():
			var a := _a[k]
			var b := _b[k]
			var d := p[b] - p[a]
			var l := d.length()
			if l > 0.0001:
				d *= 0.5 * (l - _long[k]) / l
				p[a] += d
				p[b] -= d
		for i in COUNT:
			var g := _ground[i]
			if g != Vector3.ZERO:
				var deep := _level[i] + float(THICK[i]) - p[i].dot(g)
				if deep > 0.0:
					p[i] += g * minf(deep, 0.08)
			var w := _side[i]
			if w != Vector3.ZERO:
				var deep := _sidel[i] + float(THICK[i]) - p[i].dot(w)
				if deep > 0.0:
					p[i] += w * minf(deep, 0.08)
		if r % 2 == 0 and r < ROUNDS - 1:
			for s: Array in APART:
				var a: int = s[0]
				var b: int = s[1]
				var d := p[b] - p[a]
				var l := d.length()
				if l < float(s[2]) and l > 0.0001:
					d *= 0.5 * (l - float(s[2])) / l
					p[a] += d
					p[b] -= d
	_joints()
	if not _near.is_empty():
		_off_cars()
	else:
		rides = Vector3.ZERO
	# The body leads. A gentle pull, all points alike, so that nothing stretches.
	var off := Vector3(root.x - p[0].x, 0.0, root.z - p[0].z)
	if absf(root.y - p[0].y) > 1.2:
		off.y = root.y + 0.2 - p[0].y
	var far := off.length()
	if far > LEASH:
		# Left behind for good (it was moved, or a wall is in between): it goes there in one step. Else it is pulled.
		var jump := far > 1.6
		off *= (far - LEASH) / far
		if not jump:
			off = off.limit_length(0.05)
		for i in COUNT:
			p[i] += off
			_was[i] += off - (off.limit_length(0.004) if not jump else Vector3.ZERO)
			if jump:
				if p[i].y < root.y + 0.05:     # it fell where there was no street yet
					p[i].y = root.y + 0.05
					_was[i].y = p[i].y
				_start[i] = p[i]
				_side[i] = Vector3.ZERO
	var fastest := 0.0
	for i in COUNT:
		_sweep(space, i)
	_regain(space)
	for i in COUNT:
		var went := p[i] - _start[i]       # whatever put it right, nobody's hand is anywhere at once
		if went.length_squared() > most * most:
			p[i] = _start[i] + went.limit_length(most)
		fastest = maxf(fastest, p[i].distance_squared_to(_was[i]))
	_calm = _calm + DT if sqrt(fastest) < STILL * DT * (1.0 + maxf(age - 2.0, 0.0) * 5.0) + 0.0004 else 0.0
	asleep = _calm > SLEEP or age > LONGEST


var _on_car := false
var rides := Vector3.ZERO          # m/s of the car they lie on

## Sheet metal: they lie on it, slide along it and are taken along.
func _off_cars() -> void:
	_on_car = false
	rides = Vector3.ZERO
	for i in COUNT:
		var q := Hull.push_out(_near, p[i], float(THICK[i]))
		if q == p[i]:
			continue
		_on_car = true
		var with: Vector3 = _near[0][3]
		for h: Array in _near:
			if (h[0] as Transform3D).origin.distance_squared_to(q) < (_near[0][0] as Transform3D).origin.distance_squared_to(q):
				with = h[3]
		if i == P.HIPS or i == P.NECK:
			rides = with
		var v := (q - _was[i]).limit_length(FASTEST * DT)
		p[i] = q
		_was[i] = q - v.lerp(with * DT, 0.12)
		_start[i] = q                  # it was moved there, it didn't go there


## A hit on somebody who is down already. at: where, by: m/s it gives what is right there.
func poke(at: Vector3, by: Vector3, wide: float = 0.34) -> void:
	for i in COUNT:
		var k := 1.0 - p[i].distance_to(at) / wide
		if k > 0.0:
			_was[i] -= by * minf(k * 1.6, 1.0) * DT
	asleep = false
	_calm = 0.0
	age = minf(age, 2.0)


## m/s
func speed_of(i: int) -> Vector3:
	return (p[i] - _was[i]) / DT


## m from a point to the ground below it, 9 = none near.
func clearance(i: int) -> float:
	var g := _ground[i]
	return (p[i].dot(g) - _level[i]) / maxf(g.y, 0.2) if g != Vector3.ZERO else 9.0


## Knees bend one way and elbows the other.
func _joints() -> void:
	var t := trunk()
	for k in 2:
		for j: Array in [[P.HP_L + k, P.KN_L + k, P.AN_L + k, -t.z], [P.SH_L + k, P.EL_L + k, P.WR_L + k, t.z]]:
			var a := p[j[0]]
			var c := p[j[2]]
			var line := (c - a).normalized()
			var front: Vector3 = j[3]
			front = front - line * front.dot(line)
			if front.length() < 0.2:
				continue
			front = front.normalized()
			var out := (p[j[1]] - a).dot(front)
			if out < 0.0:
				p[j[1]] -= front * out * 0.6
				p[j[0]] += front * out * 0.2
				p[j[2]] += front * out * 0.2


func _look(space: PhysicsDirectSpaceState3D, i: int) -> void:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(_was[i] + Vector3.UP * 0.12, _was[i] + Vector3.DOWN * (float(THICK[i]) + (0.35 if i != P.NECK else 1.6)), 1 | 32))      # 32: what stands and lies about
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.2:
		_ground[i] = hit.normal
		_level[i] = (hit.position as Vector3).dot(hit.normal)
	else:
		_ground[i] = Vector3.ZERO


func _ahead(space: PhysicsDirectSpaceState3D, i: int) -> void:
	_side[i] = Vector3.ZERO
	var way := p[i] - _start[i]
	var far := way.length()
	if far > 0.004:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(_start[i], p[i] + way / far * float(THICK[i]), 1))
		if not hit.is_empty() and way.dot(hit.normal) < 0.0:
			_side[i] = hit.normal
			_sidel[i] = (hit.position as Vector3).dot(hit.normal)


## Nothing goes through anything: whatever pulled at it, a point stops at the surface.
func _sweep(space: PhysicsDirectSpaceState3D, i: int) -> void:
	var way := p[i] - _start[i]
	if way.length_squared() > 0.0000000001:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(_start[i], p[i] + way.normalized() * 0.01, 1))
		if not hit.is_empty() and way.dot(hit.normal) < 0.0:
			var n: Vector3 = hit.normal
			p[i] = (hit.position as Vector3) + n * 0.004
			_rub(i, n)
	var r := float(THICK[i]) + 0.004
	if _side[i] != Vector3.ZERO and _sidel[i] + r > p[i].dot(_side[i]):
		_rub(i, _side[i])
	if _ground[i] != Vector3.ZERO and _level[i] + r > p[i].dot(_ground[i]):
		_rub(i, _ground[i])


## A hand or a foot caught behind an edge comes back to its arm or leg, on the near side of whatever is in between.
func _regain(space: PhysicsDirectSpaceState3D) -> void:
	var gives := GIVES if lying < 1.0 else 1.1
	for k in _long.size():
		if k != 1 and k != 5 and k != 6 and k < 12:      # the trunk's own
			continue
		var a := p[_a[k]]
		var b := _b[k]
		var d := p[b] - a
		var l := d.length()
		if l < _long[k] * gives and (k > 6 or lying < 1.0 or l > _long[k] * 0.9 or l < 0.01):
			continue
		d = d.normalized() * _long[k]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + d, 1))
		if not hit.is_empty():             # along the face of it, then
			var n: Vector3 = hit.normal
			d = d - n * d.dot(n)
			d = (d.normalized() if d.length() > 0.02 else n) * _long[k] + n * 0.02
			hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + d, 1))
			if not hit.is_empty():
				d = ((hit.position as Vector3) - a) * 0.9
		var to := p[b].move_toward(a + d, 0.32)      # quick, but the eye can follow
		var v := (p[b] - _was[b]).limit_length(0.03)
		p[b] = to
		_was[b] = to - v
		_side[b] = Vector3.ZERO


## Cloth on wood and stone: slides a little, doesn't bounce.
func _rub(i: int, n: Vector3) -> void:
	var v := p[i] - _was[i]
	v -= n * v.dot(n)
	_was[i] = p[i] - v * 0.84


## The trunk's turn: x to its right, y toward the head, z out of its back.
func trunk() -> Basis:
	return _frame((p[P.SH_R] - p[P.SH_L]) + (p[P.HP_R] - p[P.HP_L]), p[P.NECK] - p[P.HIPS])


static func _frame(x: Vector3, y: Vector3) -> Basis:
	y = y.normalized() if y.length() > 0.001 else Vector3.UP
	x = x - y * x.dot(y)
	x = x.normalized() if x.length() > 0.001 else y.cross(Vector3.BACK).normalized()
	return Basis(x, y, x.cross(y))


## Fills in the turn of every bone.
func bones(g: Array[Basis]) -> void:
	var up := p[P.NECK] - p[P.HIPS]
	var h := _frame(p[P.HP_R] - p[P.HP_L], up)
	var c := _frame(p[P.SH_R] - p[P.SH_L], up)
	g[B.HIPS] = h
	g[B.SPINE] = h.slerp(c, 0.5)
	g[B.CHEST] = c
	g[B.HEAD] = _frame(c.x, p[P.HEAD] - p[P.NECK])
	g[B.NECK] = c.slerp(g[B.HEAD], 0.5)
	for k in 2:
		_limb(g, B.ARM_L + 3 * k, P.SH_L + k, P.EL_L + k, P.WR_L + k, c.z, -1.0)
		_limb(g, B.THIGH_L + 3 * k, P.HP_L + k, P.KN_L + k, P.AN_L + k, -h.z, 1.0)
		g[B.FOOT_L + 3 * k] = g[B.SHIN_L + 3 * k] * Basis(Vector3.RIGHT, -0.55)


func _limb(g: Array[Basis], first: int, a: int, b: int, c: int, bend: Vector3, front: float) -> void:
	var line := (p[c] - p[a]).normalized()
	var out := p[b] - p[a]
	out = bend * 0.15 + (out - line * out.dot(line)) * 3.0
	g[first] = _along(p[b] - p[a], out * front)
	g[first + 1] = _along(p[c] - p[b], out * front)
	g[first + 2] = g[first + 1]


## As in person.gd: a bone that hangs down at rest, along d, its front toward `front`.
static func _along(d: Vector3, front: Vector3) -> Basis:
	var y := -d.normalized()
	var z := -(front - y * front.dot(y))
	z = z.normalized() if z.length() > 0.001 else Vector3.BACK
	return Basis(y.cross(z), y, z)


## The most any bone is off its length, as a share of it.
func strain() -> float:
	var most := 0.0
	for k in STICKS.size():
		most = maxf(most, absf(p[STICKS[k][0]].distance_to(p[STICKS[k][1]]) / _long[k] - 1.0))
	return most


func on_back() -> bool:
	return trunk().z.y < 0.0
