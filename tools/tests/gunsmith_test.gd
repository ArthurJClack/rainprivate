extends "res://tools/tests/test_base.gd"
## Guns and what is on them: every part fits what it says and does something, what slides stays on its rail, any bytes make
## a legal gun, the numbers go the right way, it all survives the wire; then on Pier 42: parts at the bench only, sliding
## anywhere, bullets land where the sights of a swaying gun point, and a dropped gun keeps its parts.
## `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Kit := preload("res://src/combat/kit.gd")
const Guns := preload("res://src/combat/guns.gd")
const Arms := preload("res://src/combat/arms.gd")
const Smith := preload("res://src/combat/smith.gd")
const Feel := preload("res://src/view/gun_feel.gd")
const GunMesh := preload("res://src/view/gun_mesh.gd")
const Marks := preload("res://src/ui/gun_marks.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")

var play: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Guns.prepare()
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["parts", _parts], ["rails", _rails], ["bytes", _bytes], ["numbers", _numbers], ["wire", _wire], ["switches", _switches], ["feel", _feel], ["pier", _pier]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	done("GUNSMITH")


func _parts() -> void:
	var ns := {}
	var used := {}
	for id: String in Kit.parts:
		ns[int(Kit.parts[id].n)] = true
	check(ns.size() == Kit.parts.size() and not ns.has(0) and int(ns.keys().max()) < 256, "%d parts, each with a number of its own in a byte" % ns.size())
	var ways := 0.0
	for gun: String in Kit.guns:
		var all := 1.0
		for s: String in Kit.SLOTS:
			var c := Kit.choices(gun, s)
			all *= maxf(c.size(), 1.0)
			for id: String in c:
				used[id] = true
				var k := Kit.with(gun, PackedByteArray(), s, id)
				if Kit.part_in(gun, k, s) != id or Kit.clean(gun, k) != k:
					check(false, "%s goes on the %s" % [id, gun])
				if GunMesh.of(gun, k).get_surface_count() == 0:
					check(false, "%s with %s can be drawn" % [gun, id])
		for which: String in Kit.guns[gun].kits:
			for s: String in Kit.guns[gun].kits[which]:
				if Kit.part_in(gun, Kit.named(gun, which), s) != String(Kit.guns[gun].kits[which][s]):
					check(false, "%s, %s: %s is on it" % [gun, which, Kit.guns[gun].kits[which][s]])
		ways += all
		note("%-13s %9.0f ways to build it" % [gun, all])
	check(used.size() >= Kit.parts.size() - 1, "every part goes on something: %s left over" % [Kit.parts.keys().filter(func(id: String) -> bool: return not used.has(id))])
	check(ways > 10000.0, "%.0f different guns" % ways)


func _rails() -> void:
	for gun: String in Kit.guns:
		for sight: String in Kit.choices(gun, "sight"):
			var k := Kit.with(gun, PackedByteArray(), "sight", sight)
			var n := Kit.notches(gun, k, "sight")
			if n == 0:
				continue
			var a := Kit.sight(gun, Kit.slid(gun, k, "sight", 0))
			var b := Kit.sight(gun, Kit.slid(gun, k, "sight", 999))
			if not is_equal_approx(float(a.z) - float(b.z), n * Kit.NOTCH) or float(a.eye) - float(a.z) < Kit.NEAREST - 0.001:
				check(false, "%s on the %s slides %d grooves" % [sight, gun, n])
	check(Kit.notches("foundry_15", PackedByteArray(), "sight") >= 25, "a dot has %d grooves on the Foundry" % Kit.notches("foundry_15", PackedByteArray(), "sight"))
	check(Kit.notches("harbor_9", PackedByteArray(), "sight") == 0, "nothing slides on a pistol's slide")
	var wide := Guns.row("wasp")
	var short := Guns.row("wasp", Kit.slid("wasp", PackedByteArray(), "front", 0))
	check(float(short.aim) > float(wide.aim) * 1.2 and float(short.quick) <= float(wide.quick), "irons close together are coarser (%.2f, %.2f)" % [float(short.aim), float(wide.aim)])
	var s := Kit.slid("wasp", PackedByteArray(), "sight", 999)
	check(Kit.place("wasp", s, "sight") - Kit.place("wasp", s, "front") >= Kit.APART - 0.001, "the halves never meet")
	for sc: String in ["scope_1_6", "scope_4", "scope_3_12", "prism_3"]:
		var x := Kit.sight("foundry_15", Kit.with("foundry_15", PackedByteArray(), "sight", sc))
		check(absf(float(x.eye) - float(x.z) - float(Kit.parts[sc].relief)) < 0.012, "%s goes on where the eye belongs (%.3f m)" % [sc, float(x.eye) - float(x.z)])


