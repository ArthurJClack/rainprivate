extends "res://tools/tests/test_base.gd"
## Clothes (src/clothing): what sets are good for, that taking the jacket off changes what a witness says, that a long coat
## hides a rifle and a t-shirt doesn't, the wardrobe, saved outfits, a shop, rain, blood, armor, what residents put on, the
## screen, and a guest who sees and does the same. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Memory := preload("res://src/pop/memory.gd")
const Senses := preload("res://src/pop/senses.gd")
const Book := preload("res://src/police/book.gd")
const Minds := preload("res://src/pop/minds.gd")
const Residents := preload("res://src/pop/residents.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Combat := preload("res://src/combat/combat.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/clothing.json"
const PLACE := Clothes.Place

var play: Node
var clothes: Clothes
var me: Body
var id := 0
var cmd := Cmd.new()
var notes: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	clothes = play.clothes
	clothes.noted.connect(func(t: String) -> void: notes.append(t))
	me = play.players.mine()
	id = Players.id_of(Net.my_peer())


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	var parts := OS.get_cmdline_user_args().slice(1)
	if parts.is_empty() or parts.has("sets"):
		_sets()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.doors, Game.state.burgled]:
		d.clear()
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	for p: Array in [["jacket", _jacket], ["rail", _rail], ["shop", _shop], ["gun", _gun], ["rain", _rain], ["blood", _blood], ["armor", _armor], ["folk", _folk], ["saved", _saved], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	note("clothes %.3f ms a frame now, %.3f at most" % [Cost.avg(&"clothes"), Cost.peak(&"clothes")])
	Game.to_menu()
	await get_tree().process_frame
	done("CLOTHING")


static func _wearing(ids: Array) -> PackedByteArray:
	var w := Outfit.empty()
	for x: Variant in ids:
		if x is Array:
			Outfit.put(w, x[0], x[1])
		else:
			Outfit.put(w, x)
	return w


func _on(ids: Array) -> void:
	clothes._of(1).wear = Array(_wearing(ids))
	clothes._of(1).off = []
	clothes._tell(1)
	clothes._wash(id, [0.0, 0.0, 0.0, 0.0, 0.0])


# ----------------------------------------------------------------------------------------------------------------- the numbers
func _sets() -> void:
	Outfit.prepare()
	var ns: Dictionary = {}
	for k: String in Outfit.pieces:
		var p: Dictionary = Outfit.pieces[k]
		ns[int(p.n)] = true
		if not String(p.slot) in Outfit.SLOTS or (p.colors as Array).any(func(c: String) -> bool: return not Outfit.colors.has(c)) or (p.pats as Array).any(func(c: String) -> bool: return not c in Outfit.PATTERNS):
			check(false, "%s fits its slot, colors and patterns" % k)
	check(ns.size() == Outfit.pieces.size() and Outfit.pieces.size() >= 45, "%d pieces, each with its own number" % ns.size())
	check(Outfit.BYTES < 40, "what one wears is %d bytes" % Outfit.BYTES)
	var shirt := _wearing(["tee", "jeans", "sneakers"])
	var coat := _wearing(["tee", "trench", "jeans", "sneakers"])
	var rain := _wearing(["tee", "rain_shell", "rain_pants", "rain_boots"])
	var snow := _wearing(["thermal", "sweater", "puffer", "jeans", "work_boots", "beanie"])
	var rifle := float(Combat.Arms.Guns.row("foundry_15").cm)
	check(Outfit.hides(coat) >= rifle and Outfit.hides(shirt) < rifle, "a long coat hides a rifle, a t-shirt doesn't (%.0f and %.0f cm of %.0f)" % [Outfit.hides(coat), Outfit.hides(shirt), rifle])
	check(Outfit.dry(rain) > 0.9 and Outfit.dry(shirt) < 0.1, "rain stays out of rain gear (%.2f), not out of cotton (%.2f)" % [Outfit.dry(rain), Outfit.dry(shirt)])
	check(Outfit.warmth(snow) > Outfit.warmth(shirt) * 3.0, "layers are warm (%.0f and %.0f)" % [Outfit.warmth(snow), Outfit.warmth(shirt)])
	var a: Dictionary = Outfit.look(5, coat).says
	var b: Dictionary = Outfit.look(5, shirt).says
	note(Memory.words(a))
	note(Memory.words(b))
	check(a.coat == "long coat" and b.coat == "t-shirt" and Memory.words(a) != Memory.words(b), "without the coat they are described differently")
	for x: Dictionary in [a, b]:
		x.erase("face")
	check(Book.fits(a, {}, b, {}) == -1 and not Book.same(a, b), "and the police look for somebody else")
	var far := Senses.made_out(a, 0.08)
	check(far.has("top") and not far.has("coat") and Memory.words(far).contains("something"), "from far away it is only a color: %s" % Memory.words(far))
	var specs := a.duplicate()
	specs.eyes = "sunglasses"
	check(Book.same(a, specs) and Book.fits(a, {}, specs, {}) == Book.fits(a, {}, a, {}), "sunglasses alone don't make it somebody else")
	check(not Outfit.real([1, 250, 0]) and not Outfit.real([200, 1, 0]) and not Outfit.real(["x"]) and Outfit.real([shirt[0], shirt[1], shirt[2]]), "nobody sends us clothes that don't exist")
	var tops: Dictionary = {}
	for i in 200:
		tops[Outfit.of(i).says.top + Outfit.of(i).says.coat] = true
	check(tops.size() > 30, "200 people, %d different tops" % tops.size())


# ------------------------------------------------------------------------------------------------------------------ on somebody
func _jacket() -> void:
	_on(["tee", ["hoodie", "gray"], ["rain_shell", "olive"], "jeans", "sneakers"])
	me.put(play.home.room.spot(play.home.room.row.start.at) + Vector3.UP * 0.05)
	await _wait(0.5)
	var before := Minds.worn(id)
	check(before.top == "olive" and before.coat == "rain jacket", "an olive rain jacket: %s" % Memory.words(before))
	var drawn: Node = play.people.own()
	clothes.ask("outer")
	await _wait(0.4)
	var after := Minds.worn(id)
	check(after.top == "gray" and after.coat == "hoodie", "without it a gray hoodie: %s" % Memory.words(after))
	check(play.people.own() != null and play.people.own() != drawn, "and they are drawn that way")
	clothes.ask("outer")
	await _wait(0.4)
	check(Minds.worn(id) == before, "on again, the same person as before")
	# A case with the jacket in it, seen by nobody we met.
	var b := Book.new(play.police.forces[0].row, [])
	b.report({"what": "robbery", "x": me.at().x, "y": me.at().y, "z": me.at().z, "desc": Senses.made_out(before, 0.3), "car": {}, "case": 9}, 0.0)
	check(b.heat(id, before, {}) > 0 and b.heat(id, after, {}) == 0, "they are after the jacket, not after us without it")


func _rail() -> void:
	_on(["tee", "jeans", "sneakers"])
	var room: Rooms.Room = play.home.room
	me.put(room.spot([1.4, 0.1, -3.0]))
	await _wait(0.3)
	check(clothes.place(me, 1) == PLACE.NONE, "in the middle of the room there is nothing to change into")
	clothes.ask("put", 0)
	await _wait(0.3)
	check(Array(Clothes.sets[id]) == Array(_wearing(["tee", "jeans", "sneakers"])), "and nothing happens when asked")
	me.put(room.spot([-0.42, 0.25, -7.1]))
	await _wait(0.4)
	check(clothes.place(me, 1) == PLACE.HOME, "the rail in the room is where one changes")
	var had: int = clothes.mine.closet.size()
	var hood := (clothes.mine.closet as Array).find_custom(func(x: Array) -> bool: return Outfit.by_n[int(x[0])].id == "hoodie")
	clothes.ask("put", hood)
	await _wait(0.3)
	check(Outfit.at(Clothes.sets[id], Outfit.MID).get("id", "") == "hoodie" and clothes.mine.closet.size() == had - 1, "the hoodie goes on")
	clothes.ask("strip", Outfit.BASE)
	await _wait(0.3)
	check(Outfit.at(Clothes.sets[id], Outfit.BASE).is_empty() and clothes.mine.closet.size() == had, "the t-shirt hangs there instead")
	clothes.ask("save", 2)
	await _wait(0.3)
	var kept := Array(Clothes.sets[id])
	_on(["tank", "shorts", "sneakers"])
	clothes._of(1).closet.append_array([[1, 1, 0]])
	await _wait(0.3)
	clothes.ask("wear", 2)
	await _wait(0.3)
	check(Outfit.at(Clothes.sets[id], Outfit.MID).get("id", "") != "" or not (clothes.mine.closet as Array).any(func(x: Array) -> bool: return Array(x) == kept.slice(3, 6)), "an outfit goes on as far as it is there")
	# The screen.
	var w: Control = play.hud.wardrobe
	await _key(KEY_O)
	await _wait(0.2)
	check(w.visible and w.tab == -1, "O opens the wardrobe")
	check(await _until(func() -> bool: return play.cam.mirror == 0.0 and (play.cam.position - play.people.own().position).dot(me.forward()) > 0.5, 2.0), "and the camera goes round to the front")
	w._step_tab(1)
	w._move(1)
	check(not play.people.trying.is_empty(), "what is under the cursor is tried on")
	var pick: Array = w._rows[w.pick]
	w.choose()
	await _wait(0.4)
	check(Array(Clothes.sets[id]) == Array(pick[4]), "and goes on: %s" % pick[2])
	await _key(KEY_O)
	await _wait(0.2)
	check(play.people.trying.is_empty() and not w.visible, "done")


func _shop() -> void:
	var shop: Rooms.Room = null
	for r: Rooms.Room in play.interiors.all:
		if String(r.of.name).contains("OUTFITTERS"):
			shop = r
			break
	check(shop != null, "there is a clothes shop")
	if shop == null:
		return
	me.put(shop.at + Basis(Vector3.UP, shop.yaw).z * 3.0 + Vector3.UP * 0.2)
	await _until(func() -> bool: return shop.ready, 8.0)
	play.residents.open[shop.door] = true
	me.put(shop.spot([float(shop.of.door), 0.1, -1.2]))
	await _wait(0.4)
	check(clothes.place(me, 1) == PLACE.SHOP, "in %s one can try things on" % shop.of.name)
	var list := Clothes.stock(shop)
	check(list.size() >= 15 and list == Clothes.stock(shop), "%d things, the same for everybody" % list.size())
	Clock.game_s += Days.DAY
	check(list != Clothes.stock(shop), "tomorrow it has others")
	Clock.game_s -= Days.DAY
	Game.state.cash[Wallet.key_of(1)] = int(list[4][1]) + 3
	var closet: int = clothes.mine.closet.size()
	clothes.ask("buy", 4)
	await _wait(0.3)
	var p: Dictionary = Outfit.by_n[int(list[4][0][0])]
	check(Wallet.has(1) == 3 and Outfit.at(Clothes.sets[id], Outfit.SLOTS.find(p.slot)).id == p.id, "$%d for a %s, and it is on" % [list[4][1], p.name])
	notes.clear()
	clothes.ask("buy", 5)
	await _wait(0.3)
	check(Wallet.has(1) == 3 and not notes.is_empty() and clothes.mine.closet.size() <= closet + 1, "no money, no clothes: %s" % [notes])
	play.residents.open.erase(shop.door)
	check(clothes.place(me, 1) == PLACE.NONE, "closed, and nobody sells anything")


# ------------------------------------------------------------------------------------------------------------- what it is good for
func _gun() -> void:
	_on(["tee", "jeans", "sneakers"])
	me.arms.take("foundry_15", 30, 60)
	cmd.slot = 0
	await _wait(1.2)
	check(me.arms.cur == 0 and me.back == "foundry_15", "a rifle on the back of a t-shirt")
	check(Players.looks(me)[11] != 0, "everybody hears of it")
	_on(["tee", "trench", "jeans", "sneakers"])
	await _wait(0.4)
	check(me.back == "" and Players.looks(me)[11] == 0, "under a long coat nobody sees it")
	clothes.ask("outer")
	await _wait(0.5)
	check(me.back == "foundry_15", "coat off, there it is again")
	for i in Combat.Arms.SLOTS:
		me.arms.carried[i] = {}


func _rain() -> void:
	play.weather.turn("downpour", true)
	var street: Vector3 = Vector3(play.home.room.spot([1.6, 0.2, 7.0]))
	me.put(street)
	_on(["tee", "jeans", "sneakers"])
	me.chill = 0.0
	clothes.chill[1] = 0.0
	for i in 40:
		clothes._weather(1, me)
	var cotton := Clothes.soil_of(id, Clothes.WET)
	var cold := me.chill
	_on(["thermal", "sweater", "rain_shell", "rain_pants", "rain_boots"])
	clothes.chill[1] = 0.0
	for i in 40:
		clothes._weather(1, me)
	check(cotton > 0.6 and cold > 0.4, "40 s of a downpour in a t-shirt: %.2f wet, %.2f cold" % [cotton, cold])
	check(Clothes.soil_of(id, Clothes.WET) < 0.1 and me.chill < 0.1, "in rain gear %.2f and %.2f" % [Clothes.soil_of(id, Clothes.WET), me.chill])
	me.chill = 0.9
	me.stamina = 0.2
	me._rest = 3.0
	var by := me.stamina
	me.step(Cmd.new())
	by = me.stamina - by
	me.chill = 0.0
	var plain := me.stamina
	me.step(Cmd.new())
	check(by < (me.stamina - plain) * 0.6, "cold, the breath comes back slower")
	clothes._wash(id, [1.0, 0.5, 0.0, 0.0, 0.0])
	me.put(play.home.room.spot([1.4, 0.1, -3.0]))
	await _wait(0.3)
	for i in 160:
		clothes._weather(1, me)
	check(Clothes.soil_of(id, Clothes.WET) < 0.02 and Clothes.soil_of(id, Clothes.DIRT) > 0.4, "under a roof it dries, the mud stays")
	clothes.rested(1)
	check(Clothes.soil_of(id, Clothes.DIRT) == 0.0, "a night's rest and it is clean")
	play.weather.turn("clear", true)


func _blood() -> void:
	_on(["tee", ["hoodie", "gray"], "work_jacket", "jeans", "sneakers"])
	clothes._hurt(id, 1, me.at(), id, 60.0, 40.0, true)
	await _wait(0.2)
	check(Minds.worn(id).has("blood") and Memory.words(Minds.worn(id)).contains("blood"), "hit, and it shows: %s" % Memory.words(Minds.worn(id)))
	clothes.ask("outer")
	await _wait(0.4)
	check(not Minds.worn(id).has("blood"), "it was on the jacket")
	clothes.ask("outer")
	await _wait(0.4)
	check(Minds.worn(id).has("blood"), "and still is")
	clothes.rested(1)


func _armor() -> void:
	_on(["tee", "jeans", "sneakers"])
	check(clothes.stops(id, Combat.Targets.Zone.CHEST) == 0.0, "cotton stops nothing")
	_on(["tee", "soft_vest", "jeans", "sneakers"])
	check(is_equal_approx(clothes.stops(id, Combat.Targets.Zone.CHEST), 0.35) and clothes.stops(id, Combat.Targets.Zone.LEG_L) == 0.0, "a soft vest stops a third of it, in front of the chest")
	play.combat.nurse(id)
	play.combat._land(id, id, Combat.Targets.Zone.CHEST, me.at(), 50.0, true, true)
	check(is_equal_approx(play.combat.wounds[id].health, 67.5), "50 of harm costs 32 (%.0f left)" % play.combat.wounds[id].health)
	_on(["tee", "plate_carrier", "jeans", "sneakers"])
	check(Minds.worn(id).coat == "plate carrier", "and nobody misses that one is wearing it")
	play.combat.nurse(id)
	clothes.rested(1)


func _folk() -> void:
	var lives: Array = play.residents.lives
	check(Clothes.kits.size() >= lives.size() - 4, "%d of %d residents have dressed" % [Clothes.kits.size(), lives.size()])
	var n := {}
	var told := {}
	for l: Residents.Life in lives:
		if Clothes.kits.has(l.one.id):
			var k: String = Clothes.KITS[int(Clothes.kits[l.one.id]) & 15]
			n[k] = int(n.get(k, 0)) + 1
			told[Memory.words(Clothes.says(l.one.id))] = true
	note("%s, %d descriptions" % [n, told.size()])
	check(n.size() >= 5 and told.size() > lives.size() * 0.85, "by their work and their money, and hardly two alike")
	var one: Residents.Life = lives[lives.find_custom(func(l: Residents.Life) -> bool: return not play.residents.out.has(l.one.id) and l.mode == Residents.M.IN)]
	var before := Outfit.dry(Clothes.wear(one.one.id))
	play.weather.turn("downpour", true)
	clothes._dress_them()
	var dry := 0
	var indoors := 0
	for l: Residents.Life in lives:
		if not play.residents.out.has(l.one.id) and Clothes.kits.has(l.one.id):
			indoors += 1
			dry += int(Outfit.dry(Clothes.wear(l.one.id)) > 0.3)
	check(dry > indoors * 0.8, "it rains: %d of %d put on something for it (%.2f was the first one's)" % [dry, indoors, before])
	# Whoever stays in a room hangs the coat up, and takes it again on the way out.
	var nook: Array = one.nook
	var act: int = one.plan[one.k].act
	one.nook = [one.one.home, 0]
	one.plan[one.k].act = Residents.Days.Act.HOME
	play.residents.settled.emit(one)
	check(int(Clothes.kits[one.one.id]) & 0x70 == 0, "dressed for a room in there")
	play.residents.steps_out.emit(one)
	check(int(Clothes.kits[one.one.id]) & 0x70 == clothes._asks() and clothes._asks() != 0, "and for the rain again when they go")
	one.nook = nook
	one.plan[one.k].act = act
	play.weather.turn("clear", true)


func _saved() -> void:
	_on(["tee", ["puffer", "red"], "jeans", "sneakers"])
	clothes._soil(id, PackedByteArray([0, 40, 0, 0]), 0.0)
	clothes._of(1).soil = [0.0, 0.4, 0.0, 0.0, 0.0]
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.state.people.wardrobe))
	Game.state.people.wardrobe = d
	clothes._all = d
	Clothes.sets.erase(id)
	clothes._enter(1)
	check(Outfit.at(Clothes.sets[id], Outfit.OUTER).id == "puffer" and is_equal_approx(Clothes.soil_of(id, Clothes.DIRT), 0.4), "out of a save they come as they were, mud and all")
	d[Wallet.key_of(1)].wear = [255, 255, 255]
	d[Wallet.key_of(1)].closet = [[1, 1, 0], [250, 1, 1]]
	clothes._enter(1)
	check((clothes._of(1).closet as Array).size() == 1 and clothes._of(1).wear.size() == Outfit.BYTES, "and a broken save does no harm")
	clothes.rested(1)


