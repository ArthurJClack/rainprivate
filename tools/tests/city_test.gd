extends "res://tools/tests/test_base.gd"
## The residents in the real game (src/pop/residents.gd), with traffic and guns: someone shot at runs or stays down, someone
## run over gets up again and goes on with their day, cars let them cross, a taken bench is taken. Then a second game,
## 150 ms and 2% loss: it sees the same people in the same places and the same shops open.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Strays := preload("res://src/pop/strays.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/city.json"
const AT := Vector3(-59.0, 5.3, 60.0)
const M := Residents.M

var play: Node
var folk: Residents
var cmd := Cmd.new()


func _ready() -> void:
	(_go if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


func _start() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")


func _go() -> void:
	_start()
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.4 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	check(folk != null and folk.folk.locals == 300, "300 people live here")
	var me: Body = play.players.mine()
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await get_tree().create_timer(3.0).timeout
	check(folk.out.size() > 60, "%d of them are out at noon" % folk.out.size())
	await _signs(me)
	_bench()
	await _shot(me)
	await _run_over(me)
	await _guest_sees(me)
	Game.to_menu()
	await get_tree().process_frame
	done("CITY")


func _signs(me: Body) -> void:
	var seen := 0
	var right := 0
	for want: bool in [true, false]:
		for i in folk.walks.doors.size():
			if String(folk.walks.doors[i].use) in play.ShopSigns.USES and folk.open.has(i) == want:
				play.shop_signs._wait = 0.0
				play.shop_signs.update(0.1, folk.walks.door(i))
				seen += 1
				right += int(play.shop_signs.says(i) == ("OPEN" if want else "CLOSED"))
	check(seen > 10 and right == seen, "the signs say who is open (%d of %d, %d open)" % [right, seen, folk.open.size()])
	me.put(AT)
	await get_tree().process_frame


func _bench() -> void:
	var sat := 0
	var kept := 0
	for l: Residents.Life in folk.out.values():
		if l.mode == M.OUT and l.seat >= 0 and Game.people.has(l.one.id):
			sat += 1
			kept += int(play.players.spots.seat(folk.walks.seat(l.seat), 0.1) != l.seat)
	check(sat > 0 and kept == sat, "nobody can sit on their laps (%d of %d)" % [kept, sat])


## The nearest one going somewhere.
func _someone(me: Body) -> Residents.Life:
	var best: Residents.Life = null
	for l: Residents.Life in folk.out.values():
		if l.mode == M.WALK and l.tier == 0 and l.scared <= 0.0 and (best == null or l.at.distance_to(me.at()) < best.at.distance_to(me.at())):
			best = l
	return best


func _shot(me: Body) -> void:
	# Somebody close: whoever is far from every player loses their body again.
	await _until(func() -> bool: return _someone(me) != null, 20.0)
	var l := _someone(me)
	if l != null and l.at.distance_to(me.at()) > 30.0:
		me.put(l.at + Vector3(12, 0.2, 0))
	check(l != null, "someone walks by")
	if l == null:
		return
	var id := l.one.id
	play.combat._land(Players.id_of(1), id, 0, l.at + Vector3.UP * 1.1, 30.0, true, false)
	check(l.mode == M.BODY and play.players.strays.has(id), "who is hit gets a body")
	await get_tree().create_timer(1.5).timeout
	check(play.combat.wounds.has(id), "and wounds")
	play.combat._land(Players.id_of(1), id, 1, l.at + Vector3.UP * 1.6, 900.0, true, false)
	await get_tree().create_timer(2.0).timeout
	var b: Body = play.players.strays.get(id)
	check(b != null and b.mode == Body.Mode.DOWN, "and stays down (%s)" % ["gone" if b == null else "%s, %.0f left" % [Body.Mode.keys()[b.mode], b.health]])
	# Everyone gone, the body is cleared, and the flat gets someone new.
	for i in range(play.strays.list.size() - 1, -1, -1):
		play.strays._drop(i)
	check(l.mode == M.GONE and not Game.people.has(id) and (Game.state.people.gone as Dictionary).has(l.one.slot), "they are gone for good")
	var now := Clock.game_s
	Clock.game_s = l.back + 10.0
	folk._check(l)
	check(l.mode != M.GONE and l.one.id != id and l.one.slot == Residents.Folk.slot_of(id), "someone else moves in two days later")
	Clock.game_s = now
	folk._vanish(l)
	folk._settle(l)


func _run_over(me: Body) -> void:
	await get_tree().create_timer(6.0).timeout
	await _until(func() -> bool: return _someone(me) != null, 20.0)
	var l := _someone(me)
	if l == null:
		check(false, "someone else walks by")
		return
	var id := l.one.id
	play.combat.run_over(id, Vector3(0, 0, 5.0), 0)
	var b: Body = play.players.strays.get(id)
	check(b != null and b.mode == Body.Mode.DOWN, "a car knocks someone over")
	await _until(func() -> bool: return l.mode != M.BODY, 40.0)
	if l.mode == M.BODY:
		note("still a body: %s, stun %.1f, at %s, %.0f m from us, v %s, floor %s, ground there %s" % [Body.Mode.keys()[b.mode], b.stun, b.at(), b.at().distance_to(me.at()), b.velocity, b.is_on_floor(), play.players.solids.want(b.at().x, b.at().z)])
	check(l.mode == M.WALK and not play.players.strays.has(id), "they get up, run, and go on with their day (%s)" % M.keys()[l.mode])
	await get_tree().create_timer(1.0).timeout
	check(l.mode != M.BODY and play.combat.wounds.has(id), "hurt, but on their own feet")


func _guest_sees(me: Body) -> void:
	me.put(AT)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/city_test.tscn", "--", "guest"])
	var past: Dictionary = {}          # tick -> {id: where}
	var ms := PackedFloat32Array()
	var note_down := func(_dt: float) -> void:
		var all := {}
		for l: Residents.Life in folk.out.values():
			if l.mode != M.BODY and l.tier != Residents.Tier.ABSTRACT:
				all[l.one.id] = l.at
		past[Clock.tick_count] = all
		ms.append(Cost.avg(&"residents"))
	Clock.tick.connect(note_down)
	var t0 := Time.get_ticks_msec()
	var guest := AT                    # where they stand: people further from them than the net's reach are not theirs to see
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 70_000:
		await get_tree().physics_frame
		if play.players.bodies.has(2):
			guest = (play.players.bodies[2] as Body).at()
	Clock.tick.disconnect(note_down)
	await get_tree().create_timer(0.3).timeout
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	var off := PackedFloat32Array()
	var lost := 0
	var ghosts := 0
	for look: Array in x.looks:
		var all: Dictionary = past.get(int(look[0]), {})
		if all.is_empty():
			continue
		var them: Dictionary = {}
		for one: Array in look[1]:
			them[int(String(one[0]))] = Vector3(one[1], one[2], one[3])
		for id: int in all:
			if (all[id] as Vector3).distance_to(AT) < 250.0 and (all[id] as Vector3).distance_to(guest) < 380.0:
				if them.has(id):
					off.append((all[id] as Vector3).distance_to(them[id]))
				else:
					lost += 1
		for id: int in them:
			ghosts += int(not all.has(id) and not folk.out.has(id) and not play.players.strays.has(id))
	check(off.size() > 200 and p95(off) < 0.5, "both see the same people in the same places (%d looks, 95%% within %.2f m)" % [off.size(), p95(off)])
	note("residents %.3f ms a frame" % p95(ms))
	check(lost < off.size() * 0.02 and ghosts < off.size() * 0.03, "nobody missing (%d), nobody extra (%d)" % [lost, ghosts])
	var same := 0
	for d: Variant in x.open:
		same += int(folk.open.has(int(d)))
	check((x.open as Array).size() > 5 and same >= (x.open as Array).size() - 1 and absi(folk.open.size() - same) <= 1, "and the same shops open (%d, %d here)" % [(x.open as Array).size(), folk.open.size()])
	var dressed := 0
	for id: String in x.outfits:
		dressed += int(Clothes.says(int(id)) != {} and str(Clothes.says(int(id))) == String(x.outfits[id]))
	check(dressed > 10 and dressed >= (x.outfits as Dictionary).size() - 2, "dressed the same (%d of %d)" % [dressed, (x.outfits as Dictionary).size()])


func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	var me: Body = play.players.mine()
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me) and Net.clock.synced, 25.0)
	await get_tree().create_timer(3.0).timeout
	var looks: Array = []
	for n in 24:
		await get_tree().create_timer(0.4).timeout
		var tick := floori(play.players.view_tick())
		var all: Array = []
		for id: int in Game.people.ids():
			if Players.is_city(id):
				var p := Game.people.position(id, tick)
				all.append([str(id), p[0], p[1], p[2]])
		looks.append([tick, all])
	var dressed := {}
	for id: int in Game.people.ids():
		if Players.is_city(id):
			dressed[str(id)] = str(Clothes.says(id))
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"looks": looks, "open": play.residents.open.keys(), "outfits": dressed}))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(30.0).timeout
	get_tree().quit()


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
