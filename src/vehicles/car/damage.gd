extends RefCounted
## Mechanical damage, electrics and water in the engine (one per car: Car.damage). Everything here
## is a handful of numbers per car per physics tick - no rays, no loops over the world - so the AI
## and every remote car can carry it as cheaply as the player.
##
## WHAT BREAKS
##   flat spots   a tire locked and dragged along hard ground grinds a flat into its tread: a thump
##                once a revolution (through the suspension, the seat, the steering) and a shimmy
##                that rises with speed. Per tire, mm deep, up to 5. Gone with a new tire.
##   arms         a hard hit to a corner bends its suspension (camber and toe knocked out, the car
##                pulls and that tire scrubs); a big one breaks it - the wheel flops, the corner sits
##                on its bump stop and the car is crabbing home. 0..1 per corner, 1 = broken.
##   rack         front-end hits bend the steering: the wheel is off center (the car pulls), less
##                lock, more play. 0..1.
##   driveshafts  CV joints wear under power at full lock, and a spinning wheel landing hard shocks
##                the shaft. At 0 it snaps: that wheel turns freely, and with an open diff the whole
##                axle goes with it - the engine just revs. Worn ones click on lock under power.
##                Health 1..0 per driven corner.
##   gearbox      a manual shift with the clutch out and the revs wrong grinds (the gear doesn't go
##                in) and chips teeth; money shifts and driveline shocks chip them too. A chipped
##                gear jumps out under load, a broken one won't go in at all. 0..1 per forward gear.
##   water        drive into water deeper than the air intake (deeper still with the bow wave at
##                speed) and the engine swallows it: hydrolock - it stops dead, may bend a rod, and
##                won't turn over until it's drained. Shallower, a wet ignition misfires and can
##                drown the engine until it dries out.
##   electrics    a 45 Ah battery and an alternator that only charges above idle. Lights, fans,
##                wipers and the starter draw on it; a dead alternator runs the battery down (over a
##                few events - it carries over), dim lights first, then no start (bump start it). A
##                tired wiring loom cuts out on big bumps.
const BATTERY_AH := 45.0
const GRIND_RPM := 380.0          # a clutchless shift this far off the gear's revs grinds
const GRIND_RPM_DOG := 1100.0     # ... on a dog / sequential box (no synchros: made for clutchless shifts)
const INTAKE_H := 0.5             # m above the ground, if the car file doesn't say
const LANDING_K := 0.35           # share of an upward (landing) knock that reaches the arms / rack
const IGNITION_H := 0.34          # m: where water starts to get at the distributor / coil packs

signal warned(kind: String)
signal grind(strength: float)         # gear teeth meeting at the wrong speed

const Drivetrain := preload("res://src/vehicles/car/drivetrain.gd")
const Wheel := preload("res://src/vehicles/car/wheel.gd")

var car: Node3D
var on := true                        # things can break. Water and electrics stay real without it

# --- carried over between events
var flat_mm := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var arm := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var arm_dir := PackedFloat32Array([1.0, -1.0, 1.0, -1.0])   # which way each corner got bent
var rack := 0.0
var rack_pull := 0.0               # steering units the wheel sits off center
var shaft := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
var gears := PackedFloat32Array()
var battery := 1.0                 # charge 0..1
var alternator := 1.0              # 0 = dead
var loom := 0.0                    # wiring condition: 0 good .. 1 falling apart
var shell := 1.0                   # the body shell's twist stiffness left after crash creases (chassis.gd)

# --- this stage only
var water := 0.0                   # in the intake / cylinders: 1 = hydrolocked
var wet_ign := 0.0                 # how wet the ignition is: misfires from 0.3, drowned at 1
var volts := 12.6
var lamp_k := 1.0                  # headlamp brightness from the voltage (halogens dim fast)
var misfire := 0.0                 # 0..1 this tick (for sound / feel)
var hydrolocked := false
var _drain_t := 0.0
var _cut_t := 0.0                  # ignition cut by a bad connection
var _was_contact := PackedByteArray([1, 1, 1, 1])
var _prev_omega := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _click_t := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _rng := RandomNumberGenerator.new()
var _volts_t := 0.0
var _lamp_applied := 1.0
var _broken_told := {}


func setup(c: Node3D, rng_seed: int) -> void:
	car = c
	_rng.seed = rng_seed
	gears.resize(car.drivetrain.gears.size())
	gears.fill(0.0)


