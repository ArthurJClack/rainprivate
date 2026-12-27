extends "res://tools/tests/sewers_test.gd"
## The storm drain that opens on the ship canal (src/world/outfall.gd), on the big map: one walks in from the street and out again,
## the float follows the tide, a boat lies beside it, high water throws one out, officers use that way too.
## `-- only <part ...>`: stairs tides boat flood light in_after out_after

const Outfall := preload("res://src/world/outfall.gd")
const Sea := preload("res://src/world/sea.gd")
const Models := preload("res://src/vehicles/models.gd")
const Drains := preload("res://src/police/drains.gd")

var at: Vector3                    # the middle of the opening, on the walkways


func _title() -> String:
	return "OUTFALL"


func _map() -> String:
	return "halloway"


func _parts() -> Array:
	sewers = play.sewers
	var all := sewers.list.filter(func(r: Dictionary) -> bool: return r.has("mouth"))
	check(all.size() >= 1, "%d drains open on the sea" % all.size())
	one = all[0]
	at = Vector3(float(one.x), float(one.y), float(one.mouth.z))
	return [["stairs", _stairs], ["tides", _tides], ["boat", _boat], ["flood", _flood], ["light", _light], ["in_after", _in_after], ["out_after", _out_after]]


func _stand(p: Vector3) -> void:
	cmd.move = Vector2.ZERO
	cmd.buttons = 0
	me.put(p + Vector3.UP * 0.1)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.6)


## From the street into the last chamber and back up, on foot all the way.
func _stairs() -> void:
	var way := Outfall.way(one)
	await _stand(way[0])
	check(me.mode == Body.Mode.GROUND and absf(me.at().y - way[0].y) < 0.4, "one stands at the top of the stairs: %s" % (me.at() - way[0]))
	for p: Vector3 in [way[1], way[2]]:
		check(await _go_to(p) > 0.0 and absf(me.at().y - p.y) < 0.15, "and walks down: %s" % (me.at() - at))
	check(sewers.outside(me.at()) == sewers.list.find(one) and sewers.at(me.at()) < 0, "that is the ledge")
	for z: float in [-3.0, -30.0, float(one.stops[-1][0]) - at.z]:
		check(await _go_to(Vector3(at.x - 1.1, at.y, at.z + z), 20.0) > 0.0 and absf(me.at().y - at.y) < 0.15, "in, %.0f m: %s" % [-z, me.at() - at])
	check(sewers.at(me.at()) == sewers.list.find(one), "that is the drain")
	await _go_to(way[2], 25.0)
	await _go_to(way[1], 15.0)
	check(await _go_to(way[0]) > 0.0 and absf(me.at().y - way[0].y) < 0.4, "and up again: %s" % (me.at() - way[0]))


func _tides() -> void:
	var f: Outfall.Float = play.outfall.list[sewers.list.filter(func(r: Dictionary) -> bool: return r.has("mouth")).find(one)]
	var mid := Outfall.middle(one)
	var was := Sea.still
	Sea.still = false
	for level: float in [-1.8, 0.0, 1.8]:
		Sea.hold = level
		await _stand(Outfall.way(one)[2])
		await _wait(2.5)
		check(absf(f.y - level - Outfall.HIGH) < 0.35, "tide %.1f: the float stands at %.2f" % [level, f.y])
		await _go_to(Vector3(at.x + 3.0, at.y, at.z + Outfall.LANE))
		var s := await _go_to(Vector3(mid.x, 0, at.z + Outfall.LANE + 0.2), 14.0)
		check(s > 0.0 and absf(me.at().y - f.y) < 0.25 and me.mode == Body.Mode.GROUND, "down the gangway in %.1f s, %.2f over the deck" % [s, me.at().y - f.y])
		s = await _go_to(Vector3(at.x + 2.0, 0, at.z + Outfall.LANE), 14.0)
		check(s > 0.0 and absf(me.at().y - at.y) < 0.15, "and up in %.1f s: %s" % [s, me.at() - at])
	Sea.hold = NAN
	Sea.still = was


