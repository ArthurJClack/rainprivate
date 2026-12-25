extends "res://tools/tests/test_base.gd"
## Two wheels (docs/systems/bikes.md): the physics on a flat pad, then in the street: parked, locked, ridden, crashed, seen by a guest.
## `-- only <part ...>` runs just those: rows lean front high stop wheelie anyone pedal parked ride hit traffic guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Bike := preload("res://src/vehicles/bike/bike.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Handling := preload("res://src/vehicles/handling.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Strays := preload("res://src/pop/strays.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const OUT := "user://tests/bike.json"
const AT := Vector3(49.6, 13.4, 118.0)

var play: Node
var me: Body
var cmd := Cmd.new()
var drive := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "reach": 0.0, "hop": false, "keys": true}


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	var want := func(p: String) -> bool: return parts.is_empty() or parts.has(p)
	Underfoot.wetness = 0.0
	Underfoot.pools = 0.0
	if want.call("rows"):
		_rows()
	await _benches(want)
	if ["parked", "ride", "hit", "traffic", "guest"].any(want):
		if not Baker.up_to_date("waterfront"):
			check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
		Game.to_play("waterfront")
		await _until(func() -> bool: return _scene() == "Play", 8.0)
		play = get_tree().current_scene
		play.players.read_input = func() -> Cmd: return cmd
		play.cars.read_drive = func(_c: Object) -> Dictionary: return drive
		me = play.players.mine()
		play.town.set_busy(0.0)
		await _to(AT)
		for r: Cars.Row in play.cars.rows.values():      # what another test left standing here
			if r.at.distance_to(AT) < 45.0:
				play.cars.remove(r.id)
		for p: Array in [["parked", _parked], ["ride", _ride], ["hit", _hit], ["traffic", _traffic], ["guest", _guest_sees]]:
			if want.call(p[0]):
				_idle()
				await (p[1] as Callable).call()
		Game.to_menu()
		await get_tree().process_frame
	done("BIKE")


# ----------------------------------------------------------------------------------------------------------- on flat ground
func _rows() -> void:
	check(Models.bikes().size() == 19, "19 kinds")
	var names := {}
	for id: String in Models.bikes():
		var r := Models.row(id)
		names[r.name] = true
		check(Models.id_of(Models.number(id)) == id and Models.number(id) >= Models.TWO, "")
		check(Models.seats(id).size() == int(r.seats) and Models.doors(id).is_empty(), "")
	check(names.size() == 19, "each with a name of its own")


