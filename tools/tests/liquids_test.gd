extends "res://tools/tests/test_base.gd"
## Spills and fire (docs/systems/liquids.md): the rules on made-up ground, then in the street: what bullets let out of barrels
## and cars, a trail that burns along, a tank that goes up, oil under tires, a can of gas, and a guest with the same puddles.
## `-- only <part ...>` runs just those: rules slope same drum car trail boom oil can hydrant blood cost guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Models := preload("res://src/vehicles/models.gd")
const Tow := preload("res://src/vehicles/tow.gd")
const Players := preload("res://src/actors/players.gd")
const Spill := preload("res://src/world/spill.gd")
const Liquids := preload("res://src/world/liquids.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/liquids.json"
const AT := Vector3(-226.0, 3.9, 60.0)

var play: Node
var me: Body
var liquids: Liquids
var cmd := Cmd.new()


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	Liquids.prepare()
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	var want := func(p: String) -> bool: return parts.is_empty() or parts.has(p)
	for p: Array in [["rules", _rules], ["slope", _slope], ["same", _same]]:
		if want.call(p[0]):
			(p[1] as Callable).call()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.left.clear()
	Game.state.props["moved"] = {}
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	await _to(AT)
	for p: Array in [["drum", _drum], ["car", _car], ["trail", _trail], ["boom", _boom], ["oil", _oil], ["rain", _rain], ["can", _can], ["hydrant", _hydrant], ["blood", _blood], ["cost", _cost], ["guest", _guest_sees]]:
		if want.call(p[0]):
			cmd = Cmd.new()
			_dry()
			await (p[1] as Callable).call()
	note("liquids %.3f ms, at most %.3f" % [Cost.avg(&"liquids"), Cost.peak(&"liquids")])
	Game.to_menu()
	await get_tree().process_frame
	done("LIQUIDS")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	liquids = play.liquids


func _to(at: Vector3) -> void:
	me.put(at)
	me.velocity = Vector3.ZERO
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	await _wait(0.3)


func _dry() -> void:
	for n: int in liquids.pools.keys():
		liquids._forget(n)
	liquids._drums.clear()
	liquids._leaks.clear()
	liquids._heat.clear()
	liquids.alight.clear()
	liquids.flames.clear()
	me.health = 100.0
	play.combat.wounds[Players.id_of(1)].health = 100.0


func _holds(kind: String) -> int:
	var sum := 0
	for p: Spill in liquids.pools.values():
		sum += p.total() if p.kind == kind else 0
	return sum


# --------------------------------------------------------------------------------------------------------- made-up ground
static func _tilted(_from: Vector2i, to: Vector2i, _h: int) -> Array:
	return [-to.x * 20, false]         # 4 cm a meter, down towards x


static func _box(_from: Vector2i, to: Vector2i, _h: int) -> Array:
	return [Spill.NONE if maxi(absi(to.x), absi(to.y)) > 3 else 0, false]


func _made(kind: String, ground: Callable) -> Spill:
	var p := Spill.new(1, kind, Liquids.table.rows[kind])
	p.ground = ground
	return p


func _rules() -> void:
	var p := _made("water", _box)
	p.drop(Vector2i.ZERO, 0.0, 49000)
	for n in 20:
		p.go()
	check(p.total() == 49000 and p.squares.size() == 49, "in a tub nothing gets lost: %d ml on %d squares" % [p.total(), p.squares.size()])
	for n in 120:
		p.go()
	check(Array(p.ml).max() - Array(p.ml).min() < 120, "and it finds its level: %d to %d ml" % [Array(p.ml).min(), Array(p.ml).max()])
	var steps := 0
	while not p.dry() and steps < 20000:
		p.go()
		steps += 1
	check(p.dry(), "after %.0f min it is dry" % (steps * 0.2 / 60.0))
	var oil := _made("oil", _box)
	oil.drop(Vector2i.ZERO, 0.0, 1500)
	var gas := _made("gas", _box)
	gas.drop(Vector2i.ZERO, 0.0, 1500)
	for n in 10:
		oil.go()
		gas.go()
	var wet := func(x: Spill) -> int: return Array(x.ml).filter(func(m: int) -> bool: return m > 0).size()
	check(wet.call(oil) < wet.call(gas), "oil is slower than gas: %d and %d squares" % [wet.call(oil), wet.call(gas)])


## A fuel spill on a slope: downhill, lit at the bottom, burns up to the top and out.
func _slope() -> void:
	var p := _made("gas", _tilted)
	p.drop(Vector2i.ZERO, 0.0, 12000)
	for n in 60:
		p.go()
	var down := 0
	var up := 0
	for i in p.squares.size():
		if p.ml[i] >= Spill.LEAST:
			down = maxi(down, p.squares[i].x)
			up = mini(up, p.squares[i].x)
	check(down >= 8 and up >= -2, "it runs downhill: %.1f m down, %.1f up" % [down * 0.5, -up * 0.5])
	var foot := -1
	for i in p.squares.size():
		if p.squares[i].x == down and p.can_light(i):
			foot = i
	var wet := Array(p.ml).filter(func(m: int) -> bool: return m >= Spill.LEAST).size()
	p.light(foot)
	var first := -1
	var most := 0
	for n in 1500:
		p.go()
		most = maxi(most, p.lit.size())
		if first < 0 and p.fire[p.index[Vector2i.ZERO]] != 0:
			first = n
		if p.lit.is_empty():
			check(true, "out after %.0f s" % (n * 0.2))
			break
	check(first > 0 and first < 60, "the fire is at the top after %.1f s" % (first * 0.2))
	check(p.lit.is_empty() and most > wet / 2 and Array(p.burnt).count(1) >= wet * 0.9, "%d of %d wet squares burned" % [Array(p.burnt).count(1), wet])


## Two machines, the same words at the same steps.
func _same() -> void:
	var a := _made("gas", _tilted)
	var b := _made("gas", _tilted)
	for n in 200:
		if n % 7 == 0 and n < 100:
			for p: Spill in [a, b]:
				p.drop(Vector2i(n % 3, n % 2), 0.0, 400)
		if n == 90:
			for p: Spill in [a, b]:
				p.light(4)
		a.go()
		b.go()
		if n == 120:                   # one of them starts over from a letter
			var c := _made("gas", _tilted)
			c.unpack(bytes_to_var(var_to_bytes(a.pack())))
			b = c
	check(a.mark() == b.mark() and a.burnt == b.burnt, "the same puddle, square by square, also for who came late")


# -------------------------------------------------------------------------------------------------------------- the street
## A barrel with the wanted thing in it, laid before us.
func _barrel(kind: String, at: Vector3) -> int:
	for i in play.props.spares:
		if String(play.props.list[i][0]) == "barrel" and Liquids.drum_of(i) == kind and not play.props.broken(i):
			play.props.lay(i, at, 0.0)
			Game.state.left.get_or_add("drums", {}).erase(i)
			return i
	return -1


func _shoot(at: Vector3, to: Vector3) -> void:
	var s := Liquids.Combat.Ballistics.Bullet.new()
	s.shooter = Players.id_of(1)
	s.mass = 0.008
	s.vel = (to - at).normalized() * 360.0
	play.combat.struck.emit(to, -s.vel.normalized(), "sheet_metal", "in", s)


func _drum() -> void:
	var kinds := {}
	for i in 400:
		kinds[Liquids.drum_of(i)] = true
	check(kinds.size() == 7, "barrels with all sorts in them: %s" % [kinds.keys()])
	var i := -1
	var kind := ""
	for k: String in ["gas", "diesel", "oil", "water", "paint", "beer"]:
		i = _barrel(k, AT + Vector3(0, 0.05, -3.0))
		kind = k
		if i >= 0:
			break
	if i < 0:
		check(false, "there is a barrel with something in it")
		return
	await _wait(0.8)
	var mid: Vector3 = play.props.place(i).origin + Vector3(0, 0.44, 0.29)
	_shoot(AT + Vector3.UP, mid)
	check(liquids._drums.has(i), "a hole in a barrel of %s" % kind)
	await _until(func() -> bool: return _holds(kind) > 3000, 12.0)
	check(_holds(kind) > 3000, "it runs out: %d ml on the ground" % _holds(kind))
	liquids._drums[i][0] = 9000
	await _until(func() -> bool: return not liquids._drums.has(i), 8.0)
	var rest := int(Game.state.left.drums[i])
	check(absi(rest - 30000) < 3500, "and stops at the hole: %d of 60 l are still in there" % (rest / 1000))
	play.props.take_away(i)


func _put_car(at: Vector3) -> Cars.Row:
	var r: Cars.Row = play.cars.add("plover", 0, at, 0.0)
	r.sec = 0
	return r


func _car() -> void:
	var r := _put_car(AT + Vector3(-4.5, 0, -3.0))
	await _until(func() -> bool: return r.car != null, 5.0)
	await _wait(1.0)
	var s: Dictionary = Models.row("plover").shape
	r.car.fuel_l = 30.0
	var had: float = r.car.fuel_l
	play.cars.bodywork.deal(r, Dents.shot("plover", Vector3(float(s.width) * 0.5, -0.05, float(s.back) - 0.7), Vector3.LEFT, 255))
	check(liquids._leaks.has(r.id) and liquids._leaks[r.id].has("gas"), "a bullet low in the back: the tank leaks")
	await _wait(4.0)
	check(_holds("gas") > 600 and r.car.fuel_l < had - 0.5, "%d ml in the street, %.1f l less in the tank" % [_holds("gas"), had - r.car.fuel_l])
	play.cars.bodywork.deal(r, Dents.shot("plover", Vector3(0, 0.1, float(s.nose)), Vector3.BACK, 255))
	await _wait(1.5)
	check(_holds("coolant") > 100, "and one in the radiator")
	play.cars.remove(r.id)


## A line of gas, lit at one end.
func _trail() -> void:
	for k in 24:
		liquids.spill("gas", AT + Vector3(0.0, 0.1, -3.0 - k * 0.45), 420)
	await _wait(1.0)
	check(_holds("gas") > 9000 and liquids.pools.size() == 1, "one trail, %d ml" % _holds("gas"))
	me.put(AT + Vector3(0, 0, -2.0))
	me.arms.cur = Liquids.Arms.Slot.FISTS
	cmd.stance = Body.Stance.CROUCH
	await _wait(1.0)
	check(me.prompt() == "LIGHT IT", "crouched at its end: '%s'" % me.prompt())
	cmd.buttons = Cmd.B.USE
	await _wait(0.1)
	cmd.buttons = 0
	me.put(AT + Vector3(6, 0, -2.0))
	cmd.stance = 0
	check(not liquids.flames.is_empty() or not (liquids.pools.values()[0] as Spill).lit.is_empty(), "it burns")
	var far := AT + Vector3(0, 0, -3.0 - 22 * 0.45)
	var t0 := Clock.play_s
	await _until(func() -> bool: return liquids.burning(far), 20.0)
	check(liquids.burning(far), "and has run to the other end after %.1f s" % (Clock.play_s - t0))
	me.put(AT + Vector3(0, 0, -5.0))
	await _wait(1.2)
	check(me.health < 95.0 and liquids.alight.has(Players.id_of(1)), "standing in it hurts: %.0f left" % me.health)
	me.put(AT + Vector3(8, 0, 0))
	await _until(func() -> bool: return liquids.alight.is_empty(), 6.0)
	check(liquids.alight.is_empty() and me.health > 0.0, "and one stops burning")
	var others: Array = []
	for i in 5:                        # each has their own nerves
		var id: int = (Players.Ids.Kind.PERSON << Players.Ids.SHIFT) | (0x800000 + 6000 + i)
		var there := AT + Vector3(12 + i * 1.5, 0, 6)
		play.strays.lend(id, there, 0.0, Vector3.ZERO, there + Vector3(0, 0, -5))
		others.append(play.strays.players.strays[id])
		liquids.alight[id] = Liquids.ALIGHT
	await _wait(0.3)
	check(others.any(func(b: Body) -> bool: return Vector2(b.velocity.x, b.velocity.z).length() > 1.5), "somebody on fire runs")
	var rolled := {}
	await _until(func() -> bool:
		for b: Body in others:
			if b.stance == Body.Stance.PRONE and b.mode == Body.Mode.GROUND:
				rolled[b] = true
		return liquids.alight.is_empty(), 6.0)
	check(rolled.size() >= 4 and liquids.alight.is_empty(), "then drops and rolls until it is out (%d of 5)" % rolled.size())
	check(others.all(func(b: Body) -> bool: return b.health > 25.0), "which saves them (%s)" % [others.map(func(b: Body) -> int: return int(b.health))])
	await _until(func() -> bool: return liquids.flames.is_empty(), 90.0)
	check(liquids.flames.is_empty(), "it burns out")


func _boom() -> void:
	me.put(AT + Vector3(16, 0, 0))
	var at := AT + Vector3(-2.0, 0, -4.0)
	var r := _put_car(at)
	var o := _put_car(at + Vector3(3.6, 0, 0))
	await _until(func() -> bool: return r.car != null and o.car != null, 5.0)
	await _wait(1.0)
	var heard := [0]
	liquids.boomed.connect(func(_a: Vector3, _p: float) -> void: heard[0] += 1)
	liquids.spill("gas", at + Vector3(0, 0.1, 1.2), 6000)
	await _wait(1.0)
	liquids.ignite(at + Vector3(0, 0, 1.2), 2.0, Players.id_of(1))
	await _until(func() -> bool: return r.theft.has("burnt"), 25.0)
	check(r.theft.has("burnt") and heard[0] >= 1, "a car in the flames goes up")
	await _wait(1.0)
	check(r.color == Models.BURNT and r.car.drivetrain.seized and Tow.wreck(r), "black, dead, and one for the tow truck")
	check(o.shape != null and o.shape.number > 0, "the one beside it got its share")
	check(me.health > 60.0, "sixteen meters off it is only loud: %.0f" % me.health)
	var before := me.health
	liquids.blast(me.at() + Vector3(2.5, 0.3, 0), 1.0, 0)
	await _wait(0.3)
	check(me.health < before - 30.0, "next to it it isn't: %.0f" % me.health)
	play.cars.remove(r.id)
	play.cars.remove(o.id)
	await _wait(2.5)


func _oil() -> void:
	var at := AT + Vector3(0, 0, -5.0)
	var dry := Underfoot.grease(play.world.from_world(at.x, at.y, at.z))
	liquids.spill("oil", at + Vector3.UP * 0.1, 3000)
	await _wait(1.0)
	var low: int = (liquids.pools.values()[0] as Spill).high[0]
	check(dry == 1.0 and Underfoot.grease(play.world.from_world(at.x, low / 1000.0, at.z)) < 0.4, "a tire has %.2f of its grip left on oil" % Underfoot.grease(play.world.from_world(at.x, low / 1000.0, at.z)))
	me.put(AT + Vector3(0, 0, -1.0))
	me.yaw = 0.0
	cmd.yaw = 0.0
	cmd.move = Vector2(0, 1)
	cmd.buttons = Cmd.B.SPRINT
	var had := int(liquids.used.slipped)
	await _until(func() -> bool: return int(liquids.used.slipped) > had, 5.0)
	check(int(liquids.used.slipped) > had, "who runs across it falls")
	cmd = Cmd.new()
	await _wait(2.0)


## The same fire twice: in the dry, and in a downpour.
func _rain() -> void:
	var w: Node = play.weather
	var was: float = w.values.rain
	var left: Array[int] = []
	for rain: float in [0.0, 1.0]:
		await _wait(0.4)
		var at := AT + Vector3(0, 0, -5.0)
		for k in 6:                    # one alone outlives five seconds of rain every fifth time
			liquids.spill("embers", at + Vector3((k - 2.5) * 1.6, 0.1, 0), 2200)
		await _wait(0.8)
		w.values.rain = rain
		for p: Spill in liquids.pools.values():
			liquids._do(p, ["l", 0])
		await _wait(4.0)
		var burning := liquids.flames.size()
		for k in 5:
			w.values.rain = rain
			await _wait(1.0)
		note("%.0f rain: %d squares burn, then %d, %d put out" % [rain, burning, liquids.flames.size(), int(liquids.used.get("rained", 0))])
		left.append(liquids.flames.size())
		if rain == 0.0:
			check(int(liquids.used.get("rained", 0)) == 0, "nothing puts it out in the dry")
		for p: int in liquids.pools.keys():
			liquids.pools.erase(p)
		liquids.flames.clear()
	w.values.rain = was
	check(int(liquids.used.get("rained", 0)) > 0 and left[1] < maxi(left[0], 1), "rain does")


func _can() -> void:
	var l: RefCounted = play.loads.make("jerrycan", AT + Vector3(0, 0.2, 1.0), 0.0)
	check(play.loads.bags.put_in(l, "gas", 80) == 80 and play.loads.bags.put_in(l, "cash", 5) == 0, "20 l of gas in a can, and nothing else")
	await _wait(0.4)
	me.put(AT)
	me.yaw = 0.0
	me.holds = l.n + 1
	await _wait(0.5)
	check(String(play.loads.inside(me.holds)).begins_with("POUR"), "'%s'" % play.loads.inside(me.holds))
	cmd.hands = Cmd.H.RELOAD
	await _wait(0.1)
	cmd.hands = 0
	cmd.move = Vector2(0, 1)
	await _wait(4.0)
	cmd.move = Vector2.ZERO
	check(_holds("gas") > 1800 and int(l.rec.stacks[0][1]) < 74, "poured while walking: %d ml, %.1f l left" % [_holds("gas"), int(l.rec.stacks[0][1]) * 0.25])
	cmd.hands = Cmd.H.RELOAD
	await _wait(0.1)
	cmd.hands = 0
	await _wait(0.3)
	var now := _holds("gas")
	await _wait(1.0)
	check(_holds("gas") <= now, "and stopped")
	play.loads.destroy(l, "tidied")
	await _wait(0.3)


func _hydrant() -> void:
	var i := -1
	for n in play.props.spares:
		if String(play.props.list[n][0]) == "hydrant" and not play.props.broken(n):
			i = n
			break
	await _to(play.props.home[i].origin + Vector3(3.0, 0.3, 0))
	await _until(func() -> bool: return play.props.live.has(i), 5.0)
	play.props.loosen(i)
	await _until(func() -> bool: return _holds("water") > 30000, 15.0)
	var wet := 0
	for p: Spill in liquids.pools.values():
		wet += Array(p.ml).filter(func(m: int) -> bool: return m > p.film).size()
	check(_holds("water") > 30000 and wet > 40, "a hydrant floods the street: %d l on %d squares" % [_holds("water") / 1000, wet])
	play.props.moved.erase(i)
	await _to(AT)


func _blood() -> void:
	liquids._wounds[99] = 0
	var one: RefCounted = play.residents.folk.all[7]
	var b: Body = play.strays.lend(one.id, AT + Vector3(0, 0, -3), 0.0, Vector3.ZERO, AT)
	await _wait(0.4)
	play.combat.burn(one.id, 500.0, 0)
	await _until(func() -> bool: return _holds("blood") > 400, 12.0)
	check(b != null and _holds("blood") > 400, "who dies bleeds: %d ml" % _holds("blood"))


func _cost() -> void:
	var kinds: Array = ["gas", "water", "oil", "beer"]
	for k in 20:
		var p: Vector3 = AT + Vector3((k % 2) * 5.0 - 2.0, 0.1, -20.0 + (k / 2) * 5.0)
		liquids.spill(kinds[k % 4], p, 9000)
	check(liquids.pools.size() >= 12, "%d spills at once" % liquids.pools.size())
	await _wait(2.0)
	var sum := 0.0
	for n in 240:
		var t0 := Time.get_ticks_usec()
		liquids._tick(Clock.DT)
		sum += Time.get_ticks_usec() - t0
		await get_tree().physics_frame
	check(sum / 240_000.0 < 0.5, "%d spills cost %.3f ms a tick" % [liquids.pools.size(), sum / 240_000.0])


# ------------------------------------------------------------------------------------------------------------- two machines
func _guest_sees() -> void:
	me.put(AT)
	liquids.spill("gas", AT + Vector3(0, 0.1, -5.0), 5000)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/liquids_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2) and Net.is_ready(2), 60.0)
	if not play.players.bodies.has(2):
		check(false, "the guest gets in")
		OS.kill(pid)
		return
	await _wait(3.0)
	for k in 14:
		liquids.spill("gas", AT + Vector3(0, 0.1, -5.5 - k * 0.45), 500)
		await _wait(0.12)
	await _wait(2.0)
	var p: Spill = null
	for x: Spill in liquids.pools.values():
		p = x if x.kind == "gas" else p
	liquids.ignite(AT + Vector3(0, 0, -5.0), 2.0, 0)
	await _until(func() -> bool: return p.lit.is_empty() and Array(p.burnt).count(1) > 10, 60.0)
	var burnt := {}
	for i in p.squares.size():
		if p.burnt[i]:
			burnt[p.squares[i]] = true
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	await _wait(0.3)
	var x: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else {}
	check(not x.is_empty(), "the guest writes home")
	if x.is_empty():
		return
	check(int(x.first) > 0, "it knows the puddle from before: %d squares" % int(x.first))
	var off := 0
	for s: Array in x.burnt:
		var near := false
		for a in range(-1, 2):
			for b in range(-1, 2):
				near = near or burnt.has(Vector2i(int(s[0]) + a, int(s[1]) + b))
		off += int(not near)
	check(off == 0 and absi((x.burnt as Array).size() - burnt.size()) <= 2, "the same squares burned: %d here, %d there" % [burnt.size(), (x.burnt as Array).size()])
	note("the guest asked for a whole puddle %d times, %d differences" % [int(liquids.used.asked), int(x.asked)])


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.06
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 40.0)
	if _scene() != "Play":
		get_tree().quit(1)
		return
	_find()
	await _until(func() -> bool: return not liquids.pools.is_empty(), 20.0)
	var first := 0
	for p: Spill in liquids.pools.values():
		first += p.squares.size()
	var some := func() -> Spill:
		for p: Spill in liquids.pools.values():
			if p.kind == "gas":
				return p
		return null
	await _until(func() -> bool:
		var p: Spill = some.call()
		return p != null and not p.lit.is_empty(), 40.0)
	await _until(func() -> bool:
		var p: Spill = some.call()
		return p == null or p.lit.is_empty(), 60.0)
	await _wait(1.0)
	var p: Spill = some.call()
	var burnt: Array = []
	if p != null:
		for i in p.squares.size():
			if p.burnt[i]:
				burnt.append([p.squares[i].x, p.squares[i].y])
	DirAccess.make_dir_recursive_absolute("user://tests")
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify({"first": first, "burnt": burnt, "asked": liquids.used.asked}))
	f.close()
	await _wait(1.0)
	get_tree().quit()


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	for n in maxi(ceili(s * Engine.physics_ticks_per_second), 1):      # the game's seconds: a busy machine has shorter ones
		await get_tree().physics_frame


func _until(ok: Callable, s: float) -> void:
	var t0 := Engine.get_physics_frames()
	while not bool(ok.call()) and Engine.get_physics_frames() - t0 < s * Engine.physics_ticks_per_second:
		await get_tree().process_frame
