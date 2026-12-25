extends "res://tools/tests/test_base.gd"
## The water taxis (docs/systems/water.md): a timetable that never puts two boats in one place, a ramp one can walk up, a deck
## that takes whoever stands on it along, and the same for a second player. `-- only <part ...>`: table board ride walk off guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Boats := preload("res://src/world/boats.gd")
const Sea := preload("res://src/world/sea.gd")
const OUT := "user://tests/boats.json"

var play: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.props.clear()
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	for p: Array in [["table", _table], ["board", _board], ["ride", _ride], ["walk", _walks], ["off", _off], ["guest", _guest_rides]]:
		if parts.is_empty() or parts.has(p[0]):
			await (p[1] as Callable).call()
	Clock.use_own_day()
	Game.to_menu()
	await get_tree().process_frame
	done("BOATS")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()


## All of a round, s by s.
func _table() -> void:
	check(Boats.fleet.size() == 2, "two boats")
	var least := INF
	var jump := 0.0
	var fast := 0.0
	var turn := 0.0
	var dry := INF
	var was: Array = [null, null]
	var waits: Dictionary = {}         # z -> longest s without a boat
	var gone: Dictionary = {}
	var n := int(Boats._slot * Boats._legs.size() * 5.0)
	for i in n:
		var tick := i * 0.2 * Clock.TICK_HZ
		var at: Array = []
		for k in 2:
			var p := Boats.pose(k, tick)
			var xf: Transform3D = p[0]
			at.append(xf.origin)
			fast = maxf(fast, (p[1] as Vector3).length())
			dry = minf(dry, Sea.tide(0.0) - 1.9 - Sea.ground(xf.origin.x, xf.origin.z))
			if was[k] != null:
				var w: Transform3D = was[k]
				jump = maxf(jump, (xf.origin - w.origin - (p[1] as Vector3) * 0.2).length())
				turn = maxf(turn, absf(angle_difference(w.basis.get_euler().y, xf.basis.get_euler().y)) / 0.2)
			was[k] = xf
		least = minf(least, (at[0] as Vector3).distance_to(at[1]))
		for z: float in Boats.row.stops:
			gone[z] = 0.0 if Boats.due(z, tick) <= 0.0 else float(gone.get(z, 0.0)) + 0.2
			waits[z] = maxf(float(waits.get(z, 0.0)), gone[z])
	check(jump < 0.1 and fast < 11.1 and turn < 0.2, "a smooth way all round: %.3f m of a jump, %.1f m/s, %.2f rad/s at most" % [jump, fast, turn])
	check(least > 30.0, "never closer than %.0f m to each other" % least)
	check(dry > 0.0, "never aground, %.1f m to spare" % dry)
	check(waits.values().max() < 480.0, "a round of %.0f s, without a boat for at most %s s" % [Boats._slot * Boats._legs.size(), waits.values().map(func(s: float) -> int: return int(s))])
	var s := Boats.due(70.0, 9000.0)
	check(Boats.due(70.0, 9000.0 + (s + 0.2) * 30.0) == 0.0, "and the board is right about the next one (%.0f s)" % s)


## On the timetable until boat k has lain at that dock for a moment.
func _to_dock(z: float, after: float) -> Boats.Boat:
	for i in 40000:
		var t := Clock.tick_count + i * 3
		for b in Boats.fleet:
			var c := Boats.course(b.k, t)
			if absf(Boats._stop_z(c.leg) - z) < 0.1 and float(c.s) == 0.0 and absf(float(c.t) - after) < 0.11:
				Clock.jump(i * 3)
				await _wait(0.5)
				return b
	return null


## Up the ramp, onto the deck.
func _board() -> void:
	await _put(Vector3(-287.5, 1.5, 70.0))
	var b := await _to_dock(70.0, 4.0)
	await _wait(0.5)
	check(me.at().y > 0.2 and me.is_on_floor() and me.aboard == 0, "on the float (%.2f)" % me.at().y)
	check(Boats.lowered(b.k, play.boats.clock) == 1.0, "the ramp is down")
	await _walk(b.xf * Vector3(b.xf.basis.inverse() .z.x * 2.7, 1.0, 0), 0.5, 8.0)
	await _wait(0.4)
	check(me.aboard == b.k + 1 and absf(me.at().y - b.y - Boats.DECK) < 0.15, "aboard, on the deck (%s)" % (b.xf.affine_inverse() * me.at()).snapped(Vector3.ONE * 0.01))


