extends "res://tools/tests/store_test.gd"
## The jeweler (src/crime/cases.gd) and dye packs (src/economy/dye.gd), on the waterfront: glass that breaks from a fist, a
## bar and a bullet, trays that come out one by one, a robbery by day and what the safe has by night, new glass some days
## later; packs that are pulled out, thrown away late, or go off in the hands, in a pocket and in a car; what is red then,
## who minds and who still buys it; and a guest who sees and does it too. `-- only <part ...>`.

const Cases := preload("res://src/crime/cases.gd")
const Dye := preload("res://src/economy/dye.gd")
const Cash := preload("res://src/economy/cash.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Players := preload("res://src/actors/players.gd")
const Minds := preload("res://src/pop/minds.gd")

var cases: Cases
var dye: Dye
var pops: Array = []


func _title() -> String:
	return "JEWELER"


func _cheap() -> void:
	var both := Cost.avg(&"cases") + Cost.avg(&"dye")
	check(both < 0.1, "the glass and the packs cost %.3f ms a frame" % both)


func _parts() -> Array:
	cases = play.cases
	dye = play.dye
	dye.popped.connect(func(at: Vector3, car: int) -> void: pops.append([at, car]))
	dye.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	return [["room", _room], ["glass", _glass], ["night", _night], ["raid", _raid], ["pull", _pull], ["hands", _hands], ["pocket", _pocket], ["car", _car], ["bag", _bags], ["red", _red], ["guest", _guest_sees]]


func _shop_of(kind: String) -> Vault.Place:
	return vault.all.filter(func(p: Vault.Place) -> bool: return p.kind == kind)[0]


## Inside, the shop loaded and nobody there.
func _inside(p: Vault.Place, hour: float) -> void:
	_hour(hour)
	me.put(p.room.spot([float(p.room.of.door), 2.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(p, false)
	play.police.amnesty()
	burg.lose(1)
	notes.clear()
	lines.clear()
	cases.shops.erase(p.i)
	cases._kept.erase(p.id)
	await _until(func() -> bool: return not vault.is_open(p), 4.0)
	burg._guests.clear()               # nobody had us in


## The k-th that has something in it now and isn't next to the register, which would come first.
func _good(p: Vault.Place, k: int) -> int:
	return range(Cases.of(p).size()).filter(func(c: int) -> bool: return not cases.broken(p, c) and cases.left(p, c) != 0 and Cases.where(p, c).distance_to(p.room.spot(p.room.row.register)) > 2.6)[k]


func _at_case(p: Vault.Place, k: int) -> void:
	var at := Cases.where(p, k)
	var c: Array = Cases.of(p)[k]
	var out := Basis(Vector3.UP, p.room.yaw + float(c[3])).z
	for d: float in [0.78, 0.9, 0.68]:
		for side: float in [0.0, 0.4, -0.4]:
			for s: float in [1.0, -1.0]:
				await _put(Vector3(at.x, p.room.at.y, at.z) + out * s * d + out.cross(Vector3.UP) * side)
				await _face(at)
				if p.room.holds(me.at()) and Cases.off(p, k, me) < 0.6 and me.prompt().contains("GLASS"):
					return
	note("nowhere to stand by case %d: \"%s\"" % [k, me.prompt()])


func _swag() -> Array:
	return burg._swag(1)


func _room() -> void:
	var p := _shop_of("jeweler")
	await _inside(p, 3.0)
	var n := Cases.of(p).size()
	note("%s, tier %d: %d cases, %s" % [p.room.of.name, p.tier, n, p.room.row.size])
	check(p.tier == 2 and n >= 5, "a jeweler is guarded as well as anybody, with %d glass cases" % n)
	var worth := 0
	var best := 0
	for k in n:
		for g: Array in cases.goods(p, k):
			worth += int(g[1])
			best += int(int(g[1]) >= int(Cases.table().away))
	check(worth > 6000 and best > n, "$%d under the glass by day, %d trays of the better kind" % [worth, best])
	check(cases.goods(p, 0) == cases.goods(p, 0) and cases.goods(p, 0) != cases.goods(p, 1), "always the same, and no two cases alike")
	check((p.room.row.shelves as Array).all(func(s: Array) -> bool: return range(n).all(func(k: int) -> bool: return Vector2(float(s[0]) - float(Cases.of(p)[k][0]), float(s[2]) - float(Cases.of(p)[k][2])).length() > 0.5)), "nothing under glass is for shoplifters")
	check(play.vault.all.filter(func(q: Vault.Place) -> bool: return q.kind == "jeweler").size() == 1, "one on this map")


func _glass() -> void:
	var p := _shop_of("jeweler")
	await _inside(p, 3.0)
	burg.state(p.room).alarm = A.OFF
	var one := _good(p, 0)
	await _at_case(p, one)
	check(me.prompt() == "SMASH THE GLASS", "in front of one: \"%s\"" % me.prompt())
	me.health = 100.0
	var broke := []
	cases.broke.connect(func(i: int, k: int) -> void: broke.append([i, k]))
	await _tap()
	await _until(func() -> bool: return cases.broken(p, one), 4.0)
	check(cases.broken(p, one) and broke == [[p.i, one]], "two blows, and it is gone")
	check(me.health < 99.0, "bare hands mind that (%.0f)" % me.health)
	await _until(func() -> bool: return cases.left(p, one) == 0, 12.0)
	var list := cases.goods(p, one)
	var small := list.filter(func(g: Array) -> bool: return int(g[1]) < int(Cases.table().away))
	check(_swag().size() == small.size() and cases.left(p, one) == 0, "%d trays come along while we stand there: %s" % [_swag().size(), _swag()])
	check(p.trace.has("cases"), "it will be seen in the morning")
	# With something in the hands, and with a bullet.
	me.arms.take("pry_bar")
	cmd.slot = me.arms.has("pry_bar")
	var two := _good(p, 0)
	await _at_case(p, two)
	me.health = 100.0
	cmd.hands = Cmd.H.FIRE
	await _until(func() -> bool: return cases.broken(p, two), 3.0)
	cmd.hands = 0
	check(cases.broken(p, two) and me.health > 96.0, "a bar takes one blow and no skin (%s, %.0f, slot %d)" % [cases.broken(p, two), me.health, me.arms.cur])
	me.arms.take("harbor_9", 9, 9)
	cmd.slot = me.arms.has("harbor_9")
	var three := _good(p, 0)
	await _at_case(p, three)
	await _wait(0.5)
	var before := range(Cases.of(p).size()).filter(func(k: int) -> bool: return cases.broken(p, k)).size()
	await _face(Cases.where(p, three))
	cmd.buttons = Cmd.B.AIM
	await _wait(0.6)
	cmd.hands = Cmd.H.FIRE
	await _until(func() -> bool: return cases.broken(p, three), 3.0)
	cmd.hands = 0
	cmd.buttons = 0
	check(range(Cases.of(p).size()).filter(func(k: int) -> bool: return cases.broken(p, k)).size() > before, "so does a bullet")
	cmd.slot = 0
	# New again some days later.
	var was := cases.goods(p, one)
	(cases.shops[p.i] as Cases.Shop).at -= 3.0 * Days.DAY
	await _until(func() -> bool: return not cases.broken(p, one), 5.0)
	check(not cases.broken(p, one) and cases.goods(p, one) != was, "days later there is new glass, and other things under it")
	me.health = 100.0


func _night() -> void:
	var p := _shop_of("jeweler")
	await _inside(p, 3.0)
	burg.state(p.room).alarm = A.READY
	await _put(p.room.spot([float(p.room.of.door), -1.6]))
	await _until(func() -> bool: return burg.state(p.room).alarm == A.COUNTS, 3.0)
	check(burg.state(p.room).t > 10.0, "the alarm would give us %.0f s" % burg.state(p.room).t)
	var one := _good(p, 0)
	await _at_case(p, one)
	await _tap()
	await _until(func() -> bool: return burg.state(p.room).alarm == A.SILENT, 4.0)
	check(cases.broken(p, one) and burg.state(p.room).alarm == A.SILENT and p.call > 0.0, "with glass it doesn't wait, and somebody calls in %.0f s" % p.call)
	burg.state(p.room).alarm = A.OFF
	p.call = -1.0
	var safe := cases.in_safe(p)
	check(safe.size() > 5 and safe.all(func(g: Array) -> bool: return int(g[1]) >= int(Cases.table().away)), "%d trays spend the night in the safe" % safe.size())
	burg.lose(1)
	p.safe = Vault.S.SHUT
	vault._open(p, 1)
	await _stand_by(p, vault.safe_at(p), 0.75)
	await _tap()
	await _wait(0.4)
	check(_swag().size() == mini(safe.size(), Burglary.POCKETS) and p.full == (safe.size() > Burglary.POCKETS), "pockets take %d of them, the best first: %s" % [_swag().size(), _swag().slice(0, 3)])
	check(range(Cases.of(p).size()).filter(func(k: int) -> bool: return cases.broken(p, k)).size() == 1, "no glass broke for that")
	if p.full:
		burg.lose(1)
		await _tap()
		await _wait(0.4)
		check(_swag().size() > 0, "the rest waits (%d more)" % _swag().size())
	_clean()
	vault._found(p)


func _raid() -> void:
	var p := _shop_of("jeweler")
	await _inside(p, 13.0)
	var clerk := _staff(p, true)
	await _until(func() -> bool: return vault.is_open(p), 5.0)
	await _wait(0.8)
	check(cases.in_safe(p).is_empty() and cases.left(p, 0) == 31, "by day it is all in the cases")
	me.arms.take("pry_bar")
	cmd.slot = me.arms.has("pry_bar")
	await _at_case(p, 3)
	cmd.slot = 0
	await _wait(0.6)
	check(me.prompt() != "SMASH THE GLASS", "empty hands aren't asked to (\"%s\")" % me.prompt())
	cmd.slot = me.arms.has("pry_bar")
	await _wait(0.6)
	check(me.prompt() == "SMASH THE GLASS", "a bar in them is another matter (\"%s\")" % me.prompt())
	await _tap()
	await _until(func() -> bool: return cases.broken(p, 3), 4.0)
	var s: Holdup.Store = vault.holdup.stores[p.i]
	await _until(func() -> bool: return s.phase != Holdup.P.QUIET or clerk.mode != M.OUT, 2.0)
	check(s.phase != Holdup.P.QUIET or clerk.mode != M.OUT, "the clerk knows what this is (%d, %s)" % [s.phase, lines])
	await _until(func() -> bool: return _known().any(func(c: Array) -> bool: return c[0] in ["robbery", "shots"]), float(Cases.table().sensor) + 4.0)
	check(_known().any(func(c: Array) -> bool: return c[0] in ["robbery", "shots"]), "and the police hear of it from the glass %s" % [_known()])
	await _until(func() -> bool: return _swag().size() >= 4, 6.0)          # the clerk may call before the wire in the glass does
	check(_swag().size() >= 4, "%d trays out of the broken case" % _swag().size())
	cmd.slot = 0
	await _put(p.room.spot([float(p.room.of.door), 40.0]))
	await _wait(1.0)
	play.police.amnesty()
	burg.lose(1)


# ------------------------------------------------------------------------------------------------------------------ packs
## A sack with money and a pack in it, just picked up in the shop.
func _sack(sum: int = 1000) -> Loads.Load:
	for l: Loads.Load in play.loads.all.values():
		play.loads.destroy(l, "test")
	for id: int in Clothes.soiled.keys():
		(play.clothes as Clothes)._wash(id, [0.0, 0.0, 0.0, 0.0, 0.0])
	pops.clear()
	notes.clear()
	burg.lose(1)
	Game.state.cash[Wallet.key_of(1)] = 0
	var p := _shop_of("jeweler")
	await _inside(p, 3.0)
	burg.state(p.room).alarm = A.OFF
	await _put(p.room.spot([float(p.room.of.door), -1.6]))
	var l: Loads.Load = play.loads.make("sack", me.at() + me.forward() * 0.5 + Vector3.UP * 0.4, 0.0)
	l.rec.by = "store"
	play.loads.bags.put_in(l, "cash", sum)
	dye.plant(l, p.room)
	await _wait(0.4)
	me.holds = l.n + 1
	await _wait(0.1)
	return l


func _out(far: float = 16.0) -> void:
	var p := _shop_of("jeweler")
	await _put(p.room.spot([float(p.room.of.door), far]))


func _red_on(id: int) -> float:
	return Clothes.soil_of(id, Clothes.DYE)


func _pull() -> void:
	var l := await _sack()
	check(play.loads.inside(me.holds).contains("POCKET"), "at first it is money like any other (\"%s\")" % play.loads.inside(me.holds))
	await _until(func() -> bool: return dye.shows(me.holds), 4.0)
	check(play.loads.inside(me.holds) == "PULL OUT THE DYE PACK", "then one bundle feels wrong (\"%s\")" % play.loads.inside(me.holds))
	play.loads.bags.take_out(me)
	await _wait(0.1)
	check(dye.all.is_empty() and not l.rec.has("dye") and play.loads.inside(me.holds).contains("POCKET"), "out with it, and the rest is money")
	await _out()
	await _wait(1.0)
	check(dye.packs.is_empty() and Wallet.has(1) == 0, "nothing ticks")
	play.loads.bags.take_out(me)
	check(Wallet.has(1) == 1000, "all of it is good")
	# Too late, but not much.
	l = await _sack()
	await _out()
	await _until(func() -> bool: return dye.packs.size() == 1, 3.0)
	check(dye.all.size() == 1 and dye.all[0].t > 5.0, "some way from the door it wakes up, %.1f s" % (dye.all[0].t if not dye.all.is_empty() else -1.0))
	await _until(func() -> bool: return dye.shows(me.holds), 4.0)
	play.loads.bags.take_out(me)
	dye.all[0].t = 1.0
	await _until(func() -> bool: return not pops.is_empty(), 4.0)
	check(pops.size() == 1 and (pops[0][0] as Vector3).distance_to(me.at()) > 2.7 and _red_on(Players.id_of(1)) == 0.0, "thrown out while it ticks, it goes off over there (%.1f m)" % (pops[0][0] as Vector3).distance_to(me.at()))
	check(play.loads.bags.count(l.rec.stacks, "cash") == 1000, "the money is fine")


func _hands() -> void:
	var l := await _sack()
	await _out()
	await _until(func() -> bool: return not dye.all.is_empty() and dye.all[0].t > 0.0, 3.0)
	dye.all[0].t = 0.3
	await _until(func() -> bool: return not pops.is_empty(), 3.0)
	await _wait(0.3)
	check(play.loads.bags.count(l.rec.stacks, "cash") == 200 and play.loads.bags.count(l.rec.stacks, "stained") == 800, "in the hands: $800 of 1000 are red %s" % [l.rec.stacks])
	check(_red_on(Players.id_of(1)) > 0.95 and Clothes.says(Players.id_of(1)).has("dye"), "and so are we, for all to see")
	me.holds = l.n + 1
	await _wait(0.1)
	play.loads.bags.take_out(me)
	check(_swag().any(func(t: Array) -> bool: return t[0] == "STAINED BILLS" and int(t[1]) == 800) and Wallet.has(1) == 0, "red bills are no money %s" % [_swag()])
	play.loads.bags.take_out(me)
	check(Wallet.has(1) == 200, "what stayed clean is")


func _pocket() -> void:
	await _sack()
	play.loads.bags.take_out(me)       # at once, without a look
	check(Wallet.has(1) == 1000 and dye.all.size() == 1 and dye.all[0].peer == 1, "pocketed in a hurry it comes along")
	await _out()
	await _until(func() -> bool: return dye.all[0].t > 0.0, 3.0)
	dye.all[0].t = 0.3
	await _until(func() -> bool: return not pops.is_empty(), 3.0)
	check(Wallet.has(1) == 200 and _swag().any(func(t: Array) -> bool: return t[0] == "STAINED BILLS" and int(t[1]) == 800) and _red_on(Players.id_of(1)) > 0.95, "and goes off in there ($%d left, %s)" % [Wallet.has(1), _swag()])


func _car() -> void:
	var l := await _sack()
	await _out()
	me.holds = 0
	await _until(func() -> bool: return not dye.all.is_empty() and dye.all[0].t > 0.0, 3.0)
	var r: Object = play.cars.near_[0] if not play.cars.near_.is_empty() else null
	if r == null:
		check(false, "there is a car about")
		return
	play.loads.put_in(l, r.id)
	var was := me.ride
	me.ride = r.id
	dye._pop(dye.all[0], dye._where(dye.all[0], 0), 0)
	me.ride = was
	check(pops.size() == 1 and int(pops[0][1]) == r.id, "in a car it is the car that smokes")
	check(_red_on(Players.id_of(1)) > 0.6, "and everybody in it is red")
	check(play.loads.bags.count(l.rec.stacks, "stained") == 800, "the bag in the back too")


## Who puts them in, and what a save makes of one.
func _bags() -> void:
	dye.luck = 9.0
	var l := await _sack()
	dye._forget(dye.all[0])
	dye.till(l, _shop_of("jeweler").i)
	check(dye.all.size() == 1 and l.rec.has("dye"), "a clerk slips one in")
	var kept: Dictionary = l.rec.dye
	check(String(kept.room) == _shop_of("jeweler").id and float(kept.t) < 0.0, "the save knows of it %s" % [kept])
	dye._forget(dye.all[0])
	dye.safe(l, _shop_of("jeweler"))
	check(dye.all.size() == 1, "so may the safe")
	play.loads.destroy(l, "test")
	check(dye.all.is_empty(), "it goes with its bag")
	dye.luck = 0.0


func _red() -> void:
	await _sack()
	for l: Loads.Load in play.loads.all.values():
		play.loads.destroy(l, "test")
	me.holds = 0
	var id := Players.id_of(1)
	play.clothes.paint(id, 1.0)
	check(Minds.worn(id).get("dye", "") != "", "witnesses would say: %s" % [Minds.worn(id).get("dye", "")])
	play.police.amnesty()
	lines.clear()
	var l := folk.lives[12]
	_hour(13.0)
	var p := _shop_of("jeweler")
	_staff(p, false)
	_send(l, p.room.door, Days.Act.WORK)
	l.one.traits.honest = 0.9
	await _until(func() -> bool: return vault.is_open(p), 5.0)
	await _wait(0.5)
	await _put(p.room.spot([float(p.room.of.door), -2.5]))
	folk.halt(l, 6.0, me.at())
	await _until(func() -> bool: return _known().any(func(c: Array) -> bool: return c[0] == "dyed"), 25.0)
	check(not lines.is_empty() and _known().any(func(c: Array) -> bool: return c[0] == "dyed"), "somebody honest says so and calls: %s %s" % [lines, _known()])
	# The jacket takes most of it along, the bed the rest.
	var w: PackedByteArray = Clothes.sets[id]
	if w[Clothes.Outfit.OUTER * 3] == 0:
		play.clothes.give(1, [int(Clothes.Outfit.pieces.rain_shell.n), 1, 0])
		play.clothes.dress(1, [int(Clothes.Outfit.pieces.rain_shell.n), 1, 0])
		await _wait(0.3)
	play.clothes.ask("outer")
	await _wait(0.4)
	check(_red_on(id) < 0.35, "with the jacket off there is little left (%.2f)" % _red_on(id))
	play.clothes.ask("outer")
	await _wait(0.4)
	check(_red_on(id) > 0.7, "it comes back with it (%.2f)" % _red_on(id))
	play.clothes.rested(1)
	check(_red_on(id) == 0.0, "a night at home and it is gone")
	check(Cash.offer("STAINED BILLS", 1000, 0) == 400 and Cash.hot("STAINED BILLS"), "a fence gives $400 for a thousand red ones")
	play.police.amnesty()


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	var l := await _sack()
	var p := _shop_of("jeweler")
	me.holds = 0
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/jeweler_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	var one := _good(p, 0)
	var two := _good(p, 1)
	var at := Cases.where(p, one)
	var out := Basis(Vector3.UP, p.room.yaw + float(Cases.of(p)[one][3])).z
	b.put(Vector3(at.x, p.room.at.y + 0.1, at.z) + out * 0.8)
	await _until(func() -> bool: return cases.broken(p, one), 60.0)
	check(cases.broken(p, one), "the guest smashes one")
	await _until(func() -> bool: return cases.left(p, one) == 0, 12.0)
	cases._smash(p, two, 1)
	b.put(p.room.spot([float(p.room.of.door), 16.0]) + Vector3.UP * 0.2)
	await _wait(0.5)
	b.holds = l.n + 1
	await _until(func() -> bool: return not dye.all.is_empty() and dye.all[0].t > 0.0, 5.0)
	await _wait(1.5)
	if not dye.all.is_empty():
		dye.all[0].t = 0.5
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.swag) == burg._swag(2).size() - 0 and int(x.swag) > 0, "and has its trays")
	check(bool(x.glass) and bool(x.other), "sees both cases broken")
	check(bool(x.ticks) and int(x.pops) == 1 and float(x.red) > 0.9, "hears it tick, and is red")
	check(_red_on(Players.id_of(2)) > 0.9, "for everybody")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"swag": 0, "glass": false, "other": false, "ticks": false, "pops": 0, "red": 0.0}
	await _until(func() -> bool: return inside.at(me.at()) != null, 30.0)
	await _wait(1.5)
	var p := _shop_of("jeweler")
	var one := _good(p, 0)
	var two := _good(p, 1)
	await _face(Cases.where(p, one))
	x.prompt = me.prompt()
	await _tap()
	await _until(func() -> bool: return cases.broken(p, one) and cases.left(p, one) == 0, 14.0)
	x.glass = cases.broken(p, one)
	await _until(func() -> bool: return cases.broken(p, two), 5.0)
	x.other = cases.broken(p, two)
	x.swag = burg.mine.size()
	await _until(func() -> bool: return not dye.packs.is_empty(), 12.0)
	x.ticks = not dye.packs.is_empty()
	await _until(func() -> bool: return not pops.is_empty(), 20.0)
	await _wait(0.5)
	x.pops = pops.size()
	x.red = _red_on(Players.id_of(Net.my_peer()))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
