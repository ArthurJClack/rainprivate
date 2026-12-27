extends CharacterBody3D
## A person's body: everything it can do on foot, one physics step at a time. No input devices, no camera, no network:
## step(cmd) with the same state, the same world and the same command gives the same result, which is what lets a client
## walk ahead of the host and be right (src/actors/players.gd). Its whole state goes through snapshot() and restore().
##
## Lives under the floating origin (src/world/origin.gd). `position` is the feet, local; everything kept is world.

const Lock := preload("res://src/vehicles/security/lock.gd")
const Boats := preload("res://src/world/boats.gd")
const Sea := preload("res://src/world/sea.gd")
const Origin := preload("res://src/world/origin.gd")
const Spots := preload("res://src/actors/spots.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Arms := preload("res://src/combat/arms.gd")
const Moves := preload("res://src/actors/moves.gd")
const Tumble := preload("res://src/actors/tumble.gd")
const DT := 1.0 / 60.0

enum Mode { GROUND, AIR, CLIMB, LADDER, SWIM, REST, COVER, DOWN, RISE, RIDE, HANG, BREAK, REEL }
enum Task { HANDLE, SLIM, SMASH, RELAY, PULL, CARE }
enum Stance { STAND, CROUCH, PRONE }

const RADIUS := 0.32
const HEIGHT := [1.8, 1.2, 0.66]   # by stance; a capsule can't be flatter than its width
const EYE := [1.64, 1.02, 0.36]
const JOG := 4.3
const WALK := 1.7
const SPRINT := 6.9
const CROUCH := 1.8
const CROUCH_RUN := 3.5
const PRONE := 0.9
const AIM := 2.4
const GRIP := 46.0                 # m/s2, speeding up
const BRAKE := 58.0
const AIR_GRIP := 13.0
const GRAVITY := 15.0
const FALLING := 1.35              # times gravity on the way down
const JUMP_V := 5.0                # 0.83 m
const COYOTE := 0.12               # s after an edge a jump still counts
const BUFFER := 0.14               # s before landing it already does
const STEP := 0.42                 # m walked up without noticing
const REACH := 0.95                # m to something to climb, and more at speed
const VAULT_MAX := 1.35            # m gone over in one motion
const CLIMB_MAX := 2.45            # m that hands can reach from the ground
const HARD_LANDING := 10.5         # m/s
const FLOAT := -1.38               # feet when treading water
const SUNK := 0.8                  # m under that from where on one swims under water
const LADDER_V := 2.6
const LADDER_GAP := 0.42
const HOIST := 26.0                # kg on the back with which nobody pulls themselves up a wall
const TIRED := 22.0                # s of sprint in a full breath
const REST_FOR := 6.0              # s to get it all back
const OUT := 99.0                  # stun of someone who won't get up by themselves
const RISE_FOR := 1.15             # s from the ground to the feet
const LOW_FROM := 0.3               # of the way up
const HURTS := 2.1                 # times that for somebody close to dead
const GET_IN := 1.15               # s from the street to the seat
const GET_OUT := 0.95
const TUG_FOR := 0.95              # s it takes to pull a driver out
const BAIL := 4.0                  # m/s: getting out of something faster than this is a fall
const PICK_FOR := 4.5              # s
const KICK_FOR := 0.6              # s, the foot lands KICK_AT before the end
const KICK_AT := 0.3
const SHOULDER := 5.0              # m/s from which running into a door is trying to break it
const AIR_FOR := 45.0              # s under water
const THROWN := 17.0               # m/s at most that anyone is thrown

const PHONE := {5: 14, 6: 8}         # what Controls.READS and CALLS look like: src/view/person.gd
var world: Origin
var spots: Spots
var mode: Mode = Mode.GROUND
var stance: Stance = Stance.STAND
var yaw := 0.0                     # where the body faces
var look_yaw := 0.0
var look_pitch := 0.0
var stamina := 1.0
var breath := 1.0
var drowned := false               # sits in a car that is full of water: src/vehicles/flood.gd
var winded := false
var sprays := false                # at the wheel with FIRE held: the cannon of a fire engine (src/world/hoses.gd)
var gesture := 0                   # 1 to 4 as asked for, or what the phone in our hand makes of it
var eats := 0                      # tick until which we are at something from a food cart,
var meal := 0                      #   1 to eat, 2 to drink (src/world/stands.gd)
var awake := 0                     # tick until which running doesn't tire us
var first_person := false
var aiming := false
var sat := 0.0                      # s they have sat still in a car: the belt goes on by itself (cars.gd belted)
var spot := -1                     # the ladder or seat in use
var stun := 0.0                    # s of recovering from a hard landing
var task := Task.HANDLE            # Mode.BREAK: what we do to the car `ride`; way_t is how far that is
var wire := 0.0                    # 0 .. 1 at the wheel: until it starts. -1 on a bus or in a cab: we want out
var keys: Dictionary = {}          # cars whose key we have: src/vehicles/security/security.gd
var gear := 0                      # gadgets for cars we have on us: src/vehicles/security/gear.gd
var knack := 0.0                   # 0 .. 1: how good we are with locks
var way_t := 1.0                   # 0..1 through a climb
var way_high := false              # a pull up rather than a vault
var wall := Vector3.ZERO           # in cover or hanging: out of the wall
var edge := Vector3.ZERO           # what the hands hold when hanging
var thin := false                  # going sideways through a gap
var arms := Arms.new()
var shot: Arms.Shot = null         # what the last step fired
var aim_yaw := 0.0                 # from barrel() to what the crosshair is on
var aim_pitch := 0.0
var health := 100.0                # shown; src/combat/combat.gd keeps the real one on the host
var landed := 0.0                  # m/s this step's landing had, 0 = none; the host makes it hurt
var chill := 0.0                   # 0 .. 1: how cold they are; breath comes back slower. These four from src/clothing/clothes.gd
var grip := 1.0                    # of the shoes, 1 = plain ones
var quiet := 1.0                   # how loud their steps are, the same way
var back_two := ""                 # and the other one, if there are two
var hip := false                   # a pistol at the belt that their clothes don't cover
var back := ""                     # the long gun everybody can see on their back
var drain: Object = null           # src/world/sewers.gd: water that takes us along
var legs := 1.0                    # how well they carry: less with a bullet in one
var rides: Object = null           # the cars around: src/vehicles/cars.gd
var aboard := 0                    # the water taxi we are on, + 1. `velocity` is against its deck then: src/world/boats.gd
var ride := 0                      # the one we are in, `spot` is the seat. way_t: 0 beside it .. 1 seated; way_high: getting out
var loose: Object = null           # what lies about: src/props/props.gd
var holds := 0                     # what is carried, its number there + 1
var throws := 0                    # somebody on their feet whom we just took hold of; haul.gd does the rest and puts it back to 0
var drags := 0                     # somebody lying there whom we pull along by the arms, and
var hauler: Object = null          #   what knows about that: src/actors/haul.gd
var slung := 0                     # what hangs on the back, the same way
var toss := 0.0                    # how hard the last thing was let go: 0 put down, 1 thrown
var wants := Vector3.ZERO          # m/s this step meant to go, whatever was in the way
var gates: Object = null           # the doors around: src/doors/doors.gd
var boots: Object = null           # the trunks around: src/smuggling/loads.gd
var care: Object = null            # wheels to change, plates to take, pumps: src/vehicles/life/life.gd
var nooks: Object = null           # holes to dig, loose bricks: src/items/stashes.gd
var fuel: Object = null            # what is spilled and burns: src/world/liquids.gd
var rack: Object = null            # long guns in their own trunk: src/items/gunrack.gd
var home: Object = null            # bed and locker: src/home/safehouse.gd
var spoils: Object = null          # drawers, safes, alarm panels: src/interiors/burglary.gd
var latch: Dictionary = {}         # front doors whose key we have, and
var dip := false                   #   a hand in somebody's pocket: src/crime/pockets.gd
var pick := 0.0                    # 0 .. 1 of a front door's lock
var pins := -1                     # or the one whose pins we work on: src/crime/store_security.gd
var _held_door := -1               # the use button is down on this one
var _held_for := 0.0
var laden := 0.0                   # kg of armor plates on them: src/crime/gun_store.gd
var tills: Object = null           # registers and safes: src/crime/holdup.gd
var purse: Object = null           # cash machines and money on the ground: src/economy/cash.gd
var wires: Object = null           # the boxes of cameras: src/police/cameras.gd
var strike := 0.0                  # s left of a kick
var again := false                 # going over old commands after a correction: the world has had them already
var offers := Callable()           # (at) -> a gun lying within reach {gun, mag, spare, id}, or {}. From combat.gd
var gives := Callable()            # host: (body, offer or {}, what went back on the ground or {})
var _way: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]      # world: from, over, to
var _way_s := 0.4
var _way_v := Vector3.ZERO         # speed to leave with
var _held := 0                     # last step's buttons
var _hands := 0
var _air := 0.0                    # s since the ground
var _jump := 9.0                   # s since jump was pressed
var _rest := 9.0                   # s since sprinting
var _away := 0.0                   # s of pulling out of cover, or of holding on to nothing
var _push := 0.0                   # s of walking into something
var _walled := 0                   # what the last step on foot ran into: 1 a wall, 2 square on
var _shape := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()


func _init() -> void:
	collision_layer = 2
	collision_mask = 1 | 16
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.3
	safe_margin = 0.01
	_shape.radius = RADIUS
	_collider.shape = _shape
	add_child(_collider)
	_size()


func _size() -> void:
	_shape.radius = Moves.THIN if thin else RADIUS
	_shape.height = HEIGHT[stance]
	_collider.position.y = _shape.height * 0.5


func at() -> Vector3:
	return Vector3(position.x + world.offset_x, position.y, position.z + world.offset_z)


func put(p: Vector3) -> void:
	position = world.from_world(p.x, p.y, p.z)


