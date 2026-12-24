extends "res://tools/tests/lock_test.gd"
## What cars need and what sticks to them (src/vehicles/life/): gas, chargers, flats, batteries, plates, tint, washing,
## parking and the impound lot, the glovebox, shooting from the passenger's seat, an electric car, and a guest with 150 ms.
## `-- only <part ...>` runs just those.

const Life := preload("res://src/vehicles/life/life.gd")
const Impound := preload("res://src/vehicles/life/impound.gd")
const Table := preload("res://src/vehicles/life/table.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Senses := preload("res://src/pop/senses.gd")
const Models := preload("res://src/vehicles/models.gd")
const SAID := "user://tests/car_life.json"

var life: Life
var lot: Impound


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _begin).call_deferred()


func _begin() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	_rules()
	for i in Save.KEEP:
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
	life = play.life
	lot = play.impound
	me = play.players.mine()
	life.noted.connect(func(t: String) -> void: notes.append(t))
	Events.crime_reported.connect(func(c: Dictionary) -> void: calls.append(c))
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	_clear()
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["map", _map], ["gas", _gas], ["cans", _cans], ["flat", _flat], ["battery", _battery], ["plate", _plate], ["tint", _tint], ["wash", _wash], ["stash", _stash], ["tow", _tow], ["electric", _electric], ["lean", _lean], ["guest", _guest_swaps]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			play.police.amnesty()
			Game.state.cash[Wallet.key_of(1)] = 1000
			await (p[1] as Callable).call()
			_clear()
	note("car life %.3f ms a frame now, %.3f at most; impound %.3f" % [Cost.avg(&"car_life"), Cost.peak(&"car_life"), Cost.avg(&"impound")])
	check(Cost.avg(&"car_life") + Cost.avg(&"impound") < 0.15, "it costs next to nothing")
	Game.to_menu()
	await get_tree().process_frame
	done("CAR LIFE")


func _v(d: Dictionary) -> Vector3:
	return Vector3(float(d.x), float(d.y), float(d.z))


func _site(kind: String) -> Dictionary:
	return life.sites.filter(func(s: Dictionary) -> bool: return s.kind == kind)[0]


func _park(model: String, at: Vector3, yaw: float) -> Cars.Row:
	for old: Cars.Row in play.cars.rows.values():
		if old.at.distance_to(at) < 5.0:
			play.cars.remove(old.id)
	var r: Cars.Row = play.cars.add(model, 1, at, yaw)
	r.sec = 0
	r.used = Clock.game_s
	r.life.by = Wallet.key_of(1)
	return r


func _go_to(at: Vector3, to: Vector3) -> void:
	me.put(at + Vector3.UP * 0.1)
	cmd = Cmd.new()
	cmd.yaw = atan2(at.x - to.x, at.z - to.z)
	cmd.stance = Body.Stance.STAND
	await _until(func() -> bool: return play.players._stands(me) and me.mode == Body.Mode.GROUND, 12.0)
	await _wait(0.4)


func _get_in(r: Cars.Row, seat: int = 0) -> void:
	r.sec = 0
	await _until(func() -> bool: return me.mode in [Body.Mode.GROUND, Body.Mode.RIDE], 5.0)      # up again after the last part
	var p: Dictionary = play.cars.place(r.id, seat, 0.0)
	me.put((p.at as Vector3) + Vector3.UP * 0.05)
	await _wait(0.3)
	await _press(Cmd.B.ENTER, 0.1 if seat == 0 else 1.6)
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
	await _wait(0.3)


## Holds use to the end of a job.
func _work(most: float) -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(0.2)
	await _until(func() -> bool: return me.mode != Body.Mode.BREAK, most)
	cmd.buttons = 0
	await _wait(0.2)


func _drive(throttle: float, brake: float = 0.0, steer: float = 0.0) -> void:
	play.cars.read_drive = func(_c: Object) -> Dictionary: return {"steer": steer, "throttle": throttle, "brake": brake, "handbrake": 0.0, "clutch": 0.0, "keys": false}


func _last() -> String:
	return String(notes[-1]) if not notes.is_empty() else ""


# ---------------------------------------------------------------------------------------------------------------- the rules
func _rules() -> void:
	check(Life.reach_in(25.0) == 1.0 and absf(Life.reach_in(-5.0) - 0.6) < 0.001 and Life.reach_in(0.0) < 0.75, "the cold takes %.0f%% of an electric car's range at freezing" % ((1.0 - Life.reach_in(0.0)) * 100.0))
	var light := 2.0
	for i in 4:
		check(float(Table.tint(i).light) < light, "%s lets through %.0f%%" % [Table.tint(i).name, float(Table.tint(i).light) * 100.0])
		light = float(Table.tint(i).light)
	check(Dossier.plate(5) == Dossier.plate_of(5) and Dossier.plate(5) != Dossier.plate(6), "a plate each")
	check(Models.row("lumen").has("electric") and Table.electric("lumen") and not Table.electric("plover") and Table.electric("volt"), "what runs on a battery")


