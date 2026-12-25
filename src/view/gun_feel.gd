extends RefCounted
## How a gun moves in our own hands, seen through our own eyes: it trails behind the look, sways with the breath, jumps,
## swings with the steps, comes up to the eye, is carried across the chest at a run and pulled in at a wall. `place` is
## where the gun is in front of the camera; `off` is how far its barrel points away from the middle of the view, and
## that is where the bullets go (src/view/play.gd), so what the sights show is true.

const HIP := {"long": Vector3(0.105, -0.175, -0.30), "hand": Vector3(0.085, -0.155, -0.43)}
const LUNGS := 5.0                 # s a breath can be held

var place := Transform3D()
var off := Vector2.ZERO            # radians: left, up
var lungs := 1.0
var holding := false
var tuck := 0.0                    # 0 .. 1 against a wall
var _lag := Vector2.ZERO
var _lag_v := Vector2.ZERO
var _jolt := Vector3.ZERO          # up, side (radians), back (m)
var _jolt_v := Vector3.ZERO
var _was := Vector2.INF            # where we looked last frame
var _t := 0.0
var _step := 0.0
var _walk := 0.0
var _run := 0.0
var _drop := 0.0                   # from a landing
var _vy := 0.0
var _draw := 1.0


## The gun is another one now.
func fresh() -> void:
	_draw = 1.0
	_jolt = Vector3.ZERO
	_jolt_v = Vector3.ZERO


func kick(by: Vector2, weight: float) -> void:
	_jolt_v += Vector3(deg_to_rad(by.y) * 14.0, -deg_to_rad(by.x) * 12.0, 0.16 + by.y * 0.22 / maxf(weight, 1.0) * 2.0)


