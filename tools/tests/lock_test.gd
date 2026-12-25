extends "res://tools/tests/test_base.gd"
## Locked cars in the real district (src/vehicles/security/): every way in on every tier, alarms, owners, thefts, keys,
## and a guest with 150 ms who breaks in. `-- only <part ...>` runs just those.

const Save := preload("res://src/core/save.gd")
const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Security := preload("res://src/vehicles/security/security.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/lock.json"
const AT := Vector3(-200, 4.05, 20)            # open quay
const M := Residents.M

var play: Node
var folk: Residents
var sec: Security
var me: Body
var cmd := Cmd.new()
var notes: Array = []
var lines: Array = []
var calls: Array = []
var stolen: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	_rolls()
	for i in Save.KEEP:                # not the one another test has driven half the cars out of
		DirAccess.remove_absolute(Save.older(Save.autosave_path("waterfront"), i))
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _up(), 10.0)
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	sec = play.security
	me = play.players.mine()
	sec.noted.connect(func(t: String) -> void: notes.append(t))
	play.minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Events.crime_reported.connect(func(c: Dictionary) -> void: calls.append(c))
	Events.car_stolen.connect(func(car: int, by: int, owner: int) -> void: stolen.append([car, by, owner]))
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	_clear()
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["curbs", _curbs], ["tools", _tools], ["starts", _starts], ["extras", _extras], ["heard", _heard], ["owner", _owner], ["theft", _theft], ["guest", _guest_breaks_in]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
			_clear()
	note("security %.3f ms a frame now, %.3f at most" % [Cost.avg(&"security"), Cost.peak(&"security")])
	check(Cost.avg(&"security") < 0.05, "it costs nothing")
	Game.to_menu()
	await get_tree().process_frame
	done("LOCK")


# ---------------------------------------------------------------------------------------------------------------- the rules
func _rolls() -> void:
	check(Lock.tier_of("estate22", 1990) == 1 and Lock.tier_of("overlook", 2004) == 2 and Lock.tier_of("overlook", 2012) == 3, "a newer car has a better lock")
	check(Lock.tier_of("sorano160", 1976) == 2 and Lock.tier_of("raijin", 2018) == 4, "and a dearer one")
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var n := {"open": 0, "visor": 0, "extra": 0, "rich": 0}
	for i in 4000:
		var s := Lock.roll("overlook", dice.randf(), 700.0, dice)
		n.open += int(s & Lock.LOCKED == 0)
		n.visor += int(s & Lock.VISOR != 0)
		n.extra += int(s & (Lock.BAR | Lock.CLAMP | Lock.KILL | Lock.DOG | Lock.CAM) != 0)
		n.rich += int(Lock.roll("overlook", dice.randf(), 2400.0, dice) & (Lock.BAR | Lock.CLAMP | Lock.KILL | Lock.DOG | Lock.CAM) != 0)
	check(absf(n.open / 4000.0 - 0.2) < 0.03 and absf(n.visor / 4000.0 - 0.09) < 0.02, "one in five is left open, one in eleven with the key in it %s" % n)
	check(n.rich > n.extra * 1.7, "who earns more has more to keep people out")


func _curbs() -> void:
	var kinds := {}
	var owned := 0
	var locked := 0
	var all := 0
	for r: Cars.Row in play.cars.rows.values():
		if r.sec == 0 or r.trip != null:
			continue
		all += 1
		kinds[r.sec & Lock.TIER] = int(kinds.get(r.sec & Lock.TIER, 0)) + 1
		locked += int(r.sec & Lock.LOCKED != 0)
		owned += int(sec.owner_of(r) != null)
	note("%d at the curbs, tiers %s, %d locked, %d belong to someone here" % [all, kinds, locked, owned])
	check(all > 40 and locked > all * 0.65 and locked < all * 0.95 and kinds.size() >= 4, "the cars at the curbs are somebody's")
	check(owned > all * 0.33, "many of them somebody's we can meet")


