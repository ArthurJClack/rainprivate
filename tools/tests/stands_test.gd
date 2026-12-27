extends "res://tools/tests/test_base.gd"
## Food carts and street musicians (src/world/stands.gd): where they stand, who comes to run them, buying, tipping, taking the
## tips, what a car does to a cart, rain, closing time, and what a guest sees. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Graph := preload("res://src/roads/graph.gd")
const Walks := preload("res://src/pop/walks.gd")
const Stands := preload("res://src/world/stands.gd")
const Residents := preload("res://src/pop/residents.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Players := preload("res://src/actors/players.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/stands.json"

var play: Node
var stands: Stands
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	stands = play.stands
	me = play.players.mine()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var parts := OS.get_cmdline_user_args().slice(1)
	if parts.is_empty() or parts.has("places"):
		_places("waterfront")
		if Baker.up_to_date("halloway"):
			_places("halloway")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.left]:
		d.clear()
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 14.0)
	for p: Array in [["comes", _comes], ["buys", _buys], ["tips", _tips], ["wreck", _wreck], ["guest", _guest_sees], ["closes", _closes]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	note("stands %.3f ms a frame, %.3f at most, the view %.3f" % [Cost.avg(&"stands"), Cost.peak(&"stands"), Cost.avg(&"stands_view")])
	check(Cost.avg(&"stands") < 0.12, "cheap enough")
	Game.to_menu()
	await get_tree().process_frame
	done("STANDS")


# ------------------------------------------------------------------------------------------------------------------- help
func _some(kind: String) -> Stands.Stand:
	for s in stands.all:
		if s.kind == kind:
			return s
	return null


## In front of it, looking at it, once somebody is there.
func _at(s: Stands.Stand) -> bool:
	me.put(s.front() + s.out() * 0.5 + Vector3.UP * 0.1)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 14.0)
	cmd.yaw = s.yaw
	play.controls.yaw = s.yaw
	await _until(func() -> bool: return s.life != null, 12.0)
	await _until(func() -> bool: return s.life == null or s.life.mode in [Residents.M.WALK, Residents.M.OUT], 5.0)
	if s.life != null and s.life.mode == Residents.M.WALK:      # no need to watch them walk over
		await _until(func() -> bool: return s.life == null or s.life.due == 0, 5.0)
		if s.life != null and s.life.mode == Residents.M.WALK:
			play.residents._advance(s.life, 9999.0)
	await _until(func() -> bool: return s.who != 0, 5.0)
	await _wait(0.4)
	note("  %s: life %s, tries %d, rest %.0f, mode %s" % [s.kind, s.life != null, s.tries, s.rest - Clock.game_s, Residents.M.keys()[s.life.mode] if s.life != null else ""])
	return s.who != 0


func _cash() -> int:
	return Wallet.has(1)


# ------------------------------------------------------------------------------------------------------------------ parts
func _places(map: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of(map) + "/places.json"))
	var before := (d.props as Array).size()
	var dead := (d.props as Array).filter(func(p: Array) -> bool: return p[0] == "foodcart").size()
	var t0 := Time.get_ticks_msec()
	var all := Stands.plan(d)
	var took := Time.get_ticks_msec() - t0
	var kinds: Dictionary = {}
	for s in all:
		kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
	note("%s: %s in %d ms" % [map, kinds, took])
	check(kinds.size() == (Stands.table().kinds as Dictionary).size() and took < 400, "some of each on %s" % map)
	check((d.props as Array).size() - before + dead == all.filter(func(s: Stands.Stand) -> bool: return s.row.has("prop")).size(), "the carts are among the things in the street, no empty one is left (%d)" % dead)
	check(not (d.props as Array).any(func(p: Array) -> bool: return p[0] == "foodcart"), "none")
	check(Stands.plan(d) == all, "twice is once")
	var walks := Walks.new(Graph.from_data(d.roads), d.doors, d.seats, Walks.blocks_of(d))
	var tight := 0
	for s in all:
		if s.row.has("below"):
			continue
		note("  %s at %s, yaw %.2f, %.2f m from where people walk" % [s.kind, s.at, s.yaw, walks.off(s.at)])
		if walks.off(s.at) > 30.0:         # by a ferry landing: whoever waits for the boat
			continue
		tight += int(walks.off(s.at) < 0.75 or walks.off(s.at) > 3.0)
	check(tight == 0, "beside the way people take, not on it (%d)" % tight)


func _comes() -> void:
	var here := stands.all.filter(func(s: Stands.Stand) -> bool: return Stands.due(s, Clock.game_s) > 3600.0)
	await _until(func() -> bool: return here.all(func(s: Stands.Stand) -> bool: return s.life != null), 25.0)
	check(here.size() >= 3 and here.all(func(s: Stands.Stand) -> bool: return s.life != null), "at noon somebody comes to each that is due (%d)" % here.size())
	check(_some("taco").life == null, "not for tacos, those are for the evening")
	for s: Stands.Stand in here:
		if s.who != 0:
			var l: Residents.Life = s.life
			check(l.at.distance_to(s.post()) < 0.6 and l.one.work < 0, "%s: %s, who has no other job" % [s.kind, l.one.name])


