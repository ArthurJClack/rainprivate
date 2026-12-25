extends "res://tools/tests/pop_test.gd"
## The whole city's 3,000: who they are, a week of their lives as fast as it goes with nobody stuck in it, and eight players
## all over town: what it costs the host, and what it sends each of them.

const PLACES := [Vector3(-60, 5, 60), Vector3(180, 11, -600), Vector3(-60, 5, -1000), Vector3(902, 34, 60), Vector3(400, 5, 200), Vector3(180, 11, -2700), Vector3(60, 4, 1700), Vector3(250, 5, -200)]
const SLACK := 2.5                 # what this machine may take longer than the one it is meant for


func _ready() -> void:
	if not Baker.up_to_date("halloway"):
		check(Baker.new().run("halloway") == OK, "the city bakes")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("halloway") + "/places.json"))
	walks = Walks.new(Graph.from_data(d.roads), d.doors, d.seats, Walks.blocks_of(d))
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["who", _many], ["eight", _eight], ["week", _long_week]]:
		if parts.is_empty() or parts.has(p[0]):
			(p[1] as Callable).call()
	done("POP2K")


func _many() -> void:
	var f := Folk.new(walks, 7)
	check(f.locals == 3000, "%d people, and room for %d visitors" % [f.locals, f.all.size() - f.locals])
	var ids: Dictionary = {}
	var over := 0
	for o in f.all:
		ids[o.id] = true
		over += int(o.home == o.work)
	check(ids.size() == f.all.size() and f.all.all(func(o: Folk.One) -> bool: return Folk.slot_of(o.id) == o.slot and o.home >= 0 and not o.traits.is_empty()), "each with a number and a home of their own")
	check(over < 160, "few have to live over the shop (%d)" % over)
	var o := f.replace(1999)
	check(Folk.slot_of(o.id) == 1999 and Folk.turn_of(o.id) == 1 and not ids.has(o.id), "the last one can be replaced too")
	var guns := f.all.filter(func(x: Folk.One) -> bool: return x.gun != "").size()
	check(guns > 120 and guns < 330, "%d of them carry" % guns)


func _eight() -> void:
	Clock.reset()
	Clock.set_day_minutes(48.0)
	Clock.game_s = 12.0 * 3600.0
	var t0 := Time.get_ticks_msec()
	var r := _people("pop2k")
	note("everybody is where they should be after %d ms" % (Time.get_ticks_msec() - t0))
	check(Time.get_ticks_msec() - t0 < 6000, "and it doesn't take forever")
	var world: Node3D = Residents.Players.Origin.new()
	add_child(world)
	for i in PLACES.size():
		var b := Body.new()
		b.world = world
		world.add_child(b)
		b.put(PLACES[i])
		r.players.bodies[i + 1] = b
		if i > 0:
			Game.people.add_viewer(i + 1)
			Game.people.look_from(i + 1, PLACES[i].x, PLACES[i].z)
	var cost := PackedFloat32Array()
	var sent := PackedInt64Array()
	sent.resize(PLACES.size() + 1)
	const S := 60
	for n in 30 * (S + 4):
		var t := Time.get_ticks_usec()
		Clock._step()
		if n >= 120:
			cost.append((Time.get_ticks_usec() - t - r._thinker.waiting) / 1000.0)
		r._thinker.waiting = 0             # that thread has 33 ms in the game, here it has none
		Game.people.update(Clock.tick_count - 1, Clock.tick_count)
		for peer in range(2, PLACES.size() + 1):
			var out: PackedByteArray = Game.people.write(peer, Clock.tick_count, 1100)
			if out.size() >= 4:
				if n >= 120:
					sent[peer] += out.size() + 28
				Game.people.acknowledge(peer, out.decode_u32(0), -1)
	var most := 0.0
	for x in sent:
		most = maxf(most, x / float(S) / 1024.0)
	var sum := 0.0
	for c in cost:
		sum += c
	note("%.2f ms a tick, p95 %.2f; %d in sight, %d close up; at most %.1f KB/s to one" % [sum / cost.size(), p95(cost), r.close.size(), r._real.size(), most])
	check(r.close.size() > 120, "eight players have people round them (%d)" % r.close.size())
	check(p95(cost) < 1.0 * (SLACK if DisplayServer.get_name() == "headless" else 1.0), "3,000 people and eight players in %.2f ms" % p95(cost))
	check(most > 0.3 and most < 12.0, "and %.1f KB/s for the busiest of them" % most)
	for peer in range(2, PLACES.size() + 1):
		Game.people.drop_viewer(peer)
	r.players.bodies.clear()
	world.free()
	_done_with(r)


## At 60 times the speed and more. Everybody has to keep up with their own day.
func _long_week() -> void:
	Clock.reset()
	Clock.set_day_minutes(48.0)
	var r := _people("pop2k")
	var stood: Dictionary = {}         # slot -> [where, since]
	var stuck: Array = []
	var late := 0
	var looks := 0
	var busiest := 0
	var asleep := 0
	var nights := 0
	var steps := 7 * 48 * 60 * Clock.TICK_HZ
	var t0 := Time.get_ticks_usec()
	for n in steps:
		Clock._step()
		if n % 1800 != 0 or n == 0:
			continue
		busiest = maxi(busiest, r.out.size())
		var h := fposmod(Clock.game_s / 3600.0, 24.0)
		for l in r.lives:
			if l.mode == M.GONE:           # room for somebody who isn't in town
				continue
			looks += 1
			late += int(maxf(l.plan[l.k].until, r._leaves(l)) < Clock.game_s - 5400.0 and l.mode != M.WALK)
			if l.mode == M.WALK:
				var was: Array = stood.get(l.one.slot, [Vector3.INF, 0])
				if l.at.distance_to(was[0]) < 1.0:
					if n - int(was[1]) >= 3600 and not stuck.has(l.one.slot):
						stuck.append(l.one.slot)
				else:
					stood[l.one.slot] = [l.at, n]
			else:
				stood.erase(l.one.slot)
		if h > 3.0 and h < 3.6 and n > 40000:
			nights += 1
			asleep += r.lives.filter(func(l: Residents.Life) -> bool: return l.mode == M.IN and l.plan[l.k].act == Days.Act.HOME).size()
	var s := (Time.get_ticks_usec() - t0) / 1e6
	note("a week in %.0f s, %.3f ms a tick, %.0f times the speed; at most %d out at once" % [s, s * 1000.0 / steps, steps / 30.0 / s, busiest])
	check(steps / 30.0 / s > 60.0, "a week goes by at %.0f times the speed" % (steps / 30.0 / s))
	check(stuck.is_empty(), "nobody is stuck on their way (%d: %s)" % [stuck.size(), stuck.slice(0, 5)])
	check(late < looks / 1000, "or in the past (%d of %d looks)" % [late, looks])
	check(busiest > 350 and busiest < 2200, "the streets fill up by day (%d)" % busiest)
	check(nights > 0 and asleep > nights * 3000 * 0.9, "and empty at night (%d of 3000 in bed)" % (asleep / maxi(nights, 1)))
	_done_with(r)
