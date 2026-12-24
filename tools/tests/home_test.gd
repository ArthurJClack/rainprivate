extends "res://tools/tests/test_base.gd"
## The safehouse (docs/systems/safehouse.md): one starts in it, rests, keeps guns and cash. And what keeps the world tidy:
## tow trucks and curbs that fill up again, and the State Patrol's car at the on-ramp.
## `-- only <part ...>` runs just those: start locker bed tow post.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Players := preload("res://src/actors/players.gd")
const Safehouse := preload("res://src/home/safehouse.gd")
const Tow := preload("res://src/vehicles/tow.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Police := preload("res://src/police/police.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Days := preload("res://src/pop/days.gd")
const S := Police.S

var play: Node
var me: Body
var home: Safehouse
var cmd := Cmd.new()
var notes: Array = []


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.police.clear()
	Game.state.lockers.clear()
	Game.state.cash.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 8.0)
	play = get_tree().current_scene
	me = play.players.mine()
	home = play.home
	play.players.read_input = func() -> Cmd: return cmd
	home.noted.connect(func(what: String, sum: int) -> void: notes.append([what, sum]))
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	for p: Array in [["start", _start], ["locker", _locker], ["bed", _bed], ["tow", _tow], ["post", _post]]:
		if parts.is_empty() or parts.has(p[0]):
			await (p[1] as Callable).call()
	Game.to_menu()
	await get_tree().process_frame
	done("HOME")


func _start() -> void:
	check(home != null and home.room.holds(me.at() + Vector3.UP * 0.5), "one starts in the safehouse, at %s" % me.at().round())
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.8)
	check(home.room.holds(me.at() + Vector3.UP * 0.5) and me.is_on_floor(), "and stands on its floor")
	# Out of the door, on foot.
	var out := home.room.spot([1.6, 3.0])
	await _walk(home.room.spot([1.6, -1.2]), 0.3)
	await _walk(out, 0.6)
	check(me.at().distance_to(out) < 1.0, "the door lets one out (%.1f m off)" % me.at().distance_to(out))
	await _walk(home.room.spot([1.6, -1.6]), 0.4)
	check(home.room.holds(me.at() + Vector3.UP * 0.5), "and back in")


func _locker() -> void:
	await _to(home.room.spot([-1.6, -6.9]), home.room.spot(home.room.row.locker))
	for i in range(1, Arms.SLOTS):
		me.arms.carried[i] = {}
	me.arms.take("harbor_9", 7, 21)
	check(home.near(me) == Safehouse.CASH and me.prompt() == "LEAVE YOUR CASH", "empty hands, empty locker: %s" % me.prompt())
	cmd.slot = Arms.Slot.HAND_A
	await _wait(1.0)
	check(me.prompt().begins_with("PUT AWAY"), "a gun in hand: %s" % me.prompt())
	await _press()
	check(me.arms.has("harbor_9") == 0 and (home.mine.guns as Array).size() == 1, "it is in the locker")
	cmd.slot = 0
	await _wait(0.6)
	check(me.prompt().begins_with("TAKE "), "and can be had back: %s" % me.prompt())
	await _press()
	var i := me.arms.has("harbor_9")
	check(i > 0 and int(me.arms.carried[i].mag) == 7 and int(me.arms.carried[i].spare) == 21, "with every round")
	cmd.slot = 0
	await _wait(0.6)
	var had := Wallet.has(1)
	await _press()
	check(Wallet.has(1) == 0 and int(home.mine.cash) == had and had > 0, "cash stays there ($%d)" % had)
	var kept: Dictionary = Game.state.lockers.duplicate(true)
	check(int(kept[Wallet.key_of(1)].cash) == had, "in the save, under our name")
	await _press()
	check(Wallet.has(1) == had and int(home.mine.cash) == 0, "and comes back")


func _bed() -> void:
	await _to(home.room.spot([-3.3, -6.3]), home.room.spot(home.room.row.bed))
	check(me.prompt() == "REST AND SAVE", "the bed: %s" % me.prompt())
	var id := Players.id_of(1)
	play.combat.wounds[id].health = 34.0
	await _wait(0.2)
	notes.clear()
	await _press()
	await _wait(0.2)
	check(me.health > 99.0 and notes.has(["rested", 0]), "well again (%.0f)" % me.health)


func _tow() -> void:
	var tow: Tow = play.tow
	check(tow._want > 100, "%d cars stand at the curbs" % tow._want)
	var far := Vector3(-65.0, 5.1, -330.0)
	var old: Cars.Row = play.cars.add("plover", 0, far, 0.0)
	var fresh: Cars.Row = play.cars.add("plover", 1, far + Vector3(0, 0, 12), 0.0)
	var near: Cars.Row = play.cars.add("plover", 2, home.room.at + Vector3(-45.0, 0, 0), 0.0)
	var ours: Cars.Row = play.cars.add("plover", 0, home.room.at + Vector3(-12.0, 0, 6.0), 0.0)
	old.used = Clock.game_s - Tow.AFTER - 60.0
	near.used = old.used
	ours.used = old.used
	fresh.used = Clock.game_s - 60.0
	for n in 60:
		if play.cars.rows.has(old.id):
			tow.look()
	check(not play.cars.rows.has(old.id), "left for a day and nobody about: towed")
	check(play.cars.rows.has(fresh.id) and play.cars.rows.has(near.id) and play.cars.rows.has(ours.id), "but not a fresh one, not with us near, not at the safehouse")
	near.used = Clock.game_s
	var gone := 0
	for r: Cars.Row in play.cars.rows.values():
		if r.used < 0.0 and r.trip == null and not r.keep and r.at.distance_to(me.at()) > 200.0 and gone < tow._want / 3:
			play.cars.remove(r.id)
			gone += 1
	var before := tow.brought
	for n in 20:
		tow.look()
	check(tow.brought - before > 10, "empty curbs fill up again (%d of %d)" % [tow.brought - before, gone])
	for r: Cars.Row in [fresh, near, ours]:
		play.cars.remove(r.id)