func _boat() -> void:
	var mid := Outfall.middle(one)
	for model: String in ["kittiwake", "mudhen"]:
		var shape: Dictionary = Models.row(model).shape
		var out := Outfall.FLOAT.size.y * 0.5 + 0.2 + float(shape.width) * 0.5
		var r: Object = play.cars.add(model, 0, mid + Vector3(0, -float(shape.ride), out), PI * 0.5)
		await _stand(Vector3(mid.x, 0.5, mid.z + 0.6))
		await _wait(3.0)
		check(Vector2(r.at.x - mid.x, r.at.z - mid.z - out).length() < 2.5, "%s stays beside the float: %s" % [model, r.at - mid])
		check(Sea.level - Sea.ground(r.at.x, r.at.z) > 2.0, "with %.1f m of water under it" % (Sea.level - Sea.ground(r.at.x, r.at.z)))
		var near := false
		for s in Models.seats(model).size():
			var o: Vector3 = (Models.seats(model)[s] as Dictionary).out
			if play.cars.other_side(r, s):
				o.x = -o.x
			near = near or Outfall.on(one, r.xf() * o)
		check(near, "one gets out onto the float")
		play.cars.remove(r.id)
		await _wait(0.3)


## After hours of rain it takes one along and out over the edge.
func _flood() -> void:
	Sewers.hold = 1.0
	await _stand(at + Vector3(0.0, -Sewers.LOW, -9.0))
	await _until(func() -> bool: return me.at().z > at.z + Outfall.OUT, 12.0)
	check(me.at().z > at.z + Outfall.OUT, "the water takes us out of it: %s" % (me.at() - at))
	await _until(func() -> bool: return me.mode == Body.Mode.SWIM, 5.0)
	check(me.mode == Body.Mode.SWIM, "into the canal: %s" % Body.Mode.keys()[me.mode])
	await _stand(at + Vector3(-3.0, 0.0, Outfall.LANE))
	check(await _go_to(at + Vector3(3.0, 0.0, Outfall.LANE)) > 0.0 and absf(me.at().y - at.y) < 0.15, "but one can cross it on the ledge: %s" % (me.at() - at))
	Sewers.hold = NAN


func _light() -> void:
	play.weather.hold(13.0)
	await _wait(1.0)
	var day := sewers.light(at + Vector3(0, 1, -2.0))
	var deep := sewers.light(at + Vector3(0, 1, -33.0))
	play.weather.hold(1.0)
	await _wait(1.0)
	var night := sewers.light(at + Vector3(0, 1, -2.0))
	check(day > 0.6 and night < day - 0.2, "daylight comes in: %.2f by day, %.2f at night, %.2f further in" % [day, night, deep])


## Officers up on the bank, us in the tunnel by the opening: down the stairs they come.
func _in_after() -> void:
	await _chase(at + Vector3(-1.1, 0.0, -14.0), Outfall.way(one)[0] + Vector3(0, 0, -5.0), func(o: Object) -> bool: return sewers.at(o.body.at()) >= 0, "in after us")


## And from inside: we stand on the float.
func _out_after() -> void:
	var mid := Outfall.middle(one)
	await _chase(Vector3(mid.x, 0.5, mid.z), at + Vector3(-1.1, 0.0, -14.0), func(o: Object) -> bool: return sewers.outside(o.body.at()) >= 0, "out after us")


func _chase(us: Vector3, them: Vector3, there: Callable, what: String) -> void:
	await _stand(us)
	var u := _patrol(1)
	check(u != null and u.crew[0].body != null, "two officers")
	if u == null:
		return
	for k in u.crew.size():
		(u.crew[k].body as Body).put(them + Vector3(0.0, 0.1, -1.2 * k))
	var seen := false
	var close := INF
	var t0 := Engine.get_physics_frames()
	while Engine.get_physics_frames() - t0 < 60 * 40 and not (seen and close < 7.0):
		if (Engine.get_physics_frames() - t0) % 120 < 6:
			note("%s" % [u.crew.map(func(o: Object) -> String: return "%s goal %s" % [(o.body.at() - at).snappedf(0.1), (o.goal - at).round()] if o.body != null else "-")])
		if u.case != null:
			u.case.last = us
			u.case.seen = Clock.game_s
		for o in u.crew:
			if o.body != null:
				seen = seen or there.call(o)
				if there.call(o):
					close = minf(close, o.body.at().distance_to(me.at()))
		await _steps(6)
	check(seen, "one comes %s" % what)
	check(close < 7.0, "to %.1f m" % close)
	_send_home(u)