## Where we are as the host and a client compare it: on a boat, the place on its deck.
func mark() -> Vector3:
	return _out(at())


## A place in the world, as it goes into a snapshot.
func _out(p: Vector3) -> Vector3:
	var b := Boats.of(aboard)
	return b.xf.affine_inverse() * p if b != null else p


## And back.
func _in(p: Vector3) -> Vector3:
	var b := Boats.of(aboard)
	return b.xf * p if b != null else p


## Over the ground, whatever we stand on.
func speed() -> Vector3:
	var v := velocity + drift()
	return v if v.length() > 0.15 else Vector3.ZERO


## Where we are when the clock says so: on a boat that isn't quite where the last step left it.
func at_tick(tick: float) -> Vector3:
	var b := Boats.of(aboard)
	if b == null:
		return at()
	var p := (Boats.pose(b.k, tick)[0] as Transform3D) * (b.flat.affine_inverse() * at())
	return Vector3(p.x, position.y, p.z)


## m/s of the deck under us.
func drift() -> Vector3:
	var b := Boats.of(aboard)
	return b.vel_at(at()) if b != null else Vector3.ZERO


## The deck under us has moved.
func go_along(by: Transform3D) -> void:
	put(by * at())
	yaw = wrapf(yaw + by.basis.get_euler().y, -PI, PI)
	if mode == Mode.CLIMB:
		for i in 3:
			_way[i] = by * _way[i]
	elif mode == Mode.COVER or mode == Mode.HANG:
		wall = by.basis * wall
		edge = by * edge


func eye() -> float:
	return float(EYE[stance]) if mode != Mode.SWIM else 1.64


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Empty fists held up in front of the face: aiming with nothing in hand.
func guards() -> bool:
	return aiming and mode == Mode.GROUND and stun <= 0.0 and not arms.armed()


## Gun held up, down the sights or just after a shot: faces the camera and doesn't sprint.
func ready_to_fire() -> bool:
	return aiming or arms.raised > 0.0


## Where bullets start, world. Behind a corner that is out past it, or you'd shoot the wall you lean on.
func barrel() -> Vector3:
	if mode == Mode.RIDE:
		return at() + Basis(Vector3.UP, yaw) * Vector3(0.0 if _open_air() else 0.72 * (1.0 if spot % 2 == 1 else -1.0), 0.98 if not _open_air() else 1.05, -0.12)
	var p := at() + Vector3.UP * (eye() - 0.06)
	if mode != Mode.COVER or stance != Stance.STAND:
		return p
	var along := wall.cross(Vector3.UP)
	var look := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))
	if look.dot(wall) > -0.1:
		return p
	for s: float in ([1.0, -1.0] if look.dot(along) >= 0.0 else [-1.0, 1.0]):
		var out := p + along * s * 0.62
		if _ray(p, out).is_empty() and _ray(out, out - wall * 1.4).is_empty():
			return out
	return p


## A passenger with something to shoot, looking the way their own window does. Behind somebody on a bike there is no window.
func leans() -> bool:
	if mode != Mode.RIDE or spot < 1 or way_t < 1.0 or way_high or stun > 0.0 or not arms.armed():
		return false
	if _open_air():
		return true
	var out := Basis(Vector3.UP, yaw) * Vector3(1.0 if spot % 2 == 1 else -1.0, 0.0, 0.0)
	return (Basis(Vector3.UP, look_yaw) * Vector3.FORWARD).dot(out) > -0.12


func _open_air() -> bool:
	return rides != null and bool(rides.call(&"open_air", ride))


func aim_dir() -> Vector3:
	return Basis(Vector3.UP, aim_yaw) * Basis(Vector3.RIGHT, aim_pitch) * Vector3.FORWARD


# ------------------------------------------------------------------------------------------------------------- a step
func step(c: Cmd) -> void:
	var pressed := c.buttons & ~_held
	_held = c.buttons
	var hands := c.hands & ~_hands
	_hands = c.hands
	shot = null
	sprays = mode == Mode.RIDE and spot == 0 and c.hands & Cmd.H.FIRE != 0
	aim_yaw = c.aim_yaw
	aim_pitch = c.aim_pitch
	look_yaw = c.yaw
	look_pitch = c.pitch
	first_person = c.buttons & Cmd.B.FIRST != 0
	arms.eyes = first_person
	var one := holds != 0 and _grip(holds) == "one" and arms.one_handed(c.slot)      # a bag at the side leaves a hand for a pistol
	aiming = c.buttons & Cmd.B.AIM != 0 and (holds == 0 or one) and (mode in [Mode.GROUND, Mode.AIR, Mode.COVER] or leans())
	sat = minf(sat + DT, 9.0) if mode == Mode.RIDE and way_t >= 1.0 and not aiming else 0.0
	gesture = c.gesture if mode in [Mode.GROUND, Mode.REST, Mode.COVER] and arms.raised <= 0.0 else 0
	if c.gesture in PHONE and (gesture != 0 or mode in [Mode.RIDE, Mode.AIR]):
		gesture = PHONE[c.gesture]
	_jump = 0.0 if pressed & Cmd.B.JUMP else minf(_jump + DT, 9.0)
	if stun < OUT:
		stun = maxf(stun - DT, 0.0)
	landed = 0.0
	if strike > 0.0:
		_kicking()
	var turn := Basis(Vector3.UP, c.yaw)
	var wish := turn * Vector3(c.move.x, 0.0, -c.move.y)
	var tried := false
	wants = Vector3.ZERO
	if holds != 0 and not mode in [Mode.GROUND, Mode.AIR, Mode.REEL] and not (mode == Mode.BREAK and task == Task.CARE):
		holds = 0
		toss = 0.0
	if drags != 0 and (mode != Mode.GROUND or health <= 0.0):
		drags = 0
	if slung != 0 and health <= 0.0:
		slung = 0
		toss = 0.0
	match mode:
		Mode.GROUND, Mode.AIR:
			tried = _on_foot(c, wish, pressed)
		Mode.CLIMB:
			_climb()
		Mode.LADDER:
			_ladder(c, pressed)
		Mode.SWIM:
			_swim(c, wish, pressed)
		Mode.REST:
			_resting(c, pressed)
		Mode.COVER:
			_cover(c, wish, pressed)
		Mode.DOWN:
			_lie()
		Mode.RISE:
			_get_up(c)
		Mode.REEL:
			Tumble.reel(self, wish)
		Mode.RIDE:
			_riding(c, pressed)
		Mode.BREAK:
			_breaking(c)
		Mode.HANG:
			Moves.hang(self, c, wish, pressed)
	if thin and mode != Mode.GROUND:
		_slim(false)
	_rest = 0.0 if tried else minf(_rest + DT, 9.0)
	if tried and awake <= Clock.tick_count:
		stamina = maxf(stamina - DT / TIRED * (1.0 + burden() / 35.0), 0.0)
		winded = winded or stamina <= 0.0
	elif _rest > 0.5:
		stamina = minf(stamina + DT / REST_FOR * (1.0 - 0.55 * chill), 1.0)
		winded = winded and stamina < 0.3
	if mode == Mode.SWIM and at().y < FLOAT - 0.35 + water() or mode == Mode.RIDE and drowned:
		breath = maxf(breath - DT / AIR_FOR, 0.0)
	else:
		breath = minf(breath + DT / 4.0, 1.0)
	if mode == Mode.RIDE and spot > 0 and health > 0.0:      # out of the window, but not a fist
		if not aiming:
			c.hands &= ~Cmd.H.FIRE
			hands &= ~Cmd.H.FIRE
		shot = arms.step(c, hands, arms.armed() and stun <= 0.0 and way_t >= 1.0 and not way_high, 3.0, stance, false)
	if mode == Mode.DOWN or mode == Mode.RISE or mode == Mode.RIDE:
		return
	collision_mask = 1 | 16
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_VELOCITY
	platform_floor_layers = 0xffffffff if aboard == 0 else 0      # boats.gd carries us itself
	if hands & Cmd.H.SLING and boots != null:
		_sling()
	if drags != 0:                     # no hand left for anything else
		c.hands = 0
		c.slot = 0
		hands = 0
	if holds != 0:
		var grip := _grip(holds)
		if hands & Cmd.H.DROP or hands & Cmd.H.FIRE and not aiming:
			toss = 1.0 if hands & Cmd.H.FIRE else 0.0
			holds = 0
			arms.cool = maxf(arms.cool, 0.35)      # the hand that threw isn't a fist yet
		elif hands & Cmd.H.RELOAD and grip != "" and not aiming:
			boots.call(&"open", self)
		if not aiming:
			c.hands = 0
			hands = 0
		if not one:
			c.slot = 0
	if hands & Cmd.H.DROP and arms.cur != 0 and gives.is_valid():
		gives.call(self, {}, arms.let_go())
	shot = arms.step(c, hands, mode in [Mode.GROUND, Mode.AIR, Mode.COVER] and stun <= 0.0, Vector2(velocity.x, velocity.z).length(), stance, mode == Mode.AIR)


## How a thing is carried: "back", "one", "two" for bags (data/items/bags.json), "" for anything else.
func _grip(id: int) -> String:
	return String(boots.call(&"grip", id)) if boots != null and id != 0 else ""


## Something in front of them that takes both arms?
func arms_full() -> bool:
	return holds != 0 and _grip(holds) != "one"


## Somebody to drag within reach? Asked for the HUD too, which wants to know every frame.
func _limp() -> int:
	if hauler == null or holds != 0 or mode != Mode.GROUND or stun > 0.0 or aiming:
		return 0
	return int(hauler.call(&"near", self))


## From the hands to the back and the other way round.
func _sling() -> void:
	if holds != 0 and _grip(holds) != "back":
		return
	var was := slung
	slung = holds
	holds = was
	toss = 0.0


