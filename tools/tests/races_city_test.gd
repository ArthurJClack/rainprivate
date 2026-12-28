extends "res://tools/tests/test_base.gd"
## Street races on the big map (docs/systems/races.md): every start of it has room for those who wait there, and they get away.
## THROUGH=1 in the environment: one car drives each of them to the end as well, which takes minutes. Ids after -- take just those.

const Days := preload("res://src/pop/days.gd")
const Races := preload("res://src/races/races.gd")
const Course := preload("res://src/races/course.gd")
const Racer := preload("res://src/races/racer.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")


var play: Node
var races: Races
var me: Body


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	get_tree().current_scene = null
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	races = play.races
	me = play.players.mine()
	var only := OS.get_cmdline_user_args().slice(1)
	check(races.meets.size() == (Races.table().courses as Dictionary).size(), "all of them are in the city (%s)" % [races.meets.keys()])
	for id: String in races.meets:
		if not only.is_empty() and not only.has(id):
			continue
		if OS.get_environment("FROM") == "":
			await _line(id)
		if OS.get_environment("FROM") != "":
			await _hunt(id)
		elif OS.get_environment("THROUGH") != "":
			await _through(id)
	Game.to_menu()
	await get_tree().process_frame
	done("RACES CITY")


func _beside(c: Course, s: float) -> Vector3:
	return c.at(s) + c.dir(s).cross(Vector3.UP) * -(c.edge_at(play.town.graph, s) + 1.5) + Vector3.UP * 0.6


func _line(id: String) -> void:
	var m: Races.Meet = races.meets[id]
	var c := m.course
	c.row.day = 4
	c.refine()
	me.put(_beside(c, 90.0))
	await _wait(1.0)
	await _until(func() -> bool: return Streamer.idle(), 40.0)
	races.fill(id)
	var ones := m.wait.duplicate()
	await _wait(2.0)
	var stood := true
	for o: Races.One in ones:
		var r: Cars.Row = play.cars.rows[o.car]
		stood = stood and r.car != null and r.xf().basis.y.y > 0.97 and r.vel.length() < 0.3 and absf(r.at.y - c.at(30.0).y) < 2.0
	check(ones.size() >= 3 and stood, "%s: %d stand at the line, on their wheels" % [id, ones.size()])
	races._hold_traffic(m, true)       # as before every race: or they stand behind a red light with everybody else
	await _wait(Races.LIGHTS + float(Races.table().ready))
	for k in ones.size():
		var r: Cars.Row = play.cars.rows[ones[k].car]
		var p := Racer.new()
		p.setup(c, play.cars, r, 0.92, Game.state.rng.stream("test"))
		p._next = 999.0
		p.go()
		ones[k].pilot = p
		r.pilot = p
	var up := 1.0
	for t in (80 if OS.get_environment("THROUGH") == "" else 1):
		await _wait(0.1)
		for o: Races.One in ones:
			up = minf(up, (play.cars.rows[o.car] as Cars.Row).xf().basis.y.y)
	var got := ones.map(func(o: Races.One) -> int: return int(o.pilot.s))
	check(up > 0.9 and (got.min() > 55 or OS.get_environment("THROUGH") != ""), "%s: and get away (at %s after 8 s)" % [id, got])
	for o: Races.One in ones:
		(play.cars.rows[o.car] as Cars.Row).pilot = null
		o.pilot = null
		play.cars.remove(o.car)
	m.wait.clear()
	races._hold_traffic(m, false)


var _tape: Array = []
var _bad := false


func _frame(r: Cars.Row) -> void:
	if r.car == null or _bad:
		return
	var c := r.car
	var w := c.wheels.map(func(q) -> Array: return [q.surface, snappedf(q.load, 1.0), snappedf(q.omega, 0.1), q.kappa, q.slip_lat, q.contact, snappedf(q.steer_angle, 0.01), q.get("comp")])
	_tape.append("%s v %s w %s gear %d rpm %.0f thr %.1f br %.1f esc %.2f tcs %.2f boost %.2f %s" % [c.global_position, c.linear_velocity, c.angular_velocity, c.gear_now(), c.rpm(), c.throttle_input, c.brake_input, c.esc_active, c.tcs_cut, c.drivetrain.boost, w])
	if _tape.size() > 6:
		_tape.pop_front()
	if not c.linear_velocity.is_finite() or not c.global_position.is_finite() or not c.angular_velocity.is_finite():
		_bad = true
		for l: String in _tape:
			note("TAPE " + l)
		note("NEAR %s" % [play.cars.rows.values().filter(func(q: Cars.Row) -> bool: return q != r and q.at.distance_to(r.at) < 25.0).map(func(q: Cars.Row) -> String: return "%s %s v %s" % [q.model, q.at, q.vel])])


