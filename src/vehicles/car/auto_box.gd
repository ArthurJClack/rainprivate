extends RefCounted
## What an automatic thinks and how its shifts feel. Picks the gear from the pedal and the road speed like the real shift
## maps do, then works the shift: the pull dips while one clutch hands over to the other, and the ratio slides from the old
## gear's to the new one's while the revs come down (or flare up, on a kickdown). Also the converter's lockup clutch, the
## one-way clutches that let old boxes coast, the thump of D going in, and how hot the oil gets.
##
## The numbers are data/vehicles/gearboxes.json. The torque itself is worked out in drivetrain.gd `step` (and native/),
## which gets tc_lock, box_ratio, box_share and freewheel from here once a tick.

const Drivetrain := preload("res://src/vehicles/car/drivetrain.gd")
const PATH := "res://data/vehicles/gearboxes.json"
const KICK := 0.92                 # the pedal past this: the switch under the carpet
const COOK := 135.0                # C: from here the oil thins and the shifts go soft
const BURN := 165.0                # C: and here it hardly pulls
const HEAT := 52000.0              # J the oil and the case take for a degree
const LOW := 2                     # the highest gear in L
static var _data: Dictionary = {}

var style: Dictionary
var hold := false                  # the lever is in L
var locked := 0.0                  # the lockup clutch, 0 .. 1
var oil_c := 60.0
var cut := 0.0                     # share of the engine the box takes back right now
var creep := 0.0                   # throttle it gives by itself
var _d: Drivetrain
var _foot := 0.0                   # the pedal as the box feels it: down at once, up slowly
var _hard := 0.0                   # s left of staying in gear after a hard foot came up
var _pull := 0.0                   # N it takes to keep this speed: air, hill, whatever hangs on the hitch
var _v := 0.0
var _acc := 0.0
var _want := 0                     # the gear it would rather have, and for how long it has wanted it
var _wanted := 0.0
var _from := 0.0                   # ratio the shift under way started from
var _kind := 0                     # of that shift: 1 up, -1 down, 0 D or R going in
var _busy := false


static func style_of(id: String, box_kind: String) -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data.styles[String((_data.cars as Dictionary).get(id, _data.kinds.get(box_kind, "electronic")))]


func setup(d: Drivetrain, p_style: Dictionary) -> void:
	_d = d
	style = p_style
	if d.tc_k > 0.0:
		d.tc_lock = 0.0
	d.gear_changed.connect(_began)


static func _at(two: Array, k: float) -> float:
	return lerpf(float(two[0]), float(two[1]), k)


## Revs at which it leaves gear g with the pedal there.
func up_at(g: int, foot: float) -> float:
	var top := minf(_d.redline, _d.rev_limit)
	return lerpf(top * float(style.up[0]), _d.up_rpm_full(g), pow(clampf(foot / KICK, 0.0, 1.0), float(style.up[1])))


## Once a tick, before drivetrain.update. road: rad/s of the driven wheels as the car's speed has it; drive: the lever is
## in D or L; mass: everything it pulls along, for the hill.
func tick(dt: float, pedal: float, brake: float, speed: float, radius: float, drive: bool, mass: float) -> void:
	var d := _d
	# The pedal as the box feels it, and what the road asks for.
	if _foot > 0.6 and pedal < 0.15:
		_hard = float(style.lift)
	_hard = maxf(_hard - dt, 0.0) if pedal < 0.5 else 0.0
	_foot += (pedal - _foot) * (1.0 - exp(-dt / (0.06 if pedal > _foot else 0.45)))
	_acc = lerpf(_acc, (speed - _v) / dt, 1.0 - exp(-dt / 0.4))
	_v = speed
	if not d.is_shifting() and brake < 0.02:
		_pull = lerpf(_pull, d.shaft_torque / maxf(radius, 0.1) - mass * _acc, 1.0 - exp(-dt / 0.9))
	if drive and d.gear > 0 and not d.is_shifting():
		_think(dt, pedal, brake, absf(speed) / maxf(radius, 0.1), radius)
	_work(dt, pedal, brake, absf(speed) / maxf(radius, 0.1))
	# Rolling to a stop the idle valve is held ready: without it the revs sag to half before it catches them.
	if pedal < 0.03 and d._idle_i < 0.0:
		d._idle_i = 0.0
	# Two clutches and no oil: at a crawl it slips one for you, or it wouldn't creep.
	creep = 0.0
	if d.tc_k <= 0.0 and drive and brake < 0.05 and d.running:
		creep = 0.42 * (1.0 - smoothstep(0.8, 2.0, absf(speed)))


