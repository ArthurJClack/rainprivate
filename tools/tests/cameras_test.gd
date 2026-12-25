extends "res://tools/tests/test_base.gd"
## The city's cameras (src/police/cameras.gd): where they are, what each kind makes out of somebody, who hears of it and when,
## and what can be done about them. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Save := preload("res://src/core/save.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Minds := preload("res://src/pop/minds.gd")
const Police := preload("res://src/police/police.gd")
const Book := preload("res://src/police/book.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const K := Cameras.K
const St := Cameras.St

var play: Node
var police: Police
var cameras: Cameras
var me: Body
var id := 0
var cmd := Cmd.new()
var heard: Array = []


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	var parts := OS.get_cmdline_user_args().slice(1)
	if not Baker.up_to_date("halloway"):
		check(Baker.new().run("halloway") == OK, "the city bakes")
	_clean()
	Game.to_play("halloway")
	Clock.game_s = 8.0 * Days.DAY + 12.4 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	await _wait(1.0)
	play = get_tree().current_scene
	police = play.police
	cameras = play.cameras
	id = Players.id_of(1)
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	police.heard.connect(func(_who: String, text: String) -> void: heard.append(text))
	for p: Array in [["places", _places], ["cloud", _cloud], ["file", _file], ["shop", _shop], ["loop", _loop], ["reader", _reader], ["inside", _inside]]:
		if parts.is_empty() or parts.has(p[0]):
			await _calm()
			await (p[1] as Callable).call()
	note("%d cameras, %.3f ms a frame, %.3f at most; drawing %.3f ms" % [cameras.list.size(), Cost.avg(&"cameras"), Cost.peak(&"cameras"), Cost.avg(&"cameras_view")])
	Game.to_menu()
	await get_tree().process_frame
	_clean()
	done("CAMERAS")


func _clean() -> void:
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path("halloway"), i))


func _until(ok: Callable, s: float) -> bool:
	var t0 := Clock.tick_count
	while not ok.call() and (Clock.tick_count - t0) * Clock.DT < s:
		await get_tree().physics_frame
	return ok.call()


func _wait(s: float) -> void:
	await _until(func() -> bool: return false, s)


## Nobody about, nobody after us, and no patrol close enough to see for itself.
func _calm() -> void:
	cmd = Cmd.new()
	Masks.on = {}
	police.amnesty()
	cameras._recent.clear()
	cameras._due.clear()
	cameras._sent.clear()
	cameras._again.clear()
	for c in cameras.list:
		c.tape.clear()
		if c.state != St.ON:
			cameras.turn(c, St.ON, 0.0)
	heard.clear()
	for u: Object in police.units:
		u.ask = 1.0


func _of(kind: K) -> Array:
	return cameras.list.filter(func(c: Cameras.Cam) -> bool: return c.kind == kind)


## Where somebody can stand `d` m from it in plain view, or INF.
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


## Us in front of the first of a kind that has room, away from the police: [camera, spot].
func _stand(kind: K, d: float) -> Array:
	var tries := 0
	for c: Cameras.Cam in _of(kind):
		if c.at.distance_to(me.at()) > 1500.0 or police._off(c.at) < 0.0:
			continue
		if police.units.any(func(u: Object) -> bool: return u.row != null and u.row.at.distance_to(c.at) < 110.0):
			continue
		if tries > 8:
			break
		tries += 1
		me.put(Vector3(c.at.x, c.foot.y + 1.0, c.at.z) + Vector3(0, 0, 1.5))
		await _until(func() -> bool: return not play.combat._wall(c.at, c.at + Vector3.DOWN * 12.0).is_empty(), 6.0)
		await _wait(0.6)
		var p := _spot(c, d)
		if p != Vector3.INF:
			me.put(p)
			await _wait(0.5)
			if cameras.sees(c, me) > 0.0:
				return [c, p]
	return []