## Every ride on a pad of its own, all at the same time. ride(c, t, dt) sets the levers of bike c at t s and keeps what it sees in
## c's meta.
func _benches(want: Callable) -> void:
	var all: Array = []               # [part, what is said, bike, ride, judge]
	for x: Array in [["shrike6", 14.0], ["stray7", 12.0], ["trailhead", 13.0], ["gull150", 9.0], ["longshore", 12.0], ["rainline", 7.0]]:
		all.append(["lean", x[0], "arcade", func(c: Bike, t: float) -> void:
			_hold(c, t, float(x[1]))
			c.steer_input = 0.55 if t > 6.0 else 0.0
			if t > 9.0:
				c.set_meta("lean", float(c.get_meta("lean", 0.0)) + c.lean)
				c.set_meta("want", float(c.get_meta("want", 0.0)) + atan(c.speed * -c.angular_velocity.y / 9.81))])
	var grab := func(c: Bike, t: float) -> void:
		_hold(c, t, 16.0)
		c.steer_input = 0.62 if t > 6.0 else 0.0
		if t > 9.0:
			c.throttle_input = 0.0
			c.brake_input = 1.0
	all.append(["front", "shrike6", "sim", grab])
	all.append(["front", "gull150", "arcade", grab])
	for id: String in ["stray7", "longshore"]:
		all.append(["high", id, "sim", func(c: Bike, t: float) -> void:
			_hold(c, t, 15.0)
			c.steer_input = 0.85 if t > 6.0 else 0.0
			if t > 9.0:
				var out := absf(c.wheels[2].v_lat) >= 3.0
				if out:
					c.set_meta("slid", true)
				c.throttle_input = 0.0 if c.has_meta("slid") else 1.0])
	var stop := func(c: Bike, t: float) -> void:
		_hold(c, t, 20.0)
		if t > 9.0:
			if not c.has_meta("from"):
				c.set_meta("from", [c.speed, c.global_position])
			c.throttle_input = 0.0
			c.brake_input = 1.0
			if c.speed < 0.6 and not c.has_meta("m"):
				c.set_meta("m", c.global_position.distance_to(c.get_meta("from")[1]))
	all.append(["stop", "shrike6", "arcade", stop])
	all.append(["stop", "trailhead", "sim", stop])
	all.append(["stop", "shrike6", "sim", func(c: Bike, t: float) -> void:
		stop.call(c, t)
		c.reach_input = 1.0 if t > 8.0 else 0.0])
	for x: Array in [["sidewinder", "arcade"], ["scree", "arcade"], ["mudlark", "sim"]]:
		all.append(["wheelie", x[0], x[1], func(c: Bike, t: float) -> void:
			_hold(c, t, 60.0)
			c.reach_input = -1.0
			c.set_meta("up", maxf(float(c.get_meta("up", 0.0)), c.pitch))])
	# Someone who has never ridden: all of everything, all the time.
	all.append(["anyone", "gull150", "arcade", func(c: Bike, t: float) -> void:
		var k := int(t / 1.7)
		c.throttle_input = 1.0 if k % 3 != 2 else 0.0
		c.brake_input = 1.0 if k % 3 == 2 else 0.0
		c.steer_input = [1.0, -1.0, 0.3, 0.0, -1.0, 1.0][k % 6]
		c.set_meta("v", maxf(float(c.get_meta("v", 0.0)), c.speed))])
	for x: Array in [["rainline", false], ["rainline", true], ["onegear", true], ["skim", false], ["packhorse", false]]:
		all.append(["pedal", x[0], "arcade", func(c: Bike, t: float) -> void:
			_hold(c, t, 60.0)
			c.clutch_input = 1.0 if x[1] and t > 1.0 else 0.0
			c.set_meta("v", maxf(float(c.get_meta("v", 0.0)), c.speed))])
	all.append(["hop", "curbhop", "arcade", func(c: Bike, t: float) -> void:
		_hold(c, t, 5.0)
		c.hop_input = t > 5.0 and t < 5.2
		c.set_meta("y", maxf(float(c.get_meta("y", 0.0)), minf(c.wheels[0].contact_point.y if c.wheels[0].contact else c.global_position.y - float(c.row.shape.ride), 9.0)) if t > 4.0 else 0.0)])
	all = all.filter(func(x: Array) -> bool: return want.call(x[0]) or x[0] == "hop" and want.call("pedal"))
	if all.is_empty():
		return
	for x: Array in all:
		x.append(_put_down(x[1], x[2]))
	for i in 14 * 60:
		await get_tree().physics_frame
		for x: Array in all:
			var c: Bike = x[4]
			if c.has_meta("threw"):
				c.driven = false
			(x[3] as Callable).call(c, i / 60.0)
			c.step(1.0 / 60.0)
	for x: Array in all:
		var c: Bike = x[4]
		var why := String(c.get_meta("threw", ""))
		match x[0]:
			"lean":
				var l := tan(float(c.get_meta("lean")) / 300.0)
				var w := tan(float(c.get_meta("want")) / 300.0)
				check(why == "" and absf(l / w - 1.0) < 0.05 and absf(l) > 0.15, "%s leans as much as the bend asks for: %.1f deg for %.1f (%s)" % [x[1], rad_to_deg(atan(l)), rad_to_deg(atan(w)), why])
			"front":
				check(why == "low" if x[2] == "sim" else why == "", "all of the front brake in a bend: %s %s" % [x[1], "goes down" if x[2] == "sim" else "takes it (%s)" % why])
			"high":
				check(why == "high", "the gas shut in a slide throws one off a %s (%s)" % [x[1], why])
			"stop":
				var v: float = c.get_meta("from")[0]
				if x[3] == stop:
					var g := v * v / (2.0 * float(c.get_meta("m", INF))) / 9.81
					check(why == "" and g > 0.62 and g < 1.15, "%s stops with %.2f g (%s)" % [x[1], g, why])
				else:
					check(why == "over" or rad_to_deg(c.pitch) < -10.0 or why == "low", "leaning on a locked front it goes over (%s)" % why)
			"wheelie":
				var up := rad_to_deg(float(c.get_meta("up")))
				check(up > 15.0 and why == "" if x[2] == "arcade" else why == "back", "%s up to %.0f degrees on the back wheel (%s)" % [x[1], up, why])
			"anyone":
				check(why == "" and not c.downed and float(c.get_meta("v")) > 6.0, "nobody falls off a scooter by pushing buttons (%s, %.0f m/s)" % [why, float(c.get_meta("v"))])
			"pedal":
				var v := float(c.get_meta("v"))
				var most: Array = {"rainline": [5.8, 15.5], "onegear": [7.0, 14.0], "skim": [5.5, 9.0], "packhorse": [5.5, 10.0]}[x[1]]
				check(why == "" and v > float(most[0]) and v < float(most[1]), "%s gets to %.0f mph%s (%s)" % [x[1], v * 2.237, ", standing on the pedals, legs left %.2f" % c.legs if c.legs < 0.95 else "", why])
			"hop":
				check(why == "" and float(c.get_meta("y")) > 0.22, "a hop is worth a curb: %.2f m (%s)" % [float(c.get_meta("y")), why])
		c.get_parent().queue_free()
	await get_tree().process_frame


