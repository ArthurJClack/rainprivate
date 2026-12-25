extends RefCounted
## Losing one's feet. The same rules as body.gd: same state, same world, same command, same result. `b` is a
## src/actors/body.gd; what has to be remembered lives in it.
##
##   reel       shoved, punched, clipped: a few steps nobody meant to take. Leaning against it helps. A low thing behind the
##              knees, a wall at speed or an edge turns it into a fall
##   slide      lying on something steep, on the way down it
##   carried    lying on a car: over the hood and the roof, along with it, and off again (src/vehicles/hull.gd). USE held:
##              hanging on to it, for as long as the arms last
##   aboard     whoever lands on a car that drives goes flat on it

const Cmd := preload("res://src/actors/cmd.gd")
const Hull := preload("res://src/vehicles/hull.gd")
const DT := 1.0 / 60.0
const GIVE := 4.6                  # m/s2 at which the feet catch up with the rest
const LEAN := 8.0                  # m/s2 of fighting it
const KEEPS := 5.4                 # m/s nobody's feet keep up with
const CAUGHT := 1.6                # m/s from which they have it again
const THUD := 4.4                  # m/s into a wall that puts someone on the ground
const BUMP := 2.0                  # and that only knocks the air out of them
const TRIP := 1.7                  # m/s over something knee high
const SCOOPED := 0.9               # m: a hood that starts lower goes under whoever it hits
const STEEP := 0.955               # up of a floor that holds whoever lies on it (17 degrees)
const ROLLS := 0.7                 # m/s from which somebody goes on down a flight of stairs
const STAIRS := 2.7                # and how fast they end up
const DRAG := 6.5                  # m/s2 a car's sheet metal holds on with
const SPENT := 2.6                 # and for somebody whose arms gave out
const HOLDS := 7.5                 # and how much more hands do, with all their strength
const ARMS := 11.0                 # s that lasts
const TUGS := 0.9                 # and how much faster it goes for every m/s2 more
const MOVES := 2.0                 # m/s of a car worth holding on to
const OFF := 1.1                   # m/s toward the edge of a car that stands


## push: m/s. False: they weren't on their feet.
static func stagger(b: Object, push: Vector3, seconds: float) -> bool:
	if not b.mode in [b.Mode.GROUND, b.Mode.COVER, b.Mode.AIR, b.Mode.REEL]:
		return false
	var v: Vector3 = b.velocity + push * Vector3(1, 0, 1)
	if b.stance == b.Stance.PRONE:
		b.velocity = v.limit_length(2.0)
		return false
	if b.mode == b.Mode.AIR or Vector2(v.x, v.z).length() > KEEPS:
		b.fall(push + Vector3.UP * 0.6, 0.5 + seconds)
		return true
	b._set_stance(b.Stance.STAND)
	b._slim(false)
	b.mode = b.Mode.REEL
	b.velocity = Vector3(v.x, minf(b.velocity.y, 0.0), v.z)
	b.stun = maxf(b.stun, seconds)
	b._air = 0.0
	return true


static func reel(b: Object, wish: Vector3) -> void:
	var flat := Vector3(b.velocity.x, 0.0, b.velocity.z)
	var speed := flat.length()
	flat = (flat + wish * LEAN * DT).limit_length(maxf(speed, 1.4))
	flat = flat.move_toward(Vector3.ZERO, GIVE * b.grip * DT)
	speed = flat.length()
	var way := flat / speed if speed > 0.1 else Vector3.ZERO
	if speed > TRIP and _knee_high(b, way):
		b.fall(way * 1.4 + Vector3.UP * 1.0, 0.9)
		if not b.test_move(b.global_transform, Vector3.UP * 0.6):      # the legs stay, what is above the knees goes over
			b.position.y += 0.6
		return
	b.velocity = Vector3(flat.x, b.velocity.y - b.GRAVITY * DT, flat.z)
	b._step_up(flat)
	b.floor_snap_length = 0.3
	b.move_and_slide()
	b._really_falls()
	if b.is_on_wall():
		var n: Vector3 = b.get_wall_normal()
		n = Vector3(n.x, 0.0, n.z).normalized()
		var hard := -flat.dot(n)
		if hard > THUD:
			b.fall(n * 0.9, 1.0)
			return
		if hard > BUMP:
			b.velocity.x = n.x * 0.7
			b.velocity.z = n.z * 0.7
			b.stun = maxf(b.stun, 0.45)
	if b.is_on_floor():
		b._air = 0.0
		b.velocity.y = 0.0
	else:
		b._air += DT
		if b._air > 0.08:
			b.fall(Vector3.ZERO, 0.8)      # there was no more ground
			return
	if b.position.y < b.FLOAT + 0.1 + b.water():
		b._into_water()
	elif b.stun <= 0.0 and speed < CAUGHT:
		b.mode = b.Mode.GROUND


## Something that takes the legs away but not the rest.
static func _knee_high(b: Object, way: Vector3) -> bool:
	var p: Vector3 = b.at()
	var low: Dictionary = b._ray(p + Vector3.UP * 0.46, p + Vector3.UP * 0.46 + way * (b.RADIUS + 0.12))
	return not low.is_empty() and absf((low.normal as Vector3).y) < 0.5 and b._ray(p + Vector3.UP * 1.0, p + Vector3.UP * 1.0 + way * (b.RADIUS + 0.4)).is_empty()