func _places() -> void:
	var n := [0, 0, 0]
	for c in cameras.list:
		n[c.kind] += int(c.room == null)
	note("%d over doors, %d domes, %d plate readers" % n)
	check(n[0] > 150 and n[0] < 500 and n[1] >= 20 and n[2] >= 12, "there are some of each")
	var again := Cameras.new()
	again.setup(police, play.players.spots.data, Rooms.of(play.players.spots.data, play.doors))
	var same := again.list.size() == cameras.list.size()
	for i in mini(again.list.size(), cameras.list.size()):
		same = same and again.list[i].id == cameras.list[i].id and again.list[i].at == cameras.list[i].at and again.list[i].yaw == cameras.list[i].yaw
	again.free()
	check(same, "the same ones every time")
	var ids := {}
	for c in cameras.list:
		ids[c.id] = true
	check(ids.size() == cameras.list.size(), "each with a name of its own")
	var over := 0
	for c: Cameras.Cam in _of(K.READER):
		var on: Dictionary = preload("res://src/roads/streets.gd").nearest(police.town.graph, c.foot)
		over += int((on.at as Vector3).distance_to(c.foot) < float(police.town.graph.edges[int(on.edge)].width) * 0.5)
	check(over == 0, "no reader's post stands in the road (%d)" % over)


func _cloud() -> void:
	var s := await _stand(K.CLOUD, 9.0)
	check(not s.is_empty(), "somewhere to stand under a dome")
	if s.is_empty():
		return
	var c: Cameras.Cam = s[0]
	var b := me
	var how := cameras.sees(c, b)
	check(await _until(func() -> bool: return cameras.mine & 2 != 0, 1.5), "we are told that a city camera has us")
	var bare: Dictionary = cameras._shows(c, id, b, how)
	check(bare.desc.has("face") and bare.desc.has("top"), "from 9 m it has the face and the jacket (%.2f: %s)" % [how, bare.desc.keys()])
	play.masks.turn()
	await _wait(0.3)
	var masked: Dictionary = cameras._shows(c, id, b, cameras.sees(c, b))
	check(not masked.desc.has("face") and masked.desc.get("top", "") == Minds.worn(id).top, "with a mask up only the jacket")
	var seen: Array = []
	for f: Police.Force in police.forces:
		seen.append(f.book.cases.size())
	play.minds.deed("robbery", id, b.at())
	await _wait(2.0)
	check(police.cases().filter(func(x: Book.Case) -> bool: return x.what == "robbery" and not x.desc.is_empty()).is_empty() or police.cases().any(func(x: Book.Case) -> bool: return x.here >= 0.0), "nobody at the police knows yet")
	var got := await _until(func() -> bool: return police.cases().any(func(x: Book.Case) -> bool: return x.what == "robbery" and x.desc.has("top")), 20.0)
	check(got, "a while later they do")
	if got:
		var x: Book.Case = police.cases().filter(func(o: Book.Case) -> bool: return o.what == "robbery" and o.desc.has("top"))[0]
		check(not x.desc.has("face") and x.desc.top == Minds.worn(id).top, "a jacket, no face: %s" % x.desc)
		check(await _until(func() -> bool: return police.heat_of(1) > 0, 2.0), "that is heat")
		# They look for us somewhere else until a camera has us again.
		x.last = b.at() + Vector3(300, 0, 0)
		x.state = Book.State.SEARCH
		x.seen = Police.now()
		cameras._again.clear()
		check(await _until(func() -> bool: return x.last.distance_to(b.at()) < 40.0, 24.0), "it moves the search to where we are")
		check(x.state != Book.State.CHASE or not x.units.is_empty(), "without anyone having eyes on us")
	var before := c.state
	play.combat.shot.emit(id, "harbor_9", b.at() + Vector3.UP * 1.5, PackedVector3Array([(c.at - b.at() - Vector3.UP * 1.5).normalized()]), true)
	check(c.state == before, "a bullet does nothing to a dome")


## Days later: the face is on file.
func _file() -> void:
	var s := await _stand(K.CLOUD, 9.0)
	if s.is_empty():
		check(false, "somewhere to stand")
		return
	var f: Police.Force = police.agencies.whose((s[0] as Cameras.Cam).at)
	f.book.put_on_file("robbery", 3, Minds.worn(id), {}, [], me.at(), Clock.game_s)
	cameras._again.clear()
	Masks.on = {id: true}
	f.book.files[-1].outfits = [{"top": "none", "pants": "none"}]      # what they wore then
	await _wait(20.0)
	check(police.heat_of(1) == 0, "with a mask and other clothes nobody knows us")
	play.masks.turn()
	check(await _until(func() -> bool: return police.heat_of(1) > 0, 24.0), "without the mask a dome does")
	Masks.on = {}


