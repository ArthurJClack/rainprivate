extends "res://tools/tests/test_base.gd"
## Automatics as a driver feels them, on a flat pad and on a hill: early gears with a light foot and late ones flat out,
## a kickdown that takes a moment and then goes, no hunting uphill, creeping, coasting, L, and oil that gets hot.
## TRACE=1 prints every drive.

const Car := preload("res://src/vehicles/car/car.gd")
const AutoBox := preload("res://src/vehicles/car/auto_box.gd")
const Models := preload("res://src/vehicles/models.gd")
const Under := preload("res://src/world/underfoot.gd")
const HILL := 0.08                 # of the ramp the second pad is

var _left := 0


func _ready() -> void:
	Under.wetness = 0.0
	Under.pools = 0.0
	for id: String in ["marquess", "timberline", "patrol", "hookline", "raijin"]:
		_left += 1
		_one(id)                       # all at once, each in a world of its own
	while _left > 0:
		await get_tree().physics_frame
	done("AUTO BOX")


## A car in D on a pad of its own. slope: how steep.
func _car(id: String, slope: float) -> Car:
	var room := SubViewport.new()
	room.own_world_3d = true
	add_child(room)
	var pad := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 9000)
	cs.shape = box
	pad.add_child(cs)
	pad.rotation.x = atan(slope)       # up toward minus z, the way the car looks
	pad.position = pad.basis.y * -1.0
	pad.set_meta(&"surface", "tarmac")
	room.add_child(pad)
	var c := Car.new()
	c.setup(Models.spec(id))
	c.damage = null
	c.fit_box(id)
	room.add_child(c)
	c.set_physics_process(false)
	c.global_transform = Transform3D(pad.basis, pad.basis.y * 0.7)
	c.driven = true
	c.esc = "sport"
	c.drivetrain.on_reset()
	c.select(Car.Sel.DRIVE)
	c.brake_input = 1.0
	await _run(c, 1.5)
	c.brake_input = 0.0
	return c


## Drives on for that long and says what the box did: {shifts: [[s, from, to, revs before, m/s], ...], least: m/s2 of pull at the weakest, most}.
func _run(c: Car, s: float, until := Callable()) -> Dictionary:
	var out := {"shifts": [], "t": 0.0, "pull": PackedFloat32Array(), "revs": PackedFloat32Array(), "gears": PackedInt32Array()}
	var was := c.gear_now()
	var dt := 1.0 / 60.0
	for n in roundi(s * 60.0):
		await get_tree().physics_frame
		var v := c.speed
		c.step(dt)
		if c.gear_now() != was:
			out.shifts.append([snappedf(n * dt, 0.01), was, c.gear_now(), roundi(c.drivetrain._shift_rpm), snappedf(c.speed, 0.1)])
			was = c.gear_now()
		out.pull.append((c.speed - v) / dt)
		out.revs.append(c.rpm())
		out.gears.append(c.gear_now())
		out.t = n * dt
		if until.is_valid() and bool(until.call()):
			break
	return out


func _say(what: String, o: Dictionary, c: Car) -> void:
	if OS.get_environment("TRACE") != "":
		print("  %-28s %5.1f s  %5.1f m/s  %4.0f rpm  %s  lock %.1f  oil %.0f  %s" % [what, o.t, c.speed, c.rpm(), c.gear_text(), c.box.locked, c.box.oil_c, o.shifts])