func _map() -> void:
	var kinds := {}
	for s: Dictionary in life.sites:
		kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
	check(kinds.has_all(["gas", "charge", "wash", "impound"]), "somewhere for everything: %s" % [kinds])
	var post := [0, 0]
	for i in life.sites.size():
		for k in (life.sites[i].get("posts", []) as Array).size():
			post[int(life.broken(i, k))] += 1
	var off := 0
	for i in 40:
		for k in 100:
			off += int(life.broken(i, k))
	check(off > 4000 * 0.12 and off < 4000 * 0.24, "%.0f%% of the chargers are out of order; here %s" % [off / 40.0, post])
	check(lot.gate(_site("impound")) >= 0 and play.doors.locked(lot.gate(_site("impound"))), "the lot has a gate, and it is locked")
	var fuels: Array = []
	for id in range(1, 400):
		var share: Array = Table.of("fuel").new
		fuels.append(lerpf(float(share[0]), float(share[1]), Table.chance(id * 65536 + 77, "fuel")))
	check(fuels.min() < 0.3 and fuels.max() > 0.85, "parked cars have anything from %.2f to %.2f of a tank" % [fuels.min(), fuels.max()])


# -------------------------------------------------------------------------------------------------------------- what it runs on
func _gas() -> void:
	var g := _site("gas")
	var p: Dictionary = g.pumps[2]
	var turn := Basis(Vector3.UP, float(p.yaw))
	var side := _v(p) + turn * Vector3(0, 0, 2.4)
	me.put(_v(p) + turn * Vector3(0, 0.1, 1.0))
	await _until(func() -> bool: return play.players._stands(me), 25.0)
	var r := _park("plover", side, float(p.yaw) + PI * 0.5)
	await _until(func() -> bool: return r.car != null, 5.0)
	await _wait(1.0)
	r.car.fuel_l = 10.0
	await _go_to(_v(p), side)
	check(_word("use") == "FILL UP THE TAMURO PLOVER", "at the pump: '%s'" % _word("use"))
	await _press(Cmd.B.USE)
	await _wait(4.0)
	check(r.car.fuel_l > 17.0 and r.car.fuel_l < 22.5 and bool(life.pumping.get("on", false)), "it runs in, %.1f l" % r.car.fuel_l)
	check(_word("use").begins_with("STOP AT $"), "and it counts: '%s'" % _word("use"))
	await _press(Cmd.B.USE)
	await _wait(0.3)
	var owed := float(life.pumping.get("sum", 0.0))
	check(absf(owed - Table.dollars(r.car.fuel_l - 10.0)) < 0.2 and _word("use") == "PAY $%d" % ceili(owed), "$%.2f for that" % owed)
	await _press(Cmd.B.USE)
	await _wait(0.4)
	check(Wallet.has(1) == 1000 - ceili(owed) and life.pumping.is_empty(), "paid at the pump")
	# At the counter there is more.
	await _go_to(_v(g.desk), _v(g.desk) + Vector3(0, 0, 1))
	await _until(func() -> bool: return not life.board.is_empty(), 3.0)
	var list: Array = life.board.get("list", []).map(func(o: Array) -> String: return o[1])
	check(list.size() >= 2 and list.any(func(t: String) -> bool: return t.begins_with("A JUMP BOOSTER")), "inside: %s" % [list])
	life.ask("booster")
	await _wait(0.3)
	check(int(life.pocket.get("boosters", 0)) == 3 and Wallet.has(1) == 1000 - ceili(owed) - 55, "a booster in the jacket")
	# Off without paying.
	calls.clear()
	await _go_to(_v(p), side)
	await _press(Cmd.B.USE)
	await _wait(2.5)
	await _press(Cmd.B.USE)
	await _wait(0.2)
	await _get_in(r)
	me.put(me.at())
	play.cars.put(r, r.at + turn * Vector3(45, 0, 0), r.q)
	await _until(func() -> bool: return calls.any(func(c: Dictionary) -> bool: return c.what == "gas_theft" and not (c.plates as Array).is_empty()), 12.0)
	var c: Array = calls.filter(func(x: Dictionary) -> bool: return x.what == "gas_theft" and not (x.plates as Array).is_empty())
	check(not c.is_empty() and c[0].plates[0] == Dossier.plate(r.id) and life.hoses.is_empty(), "off without paying: they have the plate")
	r.life.m = 0.9
	calls.clear()
	life.report("gas_theft", r.at, r, 0.1)
	await _until(func() -> bool: return not calls.is_empty(), 3.0)
	check(not calls.is_empty() and (calls[0].plates as Array).is_empty(), "under enough mud they don't")


