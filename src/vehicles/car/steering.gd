extends RefCounted
## Steering help for a thumb or keys: the stick asks for a turn, not a wheel angle. Full stick is the turn the tires can
## hold at this speed and a little more, the middle is straight on. The fronts get the lock that turn needs plus a
## correction on the turn the car really makes, so a tail that steps out is steered into by itself. On loose ground the
## tail may swing further before it is caught.

const Wheel := preload("res://src/vehicles/car/wheel.gd")
const ASSIST_V0 := 4.0          # m/s: below this the steering is untouched
const ASSIST_V1 := 12.0         # fully on by here
const ASSIST_HI := 35.0         # a partial setting leans all the way to the help by here
const ASSIST_REACH := 0.95      # full stick = this share of the grip's yaw rate
const ASSIST_KP := 0.22         # rad of steer per rad/s of yaw-rate error
const ASSIST_KI := 0.8          # and per rad of it added up, only while the car turns too little
const ASSIST_BAND := 1.15       # x the peak slip angle: as far as the fronts go
const LOOSE_BAND := 1.6
const LOOSE_ROOM := 0.3
const LOOSE_CATCH := 0.9
const LOOSE_LOCK := 0.12
const GRIP_KNEE_LO := 0.55      # stick: up to here the ask climbs fast,
const GRIP_KNEE_LO_ASK := 0.85  # to this share of the grip;
const GRIP_KNEE_HI := 0.78      # here is the limit, and past it the overdrive zone
const FOLD := 0.62              # rad between car and trailer a full stick asks for, backing up
const FOLD_KP := 1.1            # rad per m of the way, for every rad it is off
const OVER_ASK := 0.5
const OVER := 0.3

var _wound := 0.0               # the integral's lock, rad
var _front := 0.0               # where the front axle is really going, rad
var _out := 0.0


## The share of the grip's turn the stick asks for (1 = the limit, more = past it).
static func grip_ask(s: float) -> float:
	var a := absf(s)
	var f: float
	if a <= GRIP_KNEE_LO:
		f = a / GRIP_KNEE_LO * GRIP_KNEE_LO_ASK
	elif a <= GRIP_KNEE_HI:
		f = lerpf(GRIP_KNEE_LO_ASK, 1.0, (a - GRIP_KNEE_LO) / (GRIP_KNEE_HI - GRIP_KNEE_LO))
	else:
		f = 1.0 + OVER_ASK * OVER * smoothstep(GRIP_KNEE_HI, 1.0, minf(a, 1.0))
	return signf(s) * f


## How far past the band the fronts may go at this stick (1 = the old band).
static func over_band(s: float) -> float:
	return 1.0 + OVER * smoothstep(GRIP_KNEE_HI, 1.0, minf(absf(s), 1.0))


## Backing up with a trailer the stick is for the trailer: its tail goes where the stick points, and in the middle it comes
## in line again. The car does the steering the wrong way round that this takes. (Hitch kinematics: how fast the fold closes
## is the car's turn, the ball swinging out behind its axle, and the trailer following the ball.)
func _back_up(dt: float, c: Node3D, fwd: float) -> void:
	var rig: Vector3 = c.rig
	var v := minf(fwd, -0.6)
	var want := FOLD_KP * absf(v) * (-float(c.stick) * FOLD - rig.z)
	var turn := (want + v * sin(rig.z) / rig.y) / (1.0 + rig.x * cos(rig.z) / rig.y)
	var lock := maxf(float(c._steer_lock), 0.1)
	_out = lerpf(_out, clampf(-atan(float(c.wheelbase) * turn / v) / lock, -1.0, 1.0), 1.0 - exp(-dt / 0.1))
	c.steer_input = _out