func _put_down(id: String, preset: String) -> Bike:
	var room := SubViewport.new()
	room.own_world_3d = true
	add_child(room)
	var pad := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 2, 4000)
	cs.shape = box
	cs.position.y = -1.0
	pad.add_child(cs)
	pad.set_meta(&"surface", "tarmac")
	room.add_child(pad)
	var c := Bike.new()
	c.setup_row(Models.row(id))
	room.add_child(c)
	c.set_physics_process(false)
	c.global_position = Vector3(0, float(Models.row(id).shape.ride), 0)
	Handling.apply(c, preset, true, true)
	c.driven = true
	c.drivetrain.crank()
	c.threw.connect(func(why: String, _v: Vector3) -> void:
		if not c.has_meta("threw"):
			c.set_meta("threw", why))
	return c


## Up through the gears to a speed, and staying at it.
func _hold(c: Bike, t: float, v: float) -> void:
	c.throttle_input = clampf((v - c.speed) * 0.4, 0.0, 1.0 if c.steer_help > 0.0 or v > 50.0 else 0.4) if t > 0.8 else 0.0
	c.brake_input = 0.0
	if c.gear_now() == 0 and c.throttle_input > 0.0 and c.manual():
		c.shift_up()
	elif c.manual() and c.drivetrain.running and c.rpm() > c.drivetrain.redline * 0.9 and not c.drivetrain.is_shifting() and c.drivetrain.since_shift > 0.7:
		c.shift_up()
	elif String(c.bike.push) == "legs" and c.cadence > 95.0:
		c.shift_up()


# ------------------------------------------------------------------------------------------------------------- in the street
func _idle() -> void:
	cmd = Cmd.new()
	drive.merge({"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "reach": 0.0, "hop": false}, true)


func _to(at: Vector3) -> void:
	me.put(at)
	me.velocity = Vector3.ZERO
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	await _wait(0.3)


func _get_on(r: Cars.Row, side: float = -1.0) -> bool:
	if Net.is_host():                  # a guest is where the host says
		me.put(Cars.flat(r) * Vector3(side * 0.9, 0.1 - float(Models.row(r.model).shape.ride), 0.2))
	await _until(func() -> bool: return r.car != null and play.players._stands(me), 5.0)
	await _wait(0.2)
	for i in 4:                       # on a slow machine the first press can come before the bike has a body
		cmd.buttons = Cmd.B.ENTER
		await _wait(0.15)
		cmd.buttons = 0
		await _until(func() -> bool: return me.mode == Body.Mode.RIDE, 1.0)
		if me.mode == Body.Mode.RIDE:
			break
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.ride == r.id and me.way_t >= 1.0, 6.0)
	return me.mode == Body.Mode.RIDE and me.ride == r.id


func _get_off() -> void:
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.15)
	cmd.buttons = 0
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 6.0)