func _cans() -> void:
	var r := await _car(0, "plover")
	r.car.fuel_l = 14.0
	r.used = 0.0
	var fill := r.xf() * Table.filler("plover")
	var by := fill + (r.xf().basis * Vector3(-0.55, 0, 0))
	by.y = AT.y
	await _go_to(by, fill)
	var l: RefCounted = play.loads.make("jerrycan", me.at() + Vector3(0, 0.05, 0.4), 0.0)
	await _wait(0.6)
	me.holds = l.n + 1
	cmd.stance = Body.Stance.CROUCH
	await _wait(0.5)
	check(_word("use") == "SIPHON THE TANK", "down with an empty can: '%s'" % _word("use"))
	await _work(6.0)
	check(absf(r.car.fuel_l - 9.0) < 0.3 and me.holds != 0 and int(life._can(me).gas) == 20, "five liters from there to here (%.1f left, %s)" % [r.car.fuel_l, _last()])
	cmd.stance = Body.Stance.STAND
	await _wait(0.6)
	check(_word("use") == "POUR IT IN THE TANK", "and standing: '%s'" % _word("use"))
	await _work(6.0)
	check(absf(r.car.fuel_l - 14.0) < 0.3 and int(life._can(me).gas) == 0, "back in (%.1f)" % r.car.fuel_l)
	me.holds = 0
	await _wait(0.2)
	# It is said long before it is over.
	await _get_in(r)
	notes.clear()
	r.car.fuel_l = r.car.fuel_tank * 0.14
	await _wait(0.6)
	check(notes.size() == 1 and _last().begins_with("RUNNING LOW ON GAS: GANNET"), "said early: %s" % _last())
	check(life.marks(me).size() >= 1, "and the pumps are on the map")
	var had := r.car.fuel_l
	play.cars.act("engine")
	_drive(0.9)
	await _wait(4.0)
	var used := had - r.car.fuel_l
	check(r.car.drivetrain.running and used > 0.005 and used < 0.6, "%.3f l for a start and four seconds" % used)
	r.car.fuel_l = 0.0002
	await _wait(1.0)
	check(not r.car.drivetrain.running and _last().begins_with("OUT OF GAS") and Life.trouble(r) == "fuel", "then it is over: %s" % _last())
	_drive(0.0, 0.6)
	await _until(func() -> bool: return r.vel.length() < 0.5, 8.0)
	var cash := Wallet.has(1)
	life.ask("help")
	await _wait(0.3)
	check(life._helps.has(1), "somebody can come out: %s" % _last())
	life._helps[1][1] = 0.2
	await _wait(0.8)
	check(r.car.fuel_l > 8.0 and Wallet.has(1) == cash - 60 and Life.trouble(r) == "", "and gets it going: %s" % _last())
	play.cars.read_drive = play.drive.read


func _flat() -> void:
	var r := await _car(0, "plover")
	r.life.erase("nospare")
	r.car.wheels[2].leak = 30.0
	r.car.wheels[2].psi_cold = 12.0
	r.car.wake()
	await _until(func() -> bool: return int(r.life.get("f", 0)) == 4, 5.0)
	check(int(r.life.get("f", 0)) == 4, "the left one at the back is flat (%s)" % [r.life.get("f", 0)])
	var w: Vector3 = r.xf() * r.car.wheels[2].position
	await _go_to(Vector3(w.x - 0.75, AT.y, w.z), w)
	check(_word("use") == "PUT THE SPARE ON", "with a spare: '%s'" % _word("use"))
	cmd.buttons = Cmd.B.USE
	await _wait(1.0)
	check(me.mode == Body.Mode.BREAK and me.stance == Body.Stance.CROUCH, "down on one knee")
	cmd.buttons = 0
	await _wait(0.2)
	check(me.mode == Body.Mode.GROUND and int(r.life.f) == 4, "let go and nothing is done")
	await _work(9.0)
	check(int(r.life.get("f", 0)) == 0 and r.car.wheels[2].psi_cold > 25.0 and int(r.life.get("nospare", 0)) == 1, "a good wheel, and no spare any more")
	r.car.wheels[2].psi_cold = 3.0
	r.car.wheels[2].flat = true
	await _wait(1.3)
	check(_word("use") == "" and me.choices().any(func(c: Dictionary) -> bool: return c.text == "FLAT, AND NO SPARE"), "the next one is a problem")
	# Glass on the road.
	life.glass.clear()
	var hits := 0
	for i in 60:
		life._cut.clear()
		for k in 4:
			r.car.wheels[k].leak = 0.0
		life.glass = [[r.at + Vector3(0, 0, i * 0.01), 60.0]]
		r.vel = Vector3(0, 0, 9)
		life._wear(r, 0.2)
		hits += int(range(4).any(func(k: int) -> bool: return r.car.wheels[k].leak > 0.0))
	r.vel = Vector3.ZERO
	life.glass.clear()
	check(hits > 12 and hits < 50, "broken glass gets a tire %d times of 60" % hits)