# ----------------------------------------------------------------------------------------------------------------- every way in
## A car on the quay with that lock, us beside the driver's door. An id whose slim jim and wires take their average.
func _car(s: int, model: String = "overlook") -> Cars.Row:
	for old: Cars.Row in play.cars.rows.values():
		if old.at.distance_to(AT) < 60.0:
			play.cars.remove(old.id)
	var r: Cars.Row = play.cars.add(model, 1, AT + Vector3(5, -0.2, 0), 0.0)
	r.sec = s
	me.put(AT)
	await _until(func() -> bool: return r.car != null and me.mode == Body.Mode.GROUND, 8.0)
	await _wait(0.8)
	await _beside(r)
	return r


func _beside(r: Cars.Row) -> void:
	var p: Dictionary = play.cars.place(r.id, 0, 0.0)
	me.put((p.at as Vector3) + Vector3.UP * 0.05)
	cmd = Cmd.new()
	cmd.yaw = atan2(me.at().x - r.at.x, me.at().z - r.at.z)
	await _wait(0.4)


func _press(b: int, s: float = 0.1) -> void:
	cmd.buttons = b
	await _wait(s)
	cmd.buttons = 0
	await _wait(0.05)


func _word(act: String) -> String:
	for c: Dictionary in me.choices():
		if c.act == act:
			return c.text
	return ""


## Holds the button until it clicks and lets go. false: it never did.
func _jimmy(r: Cars.Row) -> bool:
	cmd.buttons = Cmd.B.ENTER
	var t0 := Engine.get_physics_frames()
	while Engine.get_physics_frames() - t0 < 12 * 60:
		await get_tree().physics_frame
		if me.mode == Body.Mode.BREAK and me.clicks(play.cars.lock(r.id, me)):
			cmd.buttons = 0
			await _wait(0.1)
			return true
		if me.mode != Body.Mode.BREAK and Engine.get_physics_frames() - t0 > 20:
			break
	cmd.buttons = 0
	await _wait(0.1)
	return false


func _tools() -> void:
	for tier in 5:
		var row: Dictionary = Lock.table().tiers[tier]
		var r := await _car(Lock.COLD | Lock.LOCKED | tier)
		check(_word("enter") == "TRY THE DOOR" and _word("use") == "", "tier %d: the handle comes first ('%s')" % [tier, _word("enter")])
		await _press(Cmd.B.ENTER)
		check(me.mode == Body.Mode.BREAK, "a hand on it")
		await _wait(0.6)
		check(me.mode == Body.Mode.GROUND and r.sec & Lock.TRIED != 0 and _word("enter").begins_with("LOCKED"), "locked, and now we know")
		var t0 := Engine.get_physics_frames()
		var got := await _jimmy(r)
		var took := (Engine.get_physics_frames() - t0) / 60.0
		if (row.slim as Array).is_empty():
			check(not got and r.sec & Lock.LOCKED != 0 and r.sec & Lock.STUCK != 0 and r.sec & Lock.ALARM == 0, "nothing to pull on, and quiet about it")
			check(_word("enter") == "" and _word("use") == "SMASH THE WINDOW", "that leaves the window ('%s')" % _word("use"))
		else:
			await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 3.0)
			check(got and r.sec & Lock.LOCKED == 0 and me.mode == Body.Mode.RIDE, "the slim jim opens it in %.1f s" % took)
			check(took > float(row.slim[0]) * 0.4 and took < float(row.slim[1]) + 0.5, "as long as the data says")
			check(r.shape == null or r.shape.pane(2) == Dents.Pane.WHOLE, "and the window is whole")
			continue
		await _press(Cmd.B.USE)
		await _wait(0.65)
		check(r.shape != null and r.shape.pane(2) == Dents.Pane.GONE and r.sec & Lock.LOCKED == 0, "the window goes")
		check(r.sec & Lock.ALARM != 0, "and off goes the alarm")
		await _wait(0.6)
		check(r.look[16] & Cars.F.HORN != 0 or r.signals != 0 or r.honk > 0.0, "horn and lights")
		await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 3.0)
		check(me.mode == Body.Mode.RIDE, "and we are in")
	# Letting go too early, being hit, walking off.
	var r := await _car(Lock.COLD | Lock.LOCKED | Lock.TRIED | 1)
	await _press(Cmd.B.ENTER, 1.0)
	check(me.mode == Body.Mode.GROUND and r.sec & Lock.LOCKED != 0, "let go too early and nothing happened")
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.5)
	me.fall(Vector3(0, 1, 2), 0.5)
	cmd.buttons = 0
	check(me.mode == Body.Mode.DOWN and me.ride == 0, "knocked away from it")
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 5.0)
	r.sec = Lock.COLD | Lock.LOCKED | Lock.TRIED | 1
	await _beside(r)
	await _press(Cmd.B.USE)
	await _wait(0.7)
	check(r.shape.pane(2) == Dents.Pane.GONE and r.sec & Lock.ALARM == 0, "an old car has no alarm")


