extends "res://tools/tests/test_base.gd"
## Masks, helmets, unknown suspects and other names (docs/systems/identity.md). In the big city, because it has cameras.
## `-- only <part ...>` runs just those: rules window mask rob helmet bank alias many guest.

const Baker := preload("res://src/bake/baker.gd")
const Save := preload("res://src/core/save.gd")
const Days := preload("res://src/pop/days.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Identity := preload("res://src/identity/identity.gd")
const Aliases := preload("res://src/identity/aliases.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Book := preload("res://src/police/book.gd")
const Police := preload("res://src/police/police.gd")
const Cameras := preload("res://src/police/cameras.gd")
const AtWindow := preload("res://src/police/window.gd")
const Senses := preload("res://src/pop/senses.gd")
const Minds := preload("res://src/pop/minds.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Bank := preload("res://src/economy/bank.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/identity.json"
const JACKET := [["tee", "white"], ["leather_jacket", "black"], ["jeans", "blue"], ["sneakers", "white"]]

var play: Node
var me: Body
var police: Police
var cameras: Cameras
var identity: Identity
var id := 0
var cmd := Cmd.new()
var notes: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	Outfit.prepare()
	var want := func(p: String) -> bool: return parts.is_empty() or parts.has(p)
	if want.call("rules"):
		_rules()
	if want.call("window"):
		_window()
	if parts.is_empty() or parts.any(func(p: String) -> bool: return not p in ["rules", "window"]):
		if not Baker.up_to_date("halloway"):
			check(Baker.new().run("halloway") == OK, "the city bakes")
		_clean()
		Game.to_play("halloway")
		Clock.game_s = 8.0 * Days.DAY + 12.4 * Days.H
		await _until(func() -> bool: return _scene() == "Play" and get_tree().current_scene.players != null, 20.0)
		await _wait(1.0)
		_find()
		Game.state.people.erase("aliases")
		for p: Array in [["mask", _mask], ["rob", _rob], ["helmet", _helmet], ["bank", _bank], ["alias", _alias], ["many", _many], ["guest", _guest_sees]]:
			if want.call(p[0]):
				cmd = Cmd.new()
				await _calm()
				await (p[1] as Callable).call()
		Game.to_menu()
		await get_tree().process_frame
		_clean()
	done("IDENTITY")


func _clean() -> void:
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path("halloway"), i))


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	police = play.police
	cameras = play.cameras
	identity = play.identity
	id = Players.id_of(Net.my_peer())
	police.stops.spared[1] = true
	police.noted.connect(func(what: String, _sum: int) -> void: notes.append(what))


func _calm() -> void:
	police.amnesty()
	for f in police.forces:
		f.book.files.clear()
	identity._known.clear()
	identity._runs.clear()
	notes.clear()
	cameras._again.clear()
	cameras._due.clear()
	cameras._recent.clear()
	me.health = 100.0
	if int(Masks.on.get(id, 0)) != 0:
		play.masks.put(id, 0)
	await _wait(0.2)


func _dressed(ids: Array) -> PackedByteArray:
	var w := Outfit.empty()
	for x: Array in ids:
		Outfit.put(w, x[0], x[1])
	return w


func _on(ids: Array) -> void:
	play.clothes._of(1).wear = Array(_dressed(ids))
	play.clothes._tell(1)


func _x(piece: String) -> Array:
	var p: Dictionary = Outfit.pieces[piece]
	return [int(p.n), int(Outfit.colors[p.colors[0]][0]), 0]


# --------------------------------------------------------------------------------------------------------- without a world
func _rules() -> void:
	var w := _dressed([["cap", "navy"], ["sunglasses", "black"]])
	check(Outfit.clash(w, _x("full_face")) != "", "no cap under a full-face helmet: %s" % Outfit.clash(w, _x("full_face")))
	check(Outfit.clash(_dressed([["full_face", "black"]]), _x("cap")) != "", "and none on top of one")
	check(Outfit.clash(w, _x("bandana")) == "" and Outfit.clash(w, _x("ski_mask")) == "", "a bandana or a ski mask goes with both")
	check(Outfit.clash(_dressed([["sunglasses", "black"]]), _x("bear_mask")) != "", "no glasses under a bear")
	check(Outfit.clash(_dressed([["ski_mask", "black"]]), _x("full_face")) == "", "a thin mask fits under a helmet")
	check(Outfit.clash(_dressed([["bear_mask", "brown"]]), _x("full_face")) != "", "a bear doesn't")
	check(Outfit.clash(_dressed([["sunglasses", "black"], ["bandana", "red"]]), _x("open_face")) == "", "an open helmet goes with glasses and a bandana")
	# It adds up.
	var all := _dressed([["cap", "navy"], ["sunglasses", "black"], ["bandana", "red"]])
	var sums := [Masks.cover_of(_dressed([["cap", "navy"]]), 0), Masks.cover_of(_dressed([["sunglasses", "black"]]), 0), Masks.cover_of(_dressed([["bandana", "red"]]), Masks.MASK), Masks.cover_of(all, Masks.MASK)]
	check(sums[3] > sums[0] and sums[3] > sums[1] and sums[3] > sums[2] and sums[3] >= 1.0, "cap, glasses and bandana hide more than each alone %s" % [sums])
	check(Masks.cover_of(_dressed([["full_face", "black"]]), Masks.HELMET) == 1.0 and Masks.cover_of(_dressed([["full_face", "black"]]), Masks.HELMET | Masks.VISOR) == 0.75, "a dark visor hides the eyes until it goes up")
	check(Masks.cover_of(_dressed([["full_face_clear", "gray"]]), Masks.HELMET) == 0.75, "a clear one doesn't")
	check(Masks.can(_dressed([["full_face", "black"], ["hoodie", "black"]]), Masks.HELMET, Masks.HOOD) != "", "no hood over a helmet")
	check(Masks.turned(Masks.HOOD, Masks.HELMET) == Masks.HELMET, "and putting one on pushes it back")
	# What somebody makes out.
	var says: Dictionary = Outfit.look(7, _dressed(JACKET)).says
	var need := func(cover: float) -> float:
		for i in 101:
			if Senses.made_out({"face": 7, "cover": cover}, i / 100.0).has("face"):
				return i / 100.0
		return INF
	check(need.call(0.0) < need.call(0.25) and need.call(0.25) < need.call(0.5) and need.call(0.75) == INF, "the more is covered the closer they have to be: %s" % [[need.call(0.0), need.call(0.25), need.call(0.5), need.call(0.75)]])
	# Files.
	var b := Book.new({"files": 14}, [])
	var masked := says.duplicate()
	for k: String in ["face", "hair", "beard", "hat"]:
		masked.erase(k)
	masked.mask = "black ski mask"
	var f := b.put_on_file("robbery", 2, masked, {}, [], Vector3.ZERO, 0.0)
	check(int(f.face) == 0 and b.on_file(says, {}).is_empty(), "a masked robbery is on nobody's name, a jacket alone isn't enough")
	var other := says.duplicate()
	other.top = "red"
	check(not b.link(other, 100.0) and int(f.face) == 0, "the same face in another jacket says nothing")
	check(not b.link(says, 9.0 * 86400.0), "nor does the same jacket a week later")
	check(b.link(says, 100.0) and int(f.face) == 7, "the bare face in the same clothes puts a name on it")
	check(not b.on_file({"face": 7}, {}).is_empty(), "and that face is wanted from then on")
	var g := b.put_on_file("burglary", 3, masked.merged({"top": "green"}, true), {}, [], Vector3.ZERO, 200.0)
	b.link(says.merged({"top": "green"}, true), 300.0)
	check(not b.files.has(g) and b.files.size() == 1 and int(b.files[0].warrant) == 3 and (b.files[0].crimes as Array).size() == 2, "two strangers who turn out to be one are one file")


func _window() -> void:
	var d := RandomNumberGenerator.new()
	d.seed = 5
	var ends := {}
	for tier: Array in [["real", 0.98], ["copy", 0.5], ["burned", 0.03], ["own", 1.0]]:
		var n := 0
		for i in 200:
			var w := AtWindow.new()
			w.begin({"why": "speeding", "wanted": true, "papers": tier[1], "dog": false}, d)
			w.answer("papers")
			n += int(w.end != "arrest")
		ends[tier[0]] = n
	check(ends.own == 0 and ends.real > 180 and ends.copy > 60 and ends.copy < 130 and ends.burned < 20, "wanted, 200 stops, how often the papers got them through: %s" % ends)
	var w := AtWindow.new()
	w.begin({"why": "plate", "hot": true, "papers": 1.0 - 1e-9}, d)
	w.answer("papers")
	check(w.end == "arrest", "no papers help in a stolen car")


# -------------------------------------------------------------------------------------------------------------- in the city
func _spot(c: Cameras.Cam, d: float) -> Vector3:
	for k in 16:
		var a := c.yaw + (k / 16.0 * TAU if c.wide >= PI else (k / 15.0 - 0.5) * c.wide * 1.5)
		var p := Vector3(c.at.x, c.foot.y, c.at.z) + Vector3(-sin(a), 0, -cos(a)) * d
		var g: Dictionary = play.combat._wall(p + Vector3.UP * 2.0, p + Vector3.DOWN * 5.0)
		if g.is_empty():
			continue
		p.y = g.at.y
		if play.combat._wall(c.at, p + Vector3.UP * 1.45).is_empty() and play.combat._wall(p + Vector3.UP * 0.5, p + Vector3(0, 0.5, 0.4)).is_empty():
			return p + Vector3.UP * 0.05
	return Vector3.INF


## Us under a dome, away from the police.
func _dome() -> Cameras.Cam:
	var tries := 0
	for c: Cameras.Cam in cameras.list:
		if c.kind != Cameras.K.CLOUD or c.at.distance_to(me.at()) > 1500.0 or police._off(c.at) < 0.0 or police.units.any(func(u: Object) -> bool: return u.row != null and u.row.at.distance_to(c.at) < 110.0):
			continue
		tries += 1
		if tries > 8:
			break
		me.put(Vector3(c.at.x, c.foot.y + 1.0, c.at.z) + Vector3(0, 0, 1.5))
		await _until(func() -> bool: return not play.combat._wall(c.at, c.at + Vector3.DOWN * 12.0).is_empty(), 6.0)
		await _wait(0.6)
		var p := _spot(c, 8.0)
		if p != Vector3.INF:
			me.put(p)
			await _wait(0.5)
			if cameras.sees(c, me) > 0.0:
				return c
	return null


func _mask() -> void:
	_on(JACKET + [["cap", "navy"], ["bandana", "black"], ["full_face", "red"]])
	check(Masks.on.get(id, 0) == 0 or play.clothes._of(1).wear.size() == Outfit.BYTES, "dressed")
	play.masks.put(id, 0)
	var bare := Minds.worn(id)
	check(bare.has("face") and not bare.has("mask"), "with everything in the hand the face is there")
	play.masks.turn()
	await _wait(0.4)
	var x := Minds.worn(id)
	check(not x.has("face") and String(x.mask) == "black bandana" and x.has("hat"), "bandana up: %s" % x)
	play.masks.turn()
	await _wait(0.4)
	_on(JACKET + [["bandana", "black"], ["full_face", "red"]])
	play.masks.put(id, 0)
	play.masks.turn(Masks.HELMET)
	await _wait(0.4)
	x = Minds.worn(id)
	check(String(x.mask) == "red full-face helmet" and not x.has("hair") and not x.has("face"), "helmet on: %s" % x)
	check(play.clothes.stops(id, 0) >= 0.0 and float(play.clothes.stops(id, play.combat.Targets.Zone.HEAD)) == 0.4, "and it takes a share of a hit to the head")
	play.masks.tap()
	await _wait(0.4)
	check(int(Masks.on.get(id, 0)) & Masks.VISOR != 0, "a tap of the button is the visor now")
	play.masks.turn(Masks.HELMET)
	await _wait(0.4)
	check(int(Masks.on.get(id, 0)) == 0, "and off again")
	_on(JACKET + [["latex_face", "tan"]])
	await _wait(0.2)
	x = Minds.worn(id)
	check(x.has("face") and int(x.face) != Identity.face_of(1) and x.hair == "gray", "a latex face is somebody else's")
	_on(JACKET)
	await _wait(0.2)
	check(int(Masks.on.get(id, 0)) == 0, "taking the piece off takes it off")
	# A fall costs a mask now and then, a helmet never.
	_on(JACKET + [["ski_mask", "black"]])
	var lost := 0
	for i in 40:
		play.masks.put(id, Masks.MASK)
		if identity.dice.randf() < Identity.KNOCKED:
			identity._off(1)
		lost += int(int(Masks.on.get(id, 0)) == 0)
	check(lost > 6 and lost < 34, "%d of 40 falls cost the mask" % lost)
	_on(JACKET + [["full_face", "red"]])
	await _wait(0.2)
	check(int(Masks.on.get(id, 0)) == Masks.HELMET and not play.masks.knock(id), "the helmet stays on")


## A masked robbery, and then the mask comes off under a camera.
func _rob() -> void:
	_on(JACKET + [["ski_mask", "black"]])
	var c := await _dome()
	check(c != null, "somewhere under a dome")
	if c == null:
		return
	play.masks.put(id, Masks.MASK)
	var f: Police.Force = police.agencies.whose(c.at)
	play.minds.deed("robbery", id, me.at())
	# A passer-by further off may call it in as well, without having made out what was over the face.
	var got := func() -> bool: return f.book.cases.any(func(x: Book.Case) -> bool: return x.what == "robbery" and x.desc.has("top") and x.desc.has("mask"))
	check(await _until(got, 25.0), "the dome tells the police")
	if not got.call():
		return
	var x: Book.Case = f.book.cases.filter(func(o: Book.Case) -> bool: return o.what == "robbery" and o.desc.has("top") and o.desc.has("mask"))[0]
	check(not x.desc.has("face") and String(x.desc.get("mask", "")) == "black ski mask", "a mask, no name: %s" % x.desc)
	check(not Identity.knows(f, Identity.face_of(1)) and not notes.has("known"), "nobody knows it was us")
	f.book.close(x, true, Clock.game_s)      # they lost interest
	check(f.book.files.size() == 1 and int(f.book.files[0].face) == 0, "it goes into the drawer without a name")
	var s: Array = identity.summary(1)
	check(s.any(func(a: Dictionary) -> bool: return (a.open as Array).any(func(o: Dictionary) -> bool: return bool(o.wears))), "our phone knows the jacket is trouble")
	# Another jacket, bare face, same camera: nothing.
	_on([["tee", "white"], ["puffer", "orange"], ["cargos", "olive"], ["sneakers", "white"]])
	cameras._again.clear()
	await _wait(4.0)
	check(int(f.book.files[0].face) == 0 and police.heat_of(1) == 0, "the bare face in other clothes: nothing")
	_on(JACKET)
	cameras._again.clear()
	check(await _until(func() -> bool: return Identity.knows(f, Identity.face_of(1)), 12.0), "the bare face in that jacket: now they know")
	check(await _until(func() -> bool: return notes.has("known"), 3.0), "and we are told so")
	check(await _until(func() -> bool: return police.heat_of(1) > 0, 25.0), "and looked for")
	var knows: Array = police.about(1)
	check(knows.any(func(a: Array) -> bool: return bool(a[5])), "the screen says they know us: %s, heat %d, cases %s" % [knows, police.heat_of(1), police.cases().map(func(o: Book.Case) -> Dictionary: return o.desc)])


func _helmet() -> void:
	_on(JACKET + [["full_face", "black"]])
	play.masks.put(id, Masks.HELMET)
	check(identity.odd(1, null) == 1.0, "a full-face helmet far from any bike is odd")
	var was: Dictionary = Outfit.pieces.full_face.duplicate()
	Outfit.pieces.full_face.normal = ["any"]
	check(identity.odd(1, null) == 0.0, "where it belongs nobody looks twice")
	Outfit.pieces.full_face.normal = was.normal
	_on(JACKET + [["ski_mask", "black"]])
	check(identity.odd(1, null) > 0.0, "a ski mask on a mild day is")
	_on(JACKET + [["medical_mask", "white"]])
	check(identity.odd(1, null) == 0.0, "a medical mask isn't")
	var t := Clock.game_s
	_on(JACKET + [["bear_mask", "brown"]])
	check(identity.odd(1, null) == 1.0, "a bear at lunch is")
	Clock.game_s = 5.0 * 86400.0 + 20.0 * 3600.0
	check(identity.odd(1, null) == 0.0, "on a Saturday night it isn't")
	Clock.game_s = t


func _bank() -> void:
	var room: Rooms.Room = null
	for r: Rooms.Room in play.interiors.all:
		if Identity._kind(r) == "bank" and (room == null or r.at.distance_to(me.at()) < room.at.distance_to(me.at())):
			room = r
	check(room != null, "there is a bank")
	if room == null:
		return
	_on(JACKET + [["full_face", "black"]])
	play.masks.put(id, Masks.HELMET)
	me.put(room.spot([float(room.of.get("door", 0.0)), 0.3, 2.0]))
	await _until(func() -> bool: return play.interiors.live.has(room), 12.0)
	await _wait(1.0)
	me.put(room.spot([float(room.of.get("door", 0.0)), 0.15, -2.0]))
	await _wait(0.5)
	check(play.interiors.at(me.at()) == room, "in we go: %s" % room.of.get("name", ""))
	check(await _until(func() -> bool: return notes.has("masked"), 16.0), "with a helmet on somebody calls it in")
	check(police.cases().any(func(c: Book.Case) -> bool: return c.what == "masked" and String(c.desc.get("mask", "")) == "black full-face helmet"), "and says what they saw")
	await _calm()
	_on(JACKET)
	await _wait(11.0)
	check(not notes.has("masked"), "without one nobody minds")


func _alias() -> void:
	var key := Wallet.key_of(1)
	Game.state.people.erase("aliases")
	Bank.change(1, 20000, "test")
	play.phone.apps.nobody.asked(1, "order", "good")
	var a: Dictionary = Aliases.of(key).list[0] if not (Aliases.of(key).list as Array).is_empty() else {}
	check(not a.is_empty() and String(a.name).contains(" "), "ordered: %s" % a)
	if a.is_empty():
		return
	check(not Aliases.use(key, 1, Clock.game_s), "not before it is done")
	a.ready = Clock.game_s
	check(Aliases.use(key, 1, Clock.game_s) and Aliases.passes(Aliases.used(key)) == 0.85, "then it is what we show")
	# A car on that name.
	var r: Cars.Row = null
	for o: Cars.Row in play.cars.rows.values():
		if o.trip == null and not o.npc and o.used < 0.0 and (r == null or o.at.distance_to(me.at()) < r.at.distance_to(me.at())):
			r = o
	play.theft.make_own(1, r)
	check(int(r.theft.reg) == 1, "the car goes on it")
	var f: Police.Force = police.forces[0]
	var plate := Police.plate(r.id)
	f.book.put_on_file("robbery", 2, {"top": "red", "pants": "red pants", "build": "average"}, {"model": r.model, "color": r.color}, [plate], me.at(), Clock.game_s)
	identity._run_plates(0.0)
	identity._run_plates(1000.0)
	check(bool(a.burned) and int(Aliases.of(key).use) == 0, "they run the plate: that name is burned")
	check(not Identity.knows(f, Identity.face_of(1)), "ours isn't")
	check(police.forces.all(func(o: Police.Force) -> bool: return not o.book.on_file({}, {}, plate).is_empty()), "and the car is on every list")
	await _calm()
	r.theft.reg = 0
	f.book.put_on_file("robbery", 2, {"top": "red", "pants": "red pants", "build": "average"}, {"model": r.model, "color": r.color}, [plate], me.at(), Clock.game_s)
	identity._run_plates(0.0)
	check(not Identity.knows(f, Identity.face_of(1)), "on our own name it takes them a while")
	identity._run_plates(1000.0)
	check(Identity.knows(f, Identity.face_of(1)), "and then it is us")
	# Caught with papers in the pocket.
	play.phone.apps.nobody.asked(1, "order", "copy")
	var b: Dictionary = Aliases.of(key).list[-1]
	b.ready = 0.0
	Aliases.use(key, int(b.n), Clock.game_s)
	identity.caught(id)
	check(bool(b.burned), "the cuffs burn it")
	for p: Array in play.phone.apps.nobody.pages():
		var page: Dictionary = play.phone.apps.nobody.page(p[0], p[1])
		check(not (page.rows as Array).is_empty(), "page %s: %s" % [p[0], page.title])
	play.theft.give_up(key)


## 200 people looking at once.
func _many() -> void:
	_on(JACKET + [["ski_mask", "black"], ["sunglasses", "black"]])
	play.masks.put(id, Masks.MASK)
	var b: Book = police.forces[0].book
	for i in 60:
		b.put_on_file("robbery", 2, {"top": "color%d" % i, "pants": "p%d" % i, "build": "average"}, {}, ["XXX %03d" % i], Vector3.ZERO, Clock.game_s)
	var says := Senses.made_out(Minds.worn(id), 0.9)
	var bare: Dictionary = (Clothes.look(id).says as Dictionary).duplicate()
	var ms := INF
	for k in 5:
		var t := Time.get_ticks_usec()
		for i in 200:
			b.link(says if i % 10 != 0 else bare, Clock.game_s)
		ms = minf(ms, (Time.get_ticks_usec() - t) / 1000.0)
	# Each pair of eyes looks five times a second at most.
	note("200 sightings against 60 files %.2f ms, spread over 12 frames %.3f ms each; identity itself %.3f ms" % [ms, ms / 12.0, Cost.avg(&"identity")])
	check(ms / 12.0 < 0.1 and Cost.avg(&"identity") < 0.1, "under a tenth of a millisecond a frame")


func _guest_sees() -> void:
	check(Game.host() == OK, "the district can be hosted")
	_on(JACKET + [["ski_mask", "black"], ["hoodie", "black"]])
	play.masks.put(id, Masks.MASK)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/identity_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2) and Net.is_ready(2), 60.0)
	if not play.players.bodies.has(2):
		check(false, "the guest gets in")
		OS.kill(pid)
		return
	await _until(func() -> bool: return int(Masks.on.get(Players.id_of(2), 0)) != 0, 25.0)
	check(int(Masks.on.get(Players.id_of(2), 0)) == Masks.MASK, "they pull theirs up and we see it")
	play.masks.put(id, 0)
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 25.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.first) == Masks.MASK, "they come in and our mask is up")
	check(int(x.then) == 0, "and see it come off")
	check(int(x.known) == police.forces.size(), "their phone lists every agency")


func _guest() -> void:
	Net.sim_lag = 0.06
	Net.sim_loss = 0.02
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 60.0)
	play = get_tree().current_scene
	var host := Players.id_of(1)
	await _until(func() -> bool: return Masks.on.has(host), 10.0)
	var x := {"first": int(Masks.on.get(host, 0))}
	await _wait(1.0)
	play.masks.turn()
	await _until(func() -> bool: return not Masks.on.has(host), 20.0)
	x.then = int(Masks.on.get(host, 0))
	await _until(func() -> bool: return not (play.phone.apps.nobody.known as Array).is_empty(), 8.0)
	x.known = (play.phone.apps.nobody.known as Array).size()
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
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
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
	return bool(ok.call())