func _battery() -> void:
	var r := await _car(0, "plover")
	r.car.damage.battery = 0.01
	r.car.damage._electrics_tick(0.01)
	await _wait(1.3)
	check(int(r.life.get("d", 0)) == 1, "its battery is dead")
	await _get_in(r)
	play.cars.act("engine")
	await _wait(1.0)
	check(not r.car.drivetrain.running and Life.trouble(r) == "battery", "nothing but a click")
	await _out(r)
	var nose := r.xf() * Table.nose("plover")
	await _go_to(Vector3(nose.x, AT.y, nose.z - 0.7), nose)
	life.pocket_of(1).boosters = 0
	life._tell_mine(1)
	await _wait(0.2)
	check(me.choices().any(func(c: Dictionary) -> bool: return String(c.text).begins_with("DEAD BATTERY")), "it needs another car")
	var o: Cars.Row = play.cars.add("sleet", 2, r.at + Vector3(2.6, -0.4, -1.0), 0.0)
	await _until(func() -> bool: return o.car != null, 5.0)
	o.car.fuel_l = 20.0
	o.car.drivetrain.running = true
	o.car.wake()
	await _wait(1.0)
	check(_word("use").begins_with("JUMP IT FROM THE"), "one with its engine on: '%s'" % _word("use"))
	await _work(6.0)
	check(int(r.life.get("d", 1)) == 0 and r.car.damage.battery > 0.2, "there is life in it")
	play.cars.remove(o.id)
	await _get_in(r)
	await _until(func() -> bool: return r.car.drivetrain.running, 6.0)
	check(r.car.drivetrain.running, "and it starts (%.2f, %.1f V)" % [r.car.damage.battery, r.car.damage.volts] + " %s %s" % [r.car.cold, r.car.drivetrain.no_start])
	await _out(r)
	r.car.light_mode = 1
	r.car.drivetrain.running = false
	r.car.damage.battery = 0.05
	r.car.wake()
	await _until(func() -> bool: return r.car.light_mode == 0, 25.0)
	check(int(r.life.get("d", 0)) == 1 and r.car.light_mode == 0, "lights left on drink it empty")
	life.pocket_of(1).boosters = 1
	life._tell_mine(1)
	await _go_to(Vector3(nose.x, AT.y, nose.z - 0.7), nose)
	check(_word("use") == "JUMP IT WITH THE BOOSTER", "or a booster: '%s'" % _word("use"))
	await _work(6.0)
	check(int(r.life.get("d", 1)) == 0 and int(life.pocket_of(1).boosters) == 0, "good for one more")


# ------------------------------------------------------------------------------------------------------------- what is on it
func _plate() -> void:
	life.pocket_of(1).plate = 0
	var a := await _car(0, "plover")
	var b: Cars.Row = play.cars.add("wren", 2, AT + Vector3(12, -0.2, 0), 0.0)
	b.owner = 3
	await _until(func() -> bool: return b.car != null, 5.0)
	var pa := Dossier.plate(a.id)
	var pb := Dossier.plate(b.id)
	# A camera saw a robbery and this car leaving it.
	var f: Object = play.police.forces[0]
	var file: Dictionary = f.book.put_on_file("robbery", 3, {}, {}, [pa], a.at, Clock.game_s)
	check(not f.book.on_file({}, {}, pa).is_empty(), "the plate %s is on file" % pa)
	await _behind(b)
	check(_word("use") == "TAKE THE PLATE", "crouched at the back: '%s'" % _word("use"))
	await _work(6.0)
	check(int(life.pocket.get("plate", 0)) != 0 and Dossier.plate(b.id) == "" and Life.legible(b) == false, "%s in the jacket" % pb)
	await _behind(a)
	check(_word("use") == "SWAP THE PLATES", "and on ours: '%s'" % _word("use"))
	await _work(6.0)
	check(Dossier.plate(a.id) == pb, "now it is %s" % Dossier.plate(a.id))
	await _get_in(a)
	check(play.police.plate_of(me) == pb and f.book.on_file({}, {}, play.police.plate_of(me)).is_empty(), "the camera's plate leads nowhere")
	var says: Dictionary = play.cameras._shows(play.cameras.list[0], Players.id_of(1), me, 0.4) if not play.cameras.list.is_empty() else {"plates": [pb]}
	check(not (says.plates as Array).has(pa), "and no camera sees the old one")
	# The owner finds out.
	check(b.life.has("missed"), "somebody will miss theirs")
	b.life.missed[0] = Clock.game_s - 1.0
	life._missed()
	check(not f.book.on_file({}, {}, pb).is_empty(), "and then that one is on the list too")
	# Stays through a save.
	play.cars._keep(a)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(a.life))
	check(int(kept.get("p", 0)) == int(a.life.p), "it is kept with the car")
	await _out(a)
	life.pocket_of(1).plate = b.id & 0xffffff
	await _behind(b)
	await _work(6.0)
	check(Dossier.plate(b.id) == pb and not b.life.has("p"), "its own again is its own again")
	f.book.files.erase(file)
	play.cars.remove(b.id)


