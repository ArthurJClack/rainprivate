extends "res://tools/tests/test_base.gd"
## Shops and what guards them (src/crime/store_security.gd), on the waterfront: a full quiet run on each tier leaves no tape
## and no alarm, a recorder one forgot leaves a sighting, a watched alarm brings the police in its time; drills, charges, the
## code and where one gets it, looking around, shoplifting, guards, and a guest who sees it too. `-- only <part ...>`.

const Baker := preload("res://src/bake/baker.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Burglary := preload("res://src/interiors/burglary.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Pockets := preload("res://src/crime/pockets.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Rows := preload("res://tools/tests/interiors_test.gd")
const Gear := preload("res://src/vehicles/security/gear.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/store.json"
const M := Residents.M
const A := Burglary.A

var play: Node
var inside: Interiors
var burg: Burglary
var vault: Vault
var folk: Residents
var me: Body
var cmd := Cmd.new()
var notes: Array = []
var lines: Array = []
var found: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	inside = play.interiors
	burg = play.burglary
	vault = play.vault
	folk = play.residents
	me = play.players.mine()


func _map() -> String:
	return "waterfront"


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play(_map())
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.doors, Game.state.burgled]:
		d.clear()
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	for from: Signal in [vault.noted, burg.noted]:
		from.connect(func(t: String) -> void:
			notes.append(t)
			note("told: " + t))
	play.minds.said.connect(func(_id: int, text: String, _s: float) -> void: lines.append(text))
	Events.store_found.connect(func(shop: String, traces: Array, on_tape: bool) -> void: found.append([shop, traces, on_tape]))
	var parts := OS.get_cmdline_user_args().slice(1)
	play.dye.luck = 0.0                # jeweler_test.gd is about those
	for p: Array in _parts():
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	note("vault %.3f ms a frame now, %.3f at most; cameras %.3f, %.3f" % [Cost.avg(&"vault"), Cost.peak(&"vault"), Cost.avg(&"cameras"), Cost.peak(&"cameras")])
	_cheap()
	Game.to_menu()
	await get_tree().process_frame
	done(_title())


func _title() -> String:
	return "STORE"


func _cheap() -> void:
	check(Cost.avg(&"vault") < 0.15, "cheap enough")


func _parts() -> Array:
	return [["rules", _rules], ["quiet", _quiet], ["tape", _tape], ["watched", _watched], ["loud", _loud], ["looks", _looks], ["code", _code], ["shelves", _shelves], ["guard", _guard], ["guest", _guest_sees]]


# ------------------------------------------------------------------------------------------------------------------- help
## A shop of that tier with a back door and a camera, the k-th.
func _shop(tier: int, k: int = 0, camera: bool = true) -> Vault.Place:
	return vault.all.filter(func(p: Vault.Place) -> bool: return p.tier == tier and not p.room.of.is_empty() and not p.room.back.is_empty() and (not p.room.camera.is_empty() or not camera))[k]


func _hour(h: float) -> void:
	Clock.game_s = floorf(Clock.game_s / Days.DAY) * Days.DAY + h * Days.H


## Nobody in there any more, or only somebody behind the counter; and nobody comes back from last time.
func _staff(p: Vault.Place, at_work: bool, who: int = 5) -> Residents.Life:
	for l in folk.lives:
		if l.away != "":                   # ill, or locked up in there
			continue
		if not l.plan.is_empty() and l.plan[l.k].place == p.room.door or not l.nook.is_empty() and int(l.nook[0]) == p.room.door:
			_send(l, -1, Days.Act.HOME)
	if folk._in.has(p.room.door):
		folk._news[p.room.door] = Clock.tick_count - Residents.CLOSES
	if not at_work:
		return null
	var one := folk.lives[who]
	_send(one, p.room.door, Days.Act.WORK)
	return one


func _send(l: Residents.Life, door: int, act: int) -> void:
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	l.pose = 0
	var s := Days.Step.new()
	s.act = act
	s.place = door if door >= 0 else l.one.home if l.one.home != l.plan[l.k].place else folk.lives[9].one.home
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	var then := Days.Step.new()
	then.act = Days.Act.HOME
	then.place = l.one.home
	then.at = s.until
	then.until = s.until + Days.DAY
	l.plan = [s, then] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)


