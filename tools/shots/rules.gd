extends "res://tools/tests/traffic_rules_test.gd"
## The rules of the road as the player sees them: build/shots/rules_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/rules.tscn -- [sign crew cop tow crash rage bus night]

const Textures := preload("res://src/render/texture_sets.gd")

var cam := Camera3D.new()
var see := Vector3.ZERO
var from := Vector3.ZERO


func _ready() -> void:
	_shots.call_deferred()


func _process(_dt: float) -> void:
	if cam.is_inside_tree():
		cam.global_position = _here(from)
		cam.look_at(_here(see))
		cam.make_current()


func _here(at: Vector3) -> Vector3:
	return play.world.from_world(at.x, at.y, at.z)


func _shots() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 30
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _when(func() -> bool: return _up(), 20.0)
	play = get_tree().current_scene
	town = play.town
	works = town.works
	ways = town.traffic.ways
	g = ways.graph
	rules = Habits.rules()
	town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	sec = play.security
	me = play.players.mine()
	cam.fov = 50.0
	_quick()
	var want := OS.get_cmdline_user_args()
	for p: Array in _pictures():
		if want.is_empty() or want.has(p[0]):
			await (p[1] as Callable).call()
			_tidy()
	Game.close_world()
	get_tree().quit()


func _pictures() -> Array:
	return [["sign", _s_sign], ["crew", _s_crew], ["cop", _s_cop], ["tow", _s_tow], ["crash", _s_crash], ["rage", _s_rage], ["bus", _s_bus], ["fire", _s_fire], ["cannon", _s_cannon], ["night", _s_night]]


func _look(a: Vector3, at: Vector3) -> void:
	from = a
	see = at
	if not cam.is_inside_tree():
		add_child(cam)


## Stand somewhere near but out of the picture, and let it all load.
func _set_up(at: Vector3) -> void:
	get_viewport().disable_3d = true
	await _go_to(at)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().process_frame


func _shot(s: String) -> void:
	get_viewport().disable_3d = false
	for n in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/rules_%s.png" % s)
	get_viewport().disable_3d = true
	print("shot rules_", s)


func _side(p: Ways.Piece, s: float, right: float, up: float) -> Vector3:
	return _walkway(p, s, right) + Vector3.UP * up


func _s_sign() -> void:
	rules.crew = 900.0
	var p := _stop_lane()
	await _set_up(_walkway(p, p.length - 40.0))
	_knock_down(town.control.signs[Works.Signs.key(p, g)])
	var r: Cars.Row = town.send_out("overlook", p, p.length - 32.0, 9.0, 2)
	(r.trip as Traffic.Trip).habits = Habits.of("tourist", town.traffic.rng)
	_look(_side(p, p.length - 13.0, 3.6, 2.0), p.at(p.length)[0] + _side(p, 0.0, 2.0, 0.6) - _side(p, 0.0, 0.0, 0.0))
	await _when(func() -> bool: return r.trip == null or (r.trip as Traffic.Trip).piece != p, 12.0)
	await _shot("sign")
	rules.crew = 0.5


func _s_crew() -> void:
	var p := _stop_lane()
	await _set_up(_walkway(p, p.length - 30.0))
	_knock_down(town.control.signs[Works.Signs.key(p, g)])
	await _when(func() -> bool: return _truck("fix") != null and _truck("fix").worker != null, 120.0)
	var j := _truck("fix")
	if j == null or j.worker == null:
		return
	await get_tree().create_timer(3.0).timeout
	var mid: Vector3 = (j.truck.at + j.worker.body.at()) * 0.5
	_look(mid + (p.at(p.length)[1] as Vector3) * 9.0 + Vector3.UP * 2.4, mid + Vector3.UP * 0.9)
	await _shot("crew")


func _s_cop() -> void:
	rules.crew = 900.0
	var n := _big_node()
	var mid: Vector3 = g.nodes[n].pos
	await _set_up(mid + Vector3(14, 0, 14))
	town.lights(n, Gone.DARK)
	town.set_busy(1.0)
	await _when(func() -> bool: return int(g.out.get(n, 0)) == Gone.COP, 150.0)
	await get_tree().create_timer(5.0).timeout
	_look(mid + Vector3(5.0, 1.9, 5.5), mid + Vector3.UP * 1.3)
	await _shot("cop")
	town.lights(n, Gone.WORKS)
	rules.crew = 0.5


func _s_tow() -> void:
	rules.tow_for = 9.0
	var p := _near_lane(110.0)
	await _set_up(_walkway(p, p.length * 0.4))
	var r: Cars.Row = town.send_out("marquess", p, p.length * 0.4, 0.0, 1)
	await _when(func() -> bool: return r.car != null, 5.0)
	town.derail(r)
	(r.pilot as Driver).tries = 9
	(r.pilot as Driver).wait = 0.5
	await _when(func() -> bool: return works.carried.has(r.id), 150.0)
	await get_tree().create_timer(3.0).timeout
	var truck: Cars.Row = works.carried[r.id][0]
	_look(truck.xf() * Vector3(4.6, 1.3, 8.5), truck.xf() * Vector3(0, 0.3, 2.0))
	await _shot("tow")
	await _when(func() -> bool: return works.carried.has(r.id) and works.carried[r.id][1] != null, 30.0)
	_look(truck.xf() * Vector3(5.5, 0.9, -6.0), truck.xf() * Vector3(0, 0.4, 0.5))
	await _shot("towed")