func _shop() -> void:
	var s := await _stand(K.SHOP, 6.0)
	check(not s.is_empty(), "somewhere to stand before a shop's camera")
	if s.is_empty():
		return
	var c: Cameras.Cam = s[0]
	check(await _until(func() -> bool: return cameras.mine & 1 != 0, 1.5), "we are told that a shop's camera has us")
	play.minds.deed("assault", id, me.at())
	check(c.tape.size() == 1 and c.tape[0].desc.has("top"), "it is on the recording")
	cameras._due.clear()               # whatever a dome nearby had
	cameras._recent.clear()
	police.amnesty()
	await _wait(3.0)
	check(police.cases().is_empty() or police.cases().all(func(x: Book.Case) -> bool: return x.desc.is_empty()), "and stays there")
	var f: Police.Force = police.agencies.whose(me.at())
	var x: Book.Case = f.book.report({"what": "assault", "case": c.tape[0].case, "x": me.at().x, "y": me.at().y, "z": me.at().z, "desc": {}, "car": {}}, Police.now())
	me.put(me.at() + Vector3(0, 0, 0))
	x.here = Police.now()
	var wants := float(cameras.row.shop.pulled)
	await _wait(wants * 0.5)
	var early := x.desc.has("top")
	check(await _until(func() -> bool: return x.desc.has("top"), wants), "an officer on the scene asks for it%s" % (" (seen by one before that)" if early else ""))
	var from: Vector3 = s[1] + Vector3.UP * 1.5     # they may have taken us in by now
	var to := (c.at - from).normalized()
	play.combat.shot.emit(id, "harbor_9", from, PackedVector3Array([to.rotated(Vector3.UP, 0.12)]), true)
	check(c.state == St.ON, "a miss is a miss")
	play.combat.shot.emit(id, "harbor_9", from, PackedVector3Array([to]), true)
	check(c.state == St.BROKEN, "a bullet breaks it (%s)" % [play.combat._wall(from, c.at - to * 0.15)])
	police.amnesty()
	me.put(s[1])
	await _wait(0.6)
	check(cameras.sees(c, me) == 0.0 and Game.state.police.cameras.has(c.id), "it is blind, and the world keeps that")
	Clock.game_s += 21.0 * 3600.0
	check(await _until(func() -> bool: return c.state == St.ON, 3.0), "a day later there is a new one")


func _loop() -> void:
	var s := await _stand(K.SHOP, 5.0)
	if s.is_empty():
		check(false, "somewhere to stand")
		return
	var c: Cameras.Cam = s[0]
	play.minds.deed("assault", id, me.at())
	check(not c.tape.is_empty(), "it has us")
	var out := Vector3(sin(c.turn), 0, cos(c.turn))
	var p := c.box + out * 0.75
	p.y = c.box.y - 1.4
	me.put(p)
	cmd.yaw = atan2(out.x, out.z)
	cmd.aim_yaw = cmd.yaw
	me.yaw = cmd.yaw
	me.look_yaw = cmd.yaw
	await _wait(0.4)
	check(me.prompt() == "LOOP THE CAMERA", "at its box: \"%s\"" % me.prompt())
	cameras.use(me, c.n + 1)
	await _wait(1.0)
	check(cameras.busy > 0.05 and c.state == St.ON, "it takes a moment (%.0f%%)" % (cameras.busy * 100.0))
	check(await _until(func() -> bool: return c.state == St.LOOPED, 6.0) and c.tape.is_empty(), "then it is looped, and what it had is gone")
	me.put(s[1])
	await _wait(0.4)
	play.minds.deed("assault", id, me.at())
	check(c.tape.is_empty(), "it sees an empty street")
	Clock.game_s += 2.1 * 3600.0
	check(await _until(func() -> bool: return c.state == St.ON, 3.0), "until somebody notices")


