extends "res://tools/tests/test_base.gd"
## Speed humps (src/roads/humps.gd): in the ground where the table says, the traffic slows down for them and is drawn
## going over, and a car of ours takes one without breaking anything.

const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Days := preload("res://src/pop/days.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Humps := preload("res://src/roads/humps.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Baker := preload("res://src/bake/baker.gd")

var play: Node
var humps: Humps


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	humps = play.fleet._humps
	var g: RefCounted = play.town.graph
	var with := range(g.edges.size()).filter(func(i: int) -> bool: return not (g.edges[i].get("humps", []) as Array).is_empty())
	var close := 0
	for i: int in with:
		for s: float in g.edges[i].humps:
			close += int(minf(s, float(g.edges[i].length) - s) < 13.9)
	check(with.size() > 15, "%d roads have humps" % with.size())
	check(close == 0, "none of them close to a crossing")
	var street: int = with.filter(func(i: int) -> bool: return g.edges[i].cls == "street")[0]
	await _shape(g.edges[street])
	await _ours(g.edges[street])
	await _theirs(g)
	Game.to_menu()
	await get_tree().process_frame
	done("HUMPS")


func _shape(e: Dictionary) -> void:
	var at := Humps.spot(e, e.humps[0])
	var m: Vector3 = at[0]
	var dir: Vector3 = at[1]
	play.players.mine().put(m + Vector3(-dir.z, 0, dir.x) * 7.0 + Vector3.UP * 0.3)
	await _wait(1.0)
	await _until(func() -> bool: return Streamer.running() and Streamer.idle() and play.players._stands(play.players.mine()), 40.0)
	await _wait(0.5)
	var worst := 0.0
	var top := 0.0
	var space: PhysicsDirectSpaceState3D = play.world.get_world_3d().direct_space_state
	for k in 41:
		var p := m + dir * (k - 20) * 0.15 + Vector3(-dir.z, 0, dir.x) * 1.0
		var from: Vector3 = play.world.from_world(p.x, p.y, p.z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.4, from + Vector3.DOWN * 0.3, 1))
		var up := (hit.position as Vector3).y - from.y if not hit.is_empty() else -9.0
		var want := humps.lift(p.x, p.z)
		top = maxf(top, want)
		worst = maxf(worst, absf(up - want))
	check(top > 0.07 and worst < 0.02, "%.0f mm high, and the ground is where it says (%.0f mm off)" % [top * 1000.0, worst * 1000.0])


## Over it slowly and much too fast.
func _ours(e: Dictionary) -> void:
	play.town.set_busy(0.0)
	var at := Humps.spot(e, e.humps[0])
	var dir: Vector3 = at[1]
	var side := Vector3(-dir.z, 0, dir.x) * 2.0
	for v: float in [5.0, 15.0]:
		for r: Cars.Row in play.cars.rows.values():
			if r.at.distance_to(at[0]) < 45.0:
				play.cars.remove(r.id)
		var r: Cars.Row = play.cars.add("marquess", 0, at[0] - dir * 24.0 + side + Vector3.UP * 0.5, atan2(-dir.x, -dir.z))
		var p := Pilot.new()
		for k in 9:
			p.points.append((at[0] as Vector3) + side + dir * (k * 6.0 - 24.0))
		p.top = v
		r.keep = true
		r.pilot = p
		await _wait(0.6)
		if r.car != null and v > 10.0:
			r.car.linear_velocity = dir * v
			r.car.forget_wheel_momentum()
		var hard := 0.0
		var t0 := Clock.tick_count
		while r.car != null and (r.at - (at[0] as Vector3)).dot(dir) < 8.0 and Clock.tick_count - t0 < 400:
			hard = maxf(hard, absf(r.car.linear_velocity.y))
			await get_tree().physics_frame
		var over := (r.at - (at[0] as Vector3)).dot(dir) >= 8.0
		var hurt := 0
		for w: Object in (r.car.wheels if r.car != null else []):
			hurt += int(w.leak > 0.0) + int(w.rim_bend > 0.02)
		check(over and hurt == 0 and hard > 0.05, "over it at %.0f m/s: %.2f m/s up and down, %d wheels hurt" % [v, hard, hurt])
		play.cars.remove(r.id)


func _theirs(g: RefCounted) -> void:
	play.town.set_busy(1.0)
	var slow: Array[float] = []
	var free: Array[float] = []
	var over := {}
	var rocked := 0.0
	var bumpy: Array = play.town.ways().lanes.filter(func(p: Object) -> bool: return not p.humps.is_empty())
	bumpy.sort_custom(func(a: Object, b: Object) -> bool: return a.at(a.humps[0])[0].distance_to(play.players.mine().at()) < b.at(b.humps[0])[0].distance_to(play.players.mine().at()))
	for p: Object in bumpy.slice(0, 14):
		play.town.traffic._start(p, 2.0, 0.0, "plover")
	var end := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < end and slow.size() < 12:
		await get_tree().physics_frame
		for t: Traffic.Trip in play.town.traffic.trips:
			if t.piece.turn or t.piece.humps.is_empty() or t.duty != 0 or t.legs > 0.0:
				continue
			for u: float in t.piece.humps:
				if absf(t.s - u) < 0.7 and not over.has([t.id, u]):
					over[[t.id, u]] = true
					slow.append(t.v)
				elif absf(t.s - u) > 25.0 and Engine.get_physics_frames() % 60 == 0:
					free.append(t.v)
		for k: Array in play.fleet._rock.values():
			rocked = maxf(rocked, absf(float(k[0])))
	slow.sort()
	check(slow.size() > 4 and slow[slow.size() - 1] < 8.5, "%d cars went over one, at most at %.1f m/s" % [slow.size(), slow[-1] if not slow.is_empty() else -1.0])
	note("elsewhere on those roads: %.1f m/s" % [free.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxf(free.size(), 1.0)])
	check(rocked > 0.01, "and the traffic goes up and down with the road (%.0f mm)" % (rocked * 1000.0))
	check(not is_nan(rocked) and rocked < 0.2, "but not off it")


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
