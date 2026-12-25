extends RefCounted
## What somebody who falls does about it: a ragdoll (src/view/ragdoll.gd) gets nudged, point by point, toward where its
## owner wants a hand or a knee. Never strongly enough to hold anyone up. The dead do nothing; the dying a little.
##
##   flail    in the air: arms go round, legs run on nothing
##   brace    the ground comes closer: hands first, chin on the chest if it comes from behind
##   cling    on a car that drives: arms spread over the sheet metal, belly down
##   curl     tumbling along: arms over the head, knees up
##   clutch   lying there: a hand on what hurts
##   stir     lying there for longer: a knee comes up, the head, a hand reaches out, half a roll to the side

const FLAIL := 0.15                # share of the way a point goes in a step
const BRACE := 0.17
const CURL := 0.09
const CLUTCH := 0.07
const CLING := 0.16
const DYING := 2.6                 # s until the hand lets go

## Where it hurts, by zone: [point, and one more to hold between] of Ragdoll.P
const WHERE := {0: [2, 1], 1: [1, 0], 2: [0, 1], 3: [5, 3], 4: [6, 4], 5: [11, 9], 6: [12, 10]}


## d: the ragdoll. Before its bones are put right.
static func act(d: RefCounted) -> void:
	var life := 1.0 if d.alive else clampf(1.0 - d.age / DYING, 0.0, 1.0) * 0.6
	if life <= 0.0 or d.strain() > 0.2:    # caught on something: first that comes loose
		return
	var P: Dictionary = d.P
	var p: PackedVector3Array = d.p
	var t: Basis = d.trunk()
	var hips: Vector3 = p[P.HIPS]
	var v: Vector3 = d.speed_of(P.HIPS)
	var clear: float = d.clearance(P.NECK)
	if d.alive and d.rides.length() > 2.0:
		_cling(d, p, t, CLING)
		return
	if d.lying < 0.08 and clear > 0.75:
		if d.age > 0.12 and (v.y < -1.0 or clear > 1.9):
			_flail(d, p, t, FLAIL * life)
		return
	if d.lying < 0.12 and v.length() > 0.6:
		_brace(d, p, t, v, clear, BRACE * life)
		return
	var flat := Vector2(v.x, v.z).length()
	if flat > 2.2 and d.alive:
		_curl(d, p, t, CURL * smoothstep(2.2, 5.0, flat))
	elif d.stir > 0.0 and flat < 1.2:
		_stir(d, p, t, 0.05 * sin(d.stir / 1.3 * PI))
		if d.wound > 0:
			_clutch(d, p, t, CLUTCH * 0.6)
	elif d.wound >= 0 and flat < 1.2:
		_clutch(d, p, t, CLUTCH * life * smoothstep(0.1, 0.5, d.lying))


static func _go(d: RefCounted, i: int, to: Vector3, k: float) -> void:
	var by: Vector3 = (to - d.p[i]) * k
	d.p[i] += by.limit_length(0.05)


static func _flail(d: RefCounted, p: PackedVector3Array, t: Basis, k: float) -> void:
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var a: float = d.age * 11.0 + side * 2.4 + d.own
		_go(d, d.P.WR_L + side, p[d.P.SH_L + side] + t * Vector3(s * 0.30, 0.10 + 0.36 * sin(a), -0.12 + 0.34 * cos(a)), k)
		var b: float = d.age * 8.0 + side * PI + d.own
		_go(d, d.P.KN_L + side, p[d.P.HP_L + side] + t * Vector3(s * 0.05, -0.33, -0.18 - 0.22 * sin(b)), k * 0.8)
		_go(d, d.P.AN_L + side, p[d.P.HP_L + side] + t * Vector3(s * 0.06, -0.66, 0.06 - 0.28 * cos(b)), k * 0.6)


static func _brace(d: RefCounted, p: PackedVector3Array, t: Basis, v: Vector3, clear: float, k: float) -> void:
	var neck := p[d.P.NECK]
	var floor_ := neck.y - clear
	var way := Vector3(v.x, 0.0, v.z).limit_length(1.0)
	var face_down := -t.z.y < -0.1
	for side in 2:
		var sh := p[d.P.SH_L + side]
		var out := (sh - neck) * Vector3(1, 0, 1)
		var to := Vector3(sh.x, floor_ + 0.06, sh.z) + out * 0.5 + way * 0.22
		if sh.distance_to(to) < 0.62 or clear < 0.6:
			_go(d, d.P.WR_L + side, to, k)
	if not face_down:                  # on the back: the head stays off the ground
		_go(d, d.P.HEAD, neck + t * Vector3(0, 0.15, -0.15), k)