func _reader() -> void:
	var c: Cameras.Cam = null
	for o: Cameras.Cam in _of(K.READER):
		if o.at.distance_to(me.at()) < 2500.0 and not police.units.any(func(u: Object) -> bool: return u.row != null and u.row.at.distance_to(o.at) < 150.0):
			c = o
			break
	check(c != null, "a reader")
	play.minds._calls.clear()          # whoever saw the last assault may still be on the phone about it
	play.minds._glances.clear()
	police.amnesty()
	if c == null:
		return
	var road := c.foot + Basis(Vector3.UP, c.turn) * Vector3(-3.5, 0, 0)
	me.put(road + Vector3.UP * 0.5)
	await _until(func() -> bool: return not play.combat._wall(road + Vector3.UP * 3.0, road + Vector3.DOWN * 3.0).is_empty(), 6.0)
	await _wait(1.0)
	check(cameras.sees(c, me) == 0.0, "it doesn't care about people")
	var r := await _sit("plover", road, c.turn)
	await _wait(0.5)
	check(me.mode == Body.Mode.RIDE and await _until(func() -> bool: return cameras.mine & 4 != 0, 1.5), "it reads the plate of a car")
	var tag := police.plate_of(me)
	await _wait(5.0)
	check(police.heat_of(1) == 0, "one that nobody looks for: %s" % [police.cases().filter(func(q: Object) -> bool: return not q.units.is_empty() or q.level > 0).map(func(q: Object) -> Array: return [q.what, q.level, q.state])])
	var f: Police.Force = police.agencies.whose(c.at)
	var x: Book.Case = f.book.report({"what": "car_theft", "x": road.x + 400.0, "y": road.y, "z": road.z, "desc": {}, "car": {}, "plates": [tag]}, Police.now())
	x.last = road + Vector3(400, 0, 0)
	check(await _until(func() -> bool: return x.last.distance_to(road) < 40.0, 16.0), "and tells them about one they do look for")
	check(heard.any(func(t: String) -> bool: return t.contains("late")), "over the radio: %s" % [heard.slice(-3)])


func _inside() -> void:
	var list := cameras.list.filter(func(c: Cameras.Cam) -> bool: return c.id.ends_with("_in") and c.room.of.is_empty())
	check(list.size() == 1, "one in the corner store")
	if list.is_empty():
		return
	var c: Cameras.Cam = list[0]
	var room: Object = play.holdup.stores[0].room
	police.amnesty()
	if me.mode == Body.Mode.RIDE:
		me.fall(Vector3.ZERO, 0.1)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 6.0)
	me.put(room.spot([2.0, -4.0]) + Vector3.UP * 0.05)
	await _until(func() -> bool: return not play.combat._wall(me.at() + Vector3.UP, me.at() + Vector3.DOWN * 2.0).is_empty(), 6.0)
	await _wait(1.0)
	var how := cameras.sees(c, me)
	check(how > 0.2, "it sees who walks in (%.2f)" % how)
	me.put(room.spot([-3.75, -11.85]) + Vector3.UP * 0.05)
	var out := Vector3(sin(room.yaw), 0, cos(room.yaw))
	cmd.yaw = atan2(out.x, out.z)
	me.yaw = cmd.yaw
	me.look_yaw = cmd.yaw
	await _wait(0.5)
	check(me.prompt() == "LOOP THE CAMERA", "its recorder is in the back: \"%s\"" % me.prompt())
	check(cameras._same_box(c).size() == 2, "and serves the one over the door too")


func _sit(model: String, at: Vector3, yaw: float) -> Cars.Row:
	for o: Cars.Row in play.cars.rows.values():
		if o.at.distance_to(at) < 40.0:
			play.cars.remove(o.id)
	var r: Cars.Row = play.cars.add(model, 1, at + Vector3.UP * 0.1, yaw)
	me.put(r.xf() * Vector3(-1.5, 0.3, 0.0))
	await _until(func() -> bool: return r.car != null, 6.0)
	await _wait(0.4)
	for k in 4:
		if me.mode == Body.Mode.RIDE:
			break
		cmd.buttons = Cmd.B.ENTER
		await _wait(0.2)
		cmd.buttons = 0
		await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 4.0)
	check(me.mode == Body.Mode.RIDE and me.spot == 0, "")
	return r
