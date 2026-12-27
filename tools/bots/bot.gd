extends Node
## Someone who plays by themselves: walks, drives, robs, smuggles and runs from the police, one goal after another, with
## nothing but buttons, pedals and words, like a person. So whatever it breaks is in the replay.
## It sees more than a person would, and it cheats at nothing. Add it to the tree once the scene is up.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Models := preload("res://src/vehicles/models.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Players := preload("res://src/actors/players.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Ways := preload("res://src/traffic/ways.gd")

signal goal_done(goal: String, how: String, s: float)      # how: ok, or why not

const GOALS := ["walk", "drive", "errands", "rob", "smuggle", "flee"]
const LONG := {"walk": 150.0, "drive": 200.0, "errands": 30.0, "rob": 240.0, "smuggle": 500.0, "flee": 240.0}      # s after which it gives up

var play: Node
var me: Body
var cmd := Cmd.new()
var dice := RandomNumberGenerator.new()
var goals: Array = GOALS
var goal := ""
var log: Array = []                # [s, goal, how, how long it took]
var stuck: Array = []              # [s, what it was doing, where, what the prompt said]
var ended := false
var resting := false               # and nothing of it runs any more
var _t := 0                        # physics steps
var _until := 0                    # the step this goal is given up at
var _why := ""
var _foot := 0                     # the last car we drove
const NOTHING := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var _pedals: Dictionary = {}


func setup(p_play: Node, p_seed: int) -> void:
	play = p_play
	me = play.players.mine()
	dice.seed = p_seed
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return NOTHING.merged(_pedals, true)


func _ready() -> void:
	process_physics_priority = -900    # before the bodies read what we press


func _physics_process(_dt: float) -> void:
	_t += 1


func run() -> void:
	while not ended:
		for g: String in goals:
			if ended:
				break
			goal = g
			_why = ""
			var t0 := _t
			_until = _t + int(float(LONG[g]) * 60.0)
			cmd = Cmd.new()
			await _whole()
			var how: String = await call("_" + g)
			if ended:
				break                      # time's up: this one doesn't count
			if _t >= _until:
				how = "took too long: " + how
			_let_go()
			log.append([roundf(t0 / 60.0), g, how, snappedf((_t - t0) / 60.0, 0.1)])
			goal_done.emit(g, how, (_t - t0) / 60.0)
			await _s(1.0)
	_let_go()
	resting = true


## Time's up. Wait for it before taking the scene away.
func stop() -> void:
	ended = true
	while not resting:
		await _step()


# ---------------------------------------------------------------------------------------------------------------- goals
func _walk() -> String:
	if not await _out_of_car():
		return "couldn't get out"
	for k in 3:
		var w: Object = play.residents.walks
		var goal_at: Vector3 = w.at[dice.randi_range(0, w.corners - 1)]
		for n in 600:
			if goal_at.distance_to(me.at()) < 160.0:
				break
			goal_at = w.at[dice.randi_range(0, w.corners - 1)]
		if not await _go(goal_at, 2.0):
			return "never got to %s, from %s" % [goal_at.round(), me.at().round()]
		if dice.randf() < 0.5 and me.prompt() != "":
			await _press(Cmd.B.USE)
	return "ok"


## What one does with menus and the phone. Those ask from the picture's side, between the ticks, like keys do.
func _errands() -> String:
	for ask: Callable in [
			func() -> void: play.phone.ask("puddle", "write", ["Anybody else up?"]),
			func() -> void: play.phone.ask("curbline", "order"),
			func() -> void: play.clothes.ask("outer"),
			func() -> void: play.masks.tap(),
			func() -> void: play.phone.ask("curbline", "cancel"),
			func() -> void: play.masks.tap()]:
		await get_tree().process_frame
		ask.call()
		await _s(0.7)
	return "ok" if str(Game.state.people.phones).contains("Anybody else up?") else "the phone didn't post it"


func _drive() -> String:
	var r := await _get_car()
	if r == null:
		return "no car: " + _why
	var to := _somewhere(250.0)
	return "ok" if await _ride(to, 15.0, 12.0) else "never got to %s, %s" % [to.round(), _why]