func state() -> Dictionary:
	return {"flat": Array(flat_mm), "arm": Array(arm), "arm_dir": Array(arm_dir), "rack": rack, "rack_pull": rack_pull, "shaft": Array(shaft), "gears": Array(gears),
		"battery": battery, "alternator": alternator, "loom": loom, "shell": shell}


func restore(m: Dictionary) -> void:
	flat_mm = PackedFloat32Array(m.flat as Array)
	arm = PackedFloat32Array(m.arm as Array)
	arm_dir = PackedFloat32Array(m.arm_dir as Array)
	shaft = PackedFloat32Array(m.shaft as Array)
	gears = PackedFloat32Array(m.gears as Array)
	for k: String in ["rack", "rack_pull", "battery", "alternator", "loom", "shell"]:
		set(k, float(m[k]))
	for i in 4:
		_apply_arm(i)
		_apply_flat(i)
	_apply_shafts()
	_apply_gears()
	car.twist_scale = shell
	car._twist_look()


## As a body shop hands it back: straight wheels, arms and rack.
func mend() -> void:
	for i in 4:
		flat_mm[i] = 0.0
		arm[i] = 0.0
		shaft[i] = 1.0
		var w: Wheel = car.wheels[i]
		w.rim_bend = 0.0
		w.bent_toe = 0.0
		w.bent_camber = 0.0
		w.leak = 0.0
		w.psi_cold = maxf(w.psi_cold, 32.0)
		w.flat = false
		_apply_arm(i)
		_apply_flat(i)
	_apply_shafts()
	rack = 0.0
	rack_pull = 0.0
	shell = 1.0
	car.twist_scale = 1.0
	car._twist_look()
	car.fluids.radiator_leak = 0.0


# ------------------------------------------------------------------ per tick

## After the drivetrain substeps (so this tick's wheel spins and torques are in).
func tick(dt: float, throttle: float) -> void:
	var dtr: Drivetrain = car.drivetrain
	var spd := absf(car.speed)
	for i in car.wheels.size():
		var w: Wheel = car.wheels[i]
		# Flat spots: locked and dragged on hard ground.
		if on and w.contact and absf(w.v_long) > 4.0 \
				and absf(w.omega * w.radius) < 0.4 and w.cover < 0.3 and w.surface != "ice":
			var heat := 1.0 + clampf((w.tyre_temp - 60.0) / 80.0, 0.0, 1.0)
			if flat_mm[i] < 0.05:
				w._flat_at = w.spin_angle      # the patch that's on the road now is the one being ground
			flat_mm[i] = minf(flat_mm[i] + absf(w.v_long) * dt * 0.025 * heat * clampf(w.load / maxf(w.nominal_load, 1.0), 0.3, 1.8), 5.0)
			_apply_flat(i)
		# Curbs, rocks, the far side of a pothole (wheel.gd damage_hit leaves its severity here).
		if w.struck > 0.0:
			if on and w.struck > 1.5 and _rng.randf() < 0.25 + 0.2 * (w.struck - 1.5):
				_bend_arm(i, (w.struck - 1.5) * 0.22 * _rng.randf_range(0.5, 1.2))
			if on:   # the hub flexes and shoves the caliper pistons back: the next press goes long
				car.brakes_hyd.knock_back(i, w.struck)
			w.struck_landing = false
			if loom > 0.15 and _rng.randf() < loom * 0.35:
				_cut_t = _rng.randf_range(0.08, 0.4) * loom
			w.struck = 0.0
		# Driveshafts.
		if w.driven and not w.shaft_broken and on:
			var t := absf(w.drive_torque)
			if w.front and t > 250.0:
				var lock := absf(w.steer_angle)
				if lock > 0.32:
					shaft[i] -= t / 1000.0 * (lock - 0.32) * dt * 0.025
			# A wheel spinning fast that lands: the shaft takes the whole shock of stopping it.
			var landed := w.contact and _was_contact[i] == 0
			if landed:
				var mis := absf(w.omega * w.radius - w.v_long)
				if mis > 7.0 and dtr.engagement > 0.6:
					shaft[i] -= (mis - 7.0) * 0.012 * clampf(w.load / maxf(w.nominal_load, 1.0), 0.5, 2.5)
			if shaft[i] < 0.35 and w.front and absf(w.steer_angle) > 0.3 and t > 150.0:
				# A worn CV joint: click, click, click under power on lock.
				_click_t[i] -= dt
				if _click_t[i] <= 0.0:
					_click_t[i] = clampf(PI / maxf(absf(w.omega), 1.0), 0.06, 0.5)
					dtr.clunk.emit(0.25)
			if shaft[i] <= 0.0:
				shaft[i] = 0.0
				_apply_shafts()
				dtr.clunk.emit(2.0)
				_warn("driveshaft")
		_was_contact[i] = 1 if w.contact else 0
		_prev_omega[i] = w.omega
	_gearbox_tick(dt)
	_water_tick(dt, throttle, spd)
	_electrics_tick(dt)
	# What reaches the crank this tick: the engine's own health (fluids, fuel) times the ignition.
	misfire = 0.0
	if _cut_t > 0.0:
		_cut_t -= dt
		misfire = 1.0
	elif wet_ign > 0.3:
		var m := smoothstep(0.3, 1.0, wet_ign)
		misfire = m * (0.5 + 0.5 * _rng.randf())
	if misfire > 0.0:
		dtr.health *= 1.0 - misfire * 0.85


