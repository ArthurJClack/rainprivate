extends RefCounted
## Posts that bend: lamps, traffic lights, stop signs, whatever has `bend` in data/props.json. Child of the rules in props.gd.
##
## A car never touches the body of a standing post. Here the post is a spring at the height of the bumper that gives way for
## good once it is pushed too hard: the bumper takes it along, the way the car goes, and it holds the car with as much force
## as it takes to bend it. The shape only depends on where the car got to, so every machine that sees the car sees the same
## post; the force is for whoever works out the car. Hit harder than `hold` it comes off its bolts, with a kink.

const Props := preload("res://src/props/props.gd")
const Bend := preload("res://src/props/bend.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const GIVES := 0.03                # m it springs back
const FLAT := 1.2                  # rad: cars go over it
const DARK := 0.6                  # rad: the wires are out
const LET_GO := 0.12               # s without a car: that was it
const PASS := 1.0                  # s after which a car can hit the wooden pole it broke
const SNAP := 1.4                  # m of holding on, that is what coming off costs the car
const GATHER := 0.12               # s of holding a car that make one blow, as in src/vehicles/bodywork.gd
const SHOULDER := 0.25             # m over the bumper the kink ends
const SWING := {"stiff": 17.0, "calm": 2.4}      # rad/s for something 2.5 m tall, 1/s

class Touch:
	var push := Vector2.ZERO       # m, own space of the post: where the bumper has it by now
	var from := Vector2.ZERO       # and where it was when this began
	var walls: Array = []          # [m up the post, m from there to a wall that way], and
	var looked := false
	var room_way := Vector2.ZERO
	var high := 0.5
	var twist := 0.0
	var since := 0.0               # s since a car was there
	var quiet := 0.0               # s since it gave way
	var told := false              # and that was the last of it
	var gather := 0.0
	var n := Vector2.ZERO          # the way it was pushed last
	var car := 0
	var dv := Vector3.ZERO         # what it took off the car, the car's own space
	var at := Vector3.ZERO         # where on the car
	var rang := false

var props: Props
var touches: Dictionary = {}       # number -> Touch
var sways: Dictionary = {}         # number -> [lean Vector2, speed Vector2, rad]
var _lines: Dictionary = {}        # number -> [bytes, Line]


func setup(p_props: Props) -> void:
	props = p_props


static func can(row: Dictionary) -> bool:
	return row.has("bend")


## A car is about to touch it, or does.
func lean_on(l: Props.Live, r: Cars.Row, dt: float) -> void:
	var foot := props.place(l.i)
	var car := r.xf()
	var s: Dictionary = Models.row(r.model).shape
	# Too close for the real thing: from here on it is only a spring.
	if not l.apart.has(r.id):
		l.apart[r.id] = true
		l.body.add_collision_exception_with(r.car)
	var t: Touch = touches.get(l.i)
	var bent: PackedByteArray = props.bent(l.i)
	if t == null:
		t = Touch.new()
		t.high = clampf(r.at.y + (r.car.body_box().position.y as float) + 0.28 - foot.origin.y, 0.35, 0.85)
		if bent.size() == Bend.SIZE:
			t.high = maxf(Bend.high(bent), 0.3)
			var w := Bend.way(bent)
			t.push = Vector2(w.x, w.z) * Bend.push_of(Bend.foot(bent), t.high)
			t.twist = bent.decode_s8(7) / Bend.TWIST
		t.from = t.push
	var most := deg_to_rad(float(l.row.bend.most))
	var lies := Bend.foot_of(t.push.length(), t.high)
	var down: bool = l.row.bend.has("flat")
	if down and lies >= (most - 0.06 if touches.has(l.i) else FLAT):
		return                         # flat on the ground: they drive over it
	# The post at the height of the bumper, seen from the car.
	var at := foot * Vector3(t.push.x, t.high, t.push.y)
	var p := car.affine_inverse() * at
	if absf(p.y) > 1.6 or car.basis.y.y < 0.3:
		return
	var half := float(s.width) * 0.5 + l.thick
	var nose := float(s.nose) - l.thick
	var back := float(s.back) + l.thick
	if r.shape != null:                # as long as it is by now
		nose += maxf((r.shape.moved(Vector3(clampf(p.x, -half, half), 0.1, float(s.nose))) as Vector3).z, 0.0)
	if absf(p.x) >= half or p.z <= nose or p.z >= back:
		return
	# Out of the car the way it goes: through the nose, a side or the back.
	var v := r.vel
	if r.car != null and props.cars.ours(r):
		v = r.car.linear_velocity + r.car.angular_velocity.cross(car.basis * p)
	var go := car.basis.inverse() * v
	var u := Vector2(go.x, go.z)
	if u.length() < 0.3 and t.n != Vector2.ZERO:
		var back_n := car.basis.inverse() * (foot.basis * Vector3(t.n.x, 0, t.n.y))
		u = Vector2(back_n.x, back_n.z)
	var gaps := [half - p.x, p.x + half, back - p.z, p.z - nose]
	var faces := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
	var out := -1
	var least := INF
	for k in 4:
		var toward := u.normalized().dot(faces[k])
		var far := float(gaps[k]) / toward if toward > 0.01 else INF
		if u.length() < 0.05:
			far = gaps[k]
		if far < least:
			least = far
			out = k
	if out < 0:
		return
	var deep := float(gaps[out])
	var face := car.basis * Vector3((faces[out] as Vector2).x, 0, (faces[out] as Vector2).y)
	face.y = 0.0
	face = face.normalized()
	var own := foot.basis.inverse() * face
	var n := Vector2(own.x, own.z).normalized()
	if not touches.has(l.i):
		touches[l.i] = t
	t.since = 0.0
	t.n = n
	t.car = r.id
	var strong := float(l.row.bend.kn) * 1000.0
	var force := strong * minf(deep / GIVES, 1.0) * (cos(lies) if down else 1.0)
	if deep > GIVES:
		t.push += n * (deep - GIVES)
		var longest := Bend.push_of(most, t.high)
		if t.push.length() > longest:
			t.push = t.push.normalized() * longest
			if not down:               # too thick to lie down: off it comes
				props.loosen(l.i, v)
				return
		if out == 3 or out == 2:       # it slides round the corner and turns
			t.twist = clampf(p.x / half, -1.0, 1.0) * (-1.0 if out == 3 else 1.0) * 0.4 * minf(t.push.length() / 0.6, 1.0)
		_shape(l, t, n, most)
		t.quiet = 0.0
		t.told = false
	if not props.cars.ours(r):
		return
	var into := v.dot(face)
	if into <= 0.0:
		return
	var arm := car.basis * p - car.basis * r.car.center_of_mass
	var turn := car.basis.inverse() * arm.cross(face)
	var give: float = 1.0 / r.car.mass + turn.y * turn.y / maxf(r.car.inertia.y, 1.0)
	var j := minf(force * dt, into / give)
	r.car.wake()
	# Level with the middle: a bumper folds, it doesn't dive under.
	r.car.apply_impulse(face * -j, car.basis * r.car.center_of_mass + arm * Vector3(1, 0, 1))
	t.dv += car.basis.inverse() * (face * -j) * give
	t.at = p
	if not t.rang and deep > GIVES:
		t.rang = true
		props.knocked.emit(l.i, clampf(v.length(), 2.0, 9.0), at)


## Its new shape, from where the bumper has it.
func _shape(l: Props.Live, t: Touch, n: Vector2, most: float) -> void:
	var push := t.push.length()
	if push < 0.004:
		return
	var way := t.push / push
	if not t.looked or way.dot(t.room_way) < 0.97:
		t.looked = true
		t.walls = _walls(l, way)
		t.room_way = way
	var foot := minf(Bend.foot_of(push, t.high), most)
	var top := foot * (1.0 - float(l.row.bend.kink))
	for w: Array in t.walls:           # it leans on what is behind it
		var from := push * (t.high + SHOULDER) / t.high
		top = minf(top, asin(clampf((float(w[1]) - 0.2 - from) / maxf(float(w[0]) - t.high - SHOULDER, 0.5), -0.5, 1.0)))
	if l.row.bend.has("face"):
		t.twist = _flat(way, t.twist) * smoothstep(0.35, 1.2, foot)
	props.bend_to(l, Bend.pack(atan2(way.y, way.x), foot, top, t.high, t.twist))
	# What is up there stays behind for a moment.
	var s: Array = sways.get_or_add(l.i, [Vector2.ZERO, Vector2.ZERO])
	s[1] = ((s[1] as Vector2) - n * 0.35).limit_length(2.0)


## How far a plate across z has to turn so that it lies on its face or its back, whichever is nearer.
static func _flat(way: Vector2, was: float) -> float:
	var a := wrapf(atan2(way.x, way.y), -PI * 0.5, PI * 0.5)
	if absf(a) > 1.3 and a * was < 0.0:      # almost edge on: not one way now and the other the next moment
		a += PI if a < 0.0 else -PI
	return a


## What stands in its way if it falls this way (own space).
func _walls(l: Props.Live, way: Vector2) -> Array:
	var out: Array = []
	var space := l.body.get_world_3d().direct_space_state
	var xf := l.body.transform
	var dir := xf.basis * Vector3(way.x, 0, way.y)
	for k: float in [0.45, 0.7, 1.0]:
		var h := l.tall * k
		if h < 1.0:
			continue
		var from := xf * Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * h, 1, [l.body.get_rid()])
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			out.append([h, from.distance_to(hit.position)])
	return out


