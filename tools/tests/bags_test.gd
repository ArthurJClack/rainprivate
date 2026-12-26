extends "res://tools/tests/test_base.gd"
## Bags (docs/systems/bags.md): what goes in, what it costs to carry, the back and the hands, packing a case, throwing one
## into a pickup and to a friend, money out of a torn one, and two people grabbing the same one.
## `-- only <part ...>` runs just those: data walk back pack car torn many guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Bags := preload("res://src/items/bags.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Memory := preload("res://src/pop/memory.gd")
const Senses := preload("res://src/pop/senses.gd")
const Minds := preload("res://src/pop/minds.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/bags.json"
const AT := Vector3(-226.0, 3.9, 60.0)         # the walk by the water, nothing about

var play: Node
var me: Body
var loads: Loads
var bags: Bags
var cmd := Cmd.new()


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.props.clear()
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	me.put(AT)
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	play.clothes.soiled.clear()        # what the last test left on our clothes
	for l: Loads.Load in bags._all():
		if loads.place(l).distance_to(AT) < 40.0:
			loads.destroy(l, "tidied")
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	for p: Array in [["data", _data], ["walk", _walk], ["back", _back], ["pack", _pack], ["car", _car], ["torn", _torn], ["many", _many], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			cmd = Cmd.new()
			await (p[1] as Callable).call()
	Game.to_menu()
	await get_tree().process_frame
	done("BAGS")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	loads = play.loads
	bags = loads.bags


func _press(button: int, hands: int = 0) -> void:
	cmd.buttons = button
	cmd.hands = hands
	await _wait(0.1)
	cmd.buttons = 0
	cmd.hands = 0
	await _wait(0.15)


func _data() -> void:
	check(Bags.rows.size() == 10, "nine kinds and a jerrycan")
	for k: String in Bags.rows:
		var row: Dictionary = Bags.rows[k]
		if not (Bags.Props.rows.has(row.case) and String(row.grip) in ["back", "one", "two"] and float(row.liters) > float(row.holds)):
			check(false, "%s makes sense" % k)
	check(Bags.room_for("duffel", [], "smokes") == 1 and Bags.room_for("briefcase", [], "smokes") == 0, "a case of smokes goes in a duffel, not in a briefcase")
	check(Bags.room_for("duffel", [["brick", 17, 0]], "brick") == 1, "45 kg and no more")
	check(Bags.room_for("briefcase", [], "cash") > 150_000, "a briefcase holds $%d" % Bags.room_for("briefcase", [], "cash"))
	var loose := float(Bags.goods.geoduck.smell)
	check(Bags.smell("icebox", [["geoduck", 1, 0]]) < loose * 0.4, "a cooler keeps the smell in")
	check(Bags.worst([["cash", 500, 0]]).is_empty() and int(Bags.worst([["smokes", 1, 0], ["pistols", 1, 0]]).level) == 2, "money is no crime, pistols are")


## m/s at a sprint, north along the water.
func _sprint() -> float:
	me.put(AT)
	me.stamina = 1.0
	await _wait(0.3)
	cmd.move = Vector2(0, 1)
	cmd.yaw = 0.0
	cmd.buttons = Cmd.B.SPRINT
	await _wait(1.6)
	var z := me.at().z
	await _wait(1.0)
	var v := absf(me.at().z - z)
	cmd = Cmd.new()
	await _wait(0.6)
	return v


func _walk() -> void:
	var free := await _sprint()
	me.put(AT)
	var l := loads.make("duffel", AT + Vector3(0, 0.1, -0.8), 0.0)
	for k in 3:
		await get_tree().process_frame
	check(play.things.by_id.duffel.slot.has(l.n), "a bag is drawn the moment it is there")
	check(bags.put_in(l, "brick", 12) == 12, "30 kg of stones")
	await _wait(0.6)
	cmd.yaw = 0.0
	check(me.prompt() == "PICK UP DUFFEL BAG", "'%s'" % me.prompt())
	await _press(Cmd.B.USE)
	check(me.holds == l.n + 1, "in the hands")
	check(me.choices().any(func(c: Dictionary) -> bool: return c.act == "sling"), "it can go on the back")
	await _press(0, Cmd.H.SLING)
	check(me.holds == 0 and me.slung == l.n + 1, "and there it is")
	var slow := await _sprint()
	var want := 1.0 - float(Bags.rows.duffel.slow) * (30.0 + float(Bags.Props.rows.duffel.mass)) / 10.0
	check(absf(slow / free - want) < 0.04, "it slows a sprint to %.2f of %.1f m/s (%.2f by the data)" % [slow / free, free, want])
	check(play.props.place(l.n).origin.distance_to(me.at() + Vector3.UP * 1.1) < 0.6, "it came along")
	check(Minds.worn(Players.id_of(1)).get("bag", "") == "a duffel bag" and Memory.words(Senses.made_out(Minds.worn(Players.id_of(1)), 0.5)).ends_with("with a duffel bag"), "'%s'" % Memory.words(Senses.made_out(Minds.worn(Players.id_of(1)), 0.5)))
	# Into the bay with it.
	me.put(Vector3(-262.0, -1.2, 60.0))
	await _wait(2.5)
	check(me.mode == Body.Mode.SWIM and me.at().y < Body.FLOAT - 0.5, "it pulls us under (%.2f)" % me.at().y)
	await _press(0, Cmd.H.SLING)
	await _wait(0.2)
	check(me.slung == 0 and me.holds == 0, "off with it")
	cmd.buttons = Cmd.B.JUMP
	await _until(func() -> bool: return me.at().y > Body.FLOAT + me.water() - 0.25, 6.0)
	cmd.buttons = 0
	check(me.at().y > Body.FLOAT + me.water() - 0.25, "and up again (%.2f, %s, breath %.2f, at %s)" % [me.at().y, Body.Mode.keys()[me.mode], me.breath, me.at()])
	loads.destroy(l, "tidied")
	me.breath = 1.0
	me.put(AT)
	await _wait(0.5)


func _back() -> void:
	me.arms.take("harbor_9", 10, 20)
	me.arms.take("wasp", 10, 20)
	var l := loads.make("gymbag", AT + Vector3(0, 0.1, -0.8), 0.0)
	await _wait(0.6)
	await _press(Cmd.B.USE)
	check(me.holds == l.n + 1 and not me.arms_full(), "a gym bag hangs at the side")
	cmd.slot = me.arms.has("harbor_9")
	cmd.buttons = Cmd.B.AIM
	await _wait(1.0)
	check(me.aiming and me.arms.gun() == "harbor_9", "a pistol goes with it")
	cmd.slot = me.arms.has("wasp")
	await _wait(1.0)
	check(not me.aiming and me.arms.gun() != "wasp", "a long gun doesn't")
	cmd = Cmd.new()
	await _press(Cmd.B.USE)
	check(me.holds == 0, "down again")
	loads.destroy(l, "tidied")
	var p := loads.make("backpack", AT + Vector3(0, 0.1, -0.8), 0.0)
	await _wait(0.6)
	await _press(Cmd.B.USE)
	await _press(0, Cmd.H.SLING)
	check(me.slung == p.n + 1, "a backpack on")
	me.fall(Vector3.ZERO, 0.6)
	await _wait(0.4)
	check(me.slung == p.n + 1, "it stays on when we trip")
	me.rise()
	loads.destroy(p, "tidied")
	await _wait(0.4)
	check(me.slung == 0, "gone from the back when it is gone")


func _pack() -> void:
	var l := loads.make("duffel", AT + Vector3(0, 0.1, -0.9), 0.0)
	var c := loads.make("smokes", AT + Vector3(0.9, 0.1, 0.0), 0.0)
	await _wait(0.6)
	cmd.yaw = -PI * 0.5
	cmd.aim_yaw = cmd.yaw
	await _wait(0.1)
	check(me.prompt() == "PICK UP CASE OF SMOKES", "we get what we look at (%s)" % me.prompt())
	await _press(Cmd.B.USE)
	check(me.holds == c.n + 1, "a case in the arms")
	check(me.prompt() == "PUT IN THE DUFFEL BAG", "'%s'" % me.prompt())
	await _press(Cmd.B.USE)
	check(me.holds == 0 and int(c.rec.bag) == l.id and play.props.broken(c.n) and absf(play.props.weight(l.n + 1) - 14.6) < 0.01, "packed: %.1f kg" % play.props.weight(l.n + 1))
	cmd.yaw = 0.0
	cmd.aim_yaw = 0.0
	await _wait(0.1)
	await _press(Cmd.B.USE)
	check(me.holds == l.n + 1 and bags.inside(me.holds) == "TAKE OUT CASE OF SMOKES", "'%s'" % bags.inside(me.holds))
	await _press(0, Cmd.H.RELOAD)
	check(me.holds == c.n + 1 and int(c.rec.bag) == 0 and (l.rec.stacks as Array).is_empty(), "and out again")
	await _press(Cmd.B.USE)
	loads.destroy(c, "tidied")
	loads.destroy(l, "tidied")
	await _wait(0.3)


func _car() -> void:
	var model := ""
	for m: String in Cars.Models.rows:
		if (Cars.Models.rows[m].shape as Dictionary).has("bed"):
			model = m
			break
	var r: Cars.Row = play.cars.add(model, 0, AT + Vector3(0, 0.3, -6.0), 0.0)
	await _wait(2.5)
	var back: Dictionary = Cars.Models.row(model).shape
	var had := r.q.get_euler().x
	var l := loads.make("duffel", AT + Vector3(0, 0.1, -0.8), 0.0)
	bags.put_in(l, "brick", 14)
	await _wait(0.5)
	me.put(r.xf() * Vector3(0, -float(back.ride) + 0.1, float(back.back) + 2.2))
	play.props.lay(l.n, me.at() + Vector3(0, 0.9, -0.5), 0.0, me)
	cmd.yaw = 0.0
	cmd.aim_yaw = 0.0
	cmd.aim_pitch = 0.35
	await _wait(0.6)
	await _press(0, Cmd.H.FIRE)
	await _until(func() -> bool: return int(l.rec.car) == r.id, 3.0)
	check(int(l.rec.car) == r.id, "thrown into the bed (it is at %s, the car at %s)" % [play.props.place(l.n).origin, r.at])
	await _wait(2.0)
	check(r.car != null and r.car.cargo_kg > 36.0, "the car carries %.1f kg" % (r.car.cargo_kg if r.car != null else 0.0))
	check(rad_to_deg(r.q.get_euler().x - had) > 0.02, "and sits lower at the back (%.3f degrees)" % rad_to_deg(r.q.get_euler().x - had))
	me.put(r.xf() * (Loads.behind(model) + Vector3(0, 0.1, 0.2)))
	await _wait(0.5)
	check(me.prompt() == "TAKE OUT DUFFEL BAG", "'%s'" % me.prompt())
	await _press(Cmd.B.USE)
	check(me.holds == l.n + 1 and int(l.rec.car) == 0, "out of there again")
	cmd = Cmd.new()
	loads.destroy(l, "tidied")
	# Through a window.
	var s: Dictionary = Cars.Models.seats(model)[1]
	var b := loads.make("backpack", AT + Vector3(4, 0.1, 0), 0.0)
	r.windows |= 2
	me.put(r.xf() * Vector3(float(s.side) * 2.6, -float(back.ride) + 0.1, (s.at as Vector3).z))
	play.props.lay(b.n, me.at() + Vector3(0, 0.9, 0), 0.0, me)
	cmd.yaw = float(s.side) * PI * 0.5
	cmd.aim_yaw = cmd.yaw
	cmd.aim_pitch = 0.1
	await _wait(0.6)
	r.windows |= 2
	await _press(0, Cmd.H.FIRE)
	await _until(func() -> bool: return int(b.rec.car) == r.id, 2.0)
	check(int(b.rec.car) == r.id, "and one through the window")
	cmd = Cmd.new()
	loads.destroy(b, "tidied")
	play.cars.remove(r.id)
	me.put(AT)
	await _wait(0.4)


func _torn() -> void:
	var l := loads.make("sack", AT + Vector3(0, 0.1, -3.0), 0.0)
	bags.put_in(l, "cash", 1000)
	await _wait(1.0)
	var fell: Array = []
	var hear := func(_at: Vector3, sum: int) -> void: fell.append(sum)
	bags.torn.connect(hear)
	play.props.blow(play.props.middle(l.n + 1), Vector3(0, 0, -2.0), 480.0)
	check(fell == [60] and Bags.count(l.rec.stacks, "cash") == 940, "a bullet costs us $%s" % [fell])
	bags.torn.disconnect(hear)
	var had := Wallet.has(1)
	me.put(play.props.place(l.n).origin + Vector3(0, 0.1, 0.8))
	await _wait(0.5)
	await _press(Cmd.B.USE)
	check(me.holds == l.n + 1, "the rest is ours")
	await _press(0, Cmd.H.RELOAD)
	check(Wallet.has(1) == had + 940 and not loads.all.has(l.id), "in the pocket: $%d" % (Wallet.has(1) - had))
	me.put(AT)


func _many() -> void:
	var list: Array = []
	for k: String in Bags.rows:
		for n in 22:
			var l := loads.make(k, AT + Vector3(-3.0 + (list.size() % 14) * 0.9, 0.1, -20.0 - list.size() / 14 * 1.1), 0.0)
			if l != null:
				list.append(l)
	await _wait(4.0)
	var sum := 0.0
	var t0 := Time.get_ticks_usec()
	for n in 200:
		bags._tick(Clock.DT)
	sum = (Time.get_ticks_usec() - t0) / 200_000.0
	var awake := play.props.live.values().filter(func(x: Object) -> bool: return not x.still).size() as int
	check(list.size() > 180 and sum < 0.1, "%d bags cost %.4f ms a tick, %d still moving" % [list.size(), sum, awake])
	for l: Loads.Load in list:
		loads.destroy(l, "tidied")
	await _wait(0.5)


func _guest_sees() -> void:
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/bags_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2) and Net.is_ready(2), 45.0)
	if not play.players.bodies.has(2):
		check(false, "the guest gets in")
		OS.kill(pid)
		return
	var b: Body = play.players.bodies[2]
	me.put(AT)
	b.put(AT + Vector3(0, 0, -1.8))
	await _wait(3.0)
	var l := loads.make("duffel", AT + Vector3(0, 0.1, -0.9), 0.0)
	bags.put_in(l, "cash", 500)
	await _wait(0.8)
	# Both in one tick.
	cmd.yaw = 0.0
	b.holds = l.n + 1
	me.holds = l.n + 1
	await _wait(0.5)
	check(int(me.holds == l.n + 1) + int(b.holds == l.n + 1) == 1, "two pairs of hands, one bag (we %d, they %d)" % [me.holds, b.holds])
	me.holds = l.n + 1 if b.holds == 0 else 0
	if b.holds != 0:
		b.holds = 0
		await _wait(0.4)
		play.props.lay(l.n, me.at() + Vector3(0, 0.9, -0.5), 0.0, me)
	# To them.
	b.put(AT + Vector3(0, 0, -5.0))
	b.yaw = PI
	cmd.aim_yaw = 0.1                  # not even straight at them
	await _wait(1.0)
	await _press(0, Cmd.H.FIRE)
	await _until(func() -> bool: return b.holds == l.n + 1, 3.0)
	check(b.holds == l.n + 1, "tossed over, and caught (it is at %s, they at %s, facing %.1f)" % [play.props.place(l.n).origin, b.at(), b.yaw])
	var had := Wallet.has(2)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 20.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(x.says == "POCKET $500", "they see what is in it")
	check(absf(float(x.kg) - 1.625) < 0.01, "and feel the weight")
	check(Wallet.has(2) == had + 500, "and pocket it")


func _guest() -> void:
	Net.sim_lag = 0.06
	Net.sim_loss = 0.02
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	cmd.yaw = PI
	cmd.aim_yaw = PI
	await _until(func() -> bool: return me.holds != 0 and bags.kind_of(me.holds - 1) == "duffel" and me.at().z < AT.z - 4.0, 40.0)
	await _wait(0.8)
	var x := {"says": bags.inside(me.holds), "kg": play.props.weight(me.holds)}
	await _press(0, Cmd.H.RELOAD)
	await _wait(0.6)
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(15.0).timeout
	get_tree().quit()


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	var p0 := Clock.play_s
	while not bool(ok.call()) and _left(t0, p0, s):
		await get_tree().process_frame


## Seconds of the game, not of the wall: on a busy machine the game runs slower, and so does what we wait for.
func _left(t0: int, p0: float, s: float) -> bool:
	var wall := (Time.get_ticks_msec() - t0) / 1000.0
	return wall < s or (Clock.play_s - p0 < s and Clock.play_s != p0 and wall < s * 4.0)