func _put(at: Vector3) -> void:
	me.put(at + Vector3.UP * 0.1)
	cmd.move = Vector2.ZERO
	await _wait(0.4)


func _face(at: Vector3) -> void:
	var to := at - (me.at() + Vector3.UP * 1.6)
	cmd.yaw = atan2(-to.x, -to.z)
	cmd.aim_yaw = cmd.yaw
	cmd.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	cmd.aim_pitch = cmd.pitch
	await _wait(0.4)


func _tap() -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(0.1)
	cmd.buttons = 0
	await _wait(0.1)


## Outside its back door, the room loaded, everybody gone.
func _behind(p: Vault.Place) -> void:
	var out := p.room.spot([p.room.back[0], p.room.back[2] - 0.75])
	me.put(out + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(p, false)
	play.police.amnesty()
	notes.clear()
	found.clear()
	await _wait(0.6)
	_face(play.doors.handle(p.room.rear))
	await _wait(0.2)


## The button down, and up again when the needle is there. off: that far beside it.
func _turn(off: float = 0.0) -> void:
	Input.action_press(&"p_use")
	cmd.buttons = Cmd.B.USE
	await _until(func() -> bool: return not vault.mine.is_empty(), 2.0)
	if vault.mine.is_empty():
		Input.action_release(&"p_use")
		cmd.buttons = 0
		return
	var to := clampf(float(vault.mine.mid) + off, 0.02, 0.98)
	await _until(func() -> bool: return vault.mine.is_empty() or float(vault.mine.t) > 0.3 and absf(Pockets.needle(float(vault.mine.t), float(vault.mine.s)) - to) < 0.03, 8.0)
	Input.action_release(&"p_use")
	cmd.buttons = 0
	await _wait(0.25)


func _pick(p: Vault.Place) -> bool:
	await _face(play.doors.handle(p.room.rear))
	for i in int(p.row.pins) * 2:
		if play.doors.locked(p.room.rear):
			await _turn()
	return not play.doors.locked(p.room.rear)


## In through the back and along the hall on foot.
func _walk_in(p: Vault.Place) -> void:
	var goal := p.room.spot([p.room.back[0], float(p.room.back[1]) + 0.7])
	await _face(goal + Vector3.UP * 1.6)
	cmd.move = Vector2(0, 1)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 24000 and Vector2(me.at().x - goal.x, me.at().z - goal.z).length() > 0.5:
		var to := goal - me.at()
		cmd.yaw = atan2(-to.x, -to.z)
		cmd.aim_yaw = cmd.yaw
		await get_tree().process_frame
	cmd.move = Vector2.ZERO
	await _wait(0.3)


func _stand_by(p: Vault.Place, at: Vector3, far: float = 0.85) -> void:
	await _put(_beside(p, Vector3(at.x, p.room.at.y, at.z), far))
	await _face(at)


## Somewhere free to stand by a thing; in the back room if that is where it is.
func _beside(p: Vault.Place, at: Vector3, far: float) -> Vector3:
	var r := p.room
	var gg := Rows.grid(r.row, 0.33)
	var way := Basis(Vector3.UP, -r.yaw)
	var there := (way * (at - r.at)).z < float(r.row.back_at)
	for d: float in [far, far + 0.15, far - 0.15, far + 0.3]:
		for a in 24:
			var q := at + Basis(Vector3.UP, a * TAU / 24.0) * Vector3(0, 0, d)
			var l := way * (q - r.at)
			var c := Vector2i(int((l.x + float(r.row.size[0]) * 0.5) / Rows.S), int(-l.z / Rows.S))
			if c.x >= 0 and c.y >= 0 and c.x < int(gg[1]) and c.y < int(gg[2]) and gg[0][c.y * int(gg[1]) + c.x] == 0 and (l.z < float(r.row.back_at)) == there:
				return q
	return at


func _morning(p: Vault.Place) -> void:
	await _put(p.room.spot([0.0, 14.0]))
	p.due = Clock.game_s
	await _until(func() -> bool: return p.trace.is_empty(), 5.0)
	await _wait(0.5)


func _known() -> Array:
	return play.police.cases().map(func(c: Object) -> Array: return [c.what, (c.desc as Dictionary).size()])


# ------------------------------------------------------------------------------------------------------------------ parts
func _rules() -> void:
	var tiers := [0, 0, 0]
	for p in vault.all:
		tiers[p.tier] += 1
	check(tiers[0] > 20 and tiers[1] > 20 and tiers[2] > 5, "%d shops, low, medium, high: %s" % [vault.all.size(), tiers])
	var p := _shop(2)
	check(vault.code(p).length() == 4 and vault.code(p) == Rules.code(p.id, p.tier, 0) and vault.code(p) != Rules.code(p.id, p.tier, 1), "its code stays the same until they change it")
	var by := func(_day: int) -> Array: return [9.0, 17.0]
	var now := Rules.bank(p.id, 20.0 * 86400.0)
	check(Rules.takings(p.id, 2, now + 3600.0, 0.0, by) < Rules.takings(p.id, 2, now + 2.0 * 86400.0, 0.0, by), "the safe fills up between two trips to the bank")
	check(Rules.takings(p.id, 2, now + 2.0 * 86400.0, now + 2.0 * 86400.0 - 1.0, by) == 0, "and is empty once it was emptied")
	check(vault.all.all(func(q: Vault.Place) -> bool: return is_equal_approx(q.tier, vault.all[q.i].tier) and vault.holdup.stores[q.i].room == q.room), "numbered like the registers")


## The whole thing, on foot and by hand.
func _quiet() -> void:
	for tier in 3:
		var p := _shop(tier)
		note("%s, tier %d, %s" % [p.room.of.name, tier, p.id])
		_hour(3.0)
		for l: Residents.Life in folk.lives:         # nobody on their way home past the back door
			if l.at.distance_to(p.room.at) < 120.0:
				folk.send_away(l, "hospital", Clock.game_s + 3.0 * 3600.0)
		await _behind(p)
		check(play.doors.locked(p.room.rear) and me.choices().any(func(c: Dictionary) -> bool: return String(c.text).contains("PINS")), "%s: the back door is locked (%s)" % [p.safe_row.name, me.choices().map(func(c: Dictionary) -> String: return c.text)])
		if tier == 2:
			var w := vault.wires_at(p)
			await _put(Vector3(w.x, play.doors.handle(p.room.rear).y - 0.9, w.z) + Basis(Vector3.UP, p.room.yaw) * Vector3(0, 0, -0.7))
			await _face(w)
			check(me.prompt().contains("WIRES"), "the box outside: \"%s\"" % me.prompt())
			await _tap()
			await _until(func() -> bool: return p.cut, 16.0)
			check(p.cut and p.line > 100.0 and burg.state(p.room).alarm == A.OFF, "is dead, and somebody will look at the line in %.0f s" % p.line)
			await _put(p.room.spot([p.room.back[0], p.room.back[2] - 0.75]))
		check(await _pick(p), "%d pins, and it is open" % int(p.row.pins))
		await _walk_in(p)
		check(p.room.in_back(me.at()) and (Basis(Vector3.UP, -p.room.yaw) * (me.at() - p.room.at)).z > float(p.room.back[1]), "along the hall into the back room (%s)" % [Basis(Vector3.UP, -p.room.yaw) * (me.at() - p.room.at)])
		var s := burg.state(p.room)
		if tier != 2 and vault.alarmed(p.room):
			check(s.alarm == A.COUNTS and s.t > 8.0, "it counts, %.0f s left" % s.t)
			vault.learn(1, p, "code", "THE CODE IS %s" % vault.code(p))
			var at := p.room.spot((p.room.row.panel as Array).slice(0, 3))
			await _stand_by(p, at, 0.7)
			check(me.prompt() in ["TYPE THE CODE", "SWITCH THE ALARM OFF"], "the panel: \"%s\"" % me.prompt())
			await _tap()
			await _until(func() -> bool: return s.alarm == A.OFF, 6.0)
			check(s.alarm == A.OFF, "is satisfied")
		var cam: Cameras.Cam = vault.tapes(p)[0]
		if cam.cloud:
			check(cam.tape.is_empty(), "nothing gets to the cloud over a cut line")
		else:
			await _stand_by(p, cam.box, 0.7)
			check(me.prompt() in ["CLEAR THE TAPE", "UNPLUG THE CAMERA"], "the recorder: \"%s\"" % me.prompt())
			await _tap()
			await _until(func() -> bool: return cam.state == Cameras.St.LOOPED, 12.0)
			check(cam.state == Cameras.St.LOOPED and cam.tape.is_empty(), "has nothing on it")
		await _stand_by(p, vault.safe_at(p), 0.75)
		check(me.prompt().contains(String(p.safe_row.name)) or me.prompt().contains("DIAL"), "the safe: \"%s\"" % me.prompt())
		if tier == 0:
			await _tap()
			await _until(func() -> bool: return p.safe == Vault.S.OPEN, 15.0)
		else:
			for i in int(p.safe_row.dial) * 2:
				if p.safe == Vault.S.SHUT and p.wait <= 0.0 and p.stay <= 0.0:
					await _turn()
			if tier == 2:
				check(p.wait > 60.0, "all four numbers, and the time lock wants %.0f s" % p.wait)
				p.wait = 1.0
				await _until(func() -> bool: return p.stay > 0.0, 3.0)
				await _tap()
				await _wait(0.4)
		check(p.safe == Vault.S.OPEN, "is open")
		var much := vault.sum(p)
		check(much > 0, "with $%d in it" % much)
		await _tap()
		await _wait(0.5)
		var marked := _sacks("marked")
		check(not p.full and _sacks() + marked == much and (marked > 0) == (tier == 2), "which is now in a sack ($%d), $%d of it marked" % [_sacks(), marked])
		_clean()
		await _put(p.room.spot([p.room.back[0], p.room.back[2] - 1.5]))
		check(_known().is_empty(), "nobody has called anybody %s" % [_known()])
		check(p.trace.has("safe"), "but it will be seen: %s" % [p.trace.keys()])
		await _morning(p)
		check(found.size() == 1 and found[0][0] == p.id and found[0][2] == false, "in the morning they find it, with nothing on tape")
		check(_known().all(func(c: Array) -> bool: return c[1] == 0), "and the police have nothing to go by %s" % [_known()])
		check(p.safe == Vault.S.SHUT and (tier == 0 or vault.code(p) != Rules.code(p.id, p.tier, 0) or tier == 1), "the safe is shut again")


func _tape() -> void:
	var p := _shop(1, 1)
	_hour(3.0)
	await _behind(p)
	burg.state(p.room).alarm = A.OFF
	play.doors.picked(p.room.rear)
	await _put(p.room.spot([float(p.room.of.door), -1.2]))
	await _until(func() -> bool: return not (vault.tapes(p)[0] as Cameras.Cam).tape.is_empty(), 5.0)
	check(not (vault.tapes(p)[0] as Cameras.Cam).tape.is_empty(), "the camera has us")
	vault.leave(p, "till")
	await _morning(p)
	check(found.size() == 1 and found[0][2] == true, "a recorder nobody cleared gives us away")
	check(_known().any(func(c: Array) -> bool: return c[0] == "burglary" and c[1] > 0), "the police know what we wore %s" % [_known()])


func _watched() -> void:
	var p := _shop(2, 1)
	_hour(3.0)
	await _behind(p)
	play.doors.picked(p.room.rear)
	await _put(p.room.spot([p.room.back[0], float(p.room.back[2]) + 1.5]))
	var s := burg.state(p.room)
	await _until(func() -> bool: return s.alarm == A.COUNTS, 3.0)
	check(s.alarm == A.COUNTS and s.t > Burglary.COUNT, "from the back it gives us longer (%.0f s)" % s.t)
	s.t = 0.5
	await _until(func() -> bool: return s.alarm == A.SILENT, 3.0)
	check(s.alarm == A.SILENT and _known().is_empty(), "and then nothing is heard at all")
	var least := float(p.row.call[0]) * 0.7
	check(p.call > least and p.call <= float(p.row.call[1]) * 1.5, "somebody calls in %.0f s" % p.call)
	p.call = 1.5
	# Word of the shop before may come in just now. It is close by, so the police take both for one case.
	var told := func() -> bool: return play.police.cases().any(func(c: Object) -> bool: return c.what in ["break_in", "burglary"] and c.at.distance_to(p.room.at) < 140.0)
	await _until(func() -> bool: return p.call < 0.0 and told.call(), 5.0)
	check(told.call(), "the police are told %s" % [_known()])
	# A cheap one only has a bell.
	var cheap: Array = vault.all.filter(func(q: Vault.Place) -> bool: return q.tier == 0 and vault.wired(q))
	p = cheap[0]
	await _behind(p)
	play.doors.picked(p.room.rear)
	await _put(p.room.spot([p.room.back[0], float(p.room.back[2]) + 1.5]))
	s = burg.state(p.room)
	await _until(func() -> bool: return s.alarm == A.COUNTS, 3.0)
	s.t = 0.5
	await _until(func() -> bool: return s.alarm == A.RINGS, 3.0)
	check(s.alarm == A.RINGS and p.call < 0.0, "the cheap one rings, and that is all it does")


func _loud() -> void:
	var p := _shop(1, 2)
	_hour(3.0)
	await _behind(p)
	burg.state(p.room).alarm = A.OFF
	p.since = 0.0
	p.full = true
	await _stand_by(p, vault.safe_at(p), 0.75)
	check(vault.more().is_empty(), "with bare hands there is only the dial")
	play.theft.give(1, "drill")
	play.theft.give(1, "charge")
	await _wait(0.4)
	check(vault.more().size() == 2, "a drill and a charge are two more ways %s" % [vault.more()])
	vault.ask("drill")
	await _wait(0.4)
	check(p.drill >= 0.0, "the drill runs")
	p.bites = 0.05
	await _until(func() -> bool: return p.jam, 2.0)
	check(p.jam and me.prompt() == "FREE THE DRILL", "until it is stuck")
	await _tap()
	await _wait(0.3)
	check(not p.jam, "a tug, and it goes on")
	p.bites = 999.0
	p.drill = 0.97
	await _until(func() -> bool: return p.safe == Vault.S.OPEN, 6.0)
	check(p.safe == Vault.S.OPEN, "through")
	var whole := vault._sum_shut(p)
	# The same, in one bang.
	p.safe = Vault.S.SHUT
	p.trace = {}
	await _wait(0.2)
	vault.ask("charge")
	await _wait(0.3)
	check(p.fuse > 4.0 and me.gear & Gear.CHARGE == 0, "the charge burns %.0f s, and is gone" % p.fuse)
	await _put(p.room.spot([p.room.back[0], float(p.room.back[2]) - 6.0]))
	await _until(func() -> bool: return p.safe == Vault.S.BLOWN, 9.0)
	check(p.safe == Vault.S.BLOWN and me.health > 60.0, "off it goes (health %.0f)" % me.health)
	await _wait(1.0)
	var before := _sacks()
	await _stand_by(p, vault.safe_at(p), 0.75)
	await _tap()
	await _wait(0.4)
	var got := _sacks() - before
	check(got > 0 and got < int(whole * 0.7), "$%d of $%d are left" % [got, whole])
	await _morning(p)


## $ in all the sacks from shops that lie about.
func _sacks(what := "cash") -> int:
	var sum := 0
	for l: RefCounted in play.loads.all.values():
		if String(l.rec.by) == "store":
			for x: Array in l.rec.stacks:
				sum += int(x[1]) if String(x[0]) == what else 0
	return sum


func _clean() -> void:
	for l: RefCounted in play.loads.all.values():
		if String(l.rec.by) == "store":
			play.loads.destroy(l, "test")


func _looks() -> void:
	var p := _shop(2, 2)
	_hour(13.0)
	me.put(p.room.spot([float(p.room.of.door), 2.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(p, true)
	Game.state.stores.vaults.know.clear()
	vault.notes.clear()
	await _until(func() -> bool: return vault.is_open(p), 4.0)
	await _put(p.room.spot([float(p.room.of.door), -1.2]))
	await _wait(0.5)
	check(vault.knows(1, p, "hours"), "inside, one reads the sign on the door")
	var cam: Cameras.Cam = vault.tapes(p)[0]
	await _put(_beside(p, cam.at * Vector3(1, 0, 1) + Vector3(0, p.room.at.y, 0), 3.0))
	await _face(cam.at)
	await _wait(1.2)
	check(vault.knows(1, p, "camera") and (vault.notes[p.id] as Dictionary).has("camera"), "looking up at the camera is enough: %s" % [vault.notes.get(p.id)])
	check(not vault.knows(1, p, "safe"), "but not to know about the safe")
	play.players.mine()
	var app: RefCounted = play.phone.apps.jotter
	var page: Dictionary = app.page("shop", p.id)
	check((app.page("home", null).rows as Array).size() == 1 and (page.rows as Array).size() > 3, "the Jotter has it: %s" % [page.title])


func _code() -> void:
	var p := _shop(1, 3)
	_hour(13.0)
	me.put(p.room.spot([float(p.room.of.door), 2.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	var l := _staff(p, true)
	l.one.traits.brave = 0.2
	await _until(func() -> bool: return vault.is_open(p), 4.0)
	lines.clear()
	l.gesture = Residents.HANDS
	play.minds.said_to.emit(1, l, "threaten")
	check(vault.knows(1, p, "code") and lines.any(func(t: String) -> bool: return t.replace(" ", "").contains(vault.code(p))), "scared, they give it away: %s" % [lines])
	# Or off their fingers.
	Game.state.stores.vaults.know.clear()
	var at := p.room.spot((p.room.row.panel as Array).slice(0, 3))
	await _stand_by(p, at, 1.4)
	vault._opened(p.room.door, false)
	check(vault.knows(1, p, "code"), "or one reads it off their fingers as they lock up")
	# Their keys open the shop.
	var slot: int = folk.folk.staff[p.room.door][0]
	var k := vault.keys_of(slot)
	check((k.get("leaves", []) as Array).has(p.room.rear) and k.place == p, "their keys fit the shop's doors")


func _shelves() -> void:
	var p: Vault.Place = null
	for q in vault.all:
		if q.tier == 1 and q.kind in ["clothes", "tools", "liquor", "photo"] and not q.room.of.is_empty():
			p = q
			break
	_hour(13.0)
	me.put(p.room.spot([float(p.room.of.door), 2.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	var l := _staff(p, true, 7)
	l.one.traits.brave = 0.3
	l.one.traits.honest = 0.9
	play.minds._calls.clear()                   # about the safe we blew up a moment ago
	play.police.amnesty()
	await _until(func() -> bool: return vault.is_open(p) and vault.holdup.stores[p.i].clerk != null, 5.0)
	var list: Array = p.room.row.shelves
	check(list.size() >= 3, "%s: %d places on the shelves" % [p.room.of.name, list.size()])
	Wallet.change(1, 2000, &"test")
	await _stand_by(p, p.room.spot(list[0]), 0.7)
	check(me.prompt().begins_with("TAKE THE"), "\"%s\"" % me.prompt())
	await _tap()
	await _wait(0.3)
	check(vault.basket.size() == 1, "in our hands: %s" % [vault.basket])
	await _stand_by(p, p.room.spot(p.room.row.register), 1.3)
	check(me.prompt().begins_with("PAY"), "at the register: \"%s\"" % me.prompt())
	var had := Wallet.has(1)
	var swag := burg.mine.size()
	await _tap()
	await _wait(0.4)
	check(vault.basket.is_empty() and Wallet.has(1) < had and burg.mine.size() == swag + 1, "paid for, and ours")
	# Out of the door with one nobody saw us take, then with one they did.
	for seen: bool in [false, true]:
		notes.clear()
		lines.clear()
		var k := 1 if not seen else 2
		await _stand_by(p, p.room.spot(list[k]), 0.7)
		await _tap()
		await _wait(0.3)
		if vault.basket.is_empty():
			check(false, "took another one (\"%s\")" % me.prompt())
			continue
		var x: Vault.Basket = vault._baskets[1]
		x.list[0][1] = 45
		play.minds._calls.clear()               # whoever is still on the phone about the charge has no hand free
		play.police.amnesty()
		x.eyes = {l: 0.8} if seen else {}
		await _put(p.room.spot([float(p.room.of.door), 2.5]))
		await _wait(0.6)
		if not seen:
			check(notes.has("NOBODY SAW A THING") and _known().is_empty(), "unseen, nobody minds %s" % [notes])
		else:
			check(notes.has("SOMEBODY SAW THAT") and not lines.is_empty(), "seen, they shout: %s" % [lines])
			await _until(func() -> bool: return _known().any(func(c: Array) -> bool: return c[0] == "shoplifting"), 25.0)      # somebody may still be on the phone about the charge
			check(_known().any(func(c: Array) -> bool: return c[0] == "shoplifting"), "and call %s" % [_known()])
	burg.lose(1)
	# Where only staff goes.
	play.police.amnesty()
	lines.clear()
	l = _staff(p, true, 7)
	await _wait(0.5)
	await _put(p.room.spot([p.room.back[0] if not p.room.back.is_empty() else 0.0, float(p.room.row.back_at) - 0.8]))
	l.at = p.room.spot([p.room.back[0] * 0.55, float(p.room.row.back_at) - 0.9])
	folk.halt(l, 2.0, me.at())
	await _until(func() -> bool: return not lines.is_empty(), 5.0)
	check(p.told.has(1) or not lines.is_empty(), "the back is for staff: %s (open %s, at the counter %s, seen %.2f, behind %s, %s away)" % [lines, vault.is_open(p), vault._staff(l, p), play.minds.sees(l, me, false), p.room.behind(me.at()), l.at - me.at()])


func _guard() -> void:
	var p := _shop(2, 3)
	_hour(13.0)
	me.put(p.room.spot([float(p.room.of.door), 2.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(p, true)
	check(p.room.row.has("guard"), "a high one has somewhere for a guard to stand")
	var slots: Array = folk.folk.staff[p.room.door]
	var g: Residents.Life = null
	for s: int in slots:
		if folk.folk.all[s].title == "security guard":
			g = folk.lives[s]
	check(g != null, "and somebody whose job that is (%s)" % [slots.map(func(s: int) -> String: return folk.folk.all[s].title)])
	if g == null:
		return
	_send(g, p.room.door, Days.Act.WORK)
	await _until(func() -> bool: return vault.is_open(p), 5.0)
	await _wait(1.0)
	check(Residents.guards(g) and p.room.holds(g.at), "they stand inside the door")
	lines.clear()
	me.arms.take("harbor_9", 9, 9)
	cmd.slot = me.arms.has("harbor_9")
	await _put(p.room.spot([float(p.room.of.door), -1.4]))
	await _until(func() -> bool: return p.told.has(1), 4.0)
	check(p.told.has(1) and not lines.is_empty(), "who doesn't like a gun in here: %s (open %s, mode %d, seen %.2f, armed %s)" % [lines, vault.is_open(p), g.mode, play.minds.sees(g, me, false), me.arms.armed()])
	await _until(func() -> bool: return g.mode == M.BODY, 9.0)
	check(g.mode == M.BODY, "and draws their own if it stays out")
	cmd.slot = 0
	await _put(p.room.spot([float(p.room.of.door), 40.0]))
	await _wait(1.0)
	me.health = 100.0
	play.police.amnesty()


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	_hour(3.0)
	var p := _shop(1, 4)
	await _behind(p)
	burg.state(p.room).alarm = A.OFF
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/store_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	b.put(_beside(p, vault.safe_at(p) * Vector3(1, 0, 1) + Vector3(0, p.room.at.y, 0), 0.75) + Vector3.UP * 0.1)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 70.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(x.shop == p.id and int(x.got) == 3 and p.safe == Vault.S.OPEN, "the guest turns the dial, and the safe opens for everybody")
	check(bool(x.open) and bool(x.empty), "and sees it empty once it is")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	var x := {"shop": "", "got": 0, "open": false, "empty": false}
	await _until(func() -> bool: return inside.at(me.at()) != null, 30.0)
	await _wait(1.5)
	var r := inside.at(me.at())
	if r != null:
		var p: Vault.Place = vault.of_room[r]
		x.shop = p.id
		await _face(vault.safe_at(p))
		for i in 9:
			if p.safe == Vault.S.SHUT:
				await _turn()
				await _wait(0.5)
				x.got = maxi(int(x.got), p.got if p.safe == Vault.S.SHUT else 3)
		x.open = p.safe == Vault.S.OPEN
		await _tap()
		await _wait(1.0)
		x.empty = not p.full
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()


# ------------------------------------------------------------------------------------------------------------------- waits
func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(f: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0 and not f.call():
		await get_tree().process_frame