func _s_crash() -> void:
	rules.tow = 900.0
	var p := _near_lane(110.0)
	await _set_up(_walkway(p, p.length * 0.5 - 40.0))
	var two: Array = await _two(p)
	town.traffic.crashed.emit((two[0] as Cars.Row).trip, (two[1] as Cars.Row).trip)
	await _when(func() -> bool: return works._person_of(two[0]) != null and works._person_of(two[0]).body.gesture == Works.TALK, 25.0)
	await get_tree().create_timer(2.0).timeout
	var mid: Vector3 = ((two[0] as Cars.Row).at + (two[1] as Cars.Row).at) * 0.5
	var who: Works.Person = works._person_of(two[0])
	if who != null:
		mid = who.body.at()
	_look(mid + _side(p, 0.0, -5.5, 0.0) - _side(p, 0.0, 0.0, 0.0) + (p.at(20.0)[1] as Vector3) * 3.0 + Vector3.UP * 1.9, mid + Vector3.UP * 0.9)
	await _shot("crash")
	rules.tow = 0.5


func _s_rage() -> void:
	var p := _near_lane(110.0)
	var s := p.length * 0.5
	await _set_up(p.at(s)[0])
	var r: Cars.Row = town.send_out("overlook", p, s - 30.0, 0.0, 1)
	(r.trip as Traffic.Trip).habits = Habits.of("aggressive", town.traffic.rng)
	await _when(func() -> bool:
		me.health = 100.0
		return works._person_of(r) != null, 60.0)
	await get_tree().create_timer(1.6).timeout
	_look(_side(p, s + 3.5, -4.0, 1.9), _side(p, s - 2.5, 0.0, 1.0))
	await _shot("rage")


func _s_bus() -> void:
	for p: Ways.Piece in town.traffic.bus_stops:
		var s := float(town.traffic.bus_stops[p][0])
		if s < 60.0 or p.length - s < 14.0:
			continue
		await _set_up(_walkway(p, s))
		var r: Cars.Row = town.send_out("longliner", p, s - 45.0, 0.0, 0)
		if r == null:
			continue
		town.traffic._plan(r.trip)
		await _when(func() -> bool: return r.trip == null or (r.trip as Traffic.Trip).rest > 0.0, 30.0)
		_look(_side(p, s + 9.0, 9.0, 2.2), _side(p, s - 2.0, 0.0, 1.3))
		await _shot("bus")
		return


func _s_fire() -> void:
	var p := _near_lane(110.0)
	var s := p.length * 0.5
	var at := _walkway(p, s, 4.2)
	await _set_up(_walkway(p, s - 14.0, 8.0))
	play.hoses.table().wait = [0.5, 0.6]
	for k in 5:
		play.liquids.spill("diesel", at + Vector3(k % 3, 0.1, k / 3), 2600)
	await get_tree().create_timer(0.5).timeout
	play.liquids.ignite(at + Vector3(1, 0, 0), 2.0, 0)
	await _when(func() -> bool: return not play.hoses.jets.is_empty(), 90.0)
	await get_tree().create_timer(0.8).timeout
	var who: Vector3 = (play.hoses.jets.values()[0].from if not play.hoses.jets.is_empty() else at)
	var truck: Vector3 = works.jobs[0].truck.at if not works.jobs.is_empty() and works.jobs[0].truck != null else at
	var mid := (who + truck) * 0.5
	var out := (at - (p.at(s)[0] as Vector3)).normalized()
	_look(mid + out * 9.0 + (at - truck).normalized() * 5.0 + Vector3.UP * 2.6, mid + Vector3.UP * 0.7)
	await _shot("fire")
	_look(truck + out * 8.0 + (truck - at).normalized() * 6.0 + Vector3.UP * 2.2, truck + Vector3.UP * 0.4)
	await _shot("engine")


func _s_cannon() -> void:
	var p := _near_lane(110.0)
	var s := p.length * 0.5
	await _set_up(p.at(s)[0])
	var way: Vector3 = p.at(s)[1]
	var r: Cars.Row = play.cars.add("hosewright", 0, p.at(s)[0] + Vector3.UP * 0.2, atan2(-way.x, -way.z))
	await get_tree().create_timer(1.0).timeout
	me.ride = r.id
	r.riders[0] = Players.id_of(1)
	me.spot = 0
	me.way_t = 1.0
	me.mode = Body.Mode.RIDE
	cmd.hands = Cmd.H.FIRE
	cmd.yaw = atan2(-way.x, -way.z) + 0.35
	cmd.pitch = 0.1
	await get_tree().create_timer(1.6).timeout
	var right := way.cross(Vector3.UP)
	_look(r.at - way * 9.0 + right * 6.5 + Vector3.UP * 3.4, r.at + way * 7.0 + Vector3.UP * 1.2)
	await _shot("cannon")
	cmd.hands = 0


func _s_night() -> void:
	play.weather.hold(1.0)
	var n := _big_node()
	var mid: Vector3 = g.nodes[n].pos
	await _set_up(mid + Vector3(14, 0, 14))
	_look(mid + Vector3(3.0, 2.2, 14.0), mid + Vector3(6.0, 3.2, -8.0))
	await _shot("night")
	play.weather.hold(13.0)
	await get_tree().create_timer(1.0).timeout
	await _shot("walk")