func _rob() -> String:
	var store: Holdup.Store = play.holdup.stores[0]
	if not await _out_of_car():
		return "couldn't get out"
	if store.phase != Holdup.P.QUIET or store.empty:
		return "ok, nothing to rob"
	if not play.residents.open.has(store.room.door):
		return "ok, closed"
	if not await _go(play.residents.walks.door(store.room.door), 1.5):
		return "never got to the store, at %s" % me.at().round()
	if not await _to(store.room.spot([-3.6, -2.7]), 0.6, 15.0):
		return "never got in, at %s" % me.at().round()
	cmd.slot = me.arms.has("harbor_9")
	if cmd.slot <= 0:
		return "ok, no gun"
	await _s(0.8)
	var had := Wallet.has(1)
	var t0 := _t
	while store.phase != Holdup.P.BAG and store.clerk != null and _t - t0 < 40 * 60 and _alive():
		_aim_at(store.clerk.at + Vector3.UP * 1.2)
		cmd.buttons = Cmd.B.AIM
		await _step()
	cmd.buttons = 0
	if not _alive():
		return "ok, shot"
	if store.phase == Holdup.P.BAG:
		await _to(store.room.spot([float(store.room.row.bag[0]), -1.6]), 0.5, 5.0)
		await _face(store.room.spot(store.room.row.bag))
		await _press(Cmd.B.USE)
		cmd.hands = Cmd.H.RELOAD
		await _s(0.3)
		cmd.hands = 0
		await _s(0.5)
	cmd.slot = 0
	await _to(store.room.spot([-3.6, -2.7]), 0.8, 10.0)
	await _to(play.residents.walks.before(store.room.door, 2.0), 0.8, 10.0)
	return await _lose_them() if _heat() > 0 else "ok, $%d" % (Wallet.has(1) - had)


func _smuggle() -> String:
	var runs: Runs = play.runs
	var pier := Vector3(-238.0, 3.76, 284.5)
	if runs.job.is_empty():
		var r := await _get_car()
		if r == null:
			return "no car: " + _why
		if not await _ride(pier, 13.0, 30.0):
			return "never got to the pier, " + _why
		if not await _out_of_car():
			return "couldn't get out"
		var c: Object = runs.skipper()
		if c == null or c.body == null:
			return "ok, no skipper today"
		if not await _to(c.body.at() + Vector3(1.4, 0, 0), 0.5, 30.0):
			return "never got to the skipper, at %s" % me.at().round()
		await _s(0.5)
		if runs.offers.is_empty():
			return "ok, no work"
		var least := 0
		for i in runs.offers.size():
			if int(runs.offers[i][1]) < int(runs.offers[least][1]):
				least = i
		runs.ask(Runs.id_of(0), least)
		await _s(1.0)
		if runs.job.is_empty():
			return "asked for the job and didn't get it"
	var car := _mine_near()
	if car == null:                    # it is somewhere else, or somebody has it
		var o: Cars.Row = play.cars.rows.get(_foot)
		_why = "the car is gone" if o == null else "the car is at %s, we are at %s, %.1f m/s, taken %s" % [o.at.round(), me.at().round(), o.vel.length(), not play.cars.vacant(o.id, 0)]
		var why := _why
		car = await _get_car()
		if car == null or not await _ride(pier, 13.0, 30.0) or not await _out_of_car():
			return "%s; then %s" % [why, _why]
	var tries := 0
	while int(runs.job.get("aboard", 0)) < int(runs.job.get("left", 0)) and tries < 8 and _t < _until:
		tries += 1
		await _one_case(car)
	if int(runs.job.get("aboard", 0)) == 0:
		return "no case in the trunk after %d tries: %s" % [tries, _why]
	if not await _get_in(car):
		return "couldn't get back in: " + _why
	var t0 := _t
	while (runs.runs.is_empty() or int(runs.runs[0].van) == 0) and _t - t0 < 15 * 60:
		await _step()
	if runs.runs.is_empty() or int(runs.runs[0].van) == 0:
		return "no buyer"
	var van: Cars.Row = play.cars.rows.get(int(runs.runs[0].van))
	if van == null:
		return "no van"
	if not await _ride(van.at, 13.0, 16.0):
		return "never got to the buyer, " + _why
	if not await _out_of_car():
		return "couldn't get out"
	for i in 6:
		if runs.job.is_empty() or play.loads.aboard(car.id).is_empty():
			break
		await _to_trunk(car)
		await _press(Cmd.B.USE)
		await _to_trunk(van)
		await _press(Cmd.B.USE)
	if not runs.job.is_empty() and int(runs.job.done) > 0:      # one got lost on the way: that's all we have
		await _settle_up()
	return "ok, paid" if runs.job.is_empty() else "at the buyer with %s left, %s of %s done" % [runs.job.left, runs.job.done, runs.job.n]