## kg in the hands and on the back.
func burden() -> float:
	return float(loose.call(&"weight", holds)) + float(loose.call(&"weight", slung)) if loose != null and (holds != 0 or slung != 0) else 0.0


## Off their feet: for `seconds`, or until someone puts them back up. push: m/s, on top of the speed they had.
func fall(push: Vector3 = Vector3.ZERO, seconds: float = OUT) -> void:
	if mode == Mode.RIDE:
		var out: Dictionary = rides.call(&"way_out", ride, spot, _room.bind(Stance.STAND)) if rides != null else {}
		if not out.is_empty():
			put(out.at)
		_step_down()
	elif mode == Mode.BREAK:
		_let_be()
	mode = Mode.DOWN
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING      # what it did to their speed is in there already
	collision_mask = 1                 # a car rolls on over whoever lies there; it would take them for a wall
	stun = seconds
	velocity = (velocity + push).limit_length(THROWN)
	_set_stance(Stance.PRONE)


## Wedged between two cars nobody gets any faster, and it isn't a long drop once they are out.
func _really_falls() -> void:
	if velocity.y < 0.0 and not is_on_floor():
		velocity.y = maxf(velocity.y, minf(get_real_velocity().y, 0.0) - 1.0)


func rise() -> void:
	mode = Mode.GROUND
	stun = 0.0
	_set_stance(Stance.STAND)


## Slides to a stop, wherever that is.
func _lie() -> void:
	var wet := position.y < FLOAT + water()
	var on := Tumble.carried(self)
	if (is_on_floor() or wet) and not on:
		var flat := Vector3(velocity.x, 0.0, velocity.z)
		var shove: Vector3 = drain.call(&"push", at(), velocity) if drain != null and not wet else Vector3.ZERO
		if shove != Vector3.ZERO:
			flat = flat.move_toward(shove, 6.0 * DT)
		else:
			flat = Tumble.slide(self, flat) if not wet else flat.move_toward(Vector3.ZERO, 7.5 * DT)
		velocity.x = flat.x
		velocity.z = flat.z
	if not on:
		velocity.y = maxf(velocity.y - GRAVITY * FALLING * DT, -24.0) if not wet else 0.0
	floor_snap_length = 0.3 if velocity.y <= 0.0 else 0.0
	var falling := -velocity.y
	move_and_slide()
	_really_falls()
	if is_on_floor() and falling > 3.0:
		landed = falling
	if stun <= 0.0 and (is_on_floor() or wet) and velocity.length() < 0.6:
		mode = Mode.SWIM if wet else Mode.RISE
		way_t = 0.0
		if wet:
			_set_stance(Stance.STAND)


## Whoever wants to stay low gets no further than all fours.
func _get_up(c: Cmd) -> void:
	way_t = minf(way_t + DT / (RISE_FOR * lerpf(HURTS, 1.0, smoothstep(15.0, 65.0, health)) * (1.0 if legs > 0.95 else 1.25)), 1.0)
	velocity.x *= 0.8
	velocity.z *= 0.8
	velocity.y -= GRAVITY * DT
	floor_snap_length = 0.3
	move_and_slide()
	if c.stance == Stance.PRONE and way_t >= LOW_FROM:
		mode = Mode.GROUND
	elif way_t >= 1.0:
		mode = Mode.GROUND
		_set_stance(Stance.STAND)


func _set_stance(want: Stance) -> void:
	if want == stance:
		return
	if HEIGHT[want] > HEIGHT[stance] and not _room(at(), want):
		# Not enough headroom: as far up as it goes.
		if want == Stance.STAND and stance == Stance.PRONE and _room(at(), Stance.CROUCH):
			want = Stance.CROUCH
		else:
			return
	stance = want
	_size()


func _slim(on: bool) -> void:
	if on != thin:
		thin = on
		_size()


## Could someone in this stance be here?
func _room(p: Vector3, s: Stance) -> bool:
	return _fits(p, RADIUS - 0.04, float(HEIGHT[s]))


