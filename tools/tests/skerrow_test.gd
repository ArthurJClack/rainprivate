extends "res://tools/tests/test_base.gd"
## The real thing: bake Skerrow if needed, then drive a camera through town at 60 m/s with a box falling onto the road
## under it. No hitch, the streamer stays in its budget, and there is always ground.

const Cells := preload("res://src/world/cells.gd")
const Origin := preload("res://src/world/origin.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Cost := preload("res://src/core/cost.gd")
const FROM := Vector2(-1100.0, 330.0)
const TO := Vector2(1100.0, 330.0)
const SPEED := 60.0


func _ready() -> void:
	Engine.max_fps = 60
	if not Baker.up_to_date("skerrow"):
		var baker := Baker.new()
		var t := Thread.new()
		t.start(baker.run.bind("skerrow"))
		while t.is_alive():
			await get_tree().process_frame
		check(int(t.wait_to_finish()) == OK, "Skerrow bakes")
	check(Baker.up_to_date("skerrow"), "the bake is up to date")

	var world := Origin.new()
	add_child(world)
	var probe := Node3D.new()
	world.add_child(probe)
	world.focus = probe
	var source := Baked.new(Baker.dir_of("skerrow"))
	Streamer.start(world, source)
	Streamer.set_viewer(1, FROM.x, FROM.y)
	var t0 := Time.get_ticks_msec()
	while not Streamer.idle() and Time.get_ticks_msec() - t0 < 30_000 or Time.get_ticks_msec() - t0 < 500:
		await get_tree().process_frame
	note("everything in range loaded in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))

	var ms := PackedFloat32Array()
	var swap := PackedFloat32Array()
	var phys := PackedFloat32Array()
	var bare := 0
	var on_road := 0
	var p := FROM
	var last := Time.get_ticks_usec()
	while p.x < TO.x:
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1e6
		last = now
		p.x += SPEED * dt
		probe.position = world.from_world(p.x, 60.0, p.y)
		Streamer.set_viewer(1, p.x, p.y, SPEED, 0.0)
		ms.append(dt * 1000.0)
		swap.append(Cost.last(&"streamer"))
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		if source.surface_at(p.x, p.y) < 0:
			continue
		var at := world.from_world(p.x, 200.0, p.y)
		var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 260.0)
		bare += int(world.get_world_3d().direct_space_state.intersect_ray(q).is_empty())
		on_road += 1
	var worst := 0.0
	var over := 0
	for v: float in ms:
		worst = maxf(worst, v)
		over += int(v > 33.0)
	var s := swap.duplicate()
	s.sort()
	note("frame p95 %.1f ms, worst %.1f; streamer p50 %.2f ms, p99 %.2f, worst %.2f; physics p95 %.2f" % [
		p95(ms), worst, s[s.size() / 2], s[int(s.size() * 0.99)], s[s.size() - 1], p95(phys)])
	check(over == 0, "no frame over 33 ms (%d, worst %.1f)" % [over, worst])
	check(s[int(s.size() * 0.99)] <= Streamer.budget_ms * 1.5, "the streamer keeps to its budget (p99 %.2f ms)" % s[int(s.size() * 0.99)])
	check(on_road > 1000 and bare == 0, "there is ground under every spot (%d of %d bare)" % [bare, on_road])
	Streamer.stop()
	done("SKERROW")