func _settle_up() -> void:
	var c: Object = null
	for r: Dictionary in play.runs.runs:
		c = play.runs.contacts.get(Runs.id_of(int(r.id)))
	if c == null or c.body == null:
		return
	await _to(c.body.at() + _flat(me.at() - c.body.at()).normalized() * 1.5, 0.5, 20.0)
	play.runs.ask(c.id, 0)
	await _s(1.0)


func _flee() -> String:
	if _heat() == 0:
		if me.mode != Body.Mode.RIDE and await _get_car() == null:
			return "no car: " + _why
		await _out_of_car()
		cmd.slot = me.arms.has("harbor_9")
		await _s(1.0)
		for i in 3:
			cmd.pitch = 0.6
			cmd.aim_pitch = 0.6
			cmd.buttons = Cmd.B.AIM
			await _s(0.4)
			cmd.hands = Cmd.H.FIRE
			await _s(0.1)
			cmd.hands = 0
			await _s(0.3)
		cmd = Cmd.new()
		await _s(6.0)
	if _heat() == 0:
		return "ok, nobody minded"
	return await _lose_them()


func _lose_them() -> String:
	var car := _mine_near()
	if car != null:
		await _get_in(car)
	while _heat() > 0 and _t < _until and _alive():
		if me.mode == Body.Mode.RIDE:
			await _ride(_somewhere(500.0), 24.0, 20.0, func() -> bool: return _heat() == 0)
		else:
			await _go(_somewhere(200.0), 3.0, Cmd.B.SPRINT)
		await _step()
	return "ok, lost them" if _heat() == 0 else "ok, they got us" if not _alive() else "still after us"


## Someone who joined only knows what the host tells them.
func _heat() -> int:
	return play.police.heat_of(1) if Net.is_host() else int(play.police.me.heat)


# ------------------------------------------------------------------------------------------------------------- on foot
func _alive() -> bool:
	return not ended and me.health > 0.0 and me.mode != Body.Mode.DOWN


## Back on our feet, out of the station.
func _whole() -> void:
	var t0 := _t
	while not ended and (not _alive() or me.stun > 0.0 or not play.players._stands(me)):
		await _step()
		if _t - t0 > 60 * 60:
			_stuck("down for a minute")
			return


## Along the sidewalks, like everyone.
func _go(to: Vector3, near: float, press: int = 0) -> bool:
	var fails := 0
	while _t < _until and _alive():
		var way: PackedVector3Array = play.police.path(me.at(), to)
		var ok := true
		for i in way.size():
			if not await _to(way[i], near if i == way.size() - 1 else 1.1, 6.0 + me.at().distance_to(way[i]) / 1.2, press):
				ok = false
				break
		if ok and _flat(me.at() - to).length() < near + 1.5:
			return true
		fails += 1
		if fails > 4:
			_stuck("walking to %s" % to.round())
			return false
	return false


## Straight there. Something in the way: a hop, then a step to the side.
func _to(to: Vector3, near: float, s: float, press: int = 0) -> bool:
	var t0 := _t
	var was := me.at()
	var slow := 0
	while _t - t0 < s * 60.0 and _alive() and _t < _until:
		var d := _flat(to - me.at())
		if d.length() < near:
			cmd.move = Vector2.ZERO
			cmd.buttons = 0
			return true
		cmd.yaw = atan2(-d.x, -d.z)
		cmd.aim_yaw = cmd.yaw
		cmd.move = Vector2(0, 1)
		cmd.buttons = press
		if _t % 45 == 0:
			slow = slow + 1 if me.at().distance_to(was) < 0.4 else 0
			was = me.at()
			if slow == 2:
				cmd.buttons = Cmd.B.JUMP
			elif slow > 2:
				cmd.move = Vector2(1.0 if dice.randf() < 0.5 else -1.0, 0.2 if slow < 6 else -0.6)
				await _s(0.7)
		await _step()
	cmd.move = Vector2.ZERO
	cmd.buttons = 0
	return false