## Is there space for a body this wide (half) and tall with its feet at p?
func _fits(p: Vector3, r: float, tall: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = r
	shape.height = maxf(tall - 0.1, r * 2.0)
	q.shape = shape
	q.transform = Transform3D(Basis(), world.from_world(p.x, p.y + tall * 0.5 + 0.06, p.z))
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(world.from_world(from.x, from.y, from.z), world.from_world(to.x, to.y, to.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var p: Vector3 = hit.position
		hit.position = Vector3(p.x + world.offset_x, p.y, p.z + world.offset_z)
	return hit


# ----------------------------------------------------------------------------------------------------------- on foot
## Walking, running, jumping. Returns true while sprinting.
func _on_foot(c: Cmd, wish: Vector3, pressed: int) -> bool:
	if drags != 0:
		if hauler != null and bool(hauler.call(&"pull", self, c, wish, pressed)):
			_backwards()
			return false
		drags = 0
		pressed &= ~Cmd.B.USE          # that was the hands opening
	if pressed & Cmd.B.USE and _grabs() != 0:
		throws = _grabs()
		pressed &= ~Cmd.B.USE
	var strong := wish.length()
	var sprint := c.buttons & Cmd.B.SPRINT != 0 and strong > 0.5 and c.move.y > -0.2 and not winded and not ready_to_fire() and stun <= 0.0
	# Sprinting stands you up out of a crouch only by choice: held crouch plus sprint is a crouch-run.
	_set_stance(c.stance as Stance)
	var top := JOG
	match stance:
		Stance.STAND: top = SPRINT if sprint else (AIM if aiming else (WALK if c.buttons & Cmd.B.WALK else JOG))
		Stance.CROUCH: top = CROUCH_RUN if sprint else CROUCH
		Stance.PRONE: top = PRONE
	if stun > 0.0:
		top *= 0.35
	top *= legs if strike <= 0.0 else 0.0
	var going := wish.normalized() if strong > 0.5 else Vector3.ZERO
	var into := Vector3.INF
	if mode == Mode.GROUND and stance != Stance.PRONE and (thin or _walled != 0):
		into = Moves.gap(self, going) if going != Vector3.ZERO else Vector3.INF
		_slim(into != Vector3.INF or thin and not _room(at(), stance))
		if thin:
			top = minf(top, Moves.THIN_V)
	if (holds != 0 or slung != 0) and boots != null:
		top *= float(boots.call(&"slow", self))
	elif holds != 0 and loose != null:
		top *= clampf(1.05 - float(loose.call(&"weight", holds)) * 0.018, 0.6, 1.0)
	top *= 1.0 - minf(laden, 20.0) * 0.009
	var shove: Vector3 = drain.call(&"push", at(), velocity) if drain != null and mode == Mode.GROUND else Vector3.ZERO
	if shove != Vector3.ZERO:
		top *= 0.8                     # wading
	var want := wish * top
	wants = want
	want += shove
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if mode == Mode.GROUND:
		flat = flat.move_toward(want, (GRIP if want.length() >= flat.length() else BRAKE) * grip * DT)
	elif strong > 0.05:
		# In the air you steer, but don't stop dead or outrun the jump.
		flat = (flat + wish * AIR_GRIP * DT).limit_length(maxf(flat.length(), JOG * 0.7))
	velocity.x = flat.x
	velocity.z = flat.z
	if thin:
		if into != Vector3.INF:        # into line with it
			var aside := (into - at()).limit_length(1.2 * DT) / DT
			velocity.x += aside.x
			velocity.z += aside.z
		if going != Vector3.ZERO:      # sideways, whichever shoulder is nearer
			var turned := atan2(-going.x, -going.z) + PI * 0.5
			if cos(turned - yaw) < 0.0:
				turned += PI
			yaw = wrapf(lerp_angle(yaw, turned, 1.0 - exp(-16.0 * DT)), -PI, PI)
	else:
		_face(c, wish if strong > 0.1 else Vector3.ZERO)

	if _held_door >= 0:
		_at_lock(c)
	if pressed & Cmd.B.ENTER and _board():
		return false
	if pressed & Cmd.B.USE and strike <= 0.0 and (_use() or _smash()):
		return false
	if pressed & Cmd.B.COVER and mode == Mode.GROUND and (_hide() or _take_cover(wish)):
		return false
	var dir := wish.normalized() if strong > 0.3 else forward()
	if _jump < BUFFER and stance != Stance.PRONE and stun <= 0.0:
		if _over(dir, flat.length()):
			return sprint
		if (mode == Mode.GROUND or _air < COYOTE) and _room(at(), Stance.STAND):
			velocity.y = JUMP_V
			mode = Mode.AIR
			_air = 9.0
			_jump = 9.0
	elif mode == Mode.AIR and c.buttons & Cmd.B.JUMP and velocity.y < 1.0 and _over(dir, flat.length(), true):
		return sprint                  # still holding jump: grab what comes by
	elif mode == Mode.AIR and stance == Stance.STAND and holds == 0 and burden() < HOIST and (strong > 0.4 or c.buttons & Cmd.B.JUMP) and Moves.catch_ledge(self, dir):
		return false
	_push = _push + DT if mode == Mode.GROUND and going != Vector3.ZERO and _walled & 2 else 0.0
	if mode == Mode.GROUND and stance == Stance.STAND and not thin and stun <= 0.0 and not ready_to_fire() and going != Vector3.ZERO and (sprint or _push > 0.0) \
			and Moves.run_over(self, going, flat.length(), sprint, _push):
		return sprint
	var before := at()
	velocity.y -= GRAVITY * (FALLING if velocity.y < 0.0 else 1.0) * DT
	var falling := -velocity.y
	if mode == Mode.GROUND:
		_step_up(flat)
	floor_snap_length = 0.3 if mode == Mode.GROUND else 0.0
	move_and_slide()
	_really_falls()
	if sprint and gates != null and flat.length() > SHOULDER and is_on_wall():
		_shoulder(going)
	_walled = 0 if not is_on_wall() else (3 if get_wall_normal().dot(going) < -0.6 else 1)
	if is_on_floor():
		if mode == Mode.AIR:
			landed = falling
		if mode == Mode.AIR and falling > HARD_LANDING:
			stun = remap(clampf(falling, HARD_LANDING, 18.0), HARD_LANDING, 18.0, 0.45, 1.6)
			velocity.x *= 0.3
			velocity.z *= 0.3
		mode = Mode.GROUND
		_air = 0.0
		velocity.y = 0.0
		if Tumble.aboard(self):
			return false
	else:
		_air = minf(_air + DT, 9.0)
		if mode == Mode.GROUND and stance == Stance.CROUCH and not sprint and holds == 0 and Moves.lower(self, before, going):
			return false
		if mode == Mode.GROUND and _air > 0.05:
			mode = Mode.AIR
	if position.y < FLOAT + 0.1 + water():
		_into_water()
	elif c.move.y > 0.5 and spots != null and is_on_wall():
		_grab_ladder(false)
	return sprint and flat.length() > JOG


## A step with somebody in tow.
func _backwards() -> void:
	_set_stance(Stance.STAND)
	wants = Vector3(velocity.x, 0.0, velocity.z)
	velocity.y -= GRAVITY * DT
	_step_up(wants)
	floor_snap_length = 0.3
	move_and_slide()
	_really_falls()
	if is_on_floor():
		_air = 0.0
		velocity.y = 0.0
	else:
		_air = minf(_air + DT, 9.0)
		if _air > 0.05:
			mode = Mode.AIR
	if position.y < FLOAT + 0.1 + water():
		_into_water()


## Turns the body: with the camera in first person or while aiming, else toward where it goes.
func _face(c: Cmd, wish: Vector3) -> void:
	if first_person or ready_to_fire():
		yaw = lerp_angle(yaw, c.yaw, 1.0 - exp(-30.0 * DT))
	elif wish != Vector3.ZERO:
		yaw = lerp_angle(yaw, atan2(-wish.x, -wish.z), 1.0 - exp(-13.0 * DT))
	yaw = wrapf(yaw, -PI, PI)


func _step_up(flat: Vector3) -> void:
	var go := flat * DT
	if go.length() < 0.004 or not test_move(global_transform, go):
		return
	var from := global_transform
	var most := STEP
	var hit := KinematicCollision3D.new()
	if test_move(from, Vector3.UP * STEP, hit):      # under a low ceiling: as high as there is room
		most = hit.get_travel().y - 0.02
		if most < 0.1:
			return
	from.origin.y += most
	# Right against a high step and nearly standing: far enough over its edge to stand on it, not hang on its corner.
	for far: float in ([go.length() + 0.06, 0.16] if flat.length() < 2.0 else [go.length() + 0.06]):
		var on := from
		var over := flat.normalized() * far
		if test_move(on, over):
			return
		on.origin += over
		hit = KinematicCollision3D.new()
		if not test_move(on, Vector3.DOWN * most, hit):
			return
		if hit.get_normal().y >= 0.7:
			var up := most + hit.get_travel().y
			if up > 0.02:
				position.y += up + 0.005
			return


# --------------------------------------------------------------------------------------------- over, up and through it
## Looks for an edge ahead. Low and thin things are vaulted at the speed you came with, the rest is climbed onto.
## most: only what is lower than this and has ground behind it, for whoever didn't ask.
func _over(dir: Vector3, speed: float, grab: bool = false, most: float = 0.0) -> bool:
	var p := at()
	var reach := REACH + speed * 0.14 if most == 0.0 else 0.28 + speed * 0.09
	var face := {}
	for h: float in [0.5, 0.95, 1.4, 1.9]:
		var from := p + Vector3.UP * h
		var hit := _ray(from, from + dir * (reach + RADIUS))
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.5 and (hit.normal as Vector3).dot(dir) < -0.35:
			if face.is_empty() or (hit.position as Vector3).distance_to(from) < float(face.d):
				face = {"at": hit.position, "d": (hit.position as Vector3).distance_to(from)}
	if face.is_empty():
		return false
	var edge: Vector3 = face.at
	# Down onto it from above, just behind its face.
	var limit := CLIMB_MAX if mode != Mode.SWIM else 2.1
	var high := Vector3(edge.x, p.y + limit + 0.05, edge.z) + dir * 0.06
	var top := _ray(high, high + Vector3.DOWN * (limit - 0.3))
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return false
	var h := (top.position as Vector3).y - p.y
	if most > 0.0 and h > most:
		return false
	if h < STEP or h > limit or (grab and h < 0.7) or not _ray(p + Vector3.UP * 0.9, Vector3(p.x, high.y, p.z)).is_empty():
		return false
	var crest := Vector3(edge.x, (top.position as Vector3).y, edge.z)
	# What is behind it? Thin things are gone over, if there is somewhere to come down.
	var behind := crest + dir * (0.75 + RADIUS)
	var under := _ray(behind + Vector3.UP * 0.4, behind + Vector3.DOWN * 3.5)
	var hollow := under.is_empty() or (under.position as Vector3).y < crest.y - 0.3
	if most > 0.0 and hollow and (under.is_empty() or (under.position as Vector3).y < p.y - Moves.FAR_DOWN):
		return false
	if hollow and _room(behind + Vector3.UP * 0.04, Stance.CROUCH):
		var land := behind
		if not under.is_empty() and h < VAULT_MAX:
			land.y = maxf((under.position as Vector3).y + 0.02, crest.y - 0.75)
		else:
			land.y = crest.y - 0.35
		if not _room(land, Stance.CROUCH):
			land.y = crest.y + 0.05
		var v := maxf(speed, 3.0 if h < VAULT_MAX else 1.5)
		var far := Vector2(land.x - p.x, land.z - p.z).length()
		_go(crest + Vector3.UP * (0.12 if h < VAULT_MAX else 0.05), land, clampf(far / v, 0.2, 0.6) if h < VAULT_MAX else 0.75, dir * v, h >= VAULT_MAX)
		return true
	var on := crest + dir * (RADIUS + 0.12)
	on.y += 0.03
	var s := Stance.STAND
	if not _room(on, s):
		s = Stance.CROUCH
		if not _room(on, s):
			return false
	_go(Vector3(edge.x, crest.y + 0.08, edge.z) - dir * 0.18, on, 0.28 + 0.24 * h, dir * minf(speed, 2.5), h >= VAULT_MAX * 0.8)
	_set_stance(s)
	return true


func _go(over: Vector3, to: Vector3, seconds: float, leave: Vector3, high: bool) -> void:
	_way = [at(), over, to]
	_way_s = ceilf(seconds / DT) * DT  # whole steps, so the last one is as long as the others
	_way_v = leave
	way_t = 0.0
	way_high = high
	mode = Mode.CLIMB
	_jump = 9.0
	velocity = Vector3.ZERO
	if leave.length() > 0.1:
		yaw = atan2(-leave.x, -leave.z)
	_climb()                           # no step stands still


## Along the way: the height comes first, the distance evenly. Nothing is hit on the way, it was checked before.
func _climb() -> void:
	way_t = minf(way_t + DT / _way_s, 1.0)
	var a := _way[0]
	var b := _way[1]
	var c := _way[2]
	var k := way_t
	var mid := 0.6 if way_high else clampf(Vector2(b.x - a.x, b.z - a.z).length() / maxf(Vector2(c.x - a.x, c.z - a.z).length(), 0.01), 0.25, 0.75)
	var p: Vector3
	if k < mid:
		var u := k / mid
		var rise := 1.0 - (1.0 - u) * (1.0 - u)
		p = Vector3(lerpf(a.x, b.x, u), lerpf(a.y, b.y, rise), lerpf(a.z, b.z, u))
	else:
		var u := (k - mid) / (1.0 - mid)
		p = Vector3(lerpf(b.x, c.x, u), lerpf(b.y, c.y, u * u), lerpf(b.z, c.z, u))
	var was := at()
	put(p)
	velocity = (p - was) / DT           # so others see it move
	if way_t >= 1.0:
		velocity = _way_v
		mode = Mode.AIR
		_air = 0.0


# -------------------------------------------------------------------------------------------------------------- doors
func _kicking() -> void:
	var was := strike
	strike = maxf(strike - DT, 0.0)
	if mode != Mode.GROUND:
		strike = 0.0
	elif was > KICK_AT and strike <= KICK_AT and gates != null and not again:
		var i := int(gates.call(&"near", at(), forward()))
		if i >= 0:
			gates.call(&"strike", i, at(), 1.0)


## The button on a locked front door: a tap is a kick, holding it works on the lock without a noise.
func _at_lock(c: Cmd) -> void:
	var g := _held_door
	_held_for += DT
	if c.buttons & Cmd.B.USE == 0 or _gate() != g or not bool(gates.call(&"locked", g)):
		if _held_for < 0.3 and _gate() == g and bool(gates.call(&"locked", g)):
			var to: Vector3 = (gates.call(&"handle", g) as Vector3) - at()
			yaw = atan2(-to.x, -to.z)
			strike = KICK_FOR
		_held_door = -1
		pick = 0.0
		pins = -1
	elif (gates.get(&"tough") as Dictionary).has(g):
		pins = g if _held_for > 0.3 and velocity.length() < 0.5 else -1
	elif _held_for > 0.3 and velocity.length() < 0.5:
		pick = minf(pick + DT / PICK_FOR, 1.0)
		if pick >= 1.0:
			_held_door = -1
			pick = 0.0
			if not again:
				gates.call(&"picked", g)


## Run into a door that is locked: it gives, or we do.
func _shoulder(dir: Vector3) -> void:
	var i := int(gates.call(&"near", at(), dir, 0.75))
	if i < 0 or not bool(gates.call(&"locked", i)) or bool(gates.call(&"from_inside", i, at())):
		return
	if not again:
		gates.call(&"strike", i, at(), 1.6)
	stun = 0.4
	velocity = -dir * 1.8


# ----------------------------------------------------------------------------------------------------- ladders, seats
## The one button. What it would do right now is in prompt().
func _use() -> bool:
	var bug := _tracker()
	if not bug.is_empty():
		_work_on(bug, Task.PULL)
		return true
	var o_ := _care()
	if not o_.is_empty():
		if int(o_.do) < 0:
			care.call(&"press", self, o_)
		elif float(o_.s) > 0.0:
			_work_on({"id": o_.car, "seat": o_.do}, Task.CARE)
			_set_stance(Stance.CROUCH if bool(care.call(&"low", int(o_.do))) else Stance.STAND)
		return true
	var shelf := int(rack.call(&"near", self)) if rack != null else 0
	if shelf != 0:
		rack.call(&"use", self, shelf)
		return true
	var car := int(boots.call(&"near", self)) if boots != null else 0
	if car != 0:
		boots.call(&"use", self, car)
		return true
	var nook := int(nooks.call(&"near", self)) if nooks != null else 0
	if nook != 0:
		nooks.call(&"use", self, nook)
		return true
	if fuel != null and int(fuel.call(&"near", self)) != 0:
		fuel.call(&"use", self)
		return true
	if holds != 0:
		var bell := int(tills.call(&"near", self)) if tills != null else 0      # dinner for whoever is behind that door
		if bell != 0:
			tills.call(&"use", self, bell)
			return true
		holds = 0
		toss = 0.0
		return true
	var note_ := int(purse.call(&"near", self)) if purse != null else 0
	if note_ != 0:
		purse.call(&"use", self, note_)
		return true
	var till := int(tills.call(&"near", self)) if tills != null else 0
	if till != 0:
		tills.call(&"use", self, till)
		return true
	var own := int(home.call(&"near", self)) if home != null else 0
	if own != 0:
		home.call(&"use", self, own)
		return true
	var spoil := int(spoils.call(&"near", self)) if spoils != null else 0
	if spoil != 0:
		spoils.call(&"use", self, spoil)
		return true
	var box := int(wires.call(&"near", self)) if wires != null else 0
	if box != 0:
		wires.call(&"use", self, box)
		return true
	var o := _offer()
	if not o.is_empty():
		_pick(o)
		return true
	var one := _limp()
	if one != 0:
		drags = one
		return true
	var g := _gate()
	if g >= 0:
		var to: Vector3 = (gates.call(&"handle", g) as Vector3) - at()
		if bool(gates.call(&"locked", g)) and not bool(gates.call(&"from_inside", g, at())):
			if latch.has(g):
				yaw = atan2(-to.x, -to.z)
				if not again:
					gates.call(&"picked", g)
			elif gates.call(&"pickable", g):
				_held_door = g
				_held_for = 0.0
				yaw = atan2(-to.x, -to.z)
			else:
				strike = KICK_FOR
				yaw = atan2(-to.x, -to.z)
		elif not again:
			gates.call(&"use", g, at())
		return true
	if spots == null:
		return false
	var sky := _skylight()
	if not sky.is_empty():
		if not again:
			spots.skies.call(&"go", self, sky)
		return true
	if _grab_ladder(true):
		return true
	var thing := _in_reach()
	if thing != 0:
		holds = thing
		_set_stance(Stance.STAND)
		return true
	var i := spots.seat(at())
	if i < 0 or mode != Mode.GROUND:
		return false
	var s := spots.row(i)
	spot = i
	mode = Mode.REST
	yaw = float(s.yaw)
	velocity = Vector3.ZERO
	put(Vector3(s.x, s.y, s.z))
	return true


## One in a car that somebody found: src/vehicles/cars.gd.
func _tracker() -> Dictionary:
	return rides.call(&"bug_near", at()) if rides != null and holds == 0 and mode == Mode.GROUND and stun <= 0.0 else {}


## Something about a car that hands can do here, or a pump: src/vehicles/life/life.gd offer().
func _care() -> Dictionary:
	return care.call(&"offer", self) if care != null and mode == Mode.GROUND and stun <= 0.0 else {}


## What we look at before what we face.
func _gate() -> int:
	if gates == null or holds != 0 or mode != Mode.GROUND or stun > 0.0:
		return -1
	var g := int(gates.call(&"near", at(), Basis(Vector3.UP, look_yaw) * Vector3.FORWARD))
	return g if g >= 0 else int(gates.call(&"near", at(), forward()))


func _in_reach() -> int:
	if loose == null or holds != 0 or mode != Mode.GROUND or stun > 0.0:
		return 0
	var i := int(loose.call(&"reach_for", at(), (aim_dir() * Vector3(1, 0, 1)).normalized()))      # what we look at before what we face
	return i if i != 0 else int(loose.call(&"reach_for", at(), forward()))


## What the use button does here, for the HUD: a word, or nothing.
func prompt() -> String:
	if mode == Mode.REST:
		return "GET UP" if not hidden() else "GET OUT"
	if mode == Mode.DOWN:
		return "HOLD ON" if Tumble.could_hang(self) else ""
	if _grabs() != 0:
		return "THROW THEM"
	var bug := _tracker()
	if not bug.is_empty():
		return "PULL THE TRACKER %s" % bug.name
	var o_ := _care()
	if not o_.is_empty():
		return String(o_.text)
	var shelf := int(rack.call(&"near", self)) if rack != null else 0
	if shelf != 0:
		return String(rack.call(&"word", self, shelf))
	var car := int(boots.call(&"near", self)) if boots != null else 0
	if car != 0:
		return String(boots.call(&"word", self, car))
	var nook := int(nooks.call(&"near", self)) if nooks != null else 0
	if nook != 0:
		return String(nooks.call(&"word", self, nook))
	if fuel != null and int(fuel.call(&"near", self)) != 0:
		return "LIGHT IT"
	if holds != 0:
		var bell := int(tills.call(&"near", self)) if tills != null else 0
		return String(tills.call(&"word", self, bell)) if bell != 0 else "PUT DOWN"
	var note_ := int(purse.call(&"near", self)) if purse != null else 0
	if note_ != 0:
		return String(purse.call(&"word", self, note_))
	var till := int(tills.call(&"near", self)) if tills != null else 0
	if till != 0:
		return String(tills.call(&"word", self, till))
	var own := int(home.call(&"near", self)) if home != null else 0
	if own != 0:
		return String(home.call(&"word", self, own))
	var spoil := int(spoils.call(&"near", self)) if spoils != null else 0
	if spoil != 0:
		return String(spoils.call(&"word", self, spoil))
	var box := int(wires.call(&"near", self)) if wires != null else 0
	if box != 0:
		return String(wires.call(&"word", self, box))
	var o := _offer()
	if not o.is_empty():
		var name_ := String(Arms.Guns.row(o.gun).name)
		return ("TAKE AMMO FOR " if arms.has(o.gun) > 0 and Arms.Guns.row(o.gun).has("mag") else "TAKE ") + name_
	if drags != 0 or _limp() != 0:
		return String(hauler.call(&"word", self))
	var g := _gate()
	if g >= 0:
		return String(gates.call(&"word", g, at()))
	if spots == null or not mode in [Mode.GROUND, Mode.AIR, Mode.SWIM]:
		return ""
	var sky := _skylight()
	if not sky.is_empty():
		return String(sky.word)
	if spots.ladder(at()) >= 0:
		return "CLIMB"
	var thing := _in_reach()
	if thing != 0:
		return "PICK UP " + String(loose.call(&"called", thing))
	var i := spots.seat(at())
	if i >= 0 and mode == Mode.GROUND:
		return "LEAN" if String(spots.row(i).get("kind", "")) == "lean" else "SIT DOWN"
	return ""


## Fists up and somebody right in front of us: who that is, 0 = nobody.
func _grabs() -> int:
	return int(hauler.call(&"upright", self)) if hauler != null and guards() and arms.cur == 0 and stamina > 0.12 else 0


## Everything within reach and what the buttons would do with it: [{act (data/controls.json), text, hold, at (world, or
## INF: about ourselves)}]. The first one of an act is what a press of it does.
## known: what prompt() has just said, if somebody asked.
func choices(known: Variant = null) -> Array:
	var out: Array = []
	var say: String = known if known != null else prompt()
	if mode == Mode.DOWN:
		return [{"act": "use", "text": say, "hold": true, "at": Vector3.INF}] if say != "" else []
	if say != "":
		var where := Vector3.INF
		var thing := _in_reach()
		var bug := _tracker()
		var o_ := _care() if bug.is_empty() else {}
		var car := int(boots.call(&"near", self)) if boots != null and bug.is_empty() and o_.is_empty() else 0
		var nook := int(nooks.call(&"near", self)) if nooks != null and car == 0 and mode != Mode.REST else 0
		var note_ := int(purse.call(&"near", self)) if purse != null and holds == 0 and car == 0 and nook == 0 else 0
		var till := int(tills.call(&"near", self)) if tills != null and car == 0 and nook == 0 else 0
		if not bug.is_empty():
			where = bug.at
		elif not o_.is_empty():
			where = o_.at
		elif rack != null and int(rack.call(&"near", self)) != 0:
			where = rack.call(&"handle", int(rack.call(&"near", self)))
		elif car != 0:
			where = boots.call(&"handle", car)
		elif nook != 0:
			where = nooks.call(&"handle", nook)
		elif say == "LIGHT IT":
			where = fuel.call(&"handle", self)
		elif note_ != 0:
			where = purse.call(&"handle", note_)
		elif till != 0:
			where = tills.call(&"handle", till)
		elif holds == 0 and home != null and int(home.call(&"near", self)) != 0:
			where = home.call(&"handle", int(home.call(&"near", self)))
		elif spoils != null and int(spoils.call(&"near", self)) != 0:
			where = spoils.call(&"handle", int(spoils.call(&"near", self)))
		elif holds == 0 and wires != null and int(wires.call(&"near", self)) != 0:
			where = wires.call(&"handle", int(wires.call(&"near", self)))
		elif mode != Mode.REST and holds == 0:
			var o := _offer()
			var l := spots.ladder(at()) if spots != null else -1
			var g := _gate()
			var one := (drags if drags != 0 else _limp()) if o.is_empty() else 0
			if not o.is_empty():
				where = o.get("at", Vector3.INF)
			elif one != 0:
				where = (hauler.call(&"where", one) as Vector3) + Vector3.UP * 0.35
			elif g >= 0:
				where = gates.call(&"handle", g)
			elif not _skylight().is_empty():
				where = _skylight().at
			elif l >= 0:
				where = Vector3(float(spots.ladders[l].x), at().y + 1.5, float(spots.ladders[l].z))
			elif thing != 0:
				where = loose.call(&"middle", thing)
			else:
				var s := spots.row(spots.seat(at()))
				where = Vector3(float(s.x), float(s.y) + (1.1 if String(s.get("kind", "")) == "lean" else 0.55), float(s.z))
		out.append({"act": "use" if o_.is_empty() or float(o_.s) > 0.0 or String(o_.get("key", "")) != "" else "", "text": say, "hold": not o_.is_empty() and float(o_.s) > 0.0, "at": where})
		var g := _gate()
		if g >= 0 and say == "KICK IN" and gates.call(&"pickable", g):
			var pinned := (gates.get(&"tough") as Dictionary).has(g)
			out[-1].text = "UNLOCK IT" if latch.has(g) else ("LET GO ON THE GREEN" if pins == g else "KICK IN, OR HOLD FOR THE PINS") if pinned else "KICK IN, OR HOLD TO PICK THE LOCK" if pick <= 0.0 else "PICKING IT %d%%" % roundi(pick * 100.0)
	if mode == Mode.HANG:
		out.append({"act": "jump", "text": "CLIMB UP", "hold": false, "at": Vector3.INF})
		out.append({"act": "crouch", "text": "LET GO", "hold": false, "at": Vector3.INF})
	if holds != 0:
		out.append({"act": "fire", "text": "THROW", "hold": false, "at": Vector3.INF})
		if boots != null:
			var inside := String(boots.call(&"inside", holds))
			if inside != "":
				out.append({"act": "reload", "text": inside, "hold": false, "at": Vector3.INF})
			if _grip(holds) == "back":
				out.append({"act": "sling", "text": "SLING", "hold": false, "at": Vector3.INF})
	if rides != null and mode in [Mode.GROUND, Mode.COVER, Mode.SWIM] and stun <= 0.0:
		var d: Dictionary = rides.call(&"door_near", at(), forward())
		if not d.is_empty() and (mode != Mode.SWIM or d.has("boat")):
			var handle: Vector3 = d.handle
			if bool(d.get("taken", false)):
				out.append({"act": "enter", "text": "PULL THEM OUT", "hold": false, "at": handle})
				return out
			var sec := int(d.get("sec", 0))
			if sec & Lock.COLD and not keys.has(d.id) and (sec & Lock.LOCKED or sec & Lock.TRIED == 0):
				if sec & Lock.TRIED == 0:
					out.append({"act": "enter", "text": "TRY THE DOOR", "hold": false, "at": handle})
					return out
				if holds != 0:
					out.append({"act": "", "text": "LOCKED", "hold": false, "at": handle})
					return out
				if _talks(sec):
					out.append({"act": "enter", "text": "RELAY BOX: CATCH THE KEY", "hold": true, "at": handle})
				elif sec & Lock.STUCK == 0:
					out.append({"act": "enter", "text": "LOCKED: WORK A SLIM JIM IN", "hold": true, "at": handle})
				if out.is_empty() or out[0].act != "use":
					out.append({"act": "use", "text": "SMASH THE WINDOW", "hold": false, "at": handle})
				return out
			var wheel := bool(rides.call(&"vacant", int(d.id), 0))
			if d.has("bike"):
				out.append({"act": "enter", "text": String(d.bike) if wheel else "GET ON", "hold": false, "at": handle})
				return out
			if d.has("fare"):
				out.append({"act": "enter", "text": "GET ON THE BUS" if String(d.fare) == "bus" else "GET IN THE CAB", "hold": false, "at": handle})
				return out
			out.append({"act": "enter", "text": "DRIVE" if wheel and int(d.seat) < 2 else "GET IN", "hold": false, "at": handle})
			if int(d.seat) == 1 and wheel:
				out.append({"act": "enter", "text": "RIDE ALONG", "hold": true, "at": handle})
	if mode == Mode.BREAK and task == Task.CARE and care != null:
		var w: Dictionary = care.call(&"at_work", self, spot, ride)
		if not w.is_empty():
			out.append({"act": "use", "text": w.text, "hold": true, "fill": clampf(way_t, 0.0, 1.0), "at": w.at})
	elif mode == Mode.BREAK and rides != null:
		var l: Dictionary = rides.call(&"lock", ride, self)
		if not l.is_empty():
			var w := ""
			match task:
				Task.HANDLE: w = "TRY THE DOOR"
				Task.SMASH: w = "SMASH THE WINDOW"
				Task.SLIM: w = "NOW! LET GO" if clicks(l) else "FEEL FOR THE PIN, LET GO WHEN IT CLICKS"
				Task.RELAY: w = "LISTENING FOR THE KEY"
				Task.PULL: w = "PULL IT OUT"
			out.append({"act": "use" if task == Task.SMASH or task == Task.PULL else "enter", "text": w, "hold": true, "fill": clampf(way_t, 0.0, 1.0), "at": l.handle})
	return out


## The pin gives: this is when to let go.
## slack: s before and after that count too. A lost packet makes that much difference between the host and us.
## At the wheel with a cloner: a beep, this is when to let go.
func beeps_now(l: Dictionary) -> bool:
	for t: float in l.get("beeps", PackedFloat32Array()):
		if wire > t - float(l.half) and wire < t + float(l.half) - 0.0002:
			return true
	return false


func clicks(l: Dictionary, slack: float = 0.0) -> bool:
	if mode != Mode.BREAK or task != Task.SLIM or float(l.slim) <= 0.0:
		return false
	var s := (way_t - float(l.click)) * float(l.slim)
	return s >= -slack and s <= Lock.CLICK + slack


func _offer() -> Dictionary:
	return offers.call(at()) if offers.is_valid() and mode in [Mode.GROUND, Mode.COVER] else {}


## What lies on the range's table is always there, so everyone knows the outcome. Of something on the ground there is
## one, and the host says who got it.
func _pick(o: Dictionary) -> void:
	if int(o.id) != 0 and not gives.is_valid():
		return
	var got := arms.take(o.gun, int(o.mag), int(o.spare), o.get("kit", PackedByteArray()))
	if gives.is_valid():
		gives.call(self, o, got[1])


func _grab_ladder(asked: bool) -> bool:
	if spots == null:
		return false
	var i := spots.ladder(at(), 1.0 if asked else 0.75)
	if i < 0:
		return false
	var l: Dictionary = spots.ladders[i]
	var into := Vector3(-sin(float(l.yaw)), 0.0, -cos(float(l.yaw)))
	if not asked and (into.dot(forward()) < 0.6 or l.has("lid") and at().y > float(l.top) - 1.2):      # nobody walks into a manhole
		return false
	spot = i
	mode = Mode.LADDER
	yaw = float(l.yaw)
	velocity = Vector3.ZERO
	_set_stance(Stance.STAND)
	var y := clampf(at().y, float(l.y), float(l.top) - 1.5)
	put(Vector3(float(l.x), y, float(l.z)) - into * LADDER_GAP)
	return true


func _ladder(c: Cmd, pressed: int) -> void:
	var l: Dictionary = spots.ladders[spot]
	var into := Vector3(-sin(float(l.yaw)), 0.0, -cos(float(l.yaw)))
	if pressed & Cmd.B.JUMP:
		mode = Mode.AIR
		_air = 9.0
		_jump = 9.0
		velocity = -into * 2.6 + Vector3.UP * 1.6
		return
	var fast := 1.6 if c.buttons & Cmd.B.SPRINT else 1.0
	var v := c.move.y * LADDER_V * (fast if c.move.y > 0.0 else fast * 1.5)
	velocity = Vector3.UP * v
	var p := at()
	p.y += v * DT
	if p.y > float(l.top) - 1.0:
		var over := Vector3(float(l.x), float(l.top) + 0.06, float(l.z))
		var on := over + into * 0.95
		var ground := _ray(on + Vector3.UP * 0.6, on + Vector3.DOWN * 1.6)
		if not ground.is_empty():
			on.y = (ground.position as Vector3).y + 0.03
		if _room(on, Stance.CROUCH):
			_go(over, on, 0.7, into * 1.0, true)
			return
		p.y = float(l.top) - 1.0
	if p.y < float(l.y):
		p.y = float(l.y)
		mode = Mode.SWIM if p.y < water() - 1.0 else Mode.GROUND
	put(p)


## The window of an attic within reach, {} = none. src/crime/skylights.gd
func _skylight() -> Dictionary:
	if spots == null or spots.skies == null or mode != Mode.GROUND or stun > 0.0 or holds != 0 or drags != 0:
		return {}
	return spots.skies.call(&"near", at())


## Through a window: up to `over`, down on the other side.
func through(over: Vector3, to: Vector3, seconds: float) -> void:
	_set_stance(Stance.STAND)
	_go(over, to, seconds, ((to - at()) * Vector3(1, 0, 1)).normalized() * 0.6, true)


## In a wardrobe, under a bed: nobody sees us. src/crime/hideouts.gd
func hidden() -> bool:
	return mode == Mode.REST and spot >= Spots.HIDE


## A place to hide in within reach, -1 = none.
func hide_near() -> int:
	if spots == null or not spots.hide_near.is_valid() or mode != Mode.GROUND or stun > 0.0 or holds != 0 or drags != 0 or aiming:
		return -1
	return int(spots.hide_near.call(at()))


func _hide() -> bool:
	var i := hide_near()
	if i < 0:
		return false
	var h := spots.row(i)
	_set_stance(Stance.STAND)
	mode = Mode.REST
	spot = i
	yaw = float(h.yaw)
	velocity = Vector3.ZERO
	put(Vector3(h.x, h.y, h.z))
	return true


## to: out on the side of whoever that is; INF: where there is room first.
func leave_hide(to: Vector3 = Vector3.INF) -> void:
	var h := spots.row(spot)
	mode = Mode.GROUND
	spot = -1
	_jump = 9.0
	if h.is_empty():
		return
	var outs: Array = (h.outs as Array).duplicate()
	if to != Vector3.INF:
		outs.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(to) < b.distance_to(to))
	for p: Vector3 in outs:
		if _room(p, Stance.STAND):
			put(p)
			return
	put(outs[0])


func _resting(c: Cmd, pressed: int) -> void:
	velocity = Vector3.ZERO
	if hidden():
		var h := spots.row(spot)
		if h.is_empty() or stun > 0.0 or pressed & (Cmd.B.USE | Cmd.B.JUMP | Cmd.B.COVER):
			leave_hide()
		else:
			put(Vector3(h.x, h.y, h.z))        # a dumpster that is pushed takes us along
			yaw = float(h.yaw)
		return
	if pressed & (Cmd.B.USE | Cmd.B.JUMP) or c.move.length() > 0.6:
		var s := spots.row(spot)
		mode = Mode.GROUND
		_jump = 9.0
		spot = -1
		if s.is_empty():
			return
		if s.has("up"):                # a table in front of it: beside the chair
			put(s.up)
			return
		put(Vector3(s.x, s.y, s.z) + forward() * (0.75 if String(s.get("kind", "")) != "lean" else -0.1) + Vector3.UP * 0.05)


# -------------------------------------------------------------------------------------------------------------- cars
## Into the car whose door is within reach. Everyone who steps this body comes to the same answer, and the host's counts.
func _board() -> bool:
	if rides == null or not mode in [Mode.GROUND, Mode.COVER, Mode.SWIM] or stun > 0.0:
		return false
	var o: Dictionary = rides.call(&"door_near", at(), forward())
	if o.is_empty() or mode == Mode.SWIM and not o.has("boat"):
		return false
	var sec := int(o.get("sec", 0))
	if sec & Lock.COLD and not keys.has(o.id) and (sec & Lock.LOCKED or sec & Lock.TRIED == 0):
		if sec & Lock.TRIED and holds == 0 and _talks(sec):
			_work_on(o, Task.RELAY)
			return true
		if sec & Lock.TRIED and (sec & Lock.STUCK or holds != 0):
			return true                # we know it's locked
		_work_on(o, Task.SLIM if sec & Lock.TRIED else Task.HANDLE)
		return true
	if sec & Lock.LOCKED and not again:
		rides.call(&"touch", int(o.id), "open", self, int(o.seat))
	_get_in(int(o.id), int(o.seat), -1.0 if bool(o.get("taken", false)) else 0.0)
	return true


## We have the box that carries its key's word to it, and it is a car that listens.
func _talks(sec: int) -> bool:
	return gear & Lock.Gear.RELAY != 0 and sec & Lock.TIER >= int(Lock.Gear.row("relay").from)


func _get_in(id: int, seat: int, from: float = 0.0) -> void:
	ride = id
	spot = seat
	wire = 0.0
	mode = Mode.RIDE
	way_t = from
	way_high = false
	aiming = false
	velocity = Vector3.ZERO
	_set_stance(Stance.STAND)
	_collider.disabled = true


# ------------------------------------------------------------------------------------------------------------- break-ins
func _work_on(o: Dictionary, what: Task) -> void:
	ride = int(o.id)
	spot = int(o.seat)
	task = what
	mode = Mode.BREAK
	way_t = 0.0
	aiming = false
	velocity = Vector3.ZERO
	_set_stance(Stance.STAND)


## The window of a car we found locked.
func _smash() -> bool:
	if rides == null or not mode in [Mode.GROUND, Mode.COVER] or stun > 0.0 or holds != 0:
		return false
	var o: Dictionary = rides.call(&"door_near", at(), forward())
	if o.is_empty() or int(o.get("sec", 0)) & (Lock.LOCKED | Lock.TRIED) != Lock.LOCKED | Lock.TRIED or keys.has(o.id):
		return false
	_work_on(o, Task.SMASH)
	return true


## Beside a car, at its lock. Walking away, being hit or the car leaving ends it.
func _breaking(c: Cmd) -> void:
	velocity = Vector3.ZERO
	if task == Task.CARE:
		_caring(c)
		return
	var l: Dictionary = rides.call(&"lock", ride, self) if rides != null else {}
	if l.is_empty() or stun > 0.0 or (l.at as Vector3).distance_to(at()) > 5.0 or c.move.length() > 0.6 and task != Task.SMASH:
		_let_be()
		return
	var to: Vector3 = (l.at as Vector3) - at()
	yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-12.0 * DT))
	var was := way_t
	var held := c.buttons & (Cmd.B.USE if task == Task.PULL else Cmd.B.ENTER) != 0
	match task:
		Task.HANDLE:
			way_t += DT / Lock.TRY
			if way_t >= 1.0:
				_tell_car("tried")
				if int(l.sec) & Lock.LOCKED:
					_let_be()
				else:
					_get_in(ride, spot)
		Task.SLIM:
			var s := float(l.slim)
			if way_t == 0.0:
				_tell_car("slim")
			if not held and clicks(l, 0.15):
				_tell_car("open")
				_get_in(ride, spot)
			elif not held:
				_let_be()
			else:
				way_t += DT / (s if s > 0.0 else 5.0)
				if way_t >= 1.0:
					if s <= 0.0:
						_tell_car("stuck")
						_let_be()
					else:
						way_t = Lock.AGAIN     # slipped off it
		Task.SMASH:
			way_t += DT / Lock.SMASH
			if was < Lock.BREAKS and way_t >= Lock.BREAKS:
				_tell_car("smash")
			if way_t >= 1.0:
				_get_in(ride, spot)
		Task.RELAY:
			way_t += DT / float(Lock.Gear.row("relay").s)
			if way_t >= 1.0:
				_tell_car("relay")
				_let_be()
			elif not held:
				_let_be()
		Task.PULL:
			way_t += DT / float(l.pull)
			if way_t >= 1.0:
				_tell_car("pull")
				_let_be()
			elif not held:
				_let_be()