## Every tick, before the wheels turn. Changes only c.steer_input.
func help(dt: float, c: Node3D) -> void:
	var a: float = c.steer_help
	var wheels: Array = c.wheels
	var loose := 0.0
	for w: Wheel in wheels:
		loose += w.cover * 0.25
	loose = smoothstep(0.15, 0.6, loose)
	var xf: Transform3D = c.global_transform
	var v := xf.basis.inverse() * (c.linear_velocity as Vector3)
	var fwd := -v.z
	if c.rig.y > 0.0 and c.gear_now() < 0 and fwd < 0.5:
		_front = 0.0
		_wound = 0.0
		_back_up(dt, c, fwd)
		return
	var on := smoothstep(ASSIST_V0, ASSIST_V1, fwd)
	if on <= 0.0 or not (wheels[0].contact or wheels[1].contact):
		_out = c.steer_input
		_front = 0.0
		_wound = 0.0
		return
	# Signs in steer units (+ = right); the yaw turns +y = left. Front axle at -wheelbase/2.
	var wb: float = c.wheelbase
	var arm := wb * 0.5 + (c.center_of_mass as Vector3).z
	var r := -(c.angular_velocity as Vector3).dot(xf.basis.y)
	var bf := atan2(v.x + arm * r, fwd)
	_front = lerpf(_front, bf, 1.0 - exp(-dt / 0.03))
	var mu := 0.0
	for w: Wheel in wheels:
		mu += w.mu_now() * 0.25
	var stick: float = c.stick
	var r_want := grip_ask(stick) * ASSIST_REACH * mu * 9.81 / fwd
	# Yaw past the asked turn (same way) only gets caught beyond the loose mode's room.
	var err := r_want - r
	if loose > 0.0 and signf(r) == signf(r_want) and absf(r) > absf(r_want):
		# The room is the one from before Dec 2026 (stick x the grip's turn), not from the bigger
		# overdriven ask, or full stick on gravel would let the tail go a lot further before the catch.
		var room := absf(stick) * ASSIST_REACH * mu * 9.81 / fwd * LOOSE_ROOM * loose + 0.15 * loose
		err = -signf(r) * maxf(absf(r) - absf(r_want) - room, 0.0)
	# The softer catch is only for steering against the turn (catching), never for adding lock.
	if loose > 0.0 and err * r_want < 0.0:
		err *= lerpf(1.0, LOOSE_CATCH, loose)
	# The feed-forward (wheelbase / speed x the turn) is the lock a car with no tire slip would need;
	# a real car needs more (the understeer gradient), and the bare P term on the yaw error left the
	# car short of the asked turn at speed: full stick at 35 m/s sat at half the fronts' peak slip
	# (Dec 2026 bench), which read as understeer. A slow integral winds on the missing lock while
	# the car turns slower than asked, and bleeds off fast once it turns as fast or faster (the
	# catch stays the P term's). Held inside the band below like the rest.
	if err * r_want > 0.0:
		_wound += ASSIST_KI * err * dt
	else:
		_wound = lerpf(_wound, 0.0, 1.0 - exp(-dt / 0.08))
	var want := wb / fwd * r_want + ASSIST_KP * err + _wound
	# Loose ground only turns the car with the fronts well past the tarmac slip angle (the berm
	# builds with the angle): the asked turn gets that much extra lock up front.
	if loose > 0.0:
		want += stick * LOOSE_LOCK * loose
	var pk: float = 0.5 * (wheels[0].peak_angle_now() + wheels[1].peak_angle_now()) * ASSIST_BAND * over_band(stick)
	if loose > 0.0:
		pk *= lerpf(1.0, LOOSE_BAND, loose)
	var lock := maxf(float(c._steer_lock), 0.1)
	want = clampf(want, _front - pk, _front + pk)
	_wound = clampf(_wound, -pk, pk)
	var assisted := clampf(want / lock, -1.0, 1.0)
	var k := on * pow(a, lerpf(1.6, 0.6, smoothstep(ASSIST_V1, ASSIST_HI, fwd)))
	var target := lerpf(float(c.steer_input), assisted, k)
	# Yaw-rate noise rides the correction; a short filter keeps it off the rack.
	var tau := 0.03 * k
	_out = target if tau <= 0.0001 else lerpf(_out, target, 1.0 - exp(-dt / tau))
	c.steer_input = _out