func _gearbox_tick(dt: float) -> void:
	var dtr: Drivetrain = car.drivetrain
	var g := dtr.gear
	if g < 1 or g > gears.size():
		return
	if on and dtr.over_rev > 0.0:
		gears[g - 1] = minf(gears[g - 1] + dtr.over_rev * 0.6 * dt, 1.0)
		_apply_gears()
	# A chipped gear under load works itself out of mesh.
	var chip := gears[g - 1]
	if chip > 0.5 and dtr.engagement > 0.9 and not dtr.is_shifting():
		var loadk := clampf(absf(dtr.clutch_torque) / maxf(dtr.clutch_capacity * 0.6, 1.0), 0.0, 1.5)
		if _rng.randf() < (chip - 0.5) * 1.2 * loadk * dt:
			dtr.shift_to(0, car.speed)
			grind.emit(0.6)
			_warn("gearbox")


## The driver asks for gear `g` (car.gd input). Returns false when it doesn't go in (grind).
func allow_shift(g: int, clutch_down: bool) -> bool:
	if g < 1 or not on:
		return true
	var dtr: Drivetrain = car.drivetrain
	if g <= gears.size() and gears[g - 1] >= 1.0:
		grind.emit(1.0)
		_warn("gear_broken")
		return false
	if clutch_down:
		return true
	# Clutchless: fine if the revs match what the new gear wants (rev-matched / floated shifts).
	var road := 0.0
	var n := 0
	for w: Wheel in car.wheels:
		if w.driven and w.contact:
			road += absf(w.omega)
			n += 1
	if n == 0:
		return true
	var want := road / n * absf(dtr.gear_ratio(g)) * 60.0 / TAU
	var mis := absf(want - dtr.rpm())
	# A dog box has no synchros to fight: the dogs slam in across a much wider window (the crack of it
	# is car_sfx.gd's engagement sound), they only bounce off when it's way out.
	if mis < (GRIND_RPM_DOG if dtr.box_kind in ["dog", "seq"] else GRIND_RPM):
		return true
	grind.emit(clampf(mis / 2500.0, 0.3, 1.0))
	if g <= gears.size():
		gears[g - 1] = minf(gears[g - 1] + clampf((mis - GRIND_RPM) / 9000.0, 0.0, 0.25), 1.0)
		_apply_gears()
	dtr.shift_to(0, car.speed)
	return false