func _caring(c: Cmd) -> void:
	var w: Dictionary = care.call(&"at_work", self, spot, ride) if care != null else {}
	if w.is_empty() or stun > 0.0 or c.buttons & Cmd.B.USE == 0 or c.move.length() > 0.6:
		_let_be()
		return
	var to: Vector3 = (w.at as Vector3) - at()
	yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-12.0 * DT))
	way_t += DT / float(w.s)
	if way_t >= 1.0:
		var what := spot
		var id := ride
		_let_be()
		care.call(&"done", self, what, id)


func _tell_car(what: String) -> void:
	if not again:
		rides.call(&"touch", ride, what, self, spot)


func _let_be() -> void:
	mode = Mode.GROUND
	ride = 0
	spot = -1
	way_t = 1.0


## In the driver's seat of a car that isn't ours: hold the button until it runs.
func _wire(c: Cmd) -> void:
	var l: Dictionary = rides.call(&"lock", ride, self)
	var say := String(Lock.word(int(l.sec), bool(l.own), gear, float(l.jam), bool(l.app))[0]) if not l.is_empty() else ""
	var beeps: PackedFloat32Array = l.get("beeps", PackedFloat32Array())
	var half := float(l.get("half", 0.0))
	if say == "" or c.buttons & Cmd.B.USE == 0:
		# Letting go in time is what gets a cloner past a beep. What it has stays.
		var least := 0.0
		for t in beeps:
			if say != "" and wire > t - half * 1.15 and wire < t + half:
				wire = t + half
			if wire >= t + half - 0.0001:
				least = t + half
		wire = maxf(wire - DT * 0.25, least) if say != "" else 0.0
		return
	var was := wire
	wire += DT / float(l.start if int(l.sec) & Lock.COLD else Lock.Gear.row("phone").s)
	for t in beeps:
		if was < t + half - 0.0001 and wire >= t + half - 0.0001:
			wire = 0.0
			_tell_car("missed")
			return
	if wire >= 1.0:
		wire = 0.0
		_tell_car("start")