func _what(b: Node) -> String:
	if not b is RigidBody3D or b.has_signal("impact"):
		return ""
	var it := b as RigidBody3D
	return " of %s, %s, %.0f kg, layer %d, %s, meta %s, holds %s" % [it.get_parent().name, (it.get_script() as Script).resource_path if it.get_script() != null else "-", it.mass, it.collision_layer, it.linear_velocity.round(), it.get_meta_list().map(func(m: StringName) -> String: return "%s=%s" % [m, it.get_meta(m)]), it.get_children().map(func(k: Node) -> String: return k.get_class() + (str((k as CollisionShape3D).shape.get("size")) if k is CollisionShape3D else ""))]


## What it ran into.
func _hit(dv: float, local: Vector3, r: Cars.Row, p: Racer) -> void:
	if dv < 2.5 or r.car == null:
		return
	var on := r.car.get_colliding_bodies().map(func(b: Node) -> String: return "%s %s%s" % [b.name, b.global_position.snapped(Vector3.ONE * 0.1), _what(b)])
	note("    HIT %.1f m/s at %s of it, s %.0f, off %.1f, %.0f m/s, at %s: %s, cars %s" % [dv, local.snapped(Vector3.ONE * 0.1), p.s, p.off, r.vel.length(), r.at.snapped(Vector3.ONE * 0.1), on, play.cars.rows.values().filter(func(q: Cars.Row) -> bool: return q != r and q.at.distance_to(r.at) < 9.0).map(func(q: Cars.Row) -> String: return "%s %s v %s" % [q.model, q.at.snapped(Vector3.ONE * 0.1), q.vel.round()])])


## The same stretch again and again, until a car comes apart. FROM=3300 TO=4200
func _hunt(id: String) -> void:
	var c: Course = races.meets[id].course
	c.refine()
	var from := float(OS.get_environment("FROM"))
	var to := float(OS.get_environment("TO"))
	me.put(_beside(c, from))
	await _wait(1.0)
	await _until(func() -> bool: return Streamer.idle(), 40.0)
	for n in 40:
		if _bad:
			break
		_tape.clear()
		var d := c.dir(from)
		var r: Cars.Row = play.cars.add(String(c.row.field[n % c.row.field.size()]), 1, c.at(from), atan2(-d.x, -d.z))
		r.npc = true
		r.keep = true
		var p := Racer.new()
		p.setup(c, play.cars, r, 0.92, Game.state.rng.stream("test"))
		p._next = 999.0
		p.s = from
		r.pilot = p
		p.go()
		await _wait(0.4)
		r.car.linear_velocity = d * 40.0
		r.car.impact.connect(_hit.bind(r, p))
		var see := _frame.bind(r)
		get_tree().physics_frame.connect(see)
		var t := 0.0
		while p.s < to and t < 40.0 and not _bad:
			await _wait(0.5)
			t += 0.5
			me.put(_beside(c, p.s + 40.0))
		get_tree().physics_frame.disconnect(see)
		note("%d %s: %d m in %.0f s, off %.1f %s" % [n, r.model, p.s, t, p.off, "BAD" if _bad else ""])
		r.pilot = null
		play.cars.remove(r.id)
		me.put(_beside(c, from))
		await _wait(1.0)


