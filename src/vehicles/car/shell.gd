extends RefCounted
## The body shell against the ground: what the car does once it's down on its belly, side or roof.
##
## A rigid box against a triangle mesh gets three things wrong that a real car never does, and this
## puts each one right once a tick, from the shell's own contacts (at most max_contacts_reported):
##   * friction by face - the belly slides (or digs) as before, but a side or roof on the ground is
##     sheet metal on the surface it is actually lying on, not a floorpan skating at 0.06;
##   * no launches - static ground can only take energy away. When it hands the car energy (a
##     depenetration push after a corner went in deep), the excess is taken back off the outward
##     speed, then the spin. Trips and barrel rolls only trade speed for spin and height, so they
##     never trigger it;
##   * no sinking - if the car's center ever ends up under the ground's surface (a corner tunnelled
##     during a fast roll), it is lifted back out on top.
## Plus a sanity cap on spin (2 rev/s; real rollovers do 1-2). O(contacts) a tick, one short ray
## while the shell is down or the car is in the air, same code at 60 Hz lite.

## Friction of the shell's panels (side, roof, bumpers) on a surface: sheet metal and glass on the
## base, plus what loose material piles up against it. Accident reconstruction numbers for a car
## sliding on its roof or side: ~0.3-0.5 on asphalt, more on gravel and dirt, little on snow and ice.
const Surfaces := preload("res://src/world/surfaces.gd")
const Under := preload("res://src/world/underfoot.gd")
## Belly: smooth ground lets it slide and spark, loose ground digs in.
const BELLY_SLIDE := 0.06
const BELLY_DIG := 0.55
const PANEL_MU := 0.42          # on a surface with grip 1.0 (dry tarmac)
const PANEL_DIG := 0.22         # ... plus this much on a full loose layer (gravel, dirt, mud)
const PANEL_MIN := 0.08
const PANEL_MAX := 0.7
const PANEL_WET := 0.85         # wet: the metal slides further
## How much of a contact is "belly": by the normal's up component in car space. At or above
## BELLY_UP it's the floorpan (incl. the ramped ends under a nose dive or a nose-first landing); at
## or below PANEL_UP it's a side, the roof or a bumper face.
const BELLY_UP := 0.55
const PANEL_UP := 0.2

## Launch guard: energy the ground may give the car in one tick before it's taken back (J/kg). Jolt's
## position correction nudges a resting body by millimeters; a real launch is meters a second.
const GAIN_OK := 0.35
const SPIN_MAX := 12.5          # rad/s, ~2 rev/s

## Sink check: how far above the center the ground's surface may be found (a bridge deck is always
## much higher), and how far below it the ground must be missing for the car to count as under it.
const SINK_UP := 1.6
const SINK_DOWN := 3.0
const SINK_EVERY := 8           # ticks between checks while all is well

## Off: no launch guard, spin cap or sink rescue (friction by face stays). For comparing in
## src/tools/body_test (SBR_NOGUARD=1).
static var guards := true

var car: RigidBody3D
var panel := 0.0               # 0 belly .. 1 side / roof: what's on the ground (last tick)
var touching := false          # the shell is on drivable ground
var guard_hits := 0            # times the launch guard took energy back (tests read these)
var rescues := 0               # times the car was lifted out from under the ground
var _e_prev := 0.0
var _e_ok := false
var _tick := 0
var _ray := PhysicsRayQueryParameters3D.new()


func _init(c: RigidBody3D) -> void:
	car = c
	_ray.collision_mask = 1
	_ray.exclude = [c.get_rid()]


## After a teleport / reset: nothing to compare the next tick's energy with.
func reset() -> void:
	_e_ok = false
	panel = 0.0
	touching = false


## Mechanical energy per kg: motion, spin and height of the center of mass.
func _energy(st: PhysicsDirectBodyState3D, com: Vector3) -> float:
	var b := st.transform.basis
	var wl := b.inverse() * st.angular_velocity
	var ii: Vector3 = car.inertia
	var rot := 0.5 * (wl.x * wl.x * ii.x + wl.y * wl.y * ii.y + wl.z * wl.z * ii.z) / car.mass
	return 0.5 * st.linear_velocity.length_squared() + rot + 9.81 * com.y


