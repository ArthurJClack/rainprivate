extends "res://tools/tests/test_base.gd"
## A 10 km run at 60 m/s through placeholder cells, in real time: no hitch, the ground is always there, everything
## behind unloads, and doing it again uses no more memory. Then the multiplayer rings.

const Cells := preload("res://src/world/cells.gd")
const Origin := preload("res://src/world/origin.gd")
const Placeholder := preload("res://src/world/placeholder_source.gd")
const Cost := preload("res://src/core/cost.gd")
const LENGTH := 10_000.0
const LOOP := 1500.0
const SPEED := 60.0
const HITCH_MS := 33.0

var world: Origin
var probe: Node3D
var loads: Dictionary = {}         # cell -> times loaded minus times unloaded


func _ready() -> void:
	_grid()
	Engine.max_fps = 60
	world = Origin.new()
	add_child(world)
	probe = Node3D.new()
	world.add_child(probe)
	world.focus = probe
	Events.cell_loaded.connect(func(cell: int, _detail: int) -> void: loads[cell] = 1)
	Events.cell_unloaded.connect(func(cell: int) -> void: loads[cell] = int(loads[cell]) - 1)
	Streamer.unload_after = 3.0
	Streamer.start(world, Placeholder.new(3))

	Streamer.set_viewer(1, 0.0, 0.0)
	var t0 := Time.get_ticks_msec()
	while Streamer.counts().full < 9 and Time.get_ticks_msec() - t0 < 20_000:
		await get_tree().process_frame
	note("first full cells in %d ms" % (Time.get_ticks_msec() - t0))
	await _settle()

	# RS_QUICK=1 runs the first kilometer only, for working on the streamer. The full 10 km is the real test.
	var quick := OS.get_environment("RS_QUICK") == "1"
	if quick:
		note("QUICK RUN, 1 km")
		Streamer.set_viewer(1, LENGTH - 1000.0, 6.0)
		await _settle()
		await _run(LENGTH - 1000.0, LENGTH)
	var mem_a := 0.0 if quick else await _run(0.0, LENGTH)
	# A shorter loop back to the same spot is enough to show a leak: it still turns over some 300 cells.
	if quick:
		await _rings()
		done("STREAMER")
		return
	var mem_b := await _run(LENGTH, LENGTH - LOOP)
	var mem_c := await _run(LENGTH - LOOP, LENGTH)
	note("memory at rest: %.1f, %.1f, %.1f MB" % [mem_a, mem_b, mem_c])
	check(mem_c - mem_a < 2.0, "memory stays flat after a loop (%.1f to %.1f MB)" % [mem_a, mem_c])

	await _rings()
	Streamer.stop()
	check(world.get_child_count() == 1, "stop() leaves nothing behind")
	done("STREAMER")


func _run(from: float, to: float) -> float:
	var x := from
	var dir := signf(to - from)
	var ms := PackedFloat32Array()
	var swap_ms := PackedFloat32Array()
	var holes := 0
	var hitches := 0
	var last := Time.get_ticks_usec()
	while (to - x) * dir > 0.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1e6
		last = now
		x += dir * SPEED * dt
		probe.position = world.from_world(x, 0.0, 6.0)
		Streamer.set_viewer(1, x, 6.0, dir * SPEED, 0.0)
		ms.append(dt * 1000.0)
		swap_ms.append(Cost.last(&"streamer"))
		if dt * 1000.0 > HITCH_MS:
			hitches += 1
		if Streamer.state_of(Cells.at(x, 6.0)) != Streamer.State.FULL:
			holes += 1
	note("%.0f to %.0f m: frame p95 %.1f ms, worst %.1f, hitches %d, streamer p50 %.2f ms, p99 %.2f, worst %.2f" % [
		from, to, p95(ms), _top(ms), hitches, _rank(swap_ms, 0.5), _rank(swap_ms, 0.99), _top(swap_ms)])
	check(hitches == 0, "no frame over 33 ms (%d, worst %.1f)" % [hitches, _top(ms)])
	check(holes == 0, "the cell under the camera is always full (%d frames weren't)" % holes)
	# It stops once its time is up, so a busy frame ends a piece of work past it.
	check(_rank(swap_ms, 0.99) <= Streamer.budget_ms + 0.15, "the streamer stays in its budget (p99 %.2f ms)" % _rank(swap_ms, 0.99))
	await _settle()
	var near := 0
	var far_left := 0
	for cell: int in loads:
		if int(loads[cell]) > 0:
			if Cells.distance(Cells.unpack(cell), Cells.SIZE, x, 6.0) <= Streamer.LOW_R + Streamer.HYSTERESIS:
				near += 1
			else:
				far_left += 1
	check(far_left == 0, "every cell behind unloaded (%d left)" % far_left)
	check(near > 300, "the cells around the camera are loaded (%d)" % near)
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0


## Long enough for the unload delay, then until nothing is pending.
func _settle() -> void:
	await get_tree().create_timer(Streamer.unload_after + 1.0).timeout
	var t0 := Time.get_ticks_msec()
	while not Streamer.idle() and Time.get_ticks_msec() - t0 < 30_000:
		await get_tree().process_frame
	check(Streamer.idle(), "streaming settles")


func _rings() -> void:
	var before := Streamer.counts()
	Streamer.set_viewer(2, -8000.0, 3000.0)
	await get_tree().create_timer(1.0).timeout
	var mine := Streamer.full_cells(1)
	var theirs := Streamer.full_cells(2)
	check(theirs.size() > 9 and Streamer.sim_cells().size() == mine.size() + theirs.size(), "the host simulates the union of both rings")
	check(Streamer.counts().full == before.full, "another player's cells aren't drawn here")
	Streamer.set_viewer(2, LENGTH, 6.0)
	await get_tree().create_timer(1.0).timeout
	check(Streamer.sim_cells().size() < mine.size() + 6, "overlapping rings merge")
	Streamer.drop_viewer(2)
	check(Streamer.full_cells(2).is_empty(), "a player who left has no ring")


func _grid() -> void:
	for c: Vector2i in [Vector2i(0, 0), Vector2i(-94, 70), Vector2i(93, -71), Vector2i(-1, -1)]:
		check(Cells.unpack(Cells.pack(c.x, c.y)) == c, "cell %s packs and unpacks" % c)
	check(Cells.unpack(Cells.at(-0.5, 128.0)) == Vector2i(-1, 1), "negative coordinates floor")
	check(Cells.tile_of(Cells.pack(-1, 4)) == Cells.pack(-1, 1), "cells know their tile")


static func _rank(v: PackedFloat32Array, share: float) -> float:
	var s := v.duplicate()
	s.sort()
	return s[int((s.size() - 1) * share)]


static func _top(v: PackedFloat32Array) -> float:
	var t := 0.0
	for f: float in v:
		t = maxf(t, f)
	return t