## Stands still from the dock to the open water, then walks about.
func _ride() -> void:
	var b := await _to_dock(70.0, 20.0)
	await _on(b, Vector3(0.0, 1.05, -8.5))
	await _wait(1.0)
	var spot := b.xf.affine_inverse() * me.at()
	var from := me.at()
	var worst := 0.0
	var walks := 0.0
	var t0 := Clock.tick_count
	var look: float = play.controls.yaw
	while (Clock.tick_count - t0) * Clock.DT < 24.0:
		await get_tree().physics_frame
		worst = maxf(worst, (b.xf.affine_inverse() * me.at()).distance_to(spot))
		walks = maxf(walks, me.velocity.length())
	check(me.at().distance_to(from) > 50.0 and b.vel.length() > 5.0, "it sails: %.0f m from the dock at %.1f m/s" % [me.at().distance_to(from), b.vel.length()])
	check(worst < 0.12 and walks < 0.3 and me.mode == Body.Mode.GROUND, "and we stand where we stood, %.3f m off at worst" % worst)
	check(Game.people.velocity(Players.id_of(Net.my_peer())).distance_to(b.vel) < 1.0, "others hear how fast we really go")


## Round the bend, past the cabin, and a crate that comes along.
func _walks() -> void:
	var b := await _to_dock(70.0, 25.0)
	Clock.jump(int(30.0 * 30.0))
	await _on(b, Vector3(0.0, 1.05, -8.5))
	# Round the bend one looks where one looked, seen from the deck.
	await _wait(0.5)
	var was: float = angle_difference(b.xf.basis.get_euler().y, play.controls.yaw)
	var yaw0 := b.xf.basis.get_euler().y
	await _wait(6.0)
	check(absf(angle_difference(yaw0, b.xf.basis.get_euler().y)) > 0.3 and absf(angle_difference(was, angle_difference(b.xf.basis.get_euler().y, play.controls.yaw))) < 0.05, "the view turns with it (%.2f rad)" % angle_difference(yaw0, b.xf.basis.get_euler().y))
	# From one end to the other along the side, at full speed.
	for p: Vector3 in [Vector3(2.65, 1.0, -6.5), Vector3(2.65, 1.0, 6.5), Vector3(0.0, 1.0, 8.5)]:
		var end := Time.get_ticks_msec() + 9000
		while Time.get_ticks_msec() < end:
			var d := (b.xf * p - me.at()) * Vector3(1, 0, 1)
			if d.length() < 0.4:
				break
			cmd.yaw = atan2(-d.x, -d.z)
			cmd.move = Vector2(0, 1)
			await get_tree().physics_frame
	cmd = Cmd.new()
	var there := b.xf.affine_inverse() * me.at()
	check(there.distance_to(Vector3(0, 1.0, 8.5)) < 0.7 and me.aboard == b.k + 1, "one walks past the cabin to the other end (%s)" % there.snapped(Vector3.ONE * 0.1))
	# What lies there comes along.
	var props: Node = play.props
	for i in props.list.size():
		if props.list[i][0] == "crate" and not props.broken(i):
			props.lay(i, b.xf * Vector3(0.0, 12.0, 7.4), b.xf.basis.get_euler().y)
			await _wait(0.3)
			if props.live.has(i):
				props.live[i].body.freeze = false
				props.live[i].body.sleeping = false
				props.live[i].body.global_position = b.hull.global_transform * Vector3(0.0, 1.4, 7.4)
				props.live[i].body.linear_velocity = b.vel
				props.live[i].was = b.vel
			await _wait(1.0)
			var lies: Vector3 = b.xf.affine_inverse() * props.place(i).origin
			await _wait(6.0)
			var now: Vector3 = b.xf.affine_inverse() * props.place(i).origin
			check(now.distance_to(lies) < 1.2 and Boats.holds(now), "a crate on deck comes along (slid %.2f m)" % now.distance_to(lies))
			# The floating origin moves everything back in one step.
			var at0: Vector3 = b.hull.position
			play.world.recenter(b.hull.position, 0.0)
			await _wait(1.0)
			lies = b.xf.affine_inverse() * props.place(i).origin
			check(b.hull.position.distance_to(at0) > 60.0 and lies.distance_to(now) < 0.6, "and stays when the world shifts under it (%.2f m)" % lies.distance_to(now))
			break


## Over the side, and out of the way of a boat.
func _off() -> void:
	var b := await _to_dock(70.0, 25.0)
	await _on(b, Vector3(0.0, 1.05, -8.5))
	await _until(func() -> bool: return b.vel.length() > 7.0, 40.0)
	var v := b.vel
	me.put(b.xf * Vector3(4.6, 1.6, 0.0))
	await _wait(0.1)
	check(me.aboard == 0 and me.velocity.dot(v.normalized()) > 4.0, "over the side we still have its speed (%.1f of %.1f m/s)" % [me.velocity.dot(v.normalized()), v.length()])
	await _until(func() -> bool: return me.mode == Body.Mode.SWIM, 4.0)
	await _wait(3.0)
	check(me.mode == Body.Mode.SWIM and me.aboard == 0 and me.at().distance_to(b.xf.origin) > 12.0, "and then we swim, and it is gone")