## Hit by a car: what the bumper takes away is the legs. The rest of them is as high as a hood already, and with a low one
## the car goes on under them; a van's nose takes them along.
static func hit_by_car(b: Object, push: Vector3, seconds: float) -> void:
	var v := push.length()
	var nose: float = Hull.nose(Hull.here, b.at())
	var low := nose > 0.0 and nose < SCOOPED
	b.fall(push * (0.62 if low else 0.85) + Vector3.UP * minf(v * 0.2 if low else v * 0.12, 4.5), seconds)
	if low and not b.test_move(b.global_transform, Vector3.UP * 0.5):
		b.position.y += 0.5


## Lying on a slope: how fast after this step.
static func slide(b: Object, flat: Vector3) -> Vector3:
	var n: Vector3 = b.get_floor_normal()
	if n.y >= STEEP and flat.length() > ROLLS and _stairs(b, flat):
		return flat.move_toward(flat.normalized() * STAIRS, 3.0 * DT)
	if n.y >= STEEP:
		return flat.move_toward(Vector3.ZERO, 7.5 * DT)
	var down := Vector3(n.x, 0.0, n.z)
	return (flat + down * b.GRAVITY * DT).move_toward(Vector3.ZERO, 2.6 * DT)


## Does it go down in steps that way? Two in a row: one is a curb.
static func _stairs(b: Object, flat: Vector3) -> bool:
	var way := flat.normalized()
	var from: Vector3 = b.at() + Vector3.UP * 0.3
	var last: float = b.at().y
	for far: float in [0.45, 0.9]:
		var hit: Dictionary = b._ray(from + way * far, from + way * far + Vector3.DOWN * 1.4)
		if hit.is_empty():
			return false
		var y: float = (hit.position as Vector3).y
		if last - y < 0.09 or last - y > 0.5:
			return false
		last = y
	return true


## Before someone lying moves: what a car under or against them does. True: it carries them.
static func carried(b: Object) -> bool:
	var on: Dictionary = Hull.under(Hull.here, b.at(), 0.25 if b._held & Cmd.B.USE != 0 and b.health > 0.0 and not b.winded else 0.06)
	if on.is_empty():
		return false
	var car: Vector3 = on.vel
	var flat := Vector3(b.velocity.x, 0.0, b.velocity.z)
	var with := Vector3(car.x, 0.0, car.z)
	if on.has("out"):                  # flat against its side or its nose
		var out: Vector3 = on.out
		var into := (flat - with).dot(out)
		if into < 0.0:
			flat -= out * into
		flat += out * 0.4
		b.velocity = Vector3(flat.x, b.velocity.y, flat.z)
		return false
	var up: float = on.up
	if up < -0.06 and not hangs_on(b, car):
		return false
	if up > 0.0:
		# The hood comes at them like a ramp, and throws them the faster the more it does.
		b.position.y += minf(up, 9.0 * DT)
		b.velocity.y = maxf(b.velocity.y, clampf(up / DT * 0.22, 0.0, 3.6))
	elif b.velocity.y < 0.0:
		b.velocity.y = 0.0
	var hangs := hangs_on(b, car)
	if hangs:
		var tug := (with - flat).length() / DT      # m/s2 it pulls at them: holding on through that is what tires
		b.stamina = maxf(b.stamina - DT / ARMS * (1.0 + clampf(tug - 2.0, 0.0, 14.0) * TUGS), 0.0)
		b.winded = b.winded or b.stamina <= 0.0
		b._rest = 0.0
		if up <= 0.0:                  # arms pull them down to it over every bump
			b.velocity.y = car.y + up * 12.0
	if car.length() < 1.0 and b.health > 0.0:
		with += (on.side as Vector3) * OFF
	flat = flat.move_toward(with, ((DRAG if not b.winded or b.health <= 0.0 else SPENT) + (HOLDS * (0.35 + 0.65 * b.stamina) if hangs else 0.0)) * DT)
	b.velocity = Vector3(flat.x, b.velocity.y, flat.z)
	return true


## Hanging on to the car they lie on, which goes at `car`?
static func hangs_on(b: Object, car: Vector3) -> bool:
	return b.health > 0.0 and not b.winded and b._held & Cmd.B.USE != 0 and car.length() > MOVES


## Something under whoever lies there that they could hang on to: for the HUD.
static func could_hang(b: Object) -> bool:
	if b.mode != b.Mode.DOWN or b.health <= 0.0 or b.winded:
		return false
	var on: Dictionary = Hull.under(Hull.here, b.at(), 0.25)
	return on.has("up") and (on.vel as Vector3).length() > MOVES


## Feet on the ground after a step: is that ground a car on its way? Nobody stands on one.
static func aboard(b: Object) -> bool:
	for i: int in b.get_slide_collision_count():
		var c: KinematicCollision3D = b.get_slide_collision(i)
		var o := c.get_collider() as CollisionObject3D
		if o == null or o.collision_layer & 16 == 0 or c.get_normal().y < 0.5:
			continue
		var on: Dictionary = Hull.under(Hull.here, b.at() + Vector3.DOWN * 0.12)
		if on.has("up") and (on.vel as Vector3).length() > MOVES * 1.5:
			b.fall(Vector3.ZERO, 0.5)
			return true
	return false