## The kink of one that was torn off, going v (world): the middle went first, what was over it stayed behind.
func kinked(l: Props.Live, v: Vector3) -> PackedByteArray:
	var own := l.body.basis.inverse() * v
	if Vector2(own.x, own.z).length() < 1.0:
		return props.bent(l.i)
	var hard := clampf(Vector2(own.x, own.z).length() / 30.0, 0.0, 1.0)
	return Bend.pack(atan2(own.z, own.x), 0.0, -lerpf(0.25, 0.95, hard), 0.5, 0.0)


## Wood doesn't kink, it breaks: straight again, but from where it was pushed to.
func broken_off(l: Props.Live) -> void:
	var b := l.bent
	if b.size() != Bend.SIZE:
		return
	var way := l.body.basis * Bend.way(b)
	var xf := l.body.transform
	xf.origin += way * Bend.push_of(Bend.foot(b), Bend.high(b))
	xf.basis = Basis(Vector3.UP.cross(way).normalized(), Bend.lean(b)) * xf.basis
	l.body.transform = xf
	props.bend_to(l, PackedByteArray())
	props._reshape(l)


## The foot goes with the car, the wires hold the top back for a moment: it comes down toward where the car came from. v: world.
func fell(l: Props.Live, v: Vector3) -> void:
	var dir := Vector3(v.x, 0, v.z)
	if dir.length() < 0.2:
		dir = l.body.basis.x
	var fast := clampf(dir.length() * 0.3, 1.8, 5.0)
	dir = dir.normalized()
	l.body.linear_velocity = dir * fast * 0.5
	l.body.angular_velocity = dir.cross(Vector3.UP) * fast / l.tall
	l.quiet = 3
	l.was = l.body.linear_velocity
	l.body.continuous_cd = true         # its top comes down fast
	var body := l.body                 # the cars it let through can bump into it again
	var cars: Array = l.apart.keys()
	props.get_tree().create_timer(PASS, false, true).timeout.connect(func() -> void:
		if not is_instance_valid(body):
			return
		for id: int in cars:
			var r: Cars.Row = props.cars.rows.get(id)
			if r != null and r.car != null:
				body.remove_collision_exception_with(r.car)
				l.apart.erase(id))