# -------------------------------------------------------------------------------------------------------------- getting it going
func _in(s: int) -> Cars.Row:
	var r := await _car(s | Lock.TRIED)
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
	await _wait(0.3)
	return r


## Holds the use button until the lock changes. s it took, or -1.
func _hold(r: Cars.Row, most: float) -> float:
	var was := r.sec
	var t0 := Engine.get_physics_frames()
	cmd.buttons = Cmd.B.USE
	while r.sec == was and Engine.get_physics_frames() - t0 < most * 60.0:
		await get_tree().physics_frame
	cmd.buttons = 0
	await _wait(0.1)
	return (Engine.get_physics_frames() - t0) / 60.0 if r.sec != was else -1.0


func _runs(r: Cars.Row) -> bool:
	play.cars.act("engine")
	await _wait(1.5)
	return r.car.drivetrain.running


func _starts() -> void:
	var r := await _in(Lock.COLD | 1)
	check(not await _runs(r), "it doesn't start without a key")
	var t := await _hold(r, 12.0)
	check(t > 4.9 and t < 10.2 and r.sec & Lock.HOT != 0 and r.sec & Lock.COLD == 0, "on wires after %.1f s" % t)
	check(await _runs(r), "and it runs")
	r = await _in(Lock.COLD | 2)
	t = await _hold(r, 12.0)
	check(r.sec & Lock.COLD != 0 and r.sec & Lock.SEEN != 0 and Lock.word(r.sec, false)[1] == "IMMOBILIZER: NEEDS THE KEY", "an immobilizer says no (%.1f s)" % t)
	check(await _hold(r, 4.0) < 0.0 and not await _runs(r), "and goes on saying it")
	r = await _in(Lock.COLD | Lock.VISOR)
	t = await _hold(r, 12.0)
	check(t > 0.4 and t < 1.0 and await _runs(r), "the key in the visor, %.1f s" % t)
	sec.give_key(1, r.id)
	r.sec = Lock.COLD | Lock.LOCKED | Lock.BAR | Lock.KILL | 4
	await _out(r)
	check(_word("enter") == "DRIVE", "with its key it is ours ('%s')" % _word("enter"))
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
	await _wait(0.2)
	t = await _hold(r, 5.0)
	check(t < 1.0 and r.sec & (Lock.COLD | Lock.BAR | Lock.KILL) == 0 and await _runs(r), "bar, switch and immobilizer don't mind the owner's key")


func _out(r: Cars.Row) -> void:
	if r.car.drivetrain.running:
		play.cars.act("engine")
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 5.0)
	await _beside(r)


