extends "res://tools/tests/test_base.gd"
## Shooting for real, on the range of the waterfront. First alone: a pistol from the table, a dummy goes down and gets up,
## one behind drywall is hit and one behind steel isn't. Then a second process joins, 75 ms away each way with 2% loss,
## and shoots at the host while the host runs across: what it saw as a hit has to be one.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Arms := preload("res://src/combat/arms.gd")
const OUT := "user://tests/shootout.json"
const GO := "user://tests/shootout.go"
const WEST := PI * 0.5

var play: Node
var me: Body
var cmd := Cmd.new()
var _events: Dictionary = {}       # signal -> count
var _hits: Array = []


func _ready() -> void:
	(_host if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


func _begin() -> void:
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	play.combat.hit.connect(func(id: int, zone: int, at: Vector3, by: int, took: float, health: float, sure: bool) -> void: _hits.append([id, zone, at, by, took, health, sure]))
	for s: String in ["shot", "back"]:
		_events[s] = 0
	play.combat.shot.connect(func(_i: int, _g: String, _f: Vector3, _r: PackedVector3Array, _m: bool) -> void: _events.shot += 1)
	play.combat.back.connect(func(_i: int) -> void: _events.back += 1)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Points the command at a world position.
func _aim(at: Vector3) -> void:
	var d: Vector3 = at - me.barrel()
	cmd.aim_yaw = atan2(-d.x, -d.z)
	cmd.aim_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	cmd.yaw = cmd.aim_yaw
	cmd.pitch = cmd.aim_pitch


func _pull() -> void:
	cmd.hands = Cmd.H.FIRE
	await _steps(2)
	cmd.hands = 0
	await _steps(1)


func _host() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	for f: String in [OUT, GO]:
		DirAccess.remove_absolute(f)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	_begin()
	check(me.arms.has("harbor_9") > 0, "nobody arrives with empty pockets")
	await _until(func() -> bool: return play.players._stands(me), 10.0)
	me.put(Vector3(-247.6, 3.9, 1.4))
	await _until(func() -> bool: return play.players._stands(me), 10.0)
	await _steps(40)
	check(absf(me.at().y - 3.74) < 0.1, "stands on the pier at %.2f" % me.at().y)
	me.put(Vector3(-248.9, 3.8, 1.4))
	await _steps(5)
	check(me.prompt() == "TAKE FOUNDRY 15", "the table offers a rifle (%s)" % me.prompt())
	cmd.buttons = Cmd.B.USE
	await _steps(2)
	cmd.buttons = 0
	await _steps(2)
	check(me.arms.has("foundry_15") == Arms.Slot.LONG_A, "and gives it")
	await _alone()
	await _hard()
	await _together()
	Game.to_menu()
	await get_tree().process_frame
	done("SHOOTOUT")


func _dummy(i: int) -> Dictionary:
	var ids: Array = play.combat.range_.dummies.keys()
	var d: Dictionary = play.combat.range_.dummies[ids[i]]
	return {"id": ids[i], "at": d.at, "wounds": play.combat.wounds[ids[i]]}


func _alone() -> void:
	me.put(Vector3(-252.5, 3.8, -3))
	cmd.slot = Arms.Slot.HAND_A
	cmd.buttons = Cmd.B.AIM
	await _steps(60)
	var d := _dummy(0)
	_aim((d.at as Vector3) + Vector3.UP * 1.32)
	await _steps(3)
	_hits.clear()
	var before: int = me.arms.carried[1].mag
	cmd.hands = Cmd.H.FIRE
	var n := 0
	while _hits.is_empty() and n < 12:
		await get_tree().physics_frame
		n += 1
	cmd.hands = 0
	check(n <= 3 and _hits.size() == 1 and int(_hits[0][0]) == int(d.id), "a shot at a dummy 10 m away hits it within %d steps" % n)
	check(int(me.arms.carried[1].mag) == before - 1, "one round less")
	check((d.wounds as Object).health < 70.0, "it is worse off (%.0f left)" % (d.wounds as Object).health)
	for i in 4:
		if play.combat.is_down(int(d.id)):
			break
		await _pull()
		await _steps(12)
	check(play.combat.is_down(int(d.id)), "a few more and it is down")
	await _until(func() -> bool: return int(_events.back) > 0, 6.0)
	check(not play.combat.is_down(int(d.id)) and (d.wounds as Object).health == 100.0, "it gets up again")

	cmd.slot = Arms.Slot.LONG_A
	await _steps(70)
	for t: Array in [[2, true, "drywall"], [4, true, "a car door"], [6, false, "12 mm of steel"]]:
		d = _dummy(t[0])
		_hits.clear()
		me.put(Vector3(-252.5, 3.8, (d.at as Vector3).z))
		_aim((d.at as Vector3) + Vector3.UP * 1.25)
		await _steps(20)
		_aim((d.at as Vector3) + Vector3.UP * 1.25)
		for i in 3:
			await _pull()
			await _steps(25)
		await _steps(20)
		check(_hits.is_empty() != bool(t[1]), "behind %s: %s" % [t[2], "still hit" if t[1] else "safe"])
	# The world itself: the deck is wood, and the ray's face number says so.
	var hit: Dictionary = play.combat._wall(Vector3(-255, 6, 0), Vector3(-255, 2, 0))
	check(not hit.is_empty() and hit.material == "wood", "the pier is made of wood (%s)" % hit.get("material"))
	hit = play.combat._wall(Vector3(-255, 5, 20), Vector3(-255, -5, 20))
	check(hit.get("material") == "water", "and the bay of water")

	# Something on the ground. The pier may have some left from another day.
	var lay: int = play.combat.drops.size()
	cmd.buttons = 0
	cmd.hands = Cmd.H.DROP
	await _steps(2)
	cmd.hands = 0
	await _steps(4)
	check(play.combat.drops.size() == lay + 1 and me.arms.has("foundry_15") == 0, "a gun can be put down")
	check(me.prompt() == "TAKE FOUNDRY 15", "and lies there")
	cmd.slot = 0
	cmd.buttons = Cmd.B.USE
	await _steps(2)
	cmd.buttons = 0
	await _steps(2)
	check(play.combat.drops.size() == lay and me.arms.has("foundry_15") > 0, "and be taken again")
	var got := false
	for i in 40:
		got = got or play.guns.sound.ready_()
		await _steps(5)
	check(got, "the sounds are made")


## Knocked over, tripped, dropped from a height.
func _hard() -> void:
	var id := Players.id_of(1)
	var w: Object = play.combat.wounds[id]
	cmd = Cmd.new()
	me.put(Vector3(-262, 3.8, 0))
	await _steps(30)
	w.mend()
	play.combat._land(id, id, 1, me.at() + Vector3.UP, 30.0, true, false)
	await _steps(2)
	check(me.mode == Body.Mode.GROUND, "one bullet doesn't throw anyone over")
	for i in 5:
		play.combat._land(id, id, 1, me.at() + Vector3.UP, 13.0, true, false)
	await _steps(3)
	check(me.mode == Body.Mode.DOWN and w.health > 0.0, "a load of buckshot does, alive (%.0f left)" % w.health)
	var p: Node3D = play.people.own()
	await _steps(10)
	check(p.doll != null, "and the body on screen falls by itself")
	var n := 0
	while me.mode != Body.Mode.GROUND and n < 400:
		await get_tree().physics_frame
		n += 1
	check(n > 90 and n < 220 and me.stance == Body.Stance.STAND, "up again after %.1f s" % (n / 60.0))
	w.mend()
	cmd.move = Vector2(0, 1)
	cmd.buttons = Cmd.B.SPRINT
	me.stamina = 1.0
	await _steps(50)
	var from := me.at()
	play.combat._land(id, id, 5, from + Vector3.UP * 0.5, 14.0, true, false)
	await _steps(2)
	check(me.mode == Body.Mode.DOWN, "a leg shot trips a runner")
	cmd = Cmd.new()
	await _steps(60)
	var far := Vector2(me.at().x - from.x, me.at().z - from.z).length()
	check(far > 1.0 and far < 5.5, "who slides on for %.1f m" % far)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 6.0)
	for t: Array in [[3.0, 0.0, 0.0], [7.0, 5.0, 60.0], [16.0, 100.0, 200.0]]:
		w.mend()
		me.put(Vector3(-262, 3.74 + float(t[0]), 0))
		await _steps(5)
		await _until(func() -> bool: return me.is_on_floor(), 4.0)
		await _steps(3)
		var lost: float = 100.0 - w.health
		check(lost >= float(t[1]) and lost <= float(t[2]), "a fall of %.0f m costs %.0f" % [t[0], lost])
	check(play.combat.is_down(id), "the last one was too far")
	await _until(func() -> bool: return not play.combat.is_down(id), 8.0)
	w.mend()
	await _steps(30)


