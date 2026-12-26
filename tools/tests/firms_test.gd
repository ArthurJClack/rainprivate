extends "res://tools/tests/store_test.gd"
## Shops of one's own (src/economy/firms.gd), on the waterfront: which are for sale, signing for one, what a day brings, bills
## through its books, being robbed with and without insurance, what the staff asks, the police in the books, selling it, one
## whose owner never came back, saves, and a guest who buys one. `-- only <part ...>`.

const Firms := preload("res://src/economy/firms.gd")
const Bank := preload("res://src/economy/bank.gd")
const Players := preload("res://src/actors/players.gd")
const Folk := preload("res://src/pop/folk.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const BILLS := "MARKED BILLS"

var firms: Firms
var p: Vault.Place = null          # the one we buy


func _title() -> String:
	return "FIRMS"


func _cheap() -> void:
	check(Cost.avg(&"firms") < 0.05, "shops cost %.3f ms a frame" % Cost.avg(&"firms"))


func _parts() -> Array:
	firms = play.firms
	firms.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	play.phone.buzzed.connect(func(_app: String, title: String, text: String, _go: Array) -> void:
		found.append("%s: %s" % [title, text])
		note("phone: %s: %s" % [title, text]))
	p = _offer()
	return [["market", _market], ["buy", _buy], ["mine", _is_mine], ["day", _a_day], ["books", _books], ["ups", _ups], ["sign", _signs_], ["staff", _hiring], ["under", _under], ["asks", _asks], ["robbed", _robbed], ["pulled", _pulled], ["pages", _pages], ["saved", _saved], ["sold", _sold], ["guest", _guest_sees]]


func _offer() -> Vault.Place:
	for q in vault.all:
		if firms.for_sale(q) and vault.hours(q, 1).size() == 2 and q.kind in ["grocer", "clothes", "tools", "bakery", "records", "books"]:
			return q
	return null


func _inside(hour: float) -> void:
	_hour(hour)
	me.put(p.room.spot([float(p.room.of.door), -1.5]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(p, true)
	await _until(func() -> bool: return vault.is_open(p) and vault.staffed(p), 5.0)
	play.police.amnesty()
	burg.lose(1)
	notes.clear()
	found.clear()
	lines.clear()


## For parts that run alone.
func _owned() -> Dictionary:
	if not firms._rows.has(p.id):
		await _inside(13.0)
		Bank.change(1, 60_000 - Bank.has(1), "Test")
		check(firms.buy(1, p) == "", "bought for the test")
		found.clear()
	var r: Dictionary = firms._rows[p.id]
	r.next = Clock.game_s + 90.0 * Days.DAY
	for o in firms._staff(p):         # their fingers are another part's business
		o.traits.honest = 1.0
	return r


func _desk() -> void:
	var at: Array = p.room.row.register
	for off: Vector2 in [Vector2(0, 1.2), Vector2(0.5, 1.2), Vector2(-0.5, 1.2), Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.5)]:
		await _put(p.room.spot([float(at[0]) + off.x, float(at[2]) + off.y]))
		await _face(p.room.spot(at))
		if Holdup._off(p.room.spot(at), me) < Vault.DESK:
			return


func _market() -> void:
	var could := vault.all.filter(func(q: Vault.Place) -> bool: return Firms.can_own(q))
	var sale := could.filter(func(q: Vault.Place) -> bool: return firms.for_sale(q))
	var part := float(sale.size()) / could.size()
	check(sale.size() >= 8 and part > 0.12 and part < 0.4, "%d of %d shops are for sale" % [sale.size(), could.size()])
	var sums: Array = sale.map(func(q: Vault.Place) -> int: return Firms.price(q))
	check(int(sums.min()) > 2000 and int(sums.max()) < 26_000, "from $%d to $%d" % [sums.min(), sums.max()])
	me.put(play.residents.walks.before(p.room.door, 3.0) + Vector3.UP * 0.4)
	await _until(func() -> bool: return play.shop_signs.paper(p.room.door) != "", 6.0)
	check(play.shop_signs.paper(p.room.door) == "FOR\nSALE", "%s says so in the window" % p.room.of.name)


func _buy() -> void:
	await _inside(13.0)
	Bank.change(1, 100 - Bank.has(1), "Test")
	play.phone.ask("swapline", "shop_buy", p.i)
	await _wait(0.5)
	check(not firms.taken.has(p.i), "not without the money: %s" % str(found))
	Bank.change(1, 60_000 - Bank.has(1), "Test")
	me.put(play.residents.walks.before(p.room.door, 3.0) + Vector3.UP * 0.4)
	await _wait(0.4)
	play.phone.ask("swapline", "shop_buy", p.i)
	await _wait(0.5)
	check(not firms.taken.has(p.i), "nor from the sidewalk")
	await _inside(13.0)
	play.phone.ask("swapline", "shop_buy", p.i)
	await _until(func() -> bool: return firms.mine.has(p.i), 3.0)
	check(firms.mine.has(p.i) and Bank.has(1) == 60_000 - Firms.price(p), "%s is ours for $%d" % [p.room.of.name, Firms.price(p)])
	check(not firms.for_sale(p) and firms.paper(p.room.door) == "NEW\nOWNER", "and the paper in the window is another one")
	await _until(func() -> bool: return not lines.is_empty(), 2.0)
	check(not lines.is_empty(), "the clerk: \"%s\"" % (lines[0] if not lines.is_empty() else ""))


func _is_mine() -> void:
	var r := await _owned()
	await _inside(13.0)
	firms._in.clear()
	var shelf: Vector3 = p.room.spot(p.room.row.shelves[0])
	await _until(func() -> bool: return lines.size() > 0, 6.0)
	check(lines.size() > 0, "the boss is greeted: \"%s\"" % (lines[0] if not lines.is_empty() else ""))
	var was := float(r.today)
	vault.use(me, p, Vault.What.SHELF)
	await _wait(0.2)
	check(burg.mine.size() == 1 and vault.basket.is_empty() and float(r.today) < was + 1.0, "what is on its shelves (%s) isn't bought, or stolen" % str(burg.mine))
	check(shelf != Vector3.INF, "it has shelves")
	# At night, with the key.
	_hour(2.0)
	_staff(p, false)
	var out := p.room.spot([p.room.back[0], p.room.back[2] - 0.75])
	me.put(out + Vector3.UP * 0.3)
	await _until(func() -> bool: return not vault.is_open(p) and play.players._stands(me), 8.0)
	check(me.latch.has(p.room.rear) and me.latch.has(p.room.leaf), "keys to both doors")
	await _face(play.doors.handle(p.room.rear))
	note("at the back door: \"%s\"" % me.prompt())
	me.put(p.room.spot([float(p.room.of.door), -3.0]) + Vector3.UP * 0.3)
	await _wait(3.0)
	var s: Burglary.State = burg.state(p.room)
	check(not burg.trespasses(1, p.room) and (s == null or s.alarm in [A.NONE, A.READY]), "no alarm goes off when the owner is in there at night")
	await _desk()
	check(play.holdup.near(me) == 0 and burg.near(me) == 0, "and nobody offers us to break into our own till (\"%s\")" % me.prompt())


func _a_day() -> void:
	var r := await _owned()
	await _inside(12.0)
	r.log = []
	r.today = 0.0
	r.dirty = 0
	r.luck = 1.0
	r.ups = {}
	r.till = 0.0
	r.was = Clock.game_s
	await _wait(1.2)
	for i in 4:
		Clock.game_s += 3600.0
		await _wait(1.2)
	var made := float(r.today)
	var want := firms.rate(p, r) * 4.0
	check(absf(made - want) < want * 0.15, "four hours make $%d of $%d a day" % [made, Firms.day_of(p)])
	var had := Bank.has(1)
	_staff(p, false)
	await _until(func() -> bool: return not (r.log as Array).is_empty(), 6.0)
	check(Bank.has(1) - had == int((r.log + [0])[0]) and Bank.has(1) - had >= int(made) and float(r.today) == 0.0, "at closing time $%d are in the bank" % (Bank.has(1) - had))
	check(found.any(func(x: String) -> bool: return x.contains("today")), "and the phone says so")


func _books() -> void:
	var r := await _owned()
	await _inside(13.0)
	r.dirty = 0
	await _desk()
	check(play.holdup.near(me) == 0, "nothing to put through, nothing to press (\"%s\")" % me.prompt())
	var most := Firms.books(p)
	burg._swag(1).append([BILLS, most + 300])
	burg._tell_swag(1)
	await _until(func() -> bool: return not burg.mine.is_empty(), 2.0)
	check(me.prompt() == "$%d THROUGH THE BOOKS" % most, "marked bills: \"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return int(r.dirty) > 0, 2.0)
	check(int(r.dirty) == most and Firms.marked(burg._swag(1)) == 300, "$%d in, and no more today" % int(r.dirty))
	await _wait(0.4)
	check(not me.prompt().contains("BOOKS"), "it doesn't ask again (\"%s\")" % me.prompt())
	r.today = 0.0
	var had := Bank.has(1)
	firms._settle(p, r)
	var tax := float(Firms.table().tax)
	check(absi(Bank.has(1) - had - roundi(most * (1.0 - tax))) < 5 and int(r.dirty) == 0, "$%d of it come out clean" % (Bank.has(1) - had))


func _ups() -> void:
	var r := await _owned()
	r.ups = {}
	r.till = 0.0
	var before := firms.rate(p, r)
	var had := Bank.has(1)
	play.phone.ask("swapline", "shop_up", [p.i, "paint"])
	await _until(func() -> bool: return (r.ups as Dictionary).has("paint"), 2.0)
	check(absf(firms.rate(p, r) / before - 1.25) < 0.01 and Bank.has(1) < had, "done up for $%d, a quarter more" % (had - Bank.has(1)))
	had = Bank.has(1)
	check(not firms.improve(1, p, "paint") and Bank.has(1) == had, "only once")
	firms.improve(1, p, "ads")
	check(absf(firms.rate(p, r) / before - 1.875) < 0.01, "posters on top of that")
	r.ups.ads = Clock.game_s - 1.0
	check(absf(firms.rate(p, r) / before - 1.25) < 0.01 and firms.improve(1, p, "ads"), "they wear off, and can go up again")


func _signs_() -> void:
	await _owned()
	var old := Firms.name_of(p)
	await _wait(0.8)
	Bank.change(1, 20_000 - Bank.has(1), "Test")
	play.phone.ask("swapline", "shop_sign", ["Rusty Gull & sons <3", p.i])
	await _wait(0.4)
	check(Firms.name_of(p) == "Rusty Gull & Sons 3" and Bank.has(1) < 20_000, "%s is %s now, for $%d" % [old, Firms.name_of(p), 20_000 - Bank.has(1)])
	var shell: RefCounted = play.hud.phone.shell
	check(str(play.phone.apps.waypoint.page("results", "gull").rows).contains("Gull"), "the maps app finds it by that name")
	var boards: Node3D = play.world.get_node("OwnSigns")
	await _until(func() -> bool: return boards.up.has(p.i), 4.0)
	check(boards.up.has(p.i), "and it hangs over the door")
	# Wherever the old name could be read: a box of ours round all of it.
	var many := 0
	var bare: Array[String] = []
	for q: Vault.Place in play.vault.all:
		var h: Dictionary = q.room.of.get("hung", {})
		var spots: Array[AABB] = []
		if h.has("blade"):
			spots.append(AABB(Vector3(float(h.blade[0]) - 0.13, float(h.blade[1]), 0.27), Vector3(0.26, float(h.blade[2]), 0.9)))
		if h.has("roof"):
			spots.append(AABB(Vector3(-float(h.roof[1]) * 0.5, float(h.roof[0]) + 0.72, float(h.roof[3]) + 0.02), Vector3(float(h.roof[1]), float(h.roof[2]), 0.2)))
		if spots.is_empty():
			continue
		var n: Node3D = boards._make(q, ["RUSTY GULL", 1, 1])
		for old_: AABB in spots:
			many += 1
			if not n.get_children().any(func(x: MeshInstance3D) -> bool: return x.mesh is BoxMesh and (x.transform * x.mesh.get_aabb()).encloses(old_)):
				bare.append(q.id)
		n.free()
	check(many > 0 and bare.is_empty(), "nor can the old name be read over the sidewalk or on a roof (%d of them, bare: %s)" % [many, bare])
	var s: Array = (firms.signs[p.i] as Array).duplicate()
	play.phone.ask("swapline", "shop_paint", [p.i, 1])
	await _wait(0.4)
	play.phone.ask("swapline", "shop_paint", [p.i, 2])
	await _wait(0.4)
	check(firms.signs[p.i][1] != s[1] and firms.signs[p.i][2] != s[2], "other letters, other colors")
	check(shell != null and str(play.phone.apps.swapline.page("shop", p.i).rows).contains("New sign"), "the page says so")
	firms.write(1, p, "")
	check(Firms.name_of(p) == old, "nothing on it: the old one again")


## Somebody on the street who has that title, in front of us.
func _meet(title: String) -> Residents.Life:
	for l in folk.lives:
		if l.one.title == title and l.one.slot < folk.folk.locals and l.mode in [M.IN, M.OUT, M.WALK] and not play.minds.busy.has(l):
			var s := Days.Step.new()
			s.act = Days.Act.VIGIL
			s.place = folk.walks.nearest(p.room.at)
			s.to = folk.walks.before(p.room.door, 3.0)
			s.face = s.to + Vector3.RIGHT
			s.at = Clock.game_s
			s.until = Clock.game_s + 900.0
			folk._vanish(l)
			folk._leave_seat(l)
			l.nook = []
			l.plan = [s, l.plan[-1]] as Array[Days.Step]
			l.k = 0
			folk._arrive(l)
			me.put(s.to + Vector3.RIGHT * 1.3 + Vector3.UP * 0.3)
			await _wait(0.8)
			return l
	return null


func _offer_job(l: Residents.Life) -> void:
	lines.clear()
	play.minds.speak(l.one.id, "job")
	await _wait(0.8)


func _hiring() -> void:
	var r := await _owned()
	await _inside(12.0)
	_staff(p, false)
	Bank.change(1, 20_000 - Bank.has(1), "Test")
	var old: Residents.Life = folk.lives[firms._staff(p)[0].slot]
	var fond: float = old.one.traits.social
	var l := await _meet("retired")
	await _offer_job(l)
	check(firms.willing.is_empty() and not lines.is_empty(), "somebody retired: \"%s\"" % str(lines))
	folk._set_out(l)
	l = await _meet("between jobs")
	l.one.traits.social = 0.95
	l.one.traits.honest = 0.1
	await _offer_job(l)
	check(firms.willing.size() == 1 and firms.willing[0][0] == l.one.slot, "%s, between jobs: \"%s\"" % [l.one.name, str(lines)])
	var before := firms.charm(p)
	var had := Bank.has(1)
	var shift := old.one.shift
	play.phone.ask("swapline", "shop_hire", [p.i, l.one.slot, old.one.slot])
	await _wait(0.6)
	check(l.one.work == p.room.door and old.one.work == -1 and l.one.shift == shift and firms.clerk_of(p) == l.one.name and had > Bank.has(1), "%s has the job of %s now, for $%d" % [l.one.name, old.one.name, had - Bank.has(1)])
	check(firms.willing.is_empty() and str(firms.mine[p.i].staff).contains(l.one.name), "and the phone knows")
	check(firms.charm(p) > before or fond > 0.9, "times %.2f instead of %.2f" % [firms.charm(p), before])
	await _until(func() -> bool: return not l.nook.is_empty() and l.mode == M.OUT and l.post == p.room.door, 60.0)
	check(l.post == p.room.door and vault.is_open(p), "they walk over and open up")
	check(not old.plan.any(func(s: Days.Step) -> bool: return s.act == Days.Act.WORK and s.until > Clock.game_s), "the other one has the day off")
	for day in range(old.day + 1, old.day + 5):
		if folk.days.plan(old.one, day).any(func(s: Days.Step) -> bool: return s.act == Days.Act.WORK):
			check(false, "and still goes to work on day %d" % day)
	var again := Folk.new(folk.walks, folk.folk.world_seed, Game.state.people.get("turns", {}), Game.state.people.stayed, Game.state.people.posts.duplicate(true))
	check(again.all[l.one.slot].work == p.room.door and again.all[l.one.slot].title == l.one.title and again.all[old.one.slot].work == -1 and again.staff[p.room.door] == folk.folk.staff[p.room.door], "after loading it is still them")
	var short := 0
	for k in 12:
		r.today = 500.0
		had = Bank.has(1)
		firms._settle(p, r)
		short += int(Bank.has(1) - had < 500)
	check(short >= 2 and short <= 11 and int((r.short as Dictionary)[l.one.slot]) == short, "who isn't honest helps themselves: %d of 12 days" % short)
	l.one.traits.honest = 1.0
	r.today = 500.0
	had = Bank.has(1)
	firms._settle(p, r)
	check(Bank.has(1) - had == 500, "who is, doesn't")


## A smuggled case under the counter: who takes it, who won't, what it brings, and the police who come to look.
func _under() -> void:
	var loads: Loads = play.loads
	var r := await _owned()
	await _inside(13.0)
	await _until(func() -> bool: return loads.held(1) == null and firms._staff(p).size() > 0, 3.0)
	var honest := func(v: float) -> void:
		(vault.holdup.stores[p.i].clerk as Residents.Life).one.traits.honest = v
	r.under = []
	r.dirty = 0
	await _desk()
	var give := func(goods: String) -> Loads.Load:
		var l := loads.make(goods, me.at() + Vector3.UP * 0.9, 0.0)
		loads.props.lay(l.n, me.at() + me.forward() * 0.5 + Vector3.UP * 0.9, me.yaw, me)
		await _wait(0.5)
		return l
	var l: Loads.Load = await give.call("smokes")
	honest.call(0.95)
	check(me.prompt() == "LEAVE IT UNDER THE COUNTER", "a case in the hands, at the register: %s" % me.prompt())
	await _tap()
	check(me.holds == l.n + 1 and (r.under as Array).is_empty(), "somebody honest won't have it")
	honest.call(0.2)
	await _wait(0.5)
	await _tap()
	await _wait(0.4)
	check(me.holds == 0 and (r.under as Array).size() == 1, "somebody else puts it by their feet")
	var spot := loads.props.place(l.n).origin
	check(spot.distance_to(p.room.spot((p.room.row.clerk as Dictionary).at)) < 1.6 and absf(spot.y - p.room.spot([0.0, -1.0]).y) < 0.5, "and there it lies, %.1f m from them" % spot.distance_to(p.room.spot((p.room.row.clerk as Dictionary).at)))
	check(str(play.phone.apps.swapline.page("shop", p.i).rows).contains("Under the counter"), "the phone shows it")
	var worth_ := float(r.under[0][1])
	firms._dice.seed = 7
	r.erase("tip")
	for k in 40:
		if (r.under as Array).is_empty():
			break
		r.erase("tip")
		firms._deal(p, r, 0.1, true)
	check((r.under as Array).is_empty() and not loads.all.has(l.id), "it sells")
	check(absf(float(r.dirty) - worth_ * 0.9) <= 2.0, "for $%d, of which $%d went into the books" % [int(worth_), int(r.dirty)])
	var full := firms.books(p)
	r.dirty = full
	l = await give.call("smokes")
	await _tap()
	await _wait(0.4)
	r.erase("tip")
	var left := float(r.under[0][1])
	firms._deal(p, r, 1.0, true)
	r.erase("tip")
	check((r.under as Array).size() == 1 and float(r.under[0][1]) == left and int(r.dirty) == full, "no more in a day than the books take")
	r.dirty = 0
	r.tip = Clock.game_s + 600.0
	check(not firms._would(p, r), "nothing more while the police are coming")
	check(not (r.under as Array).is_empty(), "the case is still there")
	loads.props.lay(l.n, me.at() + me.forward() * 0.5 + Vector3.UP * 0.9, me.yaw, me)        # carried out in time
	await _wait(0.3)
	firms._deal(p, r, 0.01, true)
	r.tip = Clock.game_s - 1.0
	found.clear()
	firms._deal(p, r, 0.01, true)
	check(float(r.shut) <= Clock.game_s and not r.has("tip") and found.any(func(t: String) -> bool: return t.contains("found gum")), "carried out in time: they find nothing: %s" % [found])
	await _wait(0.4)
	await _tap()
	await _wait(0.4)
	check((r.under as Array).size() == 1, "and back under it goes")
	r.dirty = 50
	r.tip = Clock.game_s - 1.0
	firms._deal(p, r, 0.01, true)
	check((r.under as Array).is_empty() and not loads.all.has(l.id) and float(r.shut) > Clock.game_s and int(r.dirty) == 0, "left there: they find it, and the shop is shut for a day")
	r.shut = 0.0
	honest.call(1.0)
	play.police.amnesty()


func _asks() -> void:
	var r := await _owned()
	await _inside(13.0)
	r.ask = -1
	r.next = 0.0
	await _until(func() -> bool: return int(r.ask) >= 0 and not found.is_empty(), 4.0)
	check(int(r.ask) >= 0 and not found.is_empty(), "somebody wants to know something")
	r.ask = 8                          # the roof
	var had := Bank.has(1)
	play.phone.ask("swapline", "shop_say", [p.i, true])
	await _until(func() -> bool: return int(r.ask) < 0, 2.0)
	check(int(r.ask) < 0 and had - Bank.has(1) == Firms.cost(p, 0.45) and float(r.till) < Clock.game_s, "the roof is fixed for $%d" % (had - Bank.has(1)))
	r.ask = 8
	r.asked = Clock.game_s - 1.1 * Days.DAY
	await _until(func() -> bool: return int(r.ask) < 0, 3.0)
	check(int(r.ask) < 0 and absf(float(r.more) - 0.8) < 0.01 and float(r.till) > Clock.game_s, "without an answer it is a bigger bucket")
	r.ask = 3
	had = Bank.has(1)
	firms.answer(1, p, true)
	check(Bank.has(1) > had, "a man pays $%d for one night in the back room" % (Bank.has(1) - had))
	r.till = 0.0


func _robbed() -> void:
	var r := await _owned()
	await _inside(13.0)
	r.ups = {"insured": 0.0}
	r.today = 400.0
	r.dirty = 200
	var had := Bank.has(1)
	Events.post(&"shop_robbed", [p.id, 7, 0])
	Events.post(&"shop_robbed", [p.id, 7, 100])
	await _wait(0.4)
	check(absi(Bank.has(1) - had - 595) < 6 and not (r.ups as Dictionary).has("insured") and float(r.today) < 30.0, "robbed, and the insurance pays $%d" % (Bank.has(1) - had))
	check(found.any(func(x: String) -> bool: return x.contains("gun")) and found.any(func(x: String) -> bool: return x.contains("They took")), "the phone says so, twice")
	had = Bank.has(1)
	r.today = 400.0
	r.ups = {"insured": 0.0}
	Events.post(&"shop_robbed", [p.id, 1, 100])
	await _wait(0.3)
	check(Bank.has(1) == had and (r.ups as Dictionary).has("insured") and float(r.today) < 30.0, "robbing one's own shop is no business")


func _pulled() -> void:
	var r := await _owned()
	await _inside(13.0)
	r.today = 100.0
	r.dirty = 900
	Events.post(&"bank_pulled", [Players.id_of(1), 0, 2, 0])
	await _wait(0.5)
	check(int(r.dirty) == 0 and notes.any(func(t: String) -> bool: return t.contains("FROZEN")), "the police read the books: gone")
	Clock.game_s += 3600.0
	await _wait(1.2)
	check(float(r.today) == 0.0 and firms.left(me, p) == 0, "and it makes nothing for a day")
	r.shut = 0.0


func _pages() -> void:
	var r := await _owned()
	r.ask = 0
	r.dirty = 50
	r.log = [500, 600]
	firms._tell(1)
	await _wait(0.3)
	var app: RefCounted = play.phone.apps.swapline
	for x: Array in app.pages().filter(func(y: Array) -> bool: return String(y[0]).begins_with("shop")):
		var page: Dictionary = app.page(x[0], x[1])
		check(not page.is_empty() and page.has("rows") and (page.rows as Array).size() > 1, "page %s %s: %s" % [x[0], str(x[1]), str((page.get("rows", []) as Array).map(func(q: Dictionary) -> String: return str(q.get("text", ""))))])
	check(app.badge() >= 1, "a question is a number on the icon")
	play.lookout.update(0.1, me, me.at())
	check(play.lookout.marks.any(func(m: Dictionary) -> bool: return m.kind == "shop"), "it is on the map")
	r.ask = -1
	r.dirty = 0


func _saved() -> void:
	var r := await _owned()
	r.today = 123.0
	var copy: Dictionary = bytes_to_var(var_to_bytes(Game.state.stores.firms))
	check(int(float(copy[String(Game.map)][p.id].today)) >= 123, "it is in the save")
	firms.taken.clear()
	firms._count()
	check(firms.taken.has(p.i), "and read back from there")


func _sold() -> void:
	var r := await _owned()
	r.today = 0.0
	r.dirty = 0
	r.ups = {"paint": 0.0}
	var had := Bank.has(1)
	var gets := Firms.worth(r, p)
	play.phone.ask("swapline", "shop_sell", p.i)
	await _until(func() -> bool: return not firms.mine.has(p.i), 3.0)
	check(absi(Bank.has(1) - had - gets) < 5 and gets < Firms.price(p) and firms.for_sale(p), "sold for $%d of $%d, and up for sale again" % [gets, Firms.price(p)])
	check(not me.latch.has(p.room.rear), "the keys are gone too")
	await _owned()
	firms._rows[p.id].key = "somebody long gone"
	firms._rows[p.id].seen = Clock.game_s - 2000.0 * Days.DAY
	await _until(func() -> bool: return firms.for_sale(p), 3.0)
	check(firms.for_sale(p) and int(Bank.of("somebody long gone").sum) > gets / 2, "nobody came for 60 days: it is sold, and paid out")


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	if firms._rows.has(p.id):
		firms.sell(1, p)
	await _inside(13.0)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/firms_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	var at: Array = p.room.row.register
	await _desk()
	var stand := me.at()
	me.put(p.room.spot([float(p.room.of.door), -1.5]) + Vector3.UP * 0.2)
	b.put(stand + Vector3.UP * 0.1)
	Bank.change(2, 60_000, "Test")
	await _until(func() -> bool: return firms.taken.has(p.i), 60.0)
	check(firms.taken.has(p.i) and firms.mine.is_empty() and firms.has(2, p), "the guest buys it, and it isn't ours")
	check(not firms.owns(me, p) and firms.owns(b, p), "both sides know whose it is")
	await _until(func() -> bool: return firms.mine.has(p.i), 15.0)
	check(firms.mine.has(p.i) and not bool(firms.mine[p.i].head) and firms.has(1, p) and not firms.heads(1, p), "a part of it is ours")
	check(not firms.sell(1, p) and not firms.write(1, p, "MINE"), "but not for us to sell")
	var had := [Bank.has(1), Bank.has(2)]
	for o in firms._staff(p):
		o.traits.honest = 1.0
	firms._rows[p.id].today = 400.0
	firms._rows[p.id].dirty = 0
	firms._settle(p, firms._rows[p.id])
	check(Bank.has(1) - int(had[0]) == 200 and Bank.has(2) - int(had[1]) == 200, "$400: half of it each")
	burg._swag(2).append([BILLS, 200])
	burg._tell_swag(2)
	await _until(func() -> bool: return int(firms._rows[p.id].dirty) > 0, 30.0)
	for o in firms._staff(p):
		o.traits.honest = 0.1
	(vault.holdup.stores[p.i].clerk as Residents.Life).one.traits.honest = 0.1
	firms._tell(2)
	var case_: Loads.Load = play.loads.make("smokes", b.at() + Vector3.UP * 0.9, 0.0)
	play.loads.props.lay(case_.n, b.at() + b.forward() * 0.5 + Vector3.UP * 0.9, b.yaw, b)
	await _until(func() -> bool: return not (firms._rows[p.id].get("under", []) as Array).is_empty(), 20.0)
	check(b.holds == 0 and not (firms._rows[p.id].get("under", []) as Array).is_empty(), "the guest leaves a case under the counter")
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(x.sale and x.mine and x.asked == "$200 THROUGH THE BOOKS" and int(x.dirty) == 200, "the guest sees the offer, owns it, and puts $200 through its books")
	check(bool(x.key), "and has the keys")
	check(bool(x.staff), "and sees who works there")
	check(at.size() == 3, "it has a register")
	check(x.get("leave") == "LEAVE IT UNDER THE COUNTER" and bool(x.get("gone")) and bool(x.get("under")), "and it is out of their hands at once, and on their phone")
	check(bool(x.partner) and String(x.reads) == "FRIENDS", "they made us a partner and put up a sign: %s" % x.reads)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"sale": false, "mine": false, "asked": "", "dirty": 0, "key": false, "partner": false, "reads": "", "staff": false}
	await _until(func() -> bool: return inside.at(me.at()) != null and int(play.phone.apps.cedar.sum) > 50_000, 30.0)
	await _wait(1.5)
	p = vault.of_room[inside.at(me.at())]
	x.sale = firms.for_sale(p)
	play.phone.ask("swapline", "shop_buy", p.i)
	await _until(func() -> bool: return firms.mine.has(p.i), 5.0)
	x.mine = firms.mine.has(p.i)
	await _wait(0.8)
	play.phone.ask("swapline", "shop_sign", ["friends", p.i])
	await _wait(0.8)                                       # one thing at a time: phone.gd
	play.phone.ask("swapline", "shop_share", [p.i, 1])
	await _until(func() -> bool: return firms.signs.has(p.i) and not (firms.mine[p.i].crew as Array).is_empty(), 5.0)
	x.partner = not (firms.mine[p.i].crew as Array).is_empty()
	x.staff = (firms.mine[p.i].staff as Array).size() > 0 and str(play.phone.apps.swapline.page("shop", p.i).rows).contains(String(firms.mine[p.i].staff[0][1])) and firms.clerk_of(p) != "Somebody"
	x.reads = str((firms.signs.get(p.i, [""]) as Array)[0])
	await _until(func() -> bool: return not burg.mine.is_empty(), 20.0)
	await _face(p.room.spot(p.room.row.register))
	await _wait(0.6)
	x.asked = me.prompt()
	x.key = me.latch.has(p.room.rear)
	await _tap()
	await _until(func() -> bool: return int((firms.mine.get(p.i, {}) as Dictionary).get("dirty", 0)) > 0, 5.0)
	x.dirty = int((firms.mine.get(p.i, {}) as Dictionary).get("dirty", 0))
	await _until(func() -> bool: return me.holds != 0 and bool(firms.mine[p.i].takes), 15.0)
	await _face(p.room.spot(p.room.row.register))
	await _wait(0.6)
	x.leave = me.prompt()
	await _tap()
	x.gone = me.holds == 0
	await _until(func() -> bool: return not (firms.mine[p.i].under as Array).is_empty(), 5.0)
	x.under = str(play.phone.apps.swapline.page("shop", p.i).rows).contains("Under the counter")
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