func _behind(r: Cars.Row) -> void:
	var t := r.xf() * Table.tail(r.model)
	var at := t + r.xf().basis * Vector3(0, 0, 0.55)
	await _go_to(Vector3(at.x, AT.y, at.z), t)
	cmd.stance = Body.Stance.CROUCH
	await _wait(0.5)


func _tint() -> void:
	var r := await _car(0, "overlook")
	await _get_in(r)
	var c: Object = play.cameras.list[0]
	var was := [c.at, c.yaw, c.state]
	c.at = me.at() + Vector3(-5, 2.5, -3)
	c.yaw = atan2(-5, -3)
	c.state = play.cameras.St.ON
	c.yaw = atan2(-(me.at().x - c.at.x), -(me.at().z - c.at.z))
	var how: Array = []
	for t in 4:
		r.life.t = t
		life.tell(r)
		await _wait(0.1)
		how.append(play.cameras.sees(c, me))
	check(how[0] > how[1] and how[1] > how[2] and how[2] > how[3], "a camera makes out %s of a face" % [how.map(func(h: float) -> String: return "%.2f" % h)])
	var made: Array = how.map(func(h: float) -> int: return Senses.made_out(play.minds.worn(Players.id_of(1)), h).size())
	check(made[3] <= made[0], "so less of it is on tape: %s" % [made])
	r.windows |= 1
	check(play.cameras.sees(c, me) >= how[0] - 0.01, "with the window down there is no tint")
	r.windows &= ~1
	c.at = was[0]
	c.yaw = was[1]
	c.state = was[2]


func _wash() -> void:
	var w := _site("wash")
	if me.mode == Body.Mode.RIDE:
		me._step_down()
	me.put(_v(w.desk) + Vector3.UP * 0.1)
	await _until(func() -> bool: return play.players._stands(me), 25.0)
	var r := _park("plover", _v(w.bay), float(w.bay.yaw))
	await _until(func() -> bool: return r.car != null, 5.0)
	await _wait(0.8)
	r.life.m = 0.9
	r.life.b = 0.8
	life.tell(r)
	check(not Life.legible(r) and Life.bloody(r), "mud over the plate, blood on the bumper")
	await _get_in(r)
	await _until(func() -> bool: return not life.board.is_empty(), 3.0)
	var list: Array = life.board.get("list", []).map(func(o: Array) -> String: return o[1])
	check(list.size() == 4 and String(list[0]) == "WASH IT, $9", "in the tunnel: %s, %s riding %d, %.1f m from the bay" % [list, me.mode, me.ride, r.at.distance_to(_v(w.bay))] + " v %s %s %s %s %s" % [r.vel, me.way_high, me.way_t, me.spot, life._offers_to(1)])
	play.cars.read_drive = func(_c: Object) -> Dictionary: return {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 1.0, "clutch": 0.0, "keys": false}
	life.ask("tint2")
	await _wait(0.4)
	check(int(r.life.get("t", 0)) == 2 and Wallet.has(1) == 840, "film on the glass")
	life.ask("wash")
	await _wait(0.4)
	check(r.life.has("washing") and Wallet.has(1) == 831, "brushes: %s, $%d, %s" % [r.life, Wallet.has(1), r.vel])
	await _until(func() -> bool: return not r.life.has("washing"), 12.0)
	check(float(r.life.m) == 0.0 and float(r.life.b) == 0.0 and Life.legible(r) and not Life.bloody(r), "spotless, and nothing left to find")