func _parked() -> void:
	var some := 0
	var locked := 0
	var plates := 0
	for r: Cars.Row in play.cars.rows.values():
		if Models.bike(r.model) and not r.npc:
			some += 1
			locked += int(r.sec != 0)
			plates += int(play.police.plate(r.id) != "" and not Models.pedal(r.model))
	check(some >= 8, "%d bikes stand about the district" % some)
	check(locked > some / 2, "%d of them with some kind of lock" % locked)
	var all: Array[Cars.Row] = []
	var k := 0
	for id: String in ["rainline", "gull150", "shrike6", "skim", "curbhop"]:
		all.append(play.cars.add(id, 0, AT + Vector3(-1.0, 0.0, -4.0 * k), 0.0))
		k += 1
	me.put(AT + Vector3(3.0, 0.1, -4.0))
	await _wait(5.0)
	for r in all:
		check(r.car != null and r.car.asleep and absf((r.car as Bike).lean - Bike.STAND) < 0.12 and r.at.distance_to(AT + Vector3(-1.0, float(Models.row(r.model).shape.ride), -4.0 * all.find(r))) < 1.0, "%s stands on its stand and sleeps (%.0f deg)" % [r.model, rad_to_deg((r.car as Bike).lean) if r.car != null else 0.0])
	# Somebody pushes past.
	me.put(AT + Vector3(-1.0, 0.1, 1.6))
	cmd.move = Vector2(0, 1)
	await _wait(1.6)
	cmd.move = Vector2.ZERO
	check(all[0].vel.length() < 6.0 and all[0].at.distance_to(AT) < 8.0, "walking into a bicycle doesn't launch it (%.1f m off)" % all[0].at.distance_to(AT))
	for r in all:
		play.cars.remove(r.id)


func _ride() -> void:
	var id := Players.id_of(1)
	var had := Clothes.wear(id).duplicate()
	var w := had.duplicate()
	for slot: int in Outfit.HEADS:
		w[slot * 3] = 0
	Outfit.put(w, "full_face")
	play.clothes._of(1).wear = Array(w)
	play.clothes._tell(1)
	await _wait(0.2)
	Masks.on.erase(id)
	var r: Cars.Row = play.cars.add("stray7", 0, AT, 0.0)
	r.sec = 0
	check(await _get_on(r), "a leg over")
	await _wait(0.4)
	check(int(Masks.on.get(id, 0)) & Masks.HELMET != 0, "and the helmet goes on by itself")
	check(play.clothes.stops(id, 0) > 0.0, "it keeps some of a knock off the head")
	play.cars.act("engine")
	await _until(func() -> bool: return r.car.drivetrain.running, 4.0)
	drive.throttle = 0.45
	play.cars.act("gear_up")
	await _wait(1.0)
	await _until(func() -> bool: return r.vel.length() > 4.5, 6.0)
	check(r.vel.length() > 4.0 and me.mode == Body.Mode.RIDE and r.car.basis.y.y > 0.9, "off we go, %.0f mph, upright" % (r.vel.length() * 2.237))
	check(me.at().distance_to(r.at) < 1.6, "with us on it")
	drive.throttle = 0.0
	drive.brake = 0.7
	await _until(func() -> bool: return r.vel.length() < 0.5, 8.0)
	drive.brake = 0.0
	await _get_off()
	await _wait(1.5)
	check(me.mode == Body.Mode.GROUND and absf((r.car as Bike).lean - Bike.STAND) < 0.15 and not (r.car as Bike).downed, "off again, and it leans on its stand (%.0f deg)" % rad_to_deg((r.car as Bike).lean))
	play.cars.remove(r.id)
	play.clothes._of(1).wear = Array(had)
	play.clothes._tell(1)