## look: yaw, pitch. still: 0 .. 1 from what they lean on. room: m in front of the eye. hold: wants to hold the breath.
func update(delta: float, g: Dictionary, ads: float, look: Vector2, vel: Vector3, stance: int, stamina: float, room: float, hold: bool, loaded: float, drawing: float, running: bool) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	if _was == Vector2.INF:
		_was = look
	var by := Vector2(wrapf(look.x - _was.x, -PI, PI), look.y - _was.y)
	_was = look
	var long := String(g.slot) == "long"
	var heavy := clampf(float(g.weight) / 3.4, 0.3, 1.6)
	var s := smoothstep(0.0, 1.0, ads)
	# Behind the look, then over it a little.
	_lag -= by * lerpf(0.42, 0.13, s) * sqrt(heavy)
	_lag = _lag.limit_length(lerpf(0.10, 0.022, s))
	for i in 2:                        # small steps: stiff springs and slow frames
		var d := delta * 0.5
		_lag_v += (-_lag * 190.0 / heavy - _lag_v * 17.0) * d
		_lag += _lag_v * d
		_jolt_v += (-_jolt * Vector3(260.0, 260.0, 420.0) - _jolt_v * Vector3(19.0, 19.0, 26.0)) * d
		_jolt += _jolt_v * d
	# The breath, and how long it can be held.
	holding = hold and ads > 0.6 and lungs > 0.0 and (lungs > 0.25 or holding)
	lungs = clampf(lungs + delta * (-1.0 / LUNGS if holding else 1.0 / (LUNGS * 0.8)), 0.0, 1.0)
	var calm: float = [1.0, 0.62, 0.3 if not bool(g.get("rest", false)) else 0.05][stance]
	var sway := float(g.get("sway", 1.0)) * calm * lerpf(1.9, 1.0, stamina) * (0.14 if holding else lerpf(1.7, 1.0, smoothstep(0.0, 0.4, lungs))) * lerpf(0.005, 0.0034, s) * (1.0 if long else 1.25)
	var wander := Vector2(sin(_t * 0.83) + 0.5 * sin(_t * 1.91 + 1.3) + 0.2 * sin(_t * 4.7), sin(_t * 1.27 + 0.6) + 0.45 * sin(_t * 2.33) + 0.2 * sin(_t * 5.3 + 2.0)) * sway
	# Steps.
	var speed := Vector2(vel.x, vel.z).length()
	_walk = lerpf(_walk, clampf(speed / 4.3, 0.0, 1.4), 1.0 - exp(-9.0 * delta))
	_run = move_toward(_run, 1.0 if running and ads < 0.1 and loaded < 0.0 else 0.0, delta / 0.22)
	_step += delta * (5.2 + 1.5 * speed) * float(speed > 0.3)
	var gait := _walk * lerpf(1.0, 0.16, s)
	var swing := Vector2(sin(_step), absf(cos(_step)) - 0.6) * gait
	_drop = lerpf(_drop, clampf(-vel.y * 0.012, -0.05, 0.07) + (0.05 if _vy < -2.5 and vel.y > -0.5 else 0.0), 1.0 - exp(-14.0 * delta))
	_vy = vel.y
	_draw = move_toward(_draw, 1.0 if drawing > 0.12 else 0.0, delta / 0.2)
	var cm := absf(float(g.muzzle[2])) + 0.36
	tuck = lerpf(tuck, clampf((cm - room) / 0.34, 0.0, 1.0) if loaded < 0.0 else 0.0, 1.0 - exp(-12.0 * delta))

	off = _lag * lerpf(1.0, 0.8, s) + wander + Vector2(_jolt.y, _jolt.x * lerpf(1.0, 0.55, s)) + Vector2(swing.x * 0.006, swing.y * 0.008) * lerpf(1.0, 0.7, s)
	var turn := Basis(Vector3.UP, off.x) * Basis(Vector3.RIGHT, off.y)
	var eye := Vector3(0, -0.12, -0.3)
	if g.has("sight"):
		eye = Vector3(0, -float(g.sight.y), -float(g.sight.eye))
	var hip: Vector3 = HIP["long" if long else "hand"]
	var at := hip.lerp(eye, s)
	at = at.lerp(turn * at, s)
	at.z += _jolt.z * lerpf(0.9, 0.42, s)
	at += Vector3(swing.x * 0.011 - _lag.x * 0.25 * (1.0 - s), swing.y * 0.012 - _drop, 0.0) * lerpf(1.0, 0.25, s)
	var b := turn * Basis(Vector3.BACK, (_lag.x * 1.4 + swing.x * 0.02) * lerpf(1.0, 0.35, s) + lerpf(0.0, 0.18, s * (1.0 - s) * 4.0))
	# Away from the eye: across the chest, up at a wall, out of the pocket, over to the new magazine.
	var r := smoothstep(0.0, 1.0, _run)
	if r > 0.0:
		var across := Basis(Vector3.UP, 0.82 if long else 0.15) * Basis(Vector3.RIGHT, -0.38 if long else 0.75) * Basis(Vector3.BACK, 0.25)
		b = b.slerp(across * Basis(Vector3.BACK, swing.x * 0.06), r).orthonormalized()
		at = at.lerp(Vector3(0.10, -0.17, -0.27) if long else Vector3(0.13, -0.2, -0.34), r) + Vector3(swing.x * 0.022, swing.y * 0.026, 0.0) * r
	if tuck > 0.01:
		var k := tuck * (1.0 - 0.35 * s)
		b = b * Basis(Vector3.RIGHT, 1.05 * k)
		at += Vector3(0.0, -0.07, 0.12) * k
	if _draw > 0.0:
		var k := smoothstep(0.0, 1.0, _draw)
		b = b * Basis(Vector3.RIGHT, -0.75 * k) * Basis(Vector3.BACK, -0.35 * k)
		at += Vector3(0.02, -0.26, 0.08) * k
	if loaded >= 0.0:
		var k := smoothstep(0.0, 0.10, loaded) * (1.0 - smoothstep(0.88, 1.0, loaded)) if not bool(g.get("by_one", false)) else 1.0
		var nudge := sin(clampf((loaded - 0.6) / 0.09, 0.0, 1.0) * PI) if not bool(g.get("by_one", false)) else 0.0
		b = b * Basis(Vector3.BACK, (0.55 if long else 0.35) * k) * Basis(Vector3.RIGHT, (0.24 if long else 0.34) * k)
		at += Vector3(-0.03, 0.035, 0.03) * k + Vector3(0, 0.014, 0.0) * nudge
	place = Transform3D(b.orthonormalized(), at)
	if r > 0.0 or tuck > 0.05 or _draw > 0.0:
		off = off.lerp(Vector2.ZERO, maxf(maxf(r, tuck), _draw))


## Not pointing at anything: at a run, at a wall, coming out of the pocket.
func lowered() -> bool:
	return _run > 0.3 or tuck > 0.4 or _draw > 0.5