func _bytes() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var bad := 0
	for i in 3000:
		var gun: String = Kit.guns.keys()[i % Kit.guns.size()]
		var k := PackedByteArray()
		for j in Kit.SIZE:
			k.append(dice.randi() & 255 if dice.randf() < 0.6 else 0)
		var c := Kit.clean(gun, k)
		var g := Guns.row(gun, c)
		if Kit.clean(gun, c) != c or int(g.mag) < 1 or float(g.weight) <= 0.0 or float(g.v0) < 60.0 or is_nan(float(g.aim)) or (Kit.boxes(gun, c) as Array).is_empty():
			bad += 1
	check(bad == 0, "3,000 kits of random bytes, %d make no gun" % bad)
	check(Kit.clean("harbor_9", PackedByteArray([1, 2, 3])).is_empty() and Kit.clean("pry_bar", Kit.blank()).is_empty(), "the wrong size, or on a pry bar: no kit")


func _numbers() -> void:
	var own := Guns.row("foundry_15")
	var hush := Guns.row("foundry_15", Kit.named("foundry_15", "quiet"))
	var far := Guns.row("foundry_15", Kit.named("foundry_15", "far"))
	var close := Guns.row("foundry_15", Kit.named("foundry_15", "close"))
	check(bool(hush.can) and float(hush.loud) < float(own.loud) * 0.4, "suppressed it is heard %.0f m instead of %.0f" % [float(hush.loud), float(own.loud)])
	check(float(far.aim) < float(own.aim) and float(far.v0) > float(own.v0) and float(far.quick) > float(own.quick), "built for far: finer, faster, slower to the eye")
	check(float(close.quick) < float(own.quick) and float(close.cm) < float(own.cm), "built for close: quicker (%.2f) and shorter (%.0f of %.0f cm)" % [float(close.quick), float(close.cm), float(own.cm)])
	check(is_equal_approx(float(own.v0), 890.0) and int(own.mag) == 30, "as it came it is the row in guns.json")
	var slug := Guns.row("breakwater", Kit.with("breakwater", PackedByteArray(), "load", "slug"))
	check(int(slug.cal.pellets) == 1 and float(slug.cal.spread_deg) == 0.0 and int(Guns.row("breakwater").cal.pellets) == 9, "a slug is one, buckshot nine")


func _wire() -> void:
	var a := Arms.new()
	for gun: String in ["harbor_9", "tillicum_six", "wasp", "foundry_15", "pry_bar"]:
		a.take(gun, -1, -1, Kit.named(gun, "close") if Kit.has(gun) else PackedByteArray())
	a.cur = Arms.Slot.LONG_B
	a.lit = true
	a.single = true
	var b := StreamPeerBuffer.new()
	a.write(b)
	var c := Arms.new()
	b.seek(0)
	c.read(b)
	check(c.carried == a.carried and c.lit and c.single and b.get_position() == b.get_size(), "guns with their parts through a snapshot, %d bytes" % b.get_size())
	check(c.key() == a.key(), "and both sides agree")


func _run(a: Arms, steps: int, hands: Callable, buttons: int = 0) -> int:
	var n := 0
	var was := 0
	for i in steps:
		var c := Cmd.new()
		c.slot = a.cur
		c.buttons = buttons
		c.hands = hands.call(i)
		n += int(a.step(c, c.hands & ~was, true, 0.0, 0, false) != null)
		was = c.hands
	return n


