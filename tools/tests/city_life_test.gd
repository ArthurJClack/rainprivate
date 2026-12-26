extends "res://tools/tests/test_base.gd"
## The whole city in play. Somebody saved in the small town: their car, what is in it, a case on the pier and their money
## come along. Then all over the city: there is traffic round the player and none far off, there are people, patrols have
## their own beats, and none of it costs more than it may.

const Baker := preload("res://src/bake/baker.gd")
const Save := preload("res://src/core/save.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const PLACES := {"Old Mill": Vector3(-60, 5.2, -1000), "Northgate": Vector3(180, 11.2, -2700), "Hollow Hill": Vector3(902, 34.1, 60),
	"Greenvale": Vector3(3782, 7.6, 330), "the port": Vector3(60, 3.8, 1700)}

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	for map: String in ["waterfront", "halloway"]:
		if not Baker.up_to_date(map):
			check(Baker.new().run(map) == OK, "%s bakes" % map)
		_clear(map)
	await _open("waterfront")
	var town: int = play.cars.rows.size()
	var mine: Cars.Row = play.cars.add("marquess", 3, Vector3(-67.0, 5.05, 96.0), 0.0)
	mine.used = Clock.game_s
	var l: Loads.Load = play.loads.make("smokes", Vector3(-67.0, 6.0, 90.0), 0.0)
	play.loads.put_in(l, mine.id)
	var on_pier: Loads.Load = play.loads.make("smokes", Vector3(-226.0, 4.4, 122.0), 0.0)
	Wallet.change(1, 321, &"found")
	var cash: Dictionary = Game.state.cash.duplicate(true)
	await _wait(1.0)
	await _open("halloway")
	var moved: Cars.Row = play.cars.rows.get(mine.id)
	check(moved != null and moved.model == "marquess" and moved.at.distance_to(mine.at) < 1.0, "the car they drove stands where it stood")
	check(play.loads.all.has(l.id) and int(play.loads.all[l.id].rec.car) == mine.id, "with the case in its trunk")
	check(play.loads.all.has(on_pier.id) and play.props.place(play.loads.all[on_pier.id].n).origin.distance_to(Vector3(-226, 4, 122)) < 3.0, "the other one is on the pier")
	check(Game.state.cash == cash, "and nobody lost a dollar")
	check(play.cars.rows.size() > town * 3, "%d cars in town, %d before" % [play.cars.rows.size(), town])
	check(play.residents.lives.size() > 900, "%d people live here" % play.residents.lives.size())
	var none := 0
	var patrols: Array = play.police.units.filter(func(u: RefCounted) -> bool: return u.post.is_empty() and u.force.n == 0)
	for u: RefCounted in patrols:
		none += int(play.police._on_beat(u) == null)
	check(patrols.size() == 12 and none == 0, "12 patrols, each with a beat (%d without a road)" % none)
	var me: Body = play.players.mine()
	for name: String in PLACES:
		me.put(PLACES[name])
		await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
		await _wait(4.0)
		var t: Traffic = play.town.traffic
		var near := 0
		var far := 0
		for x: Traffic.Trip in t.trips:
			var d: float = Vector2(x.at.x - me.at().x, x.at.z - me.at().z).length()
			near += int(d < Traffic.ROUND_US)
			far += int(d > Traffic.ROUND_US + 400.0 and x.duty == 0)
		_lying(name, me)
		_drawn(name)
		var astray := 0                # drawn in the shifted space, so whatever holds them has to stay in the middle of it
		for n: Node3D in [play.fleet, play.people, play.things, play.rain, play.beacons]:
			astray += int(n.position != Vector3.ZERO)
		check(astray == 0, "what is drawn there is drawn there (%d not)" % astray)
		var sum := 0.0
		for s: StringName in Cost.systems():
			sum += Cost.avg(s)
		note("%s: %d on the road, %.1f ms" % [name, near, sum])
		check(near > 20 and near >= t._due() / 2 and far == 0, "%s has traffic (%d of %d, %d left behind)" % [name, near, t._due(), far])
	await _pole(me)
	check(play.residents.out.size() > 150, "%d people are out at noon" % play.residents.out.size())
	Game.to_menu()
	await get_tree().process_frame
	for map: String in ["waterfront", "halloway"]:
		_clear(map)
	done("CITY LIFE")