## Into something solid.
func _hit() -> void:
	await _to(AT)
	var id := Players.id_of(1)
	play.combat.wounds[id].health = 100.0
	var took: Array = [0]
	var heard := func(_r: Object, who: int, vel: Vector3, why: String) -> void: took[0] = [who, vel, why]
	play.cars.came_off.connect(heard)
	var wall: Cars.Row = play.cars.add("packmule", 0, AT + Vector3(0, 0, -34.0), PI * 0.5)
	var r: Cars.Row = play.cars.add("gull150", 0, AT, 0.0)
	r.sec = 0
	check(await _get_on(r), "on the scooter")
	play.cars.act("engine")
	await _until(func() -> bool: return r.car.drivetrain.running, 4.0)
	drive.throttle = 1.0
	await _until(func() -> bool: return took[0] is Array or r.at.z < AT.z - 40.0, 12.0)
	drive.throttle = 0.0
	check(took[0] is Array and int(took[0][0]) == 1, "into the side of a van: off it (%s)" % [took[0]])
	await _wait(0.5)
	check(me.mode == Body.Mode.DOWN or me.mode == Body.Mode.GROUND, "on the ground")
	var hp: float = play.combat.wounds[id].health
	check(hp < 97.0 and hp > 5.0, "it hurts: %.0f left" % hp)
	await _wait(2.0)
	check((r.car as Bike).downed and r.car.basis.y.y < 0.6, "the scooter lies on its side")
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND and me.stun <= 0.0, 12.0)
	me.put(Cars.flat(r) * Vector3(-0.8, 0.1 - float(Models.row(r.model).shape.ride), 0.1))
	await _wait(0.4)
	var near: Dictionary = play.cars.door_near(me.at())
	check(String(near.get("bike", "")) == "PICK IT UP", "one can pick it up again (%s)" % near.get("bike", ""))
	check(await _get_on(r), "and get on")
	await _wait(1.2)
	check(not (r.car as Bike).downed and r.car.basis.y.y > 0.9, "it stands")
	await _get_off()
	play.cars.came_off.disconnect(heard)
	play.cars.remove(r.id)
	play.cars.remove(wall.id)


## Riders among the traffic.
func _traffic() -> void:
	# A car moves over for a bike between the lanes, not for one behind it or one no faster.
	var t := Traffic.Trip.new()
	t.at = Vector3.ZERO
	t.dir = Vector3.FORWARD
	t.v = 5.0
	t.length = 4.5
	var o := Traffic.Thing.new()
	var says: Array = []
	for x: Array in [[Vector3(-1.8, 0, 9.0), 9.0], [Vector3(0.0, 0, 9.0), 9.0], [Vector3(-1.8, 0, 9.0), 5.0], [Vector3(-1.8, 0, 50.0), 9.0], [Vector3(1.8, 0, 9.0), 9.0]]:
		o.at = x[0]
		o.vel = Vector3.FORWARD * float(x[1])
		says.append(Traffic._splits(t, o))
	check(says == [true, false, false, false, false], "a car makes room for a bike between the lanes only: %s" % [says])
	await _to(AT + Vector3(4.5, 0.1, 0.0))
	var bag: Array = play.town.traffic._bag.duplicate()
	play.town.traffic._bag = ["gull150", "stray7", "longshore"]
	play.town.set_busy(1.0)
	var one: Array = [null]
	await _wait(4.0)
	var least := INF
	for x: Cars.Row in play.cars.rows.values():
		if x.npc and Models.bike(x.model) and x.vel.length() > 4.0 and x.at.distance_to(me.at()) < least:
			least = x.at.distance_to(me.at())
			one[0] = x
	note("%d bikes on the road, the closest %.0f m away" % [play.town.traffic.trips.size(), least])
	check(one[0] != null, "somebody comes by on two wheels")
	if one[0] != null:
		var r: Cars.Row = one[0]
		await _to(r.at + r.vel.normalized() * 30.0 + Vector3(0, 0.4, 0.0))
		me.put(r.at + r.vel.normalized() * 6.0 + r.vel.normalized().cross(Vector3.UP) * 6.0 + Vector3.UP * 0.4)
		await _wait(0.3)
		var n := Strays.id_of(r.id)
		play.cars.knock_over(r)
		await _wait(0.6)
		check(not r.npc and play.strays.list.any(func(x: Object) -> bool: return int(x.id) == n), "knocked off, whoever rode it is on the street")
	play.town.set_busy(0.0)
	play.town.traffic._bag = bag