## Once a tick, at the top of Car._physics_process (the contacts are the last step's). wheels_on:
## how many wheels had ground under them last tick. Returns the shell friction to use. Corrections
## go through the car's own velocity / transform setters, so everything after this in the tick (and
## the crash judging, which compares with last tick's velocity) sees them.
func tick(st: PhysicsDirectBodyState3D, wheels_on: int, wetness: float, wheel_surface: String) -> float:
	var b := st.transform.basis
	var binv := b.inverse()
	var n_sum := Vector3.ZERO
	var mu_sum := 0.0
	var p_sum := 0.0
	var ground := 0
	var other := false
	for i in st.get_contact_count():
		var o := st.get_contact_collider_object(i) as Node
		if o == null or not Under.is_ground(o):
			other = true
			continue
		# Out of the ground, into the car.
		var n := st.get_contact_local_normal(i)
		ground += 1
		n_sum += n
		var up := (binv * n).y
		var w := smoothstep(BELLY_UP, PANEL_UP, up)
		var s := wheel_surface
		mu_sum += lerpf(_belly_mu(s), _panel_mu(s, wetness), w)
		p_sum += w
	touching = ground > 0
	panel = p_sum / ground if touching else 0.0
	var mu := mu_sum / ground if touching else 0.45

	var v := st.linear_velocity
	var wv := st.angular_velocity
	if guards and wv.length() > SPIN_MAX:
		wv = wv.normalized() * SPIN_MAX
		car.angular_velocity = wv
	var com := st.transform * car.center_of_mass

	# Launch guard: only the ground is touching (another car or a loose prop can push for real) and
	# no wheel is (the springs give back what a landing stored in them).
	var e := _energy(st, com)
	if guards and _e_ok and touching and not other and wheels_on == 0:
		var excess := e - _e_prev - GAIN_OK
		if excess > 0.0:
			guard_hits += 1
			var n := n_sum.normalized()
			var vn := v.dot(n)
			if vn > 0.0:
				var vn2 := sqrt(maxf(vn * vn - 2.0 * excess, 0.0))
				excess -= 0.5 * (vn * vn - vn2 * vn2)
				v -= n * (vn - vn2)
				car.linear_velocity = v
			if excess > 0.0:
				var wl := binv * wv
				var ii: Vector3 = car.inertia
				var rot := 0.5 * (wl.x * wl.x * ii.x + wl.y * wl.y * ii.y + wl.z * wl.z * ii.z) / car.mass
				if rot > 1e-4:
					wv *= sqrt(maxf(rot - excess, 0.0) / rot)
					car.angular_velocity = wv
			e = _energy(st, com)
	_e_prev = e
	_e_ok = true

	# Under the ground? Every tick while the shell is down or the car is in the air (when it can
	# happen), and now and then otherwise (a car that went through the road deck can sit on its
	# wheels on the terrain underneath).
	_tick += 1
	if guards and (touching or wheels_on == 0 or _tick % SINK_EVERY == 0):
		_sink_check(st, com)
	return mu


## The car's center under the ground's surface. Lift it back out on top, with its downward speed gone.
## Under a road, verge or junction deck within SINK_UP: the car has gone through it (nothing you can
## drive under is that low). Under the terrain: the terrain is a height field, so being under it means
## being in it - unless there's a road below, which is a road the terrain pokes through, not ours.
func _sink_check(st: PhysicsDirectBodyState3D, com: Vector3) -> void:
	var space := car.get_world_3d().direct_space_state
	# Looking down onto the center from above it: the ground meshes are one-sided (a ray from below
	# goes straight through), and a top face found above the center is ground the car is under.
	_ray.from = com + Vector3.UP * SINK_UP
	_ray.to = com
	var hit := space.intersect_ray(_ray)
	if hit.is_empty():
		return
	var above := hit.collider as Node
	if not Under.is_ground(above):
		return
	rescues += 1
	var top: float = (hit.position as Vector3).y
	var xf := st.transform
	# Clear the surface by the shell's reach from the center in any direction (the car may be on its
	# side), then let it drop the last few centimeters.
	var dims: Vector3 = car.body_box().size
	xf.origin.y += top - com.y + maxf(dims.x, dims.y) * 0.6 + 0.1
	car.global_transform = xf
	var v := st.linear_velocity
	v.y = maxf(v.y, 0.0)
	car.linear_velocity = v
	car.angular_velocity = st.angular_velocity * 0.5
	car.reset_physics_interpolation()
	_e_ok = false


static func _belly_mu(s: String) -> float:
	return lerpf(BELLY_SLIDE, BELLY_DIG, _loose(s))


static func _panel_mu(s: String, wetness: float) -> float:
	var d: Dictionary = Surfaces.get_def(s)
	var grip := float(d.get("grip", 1.0))
	var mu := clampf(PANEL_MU * grip + PANEL_DIG * _loose(s), PANEL_MIN, PANEL_MAX)
	return mu * lerpf(1.0, PANEL_WET, clampf(wetness, 0.0, 1.0))


## Depth of loose material on a surface, 0 (sealed) .. 1 (a full layer to plough through).
static func _loose(s: String) -> float:
	var d: Dictionary = Surfaces.get_def(s)
	return clampf(float(d.get("loose_depth", 0.0)) / 0.05, 0.0, 1.0)
