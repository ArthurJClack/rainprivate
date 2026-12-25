extends "res://tools/tests/traffic_rules_test.gd"
## Fire engines (src/world/hoses.gd): somebody calls, one comes, it is put out; the cannon on the roof. `-- only <part>`.

const Hoses := preload("res://src/world/hoses.gd")


func _name_() -> String:
	return "HOSES"


func _parts() -> Array:
	return [["aim", _aim], ["comes", _comes], ["cannon", _cannon]]


func _aim() -> void:
	for to: Vector3 in [Vector3(8, 0, 0), Vector3(3, 0.5, 6), Vector3(-12, -1, 2)]:
		var from := Vector3(0, 1.1, 0)
		var v := Hoses._throw(from, to, 15.0)
		var t := Vector2(to.x, to.z).length() / Vector2(v.x, v.z).length()
		var p := from + v * t + Vector3.DOWN * 0.5 * Hoses.FALLS * t * t
		check(p.distance_to(to) < 0.1 and absf(v.length() - 15.0) < 0.01, "water thrown at %s comes down there (%.2f m off)" % [to, p.distance_to(to)])


func _comes() -> void:
	var hoses: Hoses = play.hoses
	Hoses.table().wait = [0.5, 1.0]
	var p := _near_lane(110.0)
	var s := p.length * 0.5
	var at := _walkway(p, s, 3.6)
	await _go_to(_walkway(p, s - 26.0, 7.0))
	for k in 4:
		play.liquids.spill("diesel", at + Vector3(k % 2, 0.1, k / 2), 3500)
	await get_tree().create_timer(0.6).timeout
	check(play.liquids.ignite(at, 2.5, 0), "a street on fire")
	var got: bool = await _when(func() -> bool: return works.jobs.any(func(j: Works.Job) -> bool: return j.kind == "fire"), 25.0)
	check(got, "somebody calls")
	if not got:
		return
	var j: Works.Job = works.jobs.filter(func(x: Works.Job) -> bool: return x.kind == "fire")[0]
	got = await _when(func() -> bool: return j.truck != null, 10.0)
	check(got and j.truck.model == "hosewright" and j.truck.windows & Cars.BEACON == Cars.BEACON, "an engine is on its way, with siren")
	var feed := func() -> void:                    # let it wait for them
		if play.liquids.flames.size() < 3:
			play.liquids.spill("diesel", at + Vector3.UP * 0.1, 900)
			play.liquids.ignite(at, 2.5, 0)
	var last := [0.0]
	got = await _when(func() -> bool:
		feed.call()
		if j.truck != null and Time.get_ticks_msec() - float(last[0]) > 8000.0:
			last[0] = float(Time.get_ticks_msec())
			note("%s, %.0f m off, %.1f m/s, on %s %.0f" % [j.truck.at.round(), j.truck.at.distance_to(at), j.truck.vel.length(), j.truck.trip.piece.lane if j.truck.trip != null else -1, j.truck.trip.s if j.truck.trip != null else 0.0])
		return j.worker != null, 100.0)
	check(got, "it gets there (%.0f m from the fire)" % (j.truck.at.distance_to(at) if j.truck != null else -1.0))
	if not got:
		return
	check(j.truck.at.distance_to(at) > 8.0, "and doesn't stop in it")
	got = await _when(func() -> bool:
		feed.call()
		return not hoses.jets.is_empty(), 25.0)
	check(got, "they take the hose")
	if got:
		var jet: Hoses.Jet = hoses.jets.values()[0]
		note("water lands %.1f m from the fire, %d squares burn" % [jet.to.distance_to(at), play.liquids.flames.size()])
	got = await _when(func() -> bool: return play.liquids.flames.is_empty(), 60.0)
	check(got and int(hoses.count.out) > 0, "and put it out (%d squares)" % hoses.count.out)
	got = await _when(func() -> bool: return j.worker == null, 60.0)
	check(got and j.truck.trip != null, "back in, and away")
	await get_tree().create_timer(1.5).timeout
	check(hoses.fires.is_empty() and hoses.jets.is_empty(), "done with")


func _cannon() -> void:
	var hoses: Hoses = play.hoses
	var p := _near_lane(110.0)
	var s := p.length * 0.5
	var way: Vector3 = p.at(s)[1]
	await _go_to(_walkway(p, s))
	for r: Cars.Row in play.cars.rows.values():
		if r.at.distance_to(p.at(s)[0]) < 40.0 and r.trip == null:
			play.cars.remove(r.id)
	var r: Cars.Row = play.cars.add("hosewright", 0, p.at(s)[0] + Vector3.UP * 0.2, atan2(-way.x, -way.z))
	await _when(func() -> bool: return r.car != null, 5.0)
	await get_tree().create_timer(2.0).timeout
	note("%s %.3f up, %.2f m/s, %s" % [r.at - p.at(s)[0], r.xf().basis.y.y, r.vel.length(), r.car.wheels.map(func(w: Object) -> float: return snappedf(w.compression, 0.01))] if r.car != null else "gone")
	check(r.xf().basis.y.y > 0.98 and absf(r.vel.length()) < 0.3, "it stands on its wheels")
	me.ride = r.id
	r.riders[0] = Players.id_of(1)
	me.spot = 0
	me.way_t = 1.0
	me.mode = Body.Mode.RIDE
	cmd.yaw = atan2(-way.x, -way.z)
	cmd.pitch = -0.1
	await get_tree().create_timer(0.4).timeout
	check(hoses.jets.is_empty() and me.mode == Body.Mode.RIDE, "at the wheel, nothing yet")
	cmd.hands = Cmd.H.FIRE
	await get_tree().create_timer(1.0).timeout
	check(hoses.jets.has(Players.id_of(1)), "FIRE is the cannon")
	if not hoses.jets.has(Players.id_of(1)):
		return
	var to: Vector3 = hoses.jets[Players.id_of(1)].to
	check((to - r.at).dot(way) > 14.0, "water lands %.0f m ahead" % (to - r.at).dot(way))
	cmd.hands = 0
	for k: int in play.liquids.pools.keys():       # the street is wet, and that is what water is for
		play.liquids.pools.erase(k)
	play.liquids.spill("diesel", to + Vector3.UP * 0.1, 4000)
	await get_tree().create_timer(0.8).timeout
	play.liquids.ignite(to, 2.0, 0)
	await get_tree().create_timer(2.0).timeout
	var burns: int = play.liquids.flames.size()
	cmd.hands = Cmd.H.FIRE
	await _when(func() -> bool: return play.liquids.flames.is_empty(), 12.0)
	check(burns > 0 and play.liquids.flames.is_empty(), "it puts a fire out (%d squares)" % burns)
	var left: float = hoses.tanks[r.id]
	check(left < float(Hoses.table().tank) - 0.3, "the tank has %.0f s left" % left)
	cmd.hands = 0
	await get_tree().create_timer(1.5).timeout
	check(float(hoses.tanks[r.id]) > left and hoses.jets.is_empty(), "and fills again")
	var plugs: Array = range(play.props.list.size()).filter(func(i: int) -> bool: return String(play.props.list[i][0]) == "hydrant" and not play.props.broken(i))
	var fake := Cars.Row.new()
	fake.model = "hosewright"
	fake.at = play.props.place(plugs[0]).origin + Vector3(4, 1, 0)
	check(hoses._by_plug(fake) and not hoses._by_plug(r), "a hydrant fills it faster (%d of those about)" % plugs.size())
	r.riders.erase(0)
	me.ride = 0
	me.mode = Body.Mode.GROUND
	play.cars.remove(r.id)
