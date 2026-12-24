extends "res://src/vehicles/car/car.gd"
## A car without an engine: `electric` in data/cars.json = [W, N at the road, m/s at most]. The rest of it is the same car.
## Its battery is the tank: fuel_l is kWh, at the wheels, so nothing else has to know the difference. The drivetrain stands
## in neutral with its starter dead; what pushes is put onto the driven wheels here.

const IDLE_W := 350.0              # screens, pumps, heat
const BACK := 0.65                 # of what slowing down gives, that much gets into the battery again

var _pushed := 0.0                 # N, for the sound


func setup_row(row: Dictionary, p_spec: Dictionary, rng_seed: int = 1) -> void:
	motor = row.electric
	setup(p_spec, rng_seed)
	fuel_tank = float(row.get("kwh", 60.0))
	fuel_l = fuel_tank * 0.8
	_power_steering = false            # it has a motor of its own
	_dead()


func _dead() -> void:
	drivetrain.running = false
	drivetrain.no_start = true
	drivetrain.omega_e = 0.0
	drivetrain.gear = 0
	drivetrain.pending_gear = 0


func gear_now() -> int:
	return {Sel.REVERSE: -1, Sel.PARK: 0, Sel.NEUTRAL: 0}.get(selector, 1)


func gear_text() -> String:
	return "PRNDD"[selector]


func select(to: int) -> bool:
	if to == selector or to > Sel.DRIVE or (to == Sel.PARK and absf(speed) > 1.5) or (to == Sel.REVERSE and speed > 2.5) or (to == Sel.DRIVE and speed < -2.5):
		return false
	selector = to as Sel
	return true


func park() -> void:
	super()
	_dead()


func restore(s: Dictionary) -> void:
	super(s)
	_dead()


## Is there anything left, and somebody with the key?
func alive() -> bool:
	return driven and not cold and fuel_l > 0.0


func _engine_upkeep(dt: float, throttle: float) -> void:
	damage.battery = 1.0 if fuel_l > 0.0 else 0.2      # the small one is kept up by the big one
	super(dt, throttle)
	_dead()


func _fuel(dt: float) -> void:
	var had := fuel_l > 0.0
	if had and driven and not cold:
		var w := _pushed * speed
		fuel_l = clampf(fuel_l - ((w / 0.88 if w > 0.0 else w * BACK) + IDLE_W) * dt / 3.6e6 * thirst, 0.0, fuel_tank)
	drivetrain.fuel_out = fuel_l <= 0.0
	if had and fuel_l <= 0.0:
		warned.emit("out_of_fuel")


func _apply_wheel_forces(dt: float, xf: Transform3D, up: Vector3) -> void:
	super(dt, xf, up)
	_pushed = 0.0
	if not alive() or selector == Sel.PARK or selector == Sel.NEUTRAL or clamped:
		return
	var back := selector == Sel.REVERSE
	var pedal := brake_input if back and auto_reverse else throttle_input
	var v := maxf(-speed if back else speed, 0.0)
	var most := float(motor[2]) * (0.2 if back else 1.0)
	var want := minf(float(motor[1]), float(motor[0]) / maxf(v, 1.0)) * pedal * clampf((most - v) * 0.7, 0.0, 1.0)
	if pedal < 0.03:
		want = -mass * 1.1 * clampf((v - 1.0) * 0.5, 0.0, 1.0)      # off the pedal it slows by itself
	for w in wheels:
		if w.driven and w.contact:
			var f := clampf(want * 0.5, -w.load * 0.4, w.load * maxf(w.mu_now() * 0.92, 0.05))
			apply_force(w.fwd_dir * f * (-1.0 if back else 1.0), w.contact_point - xf.origin)
			_pushed += f
	_pushed *= -1.0 if back else 1.0
