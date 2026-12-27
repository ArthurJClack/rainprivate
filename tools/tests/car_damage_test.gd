extends "res://tools/tests/test_base.gd"
## What crashes do to a car's body. The rules first: how deep, how far, what falls off, and that twenty blows give the
## same bytes however they got there. Then real cars into real walls and into each other, and bullets.

const Dents := preload("res://src/vehicles/dents.gd")
const Models := preload("res://src/vehicles/models.gd")
const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Hang := Dents.Hang
const P := Dents.Part
const AT := Vector3(49.6, 13.4, 118.0)


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	_rules()
	_same()
	await _street()
	done("CAR DAMAGE")


## The deepest dent, m.
static func _deepest(d: Dents) -> float:
	var most := 0.0
	for i in Dents.COUNT:
		most = maxf(most, Vector3(d.grid[i * 4] - 128, d.grid[i * 4 + 1] - 128, d.grid[i * 4 + 2] - 128).length() / 127.0 * Dents.REACH)
	return most


static func _front(id: String, dv: float, wide: float = 0.85, x: float = 0.0) -> Dents:
	var d := Dents.new(id)
	var s: Dictionary = Models.row(id).shape
	d.apply(Dents.crash(id, Vector3(x, 0.1, float(s.nose)), Vector3(0, 0, 1), dv, wide))
	return d


func _rules() -> void:
	for id: String in Models.ids():
		var say := ""
		for v: float in [2.0, 5.0, 9.0, 14.0, 20.0]:
			var d := _front(id, v)
			say += "  %.0f m/s %.2f m %s" % [v, _deepest(d), "".join(range(12).map(func(p: int) -> String: return str(d.part(p))))]
			if v == 2.0:
				check(_deepest(d) < 0.03 and d.parts == 0 and d.panes == 0, "%s shrugs off a nudge" % id)
			elif v == 5.0:
				check(_deepest(d) > 0.05 and d.part(P.HOOD) != Hang.OFF and d.part(P.WHEEL0) == Hang.ON, "%s gets a dent at 18 km/h and keeps its hood" % id)
			elif v == 14.0 and float(Models.row(id).shape.back) - float(Models.row(id).shape.nose) > 7.0:
				check(_deepest(d) > 0.2 and d.parts != 0, "%s is far more car, but takes a beating too (%s)" % [id, say])
			elif v == 14.0:
				check(_deepest(d) > 0.3 and d.part(P.HOOD) != Hang.ON and d.part(P.FRONT) == Hang.OFF and d.lamps & 3 == 3 and d.pane(Dents.WIND) != Dents.Pane.WHOLE, "%s is a wreck at 50 km/h into a wall (%s)" % [id, say])
				check(d.moved(Vector3(0, 0.2, 0.3)).length() < 0.03 and d.part(P.REAR) == Hang.ON and d.lamps & 12 == 0, "%s keeps its cabin and its back" % id)
		note("%-11s%s" % [id, say])
	var pole := _front("plover", 11.0, 0.1)
	var wall := _front("plover", 11.0)
	var nose := float(Models.row("plover").shape.nose)
	note("a pole: %s, beside it %s; a wall: %s, %s" % [pole.moved(Vector3(0, 0, nose)), pole.moved(Vector3(0.84, 0, nose)), wall.moved(Vector3(0, 0, nose)), wall.moved(Vector3(0.84, 0, nose))])
	check(pole.moved(Vector3(0, 0, nose)).z > wall.moved(Vector3(0, 0, nose)).z * 1.2 and pole.moved(Vector3(0.84, 0, nose)).z < wall.moved(Vector3(0.84, 0, nose)).z * 0.4, "a pole goes in deep and narrow")
	var left := _front("plover", 12.0, 0.25, -0.7)
	check(left.lamps & 3 == 1, "one corner costs one headlamp (%d)" % left.lamps)
	var side := Dents.new("plover")
	side.apply(Dents.crash("plover", Vector3(-0.84, 0.1, -0.3), Vector3(1, 0, 0), 10.0, 0.6))
	check(side.part(P.DOOR0) != Hang.ON and side.part(P.DOOR2) == Hang.ON and side.pane(2) == Dents.Pane.GONE and side.pane(4) == Dents.Pane.WHOLE, "a hit in the side takes that side's door and glass")
	side.apply(Dents.fix("plover"))
	check(side.parts == 0 and side.panes == 0 and _deepest(side) == 0.0 and side.number > 0, "and can be repaired")
	var s := Dents.new("plover")
	check(s.pane_at(Vector3(0.0, 0.75, -1.4), Vector3(0, -0.1, 1).normalized()) == Dents.WIND, "a shot from the front meets the windshield")
	check(s.pane_at(Vector3(-0.8, 0.75, -0.3), Vector3(1, 0, 0)) == 2 and s.pane_at(Vector3(0.8, 0.75, 0.5), Vector3(-1, 0, 0)) == 5, "from the side the window of that door")
	check(s.pane_at(Vector3(0, 0.1, -2.2), Vector3(0, 0, 1)) == -1, "low down no window at all")