## One car to the end, with us hopping along the sidewalk so that there is a city around it.
func _through(id: String) -> void:
	var c: Course = races.meets[id].course
	me.put(_beside(c, 60.0))
	await _wait(1.0)
	await _until(func() -> bool: return Streamer.idle(), 40.0)
	var x := c.slot(0, 3.0)
	var d := c.dir(40.0)
	var r: Cars.Row = play.cars.add(String(c.row.field[0]), 1, x.origin, atan2(-d.x, -d.z))
	r.npc = true
	r.keep = true
	var p := Racer.new()
	p.setup(c, play.cars, r, 0.92, Game.state.rng.stream("test"))
	p._next = 999.0
	r.pilot = p
	p.go()
	_tape.clear()
	var see := _frame.bind(r)
	get_tree().physics_frame.connect(see)
	var end: float = c.gates[-1].s
	var plan := 0.0
	for i in c.line.size():
		plan += Course.STEP / maxf(p._pace[i], 1.0)
	note("%s: %d humps, planned %.0f s a lap or in all" % [id, c.humps.size(), plan])
	var t := 0.0
	var off := 0.0
	var most := 0.0
	var helped := 0
	var close := OS.get_environment("TRACE").split_floats(",")       # from, to: m along it, looked at closely
	while p.s < end - 5.0 and t < 300.0 and helped < 5:
		if close.size() == 2 and p.s > close[0] and p.s < close[1]:
			note("%.1f %d: %.0f of %.0f m/s, off %.1f, stick %.2f, thr %.1f br %.1f, at %s, road %.1f, up %.2f, %s" % [t, p.s, r.vel.length(), p._v(p.s), p.off, r.car.stick, r.car.throttle_input, r.car.brake_input, r.at.snapped(Vector3.ONE * 0.1), c.at(p.s).y, r.xf().basis.y.y, "%s mu %.2f wet %.2f lock %.2f yaw %.2f esc %.2f" % [r.car.wheels[0].surface, r.car.wheels[0].mu_now(), Underfoot.wetness, r.car.wheels[0].steer_angle, r.spin.y, r.car.esc_active]])
		await _wait(0.5)
		t += 0.5
		if p.stuck > 9.0:              # as src/races/races.gd does it
			helped += 1
			var to := minf(p.s + (10.0 if helped % 2 == 1 else 26.0), end - 20.0)
			play.cars.put(r, c.at(to) + Vector3.UP * 0.6, Basis.looking_at(c.dir(to)).get_rotation_quaternion())
			p.stuck = 0.0
			p.s = to
		off += p.off
		most = maxf(most, p.off)
		if fmod(t, 1.0) == 0.0:
			me.put(_beside(c, minf(p.s + 25.0, end)))
		if fmod(t, 20.0) == 0.0 or p.stuck > 3.0 and fmod(t, 2.0) == 0.0:
			note("%s %.0f s: %d of %d m, %.0f m/s, off %.1f, stuck %.1f, engine " % [id, t, p.s, end, r.vel.length(), p.off, p.stuck] + ("on" if r.car != null and r.car.drivetrain.running else "OFF") + " at %s, wants %.0f, limit %.0f, near %s" % [r.at.round(), p._v(p.s), p._limit, play.cars.rows.values().filter(func(q: Cars.Row) -> bool: return q != r and q.at.distance_to(r.at) < 12.0).map(func(q: Cars.Row) -> String: return "%s %s" % [q.model, q.at.round()])])
	get_tree().physics_frame.disconnect(see)
	note("%s: %s is through after %.0f s, set back %d times" % [id, r.model, t, helped])
	if r.car != null:
		note("  engine runs %s, gear %d, sel %d, thr %.1f, br %.1f, tires %s, upright %.2f" % [r.car.drivetrain.running, r.car.gear_now(), r.car.selector, r.car.throttle_input, r.car.brake_input, r.car.wheels.map(func(w: Object) -> String: return "flat" if w.flat else "ok"), r.xf().basis.y.y])
	check(p.s >= end - 5.0, "%s: %s is through after %.0f s, %.1f m off its line, %.1f at most, set back on the road %d times" % [id, r.model, t, off / maxf(t * 2.0, 1.0), most, helped])
	r.pilot = null
	play.cars.remove(r.id)


func _wait(s: float) -> void:
	var t0 := Clock.tick_count
	while (Clock.tick_count - t0) * Clock.DT < s:
		await get_tree().physics_frame



func _until(ok: Callable, s: float) -> void:
	var t0 := Clock.tick_count
	while not bool(ok.call()) and (Clock.tick_count - t0) * Clock.DT < s:
		await get_tree().physics_frame
