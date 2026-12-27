extends "res://tools/tests/store_test.gd"
## Laundries (src/economy/washers.gd), on the waterfront: which machines are free, red bills that go round and come out
## cleaner, a jacket with blood on it, a load nobody comes back for, marked bills that go through the books into an account
## and freeze when somebody reads it, saves, and a guest who does it too. `-- only <part ...>`.

const Washers := preload("res://src/economy/washers.gd")
const Cash := preload("res://src/economy/cash.gd")
const Bank := preload("res://src/economy/bank.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Players := preload("res://src/actors/players.gd")
const RED := "STAINED BILLS"

var wash: Washers


func _title() -> String:
	return "WASHERS"


func _cheap() -> void:
	check(Cost.avg(&"washers") < 0.05, "the machines cost %.3f ms a frame, %.3f to draw" % [Cost.avg(&"washers"), Cost.avg(&"washers_view")])


func _parts() -> Array:
	wash = play.washers
	wash.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	return [["room", _room], ["bills", _bills], ["coat", _coat], ["late", _late], ["books", _books], ["saved", _saved], ["guest", _guest_sees]]


func _laundry(back: int = -1) -> Vault.Place:
	for p in vault.all:
		if p.kind == "laundry" and (back < 0 or int(Washers.keeps_books(p.room)) == back):
			return p
	return null


func _inside(p: Vault.Place, hour: float) -> void:
	_hour(hour)
	me.put(p.room.spot([float(p.room.of.door), -1.5]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(p, true)
	await _until(func() -> bool: return vault.is_open(p), 4.0)
	play.police.amnesty()
	burg.lose(1)
	wash.drums.clear()
	notes.clear()
	lines.clear()
	Game.state.cash[Wallet.key_of(1)] = 100
	play.clothes.rested(1)


## In front of a machine that is free, or of that one.
func _at(p: Vault.Place, k: int = -1) -> int:
	for i in Washers.of(p).size():
		if k >= 0 and i != k or k < 0 and (wash.busy(p, i) or wash.drums.has(p.i * 64 + i)):
			continue
		var d: Array = Washers.of(p)[i]
		var at := Washers.where(p, i)
		await _put(Vector3(at.x, p.room.at.y, at.z) + Basis(Vector3.UP, p.room.yaw + float(d[3])).z * 0.6)
		await _face(at)
		if wash.near(me, p) == Washers.FIRST + i or k >= 0:
			return i
	return -1


func _room() -> void:
	var p := _laundry()
	check(p != null, "there is a laundry")
	await _inside(p, 13.0)
	var n := Washers.of(p).size()
	var in_use: int = range(n).filter(func(k: int) -> bool: return wash.busy(p, k)).size()
	check(n >= 4 and n <= Washers.MOST, "%s has %d machines, %d of them in use" % [p.room.of.name, n, in_use])
	check(in_use < n, "some are free")
	await _at(p, 0)
	check(wash.near(me, p) == 0, "with nothing to wash nobody is asked to (\"%s\")" % me.prompt())


func _bills() -> void:
	var p := _laundry()
	await _inside(p, 13.0)
	burg._swag(1).append([RED, 2600])
	burg._tell_swag(1)
	var k := await _at(p)
	check(k >= 0 and me.prompt() == "WASH $2000, $3", "red bills, a free machine: \"%s\"" % me.prompt())
	await _tap()
	await _until(func() -> bool: return wash.drums.size() == 1, 2.0)
	check(Wallet.has(1) == 97 and Washers._reds(burg._swag(1)) == 600, "$2000 in there, the rest waits")
	check(me.prompt().contains("SECONDS LEFT"), "it says how long: \"%s\"" % me.prompt())
	await _tap()
	check(wash.drums.size() == 1, "no way in while it runs")
	var d: Washers.Drum = wash.drums.values()[0]
	d.t = 0.4
	await _until(func() -> bool: return d.t <= 0.0, 2.0)
	check(me.prompt() == "TAKE THE BILLS OUT", "then: \"%s\"" % me.prompt())
	await _tap()
	await _wait(0.2)
	check(Wallet.has(1) == 97 + 1100 and Washers._reds(burg._swag(1)) == 1100 and wash.drums.is_empty(), "$1100 came clean, $500 still red, the rest is pulp")
	check(notes.has("$1100 CAME CLEAN"), "and we are told")
	Game.state.cash[Wallet.key_of(1)] = 2
	await _at(p)
	await _tap()
	await _wait(0.2)
	check(wash.drums.is_empty() and notes.has("NO CHANGE FOR THE MACHINE"), "without three dollars nothing turns")


func _coat() -> void:
	var p := _laundry()
	await _inside(p, 13.0)
	var id := Players.id_of(1)
	play.clothes.dress(1, [int(Clothes.Outfit.pieces.rain_shell.n), 1, 0])
	play.clothes._wash(id, [0.0, 0.5, 0.8, 0.0, 1.0])
	await _wait(0.3)
	var k := await _at(p)
	check(k >= 0 and me.prompt() == "WASH THE JACKET, $3", "blood and dye on it: \"%s\"" % me.prompt())
	await _tap()
	await _wait(0.3)
	check(wash.drums.size() == 1 and Clothes.sets[id][Clothes.Outfit.OUTER * 3] == 0 and Clothes.soil_of(id, Clothes.BLOOD) < 0.25, "off it comes, and most of it with it (%.2f)" % Clothes.soil_of(id, Clothes.BLOOD))
	var d: Washers.Drum = wash.drums.values()[0]
	check(d.how > 0.9, "the water is red")
	d.t = 0.2
	await _until(func() -> bool: return d.t <= 0.0, 2.0)
	play.clothes._wash(id, [0.0, 0.0, 0.0, 0.0, 0.0])
	await _tap()
	await _wait(0.3)
	check(Clothes.sets[id][Clothes.Outfit.OUTER * 3] != 0 and Clothes.soil_of(id, Clothes.BLOOD) < 0.1 and Clothes.soil_of(id, Clothes.DIRT) == 0.0, "on again, and clean")
	check(absf(Clothes.soil_of(id, Clothes.DYE) - 0.3) < 0.05, "but for a pink shade (%.2f)" % Clothes.soil_of(id, Clothes.DYE))
	await _wait(0.4)
	check(me.prompt() == "WASH THE JACKET, $3", "which a second wash would take")


func _late() -> void:
	var p := _laundry()
	await _inside(p, 13.0)
	burg._swag(1).append([RED, 500])
	burg._tell_swag(1)
	await _at(p)
	await _tap()
	await _until(func() -> bool: return wash.drums.size() == 1, 2.0)
	var d: Washers.Drum = wash.drums.values()[0]
	d.t = -float(Washers.table().wait) + 0.3
	await _until(func() -> bool: return wash.drums.is_empty(), 3.0)
	check(wash.drums.is_empty() and Wallet.has(1) == 97, "nobody came back for it, so it is gone")
	# People who see it go in.
	lines.clear()
	burg._swag(1).append([RED, 500])
	burg._tell_swag(1)
	var l := _staff(p, true)
	l.one.traits.honest = 0.95
	var k := await _at(p)
	l.at = me.at() + Basis(Vector3.UP, me.yaw) * Vector3(0.5, 0.0, 1.1)       # in the aisle: beside us may stand a dryer
	folk.halt(l, 8.0, me.at())
	await _wait(0.6)
	await _tap()
	await _until(func() -> bool: return _known().any(func(c: Array) -> bool: return c[0] == "dyed"), 20.0)
	check(k >= 0 and (_known().any(func(c: Array) -> bool: return c[0] == "dyed") or Cash.is_fence(p.room)), "somebody honest next to us knows what that is: %s %s" % [lines, _known()])
	play.police.amnesty()


func _books() -> void:
	var p := _laundry(1)
	if p == null:                      # none of them here has anybody in the back: then one does for now
		p = _laundry()
		var row: Dictionary = Cash.table().fence
		row.share = 1.0
	check(Washers.keeps_books(p.room), "%s has somebody in the back" % p.room.of.name)
	wash._books.clear()
	await _inside(p, 13.0)
	burg._swag(1).append(["MARKED BILLS", 4000])
	burg._swag(1).append(["CAMERA", 200])
	burg._tell_swag(1)
	play.minds._calls.clear()          # whoever saw the last part and is still on the phone
	play.police.amnesty()
	burg._sell(1, p.room)
	await _wait(0.2)
	check(wash.coming(1) == 3400 and burg._swag(1).is_empty() and Wallet.has(1) == 200, "$3400 of 4000 marked is on its way, and the camera is paid for ($%d)" % (Wallet.has(1) - 100))
	check(notes.has("$3400 COMES THROUGH THEIR BOOKS"), "they say so")
	var had := Bank.has(1)
	(wash._books[0] as Dictionary).next = Clock.game_s
	await _until(func() -> bool: return Bank.has(1) > had, 4.0)
	check(Bank.has(1) == had + 425 and wash.coming(1) == 2975, "an hour later $425 is in the account")
	check(String((Bank.account(1).log as Array)[0][1]) == String(p.room.of.name).capitalize(), "from %s, as if we worked there" % (Bank.account(1).log as Array)[0][1])
	_staff(p, false)
	await _until(func() -> bool: return not vault.is_open(p), 4.0)
	had = Bank.has(1)
	(wash._books[0] as Dictionary).next = Clock.game_s
	await _wait(2.5)
	check(Bank.has(1) == had, "nothing while they are closed")
	_staff(p, true)
	await _until(func() -> bool: return vault.is_open(p), 4.0)
	(wash._books[0] as Dictionary).left = 100
	(wash._books[0] as Dictionary).next = Clock.game_s
	await _until(func() -> bool: return wash._books.is_empty(), 4.0)
	check(Bank.has(1) == had + 100 and notes.has("THE LAST OF IT IS CLEAN"), "and then that was all")
	check(wash.book(1, p.room, 1000, 0) == 850 and wash.book(1, p.room, 1000, 5) == 700 and wash._books.size() == 1, "with the police after us they want more for it")
	check(wash.frozen(1) == 1550 and wash._books.is_empty(), "once somebody reads the account it is lost")


func _saved() -> void:
	var p := _laundry()
	await _inside(p, 13.0)
	burg._swag(1).append([RED, 800])
	burg._tell_swag(1)
	var k := await _at(p)
	await _tap()
	await _until(func() -> bool: return wash.drums.size() == 1, 2.0)
	var row: Dictionary = JSON.parse_string(JSON.stringify(Game.state.stores.drums))
	check(row.has(p.id) and int(row[p.id][str(k)].sum) == 800, "a load survives a save %s" % [row])
	wash.drums.clear()
	wash._keep(p)
	check(not Game.state.stores.drums.has(p.id), "and an empty machine leaves nothing behind")


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_sees() -> void:
	var p := _laundry()
	await _inside(p, 13.0)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/washers_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	var k: int = range(Washers.of(p).size()).filter(func(i: int) -> bool: return not wash.busy(p, i))[0]
	var at := Washers.where(p, k)
	b.put(Vector3(at.x, p.room.at.y + 0.1, at.z) + Basis(Vector3.UP, p.room.yaw + float(Washers.of(p)[k][3])).z * 0.6)
	Game.state.cash[Wallet.key_of(2)] = 50
	Wallet.change(2, 0, &"test")
	burg._swag(2).append([RED, 1000])
	burg._tell_swag(2)
	await _until(func() -> bool: return not wash.drums.is_empty(), 60.0)
	if wash.drums.is_empty():
		OS.kill(pid)
		check(false, "the guest starts one")
		return
	await _wait(1.0)
	(wash.drums.values()[0] as Washers.Drum).t = 0.5
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(x.asked == "WASH $1000, $3" and String(x.runs).contains("SECONDS LEFT"), "the guest starts a load, and sees it run")
	check(x.done == "TAKE THE BILLS OUT" and bool(x.rang), "hears the bell")
	check(int(x.red) == 250 and Wallet.has(2) == 50 - 3 + 550, "and takes $550 and a bit of red out")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"asked": "", "runs": "", "done": "", "rang": false, "red": 0}
	wash.rang.connect(func(_at: Vector3) -> void: x.rang = true)
	await _until(func() -> bool: return inside.at(me.at()) != null and not burg.mine.is_empty(), 30.0)
	await _wait(1.5)
	var p := _laundry()
	var k := 0
	for i in Washers.of(p).size():
		if Washers.where(p, i).distance_to(me.at()) < Washers.where(p, k).distance_to(me.at()):
			k = i
	await _face(Washers.where(p, k))
	await _wait(0.4)
	x.asked = me.prompt()
	await _tap()
	await _until(func() -> bool: return wash.drums.size() == 1, 3.0)
	await _wait(0.3)
	x.runs = me.prompt()
	await _until(func() -> bool: return me.prompt().contains("TAKE"), 10.0)
	x.done = me.prompt()
	await _tap()
	await _until(func() -> bool: return Washers._reds(burg.mine) == 250, 4.0)
	x.red = Washers._reds(burg.mine)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