func _extras() -> void:
	var plain := Lock.start(77, Lock.COLD | 1, false, 0.0)
	check(Lock.start(77, Lock.COLD | Lock.BAR | 1, false, 0.0) == plain + Lock.BEND, "a bar takes longer")
	var r := await _in(Lock.COLD | Lock.KILL | 1)
	await _hold(r, 12.0)
	check(await _runs(r), "with a hidden switch it runs at first")
	await _until(func() -> bool: return r.sec & Lock.COLD != 0, Lock.DIES + 3.0)
	await _wait(0.5)
	check(not r.car.drivetrain.running and Lock.word(r.sec, false)[0] == "FIND THE HIDDEN SWITCH", "then it dies on us")
	var t := await _hold(r, 6.0)
	check(t > 2.5 and t < 3.5 and await _runs(r), "until we find it, %.1f s" % t)
	r = await _in(Lock.COLD | Lock.CLAMP | Lock.VISOR)
	await _hold(r, 3.0)
	check(await _runs(r), "a clamp has nothing against the engine")
	play.cars.read_drive = func(_c: Object) -> Dictionary: return {"steer": 0.0, "throttle": 0.8, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	await _wait(2.5)
	check(r.vel.length() < 0.6 and r.at.distance_to(AT + Vector3(5, -0.2, 0)) < 1.6, "only against leaving (%.2f m)" % r.at.distance_to(AT + Vector3(5, -0.2, 0)))
	play.cars.read_drive = play.drive.read
	var barks := [0]
	sec.barked.connect(func(_r: Cars.Row) -> void: barks[0] += 1)
	r = await _car(Lock.COLD | Lock.LOCKED | Lock.DOG | Lock.TRIED | 1)
	sec.dogs.append(r.id)
	await _wait(2.0)
	check(barks[0] >= 2, "a dog minds us standing there: %d" % barks[0])
	var had := me.health
	await _press(Cmd.B.USE)
	await _wait(1.2)
	check(me.health < had - 5.0 and r.sec & Lock.DOG == 0, "and the hand through the window (%.0f to %.0f)" % [had, me.health])


# ------------------------------------------------------------------------------------------------------------------ the others
func _stage(slot: int, at: Vector3, yaw: float, traits: Dictionary = {}) -> Residents.Life:
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._work(l, -1)
	folk._leave_seat(l)
	play.minds.hush(l)
	var s := Days.Step.new()
	s.act = Days.Act.STROLL
	s.place = folk.walks.nearest(at)
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]]
	l.k = 0
	l.fled = false
	l.scared = 0.0
	l.nerve = -1.0
	l.held = 0.0
	l.gesture = 0
	folk._arrive(l)
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.at = at
	l.yaw = yaw
	l.look = yaw
	for t: String in ["social", "calm", "brave", "honest", "greedy", "restless"]:
		l.one.traits[t] = float(traits.get(t, 0.5))
	folk._rank(l)
	return l


func _clear() -> void:
	if me.mode == Body.Mode.RIDE:
		me.fall(Vector3.ZERO, 0.1)
	me.put(AT)
	cmd = Cmd.new()
	for l: Residents.Life in folk.out.values():
		if l.at.distance_to(AT) < 170.0:
			folk._vanish(l)
			l.mode = M.IN
			l.plan = [l.plan[-1]] as Array[Days.Step]
			l.plan[0].until = Clock.game_s + Days.DAY * 20.0
			l.k = 0
	play.minds._calls.clear()
	play.minds._recent.clear()
	for slot: int in play.minds.memory.store.keys():
		play.minds.memory.forget(slot)
	sec.watched.clear()
	sec.coming.clear()
	notes.clear()
	lines.clear()
	calls.clear()
	stolen.clear()