func _water_tick(dt: float, throttle: float, spd: float) -> void:
	var dtr: Drivetrain = car.drivetrain
	# How deep it is where the nose is, plus the bow wave pushed up in front of the car.
	var depth := 0.0
	for w: Wheel in car.wheels:
		if w.front:
			depth = maxf(depth, w.feature_water)
	var d_eff := depth + minf(depth * 0.004 * spd * spd, 0.35) if depth > 0.02 else 0.0
	if hydrolocked:
		_drain_t -= dt
		if _drain_t <= 0.0:
			hydrolocked = false
			water = 0.0
			if not (car.fluids and car.fluids.seized):
				dtr.seized = false
		return
	if dtr.running and d_eff > INTAKE_H:
		# Engine vacuum: once the intake is under, it drinks fast.
		water += (d_eff - INTAKE_H) / 0.03 * (0.5 + throttle) * clampf(dtr.rpm() / 3000.0, 0.6, 2.0) * dt
		if water >= 1.0:
			_hydrolock()
			return
	else:
		water = maxf(water - 0.08 * dt, 0.0)
	# The ignition: wading, or a big splash through the grille at speed.
	var wet_in := maxf(d_eff - IGNITION_H, 0.0) * 1.5 + (0.4 if depth > 0.06 and spd > 14.0 else 0.0)
	if wet_in > 0.0:
		wet_ign = minf(wet_ign + wet_in * dt, 1.2)
	else:
		var hot := clampf((car.fluids.coolant_temp - 60.0) / 40.0, 0.2, 1.0) if car.fluids else 0.5
		wet_ign = maxf(wet_ign - 0.035 * hot * dt, 0.0)
	if wet_ign >= 1.0 and dtr.running:
		dtr.running = false
		dtr.stalled.emit()
		loom = minf(loom + 0.03, 1.0)
		_warn("drowned")
	dtr.no_start = wet_ign > 0.65 or (battery < 0.04 and not dtr.running)


func _hydrolock() -> void:
	var dtr: Drivetrain = car.drivetrain
	hydrolocked = true
	_drain_t = 25.0
	water = 1.0
	dtr.running = false
	dtr.omega_e = 0.0
	dtr.seized = true          # won't turn over with water in the cylinders
	dtr.stalled.emit()
	dtr.clunk.emit(2.0)
	if car.fluids and car.fluids.breaks:
		# Water doesn't compress: a rod or two take the hit.
		car.fluids.wear = minf(car.fluids.wear + _rng.randf_range(0.2, 0.6), 1.0)
	_warn("hydrolock")


func _electrics_tick(dt: float) -> void:
	var dtr: Drivetrain = car.drivetrain
	var amps := 6.0                                                    # ignition, pump, ECU
	if car.light_mode > 0:
		amps += 14.0 if car.light_mode == 2 else 10.0
	if car.fluids and car.fluids.coolant_temp > 95.0:
		amps += 14.0                                                   # radiator fan
	if car.wetness > 0.55:
		amps += 4.0                                                    # wipers
	var cranking := dtr._starter > 0.0 and not dtr.running
	if cranking:
		amps += 160.0
	if not dtr.running and not cranking:
		amps = 0.5 + (10.0 if car.light_mode > 0 else 0.0)            # parked: just what's left on
	var charge := 0.0
	if dtr.running:
		charge = alternator * 75.0 * smoothstep(dtr.idle_rpm * 0.7, dtr.idle_rpm * 1.7, dtr.rpm())
	battery = clampf(battery + (charge - amps) * dt / (BATTERY_AH * 3600.0), 0.0, 1.0)
	var rest := 11.7 + 1.0 * battery
	var v := 14.2 if charge > amps else rest - clampf((amps - charge) / 400.0, 0.0, 1.2)
	if cranking:
		v = rest - 1.8 - (1.0 - battery) * 2.0
	volts = lerpf(volts, v, clampf(dt * 6.0, 0.0, 1.0))
	# A flat battery turns the engine over slowly: starting takes longer, below ~9 V not at all.
	dtr.starter_k = clampf((volts - 8.5) / 2.5, 0.0, 1.0)
	# Without the alternator the ignition dies once the battery can't hold the coil up.
	if dtr.running and volts < 8.8:
		dtr.running = false
		dtr.stalled.emit()
	if battery < 0.2 and not _broken_told.get("battery", false):
		_broken_told["battery"] = true
		_warn("battery")
	# Halogen output goes roughly with V^3.4: 12 V instead of 14 is a third dimmer.
	_volts_t -= dt
	if _volts_t > 0.0:
		return
	_volts_t = 0.15
	var k := clampf(pow(volts / 13.8, 3.4), 0.15, 1.05) * (0.25 if _cut_t > 0.0 else 1.0)
	if absf(k - _lamp_applied) > 0.03:
		lamp_k = k
		_lamp_applied = k


# ------------------------------------------------------------------ hits