func _post() -> void:
	var police: Police = play.police
	police.amnesty()
	police.agency.stops.search = 0.0
	var list := police.units.filter(func(u: Police.Unit) -> bool: return not u.post.is_empty())
	check(list.size() == 1, "one car of another agency")
	var u: Police.Unit = list[0]
	u.force.row.stops.search = 0.0         # no luck involved
	check(u.state == S.POST and u.row != null and u.row.npc, "parked at %s" % u.row.at.round())
	var ramp := Vector2(-160.5, 420.0)
	check(Vector2(u.row.at.x, u.row.at.z).distance_to(ramp) < 60.0, "by the ramp up to Route 9")
	check(not Game.state.entities.has(u.row.id), "not in the save")
	await _wait(3.0)
	check(u.state == S.POST and u.row.vel.length() < 0.5, "and it stays there")
	# Too fast past it.
	play.town.set_busy(0.0)
	var r: Cars.Row = play.cars.add("marquess", 0, Vector3(-212.0, 3.7, 250.0), PI)
	me.put(r.xf() * Vector3(-1.45, 0.1, 0))
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	cmd = Cmd.new()
	for n in 3:                        # a car that just appeared may still be settling
		if me.mode == Body.Mode.RIDE:
			break
		cmd.buttons = Cmd.B.ENTER
		await _wait(0.2)
		cmd.buttons = 0
		await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t > 0.95, 4.0)
	check(me.mode == Body.Mode.RIDE, "at the wheel")
	var p := Pilot.new()
	p.world = play.world
	p.top = 23.0
	for z: float in [250.0, 300.0, 360.0, 420.0, 480.0, 560.0]:
		p.points.append(Vector3(-212.0, 0, z))
	p.at = 1
	play.cars.read_drive = func(c: Object) -> Dictionary:
		p.drive(c, 1.0 / 60.0)
		return {"steer": c.steer_input, "throttle": c.throttle_input, "brake": c.brake_input, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	await _until(func() -> bool: return u.state == S.PULL or me.at().z > 560.0, 25.0)
	check(u.state == S.PULL, "23 m/s past it: it comes after us (%s, we are at %s, %.0f m/s)" % [S.keys()[u.state], me.at().round(), r.vel.length()])
	if u.state == S.PULL:
		check(u.stop.why == "speeding", "for speeding")
		play.cars.read_drive = func(c: Object) -> Dictionary: return {"steer": 0.0, "throttle": 0.0, "brake": 0.7 if c.speed > 1.0 else 0.0, "handbrake": 1.0 if c.speed < 1.5 else 0.0, "clutch": 1.0, "keys": false}
		await _until(func() -> bool: return u.stop == null or u.crew.any(func(o: Object) -> bool: return o.body != null), 25.0)
		check(u.crew.any(func(o: Object) -> bool: return o.body != null), "a trooper walks up")
		var had := Wallet.has(1)
		police.stops.mood = 0.0            # nor charm
		if u.stop.win != null:
			u.stop.win.mood = 0.0
		await _until(func() -> bool:
			if not police.window.is_empty() and police.window[0].has("papers"):
				Net.calls.send(&"window_say", "papers")
			return u.stop == null, 40.0)
		police.stops.mood = -1.0
		check(Wallet.has(1) == had - 90, "a state ticket is $90 (%d -> %d)" % [had, Wallet.has(1)])
	play.cars.read_drive = play.drive.read
	play.cars.remove(r.id)             # or we would sit in its way
	await _wait(0.3)
	me.put(home.room.spot([0.6, -4.6]))
	await _until(func() -> bool: return u.state == S.POST, 60.0)
	check(u.state == S.POST, "and goes back to its curb (%s)" % S.keys()[u.state])


# ---------------------------------------------------------------------------------------------------------------- helpers
func _walk(to: Vector3, near: float) -> void:
	var end := Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < end:
		var d := (to - me.at()) * Vector3(1, 0, 1)
		if d.length() < near:
			break
		cmd.yaw = atan2(-d.x, -d.z)
		cmd.move = Vector2(0, 1)
		cmd.buttons = Cmd.B.WALK
		await get_tree().physics_frame
	cmd.move = Vector2.ZERO
	cmd.buttons = 0
	await _wait(0.15)


## Straight there, looking at `what`.
func _to(at: Vector3, what: Vector3) -> void:
	me.put(at + Vector3.UP * 0.1)
	var d := what - at
	cmd = Cmd.new()
	cmd.yaw = atan2(-d.x, -d.z)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	cmd.move = Vector2(0, 0.3)
	await _wait(0.15)
	cmd.move = Vector2.ZERO
	await _wait(0.4)


func _press() -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(0.1)
	cmd.buttons = 0
	await _wait(0.4)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, most: float) -> void:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
