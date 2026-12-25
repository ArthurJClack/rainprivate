extends "res://tools/tests/traffic_rules_test.gd"
## Birds (src/view/birds.gd): there are some, they walk about, and they are off when something comes. `-- only <part>`.

const Birds := preload("res://src/view/birds.gd")

var birds: Birds


func _name_() -> String:
	return "BIRDS"


func _parts() -> Array:
	return [["about", _about], ["people", _people], ["cars", _by_car], ["noise", _noise]]


## Only this one, `at` world.
func _flock(kind: String, at: Vector3, n: int) -> Birds.Flock:
	birds.flocks.clear()
	birds._new = 99.0
	return birds.settle(kind, birds._ground(play.world.from_world(at.x, at.y + 2.0, at.z), 5.0), n, false)


func _up_there(f: Birds.Flock) -> int:
	return f.birds.filter(func(b: Birds.Bird) -> bool: return b.air).size()


func _about() -> void:
	birds = play.birds
	var got: bool = await _when(func() -> bool: return birds.flocks.size() >= 3, 25.0)
	note("%s" % [birds.flocks.map(func(f: Birds.Flock) -> String: return "%d %s" % [f.birds.size(), f.kind])])
	check(got, "birds about")
	var f := _flock("pigeon", AT + Vector3(9, 0, 0), 8)
	check(f.birds.size() == 8 and _up_there(f) == 0, "eight pigeons on the ground")
	var were := f.birds.map(func(b: Birds.Bird) -> Vector3: return b.at)
	var bowed := [0]
	await _until(func() -> bool:
		bowed[0] += int(f.birds.any(func(b: Birds.Bird) -> bool: return b.bow < -0.7))
		return false, 7.0)
	var went := range(8).filter(func(i: int) -> bool: return f.birds[i].at.distance_to(were[i]) > 0.2).size()
	check(went > 2 and bowed[0] > 10 and _up_there(f) == 0, "they walk about (%d) and peck" % went)
	check(Cost.avg(&"birds") < 0.35, "at %.3f ms a frame" % Cost.avg(&"birds"))


func _people() -> void:
	birds = play.birds
	me.put(AT)
	await _wait(1.0)
	var f := _flock("pigeon", AT + Vector3(0, 0, -7), 8)
	var home := f.home
	var was := birds.flushed
	await _wait(2.0)
	check(_up_there(f) == 0, "someone 7 m off is nothing to them")
	cmd.move = Vector2(0, 1)
	cmd.yaw = 0.0
	var got: bool = await _when(func() -> bool: return _up_there(f) > 3, 8.0)
	cmd.move = Vector2.ZERO
	check(got and birds.flushed == was + 1, "walk into them and they are off")
	got = await _when(func() -> bool: return _up_there(f) == 0, 20.0)
	var on := f.birds.all(func(b: Birds.Bird) -> bool: return birds._ground(b.at + Vector3.UP * 0.3, 0.6) != Vector3.INF)
	check(got and (f.leaves or on and f.home.distance_to(home) > 8.0), "and come down %.0f m on, on something" % f.home.distance_to(home))


func _by_car() -> void:
	birds = play.birds
	var p := _near_lane(110.0)
	me.put(_walkway(p, 40.0, 9.0))
	await _wait(2.0)
	var f := _flock("crow", p.at(70.0)[0], 3)
	await _wait(1.0)
	var calm := _up_there(f) == 0
	var r: Cars.Row = town.send_out("marquess", p, 20.0, 9.0, 1)
	var got: bool = await _when(func() -> bool: return _up_there(f) > 0, 12.0)
	check(calm and got, "a car sends them up (%.0f m off)" % r.at.distance_to(play.world.to_world_v(f.birds[0].from) if play.world.has_method("to_world_v") else r.at))


func _noise() -> void:
	birds = play.birds
	me.put(AT)
	await _wait(1.0)
	var f := _flock("gull", AT + Vector3(25, 0, 0), 4)
	await _wait(0.5)
	play.combat.shot.emit(1, "harbor_9", AT, PackedVector3Array([Vector3.UP]), false)
	check(await _when(func() -> bool: return _up_there(f) == 4, 3.0), "a shot, and all are up")
	var w: float = play.weather.values.rain
	play.weather.values.rain = 0.9
	f = _flock("pigeon", AT + Vector3(8, 0, 0), 6)
	birds._around(12.0, false)
	check(f.leaves, "pouring rain: they go home")
	play.weather.values.rain = w