## Carried along. Where to comes from the car.
func _riding(c: Cmd, pressed: int) -> void:
	var p: Dictionary = rides.call(&"place", ride, spot, way_t) if rides != null else {}
	if p.is_empty():
		_step_down()
		return
	velocity = p.vel
	put(p.at)
	yaw = p.yaw
	if way_t < 0.0:                    # someone sits there and has to come out first
		way_t = minf(way_t + DT / TUG_FOR, 0.0)
		if velocity.length() > BAIL:
			_step_down()               # they put their foot down
			velocity = Vector3.ZERO
			stun = 0.4
		return
	if way_high:
		way_t = maxf(way_t - DT / GET_OUT, 0.0)
		if way_t <= 0.0:
			_step_down()
			velocity = p.vel
	elif way_t < 1.0:
		way_t = minf(way_t + DT / GET_IN * float(p.get("quick", 1.0)), 1.0)
		if way_t >= 1.0 and spot == 1 and c.buttons & Cmd.B.ENTER == 0 and bool(rides.call(&"vacant", ride, 0)):
			spot = 0                   # nobody at the wheel: slides over. Holding the button means staying a passenger
			way_t = 0.85
	elif pressed & Cmd.B.ENTER == 0 and not (wire < 0.0 and velocity.length() < 0.4):
		if spot == 0:
			_wire(c)
	elif bool(p.get("fare", false)) and velocity.length() > 0.9:
		wire = 0.0 if wire < 0.0 else -1.0       # the bell: out once it stands (src/traffic/fares.gd)
		if wire < 0.0 and not again:
			rides.call(&"touch", ride, "bell", self, spot)
	else:
		var out: Dictionary = rides.call(&"way_out", ride, spot, _room.bind(Stance.STAND))
		if out.is_empty():
			return                     # both doors are up against something
		spot = int(out.seat)
		if velocity.length() > BAIL:
			var v := velocity
			put(out.at)
			_step_down()
			velocity = v
			landed = maxf(v.length() * 0.7, 0.0)
			fall(Vector3.UP * 0.6, 0.6 + v.length() * 0.05)
		else:
			way_high = true


