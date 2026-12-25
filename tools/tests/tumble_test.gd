extends "res://tools/tests/test_base.gd"
## Losing one's feet (src/actors/tumble.gd, src/actors/jostle.gd): reeling into a wall, over a crate and off a dock; the
## same again from a saved state; over the hood of a car and along on it; running and jumping into people; thrown things;
## through a windshield. With a window and `-- shots` it takes pictures of them (build/shots/tumble_*.png).

const Sea := preload("res://src/world/sea.gd")
const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Spots := preload("res://src/actors/spots.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Hull := preload("res://src/vehicles/hull.gd")
const Props := preload("res://src/props/props.gd")
const Combat := preload("res://src/combat/combat.gd")
const Haul := preload("res://src/actors/haul.gd")
const Tumble := preload("res://src/actors/tumble.gd")
const Jostle := preload("res://src/actors/jostle.gd")
const Ids := preload("res://src/core/ids.gd")
const Under := preload("res://src/world/underfoot.gd")
const M := Body.Mode

var world: Origin
var players: Players
var cars: Cars
var props: Props
var combat: Combat
var jostle: Jostle
var haul: Haul
var cmd := Cmd.new()
var others: Array[Body] = []
var seen: Array = []               # what modes the first of them, or we, went through
var watch: Body = null
var high := 0.0


func _ready() -> void:
	Under.wetness = 0.0
	Under.pools = 0.0
	Game.open_world("tumble_test", 1)
	Game.state.props.clear()
	process_physics_priority = -9
	_go.call_deferred()


func _box(at: Vector3, size: Vector3, turn: float = 0.0) -> void:
	var s := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	s.add_child(c)
	s.position = at
	s.rotation.x = turn
	s.set_meta(&"surface", "tarmac")
	world.add_child(s)


func _physics_process(_dt: float) -> void:
	for b in others:
		b.step(Cmd.new())
	if watch != null:
		if seen.is_empty() or seen[-1] != watch.mode:
			seen.append(watch.mode)
		high = maxf(high, watch.at().y)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _look_at(b: Body) -> void:
	watch = b
	seen.clear()
	high = -99.0


func _someone(at: Vector3, yaw: float = 0.0) -> int:
	var id := (Ids.Kind.PERSON << Ids.SHIFT) | (0x800000 + others.size() + 1)
	var b := Body.new()
	b.world = world
	b.spots = players.spots
	world.add_child(b)
	b.put(at)
	b.yaw = yaw
	others.append(b)
	players.strays[id] = b
	return id


func _go() -> void:
	Sea.level = -50.0
	world = Origin.new()
	add_child(world)
	world.focus = Node3D.new()
	world.add_child(world.focus)
	_box(Vector3(0, -1, 0), Vector3(400, 2, 400))
	_box(Vector3(-20, 1.5, 3.0), Vector3(8, 3, 0.4))           # a wall, its face at z 2.8
	_box(Vector3(-40, 0.3, 2.6), Vector3(4, 0.6, 1.2))         # knee high
	_box(Vector3(-60, 1.0, 0), Vector3(6, 2.0, 4))             # a dock, its edge at z 2
	for i in 9:                                                # stairs down toward +z, from 1.8 m
		_box(Vector3(-100, 0.9 - i * 0.1, 0.3 * i), Vector3(4, 1.8 - i * 0.2, 0.3))
	_box(Vector3(-100, 0.9, -1.65), Vector3(4, 1.8, 3.0))
	_box(Vector3(-80, 2.0, 0), Vector3(8, 1, 30), 0.52)        # 30 degrees down toward +z
	players = Players.new()
	players.setup(world, Spots.new(), null)
	players.read_input = func() -> Cmd: return cmd
	add_child(players)
	combat = Combat.new()
	combat.setup(world, players, "none")
	add_child(combat)
	cars = Cars.new()
	cars.setup(world, players)
	add_child(cars)
	props = Props.new()
	props.setup(world, players, cars, [["crate", 60.0, 0.0, 3.0, 0.0], ["bin", 63.0, 0.0, 3.0, 0.0], ["box", 66.0, 0.0, 3.0, 0.0]])
	add_child(props)
	jostle = Jostle.new()
	jostle.setup(players, combat, props)
	add_child(jostle)
	haul = Haul.new()
	haul.setup(world, players)
	haul.combat = combat
	add_child(haul)
	cars.ran_over.connect(combat.run_over)
	cars.came_off.connect(combat.came_off)
	await _steps(20)
	await _reeling()
	await _on_cars()
	await _people()
	await _things()
	await _through_glass()
	await _drops_down()
	await _dragging()
	await _getting_up()
	await _hanging_on()
	await _fists()
	await _throwing()
	await _kicking()
	await _bar()
	await _doors()
	await _stairs()
	await _landing()
	note("what happened: %s; %.3f ms" % [jostle.hits, preload("res://src/core/cost.gd").avg(&"jostle")])
	done("TUMBLE")


func _shove(at: Vector3, push: Vector3, s: float = 0.6) -> Body:
	var id := _someone(at)
	var b: Body = players.strays[id]
	await _steps(12)
	_look_at(b)
	combat.stagger(id, push, s)
	return b


func _reeling() -> void:
	var b := await _shove(Vector3(0, 0.05, 0), Vector3(0, 0, 3.4))
	var z := b.at().z
	await _steps(10)
	var snap := b.snapshot()
	await _steps(50)
	check(seen == [M.REEL, M.GROUND], "a shove: some steps, then they stand (%s)" % [seen])
	check(b.at().z - z > 0.6 and b.at().z - z < 1.8, "%.2f m further back" % (b.at().z - z))
	var twin := Body.new()
	twin.world = world
	world.add_child(twin)
	check(twin.restore(snap) and twin.mode == M.REEL, "it is part of the state")
	for i in 50:
		twin.step(Cmd.new())
	check(twin.at().distance_to(b.at()) < 0.03, "and comes out the same from there (%.3f m)" % twin.at().distance_to(b.at()))
	twin.queue_free()
	var id: int = players.strays.keys()[-1]
	check(not combat.stagger(id, Vector3(0, 0, 3), 0.5), "not again right away")
	b = await _shove(Vector3(-20, 0.05, 1.9), Vector3(0, 0, 5.3))
	await _steps(30)
	check(seen.has(M.DOWN) and b.at().z < 2.6, "hard into a wall puts them on the ground (%s)" % [seen])
	b = await _shove(Vector3(-20, 0.05, 1.7), Vector3(0, 0, 3.4))
	await _steps(70)
	check(not seen.has(M.DOWN) and b.mode == M.GROUND, "gently it doesn't (%s)" % [seen])
	b = await _shove(Vector3(-40, 0.05, 1.2), Vector3(0, 0, 3.8))
	await _steps(60)
	check(seen.has(M.DOWN) and b.at().z > 1.8, "over a low wall, backwards (%s, z %.2f, y %.2f)" % [seen, b.at().z, b.at().y])
	b = await _shove(Vector3(-60, 2.05, 1.5), Vector3(0, 0, 3.4))
	await _steps(70)
	check(seen.has(M.DOWN) and b.at().y < 0.3, "off a dock (%s, y %.2f)" % [seen, b.at().y])
	var slope := _someone(Vector3(-80, 4.0, -3.0))
	await _steps(20)
	var from: Vector3 = players.strays[slope].at()
	combat.knock(slope, Vector3(0, 0, 1.0), 1.0)
	await _steps(80)
	check(players.strays[slope].at().z - from.z > 3.0, "somebody who falls on a steep slope slides down it (%.1f m)" % (players.strays[slope].at().z - from.z))


func _on_cars() -> void:
	var me := players.mine()
	var tops := {}
	for t: Array in [["plover", 13.0, 20.0], ["kite", 24.0, 10.0], ["packmule", 13.0, 30.0], ["plover", 3.2, 40.0]]:
		me.put(Vector3(float(t[2]) + 4.0, 0.05, -8.0))
		var r := cars.add(t[0], 0, Vector3(float(t[2]), 0.45, 0.0), 0.0)
		var id := _someone(Vector3(float(t[2]) + 0.2, 0.05, -5.0))
		await _steps(14)
		_look_at(players.strays[id])
		r.car.driven = true
		r.car.wake()
		r.car.drivetrain.gear = 0
		r.car.linear_velocity = Vector3(0, 0, -float(t[1]))
		var inside := 0
		var on := 0
		for i in 150:
			await _steps(1)
			var h := Hull.under([r], watch.at())
			on += int(h.has("up"))
			inside += int(h.has("up") and float(h.up) > 0.9)
		tops["%s at %.0f" % [t[0], t[1]]] = high
		note("%s at %.0f m/s: %s, up to %.2f m, %d steps on it, health %.0f" % [t[0], t[1], seen.map(func(m: int) -> String: return M.keys()[m]), high, on, combat.wounds[id].health])
		if float(t[1]) > 10.0:
			check(seen.has(M.DOWN) and inside < 12, "nobody lies inside a %s (%d steps)" % [t[0], inside])
		else:
			check(seen.has(M.REEL) and not seen.has(M.DOWN), "a car at walking pace shoves them aside (%s)" % [seen])
		cars.remove(r.id)
		await _steps(3)
	check(float(tops["kite at 24"]) > 1.1, "a fast one throws them over the roof (%.2f m)" % float(tops["kite at 24"]))
	check(float(tops["plover at 13"]) > 0.7, "a low hood takes them up (%.2f m)" % float(tops["plover at 13"]))
	# Somebody lying on the roof comes along, and rolls off once it stands.
	me.put(Vector3(54, 0.05, -8))
	var r := cars.add("plover", 0, Vector3(50, 0.45, 0.0), 0.0)
	await _steps(14)
	var id := _someone(Vector3(50, 1.7, 0.3))
	var b: Body = players.strays[id]
	combat.knock(id, Vector3.ZERO, 1.0)
	b.stun = 6.0
	await _steps(30)
	check(b.at().y > 1.2, "a roof holds somebody (%.2f m)" % b.at().y)
	await _steps(240)
	check(b.at().y < 0.3 and absf(b.at().x - 50.0) > 0.9, "they roll off it (%s)" % b.at())
	cars.remove(r.id)
	await _steps(3)


func _people() -> void:
	var me := players.mine()
	for t: Array in [["from behind", 0.0, false, "floored"], ["from in front", PI, false, "shouldered"], ["a jump", PI, true, "tackle"]]:
		jostle.hits.clear()
		var x := 80.0 + 6.0 * ["from behind", "from in front", "a jump"].find(t[0])
		me.put(Vector3(x, 0.05, 8))
		me.velocity = Vector3.ZERO
		me.stamina = 1.0
		me.winded = false
		var id := _someone(Vector3(x, 0.05, 2.0), t[1])
		cmd.yaw = 0.0
		cmd.move = Vector2(0, 1)
		cmd.buttons = Cmd.B.SPRINT
		_look_at(players.strays[id])
		for i in 110:
			await _steps(1)
			if bool(t[2]) and me.at().z < 4.2:
				cmd.buttons = Cmd.B.SPRINT | Cmd.B.JUMP
			if not jostle.hits.is_empty():
				break
		cmd = Cmd.new()
		await _steps(8)
		check(jostle.hits.has(t[3]), "running into somebody, %s: %s (%s)" % [t[0], t[3], jostle.hits])
		check(seen.has(M.REEL if t[3] == "shouldered" else M.DOWN), "and they notice (%s)" % [seen])
		if bool(t[2]):
			check(me.mode == M.DOWN, "a tackle takes us down too")
		await _steps(150)
		check(me.mode == M.GROUND and players.strays[id].mode == M.GROUND, "everybody is up again (%s, %s)" % [M.keys()[me.mode], M.keys()[players.strays[id].mode]])
	# A flying body takes others along.
	jostle.hits.clear()
	var a := _someone(Vector3(100, 0.05, 0))
	var c := _someone(Vector3(100, 0.05, -1.6))
	await _steps(10)
	_look_at(players.strays[c])
	combat.knock(a, Vector3(0, 1.5, -8.0), 1.0)
	await _steps(30)
	check(jostle.hits.has("bowled") and seen.has(M.DOWN), "somebody thrown bowls others over (%s)" % [jostle.hits])
	# Nobody stands inside anybody.
	var d := _someone(Vector3(110, 0.05, 0))
	var e := _someone(Vector3(110.1, 0.05, 0))
	await _steps(60)
	check(players.strays[d].at().distance_to(players.strays[e].at()) > 0.4, "two in one place part (%.2f m)" % players.strays[d].at().distance_to(players.strays[e].at()))


func _things() -> void:
	var me := players.mine()
	me.put(Vector3(62, 0.05, 8))
	await _steps(40)
	for t: Array in [[0, 8.0, true, true], [1, 9.0, true, true], [2, 9.0, false, false]]:
		jostle.hits.clear()
		var at := props.place(t[0]).origin
		var id := _someone(at + Vector3(0, 0.05, -2.6), PI)
		await _steps(10)
		var l: Props.Live = props.live.get(t[0])
		check(l != null, "it is there")
		if l == null:
			continue
		props._touch(l)
		l.body.position.y += 0.7
		_look_at(players.strays[id])
		l.quiet = 3
		l.body.linear_velocity = Vector3(0, 1.5, -float(t[1]))
		await _steps(50)
		var health: float = combat.wounds[id].health if combat.wounds.has(id) else 100.0
		check(jostle.hits.has("thing") == bool(t[2]), "%s at %.0f m/s: %s (%s)" % [l.row.name, t[1], "felt" if t[2] else "nothing", seen.map(func(m: int) -> String: return M.keys()[m])])
		check((health < 99.0) == bool(t[3]), "and it %s (%.0f)" % ["hurts" if t[3] else "doesn't hurt", health])
	# Dead weight still flies.
	var dead := _someone(Vector3(70, 0.05, -10))
	await _steps(10)
	players.strays[dead].fall()
	await _steps(40)
	combat.knock(dead, Vector3(6, 4, 0), 1.0)
	await _steps(60)
	check(players.strays[dead].at().x > 72.0, "a blast throws whoever lies there (%.1f m)" % (players.strays[dead].at().x - 70.0))


## By the collar, and into a wall.
func _throwing() -> void:
	var me := players.mine()
	if me.mode != M.GROUND:
		me.rise()
	me.put(Vector3(-17, 0.05, 0.4))     # clear of whoever the walls had before
	me.arms.cur = 0
	cmd = Cmd.new()
	cmd.yaw = PI
	await _steps(30)
	var id := _someone(Vector3(-17, 0.05, 1.3))
	var b: Body = players.strays[id]
	await _steps(20)
	check(haul.upright(me) == 0 or me.prompt() != "THROW THEM", "no fists up, no throwing")
	cmd.buttons = Cmd.B.AIM
	await _steps(20)
	check(haul.upright(me) == id and me.prompt() == "THROW THEM", "somebody to get hold of ('%s')" % me.prompt())
	jostle.hits.clear()
	_look_at(b)
	cmd.buttons = Cmd.B.AIM | Cmd.B.USE
	await _steps(3)
	cmd.buttons = Cmd.B.AIM
	await _steps(70)
	check(seen.has(M.DOWN) and b.at().z > 1.9, "off they go (%s, z %.1f)" % [seen, b.at().z])
	check(jostle.hits.has("slammed") and combat.wounds[id].health < 95.0, "into the wall, and that hurts (%.0f left)" % combat.wounds[id].health)
	cmd = Cmd.new()


## A fist finds nobody on the ground: a foot does.
func _kicking() -> void:
	var me := players.mine()
	me.put(Vector3(-60, 0.05, 30))
	cmd = Cmd.new()
	cmd.yaw = PI
	cmd.aim_yaw = PI
	await _steps(20)
	var id := _someone(Vector3(-60, 0.05, 30.8))
	var b: Body = players.strays[id]
	await _steps(5)
	var blows: Array = []
	var see := func(_id: int, gun: String) -> void: blows.append(gun)
	combat.swung.connect(see)
	cmd.hands = Cmd.H.FIRE
	await _steps(2)
	cmd.hands = 0
	await _steps(40)
	combat.knock(id, Vector3(0, 0.2, 0.1), 1.0)
	await _steps(30)
	var health: float = combat.wounds[id].health
	var z := b.at().z
	cmd.hands = Cmd.H.FIRE
	await _steps(2)
	cmd.hands = 0
	await _steps(30)
	combat.swung.disconnect(see)
	check(blows.size() == 2 and blows[0] != "kick" and blows[1] == "kick", "a fist, and then a foot (%s)" % [blows])
	check(health - combat.wounds[id].health > 8.0 and b.at().z > z + 0.05 and b.mode == M.DOWN, "which hurts and shoves (%.0f, %.2f m)" % [health - combat.wounds[id].health, b.at().z - z])


## The pry bar comes round from the shoulder, and then it counts. On the ground too.
func _bar() -> void:
	var me := players.mine()
	me.put(Vector3(-60, 0.05, 40))
	me.arms.take("pry_bar")
	cmd = Cmd.new()
	cmd.yaw = PI
	cmd.aim_yaw = PI
	cmd.slot = 5
	await _steps(60)
	check(me.arms.gun() == "pry_bar" and me.prompt() != "THROW THEM", "a pry bar in hand")
	var id := _someone(Vector3(-60, 0.05, 40.9))
	var b: Body = players.strays[id]
	await _steps(5)
	_look_at(b)
	cmd.hands = Cmd.H.FIRE
	await _steps(4)
	cmd.hands = 0
	check(not combat.wounds.has(id) or combat.wounds[id].health > 99.0, "it is still in the air")
	await _steps(30)
	var health: float = combat.wounds[id].health
	check(health < 70.0 and (seen.has(M.DOWN) or seen.has(M.REEL)), "and that is a blow (%.0f left, %s)" % [health, seen])
	b.put(Vector3(-50, 0.05, 40.8))
	id = _someone(Vector3(-60, 0.05, 40.8))
	await _steps(5)
	combat.knock(id, Vector3(0, 0.1, 0.1), 1.0)
	await _steps(30)
	cmd.hands = Cmd.H.FIRE
	await _steps(2)
	cmd.hands = 0
	await _steps(30)
	check(combat.wounds[id].health < 85.0, "nor is the ground out of its reach (%.0f)" % combat.wounds[id].health)
	cmd = Cmd.new()
	await _steps(30)


## Out of a car, with somebody right beside it.
func _doors() -> void:
	var me := players.mine()
	me.put(Vector3(150, 0.05, 20))
	var r := cars.add("plover", 0, Vector3(150, 0.45, 24.0), 0.0)
	await _steps(20)
	me._get_in(r.id, 0, 0.99)
	await _steps(20)
	var out: Vector3 = r.xf() * (Cars.Models.seats("plover")[0].out as Vector3)
	var id := _someone(Vector3(out.x, 0.05, out.z), 0.0)
	await _steps(10)
	_look_at(players.strays[id])
	jostle.hits.clear()
	cmd.buttons = Cmd.B.ENTER
	await _steps(2)
	cmd = Cmd.new()
	await _steps(50)
	check(seen.has(M.REEL) and jostle.hits.has("doored"), "a door in the ribs (%s, %s)" % [seen, jostle.hits])
	await _steps(60)
	cars.remove(r.id)


## Who falls at the top of the stairs lies at the bottom of them.
func _stairs() -> void:
	players.mine().put(Vector3(-96, 0.05, 12))
	var id := _someone(Vector3(-100, 1.85, -0.35))
	var b: Body = players.strays[id]
	await _steps(20)
	combat.knock(id, Vector3(0, 0.5, 2.2), 1.0)
	await _steps(150)
	check(b.at().y < 0.4 and b.at().z > 2.0, "down the whole flight (%s)" % b.at())
	id = _someone(Vector3(-100, 1.85, -2.2))
	b = players.strays[id]
	await _steps(20)
	combat.knock(id, Vector3(0, 0.3, 0.6), 0.2)
	await _steps(90)
	check(b.at().y > 1.6, "but not from further back (%s)" % b.at())


## One, two and a hook; fists held up in front; and out cold before dead.
func _fists() -> void:
	var a := _someone(Vector3(90, 0.05, 40))
	var t := _someone(Vector3(90, 0.05, 39.2), PI)
	var me: Body = players.strays[a]
	var foe: Body = players.strays[t]
	await _steps(20)
	var row: Dictionary = combat.Guns.row("fists")
	var took: Array[float] = []
	var note_ := func(id: int, _z: int, _at: Vector3, _by: int, x: float, _h: float, _s: bool) -> void:
		if id == t:
			took.append(x)
	combat.hit.connect(note_)
	for i in 3:
		combat._swing(a, me, row, Clock.tick_count, false)
		await _steps(26)
		foe.put(Vector3(90, 0.05, 39.2))
		await _steps(4)
	check(took.size() == 3 and is_equal_approx(took[0], took[1]) and took[2] > took[0] * 1.5, "every third is a hook (%s)" % [took])
	await _steps(120)
	combat.wounds[t].mend()
	foe.put(Vector3(90, 0.05, 39.2))
	await _steps(4)
	foe.aiming = true
	took.clear()
	combat._swing(a, me, row, Clock.tick_count, false)
	check(foe.guards() and took.size() == 1 and took[0] < 6.0, "fists held up take most of it (%s)" % [took])
	foe.put(Vector3(90, 0.05, 39.2))
	await _steps(4)
	foe.yaw = 0.0
	foe.aiming = true
	combat._swing(a, me, row, Clock.tick_count, false)
	check(took.size() == 2 and took[1] > 10.0, "but not from behind (%s)" % [took])
	var out := [0]
	combat.out_cold.connect(func(_id: int, _by: int) -> void: out[0] += 1)
	combat.wounds[t].health = 24.0
	foe.put(Vector3(90, 0.05, 39.2))
	await _steps(4)
	combat._swing(a, me, row, Clock.tick_count, false)
	check(out[0] == 1 and foe.mode == M.DOWN and not combat.is_down(t) and combat.wounds[t].health >= 7.9, "out cold, not dead (%.0f left)" % combat.wounds[t].health)
	await _steps(200)
	check(foe.mode == M.DOWN, "and they lie there for a while")
	combat.hit.disconnect(note_)


## Somebody drops where they stood, and somebody slides by: what is light and close moves, what is further off doesn't.
func _drops_down() -> void:
	players.mine().put(Vector3(62, 0.05, 12))
	await _steps(40)
	var at := props.place(2).origin
	props.lay(2, Vector3(70, 0.0, 9), 0.0)
	await _steps(30)
	at = props.place(2).origin
	var id := _someone(at + Vector3(0.75, 0.05, 0))
	await _steps(10)
	at = props.place(2).origin
	combat.knock(id, Vector3(0, 0.3, 0), 0.5)
	await _steps(60)
	check(props.place(2).origin.distance_to(at) > 0.05, "somebody dropped beside a box, and it hopped (%.2f m)" % props.place(2).origin.distance_to(at))


func _through_glass() -> void:
	var me := players.mine()
	for t: Array in [[21.0, true, 20], [11.0, false, 20], [21.0, false, 260]]:       # m/s, thrown out, steps they sat there: 4 s and the belt is on
		me.put(Vector3(116, 0.05, 20))
		me.velocity = Vector3.ZERO
		_box(Vector3(120, 1.5, -20.0), Vector3(8, 3, 2))
		var r := cars.add("plover", 0, Vector3(120, 0.45, 20.0), 0.0)
		await _steps(14)
		combat.nurse(Players.id_of(Net.my_peer()))
		me._get_in(r.id, 0, 0.99)
		await _steps(int(t[2]))
		check(cars.belted(r, 0) == (int(t[2]) > 240), "the belt is on after a while")
		check(me.mode == M.RIDE and int(r.riders.get(0, 0)) == Net.my_peer(), "at the wheel")
		_look_at(me)
		r.car.drivetrain.gear = 0
		r.car.linear_velocity = Vector3(0, 0, -float(t[0]))
		var most := 0.0
		for i in 260:
			await _steps(1)
			if me.mode == M.DOWN:
				most = maxf(most, me.velocity.length())
		note("a wall at %.0f m/s: %s, thrown at %.1f m/s, health %.0f" % [t[0], seen.map(func(m: int) -> String: return M.keys()[m]), most, combat.wounds[Players.id_of(Net.my_peer())].health])
		check(seen.has(M.DOWN) == bool(t[1]), "a wall at %.0f m/s %s, belt %s" % [t[0], "throws the driver out" if t[1] else "doesn't", "on" if int(t[2]) > 240 else "off"])
		if bool(t[1]):
			check(me.at().z > -19.5 and me.mode != M.RIDE, "and not through the wall (%s)" % me.at())
		if me.mode == M.RIDE:
			me.fall(Vector3.ZERO, 0.2)
			await _steps(100)
		cars.remove(r.id)
		await _steps(20)


func _dragging() -> void:
	var me := players.mine()
	_box(Vector3(120, 0.075, -8), Vector3(8, 0.15, 6))         # a sidewalk
	me.put(Vector3(120, 0.05, 1.0))
	me.yaw = 0.0
	cmd = Cmd.new()
	var id := _someone(Vector3(120, 0.05, 0))
	var b: Body = players.strays[id]
	await _steps(10)
	me.offers = Callable()             # no guns lie about here
	check(me.drags == 0 and haul.near(me) == 0, "nobody drags people who stand")
	combat.strike(id, 1, b.at() + Vector3.UP * 1.3, 200.0, 0)
	await _steps(60)
	me.put(b.at() + Vector3(0, 0.05, 1.0))
	me.yaw = 0.0
	await _steps(10)
	check(me.prompt() == "DRAG", "the dead one can be (%s)" % me.prompt())
	cmd.buttons = Cmd.B.USE
	await _steps(3)
	cmd.buttons = 0
	check(me.drags == id, "by the arms")
	var twin := Body.new()
	twin.world = world
	world.add_child(twin)
	check(twin.restore(me.snapshot()) and twin.drags == id, "it is part of the state")
	twin.queue_free()
	var from := b.at()
	var mine := me.at()
	cmd.move = Vector2(0, -1)
	await _steps(120)
	var far := b.at().distance_to(from)
	check(far > 2.0 and far < 3.4 and me.at().distance_to(mine) > 2.2, "%.2f m in two seconds" % far)
	check(b.at().distance_to(me.at()) < 1.4 and me.forward().z < -0.9, "backwards, %.2f m apart" % b.at().distance_to(me.at()))
	cmd.move = Vector2(1, 0)
	await _steps(120)
	check(b.at().distance_to(me.at()) < 1.6 and me.drags == id, "round a corner (%.2f m)" % b.at().distance_to(me.at()))
	# Up a curb: the one who drags first, then the other.
	me.put(Vector3(120, 0.05, -4.2))
	b.put(Vector3(120, 0.05, -3.3))
	me.yaw = PI
	cmd.move = Vector2(0, 1)
	await _steps(200)
	check(me.at().y > 0.1 and b.at().y > 0.1 and me.drags == id, "up a curb (%.2f, %.2f)" % [me.at().y, b.at().y])
	cmd.move = Vector2.ZERO
	await _steps(2)
	cmd.buttons = Cmd.B.USE
	await _steps(3)
	cmd.buttons = 0
	check(me.drags == 0 and me.mode == M.GROUND, "and lets go")
	var there := b.at()
	cmd.move = Vector2(0, 1)
	await _steps(60)
	check(b.at().distance_to(there) < 0.5, "they stay there (%.2f m)" % b.at().distance_to(there))
	cmd = Cmd.new()


func _getting_up() -> void:
	var took: Array[int] = []
	for hp: float in [100.0, 20.0]:
		var id := _someone(Vector3(140 + hp * 0.1, 0.05, 0))
		var b: Body = players.strays[id]
		await _steps(10)
		if hp < 100.0:
			combat.strike(id, 3, b.at() + Vector3.UP * 1.3, 100.0 - hp, 0)
		b.fall(Vector3.ZERO, 0.5)
		var n := 0
		for i in 400:
			await _steps(1)
			n += int(b.mode == M.RISE)
			if b.mode == M.GROUND:
				break
		took.append(n)
	check(took[0] > 60 and took[0] < 80 and took[1] > took[0] * 1.6 and took[1] < 200, "whoever is badly hurt takes longer to get up (%s steps)" % [took])


## We on the roof of a car at 12 m/s that takes a hard bend; the same without holding on.
func _hanging_on() -> void:
	var me := players.mine()
	var lasted := {}
	for holds: bool in [true, false]:
		cmd = Cmd.new()
		me.rise()
		me.stamina = 1.0
		me.winded = false
		var r := cars.add("plover", 0, Vector3(170, 0.45, 60.0), 0.0)
		r.keep = true
		me.put(Vector3(172, 0.05, 60))
		await _steps(20)
		r.car.wake()
		r.car.drivetrain.gear = 0
		r.car.linear_velocity = Vector3(0, 0, -12.0)
		me.put(r.at + Vector3(0, 1.75, 0.3))
		me.velocity = Vector3(0, -1, -12.0)
		me.mode = M.AIR
		if holds:
			cmd.buttons = Cmd.B.USE
		var n := 0
		var word := ""
		for i in 240:
			if r.car == null:
				break
			var t := i / 60.0          # a hard bend
			r.car.linear_velocity = Vector3(10.0 * clampf(t - 1.0, 0.0, 1.5), r.car.linear_velocity.y, -12.0)
			r.car.angular_velocity = Vector3.ZERO
			await _steps(1)
			if me.prompt() != "":
				word = me.prompt()
			if Hull.under(Hull.here, me.at()).has("up"):
				n = i
		lasted[holds] = n
		if holds:
			check(word == "HOLD ON" and me.stamina < 0.95, "landing on a car that drives, one can hold on (%s, %.2f)" % [word, me.stamina])
			check(me.at().distance_to(r.at) < 2.5, "and comes along (%.1f m from it)" % me.at().distance_to(r.at))
			me.stamina = 0.01
			for i in 20:
				r.car.linear_velocity = Vector3(15.0, r.car.linear_velocity.y, -12.0)
				r.car.angular_velocity = Vector3.ZERO
				await _steps(1)
			check(not Tumble.hangs_on(me, r.vel) and me.winded, "until the arms give out (%.3f, %s, %s, %s)" % [me.stamina, me.winded, M.keys()[me.mode], me.at() - r.at])
		cars.remove(r.id)
		await _steps(90)
	check(int(lasted[true]) > 150 and int(lasted[false]) < int(lasted[true]) - 40, "without that it shakes us off (%s steps)" % [lasted])
	cmd = Cmd.new()
	me.rise()


func _landing() -> void:
	jostle.hits.clear()
	var at := props.place(2).origin
	var from := props.place(2).origin
	players.mine().put(at + Vector3(0, 0.05, 8))
	await _steps(30)
	var a := _someone(at + Vector3(0.75, 3.2, 0))
	(players.strays[a] as Body).fall(Vector3.ZERO, 1.0)
	await _steps(80)
	check(jostle.hits.has("thumped") and (props.broken(2) or props.place(2).origin.distance_to(from) > 0.05), "whoever comes down hard moves what stands there (%s, %.2f m)" % [jostle.hits, props.place(2).origin.distance_to(from)])
	var r := cars.add("plover", 0, at + Vector3(0, 0.45, 14), 0.0)
	r.keep = true
	await _steps(20)
	var before := cars.bodywork.shape(r).worth()
	var c := _someone(r.at + Vector3(0, 4.0, 0.2))
	(players.strays[c] as Body).fall(Vector3.ZERO, 1.0)
	await _steps(70)
	check(jostle.hits.has("dented") and cars.bodywork.shape(r).worth() != before, "and dents the roof (%.3f, %.3f)" % [before, cars.bodywork.shape(r).worth()])
	cars.remove(r.id)
	await _steps(3)
