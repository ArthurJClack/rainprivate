extends "res://tools/shots/rules.gd"
## The bus and cabs: build/shots/rides_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/rides.tscn -- [wave in first bus inside]

const Fares := preload("res://src/traffic/fares.gd")


func _pictures() -> Array:
	return [["wave", _s_wave], ["in", _s_in], ["first", _s_first], ["bus", _s_ride.bind(false)], ["inside", _s_ride.bind(true)]]


func _keep(s: String) -> void:
	get_viewport().disable_3d = false
	for n in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/rides_%s.png" % s)
	get_viewport().disable_3d = true
	print("rides_%s" % s)


func _own_view() -> void:
	if cam.is_inside_tree():
		remove_child(cam)
	play.cam.make_current()
	play.players.read_input = play.controls.command


func _cab() -> Cars.Row:
	var good := ways.lanes.filter(func(q: Ways.Piece) -> bool: return q.length > 115.0 and not q.ends and q.speed < 18.0)
	var p: Ways.Piece = good[0]
	await _set_up(_walkway(p, 92.0, 6.0))
	return town.send_out("fareway", p, 52.0, 0.0, 0)


func _turn_to(at: Vector3) -> void:
	var to := at - me.at()
	play.controls.yaw = atan2(-to.x, -to.z)
	play.controls.pitch = -0.06


func _s_wave() -> void:
	var r: Cars.Row = await _cab()
	_own_view()
	for n in 10:
		_turn_to(r.at)
		await get_tree().process_frame
	await _keep("wave")
	play.fares.wave(r.id)
	await _when(func() -> bool: return r.trip != null and r.trip.rest > 0.0, 30.0)
	_look(r.at + r.xf().basis * Vector3(4.2, 1.5, -5.0), r.at + Vector3.UP * 0.2)
	await _keep("cab")
	_look(r.at + r.xf().basis * Vector3(-5.0, 1.2, 1.0), r.at)
	await _keep("cab_side")


func _s_in() -> void:
	var r: Cars.Row = await _cab()
	play.fares.wave(r.id)
	await _when(func() -> bool: return r.trip != null and r.trip.rest > 0.0, 30.0)
	me._get_in(r.id, 3)
	await _when(func() -> bool: return me.way_t >= 1.0, 5.0)
	_own_view()
	await _wait(2.0)
	await _keep("ask")
	var to := Vector3.INF
	for p in ways.lanes:
		if not p.ends and p.length > 60.0 and p.at(30.0)[0].distance_to(r.at) > 500.0:
			to = _walkway(p, 30.0, 4.0)
			break
	play.crew.marks[1] = to
	await _wait(6.0)
	await _keep("in")
	play.fares.speak("chat")
	Input.action_press(&"p_social")
	await _wait(0.9)
	await _keep("talk")
	Input.action_release(&"p_social")


## What the driver says, from the back seat.
func _s_first() -> void:
	var r: Cars.Row = await _cab()
	play.fares.wave(r.id)
	await _when(func() -> bool: return r.trip != null and r.trip.rest > 0.0, 30.0)
	me._get_in(r.id, 3)
	await _when(func() -> bool: return me.way_t >= 1.0, 5.0)
	_own_view()
	play.controls.first_person = true
	await _wait(5.0)
	play.speech.say(r.id, "I don't ask what's in the bag. That's my whole secret.", 60.0)       # slow pictures take longer than they talk
	await _wait(0.3)
	await _keep("in_first")
	play.controls.first_person = false


func _s_ride(inside: bool) -> void:
	var stops: Dictionary = town.traffic.bus_stops
	for p: Ways.Piece in stops:
		var s := float(stops[p][0])
		if s < 60.0 or p.length - s < 14.0:
			continue
		await _set_up(_walkway(p, s))
		var r: Cars.Row = town.send_out("longliner", p, s - 45.0, 0.0, 0)
		if r == null:
			continue
		town.traffic._plan(r.trip)
		await _when(func() -> bool: return r.trip != null and r.trip.rest > 0.0, 30.0)
		_own_view()
		if inside:
			me._get_in(r.id, 2)
			await _when(func() -> bool: return me.way_t >= 1.0, 5.0)
			play.controls.first_person = true
			await _wait(1.0)
			await _keep("bus_first")
			play.controls.first_person = false
			return
		me.put(r.xf() * (Cars.Models.seats(r.model)[1].out as Vector3) + Vector3.UP * 0.12)
		_turn_to(r.at)
		await _wait(0.5)
		await _keep("board")
		me._get_in(r.id, 2)
		await _wait(0.75)
		await _keep("aisle")
		await _when(func() -> bool: return me.way_t >= 1.0, 5.0)
		await _wait(5.0)
		await _keep("bus")
		return
