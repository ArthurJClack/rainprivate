extends "res://tools/tests/test_base.gd"
## What hits leave behind (docs/systems/impacts.md): every material has its look, bullets leave holes on what stands still and only
## there, blood lands, drips, sticks to shoes, dries up and goes, dummies have none, and the setting turns all of it off.
## `-- only <part ...>` runs just those: rows holes blood shoes ages given off cost.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Marks := preload("res://src/view/marks.gd")
const Impacts := preload("res://src/view/impacts.gd")
const Ballistics := preload("res://src/combat/ballistics.gd")
const Cost := preload("res://src/core/cost.gd")
const AT := Vector3(-226.0, 3.9, 60.0)
const Ring := Marks.Ring

var play: Node
var me: Body
var fx: Impacts
var cmd := Cmd.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Ballistics.prepare()
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.left.clear()
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 8.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	fx = play.guns.impacts
	play.town.set_busy(0.0)
	me.put(AT)
	await _until(func() -> bool: return Streamer.idle() and play.players._stands(me), 25.0)
	await _wait(0.5)
	for p: Array in [["rows", _rows], ["holes", _holes], ["blood", _blood], ["shoes", _shoes], ["ages", _ages], ["given", _given], ["off", _off], ["cost", _cost]]:
		if parts.is_empty() or parts.has(p[0]):
			await (p[1] as Callable).call()
	note("impacts %.3f ms, at most %.3f" % [Cost.avg(&"impacts"), Cost.peak(&"impacts")])
	Game.to_menu()
	await _wait(1.0)
	done("IMPACTS")


func _rows() -> void:
	for m: String in Ballistics.materials:
		var row: Dictionary = Ballistics.materials[m]
		check(row.has("mark") and row.has("wide") and row.has("chips") and row.has("hang"), "%s says what a hit leaves" % m)
		check(String(row.mark) == "" or Marks.HOLES.has(String(row.mark)), "%s: there is a picture of %s" % [m, row.mark])


func _bullet() -> Ballistics.Bullet:
	var b := Ballistics.bullet(play.combat.Guns.calibers["9mm"], AT, Vector3.DOWN, 300.0)
	b.age = 1.0
	return b


func _strike(at: Vector3, n: Vector3, material: String) -> void:
	play.combat.struck.emit(at, n, material, "in", _bullet())


func _holes() -> void:
	var ground: Vector3 = play.combat._wall(AT + Vector3(1, 1, 0), AT + Vector3(1, -3, 0)).at
	var had: int = fx.marks.used[Ring.HOLES]
	_strike(ground, Vector3.UP, "concrete")
	check(fx.marks.used[Ring.HOLES] == had + 1, "a bullet leaves a hole in the ground")
	_strike(ground + Vector3.UP * 1.2, Vector3.UP, "sheet_metal")
	check(fx.marks.used[Ring.HOLES] == had + 1, "and none in the air, where a car stood")
	for i in 400:
		_strike(ground, Vector3.UP, "concrete")
	check(fx.marks._next[Ring.HOLES] < Marks.SIZES[Ring.HOLES] and fx.marks.used[Ring.BLOOD] == 0, "four hundred holes stay in their own ring")
	await _wait(0.3)
	# A stack of chips comes to rest on the ground instead of falling through it.
	var least := INF
	for b: Dictionary in play.guns._b:
		if not b.is_empty() and float(b.floor) > -INF:
			least = minf(least, (b.p as Vector3).y - float(b.floor))
	check(least > -0.01, "chips stay on the ground (%.3f)" % least)


func _someone(n: int, at: Vector3) -> int:
	var id: int = play.residents.folk.all[n].id
	play.strays.lend(id, at, 0.0, Vector3.ZERO, at)
	return id


func _shoot(id: int, high: float) -> void:
	var b: Body = play.players.strays.get(id)
	var from := b.at() + Vector3(3.0, 1.2, 0.0)
	play.combat._loose(play.players.id_of(1), "foundry_15", play.combat.Guns.row("foundry_15"), from, (b.at() + Vector3.UP * high - from).normalized(), 0.0, 5, Clock.tick_count, true, true)


func _blood() -> void:
	var had: int = fx.marks.used[Ring.BLOOD]
	var id := _someone(11, AT + Vector3(0, 0, -3))
	await _until(func() -> bool: return play.guns.people.shown.has(id), 5.0)
	await _wait(0.3)
	_shoot(id, 1.25)
	await _wait(1.2)
	check(fx.marks.used[Ring.BLOOD] >= had + 6, "a hit sprays and its drops land (%d marks)" % (fx.marks.used[Ring.BLOOD] - had))
	check(fx.bleeding.has(id), "whoever was hit bleeds")
	var p: Object = play.guns.people.shown.get(id)
	var worst := 0.0
	for w: Vector2 in p._wounds if p != null else PackedVector2Array():
		worst = maxf(worst, w.x)
	check(worst > 0.2, "and it shows where (%.2f)" % worst)
	play.guns.people.crowd.redress(id)
	var old := p.get_instance_id()
	p = null
	await _until(func() -> bool: return play.guns.people.shown.has(id) and play.guns.people.shown[id].get_instance_id() != old, 3.0)
	p = play.guns.people.shown.get(id)
	check(p != null and p.wounds() == fx.hurt[id][0], "changed clothes don't heal anybody")
	had = fx.marks.used[Ring.BLOOD]
	await _until(func() -> bool: return fx.marks.used[Ring.BLOOD] >= had + 2, 8.0)
	check(fx.marks.used[Ring.BLOOD] >= had + 2, "and drips on the way")
	await _until(func() -> bool: return not fx.bleeding.has(id), 25.0)
	check(not fx.bleeding.has(id), "until it stops")
	# Straw has no blood in it.
	var alley: Object = play.combat.range_
	if alley != null:
		had = fx.marks.used[Ring.BLOOD]
		for d: int in alley.dummies:
			if play.guns._dummies.has(d):
				play.combat.struck.emit(alley.dummies[d].at + Vector3.UP, Vector3.LEFT, "flesh", "in", _bullet())
		await _wait(0.5)
		check(fx.marks.used[Ring.BLOOD] == had, "dummies don't bleed")