func _one(id: String) -> void:
	var c: Car = await _car(id, 0.0)
	var top := minf(c.drivetrain.redline, c.drivetrain.rev_limit)
	var gears := c.drivetrain.gears.size()
	# Off the brake, off the gas.
	var o: Dictionary = await _run(c, 6.0)
	_say(id + " creeps", o, c)
	check(c.speed > 0.8 and c.speed < 4.0, "%s creeps at a walk with both feet off (%.1f m/s)" % [id, c.speed])
	# A light foot.
	c.throttle_input = 0.25
	o = await _run(c, 40.0, func() -> bool: return c.speed > 17.0)
	_say(id + " light foot", o, c)
	var late := 0.0
	for s: Array in o.shifts:
		late = maxf(late, float(s[3]))
	check(late < top * 0.52 and late > 1000.0, "%s: a light foot gets every gear early (%d at the latest)" % [id, late])
	# Steady, then floored.
	c.throttle_input = 0.12
	o = await _run(c, 5.0)
	_say(id + " cruise", o, c)
	check(c.gear_now() >= gears / 2 + 1, "%s: and rolls along in %s at 60 km/h" % [id, c.gear_text()])
	check(o.shifts.size() <= 1, "%s cruises without hunting (%s)" % [id, o.shifts])
	var held := c.gear_now()
	var a0 := (c.speed)
	c.throttle_input = 1.0
	o = await _run(c, 2.5)
	_say(id + " kickdown", o, c)
	var first := 9.0 if o.shifts.is_empty() else float(o.shifts[0][0])
	var low := held
	for s: Array in o.shifts:
		low = mini(low, int(s[2]))
	check(low < held and first > 0.04 and first < 0.7, "%s kicks down from %d to %d after %.2f s" % [id, held, low, first])
	check(c.speed > a0 + 2.0, "%s: and goes (%.1f to %.1f m/s)" % [id, a0, c.speed])
	# The foot comes up again.
	c.throttle_input = 0.0
	o = await _run(c, 6.0)
	_say(id + " lifts", o, c)
	# To a stop, braking like people do.
	c.brake_input = 0.3
	o = await _run(c, 20.0, func() -> bool: return c.speed < 0.2)
	_say(id + " stops", o, c)
	await _run(c, 1.0)
	check(c.gear_now() == 1 and c.drivetrain.running, "%s stands in first, running (%s)" % [id, c.gear_text()])
	# Flat out.
	c.brake_input = 0.0
	c.throttle_input = 1.0
	o = await _run(c, 25.0, func() -> bool: return c.speed > 30.0)
	_say(id + " flat out", o, c)
	var soon := top
	for s: Array in o.shifts:
		soon = minf(soon, float(s[3]))
	check(soon > top * 0.72 and not o.shifts.is_empty(), "%s: floored it holds every gear (%d at the soonest of %d)" % [id, soon, top])
	if c.drivetrain.tc_k > 0.0 and not o.shifts.is_empty():
		_feel(id, o)
	# L from a run: down a gear at a time, never past the limiter, and it holds the car back.
	if not c.manual_mode and c.drivetrain.tc_k > 0.0:
		c.throttle_input = 0.0
		c.shift_up()
		check(c.gear_text().begins_with("L"), "%s: one up from D is L (%s)" % [id, c.gear_text()])
		o = await _run(c, 12.0)
		_say(id + " in L", o, c)
		var over := 0.0
		for r: float in o.revs:
			over = maxf(over, r)
		check(c.gear_now() <= 2 and over < top * 1.04, "%s: L comes down to %s without over-revving (%d)" % [id, c.gear_text(), over])
	c.get_parent().queue_free()
	# Uphill with a steady foot: it finds a gear and stays.
	c = await _car(id, HILL)
	c.throttle_input = 0.45
	await _run(c, 22.0)
	o = await _run(c, 15.0)
	_say(id + " uphill", o, c)
	check(o.shifts.size() <= 1 and c.speed > 8.0, "%s stays in one gear up a hill (%s, %.0f m/s)" % [id, o.shifts, c.speed])
	c.get_parent().queue_free()
	_left -= 1


## The first shift up in it: the pull dips, comes back, and the revs slide down instead of falling off a cliff.
func _feel(id: String, o: Dictionary) -> void:
	var at := roundi(float(o.shifts[0][0]) * 60.0)
	var pull: PackedFloat32Array = o.pull
	var revs: PackedFloat32Array = o.revs
	if at < 12 or at + 60 >= pull.size():
		return
	var before := 0.0
	for n in 8:
		before += pull[at - 10 + n] / 8.0
	var dip := INF
	var fall := 0.0
	for n in 45:
		dip = minf(dip, pull[at + n])
		fall = maxf(fall, revs[at + n - 1] - revs[at + n])
	note("%s 1-2 flat out: pull %.1f, dips to %.1f, then %.1f m/s2; revs fall %d at most a tick" % [id, before, dip, pull[at + 50], fall])
	check(dip < before * 0.9 and dip > -0.5, "%s: you feel the shift, and it never lets go altogether" % id)
	check(fall < 420.0, "%s: the revs slide down (%d a tick at most)" % [id, fall])