func _heard() -> void:
	var r := await _car(Lock.COLD | Lock.LOCKED | Lock.TRIED | 1)
	var l := _stage(20, AT + Vector3(0, -0.05, 40), 0.0, {"brave": 0.9, "honest": 0.1})
	l.yaw = PI                          # their back to it
	l.look = PI
	await _wait(0.3)
	check(play.minds.memory.about(20, Wallet.key_of(1), Clock.game_s).is_empty(), "somebody 40 m off looks the other way")
	await _press(Cmd.B.USE)
	await _wait(2.5)
	var got: Array = play.minds.memory.of(20).filter(func(m: Dictionary) -> bool: return m.what == "car_break_in")
	check(got.size() == 1 and not bool(got[0].by_ear) and not (got[0].desc as Dictionary).is_empty(), "the glass turns them round, and they remember who it was: %s" % [got])
	check(r.sec & Lock.LOCKED == 0, "in")


func _owner() -> void:
	# The alarm fetches them.
	var r := await _car(Lock.COLD | Lock.LOCKED | Lock.TRIED | 2)
	var best := -1
	for l: Residents.Life in folk.lives:
		if l.mode == M.IN and l.one.home >= 0 and folk.walks.door(l.one.home).distance_to(r.at) < 120.0 and l.plan[l.k].act == Days.Act.HOME:
			best = l.one.slot
	check(best >= 0, "someone is at home nearby")
	var l := folk.lives[best]
	l.one.traits.brave = 0.8
	r.owner = best
	sec._owned[best] = r.id
	await _press(Cmd.B.USE)
	await _wait(1.0)
	note("alarm %s, mode %d, slot %d %d, coming %d, fled %s, act %s, door %.0f m, watched %s" % [r.sec & Lock.ALARM, l.mode, best, r.owner, sec.coming.size(), l.fled, l.plan[l.k].act, folk.walks.door(l.plan[l.k].place).distance_to(r.at), sec.watched.keys()])
	check(r.sec & Lock.ALARM != 0 and l.mode == M.WALK, "the alarm brings the owner out (%s, %.0f m)" % [M.find_key(l.mode), l.at.distance_to(r.at)])
	await _until(func() -> bool: return lines.any(func(x: Array) -> bool: return x[0] == l.one.id), 90.0)
	check(lines.any(func(x: Array) -> bool: return x[0] == l.one.id), "who has something to say: %s at %.0f m" % [lines.filter(func(x: Array) -> bool: return x[0] == l.one.id), l.at.distance_to(r.at)])
	await _until(func() -> bool: return not calls.is_empty(), 30.0)
	note("%s calls %s pending %s, me %s %s, them %s %.0f m" % [lines, calls, play.minds._calls, me.mode, sec.watched.keys(), M.find_key(l.mode), l.at.distance_to(r.at)])
	check(calls.any(func(c: Dictionary) -> bool: return c.what == "car_theft" and c.car.model == "overlook"), "and calls the police about it")
	# Held up, they give the key away.
	_clear()
	r = await _car(Lock.COLD | Lock.LOCKED | 3)
	l = _stage(best, AT + Vector3(-1.0, -0.05, 8.0), 0.0, {"brave": 0.2})
	r.owner = best
	sec._owned[best] = r.id
	me.put(AT + Vector3(-1.0, 0, 5.4))
	await _wait(0.3)
	l.gesture = Residents.HANDS
	l.held = 5.0
	play.minds.speak(l.one.id, "threaten")
	await _wait(0.4)
	check(me.keys.has(r.id) and notes.size() == 1 and String(notes[0]).contains("OVERLOOK"), "the owner hands the key over: %s" % [notes])