func _face(to: Vector3) -> void:
	_aim_at(to)
	cmd.pitch = 0.0
	cmd.aim_pitch = 0.0
	await _s(0.25)


func _aim_at(to: Vector3) -> void:
	var d := to - (me.at() + Vector3.UP * 1.45)
	cmd.yaw = atan2(-d.x, -d.z)
	cmd.aim_yaw = cmd.yaw
	cmd.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	cmd.aim_pitch = cmd.pitch


func _press(b: int) -> void:
	cmd.move = Vector2.ZERO
	cmd.buttons = b
	await _s(0.15)
	cmd.buttons = 0
	await _s(0.45)


func _let_go() -> void:
	cmd = Cmd.new()
	_pedals = {"brake": 0.8}


func _one_case(car: Cars.Row) -> void:
	var loads: Loads = play.loads
	var best: Loads.Load = null
	for l: Loads.Load in loads.all.values():
		if int(l.rec.car) != 0 or int(l.rec.run) == 0:
			continue
		var p := loads.place(l)
		if best == null or p.y > loads.place(best).y + 0.1 or absf(p.y - loads.place(best).y) < 0.1 and p.distance_to(me.at()) < loads.place(best).distance_to(me.at()):
			best = l
	if best == null:
		_why = "no case to be seen"
		return
	if me.holds == 0:
		var at := loads.place(best)
		if not await _to(at + _flat(me.at() - at).normalized() * 0.85, 0.3, 25.0):
			_why = "couldn't get to the case at %s, stood at %s" % [at.round(), me.at().round()]
			return
		await _face(at)
		await _press(Cmd.B.USE)
	if me.holds == 0:
		_why = "couldn't pick it up ('%s')" % me.prompt()
		return
	if not await _to_trunk(car):
		_why = "couldn't get to the trunk, at %s" % me.at().round()
		return
	await _press(Cmd.B.USE)


## Round the car, not through it.
func _to_trunk(car: Cars.Row) -> bool:
	var back := car.xf() * (Loads.behind(car.model) + Vector3(0, 0, 0.3))
	var l := car.xf().affine_inverse() * me.at()
	if l.z < Loads.behind(car.model).z - 0.6:
		await _to(car.xf() * Vector3(2.4 * (1.0 if l.x > 0.0 else -1.0), 0, Loads.behind(car.model).z + 0.8), 0.5, 15.0)
	var ok := await _to(back, 0.3, 15.0)
	await _face(car.at)
	return ok


# --------------------------------------------------------------------------------------------------------- at the wheel
## The last one we drove, when it still stands close by.
func _mine_near() -> Cars.Row:
	var r: Cars.Row = play.cars.rows.get(_foot)
	return r if r != null and r.at.distance_to(me.at()) < 60.0 and r.vel.length() < 1.0 and play.cars.vacant(r.id, 0) else null


## Into the nearest parked car that will do.
func _get_car() -> Cars.Row:
	if me.mode == Body.Mode.RIDE:
		return play.cars.mine()
	var no: Dictionary = {}
	for n in 4:
		var best := _mine_near() if n == 0 else null
		if best == null:
			for r: Cars.Row in play.cars.rows.values():
				if r.trip != null or r.npc or r.keep or not r.riders.is_empty() or r.vel.length() > 0.1 or no.has(r.id) or bool(Models.row(r.model).shape.get("police", false)) or r.sec & Lock.TIER > 1 or r.sec & (Lock.CLAMP | Lock.DOG):
					continue
				if best == null or r.at.distance_to(me.at()) < best.at.distance_to(me.at()):
					best = r
		if best == null:
			_why = "none parked"
			return null
		no[best.id] = true
		if best.at.distance_to(me.at()) > 30.0 and not await _go(best.at, 9.0):
			continue
		if await _get_in(best):
			if await _start_it(best):
				return best
			await _out_of_car()
	return null