func _stash() -> void:
	life.pocket_of(1).plate = 4711
	life._tell_mine(1)
	var r := await _car(0, "overlook")
	r.owner = -1
	r.whose = false
	r.life.found = 1                   # nothing of anybody's in it
	await _get_in(r)
	life.ask("stash")
	await _wait(0.3)
	check(String(life.board.get("title", "")).begins_with("GLOVEBOX"), "open: %s" % [life.board])
	life.ask("cash_in")
	await _wait(0.3)
	check(Wallet.has(1) == 800 and int(r.life.glove.cash) == 200, "two hundred in there")
	life.ask("plate_in")
	await _wait(0.3)
	check(int(life.pocket.get("plate", 0)) == 0 and Life.hides(r), "and a plate somebody might find")
	life.ask("cash_out")
	await _wait(0.3)
	check(Wallet.has(1) == 1000 and not r.life.glove.has("cash"), "and out again")
	life.ask("shut")
	await _wait(0.3)
	check(String(life.board.get("title", "")).begins_with("SUN VISOR"), "behind the visor")
	life.ask("shut")
	await _wait(0.3)
	check(life.board.is_empty(), "shut")


# ---------------------------------------------------------------------------------------------------------------- where it stands
func _tow() -> void:
	var g: RefCounted = play.town.graph
	# In the middle of a lane, on a street somewhere near.
	var on: Dictionary = Impound.Streets.nearest(g, Vector3(-79.0, 5.3, 160.0))
	var at: Vector3 = on.at
	var s := _site("impound")
	me.put(at + Vector3(4, 0.2, 0))
	await _until(func() -> bool: return play.players._stands(me), 25.0)
	var r := _park("overlook", at, 0.0)
	r.theft.mine = Wallet.key_of(1)
	r.theft.vin = r.id
	r.keep = true
	await _until(func() -> bool: return r.car != null, 5.0)
	await _wait(1.0)
	check(lot.wrong(r) == "lane", "in the middle of the road: '%s'" % lot.wrong(r))
	var fine := 0
	for p: Dictionary in play.players.spots.data.parking.slice(0, 60):
		r.at = _v(p) + Vector3.UP * 0.4
		fine += int(lot.wrong(r) in ["", "hydrant"])
	check(fine == 60, "a painted spot is fine (%d of 60)" % fine)
	r.at = at + Vector3.UP * 0.4
	play.cars.put(r, r.at, r.q)
	await _until(func() -> bool: return r.life.has("wrong"), 6.0)
	check(r.life.has("wrong"), "somebody noticed")
	Clock.game_s += 1600.0
	await _wait(1.5)
	check(Wallet.has(1) == 955 and notes.any(func(t: String) -> bool: return t.contains("PARKING TICKET")), "a ticket first: %s" % _last())
	Clock.game_s += 3200.0
	await _wait(1.5)
	check(not r.life.has("held"), "nobody tows it from under our nose")
	me.put(_v(s.out) + Vector3(3, 1.2, 0))
	await _until(func() -> bool: return r.life.has("held"), 25.0)
	check(r.life.has("held") and r.at.x > float(s.x0) and r.at.x < float(s.x1) and r.at.z > float(s.z0) and r.at.z < float(s.z1), "towed, and there it is: %s" % _last())
	check(r.sec & Lock.LOCKED != 0, "locked up")
	await _until(func() -> bool: return play.players._stands(me), 20.0)
	await _go_to(_v(s.desk), _v(s.desk) + Vector3(1, 0, 0))
	await _until(func() -> bool: return not life.board.is_empty(), 3.0)
	var list: Array = life.board.get("list", [])
	check(not list.is_empty() and String(list[0][1]) == "GET THE %s BACK, $185" % String(Models.row("overlook").name).to_upper(), "at the booth: %s" % [life.board])
	var cash := Wallet.has(1)
	if not list.is_empty():
		life.ask(String(list[0][0]))
	await _wait(1.0)
	var gate := lot.gate(s)
	check(Wallet.has(1) == cash - 185 and not play.doors.locked(gate) and absf(play.doors.list[gate].goal) > 0.5, "paid, and the gate opens")
	calls.clear()
	play.cars.put(r, _v(s.out) + Vector3(6, 0.6, 0), r.q)
	await _until(func() -> bool: return not r.life.has("held"), 3.0)
	await _wait(0.5)
	check(not r.life.has("held") and r.keep and calls.is_empty(), "out and nobody minds")
	# One that isn't ours on paper: there is only the other way.
	r.theft.erase("mine")
	r.keep = false
	me.put(_v(s.out) + Vector3(90, 1.0, 0))
	r.life.by = Wallet.key_of(1)
	check(lot.tow(r, "lane") and r.life.has("held"), "a stolen one ends up there too")
	me.put(_v(s.desk) + Vector3.UP * 0.1)
	await _until(func() -> bool: return play.players._stands(me), 20.0)
	await _until(func() -> bool: return str(life.board).contains("NO PAPERS"), 3.0)
	check(String(life.board.get("list", [["", ""]])[0][1]) == "NO PAPERS, NO CAR", "%s" % [life.board])
	await _until(func() -> bool: return r.car != null, 5.0)
	await _get_in(r)
	calls.clear()
	play.cars.put(r, _v(s.out) + Vector3(6, 0.6, 0), r.q)
	await _until(func() -> bool: return calls.any(func(c: Dictionary) -> bool: return c.what == "impound_break"), 14.0)
	check(calls.any(func(c: Dictionary) -> bool: return c.what == "impound_break" and (c.plates as Array).has(Dossier.plate(r.id))) and not r.life.has("held"), "driven out of there: they call it in")