## A body hit (car.gd, once per collision tick): `local_dv` = the velocity change in car space,
## `dv` its size. Bends the corners nearest to where it came from, the rack on a front hit, and the
## alternator / loom on hard frontal ones.
func on_body_hit(local_dv: Vector3, dv: float) -> void:
	if dv < 6.0 or not on:
		return
	# Landings (the car pushed UP in its own frame, i.e. it came down on its wheels / belly): the
	# tires, springs and stops soak most of that, like the fatal-crash test - only a third of the
	# upward part counts. A nose-first landing used to read as a 40 mph frontal (rack, arms, loom).
	var hit := Vector3(local_dv.x, local_dv.y * LANDING_K if local_dv.y > 0.0 else local_dv.y, local_dv.z)
	dv = hit.length()
	if dv < 6.0:
		return
	var out := -hit.normalized()             # towards the thing that was hit
	var sev := (dv - 6.0) / 12.0              # 1 = a 40 mph stop
	for i in car.wheels.size():
		var w: Wheel = car.wheels[i]
		var p := w.position
		var toward := Vector2(p.x, p.z).normalized().dot(Vector2(out.x, out.z))
		if toward > 0.35 and _rng.randf() < 0.3 + 0.5 * sev:
			_bend_arm(i, sev * (toward - 0.2) * _rng.randf_range(0.35, 0.9))
	if out.z < -0.5 or (absf(out.x) > 0.6 and out.z < 0.0):
		# Nose or a front corner: the rack and track rods.
		if _rng.randf() < 0.25 + 0.5 * sev:
			rack = minf(rack + sev * _rng.randf_range(0.15, 0.5), 1.0)
			rack_pull = clampf(rack_pull + (1.0 if out.x > 0.0 else -1.0) * sev * _rng.randf_range(0.01, 0.05), -0.12, 0.12)
		if out.z < -0.6 and dv > 11.0 and _rng.randf() < 0.3:
			alternator = maxf(alternator - _rng.randf_range(0.4, 1.0), 0.0)
			if alternator <= 0.05:
				_warn("alternator")
	# A big one creases the shell (sills, a strut tower, the floor): it twists more from now on.
	if sev > 0.3:
		shell = maxf(shell - 0.06 * (sev - 0.3) * _rng.randf_range(0.6, 1.4), 0.3)
		car.twist_scale = shell
		car._twist_look()
	for i in mini(car.wheels.size(), 4):
		var p2 := (car.wheels[i] as Wheel).position
		if Vector2(p2.x, p2.z).normalized().dot(Vector2(out.x, out.z)) > 0.4:
			car.brakes_hyd.knock_back(i, 0.6 + sev)
	loom = minf(loom + sev * 0.04, 1.0)
	if loom > 0.2 and _rng.randf() < loom * 0.5:
		_cut_t = _rng.randf_range(0.1, 0.6)


func _bend_arm(i: int, amount: float) -> void:
	if amount <= 0.0:
		return
	var was := arm[i]
	if was <= 0.001:
		arm_dir[i] = 1.0 if _rng.randf() < 0.5 else -1.0
	arm[i] = minf(arm[i] + amount, 1.0)
	_apply_arm(i)
	if arm[i] >= 1.0 and was < 1.0:
		car.drivetrain.clunk.emit(2.0)
		_warn("suspension")


# ------------------------------------------------------------------ pushing it onto the car

func _apply_arm(i: int) -> void:
	if i >= car.wheels.size():
		return
	var w: Wheel = car.wheels[i]
	var a := arm[i]
	w.arm = a
	# Bent: a few degrees of camber and toe; broken: the wheel lolls over and points its own way.
	var broken := a >= 1.0
	w.arm_camber = arm_dir[i] * (10.0 if broken else a * 3.5)
	w.arm_toe = arm_dir[i] * (6.0 if broken else a * 2.2)
	w.update_alignment()


func _apply_flat(i: int) -> void:
	if i < car.wheels.size():
		(car.wheels[i] as Wheel).flat_mm = flat_mm[i]


func _apply_shafts() -> void:
	for i in car.wheels.size():
		(car.wheels[i] as Wheel).shaft_broken = shaft[i] <= 0.0


func _apply_gears() -> void:
	var dtr: Drivetrain = car.drivetrain
	dtr.broken_gears.clear()
	for k in gears.size():
		if gears[k] >= 1.0:
			dtr.broken_gears.append(k + 1)


## Steering: off center and shorter on lock with a bent rack.
func steer_lock_k() -> float:
	return 1.0 - 0.3 * rack


func _warn(kind: String) -> void:
	if not _broken_told.get(kind, false) or kind in ["gearbox", "drowned", "hydrolock"]:
		_broken_told[kind] = true
		warned.emit(kind)