## A push that doesn't come from a car, N s: air, a bat, a bullet. bends: enough of it does more than shake it.
func nudge(l: Props.Live, push: Vector3, bends: bool) -> void:
	var own := l.body.basis.inverse() * push
	var flat := Vector2(own.x, own.z)
	if flat.length() < 0.1:
		return
	var s: Array = sways.get_or_add(l.i, [Vector2.ZERO, Vector2.ZERO])
	s[1] = ((s[1] as Vector2) + flat / (float(l.row.mass) * l.tall)).limit_length(2.0)
	var energy := flat.length_squared() / (2.0 * float(l.row.mass))
	if not bends or energy < 60.0:
		return
	var t := Touch.new()
	var was: PackedByteArray = props.bent(l.i)
	if was.size() == Bend.SIZE:
		t.high = maxf(Bend.high(was), 0.3)
		var w := Bend.way(was)
		t.push = Vector2(w.x, w.z) * Bend.push_of(Bend.foot(was), t.high)
	var most := deg_to_rad(float(l.row.bend.most))
	t.push = (t.push + flat.normalized() * energy / (float(l.row.bend.kn) * 1000.0)).limit_length(Bend.push_of(most, t.high))
	_shape(l, t, flat.normalized(), most)
	props.settled(l)


## It is about to come off under this car: what that costs, and the dent. Before they touch.
func snap(l: Props.Live, r: Cars.Row) -> void:
	if not props.cars.ours(r) or r.vel.length() < 2.0:
		return
	var car := r.xf()
	var kn := float(l.row.bend.kn)
	var v := r.vel.length()
	var slower := v - sqrt(maxf(v * v - 2.0 * kn * 1000.0 * SNAP / r.car.mass, v * v * 0.1))
	var own := car.basis.inverse() * (r.vel / v * -slower)
	r.car.wake()
	r.car.apply_central_impulse(r.vel / v * -slower * r.car.mass)
	r.car.gave(own)
	var s: Dictionary = Models.row(r.model).shape
	var p := car.affine_inverse() * (props.place(l.i) * Vector3(0, 0.5, 0))
	p = Vector3(clampf(p.x, float(s.width) * -0.5, float(s.width) * 0.5), p.y, clampf(p.z, float(s.nose), float(s.back)))
	# However fast it goes: something this thick leaves its mark.
	props.cars.bodywork.pressed(r, own.normalized() * maxf(slower, minf(kn / 12.0, 4.0)), p)