func _on(b: Boats.Boat, spot: Vector3) -> void:
	cmd = Cmd.new()
	me.velocity = Vector3.ZERO
	me.mode = Body.Mode.GROUND
	me.put(b.xf * spot)
	me.aboard = b.k + 1
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	me.put(b.xf * spot)


# ----------------------------------------------------------------------------------------------------------------- guest
## Somebody joins us on a boat that is under way, walks about on it, and we stand still.
func _guest_rides() -> void:
	check(Game.host() == OK, "the district can be hosted")
	var b := await _to_dock(70.0, 24.0)
	await _on(b, Vector3(0.0, 1.05, -8.5))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/boats_test.tscn", "--", "joins"])
	var worst := 0.0
	var spot := Vector3(0.0, 1.0, -8.5)
	var guest: Body = null
	var end := Time.get_ticks_msec() + 95_000
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		worst = maxf(worst, ((b.xf.affine_inverse() * me.at() - spot) * Vector3(1, 0, 1)).length())
		for peer: int in play.players.bodies:
			if peer != Net.my_peer():
				guest = play.players.bodies[peer]
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	if not x is Dictionary or guest == null:
		OS.kill(pid)
		check(false, "the guest reports back")
		return
	check(worst < 0.7, "we stand on deck all the while (%.2f m)" % worst)
	check(int(x.aboard) == b.k + 1 and guest.aboard == b.k + 1, "the guest is on the same boat, here and there")
	check(float(x.v) > 5.0, "which was under way (%.1f m/s)" % float(x.v))
	note("they see us %.2f m off at most, %.2f on average" % [x.apart, x.mean])
	check(float(x.apart) < 0.6 and float(x.mean) < 0.25, "they see us %.2f m from where we stand on it, %.2f on average" % [x.apart, x.mean])
	check(int(x.fixes) < int(x.steps) / 40, "and the host agrees with where they walk: %d corrections in %d steps, %.2f m the worst" % [x.fixes, x.steps, x.worst])
	check(float(x.still) < 0.5, "to them we stand still (%.2f m/s)" % float(x.still))
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 60.0)
	_find()
	await _until(func() -> bool: return play.players._stands(me) and me.aboard > 0, 20.0)
	await _until(func() -> bool: return Boats.fleet[0].vel.length() > 5.0 and Boats.fleet[1].vel.length() > 5.0, 40.0)
	await _wait(1.0)
	var out := {"aboard": me.aboard, "v": 0.0, "apart": 0.0, "mean": 0.0, "steps": 0, "still": 0.0}
	var b := Boats.of(me.aboard) if me.aboard > 0 else Boats.fleet[0]
	var fixes: int = play.players.corrections
	play.players.worst = 0.0
	var host := Players.id_of(1)
	for i in 720:
		await get_tree().physics_frame
		cmd.yaw = b.xf.basis.get_euler().y + (0.0 if i / 80 % 2 == 0 else PI)
		cmd.move = Vector2(0, 1) if i % 80 < 50 else Vector2.ZERO
		out.v = maxf(float(out.v), b.vel.length())
		out.steps += 1
		var p: Object = play.people.shown.get(host)
		if p != null:
			var there: Vector3 = b.hull.get_global_transform_interpolated().affine_inverse() * p.position
			var off := ((there - Vector3(0.0, 1.0, -8.5)) * Vector3(1, 0, 1)).length()
			out.apart = maxf(float(out.apart), off)
			out.mean += off / 720.0
			out.still = maxf(float(out.still), p._v.length())
		else:
			out.apart = 99.0
	out.fixes = play.players.corrections - fixes
	out.worst = play.players.worst
	out.aboard = me.aboard
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await _wait(10.0)
	get_tree().quit()


# ---------------------------------------------------------------------------------------------------------------- helpers
func _put(at: Vector3) -> void:
	cmd = Cmd.new()
	me.put(at)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)


func _walk(to: Vector3, near: float, s: float) -> void:
	var end := Time.get_ticks_msec() + s * 1000.0
	while Time.get_ticks_msec() < end:
		var d := (to - me.at()) * Vector3(1, 0, 1)
		if d.length() < near:
			break
		cmd.yaw = atan2(-d.x, -d.z)
		cmd.move = Vector2(0, 1)
		await get_tree().physics_frame
	cmd = Cmd.new()


func _scene() -> String:
	return "" if get_tree().current_scene == null else String(get_tree().current_scene.name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, most: float) -> void:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