func _together() -> void:
	check(Game.host() == OK, "hosted")
	# Back and forth across the pier, 16 m in front of the guest.
	var lap := func() -> Vector3:
		return Vector3(-270, 3.8, 0)
	me.put(lap.call())
	cmd = Cmd.new()
	cmd.move = Vector2(0, 1)
	cmd.buttons = Cmd.B.SPRINT
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/shootout_test.tscn", "--", "guest"])
	var t0 := Time.get_ticks_msec()
	_hits.clear()
	var before: int = _events.shot
	var w: Object = play.combat.wounds[Players.id_of(1)]
	var fell := false
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().physics_frame
		me.stamina = 1.0
		if FileAccess.file_exists(GO):
			fell = fell or me.mode == Body.Mode.DOWN
		else:
			w.mend()                   # the first part is about hitting, not about going down
		var z := me.at().z
		cmd.yaw = 0.0 if z > 8.0 else (PI if z < -8.0 else cmd.yaw)
	await get_tree().create_timer(0.3).timeout
	var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if not o is Dictionary:
		check(false, "the guest reports back")
		OS.kill(pid)
		return
	note("guest: %s" % JSON.stringify(o))
	var on_me := _hits.filter(func(h: Array) -> bool: return int(h[0]) == Players.id_of(1) and int(h[3]) == Players.id_of(2)).size()
	check(int(o.guessed) >= 8, "the guest saw itself hit a runner (%d of %d shots)" % [o.guessed, o.shots])
	check(float(o.rtt) > 0.14, "at %.0f ms round trip" % (float(o.rtt) * 1000.0))
	check(int(o.agreed) >= int(o.guessed) * 0.9, "and the host agreed with %d of %d" % [o.agreed, o.guessed])
	check(on_me >= int(o.agreed), "the host took %d hits" % on_me)
	check(int(o.quickest) <= 1, "the mark was there on the frame of the shot (%d)" % o.quickest)
	check(_events.shot - before >= int(o.shots) - 1, "every shot was heard here")
	var theirs: Body = play.players.bodies.get(2)
	check(theirs != null and theirs.arms.key() == int(String(o.key)), "both count the same rounds")
	check(fell and bool(o.down), "and enough of it puts the host down, on both screens")
	check(int(o.corrections) <= 6, "hardly any corrections (%d)" % o.corrections)
	await _until(func() -> bool: return not OS.is_process_running(pid), 8.0)
	if OS.is_process_running(pid):
		OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	_begin()
	var players: Players = play.players
	await _until(func() -> bool: return Streamer.running() and players._stands(me) and Net.clock.synced, 15.0)
	await get_tree().create_timer(1.5).timeout
	players.corrections = 0
	var host := Players.id_of(1)
	cmd.slot = Arms.Slot.HAND_A
	cmd.buttons = Cmd.B.AIM
	await _steps(50)
	_hits.clear()
	var shots := 0
	var quickest := 99
	var first_down := false
	var go := false
	for i in 1400:
		await get_tree().physics_frame
		if i == 700:
			FileAccess.open(GO, FileAccess.WRITE).close()
			go = true
		first_down = first_down or (go and play.combat.is_down(host))
		if first_down or shots >= 70:
			break
		if not Game.people.has(host):
			continue
		var p := Game.people.position(host, players.view_tick())
		var at := Vector3(p[0], p[1] + 1.3, p[2])
		# A little ahead: the bullet takes its time too.
		_aim(at + Game.people.velocity(host) * at.distance_to(me.barrel()) / 350.0)
		if me.arms.loading > 0.0:
			cmd.hands = 0
			continue
		if i % 14 == 0:
			var n0: int = me.arms.count
			var h0 := _hits.size()
			cmd.hands = Cmd.H.FIRE
			for k in 3:
				await get_tree().physics_frame
				if me.arms.count != n0:
					shots += 1
					for f in 4:
						if _hits.size() > h0:
							quickest = mini(quickest, f)
							break
						await get_tree().physics_frame
					break
		else:
			cmd.hands = 0
	cmd = Cmd.new()
	cmd.slot = Arms.Slot.HAND_A
	await get_tree().create_timer(1.2).timeout
	var guessed := _hits.filter(func(h: Array) -> bool: return int(h[0]) == host and not bool(h[6])).size()
	var agreed := _hits.filter(func(h: Array) -> bool: return int(h[0]) == host and bool(h[6]) and int(h[3]) == Players.id_of(Net.my_peer())).size()
	var out := {"shots": shots, "guessed": guessed, "agreed": agreed, "quickest": quickest, "rtt": Net.clock.rtt, "down": first_down, "key": str(me.arms.key()), "corrections": players.corrections}
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(1.5).timeout
	get_tree().quit()


func _scene() -> String:
	var s := get_tree().current_scene
	return String(s.name) if s != null else ""


func _until(what: Callable, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await get_tree().process_frame