func _think(dt: float, pedal: float, brake: float, road: float, radius: float) -> void:
	var d := _d
	var to := _best(pedal, brake, road, radius)
	if to != _want:
		_want = to
		_wanted = 0.0
	_wanted += dt
	if to == d.gear:
		return
	# Right after a shift it waits a moment before it takes it back; the limiter and the floor don't wait.
	var rush := d.rpm() > minf(d.redline, d.rev_limit) * 0.97 or pedal > KICK and to < d.gear
	var rest := 0.35 if rush else (1.3 if (to > d.gear) != (d.gear > d.shift_from) else 0.55)
	if _wanted >= float(style.think) * (0.5 if rush else 1.0) and d.since_shift > rest:
		d.shift_to(to, _v)


## The gear for this pedal at this speed.
## Looks a moment ahead, so that flat out the next gear is on its way before the limiter.
func _best(pedal: float, brake: float, road: float, radius: float) -> int:
	var d := _d
	var g := d.gear
	var most := mini(LOW, d.gears.size()) if hold else d.gears.size()
	var top := minf(d.redline, d.rev_limit)
	var at := func(n: int) -> float: return road * d.gear_ratio(n) / Drivetrain.RPM_TO_RAD
	var foot := maxf(_foot, 0.12)
	# L means it: down as soon as the engine can take the revs, and up again only to save it.
	if hold:
		if g > most:
			return g - 1 if at.call(g - 1) < top * 0.92 else g
		if g > 1 and at.call(g - 1) < top * (0.62 if pedal < 0.1 else 0.45 + 0.4 * pedal):
			return g - 1
		return g + 1 if g < most and at.call(g) > top * 0.93 else g
	# Wheels that spin on the limiter get the next gear, whatever the road says.
	if g < most and d.rpm() > top * 0.98 and road * d.gear_ratio(g) > d.omega_e * 0.55:
		return g + 1
	var soon: float = at.call(g) * (1.0 + clampf(_acc * (float(style.think) + 0.12) / maxf(absf(_v), 3.0), 0.0, 0.12))
	if g < most and soon > up_at(g, foot) and _hard <= 0.0 and brake < 0.25:
		# Not into a gear that couldn't hold this speed: that is how a box hunts on a hill.
		var next: float = at.call(g + 1)
		var has := d.torque_on(maxf(next, d.idle_rpm)) * Drivetrain.breath(clampf(pedal + 0.2, 0.3, 1.0), next / top) * d.gear_ratio(g + 1) * d.efficiency / maxf(radius, 0.1)
		if next > d.idle_rpm * 1.25 and (has > _pull or pedal < 0.05 or at.call(g) > top * 0.9):
			return g + 1
	var back := _at(style.back, clampf(foot, 0.0, 1.0))
	var to := g
	while to > 1:
		var low: float = at.call(to - 1)
		var line := up_at(to - 1, foot) * back
		if brake > 0.35 and pedal < 0.05:
			line = maxf(line, top * float(style.brake))
		if low > minf(line, top * 0.93):
			break
		to -= 1
		if pedal <= KICK and g - to >= 1:      # one at a time, two only through the floor
			break
	return maxi(to, g - 2)