# ----------------------------------------------------------------------------------------------------------------- no engine
func _electric() -> void:
	var r := await _car(0, "lumen")
	r.car.fuel_l = 40.0
	await _get_in(r)
	check(r.car.gear_text() == "P" and not r.car.drivetrain.running and Life.trouble(r) == "", "nothing to start")
	_drive(1.0)
	var t0 := Engine.get_physics_frames()
	await _until(func() -> bool: return r.car.speed > 26.8, 14.0)
	var t := (Engine.get_physics_frames() - t0) / 60.0
	check(t > 5.0 and t < 11.0, "0 to 60 in %.1f s" % t)
	var used := 40.0 - r.car.fuel_l
	check(used > 0.5 and used < 3.5, "%.2f kWh of sixty for that" % used)
	_drive(0.0)
	var had := r.car.fuel_l
	var v := r.car.speed
	await _wait(1.5)
	check(r.car.fuel_l > had and r.car.speed < v - 1.0, "off the pedal it slows and charges (%.0f to %.0f m/s, +%.3f)" % [v, r.car.speed, r.car.fuel_l - had])
	play.cars.put(r, AT + Vector3(6, 0.5, 0), Quaternion.IDENTITY)      # the quay has an end
	await _wait(0.5)
	_drive(0.5)
	await _wait(1.5)
	_drive(0.0, 1.0)
	await _until(func() -> bool: return r.car.speed < 0.3, 8.0)
	await _wait(2.0)
	check(r.car.speed < -1.5, "and backwards, %.1f m/s (%s, brake %.1f)" % [r.car.speed, r.car.gear_text(), r.car.brake_input])
	_drive(0.4)
	await _until(func() -> bool: return r.car.speed > 0.0, 5.0)
	_drive(0.0, 0.5)
	await _wait(0.3)
	r.car.fuel_l = 0.0
	_drive(1.0)
	await _wait(1.5)
	var was := r.car.speed
	check(absf(was) < 3.0 and Life.trouble(r) == "fuel", "empty, it goes nowhere")
	play.cars.read_drive = play.drive.read
	await _out(r)
	# At a charger.
	var c := _site("charge")
	var i := life.sites.find(c)
	var k := 0
	while life.broken(i, k):
		k += 1
	var post: Dictionary = c.posts[k]
	me.put(_v(post) + Vector3.UP * 0.1)
	await _until(func() -> bool: return play.players._stands(me), 25.0)
	var e := _park("lumen", _v(post.car), float(post.car.yaw))
	await _until(func() -> bool: return e.car != null, 5.0)
	await _wait(1.0)
	e.car.fuel_l = 12.0
	await _go_to(_v(post), _v(post.screen))
	check(_word("use").begins_with("PLUG IT IN"), "at the post: '%s'" % _word("use"))
	Game.state.cash[Wallet.key_of(1)] = 500
	await _press(Cmd.B.USE)
	await _wait(5.0)
	check(life.cables.has(e.id) and e.car.fuel_l > 14.5 and e.car.fuel_l < 16.5, "%.1f kWh after five seconds" % e.car.fuel_l)
	check(_word("use").begins_with("UNPLUG AT"), "'%s'" % _word("use"))
	await _press(Cmd.B.USE)
	await _wait(0.4)
	check(life.cables.is_empty() and Wallet.has(1) < 500 and Wallet.has(1) > 496, "paid for what went in: $%d" % (500 - Wallet.has(1)))
	e.car.fuel_l = 54.0
	life._plug(1, i, k, e.id)
	await _wait(2.0)
	check(e.car.fuel_l < 55.3 and e.car.fuel_l > 54.1, "slower and slower when it is almost full (%.2f)" % e.car.fuel_l)
	life._unplug(e.id)
	for q in (c.posts as Array).size():
		if life.broken(i, q):
			await _go_to(_v(c.posts[q]), _v(c.posts[q].screen))
			check(me.choices().any(func(x: Dictionary) -> bool: return x.text == "OUT OF ORDER"), "some are out of order")
			break
	var walk: Cars.Row = play.cars.add("plover", 1, _v(c.posts[(k + 1) % c.posts.size()].car), 0.0)
	await _wait(0.2)
	play.cars.remove(walk.id)
	play.cars.remove(e.id)