# ------------------------------------------------------------------------------------------------------------- two machines
func _guest_sees() -> void:
	check(Game.host() == OK, "the district can be hosted")
	await _to(AT)
	var r: Cars.Row = play.cars.add("stray7", 0, AT + Vector3(0, 0, 0), 0.0)
	var theirs: Cars.Row = play.cars.add("gull150", 1, AT + Vector3(4.0, 0, 4.0), 0.0)
	r.sec = 0
	theirs.sec = 0
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/bike_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2) and Net.is_ready(2), 60.0)
	if not play.players.bodies.has(2):
		check(false, "the guest gets in")
		OS.kill(pid)
		return
	(play.players.bodies[2] as Body).put(Cars.flat(theirs) * Vector3(-0.9, 0.1 - float(Models.row(theirs.model).shape.ride), 0.2))
	check(await _get_on(r), "the host gets on")
	play.cars.act("engine")
	await _until(func() -> bool: return r.car.drivetrain.running, 4.0)
	drive.throttle = 0.35
	play.cars.act("gear_up")
	await _wait(2.0)
	drive.steer = -0.5
	var most := 0.0
	for i in 60:
		await get_tree().physics_frame
		most = maxf(most, absf((r.car as Bike).lean))
	drive.steer = 0.0
	drive.throttle = 0.0
	drive.brake = 0.8
	await _until(func() -> bool: return r.vel.length() < 0.5, 6.0)
	drive.brake = 0.0
	# Now they ride, and fall.
	var top := 0.0
	var leaned := 0.0
	var off: Array = [""]
	var heard := func(_r: Object, who: int, _v: Vector3, why: String) -> void: off[0] = "%d %s" % [who, why]
	play.cars.came_off.connect(heard)
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().physics_frame
		if int(theirs.riders.get(0, 0)) == 2:
			top = maxf(top, theirs.vel.length())
			leaned = maxf(leaned, absf(atan2(-Basis(theirs.q).x.y, Basis(theirs.q).y.y)))
	await _wait(0.3)
	var x: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else {}
	check(not x.is_empty(), "the guest writes home")
	if x.is_empty():
		OS.kill(pid)
		return
	note("the guest: %s" % [x])
	check(absf(float(x.lean) - most) < 0.12 and most > 0.1, "it sees us lean %.0f degrees of %.0f" % [rad_to_deg(float(x.lean)), rad_to_deg(most)])
	check(top > 4.0 and leaned > 0.08, "we see it ride by at %.0f mph, leaning %.0f degrees" % [top * 2.237, rad_to_deg(leaned)])
	check(off[0].begins_with("2 "), "and come off (%s)" % off[0])
	check(bool(x.down) and float(x.health) < 100.0, "which hurts over there too: %.0f" % float(x.health))
	play.cars.came_off.disconnect(heard)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.05
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 40.0)
	if _scene() != "Play":
		get_tree().quit(1)
		return
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return drive
	await _until(func() -> bool: return play.players.mine() != null, 10.0)
	me = play.players.mine()
	var find := func(model: String) -> Cars.Row:
		for r: Cars.Row in play.cars.rows.values():
			if r.model == model and r.at.distance_to(AT) < 60.0:
				return r
		return null
	await _until(func() -> bool: return find.call("stray7") != null and find.call("gull150") != null, 20.0)
	var ours: Cars.Row = find.call("stray7")
	var most: Array = [0.0]
	await _until(func() -> bool:
		if int(ours.riders.get(0, 0)) == 1 and ours.vel.length() > 2.0:
			most[0] = maxf(float(most[0]), absf(atan2(-Basis(ours.q).x.y, Basis(ours.q).y.y)))
		return float(most[0]) > 0.05 and ours.vel.length() < 0.6, 30.0)
	var r: Cars.Row = find.call("gull150")
	var on: bool = await _get_on(r)
	play.cars.act("engine")
	await _wait(1.2)
	drive.throttle = 0.9
	await _wait(2.0)
	drive.steer = 0.6
	await _wait(0.7)
	drive.steer = 0.0
	await _wait(1.2)
	var v := r.vel.length()
	if r.car is Bike:                  # into something nobody saw coming
		(r.car as Bike).throw("hit")
	await _wait(1.5)
	var hp: float = me.health
	DirAccess.make_dir_recursive_absolute("user://tests")
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify({"on": on, "lean": most[0], "v": v, "down": me.ride != r.id or me.mode != Body.Mode.RIDE, "health": hp, "why": [on, me.mode, me.ride, r.id, r.car != null, r.sec, str(r.at), str(me.at()), r.riders]}))
	f.close()
	await _wait(1.0)
	get_tree().quit()


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