## Twenty blows: the same bytes from the same blows, from a save in between, and whatever machine it is.
func _same() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var all := 0
	var worst := 0
	for id: String in Models.ids():
		var blows: Array = []
		var box := Dents.box_of(id)
		for i in 20:
			var way := Vector3(rng.randfn(), rng.randfn() * 0.2, rng.randfn()).normalized()
			blows.append(Dents.crash(id, box.get_center() - way * box.size * 0.5, way, rng.randf_range(2.0, 16.0), rng.randf_range(0.05, 1.0)) if i % 5 != 4 else Dents.shot(id, box.get_center() + Vector3(0, 0, -1), Vector3(0, 0, 1), i % 6))
		var a := Dents.new(id)
		var b := Dents.new(id)
		for i in 20:
			var t := Time.get_ticks_usec()
			a.apply(blows[i])
			worst = maxi(worst, Time.get_ticks_usec() - t)
			b.apply(blows[i])
			if i == 9:
				var c := Dents.new(id)
				check(c.restore(b.bytes()), "%s survives a save" % id)
				b = c
		check(a.bytes() == b.bytes() and a.number == 20, "%s: the same twenty crashes, the same car" % id)
		all = hash([all, a.bytes().slice(0, 9), a.grid])
		note("%s: %d bytes saved" % [id, a.bytes().size()])
	note("all of them: %08x; a blow takes %d us at most" % [all & 0xffffffff, worst])
	check(not Dents.new("plover").restore(PackedByteArray([1, 2, 3])) and not Dents.new("plover").apply(PackedByteArray([9])), "rubbish is refused")