func _switches() -> void:
	var a := Arms.new()
	a.take("foundry_15", -1, -1, Kit.named("foundry_15", "close"))
	a.cur = Arms.Slot.LONG_A
	var none := func(_i: int) -> int: return 0
	_run(a, 60, none)
	var many := _run(a, 60, func(_i: int) -> int: return Cmd.H.FIRE)
	_run(a, 60, none)
	_run(a, 2, func(i: int) -> int: return Cmd.H.SELECT if i == 0 else 0)
	var one := _run(a, 60, func(_i: int) -> int: return Cmd.H.FIRE)
	check(a.single and many > 9 and one == 1, "a held trigger: %d on automatic, %d on single" % [many, one])
	_run(a, 10, func(_i: int) -> int: return Cmd.H.LIGHT)
	check(a.lit, "the lamp goes on once for a key held down")
	for hold: int in Cmd.H.values():
		var c := Cmd.new()
		c.hands = hold
		c.stance = 2
		c.gesture = 5
		var u := Cmd.unpack(c.pack())
		if u.hands != hold or u.stance != 2 or u.gesture != 5:
			check(false, "hand button %d gets through" % hold)
	# From empty the action has to be worked too.
	var t: Array = []
	for left: int in [1, 0]:
		var b := Arms.new()
		b.take("harbor_9", left)
		b.cur = Arms.Slot.HAND_A
		_run(b, 40, none)
		_run(b, 1, func(_i: int) -> int: return Cmd.H.RELOAD)
		var n := 0
		while b.loading > 0.0 and n < 600:
			_run(b, 1, none)
			n += 1
		t.append(n / 60.0)
	check(t[1] > t[0] * 1.15, "a reload takes %.2f s, from empty %.2f" % [t[0], t[1]])


## The springs come to rest, at any frame rate, and the sights end up on the eye.
func _feel() -> void:
	for gun: String in Kit.guns:
		var g := Guns.row(gun)
		for fps: float in [30.0, 60.0, 144.0]:
			var f := Feel.new()
			var most := 0.0
			for i in int(fps * 4.0):
				var t := i / fps
				if i == int(fps):
					f.kick(Vector2(0.3, float(g.kick[0])), float(g.weight))
				f.update(1.0 / fps, g, 1.0, Vector2(sin(t * 6.0) * 0.4 if t < 1.5 else 0.0, 0.0), Vector3.ZERO, 0, 1.0, 9.0, true, -1.0, 0.0, false)
				most = maxf(most, f.off.length())
			var eye := f.place * Vector3(0, float(g.sight.y), float(g.sight.eye))
			if eye.length() > 0.004 or f.off.length() > 0.02 or most > 0.35 or not f.place.is_finite():
				check(false, "%s at %d fps settles on the eye: %.4f m off, %.3f rad, %.3f at most" % [gun, int(fps), eye.length(), f.off.length(), most])
	check(true, "every gun settles on the eye at 30, 60 and 144 fps")