func _theft() -> void:
	var r := await _in(Lock.COLD | Lock.CAM | 1)
	await _hold(r, 12.0)
	check(await _runs(r), "it runs")
	play.cars.put(r, AT + Vector3(-15, 0.5, -30), r.q)
	await _wait(1.0)
	check(stolen.size() == 1 and stolen[0][0] == r.id and stolen[0][1] == Players.id_of(1), "gone, and that is a theft: %s" % [stolen])
	check(sec._thefts.size() >= 1 and calls.is_empty(), "that nobody has noticed yet")
	var t: Dictionary = sec._thefts[-1]
	check((t.desc as Dictionary).size() >= 3, "it is on film: %s" % [t.desc])
	t.due = Clock.game_s
	await _wait(3.0)
	check(calls.size() == 1 and calls[0].what == "car_theft" and calls[0].car == {"model": "overlook", "color": 1}, "the owner misses it: %s" % [calls])
	check(play.police.heat_of(1) > 0 or play.police.book.cases.any(func(c: Object) -> bool: return c.what == "car_theft"), "the police look for it")
	var saved: Dictionary = Game.state.entities.section(r.id, &"car")
	play.cars._keep(r)
	check(int(saved.sec) == r.sec and int(saved.owner) == -1, "all of that is saved")


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_breaks_in() -> void:
	DirAccess.remove_absolute(OUT)
	check(Game.host() == OK, "the district can be hosted")
	play.police.amnesty()              # they were still here about the last car, and would pull the guest out of this one
	for i in range(play.strays.list.size() - 1, -1, -1):
		play.strays._drop(i)
	play.police.set_process(false)
	play.police.set_physics_process(false)
	var r := await _car(Lock.COLD | Lock.LOCKED | 1)
	me.put(AT + Vector3(-6, 0, 6))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/lock_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	await _wait(3.0)
	b.put((play.cars.place(r.id, 0, 0.0).at as Vector3) + Vector3.UP * 0.05)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 70.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	note("guest: %s" % JSON.stringify(x))
	check(x is Dictionary and x.tried and x.opened, "a guest finds it locked and opens it on the click")
	check(x is Dictionary and x.runs and r.sec & Lock.HOT != 0, "and hot-wires it")
	check(r.at.distance_to(AT) > 12.0 or r.vel.length() > 1.0, "and drives off (%.0f m)" % r.at.distance_to(AT))


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _up(), 15.0)
	play = get_tree().current_scene
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	var out := {"tried": false, "opened": false, "runs": false, "corrections": 0}
	await _until(func() -> bool: return Net.clock.synced and play.players._stands(me) and _word("enter") == "TRY THE DOOR", 30.0)
	await _wait(1.0)
	var r: Cars.Row = play.cars.rows.get(int(play.cars.door_near(me.at()).get("id", 0)))
	if r != null:
		cmd.yaw = atan2(me.at().x - r.at.x, me.at().z - r.at.z)
		await _wait(0.3)
		play.players.corrections = 0
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return _word("enter").begins_with("LOCKED"), 3.0)
		out.tried = _word("enter").begins_with("LOCKED")
		for n in 3:                        # on a machine this busy packets come late, and the pin slips
			await _jimmy(r)
			await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 3.0)
			if me.mode == Body.Mode.RIDE and r.sec & Lock.LOCKED == 0:
				break
		out.opened = me.mode == Body.Mode.RIDE and r.sec & Lock.LOCKED == 0
		out.corrections = play.players.corrections
		cmd.buttons = Cmd.B.USE
		await _until(func() -> bool: return r.sec & Lock.COLD == 0, 13.0)
		cmd.buttons = 0
		play.cars.act("engine")
		await _wait(1.5)
		out.runs = r.car != null and r.car.drivetrain.running
		play.cars.read_drive = func(_c: Object) -> Dictionary: return {"steer": 0.0, "throttle": 0.7, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
		await _wait(4.0)
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await _wait(5.0)
	get_tree().quit()


# ---------------------------------------------------------------------------------------------------------------------- tools
func _up() -> bool:
	return get_tree().current_scene != null and get_tree().current_scene.name == "Play"


func _wait(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame


func _until(ok: Callable, s: float) -> void:
	var t0 := Engine.get_physics_frames()
	while not bool(ok.call()) and Engine.get_physics_frames() - t0 < s * 60.0:
		await get_tree().physics_frame