func step(dt: float) -> void:
	for i: int in touches.keys():
		var t: Touch = touches[i]
		var l: Props.Live = props.live.get(i)
		t.since += dt
		t.quiet += dt
		t.gather = t.gather + dt if t.dv != Vector3.ZERO else 0.0
		if t.gather > GATHER or t.since > LET_GO:
			_felt(t)
			t.dv = Vector3.ZERO
		if t.quiet > LET_GO and not t.told:
			t.told = true
			if l != null and t.push.distance_to(t.from) > 0.004:
				var most := deg_to_rad(float(l.row.bend.most))
				if l.row.bend.has("flat") and Bend.foot_of(t.push.length(), t.high) > FLAT:      # the belly presses it down the rest of the way
					t.push = t.push.normalized() * Bend.push_of(most, t.high)
					_shape(l, t, t.n, most)
				t.from = t.push
				props.settled(l)
		elif not t.told:
			props.stirring[i] = true
		if t.since > LET_GO:
			touches.erase(i)
	for i: int in sways.keys():
		var s: Array = sways[i]
		var l: Props.Live = props.live.get(i)
		if l == null or props.flags(i) & Props.F.LOOSE != 0:
			sways.erase(i)
			continue
		var w := float(SWING.stiff) * sqrt(2.5 / maxf(l.tall, 1.0))
		s[1] = (s[1] as Vector2) * exp(-float(SWING.calm) * dt) - (s[0] as Vector2) * w * w * dt
		props.stirring[i] = true
		s[0] = ((s[0] as Vector2) + (s[1] as Vector2) * dt).limit_length(0.35)
		if (s[0] as Vector2).length() < 0.002 and (s[1] as Vector2).length() < 0.02:
			sways.erase(i)
			props.changed.emit(i)


## The car hears of it once, as of any crash.
func _felt(t: Touch) -> void:
	var r: Cars.Row = props.cars.rows.get(t.car)
	if r == null or r.car == null or not props.cars.ours(r) or t.dv.length() < 1.0:
		return
	r.car.gave(t.dv)
	props.cars.bodywork.pressed(r, t.dv, t.at)


## The middle line of this one as it is now, or null while it is straight.
func line(i: int) -> Bend.Line:
	var b: PackedByteArray = props.bent(i)
	if sways.has(i):
		return Bend.line(b, sways[i][0])
	if b.is_empty():
		_lines.erase(i)
		return null
	var had: Array = _lines.get(i, [])
	if had.is_empty() or had[0] != b:
		had = [b, Bend.line(b)]
		_lines[i] = had
	return had[1]


func forget(i: int) -> void:
	touches.erase(i)
	sways.erase(i)
	_lines.erase(i)