func _lean() -> void:
	var r := await _car(0, "overlook")
	me.arms.take("pistol" if Body.Arms.Guns.rows.has("pistol") else String(Body.Arms.Guns.rows.keys()[2]), 9, 20)
	var slot := 0
	for i in range(1, Body.Arms.SLOTS):
		if not (me.arms.carried[i] as Dictionary).is_empty() and me.arms.one_handed(i):
			slot = i
	check(slot > 0, "a gun for one hand")
	await _get_in(r, 1)
	check(me.mode == Body.Mode.RIDE and me.spot == 1, "in the passenger's seat")
	var shots := [0]
	var count := func(_p: int, _s: Object, _t: float) -> void: shots[0] += 1
	play.players.fired.connect(count)
	cmd.slot = slot
	cmd.yaw = r.q.get_euler().y - PI * 0.5
	cmd.aim_yaw = cmd.yaw
	await _wait(1.0)
	cmd.hands = Cmd.H.FIRE
	await _wait(0.2)
	cmd.hands = 0
	check(shots[0] == 0 and not me.aiming, "not through the door")
	cmd.buttons = Cmd.B.AIM
	await _wait(0.8)
	var out := (r.xf().affine_inverse() * me.barrel()).x
	check(me.aiming and out > float(Models.row("overlook").shape.width) * 0.5, "out of the window, %.2f m from the middle" % out)
	cmd.hands = Cmd.H.FIRE
	await _wait(0.2)
	cmd.hands = 0
	await _wait(0.3)
	check(shots[0] == 1, "that one goes off")
	check(r.shape == null or r.shape.number == 0, "and not into our own car")
	cmd.yaw = r.q.get_euler().y + PI * 0.5
	await _wait(0.3)
	check(not me.aiming, "not across the driver")
	cmd.buttons = 0
	play.players.fired.disconnect(count)
	cmd.slot = 0
	await _wait(0.4)


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_swaps() -> void:
	DirAccess.remove_absolute(SAID)
	check(Game.host() == OK, "the district can be hosted")
	var r := await _car(0, "plover")
	r.life.t = 2
	r.life.f = 0
	life.tell(r)
	me.put(AT + Vector3(-6, 0, 6))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/car_life_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	await _wait(3.0)
	var t := r.xf() * Table.tail("plover") + Vector3(0, 0, 0.55)
	b.put(Vector3(t.x, AT.y + 0.05, t.z))
	await _until(func() -> bool: return FileAccess.file_exists(SAID), 80.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAID))
	OS.kill(pid)
	note("guest: %s" % JSON.stringify(x))
	check(x is Dictionary and int(x.tint) == 2, "a guest sees the tint")
	check(x is Dictionary and String(x.word) == "TAKE THE PLATE" and int(x.pocket) != 0 and Dossier.plate(r.id) == "", "takes the plate with 150 ms")
	check(x is Dictionary and String(x.plate) == "", "and sees that it is gone")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _up(), 15.0)
	play = get_tree().current_scene
	me = play.players.mine()
	life = play.life
	play.players.read_input = func() -> Cmd: return cmd
	cmd.stance = Body.Stance.CROUCH
	var out := {"tint": 0, "word": "", "pocket": 0, "plate": "?"}
	await _until(func() -> bool: return Net.clock.synced and play.players._stands(me) and _word("use") == "TAKE THE PLATE", 30.0)
	await _wait(0.6)
	out.word = _word("use")
	var o: Dictionary = life.offer(me)
	var r: Cars.Row = play.cars.rows.get(int(o.get("car", 0)))
	if r != null:
		out.tint = int(r.life.get("t", 0))
		await _work(8.0)
		await _until(func() -> bool: return Dossier.bare.has(r.id), 3.0)
		out.plate = Dossier.plate(r.id)
		out.pocket = int(life.pocket.get("plate", 0))
	var f := FileAccess.open(SAID + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(SAID + ".tmp", SAID)
	await _wait(5.0)
	get_tree().quit()
