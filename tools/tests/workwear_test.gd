extends "res://tools/tests/inn_test.gd"
## Dressed for the job (src/crime/workwear.gd), on the waterfront: which clothes count where, a set on a hook, the back room of a shop with
## and without them, being asked and answering, what blows it and that they remember, a hotel guest who takes us for housekeeping, and a
## friend who takes the set first. `-- only <part ...>`.

const Workwear := preload("res://src/crime/workwear.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const PLAIN := [["tee", "white"], ["hoodie", "red"], ["jeans", "blue"], ["sneakers", "white"]]
const CREW := [["tee", "white"], ["hi_vis", "hi-vis orange"], ["work_pants", "tan"], ["hard_hat", "yellow"], ["work_boots", "brown"]]
const MAID := [["tunic", "steel"], ["slacks", "black"], ["sneakers", "white"]]

var wear: Workwear
var p: Vault.Place
var eyes: Residents.Life = null    # looks at us all the time


func _process(_delta: float) -> void:
	if eyes != null and me != null:
		eyes.look = atan2(eyes.at.x - me.at().x, eyes.at.z - me.at().z)


func _title() -> String:
	return "WORKWEAR"


func _cheap() -> void:
	check(Cost.avg(&"workwear") < 0.05 and Cost.avg(&"workwear_view") < 0.1, "it costs %.3f ms a frame, %.3f to look at (%.3f at most)" % [Cost.avg(&"workwear"), Cost.avg(&"workwear_view"), Cost.peak(&"workwear_view")])


func _parts() -> Array:
	super()
	wear = play.workwear
	for q in vault.all:
		if p == null and q.kind == "tools" and q.tier < 2 and not q.room.of.is_empty():
			p = q
	return [["rules", _what_counts], ["hook", _on_the_hook], ["back", _back_room], ["asked", _asked], ["blown", _blown], ["late", _late], ["inn", _housekeeping], ["guest", _guest_sees]]


# ------------------------------------------------------------------------------------------------------------------- help
func _dress(ids: Array) -> PackedByteArray:
	var w := Outfit.empty()
	for x: Array in ids:
		Outfit.put(w, x[0], x[1])
	return w


func _on(ids: Array) -> void:
	play.clothes._of(1).wear = Array(_dress(ids))
	play.clothes._of(1).off = []
	play.clothes._tell(1)


func _fresh() -> void:
	wear.looks.clear()
	wear._state.burned.clear()
	wear._state.taken.clear()
	wear._say()
	p.told.clear()
	play.police.amnesty()
	notes.clear()
	lines.clear()
	me.health = 100.0
	cmd.buttons = 0


## One behind the counter who sees into the back room, and we stand in there where they do.
func _seen_in_back(ids: Array) -> Residents.Life:
	_hour(12.0)
	_on(ids)
	play.masks.put(Players.id_of(1), 0)
	me.put(p.room.spot([float(p.room.of.door), 7.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	var l := _staff(p, true, 7)
	l.one.traits.brave = 0.3
	l.one.traits.honest = 0.9
	play.minds.memory.store.erase(l.one.slot)
	await _until(func() -> bool: return vault.is_open(p) and l.mode == M.OUT and vault.holdup.stores[p.i].clerk != null, 8.0)
	for i: int in p.room.doors:
		if i != p.room.leaf and i != p.room.rear:
			play.doors.let(i, l.at)
	await _wait(1.0)
	var list: Array = []
	for iu in 60:
		for iz in 4:
			var at := Vector3((iu / 59.0 - 0.5) * (float(p.room.row.size[0]) - 1.2), 0.05, float(p.room.row.back_at) - 0.7 - iz * 0.4)
			var q := p.room.spot([at.x, at.y, at.z])
			if Workwear.Hideouts._stands(p.room.row.solids, at) and p.room.behind(q) and play.minds.combat._wall(l.at + Vector3.UP * 1.62, q + Vector3.UP * 1.3).is_empty():
				list.append(q)
	list.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(l.at) < b.distance_to(l.at))
	_fresh()
	eyes = l
	for q: Vector3 in list:                # a door may have moved meanwhile
		me.put(q + Vector3.UP * 0.05)
		await _wait(0.15)
		if play.minds.sees(l, me, true) > 0.3:
			break
	check(play.minds.sees(l, me, true) > 0.3 and p.room.behind(me.at()), "whoever stands at the counter sees into the back")
	return l


# ------------------------------------------------------------------------------------------------------------------ parts
func _what_counts() -> void:
	check(Workwear.passes_for(_dress(PLAIN), "tools")[0] == "", "a hoodie and jeans: a customer")
	check(Workwear.passes_for(_dress(CREW), "tools")[0] == "repair" and Workwear.passes_for(_dress(CREW), "hotel")[0] == "repair", "a vest and a hard hat: the repair crew, anywhere")
	check(Workwear.passes_for(_dress(CREW), "jail")[0] == "", "but not in a jail")
	check(Workwear.passes_for(_dress([["hi_vis", "hi-vis orange"], ["jeans", "blue"]]), "tools")[0] == "", "a vest alone isn't enough")
	check(Workwear.passes_for(_dress(MAID), "hotel")[0] == "housekeeping" and Workwear.passes_for(_dress(MAID), "tools")[0] == "", "a tunic: housekeeping, in hotels")
	check(Workwear.passes_for(_dress(MAID + [["rain_shell", "olive"]]), "hotel")[0] == "", "under a rain jacket nobody sees it")
	var gives := true
	for name_: String in Workwear.table().roles:
		var r: Dictionary = Workwear.table().roles[name_]
		for kind: String in r.hangs:
			gives = gives and Workwear.passes_for(_dress(r.gives), kind)[0] == name_
		for g: Array in r.gives:
			gives = gives and (Outfit.pieces[g[0]].colors as Array).has(g[1])
	check(gives, "and every set on a hook is enough where it hangs")


func _on_the_hook() -> void:
	await _behind(p)
	_on([["scrub_top", "teal"], ["rain_shell", "olive"], ["jeans", "blue"], ["sneakers", "white"]])
	_fresh()
	var h := wear.hook(p)
	check(not h.is_empty(), "there is a hook in the back room of %s" % p.room.of.name)
	if h.is_empty():
		return
	await _until(func() -> bool: return _hung() == 1, 4.0)
	check(_hung() == 1, "with something on it")
	var at := wear.where(p)
	me.put(p.room.spot([h[0].x, 0.1, h[0].z]) + Basis(Vector3.UP, p.room.yaw + float(h[1])) * Vector3(0, 0, 0.7))
	await _wait(0.4)
	await _face(at)
	check(me.prompt() == "PUT THE WORK CLOTHES ON", "\"%s\"" % me.prompt())
	var had: int = (play.clothes._of(1).closet as Array).size()
	await _tap()
	await _wait(0.4)
	check(Workwear.passes_for(Clothes.wear(Players.id_of(1)), "tools")[0] == "repair", "we have it on")
	check((play.clothes._of(1).closet as Array).size() > had, "and what we wore went home")
	check(wear.empty.has(p.i) and me.prompt() != "PUT THE WORK CLOTHES ON", "the hook is empty")
	await _until(func() -> bool: return _hung() == 0, 3.0)
	check(_hung() == 0, "to look at as well")
	Clock.game_s += 30000.0
	await _until(func() -> bool: return not wear.empty.has(p.i), 3.0)
	check(not wear.empty.has(p.i), "hours later there is a new set")


func _hung() -> int:
	for v: Node in play.world.get_children():
		if v.get_script() == preload("res://src/view/workwear_view.gd"):
			return int((v._on as Dictionary).has(p.i))
	return -1


func _back_room() -> void:
	await _seen_in_back(PLAIN)
	await _until(func() -> bool: return p.told.has(1), 5.0)
	check(p.told.has(1), "in a hoodie: out of there %s" % [lines])
	wear.count.passed = 0
	await _seen_in_back(CREW)
	await _until(func() -> bool: return wear.count.passed > 0, 5.0)
	check(wear.count.passed == 1 and notes.has("THEY TAKE YOU FOR STAFF"), "dressed for it they take us for staff")
	await _wait(6.0)
	check(not p.told.has(1) and lines.is_empty() and _known().is_empty(), "and nobody says a word %s" % [lines])


func _asked() -> void:
	var l := await _seen_in_back(CREW)
	await _until(func() -> bool: return not (wear.looks.get(1, {}) as Dictionary).is_empty(), 5.0)
	var k: Workwear.Look = (wear.looks.get(1, {}) as Dictionary).get(l.one.slot)
	check(k != null, "they look at us")
	if k == null:
		return
	k.doubt = 0.49
	await _until(func() -> bool: return k.asked, 6.0)
	check(k.asked and not lines.is_empty() and notes.has("THEY LOOK TWICE"), "after a while they ask: %s" % [lines])
	lines.clear()
	play.social.speak(l.one.id, 0)
	await _until(func() -> bool: return k.answered, 2.0)
	check(k.answered and k.doubt < 0.2, "a friendly word settles it (%.2f): %s" % [k.doubt, lines])
	k.doubt = 0.6
	await _wait(1.5)
	play.social.speak(l.one.id, 0)
	await _wait(0.5)
	check(k.doubt > 0.5, "once")
	k.doubt = 0.99
	await _until(func() -> bool: return notes.has("THEY DON'T BUY IT"), 5.0)
	check(notes.has("THEY DON'T BUY IT"), "and in the end they are sure")
	await _until(func() -> bool: return p.told.has(1), 4.0)
	check(p.told.has(1), "then it is as for anybody else")


func _blown() -> void:
	await _seen_in_back(CREW)
	await _until(func() -> bool: return notes.has("THEY TAKE YOU FOR STAFF"), 5.0)
	me.arms.take("harbor_9", 9, 9)
	cmd.slot = me.arms.has("harbor_9")
	await _until(func() -> bool: return notes.has("THEY DON'T BUY IT"), 4.0)
	check(notes.has("THEY DON'T BUY IT"), "nobody comes to fix the sink with a gun in their hand")
	cmd.slot = 0
	await _until(func() -> bool: return not me.arms.armed(), 3.0)
	p.told.clear()
	await _until(func() -> bool: return p.told.has(1), 4.0)
	check(p.told.has(1), "without it they still know")
	Clock.game_s += 50000.0
	await _wait(1.2)
	check((wear._state.burned as Dictionary).is_empty(), "until the next day")


func _late() -> void:
	var l := await _seen_in_back(CREW)
	await _until(func() -> bool: return not (wear.looks.get(1, {}) as Dictionary).is_empty(), 5.0)
	if not wear.looks.has(1):
		check(false, "they look at us")
		return
	var fast := func(hour: float, stance: int) -> float:
		_hour(hour)
		var was := me.stance
		me.stance = stance as Body.Stance
		var k: Workwear.Look = wear.looks[1][l.one.slot]
		k.doubt = 0.0
		wear.lets(1, l, p, 0.2)
		me.stance = was
		return k.doubt
	var day: float = fast.call(12.0, Body.Stance.STAND)
	var night: float = fast.call(21.0, Body.Stance.STAND)
	var low: float = fast.call(12.0, Body.Stance.CROUCH)
	check(day > 0.0 and night > day * 2.5, "at nine in the evening a repair crew is odd (%.4f, %.4f)" % [day, night])
	check(low > day * 1.5, "and so is one that sneaks about (%.4f)" % low)


func _housekeeping() -> void:
	eyes = null
	var h: Vault.Place = houses[0]
	var r := h.room
	await _before(h, 3.0, false)
	var l: Residents.Life = await _full(h)
	_send(l, h.room.door, Days.Act.HOME)
	var k := inn.room_of(l)
	await _until(func() -> bool: return l.pose == 2, 6.0)
	_hour(10.0)
	for maid: bool in [true, false]:
		_fresh()
		_on(MAID if maid else PLAIN)
		burg.state(r).seen.clear()
		burg.state(r).wakes.clear()
		play.doors.picked(Inn.leaf(r, k))
		await _until(func() -> bool: return l.mode == M.OUT and not l.nook.is_empty(), 6.0)
		l.pose = 0
		var q: Array = Inn.rooms(r)[k].at
		var mid := r.spot([(float(q[0]) + float(q[1])) * 0.5, l.at.y - r.at.y, (float(q[2]) + float(q[3])) * 0.5])
		await _put(l.at + l.at.direction_to(mid) * 1.4)
		note("room %d, they %s mode %d pose %d nook %s, we in %d, trespass %s, taken %s" % [k, r.spot_of(l.at), l.mode, l.pose, l.nook, Inn.room_at(r, me.at()), burg.trespasses(1, r), inn.taken(r, k)])
		check(burg.trespasses(1, r) and inn.hears(l, r, [1]), "in somebody's room, and they are in")
		if maid:
			await _until(func() -> bool: return notes.has("THEY TAKE YOU FOR STAFF"), 8.0)
			check(notes.has("THEY TAKE YOU FOR STAFF"), "a tunic: %s" % [lines])
			await _wait(4.0)
			check(not (burg.state(r).seen as Dictionary).has(l) and not burg.state(r).called, "they don't mind us")
		else:
			await _until(func() -> bool: return (burg.state(r).seen as Dictionary).has(l), 8.0)
			check((burg.state(r).seen as Dictionary).has(l), "a hoodie: %s" % [lines])
		await _put(_by(r, k, -1.2))


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	_hour(3.0)
	await _behind(p)
	_fresh()
	burg.state(p.room).alarm = A.OFF
	check(Game.host() == OK, "the district can be hosted")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/workwear_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 60.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var h := wear.hook(p)
	(play.players.bodies[2] as Body).put(p.room.spot([h[0].x, 0.1, h[0].z]) + Basis(Vector3.UP, p.room.yaw + float(h[1])) * Vector3(0, 0, 0.7))
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(x.prompt == "PUT THE WORK CLOTHES ON" and x.role == "repair", "a friend puts it on")
	check(bool(x.empty) and wear.empty.has(p.i), "and it is gone for both")
	check(Workwear.passes_for(Clothes.wear(Players.id_of(2)), "tools")[0] == "repair", "we see them in it")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"prompt": "", "role": "", "empty": false}
	await _until(func() -> bool: return p.room.ready and p.room.holds(me.at()), 40.0)
	await _wait(1.0)
	await _face(wear.where(p))
	await _until(func() -> bool: return me.prompt() == "PUT THE WORK CLOTHES ON", 8.0)
	x.prompt = me.prompt()
	await _tap()
	await _until(func() -> bool: return wear.empty.has(p.i), 8.0)
	await _wait(0.5)
	x.empty = wear.empty.has(p.i)
	x.role = Workwear.passes_for(Clothes.wear(Players.id_of(Net.my_peer())), "tools")[0]
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