## A wooden power pole: none fell by itself, one that breaks takes the light with it, and a crew puts it up again.
func _pole(me: Body) -> void:
	var control: RefCounted = play.town.control
	var fell: Array = control.wooden.keys().filter(func(i: int) -> bool: return play.props.flags(i) != 0 or play.props.lean(i) > 0.0)
	check(control.wooden.size() > 500 and fell.is_empty(), "%d power poles, all of them up (%s)" % [control.wooden.size(), fell])
	var i := -1
	for k: int in play.power._by:
		if (play.power._by[k] as Array).size() == 2 and play.props.about(play.props.home[k].origin, 30.0).any(func(n: int) -> bool: return play.props.list[n][0] == "lamp"):
			i = k
			break
	me.put(play.props.home[i].origin + Vector3(0, 0.3, 6))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me) and play.props.live.has(i), 25.0)
	check(play.power._near.size() > 2, "%d spans of wire about" % play.power._near.size())
	play.props.loosen(i, Vector3(12, 0, 0))
	await _until(func() -> bool: return play.props.place(i).basis.y.y < 0.5 and not play.things.dark.is_empty(), 12.0)
	check(play.props.place(i).basis.y.y < 0.5 and not play.things.dark.is_empty(), "one falls (%.2f), %d lamps are out" % [play.props.place(i).basis.y.y, play.things.dark.size()])
	control.look()
	await _until(func() -> bool: return play.town.works.jobs.any(func(j: RefCounted) -> bool: return j.prop == i), 10.0)
	var job: Array = play.town.works.jobs.filter(func(j: RefCounted) -> bool: return j.prop == i)
	check(job.size() == 1, "somebody at the city has heard")
	me.put(play.props.home[i].origin + Vector3(0, 0.3, 700))
	for j: RefCounted in job:
		j.wait = 0.0
	await _until(func() -> bool: return play.props.flags(i) == 0 and play.things.dark.is_empty(), 25.0)
	check(play.props.flags(i) == 0 and play.things.dark.is_empty(), "it is up again and the lamps are on")


## Whoever is parked about here has all four wheels on the ground, also where it slopes.
func _lying(name: String, me: Body) -> void:
	var n := 0
	var off := 0
	var worst := 0.0
	var space: PhysicsDirectSpaceState3D = play.world.get_world_3d().direct_space_state
	for r: Cars.Row in play.cars.near_:
		if r.npc or r.pilot != null or r.trip != null or Cars.Models.bare(r.model) or r.car == null or r.at.distance_to(me.at()) > 90.0:
			continue
		var s: Dictionary = Cars.Models.row(r.model).shape
		var gap := 0.0
		for z: float in [-1.3, 1.3]:
			var p: Vector3 = play.world.from_world(r.at.x, r.at.y, r.at.z) + Basis(r.q) * Vector3(0, -float(s.ride), z)
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 0.9, 1))
			if not h.is_empty() and h.collider is StaticBody3D:
				gap = maxf(gap, absf(h.position.y - p.y))
		n += 1
		off += int(gap > 0.10)
		worst = maxf(worst, gap)
	check(off <= n / 20, "%s: %d parked cars stand on the ground (%d not, worst %.2f m)" % [name, n, off, worst])


## A MultiMesh pays for every instance it may draw, there or not: as many as there are, and everyone at their own place.
func _drawn(name: String) -> void:
	var lost := 0
	var spare := 0
	var n := 0
	for m: Dictionary in play.fleet._many.values():
		spare += (m.mesh as MultiMesh).visible_instance_count - (m.who as Array).size()
		for i in (m.who as Array).size():
			n += 1
			lost += int(int(play.fleet._slots[m.who[i]][1]) != i)
	var crowd: Node3D = play.people.crowd
	spare += (crowd._many as MultiMesh).visible_instance_count - crowd._there.size()
	for i: int in crowd._there.size():
		lost += int(int(crowd._there[i].place) != i or int(crowd._there[i].slot) < 0)
	check(n > 20 and lost == 0 and spare == 0, "%s: %d cars and %d people drawn far off (%d misplaced, %d for nothing)" % [name, n, crowd._there.size(), lost, spare])


func _clear(map: String) -> void:
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path(map), i))


func _open(map: String) -> void:
	Game.to_play(map)
	Clock.game_s = 8.0 * Days.DAY + 12.4 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	await _wait(1.0)
	play = get_tree().current_scene


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, most: float) -> void:
	var t := 0.0
	while not what.call() and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()