func _shoes() -> void:
	var had: int = fx.marks.used[Ring.PRINTS]
	me.put(AT)
	await _wait(0.5)
	play.liquids.spill("blood", AT + Vector3(0, 0.1, -1.5), 2200)
	await _wait(1.0)
	cmd.move = Vector2(0, 1)
	await _wait(5.0)
	cmd.move = Vector2.ZERO
	var n: int = fx.marks.used[Ring.PRINTS] - had
	check(n >= 6 and n <= 2 * int(fx.row.steps), "who walks through it leaves prints (%d), for a while" % n)
	had = fx.marks.used[Ring.PRINTS]
	me.put(AT + Vector3(20, 0.2, 0))
	await _wait(1.0)
	check(fx.marks.used[Ring.PRINTS] <= had + 1, "nobody leaves any by being put elsewhere")


func _ages() -> void:
	var m := fx.marks
	var i := m.put(Ring.BLOOD, Marks.Cell.SPLAT, Vector3(1, 1, 1), Vector3.UP, Vector2.ONE, Vector3.ZERO, Color.RED, 1.0, true)
	check(Marks.lay(Vector3.UP, Vector2.ONE, Vector3.ZERO).determinant() > 0.99, "a mark lies flat on its surface, not mirrored")
	for n: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3(0.3, 0.9, -0.2).normalized()]:
		var b := Marks.lay(n, Vector2(1, 2), Vector3.UP)
		check(b.y.y > 0.0 and absf(b.y.dot(n)) < 0.001 and absf(b.y.length() - 2.0) < 0.01, "up is up on %s" % n)
	m._time += m.stays + 1.0
	for k in m._born.size():
		m.update(0.0, 0.0)
	check(m._born[i] < 0.0, "old blood is taken away before its clock comes round")


## Marks for somebody who wasn't there: src/view/scars.gd.
func _given() -> void:
	var at: Vector3 = play.scars._local(AT)
	fx.marks.put(Ring.HOLES, Marks.Cell.SPALL, at + Vector3(3.3, 1.2, 0), Vector3.BACK, Vector2(0.1, 0.12), Vector3.ZERO, Color(0.4, 0.3, 0.3))
	fx.marks.put(Ring.BLOOD, Marks.Cell.POOL, at + Vector3(-5.1, 0, 2), Vector3.UP, Vector2(1.2, 1.2), Vector3.ZERO, Color(0.2, 0.0, 0.0), 0.9, true, true)
	await _wait(1.0)
	var b := fx.marks.pack(at, 90.0, 400)
	check(b.size() >= 2 * Marks.ROW and b.size() <= 400 * Marks.ROW, "%d marks to hand over" % [b.size() / float(Marks.ROW)])
	check(fx.marks.unpack(b, at, true) == 0, "nobody gets what they have already")
	var other := Marks.new()
	other.tell(fx.row)
	other._time = 5000.0
	var t := Time.get_ticks_usec()
	var n := other.unpack(b, at + Vector3(1000, 0, 0), true)      # their world lies elsewhere
	note("%d marks taken in %.2f ms" % [n, (Time.get_ticks_usec() - t) / 1000.0])
	var pool: Array = other._is[other._first[Ring.BLOOD] + int(other._next[Ring.BLOOD]) - 1]
	var o: Vector3 = (pool[1] as Transform3D).origin
	check(o.distance_to(at + Vector3(995.0 - 0.1, 0, 2)) < 0.05 and pool[4] and pool[5], "the pool lies where it was: %s" % o)
	check(absf(5000.0 - float(pool[6]) - 1.0) <= 1.0, "and is as old as it was")
	var clean := Marks.new()
	clean.tell(fx.row)
	clean.unpack(b, at, false)
	check(clean.used[Ring.BLOOD] == 0 and clean.used[Ring.HOLES] > 0, "no blood for whoever turned it off")
	fx.marks.clear_blood()
	play.scars.came = 0
	play.scars._on_scars(7, [1, b])
	check(play.scars.came == 0, "nobody can send what we didn't ask for")
	play.scars._asked[Vector2i(7, 1)] = AT
	play.scars._on_scars(7, [1, b])
	check(play.scars.came > 0, "what we asked for comes in: %d" % play.scars.came)
	b.fill(255)
	check(clean.unpack(b, at, true) == 0, "nonsense leaves no marks")
	other.free()
	clean.free()


func _off() -> void:
	Settings.put("game/blood", false)
	var had: int = fx.marks.used[Ring.BLOOD]
	var id := _someone(12, me.at() + Vector3(0, 0, -3))
	await _until(func() -> bool: return play.guns.people.shown.has(id), 5.0)
	_shoot(id, 1.25)
	await _wait(1.0)
	check(fx.marks.used[Ring.BLOOD] == had and fx.bleeding.is_empty(), "switched off, nobody bleeds")
	Settings.put("game/blood", true)


func _cost() -> void:
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	for i in 60:
		var t := Time.get_ticks_usec()
		fx._flesh(play.guns._local(me.at() + Vector3(0, 1.2, -3)), Vector3.FORWARD, "in", _bullet())
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	var each := (Time.get_ticks_usec() - t0) / 60000.0
	note("a hit on somebody %.3f ms, at most %.3f" % [each, worst])
	check(each < 0.6, "a hit costs %.3f ms" % each)
	await _wait(0.5)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
