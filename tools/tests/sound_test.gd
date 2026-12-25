extends "res://tools/tests/test_base.gd"
## Footsteps and the city around: what is made, when it is heard, and one step for every foot that comes down.

const Steps := preload("res://src/view/steps.gd")
const Ambience := preload("res://src/view/ambience.gd")
const Person := preload("res://src/view/person.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const Origin := preload("res://src/world/origin.gd")
const WorldState := preload("res://src/core/world_state.gd")
const Weather := preload("res://src/world/weather.gd")


func _ready() -> void:
	var out := {}
	Steps.compose(out)
	check(out.size() == Steps.KINDS.size() * Steps.EACH, "a sound for every kind of ground")
	for r: Dictionary in Surfaces.rows():
		check(Steps.KINDS.has(Steps.kind_of(String(r.id))), "a shoe on %s has a sound" % r.id)
	check(out["stone0"] != out["stone1"], "no two steps the same")
	for bus: String in ["City", "Steps"]:
		check(AudioServer.get_bus_index(bus) >= 0, "there is a bus for %s" % bus)
	await _walks()
	await _city()
	done("SOUND")


func _walks() -> void:
	var world := Origin.new()
	add_child(world)
	var floor_ := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = WorldBoundaryShape3D.new()
	floor_.add_child(c)
	floor_.set_meta(&"surface", "gravel")
	world.add_child(floor_)
	var cam := Camera3D.new()
	world.add_child(cam)
	var p := Person.new()
	world.add_child(p)
	p.dress(Person.outfit(3))
	var steps := Steps.new()
	steps.world = world
	steps.crowd = {7: p}
	steps.me = 7
	world.add_child(steps)
	for i in 400:
		steps.update(Vector3.ZERO)
		if steps.ready_():
			break
		await get_tree().process_frame
	check(steps.ready_(), "the footsteps got made")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var at := Vector3.ZERO
	for i in 30:
		p.pose(1.0 / 60.0, _look(at, 0.0, Vector3.ZERO))
		steps.update(at)
	check(steps.heard == 0, "whoever stands makes no steps")
	var vel := Vector3(0, 0, -1.7)
	for i in 240:
		at += vel / 60.0
		p.pose(1.0 / 60.0, _look(at, 0.0, vel))
		steps.update(at)
	var want := 4.0 * 1.7 / Person.stride(1.7, 0.0) * 2.0
	note("%d steps in 4 s of walking, %.1f by the length of a stride" % [steps.heard, want])
	check(absf(steps.heard - want) <= 1.5, "one sound for each foot")
	check(steps.last == "grit", "gravel sounds of gravel, not %s" % steps.last)
	for i in 30:
		p.pose(1.0 / 60.0, _look(at, 0.0, Vector3.ZERO))
		steps.update(at)
	var before := steps.heard
	for i in 20:
		p.pose(1.0 / 60.0, _look(at + Vector3.UP, 0.0, Vector3(0, -5, 0), 1))
		steps.update(at)
	p.pose(1.0 / 60.0, _look(at, 0.0, Vector3.ZERO))
	steps.update(at)
	check(steps.heard == before + 1, "a landing is heard once")
	# Turned on the spot, the feet follow with steps of their own.
	before = steps.heard
	for i in 90:
		p.pose(1.0 / 60.0, _look(at, minf(i / 60.0, 1.0) * 1.5, Vector3.ZERO))
		steps.update(at)
	check(steps.heard - before in range(2, 7), "turning round takes a few steps, not %d" % (steps.heard - before))
	before = steps.heard
	for i in 60:
		at += vel / 60.0
		p.pose(1.0 / 60.0, _look(at, 0.0, vel))
		steps.update(at + Vector3(60, 0, 0))
	check(steps.heard == before, "nobody hears a shoe 60 m off")
	world.queue_free()


func _look(at: Vector3, yaw: float, vel: Vector3, mode: int = 0) -> Dictionary:
	return {"at": at, "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": vel, "mode": mode, "stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0}


func _city() -> void:
	check(Ambience.bustle(13.0) > 0.95 and Ambience.bustle(3.0) < 0.3 and Ambience.bustle(1.0) < 0.35, "busy at noon, quiet at night")
	check(Ambience.heard("gull", 12.0, 0.5) and not Ambience.heard("gull", 12.0, 0.0) and not Ambience.heard("gull", 23.0, 0.5), "gulls by day and near the water")
	check(Ambience.heard("dog", 2.0, 0.0) and Ambience.heard("dog", 22.0, 0.0) and not Ambience.heard("dog", 12.0, 0.0), "a dog in the night")
	var world := Origin.new()
	add_child(world)
	Game.state = WorldState.new("sound test", 7)
	var w := Weather.new()
	add_child(w)
	w.hold(13.0)
	var a := Ambience.new()
	a.world = world
	add_child(a)
	var t0 := Time.get_ticks_msec()
	while a._made.is_empty() and Time.get_ticks_msec() - t0 < 60_000:
		a.update(0.016, w, Vector3.ZERO, 0.5, false, true)
		await get_tree().process_frame
	check(not a._made.is_empty(), "the city got made")
	note("made in %d ms" % (Time.get_ticks_msec() - t0))
	for i in 100:
		a.update(0.05, w, Vector3.ZERO, 0.5, false, true)
	var open: float = a.levels.hum
	check(open > 0.6, "the street hums at noon")
	for i in 100:
		a.update(0.05, w, Vector3.ZERO, 0.5, true, true)
	check(a.levels.hum < open * 0.4, "less of it in a car")
	for n: String in Ambience.FAR:
		check(a._made.has(n), "there is a sound for %s" % n)
	a.queue_free()
	w.queue_free()
	world.queue_free()
	await get_tree().process_frame