# ------------------------------------------------------------------------------------------------------------- the pier
func _until(ok: Callable, s: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		if ok.call():
			return true
		await get_tree().process_frame
	return ok.call()


func _pier() -> void:
	Engine.max_fps = 60
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	await _until(func() -> bool: return get_tree().current_scene != null and String(get_tree().current_scene.name) == "Play", 10.0)
	play = get_tree().current_scene
	me = play.players.mine()
	var reads := func() -> Cmd: return cmd
	play.players.read_input = reads
	play.town.set_busy(0.0)
	var smith: Smith = play.smith
	var bench := Vector3(-251.5, 3.8, 0)
	var away := Vector3(-262.0, 3.8, 14.0)
	me.put(bench)
	me.yaw = PI * 0.5
	play.controls.yaw = PI * 0.5
	play.controls.pitch = 0.0
	play.controls.first_person = true
	for i in range(1, Arms.SLOTS):
		me.arms.carried[i] = {}
	var slot := int(me.arms.take("foundry_15")[0])
	play.controls.slot = slot
	cmd.slot = slot
	cmd.buttons = Cmd.B.FIRST
	cmd.yaw = PI * 0.5
	cmd.aim_yaw = PI * 0.5
	await _until(func() -> bool: return me.arms.busy <= 0.0 and me.arms.cur == slot and me.at().distance_to(bench) < 1.0, 6.0)
	check(smith.bench(me), "the table on the pier is a bench")
	var far := Kit.named("foundry_15", "far")
	smith.ask(slot, "foundry_15", far)
	await _until(func() -> bool: return me.arms.kit() == far, 2.0)
	check(me.arms.kit() == far and int(me.arms.row().sight.mags.size()) == 4, "a scope, a bipod and a longer barrel go on there")
	await _until(func() -> bool: return Smith.kit_of(Players.id_of(1), "foundry_15") == far, 2.0)
	check(Smith.kit_of(Players.id_of(1), "foundry_15") == far, "and everybody knows")
	await _until(func() -> bool: return play.people.own() != null and play.people.own().rig != null and play.people.own().rig.kit == far, 2.0)
	var rig: Node3D = play.people.own().rig
	check(rig != null and rig.scope(), "it is in our hands")

	me.put(away)
	await _until(func() -> bool: return me.at().distance_to(away) < 1.0 and not smith.bench(me), 3.0)
	smith.ask(slot, "foundry_15", Kit.named("foundry_15", "close"))
	for i in 30:
		await get_tree().physics_frame
	check(me.arms.kit() == far, "away from the bench no part changes")
	var moved := Kit.slid("foundry_15", far, "sight", Kit.notch("foundry_15", far, "sight") - 3)
	moved[Kit.ZERO] = 5
	smith.ask(slot, "foundry_15", moved)
	await _until(func() -> bool: return me.arms.kit() == moved, 2.0)
	check(me.arms.kit() == moved and float(me.arms.row().zero) == 300.0, "but the scope slides, and is set for 300 m")

	# Where the sights point is where it goes, however the gun moves in the hands.
	me.put(bench)
	smith.ask(slot, "foundry_15", PackedByteArray())
	cmd.buttons = Cmd.B.FIRST | Cmd.B.AIM
	await _until(func() -> bool: return me.at().distance_to(bench) < 1.0, 3.0)
	play.players.read_input = func() -> Cmd:
		var c: Cmd = play.controls.command()
		c.slot = slot
		c.buttons = Cmd.B.FIRST | Cmd.B.AIM
		c.hands = cmd.hands
		return c
	smith.ask(slot, "foundry_15", Kit.blank())
	await _until(func() -> bool: return me.arms.ads >= 1.0 and me.arms.kit().is_empty(), 5.0)
	check(me.arms.ads >= 1.0, "the sights come up")
	var got: Array = []
	var shot := func(_id: int, _gun: String, _from: Vector3, rays: PackedVector3Array, _mine: bool) -> void: got.append(rays[0])
	play.combat.shot.connect(shot)
	var worst := 0.0
	for i in 5:
		play.controls.yaw += 0.02 if i % 2 == 0 else -0.02
		for j in 4:
			await get_tree().process_frame
		got.clear()
		cmd.hands = Cmd.H.FIRE
		await _until(func() -> bool: return not got.is_empty(), 1.0)
		cmd.hands = 0
		if got.is_empty():
			check(false, "it fires")
			break
		var line: Vector3 = -(play.people.own().rig as Node3D).global_basis.z
		worst = maxf(worst, line.angle_to(got[0]))
		for j in 30:
			await get_tree().process_frame
	play.combat.shot.disconnect(shot)
	check(worst < 0.03, "bullets leave along the sights, %.1f mrad off at most, a frame later" % (worst * 1000.0))

	# On the ground and back up it is the same gun.
	smith.ask(slot, "foundry_15", far)
	await _until(func() -> bool: return me.arms.kit() == far, 2.0)
	play.players.read_input = reads
	cmd.buttons = 0
	var before: Array = play.combat.drops.keys()
	cmd.hands = Cmd.H.DROP
	await _until(func() -> bool: return (me.arms.carried[slot] as Dictionary).is_empty(), 3.0)
	cmd.hands = 0
	var lying: Array = play.combat.drops.keys().filter(func(n: int) -> bool: return not before.has(n)).map(func(n: int) -> Dictionary: return play.combat.drops[n]).filter(func(d: Dictionary) -> bool: return String(d.gun) == "foundry_15" and d.get("kit", PackedByteArray()) == far)
	check(lying.size() == 1, "a dropped gun keeps what is on it")
	Game.to_menu()
	await get_tree().process_frame
