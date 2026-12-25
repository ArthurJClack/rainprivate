extends "res://tools/tests/test_base.gd"
## Armor plates (src/combat/plates.gd) and the gun stores that sell them (src/crime/gun_store.gd): what each stops, how it wears,
## which one is in the way, the counter and its prices, real bullets at somebody who wears them, the screen, saves, and a
## guest who buys their own and is shot at. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const GunStore := preload("res://src/crime/gun_store.gd")
const Plates := preload("res://src/combat/plates.gd")
const Guns := preload("res://src/combat/guns.gd")
const Smith := preload("res://src/combat/smith.gd")
const Kit := preload("res://src/combat/kit.gd")
const Arms := preload("res://src/combat/arms.gd")
const Combat := preload("res://src/combat/combat.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Days := preload("res://src/pop/days.gd")
const Z := Combat.Targets.Zone
const OUT := "user://tests/armor.json"

var play: Node
var store: GunStore
var me: Body
var id := 0
var cmd := Cmd.new()
var shop: Rooms.Room = null


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	store = play.gun_store
	me = play.players.mine()
	id = Players.id_of(Net.my_peer())


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	var parts := OS.get_cmdline_user_args().slice(1)
	Plates.prepare()
	Guns.prepare()
	if parts.is_empty() or parts.has("rules"):
		_rules()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.doors, Game.state.burgled]:
		d.clear()
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	await _enter_shop()
	for p: Array in [["counter", _counter], ["bullets", _bullets], ["screen", _screen], ["guest", _guest_buys]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	Game.to_menu()
	await get_tree().process_frame
	done("ARMOR")


# ------------------------------------------------------------------------------------------------------------- rules
static func _joules(gun: String, kit: PackedByteArray = PackedByteArray()) -> Array:
	var g := Guns.row(gun, kit)
	return [0.5 * float(g.cal.mass) / 1000.0 * float(g.v0) * float(g.v0), float(g.cal.area)]


func _rules() -> void:
	note("--- rules")
	var stops := {}
	for p: String in Plates.table.plates:
		var row: Dictionary = Plates.table.plates[p]
		stops[p] = []
		var said := ""
		for gun: String in ["harbor_9", "tillicum_six", "breakwater", "foundry_15", "timberline"]:
			var j := _joules(gun)
			var have := 100.0
			var n := 0
			while n < 200:
				var m := Plates.meet(row, have, j[0], j[1])
				if float(m[0]) > 0.0:
					break
				have = m[2]
				n += 1
			if n > 0:
				(stops[p] as Array).append(gun)
			said += "  %s %d" % [gun, n]
		note("%-8s stops%s" % [p, said])
	check(stops.poly == ["harbor_9", "tillicum_six", "breakwater"], "the light one is for pistols and shot")
	check(stops.steel.has("foundry_15") and not stops.steel.has("timberline"), "steel stops a 5.56, not a .308")
	check(stops.ceramic.has("timberline") and stops.boron.has("timberline"), "ceramic stops both")
	var pierce := _joules("timberline", Kit.with("timberline", PackedByteArray(), "load", "armor_piercing"))
	var by := Kit.choices("timberline", "load").has("armor_piercing")
	if by:
		var c := Plates.meet(Plates.table.plates.ceramic, 100.0, pierce[0], pierce[1])
		note("armor piercing .308 is %.0f J/cm2; behind ceramic %.0f%% is left" % [float(pierce[0]) / float(pierce[1]), float(c[0]) * 100.0])
	var worn := Plates.meet(Plates.table.plates.ceramic, 100.0, 1600.0, 0.25)
	check(float(worn[2]) < 90.0 and float(worn[2]) > 60.0, "one 5.56 cracks ceramic to %.0f%%" % worn[2])
	var steel := Plates.meet(Plates.table.plates.steel, 100.0, 1600.0, 0.25)
	check(float(steel[2]) > 90.0 and float(steel[1]) > float(worn[1]), "steel hardly minds, but more of it is felt")
	for x: Array in [[Z.CHEST, Vector3(0.1, 0, 1), Plates.FRONT], [Z.CHEST, Vector3(0, 0.2, -1), Plates.BACK], [Z.CHEST, Vector3(1, 0, 0.2), Plates.LEFT], [Z.BELLY, Vector3(-1, 0, 0.2), Plates.RIGHT],
			[Z.BELLY, Vector3(0, 0, 1), -1], [Z.HEAD, Vector3(0, 0, 1), -1], [Z.LEG_L, Vector3(1, 0, 0), -1], [Z.CHEST, Vector3.UP, -1]]:
		if Plates.face(x[0], x[1]) != x[2]:
			check(false, "zone %d, flying %s meets plate %d" % x)
	check(Plates.clean(PackedByteArray([9, 50, 2, 200, 3, 0, 1])) == PackedByteArray([0, 0, 2, 100, 0, 0, 0, 0]), "any bytes make a set")
	var s := Plates.of(["steel", "", "steel", "steel"])
	check(is_equal_approx(Plates.weight(s), 7.6), "a steel front and both sides weigh %.1f kg" % Plates.weight(s))
	s[1] = 50
	check(Plates.price(s, Plates.FRONT, "ceramic") == 480 - 46, "the old one is worth half of what a whole one would be: $%d" % Plates.worth(s, Plates.FRONT))


# ------------------------------------------------------------------------------------------------------------- the store
func _enter_shop() -> void:
	var all: Array = play.interiors.all.filter(func(r: Rooms.Room) -> bool: return Rooms.kit(r).get("guns", false))
	check(all.size() >= 2, "%d gun stores: %s" % [all.size(), all.map(func(r: Rooms.Room) -> String: return r.of.name)])
	shop = all[0]
	me.put(shop.at + Basis(Vector3.UP, shop.yaw).z * 3.0 + Vector3.UP * 0.2)
	await _until(func() -> bool: return shop.ready, 8.0)
	var staffed: Array = []
	for i in 40:
		staffed = all.filter(func(r: Rooms.Room) -> bool: return play.residents.open.has(r.door)).map(func(r: Rooms.Room) -> String: return r.of.name)
		if staffed.size() == all.size():
			break
		await _wait(0.1)
	check(not staffed.is_empty(), "at noon somebody works at %s" % [staffed])
	play.residents.open[shop.door] = true
	me.put(shop.spot([float(shop.of.door), 0.1, -1.2]))
	await _wait(0.4)
	note("%s has %s" % [shop.of.name, shop.row.keys()])


func _ask(what: String, x: Variant) -> void:
	store.ask(what, x)
	await _wait(0.25)


func _counter() -> void:
	check(store.store(me.at()) == shop, "we stand in it, and it is open")
	check(play.smith.bench(me), "it has a bench for the gunsmith")
	var w := Outfit.empty()
	for s: Array in [["tee", "white"], ["jeans", "blue"], ["sneakers", "white"]]:
		Outfit.put(w, s[0])
	play.clothes._of(1).wear = Array(w)
	play.clothes._tell(1)
	var key := Wallet.key_of(1)
	for i in range(1, Arms.SLOTS):
		me.arms.carried[i] = {}
	Game.state.cash[key] = 5000
	await _ask("plate", ["steel", [0]])
	check(Wallet.has(1) == 5000 and Plates.is_empty(GunStore.set_of(id)), "no plate without a carrier to put it in")
	await _ask("gun", "wasp")
	check(me.arms.has("wasp") > 0 and Wallet.has(1) == 5000 - 1450, "a Wasp for $1450")
	await _ask("gun", "wasp")
	check(Wallet.has(1) == 3550, "not a second one")
	var at := me.arms.has("wasp")
	var deal := GunStore.box(me.arms, at)
	await _ask("rounds", at)
	check(int(me.arms.carried[at].spare) == 30 and Wallet.has(1) == 3550 - int(deal[0]), "thirty rounds for $%d" % deal[0])
	var had := Wallet.has(1)
	await _ask("carrier", "olive")
	check(GunStore.carries(id) and Wallet.has(1) == had - 190, "a carrier, and it is on")
	await _ask("plate", ["ceramic", [Plates.FRONT]])
	await _ask("plate", ["steel", [Plates.BACK]])
	await _ask("plate", ["poly", [Plates.LEFT, Plates.RIGHT]])
	check(GunStore.set_of(id) == Plates.of(["ceramic", "steel", "poly", "poly"]) and Wallet.has(1) == had - 190 - 480 - 230 - 160, "four plates, $%d left" % Wallet.has(1))
	await _wait(0.2)
	check(is_equal_approx(me.laden, 2.7 + 3.8 + 1.3), "%.1f kg of them on us" % me.laden)
	Game.state.cash[key] = 100
	await _ask("plate", ["boron", [Plates.FRONT]])
	check(Wallet.has(1) == 100 and GunStore.set_of(id)[0] == 3, "no money, no plate")
	await _ask("plate", ["", [Plates.BACK]])
	check(Wallet.has(1) == 192 and GunStore.set_of(id)[2] == 0, "one sold back")
	for bad: Array in [["plate", ["steel", [7]]], ["plate", ["gold", [0]]], ["plate", ["", [1]]], ["gun", "cannon"], ["rounds", 99], ["carrier", "pink"], ["nonsense", 3], ["plate", 5]]:
		await _ask(bad[0], bad[1])
	check(Wallet.has(1) == 192, "nonsense buys nothing")
	check((Game.state.people.plates as Dictionary)[key] == Array(GunStore.set_of(id)), "it is in the save")
	play.residents.open.erase(shop.door)
	check(store.store(me.at()) == null, "closed is closed")
	play.residents.open[shop.door] = true


## Somebody in the open, shot at from there with that gun. How much health it took.
func _shoot(who: int, from: Vector3, up: float, gun: String, one: bool = true) -> float:
	var w: Combat.Wounds = play.combat.wounds.get(who)
	var before := w.health
	var b: Body = play.players.bodies[Players.peer_of(who)]
	var to := b.at() + Vector3.UP * up
	var a := b.at() + Basis(Vector3.UP, b.yaw) * from + Vector3.UP * up
	var g := Guns.row(gun)
	play.combat._loose(Players.id_of(77), gun, g if not one else g.merged({"cal": (g.cal as Dictionary).merged({"pellets": 1, "spread_deg": 0.0}, true)}, true), a, (to - a).normalized(), 0.0, 1, Clock.tick_count + Clock.alpha(), true, false)
	await _wait(0.3)
	return before - w.health


func _bullets() -> void:
	me.put(Vector3(-262.0, 3.8, 14.0))
	cmd.slot = 0
	await _wait(0.8)
	var w := Outfit.empty()
	for s: String in ["tee", "jeans", "sneakers"]:
		Outfit.put(w, s)
	play.clothes._of(1).wear = Array(w)
	play.clothes._tell(1)
	store.put(id, Plates.of(["ceramic", "steel", "poly", "poly"]))
	play.combat.nurse(id)
	var bare := await _shoot(id, Vector3(0, 0, -6), 1.32, "harbor_9")
	check(bare > 30.0 and GunStore.set_of(id)[1] == 100, "plates at home stop nothing: %.0f of health" % bare)
	Outfit.put(w, "plate_carrier")
	play.clothes._of(1).wear = Array(w)
	play.clothes._tell(1)
	play.combat.nurse(id)
	var heard: Array = []
	var ear := func(_at: Vector3, _n: Vector3, m: String, what: String, _b: Variant) -> void: heard.append([m, what])
	play.combat.struck.connect(ear)
	var front := await _shoot(id, Vector3(0, 0, -6), 1.32, "foundry_15")
	check(front < 8.0 and front > 0.0 and GunStore.set_of(id)[1] < 90, "a 5.56 in the chest plate: %.1f of health, %d%% of the plate left" % [front, GunStore.set_of(id)[1]])
	check(heard == [["ceramic", "plate"]], "and it sounds like that, no blood: %s" % [heard])
	play.combat.nurse(id)
	var back := await _shoot(id, Vector3(0, 0, 6), 1.32, "timberline")
	check(back > 8.0 and back < 95.0 and GunStore.set_of(id)[3] < 100, "a .308 goes through the steel in the back: %.0f" % back)
	play.combat.nurse(id)
	var side := await _shoot(id, Vector3(-6, 0, 0), 1.02, "harbor_9")
	var arm := GunStore.set_of(id)[5]
	note("from the left: %.0f of health, left plate %d%%" % [side, arm])
	play.combat.nurse(id)
	var low := await _shoot(id, Vector3(0, 0, -6), 1.0, "harbor_9")
	check(low > 20.0, "under the plate it goes in: %.0f" % low)
	play.combat.nurse(id)
	var hits := 0
	while GunStore.set_of(id)[0] != 0 and hits < 40:
		await _shoot(id, Vector3(0, 0, -6), 1.32, "foundry_15")
		play.combat.nurse(id)
		hits += 1
	check(GunStore.set_of(id)[0] == 0 and hits > 2 and hits < 20, "%d more and it is crumbs" % hits)
	play.combat.struck.disconnect(ear)
	play.combat.nurse(id)


func _key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _screen() -> void:
	me.put(shop.spot([float(shop.of.door), 0.1, -1.2]))
	play.residents.open[shop.door] = true
	Game.state.cash[Wallet.key_of(1)] = 3000
	Wallet.change(1, 0, &"test")
	await _wait(0.8)
	await _key(KEY_O)
	var c: Control = play.hud.counter
	check(c.visible and not play.hud.wardrobe.visible, "O opens the counter, not the wardrobe")
	if not c.visible:
		return
	c.row = 2
	await _key(KEY_E)
	await _wait(0.4)
	check(GunStore.carries(id), "E buys the carrier")
	store.put(id, Plates.none())
	await _key(KEY_S)
	check(c.row == 3, "S goes to the plates")
	await _key(KEY_D)
	await _key(KEY_E)
	await _wait(0.4)
	check(GunStore.set_of(id) == Plates.of(["steel", "", "", ""]), "and the second is steel: %s" % [GunStore.set_of(id)])
	await _key(KEY_O)
	await _wait(0.1)
	check(not c.visible, "O again and we're done")


# ------------------------------------------------------------------------------------------------------------- a guest
func _guest_buys() -> void:
	var w := Outfit.empty()
	for s: String in ["tee", "plate_carrier", "jeans", "sneakers"]:
		Outfit.put(w, s)
	play.clothes._of(1).wear = Array(w)
	play.clothes._tell(1)
	store.put(id, Plates.of(["boron", "", "", ""]))
	me.put(shop.spot([float(shop.of.door), 0.1, -1.2]))
	play.residents.open[shop.door] = true
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/armor_test.tscn", "--", "joins"])
	check(await _until(func() -> bool: return play.players.bodies.size() == 2, 60.0), "a guest comes in")
	note("open by itself: %s" % [play.residents.open.keys().size()])
	play.residents.open[shop.door] = true
	await _wait(1.0)
	Net.calls.send(&"shops", [[shop.door], []])
	var peer: int = play.players.bodies.keys().filter(func(p: int) -> bool: return p != 1)[0] if play.players.bodies.size() == 2 else 0
	if peer == 0:
		OS.kill(pid)
		return
	var b: Body = play.players.bodies[peer]
	var who := Players.id_of(peer)
	b.put(shop.spot([float(shop.of.door), 0.1, -2.0]))
	b.arms.take("foundry_15")
	Game.state.cash[Wallet.key_of(peer)] = 2000
	check(await _until(func() -> bool: return GunStore.set_of(who) == Plates.of(["steel", "steel", "", ""]), 60.0), "the guest buys a carrier and two plates")
	check(Wallet.has(peer) == 2000 - 190 - 460, "and pays for them")
	var built := Kit.named("foundry_15", "far")
	check(await _until(func() -> bool: return Smith.kit_of(who, "foundry_15") == built, 10.0), "and puts together a rifle at the bench there")
	b.put(Vector3(-262.0, 3.8, 14.0))
	await _wait(1.0)
	play.combat.nurse(who)
	var took := await _shoot(who, Vector3(0, 0, -6), 1.32, "foundry_15")
	check(took < 10.0 and GunStore.set_of(who)[1] < 100, "a 5.56 costs the guest %.1f, the plate is at %d%%" % [took, GunStore.set_of(who)[1]])
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if not x is Dictionary:
		check(false, "the guest reports back")
		OS.kill(pid)
		return
	note("guest: %s" % JSON.stringify(x))
	check((x.host as Array).map(func(v: float) -> int: return int(v)) == Array(GunStore.set_of(id)), "it knows what we wear")
	check((x.own as Array).map(func(v: float) -> int: return int(v)) == Array(GunStore.set_of(who)), "and what is left of its own")
	check(x.gun, "its rifle is what it built")
	check(is_equal_approx(float(x.kg), 7.6), "and feels the weight")
	OS.kill(pid)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	await _until(func() -> bool: return store.store(me.at()) != null, 20.0)
	await _wait(1.0)
	store.ask("carrier", "tan")
	await _until(func() -> bool: return GunStore.carries(id), 6.0)
	store.ask("plate", ["steel", [0, 1]])
	await _until(func() -> bool: return GunStore.set_of(id)[0] != 0, 6.0)
	await _until(func() -> bool: return me.arms.has("foundry_15") > 0, 6.0)
	play.smith.ask(me.arms.has("foundry_15"), "foundry_15", Kit.named("foundry_15", "far"))
	await _until(func() -> bool: return GunStore.set_of(id)[1] < 100, 20.0)
	await _wait(0.5)
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"host": Array(GunStore.set_of(Players.id_of(1))), "own": Array(GunStore.set_of(id)), "kg": me.laden, "gun": Smith.kit_of(id, "foundry_15") == Kit.named("foundry_15", "far")}))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(15.0).timeout
	get_tree().quit()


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