## Belly to the metal, hands and feet apart. up: out of the car.
static func _cling(d: RefCounted, p: PackedVector3Array, t: Basis, k: float) -> void:
	var up := Vector3.UP
	var ahead := (t.y - up * t.y.dot(up)).normalized()
	var right := ahead.cross(up)
	var neck := p[d.P.NECK]
	var hips := p[d.P.HIPS]
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		_go(d, d.P.SH_L + side, neck + right * s * 0.185 - ahead * 0.07, k * 0.7)
		_go(d, d.P.HP_L + side, hips + right * s * 0.095, k * 0.7)
		_go(d, d.P.WR_L + side, neck + right * s * 0.42 + ahead * 0.3 - up * 0.1, k)
		_go(d, d.P.KN_L + side, hips + right * s * 0.3 - ahead * 0.28 - up * 0.04, k * 0.6)
		_go(d, d.P.AN_L + side, hips + right * s * (0.3 + 0.05 * sin(d.age * 5.0 + side * 2.0)) - ahead * 0.68, k * 0.6)
	_go(d, d.P.HEAD, neck + ahead * 0.16 + up * 0.09, k)


static func _curl(d: RefCounted, p: PackedVector3Array, t: Basis, k: float) -> void:
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		_go(d, d.P.WR_L + side, p[d.P.HEAD] + t * Vector3(s * 0.12, 0.02, -0.12), k)
		_go(d, d.P.KN_L + side, p[d.P.HIPS] + t * Vector3(s * 0.12, 0.10, -0.36), k)
	_go(d, d.P.HEAD, p[d.P.NECK] + t * Vector3(0, 0.16, -0.13), k)


static func _stir(d: RefCounted, p: PackedVector3Array, t: Basis, k: float) -> void:
	var what: int = (d.stirs + int(d.own * 7.0)) % 4
	var side: int = (d.stirs / 4 + int(d.own * 3.0)) % 2
	var s := -1.0 if side == 0 else 1.0
	match what:
		0: _go(d, d.P.KN_L + side, p[d.P.HP_L + side] + t * Vector3(s * 0.06, -0.1, -0.4) + Vector3.UP * 0.08, k * 1.6)
		1: _go(d, d.P.HEAD, p[d.P.NECK] + t * Vector3(0.05 * s, 0.17, 0.0) + Vector3.UP * 0.16, k * 1.8)
		2: _go(d, d.P.WR_L + side, p[d.P.SH_L + side] + t * Vector3(s * 0.28, 0.42, 0.0) + Vector3.UP * 0.12, k * 1.4)
		3:                                 # over the other shoulder, and back
			_go(d, d.P.SH_L + side, p[d.P.NECK] + Vector3.UP * 0.16 + t.x * s * 0.08, k)
			_go(d, d.P.HP_L + side, p[d.P.HIPS] + Vector3.UP * 0.12, k)


static func _clutch(d: RefCounted, p: PackedVector3Array, t: Basis, k: float) -> void:
	var w: Array = WHERE[d.wound]
	var a := p[w[0]]
	var b := p[w[1]]
	var at := a.lerp(b, 0.35) - t.z * 0.13
	var near := 0
	if p[d.P.SH_R].distance_squared_to(at) < p[d.P.SH_L].distance_squared_to(at):
		near = 1
	if d.wound == 3:                   # an arm is held with the other one
		near = 1
	elif d.wound == 4:
		near = 0
	_go(d, d.P.WR_L + near, at, k)
	if d.wound == 1 or d.wound == 2:
		_go(d, d.P.WR_L + 1 - near, at + t.x * (0.08 if near == 0 else -0.08), k * 0.7)
	if d.age < 2.5 and (d.wound == 2 or d.wound == 5 or d.wound == 6):  # drawn up, then it stays as it lies
		for side in 2:
			if d.wound == 2 or side == d.wound - 5:
				_go(d, d.P.KN_L + side, p[d.P.HIPS] + t * Vector3(-0.1 if side == 0 else 0.1, 0.02, -0.38), k * 0.5)
	if d.alive and d.age < 4.0:        # and nobody lies quite still with that
		_go(d, d.P.HEAD, p[d.P.NECK] + t * Vector3(0.07 * sin(d.age * 2.3 + d.own), 0.18, -0.05), k * 0.6)