# ------------------------------------------------------------------------------------------------------------------- with a guest
func _guest_sees() -> void:
	_on(["tee", ["rain_shell", "olive"], "jeans", "sneakers"])
	me.put(play.home.room.spot([-0.42, 0.25, -7.1]))
	check(Game.host() == OK, "the district can be hosted")
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/clothing_test.tscn", "--", "joins"]
	var pid := OS.create_process(OS.get_executable_path(), args)
	check(await _until(func() -> bool: return play.players.bodies.size() == 2, 60.0), "a guest comes in")
	var peer: int = play.players.bodies.keys().filter(func(p: int) -> bool: return p != 1)[0] if play.players.bodies.size() == 2 else 0
	if peer == 0:
		OS.kill(pid)
		return
	var b: Body = play.players.bodies[peer]
	b.put(play.home.room.spot([-0.3, 0.25, -7.2]))
	clothes._hurt(id, 1, me.at(), id, 60.0, 40.0, true)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if not x is Dictionary:
		check(false, "the guest reports back")
		OS.kill(pid)
		return
	note("guest: %s" % JSON.stringify(x))
	check(x.host == Memory.words(Minds.worn(id)), "it sees what we wear, and the blood: %s" % x.host)
	check(int(x.kits) == Clothes.kits.size(), "and what %d residents wear" % int(x.kits))
	check(x.own == "hoodie" and Outfit.at(Clothes.sets[Players.id_of(peer)], Outfit.MID).get("id", "") == "hoodie", "it puts on a hoodie of its own, and we see it")
	check(Outfit.at(Clothes.sets[id], Outfit.OUTER).get("id", "") == "rain_shell", "nobody else's clothes change with it")
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	var host := Players.id_of(1)
	await _until(func() -> bool: return Minds.worn(host).has("blood"), 20.0)
	await _until(func() -> bool: return clothes.place(me) == PLACE.HOME, 15.0)
	await _wait(1.0)
	var i := (clothes.mine.closet as Array).find_custom(func(x: Array) -> bool: return Outfit.by_n[int(x[0])].id == "hoodie")
	clothes.ask("put", i)
	await _until(func() -> bool: return Outfit.at(Clothes.wear(id), Outfit.MID).get("id", "") == "hoodie", 6.0)
	var x := {"host": Memory.words(Minds.worn(host)), "kits": Clothes.kits.size(), "own": Outfit.at(Clothes.wear(id), Outfit.MID).get("id", ""), "place": clothes.place(me)}
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(15.0).timeout
	get_tree().quit()


func _key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		if ok.call():
			return true
		await get_tree().process_frame
	return ok.call()