func _step_down() -> void:
	mode = Mode.GROUND
	ride = 0
	spot = -1
	way_t = 1.0
	way_high = false
	_collider.disabled = false


# ------------------------------------------------------------------------------------------------------------- water
## m: the top of the water where we are.
func water() -> float:
	var p := at()
	return Sea.height(p.x, p.z) if p.y < 6.0 else Sea.level


func _into_water() -> void:
	mode = Mode.SWIM
	velocity.y = maxf(velocity.y, -5.0) * 0.6
	_set_stance(Stance.STAND)


func _swim(c: Cmd, wish: Vector3, pressed: int) -> void:
	if pressed & Cmd.B.ENTER and _board():      # into a boat, over its side
		return
	var p := at()
	var top := water() + FLOAT
	var under := p.y < top - SUNK      # a wave that washes over us is no dive: one comes up again behind it
	var fast := c.buttons & Cmd.B.SPRINT != 0 and not winded
	var want := wish * (3.0 if fast else 1.9)
	# Diving: crouch goes down, jump goes up, and under water you swim where you look.
	if c.stance == Stance.CROUCH and breath > 0.0:
		want.y = -1.9
	elif under and c.buttons & Cmd.B.JUMP or breath <= 0.0:
		want.y = 2.4
	elif under:
		want.y = sin(c.pitch) * c.move.y * 2.0 + 0.25
	else:
		want.y = clampf((top - p.y) * 7.0, -4.0, 4.0)
	if slung != 0:                     # a heavy bag wants to go down, and takes its owner along
		want.y -= clampf((burden() - 9.0) * 0.16, 0.0, 2.8) * (1.0 if under else 0.55)
	var flow := Sea.current(p.x, p.z)
	want += Vector3(flow.x, 0.0, flow.y)
	velocity = velocity.lerp(want, 1.0 - exp(-3.5 * DT))
	_face(c, wish if wish.length() > 0.1 else Vector3.ZERO)
	if _jump < BUFFER and not under:
		if _over(wish.normalized() if wish.length() > 0.3 else forward(), 0.0):
			return
	if _held & Cmd.B.USE and _grab_ladder(true):
		return
	floor_snap_length = 0.0
	move_and_slide()
	if position.y > top + 0.35 or (is_on_floor() and position.y > top + 0.05):
		mode = Mode.GROUND if is_on_floor() else Mode.AIR