func _get_in(r: Cars.Row) -> bool:
	for n in 3:
		if not play.cars.rows.has(r.id):
			_why = "it's gone"
			return false
		var l := r.xf().affine_inverse() * me.at()
		var half: float = float(Models.row(r.model).shape.nose) + 0.8
		if l.x > 0.0:                  # we're on the other side: round the front or the back
			var end := half * (1.0 if l.z > 0.0 else -1.0)
			await _to(r.xf() * Vector3(2.0, 0, end), 0.6, 10.0)
			await _to(r.xf() * Vector3(-1.9, 0, end), 0.6, 10.0)
		await _to(r.xf() * Vector3(-1.35, 0, 0.1), 0.35, 12.0)
		await _face(r.at)
		var way := "%s at %s, its middle %s" % [me.prompt(), me.at().round(), r.at.round()]
		await _open_it(r)
		var t0 := _t
		while _t - t0 < 5 * 60 and not (me.mode == Body.Mode.RIDE and me.way_t >= 1.0):
			await _step()
			if me.mode != Body.Mode.RIDE and _t - t0 > 90:
				break
		if me.mode == Body.Mode.RIDE:
			_foot = me.ride
			return true
		_why = "the door didn't open ('%s')" % way
	return false


## Hand on the door. Locked: the slim jim, or the window for the clumsy.
func _open_it(r: Cars.Row) -> void:
	await _press(Cmd.B.ENTER)
	if r.sec & Lock.LOCKED == 0 or me.keys.has(r.id):
		return
	await _s(1.0)
	if r.sec & Lock.LOCKED == 0:
		return
	if r.sec & Lock.STUCK or Lock.slim(r.id, r.sec, me.knack) <= 0.0 or dice.randf() < 0.3:
		await _press(Cmd.B.USE)
		await _s(1.0)
		return
	var t0 := _t
	cmd.buttons = Cmd.B.ENTER
	while _t - t0 < 10 * 60 and _alive():
		await _step()
		if me.mode == Body.Mode.BREAK and me.clicks(play.cars.lock(r.id, me)) or me.mode != Body.Mode.BREAK and _t - t0 > 20:
			break
	cmd.buttons = 0


## Without a key: the visor, the wires. false: it wants its key.
func _start_it(r: Cars.Row) -> bool:
	var t0 := _t
	while r.sec & Lock.COLD and me.mode == Body.Mode.RIDE and _t - t0 < 20 * 60:
		if Lock.word(r.sec, me.keys.has(r.id))[0] == "":
			_why = "an immobilizer"
			break
		cmd.buttons = Cmd.B.USE
		await _step()
	cmd.buttons = 0
	return r.sec & Lock.COLD == 0 and me.mode == Body.Mode.RIDE


func _out_of_car() -> bool:
	if me.mode != Body.Mode.RIDE:
		return true
	_pedals = {"brake": 1.0}
	var t0 := _t
	while me.mode == Body.Mode.RIDE and _t - t0 < 12 * 60:
		var r: Cars.Row = play.cars.mine()
		if r == null or r.vel.length() < 0.5:
			await _press(Cmd.B.ENTER)
			await _s(1.0)
		await _step()
	return me.mode != Body.Mode.RIDE


## A spot on some street, at least that far off.
func _somewhere(far: float) -> Vector3:
	var lanes: Array = play.town.ways().lanes
	for n in 900:
		var p: Ways.Piece = lanes[dice.randi() % lanes.size()]
		var at: Vector3 = p.at(p.length * 0.5)[0]
		if not p.ends and at.distance_to(me.at()) > far and at.distance_to(me.at()) < far + 500.0:
			return at
	return Vector3(-212, 4, 200)


func _way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	var police: Object = play.police
	var a: Array = police._lane_near(from, false)
	var b: Array = police._lane_near(to, false)
	if a.is_empty() or b.is_empty():
		return out
	var p: Ways.Piece = a[0]
	var s := float(a[1]) + 7.0
	var list: PackedInt32Array = play.town.graph.route(p.lane, (b[0] as Ways.Piece).lane)
	for l in list:
		var q: Ways.Piece = play.town.ways().by_lane.get(l)
		if q == null or q == p:
			continue
		s = _along(p, s, p.length, out)
		for t: Ways.Piece in p.next:
			if t.turn and t.to == q:
				_along(t, 0.0, t.length, out)
				break
		p = q
		s = 0.0
	_along(p, s, float(b[1]), out)
	return out


