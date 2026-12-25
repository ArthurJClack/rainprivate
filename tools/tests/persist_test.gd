extends "res://tools/tests/test_base.gd"
## Things that stay where they were left (docs/systems/persist.md): the list and its clocks, guns, the dead, car parts, holes and
## loose bricks, wrecks, all of it after leaving and coming back, and what somebody who joins later finds.
## `-- only <part ...>` runs just those: list gun dead trunk grave parts dig wall floor bags tow again guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Tow := preload("res://src/vehicles/tow.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Persist := preload("res://src/core/persist.gd")
const Stashes := preload("res://src/items/stashes.gd")
const Residents := preload("res://src/pop/residents.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cells := preload("res://src/world/cells.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/persist.json"
const AT := Vector3(-226.0, 3.9, 60.0)         # the walk by the water, nothing about
const FAR_OFF := Vector3(300.0, 6.0, 900.0)

var play: Node
var me: Body
var left: Persist
var stashes: Stashes
var loads: Loads
var cmd := Cmd.new()


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.left.clear()
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	await _to(AT)
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	for p: Array in [["list", _list], ["gun", _gun], ["dead", _dead], ["trunk", _trunk], ["grave", _grave], ["parts", _parts], ["dig", _dig], ["wall", _wall], ["floor", _floor], ["bags", _bags],
			["tow", _tow], ["again", _again], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			cmd = Cmd.new()
			await (p[1] as Callable).call()
	note("persist %.3f ms, at most %.3f" % [Cost.avg(&"persist"), Cost.peak(&"persist")])
	Game.to_menu()
	await get_tree().process_frame
	done("PERSIST")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	left = play.left
	stashes = play.stashes
	loads = play.loads


func _to(at: Vector3) -> void:
	me.put(at)
	me.velocity = Vector3.ZERO
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	await _wait(0.3)


func _use() -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(0.1)
	cmd.buttons = 0
	await _wait(0.1)


# ------------------------------------------------------------------------------------------------------------ into a trunk
func _trunk() -> void:
	left.things.clear()
	left.cells.clear()
	for d: int in play.combat.drops.keys():      # guns of the parts before
		play.combat.drops.erase(d)
	await _to(AT)
	for o: Cars.Row in play.cars.rows.values():
		if o.at.distance_to(AT) < 25.0:
			play.cars.remove(o.id)
	var r: Cars.Row = play.cars.add("plover", 1, AT + Vector3(0, 0.45, 6.0), PI)
	r.keep = true
	var one: RefCounted = play.residents.folk.all[9]
	var n := left.put("body", AT + Vector3(0, 0, -0.6), 0.5, {"id": one.id})
	await _until(func() -> bool: return play.players.strays.has(one.id), 5.0)
	await _wait(0.6)
	me.put(AT + Vector3(0, 0.05, 0.5))
	me.yaw = 0.0
	await _wait(0.4)
	check(me.prompt() == "DRAG", "somebody dead on the ground (%s)" % me.prompt())
	await _use()
	check(me.drags == one.id, "taken by the arms")
	var back: Vector3 = r.xf() * Loads.behind(r.model)
	cmd.move = Vector2(0, -1)
	await _until(func() -> bool: return me.prompt() == "PUT THEM IN", 6.0)
	cmd.move = Vector2.ZERO
	check(me.prompt() == "PUT THEM IN" and me.at().distance_to(back) < 2.2, "to the back of the car (%s)" % me.prompt())
	await _use()
	check(me.drags == 0 and not play.players.strays.has(one.id) and int(left.things[n].trunk) == r.id, "and in")
	check(int(loads.bodies.get(r.id, 0)) == 1 and loads.weight(r.id) > 70.0, "the car carries them (%.0f kg)" % loads.weight(r.id))
	left.things[n]["_put"] = Clock.game_s - 9.0 * 3600.0
	left.things[n]["till"] = Clock.game_s - 1.0
	await _wait(1.0)
	check(left.things.has(n) and not left.things[n].has("_found"), "nobody finds anybody in there")
	check(play.police.stops._holds(r.id), "but a search would")
	check(me.prompt() == "PULL THEM OUT", "they can come out again (%s)" % me.prompt())
	await _use()
	await _wait(0.4)
	check(me.drags == one.id and play.players.strays.has(one.id) and not left.things[n].has("trunk") and loads.bodies.is_empty(), "and do, into our hands")
	cmd.move = Vector2(0, -1)
	await _wait(0.5)
	cmd.move = Vector2.ZERO
	await _use()
	check(me.drags == 0 or me.prompt() != "PUT THEM IN", "let go or put back in")
	if me.drags != 0:
		me.drags = 0
	if not left.things[n].has("trunk"):
		play.strays.pack(one.id, r.id)
		play.get_node("Haul")._count(r.id)
	check(play.police.stops.seize(r.id) == "killing" and not left.things.has(n) and loads.bodies.is_empty(), "the police open it: that is a killing")
	play.cars.remove(r.id)


# ------------------------------------------------------------------------------------------------------------ into the ground
func _grave() -> void:
	left.things.clear()
	left.cells.clear()
	for d: int in play.combat.drops.keys():
		play.combat.drops.erase(d)
	await _to(AT + Vector3(0, 0, 30))
	cmd = Cmd.new()
	me.arms.cur = 0
	var dirt := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = Vector3(8, 0.4, 8)
	dirt.add_child(c)
	dirt.set_meta(&"surface", "dirt")
	dirt.position = play.world.from_world(me.at().x, me.at().y + 0.02, me.at().z)
	play.world.add_child(dirt)
	me.put(me.at() + Vector3.UP * 0.3)
	await _wait(0.4)
	var one: RefCounted = play.residents.folk.all[11]
	var n := left.put("body", me.at() + Vector3(0, 0.1, -0.9), 0.5, {"id": one.id})
	await _until(func() -> bool: return play.players.strays.has(one.id), 5.0)
	me.yaw = 0.0
	await _wait(0.8)
	check(me.prompt() == "DRAG", "standing we would drag them (%s)" % me.prompt())
	cmd.stance = Body.Stance.CROUCH
	await _wait(0.5)
	check(me.prompt() == "BURY THEM", "crouched on dirt we would dig (%s)" % me.prompt())
	await _use()
	await _wait(2.0)
	check(left.near(me.at(), 4.0, "hole").is_empty() and String(stashes.me.doing) == "DIGGING", "that takes a while")
	await _until(func() -> bool: return not left.near(me.at(), 4.0, "hole").is_empty(), 8.0)
	var holes := left.near(me.at(), 4.0, "hole")
	check(holes.size() == 1 and not play.players.strays.has(one.id) and left.things.has(n), "and they are under the ground")
	if holes.is_empty():
		return
	left.things[n]["_put"] = Clock.game_s - 9.0 * 3600.0
	left.things[n]["till"] = Clock.game_s - 1.0
	await _wait(1.0)
	check(left.things.has(n) and not left.things[n].has("_found"), "where nobody finds them")
	await _wait(0.3)
	check(me.prompt().begins_with("DIG UP"), "we could get them out (%s)" % me.prompt())
	await _use()
	await _until(func() -> bool: return play.players.strays.has(one.id), 5.0)
	check(play.players.strays.has(one.id) and left.near(me.at(), 4.0, "hole").is_empty() and not left.things[n].has("trunk"), "and do")
	await _wait(0.5)
	await _use()
	await _until(func() -> bool: return not left.near(me.at(), 4.0, "hole").is_empty(), 10.0)
	holes = left.near(me.at(), 4.0, "hole")
	check(holes.size() == 1, "down again")
	if not holes.is_empty():
		left.drop(holes[0], "cleared")
		await _until(func() -> bool: return play.players.strays.has(one.id), 4.0)
		check(play.players.strays.has(one.id) and not left.things[n].has("trunk"), "somebody else comes across the grave: they lie in the open")
	for k: int in left.things.keys():
		left.drop(k)
	dirt.queue_free()
	cmd = Cmd.new()
	await _to(AT)


# ---------------------------------------------------------------------------------------------------------------- the list
func _list() -> void:
	var at := FAR_OFF
	left.things.clear()
	left.cells.clear()
	var n := left.put("hole", at, 0.0, {"_in": {"guns": [], "cash": 5, "loads": []}})
	check(n > 0 and left.of_kind("hole", Cells.at(at.x, at.z)) == [n] and left.near(at + Vector3(3, 0, 0), 4.0, "hole") == [n], "put down, and found by its place")
	check(Game.state.left.things.has(n), "the save has it")
	check(not Persist.open_part(left.things[n]).has("_in") and Persist.open_part(left.things[n]).has("at"), "what is in it is nobody else's business")
	left.move(n, at + Vector3(200, 0, 0), 0.0)
	check(left.near(at, 50.0, "hole").is_empty() and left.near(at + Vector3(200, 0, 0), 1.0, "hole") == [n], "moved to another cell")
	left.drop(n)
	check(left.things.is_empty() and left.cells.is_empty(), "and gone")
	var most := int(Persist.rows.gun.most)
	var all: Array[int] = []
	for k in most + 3:
		all.append(left.put("gun", at + Vector3(k * 0.1, 0, 0), 0.0, {"gun": "wasp", "mag": 1, "spare": 0}))
		Clock.game_s += 1.0
	check(left.things.size() == most and not left.things.has(all[2]) and left.things.has(all[3]), "a cell that is full lets go of the oldest")
	var holes := 0
	for k in int(Persist.rows.hole.most) + 2:
		holes += int(left.put("hole", at + Vector3(k, 0, 0), 0.0, {"_in": {"guns": [], "cash": 1, "loads": []}}) != 0)
	check(holes == int(Persist.rows.hole.most), "but never of somebody's hiding place")
	# On the sidewalk and out of the way.
	var walk: Vector3 = play.residents.walks.at[4]
	check(left.on_street("gun", walk) and not left.on_street("gun", Vector3(-226.0, -3.0, 500.0)), "it knows a sidewalk")
	var here := left.put("gun", walk, 0.0, {"gun": "wasp", "mag": 1, "spare": 0})
	var there := left.put("gun", Vector3(-600.0, 0.0, 500.0), 0.0, {"gun": "wasp", "mag": 1, "spare": 0})
	Clock.game_s += (float(Persist.rows.gun.street) + 0.5) * 3600.0
	await _wait(1.0)
	check(not left.things.has(here) and left.things.has(there), "somebody took the one on the sidewalk, not the other")
	Clock.game_s += float(Persist.rows.gun.hidden) * 3600.0
	var close := left.put("gun", me.at() + Vector3(4, 0, 0), 0.0, {"gun": "wasp", "mag": 1, "spare": 0})
	left.things[close].till = Clock.game_s - 1.0
	await _wait(1.0)
	check(not left.things.has(there) and left.things.has(close), "nothing disappears in front of us")
	await _to(AT + Vector3(0, 0, 120))
	await _wait(1.0)
	check(not left.things.has(close), "but behind our back")
	left.things.clear()
	left.cells.clear()
	await _to(AT)


func _gun() -> void:
	me.arms.take("wasp", 7, 30)
	await _wait(0.5)
	cmd.slot = me.arms.has("wasp")
	await _wait(0.8)
	cmd.hands = Cmd.H.DROP
	await _wait(0.1)
	cmd.hands = 0
	cmd.slot = 0
	await _wait(0.3)
	check(play.combat.drops.size() == 1 and me.arms.has("wasp") == 0, "a gun put down")
	var n: int = play.combat.drops.keys()[0]
	check(left.things[n].gun == "wasp" and int(left.things[n].mag) == 7 and (left.things[n].at as Vector3).distance_to(me.at()) < 1.0, "lies there with what is in it")


# ---------------------------------------------------------------------------------------------------------------- the dead
func _dead() -> void:
	var folk: Residents = play.residents
	await _to(AT)
	var l: Residents.Life = null
	for o: Residents.Life in folk.out.values():
		if o.mode != Residents.M.BODY and (l == null or o.at.distance_to(me.at()) < l.at.distance_to(me.at())):
			l = o
	check(l != null, "somebody is about")
	await _to(l.at + Vector3(3.0, 0.4, 0.0))
	await _until(func() -> bool: return l.tier != Residents.Tier.ABSTRACT, 3.0)
	var id: int = l.one.id
	var b: Body = folk.flesh(id, me.at())
	check(b != null, "they get a body")
	if b == null:
		return
	await _wait(0.3)
	play.combat._land(1, id, 0, b.at() + Vector3.UP, 500.0, true, false)
	await _until(func() -> bool: return not left.near(b.at(), 6.0, "body").is_empty(), 6.0)
	var list := left.near(b.at(), 6.0, "body")
	check(list.size() == 1 and int(left.things[list[0]].id) == id, "shot dead, and on the list")
	if list.is_empty():
		return
	var n: int = list[0]
	var at: Vector3 = left.things[n].at
	check((Game.state.people.get("gone", {}) as Dictionary).has(l.one.slot), "and dead in the save, too")
	await _to(at + Vector3(0, 1, 170))
	await _wait(1.0)
	check(not play.strays.players.strays.has(id) and left.things.has(n), "nobody near: no body, but still on the list")
	await _to(at + Vector3(0, 1, 12))
	await _until(func() -> bool: return play.players.strays.has(id), 5.0)
	var again: Body = play.players.strays.get(id)
	check(again != null and again.stun >= Body.OUT and again.at().distance_to(at) < 0.6, "back again, and they lie where they lay")
	var hits := [0]
	var count := func(_i: int, _z: int, _a: Vector3, _b: int, _c: float, _h: float, _r: bool) -> void: hits[0] += 1
	play.combat.hit.connect(count)
	play.combat.wounds.erase(id)
	if again != null:
		play.combat._land(1, id, 0, again.at() + Vector3.UP * 0.2, 500.0, true, false)
	await _wait(0.2)
	play.combat.hit.disconnect(count)
	check(hits[0] == 0, "nobody dies twice")
	# Found, and later gone.
	play.police.amnesty()
	left.things[n]["_put"] = Clock.game_s - 3600.0
	left.off_street = func(_p: Vector3) -> float: return 1.0
	await _until(func() -> bool: return play.police.cases().any(func(c: RefCounted) -> bool: return c.what == "body"), 4.0)
	check(play.police.cases().any(func(c: RefCounted) -> bool: return c.what == "body" and c.at.distance_to(at) < 3.0), "somebody found them and called")
	play.police.amnesty()
	left.things[n].till = Clock.game_s - 1.0
	await _wait(1.0)
	check(left.things.has(n), "nobody carries them off under our nose")
	await _to(at + Vector3(0, 1, 70))
	await _until(func() -> bool: return not left.things.has(n), 4.0)
	check(not left.things.has(n) and not play.players.strays.has(id), "but then they do")
	left.off_street = folk.walks.off
	await _to(AT)


func _parts() -> void:
	var r: Cars.Row = play.cars.add("plover", 3, me.at() + Vector3(6, 0, 6), 0.0)
	await _wait(1.0)
	play.scrap._lost(r, Dents.Part.HOOD, PackedByteArray([Dents.Kind.CRASH, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
	await _until(func() -> bool: return not left.near(me.at(), 25.0, "part").is_empty(), 12.0)
	var list := left.near(me.at(), 25.0, "part")
	check(list.size() == 1, "a hood in the road, on the list")
	if list.is_empty():
		return
	var at: Vector3 = left.things[list[0]].at
	await _to(at + Vector3(0, 1, 200))
	await _until(func() -> bool: return play.scrap.pieces.is_empty(), 8.0)
	check(play.scrap.pieces.is_empty() and left.things.has(list[0]), "out of sight it needs no body")
	await _to(at + Vector3(0, 1, 14))
	await _until(func() -> bool: return not play.scrap.pieces.is_empty(), 4.0)
	await _wait(1.0)
	var p: RefCounted = play.scrap.pieces.values()[0] if not play.scrap.pieces.is_empty() else null
	check(p != null and p.n == list[0] and play.scrap.pieces.size() == 1 and (left.things[list[0]].at as Vector3).distance_to(at) < 0.3, "and there it is again, once")
	play.cars.remove(r.id)
	left.drop(list[0])
	await _wait(0.2)
	check(play.scrap.pieces.is_empty(), "swept up")
	await _to(AT)


# ------------------------------------------------------------------------------------------------------------ hiding places
func _dig() -> void:
	for n: int in left.things.keys():
		left.drop(n)                   # what the parts before left here
	await _to(AT)
	me.arms.take("wasp", 5, 20)
	cmd.slot = me.arms.has("wasp")
	cmd.stance = Body.Stance.CROUCH
	await _wait(1.0)
	check(stashes.near(me) == 0 and me.prompt() == "", "nobody digs in planks and concrete")
	# A patch of dirt, for want of a park down here.
	var dirt := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 0.4, 8)
	c.shape = box
	dirt.add_child(c)
	dirt.set_meta(&"surface", "dirt")
	dirt.position = play.world.from_world(me.at().x, me.at().y + 0.02, me.at().z)
	play.world.add_child(dirt)
	me.put(me.at() + Vector3.UP * 0.3)
	await _wait(0.6)
	check(me.prompt().begins_with("BURY THE"), "dirt: %s" % me.prompt())
	await _use()
	await _wait(1.0)
	check(me.prompt().begins_with("DIGGING"), "that takes a moment: %s" % me.prompt())
	await _until(func() -> bool: return me.arms.has("wasp") == 0, 4.0)
	var hole := left.near(me.at(), 2.0, "hole")
	check(hole.size() == 1 and me.arms.has("wasp") == 0, "a hole with a gun in it")
	if hole.is_empty():
		dirt.queue_free()
		return
	var l := loads.make("duffel", me.at() + Vector3(0, 0.3, -0.6), 0.0)
	loads.bags.put_in(l, "cash", 700)
	await _wait(0.5)
	me.holds = l.n + 1
	await _wait(0.4)
	check(me.prompt() == "PUT THE %s IN THE HOLE" % play.props.called(l.n + 1), "a bag goes in, too: %s" % me.prompt())
	await _use()
	await _until(func() -> bool: return int(l.rec.get("hid", 0)) != 0, 4.0)
	await _wait(0.3)
	check(me.holds == 0 and int(l.rec.hid) == hole[0] and play.props.broken(l.n) and loads.all.has(l.id), "and out of the world")
	check(loads.place(l).distance_to(left.things[hole[0]].at) < 0.1, "it knows where it is")
	var cash := Wallet.has(1)
	Wallet.change(1, 60, &"test")
	cmd.slot = 0
	await _wait(0.6)
	check(me.prompt() == "DIG UP THE HOLE", "empty hands: %s" % me.prompt())
	await _use()
	await _until(func() -> bool: return me.holds != 0, 4.0)
	check(me.holds == l.n + 1 and int(l.rec.hid) == 0 and int(l.rec.stacks[0][1]) == 700, "the bag comes out first, with all of it")
	me.holds = 0
	await _wait(0.8)
	loads.destroy(l, "tidied")
	await _wait(0.4)
	await _use()
	await _until(func() -> bool: return me.arms.has("wasp") != 0, 4.0)
	check(me.arms.has("wasp") != 0 and not left.things.has(hole[0]), "then the gun, and the hole is gone")
	Wallet.change(1, cash - Wallet.has(1), &"test")
	dirt.queue_free()
	cmd = Cmd.new()
	await _wait(0.3)


func _wall() -> void:
	var some := 0
	for c: Vector2i in stashes._walls:
		some += (stashes._walls[c] as Array).size()
	check(some > 20, "%d walls with something loose" % some)
	var tried := 0
	var spot := 0
	for c: Vector2i in stashes._walls:
		for w: Array in stashes._walls[c]:
			if tried >= 12 or spot != 0:
				break
			tried += 1
			await _to((w[1] as Vector3) + (w[2] as Vector3) * 1.0 + Vector3.UP * 1.2)
			await _wait(0.9)
			if stashes.spots.has(w[0]) and (stashes.spots[w[0]] as Stashes.Spot).at.distance_to(me.at()) < 2.0:
				spot = w[0]
	note("%d of %d looked at were there" % [int(spot != 0), tried])
	check(spot != 0, "one of them is really there")
	if spot == 0:
		return
	var s: Stashes.Spot = stashes.spots[spot]
	check(me.prompt() == "", "standing, nobody notices")
	cmd.stance = Body.Stance.CROUCH
	Wallet.change(1, 250 - Wallet.has(1), &"test")
	await _wait(0.5)
	check(me.prompt().begins_with("HIDE YOUR CASH"), "down on their knees they do: %s" % me.prompt())
	await _use()
	await _until(func() -> bool: return Wallet.has(1) == 0, 4.0)
	await _wait(0.3)
	check(Wallet.has(1) == 0 and stashes.thing_at(spot) != 0 and me.prompt().begins_with("LOOK BEHIND THE"), "hidden: %s" % me.prompt())
	await _to(s.at + s.out * 90.0 + Vector3.UP)
	await _to(s.at + s.out * 0.8 + Vector3.UP * 0.4)
	await _wait(1.0)
	await _use()
	await _until(func() -> bool: return Wallet.has(1) == 250, 4.0)
	check(Wallet.has(1) == 250 and stashes.thing_at(spot) == 0, "and still there when we come back")
	cmd = Cmd.new()


func _floor() -> void:
	check(stashes.home != null and stashes.spots.has(Stashes.FLOOR + stashes.home.door), "the safehouse has a loose floorboard")
	var found := 0
	var rooms := 0
	for r: RefCounted in play.interiors.all:
		if r.of.is_empty() or String(r.of.use) != "apartments" or int(r.of.seed) % 3 != 0:
			continue
		rooms += 1
		if rooms > 3:
			break
		await _to(r.at + Basis(Vector3.UP, r.yaw).z * 2.0 + Vector3.UP * 0.6)
		await _until(func() -> bool: return play.interiors.live.has(r), 6.0)
		var s: Stashes.Spot = stashes.spots.get(Stashes.FLOOR + r.door)
		if s != null and r.holds(s.at):
			found += 1
			me.put(s.at + Vector3.UP * 0.1)
			cmd.stance = Body.Stance.CROUCH
			await _wait(0.8)
			check(me.at().distance_to(s.at) < 0.5 and me.prompt().contains("FLOORBOARD"), "one can get to it: %s" % me.prompt())
			cmd.stance = 0
	check(found >= 2, "%d of 3 homes have one in front of the bed" % found)
	await _to(AT)


# ------------------------------------------------------------------------------------------------------- what goes, and when
func _bags() -> void:
	var l := loads.make("backpack", AT + Vector3(0, 0.2, 2.0), 0.0)
	await _wait(0.5)
	check(not l.rec.has("till"), "what nobody touched stays for good")
	me.holds = l.n + 1
	await _wait(0.5)
	me.holds = 0
	await _wait(0.6)
	check(l.rec.has("till") and float(l.rec.till) > Clock.game_s, "put down: somebody may take it one day")
	l.rec.till = Clock.game_s - 1.0
	loads._sweep()
	check(loads.all.has(l.id), "not with us right there")
	await _to(AT + Vector3(0, 0, 100))
	loads._sweep()
	check(not loads.all.has(l.id), "later it is gone")
	var made: Array[Loads.Load] = []
	for k in 24:
		var x := loads.make("sack", Vector3(-600.0, 0.0, 500.0 + k), 0.0)
		if x != null:
			x.rec.till = Clock.game_s + 100.0 + k
			made.append(x)
	var more := loads.make("sack", AT, 0.0)
	var left_ := made.map(func(x: Loads.Load) -> bool: return loads.all.has(x.id))
	var gone := left_.find(true)       # one, or a few more if others lie about already
	check(more != null and gone >= 1 and gone < 6 and not left_.slice(gone).has(false), "never too many bags for one more: the oldest goes (%d of %d)" % [gone, made.size()])
	for x in made + ([more] if more != null else []):
		loads.destroy(x, "tidied")
	await _to(AT)


func _tow() -> void:
	var tow: Tow = play.tow
	var far := Vector3(-65.0, 5.1, -330.0)
	var bad: Cars.Row = play.cars.add("plover", 0, far, 0.0)
	var good: Cars.Row = play.cars.add("plover", 1, far + Vector3(0, 0, 12), 0.0)
	bad.shape = Dents.new("plover")
	bad.shape._set_part(Dents.Part.WHEEL0, 2)
	check(Tow.wreck(bad) and not Tow.wreck(good), "a car without a wheel is a wreck")
	bad.used = Clock.game_s - Tow.SOON - 60.0
	good.used = bad.used
	for n in 60:
		tow.look()
	check(not play.cars.rows.has(bad.id) and play.cars.rows.has(good.id), "the police have it towed, the good one gets its day")
	play.cars.remove(good.id)


## Leave, come back: all of it is still there.
func _again() -> void:
	left.things.clear()
	left.cells.clear()
	await _to(AT)
	var gun := left.put("gun", AT + Vector3(2, 0, 0), 1.0, {"gun": "wasp", "mag": 4, "spare": 9})
	var one: RefCounted = play.residents.folk.all[7]
	var dead := left.put("body", AT + Vector3(-1, 0, 6), 0.5, {"id": one.id})
	var part := left.put("part", AT + Vector3(3, 0.1, 5), 0.0, {"id": "plover", "color": 2, "part": Dents.Part.HOOD, "car": 99, "q": Quaternion.IDENTITY})
	var l := loads.make("duffel", AT + Vector3(0, 0.2, 3.0), 0.0)
	loads.bags.put_in(l, "cash", 900)
	var hole := left.put("hole", AT + Vector3(0, 0, -4), 0.0, {"_in": {"guns": [{"gun": "wasp", "mag": 2, "spare": 3}], "cash": 40, "loads": [l.id]}})
	loads.hide(l, hole, AT + Vector3(0, 0, -4))
	var id := l.id
	await _wait(0.5)
	Game.to_menu()
	await _until(func() -> bool: return _scene() == "Menu" and get_tree().current_scene != play, 8.0)
	await _wait(0.5)
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	await _to(AT)
	await _wait(1.5)
	check(play.combat.drops.has(gun) and int(play.combat.drops[gun].spare) == 9, "the gun is still there")
	check(play.players.strays.has(one.id) and (play.players.strays[one.id] as Body).stun >= Body.OUT, "and the dead man")
	check(play.scrap.pieces.values().any(func(p: RefCounted) -> bool: return p.n == part), "and the hood")
	var in_: Dictionary = left.things.get(hole, {}).get("_in", {})
	check(not in_.is_empty() and int(in_.cash) == 40 and in_.guns.size() == 1 and in_.loads == [id], "the hole has what was in it")
	l = loads.all.get(id)
	check(l != null and int(l.rec.hid) == hole and int(l.rec.stacks[0][1]) == 900 and play.props.broken(l.n), "the bag down there with its money, too")
	check(left.things.has(dead) and left.put("gun", AT, 0.0, {"gun": "wasp", "mag": 1, "spare": 0}) > hole, "and new numbers go on from there")
	left.drop(hole, "cleared")
	check(not loads.all.has(id), "somebody else dug it up: the bag is gone with it")
	for n: int in left.things.keys():
		left.drop(n)


# ------------------------------------------------------------------------------------------------------ somebody comes later
func _guest_sees() -> void:
	check(Game.host() == OK, "the district can be hosted")
	left.things.clear()
	left.cells.clear()
	await _to(AT)
	var gun := left.put("gun", AT + Vector3(1.2, 0, 0), 1.0, {"gun": "wasp", "mag": 4, "spare": 9})
	var hole := left.put("hole", AT + Vector3(0, 0, -4), 0.0, {"_in": {"guns": [{"gun": "wasp", "mag": 2, "spare": 3}], "cash": 40, "loads": []}})
	var far := left.put("gun", AT + Vector3(0, 0, 500), 1.0, {"gun": "wasp", "mag": 4, "spare": 9})
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/persist_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2) and Net.is_ready(2), 45.0)
	if not play.players.bodies.has(2):
		check(false, "the guest gets in")
		OS.kill(pid)
		return
	await _wait(1.5)
	(play.players.bodies[2] as Body).put(AT + Vector3(1.0, 0.1, 0.6))
	await _until(func() -> bool: return not left.things.has(gun), 15.0)
	check((play.players.bodies[2] as Body).arms.has("wasp") > 0, "the guest picks the gun up")
	left.put("gun", AT + Vector3(-2, 0, 0), 1.0, {"gun": "wasp", "mag": 1, "spare": 1})
	await _wait(1.0)
	(play.players.bodies[2] as Body).put(AT + Vector3(0, 0.1, 480))
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 25.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(bool(x.hole) and not bool(x.secret), "they see the hole, not what is in it")
	check(not bool(x.far_early) and bool(x.far_late), "and hear of far things once they get there")
	check(bool(x.new) and not bool(x.hole_late), "of new ones at once, and forget what is out of reach")
	check(left.things.has(hole) and left.things.has(far), "all still here")


func _guest() -> void:
	Net.sim_lag = 0.06
	Net.sim_loss = 0.02
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	await _until(func() -> bool: return play.combat.drops.size() > 0, 10.0)
	var x := {}
	var holes := left.near(AT, 20.0, "hole")
	x.hole = holes.size() == 1
	x.secret = not holes.is_empty() and left.things[holes[0]].has("_in")
	x.far_early = not left.near(AT + Vector3(0, 0, 500), 5.0, "gun").is_empty()
	for k in 12:
		await _until(func() -> bool: return me.prompt().begins_with("TAKE") or me.arms.has("wasp") > 0, 3.0)
		if me.arms.has("wasp") > 0:
			break
		await _use()
		await _wait(0.4)
	await _until(func() -> bool: return not left.near(AT + Vector3(-2, 0, 0), 0.5, "gun").is_empty(), 10.0)
	x.new = not left.near(AT + Vector3(-2, 0, 0), 0.5, "gun").is_empty()
	await _until(func() -> bool: return not left.near(AT + Vector3(0, 0, 500), 5.0, "gun").is_empty(), 12.0)
	x.far_late = not left.near(AT + Vector3(0, 0, 500), 5.0, "gun").is_empty()
	await _wait(1.0)
	x.hole_late = not left.near(AT, 20.0, "hole").is_empty()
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


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