func _buys() -> void:
	var s := _some("dog")
	check(await _at(s), "somebody sells hot dogs")
	check(stands.by(me.at()) == s and stands.stands(s), "right in front of it")
	var w: RefCounted = play.combat.wounds[Players.id_of(1)]
	w.health = 40.0
	w.worst = 50.0
	var had := _cash()
	play._converse(me)
	check(play._stand == s, "the button is for the cart, not for a chat")
	stands.buy(s)
	await _wait(0.4)
	check(_cash() == had - 4 and w.worst >= 80.0 and w.health > 50.0, "$4, and it does one good (%d, %.0f)" % [had - _cash(), w.health])
	check(Players.snacks(me) and Players.which(me) == 11 and Players.doing(me) == 15, "eating it")
	stands.buy(s)
	await _wait(0.3)
	check(_cash() == had - 4, "one after the other")
	await _wait(3.8)
	check(not Players.snacks(me), "gone")
	Game.state.cash[Wallet.key_of(1)] = 1
	stands.buy(s)
	await _wait(0.3)
	check(_cash() == 1, "nothing for a dollar")
	Game.state.cash[Wallet.key_of(1)] = 200
	s = _some("coffee")
	check(await _at(s), "and coffee")
	stands.buy(s)
	await _wait(0.4)
	check(me.awake > Clock.tick_count + 80 * Clock.TICK_HZ and Players.which(me) == 12, "awake for a minute and a half")


func _tips() -> void:
	var s := _some("guitar")
	check(await _at(s), "somebody plays the guitar")
	check(s.life.gesture == 15 | 9 << 4, "with a guitar in hand")
	var tips := s.tips
	var had := _cash()
	var got: Array = []
	var hear := func(n: int, by: int) -> void: got.append([n, by])
	stands.tipped.connect(hear)
	stands.buy(s)
	await _wait(0.4)
	check(s.tips == tips + 2 and _cash() == had - 2 and got.has([s.n, 2]), "two dollars in the case (%d)" % s.tips)
	# Somebody comes by.
	var walker: Residents.Life = null
	for l: Residents.Life in play.residents.lives:
		if l != s.life and l.mode == Residents.M.IN and l.plan[l.k].act != Days.Act.WORK and not stands.all.any(func(o: Stands.Stand) -> bool: return o.life == l):
			walker = l
			break
	var stopped := int(stands.count.stopped)
	play.residents._follow(walker, PackedVector3Array([s.front() + s.along() * 3.0 + s.out() * 0.5]), PackedInt64Array(), PackedVector3Array([s.front() - s.along() * 30.0 + s.out() * 0.5]))
	for k in 60:
		s.next = 0.0
		walker.gaze_t = 0.0
		stands._at_it(s, 0.0)
		if walker.held > 0.0 or walker.at.distance_to(s.front()) > 4.0:
			break
		await _wait(0.1)
	check(int(stands.count.stopped) > stopped and walker.held > 0.0, "%s stops to listen" % walker.one.name)
	had = _cash()
	tips = s.tips
	stands.take(s)
	await _wait(0.4)
	check(_cash() >= had + tips and tips > 0 and s.tips <= 3, "all of it gone (%d)" % tips)
	stands.tipped.disconnect(hear)
	s = _some("drums")
	check(await _at(s) and s.life.gesture == Residents.DRUM and s.life.pose == 1, "and buckets, sitting down")


func _wreck() -> void:
	var s := _some("dog")
	check(await _at(s), "the cart again")
	check(play.props.live.has(s.prop), "it is a real thing")
	play.props.loosen(s.prop)
	play.props.shove(s.prop, s.along() * -900.0 + Vector3.UP * 300.0)
	await _until(func() -> bool: return not stands.stands(s), 4.0)
	check(not stands.stands(s), "over it goes")
	await _until(func() -> bool: return s.who == 0, 5.0)
	check(s.who == 0 and s.rest > Clock.game_s, "nothing to buy there now")
	check(stands.by(me.at()) == null, "nor a button for it")


func _closes() -> void:
	var s := _some("coffee")
	check(await _at(s), "coffee is open")
	s.step.until = Clock.game_s
	await _until(func() -> bool: return s.who == 0, 8.0)
	check(s.who == 0, "closed when the time is up")
	Clock.game_s = floorf(Clock.game_s / Days.DAY) * Days.DAY + 17.0 * Days.H
	check(Stands.due(s, Clock.game_s) == 0.0 and Stands.due(_some("taco"), Clock.game_s) > 3600.0, "tacos in the evening, no coffee")


func _guest_sees() -> void:
	var s := _some("guitar")
	check(await _at(s), "the guitar, for two")
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/stands_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 40.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	(play.players.bodies[2] as Body).put(s.front() + s.out() * 0.3 + Vector3.UP * 0.1)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.n) == s.n and int(x.many) == stands.all.size() and String(x.who) == str(s.life.one.id), "the same places, the same guitarist")
	check(int(x.after) == int(x.before) + 2, "a guest's two dollars are in the case")
	check(int(x.props) == play.props.list.size(), "as many things in the street on both sides")


## The second game.
func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	await _until(func() -> bool: return stands.by(me.at()) != null, 30.0)
	var s := stands.by(me.at())
	var x := {"n": -1, "many": stands.all.size(), "props": play.props.list.size()}
	if s != null:
		x.merge({"n": s.n, "who": str(s.who), "before": s.tips}, true)
		stands.buy(s)
		await _until(func() -> bool: return s.tips != int(x.before), 5.0)
		x.after = s.tips
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