static func _along(p: Ways.Piece, a: float, b: float, out: PackedVector3Array) -> float:
	var s := a
	while s < b:
		out.append(p.at(s)[0])
		s += 4.0
	return s


## There, on the road. Brakes for what is in front, and goes round what stays there.
func _ride(to: Vector3, top: float, near: float, enough: Callable = Callable()) -> bool:
	var p := Pilot.new()
	p.world = play.world
	p.top = top
	p.lever = play.cars.act
	var hold := 0.0                    # s behind something
	var back := 0.0                    # s it still reverses
	var side := 1.0
	var tries := 0
	var fresh := true
	while _t < _until and _alive():
		var r: Cars.Row = play.cars.mine()
		if r == null or r.car == null:
			_why = "not in the car any more"
			return false
		if enough.is_valid() and bool(enough.call()):
			return true
		if r.at.distance_to(to) < near or p.done and not fresh and r.at.distance_to(to) < near + 40.0:
			_pedals = {"brake": 0.9}
			if r.vel.length() < 0.4:
				return true
			await _step()
			continue
		if fresh or p.done:
			fresh = false
			tries += 1
			if tries > 14:
				_stuck("driving to %s" % to.round())
				_why = "gave up at %s" % r.at.round()
				return false
			p.points = _way(r.at, to)
			p.at = 1
			p.done = p.points.size() < 2
			if p.done:
				_why = "no way from %s" % r.at.round()
				return false
		var c: Object = r.car
		if back > 0.0:
			back -= 1.0 / 60.0
			if c.manual():
				if c.drivetrain.gear >= 0 and _t % 20 == 0:
					play.cars.act("gear_down")
				_pedals = {"steer": side, "throttle": 0.5, "keys": false}
			else:
				_pedals = {"steer": side, "brake": 0.6, "keys": false}      # held at a standstill, an automatic goes into reverse
			if back <= 0.0:
				fresh = true
			await _step()
			continue
		p.drive(c, 1.0 / 60.0)
		_pedals = {"steer": c.steer_input, "throttle": c.throttle_input, "brake": c.brake_input, "start": not c.drivetrain.running and _t % 120 < 60}
		var free := _free(r)
		if free < maxf(r.vel.length() * r.vel.length() / 10.0, 0.0) + 2.5:
			_pedals.throttle = 0.0
			_pedals.brake = 0.7
		hold = hold + 1.0 / 60.0 if r.vel.length() < 0.4 else maxf(hold - 0.05, 0.0)
		if hold > (25.0 if free < 4.0 and _heat() == 0 else 3.0):
			hold = 0.0
			back = 1.6
			side = 1.0 if dice.randf() < 0.5 else -1.0
		await _step()
	_why = "ran out of time" if _alive() else "down"
	return false


## m of road in front of the bumper before the next car or person.
func _free(r: Cars.Row) -> float:
	var best := 60.0
	var inv := r.xf().affine_inverse()
	var nose := float(Models.row(r.model).shape.nose)
	for o: Cars.Row in play.cars.rows.values():
		if o == r or o.at.distance_squared_to(r.at) > 3600.0:
			continue
		var l: Vector3 = inv * o.at
		if l.z < 0.0 and absf(l.x) < 1.9 and absf(l.y) < 2.5:
			best = minf(best, -l.z - nose - 2.2)
	for id: int in play.players.strays:
		var l: Vector3 = inv * (play.players.strays[id] as Body).at()
		if l.z < 0.0 and absf(l.x) < 1.5 and absf(l.y) < 2.5:
			best = minf(best, -l.z - nose)
	return best


# --------------------------------------------------------------------------------------------------------------- time
func _step() -> void:
	await get_tree().physics_frame


func _s(s: float) -> void:
	for i in int(s * 60.0):
		await _step()


func _stuck(what: String) -> void:
	stuck.append([roundf(_t / 60.0), goal + ": " + what, str(me.at().round()), me.prompt()])


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
