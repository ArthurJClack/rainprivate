extends "res://tools/tests/test_base.gd"
## Fishing (docs/systems/fishing.md): the stand at the dock, a cast from the edge and from a boat, the bite, the strike, the fight
## and all the ways to lose one, a full cooler, more than the day's limit. `-- only <part ...>` runs just those:
## stand cast early miss fight snap slack walk odds boat bag full limit guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Fishing := preload("res://src/world/fishing.gd")
const Police := preload("res://src/police/police.gd")
const Stops := preload("res://src/police/stops.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Days := preload("res://src/pop/days.gd")
const Sea := preload("res://src/world/sea.gd")
const S := Fishing.S
const OUT := "user://tests/fishing.json"
const HERE := Vector3(-600.0, 0.0, 330.0)

var play: Node
var me: Body
var fishing: Fishing
var police: Police
var cmd := Cmd.new()
var said: Array = []
var stood := Vector3.INF
var way := 0.0


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 8.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	me = play.players.mine()
	fishing = play.fishing
	police = play.police
	play.town.set_busy(0.0)
	play.afloat.most = 0
	Game.state.people.fishing.clear()
	fishing._tell(1)
	fishing.noted.connect(func(t: String) -> void: said.append(t))
	me.put(Vector3(-262.0, 1.3, 70.0))
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	await _wait(1.0)
	for p: Array in [["stand", _stand], ["cast", _cast], ["early", _early], ["miss", _miss], ["fight", _fight], ["snap", _snap], ["slack", _slack], ["walk", _walk], ["odds", _odds], ["boat", _boat], ["bag", _bag], ["full", _full], ["limit", _limit], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			fishing._off(1)
			fishing.luck = "coho"
			said.clear()
			await _ashore()
			await (p[1] as Callable).call()
	Game.to_menu()
	await get_tree().process_frame
	done("FISHING")


func _ashore() -> void:
	var out := me.mode != Body.Mode.GROUND or me.at().x < -400.0
	if out:
		me.put(Vector3(-262.0, 1.3, 70.0))
	for r: Cars.Row in play.cars.boats.values():      # the last run's too: they are in the save
		if r.at.distance_to(HERE) < 200.0:
			r.pilot = null
			play.cars.remove(r.id)
	if not out:
		return
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	await _wait(1.0)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(yes: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not yes.call() and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().physics_frame


## At the edge of a dock with water ahead, with a rod.
func _edge() -> void:
	fishing._of(1).rod = true
	fishing._tell(1)
	if stood == Vector3.INF:
		for d: Dictionary in fishing.docks:
			for k in 8:
				for e: float in [-1.0, 1.0]:
					me.put(Vector3(float(d.x) + (k - 3.5) * 0.11 * float(d.long), 1.2, float(d.z) + e * (float(d.wide) * 0.5 - 0.5)))
					await _wait(0.35)
					var yaw := PI if e > 0.0 else 0.0
					if stood == Vector3.INF and me.mode == Body.Mode.GROUND and fishing.at_stand(me) < 0 and fishing.spot(me, yaw) != Vector3.INF:
						stood = me.at()
						way = yaw
				if stood != Vector3.INF:
					break
			if stood != Vector3.INF:
				break
	check(stood != Vector3.INF, "there is a place to fish from")
	me.put(stood + Vector3.UP * 0.05)
	cmd = Cmd.new()
	cmd.yaw = way
	await _wait(0.8)


func _line() -> Fishing.Line:
	return fishing.lines.get(1)


## Cast, and something bites now.
func _bite() -> Fishing.Line:
	Net.calls.send(&"fish_use", way, 1)
	await _wait(0.2)
	var l := _line()
	check(l != null and l.s == S.WAIT, "a line is out")
	if l == null:
		return null
	l.t = 0.05
	await _until(func() -> bool: return l.s == S.BITE, 1.0)
	check(l.s == S.BITE, "it bites")
	return l


func _stand() -> void:
	var at: Dictionary = Fishing.stands(fishing.docks)[0]
	me.put(Vector3(float(at.x), 1.2, float(at.z)))
	await _wait(1.2)
	check(me.mode == Body.Mode.GROUND and fishing.at_stand(me) == 0, "one can stand at the counter: %s" % me.at())
	Wallet.change(1, 20 - Wallet.has(1), &"test")
	Net.calls.send(&"fish_shop", 0, 1)
	await _wait(0.2)
	check(not bool(fishing.mine.rod) and said.has("NOT ENOUGH ON YOU"), "no rod for $20")
	Wallet.change(1, 80, &"test")
	play._fish(me, 1.0)
	var list: Array = []
	play._fish_prompts(list)
	check(list.size() == 1 and String(list[0].text) == "BUY A ROD, $35", "a button says what it costs %s" % [list])
	Net.calls.send(&"fish_shop", 0, 1)
	await _wait(0.2)
	check(bool(fishing.mine.rod) and Wallet.has(1) == 65, "a rod for $35 (%d left)" % Wallet.has(1))
	fishing._of(1).fish = [["coho", 10.0], ["perch", 1.5]]
	fishing._tell(1)
	Net.calls.send(&"fish_shop", 0, 1)
	await _wait(0.2)
	check(Wallet.has(1) == 65 + 95 and (fishing.mine.fish as Array).is_empty(), "two fish for $95 (%d)" % Wallet.has(1))


func _cast() -> void:
	await _edge()
	play.controls.yaw = way
	play._fish(me, 1.0)
	var list: Array = []
	play._fish_prompts(list)
	check(list.size() == 1 and list[0].text == "CAST A LINE", "a button for it %s" % [list])
	Net.calls.send(&"fish_use", way, 1)
	await _wait(0.5)
	check(fishing.seen.has(1) and play.angling._on.has(1), "everybody sees a line")
	var l := _line()
	check(l != null and Sea.level - Sea.ground(l.at.x, l.at.z) > 1.0, "in the water")
	Net.calls.send(&"fish_use", way, 1)
	await _wait(0.3)
	check(fishing.lines.is_empty() and fishing.seen.is_empty() and play.angling._on.is_empty(), "and in again")
	fishing._of(1).rod = false
	Net.calls.send(&"fish_use", way, 1)
	await _wait(0.2)
	check(fishing.lines.is_empty(), "nobody casts without a rod")
	fishing._of(1).rod = true
	Net.calls.send(&"fish_use", way + PI * 0.5, 1)
	await _wait(0.2)
	check(fishing.lines.is_empty(), "nor onto the planks")


func _early() -> void:
	await _edge()
	Net.calls.send(&"fish_use", way, 1)
	await _wait(0.2)
	Net.calls.send(&"fish_use", way, 1)
	await _wait(0.2)
	check(_line() == null and said.is_empty(), "too early is only an empty hook")


func _miss() -> void:
	await _edge()
	var l := await _bite()
	await _until(func() -> bool: return l.s == S.WAIT, 3.0)
	check(l.s == S.WAIT and l.t > 1.0, "who sleeps misses it, and waits for the next (%.1f s)" % l.t)


## Holds until it gets tight, gives when it does.
func _plays(l: Fishing.Line) -> void:
	await _until(func() -> bool:
		var hold := l.pull < 0.62
		if hold != l.held:
			Net.calls.send(&"fish_reel", hold, 1)
		return l.s != S.FIGHT or not fishing.lines.has(1), 60.0)


func _fight() -> void:
	await _edge()
	var had := (fishing._of(1).fish as Array).size()
	var got := false
	for i in 4:                        # nobody wins them all
		var l := await _bite()
		Net.calls.send(&"fish_use", 0.0, 1)
		await _wait(0.15)
		check(l.s == S.FIGHT and l.lb >= 4.0 and l.lb <= 14.0, "it is on, %.1f lb" % l.lb)
		var t0 := Clock.tick_count
		await _plays(l)
		note("%.1f lb after %.1f s: %s" % [l.lb, (Clock.tick_count - t0) / 30.0, said[-1] if not said.is_empty() else "-"])
		if l.s == S.UP:
			got = true
			await _wait(0.3)
			check(play.angling._on.has(1) and (play.angling._on[1].fish as MeshInstance3D).visible, "it hangs there for all to see")
			break
	check(got and (fishing._of(1).fish as Array).size() == had + 1 and (fishing.mine.fish as Array).size() == had + 1, "one is in the cooler")
	check(said.any(func(t: String) -> bool: return t.begins_with("CAUGHT COHO, ") and t.ends_with(" LB")), "and we are told: %s" % [said])
	check(float((fishing.mine.best as Dictionary).get("coho", 0.0)) > 3.9, "the best one is remembered")
	await _wait(3.0)
	check(fishing.lines.is_empty(), "then the line is in")


func _snap() -> void:
	await _edge()
	fishing.luck = "chinook"
	var l := await _bite()
	Net.calls.send(&"fish_use", 0.0, 1)
	await _until(func() -> bool: return not fishing.lines.has(1), 30.0)
	check(said.has("THE LINE BROKE"), "who only pulls loses a chinook of %.1f lb, and %.0f m of line are left: %s" % [l.lb, l.far, said])


func _slack() -> void:
	await _edge()
	fishing.luck = "perch"
	var l := await _bite()
	Net.calls.send(&"fish_use", 0.0, 1)
	await _wait(0.2)
	Net.calls.send(&"fish_reel", false, 1)
	await _until(func() -> bool: return not fishing.lines.has(1), 30.0)
	check(said.has("IT GOT AWAY") or said.has("THE LINE BROKE"), "who only looks loses it: %s, %.1f m" % [said, l.far])


func _walk() -> void:
	await _edge()
	Net.calls.send(&"fish_use", way, 1)
	await _wait(0.2)
	check(_line() != null, "a line is out")
	me.put(stood + Vector3(2.0, 0.05, 0.0))
	await _wait(0.3)
	check(_line() == null, "it comes in when one walks off")


## A player who minds the ring gets most of them, and small ones nearly always.
func _odds() -> void:
	await _edge()
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for f: String in Fishing.table.fish:
		var row: Dictionary = Fishing.table.fish[f]
		var won := 0
		var secs := 0.0
		for i in 30:
			var l := Fishing.Line.new()
			l.peer = 99
			l.fish = f
			l.lb = lerpf(float(row.lb[0]), float(row.lb[1]), i / 29.0)
			l.s = S.FIGHT
			l.far = 11.0
			l.pull = 0.3
			l.runs = true
			l.turn = 0.5
			l.at = me.at() + Vector3(0, 0, 11)
			fishing.lines[99] = l
			var slow: Array = [true, true, true, true, true, true, true]      # a quarter of a second to think
			var t := 0.0
			while l.s == S.FIGHT and fishing.lines.has(99) and t < 120.0:
				slow.append(l.pull < 0.62 if l.held else l.pull < 0.35)
				l.held = slow.pop_front()
				fishing._fight(l, me, 1.0 / 30.0, dice)
				t += 1.0 / 30.0
			won += int(l.s == S.UP)
			secs += t / 30.0
			fishing.lines.erase(99)
		note("%-9s %2d of 30, %4.1f s" % [f, won, secs])
		check(won >= (26 if float(row.strong) < 0.5 else 14), "%s can be had (%d of 30)" % [f, won])
	Game.state.people.fishing.erase(Wallet.key_of(99))


func _own(model: String, at: Vector3, yaw: float = 0.0) -> Cars.Row:
	var r: Cars.Row = play.cars.add(model, 0, at - Vector3.UP * float(Models.row(model).shape.ride), yaw)
	r.sec = 0
	me.put(at + Vector3(4.0, -1.0, 0))
	await _until(func() -> bool: return r.car != null and me.mode == Body.Mode.SWIM, 8.0)
	me.put(r.xf() * (Models.seats(model)[0].out as Vector3) + Vector3.DOWN * 0.7)
	await _wait(1.5)
	note("mode %d, %s, boat %s, out %s, %s, %s" % [me.mode, me.at(), r.at, r.xf() * (Models.seats(model)[0].out as Vector3), play.cars.door_near(me.at()), me.prompt()])
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.15)
	cmd.buttons = 0
	await _until(func() -> bool: return play.cars.mine() == r and me.way_t >= 1.0, 6.0)
	check(play.cars.mine() == r, "we are at the helm of the %s" % model)
	return r


func _unit() -> Police.Unit:
	for u: Police.Unit in police.units:
		if u.force.afloat():
			return u
	return null


## The patrol boat, right there.
func _patrol(at: Vector3, yaw: float = 0.0) -> Police.Unit:
	var u := _unit()
	police._man(u, play.afloat.boat("shearwater", at, yaw, 0))
	u.ask = 60.0
	u.off = false
	await _until(func() -> bool: return u.row != null and u.row.car != null and not u.row.car.freeze, 8.0)
	return u


func _boat() -> void:
	fishing._of(1).rod = false
	var r := await _own("mudhen", HERE)
	fishing.luck = "lingcod"
	check(fishing.spot(me, 0.0) != Vector3.INF, "a boat that lies still has rods of its own")
	Net.calls.send(&"fish_use", 0.0, 1)
	await _wait(0.4)
	check(_line() != null and play.angling._on.has(1), "a line is out")
	r.car.linear_velocity = Vector3(0, 0, -5)
	r.vel = Vector3(0, 0, -5)
	await _until(func() -> bool: return _line() == null, 3.0)
	check(_line() == null, "it is in when we go")


## What is down there: by depth, by the hour, from a boat or not.
func _bag() -> void:
	fishing.luck = ""
	var l := Fishing.Line.new()
	l.at = HERE
	var was := Clock.game_s
	var deep := Sea.level - Sea.ground(HERE.x, HERE.z)
	for at: Array in [[13.0, true], [13.0, false], [1.0, true]]:
		Clock.game_s = (9.0 * 24.0 + float(at[0])) * Days.H
		var n := {}
		for i in 400:
			var f := fishing._bites(l, at[1])
			n[f] = int(n.get(f, 0)) + 1
		note("%.0f o'clock, %.0f m, %s: %s" % [at[0], deep, "a boat" if at[1] else "the shore", n])
		check(n.size() >= 4 and n.has("chinook") == (bool(at[1]) and float(at[0]) > 4.0) and n.has("dogfish") == (float(at[0]) < 6.0), "the right ones bite")
	Clock.game_s = was


func _full() -> void:
	await _edge()
	fishing._of(1).fish = range(14).map(func(_i: int) -> Array: return ["perch", 1.0])
	Net.calls.send(&"fish_use", way, 1)
	await _wait(0.2)
	check(_line() == null and said.has("YOUR COOLER IS FULL"), "no more than one can carry")
	fishing.take(1)


## Seven in a day: the Coastal Patrol keeps them and writes a ticket.
func _limit() -> void:
	var r := await _own("mudhen", HERE)
	var k := fishing._of(1)
	k.fish = range(6).map(func(_i: int) -> Array: return ["coho", 8.0])
	k.n = 6
	check(not fishing.over(1), "six are fine")
	k.n = 7
	check(fishing.over(1), "seven aren't")
	var u := await _patrol(HERE + Vector3(26, 0, 10), 0.0)
	Wallet.change(1, 1000, &"test")
	var had := Wallet.has(1)
	police.stops.begin(u, 1, r, "catch")
	police.stops.mood = 0.0
	await _until(func() -> bool: return u.stop == null or u.stop.phase == Stops.Phase.ASK, 40.0)
	await _wait(1.6)
	police.stops.say(1, "papers")
	await _until(func() -> bool: return u.stop == null, 25.0)
	await _wait(0.5)
	check((fishing._of(1).fish as Array).is_empty() and (fishing.mine.fish as Array).is_empty(), "they keep the fish")
	check(Wallet.has(1) < had, "and it costs (%d)" % (had - Wallet.has(1)))
	police.stops.mood = -1.0
	police.amnesty()


# --------------------------------------------------------------------------------------------------------------- two players
func _guest_sees() -> void:
	await _edge()
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	check(Game.host() == OK, "it can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/fishing_test.tscn", "--", "joins", str(way)])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if play.players.bodies.has(2):
		await _wait(0.5)
		fishing._of(2).rod = true
		fishing._tell(2)
		(play.players.bodies[2] as Body).put(stood + Vector3(0.8, 0.05, 0.0))
		fishing.luck = "perch"
		Net.calls.send(&"fish_use", way, 1)
		await _until(func() -> bool: return fishing.lines.has(2), 30.0)
		check(fishing.lines.has(2) and fishing.lines.has(1), "two lines are out")
		if fishing.lines.has(2):
			var l: Fishing.Line = fishing.lines[2]
			await _wait(1.0)
			check(play.angling._on.size() == 2, "and drawn here")
			l.t = 0.05
			await _until(func() -> bool: return l.s == S.FIGHT, 4.0)
			check(l.s == S.FIGHT, "it can strike in time from far away")
			(fishing.lines[1] as Fishing.Line).t = 99.0
			await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
			await _wait(0.3)
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
			check(d is Dictionary and bool(d.got) and int(d.lines) == 2 and int(d.drawn) == 2, "it got its fish and saw our line: %s" % [d])
			check((fishing._of(2).fish as Array).size() == 1, "which is in its cooler here")
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	way = float(OS.get_cmdline_user_args()[1])
	Net.join("127.0.0.1")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 15.0)
	play = get_tree().current_scene
	cmd.yaw = way
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	fishing = play.fishing
	await _until(func() -> bool: return bool(fishing.mine.get("rod", false)) and Streamer.running(), 25.0)
	await _wait(2.5)
	var out := {"got": false, "lines": 0, "drawn": 0}
	Net.calls.send(&"fish_use", way, 1)
	await _until(func() -> bool: return fishing.seen.has(2), 5.0)
	await _wait(0.8)
	out.lines = fishing.seen.size()
	out.drawn = play.angling._on.size()
	await _until(func() -> bool: return fishing.seen.has(2) and int(fishing.seen[2][2]) == S.BITE, 10.0)
	await _wait(0.45)                 # as fast as anybody
	Net.calls.send(&"fish_use", 0.0, 1)
	var holds := [true]
	await _until(func() -> bool:
		if not fishing.seen.has(2):
			return true
		var hold := float(fishing.seen[2][3]) < 0.55
		if hold != holds[0]:
			holds[0] = hold
			Net.calls.send(&"fish_reel", hold, 1)
		return int(fishing.seen[2][2]) == S.UP, 40.0)
	await _wait(0.3)
	out.got = (fishing.mine.fish as Array).size() == 1
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	await _wait(1.0)
	get_tree().quit()