## shift_to has just taken the old gear out.
func _began(g: int) -> void:
	var d := _d
	if g == 0:
		_busy = false
		return
	var was := d.shift_from
	_kind = 0 if was == 0 or signi(was) != signi(g) else signi(g - was) * signi(g)
	_from = d.box_ratio if _busy and d.box_ratio != 0.0 else d.gear_ratio(was)
	_busy = true
	var firm := clampf(_foot, 0.0, 1.0)
	var s := 0.7 if _kind == 0 else _at(style.up_s if _kind > 0 else style.down_s, firm)
	if d.tc_k > 0.0:
		s *= 1.0 + 0.8 * smoothstep(COOK, BURN, oil_c)
	elif _kind == 0:
		s = 0.2
	d.shift_len = s
	d.shift_timer = s


func _work(dt: float, pedal: float, brake: float, road: float) -> void:
	var d := _d
	cut = 0.0
	if d.tc_k <= 0.0:                  # two clutches and no oil to slip: the shift is the drivetrain's own
		return
	var share := 1.0
	var ratio := d.gear_ratio(d.gear)
	if d.is_shifting() and _busy:
		var p := clampf(1.0 - d.shift_timer / maxf(d.shift_len, 0.01), 0.0, 1.0)
		var to := d.gear_ratio(d.pending_gear)
		var dip := float(style.dip)
		if _kind > 0:
			# Up: a dip, then the revs come down through the clutch and push for a moment.
			ratio = lerpf(_from, to, smoothstep(0.25, 1.0, p))
			share = 1.0 - dip * smoothstep(0.0, 0.22, p) * (1.0 - smoothstep(0.35, 0.7, p))
			cut = float(style.cut) * smoothstep(0.15, 0.35, p) * (1.0 - smoothstep(0.75, 1.0, p)) * _foot
		elif _kind < 0:
			# Down: the old clutch lets go, the engine runs up by itself, and only then does it pull.
			ratio = lerpf(_from, to, smoothstep(0.05, 0.85, p))
			var loss := minf(dip * 1.7, 0.8)
			share = 1.0 - loss * smoothstep(0.0, 0.15, p) * (1.0 - smoothstep(0.7, 1.0, p))
		else:
			# D or R going in: nothing, and then the band grabs.
			ratio = to
			share = pow(smoothstep(0.45, 1.0, p), 1.0 / maxf(float(style.bump), 0.2))
	else:
		_busy = false
	d.box_ratio = ratio
	# Which gears have a one-way clutch in them: only an old box lets go when the foot comes up, and never in L.
	d.freewheel = not hold and d.gear > 0 and d.gear <= int(style.coast) and pedal < 0.05
	# Lockup: gentle at first, off for a hill, a hard foot, the brake and a shift down.
	var g := d.gear
	var lock: Array = style.lock
	var on := g >= int(lock[0]) and _v > float(lock[1]) and pedal < float(lock[2]) and brake < 0.1 and oil_c > 45.0 and road * absf(ratio) > d.idle_rpm * 1.75 * Drivetrain.RPM_TO_RAD
	if locked > 0.5 and pedal < 0.03 and int(style.coast) > 1:
		on = false                     # the old ones let go when you lift
	locked = move_toward(locked, 1.0 if on else 0.0, dt * (1.6 if on else 7.0))
	d.tc_lock = locked * locked * 0.8 if g != 0 else 0.0
	# The oil takes what the converter doesn't pass on, and gives it to the cooler.
	var goes_in := d.clutch_torque * d.omega_e
	var comes_out := d.shaft_torque * road * signf(ratio)
	oil_c += clampf(goes_in - comes_out, 0.0, 200000.0) * 0.8 * dt / HEAT
	oil_c -= (oil_c - 55.0) * (0.0022 + 0.00011 * minf(absf(_v), 40.0)) * dt
	oil_c = minf(oil_c, 190.0)
	d.box_share = share * (1.0 - 0.45 * smoothstep(COOK + 10.0, BURN + 10.0, oil_c))