## Real cars on a real street, into a wall that was put there.
func _street() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 5.0)
	var play := get_tree().current_scene
	var cars: Cars = play.cars
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return Cmd.new()
	for id: int in cars.rows.keys():
		if (cars.rows[id] as Cars.Row).at.distance_to(AT) < 60.0:
			cars.remove(id)
	var me = play.players.mine()
	me.put(AT + Vector3(-9, 0.1, 9))
	await _until(func() -> bool: return play.players._stands(me) and Streamer.idle(), 20.0)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 3, 1)
	cs.shape = box
	wall.add_child(cs)
	play.world.add_child(wall)
	var here: Vector3 = play.world.from_world(AT.x, AT.y + 1.0, AT.z - 12.0)
	wall.position = here
	await _physics(3)
	# Into it at walking speed, at 25 and at 60 km/h.
	for v: float in [1.6, 7.0, 16.5]:
		var r := cars.add("plover", 1, AT + Vector3(0, 0, -8.8), 0.0)
		await _until(func() -> bool: return r.car != null, 3.0)
		await _physics(30)
		r.car.wake()
		r.car.linear_velocity = Vector3(0, 0, -v)
		for i in 150:
			await get_tree().physics_frame
		var d := r.shape
		var deep := d.moved(Vector3(0, 0.1, -2.2)).z if d != null else 0.0
		note("%.1f m/s: %.2f m at the nose, parts %s, panes %x, %d pieces in the road" % [v, deep, "".join(range(12).map(func(p: int) -> String: return str(d.part(p) if d != null else 0))), d.panes if d != null else 0, play.scrap.pieces.size()])
		if v < 2.0:
			check(d == null or deep < 0.02, "a nudge leaves no mark")
		elif v < 8.0:
			check(deep > 0.08 and deep < 0.4 and d.part(P.WHEEL0) != Hang.OFF, "a bump at 25 km/h leaves a dent")
			var nose := r.xf() * (Vector3(0, 0.1, -2.21) + d.moved(Vector3(0, 0.1, -2.2)))
			note("its nose is %.2f m from the wall" % (nose.z - (AT.z - 11.5)))
			r.car.wake()
			r.car.driven = true
			r.car.drivetrain.crank()
			for i in 240:
				await get_tree().physics_frame
				r.car.throttle_input = 0.0
			check(r.car.drivetrain.running, "and the engine still starts")
		else:
			check(deep > 0.35 and d.part(P.FRONT) == Hang.OFF and d.pane(Dents.WIND) != Dents.Pane.WHOLE, "60 km/h wrecks it")
			check(play.scrap.pieces.size() >= 1, "and parts of it lie in the road")
			var kept: PackedByteArray = d.bytes()
			cars._keep(r)
			check(Game.state.entities.section(r.id, &"car").dents == kept, "the save has its dents")
			await _physics(200)
			for p in play.scrap.pieces.values():
				check(p.body.position.distance_to(here) < 25.0 and p.body.position.y > here.y - 2.0, "a piece lies on the street (%s)" % (p.body.position - here))
		cars.remove(r.id)
		await _physics(2)
	# Over what fell off another one: it flies, the car hardly feels it.
	for part: int in [P.WHEEL0, P.FRONT, P.HOOD]:
		var at := AT + Vector3(0, 0, 14)
		var r := cars.add("sleet", 1, at, 0.0)
		await _until(func() -> bool: return r.car != null, 3.0)
		await _physics(30)
		var p: RefCounted = play.scrap._make("wren", 1, part, 0)
		p.body.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), play.world.from_world(at.x + 0.3, r.at.y - 0.1, at.z - 5.0))
		play.scrap._put_out(p)
		var lay: Vector3 = p.body.position
		r.car.wake()
		r.car.linear_velocity = Vector3(0, 0, -20)
		await _physics(40)
		check(r.vel.length() > 17.0, "over part %d at 72 km/h: it goes on at %d and the part flies %.1f m" % [part, roundi(r.vel.length() * 3.6), p.body.position.distance_to(lay)])
		cars.remove(r.id)
		play.scrap._drop(p.id)
		await _physics(2)
	# One into another.
	var a := cars.add("sleet", 1, AT + Vector3(0, 0, 8), 0.0)
	var b := cars.add("wren", 1, AT + Vector3(0, 0, 4.4), PI * 0.5)
	await _until(func() -> bool: return a.car != null and b.car != null, 3.0)
	await _physics(30)
	a.car.wake()
	a.car.linear_velocity = Vector3(0, 0, -13)
	await _physics(120)
	check(a.shape != null and a.shape.moved(Vector3(0, 0.1, -2.1)).z > 0.1, "the one that rammed is dented in front")
	var side_dent := 0.0               # the bumps in the street decide where along the side it lands, and how high
	for i in 15:
		for x: float in [-0.84, 0.84]:
			side_dent = maxf(side_dent, maxf(b.shape.moved(Vector3(x, 0.1, i * 0.2 - 1.4)).length(), b.shape.moved(Vector3(x, 0.3, i * 0.2 - 1.4)).length()) if b.shape != null else 0.0)
	check(side_dent > 0.08, "the one that was hit in its side (%.2f m)" % side_dent)
	# Bullets.
	var before: int = a.shape.number
	cars.bodywork.shot(a.xf() * Vector3(-0.85, 0.7, 0.4), a.car.basis * Vector3(400, 0, 0))
	check(a.shape.number == before + 1 and (a.shape.pane(2) == Dents.Pane.GONE or a.shape.pane(3) == Dents.Pane.GONE), "a shot takes a side window")
	var side: Vector3 = b.xf() * Vector3(-0.85, 0.7, 0.4)
	var glass: int = b.shape.panes if b.shape != null else 0
	cars.bodywork.punched(side, b.car.basis * Vector3(5, 0, 0))
	check((b.shape.panes if b.shape != null else 0) == glass, "one punch and the side window holds")
	cars.bodywork.punched(side, b.car.basis * Vector3(5, 0, 0))
	check(b.shape != null and (b.shape.pane(2) == Dents.Pane.GONE or b.shape.pane(3) == Dents.Pane.GONE), "the second goes through")
	for i in 5:
		cars.bodywork.punched(b.xf() * Vector3(0, 0.75, -1.0), b.car.basis * Vector3(0, -0.5, 5))
	check(b.shape.pane(Dents.WIND) != Dents.Pane.GONE, "a windshield doesn't care")
	a.car.global_position += Vector3(0, 0, 4)      # out of the way: the two can end up nose to wheel
	await _physics(3)
	cars.bodywork.shot(b.xf() * Vector3(-0.84, float(b.car.wheels[0].radius) - 0.4, b.car.wheels[0].position.z), b.car.basis * Vector3(400, 0, 0))
	await _physics(200)
	check(b.car.wheels[0].flat, "and a tire (%.0f psi)" % b.car.wheels[0].psi_cold)
	# A wheel off, and everything put right again.
	var c := cars.add("plover", 1, AT + Vector3(0, 0, 20), 0.0)
	await _until(func() -> bool: return c.car != null, 3.0)
	await _physics(40)
	cars.bodywork.deal(c, Dents.lose("plover", P.WHEEL1, Hang.OFF))
	await _physics(120)
	var lean := asin(clampf(c.car.basis.x.y, -1.0, 1.0))
	check(lean < -0.03, "without a wheel it leans on that corner (%.1f degrees)" % rad_to_deg(lean))
	cars.bodywork.deal(c, Dents.fix("plover"))
	c.car.wake()
	await _physics(200)
	check(absf(c.car.basis.x.y) < 0.03 and c.car.wheels[1].radius > 0.25, "and stands straight when it's back")
	note("cars %.2f ms, props %.2f ms" % [preload("res://src/core/cost.gd").avg(&"cars"), preload("res://src/core/cost.gd").avg(&"props")])
	Game.to_menu()
	await get_tree().process_frame


func _physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _until(what: Callable, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await get_tree().process_frame