# ------------------------------------------------------------------------------------------------------------- cover
func _take_cover(wish: Vector3) -> bool:
	var look := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))
	for dir: Vector3 in [wish.normalized(), forward(), look]:
		if dir.length() < 0.5:
			continue
		var from := at() + Vector3.UP * 0.6
		var hit := _ray(from, from + dir * 1.6)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
			continue
		wall = Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
		mode = Mode.COVER
		_away = 0.0
		return true
	return false


## Low walls make you crouch, tall ones don't. Moves along the wall; pulling away for a moment, or the button, lets go.
func _cover(c: Cmd, wish: Vector3, pressed: int) -> void:
	var p := at()
	var hit := _ray(p + Vector3.UP * 0.6, p + Vector3.UP * 0.6 - wall * 1.7)
	_away = _away + DT if wish.dot(wall) > 0.6 else 0.0
	if hit.is_empty() or pressed & Cmd.B.COVER or _away > 0.22 or _jump < BUFFER:
		mode = Mode.GROUND
		return
	var n: Vector3 = Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
	if n.dot(wall) > 0.5:
		wall = n
	var low := _ray(p + Vector3.UP * 1.45, p + Vector3.UP * 1.45 - wall * 1.7).is_empty()
	# Up over a low wall to shoot, down again after.
	var over := low and ready_to_fire()
	_set_stance(Stance.CROUCH if (low and not over) or (c.stance != Stance.STAND and not over) else Stance.STAND)
	var along := wall.cross(Vector3.UP)
	var go := along * wish.dot(along) * (AIM if stance == Stance.STAND else CROUCH)
	# Stops at the corner instead of sliding out of it.
	if go.length() > 0.05:
		var ahead := p + go.normalized() * 0.35 + Vector3.UP * 0.6
		if _ray(ahead, ahead - wall * 1.7).is_empty():
			go = Vector3.ZERO
	var gap := (p - (hit.position as Vector3)).dot(wall) - RADIUS - 0.04
	velocity = go - wall * clampf(gap * 12.0, -3.0, 4.0) + Vector3.DOWN * 2.0
	move_and_slide()
	velocity.y = 0.0
	if ready_to_fire():
		yaw = lerp_angle(yaw, c.yaw, 0.3)
	else:
		yaw = lerp_angle(yaw, atan2(-wall.x, -wall.z), 0.2)      # back to the wall
	if not is_on_floor() and _ray(p + Vector3.UP * 0.2, p + Vector3.DOWN * 0.5).is_empty():
		mode = Mode.AIR


# ------------------------------------------------------------------------------------------------------------- state
## A number that is the same when two bodies have the same in their hands.
func hands_key() -> int:
	return arms.key() if holds == 0 and slung == 0 else hash(Vector3i(arms.key(), holds, slung))


func snapshot() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(mode | stance << 4 | int(winded) << 6 | int(way_high) << 7)
	b.put_u8(_held)
	b.put_16(spot)
	var p := mark()
	for v: Vector3 in [p, velocity]:
		b.put_float(v.x)
		b.put_float(v.y)
		b.put_float(v.z)
	for f: float in [yaw, stamina, breath, stun, _air, _jump, _rest, _push, strike]:
		b.put_half(f)
	b.put_u8(_hands & 15 | int(drags != 0) << 4 | _walled << 5 | int(thin) << 7)
	b.put_u8(roundi(legs * 100.0))
	b.put_u8(aboard)
	b.put_u16(holds)
	b.put_u16(slung)
	if drags != 0:
		b.put_64(drags)
	arms.write(b)
	if mode == Mode.CLIMB:
		b.put_float(way_t)
		b.put_float(_way_s)
		for v: Vector3 in [_out(_way[0]), _out(_way[1]), _out(_way[2]), _way_v]:
			b.put_float(v.x)
			b.put_float(v.y)
			b.put_float(v.z)
	elif mode == Mode.RISE:
		b.put_float(way_t)
	elif mode == Mode.COVER:
		b.put_float(wall.x)
		b.put_float(wall.z)
		b.put_half(_away)
	elif mode == Mode.RIDE:
		b.put_float(way_t)
		b.put_64(ride)
		b.put_float(wire)
	elif mode == Mode.BREAK:
		b.put_float(way_t)
		b.put_64(ride)
		b.put_u8(task)
	elif mode == Mode.HANG:
		b.put_float(way_t)
		b.put_float(wall.x)
		b.put_float(wall.z)
		var e := _out(edge)
		b.put_float(e.x)
		b.put_float(e.y)
		b.put_float(e.z)
		b.put_half(_away)
	return b.data_array


## False if the bytes aren't a state.
func restore(bytes: PackedByteArray) -> bool:
	if bytes.size() < 80:
		return false
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var head := b.get_u8()
	mode = mini(head & 15, Mode.REEL) as Mode
	stance = mini(head >> 4 & 3, 2) as Stance
	winded = head >> 6 & 1 == 1
	way_high = head >> 7 == 1
	_held = b.get_u8()
	spot = b.get_16()
	var p := _vec(b)
	velocity = _vec(b)
	yaw = b.get_half()
	stamina = b.get_half()
	breath = b.get_half()
	stun = b.get_half()
	_air = b.get_half()
	_jump = b.get_half()
	_rest = b.get_half()
	_push = b.get_half()
	strike = b.get_half()
	_hands = b.get_u8()
	thin = _hands & 128 != 0
	_walled = _hands >> 5 & 3
	var pulls := _hands & 16 != 0
	_hands &= 15
	legs = b.get_u8() / 100.0
	aboard = b.get_u8()
	put(_in(p))
	holds = b.get_u16()
	slung = b.get_u16()
	drags = b.get_64() if pulls else 0
	arms.read(b)
	if mode == Mode.CLIMB:
		way_t = b.get_float()
		_way_s = maxf(b.get_float(), 0.05)
		for i in 3:
			_way[i] = _in(_vec(b))
		_way_v = _vec(b)
	elif mode == Mode.RISE:
		way_t = b.get_float()
	elif mode == Mode.COVER:
		wall.x = b.get_float()
		wall.z = b.get_float()
		_away = b.get_half()
	elif mode == Mode.RIDE:
		way_t = b.get_float()
		ride = b.get_64()
		wire = b.get_float()
	elif mode == Mode.BREAK:
		way_t = b.get_float()
		ride = b.get_64()
		task = mini(b.get_u8(), Task.CARE) as Task
	elif mode == Mode.HANG:
		way_t = b.get_float()
		wall = Vector3(b.get_float(), 0.0, 0.0)
		wall.z = b.get_float()
		edge = _in(_vec(b))
		_away = b.get_half()
	_collider.disabled = mode == Mode.RIDE
	_size()
	return true


static func _vec(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_float()
	var y := b.get_float()
	return Vector3(x, y, b.get_float())
